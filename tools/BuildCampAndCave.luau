--!strict
-- Dresses the trader's camp by the lighthouse door (Map.TraderCamp) and the Scar's cave
-- (Map.Cave): the trader and Tobias, the rockfall, the grotto gate, ore and crystal nodes,
-- stalactites, the old camp and its cache, cairns marking the way east.
-- Run in Studio (Edit) after tools/BuildRavine.luau and tools/RealismPass.luau. Re-running
-- rebuilds both folders from scratch.

local Nature = game.ReplicatedStorage.Assets.Nature
local map = workspace:FindFirstChild("Map") or game.ServerStorage.Parked:FindFirstChild("Map")
assert(map, "Map not found")
local rng = Random.new(31)
local TRADER_YAW = 0 -- the mesh's front is -Z, the way CFrames look
local T = workspace.Terrain

local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { T }
terrainOnly.IgnoreWater = true
local function floorAt(p: Vector3): Vector3
	local hit = workspace:Raycast(p, Vector3.new(0, -80, 0), terrainOnly)
	return if hit then hit.Position else p
end
local function ceilingAt(p: Vector3): Vector3?
	local hit = workspace:Raycast(p, Vector3.new(0, 60, 0), terrainOnly)
	return if hit then hit.Position else nil
end

local function part(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end
local function wood(size: Vector3, cf: CFrame, parent: Instance, shade: number?): Part
	local s = shade or 1
	return part({ Size = size, CFrame = cf, Material = Enum.Material.WoodPlanks, MaterialVariant = "Driftwood", Color = Color3.new(0.78 * s, 0.74 * s, 0.68 * s) }, parent)
end
local function spot(name: string, cf: CFrame, parent: Instance): Part
	return part({ Name = name, Size = Vector3.new(1, 1, 1), CFrame = cf, Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false }, parent)
end
local function mesh(template: Model, scale: number, cf: CFrame, parent: Instance, name: string?): Model
	local m = template:Clone()
	m.Name = name or template.Name
	m:ScaleTo(scale)
	m:PivotTo(cf)
	m.Parent = parent
	return m
end
local function rockPart(scale: Vector3, cf: CFrame, parent: Instance, cave: boolean?): MeshPart
	local pick = ({ Nature.RockA.RockA, Nature.RockB.RockB, Nature.RockC.RockC })[rng:NextInteger(1, 3)]
	local r = pick:Clone()
	r.Size = r.Size * scale
	r.CFrame = cf
	if cave then
		r.Material = Enum.Material.Slate
		r.MaterialVariant = "CaveRock"
	end
	r.Parent = parent
	return r
end
local function flame(parent: BasePart, size: number, range: number)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Flame"
	e.Texture = "rbxasset://textures/particles/fire_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 196, 110), Color3.fromRGB(255, 96, 30))
	e.LightEmission = 0.9
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, size * 0.2) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.5, 0.9)
	e.Rate = 26
	e.Speed = NumberRange.new(2.5, 4.5)
	e.SpreadAngle = Vector2.new(12, 12)
	e.Acceleration = Vector3.new(0, 4, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-60, 60)
	e.Parent = parent
	local l = Instance.new("PointLight")
	l.Name = "Glow"
	l.Color = Color3.fromRGB(255, 170, 96)
	l.Range = range
	l.Brightness = 1.6
	l.Shadows = true
	l.Parent = parent
end

---------------------------------------------------------------------------
-- The trader's camp
---------------------------------------------------------------------------
local old = map:FindFirstChild("TraderCamp")
if old then
	old:Destroy()
end
local camp = Instance.new("Folder")
camp.Name = "TraderCamp"

local C = floorAt(Vector3.new(30, 60, 196)) -- camp centre on the ground
local door = Vector3.new(-10, C.Y, 164)
local face = CFrame.lookAt(C, Vector3.new(door.X, C.Y, door.Z)) -- -Z looks at the lighthouse door
local function at(x: number, y: number, z: number): CFrame
	return face * CFrame.new(x, y, z)
end

