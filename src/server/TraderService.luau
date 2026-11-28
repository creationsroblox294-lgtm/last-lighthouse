--!strict
-- TraderService: Maren, the salvager camped by the lighthouse door (Map.TraderCamp, built by
-- tools/BuildCampAndCave.luau). She is always there, in every phase.
--
-- The client opens the trade window from her "Trade" prompt (TraderController) and sends
-- Trade(itemId). Items are in Config.Trader. You pay in materials: out of your own backpack
-- first, then out of the crew's storage. Her stock comes in tiers; SharedState "Trader".Tier
-- is the highest tier on sale right now = the tier the storm count has reached, capped by
-- how far the quest has got (SharedState "Quest": Rescued, Tempered).
--   Personal  player attribute Trade_<Id> = true, plus the stat it changes
--   Crew      SharedState "Trader" attribute <Id> = true, plus the service it changes
-- Everything resets with the run.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local SharedState = require(Shared:WaitForChild("SharedState"))
local StormDirector = require(script.Parent:WaitForChild("StormDirector"))
local LightService = require(script.Parent:WaitForChild("LightService"))
local BuildService = require(script.Parent:WaitForChild("BuildService"))
local ResourceService = require(script.Parent:WaitForChild("ResourceService"))
local Rewards = require(script.Parent:WaitForChild("Rewards"))

local K = Config.Trader
local TraderService = {}

type Item = {
	Id: string,
	Name: string,
	Tier: number,
	Kind: string,
	Cost: { [string]: number },
	Gives: { [string]: number }?,
	Blurb: string,
	[string]: any,
}

local byId: { [string]: Item } = {}
for _, item in K.Items :: { Item } do
	byId[item.Id] = item
end
-- player attributes the personal items set (cleared on reset)
local PERSONAL_STATS = { "SpeedBonus", "PackBonus", "PunchScale", "StaminaRegen", "HealthBonus" }

local state: Configuration
local quest: Configuration
local traderPart: BasePart? = nil
local lastTrade: { [Player]: number } = {}

local function tierNow(): number
	local storm = StormDirector.GetInfo().currentStorm
	local byStorm = 1
	for i, at in K.TierStorms do
		if storm >= at then
			byStorm = i
		end
	end
	local cap = if quest:GetAttribute("Tempered") == true then K.TierCap.Tempered
		elseif quest:GetAttribute("Rescued") == true then K.TierCap.Rescued
		else K.TierCap.Start
	return math.min(byStorm, cap)
end

local function refreshTier(announce: boolean)
	local before = state:GetAttribute("Tier")
	local tier = tierNow()
	state:SetAttribute("Tier", tier)
	if announce and typeof(before) == "number" and tier > before then
		Remotes.notify(nil, `Maren has new stock on the counter: {K.TierNames[tier]}.`, "Good")
	end
end

local function owns(player: Player, item: Item): boolean
	if item.Kind == "Crew" then
		return state:GetAttribute(item.Id) == true
	elseif item.Kind == "Personal" then
		return player:GetAttribute("Trade_" .. item.Id) == true
	end
	return false
end

local function near(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (traderPart and root and root:IsA("BasePart") and humanoid and humanoid.Health > 0) then
		return false
	end
	return (root.Position - traderPart.Position).Magnitude <= K.UseRange + 3
end

-- what the item does once it's paid for
local function apply(player: Player, item: Item)
	local id = item.Id
	if id == "Boots" then
		player:SetAttribute("SpeedBonus", item.Speed)
		ResourceService.Refresh(player)
	elseif id == "Satchel" then
		player:SetAttribute("PackBonus", item.Pack)
		ResourceService.Refresh(player)
	elseif id == "Bullseye" then
		player:SetAttribute("LanternTier", 2)
	elseif id == "Wraps" then
		player:SetAttribute("PunchScale", item.Punch)
	elseif id == "Flask" then
		player:SetAttribute("StaminaRegen", item.Stamina)
	elseif id == "Greatcoat" then
		player:SetAttribute("HealthBonus", item.Health)
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			humanoid.MaxHealth += item.Health
			humanoid.Health += item.Health
		end
	elseif id == "Shutters" then
		BuildService.SetFloorDamageScale(item.FloorDamage)
	elseif id == "Tank" then
		LightService.SetBonus("MaxFuel", item.MaxFuel)
	elseif id == "Wick" then
		LightService.SetBonus("Drain", item.Drain)
	elseif id == "Charge" then
		LightService.SetBonus("Beam", item.Beam)
	elseif id == "Salve" then
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			task.spawn(function()
				local ticks = math.max(1, math.floor(item.HealSeconds * 2))
				for _ = 1, ticks do
					if humanoid.Health <= 0 then
						break
					end
					humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + item.Heal / ticks)
					task.wait(0.5)
				end
			end)
		end
	end
