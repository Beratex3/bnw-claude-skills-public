-- Scripted By 13xBlister Discord Acc:Berqt1
-- Migration Helper (moving the game to a GROUP universe):
--   (a) Inventory: every asset id the place uses (properties, scripts, Values, attributes) with where it is used,
--       as JSON / CSV to copy, or POSTed to the local helper (tools/migrate/migrate_to_group.py serve).
--   (b) Apply an id map (old -> new, + GameIds / MenuConfig key sets) with a DRY RUN preview, then apply (one undo).
--   (c) Check ReplicatedStorage.GameIds / MenuConfig for ids that still point to the old user-owned universe.

local Migration = {
	id = "migration",
	title = "Migration",
	icon = "migration",
	order = 16,
	tip = "Asset id inventory, id map apply (dry run first), GameIds check for the group move",
}

local MAX_TEXT = 180000
local MAX_ROWS = 200

function Migration.mount(container: Frame, ctx: any)
	local B = ctx.Build
	local Bnw, Util = B.Bnw, B.Util
	local C = ctx.Theme.color
	local kit = B.ToolKit.new(container, ctx, {
		title = "Migration Helper",
		subtitle = "Group move: inventory, id map, GameIds",
		help = "Move day: 1) Export the inventory (Send to helper, or copy). 2) python tools/migrate/migrate_to_group.py "
			.. "re-uploads under the group and writes idmap.json. 3) Load it here (From helper or paste), Dry run, check the "
			.. "preview, Apply. 4) Check GameIds until nothing is OLD. See MOVE_DAY.md.",
	})

	local server = Bnw.DEFAULT_SERVER

	local srvBody = kit:section("Helper server")
	local _, serverCtl = ctx.Ui.TextField(srvBody, {
		label = "URL",
		value = server,
		mono = true,
		layoutOrder = B.ToolKit.nextIn(srvBody),
		onChange = function(v)
			server = (string.gsub(v, "/+$", ""))
		end,
	})
	kit:text(srvBody, "python tools/migrate/migrate_to_group.py serve  (127.0.0.1 only). Studio asks once to allow the plugin's HTTP access.")
	kit:buttons(srvBody, {
		{
			text = "Test",
			onClick = function()
				local ok, body = Bnw.get(server, "/ping")
				if ok then
					ctx.toast("Helper online: " .. string.sub(tostring(body), 1, 80), "success")
				else
					ctx.toast("No helper at " .. server .. " (" .. string.sub(tostring(body), 1, 80) .. ")", "error", 4)
				end
			end,
		},
	})

	-- (a) Inventory ----------------------------------------------------------------------------------
	local iBody = kit:section("1. Asset inventory")
	local invInfo = kit:text(iBody, "Scans every service (Workspace too).")
	local invFormat = "json"
	local lastJson, lastCsv = "", ""
	kit:chips(iBody, { { id = "json", label = "JSON" }, { id = "csv", label = "CSV" } }, invFormat, function(v)
		invFormat = v
	end)
	local invBox = kit:textArea(iBody, 150, "Inventory appears here: click inside, Ctrl+A, Ctrl+C")
	local function showInv()
		local text = if invFormat == "csv" then lastCsv else lastJson
		if #text > MAX_TEXT then
			invBox.Text = string.sub(text, 1, MAX_TEXT) .. "\n... (cut: " .. #text .. " characters; use Send to helper for the full file)"
		else
			invBox.Text = text
		end
	end
	kit:buttons(iBody, {
		{
			text = "Scan",
			style = "primary",
			tooltip = "Read-only: lists every asset id and where it is used",
			onClick = function()
				kit:run("Inventory", function()
					invInfo.Text = "Scanning..."
					local inv, json, csv = Bnw.inventory()
					lastJson, lastCsv = json, csv
					invInfo.Text = string.format("%d ids in %d instances (%d scripts). Place %d, universe %d, %s %d.",
						inv.stats.ids, inv.stats.instances, inv.stats.scripts, inv.placeId, inv.gameId, inv.creatorType, inv.creatorId)
					showInv()
					return inv.stats.ids .. " asset ids found"
				end)
			end,
		},
		{
			text = "Show " .. "JSON/CSV",
			tooltip = "Switch the box to the chosen format",
			onClick = showInv,
		},
		{
			text = "Send to helper",
			tooltip = "POST the JSON to <URL>/inventory (saved as tools/migrate/state/inventory.json)",
			onClick = function()
				kit:run("Send inventory", function()
					assert(lastJson ~= "", "Scan first")
					local ok, body = Bnw.post(server, "/inventory", lastJson)
					assert(ok, "helper not reachable: " .. tostring(body))
					return "Sent (" .. #lastJson .. " bytes)"
				end)
			end,
		},
	}, 3)

	-- (b) Apply an id map ----------------------------------------------------------------------------
	local mBody = kit:section("2. Apply id map")
	kit:text(mBody, "Paste idmap.json ({\"map\":{old:new}, \"decals\":{...}, \"set\":{\"GameIds\":{...}}}) or a flat {old:new}. "
		.. "Decal ids are turned into image ids (InsertService) before swapping.")
	local mapBox = kit:textArea(mBody, 110, "{ \"map\": { \"93525150310549\": \"<new id>\" } }")
	local o = { includeWorkspace = true }
	kit:toggle(mBody, "Include Workspace", o.includeWorkspace, function(v)
		o.includeWorkspace = v
	end, "Workspace holds e.g. AnimationLibrary emote copies and map decals")
	local mapInfo = kit:text(mBody, "")
	local preview = kit:list(mBody)
	local lastDry: any = nil

	local function showReport(rep: any)
		kit:clearList(preview)
		mapInfo.Text = string.format(
			"%s%d ids: %d properties, %d Values, %d attributes, %d scripts (%d replacements). Decals resolved %d, failed %d.",
			if rep.dryRun then "DRY RUN  " else "APPLIED  ",
			rep.ids, rep.props, rep.values, rep.attributes, rep.scripts, rep.scriptHits, rep.decals.resolved, #rep.decals.failed
		)
		mapInfo.TextColor3 = if rep.dryRun then C.accentText else C.success
		local order = 0
		for _, s in rep.sets do
			order += 1
			kit:resultRow(preview, order, s.module .. "." .. tostring(s.key), tostring(s.old or "") .. " -> " .. tostring(s.new or ""), s.status, nil)
		end
		for i, ch in rep.changes do
			if i > MAX_ROWS then
				break
			end
			order += 1
			kit:resultRow(preview, order, ch.path .. "  " .. ch.what, ch.before .. (if ch.after ~= "" then "  ->  " .. ch.after else ""), nil, nil)
		end
	end

	local function spec()
		return Bnw.parseMapJson(mapBox.Text)
	end

	kit:buttons(mBody, {
		{
			text = "From helper",
			tooltip = "GET <URL>/idmap (tools/migrate/out/idmap.json)",
			onClick = function()
				kit:run("Load id map", function()
					local ok, body = Bnw.get(server, "/idmap")
					assert(ok, "helper not reachable: " .. tostring(body))
					mapBox.Text = body
					lastDry = nil
					return "Loaded " .. spec().count .. " ids"
				end)
			end,
		},
		{
			text = "Dry run",
			style = "primary",
			tooltip = "Counts and lists what would change; nothing is written",
			onClick = function()
				kit:run("Dry run", function()
					local rep = Bnw.applyMap(spec(), { dryRun = true, includeWorkspace = o.includeWorkspace })
					lastDry = mapBox.Text
					showReport(rep)
					return nil
				end)
			end,
		},
		{
			text = "Apply",
			style = "danger",
			tooltip = "Writes the new ids (one undo step). Run a dry run of the same map first.",
			onClick = function()
				if lastDry ~= mapBox.Text then
					ctx.toast("Run a Dry run of this exact map first", "warning", 4)
					return
				end
				ctx.Ui.Confirm("Every old id in the map is replaced across the place (scripts included). Ctrl+Z undoes it. Save the place afterwards.", function()
					kit:run("Apply id map", function()
						local rep = Util.record("Migration apply", Bnw.applyMap, spec(), { dryRun = false, includeWorkspace = o.includeWorkspace })
						showReport(rep)
						lastDry = nil
						return "Applied"
					end)
				end, { title = "Apply the id map?", yes = "Apply", danger = true })
			end,
		},
	}, 3)

	-- (c) GameIds check ------------------------------------------------------------------------------
	local gBody = kit:section("3. GameIds / MenuConfig check")
	local gInfo = kit:text(gBody, "Reads ReplicatedStorage.GameIds (Tokyo) and MenuConfig (menu place). Old ids come from the map's old_ids (or the defaults).")
	local gRows = kit:list(gBody)
	kit:buttons(gBody, {
		{
			text = "Check",
			style = "primary",
			tooltip = "Read-only",
			onClick = function()
				kit:run("GameIds check", function()
					local s = nil
					if string.find(mapBox.Text, "%S") then
						local ok, parsed = pcall(Bnw.parseMapJson, mapBox.Text)
						s = if ok then parsed else nil
					end
					local rep = Bnw.checkIds(s)
					gInfo.Text = string.format("This place: %d, universe %d, owner %s %d.  %d value(s) need attention.",
						rep.placeId, rep.gameId, rep.creatorType, rep.creatorId, rep.problems)
					gInfo.TextColor3 = if rep.problems > 0 then C.warning else C.success
					kit:clearList(gRows)
					for i, row in rep.rows do
						kit:resultRow(gRows, i, row.module .. "." .. row.path .. " = " .. row.value, if row.note ~= "" then row.note else nil, row.status, nil)
					end
					return nil
				end)
			end,
		},
	})

	return {
		destroy = function()
			kit:destroy()
		end,
	}
end

return Migration
