--!nocheck
-- BuildLobbyLife: the things to see and do in the harbor. Run once in Studio (Edit); safe to
-- run again (rebuilds Workspace.Lobby.Life). Coordinates are harbor-space (L = 3200, 0, 0;
-- the sea is -X, the spawn is at 122, 5, 0).
--   Market      three stalls south of the Locker, each with a keeper you can talk to
--   Folk        the Old Salt by the fire and the Harbormaster by the boards (LobbyLife talks)
--   DailyChest  by the spawn: Brass once a day (HarborService)
--   SecretChest hidden on the north headland: Brass once ever
--   Lookout     a watchtower with a ladder and a telescope trained on the lighthouse
--   Steamer     the supply ship at anchor in the bay
--   Lights      strings of bulbs over the market and the beach path
--   beached boats, lobster pots, crates, benches by the fire
local Workspace = game:GetService("Workspace")
local RS = game:GetService("ReplicatedStorage")
local Nature = RS.Assets.Nature
local lobby = Workspace:WaitForChild("Lobby")
local O = Vector3.new(3200, 0, 0)
local old = lobby:FindFirstChild("Life")
if old then old:Destroy() end
local root = Instance.new("Folder"); root.Name = "Life"
local rng = Random.new(31)
local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { Workspace.Terrain }
terrainOnly.IgnoreWater = true
local function groundY(x, z)
	local hit = Workspace:Raycast(O + Vector3.new(x, 200, z), Vector3.new(0, -400, 0), terrainOnly)
	return hit and hit.Position.Y or 4
end
local function folder(name) local f = Instance.new("Folder"); f.Name = name; f.Parent = root; return f end
local function model(name, parent) local m = Instance.new("Model"); m.Name = name; m.Parent = parent; return m end
local function part(parent, name, size, cf, material, color, shape)
	local p = Instance.new("Part")
	p.Name = name; p.Size = size; p.CFrame = cf; p.Material = material; p.Color = color
	p.Anchored = true; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.Parent = parent
	return p
end
local WOOD = Color3.fromRGB(104, 78, 56)
local DARK = Color3.fromRGB(70, 52, 38)
local PLANK = Enum.Material.WoodPlanks
local steps = 0
local function breathe() steps += 1; if steps % 40 == 0 then task.wait() end end

local function npc(parent, name, id, cf, cloak)
	local m = Nature.Trader:Clone()
	m.Name = name
	m:ScaleTo(0.94)
	m:PivotTo(cf)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true; p.CanCollide = false; p.CanTouch = false
			if p.Name == "Cloak" then p.Color = cloak end
		end
	end
	m:SetAttribute("Folk", id)
	m.Parent = parent
	return m
end

local function chest(parent, name, cf, band)
	local m = model(name, parent)
	local body = part(m, "Body", Vector3.new(3.2, 1.8, 2.1), cf * CFrame.new(0, 0.9, 0), PLANK, Color3.fromRGB(92, 64, 42))
	part(m, "Lid", Vector3.new(3.3, 0.7, 2.2), cf * CFrame.new(0, 2.1, 0), PLANK, Color3.fromRGB(104, 72, 46))
	part(m, "LidTop", Vector3.new(3.3, 1.6, 1.6), cf * CFrame.new(0, 2.3, 0) * CFrame.Angles(0, 0, math.rad(90)), PLANK, Color3.fromRGB(104, 72, 46), Enum.PartType.Cylinder).Size = Vector3.new(3.3, 1.7, 1.7)
	for _, x in { -1.1, 1.1 } do
		part(m, "Band", Vector3.new(0.28, 2.6, 2.28), cf * CFrame.new(x, 1.35, 0), Enum.Material.Metal, band).CanCollide = false
	end
	part(m, "Lock", Vector3.new(0.5, 0.6, 0.2), cf * CFrame.new(0, 1.7, -1.12), Enum.Material.Metal, band).CanCollide = false
	m.PrimaryPart = body
	return m, body
end

