-- Scripted By 13xBlister Discord Acc:Berqt1
-- Shared helpers of the library sections (Textures, Presets, Meshes, Sounds, Scripts).
--
-- They use ctx.Ui components when they exist and fall back to small built-in versions, so the
-- sections also work while the Ui library is incomplete (and in the ScreenGui test harness).
-- Kit.new(ctx, container) -> kit; everything it creates lives under `container`.

local ContentProvider = game:GetService("ContentProvider")

local Kit = {}
Kit.__index = Kit

local DEFAULT_COLORS = {
	bg = Color3.fromRGB(22, 23, 28),
	panel = Color3.fromRGB(30, 31, 38),
	card = Color3.fromRGB(37, 39, 47),
	cardHover = Color3.fromRGB(45, 47, 57),
	stroke = Color3.fromRGB(55, 58, 70),
	text = Color3.fromRGB(232, 234, 242),
	muted = Color3.fromRGB(150, 154, 170),
	accent = Color3.fromRGB(99, 102, 241),
	danger = Color3.fromRGB(235, 87, 87),
	success = Color3.fromRGB(80, 200, 120),
}

-- names used here -> Theme.color names of the Ui library
local ALIASES = {
	bg = "content",
	panel = "surface",
	card = "surface2",
	cardHover = "surface3",
	stroke = "border",
	muted = "textDim",
}

local menuCounter = 0

function Kit.new(ctx: any, container: GuiObject)
	local self = setmetatable({}, Kit)
	self.ctx = ctx
	self.container = container
	self.Ui = ctx.Ui or {}
	self.connections = {} :: { RBXScriptConnection }
	self.cleanup = {} :: { () -> () }
	return self
end

-- Theme ------------------------------------------------------------------------------------------

function Kit:color(key: string): Color3
	local theme = self.ctx.Theme
	if type(theme) == "table" then
		for _, name in { ALIASES[key] or key, key } do
			for _, t in { theme.color, theme.colors, theme } do
				if type(t) == "table" and typeof(t[name]) == "Color3" then
					return t[name]
				end
			end
		end
	end
	return DEFAULT_COLORS[key] or DEFAULT_COLORS.text
end

function Kit:icon(name: string): string
	local icons = self.ctx.Icons
	if icons and type(icons.get) == "function" then
		local ok, id = pcall(icons.get, name)
		if ok and type(id) == "string" then
			return id
		end
	end
	return ""
end

-- Instance helper: new("Frame", { props }, parent)
function Kit.new_(class: string, props: { [string]: any }?, parent: Instance?): any
	local inst = Instance.new(class)
	for k, v in props or {} do
		(inst :: any)[k] = v
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end
local new = Kit.new_

function Kit:corner(parent: Instance, radius: number?)
	new("UICorner", { CornerRadius = UDim.new(0, radius or 6) }, parent)
end

function Kit:label(parent: Instance, props: { [string]: any }): TextLabel
	local l = new("TextLabel", {
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = self:color("text"),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.new(1, 0, 0, 18),
	}, nil)
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

-- Ui calls ----------------------------------------------------------------------------------------

-- A Ui component may return the root, (root, controller) or a table { root / Instance, set }.
-- -> root, set function (or nil), controller table (or nil)
function Kit.unwrap(a: any, b: any): (GuiObject?, ((any) -> ())?, any)
	if typeof(a) == "Instance" then
		if type(b) == "function" then
			return a, b, nil
		elseif type(b) == "table" then
			return a, if type(b.set) == "function" then b.set else nil, b
		end
		return a, nil, nil
	elseif type(a) == "table" then
		local root = a.root or a.Root or a.instance or a.frame or a.Frame
		local set = a.set or a.Set
		if typeof(root) ~= "Instance" then
			for _, v in a do
				if typeof(v) == "Instance" and v:IsA("GuiObject") then
					root = v
					break
				end
			end
		end
		return root, set
	end
	return nil, nil
end

function Kit:has(name: string): boolean
	return type(self.Ui[name]) == "function"
