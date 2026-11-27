-- Scripted By 13xBlister Discord Acc:Berqt1
-- Presets of the Yuno Editor.
--
-- Three sources, all VfxCodec definitions ({ name, mode, duration, root = node }, see
-- src/shared/VfxCodec.luau):
--   project  the effects in ReplicatedStorage.Shared.VFX (src/shared/VFX/*.json through Rojo)
--   builtin  curated multi-emitter effects written below (real texture ids from the catalog / docs)
--   user     presets the user saved; kept in the plugin setting "userPresets" as a JSON string
--
-- API (works before init; init(ctx) only connects settings and the bridge):
--   PresetStore.init(ctx)
--   PresetStore.categories                        { "All", "Fire", ..., "User" }
--   PresetStore.list() -> { Preset }              Preset = { name, category, source, definition, thumbnail }
--   PresetStore.get(name) -> Preset?
--   PresetStore.load(name) -> definition?         a deep copy, safe to change
--   PresetStore.saveUser(name, def, category?) -> (ok, err?)
--   PresetStore.deleteUser(name) -> (ok, err?)
--   PresetStore.renameUser(old, new) -> (ok, err?)
--   PresetStore.saveToProject(name, def) -> (ok, err?)   through ctx.Core.Bridge.save
--   PresetStore.changed(fn) -> disconnect          fires after the user list changes
--   PresetStore.thumbnail(def) -> string?          texture of the first emitter / beam / trail
--   PresetStore.libraryError() -> string?          why ServerStorage.YunoLibrary was skipped by the last list()

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PresetStore = {}

export type Preset = {
	name: string,
	category: string,
	source: string, -- "project" | "builtin" | "user"
	definition: any,
	thumbnail: string?,
}

PresetStore.categories = { "All", "Fire", "Smoke", "Magic", "Impact", "Energy", "Utility", "User" }

local SETTING = "userPresets"
local MAX_BYTES = 180 * 1024 -- plugin settings live in one JSON file; keep well below its limits
local MAX_PRESETS = 100

local ctx: any = nil
local memory: { [string]: any } = {} -- settings when there is no host (test harness)
local listeners: { () -> () } = {}

-- Helpers for writing definitions ----------------------------------------------------------------

local function ns(...: number): any
	local a = { ... }
	local list = {}
	for i = 1, #a, 2 do
		table.insert(list, { a[i], a[i + 1], 0 })
	end
	return { ns = list }
end

-- cs(t, r, g, b, t, r, g, b, ...)
local function cs(...: number): any
	local a = { ... }
	local list = {}
	for i = 1, #a, 4 do
		table.insert(list, { a[i], a[i + 1], a[i + 2], a[i + 3] })
	end
	return { cs = list }
end

local function nr(a: number, b: number?): any
	return { nr = { a, b or a } }
end

local function v2(x: number, y: number): any
	return { v2 = { x, y } }
end

local function v3(x: number, y: number, z: number): any
	return { v3 = { x, y, z } }
end

local function enum(name: string): any
	return { enum = name }
end

local function emitter(name: string, props: { [string]: any }, attrs: { [string]: any }?): any
	local p = { LightInfluence = 0, Brightness = 2 }
	for k, v in props do
		p[k] = v
	end
	return { class = "ParticleEmitter", name = name, props = p, attrs = attrs }
end

local function attachment(name: string, children: { any }, position: any?): any
	return { class = "Attachment", name = name, props = { Position = position }, children = children }
end

local function light(color: { number }, brightness: number, range: number, fade: number?): any
	return {
		class = "PointLight",
		name = "Light",
		props = { Brightness = brightness, Range = range, Color = { c3 = color }, Shadows = false },
		attrs = if fade then { FadeTime = fade } else nil,
	}
end

local function effect(name: string, mode: string, duration: number, size: { number }, children: { any }): any
	return {
		name = name,
		mode = mode,
		duration = duration,
		root = { class = "Part", name = name, props = { Size = v3(size[1], size[2], size[3]) }, children = children },
	}
end

-- Texture ids (all in TextureCatalog / used by the project's effects)
local TEX = {
	flame = "rbxassetid://12362839035",
	fireFlip = "rbxassetid://11388840312", -- Grid4x4
	flameImpact = "rbxassetid://116790366520257", -- Grid4x4
	smokeFlip = "rbxassetid://13455668887", -- Grid4x4
	realSmoke = "rbxassetid://12131483712", -- Grid4x4
	puff = "rbxassetid://116027927931536",
	dust = "rbxassetid://13388193136",
	spark = "rbxasset://textures/particles/sparkles_main.dds",
	ray = "rbxassetid://9509570418",
	impact = "rbxassetid://84369346272304",
	ring = "rbxassetid://131198518906646",
	shards = "rbxassetid://7994629137",
	debris = "rbxassetid://8788474862",
	crescent = "rbxassetid://10927170198",
	windCrescent = "rbxassetid://13830994797", -- Grid4x4
	swirl = "rbxassetid://14186707980",
	swirlSlash = "rbxassetid://127353288690632",
	circle = "rbxassetid://18921751176",
	spec = "rbxassetid://9997556038",
	glow = "rbxassetid://187823474",
	lightning = "rbxassetid://11492870634", -- Grid4x4
}

-- Built-in presets ---------------------------------------------------------------------------------

local BUILTIN: { { name: string, category: string, definition: any } } = {
	{ name = "Fire", category = "Fire", definition = effect("Fire", "attach", 0, { 2, 1, 2 }, {
		attachment("Base", {
			emitter("Flames", {
				Enabled = true, Texture = TEX.fireFlip, Rate = 22, Lifetime = nr(0.6, 0.9), Speed = nr(2, 4),
				EmissionDirection = enum("Top"), Shape = enum("Cylinder"), ShapeStyle = enum("Volume"),
				SpreadAngle = v2(6, 6), LightEmission = 1, Brightness = 3,
				FlipbookLayout = enum("Grid4x4"), FlipbookMode = enum("Loop"), FlipbookStartRandom = true,
				Size = ns(0, 1.6, 0.5, 2, 1, 0.6), Transparency = ns(0, 1, 0.15, 0.1, 0.7, 0.4, 1, 1),
				Color = cs(0, 255, 220, 140, 0.5, 255, 140, 40, 1, 200, 60, 20), Acceleration = v3(0, 3, 0),
				Rotation = nr(-15, 15),
			}, { EmitCount = 0 }),
			emitter("Core", {
				Enabled = true, Texture = TEX.flame, Rate = 30, Lifetime = nr(0.3, 0.5), Speed = nr(2, 3),
				EmissionDirection = enum("Top"), SpreadAngle = v2(5, 5), LightEmission = 1, Brightness = 4,
				Size = ns(0, 0.9, 1, 0), Transparency = ns(0, 0.3, 1, 1), Color = cs(0, 255, 245, 210, 1, 255, 170, 70),
			}, { EmitCount = 0 }),
			emitter("Embers", {
				Enabled = true, Texture = TEX.spec, Rate = 8, Lifetime = nr(1, 1.8), Speed = nr(3, 6),
				EmissionDirection = enum("Top"), SpreadAngle = v2(25, 25), LightEmission = 1, Brightness = 5,
				Drag = 1, Size = ns(0, 0.2, 1, 0), Transparency = ns(0, 0, 0.8, 0.3, 1, 1),
				Color = cs(0, 255, 190, 90, 1, 255, 90, 30), Acceleration = v3(0, 2, 0),
			}, { EmitCount = 0 }),
		}),
		light({ 255, 150, 60 }, 2, 12),
	}) },

	{ name = "Smoke", category = "Smoke", definition = effect("Smoke", "attach", 0, { 2, 1, 2 }, {
		attachment("Base", {
			emitter("Smoke", {
				Enabled = true, Texture = TEX.realSmoke, Rate = 6, Lifetime = nr(2.5, 3.5), Speed = nr(1.5, 3),
				EmissionDirection = enum("Top"), SpreadAngle = v2(15, 15), LightEmission = 0, LightInfluence = 1,
				Brightness = 1, FlipbookLayout = enum("Grid4x4"), FlipbookMode = enum("Loop"), FlipbookStartRandom = true,
				Size = ns(0, 2, 1, 6), Transparency = ns(0, 1, 0.2, 0.55, 1, 1), Color = cs(0, 120, 120, 125, 1, 70, 70, 75),
				Rotation = nr(0, 360), RotSpeed = nr(-20, 20), Acceleration = v3(0.5, 1, 0), Drag = 0.5,
			}, { EmitCount = 0 }),
		}),
	}) },

	{ name = "Sparks", category = "Energy", definition = effect("Sparks", "burst", 1, { 1, 1, 1 }, {
		attachment("Center", {
			emitter("Sparks", {
				Enabled = false, Texture = TEX.spark, Lifetime = nr(0.25, 0.5), Speed = nr(25, 45),
				SpreadAngle = v2(180, 180), Drag = 6, LightEmission = 1, Brightness = 4,
				Orientation = enum("VelocityParallel"), Size = ns(0, 0.35, 1, 0), Transparency = ns(0, 0, 1, 1),
				Color = cs(0, 255, 240, 200, 1, 255, 170, 60), Acceleration = v3(0, -20, 0),
			}, { EmitCount = 24 }),
			emitter("Flash", {
				Enabled = false, Texture = TEX.ray, Lifetime = nr(0.15), Speed = nr(0.001), Rotation = nr(0, 180),
				LightEmission = 1, Brightness = 3, Size = ns(0, 1.5, 0.35, 3, 1, 1.5), Transparency = ns(0, 0, 1, 1),
				Color = cs(0, 255, 230, 180, 1, 255, 230, 180), ZOffset = 1,
			}, { EmitCount = 1 }),
		}),
		light({ 255, 210, 140 }, 3, 10, 0.2),
	}) },

	{ name = "Impact", category = "Impact", definition = effect("Impact", "burst", 0.8, { 1, 1, 1 }, {
		attachment("Contact", {
			emitter("Flash", {
				Enabled = false, Texture = TEX.impact, Lifetime = nr(0.18), Speed = nr(0), Rotation = nr(0, 360),
				LightEmission = 1, Brightness = 3, Size = ns(0, 2, 1, 6), Transparency = ns(0, 0, 1, 1), ZOffset = 1,
			}, { EmitCount = 1 }),
			emitter("Ring", {
				Enabled = false, Texture = TEX.ring, Lifetime = nr(0.3), Speed = nr(0.01), Orientation = enum("FacingCamera"),
				LightEmission = 1, Size = ns(0, 1, 1, 8), Transparency = ns(0, 0.1, 1, 1),
			}, { EmitCount = 1 }),
			emitter("Shards", {
				Enabled = false, Texture = TEX.shards, Lifetime = nr(0.1, 0.3), Speed = nr(30, 45),
				SpreadAngle = v2(360, -360), Orientation = enum("VelocityParallel"), LightEmission = 1, Brightness = 10,
				Size = ns(0, 0.7, 1, 0), Transparency = ns(0, 0, 1, 0.4),
			}, { EmitCount = 8 }),
			emitter("Debris", {
				Enabled = false, Texture = TEX.debris, Lifetime = nr(0.3, 0.6), Speed = nr(18, 30),
				SpreadAngle = v2(360, -360), Drag = 7, Rotation = nr(0, 360), RotSpeed = nr(-200, 200),
				LightEmission = 0.6, Size = ns(0, 0.35, 1, 0), Transparency = ns(0, 0, 1, 1),
			}, { EmitCount = 10 }),
		}),
		light({ 255, 240, 220 }, 3, 10, 0.18),
	}) },

	{ name = "Magic Aura", category = "Magic", definition = effect("Magic Aura", "attach", 0, { 3, 5, 3 }, {
		attachment("Ground", {
			emitter("Circle", {
				Enabled = true, Texture = TEX.circle, Rate = 1.2, Lifetime = nr(1.6), Speed = nr(0.001),
				EmissionDirection = enum("Top"), Orientation = enum("VelocityPerpendicular"), RotSpeed = nr(-40),
				LightEmission = 1, Brightness = 3, Size = ns(0, 4, 1, 6), Transparency = ns(0, 1, 0.3, 0.3, 1, 1),
				Color = cs(0, 190, 120, 255, 1, 120, 60, 255),
			}, { EmitCount = 0 }),
			emitter("Swirl", {
				Enabled = true, Texture = TEX.swirlSlash, Rate = 3, Lifetime = nr(0.8, 1.2), Speed = nr(0.001),
				EmissionDirection = enum("Top"), Orientation = enum("VelocityPerpendicular"), Rotation = nr(-360, 360),
				RotSpeed = nr(-380, -240), LightEmission = 1, Brightness = 4, Size = ns(0, 2, 0.3, 4, 1, 5),
				Transparency = ns(0, 0.2, 1, 1), Color = cs(0, 210, 160, 255, 1, 150, 80, 255),
			}, { EmitCount = 0 }),
		}, v3(0, -2.4, 0)),
		attachment("Body", {
			emitter("Flames", {
				Enabled = true, Texture = TEX.flame, Rate = 30, Lifetime = nr(0.5, 0.8), Speed = nr(3, 6),
				EmissionDirection = enum("Top"), Shape = enum("Cylinder"), ShapeStyle = enum("Volume"),
				SpreadAngle = v2(6, 6), LightEmission = 1, Brightness = 3, Size = ns(0, 1.4, 0.6, 1, 1, 0),
				Transparency = ns(0, 0.35, 0.6, 0.55, 1, 1), Color = cs(0, 200, 150, 255, 1, 110, 50, 255),
				Acceleration = v3(0, 4, 0),
			}, { EmitCount = 0 }),
			emitter("Specks", {
				Enabled = true, Texture = TEX.spec, Rate = 10, Lifetime = nr(1, 1.8), Speed = nr(2, 5),
				EmissionDirection = enum("Top"), SpreadAngle = v2(60, 60), Drag = 1.5, LightEmission = 1, Brightness = 6,
				Size = ns(0, 0.35, 1, 0), Transparency = ns(0, 0, 0.7, 0.2, 1, 1), Color = cs(0, 230, 200, 255, 1, 170, 120, 255),
			}, { EmitCount = 0 }),
		}),
		light({ 170, 110, 255 }, 2, 12),
	}) },

	{ name = "Teleport", category = "Magic", definition = effect("Teleport", "burst", 1.6, { 3, 1, 3 }, {
		attachment("Ground", {
			emitter("Circle", {
				Enabled = false, Texture = TEX.circle, Lifetime = nr(1.1), Speed = nr(0.001), EmissionDirection = enum("Top"),
				Orientation = enum("VelocityPerpendicular"), RotSpeed = nr(-120), LightEmission = 1, Brightness = 4,
				Size = ns(0, 1, 0.2, 7, 1, 8), Transparency = ns(0, 0.2, 0.7, 0.3, 1, 1), Color = cs(0, 120, 220, 255, 1, 80, 140, 255),
			}, { EmitCount = 1 }),
			emitter("Vortex", {
				Enabled = false, Texture = TEX.swirl, Lifetime = nr(0.6, 0.9), Speed = nr(0.01),
				EmissionDirection = enum("Top"), Orientation = enum("VelocityPerpendicular"), RotSpeed = nr(300, 420),
				LightEmission = 0.8, Brightness = 3, Size = ns(0, 1, 1, 7), Transparency = ns(0, 0.15, 1, 1),
				Color = cs(0, 160, 230, 255, 1, 160, 230, 255),
			}, { EmitCount = 3, EmitDelay = 0.1 }),
		}, v3(0, -2.6, 0)),
		attachment("Column", {
			emitter("Pillar", {
				Enabled = false, Texture = TEX.spark, Lifetime = nr(0.5, 0.9), Speed = nr(18, 30),
				EmissionDirection = enum("Top"), SpreadAngle = v2(8, 8), Orientation = enum("VelocityParallel"),
				LightEmission = 1, Drag = 2, Size = ns(0, 0.5, 1, 0), Transparency = ns(0, 0, 1, 1),
				Color = cs(0, 200, 240, 255, 1, 90, 160, 255),
			}, { EmitCount = 30, EmitDelay = 0.15 }),
			emitter("Flash", {
				Enabled = false, Texture = TEX.ray, Lifetime = nr(0.3), Speed = nr(0.001), LightEmission = 1, Brightness = 3,
				Size = ns(0, 2, 0.3, 6, 1, 3), Transparency = ns(0, 0, 1, 1), Color = cs(0, 200, 235, 255, 1, 200, 235, 255),
			}, { EmitCount = 1, EmitDelay = 0.15 }),
		}),
		light({ 120, 200, 255 }, 4, 14, 0.6),
	}) },

	{ name = "Slash Trail", category = "Impact", definition = effect("Slash Trail", "burst", 0.9, { 1, 1, 1 }, {
		attachment("Center", {
			emitter("Slash", {
				Enabled = false, Texture = TEX.windCrescent, Lifetime = nr(0.3), Speed = nr(0.001),
				Orientation = enum("FacingCamera"), Rotation = nr(-30, 30), LightEmission = 1, Brightness = 3,
				FlipbookLayout = enum("Grid4x4"), FlipbookMode = enum("OneShot"),
				Size = ns(0, 6, 1, 7), Transparency = ns(0, 0, 1, 0.5), Color = cs(0, 255, 255, 255, 1, 200, 220, 255),
			}, { EmitCount = 1 }),
			emitter("Crescent", {
				Enabled = false, Texture = TEX.crescent, Lifetime = nr(0.25, 0.35), Speed = nr(0.001),
				Orientation = enum("VelocityParallel"), Rotation = nr(0, 180), RotSpeed = nr(-600, -400),
				LightEmission = 1, Brightness = 3, Size = ns(0, 3, 1, 5), Transparency = ns(0, 0.1, 0.6, 0.3, 1, 1),
				Color = cs(0, 170, 210, 255, 1, 170, 210, 255),
			}, { EmitCount = 2 }),
			emitter("Specks", {
				Enabled = false, Texture = TEX.spec, Lifetime = nr(0.4, 0.8), Speed = nr(10, 20),
				SpreadAngle = v2(60, 10), Drag = 5, LightEmission = 1, Brightness = 5,
				Size = ns(0, 0.3, 1, 0), Transparency = ns(0, 0, 1, 1), Color = cs(0, 200, 230, 255, 1, 200, 230, 255),
			}, { EmitCount = 12, EmitDelay = 0.05 }),
		}),
	}) },

	{ name = "Explosion", category = "Fire", definition = effect("Explosion", "burst", 2, { 2, 2, 2 }, {
		attachment("Center", {
			emitter("Fireball", {
				Enabled = false, Texture = TEX.flameImpact, Lifetime = nr(0.6, 0.8), Speed = nr(0.001),
				Rotation = nr(0, 360), LightEmission = 1, Brightness = 4,
				FlipbookLayout = enum("Grid4x4"), FlipbookMode = enum("OneShot"),
				Size = ns(0, 6, 1, 10), Transparency = ns(0, 0, 0.8, 0.2, 1, 1), Color = cs(0, 255, 230, 160, 1, 255, 110, 40),
			}, { EmitCount = 2 }),
			emitter("Flash", {
				Enabled = false, Texture = TEX.ray, Lifetime = nr(0.2), Speed = nr(0.001), LightEmission = 1, Brightness = 5,
				Size = ns(0, 4, 0.3, 12, 1, 6), Transparency = ns(0, 0, 1, 1), Color = cs(0, 255, 220, 160, 1, 255, 220, 160), ZOffset = 2,
			}, { EmitCount = 1 }),
			emitter("Shockwave", {
				Enabled = false, Texture = TEX.ring, Lifetime = nr(0.45), Speed = nr(0.01), EmissionDirection = enum("Top"),
				Orientation = enum("VelocityPerpendicular"), LightEmission = 1, Size = ns(0, 2, 1, 18),
				Transparency = ns(0, 0, 1, 1), Color = cs(0, 255, 200, 120, 1, 255, 120, 40),
			}, { EmitCount = 1 }),
			emitter("Smoke", {
				Enabled = false, Texture = TEX.smokeFlip, Lifetime = nr(1.2, 1.8), Speed = nr(6, 12), SpreadAngle = v2(180, 180),
				Drag = 3, LightEmission = 0, LightInfluence = 1, Brightness = 1, Rotation = nr(0, 360), RotSpeed = nr(-30, 30),
				FlipbookLayout = enum("Grid4x4"), FlipbookMode = enum("OneShot"),
				Size = ns(0, 3, 1, 7), Transparency = ns(0, 0.3, 1, 1), Color = cs(0, 70, 60, 55, 1, 40, 40, 40),
			}, { EmitCount = 10, EmitDelay = 0.1 }),
			emitter("Embers", {
				Enabled = false, Texture = TEX.spark, Lifetime = nr(0.6, 1.2), Speed = nr(30, 50), SpreadAngle = v2(180, 180),
				Drag = 4, Orientation = enum("VelocityParallel"), LightEmission = 1, Brightness = 4,
				Size = ns(0, 0.4, 1, 0), Transparency = ns(0, 0, 1, 1), Color = cs(0, 255, 220, 140, 1, 255, 100, 30),
				Acceleration = v3(0, -15, 0),
			}, { EmitCount = 30 }),
		}),
		light({ 255, 160, 70 }, 6, 20, 0.6),
	}) },

	{ name = "Healing", category = "Magic", definition = effect("Healing", "attach", 0, { 3, 5, 3 }, {
		attachment("Ground", {
			emitter("Circle", {
				Enabled = true, Texture = TEX.circle, Rate = 0.8, Lifetime = nr(2), Speed = nr(0.001),
				EmissionDirection = enum("Top"), Orientation = enum("VelocityPerpendicular"), RotSpeed = nr(30),
				LightEmission = 1, Brightness = 2, Size = ns(0, 5, 1, 5.5), Transparency = ns(0, 1, 0.3, 0.4, 1, 1),
				Color = cs(0, 140, 255, 160, 1, 90, 230, 120),
			}, { EmitCount = 0 }),
		}, v3(0, -2.4, 0)),
		attachment("Body", {
			emitter("Rising", {
				Enabled = true, Texture = TEX.spec, Rate = 14, Lifetime = nr(1.2, 2), Speed = nr(2, 4),
				EmissionDirection = enum("Top"), Shape = enum("Cylinder"), ShapeStyle = enum("Volume"), SpreadAngle = v2(5, 5),
				LightEmission = 1, Brightness = 5, Size = ns(0, 0.4, 1, 0), Transparency = ns(0, 1, 0.2, 0, 1, 1),
				Color = cs(0, 200, 255, 200, 1, 90, 240, 120),
			}, { EmitCount = 0 }),
			emitter("Glow", {
				Enabled = true, Texture = TEX.glow, Rate = 2, Lifetime = nr(1, 1.4), Speed = nr(0.5, 1),
				EmissionDirection = enum("Top"), LightEmission = 1, Brightness = 2, Size = ns(0, 3, 1, 4),
				Transparency = ns(0, 1, 0.4, 0.7, 1, 1), Color = cs(0, 120, 255, 150, 1, 120, 255, 150),
			}, { EmitCount = 0 }),
		}),
		light({ 120, 255, 150 }, 1.5, 10),
	}) },

	{ name = "Electric", category = "Energy", definition = effect("Electric", "attach", 0, { 2, 3, 2 }, {
		attachment("Center", {
			emitter("Bolts", {
				Enabled = true, Texture = TEX.lightning, Rate = 6, Lifetime = nr(0.15, 0.25), Speed = nr(0.001),
				Shape = enum("Sphere"), ShapeStyle = enum("Volume"), Rotation = nr(0, 360), LightEmission = 1, Brightness = 6,
				FlipbookLayout = enum("Grid4x4"), FlipbookMode = enum("OneShot"),
				Size = ns(0, 2, 1, 3), Transparency = ns(0, 0, 1, 0.4), Color = cs(0, 200, 230, 255, 1, 120, 180, 255),
			}, { EmitCount = 0 }),
			emitter("Sparks", {
				Enabled = true, Texture = TEX.spark, Rate = 12, Lifetime = nr(0.15, 0.3), Speed = nr(15, 30),
				SpreadAngle = v2(180, 180), Drag = 6, Orientation = enum("VelocityParallel"), LightEmission = 1, Brightness = 5,
				Size = ns(0, 0.25, 1, 0), Transparency = ns(0, 0, 1, 1), Color = cs(0, 220, 240, 255, 1, 120, 180, 255),
			}, { EmitCount = 0 }),
			emitter("Glow", {
				Enabled = true, Texture = TEX.glow, Rate = 4, Lifetime = nr(0.3), Speed = nr(0), LightEmission = 1, Brightness = 2,
				Size = ns(0, 3, 1, 4), Transparency = ns(0, 0.6, 1, 1), Color = cs(0, 120, 180, 255, 1, 120, 180, 255),
			}, { EmitCount = 0 }),
		}),
		light({ 140, 190, 255 }, 3, 12),
	}) },
}

-- Project effect name -> preset category
local PROJECT_CATEGORY = {
	Aura = "Energy",
	LevelUp = "Magic",
	Hit = "Impact",
	CritHit = "Impact",
	HeavyImpact = "Impact",
	BlockHit = "Impact",
}

-- Utilities ----------------------------------------------------------------------------------------

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function getSetting(key: string): any
	if ctx and ctx.host and ctx.host.getSetting then
		local ok, value = pcall(ctx.host.getSetting, key)
		if ok then
			return value
		end
		return nil
	end
	return memory[key]
end

local function setSetting(key: string, value: any): (boolean, string?)
	if ctx and ctx.host and ctx.host.setSetting then
		local ok, err = pcall(ctx.host.setSetting, key, value)
		if not ok then
			return false, tostring(err)
		end
		return true
	end
	memory[key] = value
	return true
end

local function fire()
	for _, fn in table.clone(listeners) do
		task.spawn(fn)
	end
end

function PresetStore.thumbnail(def: any): string?
	local function walk(node: any): string?
		if type(node) ~= "table" then
			return nil
		end
		if (node.class == "ParticleEmitter" or node.class == "Beam" or node.class == "Trail")
			and node.props and type(node.props.Texture) == "string" and node.props.Texture ~= "" then
			return node.props.Texture
		end
		for _, child in node.children or {} do
			local found = walk(child)
			if found then
				return found
			end
		end
		return nil
	end
	return walk(def and def.root)
end

local function isDefinition(def: any): boolean
	return type(def) == "table" and type(def.root) == "table" and type(def.root.class) == "string"
end

-- User presets: { { name, category, definition } } in one JSON string
local userCache: { any }? = nil

local function readUser(): { any }
	if userCache then
		return userCache
	end
	local list = {}
	local raw = getSetting(SETTING)
	if type(raw) == "string" and raw ~= "" then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and type(decoded) == "table" then
			for _, item in decoded do
				if type(item) == "table" and type(item.name) == "string" and isDefinition(item.definition) then
					table.insert(list, item)
				end
			end
		end
	end
	userCache = list
	return list
end

local function writeUser(list: { any }): (boolean, string?)
	local ok, encoded = pcall(HttpService.JSONEncode, HttpService, list)
	if not ok then
		return false, "Could not encode the presets"
	end
	if #encoded > MAX_BYTES then
		return false, string.format("Preset storage is full (%d KB of %d KB). Delete a preset or save it to the project instead.", math.ceil(#encoded / 1024), MAX_BYTES // 1024)
	end
	local saved, err = setSetting(SETTING, encoded)
	if not saved then
		return false, "Could not save the plugin setting: " .. tostring(err)
	end
	userCache = list
	fire()
	return true
end

local function projectPresets(): { Preset }
	local out = {}
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local folder = shared and shared:FindFirstChild("VFX")
	if not folder then
		return out
	end
	for _, module in folder:GetChildren() do
		if module:IsA("ModuleScript") then
			-- require a clone so edits synced by Rojo are seen (require caches by instance)
			local ok, def = pcall(function()
				return require(module:Clone() :: any)
			end)
			if ok and isDefinition(def) then
				table.insert(out, {
					name = module.Name,
					category = PROJECT_CATEGORY[module.Name] or "Utility",
					source = "project",
					definition = def,
					thumbnail = PresetStore.thumbnail(def),
				})
			end
		end
	end
	table.sort(out, function(a, b)
		return a.name < b.name
	end)
	return out
end

-- Library: downloaded VFX packs kept in ServerStorage.YunoLibrary/<Pack>/<Effect> (Studio only, never
-- sent to players). Each model holding particles is one preset (category "Library"); serialized once
-- and cached until the folder changes.
local ServerStorage = game:GetService("ServerStorage")
local libraryCache: { Preset }? = nil
local libraryWatch: RBXScriptConnection? = nil
local libraryErr: string? = nil

local function hasParticles(instance: Instance): boolean
	for _, d in instance:GetDescendants() do
		if d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") then
			return true
		end
	end
	return false
end

local function libraryPresets(): { Preset }
	local folder = ServerStorage:FindFirstChild("YunoLibrary")
	if not folder then
		libraryErr = nil
		return {}
	end
	if not libraryWatch then
		libraryWatch = folder.DescendantAdded:Connect(function()
			libraryCache = nil
		end)
		folder.DescendantRemoving:Connect(function()
			libraryCache = nil
		end)
	end
	if libraryCache then
		return libraryCache
	end
	-- 1.1.0: FindFirstChild instead of WaitForChild (a place with YunoLibrary but no VfxCodec hung list() forever)
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local codecModule = shared and shared:FindFirstChild("VfxCodec")
	if not codecModule or not codecModule:IsA("ModuleScript") then
		local message = "ServerStorage.YunoLibrary skipped: ReplicatedStorage.Shared.VfxCodec is missing (in BNW add it as src/shared/VfxCodec.luau so Rojo keeps it)"
		if libraryErr ~= message then
			warn("[Yuno Editor] " .. message)
		end
		libraryErr = message
		return {}
	end
	local okCodec, codec = pcall(require, codecModule :: any)
	if not okCodec or type(codec) ~= "table" or type(codec.serialize) ~= "function" then
		libraryErr = "ServerStorage.YunoLibrary skipped: ReplicatedStorage.Shared.VfxCodec could not be loaded (" .. tostring(if okCodec then "no serialize function" else codec) .. ")"
		warn("[Yuno Editor] " .. libraryErr)
		return {}
	end
	libraryErr = nil
	local out = {}
	for _, pack in folder:GetChildren() do
		for _, effect in pack:GetChildren() do
			if (effect:IsA("Model") or effect:IsA("BasePart") or effect:IsA("Folder")) and hasParticles(effect) then
				local ok, node = pcall(codec.serialize, effect)
				if ok and node then
					local def = { name = pack.Name .. " / " .. effect.Name, mode = "attach", duration = 0, root = node }
					table.insert(out, {
						name = def.name,
						category = "Library",
						source = "library",
						definition = def,
						thumbnail = PresetStore.thumbnail(def),
					})
				end
			end
		end
	end
	table.sort(out, function(a, b)
		return a.name < b.name
	end)
	libraryCache = out
	return out
end

-- Text of the last library problem (nil = the library listed fine or there is none).
function PresetStore.libraryError(): string?
	return libraryErr
end

-- Public API ---------------------------------------------------------------------------------------

function PresetStore.init(context: any)
	ctx = context
	userCache = nil
end

function PresetStore.list(): { Preset }
	local out: { Preset } = {}
	for _, p in BUILTIN do
		table.insert(out, {
			name = p.name,
			category = p.category,
			source = "builtin",
			definition = p.definition,
			thumbnail = PresetStore.thumbnail(p.definition),
		})
	end
	for _, p in projectPresets() do
		table.insert(out, p)
	end
	for _, p in libraryPresets() do
		table.insert(out, p)
	end
	for _, item in readUser() do
		table.insert(out, {
			name = item.name,
			category = "User",
			userCategory = item.category,
			source = "user",
			definition = item.definition,
			thumbnail = PresetStore.thumbnail(item.definition),
		} :: any)
	end
	return out
end

-- User presets win over built-ins of the same name (they are listed last, so search backwards).
function PresetStore.get(name: string): Preset?
	local list = PresetStore.list()
	for i = #list, 1, -1 do
		if list[i].name == name then
			return list[i]
		end
	end
	return nil
end

function PresetStore.load(name: string): any
	local p = PresetStore.get(name)
	return p and deepCopy(p.definition)
end

function PresetStore.isUser(name: string): boolean
	for _, item in readUser() do
		if item.name == name then
			return true
		end
	end
	return false
end

-- A free "Name 2", "Name 3" ... among user presets.
function PresetStore.uniqueName(base: string): string
	local name = base
	local n = 1
	while PresetStore.isUser(name) do
		n += 1
		name = base .. " " .. n
	end
	return name
end

function PresetStore.saveUser(name: string, def: any, category: string?): (boolean, string?)
	name = string.gsub(name or "", "^%s+", "")
	name = string.gsub(name, "%s+$", "")
	if name == "" then
		return false, "Give the preset a name"
	end
	if #name > 40 then
		return false, "The name is too long (40 characters at most)"
	end
	if not isDefinition(def) then
		return false, "There is no effect to save"
	end
	local list = table.clone(readUser())
	local copy = deepCopy(def)
	copy.name = name
	local entry = { name = name, category = category or "User", definition = copy }
	local replaced = false
	for i, item in list do
		if item.name == name then
			list[i] = entry
			replaced = true
			break
		end
	end
	if not replaced then
		if #list >= MAX_PRESETS then
			return false, string.format("You have %d presets, the most that can be stored. Delete one first.", MAX_PRESETS)
		end
		table.insert(list, entry)
	end
	return writeUser(list)
end

function PresetStore.deleteUser(name: string): (boolean, string?)
	local list = table.clone(readUser())
	for i, item in list do
		if item.name == name then
			table.remove(list, i)
			return writeUser(list)
		end
	end
	return false, "No user preset named " .. tostring(name)
end

function PresetStore.renameUser(old: string, new: string): (boolean, string?)
	if PresetStore.isUser(new) then
		return false, "A preset with that name already exists"
	end
	local def = nil
	for _, item in readUser() do
		if item.name == old then
			def = item
		end
	end
	if not def then
		return false, "No user preset named " .. tostring(old)
	end
	local ok, err = PresetStore.saveUser(new, def.definition, def.category)
	if not ok then
		return false, err
	end
	return PresetStore.deleteUser(old)
end

-- Writes src/shared/VFX/<Name>.json through tools/vfx_bridge.py (file names: letters, digits, _).
function PresetStore.saveToProject(name: string, def: any): (boolean, string?)
	local bridge = ctx and ctx.Core and ctx.Core.Bridge
	if not bridge or type(bridge.save) ~= "function" then
		return false, "The bridge is not available"
	end
	if not isDefinition(def) then
		return false, "There is no effect to save"
	end
	local fileName = string.gsub(name or "", "[^%w_]", "")
	if not string.match(fileName, "^%a") then
		fileName = "Preset" .. fileName
	end
	fileName = string.sub(fileName, 1, 40)
	local copy = deepCopy(def)
	copy.name = fileName
	local ok, result, err = pcall(bridge.save, fileName, copy)
	if not ok then
		return false, tostring(result)
	end
	if result == false then
		return false, tostring(err or "The bridge did not accept the file (is tools/vfx_bridge.py running?)")
	end
	return true, fileName
end

function PresetStore.changed(fn: () -> ()): () -> ()
	table.insert(listeners, fn)
	return function()
		local i = table.find(listeners, fn)
		if i then
			table.remove(listeners, i)
		end
	end
end

return PresetStore