-- Market ---------------------------------------------------------------------------------------
local market = folder("Market")
local folk = folder("Folk")
local AWNINGS = {
	{ Color3.fromRGB(150, 54, 44), Color3.fromRGB(222, 210, 188) },
	{ Color3.fromRGB(44, 82, 110), Color3.fromRGB(222, 210, 188) },
	{ Color3.fromRGB(58, 104, 74), Color3.fromRGB(222, 210, 188) },
}
local STALLS = {
	{ id = "Fishmonger", name = "Fishmonger", z = -84, cloak = Color3.fromRGB(64, 84, 96) },
	{ id = "Chandler", name = "Chandler", z = -98, cloak = Color3.fromRGB(110, 78, 44) },
	{ id = "Netmender", name = "Net Mender", z = -112, cloak = Color3.fromRGB(70, 92, 70) },
}
local stallTops = {}
for i, st in STALLS do
	local x = 127
	local y = groundY(x, st.z)
	local base = CFrame.new(O + Vector3.new(x, y, st.z)) * CFrame.Angles(0, math.rad(90), 0) -- front (-Z) faces the sea
	local m = model("Stall_" .. st.id, market)
	part(m, "Floor", Vector3.new(9, 2.4, 6), base * CFrame.new(0, -0.9, 0), PLANK, DARK) -- deep, so it sits on the slope
	for _, c in { { -4.2, -2.7 }, { 4.2, -2.7 }, { -4.2, 2.7 }, { 4.2, 2.7 } } do
		part(m, "Post", Vector3.new(0.45, 7.4, 0.45), base * CFrame.new(c[1], 3.7, c[2]), Enum.Material.Wood, WOOD)
	end
	for k = 0, 7 do
		local strip = part(m, "Awning", Vector3.new(1.2, 0.12, 7.2), base * CFrame.new(-4.2 + k * 1.2, 7.55, -0.3) * CFrame.Angles(math.rad(-11), 0, 0), Enum.Material.Fabric, AWNINGS[i][k % 2 + 1])
		strip.CanCollide = false
	end
	part(m, "Counter", Vector3.new(8.6, 3, 1.3), base * CFrame.new(0, 1.7, -2.4), PLANK, WOOD)
	part(m, "CounterTop", Vector3.new(9, 0.25, 1.7), base * CFrame.new(0, 3.3, -2.4), PLANK, Color3.fromRGB(126, 98, 70))
	part(m, "Back", Vector3.new(8.6, 3.4, 0.3), base * CFrame.new(0, 1.9, 2.7), PLANK, DARK)
	-- goods
	local top = base * CFrame.new(0, 3.43, -2.4)
	if st.id == "Fishmonger" then
		local ice = part(m, "Ice", Vector3.new(4.4, 0.35, 1.3), top * CFrame.new(-1.6, 0.18, 0), Enum.Material.Ice, Color3.fromRGB(214, 232, 240))
		for k = 1, 7 do
			local f = part(m, "Fish", Vector3.new(1.3, 0.28, 0.42), top * CFrame.new(-3.4 + k * 0.5, 0.5, rng:NextNumber(-0.3, 0.3)) * CFrame.Angles(0, rng:NextNumber(-0.6, 0.6) + 1.2, 0), Enum.Material.Metal, Color3.fromRGB(150, 164, 176):Lerp(Color3.fromRGB(196, 150, 120), rng:NextNumber()), Enum.PartType.Ball)
			f.Size = Vector3.new(1.3, 0.28, 0.42); f.CanCollide = false
		end
		part(m, "Scale", Vector3.new(1.1, 0.9, 1.1), top * CFrame.new(2.6, 0.45, 0), Enum.Material.Metal, Color3.fromRGB(160, 132, 80), Enum.PartType.Cylinder).CFrame = top * CFrame.new(2.6, 0.2, 0) * CFrame.Angles(0, 0, math.rad(90))
	elseif st.id == "Chandler" then
		for k = 1, 4 do
			local tin = part(m, "OilTin", Vector3.new(0.7, 0.5, 0.5), top * CFrame.new(-4.2 + k * 0.7, 0.35, 0.1) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.Metal, Color3.fromRGB(86, 50, 40), Enum.PartType.Cylinder)
			tin.CanCollide = false
		end
		for k = 1, 3 do
			local g = part(m, "Lamp", Vector3.new(0.8, 1.0, 0.8), top * CFrame.new(0.6 + k * 1.1, 0.6, 0), Enum.Material.Glass, Color3.fromRGB(255, 206, 130))
			g.Transparency = 0.3; g.CanCollide = false
			part(m, "LampCap", Vector3.new(0.9, 0.2, 0.9), g.CFrame * CFrame.new(0, 0.6, 0), Enum.Material.Metal, Color3.fromRGB(150, 120, 70)).CanCollide = false
			local flame = part(m, "Flame", Vector3.new(0.3, 0.45, 0.3), g.CFrame, Enum.Material.Neon, Color3.fromRGB(255, 190, 100)); flame.CanCollide = false
			if k == 2 then local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 184, 110); l.Range = 14; l.Brightness = 1.4; l.Parent = flame end
		end
	else
		for k = 1, 3 do
			local coil = part(m, "RopeCoil", Vector3.new(0.5, 1.5, 1.5), top * CFrame.new(-3.6 + k * 1.7, 0.27, 0) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.Fabric, Color3.fromRGB(190, 166, 120), Enum.PartType.Cylinder)
			coil.CanCollide = false
		end
		local net = part(m, "Net", Vector3.new(8.4, 3.2, 0.1), base * CFrame.new(0, 4.6, 2.5), Enum.Material.Fabric, Color3.fromRGB(96, 110, 100)); net.Transparency = 0.35; net.CanCollide = false
		for k = 1, 3 do
			local b = part(m, "Float", Vector3.new(0.9, 0.9, 0.9), base * CFrame.new(-3 + k * 1.5, 5.4 - k * 0.3, 2.3), Enum.Material.SmoothPlastic, if k % 2 == 0 then Color3.fromRGB(190, 70, 50) else Color3.fromRGB(214, 190, 120), Enum.PartType.Ball); b.CanCollide = false
		end
	end
	npc(folk, st.name, st.id, base * CFrame.new(0, 0.3, 0.6) * CFrame.Angles(0, math.rad(180), 0), st.cloak)
	stallTops[i] = (base * CFrame.new(-4.2, 7.6, -2.7)).Position
	breathe()
