--!nocheck
-- BuildShopKiosk: the Harbor Store on the beach between the Locker and the market. Run once in
-- Studio (Edit) after BuildLobbyLife; safe to run again (rebuilds Lobby.Life.Shop).
-- ShopController puts the "Shop" prompt on the Shopkeeper.
local Workspace = game:GetService("Workspace")
local Nature = game:GetService("ReplicatedStorage").Assets.Nature
local life = Workspace.Lobby:WaitForChild("Life")
local O = Vector3.new(3200, 0, 0)
local old = life:FindFirstChild("Shop")
if old then old:Destroy() end
local root = Instance.new("Model"); root.Name = "Shop"
local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { Workspace.Terrain }
terrainOnly.IgnoreWater = true
local X, Z = 131, -40
local hit = Workspace:Raycast(O + Vector3.new(X, 200, Z), Vector3.new(0, -400, 0), terrainOnly)
local y = hit and hit.Position.Y or 5
local base = CFrame.new(O + Vector3.new(X, y, Z)) * CFrame.Angles(0, math.rad(90), 0) -- front (-Z) to the sea
local PLANK = Enum.Material.WoodPlanks
local function part(name, size, cf, material, color, shape)
	local p = Instance.new("Part")
	p.Name = name; p.Size = size; p.CFrame = cf; p.Material = material; p.Color = color
	p.Anchored = true; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	if material == PLANK then p.MaterialVariant = "Driftwood" end
	p.Parent = root
	return p
end
local WOOD = Color3.fromRGB(104, 84, 64)
local DARK = Color3.fromRGB(66, 54, 44)
local NAVY = Color3.fromRGB(34, 48, 78)
local GOLD = Color3.fromRGB(214, 176, 96)
part("Floor", Vector3.new(13, 2.6, 8), base * CFrame.new(0, -0.9, 0), PLANK, DARK)
for _, c in { { -6.1, -3.6 }, { 6.1, -3.6 }, { -6.1, 3.6 }, { 6.1, 3.6 } } do
	part("Post", Vector3.new(0.6, 9.4, 0.6), base * CFrame.new(c[1], 4.9, c[2]), Enum.Material.Wood, WOOD)
end
part("Back", Vector3.new(12.4, 8.6, 0.4), base * CFrame.new(0, 4.6, 3.6), PLANK, WOOD)
for _, s in { -1, 1 } do
	part("Side", Vector3.new(0.4, 8.6, 5), base * CFrame.new(s * 6.1, 4.6, 1.2), PLANK, WOOD)
end
part("Counter", Vector3.new(12.4, 3.1, 1.5), base * CFrame.new(0, 1.9, -3.2), PLANK, WOOD)
part("CounterTop", Vector3.new(13, 0.3, 2), base * CFrame.new(0, 3.55, -3.2), PLANK, Color3.fromRGB(128, 106, 82))
for k = 0, 9 do
	local strip = part("Awning", Vector3.new(1.36, 0.14, 10), base * CFrame.new(-6.1 + k * 1.36, 9.9, -0.9) * CFrame.Angles(math.rad(-12), 0, 0), Enum.Material.Fabric, if k % 2 == 0 then NAVY else GOLD)
	strip.CanCollide = false
end
-- sign over the front
local sign = part("Sign", Vector3.new(10, 2, 0.3), base * CFrame.new(0, 7.1, -5.3), PLANK, DARK); sign.CanCollide = false
local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Front; g.PixelsPerStud = 50; g.LightInfluence = 0.6; g.Parent = sign
local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Size = UDim2.fromScale(1, 1); t.Text = "HARBOR STORE"
t.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold); t.TextScaled = true; t.TextColor3 = Color3.fromRGB(232, 196, 124); t.Parent = g
local pad = Instance.new("UIPadding"); pad.PaddingTop = UDim.new(0.18, 0); pad.PaddingBottom = UDim.new(0.18, 0); pad.PaddingLeft = UDim.new(0.05, 0); pad.PaddingRight = UDim.new(0.05, 0); pad.Parent = t
-- wares: a pile of brass, rockets in a crate, a horn, shelves of tins behind
local top = base * CFrame.new(0, 3.72, -3.2)
local rng = Random.new(3)
for k = 1, 14 do
	local coin = part("Coin", Vector3.new(0.12, 0.6, 0.6), top * CFrame.new(-4.4 + rng:NextNumber(-0.7, 0.7), 0.06 + (k % 4) * 0.11, rng:NextNumber(-0.4, 0.4)) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.Metal, GOLD, Enum.PartType.Cylinder)
	coin.CanCollide = false
