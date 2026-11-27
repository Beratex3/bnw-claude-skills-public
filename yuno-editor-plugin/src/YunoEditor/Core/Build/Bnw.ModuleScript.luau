-- Scripted By 13xBlister Discord Acc:Berqt1
-- BNW tools of the Yuno Editor (no UI here): Security Scan, Signature Stamper, Model Cleaner, NPC Appearance
-- Transfer, Ground / Paving helper, Place Audit and the Migration Helper (asset inventory, id map apply,
-- GameIds / MenuConfig check). The sections in Sections/ and the API (Core/Build/Api) call these.
-- Functions that change the place do NOT record undo themselves: callers wrap them in Util.record (one undo step).
--
--   Bnw.SIGNATURE / Bnw.hasSignature(source) / Bnw.stampSource(source) -> (newSource, changed)
--   Bnw.roots(scope)                     "selection" | "place" | { Instance } -> roots to walk
--   Bnw.securityScan(roots) -> (results, stats)    results = { { instance, path, className, severity, reasons, isScript } }
--   Bnw.deleteFlagged(results, minSeverity) -> count            (scripts only)
--   Bnw.stampSignatures(roots) -> (stamped, alreadyOk)
--   Bnw.cleanModels(roots, opts) -> stats
--   Bnw.transferAppearance(source, target, opts) -> stats
--   Bnw.applyPaving(parts, opts) -> (count, variantName?) / Bnw.matchTop(roots, ref) / Bnw.matchThickness(parts, ref)
--   Bnw.snapFlush(roots, ref, face) -> count
--   Bnw.audit(opts) -> report / Bnw.anchorList(list) / Bnw.destroyList(list)
--   Bnw.inventory(opts) -> (inventory table, json, csv)
--   Bnw.parseMapJson(text) -> spec / Bnw.applyMap(spec, opts) -> report (opts.dryRun)
--   Bnw.parseConfig(source) -> entries / Bnw.checkIds(spec?) -> report / Bnw.setKeys(module, sets, dryRun) -> rows
--   Bnw.post(url, path, body) / Bnw.get(url, path)       local helper server (tools/migrate/migrate_to_group.py serve)

local HttpService = game:GetService("HttpService")
local InsertService = game:GetService("InsertService")
local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ScriptEditorService = game:GetService("ScriptEditorService")
local Selection = game:GetService("Selection")
local Workspace = game:GetService("Workspace")

local Util = require(script.Parent:WaitForChild("Util"))

local Bnw = {}

Bnw.SIGNATURE = "-- Scripted By 13xBlister Discord Acc:Berqt1"
Bnw.DEFAULT_SERVER = "http://127.0.0.1:34874"
Bnw.DEFAULT_OLD_IDS = { "10775520977", "104255633318157", "117083627063274" } -- old user-owned universe / Menu / Tokyo

Bnw.SERVICES = {
	"Workspace", "ReplicatedStorage", "ReplicatedFirst", "ServerStorage", "ServerScriptService", "StarterGui",
	"StarterPack", "StarterPlayer", "Lighting", "SoundService", "Teams", "TextChatService", "MaterialService",
	"Chat", "LocalizationService",
}

local RANK = { low = 1, medium = 2, high = 3 }
Bnw.RANK = RANK

-- Helpers ------------------------------------------------------------------------------------------

local function services(includeWorkspace: boolean?): { Instance }
	local out = {}
	for _, name in Bnw.SERVICES do
		if name == "Workspace" and includeWorkspace == false then
			continue
		end
		local ok, svc = pcall(function()
			return game:FindService(name)
		end)
		if ok and svc then
			table.insert(out, svc)
		end
	end
	return out
end
Bnw.services = services

