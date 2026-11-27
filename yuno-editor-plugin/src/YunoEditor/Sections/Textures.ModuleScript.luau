-- Scripted By 13xBlister Discord Acc:Berqt1
-- Textures: browse the texture catalog (Core/TextureCatalog, generated) and custom ids, preview one
-- and apply it to the ParticleEmitter / Beam / Trail being edited.
-- Cards are created a page at a time (only for the visible category / search) and each page is
-- preloaded once so a card whose image fails to load shows a placeholder.

local Kit = require(script.Parent.Parent.Core.SectionKit)

local PAGE = 40
local CUSTOM_SETTING = "customTextures"

local Textures = {
	id = "textures",
	title = "Textures",
	icon = "textures",
	order = 3,
}

function Textures.mount(container: Frame, ctx: any)
	local kit = Kit.new(ctx, container)
	local new = Kit.new_
	local Catalog = ctx.Core and ctx.Core.TextureCatalog
	if not Catalog then
		local ok, mod = pcall(require, script.Parent.Parent.Core.TextureCatalog)
		Catalog = if ok then mod else { categories = { "All", "Custom" }, entries = {}, list = function() return {} end, flipbookLayout = function() return nil end }
	end

	local category = "All"
	local query = ""
	local selectedId: string? = nil
	local failed: { [string]: boolean } = {} -- ids ContentProvider could not load
	local checked: { [string]: boolean } = {}
	local cards: { [string]: GuiObject } = {}
	local images: { [string]: GuiObject } = {}
	local ctls: { [string]: any } = {}
	local items: { any } = {}
	local shown = 0
	local generation = 0

	-- custom ids (plugin setting; in memory without a plugin) ------------------------------------
	local memoryCustom: { any } = {}
	local function readCustom(): { any }
		local raw = kit:setting(CUSTOM_SETTING)
		if type(raw) == "table" then
			local list = {}
			for _, e in raw do
				if type(e) == "table" and type(e.id) == "string" then
					table.insert(list, { id = e.id, name = tostring(e.name or e.id), category = "Custom", custom = true })
				end
			end
			return list
		end
		return memoryCustom
	end
	local function writeCustom(list: { any })
		local plain = {}
		for _, e in list do
			table.insert(plain, { id = e.id, name = e.name })
		end
		if not kit:setSetting(CUSTOM_SETTING, plain) then
			memoryCustom = list
		end
	end

	-- layout ---------------------------------------------------------------------------------------
	local refresh: () -> ()
	local importTexture: () -> ()
	local parts = kit:frame({
		title = Textures.title,
		placeholder = "Search textures...",
		onSearch = function(text)
			query = string.lower(text)
			refresh()
		end,
		buttonText = "Import",
		buttonIcon = "plus",
		onButton = function()
			importTexture()
		end,
	})
	local categories = table.clone(Catalog.categories)
	local _, setChip = kit:chips(parts.chips, categories, category, function(name)
		category = name
		refresh()
	end)

	local PREVIEW_H = 128
	local gridArea = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, parts.body)
	local grid = kit:scrollGrid(gridArea, { minCell = 96, aspect = 0.85 })

	-- preview panel (shown when a texture is selected)
	local preview = new("Frame", {
		Name = "Preview", Visible = false, BackgroundColor3 = kit:color("panel"),
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, PREVIEW_H),
	}, parts.body)
	kit:corner(preview, 8)
	new("UIStroke", { Color = kit:color("stroke") }, preview)
	local big = new("ImageLabel", {
		BackgroundColor3 = kit:color("bg"), ScaleType = Enum.ScaleType.Fit,
		Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(PREVIEW_H - 20, PREVIEW_H - 20),
	}, preview)
	kit:corner(big, 6)
	local info = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(PREVIEW_H, 10), Size = UDim2.new(1, -PREVIEW_H - 10, 1, -20) }, preview)
	local nameLabel = kit:label(info, { Font = Enum.Font.GothamBold, TextSize = 14 })
	local idLabel = kit:label(info, { TextSize = 12, TextColor3 = kit:color("muted"), Position = UDim2.fromOffset(0, 20) })
	local detailLabel = kit:label(info, { TextSize = 12, TextColor3 = kit:color("muted"), Position = UDim2.fromOffset(0, 38) })
	local applyHolder = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 32) }, info)
	local current: any = nil

	local function setPreviewVisible(on: boolean)
		preview.Visible = on
		gridArea.Size = if on then UDim2.new(1, 0, 1, -PREVIEW_H - 8) else UDim2.fromScale(1, 1)
	end

	-- applying -------------------------------------------------------------------------------------
	local function editableTarget(): Instance?
		local t = ctx.State.get("target")
		if typeof(t) == "Instance" and (t:IsA("ParticleEmitter") or t:IsA("Beam") or t:IsA("Trail")) then
			return t
		end
		local selection = ctx.host and ctx.host.selection
		if selection and type(selection.get) == "function" then
			local ok, list = pcall(selection.get)
			if ok and type(list) == "table" then
				for _, inst in list do
					if typeof(inst) == "Instance" and (inst:IsA("ParticleEmitter") or inst:IsA("Beam") or inst:IsA("Trail")) then
						return inst
					end
				end
			end
		end
		return nil
	end

	local function apply(entry: any)
		local target = editableTarget()
		if not target then
			kit:toast("Select a ParticleEmitter, Beam or Trail first (Emitters or the Explorer).", "error")
			return
		end
		local ok = kit:record("Apply texture " .. entry.name, function()
			(target :: any).Texture = entry.id
			if target:IsA("ParticleEmitter") then
				local layout = Catalog.flipbookLayout(entry.grid)
				if layout then
					target.FlipbookLayout = layout
					if target.FlipbookFramerate.Max <= 1 then -- still the default: play the sheet at a usable speed
						target.FlipbookFramerate = NumberRange.new(30)
					end
				elseif not entry.custom and target.FlipbookLayout ~= Enum.ParticleFlipbookLayout.None then
					target.FlipbookLayout = Enum.ParticleFlipbookLayout.None -- a single image
				end
			end
		end)
		if ok then
			local suffix = if entry.grid then string.format(" (flipbook %dx%d)", entry.grid, entry.grid) else ""
			kit:toast("Texture applied to " .. target.Name .. suffix, "success")
		end
	end

	local function showPreview(entry: any)
		current = entry
		setPreviewVisible(true)
		big.Image = entry.id
		nameLabel.Text = entry.name
		idLabel.Text = entry.id
		local bits = { entry.category }
		if entry.grid then
			table.insert(bits, string.format("flipbook %dx%d", entry.grid, entry.grid))
		end
		if failed[entry.id] then
			table.insert(bits, "failed to load")
		elseif entry.verified then
			table.insert(bits, "verified")
		end
		detailLabel.Text = table.concat(bits, "  ·  ")
	end

	for _, c in applyHolder:GetChildren() do
		c:Destroy()
	end
	local applyButton = kit:button(applyHolder, { text = "Apply to selected", style = "primary", onClick = function()
		if current then
			apply(current)
		end
	end })
	applyButton.Size = UDim2.new(0, 150, 1, 0)

	-- cards ----------------------------------------------------------------------------------------
	local function markFailed(id: string)
		local card = cards[id]
		if not card or card:FindFirstChild("YunoFailed") then
			return
		end
		local image = images[id]
		local holder = if image and image.Parent and image.Parent:IsA("Frame") then image.Parent else image
		if image then
			(image :: ImageLabel).ImageTransparency = 1
		end
		local badge = new("Frame", {
			Name = "YunoFailed", BackgroundColor3 = kit:color("bg"), BackgroundTransparency = 0.1,
			Position = if holder then UDim2.new() else UDim2.fromOffset(6, 6),
			Size = if holder then UDim2.fromScale(1, 1) else UDim2.new(1, -12, 1, -34), ZIndex = 4,
		}, holder or card)
		kit:corner(badge, 6)
		kit:label(badge, {
			Text = "failed to load", TextSize = 11, TextColor3 = kit:color("danger"), TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1), ZIndex = 5,
		})
		if current and current.id == id then
			showPreview(current)
		end
	end

	local function select(entry: any)
		selectedId = entry.id
		for id, card in cards do
			kit:setSelected(card, id == selectedId, ctls[id])
		end
		showPreview(entry)
	end

	local function openMenu(entry: any, anchor: GuiObject?)
		local actions = {
			{ text = "Apply to selected", onClick = function() apply(entry) end },
			{ text = "Preview", onClick = function()
				select(entry)
			end },
		}
		if entry.custom then
			table.insert(actions, { text = "Remove from Custom", danger = true, onClick = function()
				local list = readCustom()
				for i, e in list do
					if e.id == entry.id then
						table.remove(list, i)
						break
					end
				end
				writeCustom(list)
				refresh()
			end })
		end
		kit:menu(actions, anchor)
	end

	local function addCard(entry: any, order: number)
		local root, image, ctl = kit:card(grid.grid, {
			title = entry.name,
			image = entry.id,
			selected = entry.id == selectedId,
			onClick = function()
				select(entry)
			end,
			onMenu = function(button)
				openMenu(entry, button)
			end,
		})
		root.LayoutOrder = order
		cards[entry.id] = root
		images[entry.id] = image
		ctls[entry.id] = ctl
		if not ctl then
			kit:setSelected(root, entry.id == selectedId)
		end
		if failed[entry.id] then
			markFailed(entry.id)
		end
	end

	local function nextPage()
		if shown >= #items then
			return
		end
		local from = shown + 1
		local to = math.min(#items, shown + PAGE)
		shown = to
		local toCheck = {}
		for i = from, to do
			addCard(items[i], i)
			if not checked[items[i].id] then
				checked[items[i].id] = true
				table.insert(toCheck, items[i].id)
			end
		end
		if #toCheck > 0 then
			local gen = generation
			task.spawn(function()
				Kit.preload(toCheck, function(id, status)
					if status == Enum.AssetFetchStatus.Failure or status == Enum.AssetFetchStatus.TimedOut then
						failed[id] = true
						if gen == generation then
							markFailed(id)
						end
					end
				end)
			end)
		end
	end

	local emptyLabel: GuiObject? = nil
	function refresh()
		generation += 1
		grid.clear()
		table.clear(cards)
		table.clear(images)
		table.clear(ctls)
		if emptyLabel then
			emptyLabel:Destroy()
			emptyLabel = nil
		end
		local source: { any }
		if category == "Custom" then
			source = readCustom()
		elseif category == "All" then
			source = table.clone(Catalog.list("All"))
			for _, e in readCustom() do
				table.insert(source, e)
			end
		else
			source = Catalog.list(category)
		end
		items = {}
		for _, e in source do
			if query == "" or string.find(string.lower(e.name), query, 1, true) or string.find(e.id, query, 1, true) then
				table.insert(items, e)
			end
		end
		shown = 0
		if #items == 0 then
			emptyLabel = kit:empty(grid.grid, if category == "Custom" and query == ""
				then "No custom textures yet. Use Import to add an image id."
				else "No textures match.")
			return
		end
		nextPage()
		task.defer(grid.check)
	end
	grid.onNearEnd(nextPage)

	function importTexture()
		kit:prompt({
			title = "Import texture (image asset id)",
			placeholder = "e.g. 12362839035 or rbxassetid://12362839035",
			button = "Import",
			onSubmit = function(text)
				local id = Kit.normaliseId(text)
				if not id then
					return false, "Enter a number or an rbxassetid:// id"
				end
				local status: Enum.AssetFetchStatus? = nil
				Kit.preload({ id }, function(_, s)
					status = s
				end)
				if status ~= Enum.AssetFetchStatus.Success then
					return false, "This id did not load as an image (a decal id is not an image id)."
				end
				local list = readCustom()
				for _, e in list do
					if e.id == id then
						return false, "Already in Custom"
					end
				end
				local entry = Catalog.find and Catalog.find(id)
				table.insert(list, 1, { id = id, name = if entry then entry.name else ("Custom " .. string.match(id, "%d+$")), category = "Custom", custom = true })
				writeCustom(list)
				category = "Custom"
				if setChip then
					pcall(setChip, "Custom")
				end
				refresh()
				kit:toast("Texture added to Custom", "success")
				return true
			end,
		})
	end

	refresh()

	return {
		destroy = function()
			generation += 1
			kit:destroy()
			parts.root:Destroy()
		end,
		show = function()
			parts.root.Visible = true
		end,
		hide = function()
			parts.root.Visible = false
		end,
	}
end

return Textures