end

-- The Old Salt by the fire, with benches to sit on ------------------------------------------------
local fire = lobby.Props:FindFirstChild("Campfire")
local firePos = if fire then (if fire:IsA("Model") then fire:GetPivot().Position else fire.Position) else O + Vector3.new(118, 4, 40)
local seats = folder("Seats")
for k = 0, 2 do
	local a = math.rad(200 + k * 70)
	local p = firePos + Vector3.new(math.cos(a) * 9.5, 0, math.sin(a) * 9.5)
	local y = groundY(p.X - 3200, p.Z)
	local cf = CFrame.lookAt(Vector3.new(p.X, y + 1.1, p.Z), Vector3.new(firePos.X, y + 1.1, firePos.Z))
	local bench = Nature.Log.Bark:Clone()
	bench.Name = "Bench"; bench.Anchored = true; bench.CanCollide = true
	bench.Size = bench.Size * (6.5 / math.max(bench.Size.X, bench.Size.Y, bench.Size.Z))
	bench.CFrame = cf * CFrame.new(0, -0.35, 0) * CFrame.Angles(0, math.rad(90), 0)
	bench.Material = Enum.Material.Wood; bench.Color = Color3.fromRGB(110, 90, 72)
	bench.Parent = seats
	for _, sx in { -1.6, 1.6 } do
		local seat = Instance.new("Seat")
		seat.Name = "Seat"; seat.Size = Vector3.new(2, 0.4, 1.6); seat.Transparency = 1; seat.Anchored = true; seat.CanCollide = false
		seat.CFrame = cf * CFrame.new(sx, 0.35, 0)
		seat.Parent = seats
	end
