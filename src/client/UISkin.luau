--!strict
-- UISkin: one look for every window, bar, button and banner in the game.
--
-- The look is drawn in code (no picture frames): lamp-black glass panels with a hairline
-- edge and a thin brass line along the top, flat dark buttons that warm up under the
-- pointer, slim rounded bars. It is meant to stay out of the way of a dark, realistic
-- world: quiet until you need it. Controllers just call panel / bar / button / banner.
-- (The functions still return ImageLabels, because older callers tint them with
-- ImageColor3 or swap banner kinds by setting Image.)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local UISkin = {}
local UI = Config.UI

UISkin.Ink = Color3.fromRGB(11, 13, 17) -- panel fill
UISkin.Raise = Color3.fromRGB(24, 27, 34) -- cards and buttons on a panel
UISkin.Brass = Color3.fromRGB(201, 164, 98)
UISkin.Text = Color3.fromRGB(236, 230, 216)
UISkin.Soft = Color3.fromRGB(150, 156, 166)
UISkin.Good = Color3.fromRGB(128, 186, 132)
UISkin.Bad = Color3.fromRGB(214, 96, 84)

local FAST = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function strip(obj: Instance)
	for _, c in obj:GetChildren() do
		if c:IsA("UICorner") or c:IsA("UIStroke") then
			c:Destroy()
		end
	end
end

local function corner(obj: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = obj
end

local function stroke(obj: Instance, color: Color3, transparency: number, thickness: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Transparency = transparency
	s.Thickness = thickness or 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = obj
	return s
end

-- A plain surface that still answers to ImageColor3 (used as a tint by old callers)
local function surface(name: string, color: Color3, transparency: number): ImageLabel
	local s = Instance.new("ImageLabel")
	s.Name = name
	s.Image = ""
	s.BackgroundColor3 = color
	s.BackgroundTransparency = transparency
	s.BorderSizePixel = 0
	s.Size = UDim2.fromScale(1, 1)
	s.ZIndex = 0
	return s
end

-- The panel behind a frame. The frame itself goes see-through.
function UISkin.panel(frame: GuiObject): ImageLabel
	strip(frame)
	frame.BackgroundTransparency = 1
	local skin = surface("Skin", UISkin.Ink, 0.1)
	corner(skin, 8)
	local edge = stroke(skin, Color3.fromRGB(255, 240, 214), 0.84)
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 194, 204))
	shade.Parent = skin
	-- the brass line along the top edge, fading out toward the corners
	local line = Instance.new("Frame")
	line.Name = "Accent"
	line.BorderSizePixel = 0
	line.BackgroundColor3 = UISkin.Brass
	line.AnchorPoint = Vector2.new(0.5, 0)
	line.Position = UDim2.new(0.5, 0, 0, 0)
	line.Size = UDim2.new(1, -16, 0, 2)
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.15),
		NumberSequenceKeypoint.new(0.75, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = line
	line.Parent = skin
	skin.Parent = frame
	-- old callers tint the panel by setting ImageColor3: carry that onto the edge and line
	skin:GetPropertyChangedSignal("ImageColor3"):Connect(function()
		local c = skin.ImageColor3
		local tinted = c.R < 0.98 or c.G < 0.98 or c.B < 0.98
		line.BackgroundColor3 = if tinted then c else UISkin.Brass
		edge.Color = if tinted then c else Color3.fromRGB(255, 240, 214)
		edge.Transparency = if tinted then 0.55 else 0.84
	end)
	return skin
end

-- A slim bar. `fill` is moved into the slot (it keeps its own Size along X, so callers
-- can still set fill.Size = UDim2.fromScale(frac, 1)).
function UISkin.bar(back: GuiObject, fill: GuiObject): Frame
	strip(back)
	back.BackgroundTransparency = 1
	local slot = Instance.new("Frame")
	slot.Name = "Slot"
	slot.BackgroundColor3 = Color3.fromRGB(6, 7, 10)
	slot.BackgroundTransparency = 0.25
	slot.BorderSizePixel = 0
	slot.Size = UDim2.fromScale(1, 1)
	slot.ZIndex = 1
	slot.ClipsDescendants = true
	corner(slot, 5)
	stroke(slot, Color3.fromRGB(255, 240, 214), 0.8)
	slot.Parent = back
	strip(fill)
	corner(fill, 5)
	fill.ZIndex = 1
	fill.Parent = slot
	local shine = Instance.new("UIGradient")
	shine.Rotation = 90
	shine.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 170, 170)),
	})
	shine.Parent = fill
	for _, l in back:GetChildren() do
		if l:IsA("TextLabel") then
			l.AnchorPoint = Vector2.new(0, 0.5)
			l.Position = UDim2.new(0, 10, 0.5, 0)
			l.Size = UDim2.new(1, -20, 0.62, 0)
			l.TextScaled = true
			l.TextStrokeTransparency = 0.6
			l.ZIndex = 3
			l.Parent = slot
		end
	end
	return slot
end

