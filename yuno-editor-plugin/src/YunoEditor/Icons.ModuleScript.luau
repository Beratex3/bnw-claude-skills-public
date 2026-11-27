-- Scripted By 13xBlister Discord Acc:Berqt1
-- Line icons of the Yuno Editor (white on transparent, 48x48; tint with ImageColor3).
-- Drawn by assets/ui/plugin/icons/make_icons.py (sources in assets/ui/plugin/icons/), uploaded to Roblox.
--
--   Icons.get(name) -> string        image id ("" for an unknown name)
--   Icons.has(name) -> boolean
--   Icons.glyph(name) -> string      a text fallback for places that cannot show an image
--   Icons.names() -> { string }      every known name (aliases excluded)

local Icons = {}

local IDS: { [string]: string } = {
	effects = "rbxassetid://81522574362240",
	emitters = "rbxassetid://76084991552798",
	textures = "rbxassetid://116950970756231",
	properties = "rbxassetid://120467121481207",
	presets = "rbxassetid://109048445873954",
	meshes = "rbxassetid://97296473251222",
	sounds = "rbxassetid://139071710673783",
	scripts = "rbxassetid://134914749872500",
	settings = "rbxassetid://85037608812004",
	help = "rbxassetid://81201912036597",
	search = "rbxassetid://128619280134200",
	plus = "rbxassetid://89766133338880",
	play = "rbxassetid://78020186302895",
	pause = "rbxassetid://85096311317091",
	stop = "rbxassetid://87348471901233",
	clear = "rbxassetid://74299321002607",
	burst = "rbxassetid://93625729203572",
	more = "rbxassetid://137358585603578",
	folder = "rbxassetid://99670883190075",
	close = "rbxassetid://128185937739271",
	check = "rbxassetid://94300783523869",
	trash = "rbxassetid://79074762438548",
	copy = "rbxassetid://101932600321169",
	reset = "rbxassetid://89560312043547",
	save = "rbxassetid://122079542821156",
	import = "rbxassetid://100579011189170",
	chevron_down = "rbxassetid://122348861357231",
	chevron_right = "rbxassetid://122447544030948",
	image = "rbxassetid://118738695039883",
	link = "rbxassetid://117395547741945",
}

local ALIASES: { [string]: string } = {
	particles = "effects",
	particle = "effects",
	effect = "effects",
	emitter = "emitters",
	texture = "textures",
	duplicate = "copy",
	delete = "trash",
	remove = "trash",
	apply = "check",
	x = "close",
	menu = "more",
	bridge = "link",
	new = "plus",
	add = "plus",
	undo = "reset",
	mesh = "meshes",
	sound = "sounds",
	script = "scripts",
	preset = "presets",
}

local GLYPHS: { [string]: string } = {
	plus = "+",
	close = "×",
	check = "✓",
	more = "…",
	play = "▶",
	pause = "Ⅱ",
	stop = "■",
	chevron_down = "▾",
	chevron_right = "▸",
	search = "⌕",
	help = "?",
	-- builder tool badges (sidebar)
	building = "BT",
	brush = "Br",
	gapfill = "GF",
	resizealign = "RA",
	stairs = "St",
	redupe = "RD",
	easytexture = "Tx",
	water = "Wa",
	archimedes = "Ar",
	details = "Dt",
	security = "Sc",
	modeltools = "MT",
	paving = "Pv",
	audit = "Au",
	migration = "Mg",
}

local function resolve(name: string?): string
	if not name then
		return ""
	end
	return ALIASES[name] or name
end

function Icons.get(name: string?): string
	return IDS[resolve(name)] or ""
end

function Icons.has(name: string?): boolean
	return IDS[resolve(name)] ~= nil
end

function Icons.glyph(name: string?): string
	local key = resolve(name)
	return GLYPHS[key] or string.upper(string.sub(key, 1, 1))
end

function Icons.names(): { string }
	local list = {}
	for key in IDS do
		table.insert(list, key)
	end
	table.sort(list)
	return list
end

return Icons