end
do
	local a = math.rad(60)
	local p = firePos + Vector3.new(math.cos(a) * 8, 0, math.sin(a) * 8)
	local y = groundY(p.X - 3200, p.Z)
	npc(folk, "Old Salt", "OldSalt", CFrame.lookAt(Vector3.new(p.X, y + 0.2, p.Z), Vector3.new(firePos.X, y + 0.2, firePos.Z)) * CFrame.Angles(0, math.rad(180), 0), Color3.fromRGB(58, 62, 78))
end
-- The Harbormaster by the leaderboards
do
	local y = groundY(111, 26)
	npc(folk, "Harbormaster", "Harbormaster", CFrame.lookAt(O + Vector3.new(111, y + 0.2, 26), O + Vector3.new(122, y + 0.2, 4)) * CFrame.Angles(0, math.rad(180), 0), Color3.fromRGB(34, 52, 84))
end

-- Chests ---------------------------------------------------------------------------------------------
do
	local y = groundY(113, -13)
	local m, body = chest(root, "DailyChest", CFrame.new(O + Vector3.new(113, y, -13)) * CFrame.Angles(0, math.rad(-70), 0), Color3.fromRGB(214, 176, 96))
	local glow = Instance.new("PointLight"); glow.Name = "Glow"; glow.Color = Color3.fromRGB(255, 206, 120); glow.Range = 16; glow.Brightness = 2; glow.Parent = body
	local at = Instance.new("Attachment"); at.Position = Vector3.new(0, 1.6, 0); at.Parent = body
	local sp = Instance.new("ParticleEmitter"); sp.Name = "Sparkle"
	sp.Texture = "rbxasset://textures/particles/sparkles_main.dds"; sp.Color = ColorSequence.new(Color3.fromRGB(255, 220, 140))
	sp.LightEmission = 1; sp.Rate = 7; sp.Lifetime = NumberRange.new(1.2, 2); sp.Speed = NumberRange.new(1.5, 3); sp.SpreadAngle = Vector2.new(40, 40)
	sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) }); sp.Parent = at
	local sign = part(m, "Sign", Vector3.new(3.4, 1.3, 0.2), body.CFrame * CFrame.new(0, 3.6, 0), PLANK, DARK); sign.CanCollide = false
	part(m, "SignPost", Vector3.new(0.3, 2.4, 0.3), body.CFrame * CFrame.new(0, 2.2, 1.2), Enum.Material.Wood, WOOD).CanCollide = false
	sign.CFrame = body.CFrame * CFrame.new(0, 3.7, 1.2)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local g = Instance.new("SurfaceGui"); g.Face = face; g.PixelsPerStud = 50; g.Parent = sign
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Size = UDim2.fromScale(1, 1); t.Text = "DAILY CHEST"
		t.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold); t.TextScaled = true; t.TextColor3 = Color3.fromRGB(226, 190, 120); t.Parent = g
		local pad = Instance.new("UIPadding"); pad.PaddingLeft = UDim.new(0.08, 0); pad.PaddingRight = UDim.new(0.08, 0); pad.PaddingTop = UDim.new(0.2, 0); pad.PaddingBottom = UDim.new(0.2, 0); pad.Parent = t
	end
end
local secretAt
do
	-- tucked among the boulders on the north headland, out of sight of the beach
	local best
	for x = 52, 96, 4 do
		for z = 222, 262, 4 do
			local hit = Workspace:Raycast(O + Vector3.new(x, 200, z), Vector3.new(0, -400, 0), terrainOnly)
			if hit and hit.Normal.Y > 0.9 and hit.Position.Y > 8 and (not best or hit.Position.Y > best.Y) then best = hit.Position end
		end
	end
	best = best or (O + Vector3.new(72, groundY(72, 240), 240))
	secretAt = best
	local m, body = chest(root, "SecretChest", CFrame.new(best) * CFrame.Angles(0, math.rad(200), 0), Color3.fromRGB(120, 150, 150))
	local glow = Instance.new("PointLight"); glow.Name = "Glow"; glow.Color = Color3.fromRGB(150, 230, 220); glow.Range = 10; glow.Brightness = 1.2; glow.Parent = body
