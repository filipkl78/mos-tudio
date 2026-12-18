-- dress_arenas.lua: run in Studio EDIT mode AFTER build_arenas.lua and after the prop packs are in ServerStorage
-- (prep_props.lua puts them there: ServerStorage.MeadowAssets / CandyAssets with one MeshPart per prop name).
-- Does, per arena (each step can be switched off in CONFIG.steps):
--   landmarks on the plateau and the open field (never over the lane), kept apart
--   noise-clustered groves on the terraces and the field (dense clumps + clearings, not an even sprinkle)
--   small props on the lane floor and the cliff ledge (ArenaKit scatterer: flat-top check, no overlap)
--   lane posts every 100 studs on both lane edges, a fence along the open side
--   lines across the lane every 50 studs with distance tags, a coloured zone line where each arena starts, a start line
--   clouds and hot-air balloons over the sides, floating particles
--   ReplicatedStorage.ArenaZones (arena list + lighting looks) and the ArenaLighting LocalScript that blends them
-- Re-running replaces what it made (Nature, Landmarks, Lane, Sky, Sparkles folders of each arena).
local CONFIG = {
	folder = "Arenas",
	wallSide = 1, fieldX = 300,                      -- same as build_arenas.lua
	lineEvery = 50, lineLabels = true, postEvery = 100,
	startZ = 62,                                     -- distances on the tags count from here (the first arena's start)
	steps = { landmarks = true, groves = true, scatter = true, lane = true, lines = true, sky = true, mountains = true, sparkles = true,
		lighting = true },
	-- multipliers on every count below (the Part-built map file uses about half, see tools/preview/harness.luau)
	density = { groves = 1, floor = 1, ledge = 1, laneTrees = 1, landmarks = 1, sky = 1, fence = 1, lily = 1 },
	postName = nil,                                  -- use this lane post prop everywhere (e.g. "LanePost_Lite")
	mountainCell = 4, mountainStep = 4,              -- far mountain grid and step height in studs
	editLook = true,                                 -- also show the first arena's look in Edit mode (the place's own
	--                                                  lighting is saved once in Lighting.ArenaBaseLook and used outside)
	-- per arena: floor / ledge = {count, |x| range, props, scale min, scale max, gap}; laneTrees = the same, on the lane
	-- floor next to the cliffs; groves = per100 tries per 100 studs per side; landmarks = {prop, count, scale, side};
	-- sky = {prop, count, y min, y max}; mountains = groups of far stepped mountains (canyon screenshots only)
	arenas = {
		{
			zone = "Meadow", pack = "MeadowAssets", label = "MEADOW",
			c1 = Color3.fromRGB(120, 230, 70), c2 = Color3.fromRGB(40, 170, 60),
			floor = { 34, { 6, 40 }, { "Grass", "Flowers", "Tulips", "Grass", "Flowers", "Mushroom" }, 1.0, 1.4, 1.3 },
			laneTrees = { 22, { 44, 55 }, { "Birch", "Oak", "Oak_Small", "Birch_Tall", "Bush_Big", "Mushroom_Big", "Sunflower_Tall" }, 1.0, 1.3, 1.0 },
			ledge = { 60, { 62, 86 }, { "Grass", "Bush", "Flowers", "Mushroom", "Sunflower", "Tulips", "Rock", "Bush_Light" }, 1.0, 1.4, 0.9 },
			groves = { per100 = 80, noise = 55, seed = 1301,
				trees = { "Oak", "Oak_Big", "Oak_Deep", "Birch", "Birch_Tall", "Oak", "Birch" },
				under = { "Sunflower_Tall", "Sunflower", "Mushroom_Big", "Mushroom", "Flowers", "Tulips", "Bush", "Bush_Big", "Rock", "Grass" },
				treeScale = { 1.0, 1.5 }, underScale = { 0.9, 1.4 } },
			landmarks = { { "Mushroom_Big", 6, 1.6 }, { "Oak_Big", 4, 1.5 }, { "Sunflower_Tall", 6, 1.5 } },
			sky = { { "Cloud", 6, 85, 140 }, { "Cloud_Big", 4, 95, 150 } },
			mountains = {
				{ n = 2, x = { 320, 380 }, r = { 44, 58 }, peak = { 48, 66 }, y = 18,          -- terracotta with sandy tops
					bands = { Color3.fromRGB(184, 98, 64), Color3.fromRGB(204, 116, 74), Color3.fromRGB(220, 136, 88) },
					cap = Color3.fromRGB(240, 214, 162), capFrom = 0.72 },
				{ n = 1, x = { 470, 520 }, r = { 64, 76 }, peak = { 88, 104 }, y = 10,          -- snowy peaks further out
					bands = { Color3.fromRGB(150, 160, 178), Color3.fromRGB(176, 186, 202) },
					cap = Color3.fromRGB(244, 248, 252), capFrom = 0.6 },
			},
			post = nil,                                 -- the canyon screenshots have no lane posts, only the lines
			glow = {},
			sparkle = { rate = 3, cols = { Color3.fromRGB(255, 255, 210), Color3.fromRGB(255, 255, 255) } },
			look = { ClockTime = 13.6, Brightness = 2.6, Ambient = Color3.fromRGB(128, 128, 138), OutdoorAmbient = Color3.fromRGB(150, 150, 160),
				Exposure = 0.1, Density = 0.24, AtmoColor = Color3.fromRGB(199, 226, 255), Decay = Color3.fromRGB(110, 165, 225), Haze = 0.8,
				Tint = Color3.fromRGB(255, 253, 246), Sat = 0.18, Contrast = 0.04, Bright = 0.02, Bloom = 0.6, Rays = 0.05 },
		},
		{
			zone = "Jungle", pack = "JungleAssets", label = "JUNGLE",
			c1 = Color3.fromRGB(80, 220, 90), c2 = Color3.fromRGB(20, 130, 70),
			floor = { 30, { 6, 28 }, { "Fern", "FlowerBed", "Mushroom", "Fern_B", "JungleBush", "FlowerBed" }, 1.0, 1.4, 1.3 },
			laneTrees = { 20, { 44, 55 }, { "JungleTree", "JungleTree_Small", "JungleTree_Tall", "JungleBush_Big", "Mushroom_Big" }, 1.0, 1.25, 1.0 },
			ledge = { 60, { 62, 86 }, { "Fern", "JungleBush", "Mushroom", "FlowerBed", "MossRock", "Fern_B" }, 1.0, 1.4, 0.9 },
			lily = { 26, { "LilyPad", "LilyPad_B" } },
			groves = { per100 = 80, noise = 50, seed = 1351,
				trees = { "JungleTree", "JungleTree_Tall", "JungleTree_Wide", "JungleTree_Small", "JungleTree", "Cherry" },
				under = { "Fern", "Fern_B", "JungleBush", "JungleBush_Big", "MossRock", "Mushroom", "Mushroom_Big", "FlowerBed" },
				treeScale = { 1.0, 1.4 }, underScale = { 0.9, 1.4 } },
			landmarks = { { "GiantTree", 2, 1.3 }, { "Cherry_Big", 4, 1.4 }, { "MossRock_Big", 4, 1.5 } },
			sky = { { "Cloud", 5, 90, 140 }, { "Cloud_Big", 3, 100, 150 } },
			mountains = {
				{ n = 2, x = { 330, 400 }, r = { 52, 66 }, peak = { 70, 90 }, y = 14,
					bands = { Color3.fromRGB(150, 160, 178), Color3.fromRGB(174, 184, 200), Color3.fromRGB(200, 208, 220) },
					cap = Color3.fromRGB(246, 249, 253), capFrom = 0.55 },
			},
			post = nil,
			glow = {},
			sparkle = { rate = 4, cols = { Color3.fromRGB(200, 255, 170), Color3.fromRGB(255, 255, 255) } },
			look = { ClockTime = 13.2, Brightness = 2.3, Ambient = Color3.fromRGB(110, 130, 110), OutdoorAmbient = Color3.fromRGB(135, 155, 135),
				Exposure = 0.05, Density = 0.32, AtmoColor = Color3.fromRGB(196, 232, 210), Decay = Color3.fromRGB(96, 160, 120), Haze = 1.3,
				Tint = Color3.fromRGB(246, 255, 244), Sat = 0.2, Contrast = 0.05, Bright = 0.0, Bloom = 0.6, Rays = 0.08 },
		},
		{
			zone = "Farm", pack = "MeadowAssets", label = "FARM",
			c1 = Color3.fromRGB(150, 235, 80), c2 = Color3.fromRGB(60, 180, 60),
			floor = { 46, { 6, 55 }, { "Grass", "Flowers", "Tulips", "Grass", "Flowers", "Mushroom" }, 1.0, 1.4, 1.3 },
			ledge = { 70, { 62, 86 }, { "Grass", "Bush", "Flowers", "Mushroom", "Sunflower", "Tulips", "Oak_Small", "Rock", "Bush_Light" }, 1.0, 1.4, 0.9 },
			groves = { per100 = 95, noise = 60, seed = 1401,
				trees = { "Oak", "Oak_Big", "Oak_Deep", "Birch", "Birch_Tall", "Pine", "Pine_Big", "Blossom", "Blossom_Lilac", "Oak" },
				under = { "Bush", "Bush_Big", "Bush_Light", "Flowers", "Tulips", "Grass", "Sunflower", "Sunflower_Tall", "Mushroom",
					"Mushroom_Big", "Rock", "Rock_Big", "HayBale", "Pumpkin" },
				treeScale = { 1.0, 1.5 }, underScale = { 0.9, 1.4 } },
			landmarks = { { "Windmill", 3, 1.3, "field" }, { "Cottage_Red", 2, 1.15 }, { "Cottage_Blue", 2, 1.15 }, { "Well", 2, 1.1, "field" },
				{ "Barrel", 4, 1.2 } },
			sky = { { "Cloud", 6, 85, 140 }, { "Cloud_Big", 4, 95, 150 }, { "Balloon_Rainbow", 2, 45, 85 }, { "Balloon_Red", 2, 50, 90 } },
			post = "LanePost", fence = "Fence", postScale = 1.0,
			glow = {},
			sparkle = { rate = 3, cols = { Color3.fromRGB(255, 255, 210), Color3.fromRGB(255, 255, 255) } },
			look = { ClockTime = 13.6, Brightness = 2.6, Ambient = Color3.fromRGB(128, 128, 138), OutdoorAmbient = Color3.fromRGB(150, 150, 160),
				Exposure = 0.1, Density = 0.26, AtmoColor = Color3.fromRGB(199, 226, 255), Decay = Color3.fromRGB(110, 165, 225), Haze = 0.9,
				Tint = Color3.fromRGB(255, 253, 246), Sat = 0.18, Contrast = 0.04, Bright = 0.02, Bloom = 0.6, Rays = 0.05 },
		},
		{
			zone = "CandyLand", pack = "CandyAssets", label = "CANDY LAND",
			c1 = Color3.fromRGB(255, 150, 210), c2 = Color3.fromRGB(120, 220, 200),
			floor = { 50, { 6, 55 }, { "Sprinkles", "Sweets", "Gumdrops", "Sprinkles", "Donut", "Sweets" }, 1.0, 1.3, 1.3 },
			ledge = { 70, { 62, 86 }, { "Gumdrops", "Sweets", "Cupcake", "Lollipop_Mint", "CottonTree_Mint", "RockCandy", "Donut", "Sprinkles" }, 1.0, 1.4, 0.9 },
			groves = { per100 = 95, noise = 60, seed = 2402,
				trees = { "CottonTree_Pink", "CottonTree_Blue", "CottonTree_Purple", "SwirlTree", "SwirlTree_Big", "Lollipop", "Lollipop_Blue",
					"Lollipop_Rainbow", "CandyCane", "CottonTree_Pink" },
				under = { "Gumdrops", "Sweets", "Sprinkles", "Cupcake", "Cupcake_Pink", "Donut", "Donut_Choco", "IceCream", "IceCream_Double",
					"RockCandy", "RockCandy_Big", "Lollipop_Mint", "CottonTree_Mint" },
				treeScale = { 1.0, 1.5 }, underScale = { 0.9, 1.35 } },
			landmarks = { { "Lollipop_Giant", 2, 1.2 }, { "IceCream_Tower", 1, 1.0, "field" }, { "Cake", 2, 1.2 }, { "GingerHouse", 3, 1.2 },
				{ "Donut_Stand", 2, 1.1, "field" }, { "CandyCane_Big", 3, 1.0 }, { "Cupcake_Big", 3, 1.3 }, { "Donut_Big", 2, 1.2 } },
			sky = { { "Cloud", 6, 85, 140 }, { "Cloud_Big", 4, 95, 150 }, { "Balloon_Stripe", 2, 45, 85 }, { "Balloon_Rainbow", 2, 50, 90 } },
			post = "LanePost", fence = "Fence", postScale = 1.0,
			glow = {},
			sparkle = { rate = 6, cols = { Color3.fromRGB(255, 190, 230), Color3.fromRGB(255, 255, 255) } },
			look = { ClockTime = 14.2, Brightness = 2.4, Ambient = Color3.fromRGB(150, 122, 150), OutdoorAmbient = Color3.fromRGB(172, 150, 176),
				Exposure = 0.12, Density = 0.32, AtmoColor = Color3.fromRGB(255, 206, 232), Decay = Color3.fromRGB(255, 160, 205), Haze = 1.5,
				Tint = Color3.fromRGB(255, 244, 250), Sat = 0.22, Contrast = 0.03, Bright = 0.03, Bloom = 0.8, Rays = 0.06 },
		},
		{
			zone = "Pastel", pack = "CandyAssets", label = "PASTEL",
			c1 = Color3.fromRGB(200, 170, 255), c2 = Color3.fromRGB(120, 220, 230),
			floor = { 46, { 6, 55 }, { "Sprinkles", "Gumdrops", "Sweets", "Sprinkles", "Donut" }, 1.0, 1.3, 1.3 },
			ledge = { 70, { 62, 86 }, { "Gumdrops", "Cupcake_Pink", "CottonTree_Purple", "CottonTree_Blue", "RockCandy", "Sprinkles" }, 1.0, 1.4, 0.9 },
			groves = { per100 = 95, noise = 60, seed = 2452,
				trees = { "CottonTree_Purple", "CottonTree_Blue", "CottonTree_Pink", "SwirlTree", "CottonTree_Purple", "Lollipop_Rainbow",
					"Lollipop_Blue", "CottonTree_Blue" },
				under = { "Gumdrops", "Sweets", "Sprinkles", "Cupcake_Pink", "Cupcake", "Donut", "IceCream", "RockCandy", "RockCandy_Big",
					"CottonTree_Mint" },
				treeScale = { 1.0, 1.5 }, underScale = { 0.9, 1.35 } },
			landmarks = { { "GingerHouse", 3, 1.2 }, { "Cake", 1, 1.2 }, { "Lollipop_Giant", 2, 1.1 }, { "Donut_Stand", 1, 1.1, "field" },
				{ "Cupcake_Big", 3, 1.3 } },
			sky = { { "Cloud", 8, 80, 140 }, { "Cloud_Big", 5, 90, 150 }, { "Balloon_Rainbow", 2, 45, 85 }, { "Balloon_Stripe", 1, 50, 90 } },
			post = "LanePost", fence = "Fence", postScale = 1.0,
			glow = {},
			sparkle = { rate = 6, cols = { Color3.fromRGB(200, 230, 255), Color3.fromRGB(255, 255, 255) } },
			look = { ClockTime = 14.0, Brightness = 2.3, Ambient = Color3.fromRGB(130, 146, 160), OutdoorAmbient = Color3.fromRGB(160, 176, 190),
				Exposure = 0.12, Density = 0.4, AtmoColor = Color3.fromRGB(190, 236, 240), Decay = Color3.fromRGB(140, 210, 225), Haze = 2.0,
				Tint = Color3.fromRGB(246, 252, 255), Sat = 0.12, Contrast = 0.02, Bright = 0.03, Bloom = 0.8, Rays = 0.04 },
		},
	},
}
local SS, RS = game:GetService("ServerStorage"), game:GetService("ReplicatedStorage")
local C = CONFIG
local function fresh(ms) local c = ms:Clone() c.Parent = ms.Parent local m = require(c) c:Destroy() return m end
local K = fresh(SS.ArenaKit)
local DEN = C.density or {}
local function many(n, key, min) return math.max(min or 0, math.floor(n * (DEN[key] or 1) + 0.5)) end
local HW, FY = K.HW, K.FY
local Areas = workspace[C.folder]
local report = {}

