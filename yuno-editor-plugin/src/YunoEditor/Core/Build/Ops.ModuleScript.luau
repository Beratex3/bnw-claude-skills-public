-- Scripted By 13xBlister Discord Acc:Berqt1
-- Building operations of the Yuno Editor (F3X-style building tools, Easy Texture, Part to Water).
-- Plain functions: they change instances but do NOT record undo themselves; Core/Build/Api and the
-- sections wrap them in Util.record. Every function returns the instances it created or changed.
--
--   Ops.move(list, offset: Vector3, space? "world"|"local") -> roots
--   Ops.rotate(list, axis, degrees, pivot: Vector3?, space?) -> roots   (around the selection centre by default)
--   Ops.resize(parts, face, delta, both?: boolean) -> parts               (keeps the opposite face where it is)
--   Ops.setProperty(parts, property, value) -> parts
--   Ops.paint(parts, Color3) / Ops.material(parts, Enum.Material|string, variant?) / Ops.surface(parts, type, face?)
--   Ops.anchor(parts, on) / Ops.collide(parts, on) / Ops.transparency(parts, n) / Ops.reflectance(parts, n)
--   Ops.weld(parts) -> { WeldConstraint }       every part welded to the first one
--   Ops.unweld(parts) -> { removed joint count }
--   Ops.group(list, name?) -> Model             Ops.ungroup(models) -> { Instance } (the freed children)
--   Ops.duplicate(list, offset: Vector3?) -> { Instance }
--   Ops.delete(list) -> number
--   Ops.add(parts, kind, props?) -> { Instance } kind = Mesh | Decal | Texture | PointLight | SpotLight |
--                                                SurfaceLight | Fire | Smoke | Sparkles | Attachment
--   Ops.texture(parts, opts) -> { Texture | Decal }
--   Ops.toWater(parts, opts) -> { filled: number, removed: number }

local Util = require(script.Parent:WaitForChild("Util"))

local Ops = {}

-- Transform ---------------------------------------------------------------------------------------

function Ops.move(list: { Instance }, offset: Vector3, space: string?): { PVInstance }
	local roots = Util.roots(list)
	for _, root in roots do
		local pivot = root:GetPivot()
		local delta = if space == "local" then pivot:VectorToWorldSpace(offset) else offset
		root:PivotTo(pivot + delta)
	end
	return roots
end

function Ops.rotate(list: { Instance }, axis: any, degrees: number, pivot: Vector3?, space: string?): { PVInstance }
	local roots = Util.roots(list)
	if #roots == 0 then
		return roots
	end
	local parts = Util.parts(roots)
	local center = pivot
	if not center then
		local cf = Util.bounds(parts)
		center = cf.Position
	end
	local worldAxis = Util.axis(axis)
	if space == "local" and roots[1] then
		worldAxis = roots[1]:GetPivot():VectorToWorldSpace(worldAxis)
	end
	local rotation = CFrame.fromAxisAngle(worldAxis, math.rad(degrees))
	local around = CFrame.new(center :: Vector3) * rotation * CFrame.new(-(center :: Vector3))
	for _, root in roots do
		root:PivotTo(around * root:GetPivot())
	end
	return roots
end

function Ops.resize(parts: { BasePart }, face: any, delta: number, both: boolean?): { BasePart }
	local id = Util.normalId(face)
	local n = Vector3.FromNormalId(id)
	local axisMask = Vector3.new(math.abs(n.X), math.abs(n.Y), math.abs(n.Z))
	for _, part in Util.parts(parts) do
		local grow = if both then delta * 2 else delta
		local size = part.Size + axisMask * grow
		size = size:Max(Vector3.one * 0.001)
		local actual = (size - part.Size):Dot(axisMask)
		local cf = part.CFrame
		part.Size = size
		if not both then
			part.CFrame = cf * CFrame.new(n * actual / 2)
		else
			part.CFrame = cf
		end
	end
	return parts
end

-- Properties --------------------------------------------------------------------------------------

function Ops.setProperty(parts: { BasePart }, property: string, value: any): { BasePart }
	local list = Util.parts(parts)
	for _, part in list do
		local ok, err = pcall(function()
			(part :: any)[property] = value
		end)
		if not ok then
			error("could not set " .. property .. ": " .. tostring(err), 0)
		end
	end
	return list
end

function Ops.paint(parts: { BasePart }, color: Color3): { BasePart }
	return Ops.setProperty(parts, "Color", color)
end

function Ops.material(parts: { BasePart }, material: any, variant: string?): { BasePart }
	local mat = if typeof(material) == "EnumItem" then material else (Enum.Material :: any)[material]
	local list = Ops.setProperty(parts, "Material", mat)
	if variant ~= nil then
		Ops.setProperty(list, "MaterialVariant", variant)
	end
	return list
end

