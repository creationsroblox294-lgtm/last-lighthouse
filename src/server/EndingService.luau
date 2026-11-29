--!strict
-- EndingService: when the crew lives through every storm, decides which ending they earned
-- and tells every client to play it (EndingController). See Config.Ending.
--   Dawn    Tobias rescued, lens tempered, all signal fires lit
--   Kept    Tobias rescued, but not the rest
--   Alone   Tobias never rescued
-- Studio only: set the workspace attribute DebugEnding to "Dawn", "Kept" or "Alone" to watch
-- one without playing a whole run.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local SharedState = require(Shared:WaitForChild("SharedState"))
local StormDirector = require(script.Parent:WaitForChild("StormDirector"))
local CollectionService = require(script.Parent:WaitForChild("CollectionService"))

local EndingService = {}

local function num(cfg: Instance, key: string): number
	local v = cfg:GetAttribute(key)
	return if typeof(v) == "number" then v else 0
end

local function stats(): { [string]: number }
	local jobs = SharedState.get("Jobs")
	local done = 0
	for _, job in Config.Jobs.List :: { any } do
		if num(jobs, job.Id .. "_State") == 2 then
			done += 1
		end
	end
	local fires = 0
	local folder = Workspace:FindFirstChild("Map") and Workspace.Map:FindFirstChild("Jobs")
	local beacons = folder and folder:FindFirstChild("Beacons")
	return {
		Storms = Config.MaxStorms,
		Jobs = done,
		JobsTotal = #Config.Jobs.List,
		Letters = num(jobs, "Bottles"),
		LettersTotal = #Config.Jobs.Letters,
		Fires = num(jobs, "Beacons"),
		FiresTotal = if beacons then #beacons:GetChildren() else fires,
		Crew = #Players:GetPlayers(),
	}
end

local function pick(s: { [string]: number }): string
	local quest = SharedState.get("Quest")
	if quest:GetAttribute("Rescued") ~= true then
		return "Alone"
	end
	if quest:GetAttribute("Tempered") == true and s.FiresTotal > 0 and s.Fires >= s.FiresTotal then
		return "Dawn"
	end
	return "Kept"
end

function EndingService.Start()
	local remote = Remotes.event("Ending")
	StormDirector.RunFinished:Connect(function(won: boolean)
		if not won then
			return
		end
		local s = stats()
		local id = pick(s)
		remote:FireAllClients(id, s)
		for _, player in Players:GetPlayers() do
			CollectionService.RecordEnding(player, id)
		end
	end)
	if RunService:IsStudio() then
		Workspace:GetAttributeChangedSignal("DebugEnding"):Connect(function()
			local id = Workspace:GetAttribute("DebugEnding")
			if typeof(id) == "string" and (Config.Ending.Endings :: any)[id] then
				remote:FireAllClients(id, stats())
			end
		end)
	end
end

return EndingService
