-- Scripted By 13xBlister Discord Acc:Berqt1
-- Brush: paints copies of chosen models / parts onto any surface under the mouse (radius, density,
-- spacing, random rotation / scale, surface alignment, wobble) and erases brushed items.
-- One drag = one undo step. Stamps are spatially throttled (a new stamp only after the mouse moved
-- far enough) and the spacing check uses a spatial hash, so long strokes stay cheap.

local Brush = {
	id = "brush",
	title = "Brush",
	icon = "brush",
	order = 2,
	tip = "Paint trees, rocks or any model onto surfaces",
}

function Brush.mount(container: Frame, ctx: any)
	local B = ctx.Build
	local Util, Scatter, Runtime = B.Util, B.Scatter, B.Runtime
	local host = ctx.host
	local Ui = ctx.Ui
	local kit = B.ToolKit.new(container, ctx, {
		title = "Brush",
		subtitle = "Scatter models on surfaces",
		help = "1. Select the models or parts to paint with and press Add selected.  2. Press Start Brush and "
			.. "click or drag on any surface.  Painted items go to Workspace.YunoBrush. Turn on Erase (or press E) to remove them.",
		keys = "[ / ] radius · E erase on/off · Esc stop",
	})

	local o = {
		radius = 8,
		density = 4,
		spacing = 4,
		rotation = { 0, 360 },
		scale = { 1, 1 },
		align = true,
		wobble = 0,
		erase = false,
	}
	local assets: { Instance } = {}

	-- Brushes -------------------------------------------------------------------------------------

	local aBody = kit:section("Brushes")
	local listFrame = Ui.Stack(aBody, { gap = 4, layoutOrder = B.ToolKit.nextIn(aBody) })
	local emptyLabel: TextLabel? = nil

	local function renderAssets()
		listFrame:ClearAllChildren()
		Ui.new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = listFrame })
		for i = #assets, 1, -1 do
			if not assets[i].Parent then
				table.remove(assets, i)
			end
		end
		if #assets == 0 then
			emptyLabel = kit:text(listFrame, "No brushes yet: select models or parts and press Add selected.")
			return
		end
		for i, asset in assets do
			Ui.ListRow(listFrame, {
				title = asset.Name,
				subtitle = asset.ClassName,
				layoutOrder = i,
				onClick = function()
					host.selection.set({ asset })
				end,
				onMenu = function(button)
					Ui.Menu(button, {
						{
							text = "Remove from brush",
							icon = "trash",
							danger = true,
							onClick = function()
								table.remove(assets, table.find(assets, asset) or 0)
								renderAssets()
							end,
						},
					})
				end,
			})
		end
	end
	kit:buttons(aBody, {
		{
			text = "Add selected",
			style = "primary",
			tooltip = "Use the selected models / parts as brushes",
			onClick = function()
				local added = 0
				for _, inst in host.selection.get() do
					if inst:IsA("PVInstance") and not table.find(assets, inst) then
						table.insert(assets, inst)
						added += 1
					end
				end
				renderAssets()
				ctx.toast(if added > 0 then "Added " .. added .. " brush" .. (if added == 1 then "" else "es") else "Select models or parts first", if added > 0 then "success" else "warning")
			end,
		},
		{
			text = "Clear",
			onClick = function()
				table.clear(assets)
				renderAssets()
			end,
		},
	})
	renderAssets()

	-- Settings ------------------------------------------------------------------------------------

	local sBody = kit:section("Settings")
	local radiusCtl = kit:slider(sBody, "Radius", o.radius, 1, 60, 0.5, function(v)
		o.radius = v
	end)
	kit:slider(sBody, "Density", o.density, 1, 30, 1, function(v)
		o.density = v
	end)
	kit:slider(sBody, "Spacing", o.spacing, 0.5, 30, 0.5, function(v)
		o.spacing = v
	end)
	Ui.RangeRow(sBody, {
		label = "Rotation",
		min = 0,
		max = 360,
		step = 1,
		value = NumberRange.new(0, 360),
		layoutOrder = B.ToolKit.nextIn(sBody),
		onChange = function(r: NumberRange)
			o.rotation = { r.Min, r.Max }
		end,
	})
	Ui.RangeRow(sBody, {
		label = "Scale",
		min = 0.1,
		max = 5,
		step = 0.05,
		value = NumberRange.new(1, 1),
		layoutOrder = B.ToolKit.nextIn(sBody),
		onChange = function(r: NumberRange)
			o.scale = { r.Min, r.Max }
		end,
	})
	kit:slider(sBody, "Wobble", o.wobble, 0, 45, 1, function(v)
		o.wobble = v
	end)
	kit:toggle(sBody, "Align to surface", o.align, function(v)
		o.align = v
	end, "Stand items on the surface normal (off = always upright)")
	local eraseCtl = kit:toggle(sBody, "Erase mode (E)", o.erase, function(v)
		o.erase = v
	end)

	-- Tool ----------------------------------------------------------------------------------------

	local tBody = kit:section("Paint")
	kit:toolButton(tBody, "brush", "Brush", function()
		renderAssets()
		local ring: Part? = nil
		local down = false
		local recording: string? = nil
		local stroke = nil
		local last: Vector3? = nil
		local folder: Folder? = nil

		local function updateRing(hit: any)
			if not hit then
				if ring then
					ring.Transparency = 1
				end
				return
			end
			if not ring or not ring.Parent then
				local r = Instance.new("Part")
				r.Name = "BrushRing"
				r.Shape = Enum.PartType.Cylinder
				r.Anchored = true
				r.CanCollide = false
				r.CanQuery = false
				r.CanTouch = false
				r.CastShadow = false
				r.Material = Enum.Material.Neon
				r.Archivable = false
				r.Parent = Runtime.ghosts()
				ring = r
			end
			local part = ring :: Part
			part.Transparency = 0.65
			part.Color = if o.erase then Color3.fromRGB(255, 80, 90) else Color3.fromRGB(70, 255, 110)
			part.Size = Vector3.new(0.12, o.radius * 2, o.radius * 2)
			part.CFrame = Scatter.upFrame(hit.position + hit.normal * 0.06, hit.normal) * CFrame.Angles(0, 0, math.rad(90))
		end

		local function stamp(hit: any)
			if o.erase then
				Scatter.erase({ position = hit.position, radius = o.radius, parent = folder })
			else
				local made = Scatter.brush({
					assets = assets,
					position = hit.position,
					normal = hit.normal,
					radius = o.radius,
					density = o.density,
					spacing = o.spacing,
					rotation = o.rotation,
					scale = o.scale,
					align = o.align,
					wobble = o.wobble,
					parent = folder,
					stroke = stroke,
				})
				if folder then
					for _, m in made do
						m.Parent = folder
					end
				end
			end
			last = hit.position
		end

		if not o.erase and #assets == 0 then
			error("add at least one brush first (select models or parts and press Add selected)", 0)
		end

		return {
			exclude = function()
				local list = {}
				local f = workspace:FindFirstChild("YunoBrush")
				if f then
					table.insert(list, f)
				end
				for _, a in assets do
					table.insert(list, a)
				end
				return list
			end,
			onMove = function(hit)
				updateRing(hit)
				if down and hit and last and (hit.position - last).Magnitude >= math.max(o.spacing, o.radius * 0.4) then
					local ok, err = pcall(stamp, hit)
					if not ok then
						ctx.toast("Brush: " .. tostring(err), "error")
						down = false
					end
				end
			end,
			onDown = function(hit)
				if not hit then
					return
				end
				if not o.erase and #assets == 0 then
					ctx.toast("Add a brush first", "warning")
					return
				end
				down = true
				recording = Util.begin(if o.erase then "Brush Erase" else "Brush")
				folder = if o.erase then workspace:FindFirstChild("YunoBrush") :: Folder? else Util.folder("YunoBrush")
				if folder then
					stroke = Scatter.stroke(folder, o.spacing)
				end
				local ok, err = pcall(stamp, hit)
				if not ok then
					ctx.toast("Brush: " .. tostring(err), "error")
				end
			end,
			onUp = function()
				down = false
				last = nil
				stroke = nil
				Util.finish(recording, true)
				recording = nil
			end,
			onKey = function(key: Enum.KeyCode)
				if key == Enum.KeyCode.LeftBracket then
					o.radius = math.max(1, o.radius - 1)
					radiusCtl.set(o.radius)
				elseif key == Enum.KeyCode.RightBracket then
					o.radius = math.min(60, o.radius + 1)
					radiusCtl.set(o.radius)
				elseif key == Enum.KeyCode.E then
					o.erase = not o.erase
					eraseCtl.set(o.erase)
				end
			end,
			onStop = function()
				down = false
				if recording then
					Util.finish(recording, true)
					recording = nil
				end
				if ring then
					ring:Destroy()
				end
			end,
		}
	end)
	kit:text(tBody, "Tip: the brush never paints on its own items or on the brush templates; invisible parts and water are skipped.")

	return {
		hide = function()
			kit:stopTool("brush")
		end,
		destroy = function()
			kit:stopTool("brush")
			kit:destroy()
		end,
	}
end

return Brush
