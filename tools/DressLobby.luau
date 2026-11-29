--!nocheck
-- DressLobby: fills the harbor in so it looks like a place and not a stage. Run once in Studio
-- (Edit); safe to run again (rebuilds Workspace.Lobby.Dressing). Uses the Blender meshes in
-- ReplicatedStorage.Assets.Nature, like tools/RealismPass.luau:
--   a treeline of pines and oaks on the rise behind the beach and up both headlands
--   bushes and dead snags along the edge of the grass
--   boulders at both ends of the bay and in the shallows, pebbles on the sand
--   driftwood on the tide line
-- Nothing is put on the path from the spawn to the dock, or on top of the huts and props.
local Workspace = game:GetService("Workspace")
local Nature = game:GetService("ReplicatedStorage").Assets.Nature
local lobby = Workspace:WaitForChild("Lobby")
local L = Vector3.new(3200, 0, 0)
local old = lobby:FindFirstChild("Dressing")
if old then old:Destroy() end
local root = Instance.new("Folder"); root.Name = "Dressing"
local rng = Random.new(2024)
local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { Workspace.Terrain }
terrainOnly.IgnoreWater = true
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.FilterDescendantsInstances = { lobby }

local steps = 0
local function breathe()
	steps += 1
	if steps % 25 == 0 then task.wait() end
end
-- ground under a harbor-space point, or nil if it is water, built on, or on the path
local function ground(x: number, z: number, clear: number, minY: number, maxY: number): (Vector3?, Vector3?)
	local hit = Workspace:Raycast(L + Vector3.new(x, 200, z), Vector3.new(0, -400, 0), terrainOnly)
	if not hit or hit.Position.Y < minY or hit.Position.Y > maxY then return nil end
	if math.abs(z) < 16 and x < 250 then return nil end -- the way from the spawn down to the dock
	if #Workspace:GetPartBoundsInBox(CFrame.new(hit.Position + Vector3.new(0, 4, 0)), Vector3.new(clear, 10, clear), overlap) > 0 then return nil end
	return hit.Position, hit.Normal
end
local function place(template: Model, scale: number, cf: CFrame, into: Instance, collide: boolean, tint: Color3?)
	local c = template:Clone()
	c:ScaleTo(scale)
	c:PivotTo(cf)
	for _, p in c:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = collide and p.Name ~= "Leaves"
			p.CanTouch = false
			if p.Name == "Leaves" then
				p.CanQuery = false
				local sa = p:FindFirstChildOfClass("SurfaceAppearance")
				if sa and tint then sa.Color = tint end
			end
		end
	end
	c.Parent = into
	return c
end
local count = {}
local function note(kind) count[kind] = (count[kind] or 0) + 1 end

-- Treeline ----------------------------------------------------------------------------
local trees = Instance.new("Folder"); trees.Name = "Trees"; trees.Parent = root
local PINES = { "PineA", "PineB", "PineC" }
local OAKS = { "OakA", "OakB" }
local tries = 0
while (count.Tree or 0) < 46 and tries < 900 do
	tries += 1
	local x = rng:NextNumber(165, 470)
	local z = rng:NextNumber(-330, 330)
	-- keep the middle of the rise open so the huts and the sky read; thicken toward the sides
	if math.abs(z) < 60 and x < 300 and rng:NextNumber() < 0.8 then continue end
	local pos, normal = ground(x, z, 9, 4.5, 90)
	if pos and normal.Y > 0.82 then
		local pine = rng:NextNumber() < 0.68
		local name = if pine then PINES[rng:NextInteger(1, 3)] else OAKS[rng:NextInteger(1, 2)]
		local tint = if pine then Color3.fromRGB(196, 214, 190):Lerp(Color3.fromRGB(150, 176, 150), rng:NextNumber()) else Color3.fromRGB(206, 214, 170):Lerp(Color3.fromRGB(160, 178, 128), rng:NextNumber())
		local m = place(Nature[name], rng:NextNumber(0.85, 1.35), CFrame.new(pos - Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), trees, true, tint)
		m.Name = name
		note("Tree"); breathe()
	end
end

-- and up the hills behind, so they are wooded and not bare domes
tries = 0
while (count.HillTree or 0) < 60 and tries < 1500 do
	tries += 1
	local x = rng:NextNumber(150, 560)
	local z = rng:NextNumber(-420, 420)
	local pos, normal = ground(x, z, 9, 11, 130)
	if pos and normal.Y > 0.5 then
		local name = PINES[rng:NextInteger(1, 3)]
		local m = place(Nature[name], rng:NextNumber(0.9, 1.5), CFrame.new(pos - Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), trees, false, Color3.fromRGB(186, 204, 182):Lerp(Color3.fromRGB(140, 164, 142), rng:NextNumber()))
		m.Name = name
		note("HillTree"); breathe()
	end
end

-- Bushes and snags along the grass line ----------------------------------------------------
local brush = Instance.new("Folder"); brush.Name = "Brush"; brush.Parent = root
tries = 0
while (count.Bush or 0) < 54 and tries < 900 do
	tries += 1
	local x = rng:NextNumber(142, 260)
	local z = rng:NextNumber(-300, 300)
	local pos, normal = ground(x, z, 5, 4.2, 60)
	if pos and normal.Y > 0.75 then
		local m = place(Nature.Bush, rng:NextNumber(0.8, 1.5), CFrame.new(pos - Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), brush, false, Color3.fromRGB(190, 204, 160):Lerp(Color3.fromRGB(150, 160, 120), rng:NextNumber()))
		m.Name = "Bush"
		note("Bush"); breathe()
	end
