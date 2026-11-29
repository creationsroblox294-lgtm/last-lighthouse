--!strict
-- ShopService: game passes and developer products (the Harbor Store). Items are in Config.Shop.
--   Passes    owned passes become player attributes Pass_<Key> = true, which the rest of the
--             game reads: DoubleBrass (KeeperService.Award), BiggerPack (ResourceService),
--             VIP (HarborService's daily chest, and the gold glow here), StockedBoat (below)
--   Products  ProcessReceipt grants them: Brass straight into the profile, Fireworks and the
--             Foghorn as an effect everyone sees (Remotes "ShopFx")
-- An item whose Id is still 0 cannot be bought by players. In Studio the "ShopBuy" remote
-- pretend-buys it so everything can be tested before the products exist.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local GameMode = require(Shared:WaitForChild("GameMode"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local S = Config.Shop
local ShopService = {}
local lastFx: { [Player]: number } = {}

local function glow(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) or root:FindFirstChild("VipGlow") then
		return
	end
	local at = Instance.new("Attachment")
	at.Name = "VipGlow"
	at.Position = Vector3.new(0, -2.6, 0)
	at.Parent = root
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 214, 130))
	e.LightEmission = 1
	e.Rate = 5
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.Speed = NumberRange.new(0.5, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	e.Parent = at
end

local function setPass(player: Player, key: string)
	player:SetAttribute("Pass_" .. key, true)
	if key == "VIP" then
		glow(player)
	elseif key == "BiggerPack" then
		-- the pack size is published by ResourceService on game servers; nudge it if it is running
		if player:GetAttribute("PackSize") ~= nil then
			pcall(function()
				(require(script.Parent:FindFirstChild("ResourceService") :: ModuleScript) :: any).Refresh(player)
			end)
		end
	end
end

local function loadPasses(player: Player)
	for _, pass in S.Passes :: { any } do
		if pass.Id ~= 0 then
			task.spawn(function()
				local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.Id)
				if ok and owns and player.Parent then
					setPass(player, pass.Key)
				end
			end)
		end
	end
end

-- what a product does. Returns false when it could not be given yet (Roblox will ask again).
local function grant(player: Player, product: any): boolean
	if product.Brass then
		local profile = DataService.GetProfile(player)
		if not profile or not DataService.WillSave(player) then
			return false -- Roblox asks again later, when the profile is one that saves
		end
		profile.Brass += product.Brass -- bought Brass is not "earned": no bonus, no leaderboard
		DataService.Changed(player)
		Remotes.event("Earned"):FireClient(player, product.Brass, product.Name)
		return true
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local at = if root and root:IsA("BasePart") then root.Position else Vector3.zero
	lastFx[player] = os.clock()
	Remotes.event("ShopFx"):FireAllClients(product.Key, at, player.DisplayName)
	return true
end

local function productById(id: number): any?
	for _, product in S.Products :: { any } do
		if product.Id ~= 0 and product.Id == id then
			return product
		end
	end
	return nil
end

function ShopService.Start()
	Remotes.event("ShopFx")
	local function hook(player: Player)
		loadPasses(player)
		player.CharacterAdded:Connect(function()
			task.wait(0.5)
			if player:GetAttribute("Pass_VIP") == true then
				glow(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastFx[player] = nil
	end)

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, bought: boolean)
		if not bought then
			return
		end
		for _, pass in S.Passes :: { any } do
			if pass.Id ~= 0 and pass.Id == passId then
				setPass(player, pass.Key)
			end
		end
	end)

	MarketplaceService.ProcessReceipt = function(receipt: any): Enum.ProductPurchaseDecision
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		local product = productById(receipt.ProductId)
		if not player or not product then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local ok, given = pcall(grant, player, product)
		if ok and given then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- Well-Stocked Boat: when a run's first calm starts, if anyone aboard owns it
	task.spawn(function()
		GameMode.WaitFor("Game") -- harbor servers never load the storm code
		local ok, StormDirector = pcall(function()
			return require(script.Parent:WaitForChild("StormDirector")) :: any
		end)
		if not ok then
			return
		end
		StormDirector.PhaseChanged:Connect(function(info: any)
			if info.phase ~= "Calm" or info.currentStorm ~= 1 then
				return
			end
			local owner: Player? = nil
			for _, player in Players:GetPlayers() do
				if player:GetAttribute("Pass_StockedBoat") == true then
					owner = player
					break
				end
			end
			if owner then
				local ResourceService = require(script.Parent:WaitForChild("ResourceService")) :: any
				for kind, amount in S.Stocked do
					ResourceService.AddStorage(kind, amount)
				end
				Remotes.notify(nil, `{owner.DisplayName}'s Well-Stocked Boat: extra wood, oil and fish are in storage.`, "Good")
			end
		end)
	end)

	-- Studio: pretend-buy items that have no id yet
	Remotes.event("ShopBuy").OnServerEvent:Connect(function(player: Player, key: any)
		if not RunService:IsStudio() or typeof(key) ~= "string" then
			return
		end
		for _, pass in S.Passes :: { any } do
			if pass.Key == key and pass.Id == 0 then
				setPass(player, key)
			end
		end
		for _, product in S.Products :: { any } do
			if product.Key == key and product.Id == 0 and os.clock() - (lastFx[player] or 0) > 1 then
				grant(player, product)
			end
		end
	end)
end

return ShopService
