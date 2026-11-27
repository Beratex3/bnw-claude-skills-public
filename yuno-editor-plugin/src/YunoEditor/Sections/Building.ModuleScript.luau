-- Scripted By 13xBlister Discord Acc:Berqt1
-- Building Tools (F3X-style): Move / Resize / Rotate handles with snap increments, nudge buttons, paint,
-- material, surfaces, anchor / collision, transparency, weld, group, duplicate, delete and inserts.
-- Works on the Studio selection; every change is one undo step. Handles exist only while this page is
-- open, a mode is on and something is selected (no per-frame work otherwise).

local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")

local Building = {
	id = "building",
	title = "Building",
	icon = "building",
	order = 1,
	tip = "Move, resize, rotate, paint and edit the selection (F3X-style)",
}

local MATERIALS = {}
for _, m in Enum.Material:GetEnumItems() do
	if m ~= Enum.Material.Air and m ~= Enum.Material.Water then
		table.insert(MATERIALS, m.Name)
	end
end
table.sort(MATERIALS)

local SURFACES = {}
for _, s in Enum.SurfaceType:GetEnumItems() do
	table.insert(SURFACES, s.Name)
end

function Building.mount(container: Frame, ctx: any)
	local B = ctx.Build
	local Api, Util = B.Api, B.Util
	local host = ctx.host
	local kit = B.ToolKit.new(container, ctx, {
		title = "Building Tools",
		subtitle = "Edit the selected parts and models",
		help = "Select something in the viewport, choose Move, Resize or Rotate and drag the coloured handles. "
			.. "Steps snap to the increments below. Every change can be undone with Ctrl+Z.",
		keys = "Z Move · X Resize · C Rotate · V hide handles (while this page is open)",
	})

	local state = { mode = "move", space = "world", moveStep = 1, sizeStep = 1, rotStep = 15 }
	local visible = true
	local proxy: Part? = nil
	local handle: Instance? = nil
	local handleMode: string? = nil
	local handleConns: { RBXScriptConnection } = {}
	local partConns: { RBXScriptConnection } = {}
	local dragging: { [string]: any }? = nil
	local refreshQueued = false

	local function selected(): { Instance }
		return host.selection.get()
	end

	local function clearHandle()
		for _, c in handleConns do
			c:Disconnect()
		end
		table.clear(handleConns)
		if handle then
			handle:Destroy()
			handle = nil
		end
		handleMode = nil
	end

	local function destroyHandles()
		clearHandle()
		if proxy then
			proxy:Destroy()
			proxy = nil
		end
	end

	local function frameOf(parts: { BasePart }): (CFrame, Vector3)
		local orient = if state.space == "local" and parts[1] then parts[1].CFrame else nil
		return Util.bounds(parts, orient)
	end

	local updateProxy: () -> ()

	local function beginDrag(kind: string)
		local roots = Util.roots(selected())
		local parts = Util.parts(roots)
		local pivots, cframes, sizes = {}, {}, {}
		for i, r in roots do
			pivots[i] = r:GetPivot()
		end
		for i, p in parts do
			cframes[i], sizes[i] = p.CFrame, p.Size
		end
		dragging = {
			id = Util.begin(kind),
			roots = roots,
			parts = parts,
			pivots = pivots,
			cframes = cframes,
			sizes = sizes,
			frame = proxy and proxy.CFrame or CFrame.identity,
			size = proxy and proxy.Size or Vector3.one,
		}
	end

	local function endDrag()
		local d = dragging
		dragging = nil
		if d then
			Util.finish(d.id, true)
		end
		updateProxy()
	end

	local function makeHandle(mode: string)
		clearHandle()
		local h: Instance
		if mode == "rotate" then
			local arcs = Instance.new("ArcHandles")
			arcs.Color3 = Color3.fromRGB(255, 196, 64)
			table.insert(handleConns, arcs.MouseButton1Down:Connect(function()
				beginDrag("Rotate")
			end))
			table.insert(handleConns, arcs.MouseDrag:Connect(function(axis: Enum.Axis, angle: number)
				local d = dragging
				if not d then
					return
				end
				local deg = Util.snap(math.deg(angle), state.rotStep)
				local center = d.frame.Position
				local axisW = d.frame:VectorToWorldSpace(Vector3.FromAxis(axis))
				local around = CFrame.new(center) * CFrame.fromAxisAngle(axisW, math.rad(deg)) * CFrame.new(-center)
				for i, r in d.roots do
					r:PivotTo(around * d.pivots[i])
				end
				if proxy then
					proxy.CFrame = around * d.frame
				end
			end))
			table.insert(handleConns, arcs.MouseButton1Up:Connect(endDrag))
			h = arcs
		else
			local handles = Instance.new("Handles")
			handles.Style = if mode == "resize" then Enum.HandlesStyle.Resize else Enum.HandlesStyle.Movement
			handles.Color3 = if mode == "resize" then Color3.fromRGB(80, 170, 255) else Color3.fromRGB(255, 120, 90)
			table.insert(handleConns, handles.MouseButton1Down:Connect(function()
				beginDrag(if mode == "resize" then "Resize" else "Move")
			end))
			table.insert(handleConns, handles.MouseDrag:Connect(function(face: Enum.NormalId, distance: number)
				local d = dragging
				if not d then
					return
				end
				local n = Vector3.FromNormalId(face)
				local dir = d.frame:VectorToWorldSpace(n)
				if mode == "move" then
					local step = Util.snap(distance, state.moveStep)
					for i, r in d.roots do
						r:PivotTo(d.pivots[i] + dir * step)
					end
					if proxy then
						proxy.CFrame = d.frame + dir * step
					end
				else
					local step = Util.snap(distance, state.sizeStep)
					for i, p in d.parts do
						local cf, size = d.cframes[i], d.sizes[i]
						local id = Util.closestFace(cf, dir)
						local ln = Vector3.FromNormalId(id)
						local mask = Vector3.new(math.abs(ln.X), math.abs(ln.Y), math.abs(ln.Z))
						local newSize = (size + mask * step):Max(Vector3.one * 0.05)
						local actual = (newSize - size):Dot(mask)
						p.Size = newSize
						p.CFrame = cf * CFrame.new(ln * actual / 2)
					end
					if proxy then
						local mask = Vector3.new(math.abs(n.X), math.abs(n.Y), math.abs(n.Z))
						local newSize = (d.size + mask * step):Max(Vector3.one * 0.05)
						local actual = (newSize - d.size):Dot(mask)
						proxy.Size = newSize
						proxy.CFrame = d.frame * CFrame.new(n * actual / 2)
					end
				end
			end))
			table.insert(handleConns, handles.MouseButton1Up:Connect(endDrag))
			h = handles
		end
		h.Name = "YunoHandles"
		h.Archivable = false
		;(h :: any).Adornee = proxy
		h.Parent = CoreGui
		handle = h
		handleMode = mode
	end

	function updateProxy()
		if dragging then
			return
		end
		local parts = Util.parts(selected())
		if not visible or state.mode == "off" or #parts == 0 or host.plugin == nil then
			destroyHandles()
			return
		end
		if not proxy or proxy.Parent ~= workspace.CurrentCamera then
			local p = Instance.new("Part")
			p.Name = "YunoHandleProxy"
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Transparency = 1
			p.Locked = true
			p.Archivable = false
			p.Parent = workspace.CurrentCamera
			proxy = p
			clearHandle()
		end
		local cf, size = frameOf(parts)
		;(proxy :: Part).Size = size:Max(Vector3.one * 0.05)
		;(proxy :: Part).CFrame = cf
		if handleMode ~= state.mode then
			makeHandle(state.mode)
		end
	end

	local function queueRefresh()
		if refreshQueued or dragging then
			return
		end
		refreshQueued = true
		task.defer(function()
			refreshQueued = false
			updateProxy()
		end)
	end

	local function watchParts()
		for _, c in partConns do
			c:Disconnect()
		end
		table.clear(partConns)
		if not visible then
			return
		end
		local parts = Util.parts(selected())
		if #parts <= 150 then
			for _, p in parts do
				table.insert(partConns, p:GetPropertyChangedSignal("CFrame"):Connect(queueRefresh))
				table.insert(partConns, p:GetPropertyChangedSignal("Size"):Connect(queueRefresh))
			end
		end
	end

	kit:on(host.selection.changed(function()
		watchParts()
		queueRefresh()
	end))

	-- Handles -------------------------------------------------------------------------------------

	local hBody = kit:section("Handles")
	kit:selection(hBody)
	local modeChips = kit:chips(hBody, {
		{ id = "move", label = "Move (Z)" },
		{ id = "resize", label = "Resize (X)" },
		{ id = "rotate", label = "Rotate (C)" },
		{ id = "off", label = "Off (V)" },
	}, state.mode, function(id)
		state.mode = id
		updateProxy()
	end)
	kit:chips(hBody, { { id = "world", label = "World axes" }, { id = "local", label = "Local axes" } }, state.space, function(id)
		state.space = id
		clearHandle()
		updateProxy()
	end)
	kit:number(hBody, "Move step", state.moveStep, function(v)
		state.moveStep = v
	end, { min = 0, tooltip = "Studs per move step (0 = free)" })
	kit:number(hBody, "Resize step", state.sizeStep, function(v)
		state.sizeStep = v
	end, { min = 0, tooltip = "Studs per resize step (0 = free)" })
	kit:number(hBody, "Rotate step", state.rotStep, function(v)
		state.rotStep = v
	end, { min = 0, max = 180, tooltip = "Degrees per rotate step (0 = free)" })

	-- Nudge ---------------------------------------------------------------------------------------

	local nBody = kit:section("Nudge")
	local function nudge(axis: Vector3)
		kit:run("Move", function()
			Api.move(nil, axis * state.moveStep, state.space)
		end)
	end
	local function turn(axis: string, sign: number)
		kit:run("Rotate", function()
			Api.rotate(nil, axis, sign * (if state.rotStep > 0 then state.rotStep else 15), nil, state.space)
		end)
	end
	kit:text(nBody, "Move by one step")
	kit:buttons(nBody, {
		{ text = "-X", onClick = function() nudge(-Vector3.xAxis) end },
		{ text = "+X", onClick = function() nudge(Vector3.xAxis) end },
		{ text = "-Y", onClick = function() nudge(-Vector3.yAxis) end },
		{ text = "+Y", onClick = function() nudge(Vector3.yAxis) end },
		{ text = "-Z", onClick = function() nudge(-Vector3.zAxis) end },
		{ text = "+Z", onClick = function() nudge(Vector3.zAxis) end },
	})
	kit:text(nBody, "Rotate by one step")
	kit:buttons(nBody, {
		{ text = "X-", onClick = function() turn("X", -1) end },
		{ text = "X+", onClick = function() turn("X", 1) end },
		{ text = "Y-", onClick = function() turn("Y", -1) end },
		{ text = "Y+", onClick = function() turn("Y", 1) end },
		{ text = "Z-", onClick = function() turn("Z", -1) end },
		{ text = "Z+", onClick = function() turn("Z", 1) end },
	})

	-- Edit ----------------------------------------------------------------------------------------

	local eBody = kit:section("Edit")
	kit:buttons(eBody, {
		{
			text = "Duplicate",
			tooltip = "Copy the selection in place and select the copies",
			onClick = function()
				kit:run("Duplicate", function()
					host.selection.set(Api.duplicate(nil))
				end)
			end,
		},
		{
			text = "Delete",
			style = "danger",
			onClick = function()
				kit:run("Delete", function()
					return "Deleted " .. tostring(Api.delete(nil))
				end)
			end,
		},
		{
			text = "Group",
			tooltip = "Put the selection in a new Model",
			onClick = function()
				kit:run("Group", function()
					host.selection.set({ Api.group(nil) })
				end)
			end,
		},
		{
			text = "Ungroup",
			onClick = function()
				kit:run("Ungroup", function()
					host.selection.set(Api.ungroup(nil))
				end)
			end,
		},
		{
			text = "Weld",
			tooltip = "WeldConstraints from the first part to every other selected part",
			onClick = function()
				kit:run("Weld", function()
					return "Created " .. #Api.weld(nil) .. " welds"
				end)
			end,
		},
		{
			text = "Unweld",
			onClick = function()
				kit:run("Unweld", function()
					return "Removed " .. tostring(Api.unweld(nil)) .. " joints"
				end)
			end,
		},
		{ text = "Anchor", onClick = function() kit:run("Anchor", function() Api.anchor(nil, true) end) end },
		{ text = "Unanchor", onClick = function() kit:run("Anchor", function() Api.anchor(nil, false) end) end },
		{ text = "Collide on", onClick = function() kit:run("Collision", function() Api.collide(nil, true) end) end },
		{ text = "Collide off", onClick = function() kit:run("Collision", function() Api.collide(nil, false) end) end },
	}, 2)

	-- Look ----------------------------------------------------------------------------------------

	local lBody = kit:section("Paint & material")
	ctx.Ui.ColorPicker(lBody, {
		label = "Colour",
		value = Color3.fromRGB(163, 162, 165),
		layoutOrder = B.ToolKit.nextIn(lBody),
		onChange = function(color, done)
			if done then
				kit:run("Paint", function()
					Api.paint(nil, color)
				end)
			end
		end,
	})
	kit:dropdown(lBody, "Material", MATERIALS, "Plastic", function(name)
		kit:run("Material", function()
			Api.material(nil, name)
		end)
	end)
	kit:slider(lBody, "Transparency", 0, 0, 1, 0.05, function(v, done)
		if done then
			kit:run("Transparency", function()
				Api.transparency(nil, v)
			end)
		end
	end)

	-- Surfaces ------------------------------------------------------------------------------------

	local sBody = kit:section("Surfaces", true)
	local surface = { face = "All", kind = "Smooth" }
	kit:dropdown(sBody, "Face", { "All", "Top", "Bottom", "Front", "Back", "Left", "Right" }, surface.face, function(v)
		surface.face = v
	end)
	kit:dropdown(sBody, "Surface", SURFACES, surface.kind, function(v)
		surface.kind = v
	end)
	kit:buttons(sBody, {
		{
			text = "Apply surface",
			style = "primary",
			onClick = function()
				kit:run("Surface", function()
					Api.surface(nil, surface.kind, surface.face)
				end)
			end,
		},
	})

	-- Insert --------------------------------------------------------------------------------------

	local iBody = kit:section("Insert", true)
	local insert = { kind = "PointLight", meshId = "" }
	kit:dropdown(iBody, "Add", B.Ops.ADDABLE, insert.kind, function(v)
		insert.kind = v
	end)
	ctx.Ui.TextField(iBody, {
		label = "Mesh / image id",
		placeholder = "optional (Mesh, Decal, Texture)",
		layoutOrder = B.ToolKit.nextIn(iBody),
		onChange = function(text)
			insert.meshId = text
		end,
	})
	kit:buttons(iBody, {
		{
			text = "Add to selected parts",
			style = "primary",
			onClick = function()
				kit:run("Insert", function()
					local props = nil
					local id = string.match(insert.meshId or "", "%d+")
					if id then
						if insert.kind == "Mesh" then
							props = { MeshType = Enum.MeshType.FileMesh, MeshId = "rbxassetid://" .. id }
						elseif insert.kind == "Decal" or insert.kind == "Texture" then
							props = { Texture = B.Catalog.resolve(id) }
						end
					end
					return "Added " .. #Api.add(nil, insert.kind, props) .. " " .. insert.kind
				end)
			end,
		},
	})

	-- Keys ----------------------------------------------------------------------------------------

	local KEYS = {
		[Enum.KeyCode.Z] = "move",
		[Enum.KeyCode.X] = "resize",
		[Enum.KeyCode.C] = "rotate",
		[Enum.KeyCode.V] = "off",
	}
	local keyConn = UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not visible or input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		if UserInputService:GetFocusedTextBox() or B.Runtime.current() then
			return
		end
		for _, mod in { Enum.KeyCode.LeftControl, Enum.KeyCode.RightControl, Enum.KeyCode.LeftAlt, Enum.KeyCode.LeftShift } do
			if UserInputService:IsKeyDown(mod) then
				return
			end
		end
		local mode = KEYS[input.KeyCode]
		if mode then
			state.mode = mode
			modeChips.set(mode)
			updateProxy()
		end
	end)
	kit:on(function()
		keyConn:Disconnect()
	end)

	-- the handles also go away while the dock widget is closed
	local pageShown = true
	kit:on(ctx.State.changed("widgetOpen", function(open)
		visible = pageShown and open ~= false
		watchParts()
		if visible then
			updateProxy()
		else
			destroyHandles()
		end
	end))

	watchParts()
	updateProxy()

	return {
		show = function()
			pageShown = true
			visible = ctx.State.get("widgetOpen") ~= false
			watchParts()
			updateProxy()
		end,
		hide = function()
			pageShown = false
			visible = false
			watchParts()
			destroyHandles()
		end,
		destroy = function()
			visible = false
			if dragging then
				endDrag()
			end
			for _, c in partConns do
				c:Disconnect()
			end
			destroyHandles()
			kit:destroy()
		end,
	}
end

return Building
