--!nocheck
-- harness.luau - runs the arena Luau scripts OUTSIDE Studio, in Lune, against a small mock of the Roblox API
-- (instances, attributes, Clone, Raycast on boxes, Random, math.noise, task.wait). It catches script errors before they
-- reach a real place and writes the built arenas to JSON, which render_arenas.py turns into preview pictures.
--   lune run tools/preview/harness.luau <StealAnEgg dir> <out.json>
--   lune run tools/preview/harness.luau <StealAnEgg dir> <out dir> map     (texture-free map file, see make_map below)
-- The mock is not Roblox: Random and math.noise give different (but equally distributed) numbers, so the layout in
-- Studio differs in detail from the preview, not in kind.
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local process = require("@lune/process")

local ROOT = process.args[1] or "."
local OUT = process.args[2] or "arenas.json"          -- test: the JSON for render_arenas.py; map: the output folder
local MODE = process.args[3] or "test"                -- "map": also write StealAnEgg_Arenas.rbxl / .rbxm
local Vector3, CFrame, Color3, Enum = roblox.Vector3, roblox.CFrame, roblox.Color3, roblox.Enum

---------------------------------------------------------------------------------------------------- mock instances
local SUPER = {
	Part = "BasePart", MeshPart = "BasePart", BasePart = "PVInstance", Model = "PVInstance", PVInstance = "Instance",
	Workspace = "Model", Camera = "Instance", Folder = "Instance", Configuration = "Instance",
	SpawnLocation = "Part", ProximityPrompt = "Instance", Attachment = "Instance",
	Texture = "Decal", Decal = "FaceInstance", FaceInstance = "Instance",
	ModuleScript = "LuaSourceContainer", LocalScript = "Script", Script = "BaseScript", BaseScript = "LuaSourceContainer",
	LuaSourceContainer = "Instance", SurfaceGui = "LayerCollector", LayerCollector = "GuiBase2d", GuiBase2d = "Instance",
	TextLabel = "GuiObject", GuiObject = "GuiBase2d", ParticleEmitter = "Instance", PointLight = "Light", Light = "Instance",
	Atmosphere = "Instance", ColorCorrectionEffect = "PostEffect", BloomEffect = "PostEffect", SunRaysEffect = "PostEffect",
	PostEffect = "Instance", DataModel = "Instance", ServerStorage = "Instance", ReplicatedStorage = "Instance",
	Lighting = "Instance", StarterPlayer = "Instance", StarterPlayerScripts = "Instance", InsertService = "Instance",
}
local function isA(cls, target)
	while cls do if cls == target then return true end cls = SUPER[cls] end
	return false
end
local function partDefaults()
	return { Size = Vector3.new(4, 1, 2), CFrame = CFrame.new(), Color = Color3.fromRGB(163, 162, 165), Anchored = false,
		CanCollide = true, CanQuery = true, CanTouch = true, CastShadow = true, Transparency = 0, Reflectance = 0,
		Material = Enum.Material.Plastic, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }
end
local DEFAULTS = {
	Part = partDefaults, MeshPart = function() local t = partDefaults() t.MeshId = "" t.CollisionFidelity = Enum.CollisionFidelity.Default return t end,
	Texture = function() return { Texture = "", Face = Enum.NormalId.Front, StudsPerTileU = 2, StudsPerTileV = 2, OffsetStudsU = 0,
		OffsetStudsV = 0, ZIndex = 1, Color3 = Color3.new(1, 1, 1), Transparency = 0 } end,
	Model = function() return { WorldPivot = CFrame.new() } end,
	Workspace = function() return { WorldPivot = CFrame.new() } end,
	ModuleScript = function() return { Source = "" } end, LocalScript = function() return { Source = "" } end,
	Camera = function() return { CameraType = Enum.CameraType.Fixed, CFrame = CFrame.new() } end,
	SpawnLocation = function() local t = partDefaults() t.Neutral = true t.Duration = 10 t.Enabled = true return t end,
	ProximityPrompt = function() return { ActionText = "Interact", ObjectText = "", HoldDuration = 0, MaxActivationDistance = 10,
		RequiresLineOfSight = true, KeyboardKeyCode = Enum.KeyCode.E } end,
	Attachment = function() return { CFrame = CFrame.new() } end,
	Lighting = function() return { ClockTime = 14, Brightness = 2, Ambient = Color3.new(0, 0, 0), OutdoorAmbient = Color3.fromRGB(128, 128, 128),
		ExposureCompensation = 0 } end,
	Atmosphere = function() return { Density = 0.3, Color = Color3.fromRGB(199, 199, 199), Decay = Color3.fromRGB(106, 112, 125), Haze = 0, Glare = 0, Offset = 0 } end,
	ColorCorrectionEffect = function() return { TintColor = Color3.new(1, 1, 1), Saturation = 0, Contrast = 0, Brightness = 0 } end,
	BloomEffect = function() return { Intensity = 1, Size = 24, Threshold = 2 } end,
	SunRaysEffect = function() return { Intensity = 0.25, Spread = 1 } end,
}

local METHODS = {}
local MT = {}
local created = 0
local function bump(o)
	while o do rawset(o, "_ver", rawget(o, "_ver") + 1) o = rawget(o, "_p") end
end
local function newObj(cls)
	local d = DEFAULTS[cls]
	local o = { _c = cls, _n = cls, _p = nil, _ch = {}, _props = d and d() or {}, _attrs = {}, _ver = 0 }
	created += 1
	return setmetatable(o, MT)
end
local function setParent(o, p)
	local old = rawget(o, "_p")
	if old == p then return end
	if old then
		local ch = rawget(old, "_ch")
		for i = #ch, 1, -1 do if ch[i] == o then table.remove(ch, i) break end end
		bump(old)
	end
	rawset(o, "_p", p)
	if p then table.insert(rawget(p, "_ch"), o) bump(p) end
