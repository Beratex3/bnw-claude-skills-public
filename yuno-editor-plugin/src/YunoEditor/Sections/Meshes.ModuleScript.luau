-- Scripted By 13xBlister Discord Acc:Berqt1
-- Meshes: mesh shapes Roblox really offers for mesh VFX (part shapes, SpecialMesh types and a few
-- verified FileMesh ids). Click adds an anchored, non-colliding part with that shape to the open
-- effect (undoable); material and transparency come from the options row. Cards show the shape
-- in a ViewportFrame.

local Kit = require(script.Parent.Parent.Core.SectionKit)

local Meshes = {
	id = "meshes",
	title = "Meshes",
	icon = "meshes",
	order = 6,
}

type Item = {
	name: string,
	group: string, -- chip
	class: string, -- Part / WedgePart / CornerWedgePart
	shape: Enum.PartType?,
	meshType: Enum.MeshType?,
	meshId: string?,
	scale: Vector3?,
	size: Vector3,
}

local ITEMS: { Item } = {
	{ name = "Ball", group = "Parts", class = "Part", shape = Enum.PartType.Ball, size = Vector3.new(2, 2, 2) },
	{ name = "Block", group = "Parts", class = "Part", shape = Enum.PartType.Block, size = Vector3.new(2, 2, 2) },
	{ name = "Cylinder", group = "Parts", class = "Part", shape = Enum.PartType.Cylinder, size = Vector3.new(2, 2, 2) },
	{ name = "Wedge", group = "Parts", class = "WedgePart", size = Vector3.new(2, 2, 2) },
	{ name = "Corner Wedge", group = "Parts", class = "CornerWedgePart", size = Vector3.new(2, 2, 2) },
	{ name = "Sphere Mesh", group = "SpecialMesh", class = "Part", meshType = Enum.MeshType.Sphere, size = Vector3.new(2, 2, 2) },
	{ name = "Cylinder Mesh", group = "SpecialMesh", class = "Part", meshType = Enum.MeshType.Cylinder, size = Vector3.new(2, 2, 2) },
	{ name = "Brick Mesh", group = "SpecialMesh", class = "Part", meshType = Enum.MeshType.Brick, size = Vector3.new(2, 2, 2) },
	{ name = "Wedge Mesh", group = "SpecialMesh", class = "Part", meshType = Enum.MeshType.Wedge, size = Vector3.new(2, 2, 2) },
	{ name = "Head Mesh", group = "SpecialMesh", class = "Part", meshType = Enum.MeshType.Head, size = Vector3.new(2, 1, 1) },
	{ name = "Torso Mesh", group = "SpecialMesh", class = "Part", meshType = Enum.MeshType.Torso, size = Vector3.new(2, 2, 1) },
	--@FILEMESHES (Roblox mesh assets, verified with AssetService:CreateMeshPartAsync in Studio)
	{ name = "Ring", group = "Mesh Assets", class = "Part", meshId = "rbxassetid://3270017", scale = Vector3.new(2, 2, 2), size = Vector3.new(2, 2, 0.4) },
	{ name = "Crystal", group = "Mesh Assets", class = "Part", meshId = "rbxassetid://9756362", scale = Vector3.new(1.4, 1.4, 1.4), size = Vector3.new(2, 2, 2) },
	{ name = "Rock", group = "Mesh Assets", class = "Part", meshId = "rbxassetid://1290033", scale = Vector3.new(1, 1, 1), size = Vector3.new(2, 2, 2) },
	{ name = "Ice Spikes", group = "Mesh Assets", class = "Part", meshId = "rbxassetid://1323306", scale = Vector3.new(1.5, 1.5, 1.5), size = Vector3.new(2, 3, 2) },
	{ name = "Cloud Puff", group = "Mesh Assets", class = "Part", meshId = "rbxassetid://1095708", scale = Vector3.new(2, 2, 2), size = Vector3.new(2.6, 1.4, 1.7) },
}

local MATERIALS = { "Neon", "ForceField", "SmoothPlastic", "Glass" }

local function makeShape(item: Item, preview: boolean): BasePart
	local part = Instance.new(item.class) :: BasePart
	part.Name = item.name
	if item.shape then
		(part :: Part).Shape = item.shape
	end
	part.Size = item.size
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if item.meshType or item.meshId then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = item.meshType or Enum.MeshType.FileMesh
		if item.meshId then
			mesh.MeshId = item.meshId
		end
		if item.scale then
			mesh.Scale = item.scale
		end
		mesh.Parent = part
	end
	if preview then
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.fromRGB(205, 208, 220)
	end
	return part
end

