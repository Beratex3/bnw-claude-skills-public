-- Scripted By 13xBlister Discord Acc:Berqt1
-- Component library of the Yuno Editor (dark charcoal + indigo, see Theme.luau).
--
-- Return values: every component returns its root GuiObject first. Components that hold a value
-- (or can change after creation) also return a controller table as the 2nd value:
--   local root, ctl = Ui.SliderRow(parent, {...});  ctl.set(0.5);  ctl.get()
-- Exception: Ui.Section returns (root, body, ctl) - add your rows to `body`.
-- Value callbacks get `(value, done)`: `done` is false while a slider is being dragged and true when
-- the edit is committed (mouse released, Enter / focus lost, popup closed) - record undo on done.
-- Common options on every component: layoutOrder, name.
--
--   Ui.setOverlay(frame)                        App gives the popup / toast / modal layer (full-size Frame)
--   Ui.overlay() -> Frame?
--   Ui.new(className, props, children?)         Instance.new + props (+ BorderSizePixel = 0 for GuiObjects)
--   Ui.corner(parent, UDim?), Ui.stroke(parent, Color3?, thickness?, transparency?), Ui.padding(parent, t, r?, b?, l?)
--   Ui.Label(parent, { text, size?, color?, font?, wrap?, align? }) -> TextLabel
--   Ui.Stack(parent, { horizontal?, gap?, padding?, align? }) -> Frame        (auto-sized list)
--   Ui.Scroll(parent, { gap?, padding? }) -> ScrollingFrame                   (vertical page scroller, list layout)
--   Ui.Divider(parent) -> Frame
--   Ui.tooltip(gui, text) -> disconnect                                         (text can be changed: gui:SetAttribute("Tooltip", t))
--   Ui.Button(parent, { text, icon?, style = "primary"|"secondary"|"ghost"|"danger", size = "sm"|"md"|"lg", width? = px|"fill", tooltip?, onClick })
--        -> TextButton, { setText, setIcon, setEnabled, setStyle }
--   Ui.IconButton(parent, { icon, tooltip?, size = 28, iconSize?, style = "ghost"|"secondary"|"primary"|"danger", active?, onClick })
--        -> TextButton, { setIcon, setActive, setEnabled }
--   Ui.SearchBox(parent, { placeholder, value?, onChanged(text) }) -> Frame, { set, get, focus }
--   Ui.Chips(parent, { items = { string | {id, label} }, selected, onSelect(id) }) -> Frame, { set, get, setItems }   (wraps lines)
--   Ui.Grid(parent, { minCell = 110, aspect = 1, gap = 8, extra = 0 }) -> Frame, { refresh, setMinCell }
--        responsive column count from AbsoluteSize; cell height = width / aspect + extra; minCell is scaled by
--        the "cardSize" State key (small / medium / large); children added in one frame pop in staggered.
--   Ui.Card(parent, { title, image?, imageColor?, subtitle?, selected?, onClick, onMenu?(button) })
--        -> TextButton, { setSelected, setImage, setTitle, setSubtitle, image = ImageLabel }
--   Ui.DashedCard(parent, { title, icon? = "plus", onClick }) -> TextButton
--   Ui.Section(parent, { title, collapsible = true, collapsed?, actions? = { {icon, tooltip, onClick} } })
--        -> Frame, body Frame, { setCollapsed, isCollapsed, setTitle }
--   Ui.SliderRow(parent, { label, min, max, step?, value, onChange(v, done), clamp?, labelWidth? }) -> Frame, { set, get }
--        (typed values may leave [min, max] unless clamp = true; the knob stays clamped)
--   Ui.RangeRow(parent, { label, min, max, step?, value = NumberRange, onChange(NumberRange, done) }) -> Frame, { set, get }
--   Ui.NumberField(parent, { label?, value, min?, max?, step?, onChange(v, true), width?, labelWidth? }) -> Frame, { set, get }
--   Ui.Toggle(parent, { label?, value, onChange(bool) }) -> Frame, { set, get }
--   Ui.Dropdown(parent, { label?, items = { string | {id, label} }, value, onChange(id), labelWidth? }) -> Frame, { set, get, setItems }
--   Ui.TextField(parent, { label?, value?, placeholder?, onChange(text) (commit), onInput?(text) (live), mono?,
--        action? = {icon, tooltip, onClick}, labelWidth?, stacked? }) -> Frame, { set, get, focus }
--   Ui.ColorPicker(parent, { label?, value = Color3, onChange(Color3, done) }) -> Frame, { set, get }   (HSV popup + hex)
--   Ui.ListRow(parent, { title, subtitle?, icon?, image?, right?, selected?, onClick, onMenu?(button) })
--        -> TextButton, { setSelected, setTitle, setSubtitle, setRight }
--   Ui.Header(parent, { title, subtitle?, actions = { buttonSpec | GuiObject } }) -> Frame, { setTitle, setSubtitle, actions = Frame }
--        buttonSpec = Ui.Button options; with `iconOnly = true` an IconButton is made instead
--   Ui.Menu(anchor, { {text, icon?, danger?, onClick} }) -> close()                (popup menu, e.g. for a card's onMenu)
--   Ui.Toast(text, kind = "info"|"success"|"warning"|"error", duration = 2.5)
--   Ui.Confirm(text, onYes, { title?, yes? = "Confirm", no? = "Cancel", danger? }?)
--   Ui.Empty(parent, text, { icon?, action? = buttonSpec }?) -> Frame
--   Ui.closePopups()

local Theme = require(script.Parent:WaitForChild("Theme"))
local Anim = require(script.Parent:WaitForChild("Anim"))
local Icons = require(script.Parent:WaitForChild("Icons"))
local State = require(script.Parent:WaitForChild("Core"):WaitForChild("State"))

local C, F, T, S, R, Z = Theme.color, Theme.font, Theme.textSize, Theme.size, Theme.radius, Theme.z

local Ui = {}

-- Basics ---------------------------------------------------------------------------------------

function Ui.new(className: string, props: { [string]: any }?, children: { Instance }?): any
	local inst = Instance.new(className)
	if inst:IsA("GuiObject") then
		(inst :: any).BorderSizePixel = 0
	end
	local parent = nil
	for key, value in props or {} do
		if key == "Parent" then
			parent = value
		else
			(inst :: any)[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end
local new = Ui.new

function Ui.corner(parent: Instance, radius: UDim?): UICorner
	return new("UICorner", { CornerRadius = radius or R.md, Parent = parent })
end

function Ui.stroke(parent: Instance, color: Color3?, thickness: number?, transparency: number?): UIStroke
	return new("UIStroke", {
		Color = color or C.border,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

function Ui.padding(parent: Instance, top: number, right: number?, bottom: number?, left: number?): UIPadding
	return new("UIPadding", {
		PaddingTop = UDim.new(0, top),
		PaddingRight = UDim.new(0, right or top),
		PaddingBottom = UDim.new(0, bottom or top),
		PaddingLeft = UDim.new(0, left or right or top),
		Parent = parent,
	})
end

local function list(parent: Instance, horizontal: boolean?, gap: number?, props: { [string]: any }?): UIListLayout
	local layout = new("UIListLayout", {
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap or 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = if horizontal then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Top,
		Parent = parent,
	})
	for key, value in props or {} do
		(layout :: any)[key] = value
	end
	return layout
end

local function text(props: { [string]: any }): TextLabel
	local base = {
		BackgroundTransparency = 1,
		FontFace = F.medium,
		TextSize = T.body,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}
	for key, value in props do
		base[key] = value
	end
	return new("TextLabel", base)
end

local function icon(parent: Instance, name: string?, size: number, color: Color3?, props: { [string]: any }?): ImageLabel
	local image = new("ImageLabel", {
		Name = "Icon",
		BackgroundTransparency = 1,
		Image = Icons.get(name),
		ImageColor3 = color or C.text,
		Size = UDim2.fromOffset(size, size),
		ScaleType = Enum.ScaleType.Fit,
		Parent = parent,
	})
	for key, value in props or {} do
		(image :: any)[key] = value
	end
	return image
end

local function common(gui: GuiObject, o: { [string]: any })
	if o.layoutOrder then
		gui.LayoutOrder = o.layoutOrder
	end
	if o.name then
		gui.Name = o.name
	end
end

local function fire(fn: any, ...: any)
	if fn then
		task.spawn(fn, ...)
	end
end

local function decimalsFor(step: number?): number
	if not step or step <= 0 then
		return 2
	end
	if step >= 1 then
		return 0
	end
	return math.clamp(math.ceil(-math.log10(step) - 1e-9), 0, 3)
end

local function formatNumber(value: number, decimals: number): string
	if decimals <= 0 then
		return tostring(math.round(value))
	end
	local s = string.format("%." .. decimals .. "f", value)
	s = string.gsub(s, "(%..-)0+$", "%1")
	s = string.gsub(s, "%.$", "")
	return s
end

local function snap(value: number, min: number?, step: number?): number
	if step and step > 0 then
		local base = min or 0
		value = base + math.round((value - base) / step) * step
		-- kill float noise (0.30000000004)
		value = tonumber(string.format("%.6f", value)) :: number
	end
	return value
end

local function parseItems(items: { any }): { { id: any, label: string } }
	local out = {}
	for _, item in items or {} do
		if type(item) == "table" then
			table.insert(out, { id = if item.id ~= nil then item.id else item.label, label = tostring(item.label or item.id) })
		else
			table.insert(out, { id = item, label = tostring(item) })
		end
	end
	return out
end

local function labelFor(items: { { id: any, label: string } }, id: any): string?
	for _, item in items do
		if item.id == id then
			return item.label
		end
	end
	return nil
end

-- Overlay, popups, drag ------------------------------------------------------------------------

local overlay: Frame? = nil
local closeActivePopup: (() -> ())? = nil

function Ui.setOverlay(frame: Frame?)
	overlay = frame
end

function Ui.overlay(): Frame?
	return if overlay and overlay.Parent then overlay else nil
end

local function layerOf(gui: GuiObject?): GuiBase2d?
	local layer = Ui.overlay()
	if layer then
		return layer
	end
	return if gui then gui:FindFirstAncestorWhichIsA("LayerCollector") else nil
end

local function relative(layer: GuiBase2d, point: Vector2): Vector2
	return point - layer.AbsolutePosition
end

function Ui.closePopups()
	if closeActivePopup then
		local fn = closeActivePopup
		closeActivePopup = nil
		fn()
	end
end

-- Opens `popup` (already sized) in the overlay next to `anchor`; clicking outside closes it.
-- Returns close(). `onClose` runs once.
local function openPopup(anchor: GuiObject, popup: GuiObject, onClose: (() -> ())?, alignRight: boolean?): () -> ()
	Ui.closePopups()
	local layer = layerOf(anchor)
	if not layer then
		popup:Destroy()
		return function() end
	end
	local catcher = new("TextButton", {
		Name = "PopupCatcher",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = Z.popup,
		Parent = layer,
	})
	popup.ZIndex = Z.popup + 1
	popup.Parent = layer
	-- position: under the anchor, flipped above / clamped to the layer
	local a = relative(layer, anchor.AbsolutePosition)
	local size = popup.AbsoluteSize
	local layerSize = layer.AbsoluteSize
	local x = if alignRight then a.X + anchor.AbsoluteSize.X - size.X else a.X
	local y = a.Y + anchor.AbsoluteSize.Y + 4
	if y + size.Y > layerSize.Y - 4 then
		y = math.max(4, a.Y - size.Y - 4)
	end
	x = math.clamp(x, 4, math.max(4, layerSize.X - size.X - 4))
	popup.Position = UDim2.fromOffset(x, y)
	Anim.appear(popup)
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		if closeActivePopup == close then
			closeActivePopup = nil
		end
		catcher:Destroy()
		popup:Destroy()
		if onClose then
			onClose()
		end
	end
	catcher.MouseButton1Down:Connect(close)
	catcher.MouseButton2Down:Connect(close)
	closeActivePopup = close
	return close
end

-- Calls onMove(point) for every mouse move until the button is released, then onEnd().
-- A transparent catcher over the whole layer keeps receiving movement outside the dragged control.
local function drag(gui: GuiObject, onMove: (Vector2) -> (), onEnd: () -> ())
	local layer = layerOf(gui)
	if not layer then
		onEnd()
		return
	end
	local catcher = new("TextButton", {
		Name = "DragCatcher",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = Z.tooltip + 10,
		Parent = layer,
	})
	local finished = false
	local function finish()
		if finished then
			return
		end
		finished = true
		catcher:Destroy()
		onEnd()
	end
	catcher.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			onMove(Vector2.new(input.Position.X, input.Position.Y))
		end
	end)
	catcher.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			finish()
		end
	end)
	local ownEnd
	ownEnd = gui.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			ownEnd:Disconnect()
			finish()
		end
	end)
	catcher.Destroying:Connect(function()
		ownEnd:Disconnect()
	end)
	-- safety: a release outside the widget never reaches us; the next click ends the drag
	catcher.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			finish()
		end
	end)