end
MT.__index = function(o, k)
	if k == "Name" then return rawget(o, "_n") end
	if k == "ClassName" then return rawget(o, "_c") end
	if k == "Parent" then return rawget(o, "_p") end
	local m = METHODS[k]
	if m then return m end
	local props = rawget(o, "_props")
	if k == "Position" and props.CFrame then return props.CFrame.Position end
	local v = props[k]
	if v ~= nil then return v end
	for _, c in ipairs(rawget(o, "_ch")) do if rawget(c, "_n") == k then return c end end
	error(("mock: %s is not a valid member of %s %q"):format(tostring(k), rawget(o, "_c"), rawget(o, "_n")), 2)
end
MT.__newindex = function(o, k, v)
	if k == "Parent" then setParent(o, v) return end
	if k == "Name" then rawset(o, "_n", v) return end
	local props = rawget(o, "_props")
	if k == "Position" then
		local cf = props.CFrame
		props.CFrame = cf - cf.Position + v
		bump(o)
		return
	end
	if k == "Size" and isA(rawget(o, "_c"), "BasePart") then
		assert(v.X > 0 and v.Y > 0 and v.Z > 0, ("mock: non-positive Size %s on %s"):format(tostring(v), rawget(o, "_n")))
	end
	props[k] = v
	if k == "CFrame" or k == "Size" or k == "CanQuery" then bump(o) end
end
MT.__tostring = function(o) return rawget(o, "_n") end
MT.__type = "Instance"

function METHODS.GetChildren(o) return table.clone(rawget(o, "_ch")) end
function METHODS.GetDescendants(o)
	local out = {}
	local function walk(x) for _, c in ipairs(rawget(x, "_ch")) do table.insert(out, c) walk(c) end end
	walk(o)
	return out
end
function METHODS.FindFirstChild(o, name, rec)
	for _, c in ipairs(rawget(o, "_ch")) do if rawget(c, "_n") == name then return c end end
	if rec then for _, c in ipairs(rawget(o, "_ch")) do local r = METHODS.FindFirstChild(c, name, true) if r then return r end end end
	return nil
end
function METHODS.FindFirstChildWhichIsA(o, cls, rec)
	for _, c in ipairs(rawget(o, "_ch")) do if isA(rawget(c, "_c"), cls) then return c end end
	if rec then for _, c in ipairs(rawget(o, "_ch")) do local r = METHODS.FindFirstChildWhichIsA(c, cls, true) if r then return r end end end
	return nil
end
function METHODS.FindFirstChildOfClass(o, cls)
	for _, c in ipairs(rawget(o, "_ch")) do if rawget(c, "_c") == cls then return c end end
	return nil
end
function METHODS.WaitForChild(o, name) return METHODS.FindFirstChild(o, name) or error("mock: WaitForChild would hang on " .. name) end
function METHODS.IsA(o, cls) return isA(rawget(o, "_c"), cls) end
function METHODS.SetAttribute(o, k, v) rawget(o, "_attrs")[k] = v end
function METHODS.GetAttribute(o, k) return rawget(o, "_attrs")[k] end
function METHODS.GetAttributes(o) return table.clone(rawget(o, "_attrs")) end
function METHODS.Destroy(o) setParent(o, nil) end
function METHODS.GetFullName(o)
	local t = {} local x = o
	while x and rawget(x, "_c") ~= "DataModel" do table.insert(t, 1, rawget(x, "_n")) x = rawget(x, "_p") end
	return table.concat(t, ".")
end
function METHODS.Clone(o)
	local c = newObj(rawget(o, "_c"))
	rawset(c, "_n", rawget(o, "_n"))
	rawset(c, "_props", table.clone(rawget(o, "_props")))
	rawset(c, "_attrs", table.clone(rawget(o, "_attrs")))
	for _, ch in ipairs(rawget(o, "_ch")) do setParent(METHODS.Clone(ch), c) end
	return c
end
function METHODS.GetService(o, name)
	for _, c in ipairs(rawget(o, "_ch")) do if rawget(c, "_c") == name then return c end end
	error("mock: no service " .. name)
end
function METHODS.GetPivot(o) return rawget(o, "_props").WorldPivot end
function METHODS.PivotTo(o, target)
	local props = rawget(o, "_props")
	local delta = target * props.WorldPivot:Inverse()
	for _, d in ipairs(METHODS.GetDescendants(o)) do
		if isA(rawget(d, "_c"), "BasePart") then d.CFrame = delta * d.CFrame end
	end
	props.WorldPivot = target
end
function METHODS.LoadAsset(o, id) error("mock InsertService: LoadAsset is not available offline (" .. tostring(id) .. ")") end

---------------------------------------------------------------------------------------------------- raycasts on boxes
local rayCache = setmetatable({}, { __mode = "k" })
local GRID = 16
local function cacheKey(params)
	local t = {}
	for _, r in pairs(params.FilterDescendantsInstances) do table.insert(t, tostring(r) .. "#" .. tostring(rawget(r, "_ver"))) end
	return table.concat(t, ";")
end
local function buildIndex(params)
	local grid, all = {}, {}
	for _, root in pairs(params.FilterDescendantsInstances) do
		for _, p in ipairs(METHODS.GetDescendants(root)) do
			local props = rawget(p, "_props")
			if isA(rawget(p, "_c"), "BasePart") and props.CanQuery ~= false then
				local cf, s = props.CFrame, props.Size
				local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
				local hx, hy, hz = s.X / 2, s.Y / 2, s.Z / 2
				local ex = math.abs(r00) * hx + math.abs(r01) * hy + math.abs(r02) * hz
				local ey = math.abs(r10) * hx + math.abs(r11) * hy + math.abs(r12) * hz
				local ez = math.abs(r20) * hx + math.abs(r21) * hy + math.abs(r22) * hz
				local aligned = math.abs(r00 - 1) < 1e-6 and math.abs(r11 - 1) < 1e-6 and math.abs(r22 - 1) < 1e-6
				local e = { p = p, cf = cf, s = s, aligned = aligned, x0 = x - ex, x1 = x + ex, y0 = y - ey, y1 = y + ey, z0 = z - ez, z1 = z + ez }
				table.insert(all, e)
				for gx = math.floor(e.x0 / GRID), math.floor(e.x1 / GRID) do
					for gz = math.floor(e.z0 / GRID), math.floor(e.z1 / GRID) do
						local k = gx * 100003 + gz
						local cell = grid[k]
						if not cell then cell = {} grid[k] = cell end
						table.insert(cell, e)
					end
				end
			end
		end
	end
	return { grid = grid, all = all }
