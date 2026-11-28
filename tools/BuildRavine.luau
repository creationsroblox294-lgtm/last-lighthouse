--!strict
-- Carves "the Scar" (a ravine through the eastern ridge) and the cave system under it into
-- the terrain, by editing voxels directly. Run once in Studio (Edit). Safe to re-run: it only
-- ever removes terrain, and re-paints the rock around the openings.
--
-- Layout (all in world studs, see Config.Cave for the gameplay side):
--   Ravine   mouth (432,214) on the east slope, winding down to a dead end at (378,300), 31 deep
--   Tunnel   from the ravine's west wall at (368,278) down to the Collapse chamber (322,272)
--   Alcove   behind the rockfall at the chamber's west end (303,270): where Tobias is trapped
--   Old camp a side passage north to a small chamber (344,250)
--   Grotto   a second passage south and down to the crystal grotto (312,322), with a pool

local Terrain = workspace.Terrain
local RES = 4

local RAVINE = { -- x, z, floor height
	{ 432, 214, 9.5 },
	{ 412, 222, 4 },
	{ 394, 236, -2 },
	{ 380, 254, -6 },
	{ 374, 276, -9 },
	{ 378, 300, -10 },
}
local TUNNELS = { -- from, to, radius
	{ Vector3.new(369, -4, 278), Vector3.new(350, -8, 282), 6 },
	{ Vector3.new(350, -8, 282), Vector3.new(336, -11, 276), 6 },
	{ Vector3.new(312, -11, 271), Vector3.new(306, -11, 270), 5 }, -- to the alcove (rockfall here)
	{ Vector3.new(350, -8, 282), Vector3.new(347, -8, 264), 5.5 }, -- to the old camp
	{ Vector3.new(322, -12, 282), Vector3.new(319, -17, 296), 5.5 }, -- down to the grotto (gate here)
	{ Vector3.new(319, -17, 296), Vector3.new(314, -22, 308), 5.5 },
}
local CHAMBERS = { -- centre, radii, floor height
	{ Vector3.new(322, -8, 272), Vector3.new(16, 11, 13), -16 }, -- the Collapse
	{ Vector3.new(301, -10, 270), Vector3.new(8, 8, 8), -16 }, -- alcove
	{ Vector3.new(345, -6, 251), Vector3.new(10, 8, 10), -13 }, -- old camp
	{ Vector3.new(311, -20, 324), Vector3.new(20, 13, 18), -29 }, -- crystal grotto
}
local POOL = { Vector3.new(306, -28, 330), 11, -29.5 } -- centre, radius, water surface (dug below the grotto floor)

local function segDist2(px: number, pz: number, ax: number, az: number, bx: number, bz: number): (number, number)
	local dx, dz = bx - ax, bz - az
	local t = math.clamp(((px - ax) * dx + (pz - az) * dz) / (dx * dx + dz * dz), 0, 1)
	local cx, cz = ax + dx * t, az + dz * t
	return math.sqrt((px - cx) ^ 2 + (pz - cz) ^ 2), t
end

local function capsule(p: Vector3, a: Vector3, b: Vector3, r: number): number
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
	return (p - (a + ab * t)).Magnitude - r
end

-- signed distances to the open air we want: negative inside
local function ravineSd(p: Vector3): number
	local best = math.huge
	for i = 1, #RAVINE - 1 do
		local a, b = RAVINE[i], RAVINE[i + 1]
		local d, t = segDist2(p.X, p.Z, a[1], a[2], b[1], b[2])
		local floorY = a[3] + (b[3] - a[3]) * t
		local half = 6.2 + math.clamp((p.Y - floorY) * 0.17, 0, 5)
		local sd = math.max(d - half, floorY - p.Y)
		best = math.min(best, sd)
	end
	return best
end

local function caveSd(p: Vector3): number
	local best = math.huge
	for _, t in TUNNELS do
		best = math.min(best, capsule(p, t[1] :: Vector3, t[2] :: Vector3, t[3] :: number))
	end
	for _, c in CHAMBERS do
		local centre, radii, floorY = c[1] :: Vector3, c[2] :: Vector3, c[3] :: number
		local q = (p - centre) / radii
		local sd = (q.Magnitude - 1) * math.min(radii.X, radii.Y, radii.Z)
		best = math.min(best, math.max(sd, floorY - p.Y))
	end
	-- the pool basin under the grotto
	local pc, pr = POOL[1] :: Vector3, POOL[2] :: number
	local q = (p - pc) / Vector3.new(pr, 5, pr)
	best = math.min(best, (q.Magnitude - 1) * 5)
	return best
