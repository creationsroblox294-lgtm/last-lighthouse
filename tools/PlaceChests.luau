--!nocheck
-- PlaceChests: swaps the harbor's two block chests for the Blender sea chest (assets/nature/
-- SeaChest.fbx, LastLighthouse_Nature.blend). Run once in Studio (Edit) after BuildLobbyLife;
-- safe to run again. The template is kept in ReplicatedStorage.Assets.SeaChest.
--   DailyChest   brass-bound, lid thrown back, heaped with coins (LobbyLife hides the coins
--                for a player who has already opened it today)
--   SecretChest  closed, iron gone green from the sea
-- Each chest keeps its invisible "Body" part: the prompt, glow and sparkle live on it.
local RS = game:GetService("ReplicatedStorage")
local ASSET = 113802408562647
local H, G, D = 1.7, 0.035, 2.1 -- as modelled: body height, lid gap, depth (hinge at the back top edge)

local template = RS.Assets:FindFirstChild("SeaChest")
if not template then
	local loaded = game:GetService("InsertService"):LoadAsset(ASSET)
	template = Instance.new("Model")
	template.Name = "SeaChest"
	for _, d in loaded:GetDescendants() do
		if d:IsA("MeshPart") then
			d.Anchored = true; d.CanCollide = false; d.CanTouch = false; d.CanQuery = false
			d.Parent = template
		end
	end
	loaded:Destroy()
	template.WorldPivot = CFrame.new()
	template.Parent = RS.Assets
end

local function dress(chest: Model, look)
	local body = chest:FindFirstChild("Body")
	if not body then return "no Body in " .. chest.Name end
	for _, c in chest:GetChildren() do
		if c ~= body and (c.Name == "Lid" or c.Name == "LidTop" or c.Name == "Band" or c.Name == "Lock" or c.Name == "Mesh") then c:Destroy() end
	end
	body.Transparency = 1
	body.CastShadow = false
	local base = body.CFrame * CFrame.new(0, -body.Size.Y / 2, 0) -- bottom centre, front is -Z
	local m = template:Clone()
	m.Name = "Mesh"
	m:PivotTo(base)
	for _, p in m:GetChildren() do
		if p.Name == "BodyWood" or p.Name == "LidWood" then
			p.Material = Enum.Material.Wood; p.Color = look.Wood
		elseif p.Name == "Inner" then
			p.Material = Enum.Material.SmoothPlastic; p.Color = Color3.fromRGB(16, 12, 10); p.CastShadow = false
			if look.Open then -- drop the liner so the heap of coins stands clear of it
				p.Size = Vector3.new(p.Size.X, 0.8, p.Size.Z)
				p.CFrame = base * CFrame.new(0, 0.5, 0)
			end
		elseif p.Name == "BodyMetal" or p.Name == "LidMetal" then
			p.Material = look.MetalMaterial; p.Color = look.Metal
		elseif p.Name == "Coins" then
			if look.Open then
				p.Material = Enum.Material.Metal; p.Color = Color3.fromRGB(226, 176, 70); p.Reflectance = 0.2
			else
				p:Destroy()
			end
		end
	end
	if look.Open then
		local hinge = base * CFrame.new(0, H + G, D / 2)
		local swing = hinge * CFrame.Angles(math.rad(look.Open), 0, 0) * hinge:Inverse()
		for _, name in { "LidWood", "LidMetal" } do
			local p = m:FindFirstChild(name)
			if p then p.CFrame = swing * p.CFrame end
		end
	end
	m.Parent = chest
	return chest.Name .. " ok"
end

local life = workspace.Lobby.Life
local out = {}
table.insert(out, dress(life.DailyChest, { Wood = Color3.fromRGB(104, 72, 46), Metal = Color3.fromRGB(150, 112, 52), MetalMaterial = Enum.Material.Metal, Open = 62 }))
table.insert(out, dress(life.SecretChest, { Wood = Color3.fromRGB(78, 62, 50), Metal = Color3.fromRGB(86, 122, 112), MetalMaterial = Enum.Material.CorrodedMetal }))
-- the daily chest's sign sat on the old lid: stand it behind the chest, clear of the open lid
local sign = life.DailyChest:FindFirstChild("Sign")
local post = life.DailyChest:FindFirstChild("SignPost")
local body = life.DailyChest.Body
if sign and post then
	post.Size = Vector3.new(0.3, 5.4, 0.3)
	post.CFrame = body.CFrame * CFrame.new(0, 1.8, 3.2)
	sign.CFrame = body.CFrame * CFrame.new(0, 4.6, 3.2)
end
return table.concat(out, ", ")