-- A flat dark button that warms up under the pointer.
function UISkin.button(b: GuiButton): ImageLabel
	strip(b)
	b.AutoButtonColor = false
	b.BackgroundColor3 = UISkin.Raise
	b.BackgroundTransparency = 0.05
	b.BorderSizePixel = 0
	corner(b, 6)
	local edge = stroke(b, UISkin.Brass, 0.62)
	if b:IsA("TextButton") then
		b.TextColor3 = UISkin.Text
		b.TextStrokeTransparency = 1
		if not b:FindFirstChildOfClass("UIPadding") then
			local pad = Instance.new("UIPadding")
			pad.PaddingLeft = UDim.new(0, 10)
			pad.PaddingRight = UDim.new(0, 10)
			pad.PaddingTop = UDim.new(0.2, 0)
			pad.PaddingBottom = UDim.new(0.2, 0)
			pad.Parent = b
		end
	end
	local hovering, holding = false, false
	local function look()
		local color = if holding then Color3.fromRGB(16, 18, 23) elseif hovering then Color3.fromRGB(46, 44, 40) else UISkin.Raise
		TweenService:Create(b, FAST, { BackgroundColor3 = color }):Play()
		TweenService:Create(edge, FAST, { Transparency = if hovering then 0.15 else 0.62 }):Play()
	end
	b.MouseEnter:Connect(function()
		hovering = true
		look()
	end)
	b.MouseLeave:Connect(function()
		hovering, holding = false, false
		look()
	end)
	b.MouseButton1Down:Connect(function()
		holding = true
		look()
	end)
	b.MouseButton1Up:Connect(function()
		holding = false
		look()
	end)
	b.SelectionGained:Connect(function()
		hovering = true
		look()
	end)
	b.SelectionLost:Connect(function()
		hovering = false
		look()
	end)
	-- callers that kept the returned skin get a harmless stand-in
	local skin = surface("Skin", UISkin.Raise, 1)
	skin.Parent = b
	return skin
end

-- A banner strip filling `holder`. The kind is chosen by the image the caller passes
-- (UI.Banner / UI.BannerWarning / UI.BannerGood) and can be changed later by setting Image.
function UISkin.banner(holder: GuiObject, image: string): ImageLabel
	local skin = surface("BannerSkin", UISkin.Ink, 0.14)
	skin.ZIndex = 1
	corner(skin, 6)
	local edge = stroke(skin, UISkin.Brass, 0.5)
	local mark = Instance.new("Frame")
	mark.Name = "Mark"
	mark.BorderSizePixel = 0
	mark.AnchorPoint = Vector2.new(0, 0.5)
	mark.Position = UDim2.new(0, 0, 0.5, 0)
	mark.Size = UDim2.new(0, 3, 1, -10)
	mark.Parent = skin
	-- callers pick the kind by setting Image and fade the banner with ImageTransparency:
	-- the picture itself is never shown
	local function kind(which: string)
		local color = if which == UI.BannerWarning then UISkin.Bad elseif which == UI.BannerGood then UISkin.Good else UISkin.Brass
		mark.BackgroundColor3 = color
		edge.Color = color
	end
	kind(image)
	skin:GetPropertyChangedSignal("Image"):Connect(function()
		if skin.Image ~= "" then
			kind(skin.Image)
			skin.Image = ""
		end
	end)
	skin.ImageTransparency = 0
	skin:GetPropertyChangedSignal("ImageTransparency"):Connect(function()
		local t = math.clamp(skin.ImageTransparency, 0, 1)
		skin.BackgroundTransparency = 0.14 + 0.86 * t
		edge.Transparency = 0.5 + 0.5 * t
		mark.BackgroundTransparency = t
	end)
	skin.Parent = holder
	return skin
end

-- A round close button (the image argument is ignored: the X is drawn)
function UISkin.imageButton(_image: string): ImageButton
	local b = Instance.new("ImageButton")
	b.Image = ""
	b.AutoButtonColor = false
	b.BackgroundColor3 = UISkin.Raise
	b.BackgroundTransparency = 0.05
	corner(b, 100)
	local edge = stroke(b, UISkin.Brass, 0.62)
	for _, angle in { 45, -45 } do
		local bar = Instance.new("Frame")
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = UISkin.Text
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(0.5, 0.5)
		bar.Size = UDim2.new(0.5, 0, 0, 2)
		bar.Rotation = angle
		bar.Parent = b
	end
	b.MouseEnter:Connect(function()
		TweenService:Create(edge, FAST, { Transparency = 0.15 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(edge, FAST, { Transparency = 0.62 }):Play()
	end)
	return b
end

-- Small helpers for new windows -------------------------------------------------------

-- A card on a panel
function UISkin.card(frame: GuiObject)
	strip(frame)
	frame.BackgroundColor3 = UISkin.Raise
	frame.BackgroundTransparency = 0.25
	frame.BorderSizePixel = 0
	corner(frame, 6)
	stroke(frame, Color3.fromRGB(255, 240, 214), 0.88)
end

-- A hairline divider
function UISkin.rule(parent: Instance, position: UDim2, size: UDim2): Frame
	local r = Instance.new("Frame")
	r.BorderSizePixel = 0
	r.BackgroundColor3 = Color3.fromRGB(255, 240, 214)
	r.BackgroundTransparency = 0.86
	r.Position = position
	r.Size = size
	r.Parent = parent
	return r
end

return UISkin