end

-- Calls Ui[name](parent, props); nil when it is missing or failed. -> root, set?, controller?
function Kit:ui(name: string, parent: Instance, props: any): (GuiObject?, ((any) -> ())?, any)
	if not self:has(name) then
		return nil, nil
	end
	local ok, a, b = pcall(self.Ui[name], parent, props)
	if not ok then
		warn("[Yuno] Ui." .. name .. " failed: " .. tostring(a))
		return nil, nil
	end
	return Kit.unwrap(a, b)
end

function Kit:button(parent: Instance, props: { text: string, icon: string?, style: string?, onClick: () -> () }): GuiObject
	local root = self:ui("Button", parent, props)
	if root then
		return root
	end
	local primary = props.style == nil or props.style == "primary"
	local b = new("TextButton", {
		AutoButtonColor = true,
		BackgroundColor3 = if primary then self:color("accent") else self:color("card"),
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = Color3.new(1, 1, 1),
		Text = (if props.icon == "plus" then "+ " else "") .. props.text,
		Size = UDim2.fromOffset(math.max(84, #props.text * 8 + 28), 32),
	}, parent)
	self:corner(b)
	b.Activated:Connect(props.onClick)
	return b
end

function Kit:searchBox(parent: Instance, placeholder: string, onChanged: (string) -> ()): GuiObject
	local root = self:ui("SearchBox", parent, { placeholder = placeholder, onChanged = onChanged })
	if root then
		return root
	end
	local box = new("TextBox", {
		BackgroundColor3 = self:color("card"),
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = self:color("text"),
		PlaceholderText = placeholder,
		PlaceholderColor3 = self:color("muted"),
		Text = "",
		ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, 32),
	}, parent)
	self:corner(box)
	new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, box)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		onChanged(box.Text)
	end)
	return box
end

-- -> root, set(name)? (set changes the highlighted chip without calling onSelect)
function Kit:chips(parent: Instance, items: { string }, selected: string, onSelect: (string) -> ()): (GuiObject, ((string) -> ())?)
	local root, set = self:ui("Chips", parent, { items = items, selected = selected, onSelect = onSelect })
	if root then
		return root, set
	end
	local frame = new("ScrollingFrame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 30),
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 0,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(),
	}, parent)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, frame)
	local buttons = {}
	local function paint(current: string)
		for name, b in buttons do
			b.BackgroundColor3 = if name == current then self:color("accent") else self:color("card")
			b.TextColor3 = if name == current then Color3.new(1, 1, 1) else self:color("muted")
		end
	end
	for i, name in items do
		local b = new("TextButton", {
			LayoutOrder = i,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 26),
			Font = Enum.Font.GothamMedium,
			TextSize = 12,
			Text = name,
		}, frame)
		new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, b)
		self:corner(b)
		buttons[name] = b
		b.Activated:Connect(function()
			paint(name)
			onSelect(name)
		end)
	end
	paint(selected)
	return frame, paint
end

function Kit:toast(text: string, kind: string?)
	if self:has("Toast") then
		local ok = pcall(self.Ui.Toast, text, kind or "info")
		if ok then
			return
		end
	end
	local l = self:label(self.container, {
		Text = text,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundTransparency = 0,
		BackgroundColor3 = if kind == "error" then self:color("danger") else self:color("panel"),
		Size = UDim2.new(1, -24, 0, 34),
		Position = UDim2.new(0, 12, 1, -46),
		ZIndex = 50,
	})
	self:corner(l)
	task.delay(3, function()
		l:Destroy()
	end)
end

-- Modal layer over the section (used by the fallback confirm, prompt and menu).
function Kit:overlay(onClose: (() -> ())?): Frame
	local shade = new("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 40,
	}, self.container)
	shade.Activated:Connect(function()
		shade:Destroy()
		if onClose then
			onClose()
		end
	end)
	return shade :: any
end

