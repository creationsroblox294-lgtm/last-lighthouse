--!nocheck
-- PolishHarbor: small things that make the old harbor builds read as lived in. Run once in
-- Studio (Edit) after BuildLobby; safe to run again (rebuilds Workspace.Lobby.Polish).
--   huts   chimney smoke, warm light spilling from the windows, a woodpile, barrel and crate
--          against the seaward wall, a porch roof on posts over the door side
--   fire   the campfire logs lose their striped bark
--   dock   coiled rope and a crate stack at the head, fenders along the T-head
local Workspace = game:GetService("Workspace")
local lobby = Workspace:WaitForChild("Lobby")
local old = lobby:FindFirstChild("Polish")
if old then old:Destroy() end
local root = Instance.new("Folder"); root.Name = "Polish"
local rng = Random.new(5)
local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { Workspace.Terrain }
terrainOnly.IgnoreWater = true
local function groundAt(pos)
	local hit = Workspace:Raycast(Vector3.new(pos.X, 200, pos.Z), Vector3.new(0, -400, 0), terrainOnly)
	return hit and hit.Position.Y or pos.Y
end
local function part(name, size, cf, material, color, shape)
	local p = Instance.new("Part")
	p.Name = name; p.Size = size; p.CFrame = cf; p.Material = material; p.Color = color
	p.Anchored = true; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	if material == Enum.Material.WoodPlanks then p.MaterialVariant = "Driftwood" end
	p.Parent = root
	return p
end
local WOOD = Color3.fromRGB(110, 92, 74)
local DARK = Color3.fromRGB(74, 62, 52)
local count = 0
for _, hut in lobby.Huts:GetChildren() do
	if not hut:IsA("Model") then continue end
	local cf, size = hut:GetBoundingBox()
	-- smoke from the chimney, light from the windows (once)
	for _, p in hut:GetDescendants() do
		if p:IsA("BasePart") and p.Material == Enum.Material.Cobblestone and not p:FindFirstChild("Smoke") then
			local at = Instance.new("Attachment"); at.Name = "Smoke"; at.Position = Vector3.new(0, p.Size.Y / 2, 0); at.Parent = p
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"; e.Color = ColorSequence.new(Color3.fromRGB(150, 146, 144))
			e.Rate = 5; e.Lifetime = NumberRange.new(6, 9); e.Speed = NumberRange.new(2.5, 4); e.SpreadAngle = Vector2.new(8, 8)
			e.Acceleration = Vector3.new(1.2, 0.4, 0.6); e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-12, 12)
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 6) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
			e.LightInfluence = 1; e.Parent = at
		elseif p:IsA("BasePart") and p.Material == Enum.Material.Neon and not p:FindFirstChildOfClass("PointLight") then
			local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 196, 120); l.Range = 18; l.Brightness = 1.1; l.Parent = p
		end
	end
	-- the seaward (-X) wall: a porch roof on two posts, and things stacked under it
	local west = cf.Position.X - size.X / 2
	local z0 = cf.Position.Z
	local wide = size.Z * 0.8
	local gy = groundAt(Vector3.new(west - 2.5, 0, z0))
	local h = size.Y * 0.42
	for _, s in { -1, 1 } do
		part("PorchPost", Vector3.new(0.5, h + 1.5, 0.5), CFrame.new(west - 4.2, gy + (h + 1.5) / 2 - 1, z0 + s * (wide / 2 - 0.4)), Enum.Material.Wood, DARK)
	end
	local roof = part("PorchRoof", Vector3.new(5.6, 0.3, wide + 1.2), CFrame.new(west - 2.2, gy + h + 0.6, z0) * CFrame.Angles(0, 0, math.rad(14)), Enum.Material.WoodPlanks, DARK)
	roof.CanCollide = false
	part("PorchFloor", Vector3.new(5, 2, wide), CFrame.new(west - 2.3, gy - 0.75, z0), Enum.Material.WoodPlanks, WOOD)
	-- woodpile
	for row = 0, 2 do
		for k = 0, 4 - row do
			local log = part("Firewood", Vector3.new(2.6, 0.7, 0.7), CFrame.new(west - 0.9, gy + 0.65 + row * 0.62, z0 - wide / 2 + 1.2 + (k + row * 0.5) * 0.72) * CFrame.Angles(0, 0, 0), Enum.Material.Wood, Color3.fromRGB(104, 80, 58):Lerp(Color3.fromRGB(140, 112, 84), rng:NextNumber()), Enum.PartType.Cylinder)
			log.CanCollide = false
		end
	end
	part("Barrel", Vector3.new(3, 2.2, 2.2), CFrame.new(west - 1.6, gy + 1.75, z0 + wide / 2 - 1.4) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.Wood, Color3.fromRGB(96, 74, 54), Enum.PartType.Cylinder)
	part("Crate", Vector3.new(2.2, 2.2, 2.2), CFrame.new(west - 3.2, gy + 1.35, z0 + wide / 2 - 3.6) * CFrame.Angles(0, 0.4, 0), Enum.Material.WoodPlanks, Color3.fromRGB(120, 98, 74))
	local lamp = part("PorchLamp", Vector3.new(0.6, 0.8, 0.6), CFrame.new(west - 3.9, gy + h - 0.3, z0), Enum.Material.Neon, Color3.fromRGB(255, 190, 110)); lamp.CanCollide = false
	local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 184, 110); l.Range = 16; l.Brightness = 1.2; l.Parent = lamp
	count += 1
end
-- campfire logs: plain wood, not striped bark
local fire = lobby.Props:FindFirstChild("Campfire")
for _, p in (if fire then fire:GetDescendants() else {}) do
	if p:IsA("BasePart") and p.Material == Enum.Material.Wood then p.MaterialVariant = "" ; p.Color = Color3.fromRGB(92, 70, 52) end
end
for _, p in lobby.Props:GetChildren() do
	if p:IsA("BasePart") and p.Material == Enum.Material.Wood and p.MaterialVariant ~= "" then p.MaterialVariant = ""; p.Color = Color3.fromRGB(100, 78, 58) end
end
-- dock: fenders hanging along the T-head, a crate stack and rope at the head
local O = Vector3.new(3200, 0, 0)
for k = -3, 3 do
	local f = part("Fender", Vector3.new(1.6, 0.9, 0.9), CFrame.new(O + Vector3.new(-29.2, 3.6, k * 6.5)) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.Fabric, Color3.fromRGB(170, 150, 110), Enum.PartType.Cylinder)
	f.CanCollide = false
	part("FenderRope", Vector3.new(0.12, 1.6, 0.12), CFrame.new(O + Vector3.new(-29.2, 4.9, k * 6.5)), Enum.Material.Fabric, Color3.fromRGB(190, 170, 130)).CanCollide = false
end
root.Parent = lobby
return "huts " .. count
