--!strict
-- FogController: blends the sky, light and fog to match the storm phase.
-- Runs on each client, so the server sends nothing per frame.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local StormState = require(Shared:WaitForChild("StormState"))
local StormTypes = require(Shared:WaitForChild("StormTypes"))

local FogController = {}

local activeTweens: { Tween } = {}
local held = false -- the intro cutscene drives the look while it plays
local inCave = false -- under the island: no sky light (SetCave)
local ENV_DIFFUSE, ENV_SPECULAR = 0.4, 0.6 -- sky light on the surface (tools/RealismPass.luau)

local function getAtmosphere(): Atmosphere
	local existing = Lighting:FindFirstChildOfClass("Atmosphere")
	if existing then
		return existing
	end
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Parent = Lighting
	return atmosphere
end

local forced: string? = nil
local function apply(phase: string, instant: boolean, overrideSeconds: number?)
	local look = (Config.PhaseLook :: any)[phase]
	if phase == "Storm" then
		local id = StormState.get():GetAttribute("StormType")
		local storm = StormTypes.Get(if typeof(id) == "string" then id else nil)
		local custom = storm.Look
		if custom then
			-- ground the stylised storm look in the realistic palette (Config.StormLookGrounding)
			local g = Config.StormLookGrounding
			local keep = if storm.Tier == "Blessed" then g.Blessed else 0
			local function mix(scale: number): number
				return scale + (1 - scale) * keep
			end
			local ah, as, av = custom.Ambient:ToHSV()
			local fh, fs, fv = custom.FogColor:ToHSV()
			look = {
				ClockTime = custom.ClockTime,
				Brightness = custom.Brightness * mix(g.Brightness),
				Exposure = custom.Exposure,
				Ambient = Color3.fromHSV(ah, as * mix(g.AmbientSaturation), av * mix(g.AmbientValue)),
				FogDensity = custom.FogDensity,
				FogHaze = custom.FogHaze,
				FogColor = Color3.fromHSV(fh, fs * mix(g.FogSaturation), fv * mix(g.FogValue)),
			}
		end
	end
	if not look or held then
		return
	end
	if inCave then
		-- the sky's clock keeps running above; down here only the dark and the fog change
		local c = Config.PhaseLook.Cave
		look = {
			ClockTime = look.ClockTime,
			Brightness = look.Brightness,
			Exposure = look.Exposure,
			Ambient = c.Ambient,
			FogDensity = c.FogDensity,
			FogHaze = c.FogHaze,
			FogColor = c.FogColor,
		}
	end

	for _, tween in activeTweens do
		tween:Cancel()
	end
	table.clear(activeTweens)

	local seconds = if instant then 0 else (overrideSeconds or (Config.LookTweenSeconds :: any)[phase] or 5)
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

	-- The clock only ever runs forwards: at dawn it rolls on through the rest of the night to
	-- sunrise (tweening it backwards would flash through midday).
	local jumpClock = instant
	if jumpClock then
		Lighting.ClockTime = look.ClockTime
	else
		local from = Lighting.ClockTime
		local to = look.ClockTime
		if to < from then
			to += 24
		end
		local clock = Instance.new("NumberValue")
		clock.Value = from
		clock.Changed:Connect(function(v)
			Lighting.ClockTime = v % 24
		end)
		local clockTween = TweenService:Create(clock, info, { Value = to })
		clockTween.Completed:Once(function()
			clock:Destroy()
		end)
		table.insert(activeTweens, clockTween)
		clockTween:Play()
	end

	local lightingGoal: { [string]: any } = {
		Brightness = look.Brightness,
		Ambient = look.Ambient,
		OutdoorAmbient = look.Ambient,
		ExposureCompensation = look.Exposure or 0,
		EnvironmentDiffuseScale = if inCave then 0 else ENV_DIFFUSE,
		EnvironmentSpecularScale = if inCave then 0 else ENV_SPECULAR,
	}

	local atmosphereGoal: { [string]: any } = {
		Density = look.FogDensity,
		Haze = look.FogHaze,
		Color = look.FogColor,
		Decay = look.FogColor,
	}

	local lightingTween = TweenService:Create(Lighting, info, lightingGoal)
	local atmosphereTween = TweenService:Create(getAtmosphere(), info, atmosphereGoal)
	table.insert(activeTweens, lightingTween)
	table.insert(activeTweens, atmosphereTween)
	lightingTween:Play()
	atmosphereTween:Play()
end

local function current(): string
	if forced then
		return forced
	end
	local phase = StormState.get():GetAttribute("Phase")
	return if typeof(phase) == "string" then phase else "Calm"
end

-- Force(phase) shows that phase's look whatever the storm is doing (the ending film);
-- Force(nil) goes back to the real one.
function FogController.Force(phase: string?)
	forced = phase
	apply(current(), false, 3)
end

-- Hold(true) stops the phase look from changing anything; Hold(false) snaps back to it.
function FogController.Hold(on: boolean)
	held = on
	if on then
		for _, tween in activeTweens do
			tween:Cancel()
		end
		table.clear(activeTweens)
	else
		apply(current(), true)
	end
end

-- Going underground (QuestController calls this as you cross into the cave and back out)
function FogController.SetCave(on: boolean)
	if on == inCave then
		return
	end
	inCave = on
	apply(current(), false, 1.6)
end

function FogController.InCave(): boolean
	return inCave
end

function FogController.Start()
	local state = StormState.get()
	apply(current(), true)
	state:GetAttributeChangedSignal("Phase"):Connect(function()
		apply(current(), false)
	end)
end

return FogController
