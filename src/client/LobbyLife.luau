--!strict
-- LobbyLife: the client side of the things in the harbor (Workspace.Lobby.Life).
--   Folk       a Talk prompt on each; every press says their next line in a bubble over them
--   Chests     the prompt, glow and sparkle only show while there is something in it for you
--   Telescope  on the lookout: look through it at the lighthouse for a few seconds
-- LobbyLife.Start returns a function that takes it all down.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local UISkin = require(script.Parent:WaitForChild("UISkin"))
local Typography = require(script.Parent:WaitForChild("Typography"))

local LobbyLife = {}
local player = Players.LocalPlayer

local function prompt(parent: Instance, action: string, object: string, hold: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = "LifePrompt"
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.MaxActivationDistance = 10
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

function LobbyLife.Start(lobby: Instance): () -> ()
	local life = lobby:FindFirstChild("Life")
	local connections: { RBXScriptConnection } = {}
	local made: { Instance } = {}
	local alive = true
	if not life then
		return function() end
	end
	local playerGui = player:WaitForChild("PlayerGui")

	-- Folk -----------------------------------------------------------------------
	local folk = life:FindFirstChild("Folk")
	for _, m in (if folk then folk:GetChildren() else {}) do
		local id = m:GetAttribute("Folk")
		local info = if typeof(id) == "string" then (Config.Lobby.Folk :: any)[id] else nil
		local body = m:FindFirstChild("Cloak")
		if not (info and body and body:IsA("BasePart")) then
			continue
		end
		-- a name over their head
		local tag = Instance.new("BillboardGui")
		tag.Name = "FolkName"
		tag.Adornee = body
		tag.Size = UDim2.fromOffset(160, 22)
		tag.StudsOffset = Vector3.new(0, 4.3, 0)
		tag.MaxDistance = 46
		tag.LightInfluence = 0
		local name = Instance.new("TextLabel")
		name.BackgroundTransparency = 1
		name.Size = UDim2.fromScale(1, 1)
		name.FontFace = Typography.SemiBold
		name.TextSize = 14
		name.TextColor3 = UISkin.Brass
		name.TextStrokeColor3 = Color3.new(0, 0, 0)
		name.TextStrokeTransparency = 0.5
		name.Text = info.Name
		name.Parent = tag
		tag.Parent = playerGui
		table.insert(made, tag)
		-- what they say
		local bubble = Instance.new("BillboardGui")
		bubble.Name = "FolkSays"
		bubble.Adornee = body
		bubble.Size = UDim2.fromOffset(300, 84)
		bubble.StudsOffset = Vector3.new(0, 6.2, 0)
		bubble.MaxDistance = 46
		bubble.LightInfluence = 0
		bubble.Enabled = false
		local back = Instance.new("Frame")
		back.Size = UDim2.fromScale(1, 1)
		back.Parent = bubble
		UISkin.panel(back)
		local line = Instance.new("TextLabel")
		line.BackgroundTransparency = 1
		line.Position = UDim2.fromOffset(12, 8)
		line.Size = UDim2.new(1, -24, 1, -16)
		line.FontFace = Typography.Body
		line.TextSize = 15
		line.TextColor3 = UISkin.Text
		line.TextWrapped = true
		line.ZIndex = 3
		line.Parent = back
		bubble.Parent = playerGui
		table.insert(made, bubble)
		local p = prompt(body, "Talk", info.Name, 0)
		table.insert(made, p)
		local index = 0
		local shownAt = 0
		table.insert(connections, p.Triggered:Connect(function()
			index = index % #info.Lines + 1
			local text = info.Lines[index] :: string
			line.Text = text
			line.MaxVisibleGraphemes = 0
			bubble.Enabled = true
			TweenService:Create(line, TweenInfo.new(math.clamp(#text * 0.02, 0.5, 2), Enum.EasingStyle.Linear), { MaxVisibleGraphemes = #text }):Play()
			local stamp = os.clock()
			shownAt = stamp
			task.delay(6.5, function()
				if alive and shownAt == stamp then
					bubble.Enabled = false
				end
			end)
		end))
	end

	-- Chests ---------------------------------------------------------------------
	local function watchChest(name: string, attribute: string)
		local chest = life:FindFirstChild(name)
		local body = chest and chest:FindFirstChild("Body")
		if not (body and body:IsA("BasePart")) then
			return
		end
		local function refresh()
			local open = player:GetAttribute(attribute) == true
			for _, d in body:GetDescendants() do
				if d:IsA("ProximityPrompt") or d:IsA("PointLight") or d:IsA("ParticleEmitter") then
					d.Enabled = open
				end
			end
			-- the coins are gone once you have had them
			for _, d in (chest :: Instance):GetDescendants() do
				if d:IsA("BasePart") and d.Name == "Coins" then
					d.LocalTransparencyModifier = if open then 0 else 1
				end
			end
		end
		table.insert(connections, player:GetAttributeChangedSignal(attribute):Connect(refresh))
		table.insert(connections, body.DescendantAdded:Connect(function()
			task.defer(refresh)
		end))
		refresh()
	end
	watchChest("DailyChest", "DailyChestOpen")
	watchChest("SecretChest", "SecretChestOpen")

	-- Telescope ------------------------------------------------------------------
	local lookout = life:FindFirstChild("Lookout")
	local scope = lookout and lookout:FindFirstChild("Telescope")
	local far = lobby:FindFirstChild("FarLighthouse")
	local lamp = far and far:FindFirstChild("Lamp")
	local looking = false
	if scope and scope:IsA("BasePart") and lamp then
		local target = if lamp:IsA("Model") then lamp:GetPivot().Position elseif lamp:IsA("BasePart") then lamp.Position else scope.Position
		local p = prompt(scope, "Look", "Telescope", 0)
		table.insert(made, p)
		local ring = Instance.new("ScreenGui")
		ring.Name = "TelescopeGui"
		ring.IgnoreGuiInset = true
		ring.DisplayOrder = 30
		ring.Enabled = false
		-- a round view: four black bars and a soft vignette
		local vignette = Instance.new("Frame")
		vignette.BackgroundColor3 = Color3.new(0, 0, 0)
		vignette.BackgroundTransparency = 1
		vignette.Size = UDim2.fromScale(1, 1)
		vignette.Parent = ring
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 2000
		stroke.Color = Color3.new(0, 0, 0)
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		local hole = Instance.new("Frame")
		hole.AnchorPoint = Vector2.new(0.5, 0.5)
		hole.Position = UDim2.fromScale(0.5, 0.5)
		hole.Size = UDim2.fromScale(0.78, 0.78)
		hole.SizeConstraint = Enum.SizeConstraint.RelativeYY
		hole.BackgroundTransparency = 1
		hole.Parent = vignette
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = hole
		stroke.Parent = hole
		local caption = Instance.new("TextLabel")
		caption.BackgroundTransparency = 1
		caption.AnchorPoint = Vector2.new(0.5, 1)
		caption.Position = UDim2.fromScale(0.5, 0.97)
		caption.Size = UDim2.fromOffset(600, 24)
		caption.FontFace = Typography.Heading
		caption.TextSize = 20
		caption.TextColor3 = UISkin.Text
		caption.Text = "The last lighthouse. That's where the boats go."
		caption.ZIndex = 5
		caption.Parent = ring
		ring.Parent = playerGui
		table.insert(made, ring)
		table.insert(connections, p.Triggered:Connect(function()
			if looking then
				return
			end
			looking = true
			local camera = Workspace.CurrentCamera
			local oldType, oldFov = camera.CameraType, camera.FieldOfView
			local eye = scope.Position + Vector3.new(0, 0.6, 0)
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = CFrame.lookAt(eye, target)
			camera.FieldOfView = 40
			ring.Enabled = true
			TweenService:Create(camera, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { FieldOfView = 9 }):Play()
			local t0 = os.clock()
			while alive and os.clock() - t0 < Config.Lobby.TelescopeSeconds do
				-- a little hand shake
				local s = os.clock()
				camera.CFrame = CFrame.lookAt(eye, target + Vector3.new(math.sin(s * 1.3) * 1.2, math.sin(s * 1.9) * 0.8, 0))
				task.wait()
			end
			ring.Enabled = false
			camera.FieldOfView = oldFov
			camera.CameraType = if oldType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else oldType
			looking = false
		end))
	end

	return function()
		alive = false
		for _, c in connections do
			c:Disconnect()
		end
		for _, inst in made do
			inst:Destroy()
		end
	end
end

return LobbyLife
