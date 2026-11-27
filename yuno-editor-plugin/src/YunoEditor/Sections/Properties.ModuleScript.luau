-- Scripted By 13xBlister Discord Acc:Berqt1
-- Properties: the full inspector of State.target (ParticleEmitter, Beam, Trail, lights, Attachment,
-- parts, Sound), grouped like PropertySchema, with sliders, range bars, dropdowns, toggles, an asset
-- field with a thumbnail, colour pickers and NumberSequence / ColorSequence editors.
-- Also exports:
--   Properties.buildInspector(container, ctx, instance) -> { destroy, refresh }  (embedded by ParticleEditor)
--   Properties.kit(ctx)  small layout helpers over ctx.Ui shared by the B sections

local Properties = {
	id = "properties",
	title = "Properties",
	icon = "properties",
	order = 4,
}

-- Kit ----------------------------------------------------------------------------------------------

local FONT = Enum.Font.Gotham
local FONT_BOLD = Enum.Font.GothamMedium

local counters: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any

local function fmt(n: number): string
	return string.format("%g", math.floor(n * 1000 + 0.5) / 1000)
end

local function numbers(s: string): { number }
	local out = {}
	for x in string.gmatch(s, "-?%d*%.?%d+") do
		local v = tonumber(x)
		if v then
			table.insert(out, v)
		end
	end
	return out
end

