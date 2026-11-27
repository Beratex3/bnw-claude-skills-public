-- Scripted By 13xBlister Discord Acc:Berqt1
-- Surface textures for Easy Texture: free Creator Store decals resolved to their image ids
-- (checked in Studio with InsertService:LoadAsset), plus helpers for MaterialVariants and custom ids.
--
--   Catalog.categories                       { "All", "Brick", ... }
--   Catalog.list(category?) -> { Entry }      Entry = { id, name, category, decal }
--   Catalog.materialVariants() -> { string }  MaterialVariant names in MaterialService
--   Catalog.resolve(id) -> string             "rbxassetid://<image>": a Decal asset id is turned into its image id
--                                             (InsertService), an image id is returned as it is

local InsertService = game:GetService("InsertService")
local MaterialService = game:GetService("MaterialService")

local Catalog = {}

export type Entry = { id: string, name: string, category: string, decal: number }

Catalog.categories = { "All", "Brick", "Stone", "Concrete", "Wood", "Tiles", "Metal", "Roof", "Road", "Nature" }

Catalog.entries = {
	{ id = "rbxassetid://776946459", name = "Red Brick", category = "Brick", decal = 776946464 },
	{ id = "rbxassetid://15620953131", name = "Grey Brick", category = "Brick", decal = 15620953153 },
	{ id = "rbxassetid://931769168", name = "Cinder Block", category = "Brick", decal = 931769171 },
	{ id = "rbxassetid://6740514463", name = "Masonry", category = "Stone", decal = 6740514470 },
	{ id = "rbxassetid://1144137798", name = "Medieval Wall", category = "Stone", decal = 1144137800 },
	{ id = "rbxassetid://5419844700", name = "Cobblestone", category = "Stone", decal = 5419844712 },
	{ id = "rbxassetid://11383060593", name = "Cobblestone Street", category = "Stone", decal = 11383060605 },
	{ id = "rbxassetid://96554931", name = "Concrete", category = "Concrete", decal = 96554932 },
	{ id = "rbxassetid://136513881", name = "Concrete 2", category = "Concrete", decal = 136513882 },
	{ id = "rbxassetid://4761962186", name = "Concrete 3", category = "Concrete", decal = 4761962193 },
	{ id = "rbxassetid://778928933", name = "Concrete 4", category = "Concrete", decal = 778928938 },
	{ id = "rbxassetid://4608235913", name = "Wood Planks", category = "Wood", decal = 4608235921 },
	{ id = "rbxassetid://1376511676", name = "Wooden Planks 2", category = "Wood", decal = 1376511680 },
	{ id = "rbxassetid://2859045471", name = "Hardwood", category = "Wood", decal = 2859045477 },
	{ id = "rbxassetid://180558594", name = "Floor Tiles", category = "Tiles", decal = 180558595 },
	{ id = "rbxassetid://2155311451", name = "Floor Tiles 2", category = "Tiles", decal = 2155311463 },
	{ id = "rbxassetid://11068456527", name = "Travertine Tiles", category = "Tiles", decal = 11068456549 },
	{ id = "rbxassetid://5419910007", name = "Sterile Tiles", category = "Tiles", decal = 5419910032 },
	{ id = "rbxassetid://5419824291", name = "Floor Plate", category = "Metal", decal = 5419824318 },
	{ id = "rbxassetid://5419827317", name = "Metal Plate", category = "Metal", decal = 5419827342 },
	{ id = "rbxassetid://1497101270", name = "Wooden Shingles", category = "Roof", decal = 1497101291 },
	{ id = "rbxassetid://14755402982", name = "Shingles", category = "Roof", decal = 14755403002 },
	{ id = "rbxassetid://14755353404", name = "Shingles 2", category = "Roof", decal = 14755353431 },
	{ id = "rbxassetid://15297542972", name = "Asphalt", category = "Road", decal = 15297542981 },
	{ id = "rbxassetid://97753996575436", name = "Tarmac", category = "Road", decal = 87840019421269 },
	{ id = "rbxassetid://293008056", name = "Gravel", category = "Road", decal = 293008057 },
	{ id = "rbxassetid://7568838412", name = "Grass", category = "Nature", decal = 7568838452 },
	{ id = "rbxassetid://8386665917", name = "Realistic Grass", category = "Nature", decal = 8386665943 },
	{ id = "rbxassetid://230613909", name = "Grass 2", category = "Nature", decal = 230613910 },
	{ id = "rbxassetid://456403759", name = "Grass 3", category = "Nature", decal = 456403761 },
}

function Catalog.list(category: string?): { Entry }
	if category == nil or category == "All" then
		return Catalog.entries
	end
	local out = {}
	for _, e in Catalog.entries do
		if e.category == category then
			table.insert(out, e)
		end
	end
	return out
end

function Catalog.materialVariants(): { string }
	local names = {}
	for _, d in MaterialService:GetDescendants() do
		if d:IsA("MaterialVariant") and not table.find(names, d.Name) then
			table.insert(names, d.Name)
		end
	end
	table.sort(names)
	return names
end

local resolved: { [string]: string } = {}

function Catalog.resolve(value: any): string
	local text = tostring(value or "")
	local digits = string.match(text, "(%d+)%s*$")
	if not digits then
		return text
	end
	if resolved[digits] then
		return resolved[digits]
	end
	for _, e in Catalog.entries do
		if tostring(e.decal) == digits then
			return e.id
		end
	end
	local result = "rbxassetid://" .. digits
	-- a Decal asset holds the image id inside it; images are returned unchanged
	local ok, model = pcall(InsertService.LoadAsset, InsertService, tonumber(digits))
	if ok and model then
		local decal = model:FindFirstChildWhichIsA("Decal", true)
		if decal and decal.Texture ~= "" then
			result = decal.Texture
		end
		model:Destroy()
	end
	resolved[digits] = result
	return result
end

return Catalog
