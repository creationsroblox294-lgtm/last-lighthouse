--!strict
-- RejoinService: getting back to your crew after a dropped connection.
--   On a crew's (reserved) game server: everyone who arrives is written to a MemoryStore map,
--   user id -> that server's access code (the harbor puts the code in the teleport data).
--   The entry is kept fresh while the run is going and removed when the run ends.
--   In the harbor: a player with an entry gets the attribute RejoinAvailable, LobbyHud shows
--   "Rejoin your crew", and the "Rejoin" remote teleports them back with the code.
-- None of this can run in Studio (no reserved servers, no teleports); it fails quietly there.

local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local GameMode = require(Shared:WaitForChild("GameMode"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local R = Config.Rejoin
local RejoinService = {}

local map: MemoryStoreHashMap? = nil
local function store(): MemoryStoreHashMap?
	if map == nil then
		local ok, result = pcall(function()
			return MemoryStoreService:GetHashMap("RejoinCrew_v1")
		end)
		map = if ok then result else nil
	end
	return map
end

-- Game server ------------------------------------------------------------------
local serverCode: string? = nil
local members: { [number]: boolean } = {}
local runOver = false

local function write(userId: number)
	local s = store()
	if s and serverCode and not runOver then
		pcall(function()
			s:SetAsync(tostring(userId), serverCode, R.Seconds)
		end)
	end
end

local function forgetAll()
	runOver = true
	local s = store()
	if not s then
		return
	end
	for userId in members do
		pcall(function()
			s:RemoveAsync(tostring(userId))
		end)
	end
end

local function startGame()
	local function arrived(player: Player)
		local ok, data = pcall(function()
			return player:GetJoinData().TeleportData
		end)
		if ok and typeof(data) == "table" and typeof(data.code) == "string" then
			serverCode = serverCode or data.code
		end
		members[player.UserId] = true
		write(player.UserId)
	end
	Players.PlayerAdded:Connect(arrived)
	for _, player in Players:GetPlayers() do
		task.spawn(arrived, player)
	end
	-- keep the entries alive for people who have dropped out, while the run lasts
	task.spawn(function()
		while not runOver do
			task.wait(R.RefreshSeconds)
			for userId in members do
				write(userId)
			end
		end
	end)
	local StormDirector = require(script.Parent:WaitForChild("StormDirector")) :: any
	StormDirector.RunFinished:Connect(forgetAll)
	game:BindToClose(forgetAll)
end

-- Harbor -----------------------------------------------------------------------
local codes: { [Player]: string } = {}

local function startLobby()
	local function check(player: Player)
		local s = store()
		if not s then
			return
		end
		local ok, code = pcall(function()
			return s:GetAsync(tostring(player.UserId))
		end)
		if ok and typeof(code) == "string" and player.Parent then
			codes[player] = code
			player:SetAttribute("RejoinAvailable", true)
		end
	end
	Players.PlayerAdded:Connect(check)
	for _, player in Players:GetPlayers() do
		task.spawn(check, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		codes[player] = nil
	end)
	local busy: { [Player]: boolean } = {}
	Remotes.event("Rejoin").OnServerEvent:Connect(function(player: Player)
		local code = codes[player]
		if not code or busy[player] then
			return
		end
		busy[player] = true
		local options = Instance.new("TeleportOptions")
		options.ReservedServerAccessCode = code
		options:SetTeleportData({ party = { player.UserId }, rejoin = true, code = code })
		local ok = pcall(function()
			TeleportService:TeleportAsync(game.PlaceId, { player }, options)
		end)
		if not ok then
			-- the crew's server is gone: forget it
			player:SetAttribute("RejoinAvailable", nil)
			codes[player] = nil
			local s = store()
			if s then
				pcall(function()
					s:RemoveAsync(tostring(player.UserId))
				end)
			end
		end
		busy[player] = nil
	end)
end

function RejoinService.Start()
	Remotes.event("Rejoin")
	if RunService:IsStudio() then
		return -- no reserved servers or teleports in Studio
	end
	task.spawn(function()
		if GameMode.Wait() == "Lobby" then
			startLobby()
		else
			startGame()
		end
	end)
end

return RejoinService
