-- Scripted By 13xBlister Discord Acc:Berqt1
-- Model Tools: Model Cleaner (strip scripts / remotes / GUIs / sounds / prompts from inserted NPCs and props,
-- anchor, decoration collisions, small-part shadows, collision fidelity) and NPC Appearance Transfer
-- (clothes, face, body colours, accessories from model A to model B, keeping B's rig / scripts / prompts).

local Selection = game:GetService("Selection")

local ModelTools = {
	id = "modeltools",
	title = "Model Tools",
	icon = "modeltools",
	order = 13,
	tip = "Clean inserted NPCs / props and copy an NPC's look onto another",
}

function ModelTools.mount(container: Frame, ctx: any)
	local B = ctx.Build
	local Bnw, Util = B.Bnw, B.Util
	local kit = B.ToolKit.new(container, ctx, {
		title = "Model Tools",
		subtitle = "Model Cleaner + Appearance Transfer",
		help = "Model Cleaner: select inserted NPCs / props and press Clean (one undo step). Decoration mode turns collisions, "
			.. "touch and raycasts off (props players should walk through). Appearance Transfer: select the SOURCE model first, "
			.. "then Ctrl+click the TARGET; the target keeps its rig, scripts and prompts.",
	})

	-- Model cleaner ----------------------------------------------------------------------------------
	local o = table.clone(Bnw.CLEAN_DEFAULTS)
	local cBody = kit:section("Model Cleaner")
	kit:selection(cBody)
	kit:toggle(cBody, "Remove scripts", o.scripts, function(v)
		o.scripts = v
	end, "Script, LocalScript, ModuleScript")
	kit:toggle(cBody, "Remove remotes / bindables", o.remotes, function(v)
		o.remotes = v
	end)
	kit:toggle(cBody, "Remove GUIs", o.guis, function(v)
		o.guis = v
	end, "ScreenGui, BillboardGui, SurfaceGui (also NPC name tags)")
	kit:toggle(cBody, "Remove sounds", o.sounds, function(v)
		o.sounds = v
	end)
	kit:toggle(cBody, "Remove prompts / click detectors", o.prompts, function(v)
		o.prompts = v
	end, "ProximityPrompt, ClickDetector, DragDetector, Dialog")
	kit:toggle(cBody, "Anchor parts", o.anchor, function(v)
		o.anchor = v
	end)
	kit:toggle(cBody, "Decoration (no collide / touch / query)", o.decor, function(v)
		o.decor = v
	end, "Off by default: floors and walls must keep their collisions")
	kit:toggle(cBody, "No shadow on small parts", o.shadows, function(v)
		o.shadows = v
	end)
	kit:number(cBody, "Small = under", o.shadowSize, function(v)
		o.shadowSize = v
	end, { min = 0.1, max = 50, step = 0.5, tooltip = "Largest side in studs" })
	kit:dropdown(cBody, "Collision fidelity", { "Keep", "Box", "Hull" }, o.fidelity, function(v)
		o.fidelity = v
	end)
	kit:buttons(cBody, {
		{
			text = "Clean selection",
			style = "primary",
			tooltip = "Strips and fixes everything ticked above in the selected models (Ctrl+Z undoes)",
			onClick = function()
				kit:run("Model Cleaner", function()
					local sel = Selection:Get()
					assert(#sel > 0, "select the models first")
					local s = Util.record("Model Cleaner", Bnw.cleanModels, sel, o)
					return string.format(
						"Removed %d (scripts %d, remotes %d, GUIs %d, sounds %d, prompts %d); %d parts, %d anchored, %d no-shadow, %d fidelity",
						s.removed, s.scripts, s.remotes, s.guis, s.sounds, s.prompts, s.parts, s.anchored, s.shadows, s.fidelity
					)
				end)
			end,
		},
	})

	-- Appearance transfer ----------------------------------------------------------------------------
	local t = table.clone(Bnw.TRANSFER_DEFAULTS)
	local swapped = false
	local aBody = kit:section("NPC Appearance Transfer")
	local pairLabel = kit:text(aBody, "")
	local function pair(): (Instance?, Instance?)
		local models = {}
		for _, inst in Selection:Get() do
			local m = if inst:IsA("Model") then inst else inst:FindFirstAncestorWhichIsA("Model")
			if m and not table.find(models, m) then
				table.insert(models, m)
			end
		end
		local a, b = models[1], models[2]
		if swapped then
			a, b = b, a
		end
		return a, b
	end
	local function refresh()
		local a, b = pair()
		pairLabel.Text = string.format("Source: %s\nTarget: %s", if a then a.Name else "-", if b then b.Name else "- (Ctrl+click a second model)")
	end
	refresh()
	kit:on(ctx.host.selection.changed(function()
		swapped = false
		refresh()
	end))
	kit:toggle(aBody, "Shirt / Pants / ShirtGraphic", t.clothes, function(v)
		t.clothes = v
	end)
	kit:toggle(aBody, "Face decal", t.face, function(v)
		t.face = v
	end, "Classic face decal on the Head (dynamic heads are part of the mesh and are not copied)")
	kit:toggle(aBody, "Body colours", t.bodyColors, function(v)
		t.bodyColors = v
	end, "BodyColors + the colour of each limb part")
	kit:toggle(aBody, "Accessories (hair, hats ...)", t.accessories, function(v)
		t.accessories = v
	end, "Welded to the matching attachments of the target")
	kit:toggle(aBody, "Replace the target's own", t.replace, function(v)
		t.replace = v
	end, "Remove the target's clothes / accessories first")
	kit:buttons(aBody, {
		{
			text = "Swap A / B",
			onClick = function()
				swapped = not swapped
				refresh()
			end,
		},
		{
			text = "Transfer",
			style = "primary",
			tooltip = "Copies the ticked parts of the look from Source to Target (one undo step)",
			onClick = function()
				kit:run("Appearance Transfer", function()
					local a, b = pair()
					assert(a and b, "select two models: source first, then target")
					local s = Util.record("Appearance transfer", Bnw.transferAppearance, a, b, t)
					local msg = string.format("%s -> %s: clothes %d, face %d, accessories %d", a.Name, b.Name, s.clothes, s.face, s.accessories)
					if s.accessoriesLoose > 0 then
						msg ..= string.format(" (%d not welded: no matching attachment / head)", s.accessoriesLoose)
					end
					if #s.notes > 0 then
						msg ..= ". " .. table.concat(s.notes, "; ")
					end
					return msg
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

return ModelTools