function Ops.surface(parts: { BasePart }, surfaceType: any, face: any?): { BasePart }
	local st = if typeof(surfaceType) == "EnumItem" then surfaceType else (Enum.SurfaceType :: any)[surfaceType]
	local faces = if face == nil or face == "All" or face == "all" then Util.FACES else { Util.normalId(face) }
	local list = Util.parts(parts)
	for _, part in list do
		for _, id in faces do
			(part :: any)[id.Name .. "Surface"] = st
		end
	end
	return list
end

function Ops.anchor(parts: { BasePart }, on: boolean): { BasePart }
	return Ops.setProperty(parts, "Anchored", on)
end

function Ops.collide(parts: { BasePart }, on: boolean): { BasePart }
	return Ops.setProperty(parts, "CanCollide", on)
end

function Ops.transparency(parts: { BasePart }, value: number): { BasePart }
	return Ops.setProperty(parts, "Transparency", math.clamp(value, 0, 1))
end

function Ops.reflectance(parts: { BasePart }, value: number): { BasePart }
	return Ops.setProperty(parts, "Reflectance", math.clamp(value, 0, 1))
end

-- Joints / hierarchy ------------------------------------------------------------------------------

function Ops.weld(parts: { BasePart }): { WeldConstraint }
	local list = Util.parts(parts)
	local created = {}
	local base = list[1]
	if not base then
		return created
	end
	for i = 2, #list do
		local weld = Instance.new("WeldConstraint")
		weld.Name = "YunoWeld"
		weld.Part0 = base
		weld.Part1 = list[i]
		weld.Parent = list[i]
		table.insert(created, weld)
	end
	return created
end

function Ops.unweld(parts: { BasePart }): number
	local list = Util.parts(parts)
	local set = {}
	for _, part in list do
		set[part] = true
	end
	local removed = 0
	local seen = {}
	local function check(joint: Instance)
		if seen[joint] then
			return
		end
		seen[joint] = true
		local a, b
		if joint:IsA("WeldConstraint") or joint:IsA("JointInstance") then
			a, b = (joint :: any).Part0, (joint :: any).Part1
		else
			return
		end
		if (a and set[a]) or (b and set[b]) then
			joint:Destroy()
			removed += 1
		end
	end
	for _, part in list do
		for _, d in part:GetDescendants() do
			check(d)
		end
		for _, j in part:GetJoints() do
			check(j)
		end
	end
	return removed
end

