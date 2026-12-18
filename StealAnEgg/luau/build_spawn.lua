-- build_spawn.lua: run in Studio EDIT mode AFTER build_arenas.lua and BEFORE dress_arenas.lua (dress adds the spawn to
-- ArenaZones). Builds workspace.Arenas.Spawn, a big hub in front of the first arena, in the same studded style:
--   a wide plaza (the lane continues into it), enclosed by the same two-tier cliffs as the arenas
--   the spawn: 4 SpawnLocations around a giant golden egg statue on a stepped plaza
--   two shops: stall, counter, striped awning, sign, shelves with goods, an invisible "ShopPrompt" with a ProximityPrompt
--   plots (player bases) on both sides: Floor, coloured Border with an entrance, a laser Gate, LockButton, CollectPad,
--   PlotSpawn marker, a Sign over the entrance and egg Slots (each with an "EggPoint" Attachment on top)
--   a stone avenue to the lane with lamp posts, paths to every plot and shop, benches, planters, trees, an entrance arch
-- Game code finds everything by name and attributes: plot Models (PlotId, Owner, Locked), shop Models (Shop), Slots.
-- Needs: ServerStorage.ArenaKit and LayeredFloor, ServerStorage.LobbyAssets and MeadowAssets (prep_props.lua), the
-- meadow texture ids on ServerStorage.LayeredFloorTex. Re-running rebuilds the hub from scratch.
local rgb = Color3.fromRGB
local CONFIG = {
	folder = "Arenas", zone = "Spawn",
	X = 280,                          -- inner half-width (the first arena's cliff plateau ends at 280, so the edges meet)
	z0 = -420, z1 = 62,               -- hub floor z range; z1 = where the first lane starts (the lane continues from here)
	avenue = 40,                      -- half-width of the stone avenue from the spawn to the lane
	spawnZ = -200,                    -- centre of the spawn plaza
	plots = { count = 6, w = 140, d = 100, gap = 12, inner = 130, cols = 2, rows = 5, gate = 24 },   -- 3 on each side
	plotColors = { rgb(255, 92, 92), rgb(255, 160, 60), rgb(255, 214, 70), rgb(110, 210, 90),
		rgb(70, 200, 210), rgb(80, 140, 255), rgb(160, 110, 240), rgb(255, 120, 190) },
	shops = {
		{ id = "EggShop", name = "EGG SHOP", x = -86, color = rgb(255, 160, 50),
			goods = { "Egg_Red", "Egg_Blue", "Egg_Big", "Egg_Green", "Egg_Purple" }, shelf = { "Egg_Gold", "Egg_Red", "Egg_Blue", "Egg_Green" } },
		{ id = "GearShop", name = "GEAR SHOP", x = 86, color = rgb(70, 150, 255),
			goods = { "Bat", "BearTrap", "Bat" }, shelf = { "Crate", "BearTrap", "Crate", "Bat" } },
	},
	tex = { base = "meadow_base", low = "meadow_low", rim = "meadow_rim", specks = "meadow_specks", path = "meadow_path",
		studs = "lobby_white" },       -- lobby_white: white stud tile tinted per part (optional)
	floorCol = rgb(112, 212, 56), lowCol = rgb(158, 108, 64),
	stone = rgb(228, 220, 200), stoneDark = rgb(196, 186, 160), wood = rgb(176, 122, 68), woodDark = rgb(132, 86, 40),
	gold = rgb(255, 204, 58), white = rgb(250, 250, 246),
	pack = "LobbyAssets", decor = "MeadowAssets",
	trees = { "Oak", "Oak_Big", "Birch", "Blossom", "Blossom_Lilac", "Oak_Deep", "Pine" },
	bushes = { "Bush", "Bush_Big", "Flowers", "Tulips", "Sunflower", "Bush_Light", "Grass" },
	cliffTrees = 160,                 -- tries for trees and bushes on the cliff tops around the hub
	dripWidth = 2,                    -- like build_arenas.lua: 4 halves the lip Parts
	seed = 4242,
}

local SS = game:GetService("ServerStorage")
local C = CONFIG
local function fresh(ms) local c = ms:Clone() c.Parent = ms.Parent local m = require(c) c:Destroy() return m end
local K, LF = fresh(SS.ArenaKit), fresh(SS.LayeredFloor)
local store = SS:FindFirstChild("LayeredFloorTex")
local function img(n) local v = store and store:GetAttribute(n) return (type(v) == "string" and v ~= "" and not v:find("://0$")) and v or nil end
K.SHADE = img("shade_overlay") or ""
local Areas = workspace:FindFirstChild(C.folder)
assert(Areas, "workspace." .. C.folder .. " not found: run build_arenas.lua first")
assert(not Areas:GetAttribute("Origin") or Areas:GetAttribute("Origin") == CFrame.new(),
	"the arenas were moved: run move_arenas.lua with TARGET = nil first")
local lobby, decor = SS:FindFirstChild(C.pack), SS:FindFirstChild(C.decor)
assert(lobby and decor, "prop packs missing: ServerStorage." .. C.pack .. " / " .. C.decor .. " (import the GLBs, run prep_props.lua)")
local old = Areas:FindFirstChild(C.zone) if old then old:Destroy() end
local Hub = Instance.new("Model") Hub.Name = C.zone
Hub:SetAttribute("z0", C.z0) Hub:SetAttribute("z1", C.z1) Hub:SetAttribute("Label", "Spawn") Hub:SetAttribute("Layout", "hub")
Hub.Parent = Areas
local FY, X = K.FY, C.X
local N = Enum.NormalId
local rng = Random.new(C.seed)
K.rng = Random.new(C.seed + 1)
K.DRIP = C.dripWidth or 2
local th = K.addTheme("spawn", { floor = img(C.tex.base) or "", floorCol = C.floorCol, low = img(C.tex.low) or "",
	rim = img(C.tex.rim) or "", lowCol = C.lowCol, name = "Spawn" })
local G, W, B = K.folder(Hub, "Ground"), K.folder(Hub, "Walls"), K.folder(Hub, "Bounds")
local count = 0

-- a box between two corners; look = "studs" (studded top in the map file / tinted stud tile with textures) or "smooth"
local function box(parent, name, x0, y0, z0, x1, y1, z1, col, look, mat)
	local p = K.block(parent, name, math.min(x0, x1), math.min(y0, y1), math.min(z0, z1), math.max(x0, x1), math.max(y0, y1), math.max(z0, z1), col)
	p:SetAttribute("Look", look or "studs")
	if mat then p.Material = mat end
	if (look or "studs") == "studs" and img(C.tex.studs) and p.Material ~= Enum.Material.Neon then
		local t = Instance.new("Texture") t.Texture = img(C.tex.studs) t.Face = N.Top t.StudsPerTileU = 8 t.StudsPerTileV = 8
		t.Color3 = col t.Parent = p
	end
	count += 1
	return p
end
local function sign(part, face, text, textCol, stroke)
	local sg = Instance.new("SurfaceGui") sg.Face = face sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 30 sg.LightInfluence = 0 sg.Parent = part
	local tl = Instance.new("TextLabel") tl.Name = "Label" tl.BackgroundTransparency = 1 tl.Size = UDim2.fromScale(1, 1)
	tl.Text = text tl.TextScaled = true tl.Font = Enum.Font.FredokaOne tl.TextColor3 = textCol
	tl.TextStrokeColor3 = stroke or Color3.new(0, 0, 0) tl.TextStrokeTransparency = 0 tl.Parent = sg
	return tl
end
local function mix(a, b, t) return a:Lerp(b, t) end
local function prop(parent, lib, name, x, y, z, s, yaw)
	local src = K.findProp(lib, name)
	assert(src, "prop missing: " .. name)
	local p = src:Clone() p.Anchored = true p.CanCollide = false p.CanTouch = false p.CanQuery = false p.Color = Color3.new(1, 1, 1)
	p.Size = p.Size * (s or 1) p:SetAttribute("Prop", name) p.Name = name
	if p.Size.Magnitude < 5 then p.CastShadow = false end
	p.CFrame = CFrame.new(x, y + p.Size.Y / 2, z) * CFrame.Angles(0, math.rad(yaw or 0), 0)
	p.Parent = parent
	return p
end

-- 1. floor, cliffs around three sides, bounds
local fl = K.block(G, "Floor", -X, FY - 8, C.z0, X, FY, C.z1, C.floorCol) K.floorTex(fl, th, { N.Top })
K.cliff(W, th, { axis = "x", at = -X, s = -1, a0 = C.z0 - 70, a1 = C.z1 })
K.cliff(W, th, { axis = "x", at = X, s = 1, a0 = C.z0 - 70, a1 = C.z1 })
K.cliff(W, th, { axis = "z", at = C.z0, s = -1, a0 = -X, a1 = X })
for _, b in ipairs({ { -X - 2, C.z0, -X, C.z1 }, { X, C.z0, X + 2, C.z1 }, { -X, C.z0 - 2, X, C.z0 } }) do
	local p = K.block(B, "Wall", b[1], FY, b[2], b[3], FY + 144, b[4], Color3.new(1, 1, 1))
	p.Transparency = 1 p.CanQuery = false p.CastShadow = false
end
LF.CFG[C.zone] = { base = C.tex.base, specks = C.tex.specks, seed = C.seed, hw = K.HW, fy = FY, patches = {} }
LF.floors(C.zone)                                       -- floor cells + speck overlays, grass tops on the cliff rims

-- 2. avenue to the lane, paths to the shops and plots (all 0.4 thick on the grass)
local P = K.folder(Hub, "Paths")
local A = C.avenue
local function path(name, x0, z0, x1, z1, col)
	local p = box(P, name, x0, FY, z0, x1, FY + 0.4, z1, col or C.stone)
	if img(C.tex.path) then
		local t = Instance.new("Texture") t.Texture = img(C.tex.path) t.Face = N.Top t.StudsPerTileU = 8 t.StudsPerTileV = 8 t.Parent = p
	end
	return p
end
path("Avenue", -A, C.spawnZ - 70, A, C.z1)
box(P, "AvenueEdge", -A - 2, FY, C.spawnZ - 70, -A, FY + 0.6, C.z1, C.stoneDark)
box(P, "AvenueEdge", A, FY, C.spawnZ - 70, A + 2, FY + 0.6, C.z1, C.stoneDark)

-- 3. spawn plaza: stepped rings, the giant golden egg, four spawn pads
local SP = K.folder(Hub, "SpawnPlaza")
local sz = C.spawnZ
box(SP, "Plaza", -46, FY, sz - 46, 46, FY + 1, sz + 46, C.stone)
box(SP, "Plaza", -30, FY + 1, sz - 30, 30, FY + 2, sz + 30, C.stoneDark)
box(SP, "Plaza", -18, FY + 2, sz - 18, 18, FY + 3, sz + 18, C.gold)
local egg = prop(SP, lobby, "GiantEgg", 0, FY + 3, sz, 1.0, 0)
egg.CanCollide = true egg.CanQuery = true
for i, o in ipairs({ { 0, -38 }, { 0, 38 }, { -38, 0 }, { 38, 0 } }) do
	local s = Instance.new("SpawnLocation") s.Name = "Spawn" .. i s.Anchored = true s.Material = Enum.Material.SmoothPlastic
	s.Size = Vector3.new(12, 1, 12) s.CFrame = CFrame.new(o[1], FY + 1.5, sz + o[2]) s.Color = C.gold
	s.TopSurface = Enum.SurfaceType.Smooth s.BottomSurface = Enum.SurfaceType.Smooth
	s.Neutral = true s.Duration = 0 s:SetAttribute("Look", "studs") s.Parent = SP
	count += 1
end

-- 4. shops: a stall facing the avenue
local SH = K.folder(Hub, "Shops")
for _, shop in ipairs(C.shops) do
	local f = shop.x > 0 and -1 or 1                     -- +1: the front looks toward +x (shop on the -x side)
	local cx = shop.x
	local m = Instance.new("Model") m.Name = shop.id m:SetAttribute("Shop", shop.name) m.Parent = SH
	-- local coordinates: u = toward the avenue (-18 back .. +18 front), v = up from the floor, w = along z
	local function lb(name, u0, v0, w0, u1, v1, w1, col, look, mat)
		return box(m, name, cx + f * u0, FY + v0, sz + w0, cx + f * u1, FY + v1, sz + w1, col, look, mat)
	end
	local col, light = shop.color, mix(shop.color, C.white, 0.55)
	lb("Floor", -18, 0, -15, 18, 1, 15, C.wood)
	lb("BackWall", -18, 1, -15, -16, 15, 15, col)
	lb("SideWall", -16, 1, -15, -6, 6, -13, light) lb("SideWall", -16, 1, 13, -6, 6, 15, light)
	lb("Shelf", -16, 6, -13, -12, 6.6, 13, C.woodDark) lb("Shelf", -16, 10.5, -13, -12, 11.1, 13, C.woodDark)
	lb("Counter", 8, 1, -13, 12, 5, 13, C.wood) lb("CounterTop", 7.5, 5, -13.5, 12.5, 5.6, 13.5, C.woodDark)
	for _, w in ipairs({ -15, 13 }) do                     -- posts: plain at the back, striped at the front
		lb("Post", -18, 1, w, -16, 19, w + 2, C.woodDark)
		for k = 0, 8 do lb("Post", 14, 1 + k * 2, w, 16, 3 + k * 2, w + 2, k % 2 == 0 and col or C.white) end
	end
	-- striped awning sloping from the back (v 20) to the front (v 16), seven stripes along z
	local ang = math.atan2(4, 36)
	for k = 0, 6 do
		local p = Instance.new("Part") p.Name = "AwningCap" p.Anchored = true p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth p.BottomSurface = Enum.SurfaceType.Smooth p.Color = k % 2 == 0 and col or C.white
		p.Size = Vector3.new(37, 0.8, 4) p:SetAttribute("Look", "studs")
		p.CFrame = CFrame.new(cx, FY + 18.4, sz - 14 + k * 4 + 2) * CFrame.Angles(0, 0, -f * ang)
		p.Parent = m count += 1
		lb("Valance", 17.6, 14.6, -14 + k * 4, 18.6, 16.4, -10 + k * 4, k % 2 == 0 and C.white or col, "smooth")
	end
	local board = lb("Sign", 15, 20, -12, 16, 26, 12, C.white, "smooth")
	sign(board, f > 0 and N.Right or N.Left, shop.name, col, rgb(40, 40, 46))
	local pr = lb("ShopPrompt", 12.5, 1, -6, 14.5, 7, 6, col, "smooth")
	pr.Transparency = 1 pr.CanCollide = false pr.CanQuery = false pr:SetAttribute("Shop", shop.name)
	local pp = Instance.new("ProximityPrompt") pp.ActionText = "Open shop" pp.ObjectText = shop.name pp.HoldDuration = 0
	pp.MaxActivationDistance = 14 pp.RequiresLineOfSight = false pp.Parent = pr
	for k, g in ipairs(shop.goods) do                    -- goods on the counter, more on the shelves
		local w = -10 + (k - 0.5) * 20 / #shop.goods
		prop(m, lobby, g, cx + f * 10, FY + 5.6, sz + w, 1, rng:NextInteger(0, 3) * 90)
	end
	for k, g in ipairs(shop.shelf) do
		local w = -11 + (k - 0.5) * 22 / #shop.shelf
		prop(m, lobby, g, cx + f * -14, FY + (k % 2 == 0 and 6.6 or 11.1), sz + w, 0.8, 90)
	end
	path("ShopPath", cx + f * 18, sz - 8, -f * 46, sz + 8)              -- from the counter side to the plaza
end

-- 5. plots: two rows facing the avenue
local PL = K.folder(Hub, "Plots")
local pc = C.plots
local half = pc.count // 2
for i = 1, pc.count do
	local s = i <= half and -1 or 1
	local r = (i - 1) % half
	local zA = C.z0 + 10 + r * (pc.d + pc.gap)
	local zB, zc = zA + pc.d, zA + pc.d / 2
	local xi, xo = s * pc.inner, s * (pc.inner + pc.w)
	local col = C.plotColors[(i - 1) % #C.plotColors + 1]
	local dark, pale = mix(col, Color3.new(0, 0, 0), 0.25), mix(col, C.white, 0.78)
	local m = Instance.new("Model") m.Name = "Plot" .. i
	m:SetAttribute("PlotId", i) m:SetAttribute("Owner", "") m:SetAttribute("Locked", false) m:SetAttribute("Side", s)
	m:SetAttribute("Color", col) m.Parent = PL
	box(m, "Floor", xi, FY, zA, xo, FY + 1, zB, pale)
	local g2 = pc.gate / 2
	box(m, "Border", xo - s * 1.5, FY + 1, zA, xo, FY + 4, zB, col)                          -- back (outer) side
	box(m, "Border", xi, FY + 1, zA, xo, FY + 4, zA + 1.5, col) box(m, "Border", xi, FY + 1, zB - 1.5, xo, FY + 4, zB, col)
	box(m, "Border", xi, FY + 1, zA, xi + s * 1.5, FY + 4, zc - g2, col)                       -- front, split by the entrance
	box(m, "Border", xi, FY + 1, zc + g2, xi + s * 1.5, FY + 4, zB, col)
	for _, w in ipairs({ zc - g2 - 3, zc + g2 }) do box(m, "GatePost", xi, FY + 1, w, xi + s * 3, FY + 19, w + 3, dark) end
	local gate = box(m, "Gate", xi + s * 0.5, FY + 1, zc - g2, xi + s * 1.5, FY + 11, zc + g2, col, "smooth", Enum.Material.Neon)
	gate.Transparency = 0.55 gate.CanCollide = false gate.CanQuery = false gate:SetAttribute("Gate", true)
	local board = box(m, "Sign", xi, FY + 12, zc - g2 - 3, xi + s * 1, FY + 18, zc + g2 + 3, C.white, "smooth")
	sign(board, s < 0 and N.Right or N.Left, "PLOT " .. i, col, rgb(40, 40, 46))
	local lock = box(m, "LockButton", xi + s * 5, FY + 1, zc + g2 + 4, xi + s * 11, FY + 1.6, zc + g2 + 10, rgb(255, 70, 70), "smooth", Enum.Material.Neon)
	lock.CanCollide = false lock:SetAttribute("LockButton", true)
	local pad = box(m, "CollectPad", xi + s * 5, FY + 1, zc - g2 - 12, xi + s * 13, FY + 1.6, zc - g2 - 4, rgb(110, 255, 150), "smooth", Enum.Material.Neon)
	pad.CanCollide = false pad:SetAttribute("CollectPad", true)
	local sp = box(m, "PlotSpawn", xi + s * 14, FY + 1, zc - 2, xi + s * 18, FY + 2, zc + 2, col, "smooth")
	sp.Transparency = 1 sp.CanCollide = false sp.CanQuery = false
	local SL = Instance.new("Folder") SL.Name = "Slots" SL.Parent = m
	local k = 0
	for cI = 1, pc.cols do
		local xc = xi + s * (pc.inner * 0 + 38 + (cI - 1) * ((pc.w - 56) / math.max(1, pc.cols - 1)))
		for rI = 1, pc.rows do
			k += 1
			local zz = zA + 14 + (rI - 1) * ((pc.d - 28) / math.max(1, pc.rows - 1))
			local base = box(SL, "Slot" .. k, xc - 3.5, FY + 1, zz - 3.5, xc + 3.5, FY + 3, zz + 3.5, dark)
			base:SetAttribute("Slot", k)
			local top = box(base, "Top", xc - 2.5, FY + 3, zz - 2.5, xc + 2.5, FY + 3.6, zz + 2.5, C.white, "smooth")
			local a = Instance.new("Attachment") a.Name = "EggPoint" a.Position = Vector3.new(0, 0.3, 0) a.Parent = top
		end
	end
	path("PlotPath", s * (A + 2), zc - 10, xi, zc + 10)
end

-- 6. entrance arch over the avenue at the lane start
local AR = K.folder(Hub, "Arch")
local za = C.z1 - 10
for _, sx in ipairs({ -1, 1 }) do
	for k = 0, 9 do box(AR, "Pillar", sx * 50 - 2, FY + k * 3, za - 2, sx * 50 + 2, FY + 3 + k * 3, za + 2, k % 2 == 0 and C.gold or C.white) end
end
box(AR, "Beam", -54, FY + 30, za - 2.5, 54, FY + 34, za + 2.5, rgb(255, 150, 60))
local ab = box(AR, "Sign", -30, FY + 34, za - 1, 30, FY + 42, za + 1, C.white, "smooth")
sign(ab, N.Front, "ARENAS", rgb(255, 150, 60), rgb(40, 40, 46))

-- 7. decor: lamp posts along the avenue, benches and planters around the plaza, trees and flowers in the free grass,
--    trees on the cliff tops, two balloons
local D = K.folder(Hub, "Decor")
local rp = RaycastParams.new() rp.FilterType = Enum.RaycastFilterType.Include rp.FilterDescendantsInstances = { G, W, P }
local function groundY(x, z)
	local r = workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -400, 0), rp)
	return r and r.Position.Y
