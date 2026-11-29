--!strict
-- LobbyFolk: townsfolk who walk about the harbor. They are only scenery, so they live on
-- each player's own machine: no humanoids, no physics, nothing for the server to send.
-- The figure is a Blender model in parts (ReplicatedStorage.Assets.HarborFolk, set up by
-- tools/SetupHarborFolk.luau); every limb part carries a "Joint" attribute, the point it
-- swings about. This module dresses each one differently and animates them:
--   walk   legs and arms swing against each other, the body bobs and leans into the stride
--   stand  weight shifts from foot to foot, the head looks about, now and then a hand comes up
-- They follow the paths in Config.Lobby.Walkers and stop a while wherever they arrive.
-- LobbyFolk.Start returns a function that removes them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local LobbyFolk = {}
local W = Config.Lobby.Walkers
local HARBOR = Config.Lobby.Center

local SKIN = { Color3.fromRGB(226, 188, 160), Color3.fromRGB(196, 150, 118), Color3.fromRGB(150, 106, 78), Color3.fromRGB(238, 206, 182) }
local COATS = { Color3.fromRGB(196, 160, 60), Color3.fromRGB(52, 72, 92), Color3.fromRGB(96, 52, 44), Color3.fromRGB(60, 84, 66), Color3.fromRGB(84, 80, 76), Color3.fromRGB(150, 110, 70), Color3.fromRGB(40, 50, 70) }
local TROUSERS = { Color3.fromRGB(50, 52, 60), Color3.fromRGB(84, 70, 56), Color3.fromRGB(64, 72, 84), Color3.fromRGB(40, 40, 44) }
local BEARDS = { Color3.fromRGB(210, 206, 198), Color3.fromRGB(96, 70, 50), Color3.fromRGB(52, 44, 40), Color3.fromRGB(160, 110, 70) }
local HATS = { "HatSouwester", "HatKnit", "HatFlat" }

type Limb = { part: BasePart, rest: CFrame, joint: Vector3, kind: string, side: number }
type Walker = {
	model: Model,
	limbs: { Limb },
	parts: { BasePart },
	cframes: { CFrame },
	pos: Vector3,
	yaw: number,
	at: string,
	from: string,
	to: string?,
	wait: number,
	phase: number,
	blend: number, -- 0 standing, 1 walking
	seed: number,
	speed: number,
	height: number,
}

local function kindOf(name: string): (string, number)
	if string.sub(name, 1, 3) == "Arm" or string.sub(name, 1, 4) == "Hand" then
		return "Arm", 0
	elseif string.sub(name, 1, 3) == "Leg" or string.sub(name, 1, 4) == "Boot" then
		return "Leg", 0
	elseif name == "Head" or name == "Beard" or string.sub(name, 1, 3) == "Hat" then
		return "Head", 0
	end
	return "Body", 0
end

