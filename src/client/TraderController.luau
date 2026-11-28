--!strict
-- TraderController: Maren's trade window. Opens from her "Trade" prompt (TraderService).
--
--   Left    everything you have at a glance: your backpack, the crew's storage, your gear
--   Right   two tabs:
--             Trade      her stock by tier (Config.Trader). Each line shows what it costs
--                        with an icon per material, green when you can pay (backpack +
--                        storage), red when you can't. Tiers that haven't arrived are shown
--                        dimmed with the reason, so you can see what is coming.
--             Workbench  the crafting table's recipes and their materials (view only)
-- The server checks every trade again. Touch, mouse and gamepad all work; Esc / B / walking
-- away closes it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local SharedState = require(Shared:WaitForChild("SharedState"))
local UISkin = require(script.Parent:WaitForChild("UISkin"))
local Typography = require(script.Parent:WaitForChild("Typography"))

local TraderController = {}

local player = Players.LocalPlayer
local K = Config.Trader
local ICONS = Config.UI.Items
local PACK_KINDS = { "Wood", "Scrap", "Oil", "RawFish", "Fish", "Ore", "Crystal", "WhaleOil" }
local STORE_KINDS = Config.Resources.Kinds
local NAMES: { [string]: string } = { Wood = "Wood", Scrap = "Scrap", Oil = "Oil", RawFish = "Raw fish", Fish = "Cooked fish", Ore = "Iron ore", Crystal = "Crystal", WhaleOil = "Whale oil" }
local TAGS: { [string]: { string | Color3 } } = {
	Personal = { "YOURS", Color3.fromRGB(160, 206, 150) },
	Crew = { "WHOLE CREW", Color3.fromRGB(140, 190, 232) },
	Use = { "USED AT ONCE", Color3.fromRGB(226, 170, 120) },
	Swap = { "SWAP", Color3.fromRGB(190, 184, 170) },
}
local W, H = 900, 548

