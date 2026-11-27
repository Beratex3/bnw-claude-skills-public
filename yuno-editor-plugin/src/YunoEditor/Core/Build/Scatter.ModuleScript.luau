-- Scripted By 13xBlister Discord Acc:Berqt1
-- Brush (scatter / erase) and Detail Placer of the Yuno Editor. Plain functions without undo recording
-- (Core/Build/Api and the sections wrap them).
--
--   Scatter.place(template, position, up, opts?) -> PVInstance   one copy standing on a surface
--        opts = { angle = degrees around `up`, scale = 1, align = true, wobble = 0, sink = 0, parent?, tag? }
--   Scatter.brush(opts) -> { PVInstance }        one brush stamp (see BRUSH_DEFAULTS)
--   Scatter.erase(opts) -> number                removes brushed items within opts.radius of opts.position
--   Scatter.stroke(folder) -> Stroke             spatial hash for a drag (spacing checks stay O(1) per item)
--   Scatter.library(folder?) -> { Instance }     detail templates (default ServerStorage.YunoDetails)
--   Scatter.placeDetail(template, where, opts?) -> PVInstance
--        where = CFrame | Vector3 (then opts.normal, default up); opts = { randomRotation = {min,max} | number,
--        scaleRange = {min,max}, scale?, angle?, align = true, parent? }

local ServerStorage = game:GetService("ServerStorage")

local Util = require(script.Parent:WaitForChild("Util"))

local Scatter = {}

Scatter.BRUSH_DEFAULTS = {
	radius = 8,
	density = 4, -- items tried per stamp
	spacing = 4, -- minimum distance between brushed items
	rotation = { 0, 360 }, -- random degrees around the surface normal
	scale = { 1, 1 }, -- random scale range
	align = true, -- stand on the surface normal (false = always world up)
	wobble = 0, -- random tilt in degrees
	sink = 0, -- push into the surface (studs)
	ignoreWater = true,
	ignoreInvisible = true,
	folderName = "YunoBrush",
}

local TAG_BRUSH = "YunoBrush"
local TAG_DETAIL = "YunoDetail"

local function pick(range: any, fallback: number): number
	if type(range) == "number" then
		return range
	elseif type(range) == "table" and type(range[1]) == "number" then
		local lo, hi = range[1], range[2] or range[1]
		if hi < lo then
			lo, hi = hi, lo
		end
		return lo + Util.rng:NextNumber() * (hi - lo)
	elseif typeof(range) == "NumberRange" then
		return range.Min + Util.rng:NextNumber() * (range.Max - range.Min)
	end
	return fallback
end
Scatter.pick = pick

-- distance from a template's pivot down to its lowest point (world-upright templates), cached
local bottomCache: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local function bottomOffset(template: PVInstance): number
	local cached = bottomCache[template]
	if cached then
		return cached
	end
	local parts = Util.parts({ template })
	local offset = 0
	if #parts > 0 then
		local box, size = Util.bounds(parts)
		offset = template:GetPivot().Position.Y - (box.Position.Y - size.Y / 2)
	end
	bottomCache[template] = offset
	return offset
end
Scatter.bottomOffset = bottomOffset

local function upFrame(position: Vector3, up: Vector3): CFrame
	local right = up:Cross(Vector3.zAxis)
	if right.Magnitude < 1e-3 then
		right = up:Cross(Vector3.xAxis)
	end
	right = right.Unit
	local back = right:Cross(up).Unit
	return CFrame.fromMatrix(position, right, up, back)
end
Scatter.upFrame = upFrame

