--!strict
-- LobbyFolk: the townsfolk of the harbor. They are only scenery, so they live on each
-- player's own machine: no humanoids, no physics, nothing for the server to send.
-- The figure is a Blender model in parts (ReplicatedStorage.Assets.HarborFolk, set up by
-- tools/SetupHarborFolk.luau). Each part says what it is (Kind) and where it turns (Joint; Up
-- for the joint above a forearm or shin), so shoulders, elbows, hips, knees and the neck all
-- bend. This module dresses every one differently and moves them:
--   walkers  follow the paths in Config.Lobby.Walkers: knees lift, arms swing, some carry a
--            basket of fish or a lantern. Stood still they shift their weight and look about,
--            and if you come close they turn to look at you and may lift a hand.
--   gossips  stand in a ring (Config.Lobby.Gossip). One tells a story with his hands, the rest
--            listen, and every so often the lot of them fall about laughing: one throws his
--            head back, one doubles over and slaps his knee, one giggles behind a hand.
-- LobbyFolk.Start returns a function that removes them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local LobbyFolk = {}
local W = Config.Lobby.Walkers
local G = Config.Lobby.Gossip
local HARBOR = Config.Lobby.Center

local SKIN = { Color3.fromRGB(222, 184, 156), Color3.fromRGB(196, 150, 118), Color3.fromRGB(150, 106, 78), Color3.fromRGB(232, 198, 174), Color3.fromRGB(112, 78, 58) }
local COATS = { Color3.fromRGB(184, 148, 58), Color3.fromRGB(52, 72, 92), Color3.fromRGB(96, 52, 44), Color3.fromRGB(60, 84, 66), Color3.fromRGB(84, 80, 76), Color3.fromRGB(140, 104, 68), Color3.fromRGB(40, 50, 70), Color3.fromRGB(110, 96, 120) }
local TROUSERS = { Color3.fromRGB(50, 52, 60), Color3.fromRGB(84, 70, 56), Color3.fromRGB(64, 72, 84), Color3.fromRGB(40, 40, 44) }
local HAIR = { Color3.fromRGB(206, 202, 194), Color3.fromRGB(96, 70, 50), Color3.fromRGB(52, 44, 40), Color3.fromRGB(150, 104, 66), Color3.fromRGB(128, 124, 120) }
local SCARVES = { Color3.fromRGB(150, 54, 46), Color3.fromRGB(196, 176, 130), Color3.fromRGB(58, 96, 110), Color3.fromRGB(70, 98, 62), Color3.fromRGB(168, 150, 112) }
local HATS = { "HatSouwester", "HatKnit", "HatFlat" }
local SIGN = { 1, -1 } -- limb sides: 1 is the figure's +X, 2 its -X

type Limb = { part: BasePart, rest: CFrame, joint: Vector3, up: Vector3, kind: string, s: number }
type Figure = {
	model: Model,
	limbs: { Limb },
	parts: { BasePart },
	cframes: { CFrame },
	scale: number,
	hip: Vector3,
	free: { boolean }, -- is this hand empty
	seed: number,
	look: number, -- how far the head is turned toward the player
	wave: number,
	waveLeft: number,
	waveCool: number,
}
type Walker = {
	fig: Figure,
	pos: Vector3,
	yaw: number,
	at: string,
	from: string,
	to: string?,
	wait: number,
	phase: number,
	blend: number, -- 0 standing, 1 walking
	speed: number,
}
type Member = { fig: Figure, pos: Vector3, yaw: number, style: number, keen: number }
type Group = { members: { Member }, speaker: number, laughing: boolean, timer: number, mirth: number, sounds: { Sound } }

-- the pose every figure is put into, filled in afresh for each one each frame
local P = {
	lift = 0,
	torsoX = 0, torsoZ = 0,
	headX = 0, headY = 0, headZ = 0,
	armX = { 0, 0 }, armZ = { 0, 0 }, foreX = { 0, 0 }, foreZ = { 0, 0 },
	thighX = { 0, 0 }, shinX = { 0, 0 },
}
local function rest()
	P.lift, P.torsoX, P.torsoZ, P.headX, P.headY, P.headZ = 0, 0, 0, 0, 0, 0
	for s = 1, 2 do
		P.armX[s], P.armZ[s], P.foreX[s], P.foreZ[s] = 0.04, SIGN[s] * 0.06, 0.2, 0
		P.thighX[s], P.shinX[s] = 0, 0
	end