end

-- Tooltips ------------------------------------------------------------------------------------

local tooltipLabel: TextLabel? = nil

function Ui.tooltip(gui: GuiObject, value: string?): () -> ()
	if value then
		gui:SetAttribute("Tooltip", value)
	end
	local token = 0
	local function hide()
		token += 1
		if tooltipLabel then
			tooltipLabel:Destroy()
			tooltipLabel = nil
		end
	end
	local disconnect = Anim.bindHover(gui, function(on)
		hide()
		if not on then
			return
		end
		local mine = token
		task.delay(0.4, function()
			local tip = gui:GetAttribute("Tooltip")
			local layer = layerOf(gui)
			if mine ~= token or not layer or type(tip) ~= "string" or tip == "" or not gui.Parent then
				return
			end
			local label = text({
				Name = "Tooltip",
				Text = tip,
				TextSize = T.small,
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundTransparency = 0,
				BackgroundColor3 = C.surface3,
				TextTruncate = Enum.TextTruncate.None,
				ZIndex = Z.tooltip,
				Parent = layer,
			})
			Ui.corner(label, R.sm)
			Ui.stroke(label, C.borderStrong)
			Ui.padding(label, 4, 8)
			local a = relative(layer, gui.AbsolutePosition)
			local size = gui.AbsoluteSize
			task.defer(function()
				if not label.Parent then
					return
				end
				local w = label.AbsoluteSize
				local x, y
				-- prefer the right side for slim items (sidebar), below otherwise
				if size.Y >= size.X * 0.6 and a.X + size.X + w.X + 8 < layer.AbsoluteSize.X then
					x, y = a.X + size.X + 6, a.Y + (size.Y - w.Y) / 2
				else
					x, y = a.X + (size.X - w.X) / 2, a.Y + size.Y + 4
				end
				x = math.clamp(x, 4, math.max(4, layer.AbsoluteSize.X - w.X - 4))
				y = math.clamp(y, 4, math.max(4, layer.AbsoluteSize.Y - w.Y - 4))
				label.Position = UDim2.fromOffset(x, y)
			end)
			tooltipLabel = label
		end)
	end)
	local destroying = gui.Destroying:Connect(hide)
	return function()
		disconnect()
		destroying:Disconnect()
		hide()
	end
end

-- Text helpers --------------------------------------------------------------------------------

function Ui.Label(parent: Instance, o: { [string]: any }): TextLabel
	local label = text({
		Name = o.name or "Label",
		Text = o.text or "",
		TextSize = o.size or T.body,
		TextColor3 = o.color or C.text,
		FontFace = o.font or F.medium,
		TextWrapped = o.wrap == true,
		TextTruncate = if o.wrap then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd,
		TextXAlignment = o.align or Enum.TextXAlignment.Left,
		RichText = o.rich == true,
		Size = if o.wrap then UDim2.new(1, 0, 0, 0) else UDim2.new(1, 0, 0, (o.size or T.body) + 6),
		AutomaticSize = if o.wrap then Enum.AutomaticSize.Y else Enum.AutomaticSize.None,
		LayoutOrder = o.layoutOrder or 0,
		Parent = parent,
	})
	return label
end

function Ui.Stack(parent: Instance, o: { [string]: any }?): Frame
	local opts = o or {}
	local frame = new("Frame", {
		Name = opts.name or "Stack",
		BackgroundTransparency = 1,
		Size = if opts.horizontal then UDim2.new(1, 0, 0, opts.height or S.row) else UDim2.new(1, 0, 0, 0),
		AutomaticSize = if opts.horizontal then Enum.AutomaticSize.None else Enum.AutomaticSize.Y,
		LayoutOrder = opts.layoutOrder or 0,
		Parent = parent,
	})
	list(frame, opts.horizontal, opts.gap or S.gap, {
		HorizontalAlignment = opts.align or Enum.HorizontalAlignment.Left,
	})
	if opts.padding then
		Ui.padding(frame, opts.padding)
	end
	return frame
end

function Ui.Scroll(parent: Instance, o: { [string]: any }?): ScrollingFrame
	local opts = o or {}
	local scroll = new("ScrollingFrame", {
		Name = opts.name or "Scroll",
		BackgroundTransparency = 1,
		Size = opts.size or UDim2.fromScale(1, 1),
		Position = opts.position or UDim2.new(),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.borderStrong,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		LayoutOrder = opts.layoutOrder or 0,
		Parent = parent,
	})
	list(scroll, false, opts.gap or S.gap)
	local p = opts.padding or S.pad
	Ui.padding(scroll, p, p, p, p)
	return scroll
end

function Ui.Divider(parent: Instance, o: { [string]: any }?): Frame
	local frame = new("Frame", {
		Name = "Divider",
		BackgroundColor3 = C.border,
		Size = UDim2.new(1, 0, 0, 1),
		LayoutOrder = (o and o.layoutOrder) or 0,
		Parent = parent,
	})
	return frame
end

-- Buttons ---------------------------------------------------------------------------------------

type Skin = { bg: Color3, bgT: number, hover: Color3, hoverT: number, press: Color3, fg: Color3, fgHover: Color3, stroke: Color3? }

local SKINS: { [string]: Skin } = {
	primary = { bg = C.accent, bgT = 0, hover = C.accentHover, hoverT = 0, press = C.accentPress, fg = C.onAccent, fgHover = C.onAccent },
	secondary = { bg = C.surface2, bgT = 0, hover = C.surface3, hoverT = 0, press = C.surface, fg = C.text, fgHover = C.text, stroke = C.border },
	ghost = { bg = C.surface2, bgT = 1, hover = C.surface2, hoverT = 0, press = C.surface3, fg = C.textDim, fgHover = C.text },
	danger = { bg = C.dangerSoft, bgT = 0, hover = Color3.fromHex("#4A222A"), hoverT = 0, press = C.dangerSoft, fg = C.danger, fgHover = C.danger },
	active = { bg = C.accentSoft, bgT = 0, hover = C.accentSoft, hoverT = 0, press = C.accentSoft, fg = C.accentText, fgHover = C.onAccent },
}

