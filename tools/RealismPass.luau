--!strict
-- Realism pass: swaps the blocky props for the Blender meshes in ReplicatedStorage.Assets.Nature
-- (assets/nature, LastLighthouse_Nature.blend) and retunes the terrain, water and base lighting.
-- Run once in Studio (Edit). Safe to re-run: anything already swapped is skipped.
--
--   Trees    PineGrove Pine/Oak, Forage AppleTree, Lobby trees: the Trunk part stays as an
--            invisible collider (all the tree code looks for "Trunk" and "Leaves"); the look is
--            a Bark MeshPart (PineBark / OakBark material) + a Leaves MeshPart (alpha cards).
--   Bushes   Jungle Bush, Forage BerryBush: one Leaves card mesh, no collision
--   Rocks    Meadow Rock stones: rock meshes with the MossyBoulder material
--   Logs     Meadow FallenLog: the log mesh with bark
--   Flowers  the blocky flowers become low ferns (some are removed)

local Nature = game.ReplicatedStorage.Assets.Nature
local map = workspace:FindFirstChild("Map") or game.ServerStorage.Parked:FindFirstChild("Map")
local lobby = workspace:FindFirstChild("Lobby") or game.ServerStorage.Parked:FindFirstChild("Lobby")
local rng = Random.new(77)
local count: { [string]: number } = {}
local steps = 0
local function tick(kind: string)
	count[kind] = (count[kind] or 0) + 1
	steps += 1
	if steps % 60 == 0 then
		task.wait()
	end
end

-- template heights (studs) at scale 1
local PINES = { { "PineA", 28 }, { "PineB", 22 }, { "PineC", 33 } }
local function place(template: Model, scale: number, cf: CFrame, into: Instance, tint: Color3?)
	local c = template:Clone()
	c:ScaleTo(scale)
	c:PivotTo(cf)
	for _, p in c:GetChildren() do
		if tint and p:IsA("MeshPart") and p.Name == "Leaves" then
			local sa = p:FindFirstChildOfClass("SurfaceAppearance")
			if sa then
				sa.Color = tint
			end
		end
		p.Parent = into
	end
	c:Destroy()
end

