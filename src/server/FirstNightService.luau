--!strict
-- FirstNightService: the hook in a run's first five minutes (Config.FirstNight). Storm 1 only.
--   calm    a tall figure appears at the tree line where the crew is looking. It turns to face
--           whoever is nearest, and is gone the moment anyone gets close, leaving a bottle
--           with the last keeper's first letter (JobService.FoundLetter).
--   storm   the lamp gutters for a breath and the figure is standing just outside the light.
--   dawn    Maren asks if you saw it too, and points at the quest.
-- Studio: workspace attribute DebugFirstNight = "Watcher" | "Blackout" | "Dawn" plays one now.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local SharedState = require(Shared:WaitForChild("SharedState"))
local StormDirector = require(script.Parent:WaitForChild("StormDirector"))
local JobService = require(script.Parent:WaitForChild("JobService"))

local F = Config.FirstNight
local FirstNightService = {}

local rng = Random.new()
local token = 0 -- changes whenever the run does, so late timers do nothing
local watcher: Model? = nil
local leftovers: { Instance } = {}

local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { Workspace.Terrain }

local function roots(): { BasePart }
	local list = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			table.insert(list, root)
		end
	end
	return list
end

local function groundAt(x: number, z: number): Vector3?
	local hit = Workspace:Raycast(Vector3.new(x, 250, z), Vector3.new(0, -500, 0), terrainOnly)
	if hit and hit.Material ~= Enum.Material.Water and hit.Position.Y > 1.5 and hit.Position.Y < 60 then
		return hit.Position
	end
	return nil
end

-- a place on the ring round the tower, not close to anyone, where the most people are looking
local function findSpot(minR: number, maxR: number): Vector3?
	local tower = Config.World.LampPosition
	local crew = roots()
	local best: Vector3? = nil
	local bestScore = -math.huge
	for _ = 1, 40 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(minR, maxR)
		local p = groundAt(tower.X + math.cos(a) * r, tower.Z + math.sin(a) * r)
		if p then
			local score = 0
			local ok = true
			for _, root in crew do
				local to = p - root.Position
				if to.Magnitude < F.VanishDistance + 14 then
					ok = false
					break
				end
				score += root.CFrame.LookVector:Dot(to.Unit) - to.Magnitude / 400
			end
			if ok and score > bestScore then
				best, bestScore = p, score
			end
		end
	end
	return best
end

local function compass(at: Vector3): string
	local tower = Config.World.LampPosition
	local d = at - tower
	if math.abs(d.X) > math.abs(d.Z) then
		return if d.X > 0 then "east" else "west"
	end
	return if d.Z > 0 then "south" else "north"
end

local function build(at: Vector3): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local nature = assets and assets:FindFirstChild("Nature")
	local template = nature and nature:FindFirstChild("Trader")
	if not (template and template:IsA("Model")) then
		return nil
	end
	local m = template:Clone()
	m.Name = "Watcher"
	m:ScaleTo(1.55) -- taller than a person should be
	m:PivotTo(CFrame.new(at + Vector3.new(0, 0.2, 0)))
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.Color = Color3.fromRGB(8, 8, 10)
			p.Material = Enum.Material.SmoothPlastic
			p.CastShadow = false
		end
	end
	-- two pale eyes under the hood
	local face = m:FindFirstChild("Face")
	if face and face:IsA("BasePart") then
		for _, x in { -0.32, 0.32 } do
			local eye = Instance.new("Part")
			eye.Name = "Eye"
			eye.Shape = Enum.PartType.Ball
			eye.Size = Vector3.new(0.2, 0.2, 0.2)
			eye.Material = Enum.Material.Neon
			eye.Color = Color3.fromRGB(214, 236, 255)
			eye.Anchored = true
			eye.CanCollide = false
			eye.CanQuery = false
			eye.CastShadow = false
			eye.CFrame = face.CFrame * CFrame.new(x, 0.15, -face.Size.Z / 2 - 0.02)
			eye.Parent = m
		end
	end
	-- a slow dark mist at its feet, so the eye catches it against the trees
	local root = m:FindFirstChild("Cloak")
	if root and root:IsA("BasePart") then
		local at0 = Instance.new("Attachment")
		at0.WorldPosition = at + Vector3.new(0, 0.8, 0)
		at0.Parent = root
		local mist = Instance.new("ParticleEmitter")
		mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
		mist.Color = ColorSequence.new(Color3.fromRGB(14, 16, 20))
		mist.Rate = 9
		mist.Lifetime = NumberRange.new(2.5, 4)
		mist.Speed = NumberRange.new(0.6, 1.6)
		mist.SpreadAngle = Vector2.new(180, 20)
		mist.Rotation = NumberRange.new(0, 360)
		mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 6) })
		mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(1, 1) })
		mist.Parent = at0
	end
	local map = Workspace:FindFirstChild("Map")
	m.Parent = map or Workspace
	return m
