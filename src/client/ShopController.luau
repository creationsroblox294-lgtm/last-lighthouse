--!strict
-- ShopController: the Harbor Store. Opens from the Shop button in the harbor or the shopkeeper
-- at the kiosk (Lobby.Life.Shop). Two tabs, Passes and Items, from Config.Shop; buying goes
-- through Roblox's own purchase prompt. Also plays the bought effects everyone sees
-- (Remotes "ShopFx": fireworks, the foghorn).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local UISkin = require(script.Parent:WaitForChild("UISkin"))
local Typography = require(script.Parent:WaitForChild("Typography"))

local ShopController = {}
local player = Players.LocalPlayer
local S = Config.Shop
local ICONS = Config.UI.Items

local function text(parent: Instance, pos: UDim2, size: UDim2, face: Font, px: number, color: Color3): TextLabel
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
	l.ZIndex = 13
	l.Parent = parent
	return l
end

-- Effects ------------------------------------------------------------------------
local function fireworks(at: Vector3)
	local rng = Random.new()
	for burst = 1, 7 do
		task.delay((burst - 1) * 0.45, function()
			local p = Instance.new("Part")
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.Transparency = 1
			p.Size = Vector3.one
			p.Position = at + Vector3.new(rng:NextNumber(-22, 22), rng:NextNumber(38, 60), rng:NextNumber(-22, 22))
			p.Parent = Workspace
			local color = Color3.fromHSV(rng:NextNumber(), 0.55, 1)
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			e.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
			e.LightEmission = 1
			e.Rate = 0
			e.Lifetime = NumberRange.new(1.2, 2)
			e.Speed = NumberRange.new(22, 34)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Drag = 2.2
			e.Acceleration = Vector3.new(0, -12, 0)
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0) })
			e.Parent = p
			local light = Instance.new("PointLight")
			light.Color = color
			light.Range = 60
			light.Brightness = 4
			light.Parent = p
			e:Emit(90)
			TweenService:Create(light, TweenInfo.new(1.2), { Brightness = 0 }):Play()
			task.delay(2.4, function()
				p:Destroy()
			end)
		end)
	end
end

local function foghorn(at: Vector3)
	local s = Instance.new("Sound")
	s.SoundId = Config.Ending.Sounds.Horn
	s.Volume = 1
	s.Parent = SoundService
	s:Play()
	task.delay(8, function()
		s:Destroy()
	end)
	-- anyone close gets rattled
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") and (root.Position - at).Magnitude < 60 then
		local camera = Workspace.CurrentCamera
		local t0 = os.clock()
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			local t = os.clock() - t0
			if t > 1.3 then
				conn:Disconnect()
				return
			end
			local k = (1 - t / 1.3) * 0.35
			camera.CFrame *= CFrame.new(math.sin(t * 61) * k, math.sin(t * 47) * k, 0)
		end)
	end
end