function Kit:dialog(title: string, height: number): (Frame, Frame)
	local shade = self:overlay()
	local box = new("TextButton", { -- a button so clicks inside do not close the shade
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = self:color("panel"),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -32, 0, height),
		ZIndex = 41,
	}, shade)
	new("UISizeConstraint", { MaxSize = Vector2.new(360, height) }, box)
	self:corner(box, 8)
	new("UIStroke", { Color = self:color("stroke") }, box)
	new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12) }, box)
	self:label(box, { Text = title, Font = Enum.Font.GothamBold, TextSize = 14, ZIndex = 42 })
	return shade :: any, box :: any
end

function Kit:confirm(text: string, onYes: () -> ())
	if self:has("Confirm") then
		local ok = pcall(self.Ui.Confirm, text, onYes)
		if ok then
			return
		end
	end
	local shade, box = self:dialog(text, 96)
	local yes = new("TextButton", {
		Text = "Delete", Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = Color3.new(1, 1, 1),
		BackgroundColor3 = self:color("danger"), Size = UDim2.fromOffset(90, 30), Position = UDim2.new(1, -90, 1, -30), ZIndex = 42,
	}, box)
	local no = new("TextButton", {
		Text = "Cancel", Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = self:color("text"),
		BackgroundColor3 = self:color("card"), Size = UDim2.fromOffset(90, 30), Position = UDim2.new(1, -188, 1, -30), ZIndex = 42,
	}, box)
	self:corner(yes)
	self:corner(no)
	yes.Activated:Connect(function()
		shade:Destroy()
		onYes()
	end)
	no.Activated:Connect(function()
		shade:Destroy()
	end)
end

-- Asks for one line of text. onSubmit(text) returns (ok, err?); the dialog stays open on error.
function Kit:prompt(opts: { title: string, placeholder: string?, value: string?, button: string?, onSubmit: (string) -> (boolean, string?) })
	local shade, box = self:dialog(opts.title, 132)
	local input = new("TextBox", {
		BackgroundColor3 = self:color("card"), Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = self:color("text"),
		PlaceholderText = opts.placeholder or "", PlaceholderColor3 = self:color("muted"), Text = opts.value or "",
		ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, 32), Position = UDim2.fromOffset(0, 26), ZIndex = 42,
	}, box)
	self:corner(input)
	new("UIPadding", { PaddingLeft = UDim.new(0, 8) }, input)
	local err = self:label(box, { Text = "", TextColor3 = self:color("danger"), TextSize = 12, Position = UDim2.fromOffset(0, 62), ZIndex = 42 })
	local ok = new("TextButton", {
		Text = opts.button or "OK", Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = Color3.new(1, 1, 1),
		BackgroundColor3 = self:color("accent"), Size = UDim2.fromOffset(90, 30), Position = UDim2.new(1, -90, 1, -30), ZIndex = 42,
	}, box)
	local cancel = new("TextButton", {
		Text = "Cancel", Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = self:color("text"),
		BackgroundColor3 = self:color("card"), Size = UDim2.fromOffset(90, 30), Position = UDim2.new(1, -188, 1, -30), ZIndex = 42,
	}, box)
	self:corner(ok)
	self:corner(cancel)
	local busy = false
	local function submit()
		if busy then
			return
		end
		busy = true
		err.Text = "Checking..."
		local success, message = opts.onSubmit(input.Text)
		busy = false
		if success then
			shade:Destroy()
		else
			err.Text = message or "Not valid"
		end
	end
	ok.Activated:Connect(submit)
	input.FocusLost:Connect(function(enter)
		if enter then
			submit()
		end
	end)
	cancel.Activated:Connect(function()
		shade:Destroy()
	end)
	task.defer(function()
		if input.Parent then
			input:CaptureFocus()
		end
	end)
end

