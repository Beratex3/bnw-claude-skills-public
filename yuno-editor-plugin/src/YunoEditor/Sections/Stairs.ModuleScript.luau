-- Scripted By 13xBlister Discord Acc:Berqt1
-- Quick Stairs: straight or spiral stairs from settings, between two clicked points or between two
-- selected parts; optional railings, solid fill, material and colour. One undo step per staircase.

local Stairs = {
	id = "stairs",
	title = "Stairs",
	icon = "stairs",
	order = 5,
	tip = "Generate straight or spiral stairs",
}

local MATERIALS = {}
for _, m in Enum.Material:GetEnumItems() do
	if m ~= Enum.Material.Air and m ~= Enum.Material.Water then
		table.insert(MATERIALS, m.Name)
	end
end
table.sort(MATERIALS)

function Stairs.mount(container: Frame, ctx: any)
	local B = ctx.Build
	local Api, Gen, Runtime = B.Api, B.Generators, B.Runtime
	local host = ctx.host
	local kit = B.ToolKit.new(container, ctx, {
		title = "Quick Stairs",
		subtitle = "Straight and spiral stairs",
		help = "Set the step sizes, then: Pick 2 points (click the bottom, then the top), or select two parts "
			.. "(bottom and top) and press Between selected, or Build in front of the camera.",
		keys = "Esc stop · Backspace forget the first point",
	})

	local d = Gen.STAIR_DEFAULTS
	local o = {
		type = d.type,
		count = d.count,
		stepHeight = d.stepHeight,
		stepDepth = d.stepDepth,
		width = d.width,
		radius = d.radius,
		turn = d.turn,
		clockwise = d.clockwise,
		solid = d.solid,
		railing = d.railing,
		railHeight = d.railHeight,
		material = "Concrete",
		color = d.color,
	}

	local function options(extra: { [string]: any }?): { [string]: any }
		local out = table.clone(o)
		out.material = (Enum.Material :: any)[o.material]
		for k, v in extra or {} do
			out[k] = v
		end
		if out.from and out.to then
			out.count = nil -- derived from the height and the step height
		end
		return out
	end

	local function build(extra: { [string]: any }?)
		kit:run("Stairs", function()
			local model, parts = Api.stairs(options(extra))
			host.selection.set({ model })
			return "Built " .. #parts .. " parts"
		end)
	end

	local sBody = kit:section("Shape")
	kit:chips(sBody, { { id = "straight", label = "Straight" }, { id = "spiral", label = "Spiral" } }, o.type, function(v)
		o.type = v
	end)
	kit:number(sBody, "Steps", o.count, function(v)
		o.count = math.max(1, math.floor(v))
	end, { min = 1, max = 500, step = 1, tooltip = "Used when building from settings (two points derive it)" })
	kit:number(sBody, "Step height", o.stepHeight, function(v)
		o.stepHeight = v
	end, { min = 0.1 })
	kit:number(sBody, "Step depth", o.stepDepth, function(v)
		o.stepDepth = v
	end, { min = 0.1, tooltip = "Straight stairs only" })
	kit:number(sBody, "Width", o.width, function(v)
		o.width = v
	end, { min = 0.2 })
	kit:toggle(sBody, "Solid (fill under steps)", o.solid, function(v)
		o.solid = v
	end)

	local pBody = kit:section("Spiral", true)
	kit:number(pBody, "Inner radius", o.radius, function(v)
		o.radius = v
	end, { min = 0, tooltip = "Radius of the centre column (0 = no column)" })
	kit:number(pBody, "Total turn", o.turn, function(v)
		o.turn = v
	end, { min = 10, max = 3600, tooltip = "Degrees from the first to the last step" })
	kit:toggle(pBody, "Clockwise", o.clockwise, function(v)
		o.clockwise = v
	end)

	local lBody = kit:section("Railing & look")
	kit:toggle(lBody, "Railing", o.railing, function(v)
		o.railing = v
	end)
	kit:number(lBody, "Rail height", o.railHeight, function(v)
		o.railHeight = v
	end, { min = 0.5 })
	kit:dropdown(lBody, "Material", MATERIALS, o.material, function(v)
		o.material = v
	end)
	ctx.Ui.ColorPicker(lBody, {
		label = "Colour",
		value = o.color,
		layoutOrder = B.ToolKit.nextIn(lBody),
		onChange = function(c)
			o.color = c
		end,
	})

	local bBody = kit:section("Build")
	kit:buttons(bBody, {
		{
			text = "In front of camera",
			tooltip = "Build from the settings where the camera looks",
			onClick = function()
				local camera = workspace.CurrentCamera
				local cf = camera.CFrame
				local hit = B.Util.raycast(cf.Position, cf.LookVector * 1000)
				local pos = if hit then hit.Position else cf.Position + cf.LookVector * 30
				local flat = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
				build({ position = pos, direction = if flat.Magnitude > 0.01 then flat else nil })
			end,
		},
		{
			text = "Between selected",
			tooltip = "Select the bottom part, then the top part",
			onClick = function()
				local parts = B.Util.parts(host.selection.get())
				if #parts < 2 then
					ctx.toast("Select two parts (bottom and top)", "warning")
					return
				end
				local a, b = parts[1], parts[2]
				local function top(p: BasePart): Vector3
					return p.Position + Vector3.yAxis * (p.Size.Y / 2)
				end
				build({ from = top(a), to = top(b), count = nil })
			end,
		},
	}, 2)
	kit:toolButton(bBody, "stairs", "Pick 2 points", function()
		local first: Vector3? = nil
		local marker: Part? = nil
		return {
			onDown = function(hit)
				if not hit then
					return
				end
				if not first then
					first = hit.position
					local m = Instance.new("Part")
					m.Name = "StairStart"
					m.Shape = Enum.PartType.Ball
					m.Size = Vector3.one * 0.8
					m.Anchored = true
					m.CanQuery = false
					m.CanCollide = false
					m.Material = Enum.Material.Neon
					m.Color = Color3.fromRGB(255, 70, 80)
					m.Archivable = false
					m.CFrame = CFrame.new(hit.position)
					m.Parent = Runtime.ghosts()
					marker = m
					ctx.toast("Start picked: click the top point", "info")
					return
				end
				local a = first :: Vector3
				first = nil
				if marker then
					marker:Destroy()
				end
				build({ from = a, to = hit.position, count = nil })
			end,
			onKey = function(key)
				if key == Enum.KeyCode.Backspace then
					first = nil
					if marker then
						marker:Destroy()
					end
				end
			end,
		}
	end)

	return {
		hide = function()
			kit:stopTool("stairs")
		end,
		destroy = function()
			kit:stopTool("stairs")
			kit:destroy()
		end,
	}
end

return Stairs
