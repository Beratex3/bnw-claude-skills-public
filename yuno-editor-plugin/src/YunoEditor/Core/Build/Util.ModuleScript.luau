-- Scripted By 13xBlister Discord Acc:Berqt1
-- Shared helpers of the Yuno Editor builder tools (Core/Build). No UI here: the tool sections and the
-- programmatic API (Core/Build/Api) both use these.
--
--   Util.record(name, fn, ...) -> ...         runs fn as ONE undo step (ChangeHistoryService); a failing fn is
--                                             cancelled (its changes are reverted) and the error is re-raised.
--                                             Inside an already open recording it just runs fn.
--   Util.begin(name) -> id? / Util.finish(id, commit)   manual recording (brush strokes, handle drags)
--   Util.list(x) -> { Instance }              nil -> current Selection, Instance -> { x }, table -> x
--   Util.parts(list) -> { BasePart }          parts in the list and inside its models / folders (no dupes)
--   Util.roots(list) -> { PVInstance }        top-most parts / models (an item inside another listed item is dropped)
--   Util.normalId(x) -> Enum.NormalId         accepts Enum.NormalId, "Top", "top", "+Y", "-Z" ...
--   Util.axis(x) -> Vector3                   "X" | "-Y" | Vector3 | Enum.Axis | Enum.NormalId -> unit vector
--   Util.faceNormal(cf, normalId) -> Vector3  world normal of a face of a box with frame cf
--   Util.closestFace(cf, worldDir) -> Enum.NormalId
--   Util.faceCorners(cf, size, normalId) -> { Vector3 } (4, in order around the face)
--   Util.bounds(parts, orientation: CFrame?) -> (CFrame, Vector3)   oriented bounding box
--   Util.snap(value, increment) -> number
--   Util.copyLook(from, to)                   Material, MaterialVariant, Color, Transparency, Reflectance
--   Util.newPart(props?) -> Part              anchored, smooth surfaces
--   Util.rayParams(exclude?) -> RaycastParams one shared, reused object (Exclude filter)
--   Util.raycast(origin, direction, exclude?) -> RaycastResult?
--   Util.clone(inst) -> Instance              clone even when Archivable = false
--   Util.folder(name, parent?) -> Folder      finds or creates a Folder (Workspace by default)
--   Util.scaleAround(inst, pivot: Vector3, factor)
--   Util.rng                                  shared Random

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local Selection = game:GetService("Selection")

local Util = {}

Util.rng = Random.new()

Util.FACES = {
	Enum.NormalId.Right,
	Enum.NormalId.Left,
	Enum.NormalId.Top,
	Enum.NormalId.Bottom,
	Enum.NormalId.Back,
	Enum.NormalId.Front,
}

-- Undo --------------------------------------------------------------------------------------------

function Util.begin(name: string): string?
	local ok, id = pcall(ChangeHistoryService.TryBeginRecording, ChangeHistoryService, "Yuno: " .. name)
	return if ok then id else nil
end

function Util.finish(id: string?, commit: boolean?)
	if id then
		pcall(
			ChangeHistoryService.FinishRecording,
			ChangeHistoryService,
			id,
			if commit == false then Enum.FinishRecordingOperation.Cancel else Enum.FinishRecordingOperation.Commit
		)
	end
end

function Util.record(name: string, fn: (...any) -> ...any, ...: any): ...any
	local id = Util.begin(name)
	local result = table.pack(pcall(fn, ...))
	Util.finish(id, result[1])
	if not result[1] then
		error(result[2], 0)
	end
	return table.unpack(result, 2, result.n)
end

-- Instances ---------------------------------------------------------------------------------------

function Util.list(value: any): { Instance }
	if value == nil then
		return Selection:Get()
	elseif typeof(value) == "Instance" then
		return { value }
	elseif type(value) == "table" then
		local out = {}
		for _, item in value do
			if typeof(item) == "Instance" then
				table.insert(out, item)
			end
		end
		return out
	end
	error("expected an Instance or a list of Instances, got " .. typeof(value), 0)
end

function Util.parts(list: { Instance }): { BasePart }
	local out, seen = {}, {}
	local function add(p: Instance)
		if p:IsA("BasePart") and not seen[p] and not p:IsA("Terrain") then
			seen[p] = true
			table.insert(out, p)
		end
	end
	for _, inst in list do
		add(inst)
		if not inst:IsA("BasePart") then
			for _, d in inst:GetDescendants() do
				add(d)
			end
		end
	end
	return out
end

function Util.roots(list: { Instance }): { PVInstance }
	local set = {}
	for _, inst in list do
		if inst:IsA("PVInstance") and not inst:IsA("Terrain") and inst ~= workspace then
			set[inst] = true
		end
	end
	local out = {}
	for inst in set do
		local covered = false
		local parent = inst.Parent
		while parent do
			if set[parent] then
				covered = true
				break
			end
			parent = parent.Parent
		end
		if not covered then
			table.insert(out, inst)
		end
	end
	-- keep the caller's order where possible
	table.sort(out, function(a, b)
		return (table.find(list, a) or 0) < (table.find(list, b) or 0)
	end)
	return out
end

function Util.clone(inst: Instance): Instance
	local was = inst.Archivable
	inst.Archivable = true
	local copy = inst:Clone()
	inst.Archivable = was
	copy.Archivable = true
	return copy
end

function Util.folder(name: string, parent: Instance?): Folder
	local holder = parent or workspace
	local found = holder:FindFirstChild(name)
	if found and found:IsA("Folder") then
		return found
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = holder
	return folder
end