-- Context menu: items = { { text, onClick, danger? } }. Ui.Menu next to `anchor` when possible,
-- else the Studio context menu (plugin), else a small dialog.
function Kit:menu(items: { { text: string, onClick: () -> () } }, anchor: GuiObject?)
	if #items == 0 then
		return
	end
	if anchor and typeof(anchor) == "Instance" and self:has("Menu") then
		local ok = pcall(self.Ui.Menu, anchor, items)
		if ok then
			return
		end
	end
	local plugin = self.ctx.host and self.ctx.host.plugin
	if plugin then
		menuCounter += 1
		local ok, menu = pcall(function()
			return plugin:CreatePluginMenu("YunoMenu" .. menuCounter, "Actions")
		end)
		if ok and menu then
			local actions = {}
			for i, item in items do
				actions[menu:AddNewAction("YunoMenu" .. menuCounter .. "_" .. i, item.text)] = item.onClick
			end
			task.spawn(function()
				local picked = menu:ShowAsync()
				menu:Destroy()
				local fn = picked and actions[picked]
				if fn then
					fn()
				end
			end)
			return
		end
	end
	local shade, box = self:dialog("Actions", 40 + #items * 34)
	for i, item in items do
		local b = new("TextButton", {
			Text = item.text, Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = self:color("text"),
			TextXAlignment = Enum.TextXAlignment.Left, BackgroundColor3 = self:color("card"),
			Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 24 + (i - 1) * 34), ZIndex = 42,
		}, box)
		self:corner(b)
		new("UIPadding", { PaddingLeft = UDim.new(0, 10) }, b)
		b.Activated:Connect(function()
			shade:Destroy()
			item.onClick()
		end)
	end
end

function Kit:empty(parent: Instance, text: string): GuiObject
	local root = self:ui("Empty", parent, text)
	if root then
		return root
	end
	return self:label(parent, {
		Text = text, TextColor3 = self:color("muted"), TextWrapped = true, TextTruncate = Enum.TextTruncate.None,
		TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 60),
	})
end

-- Card: Ui.Card when available. -> root, image (ImageLabel) or nil, controller or nil
function Kit:card(parent: Instance, props: any): (GuiObject, GuiObject?, any)
	local root, _, ctl = self:ui("Card", parent, props)
	if root then
		if type(ctl) == "table" and typeof(ctl.image) == "Instance" then
			return root, ctl.image, ctl
		end
		local image: GuiObject? = nil
		for _, d in root:GetDescendants() do
			if d:IsA("ImageLabel") or d:IsA("ImageButton") then
				if props.image and d.Image == props.image then
					image = d
					break
				elseif not image or (d.AbsoluteSize.X * d.AbsoluteSize.Y > image.AbsoluteSize.X * image.AbsoluteSize.Y) then
					image = d
				end
			end
		end
		return root, image, ctl
	end
	local b = new("TextButton", { Text = "", AutoButtonColor = true, BackgroundColor3 = self:color("card"), Size = UDim2.fromOffset(110, 110) }, parent)
	self:corner(b, 8)
	local img = new("ImageLabel", {
		BackgroundColor3 = props.imageColor or self:color("bg"), Image = props.image or "", ScaleType = Enum.ScaleType.Fit,
		Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -34),
	}, b)
	self:corner(img, 6)
	self:label(b, { Text = props.title or "", TextSize = 12, Position = UDim2.new(0, 8, 1, -24), Size = UDim2.new(1, if props.onMenu then -36 else -16, 0, 18) })
	b.Activated:Connect(function()
		if props.onClick then
			props.onClick()
		end
	end)
	if props.onMenu then
		local m = new("TextButton", {
			Text = "...", Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = self:color("muted"), BackgroundTransparency = 1,
			Size = UDim2.fromOffset(26, 20), Position = UDim2.new(1, -30, 1, -25), ZIndex = 3,
		}, b)
		m.Activated:Connect(function()
			props.onMenu(m)
		end)
	end
	return b, img, nil
end

-- Selected look of a card (the Ui controller when there is one, else an outline).
function Kit:setSelected(root: GuiObject, on: boolean, ctl: any?)
	if type(ctl) == "table" and type(ctl.setSelected) == "function" then
		ctl.setSelected(on)
		return
	end
	local ring = root:FindFirstChild("YunoSelected")
	if on and not ring then
		ring = new("Frame", { Name = "YunoSelected", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 5 }, root)
		self:corner(ring :: Instance, 8)
		new("UIStroke", { Color = self:color("accent"), Thickness = 2 }, ring)
	elseif not on and ring then
		ring:Destroy()
	end