-- Wires hover / press / enabled colouring of a button whose foreground is `label` and/or `image`.
local function skin(button: GuiButton, styleName: string, label: TextLabel?, image: ImageLabel?)
	local state = { style = styleName, hovered = false, held = false, enabled = true }
	local strokeObj: UIStroke? = nil
	local function apply(instant: boolean?)
		local s = SKINS[state.style] or SKINS.secondary
		local bg = if state.held then s.press elseif state.hovered then s.hover else s.bg
		local bgT = if state.hovered or state.held then s.hoverT else s.bgT
		local fg = if state.hovered then s.fgHover else s.fg
		local fade = if state.enabled then 0 else 0.55
		local time = if instant then 0 else Theme.motion.fast
		Anim.tween(button, { BackgroundColor3 = bg, BackgroundTransparency = if state.enabled then bgT else math.max(bgT, 0.4) }, time)
		if label then
			Anim.tween(label, { TextColor3 = fg, TextTransparency = fade }, time)
		end
		if image then
			Anim.tween(image, { ImageColor3 = fg, ImageTransparency = fade }, time)
		end
		if s.stroke then
			if not strokeObj then
				strokeObj = Ui.stroke(button, s.stroke)
			end
			(strokeObj :: UIStroke).Enabled = true
		elseif strokeObj then
			strokeObj.Enabled = false
		end
	end
	Anim.bindHover(button, function(on)
		state.hovered = on and state.enabled
		if not on then
			state.held = false
		end
		apply()
	end)
	button.MouseButton1Down:Connect(function()
		if state.enabled then
			state.held = true
			apply()
		end
	end)
	button.MouseButton1Up:Connect(function()
		state.held = false
		apply()
	end)
	Anim.press(button, 0.97)
	apply(true)
	return {
		setStyle = function(name: string)
			state.style = name
			apply()
		end,
		setEnabled = function(on: boolean)
			state.enabled = on
			button.Active = on
			button.AutoButtonColor = false
			apply()
		end,
		isEnabled = function()
			return state.enabled
		end,
	}
end

function Ui.Button(parent: Instance, o: { [string]: any })
	local height = if o.size == "sm" then S.buttonSmall elseif o.size == "lg" then S.buttonLarge else S.button
	local fill = o.width == "fill"
	local button = new("TextButton", {
		Name = o.name or "Button",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = C.surface2,
		Size = if fill then UDim2.new(1, 0, 0, height) elseif type(o.width) == "number" then UDim2.fromOffset(o.width, height) else UDim2.fromOffset(0, height),
		AutomaticSize = if fill or type(o.width) == "number" then Enum.AutomaticSize.None else Enum.AutomaticSize.X,
		LayoutOrder = o.layoutOrder or 0,
		Parent = parent,
	})
	Ui.corner(button, R.md)
	local side = if o.size == "sm" then 8 else 12
	Ui.padding(button, 0, side, 0, if o.icon then side - 2 else side)
	list(button, true, 6, { HorizontalAlignment = Enum.HorizontalAlignment.Center })
	local image = if o.icon then icon(button, o.icon, if o.size == "sm" then 12 else S.iconSmall, nil, { LayoutOrder = 1 }) else nil
	local label = text({
		Name = "Text",
		Text = o.text or "",
		FontFace = F.semibold,
		TextSize = if o.size == "sm" then T.small else T.body,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 1, 0),
		LayoutOrder = 2,
		Parent = button,
	})
	label.Visible = (o.text or "") ~= ""
	local s = skin(button, o.style or "secondary", label, image)
	if o.tooltip then
		Ui.tooltip(button, o.tooltip)
	end
	button.Activated:Connect(function()
		if s.isEnabled() then
			fire(o.onClick, button)
		end
	end)
	local ctl = {
		setText = function(value: string)
			label.Text = value
			label.Visible = value ~= ""
		end,
		setIcon = function(name: string?)
			if image then
				image.Image = Icons.get(name)
				image.Visible = name ~= nil
			end
		end,
		setEnabled = s.setEnabled,
		setStyle = s.setStyle,
	}
	if o.enabled == false then
		s.setEnabled(false)
	end
	return button, ctl
end

function Ui.IconButton(parent: Instance, o: { [string]: any })
	local size = o.size or S.button
	local button = new("TextButton", {
		Name = o.name or "IconButton",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = C.surface2,
		Size = UDim2.fromOffset(size, size),
		LayoutOrder = o.layoutOrder or 0,
		Parent = parent,
	})
	Ui.corner(button, R.md)
	local image = icon(button, o.icon, o.iconSize or math.floor(size * 0.55), nil, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
	})
	local baseStyle = o.style or "ghost"
	local s = skin(button, if o.active then "active" else baseStyle, nil, image)
	if o.tooltip then
		Ui.tooltip(button, o.tooltip)
	end
	button.Activated:Connect(function()
		if s.isEnabled() then
			fire(o.onClick, button)
		end
	end)
	return button, {
		setIcon = function(name: string)
			image.Image = Icons.get(name)
		end,
		setActive = function(on: boolean)
			s.setStyle(if on then "active" else baseStyle)
		end,
		setEnabled = s.setEnabled,
		setTooltip = function(value: string)
			button:SetAttribute("Tooltip", value)
		end,
	}
end

-- Inputs ----------------------------------------------------------------------------------------

local function inputBox(parent: Instance, props: { [string]: any }): (Frame, TextBox)
	local frame = new("Frame", {
		Name = props.name or "Input",
		BackgroundColor3 = C.surface2,
		Size = props.size or UDim2.new(1, 0, 0, S.row),
		Position = props.position or UDim2.new(),
		AnchorPoint = props.anchor or Vector2.zero,
		LayoutOrder = props.layoutOrder or 0,
		Parent = parent,
	})
	Ui.corner(frame, R.md)
	local stroke = Ui.stroke(frame, C.border)
	local box = new("TextBox", {
		Name = "Box",
		BackgroundTransparency = 1,
		ClearTextOnFocus = false,
		Text = props.text or "",
		PlaceholderText = props.placeholder or "",
		PlaceholderColor3 = C.textMuted,
		TextColor3 = C.text,
		FontFace = if props.mono then F.mono else F.regular,
		TextSize = if props.mono then T.small else T.body,
		TextXAlignment = props.align or Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(props.left or 8, 0),
		Size = UDim2.new(1, -((props.left or 8) + (props.right or 8)), 1, 0),
		Parent = frame,
	})
	box.Focused:Connect(function()
		Anim.tween(stroke, { Color = C.accent }, Theme.motion.fast)
	end)
	box.FocusLost:Connect(function()
		Anim.tween(stroke, { Color = C.border }, Theme.motion.fast)
	end)
	Anim.bindHover(frame, function(on)
		if not box:IsFocused() then
			Anim.tween(stroke, { Color = if on then C.borderStrong else C.border }, Theme.motion.fast)
		end
	end)
	return frame, box
end

-- A row with a fixed-width label on the left and `content` filling the rest.
local function row(parent: Instance, o: { [string]: any }, height: number?): (Frame, Frame)
	local frame = new("Frame", {
		Name = o.name or (o.label and ("Row_" .. tostring(o.label))) or "Row",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, height or S.row),
		LayoutOrder = o.layoutOrder or 0,
		Parent = parent,
	})
	local labelWidth = if o.label then (o.labelWidth or S.labelWidth) else 0
	if o.label then
		text({
			Name = "Label",
			Text = o.label,
			TextColor3 = C.textDim,
			TextSize = T.body,
			FontFace = F.regular,
			Size = UDim2.new(0, labelWidth - 6, 1, 0),
			Parent = frame,
		})
	end
	local content = new("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(labelWidth, 0),
		Size = UDim2.new(1, -labelWidth, 1, 0),
		Parent = frame,
	})
	if o.tooltip then
		Ui.tooltip(frame, o.tooltip)
	end
	return frame, content
end

function Ui.SearchBox(parent: Instance, o: { [string]: any })
	local frame, box = inputBox(parent, {
		name = o.name or "SearchBox",
		placeholder = o.placeholder or "Search...",
		text = o.value or "",
		size = UDim2.new(1, 0, 0, 32),
		left = 32,
		right = 30,
		layoutOrder = o.layoutOrder,
	})
	icon(frame, "search", 14, C.textMuted, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 11, 0.5, 0),
	})
	local clear = Ui.IconButton(frame, {
		icon = "close",
		size = 22,
		iconSize = 10,
		tooltip = "Clear search",
		onClick = function()
			box.Text = ""
			box:CaptureFocus()
		end,
	})
	clear.AnchorPoint = Vector2.new(1, 0.5)
	clear.Position = UDim2.new(1, -5, 0.5, 0)
	clear.Visible = box.Text ~= ""
	local token = 0
	local silent = false
	box:GetPropertyChangedSignal("Text"):Connect(function()
		clear.Visible = box.Text ~= ""
		if silent then
			return
		end
		token += 1
		local mine = token
		task.delay(0.12, function()
			if mine == token then
				fire(o.onChanged, box.Text)
			end
		end)
	end)
	return frame, {
		set = function(value: string)
			silent = true
			box.Text = value or ""
			silent = false
		end,
		get = function(): string
			return box.Text
		end,
		focus = function()
			box:CaptureFocus()
		end,
		box = box,
	}
end