end
local function placeG(lib, name, x, z, s, yaw)
	local y = groundY(x, z)
	if y then return prop(D, lib, name, x, y - 0.2, z, s, yaw) end
end
for z = C.spawnZ - 60, C.z1 - 24, 36 do
	if math.abs(z - sz) > 50 then
		for _, sx in ipairs({ -1, 1 }) do placeG(lobby, "LampPost", sx * (A + 6), z, 1.2, 0) end
	end
end
for _, o in ipairs({ { -52, -56 }, { 52, -56 }, { -52, 56 }, { 52, 56 } }) do placeG(lobby, "Bench", o[1], sz + o[2], 1.2, o[2] > 0 and 180 or 0) end
for z = C.spawnZ + 70, C.z1 - 30, 60 do for _, sx in ipairs({ -1, 1 }) do placeG(lobby, "Planter", sx * (A + 14), z, 1.2, 90) end end
local blocked = {}
local function busy(x, z, r)
	if math.abs(x) < A + 12 and z > C.spawnZ - 76 then return true end           -- avenue and lamp posts
	if math.abs(x) < 60 and math.abs(z - sz) < 60 then return true end              -- plaza and benches
	if math.abs(x) > 60 and math.abs(x) < 112 and math.abs(z - sz) < 26 then return true end   -- shops
	if math.abs(x) > pc.inner - 4 - r then return true end                          -- plots
	for i = 0, half - 1 do                                                           -- plot paths
		local zc = C.z0 + 10 + i * (pc.d + pc.gap) + pc.d / 2
		if math.abs(z - zc) < 13 + r then return true end
	end
	if z > C.z1 - 22 then return true end
	for _, q in ipairs(blocked) do if (q[1] - x) ^ 2 + (q[2] - z) ^ 2 < (q[3] + r) ^ 2 then return true end end
	return false
