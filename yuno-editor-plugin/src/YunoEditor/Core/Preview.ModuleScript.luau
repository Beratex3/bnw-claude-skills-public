-- Scripted By 13xBlister Discord Acc:Berqt1
-- Preview stage: the open effect lives in Workspace.YunoPreview (Archivable = false, never saved with
-- the place) in front of the camera or at the selection, and is replayed in a loop:
--   burst emitters (EmitCount > 0) fire their count after EmitDelay, again after lifetime + a gap;
--   continuous emitters (EmitCount 0, Enabled) emit, for EmitDuration when it is set.
-- Pause / stop / hidden widget work through temporary overrides (TimeScale, Enabled) that are put
-- back before anything is saved (`withOriginals`) and as soon as the user edits that property.
-- One loop task at most; nothing emits while the widget is hidden.

local Workspace = game:GetService("Workspace")

local State = require(script.Parent.State)

local Preview = {}

local STAGE = "YunoPreview"
local GAP = 0.6

local host: any = nil
local stage: Folder? = nil
local current: Instance? = nil
local mode: "playing" | "paused" | "stopped" = "stopped"
local loopTask: thread? = nil
local cycle = 0 -- bumps on every (re)start so stale delayed emits do nothing
local connections: { RBXScriptConnection } = {}
local stateDisconnects: { () -> () } = {}

-- overrides[instance][prop] = { original = value, value = value }
local overrides: { [Instance]: { [string]: { original: any, value: any } } } = {}
local watchers: { [Instance]: { [string]: RBXScriptConnection } } = {}

-- Visibility ---------------------------------------------------------------------------------------

local function visible(): boolean
	if host and host.widget then
		return host.widget.Enabled
	end
	-- test harness (no widget): App / init keep "widgetOpen" (and optionally "visible") in State
	return State.get("widgetOpen") ~= false and State.get("visible") ~= false
end

-- Overrides --------------------------------------------------------------------------------------

local function setOverride(instance: Instance, prop: string, value: any)
	local list = overrides[instance]
	if not list then
		list = {}
		overrides[instance] = list
	end
	local entry = list[prop]
	if not entry then
		entry = { original = (instance :: any)[prop], value = value }
		list[prop] = entry
		watchers[instance] = watchers[instance] or {}
		watchers[instance][prop] = instance:GetPropertyChangedSignal(prop):Connect(function()
			local e = overrides[instance] and overrides[instance][prop]
			if e and (instance :: any)[prop] ~= e.value then
				-- the user (inspector, undo, Explorer) changed it: that is the real value now
				overrides[instance][prop] = nil
				local w = watchers[instance] and watchers[instance][prop]
				if w then
					w:Disconnect()
					watchers[instance][prop] = nil
				end
			end
		end)
	end
	entry.value = value
	if (instance :: any)[prop] ~= value then
		(instance :: any)[prop] = value
	end
end

local function clearOverride(instance: Instance, prop: string)
	local list = overrides[instance]
	local entry = list and list[prop]
	if not entry then
		return
	end
	list[prop] = nil
	local w = watchers[instance] and watchers[instance][prop]
	if w then
		w:Disconnect()
		watchers[instance][prop] = nil
	end
	if instance.Parent and (instance :: any)[prop] ~= entry.original then
		(instance :: any)[prop] = entry.original
	end
end

local function clearAllOverrides()
	for instance, list in overrides do
		for prop in list do
			clearOverride(instance, prop)
		end
	end
	table.clear(overrides)
	for _, list in watchers do
		for _, c in list do
			c:Disconnect()
		end
	end
	table.clear(watchers)
end

-- The real (saved) value of a property, ignoring a preview override.
local function original(instance: Instance, prop: string): any
	local entry = overrides[instance] and overrides[instance][prop]
	if entry then
		return entry.original
	end
	return (instance :: any)[prop]
end

-- Stage --------------------------------------------------------------------------------------------

local function getStage(): Folder
	if stage and stage.Parent == Workspace then
		return stage
	end
	local existing = Workspace:FindFirstChild(STAGE)
	if existing and existing:IsA("Folder") then
		stage = existing
	else
		local f = Instance.new("Folder")
		f.Name = STAGE
		f.Archivable = false
		f.Parent = Workspace
		stage = f
	end
	return stage :: Folder
end

