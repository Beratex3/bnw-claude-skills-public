-- Scripted By 13xBlister Discord Acc:Berqt1
-- Shell of the Yuno Editor: brand header, sidebar, content area and the section router.
--
--   App.mount(container: GuiObject | LayerCollector, host: Host) -> { destroy: () -> (), open: (id) -> () }
--   App.loadSettings(host)       copies the plugin settings (with defaults) into State; init calls it at load
--   App.testHost() -> Host       in-memory host (plugin = nil) for mounting into a ScreenGui test harness
--   App.SETTINGS                 setting keys and defaults (mirrored into State under the same key):
--        bridgePort = 34873, liveSync = true, reduceMotion = false,
--        cardSize = "medium" ("small" | "medium" | "large"), previewSpot = "camera" ("camera" | "selection")
--
-- Sections are the ModuleScripts in Sections/ (see docs/YUNO_ARCHITECTURE.md). Each one is mounted the
-- first time it is opened and then kept (hidden pages get hide(), shown again get show()). A missing,
-- broken or erroring section shows a placeholder page instead of breaking the editor.
-- ctx = { host, State, Ui, Theme, Anim, Icons, Core = { Bridge, Preview, EffectModel, PropertySchema,
--         TextureCatalog, PresetStore }, open(sectionId), settings = { get(key), set(key, value) }, toast(text, kind) }

local root = script.Parent

local Theme = require(root:WaitForChild("Theme"))
local Anim = require(root:WaitForChild("Anim"))
local Icons = require(root:WaitForChild("Icons"))
local Ui = require(root:WaitForChild("Ui"))
local State = require(root:WaitForChild("Core"):WaitForChild("State"))

local C, F, T, S, R, Z = Theme.color, Theme.font, Theme.textSize, Theme.size, Theme.radius, Theme.z
local new = Ui.new

local App = {}

local PFP = "rbxassetid://79162995741649"

App.SETTINGS = {
	bridgePort = 34873,
	liveSync = true,
	reduceMotion = false,
	cardSize = "medium",
	previewSpot = "camera",
}

-- Sidebar entries in order; a section module may override title / icon / order / id.
local KNOWN = {
	{ module = "Building", id = "building", title = "Building", icon = "building", order = 1 },
	{ module = "Brush", id = "brush", title = "Brush", icon = "brush", order = 2 },
	{ module = "GapFill", id = "gapfill", title = "Gap Fill", icon = "gapfill", order = 3 },
	{ module = "ResizeAlign", id = "resizealign", title = "Resize Align", icon = "resizealign", order = 4 },
	{ module = "Stairs", id = "stairs", title = "Stairs", icon = "stairs", order = 5 },
	{ module = "ReDupe", id = "redupe", title = "ReDupe", icon = "redupe", order = 6 },
	{ module = "EasyTexture", id = "easytexture", title = "Texture", icon = "easytexture", order = 7 },
	{ module = "Water", id = "water", title = "Water", icon = "water", order = 8 },
	{ module = "Archimedes", id = "archimedes", title = "Archimedes", icon = "archimedes", order = 9 },
	{ module = "Details", id = "details", title = "Details", icon = "details", order = 10 },
	-- BNW tools (Core/Build/Bnw)
	{ module = "Security", id = "security", title = "Security", icon = "security", order = 12 },
	{ module = "ModelTools", id = "modeltools", title = "Model Tools", icon = "modeltools", order = 13 },
	{ module = "Paving", id = "paving", title = "Paving", icon = "paving", order = 14 },
	{ module = "Audit", id = "audit", title = "Place Audit", icon = "audit", order = 15 },
	{ module = "Migration", id = "migration", title = "Migration", icon = "migration", order = 16 },
	-- the particle editor's own pages live under one "Particles" sidebar entry (tab strip on top)
	{ module = "ParticleEditor", id = "particles", title = "Particle Editor", icon = "effects", order = 20, group = "particles" },
	{ module = "Emitters", id = "emitters", title = "Emitters", icon = "emitters", order = 21, group = "particles" },
	{ module = "Textures", id = "textures", title = "Textures", icon = "textures", order = 22, group = "particles" },
	{ module = "Properties", id = "properties", title = "Properties", icon = "properties", order = 23, group = "particles" },
	{ module = "Presets", id = "presets", title = "Presets", icon = "presets", order = 24, group = "particles" },
	{ module = "Meshes", id = "meshes", title = "Meshes", icon = "meshes", order = 25, group = "particles" },
	{ module = "Sounds", id = "sounds", title = "Sounds", icon = "sounds", order = 26, group = "particles" },
	{ module = "Scripts", id = "scripts", title = "Scripts", icon = "scripts", order = 27, group = "particles" },
	{ module = "Settings", id = "settings", title = "Settings", icon = "settings", order = 100, bottom = true },
	{ module = "Help", id = "help", title = "Help", icon = "help", order = 101, bottom = true },
}

