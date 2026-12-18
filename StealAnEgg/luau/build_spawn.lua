-- build_spawn.lua: run in Studio EDIT mode AFTER build_arenas.lua and BEFORE dress_arenas.lua (dress adds the spawn to
-- ArenaZones and turns the arenas to their sides of the hub). Builds workspace.Arenas.Spawn, a square hub (|x|, |z| <=
-- 300) in the middle of the map that every arena leaves from, in the same studded style:
--   two stone avenues (north-south, east-west) from the centre to the four exits, an arch with the arena's name over
--   each exit, cliff blocks closing the corners between the arenas
--   the spawn: 4 SpawnLocations around a giant golden egg statue on a stepped plaza in the centre
--   two shops: stall, counter, striped awning, sign, shelves with goods, an invisible "ShopPrompt" with a ProximityPrompt
--   plots (player bases) between the avenues: Floor, coloured Border with an entrance, a laser Gate, LockButton,
--   CollectPad, PlotSpawn marker, a Sign over the entrance and egg Slots (each with an "EggPoint" Attachment on top)
--   portals (PortalPad with a Target attribute) to arenas that do not touch the hub, run by the "PortalScript" Script
--   lamp posts, paths to every plot and shop, benches, planters, trees and balloons
-- Game code finds everything by name and attributes: plot Models (PlotId, Owner, Locked), shop Models (Shop), Slots.
-- Needs: ServerStorage.ArenaKit and LayeredFloor, ServerStorage.LobbyAssets and MeadowAssets (prep_props.lua), the
-- meadow texture ids on ServerStorage.LayeredFloorTex. Re-running rebuilds the hub from scratch.
local rgb = Color3.fromRGB
local CONFIG = {
	folder = "Arenas", zone = "Spawn",
	H = 300,                          -- the hub is the square |x|, |z| <= H; build_arenas.lua starts every arena at z0 = H
	avenue = 40,                      -- half-width of the two stone avenues
	exits = {                         -- spoke: 0 north, 90 east, 180 south, -90 west (as in build_arenas.lua)
		{ spoke = 0, name = "MEADOW", color = rgb(120, 220, 70) },
		{ spoke = 90, name = "FARM", color = rgb(255, 170, 60) },
		{ spoke = 180, name = "CANDY LAND", color = rgb(255, 120, 190) },
		{ spoke = -90, name = "JUNGLE", color = rgb(60, 190, 90) },
	},
	portals = {                       -- arenas without their own exit (Pastel is chained behind Candy Land)
		{ target = "Pastel", name = "PASTEL", x = -92, z = -104, face = "+x", color = rgb(190, 150, 255) },
	},
	-- plots: centre and the side the entrance faces (toward the nearest avenue); depth d along the entrance direction
	plots = {
		{ x = 125, z = 225, face = "-x" }, { x = 235, z = 125, face = "-z" }, { x = -125, z = 225, face = "+x" },
		{ x = -125, z = -225, face = "+x" }, { x = -235, z = -125, face = "+z" }, { x = 125, z = -225, face = "-x" },
	},
	plotSize = { d = 100, w = 90 }, slots = { cols = 2, rows = 5 }, gate = 24,
	plotColors = { rgb(255, 92, 92), rgb(255, 160, 60), rgb(255, 214, 70), rgb(110, 210, 90), rgb(70, 160, 255),
		rgb(170, 110, 240) },
	shops = {
		{ id = "EggShop", name = "EGG SHOP", x = -232, z = 128, face = "-z", color = rgb(255, 160, 50),
			goods = { "Egg_Red", "Egg_Blue", "Egg_Big", "Egg_Green", "Egg_Purple" }, shelf = { "Egg_Gold", "Egg_Red", "Egg_Blue", "Egg_Green" } },
		{ id = "GearShop", name = "GEAR SHOP", x = 232, z = -128, face = "+z", color = rgb(70, 150, 255),
			goods = { "Bat", "BearTrap", "Bat" }, shelf = { "Crate", "BearTrap", "Crate", "Bat" } },
	},
	corner = 150,                     -- size of the cliff blocks in the four corners between the arenas
	tex = { base = "meadow_base", low = "meadow_low", rim = "meadow_rim", specks = "meadow_specks", path = "meadow_path",
		studs = "lobby_white" },       -- lobby_white: white stud tile tinted per part (optional)
	floorCol = rgb(112, 212, 56), lowCol = rgb(158, 108, 64),
	stone = rgb(228, 220, 200), stoneDark = rgb(196, 186, 160), wood = rgb(176, 122, 68), woodDark = rgb(132, 86, 40),
	gold = rgb(255, 204, 58), white = rgb(250, 250, 246),
	pack = "LobbyAssets", decor = "MeadowAssets",
	trees = { "Oak", "Oak_Big", "Birch", "Blossom", "Blossom_Lilac", "Oak_Deep", "Pine" },
	bushes = { "Bush", "Bush_Big", "Flowers", "Tulips", "Sunflower", "Bush_Light", "Grass" },
	decorTrees = 26, decorSmall = 50, cliffTrees = 60,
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
local H, A, FY = C.H, C.avenue, K.FY
Hub:SetAttribute("z0", -H) Hub:SetAttribute("z1", H) Hub:SetAttribute("Half", H) Hub:SetAttribute("Label", "Spawn")
Hub:SetAttribute("Layout", "hub")
Hub.Parent = Areas
local N = Enum.NormalId
local rng = Random.new(C.seed)
K.rng = Random.new(C.seed + 1)
K.DRIP = C.dripWidth or 2
local th = K.addTheme("spawn", { floor = img(C.tex.base) or "", floorCol = C.floorCol, low = img(C.tex.low) or "",
	rim = img(C.tex.rim) or "", lowCol = C.lowCol, name = "Spawn" })
local G, W = K.folder(Hub, "Ground"), K.folder(Hub, "Walls")
local count = 0

-- a box in a local frame `cf` (rotations in steps of 90 degrees); look = "studs" (studded top in the map file, tinted
-- stud tile with textures) or "smooth"
local function lbox(cf, parent, name, x0, y0, z0, x1, y1, z1, col, look, mat)
	local p = Instance.new("Part") p.Name = name p.Anchored = true p.Material = mat or Enum.Material.SmoothPlastic p.Color = col
	p.TopSurface = Enum.SurfaceType.Smooth p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = Vector3.new(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0))
	p.CFrame = cf * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
	p:SetAttribute("Look", look or "studs")
	if (look or "studs") == "studs" and img(C.tex.studs) and p.Material ~= Enum.Material.Neon then
		local t = Instance.new("Texture") t.Texture = img(C.tex.studs) t.Face = N.Top t.StudsPerTileU = 8 t.StudsPerTileV = 8
		t.Color3 = col t.Parent = p
	end
	p.Parent = parent
	count += 1
	return p
