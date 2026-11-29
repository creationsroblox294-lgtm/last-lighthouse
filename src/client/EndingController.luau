--!strict
-- EndingController: the film that plays when the crew lives through the last storm.
-- EndingService picks the ending (Config.Ending) and sends its id and the run's numbers.
-- Four shots, one line of the epilogue over each, then the ending's name and what the crew did:
--   1 the tower from the sea        2 the old dock, looking out (the relief ship, if it comes)
--   3 the camp under the tower (or the Scar, if Tobias was never found)
--   4 the lamp against the sunrise, and the last card
-- The HUD is put away and the camera taken for the length of it; both come back when the
-- "Won" phase ends (or by themselves after a debug showing).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local SharedState = require(Shared:WaitForChild("SharedState"))
local UISkin = require(script.Parent:WaitForChild("UISkin"))
local Typography = require(script.Parent:WaitForChild("Typography"))
local FogController = require(script.Parent:WaitForChild("FogController"))

local EndingController = {}

local player = Players.LocalPlayer
local E = Config.Ending
local playing = false

local function controls(enabled: boolean)
	local scripts = player:FindFirstChild("PlayerScripts")
	local moduleScript = scripts and scripts:FindFirstChild("PlayerModule")
	if moduleScript then
		pcall(function()
			local c = (require(moduleScript :: any) :: any):GetControls()
			if enabled then
				c:Enable()
			else
				c:Disable()
			end
		end)
	end
end

local function text(parent: Instance, face: Font, px: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.FontFace = face
	l.TextSize = px
	l.TextColor3 = color
	l.TextWrapped = true
	l.TextTransparency = 1
	l.Text = ""
	l.ZIndex = 5
	l.Parent = parent
	return l
end

local function fade(obj: Instance, seconds: number, props: { [string]: any })
	TweenService:Create(obj, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), props):Play()
end

