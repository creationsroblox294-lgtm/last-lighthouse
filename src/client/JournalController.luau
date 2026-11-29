--!strict
-- JournalController: the client side of the side quests (JobService).
--   * a small tracker under the quest tracker listing the open jobs and how far along they are
--   * the journal (J, the tracker itself, or the job board at the camp): the story so far,
--     every job with its reward, and the last keeper's letters found in bottles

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

local JournalController = {}

local player = Players.LocalPlayer
local J = Config.Jobs
local Q = Config.Quest
local ICONS = Config.UI.Items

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

local function goalWord(job: any): string
	local g = job.Goal
	if g.Type == "Store" then
		return "stored"
	elseif g.Type == "Landmark" then
		return "found"
	elseif g.Type == "Bottle" then
		return "letters"
	elseif g.Type == "Beacon" then
		return "lit"
	elseif g.Type == "Survive" then
		return "storms"
	end
	return ""
end

function JournalController.Start()
	local jobs = SharedState.get("Jobs")
	local quest = SharedState.get("Quest")
	local function n(cfg: Instance, key: string): number
		local v = cfg:GetAttribute(key)
		return if typeof(v) == "number" then v else 0
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "JournalGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 3

	---------------------------------------------------------------------------
	-- Tracker (under the quest tracker)
	---------------------------------------------------------------------------
	local ROW = 30
	local tracker = Instance.new("TextButton")
	tracker.Name = "Jobs"
	tracker.Text = ""
	tracker.AutoButtonColor = false
	tracker.AnchorPoint = Vector2.new(1, 0)
	tracker.Size = UDim2.fromOffset(292, 30 + ROW * J.TrackerLines)
	tracker.Parent = gui
	UISkin.panel(tracker)
	local trackerScale = Instance.new("UIScale")
	trackerScale.Parent = tracker
	local head = label(tracker, UDim2.fromOffset(14, 9), UDim2.new(1, -28, 0, 14), Typography.SemiBold, 12, UISkin.Brass)
	head.Text = "JOBS"
	local hint = label(tracker, UDim2.fromOffset(14, 9), UDim2.new(1, -28, 0, 14), Typography.SemiBold, 11, UISkin.Soft)
	hint.TextXAlignment = Enum.TextXAlignment.Right
	hint.Text = if UserInputService.KeyboardEnabled then "J  journal" else "tap for journal"
	local rows: { { name: TextLabel, count: TextLabel, fill: Frame, holder: Frame } } = {}
	for i = 1, J.TrackerLines do
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Position = UDim2.fromOffset(14, 28 + (i - 1) * ROW)
		holder.Size = UDim2.new(1, -28, 0, ROW)
		holder.Parent = tracker
		local name = label(holder, UDim2.fromOffset(0, 0), UDim2.new(1, -64, 0, 16), Typography.Body, 13, UISkin.Text)
		name.TextWrapped = false
		name.TextTruncate = Enum.TextTruncate.AtEnd
		local count = label(holder, UDim2.new(1, -64, 0, 0), UDim2.fromOffset(64, 16), Typography.SemiBold, 12, UISkin.Soft)
		count.TextXAlignment = Enum.TextXAlignment.Right
		local back = Instance.new("Frame")
		back.BorderSizePixel = 0
		back.BackgroundColor3 = Color3.fromRGB(255, 240, 214)
		back.BackgroundTransparency = 0.88
		back.Position = UDim2.fromOffset(0, 20)
		back.Size = UDim2.new(1, 0, 0, 2)
		back.ZIndex = 3
		back.Parent = holder
		local fill = Instance.new("Frame")
		fill.BorderSizePixel = 0
		fill.BackgroundColor3 = UISkin.Brass
		fill.Size = UDim2.fromScale(0, 1)
		fill.ZIndex = 4
		fill.Parent = back
		rows[i] = { name = name, count = count, fill = fill, holder = holder }
	end

	---------------------------------------------------------------------------
	-- Journal window
	---------------------------------------------------------------------------
	local shade = Instance.new("TextButton")
	shade.Name = "Shade"
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.45
	shade.BorderSizePixel = 0
	shade.Size = UDim2.fromScale(1, 1)
	shade.Visible = false
	shade.ZIndex = 10
	shade.Parent = gui

	local window = Instance.new("Frame")
	window.Name = "Journal"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(720, 500)
	window.ZIndex = 11
	window.Parent = shade
	UISkin.panel(window)
	local windowScale = Instance.new("UIScale")
	windowScale.Parent = window
	-- clicks on the window must not fall through to the shade (which closes it)
	local eat = Instance.new("TextButton")
	eat.Text = ""
	eat.AutoButtonColor = false
	eat.BackgroundTransparency = 1
	eat.Size = UDim2.fromScale(1, 1)
	eat.ZIndex = 1
	eat.Parent = window

	local wTitle = label(window, UDim2.fromOffset(24, 18), UDim2.new(1, -120, 0, 26), Typography.Heading, 22, UISkin.Text)
	wTitle.Text = "Keeper's Journal"
	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -18, 0, 16)
	close.Size = UDim2.fromOffset(30, 30)
	close.FontFace = Typography.SemiBold
	close.TextSize = 16
	close.Text = "X"
	close.ZIndex = 4
	close.Parent = window
	UISkin.button(close)

	local TABS = { "Jobs", "Story", "Letters" }
	local tabButtons: { [string]: TextButton } = {}
	local pages: { [string]: ScrollingFrame } = {}
	for i, name in TABS do
		local b = Instance.new("TextButton")
		b.Position = UDim2.fromOffset(24 + (i - 1) * 104, 58)
		b.Size = UDim2.fromOffset(96, 30)
		b.FontFace = Typography.SemiBold
		b.TextSize = 14
		b.Text = name
		b.ZIndex = 4
		b.Parent = window
		UISkin.button(b)
		tabButtons[name] = b
		local page = Instance.new("ScrollingFrame")
		page.Name = name
		page.BackgroundTransparency = 1
		page.BorderSizePixel = 0
		page.Position = UDim2.fromOffset(24, 104)
		page.Size = UDim2.new(1, -48, 1, -124)
		page.CanvasSize = UDim2.new()
		page.AutomaticCanvasSize = Enum.AutomaticSize.Y
		page.ScrollBarThickness = 4
		page.ScrollBarImageColor3 = UISkin.Brass
		page.ScrollBarImageTransparency = 0.4
		page.ScrollingDirection = Enum.ScrollingDirection.Y
		page.Visible = false
		page.ZIndex = 3
		page.Parent = window
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 8)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = page
		local pad = Instance.new("UIPadding")
		pad.PaddingRight = UDim.new(0, 10)
		pad.PaddingBottom = UDim.new(0, 6)
		pad.Parent = page
		pages[name] = page
	end
	UISkin.rule(window, UDim2.fromOffset(24, 96), UDim2.new(1, -48, 0, 1)).ZIndex = 3

	local current = "Jobs"
	local function showTab(name: string)
		current = name
		for tab, page in pages do
			page.Visible = tab == name
			tabButtons[tab].TextColor3 = if tab == name then UISkin.Brass else UISkin.Soft
		end
	end
	for name, b in tabButtons do
		b.Activated:Connect(function()
			showTab(name)
		end)
	end

	-- Jobs page: one card per job that has arrived, open ones first
	type Card = { frame: Frame, count: TextLabel, fill: Frame, state: TextLabel, name: TextLabel }
	local cards: { [string]: Card } = {}
	for index, job in J.List :: { any } do
		local card = Instance.new("Frame")
		card.Name = job.Id
		card.Size = UDim2.new(1, 0, 0, 92)
		card.LayoutOrder = index
		card.Visible = false
		card.Parent = pages.Jobs
		UISkin.card(card)
		local name = label(card, UDim2.fromOffset(14, 10), UDim2.new(1, -150, 0, 20), Typography.Bold, 16, UISkin.Text)
		name.Text = job.Name
		local state = label(card, UDim2.new(1, -134, 0, 12), UDim2.fromOffset(120, 16), Typography.SemiBold, 12, UISkin.Soft)
		state.TextXAlignment = Enum.TextXAlignment.Right
		local text = label(card, UDim2.fromOffset(14, 32), UDim2.new(1, -28, 0, 30), Typography.Body, 13, Color3.fromRGB(196, 194, 188))
		text.Text = `{job.Giver}: {job.Text}`
		-- reward chips
		local x = 14
		local function chip(icon: string, amount: number)
			local img = Instance.new("ImageLabel")
			img.BackgroundTransparency = 1
			img.Image = icon
			img.Position = UDim2.fromOffset(x, 64)
			img.Size = UDim2.fromOffset(20, 20)
			img.ZIndex = 3
			img.Parent = card
			local amt = label(card, UDim2.fromOffset(x + 25, 66), UDim2.fromOffset(40, 16), Typography.SemiBold, 13, UISkin.Text)
			amt.Text = tostring(amount)
			x += 25 + 14 + #tostring(amount) * 8
		end
		chip(ICONS.Brass, job.Brass)
		if job.Storage then
			for _, kind in Config.Resources.Kinds do
				if job.Storage[kind] then
					chip(ICONS[kind], job.Storage[kind])
				end
			end
		end
		local count = label(card, UDim2.new(1, -214, 0, 66), UDim2.fromOffset(200, 16), Typography.SemiBold, 12, UISkin.Text)
		count.TextXAlignment = Enum.TextXAlignment.Right
		local back = Instance.new("Frame")
		back.BorderSizePixel = 0
		back.BackgroundColor3 = Color3.fromRGB(255, 240, 214)
		back.BackgroundTransparency = 0.88
		back.Position = UDim2.new(0, 14, 1, -6)
		back.Size = UDim2.new(1, -28, 0, 2)
		back.ZIndex = 3
		back.Parent = card
		local fill = Instance.new("Frame")
		fill.BorderSizePixel = 0
		fill.BackgroundColor3 = UISkin.Brass
		fill.Size = UDim2.fromScale(0, 1)
		fill.ZIndex = 4
		fill.Parent = back
		cards[job.Id] = { frame = card, count = count, fill = fill, state = state, name = name }
	end
	local noJobs = label(pages.Jobs, UDim2.new(), UDim2.new(1, 0, 0, 40), Typography.Body, 14, UISkin.Soft)
	noJobs.LayoutOrder = 999
	noJobs.Text = "More jobs come in as the storms go by. Maren and Tobias will tell you."

	-- Story page
	local storyLines: { TextLabel } = {}
	local storyHead = label(pages.Story, UDim2.new(), UDim2.new(1, 0, 0, 24), Typography.Bold, 16, UISkin.Brass)
	storyHead.Text = Q.Name
	storyHead.LayoutOrder = 0
	for i, text in Q.Stages do
		local l = label(pages.Story, UDim2.new(), UDim2.new(1, 0, 0, 22), Typography.Body, 14, UISkin.Soft)
		l.LayoutOrder = i
		l.RichText = true
		l.AutomaticSize = Enum.AutomaticSize.Y
		l:SetAttribute("Line", text)
		storyLines[i] = l
	end

	-- Letters page
	local letterLines: { TextLabel } = {}
	for i, text in J.Letters do
		local holder = Instance.new("Frame")
		holder.Size = UDim2.new(1, 0, 0, 0)
		holder.AutomaticSize = Enum.AutomaticSize.Y
		holder.LayoutOrder = i
		holder.Parent = pages.Letters
		UISkin.card(holder)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 14)
		pad.PaddingRight = UDim.new(0, 14)
		pad.PaddingTop = UDim.new(0, 10)
		pad.PaddingBottom = UDim.new(0, 12)
		pad.Parent = holder
		local l = label(holder, UDim2.new(), UDim2.new(1, 0, 0, 20), Typography.Body, 14, UISkin.Text)
		l.AutomaticSize = Enum.AutomaticSize.Y
		l.RichText = true
		l:SetAttribute("Line", text)
		letterLines[i] = l
	end

	---------------------------------------------------------------------------
	local function refresh()
		-- jobs
		local open: { any } = {}
		local anyShown = false
		for index, job in J.List :: { any } do
			local st = n(jobs, job.Id .. "_State")
			local have = math.min(n(jobs, job.Id), job.Goal.Count)
			local card = cards[job.Id]
			card.frame.Visible = st > 0
			anyShown = anyShown or st > 0
			card.frame.LayoutOrder = if st == 2 then 100 + index else index
			card.frame.BackgroundTransparency = if st == 2 then 0.6 else 0.25
			card.name.TextColor3 = if st == 2 then UISkin.Soft else UISkin.Text
			card.state.Text = if st == 2 then "DONE" else ""
			card.state.TextColor3 = UISkin.Good
			card.count.Text = if st == 2 then "" else `{have} / {job.Goal.Count} {goalWord(job)}`
			card.fill.Size = UDim2.fromScale(have / job.Goal.Count, 1)
			card.fill.BackgroundColor3 = if st == 2 then UISkin.Good else UISkin.Brass
			if st == 1 then
				table.insert(open, job)
			end
		end
		noJobs.Visible = true
		noJobs.Text = if anyShown then "More jobs come in as the storms go by." else "No jobs yet. Maren will have some for you once the first calm comes."
		-- the ones nearest to done go on the tracker
		table.sort(open, function(a, b)
			local fa, fb = n(jobs, a.Id) / a.Goal.Count, n(jobs, b.Id) / b.Goal.Count
			if fa ~= fb then
				return fa > fb
			end
			return a.Name < b.Name
		end)
		for i, row in rows do
			local job = open[i]
			row.holder.Visible = job ~= nil
			if job then
				local have = n(jobs, job.Id)
				row.name.Text = job.Name
				row.count.Text = `{have} / {job.Goal.Count}`
				row.fill.Size = UDim2.fromScale(have / job.Goal.Count, 1)
			end
		end
		local shown = math.min(#open, J.TrackerLines)
		tracker.Size = UDim2.fromOffset(292, 30 + ROW * shown)
		tracker:SetAttribute("Open", shown)
		-- story
		local stage = math.clamp(n(quest, "Stage"), 1, #Q.Stages)
		for i, l in storyLines do
			local text = l:GetAttribute("Line") :: string
			l.Visible = i <= stage
			if i < stage then
				l.Text = `<font color="#80ba84">Done</font>   {text}`
				l.TextColor3 = UISkin.Soft
			else
				l.Text = `<font color="#c9a462">Now</font>   {text}`
				l.TextColor3 = UISkin.Text
			end
		end
		-- letters
		local found = n(jobs, "Bottles")
		for i, l in letterLines do
			local text = l:GetAttribute("Line") :: string
			if i <= found then
				l.Text = `<font color="#c9a462">Letter {i}</font>\n{text}`
				l.TextColor3 = UISkin.Text
			else
				l.Text = `<font color="#969ca6">Letter {i}</font>\nStill out there, in a bottle on one of the beaches.`
				l.TextColor3 = UISkin.Soft
			end
		end
	end
	jobs.AttributeChanged:Connect(refresh)
	quest.AttributeChanged:Connect(refresh)
	refresh()

	local function setOpen(open: boolean, tab: string?)
		if open and ReplicatedStorage:GetAttribute("GameMode") == "Lobby" then
			return
		end
		shade.Visible = open
		if open then
			showTab(tab or current)
			local camera = Workspace.CurrentCamera
			local v = if camera then camera.ViewportSize else Vector2.new(1280, 720)
			local s = math.clamp(math.min((v.X - 24) / 720, (v.Y - 24) / 500), 0.45, 1.15)
			windowScale.Scale = s * 0.96
			TweenService:Create(windowScale, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = s }):Play()
		end
	end
	showTab("Jobs")
	tracker.Activated:Connect(function()
		setOpen(true, "Jobs")
	end)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	shade.Activated:Connect(function()
		setOpen(false)
	end)
	Remotes.event("OpenJournal").OnClientEvent:Connect(function()
		setOpen(true, "Jobs")
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.J then
			setOpen(not shade.Visible)
		elseif input.KeyCode == Enum.KeyCode.Escape and shade.Visible then
			setOpen(false)
		end
	end)

	-- keep the tracker under the quest tracker, and out of the lobby
	local playerGui = player:WaitForChild("PlayerGui")
	local acc = 1
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		local camera = Workspace.CurrentCamera
		local v = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		local s = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.7, 1)
		trackerScale.Scale = s
		local questGui = playerGui:FindFirstChild("QuestGui")
		local questTracker = questGui and questGui:FindFirstChild("Tracker")
		local above = if questTracker and questTracker:IsA("GuiObject") and questTracker.Visible and (questGui :: ScreenGui).Enabled then 86 * s + 8 else 0
		tracker.Position = UDim2.new(0.99, 0, 0.1, 6 + above)
		local lobby = ReplicatedStorage:GetAttribute("GameMode") == "Lobby"
		tracker.Visible = not lobby and (tracker:GetAttribute("Open") or 0) > 0
		if lobby and shade.Visible then
			shade.Visible = false
		end
	end)

	gui.Parent = playerGui
end

return JournalController
