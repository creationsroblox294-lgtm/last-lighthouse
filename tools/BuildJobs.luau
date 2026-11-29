-- BuildJobs: the world pieces for the side quests (JobService). Run once in Studio (Edit).
-- Rebuilds Map.Jobs: 6 bottles on the beaches, 3 signal fires on the far hills, and the job
-- board at the trader's camp. Safe to run again.
local Workspace = game:GetService("Workspace")
local map = Workspace:WaitForChild("Map")
local old = map:FindFirstChild("Jobs")
if old then old:Destroy() end
local root = Instance.new("Folder"); root.Name = "Jobs"
local Nature = game:GetService("ReplicatedStorage"):WaitForChild("Assets"):WaitForChild("Nature")
local ROCKS = { Nature.RockA.RockA, Nature.RockB.RockB, Nature.RockC.RockC }
local function rock(parent, size, cf, pick, tint)
	local r = ROCKS[pick]:Clone()
	r.Name = "Stone"; r.Size = size; r.CFrame = cf; r.Anchored = true; r.CanCollide = true
	r.Color = tint
	r.Parent = parent
	return r
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { Workspace.Terrain }
params.IgnoreWater = true
local function ground(x: number, z: number): number?
	local hit = Workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -400, 0), params)
	return hit and hit.Position.Y
end
local function part(parent, name, size, cf, material, color, shape)
	local p = Instance.new("Part")
	p.Name = name; p.Size = size; p.CFrame = cf; p.Material = material; p.Color = color
	p.Anchored = true; p.CanCollide = false; p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.Parent = parent
	return p
end

-- Bottles -----------------------------------------------------------------
local BOTTLES = { {626, 190}, {261, 625}, {10, 782}, {-310, 744}, {-565, -142}, {273, -266} }
local bottles = Instance.new("Folder"); bottles.Name = "Bottles"; bottles.Parent = root
for i, at in BOTTLES do
	-- walk in from the shore toward the island's middle until there is dry sand above the tide
	local x, z = at[1], at[2]
	local dir = Vector3.new(-x, 0, -z).Unit
	local y = ground(x, z)
	local tries = 0
	while (not y or y < 2.2) and tries < 30 do
		x += dir.X * 3; z += dir.Z * 3; tries += 1
		y = ground(x, z)
	end
	y = y or 3
	local m = Instance.new("Model"); m.Name = "Bottle" .. i
	local tilt = CFrame.new(x, y + 0.45, z) * CFrame.Angles(0, i * 1.3, 0) * CFrame.Angles(0, 0, math.rad(72))
	local body = part(m, "Glass", Vector3.new(1.5, 0.8, 0.8), tilt, Enum.Material.Glass, Color3.fromRGB(96, 142, 120), Enum.PartType.Cylinder)
	body.Transparency = 0.35; body.CastShadow = false
	local neck = part(m, "Neck", Vector3.new(0.7, 0.36, 0.36), tilt * CFrame.new(1.05, 0, 0), Enum.Material.Glass, Color3.fromRGB(96, 142, 120), Enum.PartType.Cylinder)
	neck.Transparency = 0.35; neck.CastShadow = false
	part(m, "Cork", Vector3.new(0.3, 0.34, 0.34), tilt * CFrame.new(1.5, 0, 0), Enum.Material.Wood, Color3.fromRGB(150, 116, 78), Enum.PartType.Cylinder)
	part(m, "Letter", Vector3.new(1.0, 0.42, 0.42), tilt * CFrame.new(-0.05, 0, 0), Enum.Material.Fabric, Color3.fromRGB(222, 208, 176), Enum.PartType.Cylinder)
	local glint = Instance.new("PointLight"); glint.Color = Color3.fromRGB(190, 230, 205); glint.Brightness = 0.5; glint.Range = 7; glint.Parent = body
	m.PrimaryPart = body
	m.Parent = bottles
end