function Util.newPart(props: { [string]: any }?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props or {} do
		(part :: any)[key] = value
	end
	return part
end

function Util.copyLook(from: BasePart?, to: BasePart)
	if not from then
		return
	end
	to.Material = from.Material
	pcall(function()
		to.MaterialVariant = from.MaterialVariant
	end)
	to.Color = from.Color
	to.Transparency = from.Transparency
	to.Reflectance = from.Reflectance
end

-- Geometry ----------------------------------------------------------------------------------------

local NAMED: { [string]: Enum.NormalId } = {
	right = Enum.NormalId.Right,
	left = Enum.NormalId.Left,
	top = Enum.NormalId.Top,
	bottom = Enum.NormalId.Bottom,
	back = Enum.NormalId.Back,
	front = Enum.NormalId.Front,
	["+x"] = Enum.NormalId.Right,
	["x"] = Enum.NormalId.Right,
	["-x"] = Enum.NormalId.Left,
	["+y"] = Enum.NormalId.Top,
	["y"] = Enum.NormalId.Top,
	["-y"] = Enum.NormalId.Bottom,
	["+z"] = Enum.NormalId.Back,
	["z"] = Enum.NormalId.Back,
	["-z"] = Enum.NormalId.Front,
}

function Util.normalId(value: any): Enum.NormalId
	if typeof(value) == "EnumItem" and value.EnumType == Enum.NormalId then
		return value
	end
	if type(value) == "string" then
		local id = NAMED[string.lower(value)]
		if id then
			return id
		end
	end
	error("unknown face " .. tostring(value) .. " (use Top, Bottom, Left, Right, Front, Back or +X/-X/+Y/-Y/+Z/-Z)", 0)
end

function Util.axis(value: any): Vector3
	if typeof(value) == "Vector3" then
		return if value.Magnitude > 0 then value.Unit else Vector3.yAxis
	end
	if typeof(value) == "EnumItem" then
		if value.EnumType == Enum.Axis then
			return Vector3.FromAxis(value)
		elseif value.EnumType == Enum.NormalId then
			return Vector3.FromNormalId(value)
		end
	end
	return Vector3.FromNormalId(Util.normalId(value))
end

function Util.faceNormal(cf: CFrame, normalId: Enum.NormalId): Vector3
	return cf:VectorToWorldSpace(Vector3.FromNormalId(normalId))
end

function Util.closestFace(cf: CFrame, direction: Vector3): Enum.NormalId
	local best, bestDot = Enum.NormalId.Top, -math.huge
	for _, id in Util.FACES do
		local d = Util.faceNormal(cf, id):Dot(direction)
		if d > bestDot then
			best, bestDot = id, d
		end
	end
	return best
end

-- The 4 corners of a face, going around it.
function Util.faceCorners(cf: CFrame, size: Vector3, normalId: Enum.NormalId): { Vector3 }
	local n = Vector3.FromNormalId(normalId)
	local half = size / 2
	-- two in-face axes
	local u = if math.abs(n.X) > 0.5 then Vector3.yAxis else Vector3.xAxis
	local v = n:Cross(u)
	v = Vector3.new(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
	local center = n * half
	local hu, hv = u * half, v * half
	local local4 = { center + hu + hv, center + hu - hv, center - hu - hv, center - hu + hv }
	local out = {}
	for i, p in local4 do
		out[i] = cf:PointToWorldSpace(p)
	end
	return out
end

function Util.bounds(parts: { BasePart }, orientation: CFrame?): (CFrame, Vector3)
	if #parts == 0 then
		return CFrame.identity, Vector3.zero
	end
	local frame = orientation and orientation.Rotation or CFrame.identity
	local minV = Vector3.one * math.huge
	local maxV = -Vector3.one * math.huge
	for _, part in parts do
		local cf, half = part.CFrame, part.Size / 2
		for x = -1, 1, 2 do
			for y = -1, 1, 2 do
				for z = -1, 1, 2 do
					local p = frame:PointToObjectSpace(cf:PointToWorldSpace(Vector3.new(x, y, z) * half))
					minV = minV:Min(p)
					maxV = maxV:Max(p)
				end
			end
		end
	end
	local center = frame:PointToWorldSpace((minV + maxV) / 2)
	return CFrame.new(center) * frame, maxV - minV
end

function Util.snap(value: number, increment: number?): number
	if not increment or increment <= 0 then
		return value
	end
	return math.round(value / increment) * increment
end

function Util.scaleAround(inst: Instance, pivot: Vector3, factor: number)
	if factor == 1 then
		return
	end
	if inst:IsA("Model") then
		local before = inst:GetPivot()
		inst:ScaleTo(inst:GetScale() * factor)
		local moved = pivot + (before.Position - pivot) * factor
		inst:PivotTo(before.Rotation + moved)
	elseif inst:IsA("BasePart") then
		local cf = inst.CFrame
		inst.Size = inst.Size * factor
		inst.CFrame = cf.Rotation + (pivot + (cf.Position - pivot) * factor)
	end
end

-- Raycasts ----------------------------------------------------------------------------------------

local sharedParams = RaycastParams.new()
sharedParams.FilterType = Enum.RaycastFilterType.Exclude
sharedParams.IgnoreWater = false

function Util.rayParams(exclude: { Instance }?, ignoreWater: boolean?): RaycastParams
	sharedParams.FilterDescendantsInstances = exclude or {}
	sharedParams.IgnoreWater = ignoreWater == true
	return sharedParams
end

function Util.raycast(origin: Vector3, direction: Vector3, exclude: { Instance }?, ignoreWater: boolean?): RaycastResult?
	return workspace:Raycast(origin, direction, Util.rayParams(exclude, ignoreWater))
end

return Util