end

-- Scrolling responsive grid with paging: kit:scrollGrid(parent, { minCell, aspect })
-- -> { scroll, grid, clear(), onNearEnd(fn) }
function Kit:scrollGrid(parent: Instance, opts: { minCell: number, aspect: number? }): any
	local holder = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, parent)
	local grid = self:ui("Grid", holder, { minCell = opts.minCell, aspect = opts.aspect or 1 })
	local scroll: ScrollingFrame
	if grid and grid:IsA("ScrollingFrame") then
		scroll = grid
	else
		scroll = new("ScrollingFrame", {
			BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
			CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollBarThickness = 4, ScrollBarImageColor3 = self:color("stroke"), ScrollingDirection = Enum.ScrollingDirection.Y,
		}, holder)
		if grid then
			grid.Parent = scroll
			grid.Size = UDim2.new(1, -6, 0, 0)
			grid.AutomaticSize = Enum.AutomaticSize.Y
		else
			-- fallback grid: UIGridLayout with columns from the width
			grid = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, scroll)
			local layout = new("UIGridLayout", { CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
			local function fit()
				local w = grid.AbsoluteSize.X
				local columns = math.max(1, math.floor((w + 8) / (opts.minCell + 8)))
				local cell = math.floor((w - (columns - 1) * 8) / columns)
				layout.CellSize = UDim2.fromOffset(cell, math.floor(cell / (opts.aspect or 1)))
			end
			grid:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
			fit()
		end
	end
	local api = { scroll = scroll, grid = grid, holder = holder }
	local nearEnd: (() -> ())? = nil
	local function check()
		if nearEnd and scroll.CanvasPosition.Y + scroll.AbsoluteWindowSize.Y >= scroll.AbsoluteCanvasSize.Y - 200 then
			nearEnd()
		end
	end
	scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(check)
	scroll:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(check)
	function api.onNearEnd(fn: () -> ())
		nearEnd = fn
	end
	function api.check()
		check()
	end
	function api.clear()
		for _, c in (grid :: Instance):GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		scroll.CanvasPosition = Vector2.zero
	end
	return api
end

-- Standard section frame: toolbar row (search + button), chips row, body. Returns the parts.
function Kit:frame(opts: { title: string?, placeholder: string, onSearch: (string) -> (), buttonText: string?, buttonIcon: string?, onButton: (() -> ())?, extraHeight: number? }): any
	local root = new("Frame", { Name = "Section", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, self.container)
	new("UIPadding", {
		PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12),
		PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 4),
	}, root)
	-- section title (like the Particle Editor page header), then the toolbar under it
	local head = 0
	if opts.title then
		self:label(root, {
			Name = "Title", Text = opts.title, Font = Enum.Font.GothamBold, TextSize = 18,
			Size = UDim2.new(1, 0, 0, 24),
		})
		head = 32
	end
	local top = new("Frame", { Name = "Toolbar", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, head), Size = UDim2.new(1, 0, 0, 34) }, root)
	local searchHolder = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, if opts.buttonText then -126 else 0, 1, 0) }, top)
	local search = self:searchBox(searchHolder, opts.placeholder, opts.onSearch)
	search.Size = UDim2.fromScale(1, 1)
	if opts.buttonText and opts.onButton then
		local holder = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 118, 1, 0) }, top)
		local b = self:button(holder, { text = opts.buttonText, icon = opts.buttonIcon, style = "primary", onClick = opts.onButton })
		b.Size = UDim2.fromScale(1, 1)
	end
	-- chips may wrap onto more lines: everything below follows the chips' height
	local chips = new("Frame", {
		Name = "Chips", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, head + 42),
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
	}, root)
	local extra = opts.extraHeight or 0
	local extraFrame = nil
	if extra > 0 then
		extraFrame = new("Frame", { Name = "Options", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, extra) }, root)
	end
	local body = new("Frame", { Name = "Body", BackgroundTransparency = 1 }, root)
	local function place()
		local y = head + 42 + math.max(chips.AbsoluteSize.Y, 28) + 8
		if extraFrame then
			extraFrame.Position = UDim2.fromOffset(0, y)
			y += extra + 8
		end
		body.Position = UDim2.fromOffset(0, y)
		body.Size = UDim2.new(1, 0, 1, -y)
	end
	chips:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	place()
	return { root = root, chips = chips, body = body, options = extraFrame }