function Ops.group(list: { Instance }, name: string?): Model
	local roots = Util.roots(list)
	assert(#roots > 0, "nothing to group")
	local model = Instance.new("Model")
	model.Name = name or "Group"
	model.Parent = roots[1].Parent
	for _, root in roots do
		root.Parent = model
	end
	return model
end

function Ops.ungroup(list: { Instance }): { Instance }
	local freed = {}
	for _, inst in list do
		if inst:IsA("Model") or inst:IsA("Folder") then
			local parent = inst.Parent
			for _, child in inst:GetChildren() do
				child.Parent = parent
				table.insert(freed, child)
			end
			inst:Destroy()
		end
	end
	return freed
end

function Ops.duplicate(list: { Instance }, offset: Vector3?): { Instance }
	local created = {}
	for _, root in Util.roots(list) do
		local copy = Util.clone(root) :: PVInstance
		if offset then
			copy:PivotTo(copy:GetPivot() + offset)
		end
		copy.Parent = root.Parent
		table.insert(created, copy)
	end
	return created
end

function Ops.delete(list: { Instance }): number
	local count = 0
	for _, root in Util.roots(list) do
		root:Destroy()
		count += 1
	end
	return count
end

local ADDABLE = {
	Mesh = "SpecialMesh",
	SpecialMesh = "SpecialMesh",
	Decal = "Decal",
	Texture = "Texture",
	PointLight = "PointLight",
	SpotLight = "SpotLight",
	SurfaceLight = "SurfaceLight",
	Fire = "Fire",
	Smoke = "Smoke",
	Sparkles = "Sparkles",
	Attachment = "Attachment",
}
Ops.ADDABLE = { "Mesh", "Decal", "Texture", "PointLight", "SpotLight", "SurfaceLight", "Fire", "Smoke", "Sparkles", "Attachment" }

function Ops.add(parts: { BasePart }, kind: string, props: { [string]: any }?): { Instance }
	local className = ADDABLE[kind]
	assert(className, "unknown kind " .. tostring(kind) .. " (use " .. table.concat(Ops.ADDABLE, ", ") .. ")")
	local created = {}
	for _, part in Util.parts(parts) do
		local inst = Instance.new(className)
		if className == "SpecialMesh" then
			(inst :: SpecialMesh).MeshType = Enum.MeshType.Brick
		elseif className == "Texture" then
			(inst :: Texture).StudsPerTileU = 4;
			(inst :: Texture).StudsPerTileV = 4
		end
		for key, value in props or {} do
			(inst :: any)[key] = value
		end
		inst.Parent = part
		table.insert(created, inst)
	end
	return created
end

-- Easy Texture ------------------------------------------------------------------------------------

-- opts = { texture = "rbxassetid://..." | number, faces = "all" | { face }, studsPerTile = 4 | Vector2,
--          transparency = 0, color = Color3, kind = "Texture" | "Decal", replace = true,
--          materialVariant = string?, material = Enum.Material? }
function Ops.texture(parts: { BasePart }, opts: { [string]: any }): { Instance }
	opts = opts or {}
	local list = Util.parts(parts)
	local created = {}
	local image = opts.texture
	if type(image) == "number" or (type(image) == "string" and string.match(image, "^%d+$")) then
		image = "rbxassetid://" .. tostring(image)
	end
	if opts.material then
		Ops.material(list, opts.material)
	end
	if opts.materialVariant then
		Ops.setProperty(list, "MaterialVariant", opts.materialVariant)
	end
	if not image or image == "" then
		return created
	end
	local faces = if opts.faces == nil or opts.faces == "all" or opts.faces == "All" then Util.FACES else {}
	if type(opts.faces) == "table" then
		for _, f in opts.faces do
			table.insert(faces, Util.normalId(f))
		end
	elseif opts.faces ~= nil and #faces == 0 then
		faces = { Util.normalId(opts.faces) }
	end
	local tile = opts.studsPerTile or 4
	local tileU = if typeof(tile) == "Vector2" then tile.X else tile
	local tileV = if typeof(tile) == "Vector2" then tile.Y else tile
	local className = if opts.kind == "Decal" then "Decal" else "Texture"
	for _, part in list do
		if opts.replace ~= false then
			for _, child in part:GetChildren() do
				if (child:IsA("Texture") or child:IsA("Decal")) and child:GetAttribute("YunoTexture") then
					local face = (child :: Decal).Face
					if table.find(faces, face) then
						child:Destroy()
					end
				end
			end
		end
		for _, face in faces do
			local tex = Instance.new(className) :: any
			tex.Name = "YunoTexture_" .. face.Name
			tex.Texture = image
			tex.Face = face
			tex.Transparency = opts.transparency or 0
			if opts.color then
				tex.Color3 = opts.color
			end
			if className == "Texture" then
				tex.StudsPerTileU = tileU
				tex.StudsPerTileV = tileV
				if opts.offset then
					tex.OffsetStudsU = opts.offset.X
					tex.OffsetStudsV = opts.offset.Y
				end
			end
			tex:SetAttribute("YunoTexture", true)
			tex.Parent = part
			table.insert(created, tex)
		end
	end
	return created
end

-- Removes textures / decals Easy Texture added (all of them, or only `faces`).
function Ops.clearTextures(parts: { BasePart }): number
	local removed = 0
	for _, part in Util.parts(parts) do
		for _, child in part:GetChildren() do
			if (child:IsA("Texture") or child:IsA("Decal")) and child:GetAttribute("YunoTexture") then
				child:Destroy()
				removed += 1
			end
		end
	end
	return removed
end

-- Part to Water -----------------------------------------------------------------------------------

-- opts = { material = Enum.Material.Water | "Water" | any terrain material, deleteParts = true }
function Ops.toWater(parts: { BasePart }, opts: { [string]: any }?): { filled: number, removed: number }
	local o = opts or {}
	local material = o.material or Enum.Material.Water
	if type(material) == "string" then
		material = (Enum.Material :: any)[material]
	end
	local terrain = workspace.Terrain
	local filled, removed = 0, 0
	for _, part in Util.parts(parts) do
		local cf, size = part.CFrame, part.Size
		local shape = if part:IsA("Part") then part.Shape else nil
		if shape == Enum.PartType.Ball then
			terrain:FillBall(cf.Position, math.min(size.X, size.Y, size.Z) / 2, material)
		elseif shape == Enum.PartType.Cylinder then
			-- a Part cylinder runs along its X axis, a terrain cylinder along Y
			terrain:FillCylinder(cf * CFrame.Angles(0, 0, math.rad(90)), size.X, math.min(size.Y, size.Z) / 2, material)
		elseif shape == Enum.PartType.Wedge or part:IsA("WedgePart") then
			terrain:FillWedge(cf, size, material)
		elseif part:IsA("CornerWedgePart") or shape == Enum.PartType.CornerWedge then
			terrain:FillWedge(cf, size, material)
		else
			terrain:FillBlock(cf, size, material)
		end
		filled += 1
		if o.deleteParts ~= false then
			part:Destroy()
			removed += 1
		end
	end
	return { filled = filled, removed = removed }
end

return Ops
