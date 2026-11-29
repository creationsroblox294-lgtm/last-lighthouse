--!strict
-- Client entry point. In the harbor lobby only LobbyController runs; on a game server
-- (or once a Studio test casts off) every game controller starts.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local GameMode = require(Shared:WaitForChild("GameMode"))
-- one type system for every screen (Merriweather headings, Builder Sans text)
require(script.Parent:WaitForChild("Typography")).Start()
-- the core loop's Brass counter and Keeper's Locker work in the harbor and on the island
require(script.Parent:WaitForChild("KeeperController")).Start()
require(script.Parent:WaitForChild("ShopController")).Start() -- the Harbor Store
if GameMode.Wait() == "Lobby" then
	local LobbyController = require(script.Parent:WaitForChild("LobbyController"))
	LobbyController.Start()
	GameMode.WaitFor("Game")
	LobbyController.Stop()
end

local FogController = require(script.Parent:WaitForChild("FogController"))
local LightController = require(script.Parent:WaitForChild("LightController"))
local WeatherController = require(script.Parent:WaitForChild("WeatherController"))
local HUDController = require(script.Parent:WaitForChild("HUDController"))
local CreatureController = require(script.Parent:WaitForChild("CreatureController"))
local LadderController = require(script.Parent:WaitForChild("LadderController"))
local HollowController = require(script.Parent:WaitForChild("HollowController"))
local TreeAnimalController = require(script.Parent:WaitForChild("TreeAnimalController"))
local PunchController = require(script.Parent:WaitForChild("PunchController"))
local IntroController = require(script.Parent:WaitForChild("IntroController"))
local SprintController = require(script.Parent:WaitForChild("SprintController"))
local MinimapController = require(script.Parent:WaitForChild("MinimapController"))
local StormFXController = require(script.Parent:WaitForChild("StormFXController"))
local StormReactionController = require(script.Parent:WaitForChild("StormReactionController"))
local BackpackController = require(script.Parent:WaitForChild("BackpackController"))
local FlareController = require(script.Parent:WaitForChild("FlareController"))
local CraftingController = require(script.Parent:WaitForChild("CraftingController"))
local HitFeelController = require(script.Parent:WaitForChild("HitFeelController"))
local TraderController = require(script.Parent:WaitForChild("TraderController"))
local QuestController = require(script.Parent:WaitForChild("QuestController"))
local JournalController = require(script.Parent:WaitForChild("JournalController"))
local EndingController = require(script.Parent:WaitForChild("EndingController"))

FogController.Start()
LightController.Start()
WeatherController.Start()
HUDController.Start()
CreatureController.Start()
LadderController.Start()
HollowController.Start()
TreeAnimalController.Start()
PunchController.Start()
SprintController.Start()
MinimapController.Start()
StormFXController.Start()
StormReactionController.Start()
BackpackController.Start()
FlareController.Start()
CraftingController.Start()
HitFeelController.Start()
TraderController.Start()
QuestController.Start()
JournalController.Start()
require(script.Parent:WaitForChild("FirstNightController")).Start()
EndingController.Start()
task.spawn(IntroController.Start)

-- Preload the tool meshes (Harpoon, Hammer, Flare) so they don't pop in on first equip
task.spawn(function()
	local player = game:GetService("Players").LocalPlayer
	local backpack = player:WaitForChild("Backpack")
	task.wait(2)
	local parts = {}
	for _, tool in backpack:GetChildren() do
		for _, part in tool:GetChildren() do
			if part:IsA("MeshPart") then
				table.insert(parts, part)
			end
		end
	end
	if #parts > 0 then
		game:GetService("ContentProvider"):PreloadAsync(parts)
	end
end)
