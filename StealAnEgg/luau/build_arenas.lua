-- build_arenas.lua: run in Studio EDIT mode (MCP execute_luau / run_code, or the command bar). Builds the bare shape of
-- the Steal an Egg arenas (one per reference screenshot), one after another along +Z, the way the roblox-biome-zones
-- skill builds its zones:
--   1. registers each arena's theme (cliff, rim, floor tiles) from the texture ids stored on ServerStorage.LayeredFloorTex
--   2. opens the end wall of the arena it is chained behind (K.openEnd) and lays floor, the stepped cliff, the open field,
--      invisible bounds (K.segment)
--   3. adds plateau Tops behind every cliff (x 130..280, y 28) with solid ground under them
--   4. chops the floors into layered cells + world-space noise patches on the lane (LayeredFloor)
--   5. noise-terraces the plateaus and rolls gentle terraced hills over an open field (TerraceKit); arenas without a
--      terrace entry keep flat plateaus like the meadow and jungle screenshots
-- Props, posts, fences, lines, sky, particles and lighting are dress_arenas.lua. Run this first, LOOK at it, then dress.
-- Re-running rebuilds the listed arenas from scratch (each is destroyed first). CONFIG.only rebuilds just some of them.
-- Needs in ServerStorage: ArenaKit, LayeredFloor, TerraceKit (ModuleScripts from luau/*.lua) and the Folder
-- LayeredFloorTex with one attribute per texture (set_texture_ids.lua puts them there).
local CONFIG = {
	folder = "Arenas",              -- workspace Model holding one Model per arena
	wallSide = 1,                   -- one-side arenas: the stepped cliff is on +x and the open field on -x (-1 swaps them)
	fieldX = 300,                   -- the open field reaches x = -300
	openBound = "lane",             -- invisible wall on the open side at the lane edge ("lane") or at the field edge ("field")
	only = nil,                     -- e.g. { "CandyLand" } to rebuild just that arena
	-- HUB LAYOUT: the spawn hub (build_spawn.lua) is a square of +-300 around the origin. Every arena is built facing
	-- north from the hub edge (z0 = 300) and dress_arenas.lua turns it to its side at the end: spoke = 0 north,
	-- 90 east, 180 south, -90 west. after = "<zone>" chains an arena behind another one on the same spoke.
	startWall = false,              -- build_spawn.lua puts the spawn hub in front of the first lane; true closes it instead
	dripWidth = 2,                  -- studs per ragged lip piece step (4 halves the lip Parts)
	terraceCell = 4,                -- terrace grid in studs (8 = chunkier steps, about a third of the slabs)
	-- layout "canyon" = cliffs on both sides (screenshots 1-3), "oneSide" = cliff + open field (screenshots 4-6).
	-- Meadow north, Farm east, Candy Land south with Pastel behind it, Jungle west.
	-- terrace = nil keeps the plateaus flat (the meadow and jungle screenshots); river = {cx = 44} lays a stream.
	arenas = {
		{   -- screenshots 1-2: meadow canyon, flat grass plateaus, birches, sunflowers, mushrooms, mountains behind
			zone = "Meadow", key = "meadow", label = "Meadow", z0 = 300, z1 = 820, spoke = 0, seed = 71, layout = "canyon",
			floorCol = Color3.fromRGB(112, 212, 56), lowCol = Color3.fromRGB(158, 108, 64),
			tex = { low = "meadow_low", rim = "meadow_rim", base = "meadow_base", specks = "meadow_specks" },
			patches = {
				{ tex = "meadow_lush", col = Color3.fromRGB(88, 184, 46), scale = 30, thr = 0.32, off = 19 },
				{ tex = "meadow_clover", col = Color3.fromRGB(146, 224, 76), scale = 22, thr = 0.36, off = 57 },
			},
		},
		{   -- screenshot 3: jungle canyon with a stream, clay cliffs, tall layered trees, snowy peaks far away
			zone = "Jungle", key = "jungle", label = "Jungle", z0 = 300, z1 = 840, spoke = -90, seed = 79, layout = "canyon", river = { cx = 44 },
			floorCol = Color3.fromRGB(72, 160, 42), lowCol = Color3.fromRGB(194, 112, 50),
			bedCol = Color3.fromRGB(104, 76, 50), waterCol = Color3.fromRGB(70, 170, 220),
			tex = { low = "jungle_low", rim = "jungle_rim", base = "jungle_base", specks = "jungle_specks", bed = "jungle_bed" },
			patches = {
				{ tex = "jungle_moss", col = Color3.fromRGB(54, 134, 32), scale = 28, thr = 0.30, off = 23 },
				{ tex = "jungle_dirt", col = Color3.fromRGB(138, 92, 52), scale = 12, thr = 0.52, off = 61 },
			},
		},
		{   -- screenshot 4: farmland, cliff with terraced plateau on one side, open field with windmills on the other
			zone = "Farm", key = "farm", label = "Farm", z0 = 300, z1 = 880, spoke = 90, seed = 87, layout = "oneSide",
			floorCol = Color3.fromRGB(112, 212, 56), lowCol = Color3.fromRGB(158, 108, 64),
			tex = { low = "meadow_low", rim = "meadow_rim", base = "meadow_base", specks = "meadow_specks" },
			patches = {
				{ tex = "meadow_lush", col = Color3.fromRGB(88, 184, 46), scale = 30, thr = 0.30, off = 19 },
				{ tex = "meadow_clover", col = Color3.fromRGB(146, 224, 76), scale = 22, thr = 0.34, off = 57 },
				{ tex = "meadow_path", col = Color3.fromRGB(212, 182, 120), scale = 16, thr = 0.50, off = 83 },
			},
			terrace = { col = Color3.fromRGB(112, 212, 56), alt = "meadow_lush", altCol = Color3.fromRGB(88, 184, 46), altThr = 0.30,
				maxL = 7, scale = 110, seed = 91 },
			field = { maxL = 5, scale = 100, seed = 93, alt = "meadow_clover", altCol = Color3.fromRGB(146, 224, 76), altThr = 0.28 },
		},
		{   -- screenshot 5: candy land, chocolate cliffs with icing, mint ground, pink lane
			zone = "CandyLand", key = "candy", label = "Candy", z0 = 300, z1 = 920, spoke = 180, seed = 83, layout = "oneSide",
			floorCol = Color3.fromRGB(248, 164, 210), lowCol = Color3.fromRGB(146, 92, 64), topCol = Color3.fromRGB(148, 226, 208),
			tex = { low = "candy_low", rim = "candy_rim", base = "candy_base", specks = "candy_specks",
				field = "candy_mint_base", top = "candy_mint_base" },          -- mint ground on the field and plateaus
			patches = {
				{ tex = "candy_mint", col = Color3.fromRGB(140, 222, 204), scale = 30, thr = 0.24, off = 11 },
				{ tex = "candy_cream", col = Color3.fromRGB(252, 238, 208), scale = 22, thr = 0.30, off = 47 },
			},
			terrace = { col = Color3.fromRGB(148, 226, 208), alt = "candy_pink", altCol = Color3.fromRGB(255, 186, 222), altThr = 0.24,
				maxL = 7, scale = 105, seed = 97, base = "candy_mint_base" },
			field = { maxL = 5, scale = 95, seed = 99, alt = "candy_pink", altCol = Color3.fromRGB(255, 186, 222), altThr = 0.22,
				base = "candy_mint_base" },
		},
		{   -- screenshot 6: pastel candy, soft teal ground, lilac lane, blue-grey cliffs with lilac icing, teal haze
			zone = "Pastel", key = "pastel", label = "Pastel", z0 = 920, z1 = 1580, spoke = 180, after = "CandyLand", seed = 89, layout = "oneSide",
			floorCol = Color3.fromRGB(236, 180, 226), lowCol = Color3.fromRGB(120, 138, 154), topCol = Color3.fromRGB(170, 228, 230),
			tex = { low = "pastel_low", rim = "pastel_rim", base = "pastel_base", specks = "pastel_specks",
				field = "pastel_teal_base", top = "pastel_teal_base" },
			patches = {
				{ tex = "pastel_white", col = Color3.fromRGB(248, 236, 248), scale = 26, thr = 0.28, off = 13 },
				{ tex = "pastel_teal", col = Color3.fromRGB(166, 226, 228), scale = 22, thr = 0.34, off = 41 },
			},
			terrace = { col = Color3.fromRGB(170, 228, 230), alt = "pastel_lilac", altCol = Color3.fromRGB(214, 190, 240), altThr = 0.30,
				maxL = 7, scale = 105, seed = 101, base = "pastel_teal_base" },
			field = { maxL = 5, scale = 95, seed = 103, alt = "pastel_lilac", altCol = Color3.fromRGB(214, 190, 240), altThr = 0.28,
				base = "pastel_teal_base" },
		},
	},
}

local SS = game:GetService("ServerStorage")
local C = CONFIG
local function fresh(ms) local c = ms:Clone() c.Parent = ms.Parent local m = require(c) c:Destroy() return m end   -- Edit-mode require caches
local K, LF, T = fresh(SS.ArenaKit), fresh(SS.LayeredFloor), fresh(SS.TerraceKit)
local store = SS:FindFirstChild("LayeredFloorTex")
assert(store, "ServerStorage.LayeredFloorTex is missing: run set_texture_ids.lua first")
local function img(name)
	local v = store:GetAttribute(name)
	assert(type(v) == "string" and v ~= "" and not v:find("://0$"), "texture id missing for " .. tostring(name) .. ": run set_texture_ids.lua")
	return v
end
K.SHADE = img("shade_overlay")
K.DRIP = C.dripWidth or 2
local Areas = workspace:FindFirstChild(C.folder)
if not Areas then
	Areas = Instance.new("Model") Areas.Name = C.folder
	Areas.WorldPivot = CFrame.new(0, K.FY, 0)                  -- pivot = floor centre of the spawn hub (move_arenas.lua)
	Areas:SetAttribute("Home", Areas.WorldPivot)
	Areas.Parent = workspace
end
assert(not Areas:GetAttribute("Origin") or Areas:GetAttribute("Origin") == CFrame.new(),
	"the arenas were moved: run move_arenas.lua with TARGET = nil to bring them back before rebuilding")
local function wanted(name)
	if not C.only then return true end
	for _, n in ipairs(C.only) do if n == name then return true end end
	return false
end
local function layout(A)                         -- per arena: which sides get a cliff, and the open field if any
	local canyon = A.layout == "canyon" or (A.layout == nil and C.wallSide == 0)
	if canyon then return { 1, -1 }, nil end
	local ws = C.wallSide ~= 0 and C.wallSide or 1
	return { ws }, { side = -ws, x = C.fieldX, bound = C.openBound }
end

local report = {}
local function canonical(m)                       -- undo dress_arenas.lua's turn so this arena is back facing north
	local yaw = m and m:GetAttribute("PlacedYaw")
	if yaw and yaw ~= 0 then m:PivotTo(CFrame.Angles(0, -math.rad(yaw), 0) * m:GetPivot()) end
	if m then m:SetAttribute("PlacedYaw", nil) end
end
local byName = {}
for _, A in ipairs(C.arenas) do byName[A.zone] = A end
local function baseOf(A)                          -- the z where this arena's spoke leaves the hub
	while A.after and byName[A.after] do A = byName[A.after] end
	return A.z0
end
for i, A in ipairs(C.arenas) do
	if wanted(A.zone) then
		local prev = A.after and Areas:FindFirstChild(A.after)
		canonical(prev)
		local walls, field = layout(A)
		local th = K.addTheme(A.key, { floor = img(A.tex.base), floorCol = A.floorCol, low = img(A.tex.low), rim = img(A.tex.rim),
			lowCol = A.lowCol, name = A.label, bed = A.tex.bed and img(A.tex.bed) or nil, bedCol = A.bedCol, waterCol = A.waterCol })
		local old = Areas:FindFirstChild(A.zone) if old then old:Destroy() end
		if prev then K.openEnd(prev, A.z0) end
		local m = Instance.new("Model") m.Name = A.zone
		m:SetAttribute("z0", A.z0) m:SetAttribute("z1", A.z1) m:SetAttribute("Label", A.label)
		m:SetAttribute("Layout", field and "oneSide" or "canyon")
		m:SetAttribute("Spoke", A.spoke or 0) m:SetAttribute("Base", baseOf(A)) m:SetAttribute("HubStart", A.after == nil)
		m.Parent = Areas
		K.segment(m, A.z0, A.z1, th, { endWall = true, startWall = (i == 1) and C.startWall, walls = walls, field = field,
			river = A.river and { cx = A.river.cx } or nil, fieldStartBound = A.after == nil })
		local mk = K.block(m, "ArenaStart", -4, K.FY, A.z0 + 22, 4, K.FY + 6, A.z0 + 30, Color3.new(1, 1, 1))   -- teleport target
		mk.Transparency = 1 mk.CanCollide = false mk.CanQuery = false mk.CanTouch = false

		-- plateau tops behind every cliff
		local SH = Instance.new("Folder") SH.Name = "Shelves" SH.Parent = m
		local rng = Random.new(A.seed)
		for _, sd in ipairs(walls) do
			local p = Instance.new("Part") p.Name = "Top" p.Anchored = true p.Material = Enum.Material.SmoothPlastic p.Color = A.topCol or A.floorCol
			p.TopSurface = Enum.SurfaceType.Smooth p.BottomSurface = Enum.SurfaceType.Smooth
			p.Size = Vector3.new(150, 8, A.z1 - A.z0) p.Position = Vector3.new(sd * 205, 24, (A.z0 + A.z1) / 2) p.Parent = SH
			for _, f in ipairs({ Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Front, Enum.NormalId.Back }) do
				local t = Instance.new("Texture") t.Texture = img(A.tex.rim) t.Face = f t.StudsPerTileU = 32 t.StudsPerTileV = 32
				t.OffsetStudsU = rng:NextInteger(0, 31) t.Parent = p                   -- rim faces keep V = 0 so the lip stays on top
			end
			-- solid ground under the plateau, so its ends never show a floating slab (arena joins, start, end)
			local body = K.block(SH, "Shelf", sd > 0 and 130 or -280, K.FY - 8, A.z0, sd > 0 and 280 or -130, 20, A.z1, A.lowCol)
			K.natTex(body, img(A.tex.low), { Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Front, Enum.NormalId.Back })
		end

		-- layered floors: lane base, field base, plateau base
		local pt = {}
		for _, pc in ipairs(A.patches) do table.insert(pt, { tex = pc.tex, col = pc.col, scale = pc.scale, thr = pc.thr, off = pc.off }) end
		LF.CFG[A.zone] = { base = A.tex.base, specks = A.tex.specks, seed = A.seed, fieldBase = A.tex.field, topBase = A.tex.top,
			hw = K.HW, fy = K.FY, patches = pt }
		local a = LF.floors(A.zone)
		local b = #pt > 0 and LF.patches(A.zone) or "no patches"

		-- terraces: cliff-side plateau, then the open field (gentle, flat strip by the lane)
		local tc = A.terrace
		local n = 0
		if tc then
			n = T.build(m, { sides = walls, xa = 94, xb = 278, z0 = A.z0 + 8, z1 = A.z1 - 8, y = 28, seed = tc.seed, step = 3, cell = C.terraceCell or 4,
				maxL = tc.maxL, rampStart = 94, scale = tc.scale, base = img(tc.base or A.tex.base), specks = img(A.tex.specks),
				side = img(A.tex.rim), col = tc.col, alt = tc.alt and img(tc.alt) or nil, altCol = tc.altCol, altThr = tc.altThr })
		end
		if field and A.field then
			local fc = A.field
			n += T.build(m, { sides = { field.side }, append = true, xa = K.HW + 6, xb = C.fieldX - 4, z0 = A.z0 + 8, z1 = A.z1 - 8,
				y = K.FY, seed = fc.seed, step = 3, cell = C.terraceCell or 4, maxL = fc.maxL, rampStart = K.HW + 34, scale = fc.scale,
				base = img(fc.base or A.tex.base), specks = img(A.tex.specks), side = img(A.tex.rim), col = A.topCol or A.floorCol,
				alt = fc.alt and img(fc.alt) or nil, altCol = fc.altCol, altThr = fc.altThr })
		end

		-- an arena chained behind this one already stands (rebuilding the first of a chain): open this one's end again
		for _, B2 in ipairs(C.arenas) do
			local nxt = B2.after == A.zone and Areas:FindFirstChild(B2.zone)
			if nxt and not wanted(B2.zone) then canonical(nxt) K.openEnd(m, A.z1) end
		end

		local parts = 0
		for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then parts += 1 end end
		table.insert(report, ("%s %d-%d (%d long): %s | %s | terraces %d | %d parts"):format(A.zone, A.z0, A.z1, A.z1 - A.z0, a, b, n, parts))
	end
end
workspace.CurrentCamera.CameraType = Enum.CameraType.Fixed         -- a timed-out capture can leave it Scriptable
return table.concat(report, "\n")