function Ui.Chips(parent: Instance, o: { [string]: any })
	local frame = new("Frame", {
		Name = o.name or "Chips",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = o.layoutOrder or 0,
		Parent = parent,
	})
	list(frame, true, 4, { Wraps = true, VerticalAlignment = Enum.VerticalAlignment.Top })
	local selected = o.selected
	local items = parseItems(o.items)
	local buttons: { [any]: { button: TextButton, label: TextLabel, refresh: () -> () } } = {}

	local function build()
		for _, entry in buttons do
			entry.button:Destroy()
		end
		table.clear(buttons)
		for index, item in items do
			local chip = new("TextButton", {
				Name = "Chip_" .. item.label,
				Text = "",
				AutoButtonColor = false,
				BackgroundColor3 = C.surface2,
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(0, 26),
				AutomaticSize = Enum.AutomaticSize.X,
				LayoutOrder = index,
				Parent = frame,
			})
			Ui.corner(chip, R.md)
			Ui.padding(chip, 0, 10)
			local label = text({
				Name = "Text",
				Text = item.label,
				TextSize = T.small,
				FontFace = F.medium,
				TextColor3 = C.textDim,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.new(0, 0, 1, 0),
				TextTruncate = Enum.TextTruncate.None,
				Parent = chip,
			})
			local hovered = false
			local function refresh()
				local on = item.id == selected
				Anim.tween(chip, {
					BackgroundColor3 = if on then C.accent else C.surface2,
					BackgroundTransparency = if on or hovered then 0 else 1,
				}, Theme.motion.fast)
				Anim.tween(label, { TextColor3 = if on then C.onAccent elseif hovered then C.text else C.textDim }, Theme.motion.fast)
			end
			Anim.bindHover(chip, function(on)
				hovered = on
				refresh()
			end)
			Anim.press(chip, 0.95)
			chip.Activated:Connect(function()
				if selected ~= item.id then
					selected = item.id
					for _, entry in buttons do
						entry.refresh()
					end
					fire(o.onSelect, item.id)
				end
			end)
			buttons[item.id] = { button = chip, label = label, refresh = refresh }
			refresh()
		end
	end
	build()
	return frame, {
		set = function(id: any)
			selected = id
			for _, entry in buttons do
				entry.refresh()
			end
		end,
		get = function()
			return selected
		end,
		setItems = function(newItems: { any }, newSelected: any?)
			items = parseItems(newItems)
			if newSelected ~= nil then
				selected = newSelected
			end
			build()
		end,
	}
end

-- Grid + cards ---------------------------------------------------------------------------------

function Ui.Grid(parent: Instance, o: { [string]: any }?)
	local opts = o or {}
	local baseMin = opts.minCell or 110
	local aspect = opts.aspect or 1
	local gap = opts.gap or S.gap
	local extra = opts.extra or 0
	local frame = new("Frame", {
		Name = opts.name or "Grid",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = opts.layoutOrder or 0,
		Parent = parent,
	})
	local layout = new("UIGridLayout", {
		CellPadding = UDim2.fromOffset(gap, gap),
		CellSize = UDim2.fromOffset(baseMin, baseMin / aspect + extra),
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = Enum.FillDirection.Horizontal,
		Parent = frame,
	})
	local function refresh()
		local width = frame.AbsoluteSize.X
		if width <= 0 then
			return
		end
		local scale = Theme.cardScale[State.get("cardSize") or "medium"] or 1
		local minCell = baseMin * scale
		local columns = math.max(1, math.floor((width + gap) / (minCell + gap)))
		local cell = math.floor((width - gap * (columns - 1)) / columns)
		layout.CellSize = UDim2.fromOffset(cell, math.floor(cell / aspect + extra))
	end
	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh)
	local disconnect = State.changed("cardSize", refresh)
	frame.Destroying:Connect(disconnect)
	task.defer(refresh)

	-- children added in the same frame pop in one after another
	local batch: { GuiObject } = {}
	local scheduled = false
	frame.ChildAdded:Connect(function(child)
		if not child:IsA("GuiObject") or Anim.isReduced() then
			return
		end
		table.insert(batch, child)
		if not scheduled then
			scheduled = true
			task.defer(function()
				scheduled = false
				local items = batch
				batch = {}
				table.sort(items, function(a, b)
					return a.LayoutOrder < b.LayoutOrder
				end)
				Anim.stagger(items)
			end)
		end
	end)
	return frame, {
		refresh = refresh,
		setMinCell = function(value: number)
			baseMin = value
			refresh()
		end,
		layout = layout,
	}
end

function Ui.Card(parent: Instance, o: { [string]: any })
	local selected = o.selected == true
	local hovered = false
	local card = new("TextButton", {
		Name = o.name or ("Card_" .. tostring(o.title)),
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = C.surface,
		Size = UDim2.fromOffset(110, 110),
		LayoutOrder = o.layoutOrder or 0,
		ClipsDescendants = false,
		Parent = parent,
	})
	Ui.corner(card, R.lg)
	local stroke = Ui.stroke(card, C.border)
	local well = new("Frame", {
		Name = "Preview",
		BackgroundColor3 = C.preview,
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 1, -(S.cardTitle + 4)),
		ClipsDescendants = true,
		Parent = card,
	})
	Ui.corner(well, R.md)
	local placeholder = icon(well, "image", 22, C.textMuted, {
		Name = "Placeholder",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		ImageTransparency = 0.3,
	})
	local image = new("ImageLabel", {
		Name = "Image",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.9, 0.9),
		ScaleType = Enum.ScaleType.Fit,
		Image = o.image or "",
		ImageColor3 = o.imageColor or Color3.new(1, 1, 1),
		Parent = well,
	})
	local zoom = new("UIScale", { Name = "Zoom", Parent = image })
	placeholder.Visible = (o.image or "") == ""
	local tag = text({
		Name = "Subtitle",
		Text = o.subtitle or "",
		TextSize = T.tiny,
		TextColor3 = C.textDim,
		BackgroundTransparency = 0.35,
		BackgroundColor3 = C.backdrop,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 16),
		Position = UDim2.fromOffset(4, 4),
		TextTruncate = Enum.TextTruncate.None,
		ZIndex = 2,
		Parent = well,
	})
	Ui.corner(tag, R.sm)
	Ui.padding(tag, 0, 5)
	tag.Visible = (o.subtitle or "") ~= ""
	local menuWidth = if o.onMenu then 26 else 0
	local title = text({
		Name = "Title",
		Text = o.title or "",
		TextSize = T.small,
		FontFace = F.medium,
		Position = UDim2.new(0, 8, 1, -S.cardTitle),
		Size = UDim2.new(1, -(12 + menuWidth), 0, S.cardTitle),
		Parent = card,
	})
	if o.onMenu then
		local menu = Ui.IconButton(card, {
			icon = "more",
			size = 22,
			iconSize = 14,
			tooltip = "More",
			onClick = function(button)
				o.onMenu(button)
			end,
		})
		menu.AnchorPoint = Vector2.new(1, 0.5)
		menu.Position = UDim2.new(1, -4, 1, -S.cardTitle / 2)
	end
	local function refresh()
		Anim.tween(stroke, {
			Color = if selected then C.accent elseif hovered then C.borderStrong else C.border,
			Thickness = if selected then 2 else 1,
		}, Theme.motion.fast)
		Anim.tween(card, { BackgroundColor3 = if hovered or selected then C.surface2 else C.surface }, Theme.motion.fast)
		Anim.tween(zoom, { Scale = if hovered then 1.07 else 1 }, Theme.motion.slow)
	end
	Anim.bindHover(card, function(on)
		hovered = on
		refresh()
	end)
	Anim.press(card, 0.97)
	card.Activated:Connect(function()
		fire(o.onClick, card)
	end)
	if o.tooltip then
		Ui.tooltip(card, o.tooltip)
	end
	refresh()
	return card, {
		setSelected = function(on: boolean)
			selected = on == true
			refresh()
		end,
		setImage = function(id: string?, color: Color3?)
			image.Image = id or ""
			placeholder.Visible = (id or "") == ""
			if color then
				image.ImageColor3 = color
			end
		end,
		setTitle = function(value: string)
			title.Text = value
		end,
		setSubtitle = function(value: string?)
			tag.Text = value or ""
			tag.Visible = (value or "") ~= ""
		end,
		image = image,
		well = well,
	}
end

function Ui.DashedCard(parent: Instance, o: { [string]: any })
	local card = new("TextButton", {
		Name = o.name or "DashedCard",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = C.accent,
		BackgroundTransparency = 0.96,
		Size = UDim2.fromOffset(110, 110),
		LayoutOrder = o.layoutOrder or -1000,
		Parent = parent,
	})
	Ui.corner(card, R.lg)
	local dashes = new("Frame", { Name = "Dashes", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = card })
	local DASH, GAP, WIDTH, INSET = 7, 5, 1.5, 7
	local lastSize = Vector2.zero
	local function rebuild()
		local size = card.AbsoluteSize
		if size == lastSize or size.X < 20 then
			return
		end
		lastSize = size
		dashes:ClearAllChildren()
		local function edge(horizontal: boolean, fixed: number, from: number, to: number)
			local pos = from
			while pos < to do
				local len = math.min(DASH, to - pos)
				new("Frame", {
					BackgroundColor3 = C.accent,
					BackgroundTransparency = 0.15,
					Position = if horizontal then UDim2.fromOffset(pos, fixed) else UDim2.fromOffset(fixed, pos),
					Size = if horizontal then UDim2.fromOffset(len, WIDTH) else UDim2.fromOffset(WIDTH, len),
					Parent = dashes,
				})
				pos += DASH + GAP
			end
		end
		edge(true, 0, INSET, size.X - INSET)
		edge(true, size.Y - WIDTH, INSET, size.X - INSET)
		edge(false, 0, INSET, size.Y - INSET)
		edge(false, size.X - WIDTH, INSET, size.Y - INSET)
		-- rounded corners: quarter arcs drawn as a small stroked frame clipped into each corner
		for _, corner in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
			local clip = new("Frame", {
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				Size = UDim2.fromOffset(INSET, INSET),
				Position = UDim2.fromOffset(corner.X * (size.X - INSET), corner.Y * (size.Y - INSET)),
				Parent = dashes,
			})
			local ring = new("Frame", {
				BackgroundTransparency = 1,
				-- the stroke is drawn outside the ring, so inset the ring by the stroke width
				Size = UDim2.fromOffset(INSET * 2 - WIDTH * 2, INSET * 2 - WIDTH * 2),
				Position = UDim2.fromOffset(-corner.X * INSET + WIDTH, -corner.Y * INSET + WIDTH),
				Parent = clip,
			})
			Ui.corner(ring, UDim.new(0, INSET))
			Ui.stroke(ring, C.accent, WIDTH, 0.15)
		end
	end
	card:GetPropertyChangedSignal("AbsoluteSize"):Connect(rebuild)
	task.defer(rebuild)
	local content = new("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -12, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = card,
	})
	list(content, false, 6, { HorizontalAlignment = Enum.HorizontalAlignment.Center })
	local plusIcon = icon(content, o.icon or "plus", 26, C.accentHover, { LayoutOrder = 1 })
	local label = text({
		Name = "Title",
		Text = o.title or "New",
		TextSize = T.body,
		FontFace = F.medium,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 18),
		LayoutOrder = 2,
		Parent = content,
	})
	Anim.bindHover(card, function(on)
		Anim.tween(card, { BackgroundTransparency = if on then 0.88 else 0.96 }, Theme.motion.fast)
		Anim.tween(Anim.scale(plusIcon), { Scale = if on then 1.15 else 1 }, Theme.motion.normal, Enum.EasingStyle.Back)
	end)
	Anim.press(card, 0.97)
	card.Activated:Connect(function()
		fire(o.onClick, card)
	end)
	return card, {
		setTitle = function(value: string)
			label.Text = value
		end,
	}
