-- Copies script sources into Studio from a "sync image": a PNG whose pixels hold a JSON table
-- of { "SH/Name" | "SV/Name" | "CL/Name" = source } (made by Claude's pack.py and uploaded as
-- a Decal). Paste into the command bar / MCP with the decal's asset id. Reports each script's
-- old and new size; scripts that don't exist yet are created as ModuleScripts.
local DECAL_ID = 0
local IS = game:GetService("InsertService")
local AS = game:GetService("AssetService")
local m = IS:LoadAsset(DECAL_ID)
local tex = m:FindFirstChildWhichIsA("Decal", true).Texture
m:Destroy()
local img = AS:CreateEditableImageAsync(Content.fromAssetId(tonumber(tex:match("%d+"))))
local size = img.Size
local buf = img:ReadPixelsBuffer(Vector2.zero, size)
local n = size.X * size.Y
local out = buffer.create(n * 3)
for i = 0, n - 1 do
	buffer.writeu8(out, i * 3, buffer.readu8(buf, i * 4))
	buffer.writeu8(out, i * 3 + 1, buffer.readu8(buf, i * 4 + 1))
	buffer.writeu8(out, i * 3 + 2, buffer.readu8(buf, i * 4 + 2))
end
local len = buffer.readu32(out, 0)
len = bit32.byteswap(len)
local data = game:GetService("HttpService"):JSONDecode(buffer.readstring(out, 8, len))
local C
for _, d in game.StarterPlayer.StarterPlayerScripts:GetDescendants() do
	if d.Name == "Main" and d:IsA("LocalScript") then
		C = d.Parent
	end
end
local roots = { SH = game.ReplicatedStorage.Shared, SV = game.ServerScriptService.Server, CL = C }
local res = {}
for key, source in data do
	local where, name = key:match("^(%u+)/(.+)$")
	local root = roots[where]
	if root then
		local s = root:FindFirstChild(name)
		local before = if s then #s.Source else -1
		if not s then
			s = Instance.new("ModuleScript")
			s.Name = name
			s.Parent = root
		end
		s.Source = source
		table.insert(res, `{key} {before}->{#source}`)
	end
end
table.sort(res)
return table.concat(res, "\n")
