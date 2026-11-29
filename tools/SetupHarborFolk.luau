--!nocheck
-- SetupHarborFolk: brings the Blender townsperson (assets/nature/HarborFolk.fbx) into
-- ReplicatedStorage.Assets.HarborFolk, ready for LobbyFolk to clone and walk about.
-- Run once in Studio (Edit); safe to run again.
-- The figure comes in as separate parts (Torso, Head, Beard, three hats, arms, hands, legs,
-- boots) standing at the origin facing -Z. Each limb part gets a "Joint" attribute: the point
-- (in the figure's own space) it swings about. LobbyFolk does the walking.
local RS = game:GetService("ReplicatedStorage")
local ASSET = 137844851508533
local old = RS.Assets:FindFirstChild("HarborFolk")
if old then old:Destroy() end
local loaded = game:GetService("InsertService"):LoadAsset(ASSET)
local m = Instance.new("Model")
m.Name = "HarborFolk"
for _, d in loaded:GetDescendants() do
	if d:IsA("MeshPart") then
		d.Anchored = true; d.CanCollide = false; d.CanTouch = false; d.CanQuery = false
		d.Material = Enum.Material.SmoothPlastic
		d.Parent = m
	end
end
loaded:Destroy()
m.WorldPivot = CFrame.new()
-- joints, as modelled (Blender x, y, z -> Roblox -x, z, y)
local SHOULDER_Y, HIP_Y, NECK_Y = 4.1, 2.35, 4.5
local joints = {
	ArmL = Vector3.new(0.8, SHOULDER_Y, 0), HandL = Vector3.new(0.8, SHOULDER_Y, 0),
	ArmR = Vector3.new(-0.8, SHOULDER_Y, 0), HandR = Vector3.new(-0.8, SHOULDER_Y, 0),
	LegL = Vector3.new(0.3, HIP_Y, 0), BootL = Vector3.new(0.3, HIP_Y, 0),
	LegR = Vector3.new(-0.3, HIP_Y, 0), BootR = Vector3.new(-0.3, HIP_Y, 0),
	Head = Vector3.new(0, NECK_Y, 0), Beard = Vector3.new(0, NECK_Y, 0),
	HatSouwester = Vector3.new(0, NECK_Y, 0), HatKnit = Vector3.new(0, NECK_Y, 0), HatFlat = Vector3.new(0, NECK_Y, 0),
}
local out = {}
for _, p in m:GetChildren() do
	local j = joints[p.Name]
	if j then
		-- which side a limb is on is read off where it actually landed
		if p.Name:sub(1, 3) == "Arm" or p.Name:sub(1, 4) == "Hand" or p.Name:sub(1, 3) == "Leg" or p.Name:sub(1, 4) == "Boot" then
			j = Vector3.new(math.abs(j.X) * math.sign(p.Position.X), j.Y, j.Z)
		end
		p:SetAttribute("Joint", j)
	end
	table.insert(out, ("%s (%.2f, %.2f, %.2f)"):format(p.Name, p.Position.X, p.Position.Y, p.Position.Z))
end
m.Parent = RS.Assets
table.sort(out)
return table.concat(out, "\n")