end

-- Section ---------------------------------------------------------------------------------------

function Ui.Section(parent: Instance, o: { [string]: any })
	local collapsible = o.collapsible ~= false
	local collapsed = o.collapsed == true
	local root = new("Frame", {
		Name = o.name or ("Section_" .. tostring(o.title)),
		BackgroundColor3 = C.surface,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = o.layoutOrder or 0,
		Parent = parent,
	})
	Ui.corner(root, R.lg)
	Ui.stroke(root, C.border)
	list(root, false, 0)
	local header = new(if collapsible then "TextButton" else "Frame", {
		Name = "Header",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 38),
		LayoutOrder = 1,
		Parent = root,
	})
	if collapsible then
		(header :: any).Text = "";
		(header :: any).AutoButtonColor = false
	end
	local title = text({
		Name = "Title",
		Text = o.title or "",
		FontFace = F.semibold,
		TextSize = T.title,
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -60, 1, 0),
		Parent = header,
	})
	local right = new("Frame", {
		Name = "Actions",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(0, 24),
		AutomaticSize = Enum.AutomaticSize.X,
		Parent = header,
	})
	list(right, true, 2, { HorizontalAlignment = Enum.HorizontalAlignment.Right })
	for index, spec in o.actions or {} do
		Ui.IconButton(right, {
			icon = spec.icon,
			tooltip = spec.tooltip,
			size = 24,
			iconSize = 14,
			layoutOrder = index,
			onClick = spec.onClick,
		})
	end
	local chevron = nil
	if collapsible then
		chevron = icon(right, "chevron_down", 14, C.textDim, { LayoutOrder = 100 })
		local holder = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(24, 24), LayoutOrder = 100, Parent = right })
		chevron.Parent = holder
		chevron.AnchorPoint = Vector2.new(0.5, 0.5)
		chevron.Position = UDim2.fromScale(0.5, 0.5)
	end
	right:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		title.Size = UDim2.new(1, -(right.AbsoluteSize.X + 24), 1, 0)
	end)
	local body = new("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		Visible = not collapsed,
		Parent = root,
	})
	Ui.padding(body, 0, 12, 12, 12)
	list(body, false, 6)
	local function apply()
		body.Visible = not collapsed
		if chevron then
			Anim.tween(chevron, { Rotation = if collapsed then -90 else 0 }, Theme.motion.normal)
		end
	end
	if collapsible then
		header.MouseEnter:Connect(function()
			Anim.tween(title, { TextColor3 = C.accentText }, Theme.motion.fast)
		end)
		header.MouseLeave:Connect(function()
			Anim.tween(title, { TextColor3 = C.text }, Theme.motion.fast)
		end)
		;(header :: TextButton).Activated:Connect(function()
			collapsed = not collapsed
			apply()
			fire(o.onToggle, collapsed)
		end)
	end
	if chevron then
		chevron.Rotation = if collapsed then -90 else 0
	end
	return root, body, {
		setCollapsed = function(on: boolean)
			collapsed = on
			apply()
		end,
		isCollapsed = function()
			return collapsed
		end,
		setTitle = function(value: string)
			title.Text = value
		end,
		actions = right,
	}
end

-- Sliders ---------------------------------------------------------------------------------------

local function track(parent: Instance): (TextButton, Frame, Frame)
	local area = new("TextButton", {
		Name = "Track",
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -(S.valueWidth + 10), 1, 0),
		Parent = parent,
	})
	local bar = new("Frame", {
		Name = "Bar",
		BackgroundColor3 = C.track,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 6, 0.5, 0),
		Size = UDim2.new(1, -12, 0, 4),
		Parent = area,
	})
	Ui.corner(bar, R.pill)
	local fill = new("Frame", { Name = "Fill", BackgroundColor3 = C.accent, Size = UDim2.fromScale(0, 1), Parent = bar })
	Ui.corner(fill, R.pill)
	return area, bar, fill
end

local function knob(bar: Frame): Frame
	local k = new("Frame", {
		Name = "Knob",
		BackgroundColor3 = C.accentHover,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(12, 12),
		ZIndex = 2,
		Parent = bar,
	})
	Ui.corner(k, R.pill)
	Ui.stroke(k, C.text, 1.5, 0.1)
	return k
end

function Ui.SliderRow(parent: Instance, o: { [string]: any })
	local min, max = o.min or 0, o.max or 1
	local step = o.step
	local decimals = o.decimals or decimalsFor(step)
	local value = o.value or min
	local frame, content = row(parent, o)
	local area, bar, fill = track(content)
	local k = knob(bar)
	local valueFrame, box = inputBox(content, {
		size = UDim2.fromOffset(S.valueWidth, 24),
		position = UDim2.new(1, 0, 0.5, 0),
		anchor = Vector2.new(1, 0.5),
		align = Enum.TextXAlignment.Center,
		left = 4,
		right = 4,
	})
	valueFrame.Name = "Value"
	local function render(instant: boolean?)
		local alpha = if max > min then math.clamp((value - min) / (max - min), 0, 1) else 0
		local time = if instant then 0 else 0.06
		Anim.tween(fill, { Size = UDim2.fromScale(alpha, 1) }, time, Enum.EasingStyle.Linear)
		Anim.tween(k, { Position = UDim2.fromScale(alpha, 0.5) }, time, Enum.EasingStyle.Linear)
		if not box:IsFocused() then
			box.Text = formatNumber(value, decimals)
		end
	end
	local function setFromX(x: number)
		local alpha = math.clamp((x - bar.AbsolutePosition.X) / math.max(1, bar.AbsoluteSize.X), 0, 1)
		local v = math.clamp(snap(min + alpha * (max - min), min, step), min, max)
		if v ~= value then
			value = v
			render(true)
			fire(o.onChange, value, false)
		end
	end
	area.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			setFromX(input.Position.X)
			Anim.tween(Anim.scale(k), { Scale = 1.25 }, Theme.motion.fast)
			drag(area, function(point)
				setFromX(point.X)
			end, function()
				Anim.tween(Anim.scale(k), { Scale = 1 }, Theme.motion.fast)
				fire(o.onChange, value, true)
			end)
		end
	end)
	Anim.bindHover(area, function(on)
		Anim.tween(bar, { BackgroundColor3 = if on then C.borderStrong else C.track }, Theme.motion.fast)
	end)
	box.FocusLost:Connect(function()
		local typed = tonumber(box.Text)
		if typed then
			typed = snap(typed, min, step)
			if o.clamp then
				typed = math.clamp(typed, min, max)
			end
			value = typed
			fire(o.onChange, value, true)
		end
		render()
	end)
	render(true)
	return frame, {
		set = function(v: number)
			if type(v) == "number" then
				value = v
				render()
			end
		end,
		get = function(): number
			return value
		end,
		setRange = function(newMin: number, newMax: number)
			min, max = newMin, newMax
			render()
		end,
	}
end

local function toRange(value: any, fallback: number): (number, number)
	if typeof(value) == "NumberRange" then
		return value.Min, value.Max
	elseif type(value) == "table" then
		local a = value.Min or value.min or value[1] or fallback
		local b = value.Max or value.max or value[2] or a
		return a, b
	elseif type(value) == "number" then
		return value, value
	end
	return fallback, fallback
end

