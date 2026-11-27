-- Scripted By 13xBlister Discord Acc:Berqt1
-- Emitters: every ParticleEmitter / Beam / Trail of the open effect and of the current Studio
-- selection (with descendants), with a texture thumbnail, name, class and an Enabled toggle.
-- Clicking a row makes it State.target and opens the Properties section.

local Properties = require(script.Parent.Properties)

local Emitters = {
	id = "emitters",
	title = "Emitters",
	icon = "emitters",
	order = 2,
}

local MAX_SCAN = 4000 -- descendants looked at per selected instance (selecting Workspace stays cheap)
local MAX_ROWS = 200

local function isEmitter(i: Instance): boolean
	return i:IsA("ParticleEmitter") or i:IsA("Beam") or i:IsA("Trail")
end

local function collect(root: Instance, out: { Instance }, seen: { [Instance]: boolean })
	if isEmitter(root) and not seen[root] then
		seen[root] = true
		table.insert(out, root)
	end
	local list = root:GetDescendants()
	for i = 1, math.min(#list, MAX_SCAN) do
		local d = list[i]
		if isEmitter(d) and not seen[d] then
			seen[d] = true
			table.insert(out, d)
		end
	end
end

function Emitters.mount(container: Frame, ctx: any)
	local K = Properties.kit(ctx)
	local State = ctx.State
	local Core = ctx.Core or {}
	local EffectModel = Core.EffectModel or require(script.Parent.Parent.Core.EffectModel)
	local Preview = Core.Preview
	local host = ctx.host or {}
	EffectModel.init(host)

	local page = K.scroll(container)
	local alive = true
	local visible = true
	local dirty = false
	local disconnects: { () -> () } = {}
	local effectConnections: { RBXScriptConnection } = {}
	local rowConnections: { RBXScriptConnection } = {}

	local function enabledOf(e: Instance): boolean
		if Preview and Preview.original then
			return Preview.original(e, "Enabled") == true
		end
		return (e :: any).Enabled == true
	end

	local function row(parent: Instance, e: Instance)
		local selected = State.get("target") == e
		local r = K.order(K.new("TextButton", {
			Text = "", AutoButtonColor = true, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 48),
			BackgroundColor3 = if selected then K.C.accent else K.C.surface, BackgroundTransparency = if selected then 0.3 else 0,
		}, parent))
		K.corner(r, 6)
		local thumb = K.new("ImageLabel", {
			BackgroundColor3 = K.C.input, BorderSizePixel = 0, Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(36, 36),
			Image = (e :: any).Texture or "", ScaleType = Enum.ScaleType.Fit,
		}, r)
		K.corner(thumb, 4)
		K.new("TextLabel", {
			BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = 14, TextColor3 = K.C.text,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = e.Name,
			Position = UDim2.fromOffset(50, 6), Size = UDim2.new(1, -120, 0, 18),
		}, r)
		local where = e.Parent and e.Parent.Parent and (e.Parent.Parent.Name .. " / " .. e.Parent.Name) or ""
		K.new("TextLabel", {
			BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = K.C.dim,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
			Text = e.ClassName .. "  ·  " .. where, Position = UDim2.fromOffset(50, 25), Size = UDim2.new(1, -120, 0, 16),
		}, r)
		-- Enabled toggle
		local holder = K.new("Frame", {
			BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(60, 28),
		}, r)
		local function setEnabled(on: boolean)
			EffectModel.record((if on then "Enable " else "Disable ") .. e.Name, function()
				(e :: any).Enabled = on
			end)
		end
		local _, set = K.ui("Toggle", holder, { label = "", value = enabledOf(e), onChange = function(on)
			setEnabled(on == true)
		end })
		if not set then
			local cur = enabledOf(e)
			local b = K.new("TextButton", {
				Text = if cur then "On" else "Off", Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = K.C.text,
				BackgroundColor3 = if cur then K.C.accent else K.C.input, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
			}, holder)
			K.corner(b, 14)
			b.Activated:Connect(function()
				cur = not cur
				b.Text = if cur then "On" else "Off"
				b.BackgroundColor3 = if cur then K.C.accent else K.C.input
				setEnabled(cur)
			end)
		end
		r.Activated:Connect(function()
			State.set("target", e)
			if ctx.open then
				ctx.open("properties")
			end
		end)
		if set then
			table.insert(rowConnections, e:GetPropertyChangedSignal("Enabled"):Connect(function()
				pcall(set, enabledOf(e))
			end))
		end
	end

	local function render()
		if not alive then
			return
		end
		if not visible then
			dirty = true
			return
		end
		dirty = false
		for _, c in rowConnections do
			c:Disconnect()
		end
		table.clear(rowConnections)
		K.clear(page)

		local seen: { [Instance]: boolean } = {}
		local fromEffect: { Instance } = {}
		local effect = State.get("effect")
		if effect and effect.Parent then
			collect(effect, fromEffect, seen)
		end
		local fromSelection: { Instance } = {}
		local sel = if host.selection and host.selection.get then host.selection.get() else {}
		for _, s in sel or {} do
			collect(s, fromSelection, seen)
		end

		K.header(page, "Emitters", (#fromEffect + #fromSelection) .. " found", nil)
		local shown = 0
		local function group(title: string, list: { Instance }, emptyText: string)
			local _, content = K.section(page, title, true)
			if #list == 0 then
				K.empty(content, emptyText)
				return
			end
			for _, e in list do
				if shown >= MAX_ROWS then
					K.label(content, "… more not shown", 12, true)
					return
				end
				shown += 1
				row(content, e)
			end
		end
		group("Open effect" .. (if effect and effect.Parent then ": " .. effect.Name else ""), fromEffect,
			"No effect open. Open one in the Particle Editor.")
		group("Studio selection", fromSelection, "Select parts or models in the Explorer to list their emitters.")
	end

	local pending = false
	local function soon()
		if pending then
			return
		end
		pending = true
		task.delay(0.15, function()
			pending = false
			render()
		end)
	end

	local function watchEffect()
		for _, c in effectConnections do
			c:Disconnect()
		end
		table.clear(effectConnections)
		local effect = State.get("effect")
		if effect then
			local function changed(d: Instance)
				if isEmitter(d) then
					soon()
				end
			end
			table.insert(effectConnections, effect.DescendantAdded:Connect(changed))
			table.insert(effectConnections, effect.DescendantRemoving:Connect(changed))
		end
	end

	table.insert(disconnects, State.changed("effect", function()
		watchEffect()
		soon()
	end))
	table.insert(disconnects, State.changed("target", soon))
	if host.selection and host.selection.changed then
		table.insert(disconnects, host.selection.changed(soon))
	end

	watchEffect()
	render()

	return {
		show = function()
			visible = true
			if dirty then
				render()
			end
		end,
		hide = function()
			visible = false
		end,
		destroy = function()
			alive = false
			for _, d in disconnects do
				d()
			end
			for _, c in effectConnections do
				c:Disconnect()
			end
			for _, c in rowConnections do
				c:Disconnect()
			end
			page:Destroy()
		end,
	}
end

return Emitters