end
local trees, small = 0, 0
for _ = 1, 600 do
	local x = (rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(0, pc.inner - 6)
	local z = rng:NextNumber(C.z0 + 12, C.z1 - 22)
	local tree = rng:NextNumber() < 0.35
	local r = tree and 6 or 2.5
	if not busy(x, z, r) then
		local list = tree and C.trees or C.bushes
		if placeG(decor, list[rng:NextInteger(1, #list)], x, z, rng:NextNumber(1.0, 1.4), rng:NextInteger(0, 3) * 90) then
			table.insert(blocked, { x, z, r })
			if tree then trees += 1 else small += 1 end
		end
	end
	if trees >= 26 and small >= 50 then break end
end
for _ = 1, C.cliffTrees do                                                           -- trees and bushes on the cliff tops
	local side = rng:NextInteger(1, 3)
	local x, z
	if side == 3 then x, z = rng:NextNumber(-X - 60, X + 60), rng:NextNumber(C.z0 - 66, C.z0 - 32)
	else x, z = (side == 1 and -1 or 1) * rng:NextNumber(X + 32, X + 66), rng:NextNumber(C.z0 - 60, C.z1 - 8) end
	local list = rng:NextNumber() < 0.6 and C.trees or C.bushes
	placeG(decor, list[rng:NextInteger(1, #list)], x, z, rng:NextNumber(1.0, 1.5), rng:NextInteger(0, 3) * 90)
end
for _, b in ipairs({ { "Balloon_Rainbow", -150, 70, -120 }, { "Balloon_Red", 170, 80, -300 } }) do
	prop(D, decor, b[1], b[2], b[3], b[4], 1.2, rng:NextNumber(0, 360))
end

local parts = 0
for _, d in ipairs(Hub:GetDescendants()) do if d:IsA("BasePart") then parts += 1 end end
workspace.CurrentCamera.CameraType = Enum.CameraType.Fixed
return ("Spawn hub %d..%d: %d plots, %d shops, trees %d, small props %d | %d parts"):format(C.z0, C.z1, pc.count, #C.shops, trees, small, parts)
