-- Scripted By 13xBlister Discord Acc:Berqt1
-- ReDupe: duplicate the selection N times with a position / rotation / scale step (linear: rows, curves,
-- spirals), around a centre (circular) or in a 3D grid. The copies are selected afterwards.

local ReDupe = {
	id = "redupe",
	title = "ReDupe",
	icon = "redupe",
	order = 6,
	tip = "Repeat the selection in a line, curve, circle or grid",
}

function ReDupe.mount(container: Frame, ctx: any)
	local B = ctx.Build
	local Api, Util = B.Api, B.Util
	local host = ctx.host
	local kit = B.ToolKit.new(container, ctx, {
		title = "ReDupe",
		subtitle = "Smart duplicate",
		help = "Select parts or models, choose Linear, Circular or Grid and press ReDupe. "
			.. "Linear: each copy moves by Offset and turns by Rotation, so a small Y rotation makes a curve (roads, fences). "
			.. "Leave Offset at 0 to use the selection's width.",
		keys = "Ctrl+Z removes the whole batch",
	})

	local o = {
		mode = "linear",
		count = 5,
		offset = Vector3.zero,
		rotation = Vector3.zero,
		scale = 1,
		space = "local",
		axis = "Y",
		angle = 360,
		radius = 10,
		orient = true,
		grid = Vector3.new(3, 1, 3),
		gap = 1,
	}

	local mBody = kit:section("Mode")
	kit:chips(mBody, {
		{ id = "linear", label = "Linear" },
		{ id = "circular", label = "Circular" },
		{ id = "grid", label = "Grid" },
	}, o.mode, function(v)
		o.mode = v
	end)
	kit:chips(mBody, { { id = "local", label = "Selection axes" }, { id = "world", label = "World axes" } }, o.space, function(v)
		o.space = v
	end)
	kit:number(mBody, "Copies", o.count, function(v)
		o.count = math.max(1, math.floor(v))
	end, { min = 1, max = 2000, step = 1 })

	local function vectorRows(parent: Instance, label: string, getter: () -> Vector3, setter: (Vector3) -> (), opts: { [string]: any }?)
		for _, axis in { "X", "Y", "Z" } do
			kit:number(parent, label .. " " .. axis, (getter() :: any)[axis], function(v)
				local cur = getter()
				setter(Vector3.new(if axis == "X" then v else cur.X, if axis == "Y" then v else cur.Y, if axis == "Z" then v else cur.Z))
			end, opts)
		end
	end

	local lBody = kit:section("Linear")
	vectorRows(lBody, "Offset", function()
		return o.offset
	end, function(v)
		o.offset = v
	end)
	vectorRows(lBody, "Rotate", function()
		return o.rotation
	end, function(v)
		o.rotation = v
	end)
	kit:number(lBody, "Scale / copy", o.scale, function(v)
		o.scale = v
	end, { min = 0.05, max = 10, tooltip = "1 = same size; 0.9 shrinks every copy by 10%" })

	local cBody = kit:section("Circular", true)
	kit:dropdown(cBody, "Axis", { "X", "Y", "Z" }, o.axis, function(v)
		o.axis = v
	end)
	kit:number(cBody, "Angle", o.angle, function(v)
		o.angle = v
	end, { min = -3600, max = 3600, tooltip = "360 = full circle (copies spread evenly)" })
	kit:number(cBody, "Radius", o.radius, function(v)
		o.radius = v
	end, { min = 0, tooltip = "Distance from the selection to the circle centre" })
	kit:toggle(cBody, "Turn copies", o.orient, function(v)
		o.orient = v
	end, "Copies face the centre like a ring (off = same rotation)")

	local gBody = kit:section("Grid", true)
	vectorRows(gBody, "Count", function()
		return o.grid
	end, function(v)
		o.grid = Vector3.new(math.max(1, math.floor(v.X)), math.max(1, math.floor(v.Y)), math.max(1, math.floor(v.Z)))
	end, { min = 1, max = 100, step = 1 })
	kit:number(gBody, "Gap", o.gap, function(v)
		o.gap = v
	end, { tooltip = "Studs between neighbours" })

	local rBody = kit:section("Run")
	kit:selection(rBody)
	kit:buttons(rBody, {
		{
			text = "ReDupe",
			style = "primary",
			onClick = function()
				kit:run("ReDupe", function()
					local sel = host.selection.get()
					local opts: { [string]: any } = {
						mode = o.mode,
						count = o.count,
						rotation = o.rotation,
						scale = o.scale,
						space = o.space,
						axis = o.axis,
						angle = o.angle,
						radius = o.radius,
						orient = o.orient,
						grid = o.grid,
					}
					if o.offset.Magnitude > 0 then
						opts.offset = o.offset
					end
					if o.mode == "grid" then
						local parts = Util.parts(Util.roots(sel))
						local orient = if o.space == "world" then nil else (Util.roots(sel)[1] and Util.roots(sel)[1]:GetPivot())
						local _, size = Util.bounds(parts, orient)
						opts.spacing = size + Vector3.one * o.gap
					end
					local copies = Api.redupe(sel, opts)
					host.selection.set(copies)
					return "Made " .. #copies .. " copies"
				end)
			end,
		},
	})

	return {
		destroy = function()
			kit:destroy()
		end,
	}
end

return ReDupe
