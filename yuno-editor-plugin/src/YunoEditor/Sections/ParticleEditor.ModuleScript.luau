-- Scripted By 13xBlister Discord Acc:Berqt1
-- Particle Editor: the main workspace.
--   Grid view: project effects (ReplicatedStorage.Shared.VFX) + user presets as cards, category chips,
--   search, a dashed "New Effect" card / "+ New" button that ask for a name.
--   Edit view: the open effect on the preview stage, preview controls, the effect hierarchy (select,
--   add, delete), the embedded inspector of the selected object, Apply / Save / Save Preset /
--   Duplicate / Reset.
-- Live: when the open project effect's module changes on disk (VS Code, Claude, the bridge) it is
-- rebuilt, unless the change is our own save. Bridge commands arrive as State "command".

local Properties = require(script.Parent.Properties)

-- id of the last bridge command handled (survives remounts)
local handledCommand: number? = nil

local ParticleEditor = {
	id = "particles",
	title = "Particle Editor",
	icon = "effects",
	order = 1,
}

local CATEGORIES = { "All", "Fire", "Smoke", "Sparks", "Magic", "Energy", "Impact", "Custom" }
local KEYWORDS: { [string]: { string } } = {
	Fire = { "fire", "flame", "burn", "ember", "heat", "lava" },
	Smoke = { "smoke", "dust", "fog", "puff", "cloud", "mist" },
	Sparks = { "spark", "shard", "debris", "glitter" },
	Magic = { "magic", "aura", "heal", "arcane", "teleport", "portal", "rune" },
	Energy = { "energy", "level", "electric", "lightning", "plasma", "charge", "power" },
	Impact = { "hit", "impact", "block", "crit", "explosion", "slash", "shock", "burst" },
}
local CATEGORY_ORDER = { "Impact", "Fire", "Smoke", "Sparks", "Magic", "Energy" }

local function categoryOf(name: string, explicit: string?): string
	if explicit and table.find(CATEGORIES, explicit) then
		return explicit
	end
	local lower = string.lower(name)
	for _, cat in CATEGORY_ORDER do
		for _, word in KEYWORDS[cat] do
			if string.find(lower, word, 1, true) then
				return cat
			end
		end
	end
	return "Custom"
end

local function firstOfClass(root: Instance, class: string): Instance?
	for _, d in root:GetDescendants() do
		if d:IsA(class) then
			return d
		end
	end
	return nil
end

-- Path of names from root to instance (to find "the same" object in a rebuilt effect).
local function pathOf(root: Instance, instance: Instance): { string }?
	local path = {}
	local node: Instance? = instance
	while node and node ~= root do
		table.insert(path, 1, node.Name)
		node = node.Parent
	end
	return if node == root then path else nil
end

local function follow(root: Instance, path: { string }): Instance?
	local node: Instance? = root
	for _, name in path do
		node = node and node:FindFirstChild(name)
	end
	return node
end

