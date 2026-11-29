--!strict
-- JobService: side quests ("jobs"), so a run is about more than lasting the night.
-- The list, goals and rewards are in Config.Jobs. Jobs belong to the whole crew; every job
-- that has arrived (storm >= From, and its Needs quest flag if any) runs at once.
--
-- SharedState "Jobs" (read by JournalController):
--   <Id>        progress so far          <Id>_State   0 not here yet, 1 open, 2 done
--   Bottles     letters found            Seen_<LandmarkId> = true
--   Beacons     signal fires burning (they decide the ending, see EndingService)
-- Progress comes from:
--   Rewards.Earned    Kill, Repair, Craft, Trade, Catch, Forage, MineOre, MineCrystal
--   Storage           every time a storage count goes up (Store)
--   StormDirector     each Dawn (Survive)
--   this service      landmarks walked into, bottles picked up, signal fires lit (Map.Jobs)
-- A finished job pays Brass to everyone (Rewards "Job:<Id>" -> KeeperService) and puts its
-- materials in storage. Everything resets with the run.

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
local ResourceService = require(script.Parent:WaitForChild("ResourceService"))
local Rewards = require(script.Parent:WaitForChild("Rewards"))

local J = Config.Jobs
local JobService = {}

local REWARD_GOALS: { [string]: { string } } = { -- Rewards kind -> { goal type, goal kind }
	Kill = { "Kill" },
	Repair = { "Repair" },
	Craft = { "Craft" },
	Trade = { "Trade" },
	Catch = { "Catch" },
	Forage = { "Forage" },
	MineOre = { "Mine", "Ore" },
	MineCrystal = { "Mine", "Crystal" },
}

local state: Configuration
local quest: Configuration
local storage: Configuration
local hidden: Folder
local progress: { [string]: number } = {}
local status: { [string]: number } = {} -- 0 / 1 / 2
local lastStorage: { [string]: number } = {}
local quietUntil = 0 -- storage changes are ignored until then (run reset, our own rewards)
local bottles: { Instance } = {}
local bottleHome: Instance? = nil
local bottlesFound = 0
local beacons: { BasePart } = {}

local function publish(job: any)
	state:SetAttribute(job.Id, progress[job.Id] or 0)
	state:SetAttribute(job.Id .. "_State", status[job.Id] or 0)
end

local function complete(job: any)
	status[job.Id] = 2
	progress[job.Id] = job.Goal.Count
	publish(job)
	quietUntil = os.clock() + 0.5
	local got = {}
	if job.Storage then
		for kind, n in job.Storage do
			ResourceService.AddStorage(kind, n)
			table.insert(got, `{n} {string.lower(kind)}`)
		end
	end
	for _, player in Players:GetPlayers() do
		Rewards.Give(player, "Job:" .. job.Id)
	end
	local extra = if #got > 0 then ` and {table.concat(got, ", ")} in storage` else ""
	Remotes.notify(nil, `Job done: {job.Name}. {job.Brass} Brass each{extra}.`, "Good")
	if job.Done then
		Remotes.event("Dialogue"):FireAllClients(job.Giver, { job.Done })
	end
end

local function bump(goalType: string, goalKind: string?, amount: number)
	for _, job in J.List :: { any } do
		if status[job.Id] == 1 and job.Goal.Type == goalType and (job.Goal.Kind == nil or job.Goal.Kind == goalKind) then
			progress[job.Id] = math.min(job.Goal.Count, (progress[job.Id] or 0) + amount)
			if progress[job.Id] >= job.Goal.Count then
				complete(job)
			else
				publish(job)
			end
		end
	end
end

