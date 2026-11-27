-- Scripted By 13xBlister Discord Acc:Berqt1
-- Design tokens of the Yuno Editor (reference: assets/reference/mockups/particle_editor_reference.png).
-- Near-black / charcoal surfaces, subtle gray borders, indigo accent, white + muted gray text.
-- Every component reads from here; sections should too instead of hard-coding colours.

local Theme = {}

local function hex(value: string): Color3
	return Color3.fromHex(value)
end

Theme.color = {
	bg = hex("#0E0F13"), -- window / sidebar
	content = hex("#121318"), -- content area behind the cards
	surface = hex("#17181E"), -- cards, panels, sections
	surface2 = hex("#1D1E25"), -- inputs, chips, secondary buttons
	surface3 = hex("#25262F"), -- hover of surface2
	preview = hex("#0A0A0D"), -- image preview well inside cards
	border = hex("#2A2B34"),
	borderStrong = hex("#3A3B46"),
	track = hex("#2C2D37"), -- slider tracks, switch off

	accent = hex("#6E5BFF"),
	accentHover = hex("#8170FF"),
	accentPress = hex("#5A47E6"),
	accentSoft = hex("#2A2552"), -- tinted background (hover of ghost items, selected rows)
	accentText = hex("#B9AFFF"),

	text = hex("#F2F2F6"),
	textDim = hex("#A3A4B0"),
	textMuted = hex("#6C6D7A"),
	onAccent = hex("#FFFFFF"),

	success = hex("#3DDC84"),
	warning = hex("#F5B544"),
	danger = hex("#FF5A6A"),
	dangerSoft = hex("#3A1C22"),
	info = hex("#6E9BFF"),

	backdrop = hex("#000000"),
}

Theme.font = {
	regular = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Regular),
	medium = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium),
	semibold = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.SemiBold),
	bold = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold),
	mono = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Regular),
}

Theme.textSize = {
	tiny = 11,
	small = 12,
	body = 13,
	label = 14,
	title = 15,
	heading = 19,
	brand = 17,
}

Theme.radius = {
	sm = UDim.new(0, 4),
	md = UDim.new(0, 6),
	lg = UDim.new(0, 8),
	xl = UDim.new(0, 10),
	pill = UDim.new(1, 0),
}

Theme.size = {
	gap = 8,
	pad = 12,
	padSmall = 8,
	row = 28, -- control row height
	button = 28,
	buttonSmall = 24,
	buttonLarge = 32,
	icon = 16,
	iconSmall = 14,
	sidebar = 150,
	sidebarNarrow = 52,
	navItem = 34,
	narrowBreakpoint = 520, -- widget width under which the sidebar collapses to icons
	cardTitle = 28, -- title strip under a card image
	labelWidth = 96, -- label column of SliderRow / NumberField / Dropdown rows
	valueWidth = 56,
}

-- Grid minimum cell width multiplier per "cardSize" setting.
Theme.cardScale = {
	small = 0.8,
	medium = 1,
	large = 1.3,
}

Theme.motion = {
	fast = 0.12,
	normal = 0.2,
	slow = 0.32,
	style = Enum.EasingStyle.Quint,
	direction = Enum.EasingDirection.Out,
	stagger = 0.025, -- per item delay in grid / list stagger
	staggerMax = 0.35, -- longest stagger delay
	pageOffset = 12, -- px the incoming page slides
}

Theme.z = {
	content = 1,
	sidebarHighlight = 2,
	sidebarItems = 3,
	overlay = 50,
	popup = 60,
	modal = 80,
	toast = 90,
	tooltip = 100,
}

return Theme