function LobbyFolk.Start(lobby: Instance): () -> ()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local template = assets and assets:FindFirstChild("HarborFolk")
	if not (template and template:IsA("Model")) then
		return function() end
	end
	local folder = Instance.new("Folder")
	folder.Name = "HarborWalkers"
	folder.Parent = Workspace
	local rng = Random.new(os.time())

	-- the paths
	local nodes: { [string]: Vector3 } = {}
	local links: { [string]: { string } } = {}
	local names: { string } = {}
	for name, xz in W.Nodes :: { [string]: { number } } do
		nodes[name] = HARBOR + Vector3.new(xz[1], 0, xz[2])
		links[name] = {}
		table.insert(names, name)
	end
	table.sort(names)
	for _, e in W.Edges :: { { string } } do
		if nodes[e[1]] and nodes[e[2]] then
			table.insert(links[e[1]], e[2])
			table.insert(links[e[2]], e[1])
		end
	end

	-- what they stand on: the sand and the dock
	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Include
	local floors: { Instance } = { Workspace.Terrain }
	local dock = lobby:FindFirstChild("Dock")
	if dock then
		table.insert(floors, dock)
	end
	ground.FilterDescendantsInstances = floors
	ground.IgnoreWater = true
	local function heightAt(x: number, z: number, fallback: number): number
		local hit = Workspace:Raycast(Vector3.new(x, 40, z), Vector3.new(0, -80, 0), ground)
		return if hit then hit.Position.Y else fallback
	end

	local walkers: { Walker } = {}
	for i = 1, W.Count do
		local m = template:Clone()
		local hat = HATS[rng:NextInteger(1, #HATS)]
		local bearded = rng:NextNumber() < 0.6
		local coat = COATS[rng:NextInteger(1, #COATS)]
		local trousers = TROUSERS[rng:NextInteger(1, #TROUSERS)]
		local skin = SKIN[rng:NextInteger(1, #SKIN)]
		local beard = BEARDS[rng:NextInteger(1, #BEARDS)]
		for _, p in m:GetChildren() do
			if not p:IsA("BasePart") then
				continue
			end
			local n = p.Name
			if (string.sub(n, 1, 3) == "Hat" and n ~= hat) or (n == "Beard" and not bearded) then
				p:Destroy()
			elseif n == "Torso" or string.sub(n, 1, 3) == "Arm" then
				p.Color = coat
			elseif string.sub(n, 1, 3) == "Leg" then
				p.Color = trousers
			elseif string.sub(n, 1, 4) == "Boot" then
				p.Color = Color3.fromRGB(34, 32, 30)
			elseif n == "Head" or string.sub(n, 1, 4) == "Hand" then
				p.Color = skin
			elseif n == "Beard" then
				p.Color = beard
			elseif n == hat then
				p.Color = if hat == "HatSouwester" then coat:Lerp(Color3.fromRGB(210, 170, 60), 0.5) else trousers:Lerp(Color3.fromRGB(120, 60, 50), rng:NextNumber())
			end
		end
		local scale = rng:NextNumber(0.86, 1.04)
		m:ScaleTo(scale)
		local limbs: { Limb } = {}
		local parts: { BasePart } = {}
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") then
				local joint = p:GetAttribute("Joint")
				local kind = kindOf(p.Name)
				local j = if typeof(joint) == "Vector3" then joint * scale else Vector3.zero
				table.insert(limbs, { part = p, rest = p.CFrame, joint = j, kind = kind, side = if j.X >= 0 then 1 else -1 })
				table.insert(parts, p)
			end
		end
		local start = names[(i - 1) % #names + 1]
		local p0 = nodes[start]
		m.Parent = folder
		table.insert(walkers, {
			model = m,
			limbs = limbs,
			parts = parts,
			cframes = table.create(#parts, CFrame.new()),
			pos = Vector3.new(p0.X, heightAt(p0.X, p0.Z, 5), p0.Z),
			yaw = rng:NextNumber(0, math.pi * 2),
			at = start,
			from = start,
			to = nil,
			wait = rng:NextNumber(0, 5),
			phase = rng:NextNumber(0, 6),
			blend = 0,
			seed = rng:NextNumber(0, 100),
			speed = W.Speed * rng:NextNumber(0.85, 1.15),
			height = scale,
		})
	end

	local clock = 0
	local connection = RunService.Heartbeat:Connect(function(dt: number)
		dt = math.min(dt, 0.1)
		clock += dt
		for _, w in walkers do
			-- where to
			local moving = false
			if w.to then
				local goal = nodes[w.to]
				local flat = Vector3.new(goal.X - w.pos.X, 0, goal.Z - w.pos.Z)
				local dist = flat.Magnitude
				if dist < 0.6 then
					w.at, w.from, w.to = w.to, w.at, nil
					w.wait = rng:NextNumber(W.Pause[1], W.Pause[2])
				else
					moving = true
					local dir = flat / dist
					local step = math.min(dist, w.speed * dt)
					local x, z = w.pos.X + dir.X * step, w.pos.Z + dir.Z * step
					local y = heightAt(x, z, w.pos.Y)
					w.pos = Vector3.new(x, w.pos.Y + (y - w.pos.Y) * math.min(1, dt * 10), z)
					w.phase += step * 1.25 / w.height
					-- turn toward the way they are going
					local want = math.atan2(-dir.X, -dir.Z)
					local delta = (want - w.yaw + math.pi) % (math.pi * 2) - math.pi
					w.yaw += delta * math.min(1, dt * 6)
				end
			else
				w.wait -= dt
				if w.wait <= 0 then
					local options = links[w.at]
					if #options > 0 then
						local pick = options[rng:NextInteger(1, #options)]
						if pick == w.from and #options > 1 then -- do not just turn straight round
							pick = options[rng:NextInteger(1, #options)]
						end
						w.to = pick
					else
						w.wait = 5
					end
				end
			end
			w.blend += ((if moving then 1 else 0) - w.blend) * math.min(1, dt * 6)

			-- the pose
			local b = w.blend
			local t = clock + w.seed
			local swing = math.sin(w.phase) * 0.62 * b
			local bob = math.abs(math.cos(w.phase)) * 0.09 * b * w.height
			local sway = math.sin(t * 0.7) * 0.03 * (1 - b)
			local headTurn = math.sin(t * 0.45) * 0.5 * (1 - b) + math.sin(w.phase * 0.5) * 0.05 * b
			local headNod = math.sin(t * 0.3 + 1) * 0.08 * (1 - b)
			-- now and then a hand comes up, as if shading the eyes or scratching the beard
			local raise = math.clamp(math.sin(t * 0.21) * 4 - 3, 0, 1) * (1 - b)
			local root = CFrame.new(w.pos + Vector3.new(0, bob, 0)) * CFrame.Angles(0, w.yaw, 0) * CFrame.Angles(-0.06 * b, 0, sway)
			for i, limb in w.limbs do
				local turn: CFrame
				if limb.kind == "Leg" then
					turn = CFrame.Angles(swing * limb.side, 0, -sway * 0.8)
				elseif limb.kind == "Arm" then
					local a = -swing * 0.7 * limb.side
					if limb.side > 0 then
						a += raise * 2.1
					end
					turn = CFrame.Angles(a, 0, limb.side * (0.05 + raise * 0.25 * (if limb.side > 0 then 1 else 0)))
				elseif limb.kind == "Head" then
					turn = CFrame.Angles(headNod, headTurn, 0)
				else
					turn = CFrame.new()
				end
				w.cframes[i] = root * CFrame.new(limb.joint) * turn * CFrame.new(-limb.joint) * limb.rest
			end
			Workspace:BulkMoveTo(w.parts, w.cframes, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)

	return function()
		connection:Disconnect()
		folder:Destroy()
	end
end

return LobbyFolk
