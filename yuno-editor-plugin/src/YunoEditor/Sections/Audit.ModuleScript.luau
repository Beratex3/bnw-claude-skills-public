-- Scripted By 13xBlister Discord Acc:Berqt1
-- Place Organizer / Audit: instance counts per service and top-level child, empty folders, unanchored parts in
-- Workspace, Backup_* / temp folders, duplicate overlapping parts and parts below a Y level. Every fix asks first
-- and is one undo step.

local Audit = {
	id = "audit",
	title = "Place Audit",
	icon = "audit",
	order = 15,
	tip = "Counts, empty folders, loose / duplicate / fallen parts, backup folders",
}

function Audit.mount(container: Frame, ctx: any)
	local B = ctx.Build
	local Bnw, Util = B.Bnw, B.Util
	local C = ctx.Theme.color
	local kit = B.ToolKit.new(container, ctx, {
		title = "Place Audit",
		subtitle = "Find and clean clutter",
		help = "Run audit is read-only. Click a row to select those instances. Fix buttons ask first and are one undo step. "
			.. "Unanchored parts inside NPC rigs / accessories are not reported. Duplicates = same class, CFrame and size (the first copy is kept).",
	})

	local o = { minY = -50 }
	local report: any = nil

	local aBody = kit:section("Audit")
	kit:number(aBody, "Below Y", o.minY, function(v)
		o.minY = v
	end, { min = -100000, max = 100000, step = 1, tooltip = "Parts whose centre is lower than this are reported" })
	local runAudit
	kit:buttons(aBody, {
		{
			text = "Run audit",
			style = "primary",
			tooltip = "Read-only scan of the whole place",
			onClick = function()
				kit:run("Place Audit", runAudit)
			end,
		},
	})
	local summary = kit:text(aBody, "Not run yet.")
	local findings = kit:list(aBody)
	local countsBody = kit:section("Instance counts", true)
	local counts = kit:list(countsBody)

	local function confirmFix(title: string, list: { Instance }, verb: string, fn: ({ Instance }) -> number, run: () -> ())
		if #list == 0 then
			ctx.toast("Nothing to fix", "info")
			return
		end
		ctx.Ui.Confirm(string.format("%s %d instance(s). Ctrl+Z undoes it.", verb, #list), function()
			kit:run(title, function()
				local n = Util.record(title, fn, list)
				run()
				return title .. ": " .. n
			end)
		end, { title = title .. "?", yes = verb, danger = verb == "Delete" })
	end

	local function render()
		kit:clearList(findings)
		kit:clearList(counts)
		if not report then
			return
		end
		local rows = {
			{ "Empty folders", report.emptyFolders, "Delete", Bnw.destroyList },
			{ "Unanchored parts (Workspace)", report.unanchored, "Anchor", Bnw.anchorList },
			{ "Backup / temp folders", report.backups, "Delete", Bnw.destroyList },
			{ "Duplicate overlapping parts", report.duplicates, "Delete", Bnw.destroyList },
			{ "Parts below Y " .. report.minY, report.belowY, "Delete", Bnw.destroyList },
		}
		for i, row in rows do
			local list = row[2]
			local sample = {}
			for k = 1, math.min(3, #list) do
				table.insert(sample, list[k].Name)
			end
			kit:resultRow(findings, i * 2 - 1, row[1], if #list > 0 then table.concat(sample, ", ") .. (if #list > 3 then " ..." else "") else "none", tostring(#list), list)
			if #list > 0 then
				local holder = ctx.Ui.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = i * 2, Parent = findings })
				ctx.Ui.new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = holder })
				kit:buttons(holder, {
					{
						text = row[3] .. " " .. #list,
						style = if row[3] == "Delete" then "danger" else "secondary",
						tooltip = row[3] .. " all " .. string.lower(row[1]),
						onClick = function()
							confirmFix(row[1], list, row[3], row[4], runAudit)
						end,
					},
				})
			end
		end
		local order = 0
		for _, svc in report.services do
			order += 1
			kit:resultRow(counts, order, svc.name, nil, tostring(svc.count), nil)
			for k = 1, math.min(8, #svc.children) do
				local child = svc.children[k]
				order += 1
				kit:resultRow(counts, order, "    " .. child.name, child.className, tostring(child.count), { child.instance })
			end
		end
	end

	runAudit = function()
		summary.Text = "Auditing..."
		report = Bnw.audit({ minY = o.minY })
		local issues = #report.emptyFolders + #report.unanchored + #report.backups + #report.duplicates + #report.belowY
		summary.Text = string.format("%d finding(s). Click a row to select.", issues)
		summary.TextColor3 = if issues > 0 then C.warning else C.success
		render()
	end

	return {
		destroy = function()
			kit:destroy()
		end,
	}
end

return Audit