-- sidebar groups: one button that opens the group's last page and shows a tab strip of its pages
local GROUPS = {
	particles = { title = "Particles", icon = "effects", order = 11, first = "particles" },
}

local CORE_MODULES = { "Bridge", "Preview", "EffectModel", "PropertySchema", "TextureCatalog", "PresetStore" }
local BUILD_MODULES = { "Util", "Ops", "Generators", "Scatter", "Runtime", "Api", "Catalog", "ToolKit", "Bnw" }

local buildCache: { [string]: any }? = nil
function App.loadBuild(): { [string]: any }
	if buildCache then
		return buildCache
	end
	local build = {}
	local folder = root:FindFirstChild("Core") and root.Core:FindFirstChild("Build")
	for _, name in BUILD_MODULES do
		local module = folder and folder:FindFirstChild(name)
		if module and module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			if ok then
				build[name] = result
			else
				warn("[Yuno Editor] Build." .. name .. " failed to load: " .. tostring(result))
			end
		end
	end
	buildCache = build
	return build
end

function App.loadSettings(host: any)
	for key, default in App.SETTINGS do
		local ok, value = pcall(host.getSetting, key)
		if not ok or value == nil or typeof(value) ~= typeof(default) then
			value = default
		end
		State.set(key, value)
	end
	Anim.setReduced(State.get("reduceMotion") == true)
end

function App.testHost(): any
	local memory = {}
	return {
		plugin = nil,
		widget = nil,
		getSetting = function(key: string)
			return memory[key]
		end,
		setSetting = function(key: string, value: any)
			memory[key] = value
		end,
		history = {
			record = function(_name: string, fn: () -> ())
				local ok, err = pcall(fn)
				if not ok then
					warn("[Yuno] " .. tostring(err))
				end
				return ok, err
			end,
		},
		selection = {
			get = function()
				return State.get("selection") or {}
			end,
			set = function(list: { Instance })
				State.set("selection", list)
			end,
			changed = function(fn: () -> ())
				return State.changed("selection", function()
					fn()
				end)
			end,
		},
	}
end

local coreCache: { [string]: any }? = nil
local function loadCore(): { [string]: any }
	if coreCache then
		return coreCache
	end
	local core = {}
	local folder = root:FindFirstChild("Core")
	for _, name in CORE_MODULES do
		local module = folder and folder:FindFirstChild(name)
		if module and module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			if ok then
				core[name] = result
			else
				warn("[Yuno] Core." .. name .. " failed to load: " .. tostring(result))
			end
		end
	end
	coreCache = core
	return core
end

type Entry = {
	module: string,
	id: string,
	alias: string?,
	title: string,
	icon: string,
	order: number,
	bottom: boolean?,
	group: string?,
	def: any,
	problem: string?,
	tip: string?,
	page: Frame?,
	handle: any,
	button: TextButton?,
}

