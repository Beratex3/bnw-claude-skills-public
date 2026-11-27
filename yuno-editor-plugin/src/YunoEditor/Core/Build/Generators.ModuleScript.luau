-- Scripted By 13xBlister Discord Acc:Berqt1
-- Geometry generators of the Yuno Editor: Gap Fill, Resize Align, Quick Stairs, ReDupe, Archimedes.
-- Plain functions (no undo recording; Core/Build/Api and the sections wrap them). New instances are
-- built unparented and parented at the end of each call (batched).
--
--   Gen.edgeOf(part, toward: Vector3) -> (Vector3, Vector3)   top edge of the face that looks at `toward`
--   Gen.closestEdge(part, point: Vector3, normal: Vector3?) -> (Vector3, Vector3)   edge nearest a surface point
--   Gen.gapFill(a, b, opts?) -> { BasePart }
--        a / b = BasePart (the edges facing each other are used) or { Vector3, Vector3 } (an edge)
--        opts = { thickness?, up?: Vector3, parent?, look?: BasePart, material?, color? }
--   Gen.resizeAlign(part, face, target, opts?) -> BasePart
--        opts = { targetFace?, mode = "outer" | "inner" | "center" }
--   Gen.stairs(opts) -> (Model, { BasePart })
--   Gen.redupe(list, opts) -> { Instance }
--   Gen.archimedes(part, opts) -> { Instance }

local Util = require(script.Parent:WaitForChild("Util"))

local Gen = {}

local MAX_COPIES = 2000

local function look(part: BasePart, ref: BasePart?, opts: { [string]: any })
	if ref then
		Util.copyLook(ref, part)
	end
	if opts.material then
		part.Material = if type(opts.material) == "string" then (Enum.Material :: any)[opts.material] else opts.material
	end
	if opts.color then
		part.Color = opts.color
	end
end

-- Gap Fill ----------------------------------------------------------------------------------------

function Gen.edgeOf(part: BasePart, toward: Vector3): (Vector3, Vector3)
	local face = Util.closestFace(part.CFrame, toward - part.Position)
	local corners = Util.faceCorners(part.CFrame, part.Size, face)
	local best, bestY = 1, -math.huge
	for i = 1, 4 do
		local mid = (corners[i] + corners[i % 4 + 1]) / 2
		if mid.Y > bestY + 1e-4 then
			best, bestY = i, mid.Y
		end
	end
	return corners[best], corners[best % 4 + 1]
end

function Gen.closestEdge(part: BasePart, point: Vector3, normal: Vector3?): (Vector3, Vector3)
	local face = Util.closestFace(part.CFrame, normal or (point - part.Position))
	local corners = Util.faceCorners(part.CFrame, part.Size, face)
	local best, bestDist = 1, math.huge
	for i = 1, 4 do
		local a, b = corners[i], corners[i % 4 + 1]
		local ab = b - a
		local t = math.clamp((point - a):Dot(ab) / math.max(ab:Dot(ab), 1e-9), 0, 1)
		local dist = (a + ab * t - point).Magnitude
		if dist < bestDist then
			best, bestDist = i, dist
		end
	end
	return corners[best], corners[best % 4 + 1]
end

local function wedgePair(a: Vector3, b: Vector3, c: Vector3, thickness: number, shift: Vector3, make: () -> BasePart): { BasePart }
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local cross = ac:Cross(ab)
	if cross.Magnitude < 1e-6 then
		return {}
	end
	local right = cross.Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local out = {}
	local d1, d2 = math.abs(ab:Dot(back)), math.abs(ac:Dot(back))
	if height > 1e-3 and d1 > 1e-3 then
		local w1 = make()
		w1.Size = Vector3.new(thickness, height, d1)
		w1.CFrame = CFrame.fromMatrix((a + b) / 2 + shift, right, up, back)
		table.insert(out, w1)
	end
	if height > 1e-3 and d2 > 1e-3 then
		local w2 = make()
		w2.Size = Vector3.new(thickness, height, d2)
		w2.CFrame = CFrame.fromMatrix((a + c) / 2 + shift, -right, up, -back)
		table.insert(out, w2)
	end
	return out
end

local function toEdge(value: any, other: any): (Vector3, Vector3, BasePart?)
	if typeof(value) == "Instance" and value:IsA("BasePart") then
		local target = if typeof(other) == "Instance" then other.Position elseif type(other) == "table" then (other[1] + other[2]) / 2 else value.Position
		local p, q = Gen.edgeOf(value, target)
		return p, q, value
	elseif type(value) == "table" and typeof(value[1]) == "Vector3" and typeof(value[2]) == "Vector3" then
		return value[1], value[2], value.part
	end
	error("gapFill expects two BaseParts or two edges { Vector3, Vector3 }", 0)
