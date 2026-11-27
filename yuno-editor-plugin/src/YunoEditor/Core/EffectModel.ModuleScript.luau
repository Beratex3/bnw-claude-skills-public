-- Scripted By 13xBlister Discord Acc:Berqt1
-- Effects as instances: a root BasePart (invisible, anchored) > Attachments > ParticleEmitters / Beams /
-- Trails / lights. Creates, duplicates, resets, lists, applies, and converts effects to and from the
-- VfxCodec definitions of src/shared/VFX (ReplicatedStorage.Shared.VFX modules).
-- Every change to an instance that lives in the DataModel goes through host.history.record (Studio undo).

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PropertySchema = require(script.Parent.PropertySchema)

local EffectModel = {}

local host: any = nil
-- definition data kept per effect root (mode, duration, ... of the JSON), weak so roots can be collected
local meta: { [Instance]: any } = setmetatable({}, { __mode = "k" }) :: any

-- Called by the sections with ctx.host (safe to call more than once).
function EffectModel.init(h: any)
	host = h
end

-- Runs `fn` inside one undo waypoint; returns what fn returned.
function EffectModel.record(name: string, fn: () -> any): any
	local result
	local function run()
		result = fn()
	end
	if host and host.history and host.history.record then
		host.history.record(name, run)
	else
		run()
	end
	return result
end

-- Codec -------------------------------------------------------------------------------------------

local function sharedFolder(): Instance?
	return ReplicatedStorage:FindFirstChild("Shared")
end

local function freshRequire(module: ModuleScript): any
	-- a clone, because require caches and Rojo rewrites the Source when the JSON changes on disk
	local ok, result = pcall(function()
		return require(module:Clone() :: any)
	end)
	if ok then
		return result
	end
	local ok2, result2 = pcall(require, module)
	return if ok2 then result2 else nil
end

local codec: any = nil
function EffectModel.codec(): any
	if codec then
		return codec
	end
	local s = sharedFolder()
	local m = s and s:FindFirstChild("VfxCodec")
	if m and m:IsA("ModuleScript") then
		codec = freshRequire(m)
	end
	return codec
end

function EffectModel.vfxFolder(): Instance?
	local s = sharedFolder()
	return s and s:FindFirstChild("VFX")
end

function EffectModel.projectModule(name: string): ModuleScript?
	local f = EffectModel.vfxFolder()
	local m = f and f:FindFirstChild(name)
	return if m and m:IsA("ModuleScript") then m else nil
end

-- Names of the project effects (ReplicatedStorage.Shared.VFX modules), sorted.
function EffectModel.listProjectEffects(): { string }
	local out = {}
	local f = EffectModel.vfxFolder()
	for _, m in (if f then f:GetChildren() else {}) do
		if m:IsA("ModuleScript") then
			table.insert(out, m.Name)
		end
	end
	table.sort(out)
	return out
end

function EffectModel.readProjectDefinition(name: string): any?
	local m = EffectModel.projectModule(name)
	if not m then
		return nil
	end
	local def = freshRequire(m)
	return if type(def) == "table" and def.root then def else nil
end

-- Stable text of a definition's tree (tells our own saves apart from outside edits).
function EffectModel.fingerprint(def: any): string
	local ok, text = pcall(function()
		return HttpService:JSONEncode(def.root)
	end)
	return if ok then text else ""
end

-- Defaults -----------------------------------------------------------------------------------------

local function sequence(...: number): NumberSequence
	local args = { ... }
	local keys = {}
	for i = 1, #args, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(args[i], args[i + 1]))
	end
	return NumberSequence.new(keys)
end