local function play(id: string, stats: { [string]: number })
	local ending = (E.Endings :: any)[id]
	if playing or not ending then
		return
	end
	playing = true
	local camera = Workspace.CurrentCamera
	local playerGui = player:WaitForChild("PlayerGui")
	local storm = SharedState.get("Storm")
	local realWin = storm:GetAttribute("Phase") == "Won"

	---------------------------------------------------------------------------
	-- screen
	---------------------------------------------------------------------------
	local gui = Instance.new("ScreenGui")
	gui.Name = "EndingGui"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	local black = Instance.new("Frame")
	black.BackgroundColor3 = Color3.new(0, 0, 0)
	black.BorderSizePixel = 0
	black.Size = UDim2.fromScale(1, 1)
	black.BackgroundTransparency = 1
	black.ZIndex = 3
	black.Parent = gui
	local bars: { Frame } = {}
	for i = 1, 2 do
		local bar = Instance.new("Frame")
		bar.BackgroundColor3 = Color3.new(0, 0, 0)
		bar.BorderSizePixel = 0
		bar.AnchorPoint = Vector2.new(0, if i == 1 then 0 else 1)
		bar.Position = UDim2.fromScale(0, if i == 1 then 0 else 1)
		bar.Size = UDim2.fromScale(1, 0)
		bar.ZIndex = 4
		bar.Parent = gui
		bars[i] = bar
	end
	local scale = Instance.new("UIScale")
	local caption = text(gui, Typography.Heading, 24, UISkin.Text)
	caption.AnchorPoint = Vector2.new(0.5, 1)
	caption.Position = UDim2.new(0.5, 0, 0.87, 0)
	caption.Size = UDim2.new(0, 860, 0, 80)
	caption.TextYAlignment = Enum.TextYAlignment.Bottom
	caption.TextStrokeColor3 = Color3.new(0, 0, 0)
	caption.TextStrokeTransparency = 1
	scale.Parent = caption

	-- the last card
	local card = Instance.new("Frame")
	card.BackgroundTransparency = 1
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.47)
	card.Size = UDim2.fromOffset(900, 360)
	card.ZIndex = 5
	card.Parent = gui
	local cardScale = Instance.new("UIScale")
	cardScale.Parent = card
	local over = text(card, Typography.SemiBold, 14, UISkin.Brass)
	over.Size = UDim2.new(1, 0, 0, 18)
	over.Position = UDim2.fromOffset(0, 40)
	over.Text = "T H E   L A S T   L I G H T H O U S E"
	local name = text(card, Typography.Heading, 58, UISkin.Text)
	name.Size = UDim2.new(1, 0, 0, 70)
	name.Position = UDim2.fromOffset(0, 70)
	name.Text = ending.Name
	local rule = Instance.new("Frame")
	rule.BorderSizePixel = 0
	rule.BackgroundColor3 = UISkin.Brass
	rule.BackgroundTransparency = 1
	rule.AnchorPoint = Vector2.new(0.5, 0)
	rule.Position = UDim2.new(0.5, 0, 0, 158)
	rule.Size = UDim2.fromOffset(0, 1)
	rule.ZIndex = 5
	rule.Parent = card
	local STAT = {
		{ "STORMS", `{stats.Storms or Config.MaxStorms}` },
		{ "JOBS DONE", `{stats.Jobs or 0} / {stats.JobsTotal or 0}` },
		{ "LETTERS READ", `{stats.Letters or 0} / {stats.LettersTotal or 0}` },
		{ "SIGNAL FIRES", `{stats.Fires or 0} / {stats.FiresTotal or 0}` },
	}
	local statLabels: { TextLabel } = {}
	for i, st in STAT do
		local x = (i - 0.5) / #STAT
		local value = text(card, Typography.Heading, 30, UISkin.Text)
		value.AnchorPoint = Vector2.new(0.5, 0)
		value.Position = UDim2.new(x, 0, 0, 184)
		value.Size = UDim2.fromOffset(200, 36)
		value.Text = st[2]
		local key = text(card, Typography.SemiBold, 12, UISkin.Soft)
		key.AnchorPoint = Vector2.new(0.5, 0)
		key.Position = UDim2.new(x, 0, 0, 224)
		key.Size = UDim2.fromOffset(200, 16)
		key.Text = st[1]
		table.insert(statLabels, value)
		table.insert(statLabels, key)
	end
	local index = table.find(E.Order, id) or 1
	local foot = text(card, Typography.Body, 15, UISkin.Soft)
	foot.Size = UDim2.new(1, 0, 0, 44)
	foot.Position = UDim2.fromOffset(0, 276)
	foot.RichText = true
	foot.Text = `<font color="#c9a462">Ending {index} of {#E.Order}</font>` .. (if ending.Hint then `\n{ending.Hint}` else "\nThe best of them. Thank you for keeping the light.")

	local function fit()
		local v = camera.ViewportSize
		scale.Scale = math.clamp(math.min(v.X / 1100, v.Y / 620), 0.5, 1.3)
		cardScale.Scale = math.clamp(math.min(v.X / 1000, v.Y / 520), 0.4, 1.4)
	end
	fit()
	gui.Parent = playerGui

	---------------------------------------------------------------------------
	-- put the game away
	---------------------------------------------------------------------------
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
	end)
	local hidden: { ScreenGui } = {}
	local function hideHud()
		for _, g in playerGui:GetChildren() do
			if g:IsA("ScreenGui") and g ~= gui and g.Enabled then
				g.Enabled = false
				table.insert(hidden, g)
			end
		end
	end
	fade(black, 1.2, { BackgroundTransparency = 0 })
	task.wait(1.25)
	hideHud()
	controls(false)
	FogController.Force("Won")
	-- a warm grade over the whole film: first light after twenty nights of fog
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "EndingGrade"
	grade.TintColor = Color3.fromRGB(255, 226, 194)
	grade.Saturation = 0.1
	grade.Contrast = 0.08
	grade.Parent = Lighting
	local oldType, oldFov = camera.CameraType, camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	for _, bar in bars do
		bar.Size = UDim2.fromScale(1, 0.105)
	end

	local sounds: { Sound } = {}
	local function sound(soundId: string, volume: number): Sound?
		if soundId == "" then
			return nil
		end
		local s = Instance.new("Sound")
		s.SoundId = soundId
		s.Volume = volume
		s.Parent = SoundService
		s:Play()
		table.insert(sounds, s)
		return s
	end
	sound(E.Sounds.Theme, 0.7)

	-- the ship (only the best ending has one)
	local ship: Model? = nil
	if id == "Dawn" then
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local template = assets and assets:FindFirstChild("ReliefShip")
		if template and template:IsA("Model") then
			ship = template:Clone()
			;(ship :: Model).Parent = Workspace
		end
	end

	---------------------------------------------------------------------------
	-- shots
	---------------------------------------------------------------------------
	local lamp = Config.World.LampPosition
	local sun = Lighting:GetSunDirection()
	local toSun = Vector3.new(sun.X, 0, sun.Z)
	toSun = if toSun.Magnitude > 0.05 then toSun.Unit else Vector3.new(1, 0, 0)
	local dockEye = Vector3.new(-64, 10.5, -452)
	local shipDir = (E.ShipTo - E.ShipFrom).Unit
	type Shot = { from: Vector3, to: Vector3, lookFrom: Vector3, lookTo: Vector3, fov: number, followShip: boolean? }
	local shots: { Shot } = {
		{ from = Vector3.new(-190, 126, -44), to = Vector3.new(-150, 116, -2), lookFrom = lamp + Vector3.new(0, -8, 0), lookTo = lamp + Vector3.new(0, -4, 0), fov = 50 },
		{ from = dockEye, to = dockEye + Vector3.new(4, 0.6, -14), lookFrom = E.ShipTo + Vector3.new(-120, 14, -200), lookTo = E.ShipTo + Vector3.new(30, 12, -60), fov = 42, followShip = true },
		if id == "Alone"
			then { from = Vector3.new(492, 44, 164), to = Vector3.new(478, 38, 176), lookFrom = Vector3.new(430, 6, 214), lookTo = Vector3.new(430, 2, 214), fov = 48 }
			else { from = Vector3.new(66, 15, 228), to = Vector3.new(58, 17.5, 220), lookFrom = Vector3.new(-6, 48, 152), lookTo = Vector3.new(-8, 70, 150), fov = 55 },
		{ from = lamp - toSun * 200 + Vector3.new(0, 2, 0), to = lamp - toSun * 250 + Vector3.new(0, 10, 0), lookFrom = lamp + Vector3.new(0, 14, 0), lookTo = lamp + Vector3.new(0, 20, 0), fov = 38 },
	}
	local SHOT = E.ShotSeconds
	local total = SHOT * #shots
	local started = os.clock()
	local shotIndex = 0
	local cardShown = false

	local function showLine(line: string)
		caption.Text = line
		caption.MaxVisibleGraphemes = 0
		caption.TextTransparency = 0
		caption.TextStrokeTransparency = 0.6
		TweenService:Create(caption, TweenInfo.new(math.clamp(#line * 0.028, 1, 3.2), Enum.EasingStyle.Linear), { MaxVisibleGraphemes = #line }):Play()
		task.delay(SHOT - 2.4, function()
			if caption.Text == line then
				fade(caption, 0.8, { TextTransparency = 1, TextStrokeTransparency = 1 })
			end
		end)
	end

	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local now = os.clock() - started
		fit()
		local i = math.clamp(math.floor(now / SHOT) + 1, 1, #shots)
		local a = math.clamp((now - (i - 1) * SHOT) / SHOT, 0, 1)
		if now >= total then
			a = math.min(1 + (now - total) / SHOT * 0.2, 1.3) -- keep drifting under the last card
		end
		if i ~= shotIndex then
			shotIndex = i
			black.BackgroundTransparency = 0
			fade(black, 1.4, { BackgroundTransparency = 1 })
			local line = ending.Lines[i]
			if line then
				task.delay(1.1, showLine, line)
			end
			if i == 2 and ship then
				task.delay(1.5, sound, E.Sounds.Horn, 0.9)
			end
		end
		-- dip to black just before each cut
		local left = SHOT - (now - (i - 1) * SHOT)
		if now < total - 0.01 and i < #shots and left < 0.6 then
			black.BackgroundTransparency = math.clamp(left / 0.6, 0, 1)
		end
		-- the ship: far out during the first shot, hove to by the last
		local shipAt: Vector3? = nil
		if ship then
			local t = math.clamp(now / (total - 2), 0, 1)
			local eased = 1 - (1 - t) ^ 2.2
			local p = E.ShipFrom:Lerp(E.ShipTo, 0.12 + 0.88 * eased)
			local bob = math.sin(now * 0.9) * 0.35
			local roll = math.sin(now * 0.7) * math.rad(1.6)
			shipAt = p
			-- the model's bow points down its -X
			ship:PivotTo(CFrame.lookAt(p + Vector3.new(0, bob, 0), p + shipDir) * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.Angles(roll, 0, 0))
		end
		local shot = shots[i]
		local e = a * a * (3 - 2 * a)
		if a > 1 then
			e = a
		end
		local eye = shot.from:Lerp(shot.to, e)
		local look = shot.lookFrom:Lerp(shot.lookTo, e)
		if shot.followShip and shipAt then
			look = shipAt + Vector3.new(0, 12, 0)
		end
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = shot.fov - 3 * math.min(e, 1)
		camera.CFrame = CFrame.lookAt(eye, look)
		-- the last card
		if now >= total - 2.2 and not cardShown then
			cardShown = true
			fade(black, 2.5, { BackgroundTransparency = 0.45 })
			task.delay(1.2, function()
				fade(over, 1.5, { TextTransparency = 0 })
				fade(name, 2, { TextTransparency = 0 })
				TweenService:Create(rule, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(420, 1), BackgroundTransparency = 0.3 }):Play()
				task.wait(1.6)
				for _, l in statLabels do
					fade(l, 1.2, { TextTransparency = 0 })
				end
				task.wait(1.2)
				fade(foot, 1.4, { TextTransparency = 0 })
			end)
		end
	end)

	-- stay until the run moves on (a debug showing ends by itself)
	local deadline = started + total + (if realWin then E.Seconds else 18)
	while os.clock() < deadline do
		task.wait(0.25)
		if realWin and storm:GetAttribute("Phase") ~= "Won" then
			break
		end
	end
	fade(black, 1, { BackgroundTransparency = 0 })
	for _, s in sounds do
		fade(s, 1, { Volume = 0 })
	end
	task.wait(1.05)
	connection:Disconnect()
	if ship then
		ship:Destroy()
	end
	for _, s in sounds do
		s:Destroy()
	end
	FogController.Force(nil)
	grade:Destroy()
	camera.FieldOfView = oldFov
	camera.CameraType = if oldType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else oldType
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
	for _, g in hidden do
		g.Enabled = true
	end
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, true)
	end)
	controls(true)
	for _, d in gui:GetDescendants() do
		if d:IsA("TextLabel") then
			d.Visible = false
		end
	end
	rule.Visible = false
	for _, bar in bars do
		bar.Visible = false
	end
	fade(black, 1.2, { BackgroundTransparency = 1 })
	task.wait(1.3)
	gui:Destroy()
	playing = false
end

function EndingController.Start()
	Remotes.event("Ending").OnClientEvent:Connect(function(id: string, stats: { [string]: number })
		task.spawn(play, id, if typeof(stats) == "table" then stats else {})
	end)
end

return EndingController