end

-- Lookout ---------------------------------------------------------------------------------------------
do
	local x, z = 112, -138
	local y = groundY(x, z)
	local base = CFrame.new(O + Vector3.new(x, y, z))
	local m = model("Lookout", root)
	local H = 17
	for _, c in { { -3.5, -3.5 }, { 3.5, -3.5 }, { -3.5, 3.5 }, { 3.5, 3.5 } } do
		part(m, "Leg", Vector3.new(0.8, H + 2, 0.8), base * CFrame.new(c[1], (H + 2) / 2 - 2, c[2]), Enum.Material.Wood, WOOD)
	end
	for _, h in { 5, 11 } do
		for k = 0, 3 do
			local brace = part(m, "Brace", Vector3.new(10.4, 0.35, 0.35), base * CFrame.Angles(0, math.rad(k * 90), 0) * CFrame.new(0, h, 3.5) * CFrame.Angles(0, 0, math.rad(if (k + h) % 2 == 0 then 28 else -28)), Enum.Material.Wood, DARK)
			brace.CanCollide = false
		end
	end
	-- deck, with a hatch where the ladder comes up
	part(m, "Deck", Vector3.new(9, 0.5, 6), base * CFrame.new(0, H, -1.5), PLANK, WOOD)
	part(m, "Deck", Vector3.new(6, 0.5, 3), base * CFrame.new(-1.5, H, 3), PLANK, WOOD)
	for k = 0, 3 do
		local side = base * CFrame.Angles(0, math.rad(k * 90), 0)
		part(m, "Rail", Vector3.new(9, 0.3, 0.3), side * CFrame.new(0, H + 3.2, 4.4), Enum.Material.Wood, DARK)
		for _, px in { -4.4, 0, 4.4 } do
			part(m, "RailPost", Vector3.new(0.3, 3.2, 0.3), side * CFrame.new(px, H + 1.6, 4.4), Enum.Material.Wood, DARK)
		end
	end
	for k = 0, 3 do
		local roof = part(m, "Roof", Vector3.new(10.5, 0.3, 6.2), base * CFrame.Angles(0, math.rad(k * 90), 0) * CFrame.new(0, H + 8.2, 2.7) * CFrame.Angles(math.rad(32), 0, 0), PLANK, Color3.fromRGB(60, 48, 40))
		roof.CanCollide = false
	end
	for _, c in { { -4.2, -4.2 }, { 4.2, -4.2 }, { -4.2, 4.2 }, { 4.2, 4.2 } } do
		part(m, "RoofPost", Vector3.new(0.35, 7, 0.35), base * CFrame.new(c[1], H + 3.5, c[2]), Enum.Material.Wood, WOOD)
	end
	local ladder = Instance.new("TrussPart")
	ladder.Name = "Ladder"; ladder.Anchored = true; ladder.Size = Vector3.new(2, H + 2, 2); ladder.Color = WOOD; ladder.Material = Enum.Material.Wood
	ladder.CFrame = base * CFrame.new(3, (H + 2) / 2 - 0.5, 3)
	ladder.Parent = m
	-- telescope on the seaward rail
	local tri = base * CFrame.new(-3.2, H + 0.25, 0)
	for k = 0, 2 do
		part(m, "Tripod", Vector3.new(0.18, 3.6, 0.18), tri * CFrame.Angles(0, math.rad(k * 120), 0) * CFrame.new(0, 1.7, 0.5) * CFrame.Angles(math.rad(16), 0, 0), Enum.Material.Metal, Color3.fromRGB(60, 50, 40)).CanCollide = false
	end
	local scope = part(m, "Telescope", Vector3.new(3.4, 0.5, 0.5), tri * CFrame.new(-0.6, 3.6, 0) * CFrame.Angles(0, 0, math.rad(-6)), Enum.Material.Metal, Color3.fromRGB(176, 140, 78), Enum.PartType.Cylinder)
	scope.CanCollide = false
	part(m, "ScopeEnd", Vector3.new(0.5, 0.66, 0.66), scope.CFrame * CFrame.new(-1.7, 0, 0), Enum.Material.Metal, Color3.fromRGB(120, 94, 54), Enum.PartType.Cylinder).CanCollide = false
	local lamp = part(m, "Lantern", Vector3.new(0.9, 1.1, 0.9), base * CFrame.new(0, H + 6.3, 0), Enum.Material.Neon, Color3.fromRGB(255, 190, 110)); lamp.CanCollide = false
	local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 184, 110); l.Range = 26; l.Brightness = 1.6; l.Parent = lamp
	m.PrimaryPart = scope
