-- Scripted By 13xBlister Discord Acc:Berqt1
-- Settings section: bridge (port, status, test, live sync) and editor preferences
-- (reduce motion, card size, preview spot). Values are stored with host.setSetting and mirrored
-- into State under the same key (ctx.settings.set), so every section can read / follow them.

local Settings = {
	id = "settings",
	title = "Settings",
	icon = "settings",
	order = 100,
}

local STATUS_TEXT = {
	online = "Connected",
	offline = "Offline - start  python tools/vfx_bridge.py",
	unknown = "Not checked yet",
}

function Settings.mount(container: Frame, ctx: any)
	local Ui, Theme, State = ctx.Ui, ctx.Theme, ctx.State
	local C, T = Theme.color, Theme.textSize
	local Bridge = ctx.Core and ctx.Core.Bridge
	local settings = ctx.settings
	local unsubscribe: { () -> () } = {}

	local scroll = Ui.Scroll(container, { gap = 12 })
	Ui.Header(scroll, {
		title = "Settings",
		subtitle = "Yuno Editor" .. (if Bridge then " " .. Bridge.VERSION else ""),
		layoutOrder = 1,
	})

	-- Bridge ------------------------------------------------------------------------------------

	local _, bridgeBody = Ui.Section(scroll, { title = "Bridge", layoutOrder = 2 })
	Ui.Label(bridgeBody, {
		text = "The bridge links Studio with the project folder: Save writes src/shared/VFX/<Name>.json and "
			.. "\"python tools/vfx_bridge.py preview <Name>\" opens an effect here.",
		wrap = true,
		size = T.small,
		color = C.textDim,
		font = Theme.font.regular,
		layoutOrder = 1,
	})

	local statusRow = Ui.new("Frame", {
		Name = "Status",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, Theme.size.row),
		LayoutOrder = 2,
		Parent = bridgeBody,
	})
	Ui.Label(statusRow, { text = "Status", color = C.textDim, font = Theme.font.regular }).Size =
		UDim2.new(0, Theme.size.labelWidth, 1, 0)
	local dot = Ui.new("Frame", {
		BackgroundColor3 = C.textMuted,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, Theme.size.labelWidth, 0.5, 0),
		Size = UDim2.fromOffset(8, 8),
		Parent = statusRow,
	})
	Ui.corner(dot, Theme.radius.pill)
	local statusLabel = Ui.Label(statusRow, { text = "", font = Theme.font.medium })
	statusLabel.Position = UDim2.fromOffset(Theme.size.labelWidth + 16, 0)
	statusLabel.Size = UDim2.new(1, -(Theme.size.labelWidth + 16), 1, 0)

	local function showStatus(status: string?)
		local key = status or "unknown"
		statusLabel.Text = STATUS_TEXT[key] or key
		local color = if key == "online" then C.success elseif key == "offline" then C.danger else C.textMuted
		ctx.Anim.tween(dot, { BackgroundColor3 = color }, Theme.motion.normal)
	end
	showStatus(State.get("bridgeStatus"))
	table.insert(unsubscribe, State.changed("bridgeStatus", showStatus))

	Ui.NumberField(bridgeBody, {
		label = "Port",
		value = settings.get("bridgePort"),
		min = 1,
		max = 65535,
		step = 1,
		width = 90,
		layoutOrder = 3,
		onChange = function(value)
			settings.set("bridgePort", value)
			if Bridge then
				Bridge.setPort(value)
			end
		end,
	})

	Ui.Toggle(bridgeBody, {
		label = "Live sync (follow bridge commands)",
		value = settings.get("liveSync") ~= false,
		layoutOrder = 4,
		onChange = function(value)
			settings.set("liveSync", value)
		end,
	})

	local buttons = Ui.Stack(bridgeBody, { horizontal = true, layoutOrder = 5, height = Theme.size.button })
	local testing = false
	local testCtl
	testCtl = select(2, Ui.Button(buttons, {
		text = "Test connection",
		icon = "link",
		style = "primary",
		layoutOrder = 1,
		enabled = Bridge ~= nil,
		onClick = function()
			if testing or not Bridge then
				return
			end
			testing = true
			testCtl.setText("Testing...")
			local ok, data = Bridge.ping()
			testCtl.setText("Test connection")
			testing = false
			if ok then
				local count = if type(data) == "table" and type(data.effects) == "table" then #data.effects else 0
				Ui.Toast(string.format("Bridge online at %s (%d effect files)", Bridge.url(), count), "success")
			else
				Ui.Toast("No bridge at " .. Bridge.url() .. ". Run  python tools/vfx_bridge.py", "error", 4)
			end
		end,
	}))
	if not Bridge then
		Ui.Label(bridgeBody, { text = "Bridge module is not available in this build.", color = C.warning, size = T.small, layoutOrder = 6 })
	end

	-- Editor ------------------------------------------------------------------------------------

	local _, editorBody = Ui.Section(scroll, { title = "Editor", layoutOrder = 3 })
	Ui.Toggle(editorBody, {
		label = "Reduce motion",
		value = settings.get("reduceMotion") == true,
		layoutOrder = 1,
		onChange = function(value)
			settings.set("reduceMotion", value)
		end,
	})
	Ui.Dropdown(editorBody, {
		label = "Card size",
		items = {
			{ id = "small", label = "Small" },
			{ id = "medium", label = "Medium" },
			{ id = "large", label = "Large" },
		},
		value = settings.get("cardSize"),
		layoutOrder = 2,
		onChange = function(value)
			settings.set("cardSize", value)
		end,
	})
	Ui.Dropdown(editorBody, {
		label = "Preview spot",
		items = {
			{ id = "camera", label = "In front of the camera" },
			{ id = "selection", label = "At the selection" },
		},
		value = settings.get("previewSpot"),
		layoutOrder = 3,
		onChange = function(value)
			settings.set("previewSpot", value)
		end,
	})
	Ui.Label(editorBody, {
		text = "Reduce motion turns off every animation of the editor. Card size changes the texture, preset and effect grids.",
		wrap = true,
		size = T.small,
		color = C.textMuted,
		font = Theme.font.regular,
		layoutOrder = 4,
	})

	local footer = Ui.Label(scroll, {
		text = "by 13xBlister (Discord: Berqt1)",
		size = T.small,
		color = C.textMuted,
		font = Theme.font.regular,
		layoutOrder = 99,
	})
	footer.TextXAlignment = Enum.TextXAlignment.Center

	return {
		destroy = function()
			for _, fn in unsubscribe do
				fn()
			end
		end,
	}
end

return Settings
