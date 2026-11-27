-- Scripted By 13xBlister Discord Acc:Berqt1
-- Help section: a short guide to every tool, the keys, the Claude / command bar API and where the docs live.

local Help = {
	id = "help",
	title = "Help",
	icon = "help",
	order = 101,
}

local GUIDE = {
	{
		title = "Builder tools",
		lines = {
			"Building - Move / Resize / Rotate handles (Z X C, V hides), nudge, paint, material, surfaces, weld, group, insert.",
			"Brush - add models as brushes, then paint them on surfaces; E erases, [ ] change the radius.",
			"Gap Fill - click one edge, then another: the gap is filled with a part or wedges.",
			"Resize Align - click the face to move, then the face to reach.",
			"Stairs - straight or spiral stairs from settings, two clicked points or two selected parts.",
			"ReDupe - repeat the selection in a line / curve, circle or grid.",
			"Texture - tiled textures (brick, wood, tiles ...) or material variants on the selection.",
			"Water - turn part shapes into terrain water (or any terrain material).",
			"Archimedes - arcs and rings by copying a part around its edge.",
			"Details - click to place detail models from ServerStorage.YunoDetails (R rotates, T random, 1-9 pick).",
		},
	},
	{
		title = "BNW tools",
		lines = {
			"Security - scan the selection / place for backdoors (require(<id>), loadstring, getfenv, InsertService, hidden scripts, fake Studio GUIs); delete flagged; stamp the signature line.",
			"Model Tools - Model Cleaner for inserted NPCs / props; NPC Appearance Transfer (select source, then target).",
			"Paving - BNW_SidewalkPaver material, match top / thickness to a reference part, snap flush to a face.",
			"Place Audit - counts per service, empty / backup folders, loose, duplicate and fallen parts with one-click fixes.",
			"Migration - asset id inventory, id map apply (dry run first), GameIds / MenuConfig check for the group move (MOVE_DAY.md).",
		},
	},
	{
		title = "Particles",
		lines = {
			"Particles opens the particle / VFX editor; the tabs on top switch between Particle Editor, Emitters, Textures, Properties, Presets, Meshes, Sounds and Scripts.",
			"Bridge: python tools/vfx_bridge.py in the project folder saves effects to src/shared/VFX.",
		},
	},
	{
		title = "Keys",
		lines = {
			"Ctrl+Z / Ctrl+Y - every Yuno Editor action is one undo step.",
			"Esc - stops the viewport tool (Brush, Gap Fill, Resize Align, Stairs points, Details).",
			"File > Customize Shortcuts > \"Yuno Editor: ...\" - bind a key to open any tool.",
			"Narrow the panel under 520 px to collapse the sidebar to icons.",
		},
	},
	{
		title = "API (command bar / Claude)",
		mono = true,
		lines = {
			"local Y = require(game:GetService(\"CoreGui\"):WaitForChild(\"YunoEditor\"))",
			"print(Y.help())   -- every function with its options",
			"Y.stairs({ from = Vector3.new(0, 0, 0), to = Vector3.new(0, 10, 15), railing = true })",
			"Y.redupe(nil, { mode = \"circular\", count = 11 })   -- nil = the current selection",
		},
	},
}

function Help.mount(container: Frame, ctx: any)
	local Ui, Theme = ctx.Ui, ctx.Theme
	local C, T = Theme.color, Theme.textSize

	local scroll = Ui.Scroll(container, { gap = 12 })
	Ui.Header(scroll, { title = "Help", subtitle = "How to use the Yuno Editor", layoutOrder = 1 })

	for index, block in GUIDE do
		local _, body = Ui.Section(scroll, { title = block.title, collapsed = index > 1, layoutOrder = index + 1 })
		for line, value in block.lines do
			Ui.Label(body, {
				text = value,
				wrap = true,
				size = if block.mono then T.small else T.body,
				color = C.textDim,
				font = if block.mono then Theme.font.mono else Theme.font.regular,
				layoutOrder = line,
			})
		end
	end

	local _, docsBody = Ui.Section(scroll, { title = "Documentation", layoutOrder = #GUIDE + 2 })
	Ui.Label(docsBody, {
		text = "The full guide and API reference (select the path to copy it):",
		wrap = true,
		size = T.small,
		color = C.textDim,
		font = Theme.font.regular,
		layoutOrder = 1,
	})
	local _, docs = Ui.TextField(docsBody, { value = "plugin/YunoEditor/docs/YUNO_EDITOR.md", mono = true, layoutOrder = 2 })
	docs.box.TextEditable = false
	local _, vfx = Ui.TextField(docsBody, { value = "docs/VFX_EDITOR.md", mono = true, layoutOrder = 3 })
	vfx.box.TextEditable = false

	local _, aboutBody = Ui.Section(scroll, { title = "About", layoutOrder = #GUIDE + 4 })
	Ui.Label(aboutBody, {
		text = "Yuno Editor by 13xBlister (Discord: Berqt1)",
		wrap = true,
		color = C.accentText,
		font = Theme.font.medium,
		layoutOrder = 1,
	})

	local buttons = Ui.Stack(scroll, { horizontal = true, layoutOrder = #GUIDE + 3, height = Theme.size.button })
	Ui.Button(buttons, {
		text = "Building Tools",
		style = "secondary",
		layoutOrder = 1,
		onClick = function()
			ctx.open("building")
		end,
	})
	Ui.Button(buttons, {
		text = "Particles",
		icon = "effects",
		style = "ghost",
		layoutOrder = 2,
		onClick = function()
			ctx.open("particles")
		end,
	})

	return {
		destroy = function() end,
	}
end

return Help