end

local function trade(player: Player, itemId: any)
	if typeof(itemId) ~= "string" then
		return
	end
	local item = byId[itemId]
	if not item then
		return
	end
	local t = os.clock()
	if t - (lastTrade[player] or 0) < 0.4 then
		return
	end
	lastTrade[player] = t
	if not near(player) then
		Remotes.notify(player, "Step up to Maren's counter to trade.", nil)
		return
	end
	if item.Tier > ((state:GetAttribute("Tier") :: number?) or 1) then
		return
	end
	if owns(player, item) then
		return
	end
	if item.Kind == "Use" then
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health >= humanoid.MaxHealth then
			Remotes.notify(player, "\"You're not hurt. Don't waste my salve.\"", nil)
			return
		end
	end
	-- check everything before spending anything: backpack first, then storage
	local missing = {}
	local fromPack = 0
	for kind, amount in item.Cost do
		local inPack = ResourceService.Count(player, kind)
		local have = inPack + ResourceService.GetStorage(kind)
		fromPack += math.min(inPack, amount)
		if have < amount then
			table.insert(missing, `{amount - have} {string.lower(kind)}`)
		end
	end
	if #missing > 0 then
		Remotes.notify(player, `"Come back with {table.concat(missing, " and ")} more."`, nil)
		return
	end
	if item.Gives then
		local incoming = 0
		for _, n in item.Gives do
			incoming += n
		end
		if ResourceService.Room(player) + fromPack < incoming then
			Remotes.notify(player, "Your backpack is too full to carry that.", nil)
			return
		end
	end
	for kind, amount in item.Cost do
		local took = ResourceService.TakeFromPack(player, kind, amount)
		if took < amount then
			ResourceService.Spend(kind, amount - took)
		end
	end

	if item.Kind == "Crew" then
		state:SetAttribute(item.Id, true)
	elseif item.Kind == "Personal" then
		player:SetAttribute("Trade_" .. item.Id, true)
	end
	apply(player, item)
	if item.Gives then
		local from = if traderPart then traderPart.Position else nil
		for kind, n in item.Gives do
			for _ = 1, n do
				ResourceService.Give(player, kind, from)
			end
		end
	end
	Remotes.event("Traded"):FireAllClients(player, item.Id)
	if item.Kind == "Crew" then
		Remotes.notify(nil, `{player.DisplayName} traded for the {item.Name}. It helps the whole crew.`, "Good")
	elseif item.Kind == "Personal" then
		Remotes.notify(player, `{item.Name}: yours for this run.`, "Good")
	end
	if item.Kind ~= "Swap" then
		Rewards.Give(player, "Trade")
	end
end

function TraderService.Reset()
	for _, player in Players:GetPlayers() do
		for _, item in K.Items :: { Item } do
			if item.Kind == "Personal" then
				player:SetAttribute("Trade_" .. item.Id, nil)
			end
		end
		for _, stat in PERSONAL_STATS do
			player:SetAttribute(stat, nil)
		end
		ResourceService.Refresh(player)
	end
	for _, item in K.Items :: { Item } do
		if item.Kind == "Crew" then
			state:SetAttribute(item.Id, nil)
		end
	end
	refreshTier(false)
end

function TraderService.Start()
	state = SharedState.get("Trader")
	quest = SharedState.get("Quest")
	local map = Workspace:WaitForChild("Map")
	local camp = map:FindFirstChild("TraderCamp")
	local trader = camp and camp:FindFirstChild("Trader")
	local body = trader and trader:FindFirstChild("Cloak")
	if body and body:IsA("BasePart") then
		traderPart = body
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "TraderPrompt"
		prompt.ActionText = "Trade"
		prompt.ObjectText = "Maren"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = K.UseRange
		prompt.RequiresLineOfSight = false
		prompt.Parent = body
	else
		warn("[TraderService] Map.TraderCamp.Trader missing (run tools/BuildCampAndCave.luau)")
	end

	refreshTier(false)
	Remotes.event("Trade").OnServerEvent:Connect(trade)
	Remotes.event("Traded")
	StormDirector.PhaseChanged:Connect(function(info)
		if info.phase == "Calm" then
			refreshTier(true)
		end
	end)
	quest.AttributeChanged:Connect(function()
		refreshTier(true)
	end)
	StormDirector.RunReset:Connect(TraderService.Reset)
	Players.PlayerRemoving:Connect(function(player)
		lastTrade[player] = nil
	end)
end

return TraderService
