-- Scripted By 13xBlister Discord Acc:Berqt1
-- Programmatic API of the Yuno Editor: every builder tool as one call, each call = ONE undo step
-- (ChangeHistoryService recording; a failing call is cancelled and its changes reverted).
-- Instance lists accept nil (= the current Studio Selection), one Instance, or a list.
--
-- Reachable three ways (see docs/YUNO_EDITOR.md):
--   1. inside the plugin:  ctx.Build.Api.stairs({...})
--   2. from the command bar / MCP execute_luau (any plugin context), through the bridge the plugin creates:
--        local Y = require(game:GetService("CoreGui"):WaitForChild("YunoEditor"))
--        Y.stairs({ from = Vector3.new(0, 0, 0), to = Vector3.new(0, 10, 15) })
--      or directly: game:GetService("CoreGui").YunoEditorBridge:Invoke("stairs", {...})
--   3. _G.YunoEditor (only when the caller shares the plugin's Lua state)

local CoreGui = game:GetService("CoreGui")
local Selection = game:GetService("Selection")
local ServerStorage = game:GetService("ServerStorage")

local Util = require(script.Parent:WaitForChild("Util"))
local Ops = require(script.Parent:WaitForChild("Ops"))
local Gen = require(script.Parent:WaitForChild("Generators"))
local Scatter = require(script.Parent:WaitForChild("Scatter"))
local Bnw = require(script.Parent:WaitForChild("Bnw"))
local Extra = require(script.Parent:WaitForChild("Extra"))

local Api = {}

Api.VERSION = "1.1.0"
Api.BRIDGE_NAME = "YunoEditorBridge"
Api.CLIENT_NAME = "YunoEditor"

local record = Util.record
local list = Util.list

local function parts(value: any): { BasePart }
	return Util.parts(list(value))
end

local function firstPart(value: any): BasePart
	if typeof(value) == "Instance" then
		return value :: any
	end
	local p = parts(value)[1]
	assert(p, "select a part first")
	return p
end

-- Building tools ----------------------------------------------------------------------------------

function Api.move(targets: any, offset: Vector3, space: string?)
	return record("Move", Ops.move, list(targets), offset, space)
end

function Api.rotate(targets: any, axis: any, degrees: number, pivot: Vector3?, space: string?)
	return record("Rotate", Ops.rotate, list(targets), axis, degrees, pivot, space)
end

function Api.resize(targets: any, face: any, delta: number, both: boolean?)
	return record("Resize", Ops.resize, parts(targets), face, delta, both)
end

function Api.set(targets: any, property: string, value: any)
	return record("Set " .. tostring(property), Ops.setProperty, parts(targets), property, value)
end

function Api.paint(targets: any, color: Color3)
	return record("Paint", Ops.paint, parts(targets), color)
end

function Api.material(targets: any, material: any, variant: string?)
	return record("Material", Ops.material, parts(targets), material, variant)
end

function Api.surface(targets: any, surfaceType: any, face: any?)
	return record("Surface", Ops.surface, parts(targets), surfaceType, face)
end

function Api.anchor(targets: any, on: boolean?)
	return record("Anchor", Ops.anchor, parts(targets), on ~= false)
end

function Api.collide(targets: any, on: boolean?)
	return record("Collision", Ops.collide, parts(targets), on ~= false)
end

function Api.transparency(targets: any, value: number)
	return record("Transparency", Ops.transparency, parts(targets), value)
end

function Api.weld(targets: any)
	return record("Weld", Ops.weld, parts(targets))
end

function Api.unweld(targets: any)
	return record("Unweld", Ops.unweld, parts(targets))
end

function Api.group(targets: any, name: string?)
	return record("Group", Ops.group, list(targets), name)
end

function Api.ungroup(targets: any)
	return record("Ungroup", Ops.ungroup, list(targets))
end

function Api.duplicate(targets: any, offset: Vector3?)
	return record("Duplicate", Ops.duplicate, list(targets), offset)
end

function Api.delete(targets: any)
	return record("Delete", Ops.delete, list(targets))
end

function Api.add(targets: any, kind: string, props: { [string]: any }?)
	return record("Add " .. tostring(kind), Ops.add, parts(targets), kind, props)
end

-- Generators --------------------------------------------------------------------------------------

-- gapFill(a, b, opts?)  a / b = BasePart or { Vector3, Vector3 } edge; nil, nil = the first two selected parts
function Api.gapFill(a: any, b: any, opts: { [string]: any }?)
	if a == nil and b == nil then
		local sel = parts(nil)
		assert(#sel >= 2, "gapFill: select two parts (or pass two parts / edges)")
		a, b = sel[1], sel[2]
	end
	return record("Gap Fill", Gen.gapFill, a, b, opts)
end

function Api.resizeAlign(part: BasePart, face: any, target: any, opts: { [string]: any }?)
	return record("Resize Align", Gen.resizeAlign, part, face, target, opts)
end

function Api.stairs(opts: { [string]: any }?)
	return record("Stairs", Gen.stairs, opts or {})
end

function Api.redupe(targets: any, opts: { [string]: any }?)
	return record("ReDupe", Gen.redupe, list(targets), opts)
end

function Api.archimedes(part: any, opts: { [string]: any }?)
	local source = if typeof(part) == "Instance" then part else (list(part)[1])
	assert(source, "archimedes: select a part first")
	return record("Archimedes", Gen.archimedes, source, opts)
end

-- Scatter / details -------------------------------------------------------------------------------

-- brush(opts) one stamp; opts.assets defaults to the current selection, opts.position is required
function Api.brush(opts: { [string]: any })
	local o = table.clone(opts or {})
	if o.assets == nil then
		o.assets = list(nil)
	end
	if o.erase then
		return record("Brush Erase", Scatter.erase, o)
	end
	return record("Brush", Scatter.brush, o)
end

function Api.erase(opts: { [string]: any })
	return record("Brush Erase", Scatter.erase, opts)
end

-- details(folder?) -> templates of the detail library (ServerStorage.YunoDetails by default)
function Api.details(folder: Instance?)
	return Scatter.library(folder)
end

-- placeDetail(template | name, CFrame | Vector3, opts?)
function Api.placeDetail(template: any, where: any, opts: { [string]: any }?)
	if type(template) == "string" then
		local o = opts or {}
		local library = o.library or ServerStorage:FindFirstChild(Scatter.LIBRARY_NAME)
		local found = library and library:FindFirstChild(template)
		assert(found, "placeDetail: no detail named " .. template .. " in the library")
		template = found
	end
	return record("Place Detail", Scatter.placeDetail, template, where, opts)
end

-- Surfaces / terrain ------------------------------------------------------------------------------

function Api.texture(targets: any, opts: { [string]: any })
	return record("Easy Texture", Ops.texture, parts(targets), opts or {})
end

function Api.clearTextures(targets: any)
	return record("Clear Textures", Ops.clearTextures, parts(targets))
end

function Api.toWater(targets: any, opts: { [string]: any }?)
	return record("Part to Terrain", Ops.toWater, parts(targets), opts)
end

-- Particles ---------------------------------------------------------------------------------------

local particleCore: { [string]: any } = {}

function Api.setParticleCore(core: { [string]: any })
	particleCore = core or {}
end

-- particles("list") -> ({ name }, libraryError?)  libraryError = text when ServerStorage.YunoLibrary could not be
--                                                 listed (e.g. no ReplicatedStorage.Shared.VfxCodec); never hangs
-- particles("apply", presetName, targets?) -> created emitters / attachments
-- particles("open", effectName)          opens the effect in the Particles editor (project effects)
-- particles("emit", targets?, count = 20) emits every ParticleEmitter under the targets
function Api.particles(action: string, a: any, b: any)
	local store, model, State = particleCore.PresetStore, particleCore.EffectModel, particleCore.State
	if action == "list" then
		assert(store, "particles: PresetStore is not loaded")
		local names = {}
		for _, preset in store.list() do
			table.insert(names, preset.name)
		end
		return names, (if store.libraryError then store.libraryError() else nil)
	elseif action == "apply" then
		assert(store and model, "particles: the particle core is not loaded")
		local def = store.load(a)
		assert(def, "particles: no preset named " .. tostring(a))
		local created = {}
		record("Apply particles " .. tostring(a), function()
			for _, target in list(b) do
				local effect = model.fromDefinition(def)
				assert(effect, "particles: the preset could not be built (is ReplicatedStorage.Shared.VfxCodec in this place?)")
				for _, inst in model.applyTo(effect, target) do
					table.insert(created, inst)
				end
				effect:Destroy()
			end
		end)
		return created
	elseif action == "open" then
		assert(State, "particles: State is not loaded")
		State.set("effectName", a)
		State.set("section", "particles")
		State.set("command", { cmd = "preview", name = a, id = os.clock() })
		if particleCore.open then
			particleCore.open()
		end
		return true
	elseif action == "emit" then
		local count = 0
		for _, root in list(a) do
			for _, d in { root, table.unpack(root:GetDescendants()) } do
				if d:IsA("ParticleEmitter") then
					d:Emit(b or 20)
					count += 1
				end
			end
		end
		return count
	end
	error("particles: unknown action " .. tostring(action) .. " (list | apply | open | emit)", 0)
end

-- BNW tools (Core/Build/Bnw) -----------------------------------------------------------------------
-- scope = "place" (whole place) | nil (Selection) | Instance | list

local function bnwRoots(scope: any): { Instance }
	return Bnw.roots(if scope == nil then "selection" else scope)
end

-- securityScan(scope?, { signature = true }?) -> (results, stats); read-only
function Api.securityScan(scope: any, opts: { [string]: any }?)
	return Bnw.securityScan(bnwRoots(scope), opts)
end

-- deleteFlagged(scope?, minSeverity = "high") -> count; scans again, deletes flagged scripts (never signature-only ones)
function Api.deleteFlagged(scope: any, minSeverity: string?)
	local results = Bnw.securityScan(bnwRoots(scope))
	return record("Delete flagged scripts", Bnw.deleteFlagged, results, minSeverity)
end

function Api.stampSignatures(scope: any)
	return record("Stamp signature", Bnw.stampSignatures, bnwRoots(scope))
end

function Api.cleanModels(targets: any, opts: { [string]: any }?)
	return record("Model Cleaner", Bnw.cleanModels, list(targets), opts)
end

-- transferAppearance(source?, target?, opts?) nil, nil = first and second selected model
function Api.transferAppearance(source: Instance?, target: Instance?, opts: { [string]: any }?)
	if source == nil or target == nil then
		local sel = list(nil)
		source, target = sel[1], sel[2]
	end
	return record("Appearance transfer", Bnw.transferAppearance, source, target, opts)
end

function Api.paving(targets: any, opts: { [string]: any }?)
	return record("Paving", Bnw.applyPaving, parts(targets), opts)
end

function Api.matchTop(targets: any, ref: BasePart)
	return record("Match height", Bnw.matchTop, Util.roots(list(targets)), ref)
end

function Api.snapFlush(targets: any, ref: BasePart, face: any?)
	return record("Snap flush", Bnw.snapFlush, Util.roots(list(targets)), ref, face)
end

function Api.audit(opts: { [string]: any }?)
	return Bnw.audit(opts)
end

-- migrationInventory({ post = "http://127.0.0.1:34874" | true }?) -> (json, csv, posted?)
function Api.migrationInventory(opts: { [string]: any }?)
	local o = opts or {}
	local _, json, csv = Bnw.inventory(o)
	local posted = nil
	if o.post then
		posted = Bnw.post(if type(o.post) == "string" then o.post else nil, "/inventory", json)
	end
	return json, csv, posted
end

-- migrationApply(jsonText | table | "server", { dryRun = true, includeWorkspace = true, server? })
function Api.migrationApply(data: any, opts: { [string]: any }?)
	local o = opts or {}
	if data == "server" or data == nil then
		local ok, body = Bnw.get(o.server, "/idmap")
		assert(ok, "migration server not reachable: run  python tools/migrate/migrate_to_group.py serve  (" .. tostring(body) .. ")")
		data = body
	end
	local spec = Bnw.parseMapJson(data)
	if o.dryRun == false then
		return record("Migration apply", Bnw.applyMap, spec, o)
	end
	return Bnw.applyMap(spec, o)
end

function Api.gameIdsCheck(data: any?)
	return Bnw.checkIds(if data ~= nil then Bnw.parseMapJson(data) else nil)
end

-- v1.1.0 extras (Core/Build/Extra) --------------------------------------------------------------

-- importFbx({ confirm = true, r15 = true, place = true, position?, expectedHeight?, fixScale?, anchor?, name? })
-- Studio's own file picker (Plugin:ImportFbxRigAsync): the user picks ONE .fbx and confirms; never batched.
-- The imported meshes are uploaded to the user's account (CLAUDE.md section 2) -> confirm = true is required.
-- Placement (placeImported) is its own undo step; the import / upload itself cannot be undone.
function Api.importFbx(opts: { [string]: any }?)
	local o = opts or {}
	local model = Extra.importFbx(particleCore.plugin, o)
	if not model then
		return { cancelled = true, notes = { "no file imported (cancelled in the file picker)" } }
	end
	if o.place == false then
		return { cancelled = false, name = model.Name, path = model:GetFullName(), className = model.ClassName }
	end
	local report = record("Place imported FBX", Extra.placeImported, model, o)
	report.cancelled = false
	return report
end

-- placeImported(target?, { position = (5000,0,5000), expectedHeight?, fixScale = false, anchor?, name?, parent? }) -> report
-- target = nil -> first selected item (e.g. the model File > Import 3D just added)
function Api.placeImported(target: Instance?, opts: { [string]: any }?)
	local inst = target or list(nil)[1]
	assert(inst, "placeImported: select the imported model (or pass it)")
	return record("Place imported", Extra.placeImported, inst, opts)
end

-- vfxCodecCheck() -> report; read-only
function Api.vfxCodecCheck()
	return Extra.vfxCodecCheck()
end

-- rigCheck(rig? = ReplicatedStorage.CharacterRig.BNWFighterYBot, { expectedHeight = 6.09 }?) -> { ok, problems, warnings, stats }; read-only
function Api.rigCheck(rig: Instance?, opts: { [string]: any }?)
	return Extra.rigCheck(rig, opts)
end

-- signatureAudit(scope?) -> ({ { path, className } }, stats); read-only. scope = nil (selection) | "place" | Instance | list
function Api.signatureAudit(scope: any)
	return Extra.signatureAudit(bnwRoots(scope))
end

-- Misc --------------------------------------------------------------------------------------------

function Api.select(targets: any)
	Selection:Set(list(targets))
	return Selection:Get()
end

function Api.ping()
	return Api.VERSION
end

Api.FUNCTIONS = {
	"move(targets, offset: Vector3, space?: 'world'|'local')",
	"rotate(targets, axis: 'X'|'Y'|'Z'|Vector3, degrees, pivot?: Vector3, space?)",
	"resize(targets, face: 'Top'|..|'+X', delta, both?: boolean)",
	"set(targets, property, value)",
	"paint(targets, Color3)",
	"material(targets, Enum.Material|name, variant?)",
	"surface(targets, Enum.SurfaceType|name, face?)",
	"anchor(targets, on?) / collide(targets, on?) / transparency(targets, n)",
	"weld(targets) / unweld(targets) / group(targets, name?) / ungroup(models)",
	"duplicate(targets, offset?: Vector3) / delete(targets)",
	"add(targets, 'Mesh'|'Decal'|'Texture'|'PointLight'|'SpotLight'|'SurfaceLight'|'Fire'|'Smoke'|'Sparkles'|'Attachment', props?)",
	"gapFill(a?, b?, { thickness?, up?, parent?, material?, color? })",
	"resizeAlign(part, face, target: BasePart|Vector3, { targetFace?, mode = 'outer'|'inner'|'center' }?)",
	"stairs({ from?, to?, position?, direction?, type = 'straight'|'spiral', count, stepHeight, stepDepth, width, radius, turn, clockwise, solid, railing, railHeight, material, color, parent? })",
	"redupe(targets, { mode = 'linear'|'circular'|'grid', count, offset, rotation, scale, space, axis, angle, radius, center, orient, grid, spacing })",
	"archimedes(part, { angle = 15, count?, axis = 'Y', forward?, reverse?, alignment = 'inside'|'outside'|'center' })",
	"brush({ position, normal?, assets? (= selection), radius, density, spacing, rotation = {min,max}, scale = {min,max}, align, wobble, erase? })",
	"erase({ position, radius })",
	"details(folder?) -> templates / placeDetail(template|name, CFrame|Vector3, { randomRotation, scaleRange, scale, angle, align, normal, parent })",
	"texture(targets, { texture, faces = 'all'|{...}, studsPerTile = 4|Vector2, transparency, color, kind = 'Texture'|'Decal', replace = true, materialVariant? }) / clearTextures(targets)",
	"toWater(targets, { material = 'Water', deleteParts = true })",
	"particles('list') | particles('apply', preset, targets?) | particles('open', name) | particles('emit', targets?, count?)",
	"securityScan(scope?, { signature })  scope = nil (selection) | 'place' -> (results, stats) / deleteFlagged(scope?, minSeverity?)",
	"stampSignatures(scope?) -> (stamped, alreadyOk)",
	"cleanModels(targets, { scripts, remotes, guis, sounds, prompts, anchor, decor, shadows, shadowSize, fidelity = 'Box'|'Hull'|'Keep' })",
	"transferAppearance(source?, target?, { clothes, face, bodyColors, accessories, replace })",
	"paving(targets, { variant = 'BNW_SidewalkPaver', fallback = 'Pavement' }) / matchTop(targets, refPart) / snapFlush(targets, refPart, face?)",
	"audit({ minY = -50 }) -> report",
	"migrationInventory({ post = true | url }?) -> (json, csv, posted)",
	"migrationApply(json | table | 'server', { dryRun = true, includeWorkspace = true, server? }) -> report",
	"gameIdsCheck(json?) -> report",
	"importFbx({ confirm = true, r15 = true, place = true, position?, expectedHeight?, fixScale?, anchor?, name? }) -> report  (ONE file, Studio file picker; meshes are uploaded)",
	"placeImported(target?, { position = (5000,0,5000), expectedHeight?, fixScale = false, anchor?, name?, parent? }) -> report",
	"vfxCodecCheck() -> report / rigCheck(rig? = CharacterRig.BNWFighterYBot, { expectedHeight }?) -> { ok, problems, warnings, stats }",
	"signatureAudit(scope?) -> ({ { path, className } }, stats)",
	"select(targets) / ping() / help()",
}

function Api.help(): string
	return "Yuno Editor API " .. Api.VERSION .. " (targets = nil for the selection, an Instance or a list):\n  " .. table.concat(Api.FUNCTIONS, "\n  ")
end

-- Bridge ------------------------------------------------------------------------------------------

local CLIENT_SOURCE = [[
-- Yuno Editor client helper (made by the Yuno Editor plugin; not saved with the place).
-- local Y = require(game:GetService("CoreGui"):WaitForChild("YunoEditor"));  Y.stairs({ ... });  print(Y.help())
local bridge = script.Parent:WaitForChild("YunoEditorBridge", 10)
assert(bridge, "Yuno Editor bridge not found: is the Yuno Editor plugin loaded?")
return setmetatable({}, {
	__index = function(self, name)
		local fn = function(...)
			return bridge:Invoke(name, ...)
		end
		rawset(self, name, fn)
		return fn
	end,
})
]]

local served: { Instance } = {}

local function canServe(name: string): boolean
	return type((Api :: any)[name]) == "function" and name ~= "serve" and name ~= "unserve" and name ~= "setParticleCore"
end

-- Creates CoreGui.YunoEditorBridge (BindableFunction) and CoreGui.YunoEditor (client ModuleScript).
function Api.serve()
	Api.unserve()
	for _, old in { CoreGui:FindFirstChild(Api.BRIDGE_NAME), CoreGui:FindFirstChild(Api.CLIENT_NAME) } do
		if old then
			pcall(old.Destroy, old)
		end
	end
	local bridge = Instance.new("BindableFunction")
	bridge.Name = Api.BRIDGE_NAME
	bridge.Archivable = false
	bridge.OnInvoke = function(name: string, ...: any)
		assert(type(name) == "string" and canServe(name), "Yuno Editor: unknown function " .. tostring(name) .. "\n" .. Api.help())
		return (Api :: any)[name](...)
	end
	bridge.Parent = CoreGui
	table.insert(served, bridge)
	local ok, err = pcall(function()
		local client = Instance.new("ModuleScript")
		client.Name = Api.CLIENT_NAME
		client.Archivable = false
		client.Source = CLIENT_SOURCE
		client.Parent = CoreGui
		table.insert(served, client)
	end)
	if not ok then
		warn("[Yuno Editor] client helper module not created: " .. tostring(err))
	end
	_G.YunoEditor = Api
end

function Api.unserve()
	for _, inst in served do
		pcall(inst.Destroy, inst)
	end
	table.clear(served)
	if _G.YunoEditor == Api then
		_G.YunoEditor = nil
	end
end

return Api