-- lean-to: two tall poles at the back, a ridge, canvas sloping to the ground behind
for _, sx in { -6, 6 } do
	wood(Vector3.new(0.45, 9, 0.45), at(sx, 4.5, 3) * CFrame.Angles(math.rad(-4), 0, math.rad(sx * 0.5)), camp, 0.7)
	wood(Vector3.new(0.35, 6.5, 0.35), at(sx, 3.1, -2.6) * CFrame.Angles(math.rad(6), 0, 0), camp, 0.7)
end
wood(Vector3.new(13, 0.4, 0.4), at(0, 8.8, 3.2), camp, 0.7)
wood(Vector3.new(13, 0.3, 0.3), at(0, 6.2, -2.9), camp, 0.7)
local function canvas(size: Vector3, cf: CFrame, shade: number)
	part({ Name = "Canvas", Size = size, CFrame = cf, Material = Enum.Material.Fabric, MaterialVariant = "Sailcloth", Color = Color3.new(0.74 * shade, 0.7 * shade, 0.6 * shade) }, camp)
end
canvas(Vector3.new(13.4, 0.18, 6.9), at(0, 7.55, 0.15) * CFrame.Angles(math.rad(-23), 0, 0), 1) -- roof, sloping forward
canvas(Vector3.new(13.4, 0.18, 10.2), at(0, 4.5, 5.9) * CFrame.Angles(math.rad(62), 0, 0), 0.86) -- back wall to the ground
canvas(Vector3.new(0.18, 7.2, 5.4), at(-6.6, 4.1, 2.6) * CFrame.Angles(math.rad(-8), 0, math.rad(3)), 0.8)