function Properties.kit(ctx: any)
	local K = {}
	local Theme = ctx.Theme or {}

	function K.color(keys: { string }, fallback: Color3): Color3
		for _, key in keys do
			local c = (type(Theme.colors) == "table" and Theme.colors[key])
				or (type(Theme.Colors) == "table" and Theme.Colors[key])
				or (type(Theme.color) == "table" and Theme.color[key])
				or Theme[key]
			if typeof(c) == "Color3" then
				return c
			end
		end
		return fallback
	end

	K.C = {
		bg = K.color({ "background", "bg" }, Color3.fromRGB(18, 18, 22)),
		surface = K.color({ "surface", "panel", "card" }, Color3.fromRGB(28, 28, 34)),
		input = K.color({ "input", "field", "surface2", "elevated" }, Color3.fromRGB(38, 38, 46)),
		border = K.color({ "border", "stroke", "line" }, Color3.fromRGB(56, 56, 66)),
		text = K.color({ "text", "textPrimary", "fg" }, Color3.fromRGB(235, 235, 240)),
		dim = K.color({ "textDim", "textMuted", "muted", "textSecondary", "subtle" }, Color3.fromRGB(150, 150, 165)),
		accent = K.color({ "accent", "primary" }, Color3.fromRGB(99, 102, 241)),
		danger = K.color({ "danger", "error", "bad" }, Color3.fromRGB(220, 90, 80)),
	}

	function K.new(class: string, props: { [string]: any }, parent: Instance?): any
		local i = Instance.new(class)
		for k, v in props do
			(i :: any)[k] = v
		end
		if parent then
			i.Parent = parent
		end
		return i
	end

	function K.order(gui: Instance?): any
		if gui and gui:IsA("GuiObject") and gui.Parent then
			local n = (counters[gui.Parent] or 0) + 1
			counters[gui.Parent] = n
			gui.LayoutOrder = n
		end
		return gui
	end

	function K.corner(gui: Instance, radius: number?)
		K.new("UICorner", { CornerRadius = UDim.new(0, radius or 6) }, gui)
	end

	function K.label(parent: Instance, text: string, size: number?, dim: boolean?, bold: boolean?): TextLabel
		return K.order(K.new("TextLabel", {
			BackgroundTransparency = 1, Text = text, Font = if bold then FONT_BOLD else FONT, TextSize = size or 13,
			TextColor3 = if dim then K.C.dim else K.C.text, TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, 0, 0, (size or 13) + 6),
		}, parent))
	end

	-- Calls ctx.Ui[name]; normalises the result to (root, set, second, third) where `second` / `third`
	-- are the component's own extra return values (controller table, Section body ...).
	-- nil when the component is missing or failed.
	function K.ui(name: string, parent: Instance, props: any): (GuiObject?, ((any) -> ())?, any, any)
		local fn = ctx.Ui and ctx.Ui[name]
		if type(fn) ~= "function" then
			return nil, nil, nil, nil
		end
		local res = table.pack(pcall(fn, parent, props))
		if not res[1] then
			warn("[Yuno] Ui." .. name .. ": " .. tostring(res[2]))
			return nil, nil, nil, nil
		end
		local a, b, c = res[2], res[3], res[4]
		if typeof(a) == "Instance" then
			K.order(a)
			local set = nil
			if type(b) == "function" then
				set = b
			elseif type(b) == "table" and type(b.set) == "function" then
				set = function(v)
					b.set(v)
				end
			end
			return a :: GuiObject, set, b, c
		elseif type(a) == "table" then
			local root = a.root or a.Root or a.frame or a.instance or a.gui or a[1]
			local set = nil
			if type(a.set) == "function" then
				set = function(v)
					if not pcall(a.set, v) then
						pcall(a.set, a, v)
					end
				end
			end
			if typeof(root) == "Instance" then
				K.order(root)
				return root, set, a, nil
			end
		end
		return nil, nil, nil, nil
	end

	function K.textBox(parent: Instance, text: string, placeholder: string?, onCommit: ((string) -> ())?): TextBox
		local box = K.order(K.new("TextBox", {
			Text = text, PlaceholderText = placeholder or "", Font = FONT, TextSize = 13, TextColor3 = K.C.text,
			PlaceholderColor3 = K.C.dim, BackgroundColor3 = K.C.input, BorderSizePixel = 0, ClearTextOnFocus = false,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, 0, 0, 26),
		}, parent))
		K.corner(box, 5)
		K.new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, box)
		if onCommit then
			box.FocusLost:Connect(function()
				onCommit(box.Text)
			end)
		end
		return box
	end

	function K.button(parent: Instance, text: string, onClick: () -> (), style: string?, icon: string?): GuiObject
		-- Ui.Button resolves icon names itself (Icons.get); unknown names are left out
		local hasIcon = icon ~= nil and ctx.Icons ~= nil and ctx.Icons.get ~= nil and ctx.Icons.get(icon) ~= ""
		local root = K.ui("Button", parent, { text = text, icon = if hasIcon then icon else nil, style = style or "secondary", onClick = onClick })
		if root then
			return root
		end
		local b = K.order(K.new("TextButton", {
			Text = text, Font = FONT_BOLD, TextSize = 13, TextColor3 = K.C.text, AutoButtonColor = true,
			BackgroundColor3 = if style == "primary" then K.C.accent else K.C.input, BorderSizePixel = 0,
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 28),
		}, parent))
		K.corner(b)
		K.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, b)
		b.Activated:Connect(onClick)
		return b
	end

	-- A horizontal wrap row for buttons.
	function K.flow(parent: Instance, height: number?): Frame
		local f = K.order(K.new("Frame", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, height or 30), AutomaticSize = Enum.AutomaticSize.Y,
		}, parent))
		K.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal, Wraps = true, Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center,
		}, f)
		return f
	end

	-- A vertical stack.
	function K.stack(parent: Instance, padding: number?): Frame
		local f = K.order(K.new("Frame", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		}, parent))
		K.new("UIListLayout", { Padding = UDim.new(0, padding or 6), SortOrder = Enum.SortOrder.LayoutOrder }, f)
		return f
	end

	-- A labelled row: returns the row and the control area to the right of the label.
	function K.row(parent: Instance, text: string, height: number?): (Frame, Frame)
		local r = K.order(K.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, height or 28) }, parent))
		K.new("TextLabel", {
			BackgroundTransparency = 1, Text = text, Font = FONT, TextSize = 13, TextColor3 = K.C.dim,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
			Size = UDim2.new(0.38, -6, 0, 28),
		}, r)
		local area = K.new("Frame", {
			BackgroundTransparency = 1, Position = UDim2.fromScale(0.38, 0), Size = UDim2.new(0.62, 0, 1, 0),
		}, r)
		return r, area
	end

	-- Scrolling page filling `container`, with a vertical list.
	function K.scroll(container: Instance): ScrollingFrame
		local s = K.new("ScrollingFrame", {
			BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 5, ScrollBarImageColor3 = K.C.border,
			ScrollingDirection = Enum.ScrollingDirection.Y,
		}, container)
		K.new("UIPadding", {
			PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 16),
		}, s)
		K.new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, s)
		return s
	end

	-- A (collapsible) group. Returns root, the frame its rows go into and isCollapsed().
	function K.section(parent: Instance, title: string, collapsible: boolean?, collapsed: boolean?): (GuiObject, Instance, () -> boolean)
		local root, _, body, ctl = K.ui("Section", parent, { title = title, collapsible = collapsible == true, collapsed = collapsed == true })
		if root then
			local content = if typeof(body) == "Instance" then body
				elseif type(body) == "table" and typeof(body.content) == "Instance" then body.content
				else root:FindFirstChild("Body", true) or root:FindFirstChild("Content", true) or root
			return root, content, function()
				return type(ctl) == "table" and type(ctl.isCollapsed) == "function" and ctl.isCollapsed() == true
			end
		end
		local box = K.order(K.new("Frame", {
			BackgroundColor3 = K.C.surface, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		}, parent))
		K.corner(box, 8)
		K.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 10) }, box)
		K.new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, box)
		local head = K.order(K.new("TextButton", {
			BackgroundTransparency = 1, Text = title, Font = FONT_BOLD, TextSize = 15, TextColor3 = K.C.text,
			TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 22), AutoButtonColor = false,
		}, box))
		local content = K.stack(box, 6)
		content.Visible = not collapsed
		if collapsible then
			head.Activated:Connect(function()
				content.Visible = not content.Visible
			end)
		end
		return box, content, function()
			return not content.Visible
		end
	end

	function K.header(parent: Instance, title: string, subtitle: string?, actions: { any }?): GuiObject
		local root = K.ui("Header", parent, { title = title, subtitle = subtitle, actions = actions })
		local hasButtons = false
		if root then
			for _, d in root:GetDescendants() do
				if d:IsA("GuiButton") then
					hasButtons = true
					break
				end
			end
		else
			root = K.stack(parent, 2)
			K.label(root :: any, title, 20, false, true)
			if subtitle then
				K.label(root :: any, subtitle, 13, true)
			end
		end
		if actions and #actions > 0 and not hasButtons then
			local row = K.flow(root :: any)
			for _, a in actions do
				K.button(row, a.text, a.onClick, a.style, a.icon)
			end
		end
		return root :: GuiObject
	end

	function K.toast(text: string, kind: string?)
		local fn = ctx.Ui and ctx.Ui.Toast
		if type(fn) == "function" and pcall(fn, text, kind or "info") then
			return
		end
		print("[Yuno] " .. text)
	end

	function K.confirm(text: string, onYes: () -> ())
		local fn = ctx.Ui and ctx.Ui.Confirm
		if type(fn) == "function" and pcall(fn, text, onYes) then
			return
		end
		onYes() -- no dialog available: Studio undo still brings it back
	end

	function K.empty(parent: Instance, text: string): GuiObject
		local root = K.ui("Empty", parent, text)
		return root or K.label(parent, text, 13, true)
	end

	function K.clear(frame: Instance)
		for _, c in frame:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		counters[frame] = 0
	end

	return K
