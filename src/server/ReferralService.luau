--!strict
-- ReferralService: invites that pay (Config.Referral).
--   1  The Invite button sends an invite whose launch data is "ref:<sender's user id>".
--   2  When someone arrives through it and has never survived a storm, the sender's id is
--      written to their profile (ReferredBy). Once only; you cannot refer yourself.
--   3  When they survive their first storm they get the Friend Brass, and one "pending"
--      credit is added for the sender in the data store Config.Referral.Store.
--   4  Whenever the sender next loads in (harbor or island), pending credits are paid:
--      Inviter Brass each, their Recruits count goes up, and milestone bounties are paid.
-- Also: while a Roblox friend is on the same game server, both get the attribute FriendBonus
-- (KeeperService.Award pays extra Brass).
-- Studio: workspace attribute DebugReferral = a user id pretends you were invited by them;
-- DebugReferral = 0 clears ReferredBy / ReferralPaid / Recruits on your profile.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local GameMode = require(Shared:WaitForChild("GameMode"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local KeeperService = require(script.Parent:WaitForChild("KeeperService"))

local R = Config.Referral
local ReferralService = {}

local store: DataStore? = nil
local function getStore(): DataStore?
	if store == nil then
		local ok, ds = pcall(function()
			return DataStoreService:GetDataStore(R.Store)
		end)
		store = if ok then ds else nil
	end
	return store
end

local function publish(player: Player)
	local profile = DataService.GetProfile(player)
	if profile then
		player:SetAttribute("Recruits", profile.Recruits)
	end
end

-- 2: who sent them
local function readInvite(player: Player)
	local profile = DataService.GetProfile(player)
	if not profile or profile.ReferredBy ~= 0 or profile.StormsSurvived > 0 then
		return
	end
	local ok, data = pcall(function()
		return player:GetJoinData().LaunchData
	end)
	local id = if ok and typeof(data) == "string" then tonumber(string.match(data, "^ref:(%d+)$")) else nil
	if id and id > 0 and id ~= player.UserId then
		profile.ReferredBy = id
		DataService.Changed(player)
	end
end

-- 4: pay what is waiting for this player
local function claim(player: Player)
	local profile = DataService.GetProfile(player)
	local ds = getStore()
	if not profile or not ds then
		return
	end
	local waiting = 0
	local ok = pcall(function()
		ds:UpdateAsync(tostring(player.UserId), function(old)
			waiting = if typeof(old) == "number" then old else 0
			if waiting <= 0 then
				return nil -- nothing to change
			end
			return 0
		end)
	end)
	if not ok or waiting <= 0 or player.Parent == nil then
		return
	end
	for _ = 1, waiting do
		profile.Recruits += 1
		KeeperService.Award(player, R.Inviter, "A friend you invited survived a storm")
		for _, m in R.Milestones :: { any } do
			if profile.Recruits == m[1] then
				KeeperService.Award(player, m[2], `{m[1]} friends recruited`)
			end
		end
	end
	DataService.Changed(player)
	publish(player)
end

-- 3: an invited player's first storm
local function firstStorm(player: Player)
	local profile = DataService.GetProfile(player)
	if not profile or profile.ReferredBy == 0 or profile.ReferralPaid then
		return
	end
	profile.ReferralPaid = true
	KeeperService.Award(player, R.Friend, "Welcome aboard")
	DataService.Changed(player)
	local ds = getStore()
	if ds then
		local key = tostring(profile.ReferredBy)
		pcall(function()
			ds:UpdateAsync(key, function(old)
				return (if typeof(old) == "number" then old else 0) + 1
			end)
		end)
		-- if the inviter is right here, pay them now
		local inviter = Players:GetPlayerByUserId(profile.ReferredBy)
		if inviter then
			task.spawn(claim, inviter)
		end
	end
end

-- playing with a Roblox friend
local function refreshFriends()
	local list = Players:GetPlayers()
	for _, player in list do
		local with = false
		for _, other in list do
			if other ~= player then
				local ok, friends = pcall(function()
					return player:IsFriendsWith(other.UserId)
				end)
				if ok and friends then
					with = true
					break
				end
			end
		end
		if player.Parent then
			player:SetAttribute("FriendBonus", if with then true else nil)
		end
	end
end

function ReferralService.Start()
	local function loaded(player: Player)
		readInvite(player)
		publish(player)
		task.spawn(claim, player)
	end
	DataService.Loaded:Connect(loaded)
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("ProfileLoaded") then
			task.spawn(loaded, player)
		end
	end
	task.spawn(function()
		GameMode.WaitFor("Game")
		local StormDirector = require(script.Parent:WaitForChild("StormDirector")) :: any
		StormDirector.PhaseChanged:Connect(function(info: any)
			if info.phase == "Dawn" then
				for _, player in Players:GetPlayers() do
					local character = player.Character
					local humanoid = character and character:FindFirstChildOfClass("Humanoid")
					if humanoid and humanoid.Health > 0 then
						task.spawn(firstStorm, player)
					end
				end
			end
		end)
		Players.PlayerAdded:Connect(function()
			task.defer(refreshFriends)
		end)
		Players.PlayerRemoving:Connect(function()
			task.defer(refreshFriends)
		end)
		refreshFriends()
	end)
	if RunService:IsStudio() then
		Workspace:GetAttributeChangedSignal("DebugReferral"):Connect(function()
			local id = Workspace:GetAttribute("DebugReferral")
			if typeof(id) ~= "number" then
				return
			end
			for _, player in Players:GetPlayers() do
				local profile = DataService.GetProfile(player)
				if profile then
					if id == 0 then
						profile.ReferredBy, profile.ReferralPaid, profile.Recruits = 0, false, 0
					else
						profile.ReferredBy, profile.ReferralPaid = id, false
						firstStorm(player)
					end
					DataService.Changed(player)
					publish(player)
				end
			end
		end)
	end
end

return ReferralService