function Scatter.place(template: Instance, position: Vector3, up: Vector3?, opts: { [string]: any }?): PVInstance
	local o = opts or {}
	assert(typeof(template) == "Instance" and template:IsA("PVInstance"), "place: template must be a part or a model")
	local surfaceUp = if o.align == false or not up then Vector3.yAxis else up.Unit
	local scale = o.scale or 1
	local frame = upFrame(position, surfaceUp) * CFrame.Angles(0, math.rad(o.angle or 0), 0)
	local wobble = o.wobble or 0
	if wobble > 0 then
		frame = frame
			* CFrame.Angles(
				math.rad(Util.rng:NextNumber(-wobble, wobble)),
				0,
				math.rad(Util.rng:NextNumber(-wobble, wobble))
			)
	end
	local lift = (bottomOffset(template :: PVInstance) - (o.sink or 0)) * scale
	local copy = Util.clone(template) :: PVInstance
	-- keep the template's own rotation relative to its pivot (it was built upright)
	local rotation = (template :: PVInstance):GetPivot().Rotation
	local target = frame * CFrame.new(0, lift, 0) * rotation
	copy:PivotTo(target)
	if scale ~= 1 then
		Util.scaleAround(copy, target.Position, scale)
	end
	if o.tag then
		copy:SetAttribute(o.tag, true)
	end
	if o.parent then
		copy.Parent = o.parent
	end
	return copy
end

-- Spatial hash of the items of one output folder, built once per drag.
export type Stroke = { folder: Instance, cell: number, cells: { [Vector3]: { Vector3 } }, add: (Vector3) -> (), near: (Vector3, number) -> boolean }

function Scatter.stroke(folder: Instance, cellSize: number?): Stroke
	local cell = math.max(cellSize or 4, 0.5)
	local cells: { [Vector3]: { Vector3 } } = {}
	local function key(p: Vector3): Vector3
		return Vector3.new(math.floor(p.X / cell), math.floor(p.Y / cell), math.floor(p.Z / cell))
	end
	local self = { folder = folder, cell = cell, cells = cells } :: any
	function self.add(p: Vector3)
		local k = key(p)
		local list = cells[k]
		if not list then
			list = {}
			cells[k] = list
		end
		table.insert(list, p)
	end
	function self.near(p: Vector3, dist: number): boolean
		local k = key(p)
		local span = math.ceil(dist / cell)
		for x = -span, span do
			for y = -span, span do
				for z = -span, span do
					local list = cells[k + Vector3.new(x, y, z)]
					if list then
						for _, q in list do
							if (q - p).Magnitude < dist then
								return true
							end
						end
					end
				end
			end
		end
		return false
	end
	for _, child in folder:GetChildren() do
		if child:IsA("PVInstance") then
			self.add(child:GetPivot().Position)
		end
	end
	return self
end

local function castSurface(origin: Vector3, direction: Vector3, exclude: { Instance }, o: { [string]: any }): RaycastResult?
	local list = table.clone(exclude)
	for _ = 1, 6 do
		local hit = Util.raycast(origin, direction, list, o.ignoreWater ~= false)
		if not hit then
			return nil
		end
		local inst = hit.Instance
		if o.ignoreInvisible ~= false and inst:IsA("BasePart") and inst.Transparency >= 0.99 then
			table.insert(list, inst)
		else
			return hit
		end
	end
	return nil
end