local function dressTree(tree: Instance, kind: string)
	local trunk = tree:FindFirstChild("Trunk") or tree:FindFirstChild("Stem")
	if not (trunk and trunk:IsA("BasePart")) or tree:FindFirstChild("Bark") then
		return
	end
	local base = trunk.Position - Vector3.new(0, trunk.Size.Y / 2, 0)
	for _, c in tree:GetChildren() do
		if c:IsA("BasePart") and c ~= trunk and (c.Name == "Leaves" or c.Name == "Root") then
			c:Destroy()
		end
	end
	local yaw = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	local shade = rng:NextNumber(0.72, 1)
	if kind == "Pine" then
		if rng:NextNumber() < 0.06 then
			place(Nature.Snag, trunk.Size.Y / 19.5 * rng:NextNumber(0.85, 1.05), CFrame.new(base) * yaw, tree)
		else
			local pick = PINES[rng:NextInteger(1, #PINES)]
			local scale = trunk.Size.Y / (pick[2] :: number) * rng:NextNumber(0.95, 1.2)
			place((Nature :: any)[pick[1]], scale, CFrame.new(base) * yaw, tree, Color3.new(0.62 * shade, 0.72 * shade, 0.6 * shade))
		end
	elseif kind == "Oak" then
		local big = rng:NextNumber() < 0.55
		local scale = trunk.Size.Y * 1.3 / (if big then 22.6 else 19.2) * rng:NextNumber(0.9, 1.15)
		place(if big then Nature.OakA else Nature.OakB, scale, CFrame.new(base) * yaw, tree, Color3.new(0.78 * shade, 0.82 * shade, 0.7 * shade))
	else -- apple tree
		place(Nature.OakB, trunk.Size.Y * 1.45 / 19.2, CFrame.new(base) * yaw, tree, Color3.new(0.8 * shade, 0.88 * shade, 0.7 * shade))
	end
	trunk.Transparency = 1
	trunk.CastShadow = false
	tick(kind)
end

if map then
	local grove = map:FindFirstChild("PineGrove")
	if grove then
		for _, t in grove:GetChildren() do
			if t:IsA("Model") and (t.Name == "Pine" or t.Name == "Oak") then
				dressTree(t, t.Name)
			end
		end
	end

	local jungle = map:FindFirstChild("Jungle")
	local fern = jungle and jungle:FindFirstChild("Fern")
	if jungle then
		for _, b in jungle:GetChildren() do
			if b:IsA("Model") and b.Name == "Bush" and not b:FindFirstChild("Leaves") then
				local lo, wide = math.huge, 0
				local centre = Vector3.zero
				local n = 0
				for _, p in b:GetChildren() do
					if p:IsA("BasePart") then
						lo = math.min(lo, p.Position.Y - p.Size.Y / 2)
						wide = math.max(wide, p.Size.X)
						centre += p.Position
						n += 1
						p:Destroy()
					end
				end
				if n > 0 then
					centre /= n
					local shade = rng:NextNumber(0.6, 0.95)
					place(Nature.Bush, wide * 1.7 / 6.4 * rng:NextNumber(0.85, 1.2), CFrame.new(centre.X, lo - 0.15, centre.Z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), b, Color3.new(0.7 * shade, 0.8 * shade, 0.62 * shade))
					tick("Bush")
				end
			end
		end
	end

	local meadow = map:FindFirstChild("Meadow")
	if meadow then
		local rocks = { Nature.RockA.RockA, Nature.RockB.RockB, Nature.RockC.RockC }
		for _, m in meadow:GetChildren() do
			if m:IsA("Model") and m.Name == "Rock" then
				for _, s in m:GetChildren() do
					if s:IsA("Part") and s.Name == "Stone" then
						local mesh = rocks[rng:NextInteger(1, #rocks)]:Clone()
						mesh.Name = "Stone"
						mesh.Size = Vector3.new(s.Size.X * 1.35, s.Size.Y * 1.3, s.Size.Z * 1.35)
						mesh.CFrame = CFrame.new(s.Position - Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
						mesh.CanCollide = true
						mesh.CanQuery = true
						mesh.Parent = m
						s:Destroy()
						tick("Stone")
					end
				end
			elseif m:IsA("Model") and m.Name == "FallenLog" then
				local log = m:FindFirstChild("Log")
				if log and log:IsA("Part") then
					local mesh = Nature.Log.Bark:Clone()
					mesh.Name = "Log"
					mesh.Size = Vector3.new(log.Size.X * 1.03, log.Size.Y * 1.22, log.Size.Z * 1.28)
					mesh.CFrame = log.CFrame
					mesh.CanCollide = true
					mesh.CanQuery = true
					mesh.Parent = m
					for _, p in m:GetChildren() do
						if p ~= mesh then
							p:Destroy()
						end
					end
					tick("Log")
				end
			elseif m:IsA("Model") and m.Name == "Flowers" then
				local pos = m:GetPivot().Position
				local lo = math.huge
				for _, p in m:GetChildren() do
					if p:IsA("BasePart") then
						lo = math.min(lo, p.Position.Y - p.Size.Y / 2)
					end
				end
				m:Destroy()
				if fern and fern:IsA("Model") and rng:NextNumber() < 0.45 and lo < math.huge then
					local f = fern:Clone()
					f:ScaleTo(fern:GetScale() * rng:NextNumber(0.45, 0.8))
					local _, size = f:GetBoundingBox()
					f:PivotTo(CFrame.new(pos.X, lo + size.Y / 2 - 0.2, pos.Z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
					f.Parent = meadow
					tick("Fern")
				else
					tick("FlowerRemoved")
				end
			end
		end
	end

	local forage = map:FindFirstChild("Forage")
	if forage then
		for _, m in forage:GetChildren() do
			if m.Name == "AppleTree" then
				dressTree(m, "Apple")
			elseif m.Name == "BerryBush" and not m:FindFirstChild("Leaves") then
				local pick = m:FindFirstChild("PickPart")
				if pick and pick:IsA("BasePart") then
					for _, p in m:GetChildren() do
						if p:IsA("BasePart") and p ~= pick and p.Name ~= "Berry" then
							p:Destroy()
						end
					end
					place(Nature.Bush, pick.Size.X * 1.15 / 6.4, CFrame.new(pick.Position - Vector3.new(0, pick.Size.Y / 2 + 0.1, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), m, Color3.new(0.55, 0.68, 0.5))
					tick("BerryBush")
				end
			else
				for _, p in m:GetChildren() do
					if p:IsA("BasePart") and p.Name == "Soil" then
						p.Material = Enum.Material.Ground
						p.Color = Color3.fromRGB(74, 58, 42)
					elseif p:IsA("BasePart") and p.Name == "Vine" then
						p.Material = Enum.Material.Grass
						p.Color = Color3.fromRGB(52, 78, 40)
					end
				end
			end
		end
	end
end

if lobby then
	for _, d in lobby:GetDescendants() do
		if d:IsA("Model") and d:FindFirstChild("Trunk") and d:FindFirstChild("Leaves") and not d:FindFirstChild("Bark") then
			dressTree(d, if d.Name == "Oak" then "Oak" else "Pine")
		end
	end
end

-- terrain, water, base lighting (the per-phase look is Config.PhaseLook)
local T = workspace.Terrain
local COLORS: { [string]: Color3 } = {
	Grass = Color3.fromRGB(74, 92, 50),
	LeafyGrass = Color3.fromRGB(64, 80, 46),
	Sand = Color3.fromRGB(158, 146, 120),
	Ground = Color3.fromRGB(84, 68, 50),
	Mud = Color3.fromRGB(66, 54, 42),
	Rock = Color3.fromRGB(98, 98, 96),
	Slate = Color3.fromRGB(70, 72, 76),
	Basalt = Color3.fromRGB(44, 44, 48),
}
for name, c in COLORS do
	T:SetMaterialColor((Enum.Material :: any)[name], c)
end
T.WaterColor = Color3.fromRGB(34, 62, 70)
T.WaterTransparency = 0.6
T.WaterReflectance = 0.45
T.WaterWaveSize = 0.28
T.WaterWaveSpeed = 11
T.Decoration = true

local L = game.Lighting
L.EnvironmentDiffuseScale = 1
L.EnvironmentSpecularScale = 1
L.ShadowSoftness = 0.2
L.GlobalShadows = true
local grade = L:FindFirstChild("Grade")
if grade and grade:IsA("ColorCorrectionEffect") then
	grade.Brightness = 0
	grade.Contrast = 0.1
	grade.Saturation = -0.16
	grade.TintColor = Color3.fromRGB(238, 244, 250)
end
local bloom = L:FindFirstChild("Bloom")
if bloom and bloom:IsA("BloomEffect") then
	bloom.Intensity = 0.22
	bloom.Size = 30
	bloom.Threshold = 1.8
end
local atm = L:FindFirstChildOfClass("Atmosphere")
if atm then
	atm.Glare = 0.15
	atm.Offset = 0.2
end
local clouds = T:FindFirstChildOfClass("Clouds")
if clouds then
	clouds.Cover = 0.68
	clouds.Density = 0.75
	clouds.Color = Color3.fromRGB(196, 202, 210)
end

local out = {}
for k, v in count do
	table.insert(out, `{k}={v}`)
end
return table.concat(out, " ")