local function cameraSpot(): CFrame
	local cam = Workspace.CurrentCamera
	if not cam then
		return CFrame.new(0, 5, 0)
	end
	local look = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
	local pos = cam.CFrame.Position + look * 14
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { getStage() }
	local hit = Workspace:Raycast(pos + Vector3.new(0, 20, 0), Vector3.new(0, -60, 0), params)
	if hit then
		pos = hit.Position + Vector3.new(0, 3, 0)
	end
	return CFrame.lookAt(pos, pos + look)
end

local function selectionSpot(): CFrame?
	local list = if host and host.selection and host.selection.get then host.selection.get() else {}
	for _, s in list or {} do
		if stage and s:IsDescendantOf(stage) then
			continue
		end
		if s:IsA("BasePart") then
			return s.CFrame
		elseif s:IsA("Attachment") then
			return s.WorldCFrame
		elseif s:IsA("Model") then
			return s:GetPivot()
		end
	end
	return nil
end

local function spot(): CFrame
	local where = if host and host.getSetting then host.getSetting("previewSpot") else nil
	if where == "selection" then
		local cf = selectionSpot()
		if cf then
			return cf
		end
	end
	return cameraSpot()
end

local function place(root: Instance, cf: CFrame)
	if root:IsA("BasePart") then
		root.CFrame = cf
	elseif root:IsA("Model") then
		root:PivotTo(cf)
	end
end

-- Emission ---------------------------------------------------------------------------------------

local function emitters(): { ParticleEmitter }
	local out = {}
	if current then
		for _, d in current:GetDescendants() do
			if d:IsA("ParticleEmitter") then
				table.insert(out, d)
			end
		end
	end
	return out
end

local function isBurst(e: ParticleEmitter): boolean
	local count = e:GetAttribute("EmitCount")
	return type(count) == "number" and count > 0
end

local function lifetime(): number
	local longest = 0.3
	if current then
		for _, d in current:GetDescendants() do
			if d:IsA("ParticleEmitter") then
				local start = (d:GetAttribute("EmitDelay") or 0) + (d:GetAttribute("EmitDuration") or 0)
				longest = math.max(longest, start + d.Lifetime.Max)
			elseif d:IsA("Trail") then
				longest = math.max(longest, d.Lifetime)
			end
		end
	end
	return math.min(longest, 20)
end

-- One pass of the effect: bursts after their delay, timed continuous emitters on and off.
local function fireCycle()
	if not current or not visible() then
		return
	end
	local my = cycle
	for _, e in emitters() do
		local delay = e:GetAttribute("EmitDelay") or 0
		if isBurst(e) then
			local count = e:GetAttribute("EmitCount")
			task.delay(delay, function()
				if my == cycle and mode == "playing" and e.Parent and visible() then
					e:Emit(count)
				end
			end)
		elseif original(e, "Enabled") then
			local span = e:GetAttribute("EmitDuration") or 0
			if delay > 0 or span > 0 then
				setOverride(e, "Enabled", delay <= 0)
				if delay > 0 then
					task.delay(delay, function()
						if my == cycle and mode == "playing" and e.Parent then
							setOverride(e, "Enabled", true)
						end
					end)
				end
				if span > 0 then
					task.delay(delay + span, function()
						if my == cycle and mode == "playing" and e.Parent then
							setOverride(e, "Enabled", false)
						end
					end)
				end
			end
		end
	end
end

local function startLoop()
	if loopTask then
		return
	end
	loopTask = task.spawn(function()
		while mode == "playing" and current do
			fireCycle()
			task.wait(math.max(1, lifetime() + GAP))
		end
		loopTask = nil
	end)
end

-- Puts the overrides the current mode / visibility needs on the effect.
local function applyMode()
	if not current then
		return
	end
	local hidden = not visible()
	for _, d in current:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			if mode == "stopped" or hidden then
				setOverride(d, "Enabled", false)
				clearOverride(d, "TimeScale")
			elseif mode == "paused" then
				setOverride(d, "TimeScale", 0)
			else
				clearOverride(d, "TimeScale")
				local timed = (d:GetAttribute("EmitDelay") or 0) > 0 or (d:GetAttribute("EmitDuration") or 0) > 0
				if not timed or isBurst(d) then
					clearOverride(d, "Enabled")
				end
			end
		elseif d:IsA("Beam") or d:IsA("Trail") then
			if mode == "stopped" or hidden then
				setOverride(d, "Enabled", false)
			else
				clearOverride(d, "Enabled")
			end
		end
	end
end

