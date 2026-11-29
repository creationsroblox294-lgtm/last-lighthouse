--!strict
-- Tuning values shared by the server and the client.
-- Change numbers here rather than inside the code.

local Config = {}

---------------------------------------------------------------------------
-- Storm cycle
---------------------------------------------------------------------------
-- Seconds per phase. A full run is tuned to about 2 hours:
--   one night = Calm 165 + Warning 25 + Storm ~140 (120-160) + Dawn 18 = ~348 s (5.8 min)
--   20 nights = ~116 min, + the Tide Caller holding storms 10 and 20 open (up to 240 s each)
--   + the 34 s intro = about 2 hours from the shipwreck to the last dawn.
-- If you change these or MaxStorms, keep that total in mind.
Config.PhaseDurations = {
	Calm = 165,
	Warning = 25,
	StormMin = 120,
	StormMax = 160,
	Dawn = 18,
}
Config.RunTargetMinutes = 120

-- Debug: make every phase last DebugPhaseSeconds.
-- Either set DebugFastCycle = true here, or (Studio only) tick the
-- DebugFastCycle attribute on Workspace in the Properties window.
Config.DebugFastCycle = false
Config.DebugPhaseSeconds = 10
Config.DebugStormSeconds = 45 -- storms run longer so fights can play out

-- MVP ships with 20 storms. Raise to 100 when the later updates land.
Config.MaxStorms = 20
Config.GreatStormEvery = 10 -- every 10th storm is a Great Storm with the Tide Caller
Config.LastLightStartsAt = 91 -- storms 91-100: every storm is a Great Storm
Config.LostScreenSeconds = 12 -- how long the "run lost" screen shows before a new run

Config.SpecialStormChance = 1 / 8
Config.SpecialStorms = { "SilentFog", "RedTide", "GhostShip", "CalmNight" }

---------------------------------------------------------------------------
-- World positions (match tools/BuildGreybox.luau)
---------------------------------------------------------------------------
Config.World = {
	IslandCenter = Vector3.new(10, 3, 190), -- the island is twice as wide again (tools/MapScale.luau)
	IslandRadius = 620,
	TowerCenter = Vector3.new(-10, 6.8, 150), -- base of the tower, in the middle of the island
	LampPosition = Vector3.new(-10, 95.4, 150),
	RampBottom = Vector3.new(-10, 7, 190), -- path in front of the door (supply drops land here)
	RampTop = Vector3.new(-10, 8, 174),
	DoorFront = Vector3.new(-10, 8.3, 167), -- just inside the door (tools/WidenLighthouse.luau moved it out)
	CliffTopY = 1000, -- no cliff: disables the old ramp routing
	IntroBeach = Vector3.new(-10, 8, 714), -- where you wash up after the intro cutscene (south beach)
	BossPosition = Vector3.new(90, 0, -500), -- open sea north of the tower, clear of the dock
}

---------------------------------------------------------------------------
-- The lamp
---------------------------------------------------------------------------
Config.Light = {
	Tick = 0.2,
	MaxFuel = 100,
	StartFuel = 80,
	DrainPerSecond = 0.1, -- calm / warning / dawn
	StormDrainMultiplier = 3, -- design doc: fuel drains ~3x faster during storms
	LeakDrainMultiplier = 2, -- lamp room broken
	FuelValues = { Oil = 25, Wood = 8, WhaleOil = 60 },
	LensRadius = { 55, 70, 85 }, -- by lens tier
	MinRadiusFraction = 0.45, -- radius when the tank is nearly empty
	LowFuelFraction = 0.25,
	LightsOutGrace = 15, -- seconds of alarm before creatures swarm
	BeamRange = 640, -- the tower is inland now: the beam has to reach the sea
	BeamDegreesPerSecond = 40,
	BeamHalfWidthDegrees = 7,
	BeamDamagePerSecond = 20,
	BeamStunSeconds = 1.5,
	ManualAimDegreesPerSecond = 160,
	ManualAimMaxDistance = 22, -- studs from the lamp to keep control
}

