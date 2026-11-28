--!strict
-- QuestController: the client side of "The Lampwright" (QuestService).
--   * the tracker under the storage panel: the quest's name, what to do now, progress
--   * a marker in the world on the place to go, with the distance
--   * dialogue: a quiet strip at the bottom of the screen that types each line out and moves
--     on by itself (click, tap, E or Enter to hurry it); it never takes control away
--   * the dark: tells FogController when you are under the island, so the sky's light goes
--     and only your lantern is left

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local SharedState = require(Shared:WaitForChild("SharedState"))
local UISkin = require(script.Parent:WaitForChild("UISkin"))
local Typography = require(script.Parent:WaitForChild("Typography"))
local FogController = require(script.Parent:WaitForChild("FogController"))

local QuestController = {}

local player = Players.LocalPlayer
local Q = Config.Quest

local function label(parent: Instance, pos: UDim2, size: UDim2, face: Font, px: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.FontFace = face
	l.TextSize = px
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Top
	l.TextWrapped = true
	l.Text = ""
	l.ZIndex = 3
	l.Parent = parent
	return l
end

function QuestController.Start()
	local quest = SharedState.get("Quest")
	local function n(key: string): number
		local v = quest:GetAttribute(key)
		return if typeof(v) == "number" then v else 0
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "QuestGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 3

	---------------------------------------------------------------------------
	-- Tracker
	---------------------------------------------------------------------------
	local tracker = Instance.new("Frame")
	tracker.Name = "Tracker"
	tracker.AnchorPoint = Vector2.new(1, 0)
	tracker.Position = UDim2.new(0.99, 0, 0.1, 6)
	tracker.Size = UDim2.fromOffset(292, 86)
	tracker.Parent = gui
	UISkin.panel(tracker)
	local trackerScale = Instance.new("UIScale")
	trackerScale.Parent = tracker
	local title = label(tracker, UDim2.fromOffset(14, 10), UDim2.new(1, -28, 0, 14), Typography.SemiBold, 12, UISkin.Brass)
	title.Text = string.upper(Q.Name)
	local objective = label(tracker, UDim2.fromOffset(14, 28), UDim2.new(1, -28, 0, 36), Typography.Body, 14, UISkin.Text)
	local progress = label(tracker, UDim2.fromOffset(14, 66), UDim2.new(1, -28, 0, 14), Typography.SemiBold, 12, UISkin.Soft)
	progress.RichText = true

	---------------------------------------------------------------------------
	-- World marker
	---------------------------------------------------------------------------
	local anchor = Instance.new("Attachment")
	anchor.Name = "QuestMarker"
	anchor.Parent = Workspace.Terrain
	local marker = Instance.new("BillboardGui")
	marker.Name = "QuestMarker"
	marker.AlwaysOnTop = true
	marker.LightInfluence = 0
	marker.Size = UDim2.fromOffset(120, 46)
	marker.Adornee = anchor
	marker.ResetOnSpawn = false
	local diamond = Instance.new("Frame")
	diamond.AnchorPoint = Vector2.new(0.5, 0)
	diamond.Position = UDim2.new(0.5, 0, 0, 4)
	diamond.Size = UDim2.fromOffset(13, 13)
	diamond.Rotation = 45
	diamond.BackgroundColor3 = UISkin.Brass
	diamond.BorderSizePixel = 0
	local ds = Instance.new("UIStroke")
	ds.Color = Color3.new(0, 0, 0)
	ds.Transparency = 0.5
	ds.Parent = diamond
	diamond.Parent = marker
	local dist = Instance.new("TextLabel")
	dist.BackgroundTransparency = 1
	dist.Position = UDim2.fromOffset(0, 24)
	dist.Size = UDim2.new(1, 0, 0, 16)
	dist.FontFace = Typography.SemiBold
	dist.TextSize = 13
	dist.TextColor3 = UISkin.Text
	dist.TextStrokeTransparency = 0.5
	dist.Parent = marker
	marker.Parent = player:WaitForChild("PlayerGui")

	---------------------------------------------------------------------------
	-- Dialogue strip
	---------------------------------------------------------------------------
	local strip = Instance.new("Frame")
	strip.Name = "Dialogue"
	strip.AnchorPoint = Vector2.new(0.5, 1)
	strip.Position = UDim2.new(0.5, 0, 1, -150)
	strip.Size = UDim2.fromOffset(640, 92)
	strip.Visible = false
	strip.Parent = gui
	UISkin.panel(strip)
	local stripScale = Instance.new("UIScale")
	stripScale.Parent = strip
	local speaker = label(strip, UDim2.fromOffset(20, 12), UDim2.new(1, -40, 0, 16), Typography.SemiBold, 13, UISkin.Brass)
	local words = label(strip, UDim2.fromOffset(20, 32), UDim2.new(1, -40, 0, 50), Typography.Body, 16, UISkin.Text)
	local more = label(strip, UDim2.new(1, -40, 1, -20), UDim2.fromOffset(24, 14), Typography.Bold, 13, UISkin.Soft)
	more.Text = ">"
	gui.Parent = player:WaitForChild("PlayerGui")

	local queue: { { speaker: string, line: string } } = {}
	local talking = false
	local hurry = false
	local function runDialogue()
		if talking then
			return
		end
		talking = true
		strip.Visible = true
		while #queue > 0 do
			local entry = table.remove(queue, 1) :: { speaker: string, line: string }
			speaker.Text = string.upper(entry.speaker)
			words.Text = entry.line
			words.MaxVisibleGraphemes = 0
			hurry = false
			local total = utf8.len(entry.line) or #entry.line
			local shown = 0
			while shown < total and not hurry do
				shown = math.min(total, shown + 2)
				words.MaxVisibleGraphemes = shown
				task.wait(0.03)
			end
			words.MaxVisibleGraphemes = -1
			hurry = false
			local untilTime = os.clock() + 1.8 + total * 0.045
			while os.clock() < untilTime and not hurry do
				task.wait(0.05)
			end
		end
		strip.Visible = false
		talking = false
	end
	Remotes.event("Dialogue").OnClientEvent:Connect(function(who: string, lines: { string })
		if typeof(who) ~= "string" or typeof(lines) ~= "table" then
			return
		end
		for _, line in lines do
			table.insert(queue, { speaker = who, line = line })
		end
		task.spawn(runDialogue)
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not talking then
			return
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.ButtonA or (input.KeyCode == Enum.KeyCode.E and not processed) then
			hurry = true
		end
	end)

	---------------------------------------------------------------------------
	local function target(stage: number): Vector3?
		if stage == 1 or stage == 6 then
			return Q.Camp
		elseif stage == 2 then
			return Q.ScarMouth
		elseif stage == 3 or stage == 4 then
			return Q.Collapse
		elseif stage == 5 then
			return Q.Alcove
		elseif stage == 7 then
			local carrying = player:GetAttribute("Pack_Crystal")
			local got = n("Crystals") + (if typeof(carrying) == "number" then carrying else 0)
			return if got >= Q.CrystalsNeeded then Q.Camp else Q.Grotto
		end
		return nil
	end

	local doneAt: number? = nil
	local function refresh()
		local stage = math.clamp(n("Stage"), 1, #Q.Stages)
		objective.Text = Q.Stages[stage]
		local extra = ""
		if stage == 4 then
			local total, left = n("Boulders"), n("BouldersLeft")
			extra = `Rocks cleared  {total - left} / {total}`
		elseif stage == 7 then
			local carrying = player:GetAttribute("Pack_Crystal")
			extra = `Crystals  {n("Crystals")} / {Q.CrystalsNeeded}` .. (if typeof(carrying) == "number" and carrying > 0 then `   (carrying {carrying})` else "")
		end
		if quest:GetAttribute("BurnerFailing") == true then
			extra = (if extra ~= "" then extra .. "   " else "") .. `<font color="#d66054">Burner cracked: fuel drains faster</font>`
		end
		progress.Text = extra
		if stage >= #Q.Stages then
			doneAt = doneAt or os.clock()
		else
			doneAt = nil
			tracker.Visible = true
		end
		-- a small pulse so a new objective is noticed
		title.TextColor3 = Color3.new(1, 1, 1)
		TweenService:Create(title, TweenInfo.new(1.2), { TextColor3 = UISkin.Brass }):Play()
	end
	quest.AttributeChanged:Connect(refresh)
	player:GetAttributeChangedSignal("Pack_Crystal"):Connect(refresh)
	refresh()

	local D = Config.Cave
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.2 then
			return
		end
		acc = 0
		local camera = Workspace.CurrentCamera
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if camera then
			local v = camera.ViewportSize
			local s = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.7, 1)
			trackerScale.Scale = s
			stripScale.Scale = math.min(s, (v.X - 24) / 640)
		end
		if doneAt and os.clock() - doneAt > 25 then
			tracker.Visible = false
		end
		if not (root and root:IsA("BasePart")) then
			marker.Enabled = false
			return
		end
		local p = root.Position
		-- under the island?
		local under = p.X > D.DarkMin.X and p.X < D.DarkMax.X and p.Y > D.DarkMin.Y and p.Y < D.DarkMax.Y and p.Z > D.DarkMin.Z and p.Z < D.DarkMax.Z
		FogController.SetCave(under)
		-- marker
		local goal = target(math.clamp(n("Stage"), 1, #Q.Stages))
		if goal and tracker.Visible then
			local d = (goal - p).Magnitude
			anchor.WorldPosition = goal + Vector3.new(0, 4, 0)
			marker.Enabled = d > 22
			dist.Text = `{math.floor(d / 3.57 + 0.5)} m` -- studs to metres, roughly
		else
			marker.Enabled = false
		end
	end)
end

return QuestController
