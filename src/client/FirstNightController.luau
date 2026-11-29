--!strict
-- FirstNightController: what the first night's scares look and sound like (FirstNightService).
--   Sting     a low swell, and the edges of the screen close in for a moment
--   Blackout  the lamp gutters: the world goes dark and cold for a breath, then comes back

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local FirstNightController = {}
local F = Config.FirstNight

local function sting()
	local s = Instance.new("Sound")
	s.SoundId = F.Sting
	s.Volume = 0.9
	s.Parent = SoundService
	s:Play()
	task.delay(7, function()
		s:Destroy()
	end)
end

function FirstNightController.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "FirstNightGui"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2
	-- four soft bars make a vignette
	local bars: { Frame } = {}
	for i, spec in {
		{ UDim2.fromScale(1, 0.3), UDim2.fromScale(0, 0), 90 },
		{ UDim2.fromScale(1, 0.3), UDim2.fromScale(0, 0.7), 270 },
		{ UDim2.fromScale(0.25, 1), UDim2.fromScale(0, 0), 0 },
		{ UDim2.fromScale(0.25, 1), UDim2.fromScale(0.75, 0), 180 },
	} :: { any } do
		local f = Instance.new("Frame")
		f.BackgroundColor3 = Color3.new(0, 0, 0)
		f.BorderSizePixel = 0
		f.Size = spec[1]
		f.Position = spec[2]
		f.BackgroundTransparency = 1
		f.Parent = gui
		local g = Instance.new("UIGradient")
		g.Rotation = spec[3]
		g.Transparency = NumberSequence.new(0, 1)
		g.Parent = f
		bars[i] = f
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local function vignette(strength: number, hold: number)
		for _, f in bars do
			TweenService:Create(f, TweenInfo.new(0.6, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 - strength }):Play()
		end
		task.delay(hold, function()
			for _, f in bars do
				TweenService:Create(f, TweenInfo.new(1.6, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 }):Play()
			end
		end)
	end

	Remotes.event("FirstNight").OnClientEvent:Connect(function(kind: string)
		if kind == "Sting" then
			sting()
			vignette(0.75, 2.6)
		elseif kind == "Blackout" then
			sting()
			vignette(0.9, F.BlackoutSeconds)
			local cc = Instance.new("ColorCorrectionEffect")
			cc.Name = "FirstNightBlackout"
			cc.Parent = Lighting
			TweenService:Create(cc, TweenInfo.new(0.25), { Brightness = -0.55, Saturation = -0.7, TintColor = Color3.fromRGB(170, 190, 220) }):Play()
			task.delay(F.BlackoutSeconds, function()
				local back = TweenService:Create(cc, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) })
				back:Play()
				back.Completed:Wait()
				cc:Destroy()
			end)
		end
	end)
end

return FirstNightController