end
-- Angles about X: positive swings a hanging limb forward and tips the head or body back.
local function put(fig: Figure, pos: Vector3, yaw: number)
	local root = CFrame.new(pos.X, pos.Y + P.lift, pos.Z) * CFrame.Angles(0, yaw, 0)
	local torso = root * CFrame.new(fig.hip) * CFrame.Angles(P.torsoX, 0, P.torsoZ) * CFrame.new(-fig.hip)
	local head = CFrame.Angles(P.headX, P.headY, P.headZ)
	local arm = { CFrame.Angles(P.armX[1], 0, P.armZ[1]), CFrame.Angles(P.armX[2], 0, P.armZ[2]) }
	local fore = { CFrame.Angles(P.foreX[1], 0, P.foreZ[1]), CFrame.Angles(P.foreX[2], 0, P.foreZ[2]) }
	local thigh = { CFrame.Angles(P.thighX[1], 0, 0), CFrame.Angles(P.thighX[2], 0, 0) }
	local shin = { CFrame.Angles(P.shinX[1], 0, 0), CFrame.Angles(P.shinX[2], 0, 0) }
	for i, l in fig.limbs do
		local k, j, s = l.kind, l.joint, l.s
		local cf: CFrame
		if k == "Head" then
			cf = torso * CFrame.new(j) * head * CFrame.new(-j)
		elseif k == "UpperArm" then
			cf = torso * CFrame.new(j) * arm[s] * CFrame.new(-j)
		elseif k == "LowerArm" then
			cf = torso * CFrame.new(l.up) * arm[s] * CFrame.new(j - l.up) * fore[s] * CFrame.new(-j)
		elseif k == "Thigh" then
			cf = root * CFrame.new(j) * thigh[s] * CFrame.new(-j)
		elseif k == "Shin" then
			cf = root * CFrame.new(l.up) * thigh[s] * CFrame.new(j - l.up) * shin[s] * CFrame.new(-j)
		else
			cf = torso
		end
		fig.cframes[i] = cf * l.rest
	end
	Workspace:BulkMoveTo(fig.parts, fig.cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

local function wrap(a: number): number
	return (a + math.pi) % (math.pi * 2) - math.pi
end

-- One townsperson, dressed at random. carrying: may they have a basket or a lantern.
local function dress(template: Model, rng: Random, carrying: boolean, nth: number?): Figure
	local m = template:Clone()
	local hat = HATS[rng:NextInteger(1, #HATS)]
	local face = rng:NextNumber()
	local whiskers = if face < 0.45 then "Beard" elseif face < 0.7 then "Moustache" else ""
	local pipe = rng:NextNumber() < 0.18
	local basket = carrying and rng:NextNumber() < 0.3
	local lantern = carrying and rng:NextNumber() < 0.28
	-- people stood together (nth of their group) do not all turn up in the same coat
	local coat = COATS[if nth then (nth * 2 + rng:NextInteger(0, 1)) % #COATS + 1 else rng:NextInteger(1, #COATS)]
	local trousers = TROUSERS[rng:NextInteger(1, #TROUSERS)]
	local skin = SKIN[rng:NextInteger(1, #SKIN)]
	local hair = HAIR[rng:NextInteger(1, #HAIR)]
	local scarf = SCARVES[rng:NextInteger(1, #SCARVES)]
	local free = { true, true }
	for _, p in m:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		local n = p.Name
		local joint = p:GetAttribute("Joint")
		local s = if typeof(joint) == "Vector3" and joint.X < 0 then 2 else 1
		local gone = (string.sub(n, 1, 3) == "Hat" and n ~= hat)
			or ((n == "Beard" or n == "Moustache") and n ~= whiskers)
			or (n == "Pipe" and not pipe)
			or ((n == "Basket" or n == "Fish") and not basket)
			or ((n == "Lantern" or n == "LanternGlass") and not lantern)
		if gone then
			p:Destroy()
		elseif n == "Coat" or string.sub(n, 1, 8) == "UpperArm" or string.sub(n, 1, 7) == "Forearm" then
			p.Color = coat
		elseif string.sub(n, 1, 5) == "Thigh" then
			p.Color = trousers
		elseif string.sub(n, 1, 4) == "Boot" then
			p.Color = Color3.fromRGB(38, 36, 34)
		elseif n == "Head" or string.sub(n, 1, 4) == "Hand" then
			p.Color = skin
		elseif n == "Hair" or n == "Beard" or n == "Moustache" then
			p.Color = hair
		elseif n == "Eyes" then
			p.Color = Color3.fromRGB(30, 26, 24)
		elseif n == "Scarf" then
			p.Color = scarf
		elseif n == "Belt" then
			p.Color = Color3.fromRGB(58, 40, 28)
		elseif n == "Brass" then
			p.Color = Color3.fromRGB(150, 116, 60)
		elseif n == "HatSouwester" then
			p.Color = coat:Lerp(Color3.fromRGB(196, 158, 56), 0.6)
		elseif n == "HatKnit" then
			p.Color = scarf:Lerp(Color3.fromRGB(60, 60, 64), 0.25)
		elseif n == "HatFlat" then
			p.Color = trousers:Lerp(Color3.fromRGB(110, 96, 80), 0.5)
		elseif n == "Pipe" then
			p.Color = Color3.fromRGB(70, 46, 30)
		elseif n == "Basket" then
			p.Color = Color3.fromRGB(150, 116, 74)
			free[s] = false
		elseif n == "Fish" then
			p.Color = Color3.fromRGB(150, 162, 170)
		elseif n == "Lantern" then
			p.Color = Color3.fromRGB(44, 42, 40)
			free[s] = false
		elseif n == "LanternGlass" then
			p.Color = Color3.fromRGB(255, 200, 120)
			local glow = Instance.new("PointLight")
			glow.Color = Color3.fromRGB(255, 190, 110)
			glow.Range = 11
			glow.Brightness = 0.9
			glow.Shadows = false
			glow.Parent = p
		end
	end
	local scale = rng:NextNumber(0.88, 1.04)
	m:ScaleTo(scale)
	local limbs: { Limb } = {}
	local parts: { BasePart } = {}
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			local joint, up, kind = p:GetAttribute("Joint"), p:GetAttribute("Up"), p:GetAttribute("Kind")
			local j = if typeof(joint) == "Vector3" then joint * scale else Vector3.zero
			table.insert(limbs, {
				part = p,
				rest = p.CFrame,
				joint = j,
				up = if typeof(up) == "Vector3" then up * scale else j,
				kind = if typeof(kind) == "string" then kind else "Body",
				s = if j.X < 0 then 2 else 1,
			})
			table.insert(parts, p)
		end
	end
	local hipY = template:GetAttribute("Hip")
	return {
		model = m,
		limbs = limbs,
		parts = parts,
		cframes = table.create(#parts, CFrame.new()),
		scale = scale,
		hip = Vector3.new(0, (if typeof(hipY) == "number" then hipY else 2.4) * scale, 0),
		free = free,
		seed = rng:NextNumber(0, 100),
		look = 0,
		wave = 0,
		waveLeft = 0,
		waveCool = rng:NextNumber(0, 6),
	}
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
	-- Five rays under the feet and the middle height of the five: one ray alone drops through
	-- the gaps between the dock's planks (and climbs every rope and cleat), which made them
	-- bob in and out of the boards as they walked.
	local FEET = { { 0, 0 }, { 0.9, 0.5 }, { -0.5, 0.9 }, { -0.9, -0.5 }, { 0.5, -0.9 } }
	local found = table.create(5, 0)
	local function heightAt(x: number, z: number, fallback: number): number
		local n = 0
		for _, o in FEET do
			local hit = Workspace:Raycast(Vector3.new(x + o[1], 40, z + o[2]), Vector3.new(0, -80, 0), ground)
			if hit then
				n += 1
				found[n] = hit.Position.Y
			end
		end
		if n == 0 then
			return fallback
		end
		for i = n + 1, 5 do
			found[i] = -math.huge
		end
		table.sort(found, function(a, b)
			return a > b
		end)
		return found[math.ceil(n / 2)]
	end

	local walkers: { Walker } = {}
	for i = 1, W.Count do
		local fig = dress(template, rng, true)
		local start = names[(i - 1) % #names + 1]
		local p0 = nodes[start]
		fig.model.Parent = folder
		table.insert(walkers, {
			fig = fig,
			pos = Vector3.new(p0.X, heightAt(p0.X, p0.Z, 5), p0.Z),
			yaw = rng:NextNumber(0, math.pi * 2),
			at = start,
			from = start,
			to = nil,
			wait = rng:NextNumber(0, 5),
			phase = rng:NextNumber(0, 6),
			blend = 0,
			speed = W.Speed * rng:NextNumber(0.85, 1.15),
		})
	end

	local groups: { Group } = {}
	for _, spec in G.Groups :: { any } do
		local centre = HARBOR + Vector3.new(spec.At[1], 0, spec.At[2])
		local members: { Member } = {}
		local turn = rng:NextNumber(0, math.pi * 2)
		for i = 1, spec.Count do
			local a = turn + (i - 1) / spec.Count * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
			local r = spec.Radius * rng:NextNumber(0.9, 1.1)
			local x, z = centre.X + math.sin(a) * r, centre.Z + math.cos(a) * r
			local fig = dress(template, rng, false, i)
			fig.model.Parent = folder
			table.insert(members, {
				fig = fig,
				pos = Vector3.new(x, heightAt(x, z, 5), z),
				yaw = math.atan2(x - centre.X, z - centre.Z), -- facing the middle
				style = (i - 1) % 3 + 1,
				keen = rng:NextNumber(0.75, 1),
			})
		end
		local sounds: { Sound } = {}
		for _, id in G.Sounds :: { number } do
			local sound = Instance.new("Sound")
			sound.SoundId = "rbxassetid://" .. id
			sound.Volume = G.Volume
			sound.RollOffMode = Enum.RollOffMode.InverseTapered
			sound.RollOffMinDistance = 10
			sound.RollOffMaxDistance = G.HearFrom
			sound.Parent = members[1].fig.parts[1]
			table.insert(sounds, sound)
		end
		table.insert(groups, {
			members = members,
			speaker = 1,
			laughing = false,
			timer = rng:NextNumber(3, G.Chat[2]),
			mirth = 0,
			sounds = sounds,
		})
	end

	local player = Players.LocalPlayer
	local clock = 0
	local settle = 0
	local connection = RunService.Heartbeat:Connect(function(dt: number)
		dt = math.min(dt, 0.1)
		clock += dt
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		local you: Vector3? = if hrp and hrp:IsA("BasePart") then hrp.Position else nil

		for _, w in walkers do
			local fig = w.fig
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
					w.pos = Vector3.new(x, w.pos.Y + (y - w.pos.Y) * math.min(1, dt * 5), z)
					w.phase += step * 1.2 / fig.scale
					-- turn toward the way they are going
					w.yaw += wrap(math.atan2(-dir.X, -dir.Z) - w.yaw) * math.min(1, dt * 6)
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

			-- do they see you
			local b = w.blend
			local wantLook, near = 0, false
			if you then
				local d = you - w.pos
				if d.Magnitude < Config.Lobby.Greet then
					local rel = wrap(math.atan2(-d.X, -d.Z) - w.yaw)
					if math.abs(rel) < 1.7 then
						wantLook = math.clamp(rel, -1.1, 1.1)
						near = true
					end
				end
			end
			fig.look += (wantLook * (1 - b * 0.5) - fig.look) * math.min(1, dt * 4)
			fig.waveCool -= dt
			if near and b < 0.2 and fig.waveCool <= 0 and (fig.free[1] or fig.free[2]) then
				fig.waveLeft = 1.8
				fig.waveCool = rng:NextNumber(18, 40)
			end
			fig.waveLeft -= dt
			fig.wave += ((if fig.waveLeft > 0 and b < 0.3 then 1 else 0) - fig.wave) * math.min(1, dt * 7)

			-- the pose
			local t = clock + fig.seed
			local still = 1 - b
			rest()
			P.lift = math.abs(math.cos(w.phase)) * 0.1 * b * fig.scale
			P.torsoX = -0.07 * b
			P.torsoZ = math.sin(t * 0.7) * 0.03 * still + math.sin(w.phase) * 0.025 * b
			P.headY = (math.sin(t * 0.45) * 0.45 * still + math.sin(w.phase * 0.5) * 0.05 * b) * (1 - math.abs(fig.look)) + fig.look
			P.headX = math.sin(t * 0.3 + 1) * 0.07 * still + 0.05 * b
			-- now and then a hand comes up, as if shading the eyes or scratching the beard
			local raise = math.clamp(math.sin(t * 0.21) * 4 - 3, 0, 1) * still * (1 - fig.wave)
			local hand = if fig.free[2] then 2 elseif fig.free[1] then 1 else 0
			for s = 1, 2 do
				local sg = SIGN[s]
				local sw = math.sin(w.phase) * sg
				P.thighX[s] = sw * 0.55 * b
				P.shinX[s] = -(0.05 + math.max(0, math.cos(w.phase) * sg) * 0.95) * b
				local carry = if fig.free[s] then 1 else 0.35
				P.armX[s] = 0.04 - sw * 0.5 * b * carry
				P.foreX[s] = 0.2 + math.max(0, -sw) * 0.45 * b * carry
				if s == hand then
					P.armX[s] += raise * 1.25
					P.foreX[s] += raise * 1.55
					P.armZ[s] -= sg * raise * 0.2
					if fig.wave > 0.01 then
						local v = fig.wave
						P.armX[s] += 2.5 * v
						P.armZ[s] += sg * 0.3 * v
						P.foreX[s] += 0.25 * v
						P.foreZ[s] = math.sin(t * 9) * 0.5 * v
					end
				end
			end
			put(fig, w.pos, w.yaw)
		end

		-- the sand may not have arrived when they were first stood on it: look again for a while
		if clock < 30 and clock >= settle then
			settle = clock + 1.5
			for _, g in groups do
				for _, m in g.members do
					m.pos = Vector3.new(m.pos.X, heightAt(m.pos.X, m.pos.Z, m.pos.Y), m.pos.Z)
				end
			end
		end
		for _, g in groups do
			g.timer -= dt
			if g.timer <= 0 then
				if g.laughing then
					g.laughing = false
					g.timer = rng:NextNumber(G.Chat[1], G.Chat[2])
					g.speaker = rng:NextInteger(1, #g.members)
				else
					g.laughing = true
					local sound = g.sounds[rng:NextInteger(1, math.max(1, #g.sounds))]
					local length = rng:NextNumber(G.Laugh[1], G.Laugh[2])
					if sound then
						sound.PlaybackSpeed = rng:NextNumber(0.95, 1.06)
						if sound.TimeLength > 0 then
							length = math.clamp(sound.TimeLength / sound.PlaybackSpeed, 2, 5.5)
						end
						sound:Play()
					end
					g.timer = length
				end
			end
			g.mirth += ((if g.laughing then 1 else 0) - g.mirth) * math.min(1, dt * (if g.laughing then 6 else 2.5))
			local teller = g.members[g.speaker]
			for i, m in g.members do
				local fig = m.fig
				local t = clock + fig.seed
				local L = g.mirth * m.keen
				local telling = if i == g.speaker then 1 - g.mirth else 0
				rest()
				-- listening: turned toward whoever is talking
				local toward = 0
				if i ~= g.speaker then
					local d = teller.pos - m.pos
					toward = math.clamp(wrap(math.atan2(-d.X, -d.Z) - m.yaw), -0.9, 0.9)
				else
					toward = math.sin(t * 0.5) * 0.5 -- the teller looks round at his audience
				end
				P.torsoZ = math.sin(t * 0.6) * 0.03
				P.headY = toward * (1 - L * 0.5)
				P.headX = math.sin(t * 0.9) * 0.04 + telling * math.sin(t * 3.1) * 0.06
				if telling > 0 then -- hands going as he talks
					P.armX[1] += (0.55 + math.sin(t * 1.7) * 0.2) * telling
					P.armZ[1] += 0.12 * telling
					P.foreX[1] += (1.1 + math.sin(t * 3.3) * 0.35) * telling
					P.foreZ[1] = math.sin(t * 2.1) * 0.3 * telling
					local other = math.max(0, math.sin(t * 0.8)) * telling
					P.armX[2] += 0.35 * other
					P.foreX[2] += 0.9 * other
				end
				if L > 0.01 then
					-- shoulders going up and down with every "ha"
					local quick = if m.style == 3 then 15 else 11.5
					P.lift = math.abs(math.sin(t * quick)) * 0.07 * L * fig.scale
					P.torsoX = math.sin(t * quick * 2) * 0.03 * L
					if m.style == 1 then -- head thrown back, hands on the belly
						P.torsoX += 0.15 * L
						P.headX += 0.42 * L
						for s = 1, 2 do
							P.armX[s] += 0.35 * L
							P.armZ[s] -= SIGN[s] * 0.28 * L
							P.foreX[s] += 1.45 * L
						end
					elseif m.style == 2 then -- doubled over, slapping a knee
						P.torsoX -= 0.42 * L
						P.headX += 0.2 * L
						P.lift -= 0.1 * L * fig.scale
						for s = 1, 2 do
							P.thighX[s] = 0.28 * L
							P.shinX[s] = -0.5 * L
						end
						P.armX[1] += (0.75 + math.sin(t * 10) * 0.3) * L
						P.foreX[1] += 0.35 * L
						P.armX[2] += 0.3 * L
						P.armZ[2] += 0.25 * L
						P.foreX[2] += 1.4 * L
					else -- a giggle behind the hand
						P.torsoX -= 0.1 * L
						P.headX -= 0.12 * L
						P.headZ = 0.16 * L
						P.armX[1] += 1.1 * L
						P.armZ[1] -= 0.38 * L
						P.foreX[1] += 1.95 * L
					end
				end
				put(fig, m.pos, m.yaw)
			end
		end
	end)

	return function()
		connection:Disconnect()
		folder:Destroy()
	end
end

return LobbyFolk