function Ui.RangeRow(parent: Instance, o: { [string]: any })
	local min, max = o.min or 0, o.max or 1
	local step = o.step
	local decimals = o.decimals or decimalsFor(step)
	local lo, hi = toRange(o.value, min)
	local frame, content = row(parent, o)
	local area, bar, fill = track(content)
	local wide = S.valueWidth + 18
	area.Size = UDim2.new(1, -(wide + 10), 1, 0)
	local kLo, kHi = knob(bar), knob(bar)
	local valueFrame, box = inputBox(content, {
		size = UDim2.fromOffset(wide, 24),
		position = UDim2.new(1, 0, 0.5, 0),
		anchor = Vector2.new(1, 0.5),
		align = Enum.TextXAlignment.Center,
		left = 4,
		right = 4,
	})
	valueFrame.Name = "Value"
	local function alphaOf(v: number): number
		return if max > min then math.clamp((v - min) / (max - min), 0, 1) else 0
	end
	local function render()
		local a, b = alphaOf(lo), alphaOf(hi)
		fill.Position = UDim2.fromScale(a, 0)
		fill.Size = UDim2.fromScale(math.max(0, b - a), 1)
		kLo.Position = UDim2.fromScale(a, 0.5)
		kHi.Position = UDim2.fromScale(b, 0.5)
		if not box:IsFocused() then
			box.Text = if lo == hi then formatNumber(lo, decimals) else formatNumber(lo, decimals) .. " - " .. formatNumber(hi, decimals)
		end
	end
	local function result(): NumberRange
		return NumberRange.new(math.min(lo, hi), math.max(lo, hi))
	end
	local which = "lo"
	local function setFromX(x: number)
		local alpha = math.clamp((x - bar.AbsolutePosition.X) / math.max(1, bar.AbsoluteSize.X), 0, 1)
		local v = math.clamp(snap(min + alpha * (max - min), min, step), min, max)
		if which == "lo" then
			lo = math.min(v, hi)
		else
			hi = math.max(v, lo)
		end
		render()
		fire(o.onChange, result(), false)
	end
	area.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			local alpha = math.clamp((input.Position.X - bar.AbsolutePosition.X) / math.max(1, bar.AbsoluteSize.X), 0, 1)
			local v = min + alpha * (max - min)
			which = if math.abs(v - lo) <= math.abs(v - hi) and not (lo == hi and v > hi) then "lo" else "hi"
			setFromX(input.Position.X)
			drag(area, function(point)
				setFromX(point.X)
			end, function()
				fire(o.onChange, result(), true)
			end)
		end
	end)
	box.FocusLost:Connect(function()
		local a, b = string.match(box.Text, "^%s*(%-?[%d%.]+)%s*[-–,]%s*(%-?[%d%.]+)%s*$")
		local na, nb = tonumber(a), tonumber(b)
		if not na then
			na = tonumber(box.Text)
			nb = na
		end
		if na and nb then
			lo, hi = math.min(na, nb), math.max(na, nb)
			fire(o.onChange, result(), true)
		end
		render()
	end)
	render()
	return frame, {
		set = function(v: any)
			lo, hi = toRange(v, lo)
			render()
		end,
		get = function(): NumberRange
			return result()
		end,
	}
end

function Ui.NumberField(parent: Instance, o: { [string]: any })
	local step = o.step
	local decimals = o.decimals or decimalsFor(step)
	local value = o.value or 0
	local frame, content = row(parent, o)
	if o.width and not o.label then
		frame.Size = UDim2.fromOffset(o.width, S.row)
	end
	local field, box = inputBox(content, {
		size = if o.label and o.width then UDim2.fromOffset(o.width, 24) else UDim2.new(1, 0, 0, 24),
		position = UDim2.new(if o.label and o.width then 1 else 0, 0, 0.5, 0),
		anchor = Vector2.new(if o.label and o.width then 1 else 0, 0.5),
		align = Enum.TextXAlignment.Left,
	})
	field.Name = "Field"
	local function render()
		if not box:IsFocused() then
			box.Text = formatNumber(value, decimals)
		end
	end
	box.FocusLost:Connect(function()
		local typed = tonumber(box.Text)
		if typed then
			typed = snap(typed, o.min, step)
			if o.min then
				typed = math.max(o.min, typed)
			end
			if o.max then
				typed = math.min(o.max, typed)
			end
			if typed ~= value then
				value = typed
				fire(o.onChange, value, true)
			end
		end
		render()
	end)
	render()
	return frame, {
		set = function(v: number)
			if type(v) == "number" then
				value = v
				render()
			end
		end,
		get = function(): number
			return value
		end,
		box = box,
	}
end

function Ui.Toggle(parent: Instance, o: { [string]: any })
	local value = o.value == true
	local frame, content = row(parent, { label = o.label, labelWidth = o.labelWidth or (if o.label then 1 else nil), layoutOrder = o.layoutOrder, name = o.name, tooltip = o.tooltip })
	if o.label then
		-- label takes the whole row, the switch sits at the right edge
		local label = frame:FindFirstChild("Label") :: TextLabel
		label.Size = UDim2.new(1, -50, 1, 0)
		content.Position = UDim2.new(1, -40, 0, 0)
		content.Size = UDim2.new(0, 40, 1, 0)
	end
	local switch = new("TextButton", {
		Name = "Switch",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = C.track,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(34, 18),
		Parent = content,
	})
	Ui.corner(switch, R.pill)
	local dot = new("Frame", {
		Name = "Dot",
		BackgroundColor3 = C.text,
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(14, 14),
		Position = UDim2.new(0, 2, 0.5, 0),
		Parent = switch,
	})
	Ui.corner(dot, R.pill)
	local function render(instant: boolean?)
		local time = if instant then 0 else Theme.motion.normal
		Anim.tween(switch, { BackgroundColor3 = if value then C.accent else C.track }, time)
		Anim.tween(dot, { Position = if value then UDim2.new(0, 18, 0.5, 0) else UDim2.new(0, 2, 0.5, 0) }, time)
	end
	local function flip()
		value = not value
		render()
		fire(o.onChange, value)
	end
	switch.Activated:Connect(flip)
	Anim.press(switch, 0.92)
	Anim.bindHover(switch, function(on)
		Anim.tween(dot, { BackgroundColor3 = if on then C.onAccent else C.text }, Theme.motion.fast)
	end)
	render(true)
	return frame, {
		set = function(v: boolean)
			value = v == true
			render()
		end,
		get = function(): boolean
			return value
		end,
	}
end

-- Popup list (Dropdown / Menu) -----------------------------------------------------------------

local function popupList(width: number, entries: { { text: string, icon: string?, danger: boolean?, checked: boolean?, onClick: () -> () } }): Frame
	local rowH = 26
	local height = math.min(#entries, 8) * rowH + 8
	local panel = new("Frame", {
		Name = "Popup",
		BackgroundColor3 = C.surface2,
		Size = UDim2.fromOffset(width, height),
	})
	Ui.corner(panel, R.md)
	Ui.stroke(panel, C.borderStrong)
	local scroll = new("ScrollingFrame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = C.borderStrong,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = panel,
	})
	Ui.padding(scroll, 4)
	list(scroll, false, 0)
	for index, entry in entries do
		local item = new("TextButton", {
			Name = "Item_" .. entry.text,
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = C.surface3,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, rowH),
			LayoutOrder = index,
			Parent = scroll,
		})
		Ui.corner(item, R.sm)
		local x = 8
		if entry.icon then
			icon(item, entry.icon, 14, if entry.danger then C.danger else C.textDim, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 8, 0.5, 0),
			})
			x = 28
		end
		text({
			Text = entry.text,
			TextSize = T.body,
			FontFace = if entry.checked then F.semibold else F.regular,
			TextColor3 = if entry.danger then C.danger elseif entry.checked then C.accentText else C.text,
			Position = UDim2.fromOffset(x, 0),
			Size = UDim2.new(1, -(x + 24), 1, 0),
			Parent = item,
		})
		if entry.checked then
			icon(item, "check", 12, C.accentText, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0) })
		end
		Anim.bindHover(item, function(on)
			Anim.tween(item, { BackgroundTransparency = if on then 0 else 1 }, Theme.motion.fast)
		end)
		item.Activated:Connect(entry.onClick)
	end
	return panel
end

function Ui.Menu(anchor: GuiObject, items: { { [string]: any } }): () -> ()
	local close: () -> () = function() end
	local entries = {}
	for _, item in items do
		table.insert(entries, {
			text = item.text,
			icon = item.icon,
			danger = item.danger,
			onClick = function()
				close()
				fire(item.onClick)
			end,
		})
	end
	local panel = popupList(170, entries)
	close = openPopup(anchor, panel, nil, true)
	return close
end

function Ui.Dropdown(parent: Instance, o: { [string]: any })
	local items = parseItems(o.items)
	local value = o.value
	local frame, content = row(parent, o)
	local field = new("TextButton", {
		Name = "Field",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = C.surface2,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, 0, 0, 26),
		Parent = content,
	})
	Ui.corner(field, R.md)
	local stroke = Ui.stroke(field, C.border)
	local label = text({
		Name = "Value",
		Text = "",
		TextSize = T.body,
		FontFace = F.regular,
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -34, 1, 0),
		Parent = field,
	})
	local chevron = icon(field, "chevron_down", 12, C.textDim, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -9, 0.5, 0),
	})
	local function render()
		local shown = labelFor(items, value)
		label.Text = shown or (if value ~= nil then tostring(value) else (o.placeholder or "Select..."))
		label.TextColor3 = if shown or value ~= nil then C.text else C.textMuted
	end
	local open = false
	Anim.bindHover(field, function(on)
		if not open then
			Anim.tween(stroke, { Color = if on then C.borderStrong else C.border }, Theme.motion.fast)
		end
	end)
	field.Activated:Connect(function()
		if open then
			Ui.closePopups()
			return
		end
		local entries = {}
		local close: () -> () = function() end
		for _, item in items do
			table.insert(entries, {
				text = item.label,
				checked = item.id == value,
				onClick = function()
					close()
					if item.id ~= value then
						value = item.id
						render()
						fire(o.onChange, value)
					end
				end,
			})
		end
		open = true
		Anim.tween(stroke, { Color = C.accent }, Theme.motion.fast)
		Anim.tween(chevron, { Rotation = 180 }, Theme.motion.normal)
		close = openPopup(field, popupList(math.max(120, field.AbsoluteSize.X), entries), function()
			open = false
			Anim.tween(stroke, { Color = C.border }, Theme.motion.fast)
			Anim.tween(chevron, { Rotation = 0 }, Theme.motion.normal)
		end)
	end)
	render()
	return frame, {
		set = function(v: any)
			value = v
			render()
		end,
		get = function()
			return value
		end,
		setItems = function(newItems: { any })
			items = parseItems(newItems)
			render()
		end,
	}
