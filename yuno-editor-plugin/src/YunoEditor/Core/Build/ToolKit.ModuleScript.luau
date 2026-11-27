-- Scripted By 13xBlister Discord Acc:Berqt1
-- Page helpers shared by the builder tool sections (Building, Brush, Gap Fill ...). Built on ctx.Ui so the
-- tools look like the rest of the editor.
--
--   local kit = ToolKit.new(container, ctx, { title, subtitle, help, keys })
--   kit.scroll                                  the page scroller
--   kit:section(title, collapsed?) -> body
--   kit:text(parent, text, color?)              wrapped small label
--   kit:buttons(parent, { { text, style?, tooltip?, onClick } }, columns?) -> { [i]: ctl }   equal-width row
--   kit:number(parent, label, value, onChange, opts?) -> ctl       (opts = { min, max, step, tooltip })
--   kit:toggle(parent, label, value, onChange, tooltip?) -> ctl
--   kit:dropdown(parent, label, items, value, onChange) -> ctl
--   kit:chips(parent, items, selected, onSelect) -> ctl
--   kit:selection(parent) -> label         live "N selected" line
--   kit:run(name, fn) -> ...               pcall + toast on error; fn may return a success message (string)
--   kit:toolButton(parent, id, label, makeSpec) -> ctl   Start / Stop of a viewport tool (Core/Build/Runtime)
--   kit:on(disconnect)                      register a cleanup
--   kit:destroy()

local Selection = game:GetService("Selection")

local ToolKit = {}
ToolKit.__index = ToolKit

function ToolKit.new(container: GuiObject, ctx: any, info: { [string]: any })
	local self = setmetatable({}, ToolKit)
	self.ctx = ctx
	self.Ui = ctx.Ui
	self.Theme = ctx.Theme
	self.Build = ctx.Build
	self.order = 0
	self.cleanup = {} :: { () -> () }
	local Ui, C, T = ctx.Ui, ctx.Theme.color, ctx.Theme.textSize
	self.scroll = Ui.Scroll(container, { gap = 10 })
	Ui.Header(self.scroll, { title = info.title, subtitle = info.subtitle, layoutOrder = self:next() })
	if info.help then
		local holder = Ui.new("Frame", {
			Name = "Help",
			BackgroundColor3 = C.accentSoft,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = self:next(),
			Parent = self.scroll,
		})
		Ui.corner(holder, ctx.Theme.radius.md)
		Ui.padding(holder, 7, 10, 7, 32)
		local badge = Ui.new("TextLabel", {
			Name = "Badge",
			BackgroundColor3 = C.accent,
			Text = "?",
			TextColor3 = C.onAccent,
			FontFace = ctx.Theme.font.bold,
			TextSize = T.small,
			Position = UDim2.new(0, -24, 0, 0),
			Size = UDim2.fromOffset(16, 16),
			Parent = holder,
		})
		Ui.corner(badge, ctx.Theme.radius.pill)
		local lines = info.help
		if info.keys then
			lines ..= "\nKeys: " .. info.keys
		end
		Ui.Label(holder, { text = lines, wrap = true, size = T.small, color = C.accentText, font = ctx.Theme.font.regular })
	end
	return self
end

function ToolKit:next(): number
	self.order += 1
	return self.order
end

function ToolKit:on(fn: () -> ())
	table.insert(self.cleanup, fn)
end

function ToolKit:section(title: string, collapsed: boolean?): Frame
	local _, body = self.Ui.Section(self.scroll, { title = title, collapsed = collapsed == true, layoutOrder = self:next() })
	body:SetAttribute("order", 0)
	return body
end

local function nextIn(parent: Instance): number
	local n = (parent:GetAttribute("order") or 0) + 1
	parent:SetAttribute("order", n)
	return n
end
ToolKit.nextIn = nextIn