end

local min = Vector3.new(284, -44, 196)
local max = Vector3.new(448, 40, 348)
local region = Region3.new(min, max):ExpandToGrid(RES)
local mats, occ = Terrain:ReadVoxels(region, RES)
local size = mats.Size
local origin = region.CFrame.Position - region.Size / 2

local carved, painted = 0, 0
for x = 1, size.X do
	for y = 1, size.Y do
		for z = 1, size.Z do
			local o = occ[x][y][z]
			local m = mats[x][y][z]
			if o > 0 and m ~= Enum.Material.Air and m ~= Enum.Material.Water then
				local p = origin + Vector3.new(x - 0.5, y - 0.5, z - 0.5) * RES
				local rough = math.noise(p.X / 9, p.Y / 9, p.Z / 9) * 2.2 + math.noise(p.X / 3.7, p.Y / 3.7, p.Z / 3.7) * 0.8
				local rs = ravineSd(p) + rough
				local cs = caveSd(p) + rough * 0.8
				local sd = math.min(rs, cs)
				local newOcc = math.clamp(sd / RES + 0.5, 0, 1)
				if newOcc < o then
					occ[x][y][z] = newOcc
					carved += 1
					if newOcc <= 0 then
						mats[x][y][z] = Enum.Material.Air
						m = Enum.Material.Air
					end
				end
				if m ~= Enum.Material.Air and sd < 11 then
					local band = math.noise(p.X / 14, p.Y / 5, p.Z / 14)
					if cs < rs then
						mats[x][y][z] = if band > 0.28 then Enum.Material.Basalt else Enum.Material.Slate
					else
						-- ravine: rock walls, a dirt floor
						local floorish = rs < 3 and ravineSd(p + Vector3.new(0, 4, 0)) < -1 and ravineSd(p + Vector3.new(0, 9, 0)) < -2
						mats[x][y][z] = if floorish and band < 0.2 then Enum.Material.Ground elseif band > 0.3 then Enum.Material.Slate else Enum.Material.Rock
					end
					painted += 1
				end
			end
		end
	end
	if x % 8 == 0 then
		task.wait()
	end
end

-- water in the pool basin
local pc, pr, surface = POOL[1] :: Vector3, POOL[2] :: number, POOL[3] :: number
for x = 1, size.X do
	for y = 1, size.Y do
		for z = 1, size.Z do
			if mats[x][y][z] == Enum.Material.Air or occ[x][y][z] < 1 then
				local p = origin + Vector3.new(x - 0.5, y - 0.5, z - 0.5) * RES
				local flat = Vector3.new(p.X - pc.X, 0, p.Z - pc.Z).Magnitude
				if flat < pr + 3 and p.Y < surface + 2 and caveSd(p) < 1 then
					local top = math.clamp((surface - (p.Y - RES / 2)) / RES, 0, 1)
					if top > 0 and mats[x][y][z] == Enum.Material.Air then
						mats[x][y][z] = Enum.Material.Water
						occ[x][y][z] = top
					end
				end
			end
		end
	end
end

Terrain:WriteVoxels(region, RES, mats, occ)

-- clear trees, bushes and rocks that now hang over the ravine
local removed = 0
local map = workspace:FindFirstChild("Map")
if map then
	for _, folder in map:GetChildren() do
		if folder:IsA("Folder") and folder.Name ~= "Cave" then
			for _, c in folder:GetChildren() do
				local pos: Vector3? = nil
				if c:IsA("Model") then
					pos = c:GetPivot().Position
				elseif c:IsA("BasePart") then
					pos = c.Position
				end
				if pos and ravineSd(Vector3.new(pos.X, 40, pos.Z)) < 5 then
					c:Destroy()
					removed += 1
				end
			end
		end
	end
end

return `carved {carved} voxels, painted {painted}, removed {removed} props`