end
local function rayBox(e, o, d)
	local lo, ld
	if e.aligned then lo = o - e.cf.Position ld = d
	else lo = e.cf:PointToObjectSpace(o) ld = e.cf:VectorToObjectSpace(d) end
	local tmin, tmax, axis, sgn = 0, 1, 0, 0
	local hs = { e.s.X / 2, e.s.Y / 2, e.s.Z / 2 }
	local os_ = { lo.X, lo.Y, lo.Z }
	local ds = { ld.X, ld.Y, ld.Z }
	for a = 1, 3 do
		local oa, da, h = os_[a], ds[a], hs[a]
		if math.abs(da) < 1e-12 then
			if oa < -h or oa > h then return nil end
		else
			local t1, t2, sg = (-h - oa) / da, (h - oa) / da, -1
			if t1 > t2 then t1, t2, sg = t2, t1, 1 end
			if t1 > tmin then tmin, axis, sgn = t1, a, sg end
			if t2 < tmax then tmax = t2 end
			if tmin > tmax then return nil end
		end
	end
	return tmin, axis, sgn
end
local rays = 0
function METHODS.Raycast(ws, origin, dir, params)
	rays += 1
	local c = rayCache[params]
	local key = cacheKey(params)
	if not c or c.key ~= key then c = { key = key, idx = buildIndex(params) } rayCache[params] = c end
	local cands
	if math.abs(dir.X) < 1e-9 and math.abs(dir.Z) < 1e-9 then
		cands = c.idx.grid[math.floor(origin.X / GRID) * 100003 + math.floor(origin.Z / GRID)] or {}
	else
		cands = c.idx.all
	end
	local best, bt, ba, bs = nil, math.huge, 0, 0
	for _, e in ipairs(cands) do
		if origin.X >= e.x0 - 1e-6 and origin.X <= e.x1 + 1e-6 and origin.Z >= e.z0 - 1e-6 and origin.Z <= e.z1 + 1e-6 or not (math.abs(dir.X) < 1e-9 and math.abs(dir.Z) < 1e-9) then
			local t, a, s = rayBox(e, origin, dir)
			if t and t < bt then best, bt, ba, bs = e, t, a, s end
		end
	end
	if not best then return nil end
	local n = ba == 1 and Vector3.new(bs, 0, 0) or ba == 2 and Vector3.new(0, bs, 0) or Vector3.new(0, 0, bs)
	return { Instance = best.p, Position = origin + dir * bt, Normal = n, Distance = dir.Magnitude * bt, Material = Enum.Material.SmoothPlastic }
end

---------------------------------------------------------------------------------------------------- Random, noise, env
local Random = {}
Random.__index = Random
function Random.new(seed)
	local s = math.floor(math.abs((seed or os.clock() * 1e6)) * 7919 + 12345) % 4294967296
	return setmetatable({ s = s }, Random)