end
local WORLD = CFrame.new(0, FY, 0)                     -- world frame with y measured from the floor top
local function box(parent, name, x0, y0, z0, x1, y1, z1, col, look, mat)
	return lbox(WORLD, parent, name, x0, y0, z0, x1, y1, z1, col, look, mat)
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
local function prop(parent, lib, name, pos, s, yaw)
	local src = K.findProp(lib, name)
	assert(src, "prop missing: " .. name)
	local p = src:Clone() p.Anchored = true p.CanCollide = false p.CanTouch = false p.CanQuery = false p.Color = Color3.new(1, 1, 1)
	p.Size = p.Size * (s or 1) p:SetAttribute("Prop", name) p.Name = name
	if p.Size.Magnitude < 5 then p.CastShadow = false end
	p.CFrame = CFrame.new(pos + Vector3.new(0, p.Size.Y / 2, 0)) * CFrame.Angles(0, math.rad(yaw or 0), 0)
	p.Parent = parent
	return p
end
-- yaw that turns local +X toward a world direction ("+x", "-x", "+z", "-z")
local DIR = { ["+x"] = Vector3.new(1, 0, 0), ["-x"] = Vector3.new(-1, 0, 0), ["+z"] = Vector3.new(0, 0, 1), ["-z"] = Vector3.new(0, 0, -1) }
local function yawTo(d) return math.atan2(-d.Z, d.X) end
local used = {}                                        -- rectangles {x0, z0, x1, z1} kept free of trees
local function claim(x0, z0, x1, z1, m) table.insert(used, { math.min(x0, x1) - m, math.min(z0, z1) - m, math.max(x0, x1) + m, math.max(z0, z1) + m }) end

