-- Scripted By 13xBlister Discord Acc:Berqt1
-- v1.1.0 extras of the Yuno Editor (no UI here): FBX import + placement, VfxCodec check, BNW fighter rig check,
-- signature audit. The API (Core/Build/Api) wires these to the bridge.
-- Functions that change the place do NOT record undo themselves: callers wrap them in Util.record (one undo step).
--
--   Extra.importFbx(plugin, opts) -> Instance?     Plugin:ImportFbxRigAsync (Studio's file picker, ONE file)
--   Extra.placeImported(target, opts) -> report    move / measure / optional scale fix, anchor, rename
--   Extra.vfxCodecCheck() -> report                read-only
--   Extra.rigCheck(rig?, opts?) -> report          read-only, { ok, problems, warnings, stats }
--   Extra.signatureAudit(roots) -> (list, stats)   read-only, { { path, className } }
--
-- UPLOAD NOTE (CLAUDE.md section 2): every mesh / texture an FBX import brings in is uploaded to the account of
-- the Studio user (on import or on publish). So importFbx is user-confirmed (Studio's own file picker) and handles
-- exactly ONE file per call; it is never looped / batched. Never import gore, body textures, real faces or logos.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Bnw = require(script.Parent:WaitForChild("Bnw"))

local Extra = {}

Extra.TEST_AREA = Vector3.new(5000, 0, 5000)
Extra.CHARACTER_HEIGHT = 6 -- studs; BNW fighters are 6.0 - 6.1 studs tall
Extra.YBOT_PATH = { "CharacterRig", "BNWFighterYBot" } -- under ReplicatedStorage

-- Helpers ------------------------------------------------------------------------------------------

local function fullName(inst: Instance): string
	local ok, name = pcall(inst.GetFullName, inst)
	return if ok then name else inst.Name
end

local function round(value: number, places: number?): number
	local m = 10 ^ (places or 3)
	return math.round(value * m) / m
end

local function vec(v: Vector3): { number }
	return { round(v.X), round(v.Y), round(v.Z) }
end

local function count(root: Instance, className: string): number
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA(className) then
			n += 1
		end
	end
	return n
end

-- world-space size and bottom centre of a Model / BasePart
local function measure(inst: Instance): (Vector3, Vector3)
	if inst:IsA("Model") then
		local cf, size = inst:GetBoundingBox()
		return size, cf.Position - Vector3.new(0, size.Y / 2, 0)
	elseif inst:IsA("BasePart") then
		local size = inst.Size
		local cf = inst.CFrame
		local sx = math.abs(cf.RightVector.X) * size.X + math.abs(cf.UpVector.X) * size.Y + math.abs(cf.LookVector.X) * size.Z
		local sy = math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z
		local sz = math.abs(cf.RightVector.Z) * size.X + math.abs(cf.UpVector.Z) * size.Y + math.abs(cf.LookVector.Z) * size.Z
		local world = Vector3.new(sx, sy, sz)
		return world, cf.Position - Vector3.new(0, sy / 2, 0)
	end
	error("placeImported: target must be a Model or a BasePart (got " .. inst.ClassName .. ")", 0)
end

local function looksLikeCharacter(inst: Instance): boolean
	return inst:FindFirstChildWhichIsA("Humanoid", true) ~= nil
		or inst:FindFirstChildWhichIsA("Bone", true) ~= nil
		or inst:FindFirstChildWhichIsA("Motor6D", true) ~= nil
end

-- FBX import ---------------------------------------------------------------------------------------

-- placeImported(target, { position = (5000,0,5000), expectedHeight?, fixScale = false, anchor?, name?, parent? })
-- Moves the imported model so its bottom centre sits on opts.position, measures it and flags a wrong scale
-- (FBX in centimetres without FBX_SCALE_UNITS comes in ~100x too big).
function Extra.placeImported(target: Instance, opts: { [string]: any }?)
	local o = opts or {}
	assert(typeof(target) == "Instance", "placeImported: pass the imported Model (or select it)")
	local isCharacter = looksLikeCharacter(target)
	local sizeBefore = measure(target)
	local expected = o.expectedHeight or (if isCharacter then Extra.CHARACTER_HEIGHT else nil)
	local notes = {}

	local suspect, factor = false, 1
	if expected and sizeBefore.Y > 0 then
		local ratio = sizeBefore.Y / expected
		if ratio > 3 or ratio < 1 / 3 then
			suspect = true
			factor = expected / sizeBefore.Y
			if ratio > 50 and ratio < 200 then
				table.insert(notes, string.format("about %.0fx too big: probably centimetres (export FBX with apply_scale_options='FBX_SCALE_UNITS')", ratio))
			elseif ratio < 1 / 3 then
				table.insert(notes, string.format("about %.1fx too small", 1 / ratio))
			else
				table.insert(notes, string.format("height %.2f studs vs expected %.2f", sizeBefore.Y, expected))
			end
		end
	elseif math.max(sizeBefore.X, sizeBefore.Y, sizeBefore.Z) > 2000 then
		suspect = true
		table.insert(notes, "largest side over 2000 studs: probably imported in centimetres; pass expectedHeight to get a fix factor")
	end

	local scaled = false
	if o.fixScale == true and suspect and factor ~= 1 then
		if target:IsA("Model") then
			target:ScaleTo(target:GetScale() * factor)
			scaled = true
		else
			table.insert(notes, "fixScale skipped: only a Model can be scaled safely (bones / welds); group it first")
		end
	end

	if o.parent ~= nil then
		assert(typeof(o.parent) == "Instance", "placeImported: opts.parent must be an Instance")
		target.Parent = o.parent
	elseif target.Parent == nil then
		target.Parent = Workspace
	end
	if type(o.name) == "string" and o.name ~= "" then
		target.Name = o.name
	end

	local position = if typeof(o.position) == "Vector3" then o.position else Extra.TEST_AREA
	local _, bottom = measure(target)
	local delta = position - bottom
	if target:IsA("Model") then
		target:PivotTo(target:GetPivot() + delta)
	else
		(target :: BasePart).CFrame += delta
	end

	local parts, anchored = 0, 0
	local all = target:GetDescendants()
	table.insert(all, target)
	for _, d in all do
		if d:IsA("BasePart") then
			parts += 1
			if o.anchor ~= nil then
				d.Anchored = o.anchor == true
			end
			if d.Anchored then
				anchored += 1
			end
		end
	end

	local sizeAfter = measure(target)
	return {
		name = target.Name,
		path = fullName(target),
		className = target.ClassName,
		isCharacter = isCharacter,
		sizeBefore = vec(sizeBefore),
		size = vec(sizeAfter),
		heightStuds = round(sizeAfter.Y),
		expectedHeight = expected,
		scaleSuspect = suspect,
		suggestedFactor = if suspect then round(factor, 5) else 1,
		scaled = scaled,
		position = vec(position),
		parts = parts,
		meshParts = count(target, "MeshPart") + (if target:IsA("MeshPart") then 1 else 0),
		bones = count(target, "Bone"),
		motor6Ds = count(target, "Motor6D"),
		humanoid = target:FindFirstChildWhichIsA("Humanoid", true) ~= nil,
		anchoredParts = anchored,
		notes = notes,
	}
end

local importing = false

-- importFbx(plugin, { confirm = true, r15 = true }) -> imported Instance | nil (cancelled)
-- Plugin:ImportFbxRigAsync (PluginSecurity) opens Studio's own file picker: the user picks ONE .fbx and confirms
-- (cancel = nothing happens). It is Studio's legacy rig importer (made for rigged characters); a static mesh may
-- be refused -> then use File > Import 3D (Ctrl+M) with one file and call placeImported on the result.
function Extra.importFbx(plugin: Plugin?, opts: { [string]: any }?): Instance?
	local o = opts or {}
	assert(
		o.confirm == true,
		"importFbx: the meshes / textures of an FBX are UPLOADED to your Roblox account. Only the user runs this "
			.. "(agents never call it). Export WITHOUT textures first (flat colour materials in Blender), check the file "
			.. "(no gore, body textures, real faces, logos), never during a ban/warning period, then call "
			.. "importFbx({ confirm = true }) - one file per call"
	)
	assert(plugin, "importFbx: the plugin object is not available (reload the Yuno Editor plugin)")
	assert(not importing, "importFbx: an import is already open (one file at a time)")
	importing = true
	local ok, result = pcall(function()
		return (plugin :: any):ImportFbxRigAsync(o.r15 ~= false)
	end)
	importing = false
	if not ok then
		error(
			"importFbx: Studio's plugin FBX importer (Plugin:ImportFbxRigAsync) failed: "
				.. tostring(result)
				.. "\nUse File > Import 3D (Ctrl+M) with ONE file instead, then Y.placeImported(model, { fixScale = true })",
			0
		)
	end
	if typeof(result) ~= "Instance" then
		return nil
	end
	if result.Parent == nil then
		result.Parent = Workspace
	end
	return result
end

-- VfxCodec check -----------------------------------------------------------------------------------

function Extra.vfxCodecCheck()
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local codec = shared and shared:FindFirstChild("VfxCodec")
	local vfx = shared and shared:FindFirstChild("VFX")
	local library = ServerStorage:FindFirstChild("YunoLibrary")
	local codecOk = codec ~= nil and codec:IsA("ModuleScript")
	local altCodec = nil
	for _, holder in { ReplicatedStorage:FindFirstChild("Modules"), ServerStorage } do
		local m = holder and holder:FindFirstChild("VfxCodec")
		if m and m:IsA("ModuleScript") then
			altCodec = fullName(m)
			break
		end
	end

	local vfxModules, libraryEffects = 0, 0
	if vfx then
		for _, m in vfx:GetChildren() do
			if m:IsA("ModuleScript") then
				vfxModules += 1
			end
		end
	end
	if library then
		for _, pack in library:GetChildren() do
			libraryEffects += #pack:GetChildren()
		end
	end

	local notes = {}
	if not codecOk then
		table.insert(notes, "ReplicatedStorage.Shared.VfxCodec is missing: particles('apply') cannot build presets, the Particles editor cannot load / save effects")
		if library then
			table.insert(notes, "ServerStorage.YunoLibrary exists: Yuno Editor 1.0.0 hung forever on particles('list') here (WaitForChild); 1.1.0 skips the library and returns an error text instead")
		end
		if altCodec then
			table.insert(notes, "a VfxCodec exists at " .. altCodec .. " but the plugin only reads ReplicatedStorage.Shared.VfxCodec")
		end
	end
	table.insert(notes, "BNW: Rojo (default.project.json) maps ReplicatedStorage.Shared to src/shared and deletes unknown children on sync, so a VfxCodec put there by hand in Studio disappears on the next 'rojo serve' sync")
	table.insert(notes, "fix: add the codec as src/shared/VfxCodec.luau (and effects as src/shared/VFX/*.json) so Rojo itself owns them; do NOT put game modules under Shared otherwise (CLAUDE.md section 4)")

	return {
		shared = shared ~= nil,
		vfxCodec = codecOk,
		vfxFolder = vfx ~= nil,
		vfxModules = vfxModules,
		yunoLibrary = library ~= nil,
		libraryEffects = libraryEffects,
		otherCodec = altCodec,
		listWorks = true, -- builtin + user presets always list; the library part needs the codec
		listIncludesLibrary = library ~= nil and codecOk,
		listHungIn100 = library ~= nil and not codecOk,
		applyWorks = codecOk,
		rojoOwnsShared = true,
		notes = notes,
	}
end

-- Rig check ----------------------------------------------------------------------------------------

-- Mixamo Y Bot skeleton of BNWFighterYBot (tools/bone_rig/ybot/rest_ybot.json): bone -> parent (no "mixamorig:")
local YBOT_BONES: { [string]: string } = {
	Hips = "BoneRoot", Spine = "Hips", Spine1 = "Spine", Spine2 = "Spine1", Neck = "Spine2", Head = "Neck",
	LeftUpLeg = "Hips", LeftLeg = "LeftUpLeg", LeftFoot = "LeftLeg", LeftToeBase = "LeftFoot",
	RightUpLeg = "Hips", RightLeg = "RightUpLeg", RightFoot = "RightLeg", RightToeBase = "RightFoot",
	LeftShoulder = "Spine2", LeftArm = "LeftShoulder", LeftForeArm = "LeftArm", LeftHand = "LeftForeArm",
	RightShoulder = "Spine2", RightArm = "RightShoulder", RightForeArm = "RightArm", RightHand = "RightForeArm",
}
for _, side in { "Left", "Right" } do
	for _, finger in { "Index", "Middle", "Pinky", "Ring", "Thumb" } do
		YBOT_BONES[side .. "Hand" .. finger .. "1"] = side .. "Hand"
		YBOT_BONES[side .. "Hand" .. finger .. "2"] = side .. "Hand" .. finger .. "1"
		YBOT_BONES[side .. "Hand" .. finger .. "3"] = side .. "Hand" .. finger .. "2"
	end
end
Extra.YBOT_BONES = YBOT_BONES -- 52

local R15_MOTORS = {
	"Root", "Waist", "Neck", "LeftShoulder", "LeftElbow", "LeftWrist", "RightShoulder", "RightElbow", "RightWrist",
	"LeftHip", "LeftKnee", "LeftAnkle", "RightHip", "RightKnee", "RightAnkle",
}

local function defaultRig(): Instance?
	local node: Instance? = ReplicatedStorage
	for _, name in Extra.YBOT_PATH do
		node = node and node:FindFirstChild(name)
	end
	return node
end

-- rigCheck(rig?, { expectedHeight = 6.09 }?) -> { ok, problems, warnings, stats }
function Extra.rigCheck(rig: Instance?, opts: { [string]: any }?)
	local o = opts or {}
	local problems, warnings = {}, {}
	local function problem(text: string)
		table.insert(problems, text)
	end
	local function warning(text: string)
		table.insert(warnings, text)
	end
	local target = rig or defaultRig()
	if not target then
		return { ok = false, problems = { "rig not found: ReplicatedStorage.CharacterRig.BNWFighterYBot (pass the rig)" }, warnings = {}, stats = {} }
	end
	local stats: { [string]: any } = { path = fullName(target), className = target.ClassName }
	if not target:IsA("Model") then
		problem("the rig is a " .. target.ClassName .. ", not a Model")
		return { ok = false, problems = problems, warnings = warnings, stats = stats }
	end
	local model = target :: Model

	-- Humanoid / Animator / HumanoidRootPart / PrimaryPart
	local humanoids = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Humanoid") then
			table.insert(humanoids, d)
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if #humanoids == 0 then
		problem("no Humanoid")
	elseif #humanoids > 1 then
		problem(#humanoids .. " Humanoids (expected 1)")
	end
	if humanoid then
		stats.hipHeight = round(humanoid.HipHeight)
		stats.rigType = humanoid.RigType.Name
		if not humanoid:FindFirstChildOfClass("Animator") then
			problem("Humanoid has no Animator")
		end
	elseif #humanoids == 1 then
		problem("the Humanoid is not a direct child of the rig")
	end
	local hrp = model:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
		problem("no HumanoidRootPart (BasePart)")
		hrp = nil
	end
	if model.PrimaryPart == nil then
		problem("PrimaryPart is not set")
	elseif hrp and model.PrimaryPart ~= hrp then
		problem("PrimaryPart is " .. model.PrimaryPart.Name .. ", expected HumanoidRootPart")
	end
	if hrp then
		local part = hrp :: BasePart
		stats.hrpSize = vec(part.Size)
		stats.hrpAnchored = part.Anchored
		stats.hrpCollisionGroup = part.CollisionGroup
		if part.Anchored then
			warning("HumanoidRootPart is anchored (fine for a test dummy, wrong for the player template)")
		end
		if part.CollisionGroup ~= "BNWFighter" then
			warning("HumanoidRootPart CollisionGroup is '" .. part.CollisionGroup .. "' (BNW fighters use 'BNWFighter')")
		end
		if (part.Size - Vector3.new(2, 5.8, 1.2)).Magnitude > 0.05 then
			warning("HumanoidRootPart size " .. table.concat(vec(part.Size), " x ") .. " (BNW rig: 2 x 5.8 x 1.2)")
		end
	end

	-- RigKind
	local kind = model:GetAttribute("RigKind")
	stats.rigKind = kind
	if kind == nil then
		warning("no RigKind attribute (the game sets RigKind = \"YBot\" on the built character; the template may lack it)")
	elseif kind ~= "YBot" and kind ~= "R15" then
		problem("RigKind is '" .. tostring(kind) .. "' (expected \"YBot\")")
	end

	-- skeleton: bones (Y Bot) or Motor6D (R15)
	local bones, motors = {}, {}
	local boneCount, motorCount = 0, 0
	for _, d in model:GetDescendants() do
		if d:IsA("Bone") then
			boneCount += 1
			local short = string.gsub(d.Name, "^mixamorig:", "")
			bones[short] = bones[short] or {}
			table.insert(bones[short], d)
		elseif d:IsA("Motor6D") then
			motorCount += 1
			motors[d.Name] = (motors[d.Name] or 0) + 1
		end
	end
	stats.bones = boneCount
	stats.motor6Ds = motorCount
	local useBones = kind == "YBot" or (kind == nil and boneCount > 0)
	stats.skeleton = if useBones then "bones (mixamorig)" else "Motor6D (R15)"
	if useBones then
		local missing, wrongParent, duplicated = {}, {}, {}
		local expectedCount = 0
		for name, parentName in YBOT_BONES do
			expectedCount += 1
			local found = bones[name]
			if not found then
				table.insert(missing, name)
			else
				if #found > 1 then
					table.insert(duplicated, name .. " x" .. #found)
				end
				local p = found[1].Parent
				local pName = if p then string.gsub(p.Name, "^mixamorig:", "") else "nil"
				if pName ~= parentName then
					table.insert(wrongParent, name .. " under " .. pName .. " (expected " .. parentName .. ")")
				end
				if not string.match(found[1].Name, "^mixamorig:") then
					warning("bone " .. found[1].Name .. " lacks the 'mixamorig:' prefix (BoneCombat / clips use mixamorig names)")
				end
			end
		end
		local extra = {}
		for name in bones do
			if not YBOT_BONES[name] then
				table.insert(extra, name)
			end
		end
		table.sort(missing)
		table.sort(wrongParent)
		table.sort(duplicated)
		table.sort(extra)
		stats.expectedBones = expectedCount
		stats.missingBones = missing
		stats.extraBones = extra
		if #missing > 0 then
			problem(#missing .. " of " .. expectedCount .. " mixamorig bones missing: " .. table.concat(missing, ", "))
		end
		if #duplicated > 0 then
			problem("duplicated bones: " .. table.concat(duplicated, ", "))
		end
		if #wrongParent > 0 then
			problem("bones under the wrong parent: " .. table.concat(wrongParent, "; "))
		end
		if #extra > 0 then
			warning(#extra .. " extra bones (end bones are normally dropped by the importer): " .. table.concat(extra, ", "))
		end
		local boneRoot = model:FindFirstChild("BoneRoot")
		if not boneRoot or not boneRoot:IsA("BasePart") then
			problem("no BoneRoot part (the bones' root part)")
		end
		if motorCount > 0 then
			warning(motorCount .. " Motor6D in a bone rig (the Y Bot template has none)")
		end
		if hrp and not hrp:FindFirstChild("BoneRootWeld") and not (boneRoot and boneRoot:FindFirstChild("BoneRootWeld")) then
			warning("no BoneRootWeld (HumanoidRootPart <-> BoneRoot)")
		end
		for _, meshName in { "Alpha_Surface", "Alpha_Joints" } do
			if not model:FindFirstChild(meshName, true) then
				warning("mesh " .. meshName .. " not found")
			end
		end
	else
		local missing, duplicated = {}, {}
		for _, name in R15_MOTORS do
			if not motors[name] then
				table.insert(missing, name)
			elseif motors[name] > 1 then
				table.insert(duplicated, name .. " x" .. motors[name])
			end
		end
		stats.missingMotors = missing
		if #missing > 0 then
			problem(#missing .. " R15 Motor6D missing: " .. table.concat(missing, ", "))
		end
		if #duplicated > 0 then
			problem("duplicated Motor6D: " .. table.concat(duplicated, ", "))
		end
	end

	-- parts / size / anchoring
	local meshParts, parts, anchored = 0, 0, 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			if d:IsA("MeshPart") then
				meshParts += 1
			end
			if d.Anchored then
				anchored += 1
			end
		end
	end
	stats.parts = parts
	stats.meshParts = meshParts
	stats.anchoredParts = anchored
	if meshParts == 0 then
		problem("no MeshPart")
	end
	local _, size = model:GetBoundingBox()
	stats.size = vec(size)
	stats.heightStuds = round(size.Y)
	local expectedHeight = o.expectedHeight or 6.09
	if size.Y < expectedHeight * 0.7 or size.Y > expectedHeight * 1.4 then
		problem(string.format("height %.2f studs (expected about %.2f): wrong scale?", size.Y, expectedHeight))
	end
	local okScale, scale = pcall(model.GetScale, model)
	if okScale then
		stats.modelScale = round(scale)
	end

	-- scripts inside the rig
	local unsigned = {}
	local scripts = 0
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			scripts += 1
			local okSrc, src = pcall(function()
				return (d :: any).Source
			end)
			if okSrc and type(src) == "string" and not Bnw.hasSignature(src) then
				table.insert(unsigned, fullName(d))
			end
		end
	end
	stats.scripts = scripts
	if #unsigned > 0 then
		problem(#unsigned .. " script(s) in the rig without the signature line: " .. table.concat(unsigned, ", "))
	end
	if scripts > 0 then
		warning(scripts .. " script(s) inside the rig template (the BNW template has none)")
	end

	return { ok = #problems == 0, problems = problems, warnings = warnings, stats = stats }
end

-- Signature audit ----------------------------------------------------------------------------------

-- signatureAudit(roots) -> ({ { path, className } }, { scripts, signed, unsigned, unreadable })
function Extra.signatureAudit(roots: { Instance })
	local out = {}
	local stats = { scripts = 0, signed = 0, unsigned = 0, unreadable = 0 }
	Bnw.walk(roots, function(d)
		if d:IsA("LuaSourceContainer") then
			stats.scripts += 1
			local ok, src = pcall(function()
				return (d :: any).Source
			end)
			if not ok or type(src) ~= "string" then
				stats.unreadable += 1
			elseif Bnw.hasSignature(src) then
				stats.signed += 1
			else
				stats.unsigned += 1
				table.insert(out, { path = fullName(d), className = d.ClassName })
			end
		end
	end)
	table.sort(out, function(a, b)
		return a.path < b.path
	end)
	return out, stats
end

return Extra