function ToolKit:text(parent: Instance, text: string, color: Color3?): TextLabel
	local C = self.Theme.color
	return self.Ui.Label(parent, {
		text = text,
		wrap = true,
		size = self.Theme.textSize.small,
		color = color or C.textDim,
		font = self.Theme.font.regular,
		layoutOrder = nextIn(parent),
	})
end

function ToolKit:buttons(parent: Instance, specs: { { [string]: any } }, columns: number?): { any }
	local Ui = self.Ui
	local cols = columns or #specs
	local rows = math.ceil(#specs / cols)
	local h = self.Theme.size.button
	local frame = Ui.new("Frame", {
		Name = "Buttons",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, rows * h + (rows - 1) * 6),
		LayoutOrder = nextIn(parent),
		Parent = parent,
	})
	Ui.new("UIGridLayout", {
		CellSize = UDim2.new(1 / cols, -6 + 6 / cols, 0, h),
		CellPadding = UDim2.fromOffset(6, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = frame,
	})
	local ctls = {}
	for i, spec in specs do
		local _, ctl = Ui.Button(frame, {
			text = spec.text,
			style = spec.style or "secondary",
			tooltip = spec.tooltip,
			width = "fill",
			layoutOrder = i,
			onClick = spec.onClick,
		})
		ctls[i] = ctl
	end
	return ctls
end

function ToolKit:number(parent: Instance, label: string, value: number, onChange: (number) -> (), opts: { [string]: any }?): any
	local o = opts or {}
	local _, ctl = self.Ui.NumberField(parent, {
		label = label,
		value = value,
		min = o.min,
		max = o.max,
		step = o.step or 0.001,
		decimals = o.decimals,
		tooltip = o.tooltip,
		layoutOrder = nextIn(parent),
		onChange = function(v)
			onChange(v)
		end,
	})
	return ctl
end

function ToolKit:slider(parent: Instance, label: string, value: number, min: number, max: number, step: number, onChange: (number, boolean) -> ()): any
	local _, ctl = self.Ui.SliderRow(parent, {
		label = label,
		min = min,
		max = max,
		step = step,
		value = value,
		layoutOrder = nextIn(parent),
		onChange = onChange,
	})
	return ctl
end

function ToolKit:toggle(parent: Instance, label: string, value: boolean, onChange: (boolean) -> (), tooltip: string?): any
	local _, ctl = self.Ui.Toggle(parent, { label = label, value = value, tooltip = tooltip, layoutOrder = nextIn(parent), onChange = onChange })
	return ctl
end

function ToolKit:dropdown(parent: Instance, label: string?, items: { any }, value: any, onChange: (any) -> ()): any
	local _, ctl = self.Ui.Dropdown(parent, { label = label, items = items, value = value, layoutOrder = nextIn(parent), onChange = onChange })
	return ctl
end

function ToolKit:chips(parent: Instance, items: { any }, selected: any, onSelect: (any) -> ()): any
	local _, ctl = self.Ui.Chips(parent, { items = items, selected = selected, layoutOrder = nextIn(parent), onSelect = onSelect })
	return ctl
end

function ToolKit:selection(parent: Instance): TextLabel
	local label = self:text(parent, "")
	local host = self.ctx.host
	local function update()
		local sel = host.selection.get()
		local parts = 0
		for _, inst in sel do
			if inst:IsA("BasePart") then
				parts += 1
			else
				for _, d in inst:GetDescendants() do
					if d:IsA("BasePart") then
						parts += 1
					end
				end
			end
		end
		label.Text = if #sel == 0 then "Nothing selected" else string.format("%d selected  (%d part%s)", #sel, parts, if parts == 1 then "" else "s")
	end
	update()
	self:on(host.selection.changed(update))
	return label
end

function ToolKit:run(name: string, fn: () -> any): (boolean, any)
	local ok, result = pcall(fn)
	if not ok then
		local message = tostring(result):gsub("^.-:%d+: ", "")
		self.ctx.toast(name .. ": " .. message, "error", 4)
	elseif type(result) == "string" then
		self.ctx.toast(result, "success")
	end
	return ok, result
end

function ToolKit:toolButton(parent: Instance, id: string, label: string, makeSpec: () -> { [string]: any }): any
	local Runtime = self.Build.Runtime
	local ctls = self:buttons(parent, {
		{
			text = "Start " .. label,
			style = "primary",
			tooltip = "Use the tool in the viewport (Esc stops)",
			onClick = function()
				if Runtime.current() == id then
					Runtime.deactivate()
					return
				end
				self:run(label, function()
					local spec = makeSpec()
					spec.id = id
					Runtime.activate(spec)
				end)
			end,
		},
	})
	local ctl = ctls[1]
	local function sync(current: string?)
		local on = current == id
		ctl.setText(if on then "Stop " .. label .. "  (Esc)" else "Start " .. label)
		ctl.setStyle(if on then "danger" else "primary")
	end
	sync(Runtime.current())
	self:on(Runtime.changed(sync))
	if not Runtime.available() then
		ctl.setEnabled(false)
	end
	return ctl
end

-- Multi-line text box (paste / copy JSON): returns the TextBox. Select all + Ctrl+C copies its text.
function ToolKit:textArea(parent: Instance, height: number, placeholder: string?): TextBox
	local Ui, C, T = self.Ui, self.Theme.color, self.Theme.textSize
	local holder = Ui.new("Frame", {
		Name = "TextArea",
		BackgroundColor3 = C.surface2,
		Size = UDim2.new(1, 0, 0, height),
		LayoutOrder = nextIn(parent),
		Parent = parent,
	})
	Ui.corner(holder, self.Theme.radius.md)
	Ui.stroke(holder, C.border)
	local scroller = Ui.new("ScrollingFrame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = C.borderStrong,
		Parent = holder,
	})
	Ui.padding(scroller, 4, 8, 4, 6)
	local box = Ui.new("TextBox", {
		Name = "Box",
		BackgroundTransparency = 1,
		ClearTextOnFocus = false,
		MultiLine = true,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		FontFace = self.Theme.font.mono,
		TextSize = T.tiny,
		TextColor3 = C.text,
		PlaceholderText = placeholder or "",
		PlaceholderColor3 = C.textMuted,
		Text = "",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = scroller,
	})
	return box