local function setupRoot(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
end

-- Sensible starting values of a class (applied over Roblox's own defaults).
local function applyDefaults(instance: Instance)
	if instance:IsA("ParticleEmitter") then
		instance.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		instance.Rate = 50
		instance.Lifetime = NumberRange.new(0.5, 1.5)
		instance.Speed = NumberRange.new(15)
		instance.SpreadAngle = Vector2.new(45, 45)
		instance.LightEmission = 0.5
		instance.LightInfluence = 0
		instance.Size = sequence(0, 1.25, 1, 0)
		instance.Transparency = sequence(0, 0, 1, 1)
		instance.Color = ColorSequence.new(Color3.fromRGB(255, 200, 120), Color3.fromRGB(255, 90, 40))
		instance:SetAttribute("EmitCount", 0)
	elseif instance:IsA("Beam") then
		instance.LightInfluence = 0
		instance.LightEmission = 1
		instance.FaceCamera = true
		instance.Width0 = 1
		instance.Width1 = 1
	elseif instance:IsA("Trail") then
		instance.LightInfluence = 0
		instance.LightEmission = 1
		instance.Lifetime = 0.4
	elseif instance:IsA("PointLight") or instance:IsA("SpotLight") then
		(instance :: any).Brightness = 3;
		(instance :: any).Range = 10
		instance:SetAttribute("FadeTime", 0.3)
	elseif instance:IsA("BasePart") then
		setupRoot(instance)
	end
end

-- Creation -----------------------------------------------------------------------------------------

-- A new, unparented effect: root Part > Attachment "Center" > ParticleEmitter "Emitter".
function EffectModel.newEffect(name: string): BasePart
	local root = Instance.new("Part")
	root.Name = name
	setupRoot(root)
	local center = Instance.new("Attachment")
	center.Name = "Center"
	center.Parent = root
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Emitter"
	applyDefaults(emitter)
	emitter.Parent = center
	meta[root] = { name = name, mode = "burst", duration = 1 }
	return root
end

-- An unparented copy of an effect (Beam / Trail ends follow the copy because they are inside it).
function EffectModel.duplicate(effect: Instance, newName: string?): Instance
	local was = effect.Archivable
	effect.Archivable = true
	local copy = effect:Clone()
	effect.Archivable = was
	copy.Name = newName or (effect.Name .. "Copy")
	local m = meta[effect]
	meta[copy] = if m then table.clone(m) else nil
	if meta[copy] then
		meta[copy].name = copy.Name
	end
	return copy
end

-- Puts every schema property of `instance` back to the class default (plus our sensible defaults).
function EffectModel.resetTarget(instance: Instance)
	local key = PropertySchema.keyFor(instance)
	if not key then
		return
	end
	local fresh = Instance.new(if key == "BasePart" then "Part" else instance.ClassName)
	applyDefaults(fresh)
	EffectModel.record("Reset " .. instance.Name, function()
		for _, entry in PropertySchema.entries(key) do
			if entry.keep then
				continue
			end
			if entry.attr then
				instance:SetAttribute(entry.name, if fresh:GetAttribute(entry.name) ~= nil then fresh:GetAttribute(entry.name) else entry.default)
			else
				pcall(function()
					(instance :: any)[entry.name] = (fresh :: any)[entry.name]
				end)
			end
		end
	end)
	fresh:Destroy()
end

-- The editable objects of an effect in tree order: { { instance, depth } }.
function EffectModel.listParts(effect: Instance): { { instance: Instance, depth: number } }
	local out = {}
	local function walk(node: Instance, depth: number)
		table.insert(out, { instance = node, depth = depth })
		for _, child in node:GetChildren() do
			if PropertySchema.supports(child) then
				walk(child, depth + 1)
			end
		end
	end
	walk(effect, 0)
	return out
end

local function nearestPart(instance: Instance): BasePart?
	if instance:IsA("BasePart") then
		return instance
	end
	return instance:FindFirstAncestorWhichIsA("BasePart")
end

-- Adds a new `className` under `parent` (an Attachment or BasePart of the effect). Returns it.
-- Emitters / beams / trails need an Attachment: one is made when the parent is a part.
function EffectModel.addChild(parent: Instance, className: string): Instance?
	local part = nearestPart(parent)
	if not part then
		return nil
	end
	return EffectModel.record("Add " .. className, function()
		if className == "Attachment" then
			local att = Instance.new("Attachment")
			att.Name = "Attachment"
			att.Parent = part
			return att
		end
		local holder: Instance = parent
		if not parent:IsA("Attachment") and className ~= "PointLight" and className ~= "SpotLight" and className ~= "Sound" then
			holder = Instance.new("Attachment")
			holder.Name = "Center"
			holder.Parent = part
		end
		local inst = Instance.new(className)
		applyDefaults(inst)
		if inst:IsA("Beam") or inst:IsA("Trail") then
			local start = holder :: Attachment
			local finish = Instance.new("Attachment")
			finish.Name = className .. "End"
			finish.Position = start.Position + (if inst:IsA("Beam") then Vector3.new(0, 4, 0) else Vector3.new(0, 1, 0))
			finish.Parent = part;
			(inst :: any).Attachment0 = start;
			(inst :: any).Attachment1 = finish
		end
		inst.Parent = holder
		return inst
	end)
end

-- Removes an object of an effect (Parent = nil, so Studio undo brings it back).
function EffectModel.remove(instance: Instance)
	EffectModel.record("Remove " .. instance.Name, function()
		instance.Parent = nil
	end)
end

-- Definitions -----------------------------------------------------------------------------------

-- Definition -> unparented effect root.
function EffectModel.fromDefinition(def: any): Instance?
	local c = EffectModel.codec()
	if not c or type(def) ~= "table" or not def.root then
		return nil
	end
	local ok, root = pcall(c.build, def.root)
	if not ok then
		warn("[Yuno] build failed: " .. tostring(root))
		return nil
	end
	if def.name then
		root.Name = def.name
	end
	local m = table.clone(def)
	m.root = nil
	meta[root] = m
	return root
end

-- Effect root -> definition { name, mode, duration, root }.
function EffectModel.toDefinition(effect: Instance, name: string?): any?
	local c = EffectModel.codec()
	if not c then
		return nil
	end
	local def = table.clone(meta[effect] or { mode = "burst" })
	def.name = name or effect.Name
	def.root = c.serialize(effect)
	if not def.duration then
		def.duration = c.lifetime(effect, 1)
	end
	return def
end

-- Builds a project effect (ReplicatedStorage.Shared.VFX.<name>). Returns the root and its definition.
function EffectModel.loadProjectEffect(name: string): (Instance?, any?)
	local def = EffectModel.readProjectDefinition(name)
	if not def then
		return nil, nil
	end
	local root = EffectModel.fromDefinition(def)
	if root then
		root.Name = name
	end
	return root, def
end

function EffectModel.meta(effect: Instance): any
	local m = meta[effect]
	if not m then
		m = { mode = "burst" }
		meta[effect] = m
	end
	return m
end

-- The first texture of a definition tree (card thumbnails).
function EffectModel.definitionTexture(def: any): string?
	local function walk(node: any): string?
		if type(node) ~= "table" then
			return nil
		end
		local props = node.props
		if props and type(props.Texture) == "string" and props.Texture ~= "" then
			return props.Texture
		end
		for _, child in node.children or {} do
			local t = walk(child)
			if t then
				return t
			end
		end
		return nil
	end
	return walk(def and def.root)
end

-- Apply -----------------------------------------------------------------------------------------

-- Copies the effect's attachments / emitters / lights under `target` (a BasePart or an Attachment the
-- user picked). Nothing else is touched. Returns the new instances.
function EffectModel.applyTo(effect: Instance, target: Instance): { Instance }
	assert(target:IsA("BasePart") or target:IsA("Attachment"), "Pick a part or an attachment")
	local targetPart = nearestPart(target)
	return EffectModel.record("Apply " .. effect.Name, function()
		local created: { Instance } = {}
		local map: { [Instance]: Instance } = {} -- source attachment -> its copy
		local function copy(source: Instance, parent: Instance): Instance
			local was = source.Archivable
			source.Archivable = true
			local c = source:Clone()
			source.Archivable = was
			c.Parent = parent
			table.insert(created, c)
			return c
		end
		for _, child in effect:GetChildren() do
			if child:IsA("Attachment") then
				if target:IsA("BasePart") then
					local c = copy(child, target)
					map[child] = c
					for _, d in child:GetDescendants() do
						if d:IsA("Attachment") then
							map[d] = c:FindFirstChild(d.Name, true) :: Instance
						end
					end
				else
					-- into an attachment: the attachment's contents go straight in
					map[child] = target
					for _, inner in child:GetChildren() do
						if not inner:IsA("Attachment") then
							copy(inner, target)
						end
					end
				end
			elseif PropertySchema.supports(child) and not child:IsA("BasePart") then
				copy(child, target)
			end
		end
		-- Beam / Trail ends: point at the copies; an end that was not copied is copied next to them
		for _, inst in created do
			for _, d in { inst, table.unpack(inst:GetDescendants()) } do
				if d:IsA("Beam") or d:IsA("Trail") then
					for _, prop in { "Attachment0", "Attachment1" } do
						local src = (d :: any)[prop]
						if src and src:IsDescendantOf(effect) then
							local dest = map[src]
							if not dest and targetPart then
								local c = copy(src, targetPart)
								for _, x in c:GetChildren() do
									x:Destroy()
								end
								if target:IsA("Attachment") then
									(c :: Attachment).Position = target.Position + (src :: Attachment).Position
								end
								map[src] = c
								dest = c
							end
							(d :: any)[prop] = dest
						end
					end
				end
			end
		end
		return created
	end) or {}
end

return EffectModel