end

local function face(m: Model, toward: Vector3)
	local pivot = m:GetPivot()
	local flat = Vector3.new(toward.X, pivot.Position.Y, toward.Z)
	if (flat - pivot.Position).Magnitude > 1 then
		-- the mesh's front is its +Z
		m:PivotTo(CFrame.lookAt(pivot.Position, flat) * CFrame.Angles(0, math.pi, 0))
	end
end

local function vanish(m: Model)
	if watcher == m then
		watcher = nil
	end
	local at = m:GetPivot().Position
	local puff = Instance.new("Part")
	puff.Anchored = true
	puff.CanCollide = false
	puff.CanQuery = false
	puff.Transparency = 1
	puff.Size = Vector3.new(3, 9, 3)
	puff.Position = at + Vector3.new(0, 4.5, 0)
	puff.Parent = Workspace
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(20, 22, 26))
	e.Rate = 60
	e.Lifetime = NumberRange.new(1.2, 2.2)
	e.Speed = NumberRange.new(1, 4)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.5), NumberSequenceKeypoint.new(1, 7) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Parent = puff
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			TweenService:Create(p, TweenInfo.new(0.5), { Transparency = 1 }):Play()
		end
	end
	task.delay(0.6, function()
		m:Destroy()
		e.Enabled = false
	end)
	task.delay(3.5, function()
		puff:Destroy()
	end)
end

local function dropBottle(at: Vector3, mine: number)
	local m = Instance.new("Model")
	m.Name = "WatcherBottle"
	local tilt = CFrame.new(at + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), math.rad(74))
	local function piece(name: string, size: Vector3, cf: CFrame, material: Enum.Material, color: Color3, transparency: number): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = Enum.PartType.Cylinder
		p.Size = size
		p.CFrame = cf
		p.Material = material
		p.Color = color
		p.Transparency = transparency
		p.Anchored = true
		p.CanCollide = false
		p.Parent = m
		return p
	end
	local glass = piece("Glass", Vector3.new(1.5, 0.8, 0.8), tilt, Enum.Material.Glass, Color3.fromRGB(96, 142, 120), 0.35)
	piece("Neck", Vector3.new(0.7, 0.36, 0.36), tilt * CFrame.new(1.05, 0, 0), Enum.Material.Glass, Color3.fromRGB(96, 142, 120), 0.35)
	piece("Cork", Vector3.new(0.3, 0.34, 0.34), tilt * CFrame.new(1.5, 0, 0), Enum.Material.Wood, Color3.fromRGB(150, 116, 78), 0)
	piece("Letter", Vector3.new(1.0, 0.42, 0.42), tilt * CFrame.new(-0.05, 0, 0), Enum.Material.Fabric, Color3.fromRGB(222, 208, 176), 0)
	local glint = Instance.new("PointLight")
	glint.Color = Color3.fromRGB(190, 230, 205)
	glint.Brightness = 1.4
	glint.Range = 12
	glint.Parent = glass
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Pick up"
	prompt.ObjectText = "Bottle with a letter"
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = glass
	prompt.Triggered:Connect(function(player)
		if m.Parent == nil then
			return
		end
		m:Destroy()
		JobService.FoundLetter(player, true)
	end)
	m.PrimaryPart = glass
	m.Parent = Workspace:FindFirstChild("Map") or Workspace
	table.insert(leftovers, m)
end