local function loadSections(): { Entry }
	local folder = root:FindFirstChild("Sections")
	local entries: { Entry } = {}
	local seen = {}
	local function fromModule(base: { [string]: any }, module: Instance?)
		local entry: Entry = table.clone(base) :: any
		entry.alias = base.id
		if not module or not module:IsA("ModuleScript") then
			entry.problem = "missing"
		else
			local ok, def = pcall(require, module)
			if not ok then
				entry.problem = tostring(def)
			elseif type(def) ~= "table" or type(def.mount) ~= "function" then
				entry.problem = "the module does not return a section ({ id, title, icon, order, mount })"
			else
				entry.def = def
				entry.tip = if type(def.tip) == "string" then def.tip else nil
				entry.id = if type(def.id) == "string" then def.id else entry.id
				entry.title = if type(def.title) == "string" then def.title else entry.title
				entry.icon = if type(def.icon) == "string" and Icons.has(def.icon) then def.icon else entry.icon
				if not entry.bottom and not entry.group and type(def.order) == "number" then
					entry.order = def.order
				end
			end
		end
		table.insert(entries, entry)
	end
	for _, known in KNOWN do
		seen[known.module] = true
		fromModule(known, folder and folder:FindFirstChild(known.module))
	end
	-- extra sections dropped into the folder
	if folder then
		for _, module in folder:GetChildren() do
			if module:IsA("ModuleScript") and not seen[module.Name] then
				fromModule({ module = module.Name, id = string.lower(module.Name), title = module.Name, icon = "effects", order = 50 }, module)
			end
		end
	end
	table.sort(entries, function(a, b)
		return a.order < b.order
	end)
	return entries
end

