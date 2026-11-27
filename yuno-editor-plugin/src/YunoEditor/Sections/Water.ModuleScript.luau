-- Scripted By 13xBlister Discord Acc:Berqt1
-- Part to Water: fills the shape of the selected parts (block, ball, cylinder, wedge) with Terrain water
-- or any other terrain material, and optionally deletes the parts. One undo step.

local Water = {
	id = "water",
	title = "Water",
	icon = "water",
	order = 8,
	tip = "Turn parts into terrain water (or any terrain material)",
}

local TERRAIN = {
	"Water", "Grass", "LeafyGrass", "Ground", "Mud", "Sand", "Sandstone", "Rock", "Slate", "Basalt", "CrackedLava",
	"Glacier", "Ice", "Snow", "Salt", "Limestone", "Pavement", "Asphalt", "Concrete", "Brick", "Cobblestone",
	"WoodPlanks", "Air",
}

function Water.mount(container: Frame, ctx: any)
	local B = ctx.Build
	local Api = B.Api
	local kit = B.ToolKit.new(container, ctx, {
		title = "Part to Water",
		subtitle = "Parts to terrain",
		help = "Build the pool or lake shape with parts (blocks, balls, cylinders, wedges), select them and press Convert. "
			.. "Pick another material to make terrain hills, sand or rock the same way. Air carves terrain away.",
	})

	local o = { material = "Water", deleteParts = true }
	local sBody = kit:section("Convert")
	kit:selection(sBody)
	kit:dropdown(sBody, "Material", TERRAIN, o.material, function(v)
		o.material = v
	end)
	kit:toggle(sBody, "Delete the parts", o.deleteParts, function(v)
		o.deleteParts = v
	end)
	kit:buttons(sBody, {
		{
			text = "Convert selection",
			style = "primary",
			onClick = function()
				kit:run("Part to Terrain", function()
					local result = Api.toWater(nil, { material = o.material, deleteParts = o.deleteParts })
					if result.filled == 0 then
						return "Select some parts first"
					end
					return "Filled " .. result.filled .. " part" .. (if result.filled == 1 then "" else "s") .. " with " .. o.material
				end)
			end,
		},
	})
	kit:text(sBody, "Terrain has a 4-stud grid: very thin parts (under ~2 studs) may not show.")

	return {
		destroy = function()
			kit:destroy()
		end,
	}
end

return Water