-- the counter: planks on two barrels
for _, sx in { -3.2, 3.2 } do
	part({ Name = "Barrel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 2.4, 2.4), CFrame = at(sx, 1.5, -1.2) * CFrame.Angles(0, 0, math.rad(90)), Material = Enum.Material.WoodPlanks, MaterialVariant = "Driftwood", Color = Color3.fromRGB(128, 104, 80) }, camp)
end
for i = 0, 2 do
	wood(Vector3.new(9.6, 0.28, 0.95), at(0, 3.14, -1.2 + (i - 1) * 0.98) * CFrame.Angles(0, math.rad((i - 1) * 0.8), 0), camp, 0.92 - i * 0.06)
end
-- wares on the counter
local lanternTemplate = game.ReplicatedStorage.Assets:FindFirstChild("ShipLantern")
if lanternTemplate and lanternTemplate:IsA("Model") then
	local l = lanternTemplate:Clone()
	l.Name = "CounterLantern"
	l:ScaleTo(0.8)
	l:PivotTo(at(-3.6, 3.3, -1.3))
	for _, d in l:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
		end
	end
	l.Parent = camp
	local glow = part({ Name = "LanternGlow", Size = Vector3.new(0.3, 0.3, 0.3), CFrame = at(-3.6, 4.3, -1.3), Transparency = 1, CanCollide = false, CanQuery = false }, camp)
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 190, 120)
	pl.Range = 18
	pl.Brightness = 1.4
	pl.Shadows = true
	pl.Parent = glow
end
part({ Name = "Crate", Size = Vector3.new(1.8, 1.3, 1.4), CFrame = at(2.9, 3.94, -1.2) * CFrame.Angles(0, math.rad(14), 0), Material = Enum.Material.WoodPlanks, MaterialVariant = "Driftwood", Color = Color3.fromRGB(150, 128, 100) }, camp)
for i, c in { Color3.fromRGB(64, 92, 78), Color3.fromRGB(120, 84, 48), Color3.fromRGB(70, 80, 96) } do
	part({ Name = "Bottle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.9, 0.36, 0.36), CFrame = at(-0.6 + i * 0.55, 3.74, -1.5 + (i % 2) * 0.3) * CFrame.Angles(0, 0, math.rad(90)), Material = Enum.Material.Glass, Color = c, Transparency = 0.25, CanCollide = false }, camp)
end
part({ Name = "Coil", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 1.6, 1.6), CFrame = at(1.0, 3.5, -0.9) * CFrame.Angles(0, 0, math.rad(90)), Material = Enum.Material.Fabric, Color = Color3.fromRGB(168, 146, 104), CanCollide = false }, camp)
-- stacked stock under the canvas
for i, v in { Vector3.new(-4.6, 1.1, 3.4), Vector3.new(-2.4, 1.1, 4.0), Vector3.new(-3.6, 3.2, 3.7), Vector3.new(4.4, 1.0, 3.6) } do
	part({ Name = "Crate", Size = Vector3.new(2.1, 2.1, 2.1) * (1 - i * 0.03), CFrame = at(v.X, v.Y, v.Z) * CFrame.Angles(0, math.rad(i * 17), 0), Material = Enum.Material.WoodPlanks, MaterialVariant = "Driftwood", Color = Color3.fromRGB(140 - i * 6, 118 - i * 5, 92 - i * 4) }, camp)
end
-- a line of drying fish
wood(Vector3.new(0.14, 0.14, 7), at(6.2, 6.6, 0.2) * CFrame.Angles(math.rad(-23), 0, 0), camp, 0.6).Name = "Line"
for i = 0, 4 do
	part({ Name = "DryFish", Size = Vector3.new(0.18, 1.2, 0.5), CFrame = at(6.2, 5.6 + i * 0.52, 2.6 - i * 1.25), Material = Enum.Material.Sand, Color = Color3.fromRGB(150, 128, 104), CanCollide = false }, camp)
end

-- the sign
wood(Vector3.new(0.4, 6, 0.4), at(8.6, 3, -4.4), camp, 0.6)
local board = wood(Vector3.new(4.6, 1.5, 0.22), at(8.6, 5.4, -4.65) * CFrame.Angles(0, 0, math.rad(-3)), camp, 0.95)
board.Name = "Sign"
local sg = Instance.new("SurfaceGui")
sg.Face = Enum.NormalId.Front
sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
sg.PixelsPerStud = 60
sg.LightInfluence = 1
sg.Parent = board
local words = Instance.new("TextLabel")
words.BackgroundTransparency = 1
words.Size = UDim2.fromScale(1, 1)
words.FontFace = Font.new("rbxasset://fonts/families/SpecialElite.json")
words.Text = "SALVAGE  &  TRADE"
words.TextScaled = true
words.TextColor3 = Color3.fromRGB(34, 26, 20)
words.TextTransparency = 0.12
words.Parent = sg
local pad = Instance.new("UIPadding")
pad.PaddingLeft = UDim.new(0.06, 0)
pad.PaddingRight = UDim.new(0.06, 0)
pad.PaddingTop = UDim.new(0.2, 0)
pad.PaddingBottom = UDim.new(0.16, 0)
pad.Parent = words

-- the fire, out in front and to the side
local fireAt = at(-9.5, 0, -5)
for i = 0, 7 do
	local a = i / 8 * math.pi * 2
	local r = rockPart(Vector3.new(0.34, 0.5, 0.34), fireAt * CFrame.new(math.cos(a) * 1.9, 0.25, math.sin(a) * 1.9) * CFrame.Angles(0, a, 0), camp)
	r.Name = "FireStone"
end
for i = 0, 2 do
	local l = Nature.Log.Bark:Clone()
	l.Name = "FireLog"
	l.Size = l.Size * 0.3
	l.CFrame = fireAt * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, math.rad(i * 60), math.rad(18))
	l.Color = Color3.fromRGB(70, 60, 54)
	l.Parent = camp
end
local ember = part({ Name = "Fire", Size = Vector3.new(1.2, 0.3, 1.2), CFrame = fireAt * CFrame.new(0, 0.5, 0), Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 120, 40), Transparency = 0.35, CanCollide = false, CanQuery = false }, camp)
flame(ember, 1.7, 30)
-- seats by the fire
for i, a in { 0.3, 2.2, 4.1 } do
	local l = Nature.Log.Bark:Clone()
	l.Name = "SeatLog"
	l.Size = Vector3.new(4.2, 1.5, 1.5)
	l.CFrame = fireAt * CFrame.new(math.cos(a) * 5, 0.6, math.sin(a) * 5) * CFrame.Angles(0, -a + math.pi / 2, 0)
	l.CanCollide = true
	l.Parent = camp
end