function App.mount(container: Instance, host: any)
	local connections: { RBXScriptConnection } = {}
	local unsubscribe: { () -> () } = {}
	local destroyed = false

	App.loadSettings(host)
	if host.widget == nil then
		State.set("widgetOpen", true)
	end

	local layer = if container:IsA("LayerCollector") then container else container:FindFirstAncestorWhichIsA("LayerCollector")
	if layer then
		(layer :: LayerCollector).ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	end

	local rootFrame = new("Frame", {
		Name = "YunoApp",
		BackgroundColor3 = C.bg,
		Size = UDim2.fromScale(1, 1),
		ClipsDescendants = true,
		Parent = container,
	})
	local overlay = new("Frame", {
		Name = "Overlay",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = Z.overlay,
		Parent = rootFrame,
	})
	Ui.setOverlay(overlay)

	-- Sidebar -----------------------------------------------------------------------------------

	local sidebar = new("Frame", {
		Name = "Sidebar",
		BackgroundColor3 = C.bg,
		Size = UDim2.new(0, S.sidebar, 1, 0),
		ClipsDescendants = true,
		ZIndex = 2,
		Parent = rootFrame,
	})
	new("Frame", {
		Name = "Edge",
		BackgroundColor3 = C.border,
		BackgroundTransparency = 0.4,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 1, 1, 0),
		ZIndex = 5,
		Parent = sidebar,
	})

	local brand = new("Frame", {
		Name = "Brand",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 60),
		ZIndex = 3,
		Parent = sidebar,
	})
	local pfp = new("ImageLabel", {
		Name = "Picture",
		BackgroundColor3 = C.surface2,
		Image = PFP,
		ScaleType = Enum.ScaleType.Crop,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(32, 32),
		Parent = brand,
	})
	Ui.corner(pfp, R.pill)
	Ui.stroke(pfp, C.accent, 1.5, 0.35)
	local statusDot = new("Frame", {
		Name = "BridgeStatus",
		BackgroundColor3 = C.textMuted,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 1, 1, 1),
		Size = UDim2.fromOffset(10, 10),
		ZIndex = 2,
		Parent = pfp,
	})
	Ui.corner(statusDot, R.pill)
	Ui.stroke(statusDot, C.bg, 2)
	Ui.tooltip(pfp, "Bridge: not checked yet")
	local brandText = new("Frame", {
		Name = "Text",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(50, 0),
		Size = UDim2.new(1, -54, 1, 0),
		Parent = brand,
	})
	local brandTitle = Ui.Label(brandText, { text = "Yuno", font = F.bold, size = T.brand })
	brandTitle.Position = UDim2.fromOffset(0, 12)
	local brandSub = Ui.Label(brandText, { text = "Editor", font = F.regular, size = T.small, color = C.textDim })
	brandSub.Position = UDim2.fromOffset(0, 32)

	local highlight = new("Frame", {
		Name = "Highlight",
		BackgroundColor3 = C.accent,
		Size = UDim2.fromOffset(0, S.navItem),
		Visible = false,
		ZIndex = Z.sidebarHighlight,
		Parent = sidebar,
	})
	Ui.corner(highlight, R.md)

	local topList = new("ScrollingFrame", {
		Name = "Nav",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 66),
		Size = UDim2.new(1, 0, 1, -66 - (S.navItem + 2) * 2 - 18),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = C.borderStrong,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		ZIndex = Z.sidebarItems,
		Parent = sidebar,
	})
	Ui.padding(topList, 0, 8, 0, 8)
	new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder, Parent = topList })
	local bottomList = new("Frame", {
		Name = "NavBottom",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -10),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = Z.sidebarItems,
		Parent = sidebar,
	})
	Ui.padding(bottomList, 0, 8, 0, 8)
	new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder, Parent = bottomList })

	-- Content -----------------------------------------------------------------------------------

	local content = new("Frame", {
		Name = "Content",
		BackgroundColor3 = C.content,
		Position = UDim2.fromOffset(S.sidebar, 0),
		Size = UDim2.new(1, -S.sidebar, 1, 0),
		ClipsDescendants = true,
		ZIndex = 1,
		Parent = rootFrame,
	})
	-- tab strip of a sidebar group (Particles) and the page holder under it
	local TAB_H = 34
	local tabBar = new("ScrollingFrame", {
		Name = "Tabs",
		BackgroundColor3 = C.bg,
		Size = UDim2.new(1, 0, 0, TAB_H),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = C.borderStrong,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		Visible = false,
		ZIndex = 3,
		Parent = content,
	})
	Ui.padding(tabBar, 5, 8, 5, 8)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 4),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = tabBar,
	})
	local pages = new("Frame", {
		Name = "Pages",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ClipsDescendants = true,
		Parent = content,
	})

	-- Context -----------------------------------------------------------------------------------

	local entries = loadSections()
	local current: Entry? = nil
	local groupButtons: { [string]: any } = {} -- group id -> pseudo entry { id, title, icon, button, isGroup }
	local lastInGroup: { [string]: string } = {}
	local tabButtons: { [string]: TextButton } = {}
	local currentGroup: string? = nil
	local narrow = false
	local ctx: { [string]: any } = {}

	local function find(id: any): Entry?
		if type(id) ~= "string" then
			return nil
		end
		local lower = string.lower(id)
		for _, entry in entries do
			if entry.id == id or entry.alias == id or string.lower(entry.module) == lower then
				return entry
			end
		end
		return nil
	end

	local function moveHighlight(instant: boolean?)
		local entry: any = current
		if entry and entry.group and groupButtons[entry.group] then
			entry = groupButtons[entry.group]
		end
		local button = entry and entry.button
		if not button or not button.Parent then
			highlight.Visible = false
			return
		end
		local position = button.AbsolutePosition - sidebar.AbsolutePosition
		local goal = {
			Position = UDim2.fromOffset(position.X, position.Y),
			Size = UDim2.fromOffset(button.AbsoluteSize.X, button.AbsoluteSize.Y),
		}
		if instant or not highlight.Visible then
			highlight.Visible = true
			highlight.Position = goal.Position
			highlight.Size = goal.Size
		else
			Anim.tween(highlight, goal, Theme.motion.normal)
		end
	end

	local function navItems(): { any }
		local items: { any } = table.clone(entries)
		for _, g in groupButtons do
			table.insert(items, g)
		end
		return items
	end

	local function isSelected(entry: any): boolean
		if entry.isGroup then
			return current ~= nil and current.group == entry.groupId
		end
		return entry == current
	end

	local function refreshNav()
		for _, entry in navItems() do
			local button = entry.button
			if button then
				local selected = isSelected(entry)
				local label = button:FindFirstChild("Text") :: TextLabel
				local image = button:FindFirstChild("Icon") :: ImageLabel
				local color = if selected then C.onAccent else C.textDim
				Anim.tween(label, { TextColor3 = color, TextTransparency = if narrow then 1 else 0 }, Theme.motion.normal)
				Anim.tween(image, { ImageColor3 = color }, Theme.motion.normal)
				local glyph = image:FindFirstChild("Glyph")
				if glyph then
					Anim.tween(glyph, { TextColor3 = color }, Theme.motion.normal)
				end
				if selected then
					Anim.tween(button, { BackgroundTransparency = 1 }, Theme.motion.fast)
				end
			end
		end
	end

	local function placeholder(entry: Entry, message: string, detail: string?, retry: (() -> ())?)
		local page = entry.page :: Frame
		page:ClearAllChildren()
		local scroll = Ui.Scroll(page, { gap = 12 })
		Ui.Header(scroll, { title = entry.title, layoutOrder = 1 })
		Ui.Empty(scroll, message, {
			icon = entry.icon,
			layoutOrder = 2,
			action = if retry then { text = "Try again", icon = "reset", style = "secondary", onClick = retry } else nil,
		})
		if detail then
			local label = Ui.Label(scroll, { text = detail, wrap = true, size = T.small, color = C.textMuted, font = F.mono, layoutOrder = 3 })
			label.TextXAlignment = Enum.TextXAlignment.Center
		end
	end

	local function mountEntry(entry: Entry)
		local page = entry.page :: Frame
		if not entry.def then
			if entry.problem == "missing" then
				placeholder(entry, entry.title .. " is not part of this build yet.")
			else
				placeholder(entry, entry.title .. " could not be loaded.", entry.problem)
			end
			return
		end
		local ok, handle = pcall(entry.def.mount, page, ctx)
		if ok then
			entry.handle = if type(handle) == "table" then handle else {}
		else
			warn("[Yuno] section " .. entry.id .. " failed to open: " .. tostring(handle))
			entry.handle = nil
			placeholder(entry, entry.title .. " ran into an error while opening.", tostring(handle), function()
				page:ClearAllChildren()
				mountEntry(entry)
				Anim.pageIn(page, C.content)
			end)
		end
	end

	local function call(entry: Entry, method: string)
		local handle = entry.handle
		if handle and type(handle[method]) == "function" then
			local ok, err = pcall(handle[method])
			if not ok then
				warn("[Yuno] " .. entry.id .. "." .. method .. ": " .. tostring(err))
			end
		end
	end

	local function open(id: any)
		if destroyed then
			return
		end
		if type(id) == "string" then
			local gid = string.match(id, "^group:(.+)$") or (if id == "Particles" then "particles" else nil)
			if gid and GROUPS[gid] then
				id = lastInGroup[gid] or GROUPS[gid].first
			end
		end
		local entry = find(id)
		if not entry then
			warn("[Yuno] unknown section " .. tostring(id))
			return
		end
		if entry == current then
			return
		end
		Ui.closePopups()
		local previous = current
		current = entry
		if previous and previous.page then
			previous.page.Visible = false
			call(previous, "hide")
		end
		if not entry.page then
			entry.page = new("Frame", {
				Name = "Page_" .. entry.id,
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				Parent = pages,
			})
			mountEntry(entry)
		else
			(entry.page :: Frame).Visible = true
			call(entry, "show")
		end
		-- group tab strip
		local group = entry.group
		if group then
			lastInGroup[group] = entry.id
		end
		if group ~= currentGroup then
			currentGroup = group
			tabBar.Visible = group ~= nil
			pages.Position = UDim2.fromOffset(0, if group then TAB_H else 0)
			pages.Size = UDim2.new(1, 0, 1, if group then -TAB_H else 0)
		end
		for tabId, tab in tabButtons do
			local on = tabId == entry.id
			Anim.tween(tab, { BackgroundTransparency = if on then 0 else 1 }, Theme.motion.fast)
			local label = tab:FindFirstChild("Text") :: TextLabel?
			if label then
				Anim.tween(label, { TextColor3 = if on then C.onAccent else C.textDim }, Theme.motion.fast)
			end
		end
		Anim.pageIn(entry.page :: Frame, C.content)
		moveHighlight()
		refreshNav()
		State.set("section", entry.id)
		pcall(host.setSetting, "lastSection", entry.id)
	end

	ctx.host = host
	ctx.State = State
	ctx.Ui = Ui
	ctx.Theme = Theme
	ctx.Anim = Anim
	ctx.Icons = Icons
	ctx.Core = loadCore()
	ctx.Build = App.loadBuild()
	ctx.open = open
	ctx.toast = Ui.Toast
	ctx.settings = {
		get = function(key: string): any
			local value = State.get(key)
			if value == nil then
				return App.SETTINGS[key]
			end
			return value
		end,
		set = function(key: string, value: any)
			pcall(host.setSetting, key, value)
			State.set(key, value)
		end,
	}

	-- Nav buttons -------------------------------------------------------------------------------

	local function navButton(entry: any, parent: Instance, order: number)
		local button = new("TextButton", {
			Name = "Nav_" .. entry.id,
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = C.surface2,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, S.navItem),
			LayoutOrder = order,
			Parent = parent,
		})
		Ui.corner(button, R.md)
		local iconImage = new("ImageLabel", {
			Name = "Icon",
			BackgroundTransparency = 1,
			Image = Icons.get(entry.icon),
			ImageColor3 = C.textDim,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 9, 0.5, 0),
			Size = UDim2.fromOffset(18, 18),
			Parent = button,
		})
		if not Icons.has(entry.icon) then
			-- builder tools draw a short glyph instead of an uploaded image
			local glyph = new("TextLabel", {
				Name = "Glyph",
				BackgroundColor3 = C.surface2,
				BackgroundTransparency = 0.2,
				Text = Icons.glyph(entry.icon),
				FontFace = F.bold,
				TextSize = 10,
				TextColor3 = C.textDim,
				Size = UDim2.fromScale(1, 1),
				Parent = iconImage,
			})
			Ui.corner(glyph, R.sm)
		end
		new("TextLabel", {
			Name = "Text",
			BackgroundTransparency = 1,
			Text = entry.title,
			FontFace = F.medium,
			TextSize = T.label,
			TextColor3 = C.textDim,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Position = UDim2.fromOffset(36, 0),
			Size = UDim2.new(1, -40, 1, 0),
			Parent = button,
		})
		Ui.tooltip(button)
		Anim.bindHover(button, function(on)
			if not isSelected(entry) then
				Anim.tween(button, { BackgroundTransparency = if on then 0 else 1 }, Theme.motion.fast)
			end
		end)
		Anim.press(button, 0.96)
		button.Activated:Connect(function()
			open(if entry.isGroup then "group:" .. entry.groupId else entry.id)
		end)
		local function follow()
			if isSelected(entry) then
				moveHighlight(true)
			end
		end
		table.insert(connections, button:GetPropertyChangedSignal("AbsolutePosition"):Connect(follow))
		table.insert(connections, button:GetPropertyChangedSignal("AbsoluteSize"):Connect(follow))
		entry.button = button
	end
	local topOrder, bottomOrder = 0, 0
	local placedGroups = {}
	local tabOrder = 0
	for _, entry in entries do
		if entry.bottom then
			bottomOrder += 1
			navButton(entry, bottomList, bottomOrder)
		elseif entry.group then
			local gid = entry.group
			local g = GROUPS[gid]
			if g and not placedGroups[gid] then
				placedGroups[gid] = true
				local pseudo = { id = "group:" .. gid, groupId = gid, isGroup = true, title = g.title, icon = g.icon, tip = "Particle / VFX editor (effects, emitters, presets ...)" }
				groupButtons[gid] = pseudo
				navButton(pseudo, topList, g.order)
			end
			-- tab in the group strip
			tabOrder += 1
			local tab = new("TextButton", {
				Name = "Tab_" .. entry.id,
				Text = "",
				AutoButtonColor = false,
				BackgroundColor3 = C.accent,
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(0, 24),
				AutomaticSize = Enum.AutomaticSize.X,
				LayoutOrder = tabOrder,
				Parent = tabBar,
			})
			Ui.corner(tab, R.md)
			Ui.padding(tab, 0, 10, 0, 10)
			new("TextLabel", {
				Name = "Text",
				BackgroundTransparency = 1,
				Text = entry.title,
				FontFace = F.medium,
				TextSize = T.small,
				TextColor3 = C.textDim,
				Size = UDim2.fromScale(0, 1),
				AutomaticSize = Enum.AutomaticSize.X,
				Parent = tab,
			})
			tab.Activated:Connect(function()
				open(entry.id)
			end)
			tabButtons[entry.id] = tab
		else
			topOrder += 1
			navButton(entry, topList, entry.order)
		end
	end

	-- Responsive --------------------------------------------------------------------------------

	local function applyWidth(instant: boolean?)
		local width = if narrow then S.sidebarNarrow else S.sidebar
		local time = if instant then 0 else Theme.motion.normal
		Anim.tween(sidebar, { Size = UDim2.new(0, width, 1, 0) }, time)
		Anim.tween(content, { Position = UDim2.fromOffset(width, 0), Size = UDim2.new(1, -width, 1, 0) }, time)
		Anim.tween(brandTitle, { TextTransparency = if narrow then 1 else 0 }, time)
		Anim.tween(brandSub, { TextTransparency = if narrow then 1 else 0 }, time)
		for _, entry in navItems() do
			if entry.button then
				entry.button:SetAttribute("Tooltip", if narrow then entry.title else (entry.tip or ""))
			end
		end
		refreshNav()
	end
	local function measure()
		local width = rootFrame.AbsoluteSize.X
		if width <= 0 then
			return
		end
		local isNarrow = width < S.narrowBreakpoint
		if isNarrow ~= narrow then
			narrow = isNarrow
			State.set("narrow", narrow)
			applyWidth()
		end
	end
	table.insert(connections, rootFrame:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure))
	narrow = rootFrame.AbsoluteSize.X > 0 and rootFrame.AbsoluteSize.X < S.narrowBreakpoint
	State.set("narrow", narrow)
	applyWidth(true)

	-- Bridge status -----------------------------------------------------------------------------

	local function showStatus(status: string?)
		local color = if status == "online" then C.success elseif status == "offline" then C.danger else C.textMuted
		Anim.tween(statusDot, { BackgroundColor3 = color }, Theme.motion.normal)
		pfp:SetAttribute(
			"Tooltip",
			if status == "online"
				then "Bridge online"
				elseif status == "offline" then "Bridge offline: run  python tools/vfx_bridge.py"
				else "Bridge: not checked yet"
		)
	end
	showStatus(State.get("bridgeStatus"))
	table.insert(unsubscribe, State.changed("bridgeStatus", showStatus))

	-- State links -------------------------------------------------------------------------------

	table.insert(
		unsubscribe,
		State.changed("reduceMotion", function(value)
			Anim.setReduced(value == true)
		end)
	)
	table.insert(
		unsubscribe,
		State.changed("section", function(value)
			if not destroyed and (not current or (value ~= current.id and value ~= current.alias)) then
				open(value)
			end
		end)
	)
	table.insert(
		unsubscribe,
		State.changed("bridgePort", function(value)
			local bridge = ctx.Core.Bridge
			if bridge and type(value) == "number" then
				bridge.setPort(value)
			end
		end)
	)

	-- First page --------------------------------------------------------------------------------

	local okLast, last = pcall(host.getSetting, "lastSection")
	local first = State.get("section") or (if okLast then last else nil) or "building"
	if not find(first) then
		first = entries[1] and entries[1].id
	end
	task.defer(function()
		if not destroyed and not current then
			open(first)
		end
	end)

	return {
		open = open,
		destroy = function()
			if destroyed then
				return
			end
			destroyed = true
			for _, fn in unsubscribe do
				fn()
			end
			for _, connection in connections do
				connection:Disconnect()
			end
			local runtime = ctx.Build and ctx.Build.Runtime
			if runtime then
				pcall(runtime.deactivate)
			end
			for _, entry in entries do
				if entry.handle then
					call(entry, "destroy")
				end
			end
			-- the preview stage (Workspace.YunoPreview) goes too, whichever section put an effect on it
			local preview = ctx.Core and ctx.Core.Preview
			if preview and preview.destroy then
				pcall(preview.destroy)
			end
			Ui.closePopups()
			if Ui.overlay() == overlay then
				Ui.setOverlay(nil)
			end
			rootFrame:Destroy()
		end,
	}
end

return App
