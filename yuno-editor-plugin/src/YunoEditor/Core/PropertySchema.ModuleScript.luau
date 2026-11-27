-- Scripted By 13xBlister Discord Acc:Berqt1
-- The editable properties of every VFX class the editor knows, grouped for the inspector.
-- Only real Roblox API members (checked against Studio); custom attributes are flagged `attr = true`.
--
-- Entry: { name, kind, min?, max?, step?, attr?, default?, keep? }
--   kind: number | range | vector3 | vector2 | color | colorseq | numberseq | enum | bool | asset | string | ref
--   min / max / step: slider limits (number, range) or graph limits (numberseq)
--   attr: an instance attribute (EmitCount, ...) with `default` when it is missing
--   keep: left untouched by EffectModel.resetTarget

local PropertySchema = {}

export type Entry = {
	name: string,
	kind: string,
	min: number?,
	max: number?,
	step: number?,
	attr: boolean?,
	default: any?,
	keep: boolean?,
}
export type Group = { title: string, entries: { Entry } }

local function n(name: string, min: number, max: number, step: number): Entry
	return { name = name, kind = "number", min = min, max = max, step = step }
end
local function r(name: string, min: number, max: number, step: number): Entry
	return { name = name, kind = "range", min = min, max = max, step = step }
end
local function seq(name: string, min: number, max: number): Entry
	return { name = name, kind = "numberseq", min = min, max = max, step = 0.01 }
end
local function k(name: string, kind: string): Entry
	return { name = name, kind = kind }
end
local function a(name: string, kind: string, default: any, min: number?, max: number?, step: number?): Entry
	return { name = name, kind = kind, attr = true, default = default, min = min, max = max, step = step }
end

local CLASSES: { [string]: { Group } } = {
	ParticleEmitter = {
		{ title = "Appearance", entries = {
			k("Texture", "asset"),
			k("Color", "colorseq"),
			seq("Size", 0, 10),
			seq("Transparency", 0, 1),
			n("LightEmission", 0, 1, 0.01),
			n("LightInfluence", 0, 1, 0.01),
			n("Brightness", 0, 20, 0.1),
			k("Orientation", "enum"),
			n("ZOffset", -10, 10, 0.1),
			seq("Squash", -3, 3),
		} },
		{ title = "Emission", entries = {
			n("Rate", 0, 500, 1),
			r("Lifetime", 0, 20, 0.05),
			r("Speed", 0, 200, 0.5),
			k("SpreadAngle", "vector2"),
			r("Rotation", -360, 360, 1),
			r("RotSpeed", -1000, 1000, 5),
			k("Acceleration", "vector3"),
			n("Drag", 0, 20, 0.1),
			n("VelocityInheritance", 0, 1, 0.01),
		} },
		{ title = "Behavior", entries = {
			k("Enabled", "bool"),
			k("LockedToPart", "bool"),
			k("EmissionDirection", "enum"),
			k("Shape", "enum"),
			k("ShapeStyle", "enum"),
			k("ShapeInOut", "enum"),
			n("ShapePartial", 0, 1, 0.01),
			n("TimeScale", 0, 1, 0.01),
			k("WindAffectsDrag", "bool"),
		} },
		{ title = "Advanced", entries = {
			k("FlipbookLayout", "enum"),
			k("FlipbookMode", "enum"),
			r("FlipbookFramerate", 0, 60, 1),
			k("FlipbookStartRandom", "bool"),
			a("EmitCount", "number", 0, 0, 200, 1),
			a("EmitDelay", "number", 0, 0, 5, 0.05),
			a("EmitDuration", "number", 0, 0, 10, 0.05),
		} },
	},
	Beam = {
		{ title = "Appearance", entries = {
			k("Texture", "asset"),
			k("Color", "colorseq"),
			seq("Transparency", 0, 1),
			n("LightEmission", 0, 1, 0.01),
			n("LightInfluence", 0, 1, 0.01),
			n("Brightness", 0, 20, 0.1),
			k("TextureMode", "enum"),
			n("TextureLength", 0.1, 20, 0.1),
			n("TextureSpeed", -10, 10, 0.1),
			n("ZOffset", -10, 10, 0.1),
		} },
		{ title = "Shape", entries = {
			n("Width0", 0, 20, 0.1),
			n("Width1", 0, 20, 0.1),
			n("CurveSize0", -20, 20, 0.1),
			n("CurveSize1", -20, 20, 0.1),
			n("Segments", 1, 100, 1),
			k("FaceCamera", "bool"),
		} },
		{ title = "Behavior", entries = {
			k("Enabled", "bool"),
			{ name = "Attachment0", kind = "ref", keep = true },
			{ name = "Attachment1", kind = "ref", keep = true },
		} },
	},
	Trail = {
		{ title = "Appearance", entries = {
			k("Texture", "asset"),
			k("Color", "colorseq"),
			seq("Transparency", 0, 1),
			n("LightEmission", 0, 1, 0.01),
			n("LightInfluence", 0, 1, 0.01),
			n("Brightness", 0, 20, 0.1),
			k("TextureMode", "enum"),
			n("TextureLength", 0.1, 20, 0.1),
			k("FaceCamera", "bool"),
		} },
		{ title = "Emission", entries = {
			n("Lifetime", 0, 10, 0.05),
			seq("WidthScale", 0, 2),
			n("MinLength", 0, 10, 0.05),
			n("MaxLength", 0, 100, 0.5),
		} },
		{ title = "Behavior", entries = {
			k("Enabled", "bool"),
			{ name = "Attachment0", kind = "ref", keep = true },
			{ name = "Attachment1", kind = "ref", keep = true },
		} },
	},
	PointLight = {
		{ title = "Appearance", entries = {
			k("Color", "color"),
			n("Brightness", 0, 40, 0.1),
			n("Range", 0, 60, 0.5),
		} },
		{ title = "Behavior", entries = {
			k("Enabled", "bool"),
			k("Shadows", "bool"),
			a("FadeTime", "number", 0, 0, 5, 0.05),
		} },
	},
	SpotLight = {
		{ title = "Appearance", entries = {
			k("Color", "color"),
			n("Brightness", 0, 40, 0.1),
			n("Range", 0, 60, 0.5),
			n("Angle", 0, 180, 1),
			k("Face", "enum"),
		} },
		{ title = "Behavior", entries = {
			k("Enabled", "bool"),
			k("Shadows", "bool"),
			a("FadeTime", "number", 0, 0, 5, 0.05),
		} },
	},
	Attachment = {
		{ title = "Transform", entries = {
			k("Position", "vector3"),
			k("Orientation", "vector3"),
			k("Visible", "bool"),
		} },
	},
	BasePart = {
		{ title = "Appearance", entries = {
			k("Color", "color"),
			{ name = "Transparency", kind = "number", min = 0, max = 1, step = 0.01, keep = true },
			k("Material", "enum"),
			n("Reflectance", 0, 1, 0.01),
		} },
		{ title = "Behavior", entries = {
			{ name = "Size", kind = "vector3", keep = true },
			{ name = "Anchored", kind = "bool", keep = true },
			{ name = "CanCollide", kind = "bool", keep = true },
			k("CastShadow", "bool"),
		} },
		{ title = "Advanced", entries = {
			a("Offset", "vector3", Vector3.zero),
		} },
	},
	Sound = {
		{ title = "Playback", entries = {
			{ name = "SoundId", kind = "asset", keep = true },
			n("Volume", 0, 10, 0.05),
			n("PlaybackSpeed", 0, 3, 0.01),
			k("Looped", "bool"),
			k("PlayOnRemove", "bool"),
		} },
		{ title = "Advanced", entries = {
			n("RollOffMinDistance", 0, 200, 1),
			n("RollOffMaxDistance", 0, 10000, 10),
		} },
	},
}

