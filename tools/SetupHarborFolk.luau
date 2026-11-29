--!nocheck
-- SetupHarborFolk: brings the Blender townsperson (assets/nature/HarborFolk2.fbx) into
-- ReplicatedStorage.Assets.HarborFolk, ready for LobbyFolk to clone, dress and animate.
-- Run once in Studio (Edit); safe to run again.
-- The figure comes in as separate parts standing at the origin facing -Z. Every part gets:
--   Kind   Body, Head, UpperArm, LowerArm, Thigh or Shin
--   Joint  the point (in the figure's own space) it turns about: shoulder, elbow, hip, knee, neck
--   Up     for forearms and shins (and what they carry): the joint above, which moves them too
local RS = game:GetService("ReplicatedStorage")
local ASSET = 108802033183327
local old = RS.Assets:FindFirstChild("HarborFolk")
if old then old:Destroy() end
local loaded = game:GetService("InsertService"):LoadAsset(ASSET)
local m = Instance.new("Model")
m.Name = "HarborFolk"
local M = Enum.Material
local materials = {
	Coat = M.Fabric, Scarf = M.Fabric, HatKnit = M.Fabric, HatFlat = M.Fabric, Hair = M.Fabric, Beard = M.Fabric, Moustache = M.Fabric,
	UpperArmL = M.Fabric, UpperArmR = M.Fabric, ForearmL = M.Fabric, ForearmR = M.Fabric, ThighL = M.Fabric, ThighR = M.Fabric,
	Belt = M.Leather, Brass = M.Metal, Lantern = M.Metal, LanternGlass = M.Neon, Basket = M.Wood, Pipe = M.Wood,
}
for _, d in loaded:GetDescendants() do
	if d:IsA("MeshPart") then
		d.Anchored = true; d.CanCollide = false; d.CanTouch = false; d.CanQuery = false
		d.Material = materials[d.Name] or M.SmoothPlastic
		d.CastShadow = d.Name == "Coat" or d.Name == "Head" or d.Name:sub(1, 3) == "Hat" or d.Name:sub(1, 5) == "Thigh" or d.Name:sub(1, 4) == "Boot"
		d.Parent = m
	end
end
loaded:Destroy()
m.WorldPivot = CFrame.new()
-- joints, as modelled (Blender x, y, z -> Roblox -x, z, y)
local SHOULDER = Vector3.new(0.8, 4.12, 0)
local ELBOW = Vector3.new(0.82, 3.3, 0)
local HIP = Vector3.new(0.3, 2.4, 0)
local KNEE = Vector3.new(0.3, 1.32, 0)
local NECK = Vector3.new(0, 4.52, 0)
local kinds = {
	UpperArm = { "UpperArm", SHOULDER }, Forearm = { "LowerArm", ELBOW, SHOULDER }, Hand = { "LowerArm", ELBOW, SHOULDER },
	Basket = { "LowerArm", ELBOW, SHOULDER }, Fish = { "LowerArm", ELBOW, SHOULDER },
	Lantern = { "LowerArm", ELBOW, SHOULDER }, LanternGlass = { "LowerArm", ELBOW, SHOULDER },
	Thigh = { "Thigh", HIP }, Boot = { "Shin", KNEE, HIP },
	Head = { "Head", NECK }, Eyes = { "Head", NECK }, Hair = { "Head", NECK }, Beard = { "Head", NECK }, Moustache = { "Head", NECK },
	Pipe = { "Head", NECK }, HatSouwester = { "Head", NECK }, HatKnit = { "Head", NECK }, HatFlat = { "Head", NECK },
}
local out = {}
for _, p in m:GetChildren() do
	local k = kinds[p.Name] or kinds[p.Name:sub(1, -2)]
	if k then
		-- which side a limb is on is read off where it actually landed
		local side = if k[1] == "Head" then 1 else math.sign(p.Position.X)
		local function sided(v) return Vector3.new(v.X * side, v.Y, v.Z) end
		p:SetAttribute("Kind", k[1])
		p:SetAttribute("Joint", sided(k[2]))
		if k[3] then p:SetAttribute("Up", sided(k[3])) end
	else
		p:SetAttribute("Kind", "Body")
	end
	table.insert(out, ("%s %s (%.2f, %.2f, %.2f)"):format(p.Name, p:GetAttribute("Kind"), p.Position.X, p.Position.Y, p.Position.Z))
end
m:SetAttribute("Hip", HIP.Y)
m.Parent = RS.Assets
table.sort(out)
return table.concat(out, "\n")