end

-- Value editors --------------------------------------------------------------------------------------

type Editor = { set: (any) -> (), busy: (() -> boolean)? }

-- Drag helper: tracks the mouse inside `area` while the button is held. `onMove(x01, y01)`,
-- `onDone()` when released or when the mouse leaves the area.
local function dragger(area: GuiObject, onDown: (number, number, Vector2) -> boolean, onMove: (number, number) -> (), onDone: () -> ())
	local dragging = false
	local function rel(pos: Vector3): (number, number, Vector2)
		local p = Vector2.new(pos.X, pos.Y) - area.AbsolutePosition
		local s = area.AbsoluteSize
		return math.clamp(p.X / math.max(1, s.X), 0, 1), math.clamp(p.Y / math.max(1, s.Y), 0, 1), p
	end
	local function finish()
		if dragging then
			dragging = false
			onDone()
		end
	end
	area.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			local x, y, px = rel(input.Position)
			dragging = onDown(x, y, px)
		end
	end)
	area.InputChanged:Connect(function(input)
		if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			local x, y = rel(input.Position)
			onMove(x, y)
		end
	end)
	area.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			finish()
		end
	end)
	area.MouseLeave:Connect(finish)
	return function()
		return dragging
	end
end

local function snap(v: number, step: number?): number
	if step and step > 0 then
		return math.floor(v / step + 0.5) * step
	end
	return v
end

-- NumberRange: a bar with two handles plus a "min - max" box.
local function rangeEditor(K: any, parent: Instance, entry: any, value: NumberRange, onChange: (NumberRange) -> ()): Editor
	local _, area = K.row(parent, entry.name)
	local lo, hi = entry.min or 0, entry.max or 10
	local cur = value
	local bar = K.new("Frame", {
		BackgroundColor3 = K.C.input, BorderSizePixel = 0, Position = UDim2.new(0, 0, 0.5, -3), Size = UDim2.new(1, -86, 0, 6),
	}, area)
	K.corner(bar, 3)
	local hit = K.new("Frame", { BackgroundTransparency = 1, Position = UDim2.new(0, -6, 0.5, -12), Size = UDim2.new(1, -74, 0, 24), Active = true }, area)
	local fill = K.new("Frame", { BackgroundColor3 = K.C.accent, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1) }, bar)
	K.corner(fill, 3)
	local function knob(): Frame
		local k = K.new("Frame", {
			BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(12, 12), Position = UDim2.fromScale(0, 0.5),
		}, bar)
		K.corner(k, 6)
		return k
	end
	local kMin, kMax = knob(), knob()
	local box = K.textBox(area, "", "min - max")
	box.Size = UDim2.fromOffset(78, 24)
	box.Position = UDim2.new(1, -78, 0.5, -12)
	box.TextXAlignment = Enum.TextXAlignment.Center
	local function draw()
		local a = math.clamp((cur.Min - lo) / (hi - lo), 0, 1)
		local b = math.clamp((cur.Max - lo) / (hi - lo), 0, 1)
		kMin.Position = UDim2.fromScale(a, 0.5)
		kMax.Position = UDim2.fromScale(b, 0.5)
		fill.Position = UDim2.fromScale(a, 0)
		fill.Size = UDim2.fromScale(b - a, 1)
		box.Text = if cur.Min == cur.Max then fmt(cur.Min) else fmt(cur.Min) .. " - " .. fmt(cur.Max)
	end
	local which = "max"
	local busy = dragger(hit, function(x)
		local v = lo + x * (hi - lo)
		which = if math.abs(v - cur.Min) < math.abs(v - cur.Max) or (cur.Min == cur.Max and v < cur.Min) then "min" else "max"
		return true
	end, function(x)
		local v = snap(lo + x * (hi - lo), entry.step)
		if which == "min" then
			cur = NumberRange.new(math.min(v, cur.Max), cur.Max)
		else
			cur = NumberRange.new(cur.Min, math.max(v, cur.Min))
		end
		draw()
	end, function()
		onChange(cur)
	end)
	box.FocusLost:Connect(function()
		local n = numbers(box.Text)
		if #n >= 1 then
			local a, b = n[1], n[2] or n[1]
			cur = NumberRange.new(math.min(a, b), math.max(a, b))
			draw()
			onChange(cur)
		else
			draw()
		end
	end)
	draw()
	return {
		set = function(v)
			cur = v
			draw()
		end,
		busy = busy,
	}
end

