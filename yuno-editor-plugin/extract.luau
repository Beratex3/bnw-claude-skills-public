local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local out = process.args[1]
local model = roblox.deserializeModel(fs.readFile(out .. "/YunoEditor.rbxm"))
local tree = {}
local count, lines = 0, 0
local function safe(n) return (string.gsub(n, "[<>:\"/\|%?%*]", "_")) end
local function walk(inst, path, depth)
	local p = path .. "/" .. safe(inst.Name)
	local extra = ""
	if inst:IsA("LuaSourceContainer") then
		local src = inst.Source
		local _, n = string.gsub(src, "\n", "")
		n += 1
		count += 1; lines += n
		local dir = out .. "/src" .. path
		fs.writeDir(dir)
		fs.writeFile(dir .. "/" .. safe(inst.Name) .. "." .. inst.ClassName .. ".luau", src)
		extra = string.format(" [%d lines]", n)
	elseif inst:IsA("ValueBase") then
		local ok, v = pcall(function() return tostring(inst.Value) end)
		extra = " = " .. (ok and v or "?")
	end
	table.insert(tree, string.rep("  ", depth) .. inst.Name .. " (" .. inst.ClassName .. ")" .. extra)
	for _, c in inst:GetChildren() do walk(c, p, depth + 1) end
end
for _, root in model do walk(root, "", 0) end
fs.writeFile(out .. "/TREE.txt", table.concat(tree, "\n") .. string.format("\n\nScripts: %d  Lines: %d\n", count, lines))
print(count, lines)
