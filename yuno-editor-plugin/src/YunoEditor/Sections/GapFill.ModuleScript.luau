-- Scripted By 13xBlister Discord Acc:Berqt1
-- Gap Fill: click an edge of one part, then an edge of another part: the gap between the two edges is
-- filled with a part (rectangular gaps) or wedges (any other shape), matching the first part's look.
-- Also fills between two selected parts in one click (their facing top edges are used).

local GapFill = {
	id = "gapfill",
	title = "Gap Fill",
	icon = "gapfill",
	order = 3,
	tip = "Bridge the gap between two edges with parts / wedges",
}

function GapFill.mount(container: Frame, ctx: any)
	local B = ctx.Build
	local Api, Gen, Runtime = B.Api, B.Generators, B.Runtime
	local host = ctx.host
	local kit = B.ToolKit.new(container, ctx, {
		title = "Gap Fill",
		subtitle = "Fill between two edges",
		help = "Press Start Gap Fill, click near an edge of the first part (it turns red), then near an edge of the second part. "
			.. "Or select two parts and press Fill between selected.",
		keys = "Esc stop · Backspace forget the first edge",
	})

	local o = { autoThickness = true, thickness = 1, forceWedges = false }

	local sBody = kit:section("Options")
	local thicknessCtl
	kit:toggle(sBody, "Thickness from first part", o.autoThickness, function(v)
		o.autoThickness = v
	end, "Use the thinnest size of the first part as the fill thickness")
	thicknessCtl = kit:number(sBody, "Thickness", o.thickness, function(v)
		o.thickness = v
	end, { min = 0.05, tooltip = "Used when the toggle above is off" })
	kit:toggle(sBody, "Always use wedges", o.forceWedges, function(v)
		o.forceWedges = v
	end, "Also fill rectangular gaps with wedges instead of one part")

	local function options(look: BasePart?): { [string]: any }
		return {
			thickness = if o.autoThickness then nil else o.thickness,
			forceWedges = o.forceWedges,
			look = look,
		}
	end

	local tBody = kit:section("Fill")
	kit:selection(tBody)
	kit:buttons(tBody, {
		{
			text = "Fill between selected",
			tooltip = "Select exactly two parts",
			onClick = function()
				kit:run("Gap Fill", function()
					local created = Api.gapFill(nil, nil, options(nil))
					host.selection.set(created)
					return "Filled with " .. #created .. " piece" .. (if #created == 1 then "" else "s")
				end)
			end,
		},
	})
	kit:toolButton(tBody, "gapfill", "Gap Fill", function()
		local first: { [string]: any }? = nil
		local hoverLine: Part? = nil
		local firstLine: Part? = nil

		local function line(existing: Part?, a: Vector3, b: Vector3, color: Color3): Part
			local part = existing
			if not part or not part.Parent then
				local p = Instance.new("Part")
				p.Name = "EdgeMarker"
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.CastShadow = false
				p.Material = Enum.Material.Neon
				p.Archivable = false
				p.Parent = Runtime.ghosts()
				part = p
			end
			local len = math.max((b - a).Magnitude, 0.05)
			part.Color = color
			part.Size = Vector3.new(0.25, 0.25, len)
			part.CFrame = CFrame.lookAt((a + b) / 2, b)
			part.Transparency = 0
			return part
		end

		local function edgeAt(hit: any)
			if not hit or not hit.instance:IsA("BasePart") or hit.instance:IsA("Terrain") then
				return nil
			end
			local a, b = Gen.closestEdge(hit.instance, hit.position, hit.normal)
			return { a, b, part = hit.instance }
		end

		return {
			onMove = function(hit)
				local edge = edgeAt(hit)
				if edge then
					hoverLine = line(hoverLine, edge[1], edge[2], Color3.fromRGB(255, 220, 60))
				elseif hoverLine then
					hoverLine.Transparency = 1
				end
			end,
			onDown = function(hit)
				local edge = edgeAt(hit)
				if not edge then
					return
				end
				if not first then
					first = edge
					firstLine = line(firstLine, edge[1], edge[2], Color3.fromRGB(255, 70, 80))
					ctx.toast("First edge picked: now click the second edge", "info")
					return
				end
				local a = first :: any
				first = nil
				if firstLine then
					firstLine.Transparency = 1
				end
				kit:run("Gap Fill", function()
					local created = Api.gapFill({ a[1], a[2], part = a.part }, { edge[1], edge[2], part = edge.part }, options(a.part))
					host.selection.set(created)
					return "Filled with " .. #created .. " piece" .. (if #created == 1 then "" else "s")
				end)
			end,
			onKey = function(key)
				if key == Enum.KeyCode.Backspace then
					first = nil
					if firstLine then
						firstLine.Transparency = 1
					end
				end
			end,
		}
	end)
	local _ = thicknessCtl

	return {
		hide = function()
			kit:stopTool("gapfill")
		end,
		destroy = function()
			kit:stopTool("gapfill")
			kit:destroy()
		end,
	}
end

return GapFill