-- Vector2 / Vector3: one box per axis.
local function vectorEditor(K: any, parent: Instance, entry: any, value: any, onChange: (any) -> ()): Editor
	local _, area = K.row(parent, entry.name)
	local three = typeof(value) == "Vector3"
	local axes = if three then { "X", "Y", "Z" } else { "X", "Y" }
	local cur = value
	local boxes = {}
	K.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, area)
	for i, axis in axes do
		local box = K.textBox(area, "", axis)
		box.Size = UDim2.new(1 / #axes, -4, 0, 26)
		box.TextXAlignment = Enum.TextXAlignment.Center
		box.FocusLost:Connect(function()
			local v = tonumber(box.Text)
			if not v then
				box.Text = fmt((cur :: any)[axis])
				return
			end
			local x, y, z = cur.X, cur.Y, if three then cur.Z else 0
			if i == 1 then
				x = v
			elseif i == 2 then
				y = v
			else
				z = v
			end
			cur = if three then Vector3.new(x, y, z) else Vector2.new(x, y)
			onChange(cur)
		end)
		boxes[axis] = box
	end
	local function draw()
		for axis, box in boxes do
			box.Text = fmt((cur :: any)[axis])
		end
	end
	draw()
	return {
		set = function(v)
			cur = v
			draw()
		end,
	}
end

-- Texture / SoundId: thumbnail, id box, browse (Textures section).
local function assetEditor(K: any, ctx: any, parent: Instance, entry: any, instance: Instance, value: string, onChange: (string) -> ()): Editor
	local holder = K.order(K.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 72) }, parent))
	local isImage = entry.name == "Texture"
	local thumb = K.new("ImageLabel", {
		BackgroundColor3 = K.C.input, BorderSizePixel = 0, Size = UDim2.fromOffset(if isImage then 72 else 0, 72),
		ScaleType = Enum.ScaleType.Fit, Visible = isImage,
	}, holder)
	K.corner(thumb, 6)
	local x = if isImage then 82 else 0
	K.new("TextLabel", {
		BackgroundTransparency = 1, Text = entry.name, Font = FONT, TextSize = 13, TextColor3 = K.C.dim,
		TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(x, 2), Size = UDim2.new(1, -x, 0, 18),
	}, holder)
	local box = K.textBox(holder, value, "rbxassetid://")
	box.Position = UDim2.fromOffset(x, 24)
	box.Size = UDim2.new(1, -x - (if isImage then 70 else 0), 0, 26)
	if isImage and ctx.open then
		local browse = K.new("TextButton", {
			Text = "Browse", Font = FONT_BOLD, TextSize = 12, TextColor3 = K.C.text, BackgroundColor3 = K.C.input,
			BorderSizePixel = 0, Position = UDim2.new(1, -64, 0, 24), Size = UDim2.fromOffset(64, 26),
		}, holder)
		K.corner(browse, 5)
		browse.Activated:Connect(function()
			ctx.State.set("target", instance)
			ctx.open("textures")
		end)
	end
	local function draw(v: string)
		box.Text = v
		thumb.Image = v
	end
	box.FocusLost:Connect(function()
		local text = string.gsub(box.Text, "^%s+", "")
		text = string.gsub(text, "%s+$", "")
		if string.match(text, "^%d+$") then
			text = "rbxassetid://" .. text
		end
		draw(text)
		onChange(text)
	end)
	draw(value)
	return { set = draw }
end