end

-- A plain vertical list frame for result rows (cleared with :ClearAllChildren() + a new UIListLayout via :clearList).
function ToolKit:list(parent: Instance): Frame
	local frame = self.Ui.new("Frame", {
		Name = "Results",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = nextIn(parent),
		Parent = parent,
	})
	self:clearList(frame)
	return frame
end

function ToolKit:clearList(frame: Frame)
	frame:ClearAllChildren()
	self.Ui.new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = frame })
end

-- One clickable result row: click selects `targets` in Studio (and shows the first in the Explorer).
function ToolKit:resultRow(frame: Frame, order: number, title: string, subtitle: string?, right: string?, targets: { Instance }?)
	self.Ui.ListRow(frame, {
		title = title,
		subtitle = subtitle,
		right = right,
		layoutOrder = order,
		onClick = function()
			if targets and #targets > 0 then
				local alive = {}
				for _, t in targets do
					if t.Parent then
						table.insert(alive, t)
					end
				end
				Selection:Set(alive)
			end
		end,
	})
end

-- Stops this page's viewport tool (call from hide / destroy).
function ToolKit:stopTool(id: string)
	local Runtime = self.Build.Runtime
	if Runtime.current() == id then
		Runtime.deactivate()
	end
end

function ToolKit:destroy()
	for _, fn in self.cleanup do
		pcall(fn)
	end
	table.clear(self.cleanup)
end

-- First selected BasePart (or nil).
function ToolKit.firstPart(): BasePart?
	for _, inst in Selection:Get() do
		if inst:IsA("BasePart") then
			return inst
		end
		local p = inst:FindFirstChildWhichIsA("BasePart", true)
		if p then
			return p
		end
	end
	return nil
end

return ToolKit
