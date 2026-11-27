-- Scripted By 13xBlister Discord Acc:Berqt1
-- Detail Placer: click to place small detail models (from a library folder, ServerStorage.YunoDetails by
-- default, or any folder you pick) on surfaces. A see-through preview follows the mouse, standing on the
-- surface; R / T / [ ] / 1-9 change rotation, item and scale while placing.

local ServerStorage = game:GetService("ServerStorage")

local Details = {
	id = "details",
	title = "Details",
	icon = "details",
	order = 10,
	tip = "Click to place small detail models on surfaces",
}

function Details.mount(container: Frame, ctx: any)
	local B = ctx.Build
	local Api, Util, Scatter, Runtime = B.Api, B.Util, B.Scatter, B.Runtime
	local host = ctx.host
	local Ui = ctx.Ui
	local kit = B.ToolKit.new(container, ctx, {
		title = "Detail Placer",
		subtitle = "Click to place details",
		help = "Put your detail models (rocks, cracks, bolts, plants ...) in ServerStorage.YunoDetails: select them and press "
			.. "Add selection to library. Pick one below, press Start Placing and click on surfaces. Placed copies go to Workspace.YunoDetails.",
		keys = "R rotate 45° (Shift = back) · T random item · 1-9 pick item · [ / ] scale · Q align to surface · Esc stop",
	})

	local o = { randomRotation = true, rotation = { 0, 360 }, scale = { 1, 1 }, align = true }
	local library: Instance? = ServerStorage:FindFirstChild(Scatter.LIBRARY_NAME)
	local items: { Instance } = {}
	local current = 1
	local userScale = 1
	local userAngle = 0

	-- Library -------------------------------------------------------------------------------------

	local libBody = kit:section("Library")
	local libLabel = kit:text(libBody, "")
	local listFrame = Ui.Stack(libBody, { gap = 4, layoutOrder = B.ToolKit.nextIn(libBody) })
	local rows: { any } = {}

	local function renderList()
		items = Scatter.library(library)
		listFrame:ClearAllChildren()
		table.clear(rows)
		Ui.new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = listFrame })
		libLabel.Text = if library then "Library: " .. library:GetFullName() .. "  (" .. #items .. " items)" else "No library yet: press Create library or Use selected folder."
		current = math.clamp(current, 1, math.max(#items, 1))
		for i, item in items do
			local _, row = Ui.ListRow(listFrame, {
				title = (if i <= 9 then tostring(i) .. ".  " else "") .. item.Name,
				subtitle = item.ClassName,
				selected = i == current,
				layoutOrder = i,
				onClick = function()
					if rows[current] then
						rows[current].setSelected(false)
					end
					current = i
					row.setSelected(true)
				end,
			})
			rows[i] = row
		end
	end

	kit:buttons(libBody, {
		{
			text = "Create library",
			tooltip = "Make ServerStorage.YunoDetails",
			onClick = function()
				kit:run("Library", function()
					library = Util.record("Create detail library", function()
						return Util.folder(Scatter.LIBRARY_NAME, ServerStorage)
					end)
					renderList()
				end)
			end,
		},
		{
			text = "Use selected folder",
			tooltip = "Use the selected Folder / Model as the library",
			onClick = function()
				local sel = host.selection.get()[1]
				if sel and (sel:IsA("Folder") or sel:IsA("Model")) then
					library = sel
					renderList()
				else
					ctx.toast("Select a Folder (or Model) that holds your details", "warning")
				end
			end,
		},
		{
			text = "Add selection to library",
			tooltip = "Copies the selected models / parts into the library",
			onClick = function()
				kit:run("Library", function()
					Util.record("Add details", function()
						if not library then
							library = Util.folder(Scatter.LIBRARY_NAME, ServerStorage)
						end
						for _, inst in Util.roots(host.selection.get()) do
							Util.clone(inst).Parent = library
						end
					end)
					renderList()
				end)
			end,
		},
		{ text = "Refresh", onClick = renderList },
	}, 2)

	-- Options -------------------------------------------------------------------------------------

	local oBody = kit:section("Options")
	kit:toggle(oBody, "Random rotation", o.randomRotation, function(v)
		o.randomRotation = v
	end)
	Ui.RangeRow(oBody, {
		label = "Scale",
		min = 0.1,
		max = 5,
		step = 0.05,
		value = NumberRange.new(1, 1),
		layoutOrder = B.ToolKit.nextIn(oBody),
		onChange = function(r: NumberRange)
			o.scale = { r.Min, r.Max }
		end,
	})
	local alignCtl = kit:toggle(oBody, "Align to surface (Q)", o.align, function(v)
		o.align = v
	end)

	-- Tool ----------------------------------------------------------------------------------------

	local tBody = kit:section("Place")
	kit:toolButton(tBody, "details", "Placing", function()
		renderList()
		assert(#items > 0, "the library is empty: add some detail models first")
		local ghost: PVInstance? = nil
		local ghostOf: Instance? = nil
		local nextAngle = if o.randomRotation then Scatter.pick(o.rotation, 0) else 0
		local nextScale = Scatter.pick(o.scale, 1)

		local function makeGhost()
			local template = items[current]
			if ghost and ghostOf == template then
				return
			end
			if ghost then
				ghost:Destroy()
			end
			local g = Util.clone(template) :: PVInstance
			for _, d in { g, table.unpack(g:GetDescendants()) } do
				if d:IsA("BasePart") then
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
					d.Anchored = true
					d.Transparency = 0.5 + d.Transparency * 0.5
				elseif d:IsA("Script") or d:IsA("LocalScript") then
					d:Destroy()
				end
			end
			g.Archivable = false
			g.Parent = Runtime.ghosts()
			ghost = g
			ghostOf = template
		end

		local function where(hit: any): (Vector3, Vector3)
			return hit.position, if o.align then hit.normal else Vector3.yAxis
		end

		local function showGhost(hit: any)
			if not hit then
				if ghost then
					ghost:PivotTo(CFrame.new(0, -1e5, 0))
				end
				return
			end
			makeGhost()
			local template = items[current] :: PVInstance
			local pos, up = where(hit)
			-- same placement maths as Scatter.place, applied to the preview (no extra clones)
			local scale = nextScale * userScale
			local frame = Scatter.upFrame(pos, up) * CFrame.Angles(0, math.rad(nextAngle + userAngle), 0)
			local lift = Scatter.bottomOffset(template) * scale
			local g = ghost :: PVInstance
			if g:IsA("Model") then
				g:ScaleTo((template :: any):GetScale() * scale)
			elseif g:IsA("BasePart") and template:IsA("BasePart") then
				g.Size = template.Size * scale
			end
			g:PivotTo(frame * CFrame.new(0, lift, 0) * template:GetPivot().Rotation)
		end

		local lastHit = nil
		local function refresh()
			if lastHit then
				showGhost(lastHit)
			end
		end

		return {
			exclude = function()
				local f = workspace:FindFirstChild("YunoDetails")
				return if f then { f } else {}
			end,
			onMove = function(hit)
				lastHit = hit
				showGhost(hit)
			end,
			onDown = function(hit)
				if not hit then
					return
				end
				local pos, up = where(hit)
				kit:run("Place Detail", function()
					Api.placeDetail(items[current], pos, {
						normal = up,
						align = true,
						angle = nextAngle + userAngle,
						scale = nextScale * userScale,
					})
				end)
				nextAngle = if o.randomRotation then Scatter.pick(o.rotation, 0) else 0
				nextScale = Scatter.pick(o.scale, 1)
				refresh()
			end,
			onKey = function(key: Enum.KeyCode)
				local n = key.Value - Enum.KeyCode.One.Value + 1
				if key == Enum.KeyCode.R then
					userAngle += if Runtime.shift() then -45 else 45
				elseif key == Enum.KeyCode.T then
					current = Util.rng:NextInteger(1, #items)
				elseif n >= 1 and n <= 9 and n <= #items then
					current = n
				elseif key == Enum.KeyCode.LeftBracket then
					userScale = math.max(0.1, userScale - 0.1)
				elseif key == Enum.KeyCode.RightBracket then
					userScale = math.min(10, userScale + 0.1)
				elseif key == Enum.KeyCode.Q then
					o.align = not o.align
					alignCtl.set(o.align)
				else
					return
				end
				for i, row in rows do
					row.setSelected(i == current)
				end
				refresh()
			end,
			onStop = function()
				if ghost then
					ghost:Destroy()
				end
			end,
		}
	end)

	renderList()

	return {
		show = renderList,
		hide = function()
			kit:stopTool("details")
		end,
		destroy = function()
			kit:stopTool("details")
			kit:destroy()
		end,
	}
end

return Details