function Meshes.mount(container: Frame, ctx: any)
	local kit = Kit.new(ctx, container)
	local new = Kit.new_

	local group = "All"
	local query = ""
	local material = "Neon"
	local transparency = 0.2
	local refresh: () -> ()

	local parts = kit:frame({
		title = Meshes.title,
		placeholder = "Search meshes...",
		onSearch = function(text)
			query = string.lower(text)
			refresh()
		end,
		extraHeight = 36,
	})
	local groups = { "All", "Parts", "SpecialMesh" }
	for _, item in ITEMS do
		if item.group == "Mesh Assets" then
			table.insert(groups, "Mesh Assets")
			break
		end
	end
	kit:chips(parts.chips, groups, group, function(name)
		group = name
		refresh()
	end)

	-- options: material + transparency of the added part ----------------------------------------
	local options = parts.options :: Frame
	local left = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.5, -4, 1, 0) }, options)
	local right = new("Frame", { BackgroundTransparency = 1, Position = UDim2.new(0.5, 4, 0, 0), Size = UDim2.new(0.5, -4, 1, 0) }, options)
	local dropdown = kit:ui("Dropdown", left, { label = "Material", items = MATERIALS, value = material, onChange = function(v)
		material = v
	end })
	if dropdown then
		dropdown.Size = UDim2.fromScale(1, 1)
	else
		local b = new("TextButton", {
			Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = kit:color("text"), BackgroundColor3 = kit:color("card"),
			Size = UDim2.fromScale(1, 1), Text = "Material: " .. material,
		}, left)
		kit:corner(b)
		b.Activated:Connect(function()
			local i = table.find(MATERIALS, material) or 0
			material = MATERIALS[i % #MATERIALS + 1]
			b.Text = "Material: " .. material
		end)
	end
	local slider = kit:ui("SliderRow", right, { label = "Transparency", min = 0, max = 1, step = 0.05, value = transparency, onChange = function(v)
		transparency = math.clamp(tonumber(v) or 0, 0, 1)
	end })
	if slider then
		slider.Size = UDim2.fromScale(1, 1)
	else
		kit:label(right, { Text = "Transparency", TextSize = 12, TextColor3 = kit:color("muted"), Size = UDim2.new(0.55, 0, 1, 0) })
		local box = new("TextBox", {
			Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = kit:color("text"), BackgroundColor3 = kit:color("card"),
			Position = UDim2.fromScale(0.55, 0), Size = UDim2.fromScale(0.45, 1), Text = tostring(transparency), ClearTextOnFocus = false,
		}, right)
		kit:corner(box)
		box.FocusLost:Connect(function()
			transparency = math.clamp(tonumber(box.Text) or transparency, 0, 1)
			box.Text = tostring(transparency)
		end)
	end

	-- adding -------------------------------------------------------------------------------------
	local function add(item: Item)
		local effect = kit:effect()
		if not effect then
			kit:toast("Open an effect first (Effects), then add a mesh.", "error")
			return
		end
		local part: BasePart? = nil
		local ok = kit:record("Add mesh " .. item.name, function()
			local p = makeShape(item, false)
			p.Material = (Enum.Material :: any)[material]
			p.Transparency = transparency
			p.Color = Color3.fromRGB(255, 255, 255)
			p.CFrame = if effect:IsA("BasePart") then effect.CFrame elseif effect:IsA("Model") then effect:GetPivot() else p.CFrame
			p.Parent = effect
			part = p
		end)
		if ok and part then
			kit:select(part)
			ctx.State.set("target", part)
			kit:toast(item.name .. " added to " .. effect.Name, "success")
		end
	end

	-- cards -------------------------------------------------------------------------------------
	local grid = kit:scrollGrid(parts.body, { minCell = 96, aspect = 0.85 })

	local function viewport(holder: GuiObject, item: Item)
		local vp = new("ViewportFrame", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
			Ambient = Color3.fromRGB(150, 150, 160), LightColor = Color3.fromRGB(255, 255, 255),
			LightDirection = Vector3.new(-1, -1.5, -0.6), ZIndex = holder.ZIndex + 1,
		}, holder)
		local shape = makeShape(item, true)
		shape.CFrame = CFrame.Angles(0, math.rad(-30), 0)
		shape.Parent = vp
		local camera = new("Camera", { FieldOfView = 40 }, vp)
		local r = item.size.Magnitude
		camera.CFrame = CFrame.lookAt(Vector3.new(r * 1.1, r * 0.8, r * 1.4), Vector3.zero)
		vp.CurrentCamera = camera
	end

	local emptyLabel: GuiObject? = nil
	function refresh()
		grid.clear()
		if emptyLabel then
			emptyLabel:Destroy()
			emptyLabel = nil
		end
		local count = 0
		for i, item in ITEMS do
			if (group == "All" or item.group == group) and (query == "" or string.find(string.lower(item.name), query, 1, true)) then
				count += 1
				local root, image = kit:card(grid.grid, {
					title = item.name,
					subtitle = item.group,
					onClick = function()
						add(item)
					end,
				})
				root.LayoutOrder = i
				-- the card's image well (Ui.Card) or image (fallback card) hosts the 3D view
				local holder: GuiObject? = image
				if image and image.Parent and image.Parent:IsA("Frame") and image.Parent ~= root then
					holder = image.Parent :: GuiObject
					local placeholder = holder:FindFirstChild("Placeholder")
					if placeholder and placeholder:IsA("GuiObject") then
						placeholder.Visible = false
					end
				end
				if not holder then
					holder = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -34) }, root)
				end
				viewport(holder :: GuiObject, item)
			end
		end
		if count == 0 then
			emptyLabel = kit:empty(grid.grid, "No meshes match.")
		end
	end
	refresh()

	return {
		destroy = function()
			kit:destroy()
			parts.root:Destroy()
		end,
		show = function()
			parts.root.Visible = true
		end,
		hide = function()
			parts.root.Visible = false
		end,
	}
end

return Meshes