-- Maren stands behind the counter, facing the door
local trader = mesh(Nature.Trader, 0.92, at(0, 0, 1.4) * CFrame.Angles(0, TRADER_YAW, 0), camp, "Trader")
spot("TraderSpot", at(0, 3, 1.4), camp)
-- where Tobias sits once he is home: on the log nearest the tent
spot("TobiasCampSpot", fireAt * CFrame.new(math.cos(0.3) * 5, -1.1, math.sin(0.3) * 5) * CFrame.Angles(0, -0.3 - math.pi / 2, 0), camp)
-- clear the trees and bushes the camp stands on
for _, folder in map:GetChildren() do
	if folder:IsA("Folder") and folder.Name ~= "TraderCamp" and folder.Name ~= "Cave" then
		for _, c in folder:GetChildren() do
			local pos = if c:IsA("Model") then c:GetPivot().Position elseif c:IsA("BasePart") then c.Position else nil
			if pos and (Vector3.new(pos.X, C.Y, pos.Z) - (face * CFrame.new(-2, 0, 0)).Position).Magnitude < 17 then
				c:Destroy()
			end
		end
	end
end
camp.Parent = map

---------------------------------------------------------------------------
-- The cave
---------------------------------------------------------------------------
old = map:FindFirstChild("Cave")
if old then
	old:Destroy()
end
local cave = Instance.new("Folder")
cave.Name = "Cave"

-- Tobias's lantern, dropped at the tunnel mouth in the ravine wall
do
	local p = floorAt(Vector3.new(366, -3, 279))
	if lanternTemplate and lanternTemplate:IsA("Model") then
		local l = lanternTemplate:Clone()
		l.Name = "DroppedLantern"
		l:ScaleTo(0.7)
		l:PivotTo(CFrame.new(p + Vector3.new(0, 0.35, 0)) * CFrame.Angles(math.rad(78), math.rad(30), 0))
		for _, d in l:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
			end
		end
		l.Parent = cave
	end
	local glow = part({ Name = "DroppedLanternGlow", Size = Vector3.new(0.3, 0.3, 0.3), Position = p + Vector3.new(0, 1, 0), Transparency = 1, CanCollide = false, CanQuery = false }, cave)
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 176, 100)
	pl.Range = 16
	pl.Brightness = 1.1
	pl.Shadows = true
	pl.Parent = glow
end

-- the rockfall sealing the alcove (x ~ 309): boulders with a Heave prompt each (QuestService)
local rockfall = Instance.new("Model")
rockfall.Name = "Rockfall"
do
	local base = floorAt(Vector3.new(310, -9, 271))
	local n = 0
	for row = 0, 2 do
		for col = -1, 1 do
			if not (row == 2 and col ~= 0) then
				n += 1
				local s = rng:NextNumber(1.5, 1.9)
				local b = rockPart(Vector3.new(s, s * 2.1, s * 1.2), CFrame.new(base + Vector3.new(rng:NextNumber(-0.8, 0.8), 1.2 + row * 2.7, col * 3.3)) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6.28), rng:NextNumber(-0.4, 0.4)), rockfall, true)
				b.Name = "Boulder"
				b.CanCollide = true
				b.CanQuery = true
			end
		end
	end
	part({ Name = "Seal", Size = Vector3.new(2, 13, 13), Position = base + Vector3.new(-0.5, 5, 0), Transparency = 1, CanCollide = true, CanQuery = false }, rockfall)
	spot("Centre", CFrame.new(base + Vector3.new(1.5, 3, 0)), rockfall)
end
rockfall.Parent = cave

-- the gate on the way down to the grotto: rotten shoring, opened by the quest
local gate = Instance.new("Model")
gate.Name = "Gate"
do
	local base = floorAt(Vector3.new(321, -12, 287))
	local look = CFrame.lookAt(base, base + Vector3.new(-3, 0, 14))
	for i = -2, 2 do
		wood(Vector3.new(1.1, 10, 0.4), look * CFrame.new(i * 1.9, 4.6, 0) * CFrame.Angles(0, 0, math.rad(i * 3 + rng:NextNumber(-4, 4))), gate, 0.55)
	end
	wood(Vector3.new(11, 0.9, 0.5), look * CFrame.new(0, 3, -0.4) * CFrame.Angles(0, 0, math.rad(8)), gate, 0.5)
	wood(Vector3.new(11, 0.9, 0.5), look * CFrame.new(0, 6.6, -0.4) * CFrame.Angles(0, 0, math.rad(-6)), gate, 0.5)
	for i = 1, 3 do
		rockPart(Vector3.new(1.2, 1.6, 1.2), look * CFrame.new((i - 2) * 3, 0.8, 1.6) * CFrame.Angles(0, i, 0), gate, true)
	end
	part({ Name = "Seal", Size = Vector3.new(13, 13, 1.5), CFrame = look * CFrame.new(0, 5, 0), Transparency = 1, CanCollide = true, CanQuery = false }, gate)
