-- Scripted By 13xBlister Discord Acc:Berqt1
-- Resize Align: click the face of the part to stretch, then the face it must reach. The first part grows
-- (or shrinks) along that face's direction until it meets the target face exactly.

local CoreGui = game:GetService("CoreGui")

local ResizeAlign = {
	id = "resizealign",
	title = "Resize Align",
	icon = "resizealign",
	order = 4,
	tip = "Stretch a part's face exactly to another part's face",
}

local MODES = {
	{ id = "outer", label = "Outer (whole face touches)" },
	{ id = "inner", label = "Inner (nearest corner touches)" },
	{ id = "center", label = "Center of the face" },
}

function ResizeAlign.mount(container: Frame, ctx: any)
	local B = ctx.Build
	local Api, Util = B.Api, B.Util
	local host = ctx.host
	local kit = B.ToolKit.new(container, ctx, {
		title = "Resize Align",
		subtitle = "Extend a face to another face",
		help = "Press Start Resize Align. Click the face you want to move (blue), then click the face it should reach. "
			.. "Works with rotated parts too: Outer makes the whole face reach the target, Inner stops at the first corner.",
		keys = "Esc stop · Backspace pick the first face again",
	})

	local o = { mode = "outer" }
	local sBody = kit:section("Options")
	kit:dropdown(sBody, "Join", MODES, o.mode, function(v)
		o.mode = v
	end)

	local tBody = kit:section("Align")
	kit:toolButton(tBody, "resizealign", "Resize Align", function()
		local source: { part: BasePart, face: Enum.NormalId }? = nil
		local hover: SurfaceSelection? = nil
		local picked: SurfaceSelection? = nil

		local function marker(existing: SurfaceSelection?, color: Color3): SurfaceSelection
			if existing and existing.Parent then
				return existing
			end
			local s = Instance.new("SurfaceSelection")
			s.Name = "YunoFace"
			s.Color3 = color
			s.Transparency = 0.35
			s.Archivable = false
			s.Parent = CoreGui
			return s
		end

		local function faceAt(hit: any)
			if not hit or not hit.instance:IsA("BasePart") or hit.instance:IsA("Terrain") then
				return nil
			end
			local part = hit.instance :: BasePart
			return { part = part, face = Util.closestFace(part.CFrame, hit.normal) }
		end

		return {
			onMove = function(hit)
				local f = faceAt(hit)
				hover = marker(hover, if source then Color3.fromRGB(80, 230, 120) else Color3.fromRGB(80, 160, 255))
				;(hover :: SurfaceSelection).Color3 = if source then Color3.fromRGB(80, 230, 120) else Color3.fromRGB(80, 160, 255)
				;(hover :: SurfaceSelection).Adornee = if f then f.part else nil
				if f then
					(hover :: SurfaceSelection).TargetSurface = f.face
				end
			end,
			onDown = function(hit)
				local f = faceAt(hit)
				if not f then
					return
				end
				if not source then
					source = f :: any
					picked = marker(picked, Color3.fromRGB(80, 160, 255))
					;(picked :: SurfaceSelection).Adornee = f.part
					;(picked :: SurfaceSelection).TargetSurface = f.face
					return
				end
				local s = source :: any
				if f.part == s.part then
					ctx.toast("Pick a face of another part", "warning")
					return
				end
				source = nil
				if picked then
					picked.Adornee = nil
				end
				kit:run("Resize Align", function()
					Api.resizeAlign(s.part, s.face, f.part, { targetFace = f.face, mode = o.mode })
					host.selection.set({ s.part })
				end)
			end,
			onKey = function(key)
				if key == Enum.KeyCode.Backspace then
					source = nil
					if picked then
						picked.Adornee = nil
					end
				end
			end,
			onStop = function()
				if hover then
					hover:Destroy()
				end
				if picked then
					picked:Destroy()
				end
			end,
		}
	end)
	kit:text(tBody, "Blue = the face that moves, green = the face to reach.")

	return {
		hide = function()
			kit:stopTool("resizealign")
		end,
		destroy = function()
			kit:stopTool("resizealign")
			kit:destroy()
		end,
	}
end

return ResizeAlign
