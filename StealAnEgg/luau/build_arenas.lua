-- build_arenas.lua: run in Studio EDIT mode (MCP execute_luau / run_code, or the command bar). Builds the bare shape of
-- the Steal an Egg arenas, one after another along +Z, the way the roblox-biome-zones skill builds its zones:
--   1. registers each arena's theme (cliff, rim, floor tiles) from the texture ids stored on ServerStorage.LayeredFloorTex
--   2. opens the previous arena's end wall (K.openEnd) and lays floor, the stepped cliff, the open field, underside and
--      invisible bounds (K.segment)
--   3. adds plateau Tops on the cliff side (x 130..280, y 28)
--   4. chops the floors into layered cells + world-space noise patches on the lane (LayeredFloor)
--   5. noise-terraces the cliff-side plateau and rolls gentle terraced hills over the open field (TerraceKit)
-- Props, posts, fences, lines, sky, particles and lighting are dress_arenas.lua. Run this first, LOOK at it, then dress.
-- Re-running rebuilds the listed arenas from scratch (each is destroyed first). CONFIG.only rebuilds just some of them.
-- Needs in ServerStorage: ArenaKit, LayeredFloor, TerraceKit (ModuleScripts from luau/*.lua) and the Folder
-- LayeredFloorTex with one attribute per texture (set_texture_ids.lua puts them there).
local CONFIG = {
	folder = "Arenas",              -- workspace folder holding one Model per arena
	wallSide = 1,                   -- the stepped cliff is on +x and the open field on -x (the reference layout);
	--                                 -1 swaps them, 0 = cliffs on both sides (the canyon of the throw course)
	fieldX = 300,                   -- the open field reaches x = -300
	openBound = "lane",             -- invisible wall on the open side at the lane edge ("lane") or at the field edge ("field")
	only = nil,                     -- e.g. { "CandyLand" } to rebuild just that arena
	arenas = {
		{
			zone = "Meadow", key = "meadow", label = "Meadow", z0 = 62, z1 = 662, seed = 71,
			floorCol = Color3.fromRGB(112, 212, 56),         -- floor / rim top colour (matches meadow_base)
			lowCol = Color3.fromRGB(158, 108, 64),           -- cliff body colour (middle tone of the cliff palette)
			tex = { low = "meadow_low", rim = "meadow_rim", base = "meadow_base", specks = "meadow_specks" },
			patches = {                                      -- lane patches: first match wins; thr ~0.15 (lots) .. 0.45 (rare)
				{ tex = "meadow_lush", col = Color3.fromRGB(88, 184, 46), scale = 30, thr = 0.30, off = 19 },
				{ tex = "meadow_clover", col = Color3.fromRGB(146, 224, 76), scale = 22, thr = 0.34, off = 57 },
				{ tex = "meadow_path", col = Color3.fromRGB(212, 182, 120), scale = 16, thr = 0.50, off = 83 },
			},
			terrace = { col = Color3.fromRGB(112, 212, 56), alt = "meadow_lush", altCol = Color3.fromRGB(88, 184, 46), altThr = 0.30,
				maxL = 7, scale = 110, seed = 91 },
			field = { maxL = 5, scale = 100, seed = 93, alt = "meadow_clover", altCol = Color3.fromRGB(146, 224, 76), altThr = 0.28 },
		},
		{
			zone = "CandyLand", key = "candy", label = "Candy", z0 = 662, z1 = 1442, seed = 83,
			floorCol = Color3.fromRGB(248, 164, 210),
			lowCol = Color3.fromRGB(146, 92, 64),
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
local Areas = workspace:FindFirstChild(C.folder)
if not Areas then
	Areas = Instance.new("Model") Areas.Name = C.folder
	Areas.WorldPivot = CFrame.new(0, K.FY, C.arenas[1].z0)     -- pivot = floor centre of the first lane's start (move_arenas.lua)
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
local walls = C.wallSide == 0 and { 1, -1 } or { C.wallSide }
local field = C.wallSide ~= 0 and { side = -C.wallSide, x = C.fieldX, bound = C.openBound } or nil

local report = {}
local prev = nil
for i, A in ipairs(C.arenas) do
	if not wanted(A.zone) then
		prev = Areas:FindFirstChild(A.zone)
	else
		local th = K.addTheme(A.key, { floor = img(A.tex.base), floorCol = A.floorCol, low = img(A.tex.low), rim = img(A.tex.rim),
			lowCol = A.lowCol, name = A.label })
		local old = Areas:FindFirstChild(A.zone) if old then old:Destroy() end
		if prev then K.openEnd(prev, A.z0) end
		local m = Instance.new("Model") m.Name = A.zone
		m:SetAttribute("z0", A.z0) m:SetAttribute("z1", A.z1) m:SetAttribute("Label", A.label)
		m.Parent = Areas
		K.segment(m, A.z0, A.z1, th, { endWall = true, walls = walls, field = field })

		-- plateau tops behind every cliff
		local SH = Instance.new("Folder") SH.Name = "Shelves" SH.Parent = m
		local rng = Random.new(A.seed)
		for _, sd in ipairs(walls) do
			local p = Instance.new("Part") p.Name = "Top" p.Anchored = true p.Material = Enum.Material.SmoothPlastic p.Color = A.floorCol
			p.TopSurface = Enum.SurfaceType.Smooth p.BottomSurface = Enum.SurfaceType.Smooth
			p.Size = Vector3.new(150, 8, A.z1 - A.z0) p.Position = Vector3.new(sd * 205, 24, (A.z0 + A.z1) / 2) p.Parent = SH
			for _, f in ipairs({ Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Front, Enum.NormalId.Back }) do
				local t = Instance.new("Texture") t.Texture = img(A.tex.rim) t.Face = f t.StudsPerTileU = 32 t.StudsPerTileV = 32
				t.OffsetStudsU = rng:NextInteger(0, 31) t.Parent = p                   -- rim faces keep V = 0 so the lip stays on top
			end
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
		local n = T.build(m, { sides = walls, xa = 94, xb = 278, z0 = A.z0 + 8, z1 = A.z1 - 8, y = 28, seed = tc.seed, step = 3, cell = 4,
			maxL = tc.maxL, rampStart = 94, scale = tc.scale, base = img(tc.base or A.tex.base), specks = img(A.tex.specks),
			side = img(A.tex.rim), col = tc.col, alt = tc.alt and img(tc.alt) or nil, altCol = tc.altCol, altThr = tc.altThr })
		if field then
			local fc = A.field
			n += T.build(m, { sides = { field.side }, append = true, xa = K.HW + 6, xb = C.fieldX - 4, z0 = A.z0 + 8, z1 = A.z1 - 8,
				y = K.FY, seed = fc.seed, step = 3, cell = 4, maxL = fc.maxL, rampStart = K.HW + 34, scale = fc.scale,
				base = img(fc.base or A.tex.base), specks = img(A.tex.specks), side = img(A.tex.rim), col = fc.base and tc.col or A.floorCol,
				alt = fc.alt and img(fc.alt) or nil, altCol = fc.altCol, altThr = fc.altThr })
		end

		-- the next arena already stands (rebuilding one in the middle): open this one's end again
		local nxt = C.arenas[i + 1] and Areas:FindFirstChild(C.arenas[i + 1].zone)
		if nxt and not wanted(C.arenas[i + 1].zone) then K.openEnd(m, A.z1) end

		local parts = 0
		for _, d in ipairs(m:GetDescendants()) do if d:IsA("BasePart") then parts += 1 end end
		table.insert(report, ("%s %d-%d (%d long): %s | %s | terraces %d | %d parts"):format(A.zone, A.z0, A.z1, A.z1 - A.z0, a, b, n, parts))
		prev = m
	end
end
workspace.CurrentCamera.CameraType = Enum.CameraType.Fixed         -- a timed-out capture can leave it Scriptable
return table.concat(report, "\n")
