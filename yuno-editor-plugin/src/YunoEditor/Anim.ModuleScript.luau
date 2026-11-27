-- Scripted By 13xBlister Discord Acc:Berqt1
-- Motion helpers of the Yuno Editor. Everything animated in the plugin goes through here,
-- so the "reduceMotion" setting (Anim.setReduced) turns every tween into an instant property set.
--
--   Anim.setReduced(on: boolean)                    App mirrors the "reduceMotion" setting here
--   Anim.isReduced() -> boolean
--   Anim.tween(inst, props, time?, style?, direction?, delay?) -> Tween?   (nil when reduced: props applied at once)
--   Anim.scale(gui) -> UIScale                      the shared "AnimScale" UIScale of a GuiObject (created on demand)
--   Anim.bindHover(gui, fn(hovered: boolean)) -> disconnect
--   Anim.hover(gui, normal: props, hovered: props, target: Instance?) -> disconnect
--                                                   tweens `target` (default gui) between two property sets
--   Anim.press(gui, amount = 0.96) -> disconnect    scale-down while the mouse button is held on gui
--   Anim.pageIn(page: GuiObject, cover: Color3?)    page transition: slide up a few px + fade in from `cover`
--   Anim.appear(gui, delay = 0)                     pop in (scale 0 -> 1)
--   Anim.stagger(items: { GuiObject }, step?)       appear() each item with a growing delay (capped)
--   Anim.fade(gui, visible: boolean, time?)         fades Background/Text/Image transparency of gui only
--
-- Tweens only touch GuiObject properties; no CanvasGroups are used (performance first).

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent:WaitForChild("Theme"))

local Anim = {}

local reduced = false

function Anim.setReduced(on: boolean)
	reduced = on == true
end

function Anim.isReduced(): boolean
	return reduced
end

function Anim.tween(
	inst: Instance,
	props: { [string]: any },
	time: number?,
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?,
	delay: number?
): Tween?
	if reduced or (time or 1) <= 0 then
		for key, value in props do
			(inst :: any)[key] = value
		end
		return nil
	end
	local info = TweenInfo.new(
		time or Theme.motion.normal,
		style or Theme.motion.style,
		direction or Theme.motion.direction,
		0,
		false,
		delay or 0
	)
	local tween = TweenService:Create(inst, info, props)
	tween:Play()
	return tween
end

function Anim.scale(gui: GuiObject): UIScale
	local existing = gui:FindFirstChild("AnimScale")
	if existing and existing:IsA("UIScale") then
		return existing
	end
	local scale = Instance.new("UIScale")
	scale.Name = "AnimScale"
	scale.Parent = gui
	return scale
end

function Anim.bindHover(gui: GuiObject, fn: (hovered: boolean) -> ()): () -> ()
	local a = gui.MouseEnter:Connect(function()
		fn(true)
	end)
	local b = gui.MouseLeave:Connect(function()
		fn(false)
	end)
	return function()
		a:Disconnect()
		b:Disconnect()
	end
end

function Anim.hover(gui: GuiObject, normal: { [string]: any }, hovered: { [string]: any }, target: Instance?): () -> ()
	local object = target or gui
	for key, value in normal do
		(object :: any)[key] = value
	end
	return Anim.bindHover(gui, function(on)
		Anim.tween(object, if on then hovered else normal, Theme.motion.fast)
	end)
end

function Anim.press(gui: GuiObject, amount: number?): () -> ()
	local down = amount or 0.96
	local held = false
	local began = gui.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			held = true
			Anim.tween(Anim.scale(gui), { Scale = down }, Theme.motion.fast)
		end
	end)
	local function release()
		if held then
			held = false
			Anim.tween(Anim.scale(gui), { Scale = 1 }, Theme.motion.normal, Enum.EasingStyle.Back)
		end
	end
	local ended = gui.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			release()
		end
	end)
	local left = gui.MouseLeave:Connect(release)
	return function()
		began:Disconnect()
		ended:Disconnect()
		left:Disconnect()
	end
end

-- Slides `page` up from a small offset and fades a cover frame (the content colour) away over it.
function Anim.pageIn(page: GuiObject, cover: Color3?)
	if reduced then
		return
	end
	-- remember the resting position once, so back-to-back transitions never drift
	local rest = page:GetAttribute("AnimRestPosition")
	if typeof(rest) ~= "UDim2" then
		rest = page.Position
		page:SetAttribute("AnimRestPosition", rest)
	end
	local target: UDim2 = rest
	local old = page:FindFirstChild("PageVeil")
	if old then
		old:Destroy()
	end
	page.Position = target + UDim2.fromOffset(0, Theme.motion.pageOffset)
	Anim.tween(page, { Position = target }, Theme.motion.slow)
	local veil = Instance.new("Frame")
	veil.Name = "PageVeil"
	veil.BorderSizePixel = 0
	veil.BackgroundColor3 = cover or Theme.color.content
	veil.BackgroundTransparency = 0
	veil.Size = UDim2.fromScale(1, 1)
	veil.ZIndex = 1000
	veil.Parent = page
	local tween = Anim.tween(veil, { BackgroundTransparency = 1 }, Theme.motion.normal, Enum.EasingStyle.Quad)
	if tween then
		tween.Completed:Once(function()
			veil:Destroy()
		end)
	else
		veil:Destroy()
	end
end

function Anim.appear(gui: GuiObject, delay: number?)
	if reduced then
		return
	end
	local scale = Anim.scale(gui)
	scale.Scale = 0.001
	Anim.tween(scale, { Scale = 1 }, Theme.motion.slow, Enum.EasingStyle.Back, Enum.EasingDirection.Out, delay or 0)
end

function Anim.stagger(items: { GuiObject }, step: number?)
	local each = step or Theme.motion.stagger
	for index, item in items do
		Anim.appear(item, math.min((index - 1) * each, Theme.motion.staggerMax))
	end
end

local FADE_PROPS = {
	Frame = { "BackgroundTransparency" },
	TextLabel = { "BackgroundTransparency", "TextTransparency" },
	TextButton = { "BackgroundTransparency", "TextTransparency" },
	TextBox = { "BackgroundTransparency", "TextTransparency" },
	ImageLabel = { "BackgroundTransparency", "ImageTransparency" },
	ImageButton = { "BackgroundTransparency", "ImageTransparency" },
}

-- Fades one GuiObject's own transparencies (remembering the visible values in attributes).
function Anim.fade(gui: GuiObject, visible: boolean, time: number?)
	local props = FADE_PROPS[gui.ClassName]
	if not props then
		gui.Visible = visible
		return
	end
	local goal = {}
	for _, prop in props do
		local key = "AnimVisible" .. prop
		if gui:GetAttribute(key) == nil then
			gui:SetAttribute(key, (gui :: any)[prop])
		end
		goal[prop] = if visible then gui:GetAttribute(key) else 1
	end
	if visible then
		gui.Visible = true
	end
	local tween = Anim.tween(gui, goal, time or Theme.motion.fast)
	if not visible then
		if tween then
			tween.Completed:Once(function(state)
				if state == Enum.PlaybackState.Completed then
					gui.Visible = false
				end
			end)
		else
			gui.Visible = false
		end
	end
end

return Anim