-- 1: at the tree line
local function appear(mine: number)
	if mine ~= token or watcher then
		return
	end
	local at = findSpot(F.Ring[1], F.Ring[2])
	if not at then
		return
	end
	local m = build(at)
	if not m then
		return
	end
	watcher = m
	Remotes.event("FirstNight"):FireAllClients("Sting")
	Remotes.notify(nil, `Something is standing at the tree line, {compass(at)} of the tower.`, "Bad")
	local born = os.clock()
	local found = false
	while mine == token and watcher == m and os.clock() - born < F.WatcherSeconds do
		local nearest: BasePart? = nil
		local nearestDist = math.huge
		for _, root in roots() do
			local d = (root.Position - at).Magnitude
			if d < nearestDist then
				nearest, nearestDist = root, d
			end
		end
		if nearest then
			face(m, nearest.Position)
			if nearestDist < F.VanishDistance then
				found = true
				break
			end
		end
		task.wait(0.2)
	end
	if m.Parent then
		vanish(m)
	end
	if mine == token then
		dropBottle(at, mine)
		Remotes.notify(nil, if found then "It's gone. It left something where it stood." else "It's gone. Something is lying where it stood.", nil)
	end
end

-- 2: the lamp gutters
local function blackout(mine: number)
	if mine ~= token then
		return
	end
	local tower = Config.World.LampPosition
	local crew = roots()
	local at: Vector3? = nil
	if #crew > 0 then
		local who = crew[rng:NextInteger(1, #crew)]
		local out = Vector3.new(who.Position.X - tower.X, 0, who.Position.Z - tower.Z)
		out = if out.Magnitude > 4 then out.Unit else Vector3.new(1, 0, 0)
		local r = Config.Light.LensRadius[1] + 13
		at = groundAt(tower.X + out.X * r, tower.Z + out.Z * r)
	end
	at = at or findSpot(Config.Light.LensRadius[1] + 8, Config.Light.LensRadius[1] + 18)
	Remotes.event("FirstNight"):FireAllClients("Blackout")
	local m: Model? = nil
	if at and not watcher then
		m = build(at)
		if m then
			local nearest = crew[1]
			if nearest then
				face(m, nearest.Position)
			end
		end
	end
	task.wait(F.BlackoutSeconds + 1.6)
	if m and m.Parent then
		vanish(m)
	end
	if mine == token then
		Remotes.notify(nil, "The lamp guttered. It was closer that time.", "Bad")
	end
end

-- 3: Maren, at dawn
local function dawn(mine: number)
	if mine ~= token then
		return
	end
	local quest = SharedState.get("Quest")
	local lines = if quest:GetAttribute("Stage") == 1
		then {
			"You saw it too. At the tree line.",
			"It has stood out there every night since my brother went down into the Scar.",
			"Come and find me by the lighthouse door. I'll tell you what I know.",
		}
		else {
			"You saw it too, at the tree line.",
			"It comes closer every night the lamp runs low. Don't let it run low.",
		}
	Remotes.event("Dialogue"):FireAllClients("Maren", lines)
end

local function cleanup()
	token += 1
	if watcher then
		watcher:Destroy()
		watcher = nil
	end
	for _, inst in leftovers do
		inst:Destroy()
	end
	table.clear(leftovers)
end

function FirstNightService.Start()
	Remotes.event("FirstNight")
	local lastPhase = ""
	local phaseStart = os.clock()
	local done: { [string]: boolean } = {}
	StormDirector.RunReset:Connect(function()
		cleanup()
		table.clear(done)
		lastPhase = ""
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local info = StormDirector.GetInfo()
			if info.phase ~= lastPhase then
				lastPhase = info.phase
				phaseStart = os.clock()
			end
			if info.currentStorm ~= 1 then
				continue
			end
			local t = os.clock() - phaseStart
			if info.phase == "Calm" and not done.Watcher and t >= F.WatcherAt then
				done.Watcher = true
				task.spawn(appear, token)
			elseif info.phase == "Storm" and not done.Blackout and t >= F.BlackoutAt then
				done.Blackout = true
				task.spawn(blackout, token)
			elseif info.phase == "Dawn" and not done.Dawn and t >= 4 then
				done.Dawn = true
				task.spawn(dawn, token)
			end
		end
	end)
	if RunService:IsStudio() then
		Workspace:GetAttributeChangedSignal("DebugFirstNight"):Connect(function()
			local what = Workspace:GetAttribute("DebugFirstNight")
			if what == "Watcher" then
				task.spawn(appear, token)
			elseif what == "Blackout" then
				task.spawn(blackout, token)
			elseif what == "Dawn" then
				task.spawn(dawn, token)
			end
		end)
	end
end

return FirstNightService