end

-- Undo-able edit through the host history (a direct call without one).
function Kit:record(name: string, fn: () -> ()): (boolean, string?)
	local history = self.ctx.host and self.ctx.host.history
	local ok, err
	if history and type(history.record) == "function" then
		ok, err = pcall(history.record, name, fn)
	else
		ok, err = pcall(fn)
	end
	if not ok then
		warn("[Yuno] " .. name .. " failed: " .. tostring(err))
		return false, tostring(err)
	end
	return true
end

function Kit:select(inst: Instance)
	local selection = self.ctx.host and self.ctx.host.selection
	if selection and type(selection.set) == "function" then
		pcall(selection.set, { inst })
	end
end

function Kit:effect(): Instance?
	local e = self.ctx.State.get("effect")
	if typeof(e) == "Instance" and e.Parent then
		return e
	end
	return nil
end

function Kit:setting(key: string): any
	local host = self.ctx.host
	if host and type(host.getSetting) == "function" then
		local ok, v = pcall(host.getSetting, key)
		if ok then
			return v
		end
	end
	return nil
end

function Kit:setSetting(key: string, value: any): boolean
	local host = self.ctx.host
	if host and type(host.setSetting) == "function" then
		return (pcall(host.setSetting, key, value))
	end
	return false
end

-- "123", "rbxassetid://123", "rbxasset://..." -> normalised content id, or nil.
function Kit.normaliseId(text: string): string?
	text = string.gsub(text or "", "%s", "")
	local digits = string.match(text, "^(%d+)$") or string.match(text, "^rbxassetid://(%d+)$")
		or string.match(text, "id=(%d+)") or string.match(text, "/(%d+)/?") -- creator store / library links
	if digits then
		return "rbxassetid://" .. digits
	end
	if string.match(text, "^rbxasset://[%w_/%.%-]+$") then
		return text
	end
	return nil
end

-- Preloads content ids; calls onStatus(id, Enum.AssetFetchStatus) for each. Yields.
function Kit.preload(ids: { any }, onStatus: (string, Enum.AssetFetchStatus) -> ())
	-- a bare content-id string is not fetched as an image by PreloadAsync (it always reports Failure),
	-- so image ids go through unparented ImageLabels
	local list: { any } = {}
	local holders: { Instance } = {}
	for _, id in ids do
		if type(id) == "string" then
			local image = Instance.new("ImageLabel")
			image.Image = id
			table.insert(holders, image)
			table.insert(list, image)
		else
			table.insert(list, id)
		end
	end
	local ok, err = pcall(function()
		ContentProvider:PreloadAsync(list, function(id, status)
			onStatus(id, status)
		end)
	end)
	for _, image in holders do
		image:Destroy()
	end
	if not ok then
		warn("[Yuno] preload failed: " .. tostring(err))
	end
end

function Kit:connect(signal: RBXScriptSignal, fn: (...any) -> ()): RBXScriptConnection
	local c = signal:Connect(fn)
	table.insert(self.connections, c)
	return c
end

function Kit:onDestroy(fn: () -> ())
	table.insert(self.cleanup, fn)
end

function Kit:destroy()
	for _, c in self.connections do
		c:Disconnect()
	end
	table.clear(self.connections)
	for _, fn in self.cleanup do
		pcall(fn)
	end
	table.clear(self.cleanup)
end

return Kit