end

function Ui.TextField(parent: Instance, o: { [string]: any })
	local frame, content
	if o.stacked and o.label then
		frame = new("Frame", {
			Name = o.name or ("Field_" .. tostring(o.label)),
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, S.row + 20),
			LayoutOrder = o.layoutOrder or 0,
			Parent = parent,
		})
		text({ Name = "Label", Text = o.label, TextColor3 = C.textDim, FontFace = F.regular, Size = UDim2.new(1, 0, 0, 18), Parent = frame })
		content = new("Frame", { Name = "Content", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, S.row), Parent = frame })
	else
		frame, content = row(parent, o)
	end
	local actionWidth = if o.action then 30 else 0
	local field, box = inputBox(content, {
		size = UDim2.new(1, -actionWidth, 0, 26),
		position = UDim2.fromScale(0, 0.5),
		anchor = Vector2.new(0, 0.5),
		text = o.value or "",
		placeholder = o.placeholder,
		mono = o.mono,
	})
	field.Name = "Field"
	if o.action then
		local button = Ui.IconButton(content, {
			icon = o.action.icon or "folder",
			tooltip = o.action.tooltip,
			size = 26,
			iconSize = 14,
			style = "secondary",
			onClick = o.action.onClick,
		})
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.Position = UDim2.new(1, 0, 0.5, 0)
	end
	local committed = box.Text
	box.FocusLost:Connect(function()
		if box.Text ~= committed then
			committed = box.Text
			fire(o.onChange, box.Text)
		end
	end)
	if o.onInput then
		box:GetPropertyChangedSignal("Text"):Connect(function()
			if box:IsFocused() then
				fire(o.onInput, box.Text)
			end
		end)
	end
	return frame, {
		set = function(v: string)
			box.Text = v or ""
			committed = box.Text
		end,
		get = function(): string
			return box.Text
		end,
		focus = function()
			box:CaptureFocus()
		end,
		box = box,
	}
end

-- Colour picker ---------------------------------------------------------------------------------

local function toHex(color: Color3): string
	return "#" .. string.upper(color:ToHex())
end

local function parseHex(value: string): Color3?
	local clean = string.gsub(value, "[^%x]", "")
	if #clean == 3 then
		clean = string.gsub(clean, "(%x)", "%1%1")
	end
	if #clean ~= 6 then
		return nil
	end
	local ok, color = pcall(Color3.fromHex, clean)
	return if ok then color else nil
end

function Ui.ColorPicker(parent: Instance, o: { [string]: any })
	local value: Color3 = o.value or Color3.new(1, 1, 1)
	local frame, content = row(parent, o)
	local swatch = new("TextButton", {
		Name = "Swatch",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = value,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, -(S.valueWidth + 30), 0, 22),
		Parent = content,
	})
	Ui.corner(swatch, R.sm)
	local swatchStroke = Ui.stroke(swatch, C.borderStrong)
	local hexFrame, hexBox = inputBox(content, {
		size = UDim2.fromOffset(S.valueWidth + 22, 24),
		position = UDim2.new(1, 0, 0.5, 0),
		anchor = Vector2.new(1, 0.5),
		mono = true,
		align = Enum.TextXAlignment.Center,
		left = 4,
		right = 4,
	})
	hexFrame.Name = "Hex"
	local function render()
		swatch.BackgroundColor3 = value
		if not hexBox:IsFocused() then
			hexBox.Text = toHex(value)
		end
	end
	local function setColor(color: Color3, done: boolean)
		value = color
		render()
		fire(o.onChange, value, done)
	end
	hexBox.FocusLost:Connect(function()
		local color = parseHex(hexBox.Text)
		if color then
			setColor(color, true)
		else
			render()
		end
	end)
	Anim.bindHover(swatch, function(on)
		Anim.tween(swatchStroke, { Color = if on then C.text else C.borderStrong }, Theme.motion.fast)
	end)

	swatch.Activated:Connect(function()
		local h, s, v = value:ToHSV()
		local SV, HUE = 150, 14
		local panel = new("Frame", {
			Name = "ColorPopup",
			BackgroundColor3 = C.surface2,
			Size = UDim2.fromOffset(SV + HUE + 36, SV + 56),
		})
		Ui.corner(panel, R.lg)
		Ui.stroke(panel, C.borderStrong)
		local square = new("TextButton", {
			Name = "SV",
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = Color3.fromHSV(h, 1, 1),
			Position = UDim2.fromOffset(12, 12),
			Size = UDim2.fromOffset(SV, SV),
			Parent = panel,
		})
		Ui.corner(square, R.sm)
		local white = new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1), Parent = square })
		Ui.corner(white, R.sm)
		new("UIGradient", { Transparency = NumberSequence.new(0, 1), Parent = white })
		local black = new("Frame", { BackgroundColor3 = Color3.new(0, 0, 0), Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = square })
		Ui.corner(black, R.sm)
		new("UIGradient", { Transparency = NumberSequence.new(1, 0), Rotation = 90, Parent = black })
		local svCursor = new("Frame", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(10, 10),
			ZIndex = 3,
			Parent = square,
		})
		Ui.corner(svCursor, R.pill)
		Ui.stroke(svCursor, Color3.new(1, 1, 1), 2)
		local hue = new("TextButton", {
			Name = "Hue",
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = Color3.new(1, 1, 1),
			Position = UDim2.fromOffset(SV + 22, 12),
			Size = UDim2.fromOffset(HUE, SV),
			Parent = panel,
		})
		Ui.corner(hue, R.sm)
		local keys = {}
		for i = 0, 6 do
			table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV((i / 6) % 1, 1, 1)))
		end
		new("UIGradient", { Color = ColorSequence.new(keys), Rotation = 90, Parent = hue })
		local hueCursor = new("Frame", {
			BackgroundColor3 = Color3.new(1, 1, 1),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.new(1, 4, 0, 4),
			Position = UDim2.fromScale(0.5, h),
			Parent = hue,
		})
		Ui.corner(hueCursor, R.pill)
		Ui.stroke(hueCursor, C.bg, 1)
		local preview = new("Frame", {
			BackgroundColor3 = value,
			Position = UDim2.fromOffset(12, SV + 22),
			Size = UDim2.fromOffset(24, 24),
			Parent = panel,
		})
		Ui.corner(preview, R.sm)
		Ui.stroke(preview, C.borderStrong)
		local hexInPopup, popupBox = inputBox(panel, {
			size = UDim2.new(1, -96, 0, 24),
			position = UDim2.fromOffset(42, SV + 22),
			mono = true,
			text = toHex(value),
		})
		hexInPopup.Name = "Hex"
		local close: () -> () = function() end
		local doneButton = Ui.Button(panel, {
			text = "Done",
			style = "primary",
			size = "sm",
			onClick = function()
				close()
			end,
		})
		doneButton.AnchorPoint = Vector2.new(1, 0)
		doneButton.Position = UDim2.new(1, -12, 0, SV + 22)

		local function update(done: boolean)
			local color = Color3.fromHSV(h, s, v)
			square.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
			svCursor.Position = UDim2.fromScale(s, 1 - v)
			hueCursor.Position = UDim2.fromScale(0.5, h)
			preview.BackgroundColor3 = color
			if not popupBox:IsFocused() then
				popupBox.Text = toHex(color)
			end
			setColor(color, done)
		end
		local function pickSV(point: Vector2)
			s = math.clamp((point.X - square.AbsolutePosition.X) / SV, 0, 1)
			v = 1 - math.clamp((point.Y - square.AbsolutePosition.Y) / SV, 0, 1)
			update(false)
		end
		local function pickHue(point: Vector2)
			h = math.clamp((point.Y - hue.AbsolutePosition.Y) / SV, 0, 0.999)
			update(false)
		end
		square.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				pickSV(Vector2.new(input.Position.X, input.Position.Y))
				drag(square, pickSV, function()
					update(true)
				end)
			end
		end)
		hue.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				pickHue(Vector2.new(input.Position.X, input.Position.Y))
				drag(hue, pickHue, function()
					update(true)
				end)
			end
		end)
		popupBox.FocusLost:Connect(function()
			local color = parseHex(popupBox.Text)
			if color then
				h, s, v = color:ToHSV()
				update(true)
			end
		end)
		svCursor.Position = UDim2.fromScale(s, 1 - v)
		close = openPopup(swatch, panel)
	end)
	render()
	return frame, {
		set = function(color: Color3)
			if typeof(color) == "Color3" then
				value = color
				render()
			end
		end,
		get = function(): Color3
			return value
		end,
	}
end

-- Rows, header, feedback --------------------------------------------------------------------------