-- 1. floor and the corner cliffs (the arenas' own cliffs and plateaus close the four sides)
local fl = K.block(G, "Floor", -H, FY - 8, -H, H, FY, H, C.floorCol) K.floorTex(fl, th, { N.Top })
local cs = C.corner
for k = 0, 3 do
	local R = CFrame.Angles(0, math.rad(90 * k), 0)
	local function wbox(name, x0, y0, z0, x1, y1, z1)           -- a canonical north-east box turned to its corner
		local a, b = R * Vector3.new(x0, 0, z0), R * Vector3.new(x1, 0, z1)
		K.seg(W, th, name, math.min(a.X, b.X), y0, math.min(a.Z, b.Z), math.max(a.X, b.X), y1, math.max(a.Z, b.Z))
	end
	wbox("T1", H - 20, FY, H - 20, H + cs, 16, H + cs)
	wbox("T2", H + 8, 16, H + 8, H + cs, 28, H + cs)
end
LF.CFG[C.zone] = { base = C.tex.base, specks = C.tex.specks, seed = C.seed, hw = K.HW, fy = FY, patches = {} }
LF.floors(C.zone)                                       -- floor cells + speck overlays, grass tops on the corner rims

-- 2. avenues, the plaza, the spawn pads, the statue
local P = K.folder(Hub, "Paths")
local function pathRect(name, x0, z0, x1, z1)
	local p = box(P, name, math.min(x0, x1), 0, math.min(z0, z1), math.max(x0, x1), 0.4, math.max(z0, z1), C.stone)
	if img(C.tex.path) then
		local t = Instance.new("Texture") t.Texture = img(C.tex.path) t.Face = N.Top t.StudsPerTileU = 8 t.StudsPerTileV = 8 t.Parent = p
	end
	return p
end
-- a path from a world point straight along d until it reaches an avenue's edge
local function pathTo(name, from, d, half)
	local axis = math.abs(d.X) > 0 and "X" or "Z"
	local stop = (A + 2) * (from[axis] > 0 and 1 or -1)
	if axis == "X" then pathRect(name, from.X, from.Z - half, stop, from.Z + half) else pathRect(name, from.X - half, from.Z, from.X + half, stop) end
end
pathRect("Avenue", -A, -H, A, H) pathRect("Avenue", -H, -A, H, A)
for _, sx in ipairs({ -1, 1 }) do
	box(P, "AvenueEdge", sx * A, 0, -H, sx * (A + 2), 0.6, H, C.stoneDark)
	box(P, "AvenueEdge", -H, 0, sx * A, H, 0.6, sx * (A + 2), C.stoneDark)
end
claim(-A - 12, -H, A + 12, H, 0) claim(-H, -A - 12, H, A + 12, 0)
local SP = K.folder(Hub, "SpawnPlaza")
box(SP, "Plaza", -46, 0, -46, 46, 1, 46, C.stone)
box(SP, "Plaza", -30, 1, -30, 30, 2, 30, C.stoneDark)
box(SP, "Plaza", -18, 2, -18, 18, 3, 18, C.gold)
claim(-62, -62, 62, 62, 0)
local egg = prop(SP, lobby, "GiantEgg", Vector3.new(0, FY + 3, 0), 1.0, 0)
egg.CanCollide = true egg.CanQuery = true
for i, o in ipairs({ { 0, -38 }, { 0, 38 }, { -38, 0 }, { 38, 0 } }) do
	local s = Instance.new("SpawnLocation") s.Name = "Spawn" .. i s.Anchored = true s.Material = Enum.Material.SmoothPlastic
	s.Size = Vector3.new(12, 1, 12) s.CFrame = CFrame.new(o[1], FY + 1.5, o[2]) s.Color = C.gold
	s.TopSurface = Enum.SurfaceType.Smooth s.BottomSurface = Enum.SurfaceType.Smooth
	s.Neutral = true s.Duration = 0 s:SetAttribute("Look", "studs") s.Parent = SP
	count += 1
end

-- 3. an arch with the arena's name over every exit (built at the north exit, turned to its spoke)
local AR = K.folder(Hub, "Exits")
for _, ex in ipairs(C.exits) do
	local m = Instance.new("Model") m.Name = "Exit_" .. ex.name:gsub(" ", "") m:SetAttribute("Spoke", ex.spoke) m.Parent = AR
	local cf = CFrame.Angles(0, math.rad(ex.spoke), 0) * CFrame.new(0, FY, H - 14)
	for _, sx in ipairs({ -1, 1 }) do
		for k = 0, 9 do lbox(cf, m, "Pillar", sx * 50 - 2, k * 3, -2, sx * 50 + 2, 3 + k * 3, 2, k % 2 == 0 and ex.color or C.white) end
	end
	lbox(cf, m, "Beam", -54, 30, -2.5, 54, 34, 2.5, ex.color)
	local board = lbox(cf, m, "Sign", -32, 34, -1, 32, 42, 1, C.white, "smooth")
	sign(board, N.Front, ex.name, ex.color, rgb(40, 40, 46))
end

-- 4. shops: a stall whose front (local +X) looks at the nearest avenue
local SHF = K.folder(Hub, "Shops")
for _, shop in ipairs(C.shops) do
	local d = DIR[shop.face]
	local cf = CFrame.new(shop.x, FY, shop.z) * CFrame.Angles(0, yawTo(d), 0)
	local m = Instance.new("Model") m.Name = shop.id m:SetAttribute("Shop", shop.name) m.Parent = SHF
	local function lb(name, u0, v0, w0, u1, v1, w1, col, look, mat) return lbox(cf, m, name, u0, v0, w0, u1, v1, w1, col, look, mat) end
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
	local ang = math.atan2(4, 36)                          -- striped awning, back (v 20) down to the front (v 16)
	for k = 0, 6 do
		local p = Instance.new("Part") p.Name = "AwningCap" p.Anchored = true p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth p.BottomSurface = Enum.SurfaceType.Smooth p.Color = k % 2 == 0 and col or C.white
		p.Size = Vector3.new(37, 0.8, 4) p:SetAttribute("Look", "studs")
		p.CFrame = cf * CFrame.new(0, 18.4, -14 + k * 4 + 2) * CFrame.Angles(0, 0, -ang)
		p.Parent = m count += 1
		lb("Valance", 17.6, 14.6, -14 + k * 4, 18.6, 16.4, -10 + k * 4, k % 2 == 0 and C.white or col, "smooth")
	end
	local board = lb("Sign", 15, 20, -12, 16, 26, 12, C.white, "smooth")
	sign(board, N.Right, shop.name, col, rgb(40, 40, 46))
	local pr = lb("ShopPrompt", 12.5, 1, -6, 14.5, 7, 6, col, "smooth")
	pr.Transparency = 1 pr.CanCollide = false pr.CanQuery = false pr:SetAttribute("Shop", shop.name)
	local pp = Instance.new("ProximityPrompt") pp.ActionText = "Open shop" pp.ObjectText = shop.name pp.HoldDuration = 0
	pp.MaxActivationDistance = 14 pp.RequiresLineOfSight = false pp.Parent = pr
	local yawDeg = math.deg(yawTo(d))
	for k, g in ipairs(shop.goods) do                    -- goods on the counter, more on the shelves
		prop(m, lobby, g, cf * Vector3.new(10, 5.6, -10 + (k - 0.5) * 20 / #shop.goods), 1, yawDeg + rng:NextInteger(0, 3) * 90)
	end
	for k, g in ipairs(shop.shelf) do
		prop(m, lobby, g, cf * Vector3.new(-14, k % 2 == 0 and 6.6 or 11.1, -11 + (k - 0.5) * 22 / #shop.shelf), 0.8, yawDeg + 90)
	end
	local c0, c1 = cf * Vector3.new(-20, 0, -17), cf * Vector3.new(20, 0, 17)
	claim(c0.X, c0.Z, c1.X, c1.Z, 6)
	pathTo("ShopPath", cf * Vector3.new(18, 0, 0), d, 8)
end

-- 5. plots: entrance on the local -X side, looking at the nearest avenue
local PL = K.folder(Hub, "Plots")
local D, Wd, g2 = C.plotSize.d, C.plotSize.w, C.gate / 2
for i, pc in ipairs(C.plots) do
	local d = DIR[pc.face]
	local cf = CFrame.new(pc.x, FY, pc.z) * CFrame.Angles(0, yawTo(-d), 0)   -- local -X toward d
	local col = C.plotColors[(i - 1) % #C.plotColors + 1]
	local dark, pale = mix(col, Color3.new(0, 0, 0), 0.25), mix(col, C.white, 0.78)
	local m = Instance.new("Model") m.Name = "Plot" .. i
	m:SetAttribute("PlotId", i) m:SetAttribute("Owner", "") m:SetAttribute("Locked", false) m:SetAttribute("Color", col)
	m.Parent = PL
	local function lb(parent, name, x0, y0, z0, x1, y1, z1, c, look, mat) return lbox(cf, parent, name, x0, y0, z0, x1, y1, z1, c, look, mat) end
	local x0, x1, z0, z1 = -D / 2, D / 2, -Wd / 2, Wd / 2
	lb(m, "Floor", x0, 0, z0, x1, 1, z1, pale)
	lb(m, "Border", x1 - 1.5, 1, z0, x1, 4, z1, col)
	lb(m, "Border", x0, 1, z0, x1, 4, z0 + 1.5, col) lb(m, "Border", x0, 1, z1 - 1.5, x1, 4, z1, col)
	lb(m, "Border", x0, 1, z0, x0 + 1.5, 4, -g2, col) lb(m, "Border", x0, 1, g2, x0 + 1.5, 4, z1, col)
	lb(m, "GatePost", x0, 1, -g2 - 3, x0 + 3, 19, -g2, dark) lb(m, "GatePost", x0, 1, g2, x0 + 3, 19, g2 + 3, dark)
	local gate = lb(m, "Gate", x0 + 0.5, 1, -g2, x0 + 1.5, 11, g2, col, "smooth", Enum.Material.Neon)
	gate.Transparency = 0.55 gate.CanCollide = false gate.CanQuery = false gate:SetAttribute("Gate", true)
	local board = lb(m, "Sign", x0, 12, -g2 - 3, x0 + 1, 18, g2 + 3, C.white, "smooth")
	sign(board, N.Left, "PLOT " .. i, col, rgb(40, 40, 46))
	local lock = lb(m, "LockButton", x0 + 5, 1, g2 + 4, x0 + 11, 1.6, g2 + 10, rgb(255, 70, 70), "smooth", Enum.Material.Neon)
	lock.CanCollide = false lock:SetAttribute("LockButton", true)
	local pad = lb(m, "CollectPad", x0 + 5, 1, -g2 - 12, x0 + 13, 1.6, -g2 - 4, rgb(110, 255, 150), "smooth", Enum.Material.Neon)
	pad.CanCollide = false pad:SetAttribute("CollectPad", true)
	local sp = lb(m, "PlotSpawn", x0 + 14, 1, -2, x0 + 18, 2, 2, col, "smooth")
	sp.Transparency = 1 sp.CanCollide = false sp.CanQuery = false
	local SL = Instance.new("Folder") SL.Name = "Slots" SL.Parent = m
	local k = 0
	for cI = 1, C.slots.cols do
		local xc = x0 + 36 + (cI - 1) * ((D - 52) / math.max(1, C.slots.cols - 1))
		for rI = 1, C.slots.rows do
			k += 1
			local zz = z0 + 12 + (rI - 1) * ((Wd - 24) / math.max(1, C.slots.rows - 1))
			local base = lb(SL, "Slot" .. k, xc - 3.5, 1, zz - 3.5, xc + 3.5, 3, zz + 3.5, dark)
			base:SetAttribute("Slot", k)
			local top = lb(base, "Top", xc - 2.5, 3, zz - 2.5, xc + 2.5, 3.6, zz + 2.5, C.white, "smooth")
			local a = Instance.new("Attachment") a.Name = "EggPoint" a.Position = Vector3.new(0, 0.3, 0) a.Parent = top
		end
	end
	local c0, c1 = cf * Vector3.new(x0, 0, z0), cf * Vector3.new(x1, 0, z1)
	claim(c0.X, c0.Z, c1.X, c1.Z, 8)
	pathTo("PlotPath", cf * Vector3.new(x0, 0, 0), d, 10)
end

-- 6. portals to arenas that do not touch the hub (PortalScript teleports to the arena's ArenaStart marker)
local PO = K.folder(Hub, "Portals")
for _, po in ipairs(C.portals) do
	local d = DIR[po.face]
	local cf = CFrame.new(po.x, FY, po.z) * CFrame.Angles(0, yawTo(d), 0)   -- the portal's front looks along d
	local m = Instance.new("Model") m.Name = "Portal_" .. po.target m:SetAttribute("Target", po.target) m.Parent = PO
	local function lb(name, x0, y0, z0, x1, y1, z1, c, look, mat) return lbox(cf, m, name, x0, y0, z0, x1, y1, z1, c, look, mat) end
	lb("Base", -8, 0, -11, 8, 1, 11, C.stone)
	for _, sz in ipairs({ -1, 1 }) do
		for k = 0, 7 do lb("Pillar", -2, 1 + k * 3, sz * 9 - 2, 2, 4 + k * 3, sz * 9 + 2, k % 2 == 0 and po.color or C.white) end
	end
	lb("Beam", -2.5, 25, -11, 2.5, 28, 11, po.color)
	local pane = lb("Pane", -0.5, 1, -7, 0.5, 25, 7, po.color, "smooth", Enum.Material.Neon)
	pane.Transparency = 0.45 pane.CanCollide = false pane.CanQuery = false
	local pad = lb("PortalPad", -6, 1, -7, 6, 1.6, 7, po.color, "smooth", Enum.Material.Neon)
	pad.CanCollide = false pad:SetAttribute("Target", po.target)
	local board = lb("Sign", -1, 28, -10, 1, 34, 10, C.white, "smooth")
	sign(board, N.Right, po.name, po.color, rgb(40, 40, 46)) sign(board, N.Left, po.name, po.color, rgb(40, 40, 46))
	local c0, c1 = cf * Vector3.new(-10, 0, -13), cf * Vector3.new(10, 0, 13)
	claim(c0.X, c0.Z, c1.X, c1.Z, 6)
	pathTo("PortalPath", cf * Vector3.new(8, 0, 0), d, 8)
end
local scr = Instance.new("Script") scr.Name = "PortalScript"
scr.Source = [[
-- PortalScript (written by build_spawn.lua): touching a PortalPad (attribute Target = an arena's name) sends the player to
-- that arena's ArenaStart marker, facing along its lane.
local hub = script.Parent
local Areas = hub.Parent
local last = {}
for _, pad in ipairs(hub:GetDescendants()) do
	if pad:IsA("BasePart") and pad.Name == "PortalPad" and pad:GetAttribute("Target") then
		pad.Touched:Connect(function(hit)
			local char = hit.Parent
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if not root or not char:FindFirstChildOfClass("Humanoid") then return end
			local t = os.clock()
			if last[char] and t - last[char] < 2 then return end
			last[char] = t
			local arena = Areas:FindFirstChild(pad:GetAttribute("Target"))
			local mark = arena and arena:FindFirstChild("ArenaStart")
			if mark then
				local pos = mark.Position + Vector3.new(0, 4, 0)
				char:PivotTo(CFrame.lookAt(pos, pos - mark.CFrame.LookVector))
			end
		end)
	end
end
]]
scr.Parent = Hub

-- 7. decor: lamp posts along the avenues, benches round the plaza, trees and flowers in the free grass, trees on the
--    corner cliffs, two balloons
local Dd = K.folder(Hub, "Decor")
local rp = RaycastParams.new() rp.FilterType = Enum.RaycastFilterType.Include rp.FilterDescendantsInstances = { G, W, P }
local function placeG(lib, name, x, z, s, yaw)
	local r = workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -400, 0), rp)
	if r then return prop(Dd, lib, name, Vector3.new(x, r.Position.Y - 0.2, z), s, yaw) end
end
local function free(x, z, r)
	if math.abs(x) > H - 26 - r or math.abs(z) > H - 26 - r then return false end      -- exits, arches, corners
	for _, q in ipairs(used) do if x > q[1] - r and x < q[3] + r and z > q[2] - r and z < q[4] + r then return false end end
	return true
end
local function onPath(x, z)
	for _, p in ipairs(P:GetChildren()) do
		if p.Name ~= "Avenue" and p.Name ~= "AvenueEdge" and math.abs(x - p.Position.X) < p.Size.X / 2 + 2 and math.abs(z - p.Position.Z) < p.Size.Z / 2 + 2 then return true end
	end
	return false
end
for t = 72, H - 30, 36 do
	for _, s in ipairs({ -1, 1 }) do
		for _, o in ipairs({ { A + 6, t }, { -(A + 6), t }, { t, A + 6 }, { t, -(A + 6) } }) do
			local x, z = o[1], s * o[2]
			if math.abs(o[1]) ~= A + 6 then x, z = s * o[1], o[2] end
			if not onPath(x, z) then placeG(lobby, "LampPost", x, z, 1.2, 0) end
		end
	end
end
for _, o in ipairs({ { -56, -56 }, { 56, -56 }, { -56, 56 }, { 56, 56 } }) do placeG(lobby, "Bench", o[1], o[2], 1.2, o[2] > 0 and 180 or 0) end
local trees, small, blocked = 0, 0, {}
for _ = 1, 900 do
	local x, z = rng:NextNumber(-H + 20, H - 20), rng:NextNumber(-H + 20, H - 20)
	local tree = trees < C.decorTrees and (small >= C.decorSmall or rng:NextNumber() < 0.4)
	local r = tree and 6 or 2.5
	local ok = free(x, z, r) and not onPath(x, z)
	for _, q in ipairs(blocked) do if ok and (q[1] - x) ^ 2 + (q[2] - z) ^ 2 < (q[3] + r) ^ 2 then ok = false end end
	if ok then
		local list = tree and C.trees or C.bushes
		if placeG(decor, list[rng:NextInteger(1, #list)], x, z, rng:NextNumber(1.0, 1.4), rng:NextInteger(0, 3) * 90) then
			table.insert(blocked, { x, z, r })
			if tree then trees += 1 else small += 1 end
		end
	end
	if trees >= C.decorTrees and small >= C.decorSmall then break end
end
for _ = 1, C.cliffTrees do                                -- on the corner cliffs
	local k = rng:NextInteger(0, 3)
	local v = CFrame.Angles(0, math.rad(90 * k), 0) * Vector3.new(rng:NextNumber(H + 14, H + cs - 6), 0, rng:NextNumber(H + 14, H + cs - 6))
	local list = rng:NextNumber() < 0.6 and C.trees or C.bushes
	placeG(decor, list[rng:NextInteger(1, #list)], v.X, v.Z, rng:NextNumber(1.0, 1.5), rng:NextInteger(0, 3) * 90)
end
for _, b in ipairs({ { "Balloon_Rainbow", -170, 70, 150 }, { "Balloon_Red", 180, 80, -170 } }) do
	prop(Dd, decor, b[1], Vector3.new(b[2], b[3], b[4]), 1.2, rng:NextNumber(0, 360))
end

local parts = 0
for _, dd in ipairs(Hub:GetDescendants()) do if dd:IsA("BasePart") then parts += 1 end end
workspace.CurrentCamera.CameraType = Enum.CameraType.Fixed
return ("Spawn hub %dx%d: %d plots, %d shops, %d exits, %d portals, trees %d, small props %d | %d parts")
	:format(2 * H, 2 * H, #C.plots, #C.shops, #C.exits, #C.portals, trees, small, parts)