-- open the jobs that have arrived
local function arrive(announce: boolean)
	local storm = StormDirector.GetInfo().currentStorm
	local fresh = {}
	for _, job in J.List :: { any } do
		if (status[job.Id] or 0) == 0 and storm >= job.From and (job.Needs == nil or quest:GetAttribute(job.Needs) == true) then
			status[job.Id] = 1
			progress[job.Id] = 0
			if job.Goal.Type == "Beacon" then -- fires lit before anyone asked still count
				for _, bowl in beacons do
					if bowl:GetAttribute("Lit") == true then
						progress[job.Id] += 1
					end
				end
			end
			publish(job)
			table.insert(fresh, job)
		end
	end
	for _, job in fresh do
		if progress[job.Id] >= job.Goal.Count then
			complete(job)
		end
	end
	if announce and #fresh > 0 then
		local giver = fresh[1].Giver
		Remotes.notify(nil, if #fresh == 1 then `{giver} has a job for you: {fresh[1].Name}. (J: journal)` else `{giver} has {#fresh} new jobs for you. (J: journal)`, nil)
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

local function prompt(parent: Instance, name: string, action: string, object: string, hold: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.MaxActivationDistance = 10
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

local function setLit(bowl: BasePart, lit: boolean)
	bowl:SetAttribute("Lit", lit)
	local count = 0
	for _, other in beacons do
		if other:GetAttribute("Lit") == true then
			count += 1
		end
	end
	state:SetAttribute("Beacons", count) -- the ending looks at this
	for _, d in bowl:GetDescendants() do
		if d:IsA("ParticleEmitter") or d:IsA("PointLight") then
			d.Enabled = lit
		elseif d:IsA("ProximityPrompt") then
			d.Enabled = not lit
		end
	end
end

local function setupWorld()
	local map = Workspace:WaitForChild("Map")
	local jobs = map:FindFirstChild("Jobs")
	if not jobs then
		warn("[JobService] Map.Jobs missing (run tools/BuildJobs.luau): bottles, signal fires and the job board are off")
		return
	end
	-- bottles
	local bottleFolder = jobs:FindFirstChild("Bottles")
	if bottleFolder then
		bottleHome = bottleFolder
		for _, b in bottleFolder:GetChildren() do
			local handle = if b:IsA("Model") then b.PrimaryPart else (if b:IsA("BasePart") then b else nil)
			if handle then
				table.insert(bottles, b)
				prompt(handle, "BottlePrompt", "Pick up", "Bottle with a letter", 0.5).Triggered:Connect(function(player)
					if b.Parent ~= bottleFolder or not rootOf(player) then
						return
					end
					b.Parent = hidden
					JobService.FoundLetter(player, false)
				end)
			end
		end
	end
	-- signal fires
	local beaconFolder = jobs:FindFirstChild("Beacons")
	if beaconFolder then
		for _, m in beaconFolder:GetChildren() do
			local bowl = m:FindFirstChild("Bowl")
			if bowl and bowl:IsA("BasePart") then
				table.insert(beacons, bowl)
				prompt(bowl, "BeaconPrompt", "Light", "Signal fire (1 oil)", 1).Triggered:Connect(function(player)
					if bowl:GetAttribute("Lit") == true or not rootOf(player) then
						return
					end
					if ResourceService.TakeFromPack(player, "Oil", 1) < 1 then
						Remotes.notify(player, "It needs oil to catch. Carry one tin of oil up here.", nil)
						return
					end
					setLit(bowl, true)
					Remotes.notify(nil, `{player.DisplayName} lit a signal fire.`, "Good")
					bump("Beacon", nil, 1)
				end)
				setLit(bowl, false)
			end
		end
	end
	-- the job board at the camp opens the journal
	local board = jobs:FindFirstChild("Board")
	local face = board and board:FindFirstChild("Face")
	if face and face:IsA("BasePart") then
		prompt(face, "JobsPrompt", "Read", "Job board", 0).Triggered:Connect(function(player)
			Remotes.event("OpenJournal"):FireClient(player)
		end)
	end
end

-- A letter has been read. `extra` is for a bottle that is not one of the six on the beaches
-- (the one the watcher leaves on the first night): a beach bottle is put away to keep it six.
function JobService.FoundLetter(player: Player, extra: boolean)
	if bottlesFound >= #J.Letters then
		return
	end
	if extra and bottleHome then
		for _, b in bottles do
			if b.Parent == bottleHome then
				b.Parent = hidden
				break
			end
		end
	end
	bottlesFound += 1
	state:SetAttribute("Bottles", bottlesFound)
	local letter = J.Letters[math.min(bottlesFound, #J.Letters)]
	Remotes.event("Dialogue"):FireAllClients(`Letter {bottlesFound} of {#J.Letters}`, { `"{letter}"` })
	if status.Letters ~= 1 then
		Remotes.notify(nil, `{player.DisplayName} found a letter in a bottle. (J: journal)`, nil)
	end
	bump("Bottle", nil, 1)
end

function JobService.Reset()
	quietUntil = os.clock() + 2
	table.clear(progress)
	table.clear(status)
	for _, job in J.List :: { any } do
		publish(job)
	end
	for _, mark in J.Landmarks :: { any } do
		state:SetAttribute("Seen_" .. mark.Id, nil)
	end
	bottlesFound = 0
	state:SetAttribute("Bottles", 0)
	for _, b in bottles do
		if bottleHome then
			b.Parent = bottleHome
		end
	end
	for _, bowl in beacons do
		setLit(bowl, false)
	end
	arrive(false)
end

function JobService.Start()
	state = SharedState.get("Jobs")
	quest = SharedState.get("Quest")
	storage = SharedState.get("Storage")
	hidden = Instance.new("Folder")
	hidden.Name = "JobsHidden"
	hidden.Parent = ServerStorage
	Remotes.event("OpenJournal")
	setupWorld()

	Rewards.Earned:Connect(function(_player: Player, kind: string)
		local goal = REWARD_GOALS[kind]
		if goal then
			bump(goal[1], goal[2], 1)
		end
	end)

	-- anything put into storage
	for _, kind in Config.Resources.Kinds do
		local v = storage:GetAttribute(kind)
		lastStorage[kind] = if typeof(v) == "number" then v else 0
	end
	storage.AttributeChanged:Connect(function(kind)
		local v = storage:GetAttribute(kind)
		if typeof(v) ~= "number" then
			return
		end
		local before = lastStorage[kind] or 0
		lastStorage[kind] = v
		if v > before and os.clock() >= quietUntil then
			bump("Store", kind, v - before)
		end
	end)

	StormDirector.PhaseChanged:Connect(function(info)
		if info.phase == "Dawn" then
			bump("Survive", nil, 1)
		elseif info.phase == "Calm" then
			arrive(true)
		end
	end)
	quest.AttributeChanged:Connect(function()
		arrive(true)
	end)
	StormDirector.RunReset:Connect(JobService.Reset)

	-- landmarks: walk into one to find it
	task.spawn(function()
		while true do
			task.wait(1)
			for _, mark in J.Landmarks :: { any } do
				if state:GetAttribute("Seen_" .. mark.Id) ~= true then
					for _, player in Players:GetPlayers() do
						local root = rootOf(player)
						if root and (root.Position - mark.At).Magnitude <= mark.Radius then
							state:SetAttribute("Seen_" .. mark.Id, true)
							Remotes.notify(nil, `{player.DisplayName} found {mark.Name}.`, nil)
							bump("Landmark", nil, 1)
							break
						end
					end
				end
			end
		end
	end)

	if RunService:IsStudio() then -- testing: workspace attribute DebugGiveOil hands everyone a tin of oil
		Workspace:GetAttributeChangedSignal("DebugGiveOil"):Connect(function()
			if Workspace:GetAttribute("DebugGiveOil") ~= nil then
				for _, player in Players:GetPlayers() do
					ResourceService.Give(player, "Oil")
				end
			end
		end)
	end

	JobService.Reset()
end

return JobService