function ShopController.Start()
	local playerGui = player:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "ShopGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 14

	-- the button (harbor only)
	local open = Instance.new("TextButton")
	open.Name = "Shop"
	open.AnchorPoint = Vector2.new(1, 1)
	open.Position = UDim2.new(1, -10, 1, -112)
	open.Size = UDim2.fromOffset(104, 40)
	open.FontFace = Typography.Bold
	open.TextSize = 17
	open.Text = "Shop"
	open.TextColor3 = Color3.fromRGB(30, 24, 16)
	open.BackgroundColor3 = UISkin.Brass
	open.AutoButtonColor = true
	open.Parent = gui
	local openCorner = Instance.new("UICorner")
	openCorner.CornerRadius = UDim.new(0, 6)
	openCorner.Parent = open
	local openStroke = Instance.new("UIStroke")
	openStroke.Color = Color3.fromRGB(255, 232, 180)
	openStroke.Transparency = 0.4
	openStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	openStroke.Parent = open

	-- the window
	local shade = Instance.new("TextButton")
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
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(760, 500)
	window.ZIndex = 11
	window.Parent = shade
	UISkin.panel(window)
	local scale = Instance.new("UIScale")
	scale.Parent = window
	local eat = Instance.new("TextButton")
	eat.Text = ""
	eat.AutoButtonColor = false
	eat.BackgroundTransparency = 1
	eat.Size = UDim2.fromScale(1, 1)
	eat.ZIndex = 11
	eat.Parent = window
	local title = text(window, UDim2.fromOffset(24, 18), UDim2.new(1, -120, 0, 26), Typography.Heading, 22, UISkin.Text)
	title.Text = "Harbor Store"
	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -18, 0, 16)
	close.Size = UDim2.fromOffset(30, 30)
	close.FontFace = Typography.SemiBold
	close.TextSize = 16
	close.Text = "X"
	close.ZIndex = 14
	close.Parent = window
	UISkin.button(close)

	local pages: { [string]: ScrollingFrame } = {}
	local tabs: { [string]: TextButton } = {}
	for i, name in { "Passes", "Items" } do
		local b = Instance.new("TextButton")
		b.Position = UDim2.fromOffset(24 + (i - 1) * 104, 58)
		b.Size = UDim2.fromOffset(96, 30)
		b.FontFace = Typography.SemiBold
		b.TextSize = 14
		b.Text = name
		b.ZIndex = 14
		b.Parent = window
		UISkin.button(b)
		tabs[name] = b
		local page = Instance.new("ScrollingFrame")
		page.BackgroundTransparency = 1
		page.BorderSizePixel = 0
		page.Position = UDim2.fromOffset(24, 104)
		page.Size = UDim2.new(1, -48, 1, -124)
		page.CanvasSize = UDim2.new()
		page.AutomaticCanvasSize = Enum.AutomaticSize.Y
		page.ScrollBarThickness = 4
		page.ScrollBarImageColor3 = UISkin.Brass
		page.ScrollingDirection = Enum.ScrollingDirection.Y
		page.Visible = false
		page.ZIndex = 12
		page.Parent = window
		local grid = Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(346, 150)
		grid.CellPadding = UDim2.fromOffset(12, 12)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = page
		pages[name] = page
	end
	UISkin.rule(window, UDim2.fromOffset(24, 96), UDim2.new(1, -48, 0, 1)).ZIndex = 12
	local function showTab(name: string)
		for tab, page in pages do
			page.Visible = tab == name
			tabs[tab].TextColor3 = if tab == name then UISkin.Brass else UISkin.Soft
		end
	end
	for name, b in tabs do
		b.Activated:Connect(function()
			showTab(name)
		end)
	end

	local refreshers: { () -> () } = {}
	local function card(page: ScrollingFrame, item: any, isPass: boolean, order: number)
		local c = Instance.new("Frame")
		c.LayoutOrder = order
		c.ZIndex = 12
		c.Parent = page
		UISkin.card(c)
		local icon = Instance.new("ImageLabel")
		icon.BackgroundTransparency = 1
		icon.Image = (ICONS :: any)[item.Icon] or ICONS.Brass
		icon.Position = UDim2.fromOffset(14, 14)
		icon.Size = UDim2.fromOffset(44, 44)
		icon.ZIndex = 13
		icon.Parent = c
		local name = text(c, UDim2.fromOffset(70, 14), UDim2.new(1, -84, 0, 22), Typography.Bold, 17, UISkin.Text)
		name.Text = item.Name
		local kind = text(c, UDim2.fromOffset(70, 36), UDim2.new(1, -84, 0, 14), Typography.SemiBold, 11, UISkin.Brass)
		kind.Text = if isPass then "GAME PASS  ·  KEEP FOREVER" else "BUY ANY TIME"
		local blurb = text(c, UDim2.fromOffset(14, 66), UDim2.new(1, -28, 0, 36), Typography.Body, 13, Color3.fromRGB(196, 194, 188))
		blurb.Text = item.Text
		local buy = Instance.new("TextButton")
		buy.AnchorPoint = Vector2.new(1, 1)
		buy.Position = UDim2.new(1, -14, 1, -12)
		buy.Size = UDim2.fromOffset(124, 32)
		buy.FontFace = Typography.Bold
		buy.TextSize = 15
		buy.ZIndex = 14
		buy.Parent = c
		UISkin.button(buy)
		local price = item.Price :: number
		if item.Id ~= 0 then
			task.spawn(function()
				local ok, info = pcall(function()
					return MarketplaceService:GetProductInfo(item.Id, if isPass then Enum.InfoType.GamePass else Enum.InfoType.Product)
				end)
				if ok and info and typeof(info.PriceInRobux) == "number" then
					price = info.PriceInRobux
				end
			end)
		end
		local function refresh()
			local owned = isPass and player:GetAttribute("Pass_" .. item.Key) == true
			if owned then
				buy.Text = "Owned"
				buy.TextColor3 = UISkin.Good
				buy.Active = false
			elseif item.Id == 0 and not RunService:IsStudio() then
				buy.Text = "Soon"
				buy.TextColor3 = UISkin.Soft
				buy.Active = false
			else
				buy.Text = `R$ {price}`
				buy.TextColor3 = UISkin.Brass
				buy.Active = true
			end
		end
		table.insert(refreshers, refresh)
		buy.Activated:Connect(function()
			if not buy.Active then
				return
			end
			if item.Id == 0 then
				Remotes.event("ShopBuy"):FireServer(item.Key) -- Studio only: the server ignores it elsewhere
			elseif isPass then
				MarketplaceService:PromptGamePassPurchase(player, item.Id)
			else
				MarketplaceService:PromptProductPurchase(player, item.Id)
			end
		end)
		refresh()
	end
	for i, pass in S.Passes :: { any } do
		card(pages.Passes, pass, true, i)
	end
	for i, product in S.Products :: { any } do
		card(pages.Items, product, false, i)
	end
	local function refreshAll()
		for _, fn in refreshers do
			fn()
		end
	end
	player.AttributeChanged:Connect(refreshAll)

	local function setOpen(on: boolean)
		shade.Visible = on
		if on then
			refreshAll()
			local camera = Workspace.CurrentCamera
			local v = if camera then camera.ViewportSize else Vector2.new(1280, 720)
			scale.Scale = math.clamp(math.min((v.X - 24) / 760, (v.Y - 24) / 500), 0.45, 1.15)
		end
	end
	showTab("Passes")
	open.Activated:Connect(function()
		setOpen(true)
	end)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	shade.Activated:Connect(function()
		setOpen(false)
	end)

	-- the shopkeeper at the kiosk
	task.spawn(function()
		local lobby = Workspace:WaitForChild("Lobby", 20)
		local life = lobby and lobby:WaitForChild("Life", 10)
		local shop = life and life:WaitForChild("Shop", 10)
		local keeper = shop and shop:WaitForChild("Shopkeeper", 10)
		local body = keeper and keeper:FindFirstChild("Cloak")
		if body and body:IsA("BasePart") then
			local p = Instance.new("ProximityPrompt")
			p.ActionText = "Shop"
			p.ObjectText = "Harbor Store"
			p.MaxActivationDistance = 12
			p.RequiresLineOfSight = false
			p.Parent = body
			p.Triggered:Connect(function()
				setOpen(true)
			end)
		end
	end)

	local function mode()
		local lobby = ReplicatedStorage:GetAttribute("GameMode") == "Lobby"
		open.Visible = lobby
		if not lobby then
			shade.Visible = false
		end
	end
	ReplicatedStorage:GetAttributeChangedSignal("GameMode"):Connect(mode)
	mode()

	Remotes.event("ShopFx").OnClientEvent:Connect(function(kind: string, at: Vector3)
		if kind == "Fireworks" then
			fireworks(at)
		elseif kind == "Foghorn" then
			foghorn(at)
		end
	end)

	gui.Parent = playerGui
end

return ShopController
