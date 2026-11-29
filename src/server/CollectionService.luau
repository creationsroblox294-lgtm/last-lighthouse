--!strict
-- CollectionService: what a keeper has done across every run (saved in their profile).
--   Endings   each ending seen                       (EndingService calls RecordEnding)
--   Letters   the most keeper's letters read in a run (SharedState "Jobs".Bottles)
--   Jobs      every side job ever finished            (Rewards "Job:<Id>")
-- Milestones pay Brass once (Config.Collection). The numbers are published as player
-- attributes ColEndings, ColEndingIds, ColLetters, ColJobs for the harbor's card and the
-- Locker's earned titles.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local GameMode = require(Shared:WaitForChild("GameMode"))
local SharedState = require(Shared:WaitForChild("SharedState"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local KeeperService = require(script.Parent:WaitForChild("KeeperService"))

local C = Config.Collection
local CollectionService = {}

local function count(set: { [string]: boolean }): number
	local n = 0
	for _ in set do
		n += 1
	end
	return n
end

local function publish(player: Player)
	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end
	local ids = {}
	for id in profile.Endings do
		table.insert(ids, id)
	end
	table.sort(ids)
	player:SetAttribute("ColEndings", #ids)
	player:SetAttribute("ColEndingIds", table.concat(ids, ","))
	player:SetAttribute("ColLetters", profile.Letters)
	player:SetAttribute("ColJobs", count(profile.JobsDone))
end

function CollectionService.RecordEnding(player: Player, id: string)
	local profile = DataService.GetProfile(player)
	if not profile or profile.Endings[id] or not (Config.Ending.Endings :: any)[id] then
		return
	end
	profile.Endings[id] = true
	KeeperService.Award(player, C.NewEnding, "A new ending")
	if count(profile.Endings) >= #Config.Ending.Order then
		KeeperService.Award(player, C.AllEndings, "Every ending seen")
	end
	DataService.Changed(player)
	publish(player)
end

local function recordJob(player: Player, id: string, name: string)
	local profile = DataService.GetProfile(player)
	if not profile or profile.JobsDone[id] then
		return
	end
	profile.JobsDone[id] = true
	KeeperService.Award(player, C.NewJob, "First time: " .. name)
	if count(profile.JobsDone) >= #Config.Jobs.List then
		KeeperService.Award(player, C.AllJobs, "Every job done")
	end
	DataService.Changed(player)
	publish(player)
end

local function recordLetters(found: number)
	local total = #Config.Jobs.Letters
	for _, player in Players:GetPlayers() do
		local profile = DataService.GetProfile(player)
		if profile and found > profile.Letters then
			local before = profile.Letters
			profile.Letters = math.min(found, total)
			if before < total and profile.Letters >= total then
				KeeperService.Award(player, C.AllLetters, "Every letter read")
			end
			DataService.Changed(player)
			publish(player)
		end
	end
end

function CollectionService.Start()
	DataService.Loaded:Connect(publish)
	for _, player in Players:GetPlayers() do
		publish(player)
	end
	task.spawn(function()
		GameMode.WaitFor("Game") -- the harbor only shows the collection
		local Rewards = require(script.Parent:WaitForChild("Rewards")) :: any
		local names: { [string]: string } = {}
		for _, job in Config.Jobs.List :: { any } do
			names[job.Id] = job.Name
		end
		Rewards.Earned:Connect(function(player: Player, kind: string)
			if string.sub(kind, 1, 4) == "Job:" and names[string.sub(kind, 5)] then
				recordJob(player, string.sub(kind, 5), names[string.sub(kind, 5)])
			end
		end)
		local jobs = SharedState.get("Jobs")
		jobs:GetAttributeChangedSignal("Bottles"):Connect(function()
			local n = jobs:GetAttribute("Bottles")
			if typeof(n) == "number" and n > 0 then
				recordLetters(n)
			end
		end)
	end)
end

return CollectionService