PropertySchema.Classes = CLASSES

-- Schema key for an instance or class name ("BasePart" for every part class).
function PropertySchema.keyFor(target: Instance | string): string?
	if typeof(target) == "Instance" then
		if CLASSES[target.ClassName] then
			return target.ClassName
		end
		if target:IsA("BasePart") then
			return "BasePart"
		end
		return nil
	end
	return if CLASSES[target :: string] then target :: string else nil
end

function PropertySchema.supports(target: Instance | string): boolean
	return PropertySchema.keyFor(target) ~= nil
end

-- The groups of an instance / class (empty when unsupported).
function PropertySchema.get(target: Instance | string): { Group }
	local key = PropertySchema.keyFor(target)
	return if key then CLASSES[key] else {}
end

-- Flat list of entries.
function PropertySchema.entries(target: Instance | string): { Entry }
	local out = {}
	for _, group in PropertySchema.get(target) do
		for _, e in group.entries do
			table.insert(out, e)
		end
	end
	return out
end

function PropertySchema.find(target: Instance | string, name: string): Entry?
	for _, e in PropertySchema.entries(target) do
		if e.name == name then
			return e
		end
	end
	return nil
end

-- Current value of an entry on an instance (attribute default when missing).
function PropertySchema.read(instance: Instance, entry: Entry): any
	if entry.attr then
		local v = instance:GetAttribute(entry.name)
		if v == nil then
			return entry.default
		end
		return v
	end
	local ok, v = pcall(function()
		return (instance :: any)[entry.name]
	end)
	return if ok then v else nil
end

-- Writes without recording history (callers wrap it in host.history.record).
function PropertySchema.write(instance: Instance, entry: Entry, value: any): boolean
	if entry.attr then
		instance:SetAttribute(entry.name, value)
		return true
	end
	local ok, err = pcall(function()
		(instance :: any)[entry.name] = value
	end)
	if not ok then
		warn("[Yuno] " .. entry.name .. ": " .. tostring(err))
	end
	return ok
end

-- The classes that count as emitters (Emitters section, preview).
PropertySchema.EmitterClasses = { "ParticleEmitter", "Beam", "Trail" }

function PropertySchema.isEmitter(instance: Instance): boolean
	return instance:IsA("ParticleEmitter") or instance:IsA("Beam") or instance:IsA("Trail")
end

return PropertySchema