local function folder(parent, name, reset)
	local f = parent:FindFirstChild(name)
	if f and reset then f:Destroy() f = nil end
	if not f then f = Instance.new("Folder") f.Name = name f.Parent = parent end
	return f
end

for _, A in ipairs(C.arenas) do
	local Z = Areas:FindFirstChild(A.zone)
	assert(Z, "arena not built yet: " .. A.zone .. " (run build_arenas.lua)")
	local placed = Z:GetAttribute("PlacedYaw")             -- turned to its spoke by an earlier run: dress it facing north
	if placed and placed ~= 0 then Z:PivotTo(CFrame.Angles(0, -math.rad(placed), 0) * Z:GetPivot()) end
	Z:SetAttribute("PlacedYaw", nil)
	local zBase = Z:GetAttribute("Base") or C.startZ        -- distances count from where the spoke leaves the hub
	local lib = SS:FindFirstChild(A.pack)
	assert(lib, "prop pack missing: ServerStorage." .. A.pack .. " (import the GLB and run prep_props.lua)")
	local z0, z1 = Z:GetAttribute("z0"), Z:GetAttribute("z1")
	local ZR = { z0 + 16, z1 - 16 }
	local canyon = Z:GetAttribute("Layout") == "canyon"           -- set by build_arenas.lua
	local wallSide = canyon and 0 or (C.wallSide ~= 0 and C.wallSide or 1)
	local fieldSide = wallSide ~= 0 and -wallSide or nil
	local line = {}
	local function src(n)
		local p = K.findProp(lib, n)
		if not p and A.postPack and SS:FindFirstChild(A.postPack) then p = K.findProp(SS[A.postPack], n) end
		assert(p, "prop missing from " .. A.pack .. ": " .. n)
		return p
	end
	-- side ranges (|x|): plateau / terraces behind the cliff, the open field past the fence
	local ranges = {}
	if wallSide == 0 then ranges = { { 1, 100, 276 }, { -1, 100, 276 } }
	else ranges = { { wallSide, 100, 276 }, { fieldSide, HW + 14, C.fieldX - 6 } } end
	local function sideRange(kind)
		if wallSide == 0 then return ranges[math.random(1, 2)] end
		if kind == "field" then return ranges[2] elseif kind == "cliff" then return ranges[1] end
		return nil
	end

	-- one ray down onto the arena's ground (terraces, plateau tops, floor cells), lowest of 5 samples under a footprint
	local rp = RaycastParams.new() rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { Z:FindFirstChild("Terraces"), Z:FindFirstChild("Shelves"), Z:FindFirstChild("Ground") }
	local function groundY(x, z, rad)
		local best
		for _, o in ipairs({ { 0, 0 }, { rad, rad }, { -rad, rad }, { rad, -rad }, { -rad, -rad } }) do
			local r = workspace:Raycast(Vector3.new(x + o[1], 400, z + o[2]), Vector3.new(0, -500, 0), rp)
			if r then best = best and math.min(best, r.Position.Y) or r.Position.Y end
			if rad == 0 then break end
		end
		return best
	end
	local taken = {}                                   -- {x, z, r}: landmarks and lane furniture keep groves off them
	local function free(x, z, r)
		for _, q in ipairs(taken) do local dx, dz = q[1] - x, q[2] - z if dx * dx + dz * dz < (q[3] + r) ^ 2 then return false end end
		return true
	end
	local function place(parent, name, x, z, s, yaw, rad, sink)
		local base = src(name)
		local y = groundY(x, z, rad or 0)
		if not y then return nil end
		local p = base:Clone() p.Anchored = true p.CanCollide = false p.CanTouch = false p.CanQuery = false
		p.Color = Color3.new(1, 1, 1) p.Size = p.Size * s p:SetAttribute("Prop", name) p.Name = name
		if p.Size.Magnitude < 5 then p.CastShadow = false end
		p.CFrame = CFrame.new(x, y + p.Size.Y / 2 - (sink or 0.2), z) * CFrame.Angles(0, math.rad(yaw or 0), 0)
		p.Parent = parent
		return p
	end

	-- landmarks first, spread along the arena, on the plateau or the open field, never over the lane (|x| > 100)
	if C.steps.landmarks then
		local L = folder(Z, "Landmarks", true) local rng = Random.new(7 + z0) local n, k = 0, 0
		for _, lm in ipairs(A.landmarks) do
			local name, count, s, pref = lm[1], many(lm[2], "landmarks", 1), lm[3] or 1, lm[4]
			local v = src(name).Size * s
			local r = math.max(v.X, v.Z) * 0.5
			for i = 1, count do
				k += 1
				local rg = sideRange(pref) or ranges[(k % #ranges) + 1]
				for _try = 1, 30 do
					local z = z0 + (z1 - z0) * (i - 0.5) / count + rng:NextNumber(-60, 60)
					z = math.clamp(z, z0 + 20 + r, z1 - 20 - r)
					local ax = rng:NextNumber(math.max(rg[2], 104) + r, rg[3] - r)
					local x = rg[1] * ax
					if free(x, z, r + 3) then
						local yaw = (rg[1] > 0 and 270 or 90) + rng:NextInteger(-1, 1) * 15
						local p = place(L, name, x, z, s, yaw, r * 0.6, 0.6)
						if p then
							p.CanCollide = true p.CanQuery = true
							table.insert(taken, { x, z, r + 2 })
							n += 1
							break
						end
					end
				end
			end
		end
		table.insert(line, "landmarks " .. n)
	end

	-- lane furniture: posts on both lane edges, a fence along the open side
	if C.steps.lane then
		local LN = folder(Z, "Lane", true) local n, f = 0, 0
		for zz = zBase + math.ceil((z0 + 20 - zBase) / C.postEvery) * C.postEvery, A.post and z1 - 20 or -math.huge, C.postEvery do
			for _, sd in ipairs({ 1, -1 }) do
				local open = fieldSide and sd == fieldSide
				local x = open and sd * (HW + 5) or sd * (HW - 3)
				local p = place(LN, C.postName or A.post, x, zz, A.postScale or 1, 0, 0, 0.3)
				if p then p.CanCollide = not open p.CanQuery = true n += 1 table.insert(taken, { x, zz, 4 }) end
			end
		end
		if fieldSide and A.fence then
			local base = src(A.fence)
			local turn = base.Size.X > base.Size.Z and 90 or 0             -- run the fence along the lane (Z)
			local len = math.max(base.Size.X, base.Size.Z)
			local zz = z0 + 6
			local every, slot = math.max(1, math.floor(1 / (DEN.fence or 1) + 0.5)), 0
			while zz + len < z1 - 4 do
				local zc = zz + len / 2
				local nearPost = math.abs((zc - zBase) - math.floor((zc - zBase) / C.postEvery + 0.5) * C.postEvery) < len / 2 + 3
				slot += 1
				if not nearPost and slot % every == 0 then
					local p = place(LN, A.fence, fieldSide * (HW + 1.5), zc, 1, turn, 0, 0.3)
					if p then f += 1 end
				end
				zz += len + 2
			end
		end
		table.insert(line, ("posts %d fence %d"):format(n, f))
	end

	-- groves: noise-clustered trees with undergrowth at their edges, on the terraces, plateau and field
	local N = folder(Z, "Nature", true)
	if C.steps.groves then
		local g = A.groves local G = folder(N, "Groves") local rng = Random.new(g.seed) local n = 0
		local tries = math.floor(g.per100 * (DEN.groves or 1) * (z1 - z0) / 100) * #ranges
		for k = 1, tries do
			local rg = ranges[rng:NextInteger(1, #ranges)]
			local ax, z = rng:NextNumber(rg[2], rg[3]), rng:NextNumber(ZR[1], ZR[2])
			local x = rg[1] * ax
			local dens = math.noise(x / g.noise, z / g.noise, rg[1] * 5.2 + g.seed % 97)
			if dens > -0.25 then
				local tree = dens > 0
				local list = tree and g.trees or g.under
				local sc = tree and g.treeScale or g.underScale
				local name = list[rng:NextInteger(1, #list)]
				if free(x, z, tree and 3 or 1.5) then
					if place(G, name, x, z, rng:NextNumber(sc[1], sc[2]), rng:NextInteger(0, 3) * 90) then n += 1 end
				end
			end
			if k % 300 == 0 then task.wait() end
		end
		table.insert(line, "grove props " .. n)
	end

	-- small props on the lane floor (both halves) and on the cliff's T1 ledge
	if C.steps.scatter then
		local SC = K.scatterer(Z, { lib })
		for _, q in ipairs(taken) do table.insert(SC.placed, { q[1], q[2], q[3] }) end
		if A.laneTrees then                          -- trees on the lane floor along the cliffs (canyon screenshots)
			local lt = A.laneTrees
			local t = SC.scatter(folder(N, "LaneTrees"), many(lt[1], "laneTrees"), lt[2], ZR, FY - 1, FY + 1, lt[3], lt[4], lt[5], lt[6])
			table.insert(line, "lane trees " .. t)
		end
		if A.lily then                               -- lily pads floating on the stream
			local W = {}
			for _, p in ipairs(Z.Ground:GetChildren()) do if p.Name == "Water" then table.insert(W, p) end end
			local LP = folder(N, "Lily") local rng = Random.new(z0 + 5) local n = 0
			for i = 1, (#W > 0 and many(A.lily[1], "lily") or 0) do
				local w = W[rng:NextInteger(1, #W)]
				local name = A.lily[2][rng:NextInteger(1, #A.lily[2])]
				local p = src(name):Clone() p.Anchored = true p.CanCollide = false p.CanQuery = false p.CanTouch = false p.CastShadow = false
				p.Color = Color3.new(1, 1, 1) p:SetAttribute("Prop", name) p.Name = name
				local x = w.Position.X + rng:NextNumber(-w.Size.X / 2 + 2.5, w.Size.X / 2 - 2.5)
				local z = w.Position.Z + rng:NextNumber(-w.Size.Z / 2, w.Size.Z / 2)
				p.CFrame = CFrame.new(x, w.Position.Y + w.Size.Y / 2 + p.Size.Y / 2 - 0.4, z) * CFrame.Angles(0, math.rad(rng:NextNumber(0, 360)), 0)
				p.Parent = LP n += 1
			end
			table.insert(line, "lily pads " .. n)
		end
		local fl = A.floor
		local f = folder(N, "Floor")
		local nf = many(fl[1], "floor")
		local a = SC.scatter(f, nf // 2, fl[2], ZR, FY - 1, FY + 1, fl[3], fl[4], fl[5], fl[6], -1)
			+ SC.scatter(f, nf // 2, fl[2], ZR, FY - 1, FY + 1, fl[3], fl[4], fl[5], fl[6], 1)
		local ld = A.ledge
		local b = SC.scatter(folder(N, "Ledge"), many(ld[1], "ledge"), ld[2], ZR, 15, 17, ld[3], ld[4], ld[5], ld[6], wallSide ~= 0 and wallSide or nil)
		table.insert(line, ("floor %d ledge %d"):format(a, b))
	end

	-- lines across the lane with distance tags, the zone line, the start line
	if C.steps.lines then
		local D = folder(Z, "Lines", true) local n = 0
		local function strip(name, zc, depth, col, neon, h)
			local p = Instance.new("Part") p.Name = name p.Anchored = true p.CanCollide = false p.CanTouch = false p.CanQuery = false
			p.CastShadow = false p.Material = neon and Enum.Material.Neon or Enum.Material.SmoothPlastic p.Color = col
			p.TopSurface = Enum.SurfaceType.Smooth p.BottomSurface = Enum.SurfaceType.Smooth
			p.Size = Vector3.new(HW * 2, h or 0.2, depth) p.CFrame = CFrame.new(0, FY + 0.25 + (h or 0.2) / 2, zc) p.Parent = D  -- above the 0.2 floor patches
			return p
		end
		for zz = zBase + math.ceil((z0 + 1 - zBase) / C.lineEvery) * C.lineEvery, z1 - 20, C.lineEvery do   -- every 50 from the hub
			strip("Line" .. zz, zz, 1.4, Color3.fromRGB(255, 255, 255), false)
			if C.lineLabels then
				for _, sd in ipairs({ 1, -1 }) do
					local tag = Instance.new("Part") tag.Name = "Tag" .. zz tag.Anchored = true tag.CanCollide = false tag.CanQuery = false
					tag.CanTouch = false tag.CastShadow = false tag.Material = Enum.Material.SmoothPlastic tag.Color = Color3.fromRGB(30, 30, 34)
					tag.TopSurface = Enum.SurfaceType.Smooth tag.BottomSurface = Enum.SurfaceType.Smooth
					tag.Size = Vector3.new(6, 0.24, 3) tag.CFrame = CFrame.new(sd * (HW - 6), FY + 0.37, zz - 3) tag.Parent = D
					local sg = Instance.new("SurfaceGui") sg.Face = Enum.NormalId.Top sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
					sg.PixelsPerStud = 40 sg.LightInfluence = 0 sg.Parent = tag
					local tl = Instance.new("TextLabel") tl.BackgroundTransparency = 1 tl.Size = UDim2.fromScale(1, 1)
					tl.Text = tostring(zz - zBase) tl.TextScaled = true tl.Font = Enum.Font.FredokaOne
					tl.TextColor3 = Color3.new(1, 1, 1) tl.Rotation = 180 tl.Parent = sg
				end
			end
			n += 1
		end
		strip("ZoneLine", z0 + 1.5, 3, A.c1, true, 0.3)
		if Z:GetAttribute("HubStart") or (Z:GetAttribute("HubStart") == nil and A == C.arenas[1]) then
			for i = 0, HW * 2 / 4 - 1 do                 -- yellow / white checker start strip
				for j = 0, 1 do
					local p = Instance.new("Part") p.Name = "Start" p.Anchored = true p.CanCollide = false p.CanQuery = false p.CanTouch = false
					p.CastShadow = false p.Material = Enum.Material.SmoothPlastic
					p.Color = (i + j) % 2 == 0 and Color3.fromRGB(255, 220, 60) or Color3.fromRGB(255, 255, 255)
					p.TopSurface = Enum.SurfaceType.Smooth p.BottomSurface = Enum.SurfaceType.Smooth
					p.Size = Vector3.new(4, 0.24, 4) p.CFrame = CFrame.new(-HW + 2 + i * 4, FY + 0.37, z0 + 6 + j * 4) p.Parent = D
				end
			end
		end
		table.insert(line, "lines " .. n)
	end

	-- clouds and balloons over the sides, never over the lane
	if C.steps.sky then
		local S = folder(Z, "Sky", true) local rng = Random.new(31 + z0) local n = 0
		for _, sk in ipairs(A.sky) do
			local cnt = many(sk[2], "sky")
			for i = 1, cnt do
				local sd = (#ranges == 1 or rng:NextNumber() < 0.5) and ranges[1][1] or ranges[2][1]
				local x = sd * rng:NextNumber(110, C.fieldX)
				local z = z0 + (z1 - z0) * (i - rng:NextNumber(0.1, 0.9)) / cnt
				local p = src(sk[1]):Clone() p.Anchored = true p.CanCollide = false p.CanQuery = false p.CanTouch = false
				p.CastShadow = false p.Color = Color3.new(1, 1, 1) p:SetAttribute("Prop", sk[1]) p.Name = sk[1]
				p.CFrame = CFrame.new(x, rng:NextNumber(sk[3], sk[4]), z) * CFrame.Angles(0, math.rad(rng:NextNumber(0, 360)), 0)
				p.Parent = S n += 1
			end
		end
		table.insert(line, "sky " .. n)
	end

	-- far stepped mountains behind the plateaus (canyon screenshots): never closer than |x| 290
	if C.steps.mountains and A.mountains then
		local MT = folder(Z, "Mountains", true) local rng = Random.new(z0 * 3 + 1) local parts, k = 0, 0
		local sides = canyon and { 1, -1 } or { wallSide }
		for _, grp in ipairs(A.mountains) do
			for _, sd in ipairs(sides) do
				for i = 1, grp.n do
					k += 1
					local z = z0 + (z1 - z0) * (i - rng:NextNumber(0.25, 0.75)) / grp.n
					parts += K.mountain(MT, { x = sd * rng:NextNumber(grp.x[1], grp.x[2]), z = z, r = rng:NextNumber(grp.r[1], grp.r[2]),
						peak = rng:NextNumber(grp.peak[1], grp.peak[2]), y = grp.y or 18, seed = z0 + k * 7, bands = grp.bands,
						cap = grp.cap, capFrom = grp.capFrom, cell = C.mountainCell, step = C.mountainStep })
				end
			end
		end
		table.insert(line, "mountain parts " .. parts)
	end

	-- glow lights on a few props + floating particles over the lane
	if C.steps.sparkles then
		local lit = 0
		for _, p in ipairs(N:GetDescendants()) do
			local col = p:IsA("BasePart") and A.glow[p:GetAttribute("Prop") or p.Name]
			if col and lit < 200 then
				local l = Instance.new("PointLight") l.Color = col l.Range = 10 l.Brightness = 0.8 l.Shadows = false l.Parent = p lit += 1
			end
		end
		local E = folder(Z, "Sparkles", true)
		for zz = z0 + 40, z1 - 40, 80 do
			local v = Instance.new("Part") v.Name = "SparkleVolume" v.Anchored = true v.CanCollide = false v.CanQuery = false v.CanTouch = false
			v.Transparency = 1 v.Size = Vector3.new(HW * 2 + 40, 50, 80) v.Position = Vector3.new(0, FY + 30, zz) v.Parent = E
			local pe = Instance.new("ParticleEmitter") pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			pe.Color = ColorSequence.new(A.sparkle.cols[1], A.sparkle.cols[2]) pe.LightEmission = 1 pe.Rate = A.sparkle.rate
			pe.Lifetime = NumberRange.new(6, 10) pe.Speed = NumberRange.new(0.2, 0.8) pe.SpreadAngle = Vector2.new(180, 180)
			pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.4), NumberSequenceKeypoint.new(1, 0) })
			pe.Parent = v
		end
		table.insert(line, "lights " .. lit)
	end
	table.insert(report, A.zone .. ": " .. table.concat(line, " | "))
end

-- turn every arena to its side of the hub (build and dress work facing north; build_arenas.lua sets Spoke)
for _, A in ipairs(C.arenas) do
	local Z = Areas[A.zone]
	local yaw = Z:GetAttribute("Spoke") or 0
	if yaw ~= 0 then Z:PivotTo(CFrame.Angles(0, math.rad(yaw), 0) * Z:GetPivot()) end
	Z:SetAttribute("PlacedYaw", yaw)
end

-- ArenaZones module (arena list + looks) and the ArenaLighting LocalScript that blends the looks by camera position
local function fmt(v)
	if typeof(v) == "Color3" then
		return ("Color3.fromRGB(%d, %d, %d)"):format(math.floor(v.R * 255 + .5), math.floor(v.G * 255 + .5), math.floor(v.B * 255 + .5))
	end
	return tostring(v)
end
local LOOK_KEYS = { "ClockTime", "Brightness", "Ambient", "OutdoorAmbient", "Exposure", "Density", "AtmoColor", "Decay", "Haze",
	"Tint", "Sat", "Contrast", "Bright", "Bloom", "Rays" }
if C.steps.lighting then
	local rows = {}
	local hub = Areas:FindFirstChild("Spawn")                    -- build_spawn.lua's hub in front of the first lane
	if hub then
		local parts = {}
		for _, k in ipairs(LOOK_KEYS) do table.insert(parts, k .. " = " .. fmt(C.arenas[1].look[k])) end
		table.insert(rows, ('\t{ name = "Spawn", label = "SPAWN", z0 = %d, z1 = %d, spoke = 0, half = %d, c1 = %s, c2 = %s,\n\t\tlook = { %s } },')
			:format(hub:GetAttribute("z0"), hub:GetAttribute("z1"), hub:GetAttribute("Half") or 330, fmt(Color3.fromRGB(255, 210, 80)),
			fmt(Color3.fromRGB(255, 150, 60)), table.concat(parts, ", ")))
	end
	for _, A in ipairs(C.arenas) do
		local Z = Areas[A.zone]
		local parts = {}
		for _, k in ipairs(LOOK_KEYS) do table.insert(parts, k .. " = " .. fmt(A.look[k])) end
		table.insert(rows, ('\t{ name = "%s", label = "%s", z0 = %d, z1 = %d, spoke = %d, half = 330, c1 = %s, c2 = %s,\n\t\tlook = { %s } },')
			:format(A.zone, A.label, Z:GetAttribute("z0"), Z:GetAttribute("z1"), Z:GetAttribute("Spoke") or 0, fmt(A.c1), fmt(A.c2),
			table.concat(parts, ", ")))
	end
	local src = table.concat({
		"-- ArenaZones (written by dress_arenas.lua): the spawn hub and the arenas around it. Each arena is described facing",
		"-- north from the hub (z0..z1 along its lane, |x| <= half) and turned by `spoke` degrees about the hub centre.",
		"-- Z.at(worldPos) -> the entry at that position (or nil); Z.localPos(entry, worldPos) -> position in its own frame.",
		"-- ArenaLighting blends the looks by camera position.",
		"local Z = {}",
		"Z.FADE = 90",
		"Z.List = {",
		table.concat(rows, "\n"),
		"}",
		"for _, a in ipairs(Z.List) do a.cf = CFrame.Angles(0, math.rad(a.spoke or 0), 0) end",
		"function Z.origin()",
		"\tlocal f = workspace:FindFirstChild(\"" .. C.folder .. "\")",
		"\treturn f and f:GetAttribute(\"Origin\") or CFrame.new()",
		"end",
		"function Z.localPos(a, pos) return a.cf:PointToObjectSpace(Z.origin():PointToObjectSpace(pos)) end",
		"function Z.at(pos)",
		"\tfor _, a in ipairs(Z.List) do",
		"\t\tlocal q = Z.localPos(a, pos)",
		"\t\tif q.Z >= a.z0 and q.Z < a.z1 and math.abs(q.X) <= (a.half or 330) then return a end",
		"\tend",
		"\treturn nil",
		"end",
		"return Z",
	}, "\n")
	local mz = RS:FindFirstChild("ArenaZones") or Instance.new("ModuleScript")
	mz.Name = "ArenaZones" mz.Source = src mz.Parent = RS
	local sps = game:GetService("StarterPlayer"):FindFirstChildOfClass("StarterPlayerScripts")
	local ls = sps:FindFirstChild("ArenaLighting") or Instance.new("LocalScript")
	ls.Name = "ArenaLighting"
	ls.Source = [[
-- ArenaLighting (written by dress_arenas.lua): blends each arena's look (ReplicatedStorage.ArenaZones) by the camera's
-- position along the lanes, and fades back to the place's own lighting outside the arenas.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Z = require(game:GetService("ReplicatedStorage"):WaitForChild("ArenaZones"))
local function get(class, name)
	local o = Lighting:FindFirstChild(name) or Lighting:FindFirstChildOfClass(class)
	if not o then o = Instance.new(class) o.Name = name o.Parent = Lighting end
	return o
end
local atmo, cc, bloom, rays = get("Atmosphere", "Atmosphere"), get("ColorCorrectionEffect", "ColorCorrection"),
	get("BloomEffect", "Bloom"), get("SunRaysEffect", "SunRays")
local base = { ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient, Exposure = Lighting.ExposureCompensation, Density = atmo.Density, AtmoColor = atmo.Color,
	Decay = atmo.Decay, Haze = atmo.Haze, Tint = cc.TintColor, Sat = cc.Saturation, Contrast = cc.Contrast, Bright = cc.Brightness,
	Bloom = bloom.Intensity, Rays = rays.Intensity }
local saved = Lighting:FindFirstChild("ArenaBaseLook")            -- the place's own look, saved before the arenas changed it
if saved then for k in pairs(base) do local v = saved:GetAttribute(k) if v ~= nil then base[k] = v end end end
local function smooth(t) t = math.clamp(t, 0, 1) return t * t * (3 - 2 * t) end
local function blend(ws)
	local out = {}
	for k, v in pairs(base) do
		if typeof(v) == "Color3" then
			local r, g, b = 0, 0, 0
			for _, w in ipairs(ws) do local c = w[1][k] or v r += c.R * w[2] g += c.G * w[2] b += c.B * w[2] end
			out[k] = Color3.new(r, g, b)
		else
			local s = 0
			for _, w in ipairs(ws) do s += (w[1][k] or v) * w[2] end
			out[k] = s
		end
	end
	return out
end
local last = 0
RunService.RenderStepped:Connect(function()
	local now = os.clock()
	if now - last < 0.1 then return end
	last = now
	local cam = workspace.CurrentCamera
	if not cam then return end
	local ws, total = {}, 0
	for _, a in ipairs(Z.List) do
		local q = Z.localPos(a, cam.CFrame.Position)
		local w = smooth((q.Z - (a.z0 - Z.FADE / 2)) / Z.FADE) * smooth(((a.z1 + Z.FADE / 2) - q.Z) / Z.FADE)
			* smooth(((a.half or 330) + Z.FADE / 2 - math.abs(q.X)) / Z.FADE)
		if w > 0 then table.insert(ws, { a.look, w }) total += w end
	end
	if total > 1 then for _, w in ipairs(ws) do w[2] /= total end total = 1 end
	if total < 1 then table.insert(ws, { base, 1 - total }) end
	local L = blend(ws)
	Lighting.ClockTime = L.ClockTime Lighting.Brightness = L.Brightness Lighting.Ambient = L.Ambient
	Lighting.OutdoorAmbient = L.OutdoorAmbient Lighting.ExposureCompensation = L.Exposure
	atmo.Density = L.Density atmo.Color = L.AtmoColor atmo.Decay = L.Decay atmo.Haze = L.Haze
	cc.TintColor = L.Tint cc.Saturation = L.Sat cc.Contrast = L.Contrast cc.Brightness = L.Bright
	bloom.Intensity = L.Bloom rays.Intensity = L.Rays
end)
]]
	ls.Parent = sps
	local L, look = game:GetService("Lighting"), C.arenas[1].look
	local function get(class, name)
		local o = L:FindFirstChild(name) or L:FindFirstChildOfClass(class)
		if not o then o = Instance.new(class) o.Name = name o.Parent = L end
		return o
	end
	if not L:FindFirstChild("ArenaBaseLook") then                  -- save the place's own look once
		local atmo, cc = L:FindFirstChildOfClass("Atmosphere"), L:FindFirstChildOfClass("ColorCorrectionEffect")
		local bl, sr = L:FindFirstChildOfClass("BloomEffect"), L:FindFirstChildOfClass("SunRaysEffect")
		local cfg = Instance.new("Configuration") cfg.Name = "ArenaBaseLook"
		cfg:SetAttribute("ClockTime", L.ClockTime) cfg:SetAttribute("Brightness", L.Brightness) cfg:SetAttribute("Ambient", L.Ambient)
		cfg:SetAttribute("OutdoorAmbient", L.OutdoorAmbient) cfg:SetAttribute("Exposure", L.ExposureCompensation)
		if atmo then cfg:SetAttribute("Density", atmo.Density) cfg:SetAttribute("AtmoColor", atmo.Color) cfg:SetAttribute("Decay", atmo.Decay)
			cfg:SetAttribute("Haze", atmo.Haze) else cfg:SetAttribute("Density", 0) cfg:SetAttribute("Haze", 0) end
		if cc then cfg:SetAttribute("Tint", cc.TintColor) cfg:SetAttribute("Sat", cc.Saturation) cfg:SetAttribute("Contrast", cc.Contrast)
			cfg:SetAttribute("Bright", cc.Brightness) end
		cfg:SetAttribute("Bloom", bl and bl.Intensity or 0) cfg:SetAttribute("Rays", sr and sr.Intensity or 0)
		cfg.Parent = L
	end
	if not C.editLook then
		table.insert(report, "ArenaZones + ArenaLighting written")
		workspace.CurrentCamera.CameraType = Enum.CameraType.Fixed
		return table.concat(report, "\n")
	end
	-- edit mode: show the first arena's look right away (captures, building)
	L.ClockTime = look.ClockTime L.Brightness = look.Brightness L.Ambient = look.Ambient L.OutdoorAmbient = look.OutdoorAmbient
	L.ExposureCompensation = look.Exposure
	local atmo = get("Atmosphere", "Atmosphere") atmo.Density = look.Density atmo.Color = look.AtmoColor atmo.Decay = look.Decay atmo.Haze = look.Haze
	local cc = get("ColorCorrectionEffect", "ColorCorrection") cc.TintColor = look.Tint cc.Saturation = look.Sat cc.Contrast = look.Contrast
	cc.Brightness = look.Bright
	get("BloomEffect", "Bloom").Intensity = look.Bloom
	get("SunRaysEffect", "SunRays").Intensity = look.Rays
	table.insert(report, "ArenaZones + ArenaLighting written")
end

workspace.CurrentCamera.CameraType = Enum.CameraType.Fixed
return table.concat(report, "\n")