-- Signal fires --------------------------------------------------------------
local BEACONS = { {-490, 470}, {90, -160}, {170, 560} }
local beacons = Instance.new("Folder"); beacons.Name = "Beacons"; beacons.Parent = root
local STONE = Color3.fromRGB(104, 104, 100)
for i, at in BEACONS do
	local x, z = at[1], at[2]
	local y = ground(x, z) or 8
	local m = Instance.new("Model"); m.Name = "Beacon" .. i
	local base = CFrame.new(x, y, z)
	-- a dry-stone cairn: three courses, each a ring of rough blocks
	local rng = Random.new(100 + i)
	for course = 0, 2 do
		local r = 3.1 - course * 0.55
		local count = 9 - course * 2
		for k = 1, count do
			local a = (k / count) * math.pi * 2 + course * 0.4
			local s = Vector3.new(rng:NextNumber(2.0, 2.7), rng:NextNumber(1.5, 1.9), rng:NextNumber(1.7, 2.3))
			rock(m, s, base * CFrame.new(math.cos(a) * r, 0.5 + course * 1.25, math.sin(a) * r) * CFrame.Angles(rng:NextNumber(-0.15, 0.15), -a + rng:NextNumber(-0.4, 0.4), rng:NextNumber(-0.15, 0.15)), rng:NextInteger(1, 3), STONE:Lerp(Color3.fromRGB(150, 150, 140), rng:NextNumber()))
		end
	end
	rock(m, Vector3.new(5, 4.2, 5), base * CFrame.new(0, 1.8, 0), 2, Color3.fromRGB(110, 110, 104))
	local bowl = part(m, "Bowl", Vector3.new(0.9, 3.6, 3.6), base * CFrame.new(0, 4.0, 0) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.CorrodedMetal, Color3.fromRGB(58, 46, 40), Enum.PartType.Cylinder)
	bowl.CanCollide = true
	for k = 1, 5 do
		local a = k * 1.26
		local l = Nature.Log.Bark:Clone()
		l.Name = "Log"; l.Size = l.Size * (2.8 / math.max(l.Size.X, l.Size.Y, l.Size.Z)); l.Anchored = true; l.CanCollide = false
		l.CFrame = base * CFrame.new(0, 4.75, 0) * CFrame.Angles(0, a, math.rad(18)); l.Color = Color3.fromRGB(70, 60, 54)
		l.Parent = m
	end
	local at0 = Instance.new("Attachment"); at0.Name = "Fire"; at0.CFrame = CFrame.Angles(0, 0, math.rad(-90)) * CFrame.new(0, 0.8, 0); at0.Parent = bowl
	local fire = Instance.new("ParticleEmitter"); fire.Name = "Flame"
	fire.Texture = "rbxasset://textures/particles/fire_main.dds"
	fire.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 214, 140)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 132, 44)), ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 36, 16)) })
	fire.LightEmission = 0.8; fire.Rate = 38; fire.Lifetime = NumberRange.new(0.9, 1.6); fire.Speed = NumberRange.new(5, 9)
	fire.SpreadAngle = Vector2.new(14, 14); fire.Rotation = NumberRange.new(0, 360); fire.RotSpeed = NumberRange.new(-60, 60)
	fire.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.6), NumberSequenceKeypoint.new(0.5, 2.0), NumberSequenceKeypoint.new(1, 0.3) })
	fire.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.7, 0.4), NumberSequenceKeypoint.new(1, 1) })
	fire.EmissionDirection = Enum.NormalId.Top; fire.Enabled = false; fire.Parent = at0
	local smoke = Instance.new("ParticleEmitter"); smoke.Name = "Smoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(70, 68, 66)); smoke.Rate = 9; smoke.Lifetime = NumberRange.new(4, 6); smoke.Speed = NumberRange.new(6, 9)
	smoke.SpreadAngle = Vector2.new(8, 8); smoke.Rotation = NumberRange.new(0, 360); smoke.RotSpeed = NumberRange.new(-20, 20)
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 7) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
	smoke.EmissionDirection = Enum.NormalId.Top; smoke.Enabled = false; smoke.Parent = at0
	local glow = Instance.new("PointLight"); glow.Name = "Glow"; glow.Color = Color3.fromRGB(255, 160, 80); glow.Brightness = 3; glow.Range = 46; glow.Shadows = true; glow.Enabled = false; glow.Parent = at0
	m.PrimaryPart = bowl
	m.Parent = beacons
end

-- Job board at the trader's camp ----------------------------------------------
local BOARD = Vector3.new(48, 0, 208) -- a few steps from Maren's fire, facing it, clear of her sign
local by = ground(BOARD.X, BOARD.Z) or 10
local board = Instance.new("Model"); board.Name = "Board"
local facing = CFrame.lookAt(Vector3.new(BOARD.X, by, BOARD.Z), Vector3.new(30, by, 196))
local WOOD = Color3.fromRGB(86, 64, 46)
for _, sx in { -2.2, 2.2 } do
	part(board, "Post", Vector3.new(0.5, 6.4, 0.5), facing * CFrame.new(sx, 3.2, 0), Enum.Material.Wood, WOOD).CanCollide = true
end
local face = part(board, "Face", Vector3.new(4.6, 3.2, 0.3), facing * CFrame.new(0, 4.4, 0), Enum.Material.WoodPlanks, Color3.fromRGB(104, 80, 58))
face.CanCollide = true
part(board, "Roof", Vector3.new(5.6, 0.3, 1.4), facing * CFrame.new(0, 6.5, -0.1) * CFrame.Angles(math.rad(-12), 0, 0), Enum.Material.WoodPlanks, WOOD)
local rng = Random.new(7)
for k = 1, 5 do
	local note = part(board, "Note", Vector3.new(rng:NextNumber(0.9, 1.2), rng:NextNumber(0.8, 1.0), 0.05),
		facing * CFrame.new(-1.6 + ((k - 1) % 3) * 1.55 + rng:NextNumber(-0.1, 0.1), 4.6 - math.floor((k - 1) / 3) * 1.15, -0.18) * CFrame.Angles(0, 0, rng:NextNumber(-0.12, 0.12)),
		Enum.Material.Fabric, Color3.fromRGB(214, 200, 168):Lerp(Color3.fromRGB(186, 170, 138), rng:NextNumber()))
	note.CastShadow = false
end
local gui = Instance.new("SurfaceGui"); gui.Face = Enum.NormalId.Front; gui.PixelsPerStud = 40; gui.LightInfluence = 1; gui.Parent = face
local head = Instance.new("TextLabel"); head.BackgroundTransparency = 1; head.Size = UDim2.new(1, 0, 0.2, 0); head.Text = "JOBS"
head.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold); head.TextScaled = true; head.TextColor3 = Color3.fromRGB(40, 30, 22); head.Parent = gui
board.PrimaryPart = face
board.Parent = root

root.Parent = map
local out = {}
for _, b in bottles:GetChildren() do table.insert(out, `{b.Name} {b.PrimaryPart.Position}`) end
for _, b in beacons:GetChildren() do table.insert(out, `{b.Name} {b.PrimaryPart.Position}`) end
table.insert(out, `Board {face.Position}`)
print(table.concat(out, "\n"))
return table.concat(out, "\n")