end

-- The steamer at anchor ----------------------------------------------------------------------------------
do
	local ship = RS.Assets.ReliefShip:Clone()
	ship.Name = "Steamer"
	for _, d in ship:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			if d.Name == "Foam" then d:Destroy() else d.Rate = 5 end
		elseif d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	ship:PivotTo(CFrame.new(O + Vector3.new(-175, 0, -165)) * CFrame.Angles(0, math.rad(-38), 0))
	ship.Parent = root
	-- anchor chain off the bow
	local bow = ship:GetPivot() * CFrame.new(-33, 5, 0)
	local chain = part(root, "AnchorChain", Vector3.new(0.3, 16, 0.3), CFrame.lookAt(bow.Position, bow.Position + Vector3.new(-6, -14, 3)) * CFrame.Angles(math.rad(90), 0, 0) * CFrame.new(0, -8, 0), Enum.Material.Metal, Color3.fromRGB(40, 40, 44))
	chain.CanCollide = false
end

-- Strings of lights -----------------------------------------------------------------------------------------
local lights = folder("Lights")
local function pole(x, z, h)
	local y = groundY(x, z)
	local p = part(lights, "Pole", Vector3.new(0.4, h, 0.4), CFrame.new(O + Vector3.new(x, y + h / 2 - 0.5, z)), Enum.Material.Wood, DARK)
	return p.Position + Vector3.new(0, h / 2, 0)
end
local BULBS = { Color3.fromRGB(255, 196, 120), Color3.fromRGB(255, 170, 96), Color3.fromRGB(255, 220, 160) }
local function string_(a, b, n)
	local sag = (a - b).Magnitude * 0.09
	local prev = a
	for k = 1, n do
		local t = k / (n + 1)
		local p = a:Lerp(b, t) - Vector3.new(0, math.sin(t * math.pi) * sag, 0)
		local wire = part(lights, "Wire", Vector3.new(0.07, 0.07, (p - prev).Magnitude), CFrame.lookAt((p + prev) / 2, p), Enum.Material.Fabric, Color3.fromRGB(30, 28, 26)); wire.CanCollide = false; wire.CastShadow = false
		local bulb = part(lights, "Bulb", Vector3.new(0.38, 0.38, 0.38), CFrame.new(p - Vector3.new(0, 0.25, 0)), Enum.Material.Neon, BULBS[k % 3 + 1], Enum.PartType.Ball); bulb.CanCollide = false; bulb.CastShadow = false
		if k % 4 == 2 then local l = Instance.new("PointLight"); l.Color = bulb.Color; l.Range = 13; l.Brightness = 0.9; l.Shadows = false; l.Parent = bulb end
		prev = p
		breathe()
	end
	local wire = part(lights, "Wire", Vector3.new(0.07, 0.07, (b - prev).Magnitude), CFrame.lookAt((b + prev) / 2, b), Enum.Material.Fabric, Color3.fromRGB(30, 28, 26)); wire.CanCollide = false; wire.CastShadow = false
end
local p0 = pole(119, -30, 13)
local p1 = pole(119, -72, 13)
local p2 = pole(119, -124, 13)
local p3 = pole(118, 20, 13)
local p4 = pole(118, 62, 13)
string_(p0, p1, 11); string_(p1, p2, 13); string_(p0, p3, 13); string_(p3, p4, 11)
for i = 1, 3 do string_(if i == 1 then p1 else p2, stallTops[i], 5) end