end

function Gen.gapFill(a: any, b: any, opts: { [string]: any }?): { BasePart }
	local o = opts or {}
	local a0, a1, partA = toEdge(a, b)
	local b0, b1, partB = toEdge(b, a)
	if (a0 - b0).Magnitude + (a1 - b1).Magnitude > (a0 - b1).Magnitude + (a1 - b0).Magnitude then
		b0, b1 = b1, b0
	end
	local ref = o.look or partA or partB
	local thickness = o.thickness
	if not thickness then
		thickness = if ref then math.min(ref.Size.X, ref.Size.Y, ref.Size.Z) else 1
	end
	thickness = math.max(thickness, 0.05)
	local up = o.up or Vector3.yAxis
	-- surface normal of the fill (pointing to the "up" side)
	local n = (a1 - a0):Cross(b0 - a0)
	if n.Magnitude < 1e-6 then
		n = (b1 - b0):Cross(a0 - b0)
	end
	n = if n.Magnitude < 1e-6 then up else n.Unit
	if n:Dot(up) < 0 then
		n = -n
	end
	local shift = -n * thickness / 2
	local parent = o.parent or (partA and partA.Parent) or (partB and partB.Parent) or workspace
	local function make(): BasePart
		local w = Instance.new("WedgePart")
		w.Anchored = true
		w.Name = "GapFill"
		look(w, ref, o)
		return w
	end

	local created: { BasePart } = {}
	local e1, e2, w = a1 - a0, b1 - b0, b0 - a0
	local rectangular = (e1 - e2).Magnitude < 0.01 and e1.Magnitude > 1e-3 and math.abs(w.Unit:Dot(e1.Unit)) < 0.01
	if rectangular and o.forceWedges ~= true then
		local part = Util.newPart({ Name = "GapFill" })
		look(part, ref, o)
		local right = e1.Unit
		local back = right:Cross(n)
		part.Size = Vector3.new(e1.Magnitude, thickness, w.Magnitude)
		part.CFrame = CFrame.fromMatrix((a0 + a1 + b0 + b1) / 4 + shift, right, n, back)
		table.insert(created, part)
	else
		for _, piece in wedgePair(a0, a1, b1, thickness, shift, make) do
			table.insert(created, piece)
		end
		for _, piece in wedgePair(a0, b1, b0, thickness, shift, make) do
			table.insert(created, piece)
		end
	end
	for _, piece in created do
		piece.Parent = parent
	end
	return created
end

-- Resize Align ------------------------------------------------------------------------------------

function Gen.resizeAlign(part: BasePart, face: any, target: any, opts: { [string]: any }?): BasePart
	local o = opts or {}
	assert(typeof(part) == "Instance" and part:IsA("BasePart"), "resizeAlign: part must be a BasePart")
	local id = Util.normalId(face)
	local cf, size = part.CFrame, part.Size
	local n = Util.faceNormal(cf, id)
	local q, m
	if typeof(target) == "Vector3" then
		q, m = target, -n
	elseif typeof(target) == "Instance" and target:IsA("BasePart") then
		local tid = if o.targetFace then Util.normalId(o.targetFace) else Util.closestFace(target.CFrame, -n)
		m = Util.faceNormal(target.CFrame, tid)
		q = target.CFrame:PointToWorldSpace(Vector3.FromNormalId(tid) * target.Size / 2)
	else
		error("resizeAlign: target must be a BasePart or a Vector3", 0)
	end
	local denom = n:Dot(m)
	if math.abs(denom) < 1e-4 then
		error("resizeAlign: the faces are parallel to the resize direction (no intersection)", 0)
	end
	local corners = Util.faceCorners(cf, size, id)
	local ts = {}
	for i, c in corners do
		ts[i] = (q - c):Dot(m) / denom
	end
	local t
	local mode = o.mode or "outer"
	if mode == "inner" then
		t = math.min(ts[1], ts[2], ts[3], ts[4])
	elseif mode == "center" then
		t = (ts[1] + ts[2] + ts[3] + ts[4]) / 4
	else
		t = math.max(ts[1], ts[2], ts[3], ts[4])
	end
	local local_n = Vector3.FromNormalId(id)
	local mask = Vector3.new(math.abs(local_n.X), math.abs(local_n.Y), math.abs(local_n.Z))
	local newLength = size:Dot(mask) + t
	if newLength < 0.001 then
		error("resizeAlign: the target face is behind the opposite face of the part", 0)
	end
	part.Size = size + mask * t
	part.CFrame = cf * CFrame.new(local_n * t / 2)
	return part