end
gate.Parent = cave

-- Tobias, slumped in the alcove
do
	local p = floorAt(Vector3.new(299, -9, 270))
	local slumped = CFrame.new(p + Vector3.new(0, -0.9, 0)) * CFrame.Angles(0, math.rad(-90), 0) * CFrame.Angles(math.rad(-28), 0, math.rad(6))
	local tobias = mesh(Nature.Trader, 0.9, slumped, cave, "Tobias")
	for _, d in tobias:GetChildren() do
		if d:IsA("MeshPart") and d.Name == "Cloak" then
			d.Color = Color3.fromRGB(88, 70, 52)
		end
	end
	spot("TobiasCaveSpot", slumped, cave)
end

-- ore and crystal nodes
local nodes = Instance.new("Folder")
nodes.Name = "Nodes"
local function node(kind: string, from: Vector3, scale: number)
	local p = floorAt(from)
	local template = if kind == "Ore" then Nature.OreNode else Nature.Crystal
	local m = mesh(template, scale, CFrame.new(p - Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), nodes, kind .. "Node")
	m:SetAttribute("Node", kind)
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") then
			d.CanCollide = true
			d.CanQuery = true
		end
	end
	local handle = spot("Handle", CFrame.new(p + Vector3.new(0, 1.4, 0)), m)
	m.PrimaryPart = handle
	if kind == "Crystal" then
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(96, 240, 226)
		l.Range = 13
		l.Brightness = 0.9
		l.Parent = handle
		for _, d in m:GetChildren() do
			if d:IsA("MeshPart") then
				d.Material = Enum.Material.Neon
				d.Transparency = 0.15
				d.Color = Color3.fromRGB(104, 224, 214)
			end
		end
	end
end
for _, v in {
	Vector3.new(404, 20, 228), Vector3.new(386, 14, 247), Vector3.new(376, 6, 266), Vector3.new(377, 4, 297), -- the ravine
	Vector3.new(341, -6, 247), Vector3.new(350, -6, 254), -- old camp
	Vector3.new(331, -8, 265), Vector3.new(316, -8, 279), -- the Collapse
	Vector3.new(323, -20, 318), -- grotto
} do
	node("Ore", v, rng:NextNumber(1.3, 1.7))
end
for _, v in { Vector3.new(299, -20, 319), Vector3.new(318, -20, 337), Vector3.new(324, -20, 327), Vector3.new(298, -20, 324), Vector3.new(311, -20, 311), Vector3.new(320, -20, 315) } do
	node("Crystal", v, rng:NextNumber(1.3, 2.1))
end
nodes.Parent = cave