local function text(parent: Instance, str: string, pos: UDim2, size: UDim2, face: Font, px: number, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.FontFace = face
	l.Text = str
	l.TextSize = px
	l.TextColor3 = color or UISkin.Text
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Top
	l.TextWrapped = true
	l.ZIndex = 4
	l.Parent = parent
	return l
end

local function picture(parent: Instance, image: string, pos: UDim2, px: number): ImageLabel
	local i = Instance.new("ImageLabel")
	i.BackgroundTransparency = 1
	i.Image = image
	i.ScaleType = Enum.ScaleType.Fit
	i.Position = pos
	i.Size = UDim2.fromOffset(px, px)
	i.ZIndex = 4
	i.Parent = parent
	return i
end

local function button(parent: Instance, str: string, pos: UDim2, size: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Position = pos
	b.Size = size
	b.FontFace = Typography.Bold
	b.Text = str
	b.TextSize = 15
	b.ZIndex = 5
	b.Parent = parent
	UISkin.button(b)
	local pad = b:FindFirstChildOfClass("UIPadding")
	if pad then
		pad:Destroy()
	end
	return b
end

type Row = { item: any, frame: Frame, button: TextButton, chips: { [string]: TextLabel }, name: TextLabel, usable: boolean }

function TraderController.Start()
	local storage = SharedState.get("Storage")
	local trader = SharedState.get("Trader")
	local quest = SharedState.get("Quest")
	local crafting = SharedState.get("Crafting")
	local storm = SharedState.get("Storm")
	local tradeRemote = Remotes.event("Trade")

	local gui = Instance.new("ScreenGui")
	gui.Name = "TraderGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 12
	gui.Enabled = false

	local dim = Instance.new("Frame")
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.3
	dim.BorderSizePixel = 0
	dim.Parent = gui

	local window = Instance.new("Frame")
	window.Name = "Window"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(W, H)
	UISkin.panel(window).BackgroundTransparency = 0.02 -- a full window: nothing should show through
	local scale = Instance.new("UIScale")
	scale.Parent = window
	window.Parent = gui

	text(window, "Maren's Counter", UDim2.fromOffset(28, 18), UDim2.fromOffset(420, 30), Typography.Heading, 26)
	local sub = text(window, "", UDim2.fromOffset(28, 52), UDim2.fromOffset(600, 18), Typography.Body, 14, UISkin.Soft)
	local close = UISkin.imageButton("")
	close.Name = "Close"
	close.Position = UDim2.new(1, -54, 0, 18)
	close.Size = UDim2.fromOffset(32, 32)
	close.ZIndex = 6
	close.Parent = window
	UISkin.rule(window, UDim2.fromOffset(20, 82), UDim2.new(1, -40, 0, 1))

	---------------------------------------------------------------------------
	-- Left: what you have
	---------------------------------------------------------------------------
	local left = Instance.new("Frame")
	left.Name = "Have"
	left.BackgroundTransparency = 1
	left.Position = UDim2.fromOffset(24, 96)
	left.Size = UDim2.new(0, 268, 1, -116)
	left.Parent = window

	local packTitle = text(left, "YOUR PACK", UDim2.fromOffset(0, 0), UDim2.fromOffset(268, 14), Typography.SemiBold, 12, UISkin.Brass)
	local function cellGrid(kinds: { string }, y: number): { [string]: { frame: Frame, count: TextLabel, icon: ImageLabel } }
		local cells = {}
		for i, kind in kinds do
			local col, rowIndex = (i - 1) % 4, (i - 1) // 4
			local c = Instance.new("Frame")
			c.Position = UDim2.fromOffset(col * 68, y + rowIndex * 60)
			c.Size = UDim2.fromOffset(62, 54)
			c.Parent = left
			UISkin.card(c)
			local pic = picture(c, ICONS[kind], UDim2.fromOffset(5, 9), 30)
			local count = text(c, "0", UDim2.fromOffset(34, 17), UDim2.fromOffset(26, 18), Typography.Bold, 16)
			count.TextXAlignment = Enum.TextXAlignment.Center
			cells[kind] = { frame = c, count = count, icon = pic }
		end
		return cells
	end
	local packCells = cellGrid(PACK_KINDS, 20)
	local storeTitleY = 20 + 2 * 60 + 12
	text(left, "CREW STORAGE", UDim2.fromOffset(0, storeTitleY), UDim2.fromOffset(268, 14), Typography.SemiBold, 12, UISkin.Brass)
	local storeCells = cellGrid(STORE_KINDS, storeTitleY + 20)
	local gearY = storeTitleY + 20 + 2 * 60 + 12
	text(left, "YOUR GEAR", UDim2.fromOffset(0, gearY), UDim2.fromOffset(268, 14), Typography.SemiBold, 12, UISkin.Brass)
	local gear = text(left, "", UDim2.fromOffset(0, gearY + 20), UDim2.new(1, 0, 1, -(gearY + 20)), Typography.Body, 14, UISkin.Text)
	gear.RichText = true
	gear.LineHeight = 1.25

	UISkin.rule(window, UDim2.fromOffset(306, 96), UDim2.new(0, 1, 1, -116))

	---------------------------------------------------------------------------
	-- Right: tabs
	---------------------------------------------------------------------------
	local tabTrade = button(window, "Trade", UDim2.fromOffset(322, 94), UDim2.fromOffset(120, 32))
	local tabBench = button(window, "Workbench recipes", UDim2.fromOffset(450, 94), UDim2.fromOffset(170, 32))

	local function list(name: string): ScrollingFrame
		local s = Instance.new("ScrollingFrame")
		s.Name = name
		s.BackgroundTransparency = 1
		s.BorderSizePixel = 0
		s.Position = UDim2.fromOffset(322, 136)
		s.Size = UDim2.new(1, -342, 1, -154)
		s.ScrollBarThickness = 4
		s.ScrollBarImageColor3 = UISkin.Brass
		s.ScrollBarImageTransparency = 0.3
		s.AutomaticCanvasSize = Enum.AutomaticSize.Y
		s.CanvasSize = UDim2.new()
		s.ZIndex = 3
		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, 8)
		layout.Parent = s
		s.Parent = window
		return s
	end
	local stock = list("Stock")
	local bench = list("Bench")
	bench.Visible = false

	-- a row of cost chips: icon + "have/need"
	local function costChips(parent: Instance, cost: { [string]: number }, y: number): { [string]: TextLabel }
		local chips = {}
		local x = 14
		for _, kind in PACK_KINDS do
			if cost[kind] then
				picture(parent, ICONS[kind], UDim2.fromOffset(x, y), 20)
				local t = text(parent, "", UDim2.fromOffset(x + 24, y + 2), UDim2.fromOffset(70, 16), Typography.Bold, 14)
				chips[kind] = t
				x += 96
			end
		end
		return chips
	end

	local rows: { Row } = {}
	local tierHeads: { [number]: TextLabel } = {}
	local order = 0
	for tier = 1, #K.TierNames do
		order += 1
		local head = Instance.new("Frame")
		head.BackgroundTransparency = 1
		head.Size = UDim2.new(1, -10, 0, 22)
		head.LayoutOrder = order
		head.Parent = stock
		local title = text(head, "", UDim2.fromOffset(2, 4), UDim2.new(1, 0, 0, 16), Typography.SemiBold, 12, UISkin.Brass)
		title.RichText = true
		tierHeads[tier] = title
		for _, item in K.Items :: { any } do
			if item.Tier == tier then
				order += 1
				local f = Instance.new("Frame")
				f.Name = item.Id
				f.Size = UDim2.new(1, -10, 0, 96)
				f.LayoutOrder = order
				f.Parent = stock
				UISkin.card(f)
				local name = text(f, item.Name, UDim2.fromOffset(14, 10), UDim2.new(1, -160, 0, 20), Typography.Bold, 17)
				local tag = TAGS[item.Kind]
				local tagLabel = text(f, tag[1] :: string, UDim2.new(1, -150, 0, 13), UDim2.fromOffset(136, 14), Typography.SemiBold, 11, tag[2] :: Color3)
				tagLabel.TextXAlignment = Enum.TextXAlignment.Right
				text(f, item.Blurb, UDim2.fromOffset(14, 33), UDim2.new(1, -28, 0, 32), Typography.Body, 13, UISkin.Soft)
				local chips = costChips(f, item.Cost, 68)
				if item.Gives then
					-- what a swap hands back
					local gx = 14 + 96 * (function()
						local n = 0
						for _ in item.Cost do
							n += 1
						end
						return n
					end)()
					text(f, ">", UDim2.fromOffset(gx - 6, 68), UDim2.fromOffset(20, 18), Typography.Bold, 15, UISkin.Soft)
					for kind, n in item.Gives do
						picture(f, ICONS[kind], UDim2.fromOffset(gx + 16, 68), 20)
						text(f, `+{n} {string.lower(NAMES[kind] or kind)}`, UDim2.fromOffset(gx + 40, 70), UDim2.fromOffset(130, 16), Typography.Bold, 14, UISkin.Good)
					end
				end
				local b = button(f, "Trade", UDim2.new(1, -124, 1, -40), UDim2.fromOffset(110, 30))
				local row: Row = { item = item, frame = f, button = b, chips = chips, name = name, usable = false }
				table.insert(rows, row)
				b.Activated:Connect(function()
					if row.usable then
						tradeRemote:FireServer(item.Id)
					end
				end)
			end
		end
	end

	-- workbench recipes (view only)
	local benchRows: { { recipe: any, chips: { [string]: TextLabel }, state: TextLabel, frame: Frame } } = {}
	do
		local note = Instance.new("Frame")
		note.BackgroundTransparency = 1
		note.Size = UDim2.new(1, -10, 0, 20)
		note.LayoutOrder = 0
		note.Parent = bench
		text(note, "Made at the crafting table on the lighthouse's ground floor, out of the crew's storage.", UDim2.fromOffset(2, 2), UDim2.new(1, 0, 0, 16), Typography.Body, 13, UISkin.Soft)
		for i, r in Config.Crafting.Recipes :: { any } do
			local f = Instance.new("Frame")
			f.Size = UDim2.new(1, -10, 0, 96)
			f.LayoutOrder = i
			f.Parent = bench
			UISkin.card(f)
			text(f, r.Name, UDim2.fromOffset(14, 10), UDim2.new(1, -160, 0, 20), Typography.Bold, 17)
			local tag = TAGS[if r.Scope == "Crew" then "Crew" else "Personal"]
			local tagLabel = text(f, tag[1] :: string, UDim2.new(1, -150, 0, 13), UDim2.fromOffset(136, 14), Typography.SemiBold, 11, tag[2] :: Color3)
			tagLabel.TextXAlignment = Enum.TextXAlignment.Right
			text(f, r.Blurb, UDim2.fromOffset(14, 33), UDim2.new(1, -28, 0, 32), Typography.Body, 13, UISkin.Soft)
			local chips = costChips(f, r.Cost, 68)
			local st = text(f, "", UDim2.new(1, -164, 1, -30), UDim2.fromOffset(150, 16), Typography.SemiBold, 13, UISkin.Soft)
			st.TextXAlignment = Enum.TextXAlignment.Right
			table.insert(benchRows, { recipe = r, chips = chips, state = st, frame = f })
		end
	end
	gui.Parent = player:WaitForChild("PlayerGui")

	---------------------------------------------------------------------------
	local function n(config: Instance, key: string): number
		local v = config:GetAttribute(key)
		return if typeof(v) == "number" then v else 0
	end
	local function have(kind: string): number
		return n(player, "Pack_" .. kind) + n(storage, kind)
	end

	local HARPOON = { "Harpoon", "Barbed harpoon", "Whaler's harpoon" }
	local function refresh()
		-- left side
		packTitle.Text = `YOUR PACK   {n(player, "PackTotal")} / {math.max(n(player, "PackSize"), Config.Resources.BackpackSize)}`
		for kind, cell in packCells do
			local count = n(player, "Pack_" .. kind)
			cell.count.Text = tostring(count)
			cell.count.TextTransparency = if count > 0 then 0 else 0.6
			cell.icon.ImageTransparency = if count > 0 then 0 else 0.65
		end
		for kind, cell in storeCells do
			local count = n(storage, kind)
			cell.count.Text = tostring(count)
			cell.count.TextTransparency = if count > 0 then 0 else 0.6
			cell.icon.ImageTransparency = if count > 0 then 0 else 0.65
		end
		local lines = {
			HARPOON[math.clamp(n(player, "HarpoonTier"), 1, 3)] or HARPOON[1],
			if n(player, "HammerTier") >= 2 then "Iron hammer" else "Hammer",
			if n(player, "FlareTier") >= 2 then "Flare gun with bandolier" else "Flare gun",
		}
		local lanternTier = n(player, "LanternTier")
		if lanternTier >= 1 then
			table.insert(lines, if lanternTier >= 2 then "Bullseye lantern" else "Lantern")
		end
		for _, item in K.Items :: { any } do
			if item.Kind == "Personal" and item.Id ~= "Bullseye" and player:GetAttribute("Trade_" .. item.Id) == true then
				table.insert(lines, item.Name)
			end
		end
		local crewLines = {}
		for _, item in K.Items :: { any } do
			if item.Kind == "Crew" and trader:GetAttribute(item.Id) == true then
				table.insert(crewLines, item.Name)
			end
		end
		gear.Text = table.concat(lines, "\n") .. (if #crewLines > 0 then `\n<font color="#8cbee8">{table.concat(crewLines, "\n")}</font>` else "")

		-- stock
		local tier = math.max(1, n(trader, "Tier"))
		local stormNow = math.max(1, n(storm, "CurrentStorm"))
		local cap = if quest:GetAttribute("Tempered") == true then K.TierCap.Tempered elseif quest:GetAttribute("Rescued") == true then K.TierCap.Rescued else K.TierCap.Start
		local function why(t: number): string
			if t > cap then
				return if t > K.TierCap.Rescued then "needs the tempered lens" else "needs the lampwright"
			elseif stormNow < K.TierStorms[t] then
				return `arrives with storm {K.TierStorms[t]}`
			end
			return "arrives at the next calm"
		end
		for t, head in tierHeads do
			local label = string.upper(K.TierNames[t])
			head.Text = if t <= tier then label else `{label}   <font color="#969ca6">{why(t)}</font>`
			head.TextColor3 = if t <= tier then UISkin.Brass else UISkin.Soft
		end
		sub.Text = if tier >= #K.TierNames then "She has everything out on the counter."
			else `On the counter: {K.TierNames[tier]}.  Next, {K.TierNames[tier + 1]}: {why(tier + 1)}.`
		for _, row in rows do
			local item = row.item
			local open = item.Tier <= tier
			local enough = true
			for kind, label in row.chips do
				local need = item.Cost[kind]
				local got = have(kind)
				local ok = got >= need
				enough = enough and ok
				label.Text = `{math.min(got, 99)}/{need}`
				label.TextColor3 = if not open then UISkin.Soft elseif ok then UISkin.Good else UISkin.Bad
			end
			local owned = (item.Kind == "Personal" and player:GetAttribute("Trade_" .. item.Id) == true) or (item.Kind == "Crew" and trader:GetAttribute(item.Id) == true)
			local b = row.button
			b.Visible = open
			if owned then
				b.Text = if item.Kind == "Crew" then "Fitted" else "Owned"
			elseif not enough then
				b.Text = "Can't pay"
			else
				b.Text = "Trade"
			end
			row.usable = open and not owned and enough
			b.TextTransparency = if row.usable then 0 else 0.5
			b.Active = row.usable
			row.name.TextTransparency = if open then 0 else 0.45
			row.frame.BackgroundTransparency = if open and not owned then 0.25 else 0.6
		end

		-- workbench
		for _, br in benchRows do
			local r = br.recipe
			for kind, label in br.chips do
				local got = n(storage, kind)
				label.Text = `{math.min(got, 99)}/{r.Cost[kind]}`
				label.TextColor3 = if got >= r.Cost[kind] then UISkin.Good else UISkin.Bad
			end
			local owned = if r.Scope == "Crew" then crafting:GetAttribute(r.Id) == true else n(player, r.Stat) >= r.Level
			br.state.Text = if owned then (if r.Scope == "Crew" then "Built" else "Owned") else "Craft at the table"
			br.frame.BackgroundTransparency = if owned then 0.6 else 0.25
		end
	end

	local function showTab(which: string)
		stock.Visible = which == "Trade"
		bench.Visible = which == "Bench"
		tabTrade.TextColor3 = if which == "Trade" then UISkin.Brass else UISkin.Text
		tabBench.TextColor3 = if which == "Bench" then UISkin.Brass else UISkin.Text
	end
	tabTrade.Activated:Connect(function()
		showTab("Trade")
	end)
	tabBench.Activated:Connect(function()
		showTab("Bench")
	end)
	showTab("Trade")

	local function fit()
		local camera = Workspace.CurrentCamera
		if camera then
			local v = camera.ViewportSize
			scale.Scale = math.min(1, (v.X - 24) / W, (v.Y - 24) / H)
		end
	end

	local open = false
	local counter: BasePart? = nil
	local function setOpen(on: boolean)
		if on == open then
			return
		end
		open = on
		gui.Enabled = on
		if on then
			fit()
			refresh()
			if UserInputService.GamepadEnabled then
				GuiService.SelectedObject = tabTrade
			end
			ContextActionService:BindAction("CloseTrader", function(_, inputState)
				if inputState == Enum.UserInputState.Begin then
					setOpen(false)
				end
				return Enum.ContextActionResult.Sink
			end, false, Enum.KeyCode.Escape, Enum.KeyCode.ButtonB)
		else
			ContextActionService:UnbindAction("CloseTrader")
			if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
				GuiService.SelectedObject = nil
			end
		end
	end
	close.Activated:Connect(function()
		setOpen(false)
	end)

	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name ~= "TraderPrompt" then
			return
		end
		-- the very first time, she talks (QuestService); after that the counter is open
		if n(quest, "Stage") <= 1 then
			return
		end
		local parent = prompt.Parent
		counter = if parent and parent:IsA("BasePart") then parent else nil
		setOpen(true)
	end)

	for _, source in { storage, trader, quest, crafting, storm, player } :: { Instance } do
		source.AttributeChanged:Connect(function()
			if open then
				refresh()
			end
		end)
	end

	-- a small flourish on the row you just traded for
	Remotes.event("Traded").OnClientEvent:Connect(function(buyer: Player, itemId: string)
		if not open then
			return
		end
		for _, row in rows do
			if row.item.Id == itemId and (buyer == player or row.item.Kind == "Crew") then
				local stroke = row.frame:FindFirstChildOfClass("UIStroke")
				if stroke then
					stroke.Color = UISkin.Brass
					stroke.Transparency = 0
					task.delay(0.9, function()
						stroke.Color = Color3.fromRGB(255, 240, 214)
						stroke.Transparency = 0.88
					end)
				end
			end
		end
	end)

	-- close when you walk away (or die)
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		if not open then
			return
		end
		since += dt
		if since < 0.25 then
			return
		end
		since = 0
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 or not (root and root:IsA("BasePart") and counter) or (root.Position - counter.Position).Magnitude > K.UseRange + 6 then
			setOpen(false)
		end
	end)
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
end

return TraderController
