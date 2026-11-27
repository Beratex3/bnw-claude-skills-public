-- Scripted By 13xBlister Discord Acc:Berqt1
-- Sounds: the sounds of Workspace.Library.Sounds (top folders become chips) and custom ids.
-- Play / stop a preview (a temporary, non-archivable Sound in SoundService, removed when it ends),
-- see the length, and attach a copy to the open effect (undoable). Nothing is polled: lengths
-- come from Sound.Loaded and the progress bar is a tween.

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Kit = require(script.Parent.Parent.Core.SectionKit)

local CUSTOM_SETTING = "customSounds"
local BARS = 28

local Sounds = {
	id = "sounds",
	title = "Sounds",
	icon = "sounds",
	order = 7,
}

local function formatTime(seconds: number): string
	if seconds <= 0 then
		return "--:--"
	end
	local s = math.floor(seconds + 0.5)
	return string.format("%d:%02d", s // 60, s % 60)
end

-- Stable bar heights from the sound id (a visual stand-in for a waveform; it also shows progress).
local function barHeights(id: string): { number }
	local seed = 0
	for i = 1, #id do
		seed = (seed * 31 + string.byte(id, i)) % 2147483647
	end
	local rng = Random.new(seed)
	local list = {}
	for i = 1, BARS do
		local envelope = math.sin(math.pi * (i - 0.5) / BARS) * 0.5 + 0.5
		table.insert(list, math.clamp(envelope * rng:NextNumber(0.35, 1), 0.15, 1))
	end
	return list
end

function Sounds.mount(container: Frame, ctx: any)
	local kit = Kit.new(ctx, container)
	local new = Kit.new_

	local group = "All"
	local query = ""
	local refresh: () -> ()
	local importSound: () -> ()

	-- sources ------------------------------------------------------------------------------------
	local function library(): Instance?
		local lib = workspace:FindFirstChild("Library")
		return lib and lib:FindFirstChild("Sounds")
	end

	local memoryCustom: { any } = {}
	local function readCustom(): { any }
		local raw = kit:setting(CUSTOM_SETTING)
		if type(raw) == "table" then
			local list = {}
			for _, e in raw do
				if type(e) == "table" and type(e.id) == "string" then
					table.insert(list, { id = e.id, name = tostring(e.name or e.id), length = tonumber(e.length) or 0 })
				end
			end
			return list
		end
		return memoryCustom
	end
	local function writeCustom(list: { any })
		if not kit:setSetting(CUSTOM_SETTING, list) then
			memoryCustom = list
		end
	end

	-- { name, path, group, id, sound?, custom? }
	local function collect(): ({ any }, { string })
		local out = {}
		local groups = { "All" }
		local root = library()
		if root then
			for _, folder in root:GetChildren() do
				if folder:IsA("Folder") or folder:IsA("Model") or folder:IsA("Configuration") then
					table.insert(groups, folder.Name)
				end
			end
			table.sort(groups, function(a, b)
				if a == "All" or b == "All" then
					return a == "All"
				end
				return a < b
			end)
			for _, d in root:GetDescendants() do
				if d:IsA("Sound") then
					local path = {}
					local p = d.Parent
					while p and p ~= root do
						table.insert(path, 1, p.Name)
						p = p.Parent
					end
					table.insert(out, {
						name = d.Name,
						path = table.concat(path, " / "),
						group = path[1] or "Other",
						id = d.SoundId,
						sound = d,
					})
				end
			end
			table.sort(out, function(a, b)
				if a.path ~= b.path then
					return a.path < b.path
				end
				return a.name < b.name
			end)
		end
		table.insert(groups, "Custom")
		for _, e in readCustom() do
			table.insert(out, { name = e.name, path = "Custom", group = "Custom", id = e.id, length = e.length, custom = true })
		end
		return out, groups
	end

	-- playback -----------------------------------------------------------------------------------
	local playing: { sound: Sound, entry: any, row: any }? = nil
	local rows: { any } = {}
	local rowConnections: { RBXScriptConnection } = {}

	local function stop()
		local p = playing
		playing = nil
		if p then
			p.sound:Destroy()
			if p.row then
				p.row.setPlaying(false)
			end
		end
	end

	local function play(entry: any, row: any)
		local wasThis = playing and playing.entry == entry
		stop()
		if wasThis then
			return
		end
		local s: Sound
		if entry.sound then
			s = entry.sound:Clone()
			for _, c in s:GetChildren() do
				c:Destroy() -- no scripts / effects of the original
			end
		else
			s = Instance.new("Sound")
			s.SoundId = entry.id
		end
		s.Name = "YunoSoundPreview"
		s.Archivable = false
		s.Looped = false
		s.Parent = SoundService
		local record = { sound = s, entry = entry, row = row }
		playing = record
		row.setPlaying(true)
		s.Ended:Connect(function()
			if playing == record then
				stop()
			end
		end)
		local function started()
			if playing == record then
				row.progress(s.TimeLength / math.max(s.PlaybackSpeed, 0.01))
			end
		end
		if s.IsLoaded then
			started()
		else
			s.Loaded:Once(started)
		end
		s:Play()
	end

	-- attaching ----------------------------------------------------------------------------------
	local function attach(entry: any)
		local effect = kit:effect()
		if not effect then
			kit:toast("Open an effect first (Effects), then attach a sound.", "error")
			return
		end
		local added: Sound? = nil
		local ok = kit:record("Attach sound " .. entry.name, function()
			local s: Sound
			if entry.sound then
				s = entry.sound:Clone()
				for _, c in s:GetChildren() do
					if c:IsA("BaseScript") then
						c:Destroy()
					end
				end
			else
				s = Instance.new("Sound")
				s.SoundId = entry.id
			end
			s.Name = entry.name
			s.Parent = effect
			added = s
		end)
		if ok and added then
			kit:select(added)
			kit:toast("Sound attached to " .. effect.Name, "success")
		end
	end

	-- layout -------------------------------------------------------------------------------------
	local parts = kit:frame({
		title = Sounds.title,
		placeholder = "Search sounds...",
		onSearch = function(text)
			query = string.lower(text)
			refresh()
		end,
		buttonText = "Import",
		buttonIcon = "plus",
		onButton = function()
			importSound()
		end,
	})
	local chipsHolder = parts.chips
	local currentGroups: { string } = {}

	local scroll = new("ScrollingFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4, ScrollBarImageColor3 = kit:color("stroke"),
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, parts.body)
	new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
	new("UIPadding", { PaddingRight = UDim.new(0, 6) }, scroll)

	local playIcon = kit:icon("play")
	local stopIcon = kit:icon("stop")

	local function makeRow(entry: any, order: number): any
		local frame = new("Frame", { BackgroundColor3 = kit:color("card"), Size = UDim2.new(1, 0, 0, 44), LayoutOrder = order }, scroll)
		kit:corner(frame, 6)
		local button = new("ImageButton", {
			BackgroundColor3 = kit:color("accent"), Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(8, 8),
			Image = "",
		}, frame)
		kit:corner(button, 14)
		-- the icon is a child so it can be smaller than the round button
		local icon = new("ImageLabel", {
			BackgroundTransparency = 1, Image = playIcon, ScaleType = Enum.ScaleType.Fit,
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(14, 14),
		}, button)
		local glyph = kit:label(button, {
			Text = if playIcon == "" then "▶" else "", TextXAlignment = Enum.TextXAlignment.Center, TextSize = 12,
			TextColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1),
		})
		local text = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(44, 4), Size = UDim2.new(0.42, -44, 1, -8) }, frame)
		kit:label(text, { Text = entry.name, TextSize = 13, Font = Enum.Font.GothamMedium })
		kit:label(text, { Text = entry.path, TextSize = 11, TextColor3 = kit:color("muted"), Position = UDim2.fromOffset(0, 18) })

		-- waveform bars + progress overlay
		local wave = new("Frame", { BackgroundTransparency = 1, Position = UDim2.new(0.42, 4, 0, 10), Size = UDim2.new(0.58, -96, 1, -20) }, frame)
		local function bars(parent: Instance, color: Color3)
			local heights = barHeights(entry.id)
			for i, h in heights do
				new("Frame", {
					BorderSizePixel = 0, BackgroundColor3 = color, AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new((i - 1) / BARS, 0, 0.5, 0), Size = UDim2.new(1 / BARS, -2, h, 0),
				}, parent)
			end
		end
		bars(wave, kit:color("stroke"))
		local fill = new("Frame", { BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.fromScale(0, 1) }, wave)
		local inner = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, fill)
		bars(inner, kit:color("accent"))
		local function syncInner()
			inner.Size = UDim2.fromOffset(wave.AbsoluteSize.X, wave.AbsoluteSize.Y)
		end
		wave:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncInner)
		syncInner()

		local duration = kit:label(frame, {
			Text = "--:--", TextSize = 12, TextColor3 = kit:color("muted"), TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -40, 0.5, 0), Size = UDim2.fromOffset(44, 18),
		})
		local menu = new("TextButton", {
			Text = "...", Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = kit:color("muted"), BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(28, 28),
		}, frame)

		local tween: Tween? = nil
		local row = {}
		function row.setPlaying(on: boolean)
			icon.Image = if on then stopIcon else playIcon
			glyph.Text = if (if on then stopIcon else playIcon) == "" then (if on then "■" else "▶") else ""
			if tween then
				tween:Cancel()
				tween = nil
			end
			fill.Size = UDim2.fromScale(0, 1)
		end
		function row.progress(seconds: number)
			if seconds > 0 then
				duration.Text = formatTime(seconds)
				tween = TweenService:Create(fill, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
				tween:Play()
			end
		end
		function row.setLength(seconds: number)
			duration.Text = formatTime(seconds)
		end

		button.Activated:Connect(function()
			play(entry, row)
		end)
		menu.Activated:Connect(function()
			local actions = {
				{ text = "Attach to effect", onClick = function() attach(entry) end },
				{ text = if playing and playing.entry == entry then "Stop" else "Play", onClick = function() play(entry, row) end },
			}
			if entry.custom then
				table.insert(actions, { text = "Remove from Custom", danger = true, onClick = function()
					local list = readCustom()
					for i, e in list do
						if e.id == entry.id then
							table.remove(list, i)
							break
						end
					end
					writeCustom(list)
					if playing and playing.entry == entry then
						stop()
					end
					refresh()
				end })
			end
			kit:menu(actions, menu)
		end)

		-- length: known now, or when the library sound finishes loading
		if entry.sound then
			local s = entry.sound :: Sound
			if s.TimeLength > 0 then
				row.setLength(s.TimeLength)
			else
				table.insert(rowConnections, s.Loaded:Connect(function()
					row.setLength(s.TimeLength)
				end))
			end
		elseif entry.length and entry.length > 0 then
			row.setLength(entry.length)
		end
		row.frame = frame
		return row
	end

	local emptyLabel: GuiObject? = nil
	local chipsRoot: GuiObject? = nil
	function refresh()
		stop()
		for _, c in rowConnections do
			c:Disconnect()
		end
		table.clear(rowConnections)
		for _, c in scroll:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		table.clear(rows)
		emptyLabel = nil
		local entries, groups = collect()
		if table.concat(groups, "|") ~= table.concat(currentGroups, "|") then
			currentGroups = groups
			if chipsRoot then
				chipsRoot:Destroy()
			end
			if not table.find(groups, group) then
				group = "All"
			end
			chipsRoot = kit:chips(chipsHolder, groups, group, function(name)
				group = name
				refresh()
			end)
		end
		local count = 0
		for i, entry in entries do
			local matchGroup = group == "All" or entry.group == group
			local matchQuery = query == "" or string.find(string.lower(entry.name .. " " .. entry.path), query, 1, true) ~= nil
			if matchGroup and matchQuery then
				count += 1
				table.insert(rows, makeRow(entry, i))
			end
		end
		if count == 0 then
			emptyLabel = kit:empty(scroll, if library() == nil and group ~= "Custom"
				then "Workspace.Library.Sounds was not found. Import a sound id instead."
				else "No sounds match.")
		end
	end

	function importSound()
		kit:prompt({
			title = "Import sound (audio asset id)",
			placeholder = "Sound id or rbxassetid://...",
			button = "Import",
			onSubmit = function(text)
				local id = Kit.normaliseId(text)
				if not id or string.sub(id, 1, 13) ~= "rbxassetid://" then
					return false, "Enter a number or an rbxassetid:// id"
				end
				local list = readCustom()
				for _, e in list do
					if e.id == id then
						return false, "Already in Custom"
					end
				end
				-- load it once to check the id and read its length
				local probe = Instance.new("Sound")
				probe.SoundId = id
				probe.Archivable = false
				probe.Parent = SoundService
				local status: Enum.AssetFetchStatus? = nil
				Kit.preload({ probe }, function(_, s)
					status = s
				end)
				local length = probe.TimeLength
				probe:Destroy()
				if status ~= Enum.AssetFetchStatus.Success then
					return false, "This id did not load as audio (or the experience may not use it)."
				end
				table.insert(list, 1, { id = id, name = "Sound " .. string.match(id, "%d+$"), length = length })
				writeCustom(list)
				group = "Custom"
				currentGroups = {} -- rebuild chips with Custom selected
				refresh()
				kit:toast("Sound added to Custom", "success")
				return true
			end,
		})
	end

	refresh()

	return {
		destroy = function()
			stop()
			for _, c in rowConnections do
				c:Disconnect()
			end
			kit:destroy()
			parts.root:Destroy()
		end,
		show = function()
			parts.root.Visible = true
			refresh() -- the library may have changed
		end,
		hide = function()
			stop()
			parts.root.Visible = false
		end,
	}
end

return Sounds