function ParticleEditor.mount(container: Frame, ctx: any)
	local K = Properties.kit(ctx)
	local State = ctx.State
	local Core = ctx.Core or {}
	local EffectModel = Core.EffectModel or require(script.Parent.Parent.Core.EffectModel)
	local Preview = Core.Preview or require(script.Parent.Parent.Core.Preview)
	local host = ctx.host or {}
	EffectModel.init(host)
	Preview.init(host)

	local page = K.scroll(container)
	local alive = true
	local view = "grid"
	local search = ""
	local chip = "All"
	local disconnects: { () -> () } = {}
	local connections: { RBXScriptConnection } = {}
	local effectConnections: { RBXScriptConnection } = {}
	local watched: { [Instance]: RBXScriptConnection } = {}
	local defCache: { [string]: any } = {}
	local lastSaved: { [string]: string } = {}
	local savedAt: { [string]: number } = {}
	local loadedDef: any = nil -- what Reset goes back to
	local fromProject = false
	local inspector: any = nil
	local render: () -> ()

	local function presetStore(): any
		local ps = Core.PresetStore
		return if type(ps) == "table" then ps else nil
	end

	local function projectDef(name: string): any
		if defCache[name] == nil then
			defCache[name] = EffectModel.readProjectDefinition(name) or false
		end
		return defCache[name] or nil
	end

	-- Opening ---------------------------------------------------------------------------------------

	local ownEffect: Instance? = nil -- the effect this section put on the stage

	local function openEffect(effect: Instance, name: string, def: any?, isProject: boolean, keepTargetPath: { string }?)
		local old = State.get("effect")
		local keepCFrame = if old and old.Parent and old:IsA("BasePart") and State.get("effectName") == name then old.CFrame else nil
		local staged = Preview.show(effect)
		if keepCFrame and staged:IsA("BasePart") then
			staged.CFrame = keepCFrame
		end
		fromProject = isProject
		loadedDef = def or Preview.withOriginals(function()
			return EffectModel.toDefinition(staged, name)
		end)
		ownEffect = staged
		State.set("effectName", name)
		State.set("effect", staged)
		local target = (keepTargetPath and follow(staged, keepTargetPath))
			or firstOfClass(staged, "ParticleEmitter") or firstOfClass(staged, "Beam") or staged
		State.set("target", target)
		Preview.play()
		view = "edit"
		render()
	end

	local function openProject(name: string): boolean
		local effect, def = EffectModel.loadProjectEffect(name)
		if not effect then
			K.toast("Could not open " .. name .. " (is Rojo connected and VfxCodec in ReplicatedStorage.Shared?)", "error")
			return false
		end
		defCache[name] = def
		openEffect(effect, name, def, true)
		return true
	end

	local function openDefinition(name: string, def: any)
		local effect = EffectModel.fromDefinition(def)
		if not effect then
			K.toast("Could not build " .. name, "error")
			return
		end
		effect.Name = name
		openEffect(effect, name, def, false)
	end

	local function nameTaken(name: string): boolean
		return EffectModel.projectModule(name) ~= nil
	end

	local function validName(text: string): string?
		local name = string.gsub(text, "%s+", "")
		if string.match(name, "^%a[%w_]*$") then
			return name
		end
		return nil
	end

	-- Grid view ---------------------------------------------------------------------------------------

	local gridHolder: Frame? = nil
	local promptHolder: Frame? = nil

	local function showPrompt()
		if not promptHolder then
			return
		end
		K.clear(promptHolder)
		promptHolder.Visible = true
		K.label(promptHolder, "Name of the new effect (letters, digits, _)", 13, true)
		local row = K.flow(promptHolder)
		local box = K.textBox(row, "", "MyEffect")
		box.Size = UDim2.fromOffset(180, 28)
		local function create()
			local name = validName(box.Text)
			if not name then
				K.toast("Use letters, digits and _ only, starting with a letter", "error")
				return
			end
			if nameTaken(name) then
				K.toast(name .. " already exists in the project", "error")
				return
			end
			promptHolder.Visible = false
			openEffect(EffectModel.newEffect(name), name, nil, false)
		end
		box.FocusLost:Connect(function(enter)
			if enter then
				create()
			end
		end)
		K.button(row, "Create", create, "primary")
		K.button(row, "Cancel", function()
			K.clear(promptHolder :: Frame);
			(promptHolder :: Frame).Visible = false
		end, "ghost")
		box:CaptureFocus()
	end

	local function cardsData(): { any }
		local items = {}
		local seen = {}
		for _, name in EffectModel.listProjectEffects() do
			local def = projectDef(name)
			seen[name] = true
			table.insert(items, {
				name = name, category = categoryOf(name, def and def.category), subtitle = "Project",
				image = def and EffectModel.definitionTexture(def), open = function()
					openProject(name)
				end,
			})
		end
		local ps = presetStore()
		if ps and type(ps.list) == "function" then
			local ok, list = pcall(ps.list)
			for _, p in (if ok and type(list) == "table" then list else {}) do
				local name = type(p) == "table" and (p.name or p.title)
				local def = type(p) == "table" and (p.def or p.definition)
				if type(name) == "string" and type(def) == "table" and def.root and not seen[name] then
					seen[name] = true
					table.insert(items, {
						name = name, category = categoryOf(name, p.userCategory or p.category),
						subtitle = if p.source == "user" then "My preset" else "Preset",
						image = p.image or p.thumbnail or EffectModel.definitionTexture(def), open = function()
							openDefinition(name, def)
						end,
					})
				end
			end
		end
		return items
	end

	local function renderGrid()
		if not gridHolder then
			return
		end
		K.clear(gridHolder)
		local grid = K.ui("Grid", gridHolder, { minCell = 110, aspect = 1 })
		if not grid then
			grid = K.order(K.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, gridHolder))
			K.new("UIGridLayout", { CellSize = UDim2.fromOffset(110, 110), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
		end
		local g = grid :: GuiObject
		if not K.ui("DashedCard", g, { title = "New Effect", onClick = showPrompt }) then
			K.button(g, "+ New Effect", showPrompt)
		end
		local query = string.lower(search)
		local shown = 0
		for _, item in cardsData() do
			if chip ~= "All" and item.category ~= chip then
				continue
			end
			if query ~= "" and not string.find(string.lower(item.name), query, 1, true) then
				continue
			end
			shown += 1
			local card = K.ui("Card", g, {
				title = item.name, image = item.image, subtitle = item.subtitle,
				selected = item.name == State.get("effectName"), onClick = item.open,
			})
			if not card then
				K.button(g, item.name, item.open)
			end
		end
		if shown == 0 then
			K.empty(gridHolder, if query ~= "" or chip ~= "All" then "No effect matches." else "No effects yet: create one.")
		end
	end

	local function buildGridView()
		local top = K.flow(page, 32)
		local box = K.ui("SearchBox", top, {
			placeholder = "Search effects...",
			onChanged = function(text)
				search = if type(text) == "string" then text else ""
				renderGrid()
			end,
		})
		if box then
			box.Size = UDim2.new(1, -90, box.Size.Y.Scale, box.Size.Y.Offset)
		else
			local tb = K.textBox(top, search, "Search effects...")
			tb.Size = UDim2.new(1, -90, 0, 30)
			tb:GetPropertyChangedSignal("Text"):Connect(function()
				search = tb.Text
				renderGrid()
			end)
		end
		K.button(top, "New", showPrompt, "primary", "add")
		local chips = K.ui("Chips", page, {
			items = CATEGORIES, selected = chip,
			onSelect = function(item)
				chip = if type(item) == "number" then CATEGORIES[item] else tostring(item)
				renderGrid()
			end,
		})
		if not chips then
			local row = K.flow(page)
			for _, cat in CATEGORIES do
				K.button(row, cat, function()
					chip = cat
					renderGrid()
				end, if cat == chip then "primary" else "ghost")
			end
		end
		promptHolder = K.stack(page, 6)
		;(promptHolder :: Frame).Visible = false
		gridHolder = K.stack(page, 8)
		renderGrid()
	end

	-- Edit view ---------------------------------------------------------------------------------------

	local hierarchyHolder: Frame? = nil
	local inspectorHolder: Frame? = nil

	local function currentEffect(): Instance?
		local e = State.get("effect")
		return if e and e.Parent then e else nil
	end

	local function renderInspector()
		if not inspectorHolder then
			return
		end
		if inspector then
			inspector.destroy()
			inspector = nil
		end
		K.clear(inspectorHolder)
		local target = State.get("target")
		local effect = currentEffect()
		if target and effect and (target == effect or target:IsDescendantOf(effect)) then
			local headRow = K.flow(inspectorHolder)
			K.label(headRow, "Editing: " .. target.Name .. "  (" .. target.ClassName .. ")", 13, true).Size = UDim2.new(1, -90, 0, 28)
			K.button(headRow, "Reset", function()
				K.confirm("Reset every property of " .. target.Name .. " to its default?", function()
					EffectModel.resetTarget(target)
				end)
			end, "ghost", "reset")
		end
		inspector = Properties.buildInspector(inspectorHolder, ctx, target)
	end

	local function renderHierarchy()
		local holder = hierarchyHolder
		local effect = currentEffect()
		if not holder or not effect then
			return
		end
		K.clear(holder)
		local target = State.get("target")
		for _, item in EffectModel.listParts(effect) do
			local inst = item.instance
			local row = K.order(K.new("TextButton", {
				Text = "", AutoButtonColor = true, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 28),
				BackgroundColor3 = if inst == target then K.C.accent else K.C.input,
				BackgroundTransparency = if inst == target then 0.25 else 0.4,
			}, holder))
			K.corner(row, 5)
			K.new("TextLabel", {
				BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = K.C.text,
				TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
				Text = inst.Name .. "   <font transparency=\"0.45\">" .. inst.ClassName .. "</font>", RichText = true,
				Position = UDim2.fromOffset(8 + item.depth * 14, 0), Size = UDim2.new(1, -40 - item.depth * 14, 1, 0),
			}, row)
			row.Activated:Connect(function()
				State.set("target", inst)
				if host.selection and host.selection.set then
					host.selection.set({ inst })
				end
			end)
			if item.depth > 0 then
				local del = K.new("TextButton", {
					Text = "×", Font = Enum.Font.GothamMedium, TextSize = 16, TextColor3 = K.C.dim, BackgroundTransparency = 1,
					AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(24, 24),
				}, row)
				del.Activated:Connect(function()
					K.confirm("Delete " .. inst.Name .. " (" .. inst.ClassName .. ")?", function()
						if State.get("target") == inst or (State.get("target") and State.get("target"):IsDescendantOf(inst)) then
							State.set("target", effect)
						end
						EffectModel.remove(inst)
					end)
				end)
			end
		end
		-- add buttons: to the selected attachment / part of the effect
		local addRow = K.flow(holder)
		local function parentForAdd(): Instance
			local t = State.get("target")
			if t and (t == effect or t:IsDescendantOf(effect)) then
				if t:IsA("Attachment") or t:IsA("BasePart") then
					return t
				elseif t.Parent and (t.Parent:IsA("Attachment") or t.Parent:IsA("BasePart")) then
					return t.Parent
				end
			end
			return effect:FindFirstChildOfClass("Attachment") or effect
		end
		for _, pair in { { "Emitter", "ParticleEmitter" }, { "Attachment", "Attachment" }, { "Beam", "Beam" }, { "Trail", "Trail" }, { "Light", "PointLight" } } do
			K.button(addRow, "+ " .. pair[1], function()
				local made = EffectModel.addChild(parentForAdd(), pair[2])
				if made then
					State.set("target", made)
				end
			end, "ghost")
		end
	end

	local function watchEffect()
		for _, c in effectConnections do
			c:Disconnect()
		end
		table.clear(effectConnections)
		local effect = currentEffect()
		if not effect then
			return
		end
		local pending = false
		local function soon()
			if pending then
				return
			end
			pending = true
			task.defer(function()
				pending = false
				if alive and view == "edit" then
					renderHierarchy()
				end
			end)
		end
		table.insert(effectConnections, effect.DescendantAdded:Connect(soon))
		table.insert(effectConnections, effect.DescendantRemoving:Connect(soon))
	end

	local function save()
		local effect = currentEffect()
		local name = State.get("effectName")
		if not effect or not name then
			return
		end
		-- project files are <Name>.json: letters, digits and _ (preset names may have spaces)
		local clean = string.gsub(name, "[^%w_]", "")
		if not string.match(clean, "^%a") then
			clean = "Fx" .. clean
		end
		if clean ~= name then
			name = clean
			State.set("effectName", name)
			effect.Name = name
		end
		local Bridge = Core.Bridge
		if type(Bridge) ~= "table" or type(Bridge.save) ~= "function" then
			K.toast("Saving to the project needs the bridge module", "error")
			return
		end
		local def = Preview.withOriginals(function()
			return EffectModel.toDefinition(effect, name)
		end)
		if not def then
			K.toast("VfxCodec not found in ReplicatedStorage.Shared", "error")
			return
		end
		lastSaved[name] = EffectModel.fingerprint(def)
		savedAt[name] = os.clock()
		task.spawn(function()
			local ok, result, err = pcall(Bridge.save, name, def)
			local good = ok and result ~= nil and result ~= false and not (type(result) == "table" and result.ok == false)
			if not good and ok and err then
				warn("[Yuno] save " .. name .. ": " .. tostring(err))
			end
			if good then
				loadedDef = def
				fromProject = true
				defCache[name] = nil
				K.toast("Saved " .. name .. ".json", "success")
			else
				lastSaved[name] = nil
				savedAt[name] = nil
				K.toast("Bridge offline: run  python tools/vfx_bridge.py  and save again", "error")
			end
		end)
	end

	local function apply()
		local effect = currentEffect()
		if not effect then
			return
		end
		local sel = if host.selection and host.selection.get then host.selection.get()[1] else nil
		if not sel or not (sel:IsA("BasePart") or sel:IsA("Attachment")) or Preview.isStaged(sel) then
			K.toast("Select a part or an attachment in the Explorer first", "error")
			return
		end
		local ok, err = pcall(function()
			Preview.withOriginals(function()
				EffectModel.applyTo(effect, sel)
			end)
		end)
		K.toast(if ok then "Applied " .. effect.Name .. " to " .. sel.Name else "Apply failed: " .. tostring(err), if ok then "success" else "error")
	end

	local function savePreset()
		local effect = currentEffect()
		local ps = presetStore()
		if not effect or not ps or type(ps.saveUser) ~= "function" then
			return
		end
		local name = State.get("effectName") or effect.Name
		local def = Preview.withOriginals(function()
			return EffectModel.toDefinition(effect, name)
		end)
		local ok, saved, err = pcall(ps.saveUser, name, def, categoryOf(name, nil))
		local good = ok and saved ~= false
		K.toast(if good then "Saved preset " .. name else "Preset not saved: " .. tostring(if ok then err else saved), if good then "success" else "error")
		if good then
			State.set("presetsChanged", os.clock())
		end
	end

	local function duplicate()
		local effect = currentEffect()
		if not effect then
			return
		end
		local base = (State.get("effectName") or effect.Name) .. "Copy"
		local name, i = base, 1
		while nameTaken(name) do
			i += 1
			name = base .. i
		end
		local copy = Preview.withOriginals(function()
			return EffectModel.duplicate(effect, name)
		end)
		openEffect(copy, name, nil, false)
		K.toast("Duplicated as " .. name .. " (not saved yet)", "info")
	end

	local function resetEffect()
		local name = State.get("effectName")
		if not name then
			return
		end
		K.confirm("Discard the changes to " .. name .. " and reload it?", function()
			local def = (fromProject and EffectModel.readProjectDefinition(name)) or loadedDef
			local effect = if def then EffectModel.fromDefinition(def) else EffectModel.newEffect(name)
			if effect then
				effect.Name = name
				openEffect(effect, name, def, fromProject)
			end
		end)
	end

	local function buildEditView()
		local effect = currentEffect()
		local name = State.get("effectName") or "Effect"
		if not effect then
			view = "grid"
			render()
			return
		end
		K.header(page, name, if fromProject then "Project effect · src/shared/VFX/" .. name .. ".json" else "Not saved to the project yet", {
			{ text = "All effects", style = "ghost", onClick = function()
				view = "grid"
				render()
			end },
		})

		local _, previewContent = K.section(page, "Preview", false)
		local controls = K.flow(previewContent)
		K.button(controls, "Play", Preview.play, "primary", "play")
		K.button(controls, "Pause", Preview.pause, "secondary", "pause")
		K.button(controls, "Stop", Preview.stop, "secondary", "stop")
		K.button(controls, "Clear", Preview.clear, "ghost", "clear")
		K.button(controls, "Burst", Preview.burst, "ghost", "burst")
		K.button(controls, "Move here", Preview.moveHere, "ghost")

		local meta = EffectModel.meta(effect)
		local modes = { "burst", "attach" }
		K.ui("Dropdown", previewContent, {
			label = "Mode", items = modes, value = meta.mode or "burst",
			onChange = function(choice)
				meta.mode = if type(choice) == "number" then modes[choice] else tostring(choice)
			end,
		})

		local _, actionsContent = K.section(page, "Effect", false)
		local actions = K.flow(actionsContent)
		K.button(actions, "Apply", apply, "primary", "apply")
		K.button(actions, "Save", save, "secondary", "save")
		local ps = presetStore()
		if ps and type(ps.saveUser) == "function" then
			K.button(actions, "Save Preset", savePreset, "secondary", "presets")
		end
		K.button(actions, "Duplicate", duplicate, "ghost", "duplicate")
		K.button(actions, "Reset", resetEffect, "ghost", "reset")
		K.label(actionsContent, "Apply copies the effect under the part or attachment selected in the Explorer.", 12, true)

		local _, hierarchyContent = K.section(page, "Hierarchy", true)
		hierarchyHolder = K.stack(hierarchyContent, 4)
		renderHierarchy()

		local _, inspectorContent = K.section(page, "Properties", true)
		inspectorHolder = K.stack(inspectorContent, 8)
		renderInspector()
		watchEffect()
	end

	function render()
		if not alive then
			return
		end
		if inspector then
			inspector.destroy()
			inspector = nil
		end
		hierarchyHolder, inspectorHolder, gridHolder, promptHolder = nil, nil, nil, nil
		K.clear(page)
		if view == "edit" and currentEffect() then
			buildEditView()
		else
			view = "grid"
			buildGridView()
		end
	end

	-- Live sync -----------------------------------------------------------------------------------------

	local function onModuleChanged(m: ModuleScript)
		defCache[m.Name] = nil
		local name = State.get("effectName")
		if view == "grid" then
			renderGrid()
		end
		if name ~= m.Name or not fromProject then
			return
		end
		local def = EffectModel.readProjectDefinition(m.Name)
		if not def then
			return
		end
		if EffectModel.fingerprint(def) == lastSaved[m.Name] or (savedAt[m.Name] and os.clock() - savedAt[m.Name] < 3) then
			return -- our own save coming back through Rojo
		end
		local effect = EffectModel.fromDefinition(def)
		if effect then
			effect.Name = m.Name
			local old = currentEffect()
			local target = State.get("target")
			local path = if old and target then pathOf(old, target) else nil
			defCache[m.Name] = def
			openEffect(effect, m.Name, def, true, path)
			K.toast("Live: " .. m.Name .. " changed on disk, rebuilt", "info")
		end
	end

	local function watchModules()
		local folder = EffectModel.vfxFolder()
		if not folder then
			return false
		end
		local function hook(m: Instance)
			if m:IsA("ModuleScript") and not watched[m] then
				watched[m] = m:GetPropertyChangedSignal("Source"):Connect(function()
					onModuleChanged(m)
				end)
			end
		end
		for _, m in folder:GetChildren() do
			hook(m)
		end
		table.insert(connections, folder.ChildAdded:Connect(function(m)
			hook(m)
			defCache[m.Name] = nil
			if view == "grid" then
				renderGrid()
			end
		end))
		table.insert(connections, folder.ChildRemoved:Connect(function(m)
			local c = watched[m]
			if c then
				c:Disconnect()
				watched[m] = nil
			end
			defCache[m.Name] = nil
			if view == "grid" then
				renderGrid()
			end
		end))
		return true
	end

	if not watchModules() then
		-- Rojo has not synced ReplicatedStorage.Shared.VFX yet: look again every 2 s until it appears
		task.spawn(function()
			while alive do
				task.wait(2)
				if alive and watchModules() then
					if view == "grid" then
						renderGrid()
					end
					break
				end
			end
		end)
	end

	-- State --------------------------------------------------------------------------------------------

	table.insert(disconnects, State.changed("target", function()
		if view == "edit" then
			renderHierarchy()
			renderInspector()
		end
	end))

	table.insert(disconnects, State.changed("effect", function(effect)
		if not effect then
			if view == "edit" then
				view = "grid"
				render()
			end
			return
		end
		if effect == ownEffect then
			return
		end
		-- opened by another section (Presets, Meshes ...): stage it and edit it here
		local name = State.get("effectName") or effect.Name
		local staged = Preview.show(effect)
		ownEffect = staged
		fromProject = EffectModel.projectModule(name) ~= nil
		loadedDef = Preview.withOriginals(function()
			return EffectModel.toDefinition(staged, name)
		end)
		if staged ~= effect then
			State.set("effect", staged)
		end
		local target = State.get("target")
		if not target or not target:IsDescendantOf(staged) then
			State.set("target", firstOfClass(staged, "ParticleEmitter") or staged)
		end
		Preview.play()
		view = "edit"
		render()
	end))

	local function onCommand(command: any)
		if type(command) ~= "table" or type(command.name) ~= "string" then
			return
		end
		if command.id ~= nil and command.id == handledCommand then
			return
		end
		handledCommand = command.id
		if command.cmd == "preview" then
			if ctx.open then
				ctx.open("particles")
			end
			openProject(command.name)
		elseif command.cmd == "play" then
			if State.get("effectName") == command.name and currentEffect() then
				Preview.play()
			else
				openProject(command.name)
			end
		end
	end
	table.insert(disconnects, State.changed("command", onCommand))

	table.insert(disconnects, State.changed("presetsChanged", function()
		if view == "grid" then
			renderGrid()
		end
	end))

	-- an effect opened elsewhere (Presets section) while this section was mounted
	if currentEffect() then
		view = "edit"
	end
	render()
	-- a bridge command that arrived before this section was mounted (first "preview" opens the widget)
	local pending = State.get("command")
	if type(pending) == "table" and pending.id ~= handledCommand then
		task.defer(onCommand, pending)
	end

	return {
		show = function()
			if view == "grid" then
				renderGrid()
			end
		end,
		destroy = function()
			alive = false
			for _, d in disconnects do
				d()
			end
			for _, c in connections do
				c:Disconnect()
			end
			for _, c in effectConnections do
				c:Disconnect()
			end
			for _, c in watched do
				c:Disconnect()
			end
			if inspector then
				inspector.destroy()
			end
			Preview.destroy()
			page:Destroy()
		end,
	}
end

return ParticleEditor
