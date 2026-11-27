-- Scripted By 13xBlister Discord Acc:Berqt1
-- Link to the local Yuno bridge (tools/vfx_bridge.py, http://127.0.0.1:34873 by default).
-- Started once by init.server.luau; sections reach it as ctx.Core.Bridge.
--
--   Bridge.VERSION                         plugin build version, sent as ?v= so `vfx_bridge.py status` shows it
--   Bridge.start({ isActive = () -> boolean, onOpen = () -> () })
--                                          poll loop: every 1 s while isActive() (widget open), every 3 s otherwise;
--                                          `onOpen` is called for a "preview" command (opens the widget)
--   Bridge.stop()
--   Bridge.setPort(port: number)           (Settings section; also the "bridgePort" setting)
--   Bridge.url() -> string
--   Bridge.ping() -> (ok: boolean, data: { ok, effects: { string } }?)
--   Bridge.poll() -> { { cmd: string, name: string } }?    queued commands (nil when offline)
--   Bridge.save(name, def) -> (ok: boolean, err: string?)  POST /save?name=<name>, body = VfxCodec definition
--   Bridge.status() -> "online" | "offline" | "unknown"
--   Bridge.onStatus(fn(status)) -> disconnect
--
-- Commands are dispatched through State: State "effectName" = name and State "command" =
-- { cmd = "preview" | "play", name = name, id = n } (a fresh table each time, so listeners always fire).
-- "preview" also switches State "section" to "particles". Polling stops while State "liveSync" == false.

local HttpService = game:GetService("HttpService")

local State = require(script.Parent:WaitForChild("State"))

local Bridge = {}

Bridge.VERSION = "2.1.0"
Bridge.DEFAULT_PORT = 34873

local port = Bridge.DEFAULT_PORT
local status = "unknown"
local listeners: { (string) -> () } = {}
local running = false
local generation = 0
local commandId = 0

local function setStatus(value: string)
	if value == status then
		return
	end
	status = value
	State.set("bridgeStatus", value)
	for _, fn in table.clone(listeners) do
		task.spawn(fn, value)
	end
end

function Bridge.url(): string
	return "http://127.0.0.1:" .. tostring(port)
end

function Bridge.setPort(value: number)
	value = math.floor(tonumber(value) or Bridge.DEFAULT_PORT)
	if value < 1 or value > 65535 then
		value = Bridge.DEFAULT_PORT
	end
	if value ~= port then
		port = value
		setStatus("unknown")
	end
end

function Bridge.status(): string
	return status
end

function Bridge.onStatus(fn: (string) -> ()): () -> ()
	table.insert(listeners, fn)
	return function()
		local index = table.find(listeners, fn)
		if index then
			table.remove(listeners, index)
		end
	end
end

local function request(method: string, path: string, body: any?): (boolean, any)
	local ok, result = pcall(function()
		local response = HttpService:RequestAsync({
			Url = Bridge.url() .. path,
			Method = method,
			Headers = { ["Content-Type"] = "application/json" },
			Body = if body ~= nil then HttpService:JSONEncode(body) else nil,
		})
		if not response.Success then
			error(tostring(response.StatusCode) .. " " .. tostring(response.Body), 0)
		end
		return HttpService:JSONDecode(response.Body)
	end)
	setStatus(if ok then "online" else "offline")
	return ok, result
end

local function versionQuery(): string
	return "v=" .. HttpService:UrlEncode(Bridge.VERSION)
end

function Bridge.ping(): (boolean, any)
	local ok, result = request("GET", "/ping?" .. versionQuery())
	return ok, if ok then result else nil
end

function Bridge.poll(): { { cmd: string, name: string } }?
	local ok, result = request("GET", "/commands?" .. versionQuery())
	if not ok or type(result) ~= "table" then
		return nil
	end
	return result.commands or {}
end

function Bridge.save(name: string, def: any): (boolean, string?)
	if type(name) ~= "string" or not string.match(name, "^[A-Za-z][A-Za-z0-9_]*$") then
		return false, "Effect names must start with a letter and use only letters, digits and _"
	end
	local ok, result = request("POST", "/save?name=" .. HttpService:UrlEncode(name), def)
	if ok and type(result) == "table" and result.ok then
		return true, nil
	end
	if not ok then
		return false, "Bridge offline: run  python tools/vfx_bridge.py  (" .. tostring(result) .. ")"
	end
	return false, tostring(type(result) == "table" and result.error or "save failed")
end

local function dispatch(command: any, onOpen: (() -> ())?)
	if type(command) ~= "table" or type(command.name) ~= "string" then
		return
	end
	if command.cmd ~= "preview" and command.cmd ~= "play" then
		return
	end
	commandId += 1
	State.set("effectName", command.name)
	if command.cmd == "preview" then
		if onOpen then
			pcall(onOpen)
		end
		State.set("section", "particles")
	end
	State.set("command", { cmd = command.cmd, name = command.name, id = commandId })
end

function Bridge.start(opts: { isActive: (() -> boolean)?, onOpen: (() -> ())? }?)
	if running then
		return
	end
	running = true
	generation += 1
	local mine = generation
	local options = opts or {}
	task.spawn(function()
		local lastPoll = 0
		while running and generation == mine do
			local active = if options.isActive then options.isActive() else true
			local interval = if active then 1 else 3
			if os.clock() - lastPoll >= interval and State.get("liveSync") ~= false then
				lastPoll = os.clock()
				local commands = Bridge.poll()
				for _, command in commands or {} do
					dispatch(command, options.onOpen)
				end
			end
			task.wait(1)
		end
	end)
end

function Bridge.stop()
	running = false
	generation += 1
	table.clear(listeners)
end

return Bridge
