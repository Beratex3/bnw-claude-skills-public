-- Scripted By 13xBlister Discord Acc:Berqt1
-- Easy Texture: pick a surface texture (brick, wood, tiles ... or any Decal / Image id, or the VFX
-- texture library) and put it on every face (or chosen faces) of the selected parts with StudsPerTile,
-- transparency and tint. Also applies the place's MaterialVariants.

local EasyTexture = {
	id = "easytexture",
	title = "Texture",
	icon = "easytexture",
	order = 7,
	tip = "Put tiled textures or material variants on the selection",
}

local FACE_SETS = {
	{ id = "all", label = "All faces" },
	{ id = "top", label = "Top" },
	{ id = "sides", label = "Sides (4)" },
	{ id = "bottom", label = "Bottom" },
	{ id = "front", label = "Front" },
	{ id = "back", label = "Back" },
	{ id = "left", label = "Left" },
	{ id = "right", label = "Right" },
}

local function facesFor(id: string): any
	if id == "all" then
		return "all"
	elseif id == "sides" then
		return { "Front", "Back", "Left", "Right" }
	end
	return { id }
end

function EasyTexture.mount(container: Frame, ctx: any)
	local B = ctx.Build
	local Api, Catalog = B.Api, B.Catalog
	local Ui = ctx.Ui
	local VfxCatalog = ctx.Core and ctx.Core.TextureCatalog
	local kit = B.ToolKit.new(container, ctx, {
		title = "Easy Texture",
		subtitle = "Tiled textures on parts",
		help = "Select parts, click a texture, then Apply. Studs per tile sets how big one tile is. "
			.. "Paste any Decal or Image id in Custom id. Remove takes off only textures added here.",
	})

	local o = { texture = Catalog.entries[1].id, name = Catalog.entries[1].name, faces = "all", tile = 4, transparency = 0, color = Color3.new(1, 1, 1), kind = "Texture" }

	-- Library -------------------------------------------------------------------------------------

	local libBody = kit:section("Library")
	local currentLabel = kit:text(libBody, "")
	local function showCurrent()
		currentLabel.Text = "Selected: " .. o.name .. "   (" .. o.texture .. ")"
	end
	showCurrent()
	local categories = table.clone(Catalog.categories)
	if VfxCatalog then
		table.insert(categories, "VFX")
	end
	local category = "All"
	local gridHolder = Ui.Stack(libBody, { gap = 0, layoutOrder = B.ToolKit.nextIn(libBody) })
	local cards: { [string]: any } = {}

	local function renderGrid()
		gridHolder:ClearAllChildren()
		Ui.new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = gridHolder })
		table.clear(cards)
		local grid = Ui.Grid(gridHolder, { minCell = 86, aspect = 1, extra = 0 })
		local items = {}
		if category == "VFX" and VfxCatalog then
			for _, e in VfxCatalog.list("All") do
				if not e.grid then
					table.insert(items, { id = e.id, name = e.name })
				end
				if #items >= 80 then
					break
				end
			end
		else
			for _, e in Catalog.list(category) do
				table.insert(items, { id = e.id, name = e.name })
			end
		end
		for i, item in items do
			local _, card = Ui.Card(grid, {
				title = item.name,
				image = item.id,
				selected = item.id == o.texture,
				layoutOrder = i,
				onClick = function()
					if cards[o.texture] then
						cards[o.texture].setSelected(false)
					end
					o.texture, o.name = item.id, item.name
					if cards[item.id] then
						cards[item.id].setSelected(true)
					end
					showCurrent()
				end,
			})
			cards[item.id] = card
		end
	end
	kit:chips(libBody, categories, category, function(v)
		category = v
		renderGrid()
	end)
	-- chips above the grid
	gridHolder.LayoutOrder = B.ToolKit.nextIn(libBody)
	renderGrid()
	Ui.TextField(libBody, {
		label = "Custom id",
		placeholder = "Decal or Image id",
		layoutOrder = B.ToolKit.nextIn(libBody),
		onChange = function(text)
			if not string.match(text or "", "%d+") then
				return
			end
			task.spawn(function()
				local id = Catalog.resolve(text)
				o.texture, o.name = id, "Custom"
				showCurrent()
				ctx.toast("Custom texture ready: " .. id, "success")
			end)
		end,
	})

	-- Options -------------------------------------------------------------------------------------

	local oBody = kit:section("Options")
	kit:dropdown(oBody, "Faces", FACE_SETS, o.faces, function(v)
		o.faces = v
	end)
	kit:chips(oBody, { { id = "Texture", label = "Tiled (Texture)" }, { id = "Decal", label = "Stretched (Decal)" } }, o.kind, function(v)
		o.kind = v
	end)
	kit:number(oBody, "Studs per tile", o.tile, function(v)
		o.tile = v
	end, { min = 0.1, max = 512 })
	kit:slider(oBody, "Transparency", o.transparency, 0, 1, 0.05, function(v)
		o.transparency = v
	end)
	Ui.ColorPicker(oBody, {
		label = "Tint",
		value = o.color,
		layoutOrder = B.ToolKit.nextIn(oBody),
		onChange = function(c)
			o.color = c
		end,
	})

	local aBody = kit:section("Apply")
	kit:selection(aBody)
	kit:buttons(aBody, {
		{
			text = "Apply to selection",
			style = "primary",
			onClick = function()
				kit:run("Easy Texture", function()
					local made = Api.texture(nil, {
						texture = o.texture,
						faces = facesFor(o.faces),
						studsPerTile = o.tile,
						transparency = o.transparency,
						color = o.color,
						kind = o.kind,
					})
					return "Added " .. #made .. " " .. string.lower(o.kind) .. "s"
				end)
			end,
		},
		{
			text = "Remove textures",
			style = "danger",
			tooltip = "Removes the textures Easy Texture added to the selection",
			onClick = function()
				kit:run("Clear Textures", function()
					return "Removed " .. tostring(Api.clearTextures(nil))
				end)
			end,
		},
	})

	-- Material variants ---------------------------------------------------------------------------

	local vBody = kit:section("Material variants", true)
	local variant = { name = "" }
	local variantCtl = kit:dropdown(vBody, "Variant", { "(none)" }, "(none)", function(v)
		variant.name = if v == "(none)" then "" else v
	end)
	local function refreshVariants()
		local names = Catalog.materialVariants()
		table.insert(names, 1, "(none)")
		variantCtl.setItems(names)
	end
	refreshVariants()
	kit:buttons(vBody, {
		{ text = "Refresh", onClick = refreshVariants },
		{
			text = "Apply variant",
			style = "primary",
			onClick = function()
				kit:run("Material variant", function()
					local mv = nil
					for _, d in game:GetService("MaterialService"):GetDescendants() do
						if d:IsA("MaterialVariant") and d.Name == variant.name then
							mv = d
							break
						end
					end
					Api.texture(nil, { materialVariant = variant.name, material = if mv then mv.BaseMaterial else nil })
				end)
			end,
		},
	})
	kit:text(vBody, "Variants come from MaterialService. (none) clears the variant.")

	return {
		destroy = function()
			kit:destroy()
		end,
	}
end

return EasyTexture