-- stalactites and stalagmites
local deco = Instance.new("Folder")
deco.Name = "Formations"
local SPOTS = {
	{ Vector3.new(322, -9, 272), 12 }, { Vector3.new(345, -6, 251), 7 }, { Vector3.new(311, -21, 324), 16 },
	{ Vector3.new(358, -6, 280), 3 }, { Vector3.new(343, -9, 279), 3 }, { Vector3.new(320, -15, 290), 3 }, { Vector3.new(316, -20, 303), 3 },
}
for _, s in SPOTS do
	local centre, spread = s[1] :: Vector3, s[2] :: number
	for _ = 1, math.floor(spread * 1.3) do
		local from = centre + Vector3.new(rng:NextNumber(-spread, spread), 0, rng:NextNumber(-spread, spread))
		local top = ceilingAt(from)
		if top and top.Y - from.Y < 14 then
			local st = Nature.Stalactite.Stalactite:Clone()
			local k = rng:NextNumber(0.5, 1.5)
			st.Size = st.Size * Vector3.new(k, k * rng:NextNumber(0.8, 1.4), k)
			st.CFrame = CFrame.new(top - Vector3.new(0, st.Size.Y / 2 - 0.4, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
			st.CanCollide = false
			st.Parent = deco
		end
		if rng:NextNumber() < 0.4 then
			local floor = floorAt(from + Vector3.new(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3)))
			local sg2 = Nature.Stalactite.Stalactite:Clone()
			local k = rng:NextNumber(0.4, 0.9)
			sg2.Size = sg2.Size * k
			sg2.CFrame = CFrame.new(floor + Vector3.new(0, sg2.Size.Y / 2 - 0.3, 0)) * CFrame.Angles(math.pi, rng:NextNumber(0, 6.28), 0)
			sg2.CanCollide = false
			sg2.Parent = deco
		end
	end
end
-- small dead crystals glinting on the grotto walls (not harvestable)
for i = 1, 10 do
	local a = i / 10 * math.pi * 2
	local from = Vector3.new(311, -22, 324) + Vector3.new(math.cos(a) * 13, 0, math.sin(a) * 11)
	local p = floorAt(from)
	local c = Nature.Crystal.Crystal_Cluster:Clone()
	c.Size = c.Size * rng:NextNumber(0.35, 0.7)
	c.CFrame = CFrame.new(p + Vector3.new(0, 0.2, 0)) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), a, rng:NextNumber(-0.5, 0.5))
	c.Material = Enum.Material.Neon
	c.Color = Color3.fromRGB(70, 170, 164)
	c.Transparency = 0.3
	c.CanCollide = false
	c.Parent = deco
end
deco.Parent = cave

-- the old camp: Tobias's bedroll and his cache
do
	local p = floorAt(Vector3.new(345, -6, 250))
	part({ Name = "Bedroll", Size = Vector3.new(2.4, 0.35, 5.2), CFrame = CFrame.new(p + Vector3.new(2.5, 0.2, 1)) * CFrame.Angles(0, 0.5, 0), Material = Enum.Material.Fabric, MaterialVariant = "Sailcloth", Color = Color3.fromRGB(110, 96, 78), CanCollide = false }, cave)
	local chest = part({ Name = "Cache", Size = Vector3.new(3, 1.9, 1.9), CFrame = CFrame.new(p + Vector3.new(-2.5, 0.95, -1.5)) * CFrame.Angles(0, -0.4, 0), Material = Enum.Material.WoodPlanks, MaterialVariant = "Driftwood", Color = Color3.fromRGB(120, 98, 76) }, cave)
	part({ Name = "CacheBand", Size = Vector3.new(3.06, 0.3, 1.96), CFrame = chest.CFrame * CFrame.new(0, 0.5, 0), Material = Enum.Material.CorrodedMetal, Color = Color3.fromRGB(90, 74, 62), CanCollide = false }, cave)
	wood(Vector3.new(0.25, 3.4, 0.25), CFrame.new(p + Vector3.new(0.5, 1.2, -3.2)) * CFrame.Angles(0, 0, math.rad(64)), cave, 0.6).Name = "PickHandle"
	part({ Name = "PickHead", Size = Vector3.new(0.3, 0.3, 2.2), CFrame = CFrame.new(p + Vector3.new(-1.0, 1.95, -3.2)), Material = Enum.Material.CorrodedMetal, Color = Color3.fromRGB(86, 76, 70), CanCollide = false }, cave)
end
cave.Parent = map

-- cairns marking the way from the camp to the Scar
local cairns = Instance.new("Folder")
cairns.Name = "Cairns"
for i = 1, 7 do
	local t = i / 8
	local p = floorAt(Vector3.new(50 + (424 - 50) * t + rng:NextNumber(-8, 8), 80, 198 + (214 - 198) * t + math.sin(t * 6) * 22))
	for j = 0, 3 do
		local s = 0.75 - j * 0.15
		local r = rockPart(Vector3.new(s, s * 1.3, s), CFrame.new(p + Vector3.new(0, 0.35 + j * 0.75, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), cairns)
		r.Name = "CairnStone"
	end
end
cairns.Parent = camp

return `camp at {C}; {#nodes:GetChildren()} nodes, {#deco:GetChildren()} formations, {#rockfall:GetChildren()} rockfall parts`
