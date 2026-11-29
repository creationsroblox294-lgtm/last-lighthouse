--!strict
-- LobbyHud: the harbor's screen, around the PLAY button (LobbyController owns that and the
-- party panels). The pieces players know from other lobbies:
--   * your card (top left): face, name, title, Keeper level, best storm, lights kept, and
--     whether today's tide bonus is still waiting
--   * the boat list (top right): every boat, who leads it, how full it is, and a button to
--     join or take it without walking down the dock
--   * tips that turn over under the title, and how many keepers are in the harbor
-- LobbyHud.Start returns a function that takes it all down again.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local UISkin = require(script.Parent:WaitForChild("UISkin"))
local Typography = require(script.Parent:WaitForChild("Typography"))

local LobbyHud = {}

local player = Players.LocalPlayer
local TOP = 58 -- under Roblox's own bar (the lobby gui ignores the inset)

local function text(parent: Instance, pos: UDim2, size: UDim2, face: Font, px: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.FontFace = face
	l.TextSize = px
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.Text = ""
	l.ZIndex = 3
	l.Parent = parent
	return l
end

local function panel(gui: ScreenGui, name: string, anchor: Vector2, pos: UDim2, size: UDim2): (Frame, UIScale)
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = anchor
	f.Position = pos
	f.Size = size
	f.Parent = gui
	UISkin.panel(f)
	local scale = Instance.new("UIScale")
	scale.Parent = f
	return f, scale
end

local function num(inst: Instance, key: string): number
	local v = inst:GetAttribute(key)
	return if typeof(v) == "number" then v else 0
end

function LobbyHud.Start(gui: ScreenGui, hint: TextLabel, play: GuiObject, boatFolder: Instance): () -> ()
	local connections: { RBXScriptConnection } = {}
	local alive = true
	local scales: { UIScale } = {}

	---------------------------------------------------------------------------
	-- Your card
	---------------------------------------------------------------------------
	local card, cardScale = panel(gui, "PlayerCard", Vector2.new(0, 0), UDim2.fromOffset(12, TOP), UDim2.fromOffset(312, 132))
	table.insert(scales, cardScale)
	local face = Instance.new("ImageLabel")
	face.BackgroundColor3 = UISkin.Raise
	face.BorderSizePixel = 0
	face.Position = UDim2.fromOffset(14, 14)
	face.Size = UDim2.fromOffset(58, 58)
	face.ZIndex = 3
	face.Parent = card
	local faceCorner = Instance.new("UICorner")
	faceCorner.CornerRadius = UDim.new(1, 0)
	faceCorner.Parent = face
	local faceStroke = Instance.new("UIStroke")
	faceStroke.Color = UISkin.Brass
	faceStroke.Transparency = 0.35
	faceStroke.Thickness = 1.5
	faceStroke.Parent = face
	task.spawn(function()
		local ok, image = pcall(function()
			return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
		end)
		if ok and alive then
			face.Image = image
		end
	end)
	local nameLabel = text(card, UDim2.fromOffset(86, 14), UDim2.new(1, -100, 0, 22), Typography.Bold, 18, UISkin.Text)
	nameLabel.Text = player.DisplayName
	local titleLabel = text(card, UDim2.fromOffset(86, 36), UDim2.new(1, -100, 0, 16), Typography.SemiBold, 13, UISkin.Brass)
	-- three small numbers
	local stats: { [string]: TextLabel } = {}
	for i, key in { "LEVEL", "BEST STORM", "LIGHTS KEPT" } do
		local x = 86 + (i - 1) * 74
		local value = text(card, UDim2.fromOffset(x, 54), UDim2.fromOffset(70, 18), Typography.Bold, 15, UISkin.Text)
		local caption = text(card, UDim2.fromOffset(x, 70), UDim2.fromOffset(74, 12), Typography.SemiBold, 9, UISkin.Soft)
		caption.Text = key
		stats[key] = value
	end
	UISkin.rule(card, UDim2.new(0, 14, 0, 84), UDim2.new(1, -28, 0, 1)).ZIndex = 3
	-- the daily chest's seven days
	local streakLabel = text(card, UDim2.fromOffset(16, 92), UDim2.fromOffset(120, 14), Typography.SemiBold, 9, UISkin.Soft)
	streakLabel.Text = "DAILY CHEST"
	local streakInfo = text(card, UDim2.new(1, -136, 0, 90), UDim2.fromOffset(122, 16), Typography.SemiBold, 11, UISkin.Text)
	streakInfo.TextXAlignment = Enum.TextXAlignment.Right
	local pips: { Frame } = {}
	for i = 1, #Config.Lobby.Streak do
		local pip = Instance.new("Frame")
		pip.BorderSizePixel = 0
		pip.Position = UDim2.fromOffset(84 + (i - 1) * 13, 95)
		pip.Size = UDim2.fromOffset(if i == #Config.Lobby.Streak then 11 else 9, 9)
		pip.ZIndex = 3
		pip.Parent = card
		local pipCorner = Instance.new("UICorner")
		pipCorner.CornerRadius = UDim.new(1, 0)
		pipCorner.Parent = pip
		pips[i] = pip
	end
	-- the collection
	local collection = text(card, UDim2.fromOffset(16, 110), UDim2.new(1, -32, 0, 14), Typography.SemiBold, 10, UISkin.Soft)
	collection.RichText = true

	local function refreshCard()
		local id = player:GetAttribute("Title")
		local shown, color = "Castaway", UISkin.Brass
		for _, t in Config.Keeper.Titles :: { any } do
			if t.Id == id then
				shown, color = t.Name, t.Color
			end
		end
		titleLabel.Text = shown
		titleLabel.TextColor3 = color
		stats["LEVEL"].Text = tostring(math.max(1, num(player, "KeeperLevel")))
		stats["BEST STORM"].Text = tostring(num(player, "BestStorm"))
		stats["LIGHTS KEPT"].Text = tostring(num(player, "RunsWon"))
		-- streak: days already banked are brass, today's is green until it is opened
		local day = math.clamp(num(player, "ChestStreak"), 1, #pips)
		local open = player:GetAttribute("DailyChestOpen") == true
		for i, pip in pips do
			local done = i < day or (i == day and not open)
			pip.BackgroundColor3 = if done then UISkin.Brass elseif i == day then UISkin.Good else Color3.fromRGB(70, 74, 84)
		end
		local pay = Config.Lobby.Streak[day] or 0
		streakInfo.Text = if open then `Day {day}: {pay} Brass` else `Day {day} opened`
		streakInfo.TextColor3 = if open then UISkin.Good else UISkin.Soft
		local gold = "#c9a462"
		collection.Text = `ENDINGS <font color="{gold}">{num(player, "ColEndings")}/{#Config.Ending.Order}</font>   LETTERS <font color="{gold}">{num(player, "ColLetters")}/{#Config.Jobs.Letters}</font>   JOBS <font color="{gold}">{num(player, "ColJobs")}/{#Config.Jobs.List}</font>   RECRUITS <font color="{gold}">{num(player, "Recruits")}</font>`
	end
	table.insert(connections, player.AttributeChanged:Connect(refreshCard))
	refreshCard()

	---------------------------------------------------------------------------
	-- The boat list
	---------------------------------------------------------------------------
	local boats: { Model } = {}
	for _, m in boatFolder:GetChildren() do
		if m:IsA("Model") then
			table.insert(boats, m)
		end
	end
	table.sort(boats, function(a, b)
		return num(a, "Number") < num(b, "Number")
	end)
	local ROW = 32
	local list, listScale = panel(gui, "BoatList", Vector2.new(1, 0), UDim2.new(1, -12, 0, TOP), UDim2.fromOffset(248, 44 + ROW * #boats + 8))
	table.insert(scales, listScale)
	local listHead = text(list, UDim2.fromOffset(14, 10), UDim2.fromOffset(120, 16), Typography.SemiBold, 12, UISkin.Brass)
	listHead.Text = "BOATS"
	local online = text(list, UDim2.new(1, -174, 0, 10), UDim2.fromOffset(160, 16), Typography.SemiBold, 11, UISkin.Soft)
	online.TextXAlignment = Enum.TextXAlignment.Right
	UISkin.rule(list, UDim2.new(0, 14, 0, 34), UDim2.new(1, -28, 0, 1)).ZIndex = 3
	type Row = { model: Model, lamp: Frame, name: TextLabel, status: TextLabel, button: TextButton, back: Frame }
	local rows: { Row } = {}
	for i, m in boats do
		local y = 40 + (i - 1) * ROW
		local back = Instance.new("Frame")
		back.BorderSizePixel = 0
		back.BackgroundColor3 = UISkin.Brass
		back.BackgroundTransparency = 1
		back.Position = UDim2.fromOffset(8, y + 2)
		back.Size = UDim2.new(1, -16, 0, ROW - 4)
		back.ZIndex = 2
		back.Parent = list
		local backCorner = Instance.new("UICorner")
		backCorner.CornerRadius = UDim.new(0, 5)
		backCorner.Parent = back
		local lamp = Instance.new("Frame")
		lamp.BorderSizePixel = 0
		lamp.Position = UDim2.fromOffset(16, y + ROW / 2 - 4)
		lamp.Size = UDim2.fromOffset(8, 8)
		lamp.ZIndex = 3
		lamp.Parent = list
		local lampCorner = Instance.new("UICorner")
		lampCorner.CornerRadius = UDim.new(1, 0)
		lampCorner.Parent = lamp
		local name = text(list, UDim2.fromOffset(34, y), UDim2.fromOffset(60, ROW), Typography.Bold, 13, UISkin.Text)
		name.Text = `Boat {num(m, "Number")}`
		local status = text(list, UDim2.fromOffset(92, y), UDim2.new(1, -168, 0, ROW), Typography.Body, 12, UISkin.Soft)
		local button = Instance.new("TextButton")
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.Position = UDim2.new(1, -14, 0, y + ROW / 2)
		button.Size = UDim2.fromOffset(56, 24)
		button.FontFace = Typography.SemiBold
		button.TextSize = 13
		button.Text = "Join"
		button.ZIndex = 4
		button.Parent = list
		UISkin.button(button)
		table.insert(connections, button.Activated:Connect(function()
			Remotes.event("JoinBoat"):FireServer(m.Name)
		end))
		rows[i] = { model = m, lamp = lamp, name = name, status = status, button = button, back = back }
	end

	local function refreshBoats()
		local mine = player:GetAttribute("Boat")
		local now = Workspace:GetServerTimeNow()
		for _, row in rows do
			local m = row.model
			local count, cap = num(m, "Count"), num(m, "Capacity")
			local leader = m:GetAttribute("LeaderName")
			local leaves, cast = num(m, "LeavesAt"), num(m, "CastOffAt")
			local who = if typeof(leader) == "string" and leader ~= "" then leader else "Someone"
			local state: string
			local color = UISkin.Soft
			local action: string? = nil
			if cast > 0 then
				state, color = "Rowing out", UISkin.Bad
			elseif count == 0 then
				state, color, action = "Empty", UISkin.Good, "Take"
			elseif cap == 0 then
				state, color = `{who} is setting up`, UISkin.Brass
			elseif count >= cap then
				local left = math.max(0, math.ceil(leaves - now))
				state, color = if leaves > 0 then `Full, sailing in {left}s` else "Full", UISkin.Bad
			else
				state, color, action = `{who}  {count}/{cap}`, UISkin.Brass, "Join"
			end
			local aboard = mine == m.Name
			if aboard then
				state = "You" .. (if cap > 0 then `  {count}/{cap}` else "")
			end
			row.status.Text = state
			row.lamp.BackgroundColor3 = color
			row.back.BackgroundTransparency = if aboard then 0.86 else 1
			row.button.Visible = action ~= nil and mine == nil
			if action then
				row.button.Text = action
			end
		end
		local n = #Players:GetPlayers()
		online.Text = if n == 1 then "1 here" else `{n} here`
	end

	---------------------------------------------------------------------------
	-- PLAY: a slow pulse, so it reads as the thing to press, and the way back to a dropped crew
	---------------------------------------------------------------------------
	-- back to a crew you dropped out of (RejoinService sets the attribute)
	local rejoin = Instance.new("TextButton")
	rejoin.Name = "Rejoin"
	rejoin.AnchorPoint = Vector2.new(0.5, 1)
	rejoin.Position = UDim2.new(0.5, 0, 1, -128)
	rejoin.Size = UDim2.fromOffset(250, 40)
	rejoin.FontFace = Typography.Bold
	rejoin.TextSize = 16
	rejoin.Text = "Rejoin your crew"
	rejoin.Visible = false
	rejoin.ZIndex = 5
	rejoin.Parent = gui
	UISkin.button(rejoin)
	rejoin.TextColor3 = UISkin.Good
	table.insert(connections, rejoin.Activated:Connect(function()
		rejoin.Text = "Finding your crew..."
		Remotes.event("Rejoin"):FireServer()
		task.delay(8, function()
			if alive then
				rejoin.Text = "Rejoin your crew"
			end
		end)
	end))

	local stroke = play:FindFirstChildOfClass("UIStroke")
	local pulse: Tween? = nil
	if stroke then
		pulse = TweenService:Create(stroke, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Thickness = 4, Transparency = 0.1 })
		pulse:Play()
	end

	---------------------------------------------------------------------------
	-- Tips turn over in the hint line
	---------------------------------------------------------------------------
	local tips = Config.Lobby.Tips :: { string }
	task.spawn(function()
		local i = 1
		while alive do
			task.wait(Config.Lobby.TipSeconds)
			if not alive then
				break
			end
			i = i % #tips + 1
			TweenService:Create(hint, TweenInfo.new(0.35), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			task.wait(0.4)
			if not alive then
				break
			end
			hint.Text = tips[i]
			TweenService:Create(hint, TweenInfo.new(0.35), { TextTransparency = 0.05, TextStrokeTransparency = 0.4 }):Play()
		end
	end)

	---------------------------------------------------------------------------
	local acc = 1
	table.insert(connections, RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.2 then
			return
		end
		acc = 0
		local camera = Workspace.CurrentCamera
		local v = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		local s = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.55, 1.1)
		for _, scale in scales do
			scale.Scale = s
		end
		rejoin.Visible = play.Visible and player:GetAttribute("RejoinAvailable") == true
		refreshBoats()
	end))
	refreshBoats()

	return function()
		alive = false
		if pulse then
			pulse:Cancel()
		end
		for _, c in connections do
			c:Disconnect()
		end
	end
end

return LobbyHud
