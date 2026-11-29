--!strict
-- QuestService: "The Lampwright", the story the crew has to finish to keep moving forward.
--
-- Maren's brother Tobias, the only one left who understands the lamp, went into the Scar
-- for crystal and never came back. Stages (SharedState "Quest".Stage, text in Config.Quest):
--   1 speak to Maren (she gives everyone a lantern)   2 find the Scar   3 search the cave
--   4 clear the rockfall (Heave each boulder)          5 give Tobias a cooked fish
--   6 meet him at the camp (he opens the grotto)       7 bring him crystals   8 done
-- Doing a later step early skips ahead, so nobody can get stuck.
-- What it gates:
--   * the trader's tiers (TraderService reads Quest.Rescued / Quest.Tempered)
--   * the lamp's burner: unrepaired, it wastes fuel from storm Config.Quest.BurnerFailsAtStorm
--   * the grotto (crystal) is shut until Tobias is home
-- It also runs the cave itself: ore and crystal nodes (Map.Cave.Nodes) that refill every
-- dawn, Tobias's cache at the old camp, and the lantern everyone carries.
-- Everything resets with the run.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local SharedState = require(Shared:WaitForChild("SharedState"))
local StormDirector = require(script.Parent:WaitForChild("StormDirector"))
local LightService = require(script.Parent:WaitForChild("LightService"))
local ResourceService = require(script.Parent:WaitForChild("ResourceService"))
local Rewards = require(script.Parent:WaitForChild("Rewards"))

local Q = Config.Quest
local QuestService = {}

local state: Configuration
local stage = 1
local crystals = 0
local cacheOpened = false

local cave: Instance? = nil
local camp: Instance? = nil
local tobias: Model? = nil
local tobiasPrompt: ProximityPrompt? = nil
local rockfall: Instance? = nil
local gate: Instance? = nil
local boulders: { BasePart } = {}
local nodes: { Model } = {}
local nodeHome: Instance? = nil
local hidden: Folder -- where cleared boulders, the open gate and mined nodes wait

local function say(player: Player?, speaker: string, lines: { string })
	local remote = Remotes.event("Dialogue")
	if player then
		remote:FireClient(player, speaker, lines)
	else
		remote:FireAllClients(speaker, lines)
	end
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root
	end
	return nil
end