end
local crate = part("RocketCrate", Vector3.new(2.2, 1.1, 1.4), top * CFrame.new(-1.2, 0.55, 0), PLANK, Color3.fromRGB(120, 98, 74))
for k = 1, 5 do
	local col = Color3.fromHSV((k * 0.19) % 1, 0.6, 0.85)
	local r = part("Rocket", Vector3.new(1.5, 0.34, 0.34), top * CFrame.new(-2.0 + k * 0.32, 1.5, rng:NextNumber(-0.3, 0.3)) * CFrame.Angles(0, 0, math.rad(90 + rng:NextNumber(-8, 8))), Enum.Material.SmoothPlastic, col, Enum.PartType.Cylinder)
	r.CanCollide = false
end
local horn = part("Horn", Vector3.new(1.8, 0.9, 0.9), top * CFrame.new(2.2, 0.6, 0) * CFrame.Angles(0, math.rad(20), 0), Enum.Material.Metal, Color3.fromRGB(176, 140, 78), Enum.PartType.Cylinder); horn.CanCollide = false
part("HornBell", Vector3.new(0.4, 1.5, 1.5), horn.CFrame * CFrame.new(-1.0, 0, 0), Enum.Material.Metal, Color3.fromRGB(196, 158, 90), Enum.PartType.Cylinder).CanCollide = false
for row = 0, 1 do
	part("Shelf", Vector3.new(11.6, 0.25, 1.1), base * CFrame.new(0, 4.6 + row * 1.9, 2.9), PLANK, DARK).CanCollide = false
	for k = 1, 9 do
		local h = rng:NextNumber(0.7, 1.3)
		local jar = part("Ware", Vector3.new(h, 0.7, 0.7), base * CFrame.new(-5.6 + k * 1.12, 4.75 + row * 1.9 + h / 2, 2.9) * CFrame.Angles(0, 0, math.rad(90)), if k % 3 == 0 then Enum.Material.Glass else Enum.Material.Metal, Color3.fromRGB(90, 70, 52):Lerp(Color3.fromRGB(150, 120, 70), rng:NextNumber()), Enum.PartType.Cylinder)
		jar.CanCollide = false
	end
end
for _, s in { -1, 1 } do
	local lamp = part("Lamp", Vector3.new(0.8, 1.1, 0.8), base * CFrame.new(s * 5.2, 7.2, -3.9), Enum.Material.Neon, Color3.fromRGB(255, 196, 120)); lamp.CanCollide = false
	local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 190, 116); l.Range = 18; l.Brightness = 1.0; l.Parent = lamp
end
-- the shopkeeper
local keeper = Nature.Trader:Clone()
keeper.Name = "Shopkeeper"
keeper:ScaleTo(0.96)
keeper:PivotTo(base * CFrame.new(0, 0.4, 0.4) * CFrame.Angles(0, math.rad(180), 0))
for _, p in keeper:GetDescendants() do
	if p:IsA("BasePart") then
		p.Anchored = true; p.CanCollide = false; p.CanTouch = false
		if p.Name == "Cloak" then p.Color = Color3.fromRGB(96, 40, 44) end
	end
end
keeper.Parent = root
root.PrimaryPart = sign
root.Parent = life
local near = {}
local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Exclude; op.FilterDescendantsInstances = { root, Workspace.Terrain }
for _, p in Workspace:GetPartBoundsInBox(base * CFrame.new(0, 5, 0), Vector3.new(13, 10, 9), op) do near[p:GetFullName()] = true end
local l = {} for k in near do table.insert(l, k) end
return "kiosk at y " .. math.floor(y) .. " overlaps: " .. table.concat(l, ", ")
