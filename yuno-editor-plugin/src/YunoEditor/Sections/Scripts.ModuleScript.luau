-- Scripted By 13xBlister Discord Acc:Berqt1
-- Scripts: ready-made behaviour scripts for effects. Click inserts the template as a Script into the
-- open effect root (or the selected instance when no effect is open), undoable, and selects it.
-- Visual-only templates use RunContext Client so they run on every client wherever the effect is
-- (Workspace included); the others are server scripts (RunContext Legacy).

local ScriptEditorService = game:GetService("ScriptEditorService")

local Kit = require(script.Parent.Parent.Core.SectionKit)

local Scripts = {
	id = "scripts",
	title = "Scripts",
	icon = "scripts",
	order = 8,
}

type Template = { name: string, description: string, group: string, runContext: Enum.RunContext, source: string }

local TEMPLATES: { Template } = {
	{
		name = "AutoDestroy",
		description = "Destroys the effect once its particles, trails and sounds are done",
		group = "Effects",
		runContext = Enum.RunContext.Legacy,
		source = [==[
-- AutoDestroy: removes the effect (this script's parent) when everything in it has finished.
-- Attribute "Lifetime" (number, seconds) on this script overrides the computed time.

local effect = script.Parent

local function longestLifetime(): number
	local longest = 0
	for _, d in effect:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			local start = (d:GetAttribute("EmitDelay") or 0) + (d:GetAttribute("EmitDuration") or 0)
			longest = math.max(longest, start + d.Lifetime.Max)
		elseif d:IsA("Trail") then
			longest = math.max(longest, d.Lifetime)
		elseif d:IsA("Sound") and not d.Looped then
			longest = math.max(longest, d.TimeLength / math.max(d.PlaybackSpeed, 0.01))
		elseif d:IsA("Light") then
			longest = math.max(longest, d:GetAttribute("FadeTime") or 0)
		end
	end
	return longest
end

local lifetime = script:GetAttribute("Lifetime")
if type(lifetime) ~= "number" then
	lifetime = math.max(longestLifetime(), 0.5)
end

task.delay(lifetime, function()
	if effect.Parent then
		effect:Destroy()
	end
end)

]==],
	},
	{
		name = "EmitOnHit",
		description = "Emits the bursts when a character touches the effect part",
		group = "Emitters",
		runContext = Enum.RunContext.Legacy,
		source = [==[
-- EmitOnHit: when a character touches the effect part, every emitter emits its burst
-- (attribute "EmitCount" on the emitter, default 10; "EmitDelay" delays it).
-- Attribute "Cooldown" (seconds, default 0.5) on this script limits how often it fires.

local Players = game:GetService("Players")

local part = if script.Parent:IsA("BasePart") then script.Parent else script:FindFirstAncestorWhichIsA("BasePart")
if not part then
	warn("EmitOnHit needs to be inside a BasePart")
	return
end
part.CanTouch = true

local cooldown = script:GetAttribute("Cooldown") or 0.5
local last = 0

local function emitAll()
	for _, d in part:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			local count = d:GetAttribute("EmitCount")
			if type(count) ~= "number" or count <= 0 then
				count = 10
			end
			local delay = d:GetAttribute("EmitDelay") or 0
			if delay > 0 then
				task.delay(delay, d.Emit, d, count)
			else
				d:Emit(count)
			end
		elseif d:IsA("Sound") then
			d:Play()
		end
	end
end

part.Touched:Connect(function(hit)
	local character = hit:FindFirstAncestorWhichIsA("Model")
	if not character or not character:FindFirstChildOfClass("Humanoid") then
		return
	end
	if script:GetAttribute("PlayersOnly") and not Players:GetPlayerFromCharacter(character) then
		return
	end
	local now = os.clock()
	if now - last < cooldown then
		return
	end
	last = now
	emitAll()
end)

]==],
	},
	{
		name = "FollowPlayer",
		description = "Keeps the effect on the local player's character",
		group = "Utility",
		runContext = Enum.RunContext.Client,
		source = [==[
-- FollowPlayer: on each client, the effect follows that player's character every frame.
-- Attribute "Offset" (Vector3, studs) on this script moves it relative to the HumanoidRootPart.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local effect = script.Parent
local player = Players.LocalPlayer
if not player then
	return
end

local function pivot(cf: CFrame)
	if effect:IsA("BasePart") then
		effect.CFrame = cf
	elseif effect:IsA("Model") then
		effect:PivotTo(cf)
	end
end

if effect:IsA("BasePart") then
	effect.Anchored = true
	effect.CanCollide = false
end

RunService.RenderStepped:Connect(function()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local offset = script:GetAttribute("Offset")
		pivot(root.CFrame * CFrame.new(if typeof(offset) == "Vector3" then offset else Vector3.zero))
	end
end)

]==],
	},
	{
		name = "AttachToCharacter",
		description = "Welds the effect to a character's HumanoidRootPart",
		group = "Utility",
		runContext = Enum.RunContext.Legacy,
		source = [==[
-- AttachToCharacter: welds the effect part to a character so it moves with it (server).
-- Attribute "PlayerName" (string) on this script picks the player; when it is empty, the first
-- character that touches the effect part is used. Attribute "Offset" (Vector3) moves the effect.

local Players = game:GetService("Players")

local part = if script.Parent:IsA("BasePart") then script.Parent else script:FindFirstAncestorWhichIsA("BasePart")
if not part then
	warn("AttachToCharacter needs to be inside a BasePart")
	return
end

local attached = false

local function attach(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	if attached or not root or not root:IsA("BasePart") then
		return
	end
	attached = true
	local offset = script:GetAttribute("Offset")
	part.Anchored = false
	part.CanCollide = false
	part.Massless = true
	part.CFrame = root.CFrame * CFrame.new(if typeof(offset) == "Vector3" then offset else Vector3.zero)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
	if part.Parent ~= character then
		part.Parent = character
	end
end

local name = script:GetAttribute("PlayerName")
if type(name) == "string" and name ~= "" then
	local function watch(player: Player)
		if player.Name ~= name then
			return
		end
		if player.Character then
			attach(player.Character)
		end
		player.CharacterAdded:Connect(attach)
	end
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
else
	part.CanTouch = true
	part.Touched:Connect(function(hit)
		local character = hit:FindFirstAncestorWhichIsA("Model")
		if character and character:FindFirstChildOfClass("Humanoid") then
			attach(character)
		end
	end)
end

]==],
	},
	{
		name = "LoopEffect",
		description = "Replays the effect's bursts over and over",
		group = "Emitters",
		runContext = Enum.RunContext.Client,
		source = [==[
-- LoopEffect: replays every burst emitter of the effect on a loop (on each client).
-- Burst emitters use the attributes EmitCount (> 0) and EmitDelay; lights flash with FadeTime.
-- Attribute "Interval" (seconds, default 1.5) on this script sets the time between replays.

local TweenService = game:GetService("TweenService")

local effect = script.Parent

local function playOnce()
	for _, d in effect:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			local count = d:GetAttribute("EmitCount")
			if type(count) == "number" and count > 0 then
				task.delay(d:GetAttribute("EmitDelay") or 0, d.Emit, d, count)
			end
		elseif d:IsA("Light") then
			local fade = d:GetAttribute("FadeTime")
			if type(fade) == "number" and fade > 0 then
				local brightness = d:GetAttribute("BaseBrightness") or d.Brightness
				d:SetAttribute("BaseBrightness", brightness)
				d.Enabled = true
				d.Brightness = brightness
				TweenService:Create(d, TweenInfo.new(fade), { Brightness = 0 }):Play()
			end
		elseif d:IsA("Sound") then
			d:Play()
		end
	end
end

while effect.Parent do
	playOnce()
	task.wait(math.max(script:GetAttribute("Interval") or 1.5, 0.1))
end

]==],
	},
	{
		name = "RandomizeColor",
		description = "Gives emitters, beams, trails and lights a random colour",
		group = "Effects",
		runContext = Enum.RunContext.Client,
		source = [==[
-- RandomizeColor: picks a random hue and recolours every emitter, beam, trail, light and part of
-- the effect, keeping each colour sequence's brightness and saturation shape.
-- Attribute "Interval" (seconds) on this script: when > 0 the colour changes again every Interval.

local effect = script.Parent

local function shift(color: Color3, hue: number): Color3
	local _, s, v = color:ToHSV()
	return Color3.fromHSV(hue, math.max(s, 0.35), v)
end

local function recolor()
	local hue = math.random()
	for _, d in effect:GetDescendants() do
		if d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") then
			local keys = {}
			for _, k in d.Color.Keypoints do
				table.insert(keys, ColorSequenceKeypoint.new(k.Time, shift(k.Value, hue)))
			end
			d.Color = ColorSequence.new(keys)
		elseif d:IsA("Light") then
			d.Color = shift(d.Color, hue)
		elseif d:IsA("BasePart") and d.Material == Enum.Material.Neon then
			d.Color = shift(d.Color, hue)
		end
	end
end

recolor()
local interval = script:GetAttribute("Interval")
if type(interval) == "number" and interval > 0 then
	while effect.Parent do
		task.wait(interval)
		recolor()
	end
end

]==],
	},
	{
		name = "SizePulse",
		description = "Makes particle sizes and mesh parts pulse",
		group = "Effects",
		runContext = Enum.RunContext.Client,
		source = [==[
-- SizePulse: scales every emitter's Size curve and every mesh part (not the root) up and down.
-- Attributes on this script: "Amount" (0-1, default 0.25) and "Period" (seconds, default 1).

local RunService = game:GetService("RunService")

local effect = script.Parent
local amount = script:GetAttribute("Amount") or 0.25
local period = math.max(script:GetAttribute("Period") or 1, 0.05)

local emitters: { [ParticleEmitter]: { NumberSequenceKeypoint } } = {}
local parts: { [BasePart]: Vector3 } = {}
for _, d in effect:GetDescendants() do
	if d:IsA("ParticleEmitter") then
		emitters[d] = d.Size.Keypoints
	elseif d:IsA("BasePart") then
		parts[d] = d.Size
	end
end

local start = os.clock()
local connection
connection = RunService.Heartbeat:Connect(function()
	if not effect.Parent then
		connection:Disconnect()
		return
	end
	local scale = 1 + amount * math.sin((os.clock() - start) / period * math.pi * 2)
	for emitter, keys in emitters do
		local scaled = {}
		for _, k in keys do
			table.insert(scaled, NumberSequenceKeypoint.new(k.Time, k.Value * scale, k.Envelope * scale))
		end
		emitter.Size = NumberSequence.new(scaled)
	end
	for part, size in parts do
		part.Size = size * scale
	end
end)

]==],
	},
	{
		name = "PlaySoundOnEmit",
		description = "Plays the effect's sounds when it appears or emits",
		group = "Effects",
		runContext = Enum.RunContext.Client,
		source = [==[
-- PlaySoundOnEmit: plays every Sound in the effect when the effect appears, and again whenever
-- the effect's "Emit" attribute changes (set it from another script to replay).
-- A Sound's own "EmitDelay" attribute delays it.

local effect = script.Parent

local function playSounds()
	for _, d in effect:GetDescendants() do
		if d:IsA("Sound") then
			local delay = d:GetAttribute("EmitDelay") or 0
			if delay > 0 then
				task.delay(delay, d.Play, d)
			else
				d:Play()
			end
		end
	end
end

playSounds()
effect:GetAttributeChangedSignal("Emit"):Connect(playSounds)

]==],
	},
}

local NEW_SCRIPT = [==[
-- New effect script.
-- script.Parent is the effect (a BasePart root with Attachments, ParticleEmitters, Beams, ...).
-- Burst emitters keep their emit count in the "EmitCount" attribute and their delay in "EmitDelay".
-- RunContext: Client runs this on every client (visuals); Legacy / Server runs it on the server.

local effect = script.Parent

local function emitters(): { ParticleEmitter }
	local list = {}
	for _, d in effect:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			table.insert(list, d)
		end
	end
	return list
end

-- Example: emit every burst once.
for _, emitter in emitters() do
	local count = emitter:GetAttribute("EmitCount")
	if type(count) == "number" and count > 0 then
		emitter:Emit(count)
	end
end

]==]

function Scripts.mount(container: Frame, ctx: any)
	local kit = Kit.new(ctx, container)
	local new = Kit.new_

	local group = "All"
	local query = ""
	local refresh: () -> ()

	local function parentFor(): Instance?
		local effect = kit:effect()
		if effect then
			return effect
		end
		local selection = ctx.host and ctx.host.selection
		if selection and type(selection.get) == "function" then
			local ok, list = pcall(selection.get)
			if ok and type(list) == "table" and typeof(list[1]) == "Instance" then
				return list[1]
			end
		end
		return nil
	end

	local function setSource(s: Script, source: string): boolean
		local ok = pcall(function()
			(s :: any).Source = source
		end)
		if ok then
			return true
		end
		ok = pcall(function()
			ScriptEditorService:UpdateSourceAsync(s, function()
				return source
			end)
		end)
		return ok
	end

	local function insert(name: string, source: string, runContext: Enum.RunContext)
		local parent = parentFor()
		if not parent then
			kit:toast("Open an effect or select an instance first.", "error")
			return
		end
		local created: Script? = nil
		local sourceOk = true
		local ok = kit:record("Insert script " .. name, function()
			local s = Instance.new("Script")
			s.Name = name
			pcall(function()
				s.RunContext = runContext
			end)
			sourceOk = setSource(s, source)
			s.Parent = parent
			created = s
		end)
		if ok and created then
			kit:select(created)
			if sourceOk then
				kit:toast(name .. " added to " .. parent.Name, "success")
			else
				kit:toast("Script added, but its source could not be written here (plugin only).", "error")
			end
		end
	end

	local parts = kit:frame({
		title = Scripts.title,
		placeholder = "Search scripts...",
		onSearch = function(text)
			query = string.lower(text)
			refresh()
		end,
		buttonText = "New Script",
		buttonIcon = "plus",
		onButton = function()
			insert("EffectScript", NEW_SCRIPT, Enum.RunContext.Client)
		end,
	})
	kit:chips(parts.chips, { "All", "Emitters", "Effects", "Utility" }, group, function(name)
		group = name
		refresh()
	end)

	local scroll = new("ScrollingFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4, ScrollBarImageColor3 = kit:color("stroke"),
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, parts.body)
	new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
	new("UIPadding", { PaddingRight = UDim.new(0, 6) }, scroll)

	local function row(t: Template, order: number)
		local where = if t.runContext == Enum.RunContext.Client then "Client" else "Server"
		local function menu(anchor: GuiObject?)
			kit:menu({
				{ text = "Insert into effect", onClick = function() insert(t.name, t.source, t.runContext) end },
				{ text = "Insert (runs on " .. (if where == "Client" then "server" else "clients") .. ")", onClick = function()
					insert(t.name, t.source, if where == "Client" then Enum.RunContext.Legacy else Enum.RunContext.Client)
				end },
			}, anchor)
		end
		local root = kit:ui("ListRow", scroll, {
			title = t.name,
			subtitle = t.description,
			icon = "scripts",
			onClick = function()
				insert(t.name, t.source, t.runContext)
			end,
			onMenu = menu,
		})
		if not root then
			local b = new("TextButton", { Text = "", AutoButtonColor = true, BackgroundColor3 = kit:color("card"), Size = UDim2.new(1, 0, 0, 46) }, scroll)
			kit:corner(b, 6)
			kit:label(b, { Text = t.name, Font = Enum.Font.GothamMedium, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -60, 0, 18) })
			kit:label(b, { Text = t.description .. "  ·  " .. where, TextSize = 11, TextColor3 = kit:color("muted"), Position = UDim2.fromOffset(12, 24), Size = UDim2.new(1, -60, 0, 16) })
			local m = new("TextButton", {
				Text = "...", Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = kit:color("muted"), BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(28, 28),
			}, b)
			b.Activated:Connect(function()
				insert(t.name, t.source, t.runContext)
			end)
			m.Activated:Connect(function()
				menu(m)
			end)
			root = b
		end
		(root :: GuiObject).LayoutOrder = order
	end

	function refresh()
		for _, c in scroll:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local count = 0
		for i, t in TEMPLATES do
			if (group == "All" or t.group == group)
				and (query == "" or string.find(string.lower(t.name .. " " .. t.description), query, 1, true)) then
				count += 1
				row(t, i)
			end
		end
		if count == 0 then
			kit:empty(scroll, "No scripts match.")
		end
	end
	refresh()

	return {
		destroy = function()
			kit:destroy()
			parts.root:Destroy()
		end,
		show = function()
			parts.root.Visible = true
		end,
		hide = function()
			parts.root.Visible = false
		end,
	}
end

return Scripts
