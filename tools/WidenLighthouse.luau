--!nocheck
-- WidenLighthouse: makes the tower K times wider without making it any taller, so there is
-- room to move about inside. Run once in Studio (Edit); it refuses to run twice (the model
-- gets a "Widened" attribute). The tower as it was is kept in ServerStorage.Lighthouse_Narrow.
--
-- The tower leans 3.5 degrees, so everything is worked out in the tower's own frame (origin at
-- the plinth, Y up the axis). In that frame:
--   structure  walls, floors, hatches, windows, railings, the lantern and the dome are stretched:
--              position x and z times K, and every side of the part that lies flat times K.
--   furniture  beds, chairs, sconces, ladders, the lamp and the crates keep their size and are
--              only moved outward: things against a wall stay against it, things in the middle
--              of a room move with their middle.
-- After running: BuildService's door barricade, Config.World.DoorFront and LadderController's
-- step-off distance were moved by hand to match (see those files).
local K = 1.4
local L = workspace.Map.Lighthouse
if L:GetAttribute("Widened") then
	return "already widened x" .. tostring(L:GetAttribute("Widened"))
end
local backup = game.ServerStorage:FindFirstChild("Lighthouse_Narrow")
if not backup then
	backup = L:Clone()
	backup.Name = "Lighthouse_Narrow"
	backup.Parent = game.ServerStorage
end

local T = CFrame.new(L.Base.Plinth.Position) * CFrame.Angles(math.rad(3.521), 0, 0)
local TR = T.Rotation
local function flat(v) return Vector3.new(v.X, 0, v.Z) end

-- models that are moved whole. true = held against the wall (the point furthest out is what
-- moves with the wall), false = moved with their middle
local RIGID_MODELS = {
	Sconce = true, Painting = true, Fireplace = true, Bookshelf = true, Bed = true, Nightstand = true,
	Armchair = true, CraftingTable = true,
	Ladder = false, BunkRug = false, DiningRug = false, HearthRug = false, Table = false, Chair = false,
	Chandelier = false, Floor3Decor = false,
}
-- loose parts that are moved, not stretched; the value names the group they move with
local RIGID_PARTS = {
	StorageCrateA = "self", StorageCrateB = "self", FoodStorage = "self", BeamControl = "self", FuelTank = "self",
	Lamp = "Lamp", LampPedestal = "Lamp", LensCap = "Lamp", LensFrame = "Lamp", LensKnob = "Lamp", LensRing = "Lamp",
	PedestalFoot = "Lamp", PedestalTrim = "Lamp",
	DoorLamp = "DoorLamp", DoorLampArm = "DoorLamp", DoorLampCap = "DoorLamp",
	BunkSpawn = "BunkSpawn", SpawnRugField = "BunkSpawn",
	Candle = "Table", Flame = "Table",
}
local WITH_TABLE = { Chair = true, DiningRug = true }

local function partsOf(inst)
	local list = {}
	if inst:IsA("BasePart") then table.insert(list, inst) end
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then table.insert(list, d) end
	end
	return list
end

-- how far (in the tower's frame) a set of parts should slide outward
local function slide(parts, againstWall)
	local lo, hi = Vector3.new(1e9, 1e9, 1e9), Vector3.new(-1e9, -1e9, -1e9)
	local corners = {}
	for _, p in parts do
		local cf, s = T:ToObjectSpace(p.CFrame), p.Size / 2
		for sx = -1, 1, 2 do for sy = -1, 1, 2 do for sz = -1, 1, 2 do
			local c = cf * Vector3.new(s.X * sx, s.Y * sy, s.Z * sz)
			table.insert(corners, c)
			lo, hi = lo:Min(c), hi:Max(c)
		end end end
	end
	local mid = flat((lo + hi) / 2)
	if not againstWall or mid.Magnitude < 2 then
		return mid * (K - 1)
	end
	local u = mid.Unit
	local far = 0
	for _, c in corners do
		far = math.max(far, flat(c):Dot(u))
	end
	return u * far * (K - 1)
end

local function move(inst, d)
	local world = CFrame.new(TR * d)
	if inst:IsA("Model") then
		inst:PivotTo(world * inst:GetPivot())
	else
		for _, p in partsOf(inst) do -- a crate's bands and lid are parented under it
			p.CFrame = world * p.CFrame
		end
	end
end

local stretched, moved = 0, 0
local function stretch(p)
	local cf = T:ToObjectSpace(p.CFrame)
	local pos = cf.Position
	local size = p.Size
	local axes = { cf.XVector, cf.YVector, cf.ZVector }
	local s = { size.X, size.Y, size.Z }
	if p:IsA("Part") and p.Shape == Enum.PartType.Ball then
		-- stays round
	elseif p:IsA("Part") and p.Shape == Enum.PartType.Cylinder then
		if math.abs(axes[1].Y) < 0.7 then
			s[1] *= K -- lying down: longer
		elseif flat(pos).Magnitude < 1.5 or s[2] > 6 then
			s[2] *= K -- upright and round the axis (the plinth): fatter
			s[3] *= K
		end
	else
		for i = 1, 3 do
			if math.abs(axes[i].Y) < 0.7 then
				s[i] *= K
			end
		end
	end
	p.Size = Vector3.new(s[1], s[2], s[3])
	p.CFrame = T * (CFrame.new(pos.X * K, pos.Y, pos.Z * K) * cf.Rotation)
	stretched += 1
end

-- work out every slide before anything moves
local jobs = {} -- { inst, delta }
local groups = {} -- group name -> delta
local tableDelta
local ground = L:FindFirstChild("GroundFloor")
local dining = ground and ground:FindFirstChild("Table")
if dining then
	tableDelta = slide(partsOf(dining), false)
	groups.Table = tableDelta
end
local function groupDelta(name, sec)
	if groups[name] then return groups[name] end
	local parts = {}
	for _, c in sec:GetChildren() do
		if c:IsA("BasePart") and RIGID_PARTS[c.Name] == name then table.insert(parts, c) end
	end
	groups[name] = slide(parts, name == "DoorLamp")
	return groups[name]
end
local toStretch = {}
local function walk(container)
	for _, c in container:GetChildren() do
		if c:IsA("Model") and RIGID_MODELS[c.Name] ~= nil then
			local d = if WITH_TABLE[c.Name] and tableDelta and container == ground then tableDelta else slide(partsOf(c), RIGID_MODELS[c.Name])
			table.insert(jobs, { c, d })
		elseif c:IsA("BasePart") then
			local g = RIGID_PARTS[c.Name]
			if g == "self" then
				table.insert(jobs, { c, slide(partsOf(c), false) })
			elseif g then
				table.insert(jobs, { c, groupDelta(g, container) })
			else
				table.insert(toStretch, c)
				walk(c) -- parts parented under a wall are structure too
			end
		elseif c:IsA("Model") or c:IsA("Folder") then
			walk(c)
		end
	end
end
for _, sec in L:GetChildren() do
	if sec:IsA("Model") or sec:IsA("Folder") then
		walk(sec)
	end
end

game:GetService("ChangeHistoryService"):SetWaypoint("Before WidenLighthouse")
for i, job in jobs do
	move(job[1], job[2])
	moved += 1
end
for i, p in toStretch do
	stretch(p)
	if i % 300 == 0 then task.wait() end
end
L:SetAttribute("Widened", K)
game:GetService("ChangeHistoryService"):SetWaypoint("WidenLighthouse")
return ("widened x%.2f: %d parts stretched, %d things moved"):format(K, stretched, moved)
