-- Scripted By 13xBlister Discord Acc:Berqt1
-- Yuno Editor: Roblox Studio plugin entry (toolbar "Yuno Editor", dockable widget "YunoEditor").
-- Builder tools (Building, Brush, Gap Fill, Resize Align, Stairs, ReDupe, Texture, Water, Archimedes,
-- Details) plus the Particles editor. Rojo builds this folder into one plugin Script with the modules as
-- children (docs/YUNO_EDITOR.md). The UI is built the first time the widget is shown. The programmatic
-- API (Core/Build/Api) is served at load through CoreGui.YunoEditorBridge for the command bar / MCP.

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local Selection = game:GetService("Selection")

local App = require(script:WaitForChild("App"))
local Core = script:WaitForChild("Core")
local State = require(Core:WaitForChild("State"))
local Bridge = require(Core:WaitForChild("Bridge"))
local BuildFolder = Core:WaitForChild("Build")
local Runtime = require(BuildFolder:WaitForChild("Runtime"))
local Api = require(BuildFolder:WaitForChild("Api"))

local ICON = "rbxassetid://74821908403573"
local WIDGET_ID = "YunoEditor"

local toolbar = plugin:CreateToolbar("Yuno Editor")
local button = toolbar:CreateButton("Yuno Editor", "Open the Yuno Editor (building tools + particle editor)", ICON)
button.ClickableWhenViewportHidden = true

local okWidget, widget = pcall(function()
	return plugin:CreateDockWidgetPluginGui(
		WIDGET_ID,
		DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right, false, false, 460, 720, 300, 420)
	)
end)
if not okWidget then
	-- another plugin (e.g. the old single-file VfxEditor build) already owns this widget id
	warn("[Yuno Editor] could not create the editor widget: " .. tostring(widget) .. " (another Yuno Editor build is loaded)")
	return
end
widget.Name = WIDGET_ID
widget.Title = "Yuno Editor"
widget.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local host = {
	plugin = plugin,
	widget = widget,
	getSetting = function(key: string): any
		local ok, value = pcall(plugin.GetSetting, plugin, key)
		return if ok then value else nil
	end,
	setSetting = function(key: string, value: any)
		local ok, err = pcall(plugin.SetSetting, plugin, key, value)
		if not ok then
			warn("[Yuno Editor] could not save setting " .. key .. ": " .. tostring(err))
		end
	end,
	history = {
		-- Runs fn as one undoable Studio step. Returns (ok, errorOrResult).
		record = function(name: string, fn: () -> any): (boolean, any)
			local recording = ChangeHistoryService:TryBeginRecording("Yuno: " .. name)
			local ok, result = pcall(fn)
			if recording then
				ChangeHistoryService:FinishRecording(
					recording,
					if ok then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel
				)
			end
			if not ok then
				warn("[Yuno Editor] " .. name .. " failed: " .. tostring(result))
			end
			return ok, result
		end,
	},
	selection = {
		get = function(): { Instance }
			return Selection:Get()
		end,
		set = function(list: { Instance })
			Selection:Set(list)
		end,
		changed = function(fn: () -> ()): () -> ()
			local connection = Selection.SelectionChanged:Connect(fn)
			return function()
				connection:Disconnect()
			end
		end,
	},
}

App.loadSettings(host)
Bridge.setPort(State.get("bridgePort"))
Runtime.init(plugin)

local app: { destroy: () -> () }? = nil
local function ensureMounted()
	if app then
		return
	end
	local ok, result = pcall(App.mount, widget, host)
	if ok then
		app = result
	else
		warn("[Yuno Editor] the editor failed to start: " .. tostring(result))
	end
end

local function onEnabled()
	State.set("widgetOpen", widget.Enabled)
	button:SetActive(widget.Enabled)
	if widget.Enabled then
		ensureMounted()
	end
end

local connections = {
	button.Click:Connect(function()
		widget.Enabled = not widget.Enabled
	end),
	widget:GetPropertyChangedSignal("Enabled"):Connect(onEnabled),
}

-- Bindable shortcuts (File > Customize Shortcuts > "Yuno Editor: ...")
local ACTIONS = {
	{ "YunoEditorToggle", "Toggle Yuno Editor", nil },
	{ "YunoEditorBuilding", "Yuno Editor: Building Tools", "building" },
	{ "YunoEditorBrush", "Yuno Editor: Brush", "brush" },
	{ "YunoEditorGapFill", "Yuno Editor: Gap Fill", "gapfill" },
	{ "YunoEditorResizeAlign", "Yuno Editor: Resize Align", "resizealign" },
	{ "YunoEditorStairs", "Yuno Editor: Stairs", "stairs" },
	{ "YunoEditorReDupe", "Yuno Editor: ReDupe", "redupe" },
	{ "YunoEditorTexture", "Yuno Editor: Easy Texture", "easytexture" },
	{ "YunoEditorWater", "Yuno Editor: Part to Water", "water" },
	{ "YunoEditorArchimedes", "Yuno Editor: Archimedes", "archimedes" },
	{ "YunoEditorDetails", "Yuno Editor: Detail Placer", "details" },
	{ "YunoEditorParticles", "Yuno Editor: Particles", "particles" },
	{ "YunoEditorSecurity", "Yuno Editor: Security Scan", "security" },
	{ "YunoEditorModelTools", "Yuno Editor: Model Tools", "modeltools" },
	{ "YunoEditorPaving", "Yuno Editor: Paving", "paving" },
	{ "YunoEditorAudit", "Yuno Editor: Place Audit", "audit" },
	{ "YunoEditorMigration", "Yuno Editor: Migration", "migration" },
}
for _, spec in ACTIONS do
	local okAction, action = pcall(function()
		return plugin:CreatePluginAction(spec[1], spec[2], "Open " .. spec[2], ICON, true)
	end)
	if okAction and action then
		table.insert(
			connections,
			action.Triggered:Connect(function()
				if spec[3] == nil then
					widget.Enabled = not widget.Enabled
				else
					widget.Enabled = true
					State.set("section", spec[3])
				end
			end)
		)
	end
end

-- Programmatic API for the command bar / MCP execute_luau (CoreGui.YunoEditorBridge + CoreGui.YunoEditor)
local EffectModel = require(Core:WaitForChild("EffectModel"))
local PresetStore = require(Core:WaitForChild("PresetStore"))
pcall(EffectModel.init, host)
Api.setParticleCore({
	EffectModel = EffectModel,
	PresetStore = PresetStore,
	State = State,
	plugin = plugin, -- Extra.importFbx (Plugin:ImportFbxRigAsync)
	open = function()
		widget.Enabled = true
	end,
})
local okServe, serveErr = pcall(Api.serve)
if not okServe then
	warn("[Yuno Editor] API bridge not started: " .. tostring(serveErr))
end

onEnabled()

Bridge.start({
	isActive = function()
		return widget.Enabled
	end,
	onOpen = function()
		widget.Enabled = true
	end,
})

plugin.Unloading:Connect(function()
	for _, connection in connections do
		connection:Disconnect()
	end
	pcall(Runtime.deactivate)
	pcall(Api.unserve)
	Bridge.stop()
	if app then
		local current = app
		app = nil
		pcall(current.destroy)
	end
	State.reset()
end)
