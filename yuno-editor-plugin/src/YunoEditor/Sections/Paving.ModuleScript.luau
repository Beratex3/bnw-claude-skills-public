-- Scripted By 13xBlister Discord Acc:Berqt1
-- Ground / Paving helper: applies the standard sidewalk material (MaterialVariant "BNW_SidewalkPaver" when the
-- place has it), matches the top level / thickness of a reference part and snaps parts flush onto a reference face.

local Selection = game:GetService("Selection")

local Paving = {
	id = "paving",
	title = "Paving",
	icon = "paving",
	order = 14,
	tip = "Sidewalk material, match height to a reference, snap flush to a surface",
}

local FALLBACKS = { "Pavement", "Concrete", "Slate", "Cobblestone", "Brick", "Asphalt", "SmoothPlastic" }

function Paving.mount(container: Frame, ctx: any)
	local B = ctx.Build
	local Bnw, Util = B.Bnw, B.Util
	local C = ctx.Theme.color
	local kit = B.ToolKit.new(container, ctx, {
		title = "Ground / Paving",
		subtitle = "Sidewalks that line up",
		help = "1) Select the reference part (e.g. an existing sidewalk) and press Set reference. 2) Select the new parts and "
			.. "press Match top / Match thickness / Snap flush. Paving material uses the MaterialVariant below when the place has it.",
	})

	local o = { variant = "BNW_SidewalkPaver", fallback = "Pavement", face = "Top" }
	local ref: BasePart? = nil

	local mBody = kit:section("Sidewalk material")
	kit:selection(mBody)
	local _, variantCtl = ctx.Ui.TextField(mBody, {
		label = "Variant",
		value = o.variant,
		placeholder = "MaterialVariant name",
		layoutOrder = B.ToolKit.nextIn(mBody),
		onChange = function(v)
			o.variant = v
		end,
	})
	local variantInfo = kit:text(mBody, "")
	local function showVariant()
		local v = Bnw.findVariant(variantCtl.get())
		variantInfo.Text = if v then "Found in MaterialService (" .. v.BaseMaterial.Name .. ")" else "Not in this place: the fallback material is used"
		variantInfo.TextColor3 = if v then C.success else C.warning
	end
	variantCtl.box.FocusLost:Connect(showVariant)
	showVariant()
	kit:dropdown(mBody, "Fallback", FALLBACKS, o.fallback, function(v)
		o.fallback = v
	end)
	kit:buttons(mBody, {
		{
			text = "Apply to selection",
			style = "primary",
			tooltip = "Material + MaterialVariant on every selected part (inside models too)",
			onClick = function()
				kit:run("Paving", function()
					local parts = Util.parts(Selection:Get())
					assert(#parts > 0, "select parts first")
					o.variant = variantCtl.get()
					local n, used = Util.record("Paving", Bnw.applyPaving, parts, o)
					showVariant()
					return string.format("%d part(s) -> %s", n, used or o.fallback)
				end)
			end,
		},
	})

	local rBody = kit:section("Reference")
	local refLabel = kit:text(rBody, "No reference part.")
	local function showRef()
		refLabel.Text = if ref and ref.Parent then "Reference: " .. ref:GetFullName() else "No reference part."
	end
	kit:buttons(rBody, {
		{
			text = "Set reference",
			tooltip = "The first selected part becomes the reference",
			onClick = function()
				ref = B.ToolKit.firstPart()
				showRef()
				if not ref then
					ctx.toast("Select a part first", "warning")
				end
			end,
		},
		{
			text = "Select reference",
			style = "ghost",
			onClick = function()
				if ref and ref.Parent then
					Selection:Set({ ref })
				end
			end,
		},
	})
	kit:dropdown(rBody, "Snap face", { "Top", "Bottom", "Front", "Back", "Left", "Right" }, o.face, function(v)
		o.face = v
	end)

	local function needRef(): BasePart
		assert(ref and ref.Parent, "set a reference part first")
		return ref :: BasePart
	end
	local function others(): { Instance }
		local roots = Util.roots(Selection:Get())
		assert(#roots > 0, "select the parts / models to move")
		return roots
	end

	kit:buttons(rBody, {
		{
			text = "Match top",
			style = "primary",
			tooltip = "Moves each selected part / model up or down so its top is level with the reference top",
			onClick = function()
				kit:run("Match top", function()
					local r = needRef()
					local n = Util.record("Match height", Bnw.matchTop, others(), r)
					return n .. " moved to the reference top"
				end)
			end,
		},
		{
			text = "Match thickness",
			tooltip = "Same height (Size.Y) as the reference, top stays; upright parts only",
			onClick = function()
				kit:run("Match thickness", function()
					local r = needRef()
					local parts = Util.parts(Selection:Get())
					assert(#parts > 0, "select parts first")
					local n, skipped = Util.record("Match thickness", Bnw.matchThickness, parts, r)
					return n .. " resized" .. (if skipped > 0 then ", " .. skipped .. " tilted part(s) skipped" else "")
				end)
			end,
		},
		{
			text = "Snap flush",
			tooltip = "Puts each selected part / model against the chosen face of the reference (touching, no overlap)",
			onClick = function()
				kit:run("Snap flush", function()
					local r = needRef()
					local n = Util.record("Snap flush", Bnw.snapFlush, others(), r, o.face)
					return n .. " snapped to the " .. o.face .. " face"
				end)
			end,
		},
	}, 3)

	return {
		destroy = function()
			kit:destroy()
		end,
	}
end

return Paving
