-- Scripted By 13xBlister Discord Acc:Berqt1
-- Rebuilds the Yuno Editor plugin model from the extracted sources (Lune 0.11).
--   lune run rebuild.luau <original.rbxm> <srcRoot> <out.rbxm>
-- Replaces the Source of every script that has a file in <srcRoot>, and adds a ModuleScript for every
-- <Name>.ModuleScript.luau file that has no instance yet (its folder path must exist in the model).
-- Never point <out.rbxm> into %LOCALAPPDATA%\Roblox\Plugins (Studio hot-reloads that folder).
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local inFile, srcRoot, outFile = process.args[1], process.args[2], process.args[3]
assert(inFile and srcRoot and outFile, "usage: lune run rebuild.luau <original.rbxm> <srcRoot> <out.rbxm>")
assert(not string.find(string.lower(outFile), "roblox[/\\]plugins"), "refusing to write into the Roblox Plugins folder")

local roots = roblox.deserializeModel(fs.readFile(inFile))
local seen: { [string]: boolean } = {}
local byPath: { [string]: any } = {}
local replaced, added = 0, 0

local function walk(inst, path: string)
	local p = path .. "/" .. inst.Name
	byPath[p] = inst
	if inst:IsA("LuaSourceContainer") then
		local f = srcRoot .. path .. "/" .. inst.Name .. "." .. inst.ClassName .. ".luau"
		seen[f] = true
		if fs.isFile(f) then
			local src = fs.readFile(f)
			if src ~= inst.Source then
				inst.Source = src
				replaced += 1
				print("updated", p)
			end
		else
			print("WARNING no source file for", p)
		end
	end
	for _, c in inst:GetChildren() do
		walk(c, p)
	end
end
for _, r in roots do
	walk(r, "")
end

local function scan(dir: string, rel: string)
	for _, name in fs.readDir(dir) do
		local full = dir .. "/" .. name
		if fs.isDir(full) then
			scan(full, rel .. "/" .. name)
		elseif not seen[srcRoot .. rel .. "/" .. name] then
			local inst, cls = string.match(name, "^(.+)%.(%w+)%.luau$")
			assert(cls == "ModuleScript", "new file is not a ModuleScript: " .. full)
			local parent = byPath[rel]
			assert(parent, "no instance for folder " .. rel)
			local m = roblox.Instance.new("ModuleScript")
			m.Name = inst
			m.Source = fs.readFile(full)
			m.Parent = parent
			added += 1
			print("added", rel .. "/" .. inst)
		end
	end
end
scan(srcRoot, "")

fs.writeFile(outFile, roblox.serializeModel(roots))
print(string.format("replaced=%d added=%d -> %s", replaced, added, outFile))
