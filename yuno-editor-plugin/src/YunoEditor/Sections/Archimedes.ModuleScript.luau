-- Scripted By 13xBlister Discord Acc:Berqt1
-- Archimedes: builds arcs and rings by copying the selected part again and again, each copy turned by
-- Angle around the edge where it meets the previous one. "Add one" continues from the newest copy.

local Archimedes = {
	id = "archimedes",
	title = "Archimedes",
	icon = "archimedes",
	order = 9,
	tip = "Arcs and circles from one part",
}

function Archimedes.mount(container: Frame, ctx: any)
	local B = ctx.Build
	local Api = B.Api
	local host = ctx.host
	local kit = B.ToolKit.new(container, ctx, {
		title = "Archimedes",
		subtitle = "Arcs and rings from one part",
		help = "Select one part (a long block works best). Choose the bend axis and the angle, then press Add one "
			.. "to place the next segment (press again to continue) or Full circle to close the ring. "
			.. "Inside / Outside picks which edge the copies hinge on.",
	})

	local o = { axis = "Y", angle = 15, alignment = "inside", reverse = false, count = 6 }

	local aBody = kit:section("Direction")
	kit:chips(aBody, { { id = "X", label = "Bend X" }, { id = "Y", label = "Bend Y" }, { id = "Z", label = "Bend Z" } }, o.axis, function(v)
		o.axis = v
	end)
	kit:toggle(aBody, "Grow from the other end", o.reverse, function(v)
		o.reverse = v
	end)
	kit:dropdown(aBody, "Hinge edge", { { id = "inside", label = "Inside" }, { id = "outside", label = "Outside" }, { id = "center", label = "Center" } }, o.alignment, function(v)
		o.alignment = v
	end)

	local nBody = kit:section("Angle")
	local angleCtl = kit:slider(nBody, "Angle", o.angle, -90, 90, 1, function(v)
		o.angle = if v == 0 then 1 else v
	end)
	kit:buttons(nBody, {
		{ text = "5", onClick = function() o.angle = 5; angleCtl.set(5) end },
		{ text = "10", onClick = function() o.angle = 10; angleCtl.set(10) end },
		{ text = "15", onClick = function() o.angle = 15; angleCtl.set(15) end },
		{ text = "22.5", onClick = function() o.angle = 22.5; angleCtl.set(22.5) end },
		{ text = "30", onClick = function() o.angle = 30; angleCtl.set(30) end },
		{ text = "Flip", tooltip = "Bend the other way", onClick = function() o.angle = -o.angle; angleCtl.set(o.angle) end },
	})
	kit:number(nBody, "Copies", o.count, function(v)
		o.count = math.max(1, math.floor(v))
	end, { min = 1, max = 2000, step = 1 })

	local function run(count: number?)
		kit:run("Archimedes", function()
			local source = B.ToolKit.firstPart() or host.selection.get()[1]
			assert(source, "select a part first")
			local copies = Api.archimedes(source, {
				angle = o.angle,
				count = count,
				axis = o.axis,
				reverse = o.reverse,
				alignment = o.alignment,
			})
			host.selection.set(if count == 1 then { copies[#copies] } else copies)
			return if count == 1 then nil else "Made " .. #copies .. " segments"
		end)
	end

	local rBody = kit:section("Build")
	kit:selection(rBody)
	kit:buttons(rBody, {
		{ text = "Add one", style = "primary", tooltip = "Next segment; the new one gets selected so you can keep pressing", onClick = function() run(1) end },
		{ text = "Add copies", onClick = function() run(o.count) end },
		{ text = "Full circle", tooltip = "As many copies as it takes to close the ring", onClick = function() run(nil) end },
	})

	return {
		destroy = function()
			kit:destroy()
		end,
	}
end

return Archimedes