-- Beached boats, pots, crates ---------------------------------------------------------------------------------
local props = folder("Props")
local boat = lobby.Boats:FindFirstChild("Boat1")
if boat then
	for i, at in { { 108, -52, 0.5, 14 }, { 106, 78, -0.7, -12 } } do
		local c = boat:Clone()
		c.Name = "BeachedBoat"
		for k in c:GetAttributes() do c:SetAttribute(k, nil) end
		for _, d in c:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				if d.Name == "Zone" or d.Name == "Exit" or d.Transparency >= 1 or d.Material == Enum.Material.Neon then d:Destroy() end
			elseif d:IsA("ProximityPrompt") or d:IsA("Script") or d:IsA("BillboardGui") or d:IsA("Seat") then
				d:Destroy()
			end
		end
		local y = groundY(at[1], at[2])
		local cf, size = c:GetBoundingBox()
		c:PivotTo(CFrame.new(O + Vector3.new(at[1], y + (c:GetPivot().Position.Y - (cf.Position.Y - size.Y / 2)) - 0.5, at[2])) * CFrame.Angles(0, at[3], 0) * CFrame.Angles(0, 0, math.rad(at[4])))
		c.Parent = props
	end
end
for i = 1, 9 do
	local x, z = 104 + rng:NextNumber(0, 8), 96 + rng:NextNumber(-10, 10)
	local y = groundY(x, z)
	local m = model("LobsterPot", props)
	local cf = CFrame.new(O + Vector3.new(x, y + 0.7 + (if i > 6 then 1.3 else 0), z)) * CFrame.Angles(0, rng:NextNumber(0, 3), 0)
	local cage = part(m, "Cage", Vector3.new(2.4, 1.3, 1.6), cf, Enum.Material.Fabric, Color3.fromRGB(110, 100, 78)); cage.Transparency = 0.4
	for _, s in { -1.15, 1.15 } do part(m, "Frame", Vector3.new(0.15, 1.4, 1.7), cf * CFrame.new(s, 0, 0), Enum.Material.Wood, DARK).CanCollide = false end
	part(m, "Frame", Vector3.new(2.4, 0.15, 0.15), cf * CFrame.new(0, 0.65, 0.78), Enum.Material.Wood, DARK).CanCollide = false
	part(m, "Frame", Vector3.new(2.4, 0.15, 0.15), cf * CFrame.new(0, 0.65, -0.78), Enum.Material.Wood, DARK).CanCollide = false
end
for i = 1, 8 do
	local x, z = 122 + rng:NextNumber(-3, 3), -124 + rng:NextNumber(-4, 4)
	local y = groundY(x, z)
	local s = rng:NextNumber(2, 3)
	if i % 3 == 0 then
		part(props, "Barrel", Vector3.new(3, 2.2, 2.2), CFrame.new(O + Vector3.new(x, y + 1.5, z)) * CFrame.Angles(0, 0, math.rad(90)), Enum.Material.Wood, Color3.fromRGB(96, 70, 48), Enum.PartType.Cylinder)
	else
		part(props, "Crate", Vector3.new(s, s, s), CFrame.new(O + Vector3.new(x, y + s / 2, z)) * CFrame.Angles(0, rng:NextNumber(0, 1.5), 0), PLANK, Color3.fromRGB(120, 92, 62))
	end
end

-- everything wooden here is the same weathered timber as the dock
for _, p in root:GetDescendants() do
	if p:IsA("BasePart") and p.Material == PLANK and not p:IsDescendantOf(props) then
		p.MaterialVariant = "Driftwood"
	end
end
root.Parent = lobby
local n = 0
for _, d in root:GetDescendants() do if d:IsA("BasePart") then n += 1 end end
return ("parts %d, fire at (%d,%d,%d), secret at (%d,%d,%d)"):format(n, firePos.X - 3200, firePos.Y, firePos.Z, secretAt.X - 3200, secretAt.Y, secretAt.Z)
