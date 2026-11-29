--!strict
-- HarborService: the two chests in the harbor (Workspace.Lobby.Life, tools/BuildLobbyLife.luau).
--   DailyChest   once a day (UTC); each day in a row pays more (Config.Lobby.Streak), day 7 the
--                most, then it starts over. A missed day goes back to day 1.
--   SecretChest  Config.Lobby.SecretChest Brass once ever
-- What a player has claimed is kept in their profile's Redeemed set (the same place codes go),
-- under "Chest:Secret"; the daily streak has its own profile fields. DailyChestOpen and
-- SecretChestOpen tell LobbyLife which chests still have something in them.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local KeeperService = require(script.Parent:WaitForChild("KeeperService"))

local HarborService = {}
local busy: { [Player]: boolean } = {}

local function today(): number
	return math.floor(os.time() / 86400)
end

-- which day of the seven the chest would pay next
local function nextDay(profile: any): number
	if profile.StreakDay == today() - 1 or profile.StreakDay == today() then
		return if profile.StreakDay == today() then math.max(profile.Streak, 1) else profile.Streak % #Config.Lobby.Streak + 1
	end
	return 1
end

local function publish(player: Player)
	local profile = DataService.GetProfile(player)
	if not profile then
		return
	end
	player:SetAttribute("DailyChestOpen", profile.StreakDay ~= today())
	player:SetAttribute("ChestStreak", nextDay(profile)) -- LobbyHud's row of seven
	player:SetAttribute("StreakBest", profile.StreakBest)
	player:SetAttribute("SecretChestOpen", profile.Redeemed["Chest:Secret"] ~= true)
end

local function claimDaily(player: Player)
	local profile = DataService.GetProfile(player)
	if not profile or busy[player] or profile.StreakDay == today() then
		return
	end
	busy[player] = true
	local day = nextDay(profile)
	profile.Streak = day
	profile.StreakDay = today()
	profile.StreakBest = math.max(profile.StreakBest, day)
	local amount = Config.Lobby.Streak[day] or Config.Lobby.DailyChest
	if player:GetAttribute("Pass_VIP") == true then
		amount *= Config.Shop.VipChestMultiplier
	end
	KeeperService.Award(player, amount, `Daily chest, day {day}`)
	DataService.Changed(player)
	publish(player)
	busy[player] = nil
end

local function claim(player: Player, key: string, amount: number, reason: string)
	local profile = DataService.GetProfile(player)
	if not profile or busy[player] or profile.Redeemed[key] == true then
		return
	end
	busy[player] = true
	profile.Redeemed[key] = true
	KeeperService.Award(player, amount, reason)
	DataService.Changed(player)
	publish(player)
	busy[player] = nil
end

local function addPrompt(body: BasePart, action: string, object: string, hold: number, fn: (Player) -> ())
	local p = Instance.new("ProximityPrompt")
	p.Name = "ChestPrompt"
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.MaxActivationDistance = 9
	p.RequiresLineOfSight = false
	p.Parent = body
	p.Triggered:Connect(fn)
end

function HarborService.Start()
	local lobby = Workspace:FindFirstChild("Lobby")
	local life = lobby and lobby:FindFirstChild("Life")
	if not life then
		warn("[HarborService] Lobby.Life missing (run tools/BuildLobbyLife.luau)")
		return
	end
	local daily = life:FindFirstChild("DailyChest")
	local dailyBody = daily and daily:FindFirstChild("Body")
	if dailyBody and dailyBody:IsA("BasePart") and not dailyBody:FindFirstChild("ChestPrompt") then
		addPrompt(dailyBody, "Open", "Daily chest", 0.4, function(player)
			claimDaily(player)
		end)
	end
	local secret = life:FindFirstChild("SecretChest")
	local secretBody = secret and secret:FindFirstChild("Body")
	if secretBody and secretBody:IsA("BasePart") and not secretBody:FindFirstChild("ChestPrompt") then
		addPrompt(secretBody, "Open", "Old sea chest", 1, function(player)
			claim(player, "Chest:Secret", Config.Lobby.SecretChest, "The chest on the rocks")
		end)
	end
	DataService.Loaded:Connect(publish)
	for _, player in Players:GetPlayers() do
		publish(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)
end

return HarborService