-- API ------------------------------------------------------------------------------------------------

-- Called by the sections with ctx.host (safe to call more than once).
function Preview.init(h: any)
	if host == h then
		return
	end
	host = h
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	for _, d in stateDisconnects do
		d()
	end
	table.clear(stateDisconnects)
	local function onVisibility()
		if not visible() then
			cycle += 1
		end
		applyMode()
		if visible() and mode == "playing" then
			startLoop()
		end
	end
	if host and host.widget then
		table.insert(connections, host.widget:GetPropertyChangedSignal("Enabled"):Connect(onVisibility))
	end
	table.insert(stateDisconnects, State.changed("visible", onVisibility))
	table.insert(stateDisconnects, State.changed("widgetOpen", onVisibility))
end

-- Puts `effect` on the stage (the instance itself when it is unparented or already staged, a copy
-- otherwise) and returns the staged instance. Any other staged effect is removed.
function Preview.show(effect: Instance): Instance
	local folder = getStage()
	local staged = effect
	if effect.Parent ~= nil and effect.Parent ~= folder then
		local was = effect.Archivable
		effect.Archivable = true
		staged = effect:Clone()
		effect.Archivable = was
	end
	if current ~= staged then
		clearAllOverrides()
		cycle += 1
	end
	for _, child in folder:GetChildren() do
		if child ~= staged then
			child:Destroy()
		end
	end
	if staged.Parent ~= folder then
		place(staged, spot())
		staged.Parent = folder
	end
	current = staged
	applyMode()
	return staged
end

-- Moves the staged effect to the preview spot again.
function Preview.moveHere()
	if current then
		place(current, spot())
	end
end

function Preview.current(): Instance?
	return if current and current.Parent then current else nil
end

function Preview.isStaged(instance: Instance): boolean
	return stage ~= nil and instance:IsDescendantOf(stage)
end

-- The real value of a property while the preview overrides it (Enabled / TimeScale), for the inspector.
function Preview.original(instance: Instance, prop: string): any
	return original(instance, prop)
end

function Preview.mode(): string
	return mode
end

function Preview.play()
	if not current then
		return
	end
	mode = "playing"
	cycle += 1
	State.set("playing", true)
	applyMode()
	if loopTask then
		-- restart the cycle now instead of waiting for the old loop's wait
		fireCycle()
	else
		startLoop()
	end
end

function Preview.pause()
	if mode ~= "playing" then
		return
	end
	mode = "paused"
	cycle += 1
	State.set("playing", false)
	applyMode()
end

function Preview.stop()
	mode = "stopped"
	cycle += 1
	State.set("playing", false)
	applyMode()
	Preview.clear()
end

function Preview.clear()
	for _, e in emitters() do
		e:Clear()
	end
end

-- Fires every burst emitter once (and 10 particles of each continuous one).
function Preview.burst()
	if not current or not visible() then
		return
	end
	if mode == "stopped" then
		-- emitting needs the emitters awake; a burst keeps the effect stopped otherwise
		for _, e in emitters() do
			clearOverride(e, "TimeScale")
		end
	elseif mode == "paused" then
		mode = "playing"
		State.set("playing", true)
		applyMode()
		startLoop()
	end
	for _, e in emitters() do
		local count = e:GetAttribute("EmitCount")
		if type(count) == "number" and count > 0 then
			e:Emit(count)
		else
			e:Emit(10)
		end
	end
end

-- Runs `fn` with every preview override put back (save, serialize, apply, duplicate), then
-- re-applies the current mode.
function Preview.withOriginals(fn: () -> any): any
	clearAllOverrides()
	local ok, result = pcall(fn)
	applyMode()
	if not ok then
		error(result, 0)
	end
	return result
end

-- Removes the staged effect (not the stage).
function Preview.hide()
	clearAllOverrides()
	cycle += 1
	mode = "stopped"
	State.set("playing", false)
	if current then
		current:Destroy()
	end
	current = nil
end

-- Removes everything: the stage, the loop, the listeners.
function Preview.destroy()
	clearAllOverrides()
	cycle += 1
	mode = "stopped"
	current = nil
	if stage then
		stage:Destroy()
		stage = nil
	end
	local leftover = Workspace:FindFirstChild(STAGE)
	if leftover then
		leftover:Destroy()
	end
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	for _, d in stateDisconnects do
		d()
	end
	table.clear(stateDisconnects)
	host = nil
end

return Preview
