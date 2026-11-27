-- Scripted By 13xBlister Discord Acc:Berqt1
-- Interactive tool runtime of the Yuno Editor: one viewport tool at a time (Brush, Gap Fill, Resize Align,
-- Details ...). It takes the Studio mouse (plugin:Activate(true)), turns mouse / key events into calls on
-- the active tool spec and cleans every connection up when the tool stops. Nothing runs per frame:
-- only Mouse.Move / button / key events drive the tools.
--
--   Runtime.init(plugin)
--   Runtime.activate(spec)        spec = { id, onMove?(hit), onDown?(hit), onUp?(hit), onKey?(KeyCode, input),
--                                          onStop?(), exclude?: () -> { Instance }, ignoreWater?: boolean }
--   Runtime.deactivate()          also on Esc, when Studio picks another tool, and on unload
--   Runtime.current() -> string?  id of the active tool
--   Runtime.changed(fn(id?)) -> disconnect
--   Runtime.hit() -> Hit?         { position, normal, instance, material, distance } under the mouse
--   Runtime.ghosts() -> Folder    holder for previews (Camera child, Archivable = false, never saved)
--   Runtime.shift() / Runtime.ctrl() -> boolean

local UserInputService = game:GetService("UserInputService")

local Util = require(script.Parent:WaitForChild("Util"))

local Runtime = {}

export type Hit = { position: Vector3, normal: Vector3, instance: Instance, material: Enum.Material, distance: number }

local thePlugin: Plugin? = nil
local active: { [string]: any }? = nil
local connections: { RBXScriptConnection } = {}
local listeners: { (string?) -> () } = {}
local ghostFolder: Folder? = nil

function Runtime.init(p: Plugin?)
	thePlugin = p
end

function Runtime.available(): boolean
	return thePlugin ~= nil
end

local function notify(id: string?)
	for _, fn in table.clone(listeners) do
		task.spawn(fn, id)
	end
end

function Runtime.changed(fn: (string?) -> ()): () -> ()
	table.insert(listeners, fn)
	return function()
		local i = table.find(listeners, fn)
		if i then
			table.remove(listeners, i)
		end
	end
end

function Runtime.current(): string?
	return active and active.id
end

function Runtime.ghosts(): Folder
	local camera = workspace.CurrentCamera
	if ghostFolder and ghostFolder.Parent == camera then
		return ghostFolder
	end
	local folder = Instance.new("Folder")
	folder.Name = "YunoGhosts"
	folder.Archivable = false
	folder.Parent = camera
	ghostFolder = folder
	return folder
end

function Runtime.clearGhosts()
	if ghostFolder then
		ghostFolder:Destroy()
		ghostFolder = nil
	end
end

function Runtime.shift(): boolean
	return UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
end

function Runtime.ctrl(): boolean
	return UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
end

function Runtime.hit(): Hit?
	if not thePlugin or not active then
		return nil
	end
	local mouse = thePlugin:GetMouse()
	local ray = mouse.UnitRay
	local exclude = { Runtime.ghosts() }
	if active.exclude then
		local ok, extra = pcall(active.exclude)
		if ok and type(extra) == "table" then
			for _, inst in extra do
				table.insert(exclude, inst)
			end
		end
	end
	local result = Util.raycast(ray.Origin, ray.Direction * 5000, exclude, active.ignoreWater ~= false)
	if not result then
		return nil
	end
	return {
		position = result.Position,
		normal = result.Normal,
		instance = result.Instance,
		material = result.Material,
		distance = result.Distance,
	}
end

local function call(name: string, ...: any)
	local spec = active
	if spec and type(spec[name]) == "function" then
		local ok, err = pcall(spec[name], ...)
		if not ok then
			warn("[Yuno Editor] " .. tostring(spec.id) .. "." .. name .. ": " .. tostring(err))
		end
	end
end

function Runtime.deactivate(fromStudio: boolean?)
	local spec = active
	if not spec then
		return
	end
	active = nil
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	if type(spec.onStop) == "function" then
		pcall(spec.onStop)
	end
	Runtime.clearGhosts()
	if not fromStudio and thePlugin then
		pcall(thePlugin.Deactivate, thePlugin)
	end
	notify(nil)
end

function Runtime.activate(spec: { [string]: any })
	assert(thePlugin, "viewport tools need the Studio plugin (not available in this context)")
	Runtime.deactivate()
	active = spec
	local p = thePlugin :: Plugin
	p:Activate(true)
	local mouse = p:GetMouse()
	table.insert(
		connections,
		mouse.Move:Connect(function()
			call("onMove", Runtime.hit())
		end)
	)
	table.insert(
		connections,
		mouse.Button1Down:Connect(function()
			call("onDown", Runtime.hit())
		end)
	)
	table.insert(
		connections,
		mouse.Button1Up:Connect(function()
			call("onUp", Runtime.hit())
		end)
	)
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input, processed)
			if processed or input.UserInputType ~= Enum.UserInputType.Keyboard then
				return
			end
			if UserInputService:GetFocusedTextBox() then
				return
			end
			if input.KeyCode == Enum.KeyCode.Escape then
				Runtime.deactivate()
				return
			end
			call("onKey", input.KeyCode, input)
		end)
	)
	table.insert(
		connections,
		p.Deactivation:Connect(function()
			Runtime.deactivate(true)
		end)
	)
	notify(spec.id)
end

return Runtime