end
function Random:_next()
	self.s = (self.s * 1664525 + 1013904223) % 4294967296
	local a = self.s
	self.s = (self.s * 1664525 + 1013904223) % 4294967296
	return ((a // 64) * 67108864 + (self.s // 64)) / 4503599627370496 % 1
end
function Random:NextNumber(a, b)
	local r = self:_next()
	if a == nil then return r end
	return a + (b - a) * r
end
function Random:NextInteger(a, b) return a + math.floor(self:_next() * (b - a + 1)) end

-- Ken Perlin's improved noise (what math.noise is built on): 0 on integer lattice points, roughly -1..1
local perm = {}
do
	local p = { 151, 160, 137, 91, 90, 15, 131, 13, 201, 95, 96, 53, 194, 233, 7, 225, 140, 36, 103, 30, 69, 142, 8, 99, 37, 240, 21, 10, 23,
		190, 6, 148, 247, 120, 234, 75, 0, 26, 197, 62, 94, 252, 219, 203, 117, 35, 11, 32, 57, 177, 33, 88, 237, 149, 56, 87, 174, 20, 125, 136, 171,
		168, 68, 175, 74, 165, 71, 134, 139, 48, 27, 166, 77, 146, 158, 231, 83, 111, 229, 122, 60, 211, 133, 230, 220, 105, 92, 41, 55, 46, 245, 40,
		244, 102, 143, 54, 65, 25, 63, 161, 1, 216, 80, 73, 209, 76, 132, 187, 208, 89, 18, 169, 200, 196, 135, 130, 116, 188, 159, 86, 164, 100, 109,
		198, 173, 186, 3, 64, 52, 217, 226, 250, 124, 123, 5, 202, 38, 147, 118, 126, 255, 82, 85, 212, 207, 206, 59, 227, 47, 16, 58, 17, 182, 189,
		28, 42, 223, 183, 170, 213, 119, 248, 152, 2, 44, 154, 163, 70, 221, 153, 101, 155, 167, 43, 172, 9, 129, 22, 39, 253, 19, 98, 108, 110, 79,
		113, 224, 232, 178, 185, 112, 104, 218, 246, 97, 228, 251, 34, 242, 193, 238, 210, 144, 12, 191, 179, 162, 241, 81, 51, 145, 235, 249, 14, 239,
		107, 49, 192, 214, 31, 181, 199, 106, 157, 184, 84, 204, 176, 115, 121, 50, 45, 127, 4, 150, 254, 138, 236, 205, 93, 222, 114, 67, 29, 24, 72,
		243, 141, 128, 195, 78, 66, 215, 61, 156, 180 }
	for i = 0, 511 do perm[i] = p[(i % 256) + 1] end
end
local function fade(t) return t * t * t * (t * (t * 6 - 15) + 10) end
local function lerp(t, a, b) return a + t * (b - a) end
local function grad(h, x, y, z)
	h = h % 16
	local u = h < 8 and x or y
	local v = h < 4 and y or ((h == 12 or h == 14) and x or z)
	return ((h % 2) == 0 and u or -u) + ((h % 4) < 2 and v or -v)
end
local function noise(x, y, z)
	y = y or 0 z = z or 0
	local X, Y, Z = math.floor(x) % 256, math.floor(y) % 256, math.floor(z) % 256
	x -= math.floor(x) y -= math.floor(y) z -= math.floor(z)
	local u, v, w = fade(x), fade(y), fade(z)
	local A = perm[X] + Y local AA = perm[A] + Z local AB = perm[A + 1] + Z
	local B = perm[X + 1] + Y local BA = perm[B] + Z local BB = perm[B + 1] + Z
	return lerp(w, lerp(v, lerp(u, grad(perm[AA], x, y, z), grad(perm[BA], x - 1, y, z)),
		lerp(u, grad(perm[AB], x, y - 1, z), grad(perm[BB], x - 1, y - 1, z))),
		lerp(v, lerp(u, grad(perm[AA + 1], x, y, z - 1), grad(perm[BA + 1], x - 1, y, z - 1)),
			lerp(u, grad(perm[AB + 1], x, y - 1, z - 1), grad(perm[BB + 1], x - 1, y - 1, z - 1))))
end
local mathx = setmetatable({ noise = noise }, { __index = math })

local game = newObj("DataModel") rawset(game, "_n", "Game")
local function service(cls, name) local s = newObj(cls) rawset(s, "_n", name or cls) setParent(s, game) return s end
local workspace = service("Workspace")
local cam = newObj("Camera") rawset(cam, "_n", "Camera") setParent(cam, workspace)
rawget(workspace, "_props").CurrentCamera = cam
local SS = service("ServerStorage")
local RS = service("ReplicatedStorage")
local lighting = service("Lighting")
local SP = service("StarterPlayer")
local sps = newObj("StarterPlayerScripts") rawset(sps, "_n", "StarterPlayerScripts") setParent(sps, SP)
service("InsertService")

local Instance = { new = function(cls, parent) local o = newObj(cls) if parent then setParent(o, parent) end return o end }
local RaycastParams = { new = function() return { FilterType = Enum.RaycastFilterType.Exclude, FilterDescendantsInstances = {} } end }
local env
local moduleCache = setmetatable({}, { __mode = "k" })
local function load(src, name, scriptObj)
	local e = table.clone(env)                       -- luau.load copies raw fields only (no __index chain)
	e.script = scriptObj
	return luau.load(src, { debugName = name, environment = e })
end
local function requireMock(x)
	if type(x) == "table" and rawget(x, "_c") == "ModuleScript" then
		if moduleCache[x] == nil then moduleCache[x] = load(x.Source, x:GetFullName(), x)() end
		return moduleCache[x]
	end
	error("mock require: not a ModuleScript: " .. tostring(x))
end
env = {
	game = game, workspace = workspace, Instance = Instance, Vector3 = Vector3, CFrame = CFrame, Color3 = Color3, Enum = Enum,
	Vector2 = roblox.Vector2, UDim2 = roblox.UDim2, NumberRange = roblox.NumberRange, NumberSequence = roblox.NumberSequence,
	NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, ColorSequence = roblox.ColorSequence, RaycastParams = RaycastParams,
	Random = Random, math = mathx, task = { wait = function() return 0 end }, require = requireMock,
	typeof = function(v) if type(v) == "table" and getmetatable(v) == MT then return "Instance" end return typeof(v) end,
	print = print, warn = print, os = os, string = string, table = table, pairs = pairs, ipairs = ipairs, tostring = tostring,
	tonumber = tonumber, type = type, pcall = pcall, error = error, assert = assert, setmetatable = setmetatable,
	getmetatable = getmetatable, select = select, next = next, rawget = rawget, rawset = rawset, unpack = table.unpack,
}

---------------------------------------------------------------------------------------------------- run the pipeline
local function read(rel) return fs.readFile(ROOT .. "/" .. rel) end
local function run(rel, patch)
	local src = read(rel)
	if patch then src = patch(src) end
	local t0 = os.clock()
	local ok, res = pcall(load(src, rel))
	if not ok then error(("%s FAILED: %s"):format(rel, tostring(res)), 0) end
	print(("[%s] %.1fs\n%s"):format(rel, os.clock() - t0, tostring(res)))
	return res
end

-- 1. modules
for _, n in ipairs({ "ArenaKit", "LayeredFloor", "TerraceKit" }) do
	local ms = Instance.new("ModuleScript") ms.Name = n ms.Source = read("luau/" .. n .. ".lua") ms.Parent = SS
end
-- 2. texture ids: run set_texture_ids.lua with fake numeric ids (LoadAsset fails offline -> rbxassetid://<n>), then
--    swap in readable fake ids (rbxassetid://tex/<name>) that the renderer maps back to textures/<name>.png
run("luau/set_texture_ids.lua", function(s)
	local a, b = s:find("local IDS = %b{}")
	return s:sub(1, a - 1) .. s:sub(a, b):gsub(" = 0,", " = 1234,") .. s:sub(b + 1)
end)
for name in pairs(SS.LayeredFloorTex:GetAttributes()) do SS.LayeredFloorTex:SetAttribute(name, "rbxassetid://tex/" .. name) end
-- 3. a fake 3D import (nested <Prop>_Node models, wrong unit scale) that prep_props.lua must flatten and resize
for _, pk in ipairs({ { "Meadow_Assets", "props/meadow_assets_stats.json" }, { "Candy_Assets", "props/candy_assets_stats.json" },
	{ "Jungle_Assets", "props/jungle_assets_stats.json" }, { "Lobby_Assets", "props/lobby_assets_stats.json" } }) do
	local st = serde.decode("json", read(pk[2]))
	local m = Instance.new("Model") m.Name = pk[1] m.Parent = workspace
	for name, v in pairs(st) do
		local node = Instance.new("Model") node.Name = name .. "_Node" node.Parent = m
		local mp = Instance.new("MeshPart") mp.Name = name mp.Size = Vector3.new(v.size[1], v.size[3], v.size[2]) * 0.28
		mp:SetAttribute("Pack", pk[1]) mp:SetAttribute("Mesh", name) mp.Parent = node
	end
end
run("luau/prep_props.lua")
-- 4. build + dress
run("luau/build_arenas.lua", MODE == "map" and function(s)
	-- fewer pink patches on the candy terraces: each patch splits the merged slabs, and the map file pays per Part
	s = s:gsub("altThr = 0%.24,", "altThr = 0.34,"):gsub("altThr = 0%.22,", "altThr = 0.32,")
	s = s:gsub("dripWidth = 2,", "dripWidth = 4,"):gsub("terraceCell = 4,", "terraceCell = 8,")
	return s
end or nil)
run("luau/build_spawn.lua", MODE == "map" and function(s)
	-- same layout and plots; wider cliff lips and fewer cliff-top trees for the Part-built map
	return (s:gsub("cliffTrees = 60,", "cliffTrees = 36,"):gsub("dripWidth = 2,", "dripWidth = 4,"))
end or nil)
run("luau/dress_arenas.lua", MODE == "map" and function(s)
	-- the map file builds every prop from Parts, so it gets fewer of them than the MeshPart version in Studio
	local function rep(a, b) s = s:gsub(a:gsub("%p", "%%%0"), (b:gsub("%%", "%%%%"))) end
	rep("density = { groves = 1, floor = 1, ledge = 1, laneTrees = 1, landmarks = 1, sky = 1, fence = 1, lily = 1 },",
		"density = { groves = 0.16, floor = 0.45, ledge = 0.4, laneTrees = 0.7, landmarks = 0.6, sky = 0.45, fence = 0.5, lily = 0.6 },")
	rep("postName = nil,", 'postName = "LanePost_Lite",')
	rep("mountainCell = 4, mountainStep = 4,", "mountainCell = 8, mountainStep = 6,")
	rep('"SwirlTree", "SwirlTree_Big",', '"SwirlTree",') rep('"IceCream", "IceCream_Double",', '"IceCream",')
	rep('"Pine", "Pine_Big",', '"Pine",')
	return s
end or nil)
-- 5. the generated ArenaZones module and ArenaLighting script must at least compile; ArenaZones must answer Z.at
local Zm = requireMock(RS.ArenaZones)
local probes = {}
for _, q in ipairs({ { 0, 0 }, { 0, 500 }, { 500, 0 }, { 0, -500 }, { -500, 0 }, { 0, -1200 } }) do
	local a = Zm.at(Vector3.new(q[1], 0, q[2]))
	table.insert(probes, ("(%d,%d)=%s"):format(q[1], q[2], a and a.name or "-"))
end
print("ArenaZones.at:", table.concat(probes, " "))
luau.compile(sps.ArenaLighting.Source)
print("ArenaLighting compiles")
-- 6. move there and back (move_arenas.lua): parts must return to where they were
local probe = workspace.Arenas.Meadow.Ground.FloorCells:GetChildren()[1]
local before = probe.Position
run("luau/move_arenas.lua", function(s) return (s:gsub("local TARGET = nil", "local TARGET = CFrame.new(100, 5, 40) * CFrame.Angles(0, math.rad(90), 0)")) end)
print("ArenaZones.at after move:", (Zm.at(CFrame.new(100, 5, 40) * CFrame.Angles(0, math.rad(90), 0) * Vector3.new(0, 24, 500)) or {}).name)
run("luau/move_arenas.lua")
assert((probe.Position - before).Magnitude < 1e-3, "move_arenas.lua did not bring the arenas back")
print("move there and back ok; rays cast:", rays, "instances made:", created)

if MODE == "map" then
	---------------------------------------------------------------------------------------------------- make_map
	-- Writes the arenas as real Roblox files with NO uploads needed: every surface is a coloured Plastic Part with
	-- studs on top (and on cliff faces), the lane gets a checker of tiles, wall rims get a thin grass / frosting top, and
	-- every prop becomes a Model of greedy-merged voxel boxes (props/*_boxes.json from export_voxels.py).
	local RI = roblox.Instance
	local Font = roblox.Font
	local HW, FY = 60, -24
	local BOX = { Meadow_Assets = serde.decode("json", read("props/meadow_boxes.json")),
		Candy_Assets = serde.decode("json", read("props/candy_boxes.json")), Jungle_Assets = serde.decode("json", read("props/jungle_boxes.json")),
		Lobby_Assets = serde.decode("json", read("props/lobby_boxes.json")) }
	-- far LOD: trees and big bushes out on the field / plateau (|x| >= FAR_X) are built from 2-stud voxels
	local FAR = { Meadow_Assets = serde.decode("json", read("props/meadow_boxes_far.json")),
		Candy_Assets = serde.decode("json", read("props/candy_boxes_far.json")), Jungle_Assets = serde.decode("json", read("props/jungle_boxes_far.json")),
		Lobby_Assets = serde.decode("json", read("props/lobby_boxes_far.json")) }
	local ALWAYS_FAR = { GiantEgg = true }                 -- the spawn statue: 2-stud voxels (about 300 boxes, not 1,800)
	local FAR_X = 90
	local rgb = Color3.fromRGB
	local MEADOW = { lane = { rgb(122, 218, 62), rgb(104, 200, 50) }, field = rgb(112, 208, 56), top = rgb(108, 204, 54),
		cliff = { rgb(142, 96, 56), rgb(156, 106, 62), rgb(170, 118, 72), rgb(150, 102, 60) } }
	local PAL = {
		Meadow = MEADOW, Farm = MEADOW, Spawn = MEADOW,
		Jungle = { lane = { rgb(84, 174, 50), rgb(68, 154, 38) }, field = rgb(72, 160, 42), top = rgb(70, 158, 40),
			cliff = { rgb(186, 106, 48), rgb(200, 118, 54), rgb(214, 132, 62), rgb(176, 100, 46) } },
		CandyLand = { lane = { rgb(252, 176, 218), rgb(242, 156, 204) }, field = rgb(150, 226, 208), top = rgb(150, 226, 208),
			cliff = { rgb(130, 78, 54), rgb(144, 90, 62), rgb(158, 102, 72), rgb(138, 84, 58) } },
		Pastel = { lane = { rgb(244, 194, 234), rgb(232, 174, 222) }, field = rgb(170, 228, 230), top = rgb(170, 228, 230),
			cliff = { rgb(110, 128, 144), rgb(122, 140, 156), rgb(134, 152, 168), rgb(116, 134, 150) } },
	}
	local rng = Random.new(20261217)
	local nParts = 0
	local function part(parent, name, size, cf, col, studs, sides)
		local p = RI.new("Part")
		p.Name = name p.Anchored = true p.Size = size p.CFrame = cf p.Color = col p.Material = Enum.Material.Plastic
		p.TopSurface = studs and Enum.SurfaceType.Studs or Enum.SurfaceType.Smooth p.BottomSurface = Enum.SurfaceType.Smooth
		local side = sides and Enum.SurfaceType.Studs or Enum.SurfaceType.Smooth
		p.LeftSurface = side p.RightSurface = side p.FrontSurface = side p.BackSurface = side
		p.Parent = parent
		nParts += 1
		return p
	end
	local function copyAttrs(src, dst) for k, v in pairs(rawget(src, "_attrs")) do dst:SetAttribute(k, v) end end
	local function setProps(dst, src, keys)
		for _, k in ipairs(keys) do
			local v = rawget(src, "_props")[k]
			if v ~= nil then pcall(function() dst[k] = v end) end
		end
	end
	local TURN = {}                                       -- arena name -> its spoke rotation (dress_arenas.lua turned it)
	for _, z in ipairs(workspace.Arenas:GetChildren()) do TURN[z.Name] = CFrame.Angles(0, math.rad(z:GetAttribute("PlacedYaw") or 0), 0) end
	local function canonX(arena, pos) return ((TURN[arena] or CFrame.new()):Inverse() * pos).X end
	local function propModel(mp, parent, arena)
		local pack, mesh = mp:GetAttribute("Pack"), mp:GetAttribute("Mesh")
		local B = BOX[pack][mesh]
		local far = math.abs(canonX(arena, mp.CFrame.Position)) >= FAR_X or ALWAYS_FAR[mesh]
		if far and FAR[pack][mesh] and FAR[pack][mesh].unit == 2 then B = FAR[pack][mesh] end
		local H = B.size[3]
		local s = mp.Size.Y / H
		local m = RI.new("Model") m.Name = mp.Name m:SetAttribute("Prop", mp.Name)
		for _, b in ipairs(B.boxes) do
			local lc = Vector3.new((b[1] + b[4]) / 2, (b[3] + b[6]) / 2 - H / 2, -(b[2] + b[5]) / 2) * s
			local sz = Vector3.new(b[4] - b[1], b[6] - b[3], b[5] - b[2]) * s
			local p = part(m, "Block", sz, mp.CFrame * CFrame.new(lc), rgb(b[7][1], b[7][2], b[7][3]), true, false)
			p.CanCollide = mp.CanCollide p.CanQuery = mp.CanCollide and mp.CanQuery p.CanTouch = false p.CastShadow = mp.CastShadow
			if mesh == "LampPost" and b[7][1] == 255 and b[7][2] == 226 then p.Material = Enum.Material.Neon end   -- lantern glow
		end
		m.Parent = parent
	end
	local function conv(o, parent, arena)
		local cls = o.ClassName
		if cls == "Texture" then return end
		if cls == "MeshPart" then propModel(o, parent, arena) return end
		if (cls == "Part" or cls == "SpawnLocation") and o:GetAttribute("Look") then
			-- spawn hub parts (plots, shops, plaza, paths, arch): their own colour and material, studs when "studs"
			local p = RI.new(cls)
			p.Name = o.Name p.Anchored = true p.Size = o.Size p.CFrame = o.CFrame p.Color = o.Color
			local studs = o:GetAttribute("Look") == "studs"
			p.Material = o.Material == Enum.Material.Neon and Enum.Material.Neon or (studs and Enum.Material.Plastic or Enum.Material.SmoothPlastic)
			p.TopSurface = studs and Enum.SurfaceType.Studs or Enum.SurfaceType.Smooth p.BottomSurface = Enum.SurfaceType.Smooth
			setProps(p, o, { "Transparency", "CanCollide", "CanQuery", "CanTouch", "CastShadow", "Neutral", "Duration" })
			copyAttrs(o, p)
			p.Parent = parent nParts += 1
			for _, ch in ipairs(o:GetChildren()) do conv(ch, p, arena) end
			return
		end
		if cls == "Part" then
			local n, cf, sz = o.Name, o.CFrame, o.Size
			local P = PAL[arena]
			local x = canonX(arena, cf.Position)
			if n == "FloorCell" then
				local lane = math.abs(x) < HW
				part(parent, n, sz, cf, lane and P.lane[2] or P.field, true, false)
			elseif n == "FloorR" then
				part(parent, n, sz, cf, P.lane[2], true, false)
			elseif n == "Mountain" or n == "RiverBed" then
				local p = part(parent, n, sz, cf, o.Color, true, false) p.CanTouch = false
			elseif n == "Shelf" then
				part(parent, n, sz, cf, P.cliff[2], true, true)
			elseif n == "TopCell" then
				part(parent, n, sz, cf, P.top, true, false)
			elseif n:match("_Rim$") then                   -- (local offsets keep the arena's turn)
				part(parent, n, Vector3.new(sz.X, 1, sz.Z), cf * CFrame.new(0, sz.Y / 2 - 0.5, 0), P.top, true, false)
				part(parent, n:gsub("_Rim$", "_Lip"), Vector3.new(sz.X, sz.Y - 1, sz.Z), cf * CFrame.new(0, -0.5, 0),
					P.cliff[rng:NextInteger(1, #P.cliff)], false, true)
			elseif n:match("^T%d_") or n:match("^End%d_") or n:match("^Start%d_") then
				part(parent, n, sz, cf, P.cliff[rng:NextInteger(1, #P.cliff)], true, true)
			elseif n == "Body" or n:match("^Under") then
				part(parent, n, sz, cf, P.cliff[2], false, true)
			elseif n == "Patch" and sz.X * sz.Z < 48 then
				-- slivers of the noise patches add Parts but barely show: the map file keeps the bigger blobs
			elseif n == "Drip" or n == "Terrace" or n == "Patch" then
				local p = part(parent, n, sz, cf, o.Color, true, n == "Drip")
				p.CanCollide = o.CanCollide p.CanQuery = o.CanQuery p.CastShadow = o.CastShadow
			else                                            -- lines, tags, start strip, zone line, bounds, sparkle volumes
				local p = RI.new("Part")
				p.Name = n p.Anchored = true p.Size = sz p.CFrame = cf p.Color = o.Color p.Material = o.Material
				p.TopSurface = Enum.SurfaceType.Smooth p.BottomSurface = Enum.SurfaceType.Smooth
				setProps(p, o, { "Transparency", "CanCollide", "CanQuery", "CanTouch", "CastShadow" })
				p.Parent = parent nParts += 1
				for _, ch in ipairs(o:GetChildren()) do conv(ch, p, arena) end
			end
			return
		end
		local r = RI.new(cls)
		r.Name = o.Name
		copyAttrs(o, r)
		if cls == "SurfaceGui" then setProps(r, o, { "Face", "SizingMode", "PixelsPerStud", "LightInfluence" })
		elseif cls == "TextLabel" then
			setProps(r, o, { "BackgroundTransparency", "Size", "Text", "TextScaled", "TextColor3", "Rotation", "TextStrokeColor3",
				"TextStrokeTransparency" })
			local f = rawget(o, "_props").Font
			if f then pcall(function() r.FontFace = Font.fromEnum(f) end) end
		elseif cls == "ParticleEmitter" then
			setProps(r, o, { "Texture", "Color", "LightEmission", "Rate", "Lifetime", "Speed", "SpreadAngle", "Size" })
		elseif cls == "PointLight" then setProps(r, o, { "Color", "Range", "Brightness", "Shadows" })
		elseif cls == "ProximityPrompt" then
			setProps(r, o, { "ActionText", "ObjectText", "HoldDuration", "MaxActivationDistance", "RequiresLineOfSight", "KeyboardKeyCode" })
		elseif cls == "Attachment" then setProps(r, o, { "CFrame" })
		elseif cls == "Script" or cls == "LocalScript" or cls == "ModuleScript" then setProps(r, o, { "Source" })
		elseif cls == "Model" then setProps(r, o, { "WorldPivot" })
		end
		for _, ch in ipairs(o:GetChildren()) do
			conv(ch, r, (o.Parent == workspace.Arenas and o.Name) or arena)
		end
		r.Parent = parent
		return r
	end

	local mockArenas = workspace.Arenas
	local arenas = RI.new("Model")
	arenas.Name = "Arenas"
	copyAttrs(mockArenas, arenas)
	pcall(function() arenas.WorldPivot = mockArenas.WorldPivot end)
	for _, z in ipairs(mockArenas:GetChildren()) do
		local m = RI.new("Model") m.Name = z.Name copyAttrs(z, m)
		for _, ch in ipairs(z:GetChildren()) do conv(ch, m, z.Name) end
		-- lane checker: light 8x8 tiles over the darker lane floor, under the noise patches
		local P = PAL[z.Name]
		local CK = RI.new("Folder") CK.Name = "Checker"
		local hubZone = z:GetAttribute("Layout") == "hub"           -- the spawn hub has its avenue, not a lane
		local hasRiver = z.Ground:FindFirstChild("RiverBed") ~= nil       -- no tiles over the stream side (x > 28)
		local z0, z1 = z:GetAttribute("z0"), z:GetAttribute("z1")
		local j = 0
		local zz = z0
		while zz < z1 - 0.01 and not hubZone do
			local d = math.min(8, z1 - zz)
			for i = 0, (HW * 2) / 8 - 1 do
				if (i + math.floor((zz - 62) / 8)) % 2 == 0 and not (hasRiver and -HW + 8 * (i + 1) > 28) then
					local t = part(CK, "Tile", Vector3.new(8, 0.1, d), (TURN[z.Name] or CFrame.new()) * CFrame.new(-HW + 4 + i * 8, FY + 0.05, zz + d / 2), P.lane[1], true, false)
					t.CanCollide = false t.CanQuery = false t.CanTouch = false
				end
			end
			zz += 8 j += 1
		end
		CK.Parent = m:FindFirstChild("Ground") or m
		m.Parent = arenas
	end

	-- the place: arenas, a spawn at the lane start, the meadow look, ArenaZones + ArenaLighting
	local game = RI.new("DataModel")
	local ws = game:GetService("Workspace")
	pcall(function() local t = RI.new("Terrain") t.Name = "Terrain" t.Parent = ws end)
	pcall(function() local c = RI.new("Camera") c.Name = "Camera" c.CFrame = CFrame.lookAt(Vector3.new(-150, 90, 0), Vector3.new(0, -20, 260)) c.Parent = ws end)
	arenas.Parent = ws
	local sp = RI.new("SpawnLocation")
	if mockArenas:FindFirstChild("Spawn") then sp.Enabled = false end   -- the hub has its own four spawn pads
	sp.Name = "ArenaSpawn" sp.Anchored = true sp.Size = Vector3.new(10, 1, 10) sp.CFrame = CFrame.new(0, FY + 0.5, 82)
	sp.Color = rgb(255, 220, 60) sp.Material = Enum.Material.Plastic sp.TopSurface = Enum.SurfaceType.Studs
	pcall(function() sp.Neutral = true end) pcall(function() sp.Duration = 0 end)
	sp.Parent = ws
	local L = game:GetService("Lighting")
	setProps(L, lighting, { "ClockTime", "Brightness", "Ambient", "OutdoorAmbient", "ExposureCompensation" })
	for _, ch in ipairs(lighting:GetChildren()) do
		local r = RI.new(ch.ClassName) r.Name = ch.Name copyAttrs(ch, r)
		setProps(r, ch, { "Density", "Color", "Decay", "Haze", "Glare", "Offset", "TintColor", "Saturation", "Contrast", "Brightness",
			"Intensity", "Size", "Threshold", "Spread" })
		r.Parent = L
	end
	local rs = game:GetService("ReplicatedStorage")
	local mz = RI.new("ModuleScript") mz.Name = "ArenaZones" mz.Source = RS.ArenaZones.Source mz.Parent = rs
	local spl = game:GetService("StarterPlayer")
	local spsr = spl:FindFirstChildOfClass("StarterPlayerScripts") or RI.new("StarterPlayerScripts")
	spsr.Name = "StarterPlayerScripts" spsr.Parent = spl
	local ls = RI.new("LocalScript") ls.Name = "ArenaLighting" ls.Source = sps.ArenaLighting.Source ls.Parent = spsr

	fs.writeDir(OUT)
	fs.writeFile(OUT .. "/StealAnEgg_Arenas.rbxl", roblox.serializePlace(game))
	fs.writeFile(OUT .. "/StealAnEgg_Arenas.rbxm", roblox.serializeModel({ arenas }))
	fs.writeDir(OUT .. "/arenas")
	for _, m in ipairs(arenas:GetChildren()) do                   -- one model file per arena, to insert just the ones you want
		fs.writeFile(OUT .. "/arenas/" .. m.Name .. ".rbxm", roblox.serializeModel({ m }))
	end
	local per = {}
	for _, m in ipairs(arenas:GetChildren()) do
		local c = 0
		local by = {}
		for _, f in ipairs(m:GetChildren()) do
			local function count(x) local k = 0 for _, d in ipairs(x:GetDescendants()) do if d:IsA("BasePart") then k += 1 end end return k end
			if f.Name == "Nature" then for _, g in ipairs(f:GetChildren()) do table.insert(by, g.Name .. "=" .. count(g)) end
			else table.insert(by, f.Name .. "=" .. count(f)) end
		end
		for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then c += 1 end end
		table.insert(per, m.Name .. " " .. c .. " [" .. table.concat(by, " ") .. "]")
	end
	print(("map written: %s/StealAnEgg_Arenas.rbxl + .rbxm | parts %d (%s)"):format(OUT, nParts, table.concat(per, ", ")))
	if process.args[4] then                         -- optional: the map's parts as JSON for render_arenas.py (a look check)
		local out = {}
		for _, d in ipairs(arenas:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 1 then
				local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = d.CFrame:GetComponents()
				local c = d.Color
				table.insert(out, { name = d.Name, size = { d.Size.X, d.Size.Y, d.Size.Z }, cf = { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 },
					color = { math.floor(c.R * 255 + .5), math.floor(c.G * 255 + .5), math.floor(c.B * 255 + .5) }, mat = d.Material.Name, tr = 0, tex = {} })
			end
		end
		fs.writeFile(process.args[4], serde.encode("json", { parts = out, props = {}, arenas = {} }))
	end
	return
end

---------------------------------------------------------------------------------------------------- export for the renderer
local function c3(c) return { math.floor(c.R * 255 + .5), math.floor(c.G * 255 + .5), math.floor(c.B * 255 + .5) } end
local parts, props = {}, {}
for _, d in ipairs(workspace.Arenas:GetDescendants()) do
	if d:IsA("BasePart") and d.Transparency < 1 then
		local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = d.CFrame:GetComponents()
		local cf = { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 }
		if d.ClassName == "MeshPart" then
			table.insert(props, { pack = d:GetAttribute("Pack"), mesh = d:GetAttribute("Mesh"), size = { d.Size.X, d.Size.Y, d.Size.Z }, cf = cf })
		else
			local tx = {}
			for _, t in ipairs(d:GetChildren()) do
				if t.ClassName == "Texture" then
					table.insert(tx, { face = t.Face.Name, tex = t.Texture, su = t.StudsPerTileU, sv = t.StudsPerTileV,
						ou = t.OffsetStudsU, ov = t.OffsetStudsV, z = t.ZIndex })
				end
			end
			table.insert(parts, { name = d.Name, size = { d.Size.X, d.Size.Y, d.Size.Z }, cf = cf, color = c3(d.Color),
				mat = d.Material.Name, tr = d.Transparency, tex = tx })
		end
	end
end
local looks = {}
for _, a in ipairs(Zm.List) do
	local l = {}
	for k, v in pairs(a.look) do l[k] = typeof(v) == "Color3" and c3(v) or v end
	table.insert(looks, { name = a.name, z0 = a.z0, z1 = a.z1, look = l })
end
fs.writeFile(OUT, serde.encode("json", { parts = parts, props = props, arenas = looks }))
print(("exported %d parts, %d props -> %s"):format(#parts, #props, OUT))