local function anyoneNear(pos: Vector3, radius: number): boolean
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and (root.Position - pos).Magnitude <= radius then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------------
-- The lantern everyone carries once Maren hands them out
---------------------------------------------------------------------------
local function lantern(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local tier = player:GetAttribute("LanternTier")
	local light = root:FindFirstChild("QuestLantern")
	if typeof(tier) ~= "number" or tier < 1 then
		if light then
			light:Destroy()
		end
		return
	end
	if not (light and light:IsA("PointLight")) then
		local l = Instance.new("PointLight")
		l.Name = "QuestLantern"
		l.Color = Color3.fromRGB(255, 206, 150)
		l.Shadows = true
		l.Parent = root
		light = l
	end
	local i = math.clamp(tier, 1, #Config.Cave.LanternRange);
	(light :: PointLight).Range = Config.Cave.LanternRange[i];
	(light :: PointLight).Brightness = Config.Cave.LanternBrightness[i]
end

local function giveLantern(player: Player)
	local tier = player:GetAttribute("LanternTier")
	if typeof(tier) ~= "number" or tier < 1 then
		player:SetAttribute("LanternTier", 1)
	end
	lantern(player)
end

---------------------------------------------------------------------------
-- Stage changes
---------------------------------------------------------------------------
local function publish()
	state:SetAttribute("Stage", stage)
	state:SetAttribute("Boulders", #boulders)
	local left = 0
	for _, b in boulders do
		if b.Parent ~= hidden then
			left += 1
		end
	end
	state:SetAttribute("BouldersLeft", left)
	state:SetAttribute("Crystals", crystals)
end

local function burner()
	local failing = state:GetAttribute("Rescued") ~= true and StormDirector.GetInfo().currentStorm >= Q.BurnerFailsAtStorm
	LightService.SetBonus("Burner", if failing then Q.BurnerDrain else 1)
	state:SetAttribute("BurnerFailing", failing)
end

local function moveTobias(spotName: string)
	local holder = if spotName == "TobiasCampSpot" then camp else cave
	local spot = holder and holder:FindFirstChild(spotName)
	if tobias and spot and spot:IsA("BasePart") then
		tobias:PivotTo(spot.CFrame)
	end
end

local function openGate()
	if gate and gate.Parent ~= hidden then
		gate.Parent = hidden
	end
end

local function advance(to: number)
	if to <= stage then
		return
	end
	stage = to
	if stage >= 2 then
		for _, player in Players:GetPlayers() do
			giveLantern(player)
		end
	end
	if stage >= 5 then
		-- the way to Tobias is open
		for _, b in boulders do
			b.Parent = hidden
		end
		local seal = rockfall and rockfall:FindFirstChild("Seal")
		if seal then
			seal.Parent = hidden
		end
	end
	if stage >= 6 and state:GetAttribute("Rescued") ~= true then
		state:SetAttribute("Rescued", true)
		moveTobias("TobiasCampSpot")
		burner()
		Remotes.notify(nil, "Tobias is out of the Scar. He's making for the lighthouse.", "Good")
		for _, player in Players:GetPlayers() do
			Rewards.Give(player, "Rescued")
		end
	end
	if stage >= 7 then
		openGate()
	end
	if stage >= 8 and state:GetAttribute("Tempered") ~= true then
		state:SetAttribute("Tempered", true)
		LightService.SetBonus("Radius", Q.TemperedRadius)
		Remotes.notify(nil, "Tobias has tempered the lens. The light reaches further and holds steadier.", "Good")
		for _, player in Players:GetPlayers() do
			Rewards.Give(player, "Tempered")
		end
	end
	if tobiasPrompt then
		tobiasPrompt.ActionText = if stage == 5 then "Give cooked fish" elseif stage == 7 then "Hand over crystals" else "Talk"
	end
	publish()
end

---------------------------------------------------------------------------
-- People
---------------------------------------------------------------------------
-- Maren's first words (the prompt itself belongs to TraderService)
local function talkToMaren(player: Player)
	if stage ~= 1 then
		return
	end
	say(nil, "Maren", {
		"So the sea spat out a few more. Sit by the fire if you like. It won't keep them off you, but the lamp might.",
		"My brother Tobias kept that lamp. Three days ago he went east into the Scar for lens crystal, and he has not come back.",
		"The burner's cracked. I can hear it. It will hold a few storms, no more, and I can't mend it. He can.",
		"Take these lanterns. Follow the cairns east to the ravine, go down, and bring him home. Take something cooked. He'll be starving.",
	})
	advance(2)
end

local function talkToTobias(player: Player)
	if stage < 5 then
		-- reached him some other way: the rockfall counts as cleared
		advance(5)
	end
	if stage == 5 then
		if ResourceService.TakeFromPack(player, "Fish", 1) >= 1 then
			say(nil, "Tobias", {
				"...Food. Real food. I'd stopped believing in it.",
				"The roof came down behind me on the second day. I knocked until my hands gave out.",
				"I can walk. I know these rocks better than my own boots. Go on ahead: I'll be at Maren's fire before you are.",
			})
			advance(6)
		else
			say(player, "Tobias", {
				"Can't... stand. Three days. Anything cooked. Fish. Please.",
			})
			Remotes.notify(player, "Tobias needs a cooked fish. Catch one and cook it at the fireplace.", nil)
		end
	elseif stage == 6 then
		say(nil, "Tobias", {
			"Told you I'd beat you here.",
			"I've seen to the burner. It will drink what it should now and no more.",
			"But the lens is clouding, and that I can't fix with a file. There's a grotto under the Scar, past the old shoring. I've knocked the shoring through for you.",
			`The crystal down there sings when the storm's close. Bring me {Q.CrystalsNeeded} pieces and I'll temper the glass. Mind the water.`,
		})
		advance(7)
	elseif stage == 7 then
		local need = Q.CrystalsNeeded - crystals
		local took = ResourceService.TakeFromPack(player, "Crystal", need)
		if took > 0 then
			crystals += took
			publish()
			if crystals >= Q.CrystalsNeeded then
				say(nil, "Tobias", {
					"That's the last of it. Listen to that ring. Good glass.",
					"There. Look up tonight: she'll throw further than she has in twenty years.",
					"Now keep her fed. That part was always the hard part.",
				})
				advance(8)
			else
				say(player, "Tobias", { `Good. Clean ones. {Q.CrystalsNeeded - crystals} more.` })
			end
		else
			say(player, "Tobias", { `The grotto, under the Scar. {need} more crystal and I can temper the lens.` })
		end
	else
		say(player, "Tobias", { "Keep her burning. Whatever's out there has always hated that light." })
	end
end

---------------------------------------------------------------------------
-- The cave: rockfall, nodes, cache
---------------------------------------------------------------------------
local function prompt(parent: Instance, name: string, action: string, object: string, hold: number, distance: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.MaxActivationDistance = distance
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

local function setupRockfall()
	if not rockfall then
		return
	end
	for _, b in rockfall:GetChildren() do
		if b:IsA("BasePart") and b.Name == "Boulder" then
			table.insert(boulders, b)
			local p = prompt(b, "HeavePrompt", "Heave", "Fallen rock", 1.2, 10)
			p.Triggered:Connect(function(player)
				if b.Parent == hidden or not rootOf(player) then
					return
				end
				if stage < 4 then
					advance(4)
				end
				b.Parent = hidden
				local left = 0
				for _, other in boulders do
					if other.Parent ~= hidden then
						left += 1
					end
				end
				publish()
				if left == 0 then
					say(nil, "Tobias", { "...Light. Is that a light? Here. I'm here." })
					advance(5)
				elseif left == #boulders - 1 then
					Remotes.notify(nil, "The knocking has stopped. Someone on the other side is listening.", nil)
				end
			end)
		end
	end
end

local function setupNodes()
	local folder = cave and cave:FindFirstChild("Nodes")
	if not folder then
		return
	end
	nodeHome = folder
	for _, m in folder:GetChildren() do
		local kind = m:GetAttribute("Node")
		local handle = m:IsA("Model") and m.PrimaryPart
		if m:IsA("Model") and typeof(kind) == "string" and handle then
			table.insert(nodes, m)
			local seconds = (Config.Cave.MineSeconds :: any)[kind] or 1.5
			local p = prompt(handle, "MinePrompt", if kind == "Crystal" then "Break off" else "Mine", if kind == "Crystal" then "Cave crystal" else "Iron ore", seconds, 9)
			p.Triggered:Connect(function(player)
				if m.Parent ~= folder or not rootOf(player) then
					return
				end
				if ResourceService.Give(player, kind, handle.Position) then
					m.Parent = hidden
					Rewards.Give(player, "Mine" .. kind) -- counted by JobService
				end
			end)
		end
	end
end

local function refillNodes()
	for _, m in nodes do
		if nodeHome and m.Parent == hidden then
			m.Parent = nodeHome
		end
	end
end

local function setupCache()
	local chest = cave and cave:FindFirstChild("Cache")
	if not (chest and chest:IsA("BasePart")) then
		return
	end
	local p = prompt(chest, "CachePrompt", "Open", "Tobias's cache", 0.8, 9)
	p.Triggered:Connect(function(player)
		if cacheOpened then
			say(player, "A note in the lid", { "\"Maren: the good crystal is in the lower gallery. If I'm late, don't follow me down.\"" })
			return
		end
		cacheOpened = true
		for i, kind in { "Oil", "Oil", "Scrap", "Scrap", "Wood" } do
			ResourceService.SpawnItem(kind, chest.Position + Vector3.new(math.cos(i * 1.3) * 3.5, 2, math.sin(i * 1.3) * 3.5))
		end
		say(player, "A note in the lid", {
			"\"Maren: the good crystal is in the lower gallery. If I'm late, don't follow me down.\"",
		})
	end)
end

---------------------------------------------------------------------------
function QuestService.Reset()
	stage = 1
	crystals = 0
	cacheOpened = false
	state:SetAttribute("Rescued", nil)
	state:SetAttribute("Tempered", nil)
	for _, b in boulders do
		b.Parent = rockfall
	end
	if rockfall then
		local seal = hidden:FindFirstChild("Seal")
		if seal then
			seal.Parent = rockfall
		end
	end
	if gate then
		gate.Parent = cave
	end
	refillNodes()
	moveTobias("TobiasCaveSpot")
	if tobiasPrompt then
		tobiasPrompt.ActionText = "Talk"
	end
	for _, player in Players:GetPlayers() do
		player:SetAttribute("LanternTier", nil)
		lantern(player)
	end
	burner()
	publish()
end

function QuestService.Start()
	state = SharedState.get("Quest")
	hidden = Instance.new("Folder")
	hidden.Name = "QuestHidden"
	hidden.Parent = ServerStorage

	local map = Workspace:WaitForChild("Map")
	cave = map:FindFirstChild("Cave")
	camp = map:FindFirstChild("TraderCamp")
	if not (cave and camp) then
		warn("[QuestService] Map.Cave / Map.TraderCamp missing (run tools/BuildCampAndCave.luau)")
	end
	rockfall = cave and cave:FindFirstChild("Rockfall")
	gate = cave and cave:FindFirstChild("Gate")
	local t = cave and cave:FindFirstChild("Tobias")
	if t and t:IsA("Model") then
		tobias = t
		local body = t:FindFirstChild("Cloak")
		if body and body:IsA("BasePart") then
			local p = prompt(body, "TobiasPrompt", "Talk", "Tobias", 0, 11)
			tobiasPrompt = p
			p.Triggered:Connect(talkToTobias)
		end
	end
	setupRockfall()
	setupNodes()
	setupCache()

	-- Maren's prompt is made by TraderService; the first press is the quest's opening
	local trader = camp and camp:FindFirstChild("Trader")
	if trader then
		task.defer(function()
			local p = trader:FindFirstChild("TraderPrompt", true)
			if p and p:IsA("ProximityPrompt") then
				p.Triggered:Connect(talkToMaren)
			end
		end)
	end

	-- lanterns follow the attribute, through respawns and late joins
	local function onPlayer(player: Player)
		player:GetAttributeChangedSignal("LanternTier"):Connect(function()
			lantern(player)
		end)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("HumanoidRootPart", 10)
			if stage >= 2 then
				giveLantern(player)
			end
		end)
		if stage >= 2 then
			giveLantern(player)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end

	StormDirector.PhaseChanged:Connect(function(info)
		burner()
		if info.phase == "Dawn" then
			refillNodes()
		elseif info.phase == "Calm" and state:GetAttribute("Rescued") ~= true then
			if info.currentStorm >= Q.BurnerFailsAtStorm then
				Remotes.notify(nil, "The lamp's burner has cracked and is wasting fuel. Only the lampwright can mend it.", "Alarm")
			elseif info.currentStorm >= Q.BurnerFailsAtStorm - 2 then
				Remotes.notify(nil, "The burner is ticking as it cools. It won't last many more storms without the lampwright.", nil)
			end
		end
	end)
	StormDirector.RunReset:Connect(QuestService.Reset)

	-- walking into the right places moves the story on
	task.spawn(function()
		while true do
			task.wait(0.5)
			if stage == 2 and anyoneNear(Q.ScarMouth, Q.ScarRadius) then
				Remotes.notify(nil, "The Scar. The ground just opens. A lantern is burning somewhere below.", nil)
				advance(3)
			elseif stage == 3 and anyoneNear(Q.Collapse, Q.CollapseRadius) then
				Remotes.notify(nil, "Knocking. Slow, from behind the fallen rock.", "Alarm")
				advance(4)
			end
		end
	end)

	-- Studio testing: set workspace attribute DebugQuestStage to jump the quest forward
	if RunService:IsStudio() then
		Workspace:GetAttributeChangedSignal("DebugQuestStage"):Connect(function()
			local v = Workspace:GetAttribute("DebugQuestStage")
			if typeof(v) == "number" then
				advance(math.floor(v))
			end
		end)
	end

	publish()
end

return QuestService
