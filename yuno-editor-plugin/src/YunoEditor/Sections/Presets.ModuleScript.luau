-- Scripted By 13xBlister Discord Acc:Berqt1
-- Presets: built-in, project and user presets (Core/PresetStore). Click loads one into the
-- particle editor; "Save Preset" stores the open effect; the "..." menu saves to the project,
-- duplicates, renames or deletes (user presets).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Parent.Core.SectionKit)

local Presets = {
	id = "presets",
	title = "Presets",
	icon = "presets",
	order = 5,
}

function Presets.mount(container: Frame, ctx: any)
	local kit = Kit.new(ctx, container)
	local Store = ctx.Core and ctx.Core.PresetStore
	if not Store then
		Store = require(script.Parent.Parent.Core.PresetStore)
	end
	pcall(Store.init, ctx)
	local EffectModel = ctx.Core and ctx.Core.EffectModel
	if EffectModel and type(EffectModel.init) == "function" then
		pcall(EffectModel.init, ctx.host)
	end

	local category = "All"
	local query = ""
	local refresh: () -> ()

	-- current effect -> definition --------------------------------------------------------------
	local function currentDefinition(): (any, string?)
		local effect = kit:effect()
		if not effect then
			return nil, "Open an effect first (Effects)."
		end
		if EffectModel and type(EffectModel.toDefinition) == "function" then
			local name = ctx.State.get("effectName") or effect.Name
			local Preview = ctx.Core and ctx.Core.Preview
			local ok, def = pcall(function()
				if Preview and type(Preview.withOriginals) == "function" then
					-- the preview may be scaled / modified while playing: read the original values
					return Preview.withOriginals(function()
						return EffectModel.toDefinition(effect, name)
					end)
				end
				return EffectModel.toDefinition(effect, name)
			end)
			if ok and type(def) == "table" and def.root then
				return def
			end
		end
		-- fallback: the codec directly
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local codecModule = shared and shared:FindFirstChild("VfxCodec")
		if codecModule then
			local ok, def = pcall(function()
				local codec = require(codecModule :: any)
				return {
					name = ctx.State.get("effectName") or effect.Name,
					mode = effect:GetAttribute("Mode") or "burst",
					duration = effect:GetAttribute("Duration") or 1,
					root = codec.serialize(effect),
				}
			end)
			if ok then
				return def
			end
		end
		return nil, "Could not read the open effect."
	end

	local function loadPreset(preset: any)
		local def = Store.load(preset.name)
		if not def then
			kit:toast("Preset not found", "error")
			return
		end
		if not EffectModel or type(EffectModel.fromDefinition) ~= "function" then
			kit:toast("The effect editor is not available.", "error")
			return
		end
		local ok, effect = pcall(EffectModel.fromDefinition, def, preset.name)
		if not ok or typeof(effect) ~= "Instance" then
			kit:toast("Could not build the preset: " .. tostring(if ok then "no effect returned" else effect), "error")
			return
		end
		ctx.State.set("target", nil)
		ctx.State.set("effectName", preset.name)
		ctx.State.set("effect", effect) -- the particle editor stages it in the preview
		if type(ctx.open) == "function" then
			ctx.open("particles")
		end
		kit:toast("Loaded " .. preset.name, "success")
	end

	local function savePreset()
		local def, err = currentDefinition()
		if not def then
			kit:toast(err or "Nothing to save", "error")
			return
		end
		local suggested = ctx.State.get("effectName") or def.name or "My Preset"
		kit:prompt({
			title = "Save preset",
			placeholder = "Preset name",
			value = suggested,
			button = "Save",
			onSubmit = function(text)
				local ok, message = Store.saveUser(text, def, "User")
				if ok then
					kit:toast("Preset saved", "success")
				end
				return ok, message
			end,
		})
	end

	local function openMenu(preset: any, anchor: GuiObject?)
		local actions = {
			{ text = "Load into editor", onClick = function()
				loadPreset(preset)
			end },
			{ text = "Save to project", onClick = function()
				local ok, result = Store.saveToProject(preset.name, Store.load(preset.name))
				if ok then
					kit:toast("Saved src/shared/VFX/" .. tostring(result) .. ".json", "success")
				else
					kit:toast(tostring(result), "error")
				end
			end },
			{ text = "Duplicate", onClick = function()
				local name = Store.uniqueName(preset.name .. " Copy")
				local ok, err = Store.saveUser(name, Store.load(preset.name), preset.userCategory or preset.category)
				kit:toast(if ok then "Duplicated as " .. name else tostring(err), if ok then "success" else "error")
			end },
		}
		if preset.source == "user" then
			table.insert(actions, { text = "Rename", onClick = function()
				kit:prompt({
					title = "Rename preset",
					value = preset.name,
					button = "Rename",
					onSubmit = function(text)
						if text == preset.name then
							return true
						end
						return Store.renameUser(preset.name, text)
					end,
				})
			end })
			table.insert(actions, { text = "Delete", danger = true, onClick = function()
				kit:confirm("Delete the preset \"" .. preset.name .. "\"?", function()
					local ok, err = Store.deleteUser(preset.name)
					if not ok then
						kit:toast(tostring(err), "error")
					end
				end)
			end })
		end
		kit:menu(actions, anchor)
	end

	-- layout ---------------------------------------------------------------------------------------
	local parts = kit:frame({
		title = Presets.title,
		placeholder = "Search presets...",
		onSearch = function(text)
			query = string.lower(text)
			refresh()
		end,
		buttonText = "Save Preset",
		buttonIcon = "plus",
		onButton = savePreset,
	})
	kit:chips(parts.chips, Store.categories, category, function(name)
		category = name
		refresh()
	end)
	local grid = kit:scrollGrid(parts.body, { minCell = 104, aspect = 0.85 })

	local emptyLabel: GuiObject? = nil
	function refresh()
		grid.clear()
		if emptyLabel then
			emptyLabel:Destroy()
			emptyLabel = nil
		end
		local count = 0
		for i, preset in Store.list() do
			local matchCategory = category == "All" or preset.category == category
			local matchQuery = query == "" or string.find(string.lower(preset.name), query, 1, true) ~= nil
			if matchCategory and matchQuery then
				count += 1
				local subtitle = if preset.source == "project" then "Project" elseif preset.source == "user" then "User" else preset.category
				local root = kit:card(grid.grid, {
					title = preset.name,
					subtitle = subtitle,
					image = preset.thumbnail,
					onClick = function()
						loadPreset(preset)
					end,
					onMenu = function(button)
						openMenu(preset, button)
					end,
				})
				root.LayoutOrder = i
			end
		end
		if count == 0 then
			emptyLabel = kit:empty(grid.grid, if category == "User" and query == ""
				then "No user presets yet. Open an effect and press Save Preset."
				else "No presets match.")
		end
	end

	local disconnect = Store.changed(function()
		refresh()
	end)
	kit:onDestroy(disconnect)
	refresh()

	return {
		destroy = function()
			kit:destroy()
			parts.root:Destroy()
		end,
		show = function()
			parts.root.Visible = true
			refresh() -- project effects may have changed (Rojo / bridge)
		end,
		hide = function()
			parts.root.Visible = false
		end,
	}
end

return Presets