-- NumberSequence: graph with draggable keypoints (click empty space to add), time / value boxes, remove.
local function numberSeqEditor(K: any, parent: Instance, entry: any, value: NumberSequence, onChange: (NumberSequence) -> ()): Editor
	local holder = K.stack(parent, 4)
	K.label(holder, entry.name, 13, true)
	local graph = K.order(K.new("Frame", {
		BackgroundColor3 = K.C.input, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 96), ClipsDescendants = true, Active = true,
	}, holder))
	K.corner(graph, 6)
	local layer = K.new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, graph)
	local scaleLabel = K.new("TextLabel", {
		BackgroundTransparency = 1, Font = FONT, TextSize = 11, TextColor3 = K.C.dim, Position = UDim2.fromOffset(4, 2),
		Size = UDim2.fromOffset(80, 14), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
	}, graph)
	local controls = K.flow(holder, 28)
	local tBox = K.textBox(controls, "", "time")
	tBox.Size = UDim2.fromOffset(64, 26)
	local vBox = K.textBox(controls, "", "value")
	vBox.Size = UDim2.fromOffset(64, 26)

	local keys: { { t: number, v: number, e: number } } = {}
	local selected = 1
	local lo, hi = entry.min or 0, entry.max or 1
	local fixed = (entry.max or 1) <= 1 or (entry.min or 0) < 0

	local function load(seq: NumberSequence)
		table.clear(keys)
		for _, k in seq.Keypoints do
			table.insert(keys, { t = k.Time, v = k.Value, e = k.Envelope })
		end
		selected = math.clamp(selected, 1, #keys)
	end
	local function rescale()
		if fixed then
			return
		end
		local top = 0
		for _, k in keys do
			top = math.max(top, k.v)
		end
		lo, hi = 0, math.max(1, math.ceil(top * 1.5))
	end
	local function toY(v: number): number
		return 1 - (v - lo) / (hi - lo)
	end

	local function draw()
		layer:ClearAllChildren()
		local size = graph.AbsoluteSize
		for i = 1, #keys - 1 do
			local a, b = keys[i], keys[i + 1]
			local p1 = Vector2.new(a.t * size.X, toY(a.v) * size.Y)
			local p2 = Vector2.new(b.t * size.X, toY(b.v) * size.Y)
			local d = p2 - p1
			K.new("Frame", {
				BackgroundColor3 = K.C.accent, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset((p1.X + p2.X) / 2, (p1.Y + p2.Y) / 2), Size = UDim2.fromOffset(d.Magnitude, 2),
				Rotation = math.deg(math.atan2(d.Y, d.X)), ZIndex = 1,
			}, layer)
		end
		for i, k in keys do
			local dot = K.new("Frame", {
				BackgroundColor3 = if i == selected then K.C.accent else Color3.new(1, 1, 1), BorderSizePixel = 0,
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(k.t, 0, toY(k.v), 0), Size = UDim2.fromOffset(10, 10), ZIndex = 2,
			}, layer)
			K.corner(dot, 5)
			if i == selected then
				K.new("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1.5 }, dot)
			end
		end
		scaleLabel.Text = "max " .. fmt(hi)
		local s = keys[selected]
		if s then
			tBox.Text = fmt(s.t)
			vBox.Text = fmt(s.v)
		end
	end

	local function build(): NumberSequence
		if #keys == 1 then
			return NumberSequence.new(keys[1].v)
		end
		local list = {}
		for i, k in keys do
			local t = if i == 1 then 0 elseif i == #keys then 1 else k.t
			table.insert(list, NumberSequenceKeypoint.new(t, k.v, k.e))
		end
		return NumberSequence.new(list)
	end
	local function commit()
		rescale()
		draw()
		onChange(build())
	end

	local busy = dragger(graph, function(x, y, px)
		local size = graph.AbsoluteSize
		for i, k in keys do
			local kp = Vector2.new(k.t * size.X, toY(k.v) * size.Y)
			if (kp - px).Magnitude <= 8 then
				selected = i
				draw()
				return true
			end
		end
		if #keys >= 20 then
			return false
		end
		-- add a point on the curve's time
		local t = math.clamp(x, 0.001, 0.999)
		local index = #keys + 1
		for i, k in keys do
			if k.t > t then
				index = i
				break
			end
		end
		table.insert(keys, index, { t = t, v = lo + (1 - y) * (hi - lo), e = 0 })
		selected = index
		commit()
		return true
	end, function(x, y)
		local k = keys[selected]
		if not k then
			return
		end
		if selected > 1 and selected < #keys then
			k.t = math.clamp(x, keys[selected - 1].t + 0.001, keys[selected + 1].t - 0.001)
		end
		k.v = snap(lo + (1 - y) * (hi - lo), entry.step)
		if entry.min and fixed then
			k.v = math.clamp(k.v, entry.min, entry.max)
		end
		k.v = math.max(k.v, entry.min or k.v)
		draw()
	end, commit)

	tBox.FocusLost:Connect(function()
		local t = tonumber(tBox.Text)
		local k = keys[selected]
		if t and k and selected > 1 and selected < #keys then
			k.t = math.clamp(t, keys[selected - 1].t + 0.001, keys[selected + 1].t - 0.001)
			commit()
		else
			draw()
		end
	end)
	vBox.FocusLost:Connect(function()
		local v = tonumber(vBox.Text)
		local k = keys[selected]
		if v and k then
			k.v = math.max(v, entry.min or v)
			commit()
		else
			draw()
		end
	end)
	K.button(controls, "Remove point", function()
		if #keys > 2 and selected > 1 and selected < #keys then
			table.remove(keys, selected)
			selected = math.max(1, selected - 1)
			commit()
		end
	end, "ghost")
	K.button(controls, "Flat", function()
		local k = keys[selected]
		if k then
			keys = { { t = 0, v = k.v, e = 0 }, { t = 1, v = k.v, e = 0 } }
			selected = 1
			commit()
		end
	end, "ghost")

	graph:GetPropertyChangedSignal("AbsoluteSize"):Connect(draw)
	load(value)
	if #keys == 1 then
		keys = { { t = 0, v = keys[1].v, e = keys[1].e }, { t = 1, v = keys[1].v, e = keys[1].e } }
	end
	rescale()
	draw()
	return {
		set = function(v)
			load(v)
			rescale()
			draw()
		end,
		busy = busy,
	}
end

-- ColorSequence: gradient bar with draggable stops (click the bar to add one), colour of the stop.
local function colorSeqEditor(K: any, parent: Instance, entry: any, value: ColorSequence, onChange: (ColorSequence) -> ()): Editor
	local holder = K.stack(parent, 4)
	K.label(holder, entry.name, 13, true)
	local area = K.order(K.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 38), Active = true }, holder))
	local bar = K.new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 22) }, area)
	K.corner(bar, 5)
	local gradient = K.new("UIGradient", {}, bar)
	local stopsLayer = K.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 14) }, area)
	local controls = K.flow(holder, 28)
	local tBox = K.textBox(controls, "", "time")
	tBox.Size = UDim2.fromOffset(64, 26)

	local keys: { { t: number, c: Color3 } } = {}
	local selected = 1
	local picker: GuiObject?, setPicker: ((any) -> ())? = nil, nil

	local function build(): ColorSequence
		if #keys == 1 then
			return ColorSequence.new(keys[1].c)
		end
		local list = {}
		for i, k in keys do
			local t = if i == 1 then 0 elseif i == #keys then 1 else k.t
			table.insert(list, ColorSequenceKeypoint.new(t, k.c))
		end
		return ColorSequence.new(list)
	end
	local function load(seq: ColorSequence)
		table.clear(keys)
		for _, k in seq.Keypoints do
			table.insert(keys, { t = k.Time, c = k.Value })
		end
		selected = math.clamp(selected, 1, #keys)
	end
	local function draw()
		gradient.Color = build()
		stopsLayer:ClearAllChildren()
		for i, k in keys do
			local s = K.new("Frame", {
				BackgroundColor3 = k.c, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(k.t, 0), Size = UDim2.fromOffset(12, 12),
			}, stopsLayer)
			K.corner(s, 3)
			K.new("UIStroke", { Color = if i == selected then K.C.accent else K.C.border, Thickness = if i == selected then 2 else 1 }, s)
		end
		local s = keys[selected]
		if s then
			tBox.Text = fmt(s.t)
			if setPicker then
				setPicker(s.c)
			end
		end
	end
	local function commit()
		draw()
		onChange(build())
	end
	local function colorAt(t: number): Color3
		for i = 1, #keys - 1 do
			local a, b = keys[i], keys[i + 1]
			if t >= a.t and t <= b.t then
				return a.c:Lerp(b.c, if b.t > a.t then (t - a.t) / (b.t - a.t) else 0)
			end
		end
		return keys[#keys].c
	end

	local busy = dragger(area, function(x, _, px)
		local w = area.AbsoluteSize.X
		for i, k in keys do
			if math.abs(k.t * w - px.X) <= 7 and px.Y >= 18 then
				selected = i
				draw()
				return true
			end
		end
		if #keys >= 20 then
			return false
		end
		local t = math.clamp(x, 0.001, 0.999)
		local index = #keys + 1
		for i, k in keys do
			if k.t > t then
				index = i
				break
			end
		end
		table.insert(keys, index, { t = t, c = colorAt(t) })
		selected = index
		commit()
		return true
	end, function(x)
		local k = keys[selected]
		if k and selected > 1 and selected < #keys then
			k.t = math.clamp(x, keys[selected - 1].t + 0.001, keys[selected + 1].t - 0.001)
			draw()
		end
	end, commit)

	tBox.FocusLost:Connect(function()
		local t = tonumber(tBox.Text)
		local k = keys[selected]
		if t and k and selected > 1 and selected < #keys then
			k.t = math.clamp(t, keys[selected - 1].t + 0.001, keys[selected + 1].t - 0.001)
			commit()
		else
			draw()
		end
	end)
	K.button(controls, "Remove stop", function()
		if #keys > 2 and selected > 1 and selected < #keys then
			table.remove(keys, selected)
			selected = math.max(1, selected - 1)
			commit()
		end
	end, "ghost")

	load(value)
	if #keys == 1 then
		keys = { { t = 0, c = keys[1].c }, { t = 1, c = keys[1].c } }
	end
	picker, setPicker = K.ui("ColorPicker", holder, {
		value = keys[selected] and keys[selected].c or Color3.new(1, 1, 1),
		onChange = function(c: Color3, done: boolean?)
			local k = keys[selected]
			if k and typeof(c) == "Color3" then
				k.c = c
				if done == false then
					gradient.Color = build() -- live in the bar, committed when the picker is done
				else
					commit()
				end
			end
		end,
	})
	if not picker then
		local hexBox = K.textBox(controls, "", "#rrggbb", function(text)
			local r, g, b = string.match(text, "#?(%x%x)(%x%x)(%x%x)")
			local k = keys[selected]
			if r and k then
				k.c = Color3.fromRGB(tonumber(r, 16) :: number, tonumber(g, 16) :: number, tonumber(b, 16) :: number)
				commit()
			end
		end)
		hexBox.Size = UDim2.fromOffset(84, 26)
		setPicker = function(c)
			hexBox.Text = "#" .. c:ToHex()
		end
	end
	draw()
	return {
		set = function(v)
			load(v)
			draw()
		end,
		busy = busy,
	}
end

-- Inspector ---------------------------------------------------------------------------------------

local collapsedMemory: { [string]: boolean } = {}

-- Builds the grouped editors of `instance` into `container`. Returns { destroy, refresh }.
function Properties.buildInspector(container: Instance, ctx: any, instance: Instance?): { destroy: () -> (), refresh: () -> () }
	local K = Properties.kit(ctx)
	local Core = ctx.Core or {}
	local Schema = Core.PropertySchema or require(script.Parent.Parent.Core.PropertySchema)
	local EffectModel = Core.EffectModel or require(script.Parent.Parent.Core.EffectModel)
	local Preview = Core.Preview
	if ctx.host and EffectModel.init then
		EffectModel.init(ctx.host)
	end

	local root = K.stack(container, 10)
	local sectionStates: { [string]: () -> boolean } = {}
	local function rememberCollapsed()
		for key, isCollapsed in sectionStates do
			collapsedMemory[key] = isCollapsed()
		end
		table.clear(sectionStates)
	end
	local connections: { RBXScriptConnection } = {}
	local editors: { [string]: Editor } = {}
	local lastWritten: { [string]: any } = {}
	local entriesByName: { [string]: any } = {}

	local function read(entry: any): any
		if instance and not entry.attr and Preview and Preview.original and (entry.name == "Enabled" or entry.name == "TimeScale") then
			return Preview.original(instance, entry.name)
		end
		return Schema.read(instance :: Instance, entry)
	end

	-- `done == false`: a live drag step (applied, not recorded). Otherwise one undo waypoint going from
	-- the value before the drag to `value`.
	local dragStart: { [string]: { v: any } } = {}
	local function write(entry: any, value: any, done: boolean?)
		if value == nil or not instance then
			return
		end
		lastWritten[entry.name] = value
		if done == false then
			if not dragStart[entry.name] then
				dragStart[entry.name] = { v = Schema.read(instance :: Instance, entry) }
			end
			Schema.write(instance :: Instance, entry, value)
			return
		end
		local start = dragStart[entry.name]
		dragStart[entry.name] = nil
		if start and start.v ~= nil then
			Schema.write(instance :: Instance, entry, start.v)
		end
		EffectModel.record(entry.name, function()
			Schema.write(instance :: Instance, entry, value)
		end)
	end

	local function attachmentsOf(): { Attachment }
		local out = {}
		local part = instance and instance:FindFirstAncestorWhichIsA("BasePart")
		local scope = if part then (part:FindFirstAncestorWhichIsA("BasePart") or part) else nil
		for _, d in (if scope then scope:GetDescendants() else {}) do
			if d:IsA("Attachment") then
				table.insert(out, d)
			end
		end
		return out
	end

	local function editorFor(group: Instance, entry: any)
		local value = read(entry)
		local kind = entry.kind
		local ed: Editor? = nil
		if kind == "number" then
			local v = if type(value) == "number" then value else 0
			local _, set = K.ui("SliderRow", group, {
				label = entry.name, min = math.min(entry.min or 0, v), max = math.max(entry.max or 1, v),
				step = entry.step or 0.01, value = v,
				onChange = function(nv, done)
					if type(nv) == "number" then
						write(entry, nv, done)
					end
				end,
			})
			if set then
				ed = { set = set }
			else
				local _, area = K.row(group, entry.name)
				local box = K.textBox(area, fmt(v), "", function(text)
					local n = tonumber(text)
					if n then
						write(entry, n)
					end
				end)
				ed = { set = function(nv)
					box.Text = fmt(nv)
				end }
			end
		elseif kind == "range" then
			local nr = if typeof(value) == "NumberRange" then value else NumberRange.new(0)
			local _, set = K.ui("RangeRow", group, {
				label = entry.name, min = math.min(entry.min or 0, nr.Min), max = math.max(entry.max or 1, nr.Max),
				step = entry.step or 0.01, value = nr,
				onChange = function(v, done)
					if typeof(v) == "NumberRange" then
						write(entry, v, done)
					end
				end,
			})
			ed = if set then { set = set } else rangeEditor(K, group, entry, nr, function(v)
				write(entry, v)
			end)
		elseif kind == "vector3" or kind == "vector2" then
			local v = value
			if v == nil then
				v = if kind == "vector3" then Vector3.zero else Vector2.zero
			end
			ed = vectorEditor(K, group, entry, v, function(nv)
				write(entry, nv)
			end)
		elseif kind == "bool" then
			local _, set = K.ui("Toggle", group, {
				label = entry.name, value = value == true,
				onChange = function(b)
					write(entry, b == true)
				end,
			})
			if not set then
				local _, area = K.row(group, entry.name)
				local cur = value == true
				local b = K.new("TextButton", {
					Text = if cur then "On" else "Off", Font = FONT_BOLD, TextSize = 13, TextColor3 = K.C.text,
					BackgroundColor3 = if cur then K.C.accent else K.C.input, BorderSizePixel = 0, Size = UDim2.fromOffset(56, 24),
				}, area)
				K.corner(b, 12)
				local function show(x)
					cur = x == true
					b.Text = if cur then "On" else "Off"
					b.BackgroundColor3 = if cur then K.C.accent else K.C.input
				end
				b.Activated:Connect(function()
					show(not cur)
					write(entry, cur)
				end)
				set = show
			end
			ed = { set = set :: any }
		elseif kind == "enum" and typeof(value) == "EnumItem" then
			local enumType = value.EnumType
			local names = {}
			for _, item in (enumType :: any):GetEnumItems() do
				table.insert(names, item.Name)
			end
			local function pick(choice)
				local name = if type(choice) == "number" then names[choice] elseif typeof(choice) == "EnumItem" then choice.Name else choice
				local ok, item = pcall(function()
					return (enumType :: any)[name]
				end)
				if ok and item then
					write(entry, item)
				end
			end
			local _, set = K.ui("Dropdown", group, { label = entry.name, items = names, value = value.Name, onChange = pick })
			if set then
				ed = { set = function(v)
					set(if typeof(v) == "EnumItem" then v.Name else v)
				end }
			else
				local _, area = K.row(group, entry.name)
				local cur = value
				local b = K.new("TextButton", {
					Text = value.Name, Font = FONT, TextSize = 13, TextColor3 = K.C.text, BackgroundColor3 = K.C.input,
					BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 26),
				}, area)
				K.corner(b, 5)
				b.Activated:Connect(function()
					local i = table.find(names, cur.Name) or 0
					pick(names[i % #names + 1])
				end)
				ed = { set = function(v)
					cur = v
					b.Text = v.Name
				end }
			end
		elseif kind == "color" then
			local _, area = K.row(group, entry.name, 30)
			local _, set = K.ui("ColorPicker", area, {
				value = value,
				onChange = function(c, done)
					if typeof(c) == "Color3" then
						write(entry, c, done)
					end
				end,
			})
			if not set then
				local box = K.textBox(area, "#" .. (value :: Color3):ToHex(), "#rrggbb", function(text)
					local r, g, b = string.match(text, "#?(%x%x)(%x%x)(%x%x)")
					if r then
						write(entry, Color3.fromRGB(tonumber(r, 16) :: number, tonumber(g, 16) :: number, tonumber(b, 16) :: number))
					end
				end)
				set = function(c)
					box.Text = "#" .. c:ToHex()
				end
			end
			ed = { set = set :: any }
		elseif kind == "colorseq" then
			ed = colorSeqEditor(K, group, entry, value, function(cs)
				write(entry, cs)
			end)
		elseif kind == "numberseq" then
			ed = numberSeqEditor(K, group, entry, value, function(ns)
				write(entry, ns)
			end)
		elseif kind == "asset" then
			ed = assetEditor(K, ctx, group, entry, instance :: Instance, if type(value) == "string" then value else "", function(text)
				write(entry, text)
			end)
		elseif kind == "string" then
			local _, area = K.row(group, entry.name)
			local box = K.textBox(area, tostring(value or ""), "", function(text)
				write(entry, text)
			end)
			ed = { set = function(v)
				box.Text = tostring(v or "")
			end }
		elseif kind == "ref" then
			local list = attachmentsOf()
			local names = { "(none)" }
			for _, att in list do
				table.insert(names, att.Name)
			end
			local function pick(choice)
				local name = if type(choice) == "number" then names[choice] else choice
				for _, att in list do
					if att.Name == name then
						write(entry, att)
						return
					end
				end
			end
			local _, set = K.ui("Dropdown", group, {
				label = entry.name, items = names, value = if value then value.Name else "(none)", onChange = pick,
			})
			ed = { set = function(v)
				if set then
					set(if v then v.Name else "(none)")
				end
			end }
		end
		if ed then
			editors[entry.name] = ed
		end
	end

	local function build()
		rememberCollapsed()
		K.clear(root)
		table.clear(editors)
		table.clear(entriesByName)
		for _, c in connections do
			c:Disconnect()
		end
		table.clear(connections)
		if not instance or not instance.Parent then
			K.empty(root, "Select a particle emitter, beam, trail, light or attachment to edit it.")
			return
		end
		local groups = Schema.get(instance)
		if #groups == 0 then
			K.empty(root, instance.ClassName .. " has no editable properties here.")
			return
		end
		for _, group in groups do
			local key = instance.ClassName .. "/" .. group.title
			local _, content, isCollapsed = K.section(root, group.title, true, collapsedMemory[key])
			sectionStates[key] = isCollapsed
			for _, entry in group.entries do
				entriesByName[entry.name] = entry
				local ok, err = pcall(editorFor, content, entry)
				if not ok then
					warn("[Yuno] " .. entry.name .. ": " .. tostring(err))
				end
			end
		end
		-- outside changes (Textures section, undo, Explorer, preview) update the matching editor
		local function external(name: string)
			local entry = entriesByName[name]
			local ed = editors[name]
			if not entry or not ed or not instance then
				return
			end
			if ed.busy and ed.busy() then
				return
			end
			local v = read(entry)
			if lastWritten[name] ~= nil and v == lastWritten[name] then
				return
			end
			lastWritten[name] = nil
			pcall(ed.set, v)
		end
		table.insert(connections, (instance :: any).Changed:Connect(external))
		table.insert(connections, instance.AttributeChanged:Connect(external))
	end

	build()

	return {
		destroy = function()
			rememberCollapsed()
			for _, c in connections do
				c:Disconnect()
			end
			root:Destroy()
		end,
		refresh = build,
	}
end

-- Section --------------------------------------------------------------------------------------------

local SELECTABLE = { "ParticleEmitter", "Beam", "Trail", "PointLight", "SpotLight", "Attachment", "Sound" }

function Properties.mount(container: Frame, ctx: any)
	local K = Properties.kit(ctx)
	local State = ctx.State
	local Core = ctx.Core or {}
	local Schema = Core.PropertySchema or require(script.Parent.Parent.Core.PropertySchema)
	local EffectModel = Core.EffectModel or require(script.Parent.Parent.Core.EffectModel)
	if ctx.host and EffectModel.init then
		EffectModel.init(ctx.host)
	end

	local page = K.scroll(container)
	local headHolder = K.stack(page, 0)
	local body = K.stack(page, 10)
	local inspector: any = nil
	local disconnects: { () -> () } = {}
	local ancestry: RBXScriptConnection? = nil

	local function render()
		local target = State.get("target")
		if target and not target.Parent then
			target = nil
		end
		K.clear(headHolder)
		K.header(headHolder, "Properties", if target then "Editing: " .. target.Name else "Nothing selected", if target then {
			{ text = "Reset", icon = "reset", style = "secondary", onClick = function()
				K.confirm("Reset every property of " .. target.Name .. " to its default?", function()
					EffectModel.resetTarget(target)
					K.toast("Reset " .. target.Name, "info")
				end)
			end },
		} else nil)
		if inspector then
			inspector.destroy()
		end
		inspector = Properties.buildInspector(body, ctx, target)
		if ancestry then
			ancestry:Disconnect()
			ancestry = nil
		end
		if target then
			ancestry = target.AncestryChanged:Connect(function()
				if not target.Parent then
					render()
				end
			end)
		end
	end

	table.insert(disconnects, State.changed("target", render))

	-- Explorer selection: emitters, beams, trails, lights, attachments, sounds anywhere; parts of the
	-- open effect only (so clicking around the map does not hijack the inspector)
	local selection = ctx.host and ctx.host.selection
	if selection and selection.changed then
		table.insert(disconnects, selection.changed(function()
			local s = selection.get()[1]
			if not s or not Schema.supports(s) then
				return
			end
			local ok = false
			for _, class in SELECTABLE do
				if s:IsA(class) then
					ok = true
					break
				end
			end
			local effect = State.get("effect")
			if not ok and effect and (s == effect or s:IsDescendantOf(effect)) then
				ok = true
			end
			if ok then
				State.set("target", s)
			end
		end))
	end

	render()

	return {
		destroy = function()
			for _, d in disconnects do
				d()
			end
			if ancestry then
				ancestry:Disconnect()
			end
			if inspector then
				inspector.destroy()
			end
			page:Destroy()
		end,
	}
end

return Properties