function Ui.ListRow(parent: Instance, o: { [string]: any })
	local selected = o.selected == true
	local hovered = false
	local height = if o.subtitle then 44 else 34
	local button = new("TextButton", {
		Name = o.name or ("Row_" .. tostring(o.title)),
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = C.surface,
		Size = UDim2.new(1, 0, 0, height),
		LayoutOrder = o.layoutOrder or 0,
		Parent = parent,
	})
	Ui.corner(button, R.md)
	local stroke = Ui.stroke(button, C.border)
	local x = 10
	if o.image then
		local thumb = new("ImageLabel", {
			Name = "Thumb",
			BackgroundColor3 = C.preview,
			Image = o.image,
			ScaleType = Enum.ScaleType.Fit,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 6, 0.5, 0),
			Size = UDim2.fromOffset(height - 10, height - 10),
			Parent = button,
		})
		Ui.corner(thumb, R.sm)
		x = height + 2
	elseif o.icon then
		icon(button, o.icon, 18, C.textDim, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0) })
		x = 36
	end
	local rightWidth = (if o.onMenu then 28 else 4)
	local rightLabel = text({
		Name = "Right",
		Text = o.right or "",
		TextSize = T.small,
		TextColor3 = C.textMuted,
		FontFace = F.regular,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -rightWidth - 4, 0.5, 0),
		Size = UDim2.fromOffset(0, 16),
		AutomaticSize = Enum.AutomaticSize.X,
		TextTruncate = Enum.TextTruncate.None,
		Parent = button,
	})
	local title = text({
		Name = "Title",
		Text = o.title or "",
		TextSize = T.body,
		FontFace = F.medium,
		Position = UDim2.new(0, x, 0, if o.subtitle then 6 else 0),
		Size = UDim2.new(1, -(x + rightWidth + 8), 0, if o.subtitle then 18 else height),
		Parent = button,
	})
	local subtitle = text({
		Name = "Subtitle",
		Text = o.subtitle or "",
		TextSize = T.small,
		FontFace = F.regular,
		TextColor3 = C.textMuted,
		Position = UDim2.fromOffset(x, 23),
		Size = UDim2.new(1, -(x + rightWidth + 8), 0, 15),
		Visible = o.subtitle ~= nil,
		Parent = button,
	})
	local function fitTitle()
		local used = rightLabel.AbsoluteSize.X + (if rightLabel.Text ~= "" then 8 else 0)
		title.Size = UDim2.new(1, -(x + rightWidth + 8 + used), 0, title.Size.Y.Offset)
	end
	rightLabel:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitTitle)
	if o.onMenu then
		local menu = Ui.IconButton(button, { icon = "more", size = 24, iconSize = 14, tooltip = "More", onClick = o.onMenu })
		menu.AnchorPoint = Vector2.new(1, 0.5)
		menu.Position = UDim2.new(1, -4, 0.5, 0)
	end
	local function refresh()
		Anim.tween(button, { BackgroundColor3 = if selected then C.accentSoft elseif hovered then C.surface2 else C.surface }, Theme.motion.fast)
		Anim.tween(stroke, { Color = if selected then C.accent else C.border }, Theme.motion.fast)
	end
	Anim.bindHover(button, function(on)
		hovered = on
		refresh()
	end)
	Anim.press(button, 0.985)
	button.Activated:Connect(function()
		fire(o.onClick, button)
	end)
	refresh()
	return button, {
		setSelected = function(on: boolean)
			selected = on == true
			refresh()
		end,
		setTitle = function(value: string)
			title.Text = value
		end,
		setSubtitle = function(value: string)
			subtitle.Text = value
		end,
		setRight = function(value: string)
			rightLabel.Text = value or ""
		end,
	}
end

function Ui.Header(parent: Instance, o: { [string]: any })
	local hasSub = o.subtitle ~= nil
	local frame = new("Frame", {
		Name = o.name or "Header",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, if hasSub then 44 else 34),
		LayoutOrder = o.layoutOrder or 0,
		Parent = parent,
	})
	local title = text({
		Name = "Title",
		Text = o.title or "",
		FontFace = F.bold,
		TextSize = T.heading,
		Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.fromOffset(0, if hasSub then 2 else 5),
		Parent = frame,
	})
	local subtitle = text({
		Name = "Subtitle",
		Text = o.subtitle or "",
		FontFace = F.regular,
		TextSize = T.small,
		TextColor3 = C.textDim,
		Size = UDim2.new(1, 0, 0, 16),
		Position = UDim2.fromOffset(0, 26),
		Visible = hasSub,
		Parent = frame,
	})
	local actions = new("Frame", {
		Name = "Actions",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 3),
		Size = UDim2.fromOffset(0, S.button),
		AutomaticSize = Enum.AutomaticSize.X,
		Parent = frame,
	})
	list(actions, true, 6, { HorizontalAlignment = Enum.HorizontalAlignment.Right })
	for index, spec in o.actions or {} do
		if typeof(spec) == "Instance" then
			spec.LayoutOrder = index
			spec.Parent = actions
		elseif spec.iconOnly then
			local opts = table.clone(spec)
			opts.layoutOrder = index
			Ui.IconButton(actions, opts)
		else
			local opts = table.clone(spec)
			opts.layoutOrder = index
			Ui.Button(actions, opts)
		end
	end
	local function fit()
		local used = actions.AbsoluteSize.X
		local w = UDim2.new(1, -(used + (if used > 0 then 10 else 0)), 0, 24)
		title.Size = w
		subtitle.Size = UDim2.new(w.X.Scale, w.X.Offset, 0, 16)
	end
	actions:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	task.defer(fit)
	return frame, {
		setTitle = function(value: string)
			title.Text = value
		end,
		setSubtitle = function(value: string?)
			subtitle.Text = value or ""
			local show = value ~= nil and value ~= ""
			subtitle.Visible = show
			frame.Size = UDim2.new(1, 0, 0, if show then 44 else 34)
			title.Position = UDim2.fromOffset(0, if show then 2 else 5)
		end,
		actions = actions,
	}
end

local toastStack: Frame? = nil
local toastCount = 0

function Ui.Toast(message: string, kind: string?, duration: number?)
	local layer = Ui.overlay()
	if not layer then
		print("[Yuno] " .. tostring(message))
		return
	end
	if not toastStack or toastStack.Parent ~= layer then
		toastStack = new("Frame", {
			Name = "Toasts",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -12),
			Size = UDim2.new(1, -24, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			ZIndex = Z.toast,
			Parent = layer,
		})
		list(toastStack, false, 6, {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
		})
	end
	toastCount += 1
	local tint = ({ success = C.success, warning = C.warning, error = C.danger, info = C.accent })[kind or "info"] or C.accent
	local toast = new("Frame", {
		Name = "Toast",
		BackgroundColor3 = C.surface2,
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		LayoutOrder = toastCount,
		ZIndex = Z.toast,
		Parent = toastStack,
	})
	Ui.corner(toast, R.md)
	Ui.stroke(toast, tint, 1, 0.3)
	Ui.padding(toast, 8, 12, 8, 10)
	list(toast, true, 8)
	local dot = new("Frame", { BackgroundColor3 = tint, Size = UDim2.fromOffset(8, 8), LayoutOrder = 1, ZIndex = Z.toast, Parent = toast })
	Ui.corner(dot, R.pill)
	local label = text({
		Text = message,
		TextSize = T.body,
		AutomaticSize = Enum.AutomaticSize.XY,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		Size = UDim2.fromOffset(0, 0),
		LayoutOrder = 2,
		ZIndex = Z.toast,
		Parent = toast,
	})
	new("UISizeConstraint", { MaxSize = Vector2.new(math.max(160, layer.AbsoluteSize.X - 80), math.huge), Parent = label })
	Anim.appear(toast)
	task.delay(duration or 2.5, function()
		if not toast.Parent then
			return
		end
		Anim.fade(label, false, Theme.motion.normal)
		Anim.fade(dot, false, Theme.motion.normal)
		local tween = Anim.tween(toast, { BackgroundTransparency = 1 }, Theme.motion.normal)
		if tween then
			tween.Completed:Wait()
		end
		toast:Destroy()
	end)
end

function Ui.Confirm(message: string, onYes: () -> (), o: { [string]: any }?)
	local opts = o or {}
	local layer = Ui.overlay()
	if not layer then
		warn("[Yuno] Confirm without overlay: " .. message)
		return
	end
	Ui.closePopups()
	local backdrop = new("TextButton", {
		Name = "ConfirmBackdrop",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = C.backdrop,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = Z.modal,
		Parent = layer,
	})
	Anim.tween(backdrop, { BackgroundTransparency = 0.45 }, Theme.motion.normal)
	local dialog = new("Frame", {
		Name = "Dialog",
		BackgroundColor3 = C.surface,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0, math.min(320, layer.AbsoluteSize.X - 32), 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = Z.modal + 1,
		Parent = backdrop,
	})
	Ui.corner(dialog, R.xl)
	Ui.stroke(dialog, C.borderStrong)
	Ui.padding(dialog, 16)
	list(dialog, false, 10)
	Ui.Label(dialog, { text = opts.title or "Are you sure?", font = F.bold, size = T.title, layoutOrder = 1 })
	Ui.Label(dialog, { text = message, wrap = true, color = C.textDim, font = F.regular, layoutOrder = 2 })
	local buttons = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, S.button), LayoutOrder = 3, Parent = dialog })
	list(buttons, true, 8, { HorizontalAlignment = Enum.HorizontalAlignment.Right })
	local function close()
		backdrop:Destroy()
	end
	Ui.Button(buttons, { text = opts.no or "Cancel", style = "ghost", layoutOrder = 1, onClick = close })
	Ui.Button(buttons, {
		text = opts.yes or "Confirm",
		style = if opts.danger then "danger" else "primary",
		layoutOrder = 2,
		onClick = function()
			close()
			fire(onYes)
		end,
	})
	backdrop.Activated:Connect(close)
	Anim.appear(dialog)
end

function Ui.Empty(parent: Instance, message: string, o: { [string]: any }?)
	local opts = o or {}
	local frame = new("Frame", {
		Name = "Empty",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = opts.layoutOrder or 0,
		Parent = parent,
	})
	Ui.padding(frame, 24, 12)
	list(frame, false, 10, { HorizontalAlignment = Enum.HorizontalAlignment.Center })
	icon(frame, opts.icon or "effects", 32, C.textMuted, { LayoutOrder = 1, ImageTransparency = 0.2 })
	Ui.Label(frame, {
		text = message,
		wrap = true,
		color = C.textDim,
		font = F.regular,
		align = Enum.TextXAlignment.Center,
		layoutOrder = 2,
	})
	if opts.action then
		local spec = table.clone(opts.action)
		spec.layoutOrder = 3
		Ui.Button(frame, spec)
	end
	return frame
end

return Ui