end

-- Quick Stairs ------------------------------------------------------------------------------------

Gen.STAIR_DEFAULTS = {
	type = "straight", -- "straight" | "spiral"
	count = 10,
	stepHeight = 1,
	stepDepth = 1.5,
	width = 6,
	radius = 3, -- spiral: inner radius (column)
	turn = 360, -- spiral: total degrees
	clockwise = false,
	solid = false, -- straight: fill under every step down to the base
	railing = false,
	railHeight = 3,
	material = Enum.Material.Concrete,
	color = Color3.fromRGB(163, 162, 165),
}

local function stairPart(o: { [string]: any }, name: string): Part
	local part = Util.newPart({ Name = name })
	part.Material = if type(o.material) == "string" then (Enum.Material :: any)[o.material] else o.material
	part.Color = o.color
	return part
end

local function beam(o: { [string]: any }, p1: Vector3, p2: Vector3, thick: number, name: string): Part
	local part = stairPart(o, name)
	local len = (p2 - p1).Magnitude
	part.Size = Vector3.new(thick, thick, math.max(len, 0.05))
	part.CFrame = CFrame.lookAt((p1 + p2) / 2, p2)
	return part
end

-- opts: see STAIR_DEFAULTS, plus from/to: Vector3 (straight: from = bottom start, to = top end; count and
-- step sizes are derived), position: Vector3 / direction: Vector3 / origin: CFrame (where to build from
-- params), parent: Instance, name: string
function Gen.stairs(opts: { [string]: any }?): (Model, { BasePart })
	local o = table.clone(Gen.STAIR_DEFAULTS)
	for k, v in opts or {} do
		o[k] = v
	end
	local parts: { BasePart } = {}
	local base: CFrame
	local count, stepH, depth = math.max(1, math.floor(o.count)), o.stepHeight, o.stepDepth

	if o.type == "spiral" then
		base = o.origin or CFrame.new(o.position or o.from or Vector3.zero)
		if o.from and o.to then
			local h = o.to.Y - o.from.Y
			count = if opts and opts.count then count else math.max(1, math.round(math.abs(h) / stepH))
			stepH = math.abs(h) / count
		end
		local r, w = o.radius, o.width
		local dTheta = math.rad(o.turn / count) * (if o.clockwise then -1 else 1)
		local outer = r + w
		local tangential = math.max(2 * outer * math.abs(math.sin(dTheta / 2)) * 1.05, 0.2)
		local posts = {}
		for i = 0, count - 1 do
			local frame = base * CFrame.Angles(0, dTheta * i, 0)
			local step = stairPart(o, "Step" .. (i + 1))
			step.Size = Vector3.new(w, stepH, tangential)
			step.CFrame = frame * CFrame.new(r + w / 2, (i + 0.5) * stepH, 0)
			table.insert(parts, step)
			if o.railing then
				local top = (i + 1) * stepH
				local post = stairPart(o, "Post")
				post.Size = Vector3.new(0.3, o.railHeight, 0.3)
				post.CFrame = frame * CFrame.new(outer - 0.2, top + o.railHeight / 2, 0)
				table.insert(parts, post)
				table.insert(posts, (frame * CFrame.new(outer - 0.2, top + o.railHeight, 0)).Position)
			end
		end
		for i = 1, #posts - 1 do
			table.insert(parts, beam(o, posts[i], posts[i + 1], 0.3, "Handrail"))
		end
		local height = count * stepH
		if r >= 0.5 then
			local column = stairPart(o, "Column")
			column.Shape = Enum.PartType.Cylinder
			column.Size = Vector3.new(height, r * 2, r * 2)
			column.CFrame = base * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.rad(90))
			table.insert(parts, column)
		end
	else
		if o.from and o.to then
			local from, to = o.from, o.to
			if to.Y < from.Y then
				from, to = to, from
			end
			local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
			local h = to.Y - from.Y
			assert(flat.Magnitude > 0.05, "stairs: the two points are vertically aligned")
			assert(h > 0.05, "stairs: the two points are at the same height")
			count = if opts and opts.count then count else math.max(1, math.round(h / stepH))
			stepH = h / count
			depth = flat.Magnitude / count
			base = CFrame.lookAt(from, from + flat)
		else
			local pos = o.position or Vector3.zero
			local dir = o.direction or Vector3.new(0, 0, -1)
			dir = Vector3.new(dir.X, 0, dir.Z)
			base = o.origin or CFrame.lookAt(pos, pos + (if dir.Magnitude > 0 then dir else Vector3.new(0, 0, -1)))
		end
		for i = 0, count - 1 do
			local step = stairPart(o, "Step" .. (i + 1))
			local top = (i + 1) * stepH
			if o.solid then
				step.Size = Vector3.new(o.width, top, depth)
				step.CFrame = base * CFrame.new(0, top / 2, -(i + 0.5) * depth)
			else
				step.Size = Vector3.new(o.width, stepH, depth)
				step.CFrame = base * CFrame.new(0, top - stepH / 2, -(i + 0.5) * depth)
			end
			table.insert(parts, step)
		end
		if o.railing then
			for _, side in { -1, 1 } do
				local x = side * (o.width / 2 - 0.2)
				local tops = {}
				for i = 0, count - 1 do
					local top = (i + 1) * stepH
					local post = stairPart(o, "Post")
					post.Size = Vector3.new(0.3, o.railHeight, 0.3)
					post.CFrame = base * CFrame.new(x, top + o.railHeight / 2, -(i + 0.5) * depth)
					table.insert(parts, post)
					table.insert(tops, (base * CFrame.new(x, top + o.railHeight, -(i + 0.5) * depth)).Position)
				end
				if #tops >= 2 then
					table.insert(parts, beam(o, tops[1], tops[#tops], 0.3, "Handrail"))
				end
			end
		end
	end

	local model = Instance.new("Model")
	model.Name = o.name or "Stairs"
	for _, part in parts do
		part.Parent = model
	end
	model.Parent = o.parent or workspace
	return model, parts
end

-- ReDupe ------------------------------------------------------------------------------------------

Gen.REDUPE_DEFAULTS = {
	mode = "linear", -- "linear" | "circular" | "grid"
	count = 5,
	offset = nil, -- linear: Vector3 per copy (default: the selection's width along X)
	rotation = Vector3.zero, -- linear: degrees per copy (X, Y, Z), accumulates (curves / spirals)
	scale = 1, -- size factor per copy (accumulates)
	space = "local", -- "local" (selection's own axes) | "world"
	axis = "Y", -- circular: rotation axis
	angle = 360, -- circular: total degrees
	radius = 10, -- circular: distance of the centre from the selection (along -X of the space)
	center = nil, -- circular: Vector3 centre (overrides radius)
	orient = true, -- circular: copies turn with the circle
	grid = Vector3.new(3, 1, 3), -- grid: counts along X, Y, Z (original included)
	spacing = nil, -- grid: Vector3 (default: selection size + 1)
}

function Gen.redupe(list: { Instance }, opts: { [string]: any }?): { Instance }
	local o = table.clone(Gen.REDUPE_DEFAULTS)
	for k, v in opts or {} do
		o[k] = v
	end
	local roots = Util.roots(list)
	assert(#roots > 0, "redupe: nothing selected")
	local parts = Util.parts(roots)
	local frameRot = if o.space == "world" then CFrame.identity else roots[1]:GetPivot().Rotation
	local boxCF, boxSize = Util.bounds(parts, frameRot)
	local pivot = boxCF
	local transforms: { CFrame } = {}
	local scales: { number } = {}

	if o.mode == "circular" then
		local axis = Util.axis(o.axis)
		if o.space ~= "world" then
			axis = frameRot:VectorToWorldSpace(axis)
		end
		local center = o.center
		if not center then
			-- the centre sits `radius` studs away from the selection, perpendicular to the axis
			local side = frameRot:VectorToWorldSpace(Vector3.xAxis)
			if math.abs(side:Dot(axis)) > 0.9 then
				side = frameRot:VectorToWorldSpace(Vector3.zAxis)
			end
			side = (side - axis * side:Dot(axis)).Unit
			center = pivot.Position - side * o.radius
		end
		local count = math.floor(o.count)
		local step = if math.abs(o.angle) >= 360 then o.angle / (count + 1) else o.angle / math.max(count, 1)
		for i = 1, count do
			local rot = CFrame.fromAxisAngle(axis, math.rad(step * i))
			local m = CFrame.new(center) * rot * CFrame.new(-center)
			if o.orient == false then
				m = CFrame.new((m * pivot).Position - pivot.Position)
			end
			table.insert(transforms, m)
			table.insert(scales, o.scale ^ i)
		end
	elseif o.mode == "grid" then
		local g = o.grid
		local spacing = o.spacing or (boxSize + Vector3.one)
		for ix = 0, math.max(1, g.X) - 1 do
			for iy = 0, math.max(1, g.Y) - 1 do
				for iz = 0, math.max(1, g.Z) - 1 do
					if ix + iy + iz > 0 then
						local m = pivot * CFrame.new(ix * spacing.X, iy * spacing.Y, iz * spacing.Z) * pivot:Inverse()
						table.insert(transforms, m)
						table.insert(scales, 1)
					end
				end
			end
		end
	else
		local offset = o.offset or Vector3.new(boxSize.X, 0, 0)
		local r = o.rotation or Vector3.zero
		local stepCF = CFrame.new(offset) * CFrame.Angles(math.rad(r.X), math.rad(r.Y), math.rad(r.Z))
		local frame = pivot
		for i = 1, math.floor(o.count) do
			frame = frame * stepCF
			table.insert(transforms, frame * pivot:Inverse())
			table.insert(scales, o.scale ^ i)
		end
	end

	assert(#transforms * #roots <= MAX_COPIES, "redupe: too many copies (limit " .. MAX_COPIES .. ")")
	local created = {}
	local pending = {}
	for i, m in transforms do
		local center = (m * pivot).Position
		for _, root in roots do
			local copy = Util.clone(root) :: PVInstance
			copy:PivotTo(m * root:GetPivot())
			if scales[i] ~= 1 then
				Util.scaleAround(copy, center, scales[i])
			end
			table.insert(created, copy)
			table.insert(pending, { copy, root.Parent })
		end
	end
	for _, item in pending do
		item[1].Parent = item[2]
	end
	return created
end

-- Archimedes --------------------------------------------------------------------------------------

Gen.ARCHIMEDES_DEFAULTS = {
	angle = 15, -- degrees between neighbours (negative bends the other way)
	count = nil, -- copies; nil = close the circle (round(360 / |angle|) - 1)
	axis = "Y", -- bend axis in the part's own space: "X" | "Y" | "Z"
	forward = nil, -- growth direction in the part's space (default: its longest axis that is not `axis`)
	reverse = false, -- grow from the other end
	alignment = "inside", -- hinge edge: "inside" | "outside" | "center"
}

function Gen.archimedes(source: Instance, opts: { [string]: any }?): { Instance }
	local o = table.clone(Gen.ARCHIMEDES_DEFAULTS)
	for k, v in opts or {} do
		o[k] = v
	end
	assert(typeof(source) == "Instance" and source:IsA("PVInstance"), "archimedes: pass a part or a model")
	local size = if source:IsA("BasePart") then source.Size else (source :: Model):GetExtentsSize()
	local a = Util.axis(o.axis)
	local f
	if o.forward then
		f = Util.axis(o.forward)
	else
		local best, bestLen = nil, -1
		for _, v in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
			if math.abs(v:Dot(a)) < 0.5 then
				local len = math.abs(size:Dot(v))
				if len > bestLen then
					best, bestLen = v, len
				end
			end
		end
		f = best
	end
	if o.reverse then
		f = -f
	end
	assert(math.abs(f:Dot(a)) < 0.5, "archimedes: forward and axis must differ")
	local s = a:Cross(f)
	local abs = function(v: Vector3)
		return Vector3.new(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
	end
	local L = size:Dot(abs(f))
	local W = size:Dot(abs(s))
	local angle = o.angle
	local sign = if angle >= 0 then 1 else -1
	local k = 0
	if o.alignment == "inside" then
		k = sign * W / 2
	elseif o.alignment == "outside" then
		k = -sign * W / 2
	end
	local front = f * L / 2 + s * k
	local back = -f * L / 2 + s * k
	local step = CFrame.new(front) * CFrame.fromAxisAngle(a, math.rad(angle)) * CFrame.new(-back)
	local count = o.count or math.max(1, math.round(360 / math.max(math.abs(angle), 0.01)) - 1)
	count = math.floor(count)
	assert(count <= MAX_COPIES, "archimedes: too many copies (limit " .. MAX_COPIES .. ")")
	local created = {}
	local cf = source:GetPivot()
	for _ = 1, count do
		cf = cf * step
		local copy = Util.clone(source) :: PVInstance
		copy:PivotTo(cf)
		table.insert(created, copy)
	end
	for _, copy in created do
		copy.Parent = source.Parent
	end
	return created
end

return Gen