end
tries = 0
while (count.Snag or 0) < 7 and tries < 300 do
	tries += 1
	local x = rng:NextNumber(135, 230)
	local z = rng:NextNumber(-280, 280)
	local pos = ground(x, z, 7, 3.5, 40)
	if pos then
		local m = place(Nature.Snag, rng:NextNumber(0.7, 1.1), CFrame.new(pos - Vector3.new(0, 0.4, 0)) * CFrame.Angles(rng:NextNumber(-0.08, 0.08), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.08, 0.08)), brush, true)
		m.Name = "Snag"
		note("Snag"); breathe()
	end
end

-- Rocks ------------------------------------------------------------------------------------
local rocks = Instance.new("Folder"); rocks.Name = "Rocks"; rocks.Parent = root
local ROCKS = { Nature.RockA.RockA, Nature.RockB.RockB, Nature.RockC.RockC }
local function rock(pos: Vector3, size: number, sink: number)
	local r = ROCKS[rng:NextInteger(1, 3)]:Clone()
	local s = Vector3.new(size * rng:NextNumber(0.8, 1.3), size * rng:NextNumber(0.55, 0.9), size * rng:NextNumber(0.8, 1.3))
	r.Size = s
	r.CFrame = CFrame.new(pos + Vector3.new(0, s.Y * (0.5 - sink), 0)) * CFrame.Angles(rng:NextNumber(-0.25, 0.25), rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.25, 0.25))
	r.Anchored = true; r.CanCollide = size > 2.5; r.CanTouch = false
	r.Name = "Rock"
	r.Parent = rocks
	note("Rock"); breathe()
end
-- boulder fields where the headlands meet the water, on both sides of the bay
for _, side in { -1, 1 } do
	for _ = 1, 26 do
		local x = rng:NextNumber(40, 135)
		local z = side * rng:NextNumber(120, 250)
		local hit = Workspace:Raycast(L + Vector3.new(x, 200, z), Vector3.new(0, -400, 0), terrainOnly)
		if hit and hit.Position.Y > -5 and hit.Position.Y < 30 then
			rock(hit.Position, rng:NextNumber(3, 11), 0.3)
		end
	end
end
-- a few standing in the shallows either side of the dock
for _ = 1, 12 do
	local x = rng:NextNumber(55, 95)
	local z = (if rng:NextNumber() < 0.5 then -1 else 1) * rng:NextNumber(34, 115)
	local hit = Workspace:Raycast(L + Vector3.new(x, 200, z), Vector3.new(0, -400, 0), terrainOnly)
	if hit and hit.Position.Y > -6 and hit.Position.Y < 1 then
		rock(hit.Position, rng:NextNumber(2.5, 6), 0.25)
	end
end
-- pebbles and small stones on the sand
tries = 0
local pebbles = 0
while pebbles < 70 and tries < 600 do
	tries += 1
	local pos = ground(rng:NextNumber(96, 150), rng:NextNumber(-150, 150), 2, 0.2, 6.5)
	if pos then
		rock(pos, rng:NextNumber(0.5, 1.8), 0.35)
		pebbles += 1
	end
end

-- Driftwood on the tide line -------------------------------------------------------------------
local drift = Instance.new("Folder"); drift.Name = "Driftwood"; drift.Parent = root
tries = 0
while (count.Driftwood or 0) < 11 and tries < 300 do
	tries += 1
	local pos = ground(rng:NextNumber(99, 122), rng:NextNumber(-140, 140), 9, 0.4, 4)
	if pos then
		local l = Nature.Log.Bark:Clone()
		local long = math.max(l.Size.X, l.Size.Y, l.Size.Z)
		l.Size = l.Size * (rng:NextNumber(5, 11) / long)
		l.Material = Enum.Material.WoodPlanks -- the Driftwood variant is made for planks
		l.MaterialVariant = "Driftwood"
		l.Color = Color3.fromRGB(168, 156, 140):Lerp(Color3.fromRGB(120, 110, 100), rng:NextNumber())
		l.CFrame = CFrame.new(pos + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), rng:NextNumber(-0.06, 0.06))
		l.Anchored = true; l.CanCollide = true; l.CanTouch = false
		l.Name = "Driftwood"
		l.Parent = drift
		note("Driftwood"); breathe()
	end
end

root.Parent = lobby
-- the old builds (dock, huts, boats, boards) get the same weathered planks, greyed toward driftwood
local grey = Color3.fromRGB(124, 112, 98)
for _, name in { "Dock", "Huts", "Boats", "Props", "Boards", "Lanterns" } do
	local f = lobby:FindFirstChild(name)
	for _, p in (if f then f:GetDescendants() else {}) do
		if p:IsA("BasePart") and p.Material == Enum.Material.WoodPlanks and p.MaterialVariant == "" then
			p.MaterialVariant = "Driftwood"
			p.Color = p.Color:Lerp(grey, 0.4)
		end
	end
end
local out = {}
for k, v in count do table.insert(out, k .. "=" .. v) end
table.sort(out)
return table.concat(out, " ")