-- opts = BRUSH_DEFAULTS + { assets = { Instance } (required), position = Vector3 (required), normal = Vector3?,
--        parent = Folder?, exclude = { Instance }?, stroke = Stroke? }
function Scatter.brush(opts: { [string]: any }): { PVInstance }
	local o = table.clone(Scatter.BRUSH_DEFAULTS)
	for k, v in opts or {} do
		o[k] = v
	end
	assert(typeof(o.position) == "Vector3", "brush: opts.position (Vector3) is required")
	local assets = {}
	for _, a in o.assets or {} do
		if typeof(a) == "Instance" and a:IsA("PVInstance") then
			table.insert(assets, a)
		end
	end
	assert(#assets > 0, "brush: opts.assets needs at least one part or model")
	local folder = o.parent or Util.folder(o.folderName)
	local stroke = o.stroke or Scatter.stroke(folder, o.spacing)
	local normal = if typeof(o.normal) == "Vector3" and o.normal.Magnitude > 0 then o.normal.Unit else Vector3.yAxis
	local basis = upFrame(o.position, normal)
	-- never paint on brushed items: the default folder only holds them, a custom folder may also hold ground
	local exclude = {}
	if folder.Name == Scatter.BRUSH_DEFAULTS.folderName then
		table.insert(exclude, folder)
	else
		for _, child in folder:GetChildren() do
			if child:GetAttribute(TAG_BRUSH) then
				table.insert(exclude, child)
			end
		end
	end
	for _, e in o.exclude or {} do
		table.insert(exclude, e)
	end
	for _, a in assets do
		table.insert(exclude, a)
	end
	local created = {}
	for _ = 1, math.max(1, math.floor(o.density)) do
		local r = o.radius * math.sqrt(Util.rng:NextNumber())
		local theta = Util.rng:NextNumber() * math.pi * 2
		local point = basis:PointToWorldSpace(Vector3.new(math.cos(theta) * r, 0, math.sin(theta) * r))
		local hit = castSurface(point + normal * o.radius, -normal * o.radius * 2.5, exclude, o)
		if hit and not stroke.near(hit.Position, o.spacing) then
			local template = assets[Util.rng:NextInteger(1, #assets)]
			local copy = Scatter.place(template, hit.Position, hit.Normal, {
				angle = pick(o.rotation, 0),
				scale = pick(o.scale, 1),
				align = o.align,
				wobble = o.wobble,
				sink = o.sink,
				tag = TAG_BRUSH,
			})
			stroke.add(hit.Position)
			table.insert(created, copy)
		end
	end
	for _, copy in created do
		copy.Parent = folder
	end
	return created
end

-- opts = { position = Vector3, radius = 8, parent = Folder?, any = false (true: also untagged children) }
function Scatter.erase(opts: { [string]: any }): number
	assert(typeof(opts.position) == "Vector3", "erase: opts.position (Vector3) is required")
	local folder = opts.parent or workspace:FindFirstChild(Scatter.BRUSH_DEFAULTS.folderName)
	if not folder then
		return 0
	end
	local radius = opts.radius or Scatter.BRUSH_DEFAULTS.radius
	local removed = 0
	for _, child in folder:GetChildren() do
		if child:IsA("PVInstance") and (opts.any or child:GetAttribute(TAG_BRUSH)) then
			if (child:GetPivot().Position - opts.position).Magnitude <= radius then
				child:Destroy()
				removed += 1
			end
		end
	end
	return removed
end

-- Details -----------------------------------------------------------------------------------------

Scatter.LIBRARY_NAME = "YunoDetails"

function Scatter.library(folder: Instance?): { Instance }
	local source = folder or ServerStorage:FindFirstChild(Scatter.LIBRARY_NAME)
	local out = {}
	if source then
		for _, child in source:GetChildren() do
			if child:IsA("PVInstance") then
				table.insert(out, child)
			end
		end
		table.sort(out, function(a, b)
			return a.Name < b.Name
		end)
	end
	return out
end

function Scatter.placeDetail(template: Instance, where: any, opts: { [string]: any }?): PVInstance
	local o = opts or {}
	local position, up
	if typeof(where) == "CFrame" then
		position, up = where.Position, where.UpVector
	elseif typeof(where) == "Vector3" then
		position, up = where, o.normal or Vector3.yAxis
	else
		error("placeDetail: where must be a CFrame or a Vector3", 0)
	end
	local angle = o.angle
	if angle == nil then
		angle = pick(o.randomRotation, if typeof(where) == "CFrame" then 0 else 0)
		if typeof(where) == "CFrame" and o.randomRotation == nil then
			-- keep the CFrame's own heading
			local look = where.LookVector
			angle = math.deg(math.atan2(-look.X, -look.Z))
		end
	end
	local scale = o.scale or pick(o.scaleRange, 1)
	local parent = o.parent or Util.folder("YunoDetails")
	return Scatter.place(template, position, up, {
		angle = angle,
		scale = scale,
		align = o.align,
		tag = TAG_DETAIL,
		parent = parent,
	})
end

return Scatter