---------------------------------------------------------------------------
-- Creatures
---------------------------------------------------------------------------
Config.Enemies = {
	Tick = 0.2,
	MaxAlive = 60,
	SpawnInterval = 1.6,
	SwarmSpawnInterval = 0.8,
	SpawnRadius = 280, -- creatures walk out of the fog this far from the lighthouse
	PlayerScale = 0.35, -- each extra player adds 35% more creatures (fuel drain doesn't change)
	-- every storm keeps all the creatures from earlier storms and adds the next kind
	Order = { "FogCrawler", "Drowned", "NightGull", "FogMimic", "LastKeeper" },
	FogCrawler = {
		Health = 30,
		Speed = 15,
		Damage = 10,
		AttackRange = 5,
		AttackCooldown = 1,
		LightDamagePerSecond = 30,
		FirstStorm = 1,
		CountBase = 8,
		CountPerStorm = 1.5,
	},
	Drowned = {
		Health = 140,
		Speed = 8,
		Damage = 14,
		AttackRange = 6,
		AttackCooldown = 1.5,
		LightSlowFactor = 0.5,
		StructureDamage = 12,
		FirstStorm = 2,
		CountBase = 2,
		CountPerStorm = 0.5,
	},
	NightGull = { -- circles high up, dives at anyone outside the light
		Health = 40,
		Speed = 22,
		Damage = 8,
		AttackRange = 6,
		AttackCooldown = 1.2,
		LightDamagePerSecond = 20,
		FlyHeight = 16,
		DiveRange = 40,
		FirstStorm = 3,
		CountBase = 3,
		CountPerStorm = 0.5,
	},
	FogMimic = { -- looks like a lost survivor until you get close
		Health = 70,
		Speed = 9,
		RevealSpeed = 20,
		Damage = 18,
		AttackRange = 5,
		AttackCooldown = 1.4,
		LightDamagePerSecond = 15,
		RevealRange = 16,
		FirstStorm = 4,
		CountBase = 2,
		CountPerStorm = 0.3,
	},
	LastKeeper = { -- a drowned keeper with a lantern: tough, slow, calls crawlers out of the fog
		Health = 450,
		Speed = 7,
		Damage = 28,
		StructureDamage = 30,
		AttackRange = 7,
		AttackCooldown = 2.2,
		LightSlowFactor = 0.6,
		SummonEvery = 14,
		SummonCount = 2,
		FirstStorm = 5,
		CountBase = 1,
		CountPerStorm = 0.2,
	},
}

-- The Hollow: a stalker between storms (see HollowService)
Config.Hollow = {
	ArrivesAfterStorm = 6, -- first appears after storm 6 (one new threat every storm)
	MinInterval = 240, -- seconds between appearances
	MaxInterval = 480,
	EmergeSeconds = 3,
	GiveUpSeconds = 25, -- nobody outside the light: it leaves
	StalkSpeed = 9,
	RunSpeed = 21,
	DragSpeed = 8,
	HuntDistance = 45,
	GrabRange = 4.5,
	FogEdgeRadius = 320,
	LightSafeFuelFraction = 0.5, -- the lit area protects you only above half fuel
	HitsToDriveOff = 3,
	StrugglesToEscape = 12,
	FlareRange = 45,
	FlareCooldown = 40,
	Lairs = {
		Vector3.new(-140, 6, -210), -- grove
		Vector3.new(-46, 3, 130), -- dock
		Vector3.new(-208, 4, 92), -- wreck beach
		Vector3.new(250, 4, -110), -- tide pools
	},
}

Config.TideCaller = {
	Health = 900,
	ExtraPlayerHealth = 0.3,
	WaveEverySeconds = 9,
	WaveFuelDrain = 10,
	WaveTowerDamage = 15,
	StunAfterBeamHitSeconds = 3,
	EyeBeamDamagePerSecond = 45,
	EyeHalfWidthDegrees = 9,
	MaxStormSeconds = 240, -- if not beaten by then, it sinks back without a reward
}

---------------------------------------------------------------------------
-- Tower, building and combat
---------------------------------------------------------------------------
Config.Tower = {
	Floors = { "GroundFloor", "BunkRoom", "LampRoom" },
	FloorMaxHealth = 200,
	RepairAmount = 20,
	RepairCooldown = 0.8,
	BarricadeHealth = 120,
	BarricadeWoodCost = 3,
	BarricadeRepairAmount = 30,
}

Config.Combat = {
	-- fists: click / tap with nothing in your hands (PunchService)
	PunchDamage = 12,
	PunchRange = 6.5,
	PunchConeDegrees = 60,
	PunchCooldown = 0.4,
	-- right / left jab animations (R15), played alternately
	PunchAnimations = { "rbxassetid://102482521330056", "rbxassetid://136704472801616" },
	HarpoonDamage = 25,
	HarpoonRange = 32,
	HarpoonConeDegrees = 45,
	HarpoonCooldown = 0.6,
	HammerRange = 24,
}

---------------------------------------------------------------------------
-- Resources
---------------------------------------------------------------------------
-- Fish swimming in the sea around the island (FishService). Wade in or stand on the dock to catch them.
Config.Fish = {
	PerSchool = 5,
	RespawnSeconds = 25,
	CatchDistance = 12,
	SwimSpeed = 3,
	Depth = -1.6, -- just under the surface (water level is 0)
	-- school centres are set from Map.FishingWaters parts if present, else these
	Schools = {
		Vector3.new(-50, 0, -500), -- off the lighthouse dock
		Vector3.new(40, 0, -470),
		Vector3.new(-230, 0, -360),
		Vector3.new(350, 0, -270),
	},
}

Config.Resources = {
	Kinds = { "Wood", "Scrap", "Oil", "Fish", "Ore", "Crystal" }, -- ore and crystal come from the Scar (Config.Cave)
	StartStorage = { Wood = 6, Scrap = 2, Oil = 1, Fish = 1 },
	WreckagePerDawn = { Scrap = 3, Oil = 2, Wood = 3 },
	MaxGroundItems = 30,
	SupplyCrateChance = 0.25,
	TreeRegrowSeconds = 45,
	PunchesPerTree = 5, -- punches to knock a piece of wood off a tree
	FishCooldownSeconds = 15,
	FishHeal = 35,
	CookSeconds = 1.5, -- hold time at the fireplace
	BackpackSize = 20, -- items you can carry at once
	TakeFuel = 5, -- fuel items "Take fuel" hands out per use
	CarryWalkSpeed = 12, -- walk speed with a full backpack (slows down as it fills)
	WalkSpeed = 16,
}

-- The crafting table on the lighthouse's ground floor (CraftingService). Materials come out
-- of the shared storage, so crafting competes with repairs and fuel: a real choice every night.
-- Personal upgrades belong to whoever crafts them (and show on their tools for everyone to see);
-- crew upgrades help the whole party. Everything lasts for the run and resets with it.
Config.Crafting = {
	UseRange = 12, -- studs from the table
	Recipes = {
		{ Id = "BarbedHarpoon", Name = "Barbed Harpoon", Scope = "Personal", Stat = "HarpoonTier", Level = 2,
			Cost = { Wood = 3, Scrap = 1 }, Blurb = "Iron barbs that bite deep. Harpoon damage 25 to 38, dark steel head." }, -- affordable from the first minute: an early goal
		{ Id = "WhalersHarpoon", Name = "Whaler's Harpoon", Scope = "Personal", Stat = "HarpoonTier", Level = 3, Requires = "BarbedHarpoon",
			Cost = { Scrap = 6, Oil = 1 }, Blurb = "A gleaming brass whaling iron. 50 damage and 6 studs more reach." },
		{ Id = "IronHammer", Name = "Iron Hammer", Scope = "Personal", Stat = "HammerTier", Level = 2,
			Cost = { Scrap = 3, Wood = 1 }, Blurb = "A heavy iron head. Every repair swing fixes twice as much." },
		{ Id = "FlareBandolier", Name = "Flare Bandolier", Scope = "Personal", Stat = "FlareTier", Level = 2,
			Cost = { Oil = 2, Scrap = 2 }, Blurb = "Spare cartridges on a brass-trimmed gun. Reloads in 25s instead of 40s." },
		{ Id = "PolishedLens", Name = "Polished Lens", Scope = "Crew", Stat = "LensTier", Level = 2,
			Cost = { Scrap = 6, Oil = 3 }, Blurb = "The light's safe circle grows from 55 to 70 studs, for the whole crew." },
		{ Id = "FresnelLens", Name = "Great Fresnel Lens", Scope = "Crew", Stat = "LensTier", Level = 3, Requires = "PolishedLens",
			Cost = { Scrap = 12, Oil = 6, Wood = 4 }, Blurb = "Rings of cut glass throw the light to 85 studs. The fog hates it." },
	},
	-- what the tiers do
	HarpoonDamage = { 25, 38, 50 },
	HarpoonRange = { 32, 32, 38 },
	HammerRepairMultiplier = { 1, 2 },
	FlareCooldown = { 40, 25 },
	-- how upgraded tools look (the metal parts of the Blender tool models)
	ToolTint = {
		Harpoon = { nil, Color3.fromRGB(58, 62, 70), Color3.fromRGB(214, 168, 72) },
		Hammer = { nil, Color3.fromRGB(52, 54, 60) },
		Flare = { nil, Color3.fromRGB(200, 156, 64) },
	},
}

-- Snakes, spiders and bats that drop out of the trees (TreeAnimalService)
Config.TreeAnimals = {
	FirstDelay = 40, -- seconds after joining before the first one
	MinInterval = 25, -- per player, between attempts
	MaxInterval = 50,
	TreeSearchRadius = 28, -- a tree this close to the player is needed
	SafeRadius = 45, -- none in the lighthouse yard
	LatchedWalkSpeed = 9,
	FleeDistance = 22,
	FleeSeconds = 2.5,
	Kinds = {
		Snake = { Weight = 3, WarnSeconds = 1.2, DropSeconds = 0.55, CatchRadius = 3.2, PerchOut = 2, DamagePerSecond = 6, LatchSeconds = 6, Shakes = 8 },
		Spider = { Weight = 3, WarnSeconds = 1.0, DropSeconds = 0.45, CatchRadius = 3.0, PerchOut = 1.5, DamagePerSecond = 5, LatchSeconds = 5, Shakes = 6 },
		Bat = { Weight = 2, WarnSeconds = 0.9, DropSeconds = 0.7, CatchRadius = 3.5, PerchOut = 3, DamagePerSecond = 4, LatchSeconds = 5, Shakes = 6 },
	},
}

-- Intro cutscene: played live in the engine with the player's own avatar (IntroController).
-- The Blender render of the same story is Cutscene_Intro.blend / IntroCutscene.mp4.
Config.Intro = {
	Enabled = true,
	FilmSet = Vector3.new(10, 10, 820), -- streamed in around here while the intro plays (sea, south beach, tower)
	-- R15 clips made with Studio's animation generator; R6 avatars fall back to the idle
	Animations = {
		Row = "rbxassetid://84418772295112", -- seated, rowing at sunset
		Brace = "rbxassetid://135528348986313", -- seated, gripping the sides in the storm
		GetUp = "rbxassetid://118813339032476", -- face down on the sand, pushes up, stands
		IdleR15 = "rbxassetid://507766388",
		IdleR6 = "rbxassetid://180435571",
	},
}

-- Minimap (MinimapController): a top-down render of the island (tools/stitch_map.py).
-- The image covers the world square MinX..MinX+Span, MinZ..MinZ+Span, north (-Z) up.
Config.Minimap = {
	Image = "rbxassetid://114167445084131", -- assets/ui4/IslandMap.png (with the Scar; tools/stitch_map.py)
	ImageSize = 1024, -- pixels
	MinX = -1050,
	MinZ = -900,
	Span = 2100,
	Zoom = 5, -- the corner map shows Span / Zoom = 420 studs across
}

-- Hold Shift to sprint (SprintService / SprintController)
Config.Sprint = {
	Multiplier = 1.65, -- 16 -> ~26 studs/s
	MaxStamina = 100,
	DrainPerSecond = 14, -- about 7 seconds of running from full
	RegenPerSecond = 20,
	RegenDelay = 0.8, -- seconds after you stop before stamina comes back
	MinToStart = 20, -- after running dry you need this much to sprint again
}

-- Forage plants (Map.Forage): pick and eat on the spot
Config.Forage = {
	Heal = { Carrot = 12, Berries = 8, Apple = 12, Mushroom = 6, Pumpkin = 18 },
	RegrowSeconds = 90,
}

---------------------------------------------------------------------------
-- The trader (TraderService): Maren, a salvager camped by the lighthouse door. She is always
-- there. You pay in materials, out of your backpack first and then the crew's storage. Her
-- stock comes in tiers: each arrives after a given storm, and the later tiers also need the
-- lampwright (Config.Quest), so the story has to move for the shop to grow.
--   Personal  yours for the run (player attribute Trade_<Id>)
--   Crew      for everyone (SharedState "Trader" attribute <Id>)
--   Use       used on the spot (a salve)
--   Swap      materials for other materials
---------------------------------------------------------------------------
Config.Trader = {
	UseRange = 14,
	TierStorms = { 1, 3, 6, 10, 14 }, -- the storm each tier of stock arrives with
	TierNames = { "Salvage", "Dry goods", "Ironwork", "Lampwright's bench", "Deep stock" },
	-- the highest tier she can sell at each point of the quest
	TierCap = { Start = 2, Rescued = 4, Tempered = 5 },
	Items = {
		-- tier 1
		{ Id = "Salve", Name = "Tar Salve", Tier = 1, Kind = "Use", Cost = { Fish = 1, Wood = 1 },
			Blurb = "Stinks, stings, works. Closes your wounds over ten seconds.", Heal = 60, HealSeconds = 10 },
		{ Id = "SwapOil", Name = "Lamp Oil", Tier = 1, Kind = "Swap", Cost = { Wood = 4 }, Gives = { Oil = 1 },
			Blurb = "One tin of oil for four lengths of wood. She burns the wood." },
		{ Id = "Boots", Name = "Hobnail Boots", Tier = 1, Kind = "Personal", Cost = { Scrap = 2, Wood = 2 },
			Blurb = "Iron-shod soles. You walk and run 8% faster, loaded or not.", Speed = 0.08 },
		-- tier 2
		{ Id = "Bullseye", Name = "Bullseye Lantern", Tier = 2, Kind = "Personal", Cost = { Scrap = 2, Oil = 1 },
			Blurb = "A lens on your lantern. It throws light twice as far into the dark." },
		{ Id = "Satchel", Name = "Canvas Satchel", Tier = 2, Kind = "Personal", Cost = { Wood = 4, Fish = 2 },
			Blurb = "A second bag across the shoulder. Carry 5 more.", Pack = 5 },
		{ Id = "Shutters", Name = "Storm Shutters", Tier = 2, Kind = "Crew", Cost = { Wood = 8, Scrap = 3 },
			Blurb = "Oak over every window. The tower's floors take a fifth less damage.", FloorDamage = 0.8 },
		{ Id = "SwapScrap", Name = "Bent Nails and Hoops", Tier = 2, Kind = "Swap", Cost = { Fish = 2 }, Gives = { Scrap = 1 },
			Blurb = "She is hungry. Two cooked fish buy a handful of scrap iron." },
		-- tier 3 (needs the lampwright)
		{ Id = "Tank", Name = "Riveted Tank", Tier = 3, Kind = "Crew", Cost = { Scrap = 6, Ore = 3 },
			Blurb = "Tobias rivets a second chamber onto the lamp's tank. It holds a quarter more fuel.", MaxFuel = 25 },
		{ Id = "Wraps", Name = "Iron Knuckles", Tier = 3, Kind = "Personal", Cost = { Ore = 2, Scrap = 1 },
			Blurb = "Rough iron across the fist. Punches hit half again as hard.", Punch = 1.5 },
		{ Id = "Flask", Name = "Bitter Tonic", Tier = 3, Kind = "Personal", Cost = { Fish = 3, Oil = 1 },
			Blurb = "Tastes of kelp and regret. You catch your breath a third faster.", Stamina = 1.35 },
		-- tier 4
		{ Id = "Wick", Name = "Crystal Wick", Tier = 4, Kind = "Crew", Cost = { Crystal = 2, Oil = 3 },
			Blurb = "A wick threaded with cave crystal burns slow and white. The lamp uses 15% less fuel.", Drain = 0.85 },
		{ Id = "Greatcoat", Name = "Keeper's Greatcoat", Tier = 4, Kind = "Personal", Cost = { Ore = 3, Scrap = 4, Fish = 2 },
			Blurb = "The old keeper's coat, patched with leather. +25 health.", Health = 25 },
		-- tier 5 (needs the tempered lens)
		{ Id = "Charge", Name = "Lumen Charge", Tier = 5, Kind = "Crew", Cost = { Crystal = 4, Ore = 4 },
			Blurb = "Crystal dust in the burner. The beam burns creatures 30% harder.", Beam = 1.3 },
		{ Id = "SwapWhale", Name = "Whale Oil", Tier = 5, Kind = "Swap", Cost = { Crystal = 2, Fish = 4 }, Gives = { WhaleOil = 1 },
			Blurb = "The last cask she has. One measure fills more than half the lamp." },
	},
}

---------------------------------------------------------------------------
-- The quest (QuestService): "The Lampwright". Maren's brother Tobias, the last man who knows
-- how the lamp works, went into the Scar for crystal and never came back. The crew has to
-- find him, dig him out and bring him home: until they do, the trader's better stock stays
-- locked, and from storm BurnerFailsAtStorm the cracked burner wastes fuel.
-- Then he asks for crystal from the grotto to temper the lens.
---------------------------------------------------------------------------
Config.Quest = {
	Name = "The Lampwright",
	BurnerFailsAtStorm = 5, -- from this storm on, an unrepaired burner drains fuel faster
	BurnerDrain = 1.5,
	CrystalsNeeded = 3,
	TemperedRadius = 8, -- studs added to the light's safe circle once the lens is tempered
	Brass = { Rescued = 60, Tempered = 90 }, -- paid to everyone in the crew
	Stages = { -- shown in the tracker (QuestController)
		"Speak to the trader camped by the lighthouse door.",
		"Find the Scar, the ravine in the eastern hills.",
		"Go down into the Scar and search the cave.",
		"Someone is knocking behind the rockfall. Clear it.",
		"Tobias is too weak to walk. Give him a cooked fish.",
		"Tobias has gone ahead. Meet him at the trader's camp.",
		"Bring Tobias crystals from the grotto under the Scar.",
		"The light is whole. Keep it burning.",
	},
	Camp = Vector3.new(30, 13, 196), -- the trader's camp (markers point here)
	Alcove = Vector3.new(300, -11, 270), -- where Tobias is trapped
	Grotto = Vector3.new(311, -26, 324), -- the crystal grotto
	ScarMouth = Vector3.new(430, 11, 214), -- stage 2 ends within ScarRadius of here
	ScarRadius = 34,
	Collapse = Vector3.new(326, -12, 273), -- stage 3 ends within CollapseRadius of here
	CollapseRadius = 17,
}

---------------------------------------------------------------------------
-- Jobs (JobService, JournalController): side quests, so a run is about more than lasting the
-- night. They belong to the whole crew, several run at once, and each pays Brass to everyone
-- plus something into storage. A job appears with storm `From` (and `Needs` a quest flag if
-- set). Goal types:
--   Store <Kind>   put that much into the crew's storage      Kill / Repair / Craft / Trade
--   Catch          fish caught        Forage  food picked      Mine <Kind>  ore or crystal mined
--   Landmark       places found (Landmarks below)              Survive      storms lived through
--   Bottle         letters in bottles found on the shore       Beacon       signal fires lit (1 oil each)
-- The bottles, signal fires and the job board are built by tools/BuildJobs.luau (Map.Jobs).
---------------------------------------------------------------------------
Config.Jobs = {
	List = {
		{ Id = "DryWood", Name = "Dry Wood", Giver = "Maren", From = 1, Goal = { Type = "Store", Kind = "Wood", Count = 15 },
			Text = "Put 15 wood into the crew's storage.", Brass = 25, Storage = { Oil = 2 },
			Done = "That will see the stove through. Here: oil. You'll want it more than I do." },
		{ Id = "SomethingHot", Name = "Something Hot", Giver = "Maren", From = 1, Goal = { Type = "Store", Kind = "Fish", Count = 4 },
			Text = "Catch fish, cook them, and store 4 cooked fish.", Brass = 25, Storage = { Scrap = 2 },
			Done = "Hot food. I'd forgotten. Take these hoops, they're good iron." },
		{ Id = "KnowYourIsland", Name = "Know Your Island", Giver = "Maren", From = 1, Goal = { Type = "Landmark", Count = 4 },
			Text = "Find 4 places on the island: the wreck, the old dock, the tide pools, the Scar, the western point.", Brass = 30,
			Done = "Now you know where to run. And where not to." },
		{ Id = "Letters", Name = "Letters from the Sea", Giver = "Maren", From = 1, Goal = { Type = "Bottle", Count = 6 },
			Text = "Bottles wash up on the beaches. Find all 6 and read what the last keeper wrote.", Brass = 60,
			Done = "So that is what happened to him. Keep them. Somebody should." },
		{ Id = "ThinTheFog", Name = "Thin the Fog", Giver = "Maren", From = 2, Goal = { Type = "Kill", Count = 8 },
			Text = "Kill 8 of the things that come with the storm.", Brass = 35, Storage = { Scrap = 3 },
			Done = "Eight fewer at the door tonight." },
		{ Id = "ShoredUp", Name = "Shored Up", Giver = "Maren", From = 2, Goal = { Type = "Repair", Count = 6 },
			Text = "Make 6 repairs to the tower.", Brass = 30, Storage = { Wood = 4 },
			Done = "She'll stand another night. Timber, for the next one." },
		{ Id = "SignalFires", Name = "The Old Signal Fires", Giver = "Maren", From = 3, Goal = { Type = "Beacon", Count = 3 },
			Text = "Three signal fires stand on the far hills. Light each one (1 oil each).", Brass = 70, Storage = { Oil = 3 },
			Done = "I can see all three from here. If anyone is still out on that water, now they have somewhere to aim." },
		{ Id = "GoodTools", Name = "Good Tools", Giver = "Maren", From = 3, Goal = { Type = "Craft", Count = 2 },
			Text = "Craft 2 things at the workbench in the lighthouse.", Brass = 30,
			Done = "Better. You were fighting the sea with driftwood." },
		{ Id = "Forager", Name = "Live off the Land", Giver = "Maren", From = 4, Goal = { Type = "Forage", Count = 10 },
			Text = "Find and eat 10 wild foods around the island: berries, apples, carrots, mushrooms, pumpkins.", Brass = 35, Storage = { Fish = 2 },
			Done = "Now you know what's safe to eat. Half of staying alive out here is that." },
		{ Id = "IronForTobias", Name = "Iron for the Lampwright", Giver = "Tobias", From = 4, Needs = "Rescued", Goal = { Type = "Mine", Kind = "Ore", Count = 6 },
			Text = "Mine 6 iron ore in the Scar.", Brass = 40, Storage = { Scrap = 4 },
			Done = "Good ore. I'll have rivets out of this by morning." },
		{ Id = "Regular", Name = "A Regular Customer", Giver = "Maren", From = 5, Goal = { Type = "Trade", Count = 4 },
			Text = "Trade with Maren 4 times (swaps don't count).", Brass = 30, Storage = { Oil = 2 },
			Done = "You keep me in business. On this rock that is no small thing." },
		{ Id = "ProperCull", Name = "A Proper Cull", Giver = "Tobias", From = 6, Needs = "Rescued", Goal = { Type = "Kill", Count = 25 },
			Text = "Kill 25 creatures.", Brass = 80, Storage = { Oil = 4 },
			Done = "Twenty-five. They'll remember this light." },
		{ Id = "HoldTheNight", Name = "Hold the Night", Giver = "Tobias", From = 6, Needs = "Rescued", Goal = { Type = "Survive", Count = 5 },
			Text = "Live through 5 more storms.", Brass = 100, Storage = { Scrap = 4, Wood = 6 },
			Done = "Five nights. My father never managed five without losing the flame once." },
	},
	Landmarks = {
		{ Id = "Wreck", Name = "the Wreck", At = Vector3.new(-367, 7, -229), Radius = 48 },
		{ Id = "OldDock", Name = "the Old Dock", At = Vector3.new(-50, 4, -464), Radius = 46 },
		{ Id = "TidePools", Name = "the Tide Pools", At = Vector3.new(568, 10, 90), Radius = 52 },
		{ Id = "Scar", Name = "the Scar", At = Vector3.new(430, 11, 214), Radius = 36 },
		{ Id = "WestPoint", Name = "the Western Point", At = Vector3.new(-618, 4, 190), Radius = 48 },
	},
	-- the last keeper's letters, in the order the bottles are found
	Letters = {
		"First night of the fog. It came in against the wind. I have never seen weather do that. I lit her early.",
		"They do not like the lamp. I watched one stop at the edge of the light like a dog at a doorway. It waited there until dawn.",
		"The supply boat did not come. I think it tried. There is a new wreck on the west beach and I do not look at it.",
		"My son wants to go down into the Scar for crystal. He says the old lens was cut from it. I told him no. He is as stubborn as his sister.",
		"Something tall walks the shore now when the fog is thickest. It does not hurry. I do not think it needs to.",
		"If you are reading this, the light is yours. Keep her fed. Do not let her go out, not once. I did, once.",
	},
	TrackerLines = 3, -- how many open jobs the on-screen tracker lists
}

---------------------------------------------------------------------------
-- The ending (EndingService, EndingController). Living through every storm plays a short film
-- and one of three endings, decided by what the crew did on the way:
--   Dawn    Tobias home, the lens tempered and all three signal fires burning: a ship comes
--   Kept    Tobias home, but the lens or the fires were left: nobody comes, you stay as keepers
--   Alone   Tobias never found: the light is kept, by people who do not know how long it will last
-- Each line is shown over one shot of the film. `Hint` tells the crew what another ending needs.
---------------------------------------------------------------------------
Config.Ending = {
	Seconds = 52, -- how long the "Won" phase lasts (the film is ~44 s, then the last card holds)
	ShotSeconds = 9, -- each of the four shots
	ShipFrom = Vector3.new(-760, 0, -1080), -- the relief ship comes in from the north-west...
	ShipTo = Vector3.new(-104, 0, -566), -- ...and heaves to off the old dock
	Sounds = {
		Horn = "rbxassetid://102757941388192",
		Theme = "rbxassetid://136717711892147",
	},
	Order = { "Alone", "Kept", "Dawn" },
	Endings = {
		Dawn = {
			Name = "The Long Dawn",
			Lines = {
				"The last storm broke against the light, and did not rise again.",
				"On the far hills the signal fires were still burning. Out past the fog, somebody saw them.",
				"Tobias stayed with the lamp. He said it had only ever needed someone who would not let it go out.",
				"You went home. Behind you, the light kept turning.",
			},
		},
		Kept = {
			Name = "The Light Kept",
			Lines = {
				"The last storm broke against the light, and did not rise again.",
				"The fog went out with the tide. The sea was empty in every direction.",
				"No boat came. Nobody out there knew there was anyone left to come for.",
				"So you stayed, and Tobias taught you the lamp. There are worse things to be than keepers.",
			},
			Hint = "Temper the lens and light all three signal fires, and someone may see you.",
		},
		Alone = {
			Name = "Alone with the Light",
			Lines = {
				"The last storm broke against the light, and did not rise again.",
				"The fog went out with the tide. The sea was empty in every direction.",
				"Maren still watches the hills to the east. Whatever went into the Scar never came back out.",
				"You kept the light burning. Nobody was left who could tell you how long it would last.",
			},
			Hint = "The man who knows the lamp is still down in the Scar.",
		},
	},
}

---------------------------------------------------------------------------
-- The Harbor Store (ShopService, ShopController, the kiosk in Lobby.Life.Shop).
-- Passes are bought once and kept; Products can be bought again and again.
-- Id is the game pass / developer product id from the Creator Dashboard. While it is 0 the
-- item shows as "Soon" to players (in Studio the Buy button pretend-buys it, for testing).
-- Price is only what the card shows before Roblox answers with the real price.
---------------------------------------------------------------------------
Config.Shop = {
	PackBonus = 10, -- Bigger Pack: extra backpack slots
	VipChestMultiplier = 2, -- VIP Keeper: the daily chest pays this many times as much
	Stocked = { Wood = 12, Oil = 4, Fish = 4 }, -- Well-Stocked Boat: in storage at the start of a run
	Passes = {
		{ Key = "DoubleBrass", Id = 0, Price = 249, Name = "Double Brass", Icon = "Brass", Text = "Earn twice the Brass from everything, forever." },
		{ Key = "StockedBoat", Id = 0, Price = 299, Name = "Well-Stocked Boat", Icon = "Wood", Text = "Your crew starts every run with 12 wood, 4 oil and 4 fish in storage." },
		{ Key = "BiggerPack", Id = 0, Price = 149, Name = "Bigger Pack", Icon = "Backpack", Text = "Carry 10 more in your backpack on every run." },
		{ Key = "VIP", Id = 0, Price = 199, Name = "VIP Keeper", Icon = "LampFlame", Text = "A gold glow at your feet, and the daily chest pays double." },
	},
	Products = {
		{ Key = "Brass500", Id = 0, Price = 49, Name = "Purse of Brass", Icon = "Brass", Text = "500 Brass for the Locker.", Brass = 500 },
		{ Key = "Brass2500", Id = 0, Price = 199, Name = "Chest of Brass", Icon = "Brass", Text = "2,500 Brass for the Locker.", Brass = 2500 },
		{ Key = "Fireworks", Id = 0, Price = 19, Name = "Fireworks", Icon = "LampFlame", Text = "Set off a volley over your head. Everyone sees it." },
		{ Key = "Foghorn", Id = 0, Price = 9, Name = "Foghorn", Icon = "WhaleOil", Text = "Sound the ship's horn at everyone nearby." },
	},
}

---------------------------------------------------------------------------
-- The first night (FirstNightService): what happens in a run's first five minutes, so a new
-- player has a reason to see the second storm. Storm 1 only.
--   1  WatcherAt seconds into the first calm (the intro takes about the first 40), a tall
--      figure stands at the tree line. Walk at it (or wait) and it is gone, and where it
--      stood there is a bottle with the last keeper's first letter.
--   2  BlackoutAt seconds into the first storm the lamp gutters, and it is standing just
--      outside the light.
--   3  At dawn Maren asks whether you saw it, and sends you to her (the quest).
---------------------------------------------------------------------------
Config.FirstNight = {
	WatcherAt = 78,
	WatcherSeconds = 40, -- how long it waits to be found
	VanishDistance = 26, -- it does not let anyone closer than this
	Ring = { 56, 72 }, -- how far from the tower it stands (studs)
	BlackoutAt = 20,
	BlackoutSeconds = 2.4,
	Sting = "rbxassetid://71717589973951",
}

---------------------------------------------------------------------------
-- The collection (CollectionService): what a keeper has done across every run, saved for good.
-- Endings seen, the most letters read in one run, and every side job ever finished. Each
-- milestone pays Brass once; the Locker has a title for finishing each of the three.
---------------------------------------------------------------------------
Config.Collection = {
	NewEnding = 200, -- the first time you see each ending
	AllEndings = 1000,
	AllLetters = 300, -- the first time you read all six in one run
	NewJob = 15, -- the first time you finish each side job
	AllJobs = 500,
}

-- Friend referrals (ReferralService). The Invite button's invite carries the sender's id.
-- When an invited player who has never survived a storm survives their first, they get
-- Friend Brass and the inviter gets Inviter Brass (next time they load in), plus a milestone
-- bounty at each count below. Playing a run with a Roblox friend pays FriendBonus extra Brass.
Config.Referral = {
	Inviter = 150,
	Friend = 75,
	FriendBonus = 0.2,
	Milestones = { { 1, 100 }, { 3, 300 }, { 5, 600 }, { 10, 1500 } },
	Store = "Referrals_v1",
}

-- Rejoin (RejoinService): a crew's server is remembered for this long after you drop out of it
Config.Rejoin = { Seconds = 1800, RefreshSeconds = 240 }

-- The Scar and its cave (tools/BuildRavine.luau carves it, tools/BuildCampAndCave.luau dresses it).
-- Ore and crystal nodes are models in Map.Cave.Nodes with a "Node" attribute.
Config.Cave = {
	MineSeconds = { Ore = 1.4, Crystal = 2.2 }, -- hold time
	-- anywhere inside this box and under the sky-line counts as "in the cave" (it gets dark)
	DarkMin = Vector3.new(286, -40, 240),
	DarkMax = Vector3.new(371, 1, 346),
	LanternRange = { 24, 44 }, -- your lantern: plain, and with the Bullseye lens
	LanternBrightness = { 1.3, 1.9 },
}

---------------------------------------------------------------------------
-- Players and progress
---------------------------------------------------------------------------
Config.Player = {
	CalmRespawnSeconds = 5,
}

Config.Progress = {
	XPPerStorm = 10,
	XPPerLevel = 100,
	DataStoreName = "PlayerData_v1", -- Version 2 adds Brass, RunsWon, Owned, Title, Lantern, DailyDay
	AutosaveSeconds = 120,
	-- Create the badges on the Creator Hub, then paste their IDs here (0 = off)
	Badges = {
		Storm10 = 0,
		Storm20 = 0,
	},
}

---------------------------------------------------------------------------
-- The core loop (KeeperService): play -> earn Brass -> upgrade/unlock at the Keeper's Locker
-- in the harbor -> flex it (titles over your head, a lantern on your belt) -> repeat.
-- Brass and everything bought with it is saved (DataService) and paid out the moment it's
-- earned, so quitting mid-run never loses it.
---------------------------------------------------------------------------
Config.Keeper = {
	Earn = {
		NightBase = 15, -- surviving a storm: NightBase + NightPerStorm * storm number
		NightPerStorm = 2,
		Kill = 4, -- each creature your harpoon finishes
		Repair = 1, -- each repair swing that fixes something (RepairCapPerRun at most)
		RepairCapPerRun = 40,
		Craft = 5, -- each thing crafted at the crafting table
		Trade = 3, -- each trade with Maren (swaps don't count)
		RunWon = 250, -- keeping the light burning through every storm
		DailyBonus = 50, -- the first storm you survive each day (UTC)
	},
	-- Permanent upgrades; Costs[i] buys tier i
	Perks = {
		{ Id = "ThickCoat", Name = "Thick Oilskin Coat", Costs = { 150, 400, 900 }, PerTier = 15,
			Blurb = "+15 max health per tier. Take a Hollow's swipe and keep going." },
		{ Id = "DeepPockets", Name = "Deep Pockets", Costs = { 120, 350, 800 }, PerTier = 3,
			Blurb = "+3 backpack space per tier. Fewer trips to the storage chest." },
		{ Id = "HeadStart", Name = "Ship's Stores", Costs = { 200, 600 }, PerTier = 1,
			Blurb = "Each run, bring 2 wood and 1 scrap per tier into the crew's storage." },
		{ Id = "OldSalt", Name = "Old Salt", Costs = { 300, 800, 1600 }, PerTier = 10,
			Blurb = "+10% Brass from everything per tier." },
		{ Id = "OilReserve", Name = "Oil Reserve", Costs = { 250, 700, 1500 }, PerTier = 1,
			Blurb = "Each run, bring 1 tin of lamp oil per tier into the crew's storage." },
	},
	-- A lantern that hangs from your belt and glows: everyone sees it in the dark
	Lanterns = {
		{ Id = "Warm", Name = "Ship's Lantern", Cost = 100, Color = Color3.fromRGB(255, 176, 96), Blurb = "A plain brass lantern with a warm flame." },
		{ Id = "SeaGlass", Name = "Sea-Glass Lantern", Cost = 450, Color = Color3.fromRGB(96, 255, 214), Blurb = "Green glass from a wreck. Glows like shallow water." },
		{ Id = "Violet", Name = "Storm-Violet Lantern", Cost = 1000, Color = Color3.fromRGB(186, 110, 255), Blurb = "Burns the colour of lightning in a storm cloud." },
		{ Id = "Ember", Name = "Ember Lantern", Cost = 250, Color = Color3.fromRGB(255, 96, 64), Blurb = "A low red flame, like the last coal in the stove." },
		{ Id = "Frost", Name = "Frost Lantern", Cost = 700, Color = Color3.fromRGB(170, 220, 255), Blurb = "Pale and cold. It looks like moonlight on ice." },
		{ Id = "Abyss", Name = "Deepwater Lantern", Cost = 1800, Color = Color3.fromRGB(40, 150, 190), Sparkle = true, Blurb = "The blue of the sea a long way down, and something glitters in it." },
		{ Id = "Gilded", Name = "Gilded Keeper's Lantern", Cost = 2500, Color = Color3.fromRGB(255, 222, 120), Sparkle = true, Blurb = "Solid gold, and it throws sparks. Only real keepers carry one." },
	},
	-- Codes (the Codes button): each pays Brass once per player. Upper-case; players can type any case.
	Codes = {
		LIGHTHOUSE = 100,
		KEEPTHELIGHT = 75,
		STORMCHASER = 50,
	},
	-- In-world leaderboards in the harbor (LeaderboardService): saved stat -> board title
	Boards = {
		{ Stat = "BestStorm", Title = "FURTHEST STORM", Suffix = "" },
		{ Stat = "BrassEarned", Title = "BRASS EARNED", Suffix = "" },
		{ Stat = "RunsWon", Title = "LIGHTS KEPT", Suffix = "" },
	},
	BoardRefreshSeconds = 60,
	-- Titles over your head. Some are bought; some can only be earned.
	Titles = {
		{ Id = "Castaway", Name = "Castaway", Color = Color3.fromRGB(210, 210, 210), Blurb = "Everyone starts somewhere." },
		{ Id = "Deckhand", Name = "Deckhand", Level = 3, Color = Color3.fromRGB(170, 220, 255), Blurb = "Reach Keeper level 3." },
		{ Id = "Lamplighter", Name = "Lamplighter", Cost = 150, Color = Color3.fromRGB(255, 200, 110), Blurb = "For the ones who keep the flame fed." },
		{ Id = "StormChaser", Name = "Storm Chaser", BestStorm = 10, Color = Color3.fromRGB(140, 200, 255), Blurb = "Survive to storm 10." },
		{ Id = "WaveBreaker", Name = "Wave Breaker", RunsWon = 1, Color = Color3.fromRGB(120, 255, 220), Blurb = "Keep the light burning through every storm." },
		{ Id = "Beachcomber", Name = "Beachcomber", Cost = 400, Color = Color3.fromRGB(226, 206, 160), Blurb = "Nothing washes up that you don't find first." },
		{ Id = "FogWalker", Name = "Fog Walker", Cost = 900, Color = Color3.fromRGB(176, 190, 204), Blurb = "You go out when the others come in." },
		{ Id = "Lampwright", Name = "Lampwright", Cost = 1600, Color = Color3.fromRGB(255, 176, 96), Blurb = "You know the lamp like Tobias does." },
		{ Id = "Faithful", Name = "The Faithful", Stat = "StreakBest", Need = 7, Color = Color3.fromRGB(255, 214, 150), Blurb = "Open the daily chest seven days running." },
		{ Id = "Archivist", Name = "Archivist", Stat = "ColLetters", Need = 6, Color = Color3.fromRGB(200, 226, 210), Blurb = "Read all six of the last keeper's letters in one run." },
		{ Id = "OddJobber", Name = "Jack of All Trades", Stat = "ColJobs", Need = 13, Color = Color3.fromRGB(150, 220, 160), Blurb = "Finish every one of the side jobs at least once." },
		{ Id = "EveryDawn", Name = "Seen Every Dawn", Stat = "ColEndings", Need = 3, Color = Color3.fromRGB(255, 190, 220), Blurb = "See all three endings." },
		{ Id = "Recruiter", Name = "Harbor Recruiter", Stat = "Recruits", Need = 5, Color = Color3.fromRGB(150, 200, 255), Blurb = "Bring five friends who each survive a storm." },
		{ Id = "Keeper", Name = "Keeper of the Light", Cost = 3000, Color = Color3.fromRGB(255, 226, 130), Blurb = "The rarest title on the coast." },
	},
}

---------------------------------------------------------------------------
-- Look of each phase (client FogController)
---------------------------------------------------------------------------
Config.PhaseLook = {
	-- A cold, overcast afternoon: long shadows, grey haze off the sea. Nothing here should look
	-- like a toy: the brighter it is, the less the dark frightens.
	Calm = {
		ClockTime = 15.6,
		Brightness = 2.4,
		Exposure = 0,
		Ambient = Color3.fromRGB(104, 104, 98),
		FogDensity = 0.3,
		FogHaze = 1.4,
		FogColor = Color3.fromRGB(170, 182, 192),
	},
	Warning = {
		ClockTime = 17.2,
		Brightness = 1.2,
		Ambient = Color3.fromRGB(84, 88, 98),
		FogDensity = 0.46,
		FogHaze = 2.6,
		FogColor = Color3.fromRGB(128, 134, 146),
	},
	Storm = {
		ClockTime = 18.2,
		Brightness = 0.6,
		Ambient = Color3.fromRGB(62, 68, 84), -- dark, but you can still read the ground at your feet
		FogDensity = 0.6,
		FogHaze = 5.5,
		FogColor = Color3.fromRGB(62, 70, 86),
	},
	Dawn = {
		ClockTime = 7.1,
		Brightness = 1.9,
		Exposure = 0.1,
		Ambient = Color3.fromRGB(112, 100, 94),
		FogDensity = 0.34,
		FogHaze = 1.8,
		FogColor = Color3.fromRGB(206, 178, 158),
	},
	Won = { -- the first clear sunrise: low gold light, the fog gone
		ClockTime = 7.3,
		Brightness = 2.6,
		Exposure = 0.2,
		Ambient = Color3.fromRGB(128, 112, 100),
		FogDensity = 0.1,
		FogHaze = 0,
		FogColor = Color3.fromRGB(236, 206, 172),
	},
	Lost = {
		ClockTime = 19.4,
		Brightness = 0.2,
		Ambient = Color3.fromRGB(18, 18, 26),
		FogDensity = 0.8,
		FogHaze = 8,
		FogColor = Color3.fromRGB(40, 44, 54),
	},
	-- under the island (FogController.SetCave): no sky light at all, only what you carry
	Cave = {
		Ambient = Color3.fromRGB(5, 6, 8),
		FogDensity = 0.18,
		FogHaze = 0,
		FogColor = Color3.fromRGB(8, 9, 12),
	},
}

Config.LookTweenSeconds = { -- long, eased changes so the sky rolls in and clears
	Calm = 10,
	Warning = 14,
	Storm = 10,
	Dawn = 9,
	Won = 6,
	Lost = 3,
}

-- The 30 storm types each have their own look (StormTypes.Look), painted for the old, brighter
-- island. FogController pulls them toward the realistic palette with these: the storm keeps
-- its colour and its moment, but the night stays a night.
Config.StormLookGrounding = {
	Brightness = 0.74,
	AmbientValue = 0.66,
	AmbientSaturation = 0.62,
	FogSaturation = 0.7,
	FogValue = 0.82,
	Blessed = 0.5, -- blessed storms keep half of their original brightness boost
}

-- UI art (ForgeGUI pieces cut out by tools/forge_cutout.py, see assets/ui). Slice rects are
-- in image pixels: left, top, right, bottom of the stretchable middle.
Config.UI = {
	Panel = "rbxassetid://116537048370739",
	PanelSlice = { 80, 55, 944, 175 },
	PanelHeight = 222,
	Bar = "rbxassetid://70671316398304",
	BarSlice = { 130, 75, 894, 155 },
	BarHeight = 229,
	BarInset = { 106, 60, 106, 57 },
	Porthole = "rbxassetid://116033756945071",
	PortholeHole = { 0.4874, 0.4954, 0.3341 }, -- opening centre x, y and radius (fractions of width)
	Close = "rbxassetid://106544436890645",
	Scroll = "rbxassetid://120339115701712",
	Title = "rbxassetid://71480370745486",
	-- second ForgeGUI batch (assets/ui2)
	Button = "rbxassetid://137062335151305",
	ButtonHover = "rbxassetid://108726786216249",
	ButtonPressed = "rbxassetid://106200185023492",
	ButtonSlice = { 70, 60, 349, 155 }, -- of a 419 x 215 image
	RoundButton = "rbxassetid://122642978503847",
	KeyCap = "rbxassetid://129982340998297",
	PillButton = "rbxassetid://86858655445993",
	Banner = "rbxassetid://96068142357961",
	BannerWarning = "rbxassetid://126540455069885",
	BannerGood = "rbxassetid://82075596620027",
	BannerSlice = { 100, 40, 924, 91 }, -- of a 1024 x 131 image
	EmblemVictory = "rbxassetid://94087578494116",
	EmblemDefeat = "rbxassetid://74640245521908",
	-- flat item icons (assets/ui4, drawn by assets/ui4/make.py)
	Items = {
		Wood = "rbxassetid://125708938086394",
		Scrap = "rbxassetid://77007040651656",
		Oil = "rbxassetid://101406889896894",
		Fish = "rbxassetid://123631959693405", -- cooked (what storage holds)
		RawFish = "rbxassetid://83000863005076",
		CookedFish = "rbxassetid://123631959693405",
		Backpack = "rbxassetid://109686615435865",
		WhaleOil = "rbxassetid://95600587886937",
		LampFlame = "rbxassetid://137729564200898",
		Ore = "rbxassetid://130231124964877",
		Crystal = "rbxassetid://87773546459461",
		Brass = "rbxassetid://97702000820431",
	},
	Tiers = {
		Blessed = "rbxassetid://96520154830014",
		Mild = "rbxassetid://75373980603425",
		Moderate = "rbxassetid://91513044684346",
		Severe = "rbxassetid://114326433558046",
		Catastrophic = "rbxassetid://117050525729384",
	},
}

---------------------------------------------------------------------------
-- The harbor lobby (public servers). Boats take parties of 1-4 to their own game.
---------------------------------------------------------------------------
-- Hit feel: what the attacker feels on screen when a punch or harpoon lands (HitFeelController).
-- Sounds are made by assets/sfx/synth.py. An empty id means that sound is skipped.
Config.HitFeel = {
	Sounds = {
		Punch = "rbxassetid://96700475412033",
		Harpoon = "rbxassetid://130682457262620",
		Kill = "rbxassetid://91238871466493",
	},
	-- per weapon: hit-stop seconds, camera kick (degrees), shake trauma, FOV punch, pad rumble
	Punch = { Stop = 0.05, Kick = 1.6, Trauma = 0.35, Fov = 2.5, Rumble = 0.45 },
	Harpoon = { Stop = 0.07, Kick = 2.6, Trauma = 0.5, Fov = 4, Rumble = 0.7 },
	Kill = { Stop = 0.12, Kick = 3.5, Trauma = 0.8, Fov = 7, Rumble = 1 },
}

Config.Lobby = {
	Center = Vector3.new(3200, 0, 0), -- Workspace.Lobby is built here (tools/BuildLobby.luau)
	PartySize = 4, -- most sailors a party (boat) can have; the leader picks 1-4
	FullCountdown = 5, -- seconds from the party filling up until the boat casts off
	CastOffSeconds = 4, -- the boat rows out this long before the teleport
	ReturnDelay = 6, -- game servers: seconds after the end screen before everyone goes home
	-- the tips that turn over under the harbor's title (LobbyHud)
	Tips = {
		"Step onto an empty boat to start a party (1-4 sailors), or join one with room",
		"Keep the lamp fed. If the light goes out, the run is over",
		"Letters wash up in bottles on the beaches. Six of them tell the last keeper's story",
		"Three signal fires stand on the far hills. Light them all and someone may see",
		"Maren's brother went into the Scar for crystal. Her better stock stays locked until he's home",
		"Brass buys titles and lanterns in the Locker, and it's yours to keep between runs",
		"The first storm you survive each day pays a daily tide bonus",
	},
	TipSeconds = 7,
	-- things to do in the harbor (tools/BuildLobbyLife.luau, HarborService, LobbyLife)
	DailyChest = 40, -- Brass, once a day (UTC): day 1 of the streak
	-- the daily chest pays more each day in a row, then starts over. Miss a day and it is day 1 again.
	Streak = { 40, 50, 60, 75, 90, 110, 300 },
	SecretChest = 150, -- Brass, once ever: the chest hidden on the north headland
	TelescopeSeconds = 7,
	-- townsfolk who walk about the harbor (LobbyFolk). Nodes are harbor-space x, z; they walk
	-- the edges between them and stop a while at each.
	Walkers = {
		Count = 7,
		Speed = 4.6, -- studs a second
		Pause = { 2, 8 }, -- seconds stood at a node
		Nodes = {
			DockHead = { 113, 2 }, Bend = { 126, -14 }, DockMid = { 58, 1.5 }, DockEnd = { -12, -1.5 },
			Store = { 119, -34 }, Market = { 117, -84 }, MarketFar = { 116, -110 }, Lookout = { 110, -126 },
			Fire = { 128, 16 }, North = { 112, 52 }, Pots = { 110, 82 },
			Path = { 150, 6 }, Hut = { 184, 8 },
		},
		Edges = {
			{ "DockHead", "DockMid" }, { "DockMid", "DockEnd" }, { "DockHead", "Bend" }, { "Bend", "Store" }, { "Store", "Market" },
			{ "Market", "MarketFar" }, { "MarketFar", "Lookout" }, { "DockHead", "Fire" }, { "Fire", "North" },
			{ "North", "Pots" }, { "DockHead", "Path" }, { "Path", "Hut" }, { "Fire", "Path" },
		},
	},
	-- knots of townsfolk stood talking (LobbyFolk). One of them tells a story, the rest listen,
	-- and every so often the whole lot of them fall about laughing.
	Gossip = {
		Groups = { -- harbor-space x, z; how many; how wide the ring
			{ At = { 140, -5 }, Count = 4, Radius = 2.7 },
			{ At = { 126, 66 }, Count = 3, Radius = 2.3 },
		},
		Chat = { 5, 11 }, -- seconds of talk between laughs
		Laugh = { 2.6, 3.6 }, -- seconds a laugh lasts
		Sounds = { 9114683409, 9119236754 }, -- Roblox's licensed library (Pro Sound Effects)
		Volume = 0.35,
		HearFrom = 60, -- studs
	},
	Greet = 11, -- studs: anyone standing about turns to look at you, and may lift a hand
	Folk = { -- who you can talk to; each press of the prompt says the next line
		OldSalt = {
			Name = "Old Salt",
			Lines = {
				"Twenty storms. That's what it takes. I counted eleven before I stopped counting.",
				"The fog doesn't like the light. Keep the lamp fed and it keeps its distance.",
				"Don't all stand in the tower. Somebody has to bring the wood in.",
				"They say there's a chest up on the north rocks. I'm too old to go and look.",
			},
		},
		Harbormaster = {
			Name = "Harbormaster",
			Lines = {
				"Boats leave when the crew's aboard. Step on an empty one and pick your number.",
				"Those boards? Best storm, lights kept, brass earned. Get your name up there.",
				"The steamer in the bay is the supply run. She won't go near the island in fog.",
			},
		},
		Fishmonger = {
			Name = "Fishmonger",
			Lines = {
				"Fresh this morning. Out there you'll have to catch your own, and cook it.",
				"Raw fish will keep you standing. Cooked fish will keep you fighting.",
			},
		},
		Chandler = {
			Name = "Chandler",
			Lines = {
				"Lamp oil. Out on the island it's worth more than brass.",
				"There are three old signal fires on the hills out there. One tin of oil lights one.",
			},
		},
		Netmender = {
			Name = "Net Mender",
			Lines = {
				"My brother kept that light once. He wrote letters and threw them in the sea.",
				"If you find a bottle on the beach out there, read it. Somebody should.",
			},
		},
	},
}

return Config
