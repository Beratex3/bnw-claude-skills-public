-- Scripted By 13xBlister Discord Acc:Berqt1
-- Security: scans the selection or the whole place for backdoor signs (require(<id>), loadstring, getfenv,
-- InsertService, HttpService, prompts, teleports, obfuscation, scripts hidden under decals / meshes, fake
-- "Studio Disconnected / Recover" GUIs, PackageLinks, missing signature) and stamps the signature line.

local Security = {
	id = "security",
	title = "Security",
	icon = "security",
	order = 12,
	tip = "Scan models / the place for backdoors and stamp the script signature",
}

local MAX_ROWS = 250

function Security.mount(container: Frame, ctx: any)
	local B = ctx.Build
	local Bnw, Util = B.Bnw, B.Util
	local C = ctx.Theme.color
	local kit = B.ToolKit.new(container, ctx, {
		title = "Security Scan",
		subtitle = "Backdoors, obfuscation, fake GUIs",
		help = "Scan Toolbox / inserted models BEFORE using them (a fake \"Studio Disconnected / Recover\" backdoor hid in one). "
			.. "High = almost always malicious in a model (require(<id>), loadstring, getfenv, InsertService, hidden scripts, fake Studio GUI). "
			.. "Medium = check by hand (HttpService, prompts, teleports, obfuscation). Low = no signature line. Click a row to select it.",
	})

	local o = { scope = "selection", signature = true, minSeverity = "low" }
	local last: { any }? = nil
	local lastScope = "selection"

	local sBody = kit:section("Scan")
	kit:selection(sBody)
	kit:dropdown(sBody, "Scope", {
		{ id = "selection", label = "Selection" },
		{ id = "place", label = "Whole place" },
	}, o.scope, function(v)
		o.scope = v
	end)
	kit:dropdown(sBody, "Show", {
		{ id = "low", label = "Everything" },
		{ id = "medium", label = "Medium and high" },
		{ id = "high", label = "High only" },
	}, o.minSeverity, function(v)
		o.minSeverity = v
	end)
	kit:toggle(sBody, "Flag missing signature", o.signature, function(v)
		o.signature = v
	end, "Report scripts whose first line (after --! directives) is not the 13xBlister signature")
	local summary = kit:text(sBody, "Not scanned yet.")
	local results = kit:list(sBody)

	local function render()
		kit:clearList(results)
		if not last then
			return
		end
		local shown = 0
		local min = Bnw.RANK[o.minSeverity] or 1
		for _, e in last do
			if Bnw.RANK[e.severity] >= min then
				shown += 1
				if shown > MAX_ROWS then
					break
				end
				local tag = if e.severity == "high" then "HIGH" elseif e.severity == "medium" then "MED" else "low"
				kit:resultRow(results, shown, e.path, table.concat(e.reasons, ", "), tag .. "  " .. e.className, { e.instance })
			end
		end
		if shown > MAX_ROWS then
			kit:text(results, "Only the first " .. MAX_ROWS .. " rows are listed.", C.warning).LayoutOrder = MAX_ROWS + 1
		end
	end

	local function scan()
		kit:run("Security Scan", function()
			summary.Text = "Scanning..."
			local res, stats = Bnw.securityScan(Bnw.roots(o.scope), { signature = o.signature })
			last = res
			lastScope = o.scope
			summary.Text = string.format(
				"%d instances, %d scripts scanned:  %d high, %d medium, %d low",
				stats.scanned, stats.scripts, stats.high, stats.medium, stats.low
			)
			summary.TextColor3 = if stats.high > 0 then C.danger elseif stats.medium > 0 then C.warning else C.success
			render()
			return if stats.high > 0 then nil else "Scan done: no high-risk finding"
		end)
	end

	kit:buttons(sBody, {
		{ text = "Scan", style = "primary", tooltip = "Read-only: nothing is changed", onClick = scan },
		{
			text = "Delete flagged",
			style = "danger",
			tooltip = "Deletes HIGH-risk scripts found in the SELECTION scan (one undo step). Signature-only rows are never deleted.",
			onClick = function()
				if not last or lastScope ~= "selection" then
					ctx.toast("Run a Selection scan first (whole-place results are never deleted from here)", "warning", 4)
					return
				end
				local n = 0
				for _, e in last do
					if e.isScript and e.severity == "high" and e.instance.Parent then
						n += 1
					end
				end
				if n == 0 then
					ctx.toast("No high-risk script to delete", "info")
					return
				end
				ctx.Ui.Confirm(n .. " high-risk script(s) in the selection will be deleted. Ctrl+Z restores them.", function()
					kit:run("Delete flagged", function()
						local count = Util.record("Delete flagged scripts", Bnw.deleteFlagged, last, "high")
						scan()
						return "Deleted " .. count .. " script(s)"
					end)
				end, { title = "Delete flagged scripts?", yes = "Delete", danger = true })
			end,
		},
	})

	-- Signature stamper ------------------------------------------------------------------------------
	local stBody = kit:section("Signature Stamper", true)
	kit:text(stBody, "Adds  " .. Bnw.SIGNATURE .. "  as line 1 (under any --! directives) to every script that lacks it. "
		.. "Rojo-synced scripts: stamp the files on disk instead, or Rojo overwrites the change.")
	kit:buttons(stBody, {
		{
			text = "Stamp selection",
			tooltip = "Scripts in the selection (and inside selected models)",
			onClick = function()
				kit:run("Signature", function()
					local stamped, ok = Util.record("Stamp signature", Bnw.stampSignatures, Bnw.roots("selection"))
					return string.format("Stamped %d script(s), %d already signed", stamped, ok)
				end)
			end,
		},
		{
			text = "Stamp whole place",
			style = "secondary",
			tooltip = "Every script in the game services (asks first)",
			onClick = function()
				ctx.Ui.Confirm("Every script in the place without the signature gets it as line 1. One undo step.", function()
					kit:run("Signature", function()
						local stamped, ok = Util.record("Stamp signature", Bnw.stampSignatures, Bnw.roots("place"))
						return string.format("Stamped %d script(s), %d already signed", stamped, ok)
					end)
				end, { title = "Stamp all scripts?", yes = "Stamp" })
			end,
		},
	}, 2)

	return {
		destroy = function()
			kit:destroy()
		end,
	}
end

return Security