function Bnw.roots(scope: any): { Instance }
	if type(scope) == "table" then
		return scope
	elseif typeof(scope) == "Instance" then
		return { scope }
	elseif scope == "place" then
		return services()
	end
	local sel = Selection:Get()
	assert(#sel > 0, "select something first (or use the whole place)")
	return sel
end

-- Calls fn(inst) for every root and its descendants; yields now and then so Studio stays responsive.
local function walk(roots: { Instance }, fn: (Instance) -> ())
	local n = 0
	for _, root in roots do
		fn(root)
		local ok, list = pcall(root.GetDescendants, root)
		if ok then
			for _, d in list do
				fn(d)
				n += 1
				if n % 4000 == 0 then
					task.wait()
				end
			end
		end
	end
end
Bnw.walk = walk

local function source(s: Instance): string?
	local ok, value = pcall(function()
		return (s :: any).Source
	end)
	return if ok and type(value) == "string" then value else nil
end

local function setSource(s: Instance, value: string)
	local ok = pcall(function()
		ScriptEditorService:UpdateSourceAsync(s :: any, function()
			return value
		end)
	end)
	if not ok then
		(s :: any).Source = value
	end
end
Bnw.setSource = setSource

local function fullName(inst: Instance): string
	local ok, name = pcall(inst.GetFullName, inst)
	return if ok then name else inst.Name
end

-- Signature ----------------------------------------------------------------------------------------

local function trimLine(line: string): string
	return (string.gsub(string.gsub(line, "\r$", ""), "%s+$", ""))
end

local function firstCodeLine(lines: { string }): number
	local i = 1
	while i <= #lines and string.match(lines[i], "^%s*%-%-!") do
		i += 1
	end
	return i
end

function Bnw.hasSignature(src: string): boolean
	local lines = string.split(src, "\n")
	return trimLine(lines[firstCodeLine(lines)] or "") == Bnw.SIGNATURE
end

function Bnw.stampSource(src: string): (string, boolean)
	if Bnw.hasSignature(src) then
		return src, false
	end
	local lines = string.split(src, "\n")
	-- a signature line somewhere near the top (wrong place) is moved, not duplicated
	for i = math.min(#lines, 12), 1, -1 do
		if trimLine(lines[i]) == Bnw.SIGNATURE then
			table.remove(lines, i)
		end
	end
	table.insert(lines, firstCodeLine(lines), Bnw.SIGNATURE)
	return table.concat(lines, "\n"), true
end

function Bnw.stampSignatures(roots: { Instance }): (number, number)
	local stamped, ok = 0, 0
	walk(roots, function(d)
		if d:IsA("LuaSourceContainer") then
			local src = source(d)
			if src then
				local new, changed = Bnw.stampSource(src)
				if changed then
					setSource(d, new)
					stamped += 1
				else
					ok += 1
				end
			end
		end
	end)
	return stamped, ok
end

-- Security scan ------------------------------------------------------------------------------------

local SCRIPT_RULES = {
	{ sev = "high", label = "require(<number>)", pats = { "require%s*%(%s*%d", "require%s*%(%s*0[xX]", "require%s*%(%s*tonumber", "require%s*%(%s*%(%s*%d", "require%s*%(%s*%-%s*%d" } },
	{ sev = "high", label = "obfuscated require", pats = { "%[%s*[\"']require[\"']%s*%]", "getfenv%s*%(%s*%d*%s*%)%s*%[", "rawget%s*%(%s*getfenv" } },
	{ sev = "medium", label = "require(call(...))", pats = { "require%s*%(%s*[%a_][%w_]*%s*%(" } },
	{ sev = "high", label = "loadstring", pats = { "loadstring" } },
	{ sev = "high", label = "getfenv / setfenv", pats = { "getfenv", "setfenv" } },
	{ sev = "high", label = "InsertService / LoadAsset", pats = { "InsertService", "LoadAsset" } },
	{ sev = "medium", label = "HttpService", pats = { "HttpService", "HttpGet", "HttpPost" } },
	{ sev = "medium", label = "MarketplaceService prompt", pats = { "Prompt%w*Purchase", "PromptGamePass", "PromptProduct", "PromptPremium", "PromptBundle" } },
	{ sev = "medium", label = "TeleportService", pats = { "TeleportService" } },
}

local HIDE_CLASSES = { "Decal", "DataModelMesh", "SurfaceAppearance", "Sound", "Light", "ValueBase", "Animation", "Clothing", "Attachment" }
local FAKE_GUI_WORDS = { "recover", "verification", "verify", "studio disconnected", "disconnected from studio", "reconnect to studio", "enter your password", "roblosecurity", "cookie" }

local function obfuscation(src: string): string?
	local _, chars = string.gsub(src, "string%.char", "")
	local _, escapes = string.gsub(src, "\\%d%d?%d?", "")
	local _, hex = string.gsub(src, "\\x%x%x", "")
	local _, rev = string.gsub(src, "string%.reverse", "")
	if chars >= 3 or escapes + hex >= 40 or rev > 0 then
		return string.format("obfuscation (string.char x%d, escapes x%d%s)", chars, escapes + hex, if rev > 0 then ", string.reverse" else "")
	end
	for line in string.gmatch(src, "[^\n]+") do
		if #line > 3000 then
			return "obfuscation (a " .. #line .. "-character line)"
		end
	end
	return nil
end

function Bnw.securityScan(roots: { Instance }, opts: { [string]: any }?)
	local o = opts or {}
	local checkSignature = o.signature ~= false
	local results = {}
	local byInst: { [Instance]: any } = {}
	local stats = { scanned = 0, scripts = 0, high = 0, medium = 0, low = 0 }
	local function flag(inst: Instance, sev: string, reason: string)
		local e = byInst[inst]
		if not e then
			e = { instance = inst, path = fullName(inst), className = inst.ClassName, severity = sev, reasons = {}, isScript = inst:IsA("LuaSourceContainer") }
			byInst[inst] = e
			table.insert(results, e)
		end
		if RANK[sev] > RANK[e.severity] then
			e.severity = sev
		end
		if not table.find(e.reasons, reason) then
			table.insert(e.reasons, reason)
		end
	end
	walk(roots, function(d)
		stats.scanned += 1
		if d:IsA("LuaSourceContainer") then
			stats.scripts += 1
			local src = source(d)
			if src then
				if checkSignature and not Bnw.hasSignature(src) then
					flag(d, "low", "no signature line")
				end
				for _, rule in SCRIPT_RULES do
					for _, pat in rule.pats do
						if string.find(src, pat) then
							flag(d, rule.sev, rule.label)
							break
						end
					end
				end
				local obf = obfuscation(src)
				if obf then
					flag(d, "medium", obf)
				end
			end
			local parent = d.Parent
			if parent then
				for _, cls in HIDE_CLASSES do
					if parent:IsA(cls) then
						flag(d, "high", "hidden under a " .. parent.ClassName)
						break
					end
				end
			end
		elseif d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
			local ok, text = pcall(function()
				return string.lower((d :: any).Text)
			end)
			if ok and text ~= "" then
				for _, word in FAKE_GUI_WORDS do
					if string.find(text, word, 1, true) then
						flag(d, "high", "fake Studio GUI text: \"" .. word .. "\"")
						break
					end
				end
			end
		elseif d:IsA("PackageLink") then
			flag(d, "medium", "PackageLink (auto-updating package)")
		end
	end)
	table.sort(results, function(a, b)
		if a.severity ~= b.severity then
			return RANK[a.severity] > RANK[b.severity]
		end
		return a.path < b.path
	end)
	for _, e in results do
		stats[e.severity] += 1
	end
	return results, stats
end

function Bnw.deleteFlagged(results: { any }, minSeverity: string?): number
	local min = RANK[minSeverity or "high"] or 3
	local count = 0
	for _, e in results do
		local inst = e.instance
		if e.isScript and RANK[e.severity] >= min and inst and inst.Parent then
			-- a script flagged ONLY for the missing signature is never deleted
			local onlySignature = #e.reasons == 1 and e.reasons[1] == "no signature line"
			if not onlySignature then
				inst:Destroy()
				count += 1
			end
		end
	end
	return count
end

-- Model cleaner ------------------------------------------------------------------------------------

Bnw.CLEAN_DEFAULTS = {
	scripts = true,
	remotes = true,
	guis = true,
	sounds = true,
	prompts = true,
	anchor = true,
	decor = false, -- CanCollide / CanTouch / CanQuery off
	shadows = true, -- CastShadow off for small parts
	shadowSize = 2, -- "small" = largest side under this many studs
	fidelity = "Box", -- "Keep" | "Box" | "Hull" (MeshParts / unions)
}

local REMOTE_CLASSES = { "RemoteEvent", "RemoteFunction", "UnreliableRemoteEvent", "BindableEvent", "BindableFunction" }
local PROMPT_CLASSES = { "ProximityPrompt", "ClickDetector", "DragDetector", "Dialog" }

local function isAny(inst: Instance, classes: { string }): boolean
	for _, cls in classes do
		if inst:IsA(cls) then
			return true
		end
	end
	return false
end

function Bnw.cleanModels(roots: { Instance }, opts: { [string]: any }?)
	local o = table.clone(Bnw.CLEAN_DEFAULTS)
	for k, v in opts or {} do
		o[k] = v
	end
	local stats = { removed = 0, scripts = 0, remotes = 0, guis = 0, sounds = 0, prompts = 0, parts = 0, anchored = 0, decor = 0, shadows = 0, fidelity = 0 }
	local doomed = {}
	local parts = {}
	walk(roots, function(d)
		if o.scripts and d:IsA("LuaSourceContainer") then
			table.insert(doomed, d)
			stats.scripts += 1
		elseif o.remotes and isAny(d, REMOTE_CLASSES) then
			table.insert(doomed, d)
			stats.remotes += 1
		elseif o.guis and d:IsA("LayerCollector") then
			table.insert(doomed, d)
			stats.guis += 1
		elseif o.sounds and d:IsA("Sound") then
			table.insert(doomed, d)
			stats.sounds += 1
		elseif o.prompts and isAny(d, PROMPT_CLASSES) then
			table.insert(doomed, d)
			stats.prompts += 1
		elseif d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end)
	for _, d in doomed do
		if d.Parent or table.find(roots, d) then
			pcall(d.Destroy, d)
			stats.removed += 1
		end
	end
	local fidelity = if o.fidelity and o.fidelity ~= "Keep" then (Enum.CollisionFidelity :: any)[o.fidelity] else nil
	for _, p in parts do
		if not p.Parent then
			continue
		end
		stats.parts += 1
		if o.anchor and not p.Anchored then
			p.Anchored = true
			stats.anchored += 1
		end
		if o.decor then
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			stats.decor += 1
		end
		if o.shadows and p.CastShadow then
			local s = p.Size
			if math.max(s.X, s.Y, s.Z) < (o.shadowSize or 2) then
				p.CastShadow = false
				stats.shadows += 1
			end
		end
		if fidelity and (p:IsA("MeshPart") or p:IsA("PartOperation")) then
			if pcall(function()
				(p :: any).CollisionFidelity = fidelity
			end) then
				stats.fidelity += 1
			end
		end
	end
	return stats
end

-- NPC appearance transfer --------------------------------------------------------------------------

local LIMBS = {
	"Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg", "UpperTorso", "LowerTorso", "LeftUpperArm",
	"LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg",
	"LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
}

local function charAttachment(model: Instance, name: string): Attachment?
	for _, d in model:GetDescendants() do
		if d:IsA("Attachment") and d.Name == name and d.Parent and d.Parent:IsA("BasePart") and not d:FindFirstAncestorWhichIsA("Accoutrement") then
			return d
		end
	end
	return nil
end

local function attachAccessory(acc: Instance, model: Instance, srcHead: BasePart?, tgtHead: BasePart?): boolean
	local handle = acc:FindFirstChild("Handle")
	if not (handle and handle:IsA("BasePart")) then
		return false
	end
	for _, j in handle:GetChildren() do
		if j:IsA("JointInstance") or j:IsA("WeldConstraint") then
			j:Destroy()
		end
	end
	handle.CanCollide = false
	handle.Massless = true
	handle.Anchored = false
	for _, a in handle:GetChildren() do
		if a:IsA("Attachment") then
			local target = charAttachment(model, a.Name)
			if target then
				local part = target.Parent :: BasePart
				handle.CFrame = target.WorldCFrame * a.CFrame:Inverse()
				local weld = Instance.new("Weld")
				weld.Name = "AccessoryWeld"
				weld.Part0 = handle
				weld.Part1 = part
				weld.C0 = a.CFrame
				weld.C1 = target.CFrame
				weld.Parent = handle
				return true
			end
		end
	end
	if srcHead and tgtHead then
		-- no matching attachment: keep the offset it had on the source head
		local rel = srcHead.CFrame:ToObjectSpace(handle.CFrame)
		handle.CFrame = tgtHead.CFrame * rel
		local weld = Instance.new("Weld")
		weld.Name = "AccessoryWeld"
		weld.Part0 = handle
		weld.Part1 = tgtHead
		weld.C0 = CFrame.new()
		weld.C1 = tgtHead.CFrame:ToObjectSpace(handle.CFrame)
		weld.Parent = handle
		return true
	end
	return false
end

local function headOf(model: Instance): BasePart?
	local h = model:FindFirstChild("Head")
	return if h and h:IsA("BasePart") then h else nil
end

local function faceOf(head: BasePart?): Decal?
	if not head then
		return nil
	end
	local f = head:FindFirstChild("face")
	if f and f:IsA("Decal") then
		return f
	end
	for _, d in head:GetChildren() do
		if d:IsA("Decal") and d.Face == Enum.NormalId.Front then
			return d
		end
	end
	return nil
end

Bnw.TRANSFER_DEFAULTS = { clothes = true, face = true, bodyColors = true, accessories = true, replace = true }

function Bnw.transferAppearance(src: Instance, tgt: Instance, opts: { [string]: any }?)
	assert(src and tgt and src ~= tgt, "select two different models (source first, then target)")
	assert(not src:IsAncestorOf(tgt) and not tgt:IsAncestorOf(src), "the models must not be inside each other")
	local o = table.clone(Bnw.TRANSFER_DEFAULTS)
	for k, v in opts or {} do
		o[k] = v
	end
	local stats = { clothes = 0, face = 0, bodyColors = 0, accessories = 0, accessoriesLoose = 0, notes = {} }
	if o.clothes then
		for _, cls in { "Shirt", "Pants", "ShirtGraphic" } do
			local s = src:FindFirstChildOfClass(cls)
			local t = tgt:FindFirstChildOfClass(cls)
			if s then
				if t then
					t:Destroy()
				end
				s:Clone().Parent = tgt
				stats.clothes += 1
			elseif t and o.replace then
				t:Destroy()
			end
		end
	end
	if o.bodyColors then
		local s = src:FindFirstChildOfClass("BodyColors")
		local t = tgt:FindFirstChildOfClass("BodyColors")
		if s then
			if t then
				t:Destroy()
			end
			s:Clone().Parent = tgt
			stats.bodyColors += 1
		end
		-- the limb part colours too (rigs without BodyColors, or BodyColors that only apply in play)
		for _, name in LIMBS do
			local a, b = src:FindFirstChild(name), tgt:FindFirstChild(name)
			if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
				b.Color = a.Color
				stats.bodyColors += 1
			end
		end
	end
	local srcHead, tgtHead = headOf(src), headOf(tgt)
	if o.face then
		local s, t = faceOf(srcHead), faceOf(tgtHead)
		if s and tgtHead then
			if t then
				t:Destroy()
			end
			local c = s:Clone()
			c.Parent = tgtHead
			stats.face += 1
		elseif not s then
			table.insert(stats.notes, if srcHead and srcHead:FindFirstChildWhichIsA("FaceControls", true) then "source has a dynamic head (face is part of the head mesh, not copied)" else "source has no face decal")
		end
	end
	if o.accessories then
		if o.replace then
			for _, c in tgt:GetChildren() do
				if c:IsA("Accoutrement") then
					c:Destroy()
				end
			end
		end
		for _, c in src:GetChildren() do
			if c:IsA("Accoutrement") then
				local copy = c:Clone()
				copy.Parent = tgt
				if attachAccessory(copy, tgt, srcHead, tgtHead) then
					stats.accessories += 1
				else
					stats.accessoriesLoose += 1
				end
			end
		end
	end
	return stats
end

-- Ground / paving ----------------------------------------------------------------------------------

function Bnw.findVariant(name: string?): MaterialVariant?
	if not name or name == "" then
		return nil
	end
	local v = MaterialService:FindFirstChild(name, true)
	return if v and v:IsA("MaterialVariant") then v else nil
end

function Bnw.applyPaving(parts: { BasePart }, opts: { [string]: any }?): (number, string?)
	local o = opts or {}
	local variant = Bnw.findVariant(o.variant or "BNW_SidewalkPaver")
	local fallback = (Enum.Material :: any)[o.fallback or "Pavement"] or Enum.Material.Pavement
	for _, p in parts do
		if variant then
			p.Material = variant.BaseMaterial
			p.MaterialVariant = variant.Name
		else
			p.Material = fallback
			p.MaterialVariant = ""
		end
		if typeof(o.color) == "Color3" then
			p.Color = o.color
		end
	end
	return #parts, if variant then variant.Name else nil
end

-- center and half extent of a part / model along a world direction
local function extent(inst: Instance, dir: Vector3): (Vector3, number)
	local cf, size
	if inst:IsA("BasePart") then
		cf, size = inst.CFrame, inst.Size
	elseif inst:IsA("Model") then
		cf, size = inst:GetBoundingBox()
	else
		error(inst:GetFullName() .. " is not a part or model", 0)
	end
	local half = 0.5 * (math.abs(cf.RightVector:Dot(dir)) * size.X + math.abs(cf.UpVector:Dot(dir)) * size.Y + math.abs(cf.LookVector:Dot(dir)) * size.Z)
	return cf.Position, half
end
Bnw.extent = extent

local function shift(inst: Instance, delta: Vector3)
	if delta.Magnitude < 1e-6 then
		return
	end
	if inst:IsA("BasePart") then
		inst.CFrame += delta
	elseif inst:IsA("PVInstance") then
		(inst :: any):PivotTo((inst :: any):GetPivot() + delta)
	end
end

function Bnw.matchTop(roots: { Instance }, ref: BasePart): number
	local rc, rh = extent(ref, Vector3.yAxis)
	local top = rc.Y + rh
	local n = 0
	for _, r in roots do
		if r ~= ref and (r:IsA("BasePart") or r:IsA("Model")) then
			local c, h = extent(r, Vector3.yAxis)
			shift(r, Vector3.new(0, top - (c.Y + h), 0))
			n += 1
		end
	end
	return n
end

-- Same thickness (world Y) as the reference, top surface stays where it is. Upright parts only.
function Bnw.matchThickness(parts: { BasePart }, ref: BasePart): (number, number)
	local _, rh = extent(ref, Vector3.yAxis)
	local thick = rh * 2
	local n, skipped = 0, 0
	for _, p in parts do
		if p == ref then
			continue
		end
		if math.abs(p.CFrame.UpVector.Y) < 0.99 then
			skipped += 1
			continue
		end
		local c, h = extent(p, Vector3.yAxis)
		local top = c.Y + h
		p.Size = Vector3.new(p.Size.X, thick, p.Size.Z)
		local c2, h2 = extent(p, Vector3.yAxis)
		p.CFrame += Vector3.new(0, top - (c2.Y + h2), 0)
		n += 1
	end
	return n, skipped
end

-- Puts every root flush on the given face of ref (default Top): touching, not overlapping.
function Bnw.snapFlush(roots: { Instance }, ref: BasePart, face: any): number
	local normalId = Util.normalId(face or "Top")
	local n = Util.faceNormal(ref.CFrame, normalId)
	local rc, rh = extent(ref, n)
	local plane = rc + n * rh
	local count = 0
	for _, r in roots do
		if r ~= ref and (r:IsA("BasePart") or r:IsA("Model")) then
			local c, h = extent(r, n)
			local d = (c - plane):Dot(n)
			shift(r, n * (h - d))
			count += 1
		end
	end
	return count
end

-- Place audit --------------------------------------------------------------------------------------

local BACKUP_PATTERNS = { "^backup", "backup_", "_backup", "^temp_", "^temp$", "^tmp", "_old$", "^old_", "_bak$", "%.bak$", "%(old%)", "^copy of " }

local function looksLikeBackup(name: string): boolean
	local lower = string.lower(name)
	for _, pat in BACKUP_PATTERNS do
		if string.find(lower, pat) then
			return true
		end
	end
	return false
end

local function inHumanoidModel(inst: Instance): boolean
	local model = inst:FindFirstAncestorWhichIsA("Model")
	while model do
		if model:FindFirstChildOfClass("Humanoid") or model:FindFirstChildOfClass("AnimationController") then
			return true
		end
		model = model:FindFirstAncestorWhichIsA("Model")
	end
	return false
end

local function r(v: number, step: number): string
	return tostring(math.round(v / step))
end

function Bnw.audit(opts: { [string]: any }?)
	local o = opts or {}
	local minY = o.minY or -50
	local report = { services = {}, emptyFolders = {}, unanchored = {}, backups = {}, duplicates = {}, belowY = {}, minY = minY }
	for _, svc in services() do
		local ok, list = pcall(svc.GetDescendants, svc)
		local entry = { name = svc.Name, count = if ok then #list else 0, children = {} }
		for _, child in svc:GetChildren() do
			local okc, sub = pcall(child.GetDescendants, child)
			table.insert(entry.children, { name = child.Name, className = child.ClassName, count = 1 + (if okc then #sub else 0), instance = child })
		end
		table.sort(entry.children, function(a, b)
			return a.count > b.count
		end)
		table.insert(report.services, entry)
		task.wait()
	end
	table.sort(report.services, function(a, b)
		return a.count > b.count
	end)
	local seen: { [string]: BasePart } = {}
	walk(services(), function(d)
		if d:IsA("Folder") and #d:GetChildren() == 0 then
			table.insert(report.emptyFolders, d)
		end
		if (d:IsA("Folder") or d:IsA("Model")) and d.Parent ~= game and looksLikeBackup(d.Name) then
			table.insert(report.backups, d)
		end
		if d:IsA("BasePart") and not d:IsA("Terrain") and d:IsDescendantOf(Workspace) then
			if not d.Anchored and not inHumanoidModel(d) and not d:FindFirstAncestorWhichIsA("Accoutrement") then
				table.insert(report.unanchored, d)
			end
			if d.Position.Y < minY then
				table.insert(report.belowY, d)
			end
			local cf, s = d.CFrame, d.Size
			local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
			local key = table.concat({
				d.ClassName, r(x, 0.01), r(y, 0.01), r(z, 0.01), r(r00, 0.001), r(r01, 0.001), r(r02, 0.001), r(r10, 0.001),
				r(r11, 0.001), r(r12, 0.001), r(r20, 0.001), r(r21, 0.001), r(r22, 0.001), r(s.X, 0.01), r(s.Y, 0.01), r(s.Z, 0.01),
			}, "|")
			if seen[key] then
				table.insert(report.duplicates, d)
			else
				seen[key] = d
			end
		end
	end)
	return report
end

function Bnw.anchorList(list: { Instance }): number
	local n = 0
	for _, p in list do
		if p.Parent and p:IsA("BasePart") and not p.Anchored then
			p.Anchored = true
			n += 1
		end
	end
	return n
end

function Bnw.destroyList(list: { Instance }): number
	local n = 0
	for _, inst in list do
		if inst.Parent then
			inst:Destroy()
			n += 1
		end
	end
	return n
end

-- Migration: inventory -----------------------------------------------------------------------------

Bnw.ASSET_PROPS = {
	{ "Animation", { "AnimationId" } },
	{ "Sound", { "SoundId" } },
	{ "Decal", { "Texture" } }, -- Texture too
	{ "ImageLabel", { "Image" } },
	{ "ImageButton", { "Image", "HoverImage", "PressedImage" } },
	{ "ImageHandleAdornment", { "Image" } },
	{ "Shirt", { "ShirtTemplate" } },
	{ "Pants", { "PantsTemplate" } },
	{ "ShirtGraphic", { "Graphic" } },
	{ "MeshPart", { "MeshId", "TextureID" } },
	{ "FileMesh", { "MeshId", "TextureId" } },
	{ "SurfaceAppearance", { "ColorMap", "MetalnessMap", "NormalMap", "RoughnessMap" } },
	{ "MaterialVariant", { "ColorMap", "MetalnessMap", "NormalMap", "RoughnessMap" } },
	{ "Sky", { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp", "SunTextureId", "MoonTextureId" } },
	{ "ParticleEmitter", { "Texture" } },
	{ "Beam", { "Texture" } },
	{ "Trail", { "Texture" } },
	{ "Tool", { "TextureId" } },
	{ "VideoFrame", { "Video" } },
}

local function propsOf(inst: Instance): { string }?
	local out
	for _, spec in Bnw.ASSET_PROPS do
		if inst:IsA(spec[1]) then
			out = out or {}
			for _, p in spec[2] do
				if not table.find(out, p) then
					table.insert(out, p)
				end
			end
		end
	end
	return out
end
Bnw.propsOf = propsOf

local function readProp(inst: Instance, prop: string): string?
	local ok, value = pcall(function()
		return (inst :: any)[prop]
	end)
	if not ok or value == nil then
		return nil
	end
	local s = tostring(value)
	return if s ~= "" then s else nil
end

-- asset ids in a property value: rbxassetid://123, ...?id=123, or a bare number
local function idsInValue(s: string): { string }
	local out = {}
	for id in string.gmatch(s, "rbxassetid://(%d+)") do
		table.insert(out, id)
	end
	for id in string.gmatch(s, "[?&][iI][dD]=(%d+)") do
		table.insert(out, id)
	end
	local bare = string.match(s, "^%s*(%d+)%s*$")
	if bare then
		table.insert(out, bare)
	end
	return out
end
-- ids in free text (scripts, StringValues, attributes): the explicit forms + bare 8+ digit numbers
local function idsInText(s: string): { [string]: string }
	local out = {}
	for id in string.gmatch(s, "rbxassetid://(%d+)") do
		out[id] = "asset"
	end
	for id in string.gmatch(s, "[?&][iI][dD]=(%d+)") do
		out[id] = "asset"
	end
	for id in string.gmatch(s, "%f[%d](%d%d%d%d%d%d%d%d+)%f[%D]") do
		out[id] = out[id] or "number"
	end
	return out
end

function Bnw.inventory(opts: { [string]: any }?)
	local o = opts or {}
	local roots = if o.roots then o.roots else services()
	local assets: { [string]: any } = {}
	local stats = { instances = 0, scripts = 0, ids = 0 }
	local MAX_USES = 25
	local function add(id: string, prop: string, where: string)
		local n = tonumber(id)
		if not n or n < 1000 then
			return
		end
		local e = assets[id]
		if not e then
			e = { props = {}, count = 0, uses = {} }
			assets[id] = e
			stats.ids += 1
		end
		e.count += 1
		if not table.find(e.props, prop) then
			table.insert(e.props, prop)
		end
		if #e.uses < MAX_USES then
			table.insert(e.uses, where)
		end
	end
	walk(roots, function(d)
		stats.instances += 1
		local props = propsOf(d)
		if props then
			for _, p in props do
				local v = readProp(d, p)
				if v then
					for _, id in idsInValue(v) do
						add(id, d.ClassName .. "." .. p, fullName(d) .. "." .. p)
					end
				end
			end
		end
		if d:IsA("LuaSourceContainer") then
			stats.scripts += 1
			local src = source(d)
			if src then
				for id, kind in idsInText(src) do
					add(id, if kind == "asset" then "Script(rbxassetid)" else "Script(number)", fullName(d))
				end
			end
		elseif d:IsA("StringValue") then
			for id in idsInText(d.Value) do
				add(id, "StringValue", fullName(d))
			end
		elseif d:IsA("IntValue") or d:IsA("NumberValue") then
			local v = (d :: any).Value
			if v >= 1e7 and v == math.floor(v) then
				add(string.format("%d", v), d.ClassName, fullName(d))
			end
		end
		local okA, attrs = pcall(d.GetAttributes, d)
		if okA then
			for name, v in attrs do
				if type(v) == "string" then
					for id in idsInText(v) do
						add(id, "Attribute", fullName(d) .. "@" .. name)
					end
				elseif type(v) == "number" and v >= 1e7 and v == math.floor(v) then
					add(string.format("%d", v), "Attribute", fullName(d) .. "@" .. name)
				end
			end
		end
	end)
	local inventory = {
		format = "yuno-asset-inventory/1",
		generated = os.date("!%Y-%m-%dT%H:%M:%SZ"),
		placeId = game.PlaceId,
		gameId = game.GameId,
		creatorType = tostring(game.CreatorType),
		creatorId = game.CreatorId,
		stats = stats,
		assets = assets,
	}
	local json = HttpService:JSONEncode(inventory)
	local ids = {}
	for id in assets do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		return assets[a].count > assets[b].count
	end)
	local rows = { "id,props,count,first_use" }
	for _, id in ids do
		local e = assets[id]
		table.insert(rows, string.format("%s,%s,%d,%s", id, table.concat(e.props, "|"), e.count, (string.gsub(e.uses[1] or "", ",", ";"))))
	end
	return inventory, json, table.concat(rows, "\n")
end

-- Migration: id map --------------------------------------------------------------------------------

local function digits(v: any): string?
	if type(v) == "number" then
		return string.format("%d", v)
	elseif type(v) == "string" then
		return string.match(v, "(%d+)")
	end
	return nil
end

-- Accepts { map = {old = new}, decals = {oldImage = newDecal}, set = { GameIds = {...}, MenuConfig = {...} }, old_ids = {...} }
-- or a flat { old = new } table.
function Bnw.parseMapJson(text: any)
	local data = text
	if type(text) == "string" then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, text)
		assert(ok and type(decoded) == "table", "not valid JSON (paste the idmap.json made by tools/migrate/migrate_to_group.py)")
		data = decoded
	end
	assert(type(data) == "table", "id map must be a JSON object")
	local spec = { map = {}, decals = {}, set = {}, oldIds = {}, count = 0 }
	local structured = data.map ~= nil or data.decals ~= nil or data.set ~= nil
	local map = if structured then (data.map or {}) else data
	for k, v in map do
		local a, b = digits(k), digits(v)
		if a and b and a ~= b then
			spec.map[a] = b
			spec.count += 1
		end
	end
	for k, v in data.decals or {} do
		local a, b = digits(k), digits(v)
		if a and b then
			spec.decals[a] = b
		end
	end
	if type(data.set) == "table" then
		spec.set = data.set
	end
	for _, v in data.old_ids or Bnw.DEFAULT_OLD_IDS do
		local d = digits(v)
		if d then
			spec.oldIds[d] = true
		end
	end
	return spec
end

local decalCache: { [string]: string } = {}
function Bnw.resolveDecal(decalId: string): string?
	if decalCache[decalId] then
		return decalCache[decalId]
	end
	local ok, model = pcall(InsertService.LoadAsset, InsertService, tonumber(decalId))
	if not ok or not model then
		return nil
	end
	local decal = model:FindFirstChildWhichIsA("Decal", true)
	local image = decal and string.match(decal.Texture, "(%d+)")
	model:Destroy()
	if image then
		decalCache[decalId] = image
	end
	return image
end

local function swapText(s: string, map: { [string]: string }): (string, number)
	local hits = 0
	local out = string.gsub(s, "%f[%d](%d%d%d%d%d%d%d%d+)%f[%D]", function(d)
		local nid = map[d]
		if nid then
			hits += 1
			return nid
		end
		return nil
	end)
	return out, hits
end
Bnw.swapText = swapText

-- Applies spec.map to every asset property, Value, attribute and script source; then spec.set to GameIds /
-- MenuConfig. opts = { dryRun = true, includeWorkspace = true, resolveDecals = true }.
function Bnw.applyMap(spec: any, opts: { [string]: any }?)
	local o = opts or {}
	local dryRun = o.dryRun ~= false
	local map = table.clone(spec.map)
	local report = { dryRun = dryRun, ids = spec.count, decals = { resolved = 0, failed = {} }, props = 0, values = 0, attributes = 0, scripts = 0, scriptHits = 0, changes = {}, sets = {} }
	if o.resolveDecals ~= false then
		for old, decal in spec.decals do
			local image = Bnw.resolveDecal(decal)
			if image then
				map[old] = image
				report.decals.resolved += 1
			else
				table.insert(report.decals.failed, decal)
			end
		end
	end
	local MAX_CHANGES = 400
	local function note(path: string, what: string, before: string, after: string)
		if #report.changes < MAX_CHANGES then
			table.insert(report.changes, { path = path, what = what, before = string.sub(before, 1, 120), after = string.sub(after, 1, 120) })
		end
	end
	walk(services(o.includeWorkspace ~= false), function(d)
		local props = propsOf(d)
		if props then
			for _, p in props do
				local v = readProp(d, p)
				if v then
					local s, h = swapText(v, map)
					if h > 0 then
						report.props += 1
						note(fullName(d), p, v, s)
						if not dryRun then
							pcall(function()
								(d :: any)[p] = s
							end)
						end
					end
				end
			end
		end
		if d:IsA("LuaSourceContainer") then
			local src = source(d)
			if src then
				local s, h = swapText(src, map)
				if h > 0 then
					report.scripts += 1
					report.scriptHits += h
					note(fullName(d), "Source", h .. " id(s)", "")
					if not dryRun then
						setSource(d, s)
					end
				end
			end
		elseif d:IsA("StringValue") then
			local s, h = swapText(d.Value, map)
			if h > 0 then
				report.values += 1
				note(fullName(d), "Value", d.Value, s)
				if not dryRun then
					d.Value = s
				end
			end
		elseif d:IsA("IntValue") or d:IsA("NumberValue") then
			local v = (d :: any).Value
			local nid = v >= 1e7 and map[string.format("%d", v)]
			if nid then
				report.values += 1
				note(fullName(d), "Value", tostring(v), nid)
				if not dryRun then
					(d :: any).Value = tonumber(nid)
				end
			end
		end
		local okA, attrs = pcall(d.GetAttributes, d)
		if okA then
			for name, v in attrs do
				if type(v) == "string" then
					local s, h = swapText(v, map)
					if h > 0 then
						report.attributes += 1
						note(fullName(d), "@" .. name, v, s)
						if not dryRun then
							d:SetAttribute(name, s)
						end
					end
				elseif type(v) == "number" and v >= 1e7 and v == math.floor(v) then
					local nid = map[string.format("%d", v)]
					if nid then
						report.attributes += 1
						note(fullName(d), "@" .. name, tostring(v), nid)
						if not dryRun then
							d:SetAttribute(name, tonumber(nid))
						end
					end
				end
			end
		end
	end)
	for target, sets in spec.set or {} do
		local module = Bnw.configModule(target)
		if not module then
			table.insert(report.sets, { module = target, key = "*", status = "module not in this place" })
		else
			for _, row in Bnw.setKeys(module, sets, dryRun) do
				table.insert(report.sets, row)
			end
		end
	end
	return report
end

-- Migration: GameIds / MenuConfig ------------------------------------------------------------------

function Bnw.configModule(name: string): ModuleScript?
	if name == "GameIds" then
		local m = ReplicatedStorage:FindFirstChild("GameIds")
		return if m and m:IsA("ModuleScript") then m else nil
	end
	local shared = ReplicatedStorage:FindFirstChild("MenuShared")
	local m = shared and shared:FindFirstChild(name)
	if m and m:IsA("ModuleScript") then
		return m
	end
	for _, d in ReplicatedStorage:GetDescendants() do
		if d.Name == name and d:IsA("ModuleScript") then
			return d
		end
	end
	return nil
end

local function stripRoot(name: string): string
	name = string.gsub(name, "^local%s+", "")
	local rest = string.match(name, "^[%w_]+%.(.+)$")
	return rest or name
end

-- Flattens `X = <number>` assignments of a config module: { { path, key, value, line } }.
-- GameIds.Places = { Menu = 1 }  -> "Places.Menu";  local GAME_PLACE_ID = 1 -> "GAME_PLACE_ID";
-- { Name = "VIP", Id = 1 } inside Gamepasses = { ... } -> "Gamepasses.VIP.Id"
function Bnw.parseConfig(src: string)
	local entries = {}
	local stack: { string } = {}
	for lineNo, raw in string.split(src, "\n") do
		local code = string.gsub(raw, "%-%-.*$", "")
		local _, opens = string.gsub(code, "{", "")
		local _, closes = string.gsub(code, "}", "")
		-- top-level assignments start in column 0 (indented lines are function bodies / table fields)
		local whole, wholeNum = string.match(code, "^([%a_][%w_%.%s]-)%s*=%s*(%-?%d+)%s*,?%s*$")
		if whole and #stack == 0 and not string.find(whole, "[%[%]]") then
			local path = stripRoot(whole)
			table.insert(entries, { path = path, key = string.match(path, "([%w_]+)$"), value = wholeNum, line = lineNo })
		elseif #stack > 0 then
			local qualifier = string.match(code, "[Nn]ame%s*=%s*[\"']([^\"']+)[\"']")
			local prefix = table.concat(stack, ".")
			-- "[a.b] = 1" (bracket keys) never matches: the key must be followed by "="
			for key, num in string.gmatch(code, "([%w_]+)%s*=%s*(%-?%d+)") do
				local path = (if prefix ~= "" then prefix .. "." else "") .. (if qualifier then qualifier .. "." else "") .. key
				table.insert(entries, { path = path, key = key, value = num, line = lineNo })
			end
		end
		if opens > closes then
			local name = string.match(code, "([%w_%.]+)%s*=%s*{[^}]*$") or "?"
			for i = 1, opens - closes do
				table.insert(stack, if i == 1 then stripRoot(name) else "?")
			end
		elseif closes > opens then
			for _ = 1, closes - opens do
				table.remove(stack)
			end
		end
	end
	return entries
end

local function escapePattern(s: string): string
	return (string.gsub(s, "([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1"))
end

-- sets = { ["Places.Tokyo"] = 123, GroupId = 456 } -> rows { module, key, old, new, status }
function Bnw.setKeys(module: ModuleScript, sets: { [string]: any }, dryRun: boolean): { any }
	local rows = {}
	local src = source(module) or ""
	local lines = string.split(src, "\n")
	local entries = Bnw.parseConfig(src)
	local changed = false
	for path, value in sets do
		local new = digits(value)
		local found
		for _, e in entries do
			if e.path == path then
				found = e
				break
			end
		end
		if not new then
			table.insert(rows, { module = module.Name, key = path, status = "bad value " .. tostring(value) })
		elseif not found then
			table.insert(rows, { module = module.Name, key = path, new = new, status = "key not found" })
		elseif found.value == new then
			table.insert(rows, { module = module.Name, key = path, old = found.value, new = new, status = "already set" })
		else
			local line = lines[found.line]
			local replaced, n = string.gsub(line, "(" .. escapePattern(found.key) .. "%s*=%s*)%-?%d+", "%1" .. new, 1)
			if n == 1 then
				lines[found.line] = replaced
				changed = true
				table.insert(rows, { module = module.Name, key = path, old = found.value, new = new, status = if dryRun then "would set" else "set" })
			else
				table.insert(rows, { module = module.Name, key = path, status = "could not edit line " .. found.line })
			end
		end
	end
	if changed and not dryRun then
		setSource(module, table.concat(lines, "\n"))
	end
	return rows
end

function Bnw.checkIds(spec: any?)
	local oldIds = (spec and spec.oldIds) or {}
	if next(oldIds) == nil then
		for _, v in Bnw.DEFAULT_OLD_IDS do
			oldIds[v] = true
		end
	end
	local report = {
		placeId = game.PlaceId,
		gameId = game.GameId,
		creatorType = tostring(game.CreatorType),
		creatorId = game.CreatorId,
		groupOwned = game.CreatorType == Enum.CreatorType.Group,
		rows = {},
		problems = 0,
	}
	for _, name in { "GameIds", "MenuConfig" } do
		local module = Bnw.configModule(name)
		if not module then
			table.insert(report.rows, { module = name, path = "-", value = "", status = "INFO", note = "not in this place" })
			continue
		end
		for _, e in Bnw.parseConfig(source(module) or "") do
			local status, note = "OK", ""
			local p = e.path
			if oldIds[e.value] then
				status, note = "OLD", "points to the old user-owned universe / place"
			elseif string.find(p, "UniverseId$") and game.GameId ~= 0 and e.value ~= tostring(game.GameId) then
				status, note = "MISMATCH", "this place's universe is " .. game.GameId
			elseif p == "GroupId" then
				if e.value == "0" then
					status, note = if report.groupOwned then "OK" else "ZERO", "0 = use the creator group"
				elseif report.groupOwned and e.value ~= tostring(game.CreatorId) then
					status, note = "MISMATCH", "this place belongs to group " .. game.CreatorId
				end
			elseif (string.find(p, "Gamepasses") or string.find(p, "Products") or string.find(p, "Badges") or string.find(p, "Bundles")) and e.value == "0" then
				status, note = "NOT CREATED", "0 = shows \"Coming soon\""
			end
			if status ~= "OK" then
				report.problems += 1
			end
			table.insert(report.rows, { module = name, path = p, value = e.value, status = status, note = note })
		end
	end
	return report
end

-- Local helper server ------------------------------------------------------------------------------

local function request(method: string, url: string, body: string?): (boolean, any)
	return pcall(function()
		local response = HttpService:RequestAsync({
			Url = url,
			Method = method,
			Headers = { ["Content-Type"] = "application/json" },
			Body = body,
		})
		if not response.Success then
			error(tostring(response.StatusCode) .. " " .. string.sub(tostring(response.Body), 1, 200), 0)
		end
		return response.Body
	end)
end

function Bnw.post(base: string?, path: string, body: string): (boolean, any)
	return request("POST", (base or Bnw.DEFAULT_SERVER) .. path, body)
end

function Bnw.get(base: string?, path: string): (boolean, any)
	return request("GET", (base or Bnw.DEFAULT_SERVER) .. path, nil)
end

return Bnw
