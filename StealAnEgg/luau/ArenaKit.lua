-- ArenaKit (ModuleScript in ServerStorage): builds one stretch of a Steal an Egg arena lane. Adapted from ZoneKit of the
-- roblox-biome-zones skill so the arenas match its zones: same studded cliffs, ragged Drip lips, cross-section and joins.
-- Studs: X across, Y up, Z along the lane.
--   K.HW = 60   half-width of the lane floor (x -60..60, where players run and eggs sit)
--   K.XO = 130  outer x of a stepped cliff;  K.FY = -24  lane floor top
--   WALL side:  the two-tier stepped cliff of the canyon (T1 top y 16, T2 top y 28) with ragged "Drip" lips.
--   OPEN side:  flat ground at lane level out to x = +-field.x (TerraceKit adds the rolling terraced hills on it),
--               like the references where one side is a cliff and the other a field with windmills or candy.
--   opts.walls = {1} and opts.field = {side = -1, x = 300} gives the farm / candy layout; opts.walls = {1, -1} and no
--   field gives the full canyon (meadow / jungle references); opts.river = {cx = 44} lays a stream along a canyon floor;
--   opts.startWall closes the start of the first arena. K.mountain builds far stepped mountains.
-- Textures: every theme carries its own image ids (K.addTheme). K.SHADE (or the SHADE attribute on this ModuleScript)
-- is the 56-stud shade overlay laid over cliffs.
-- In Edit mode require() a CLONE (require caches the old module): local c=ms:Clone() c.Parent=ms.Parent local K=require(c) c:Destroy()
local K = {}
local me = script
K.HW, K.XO, K.FY = 60, 130, -24
local N = Enum.NormalId
K.SIDES = { N.Front, N.Back, N.Left, N.Right }
K.rng = Random.new(os.clock() * 1000)
K.THEMES = {}
local function shadeId() return K.SHADE or (me and me:GetAttribute("SHADE")) or "" end

-- register a theme: K.addTheme("candy", {floor=<8-stud floor base id>, floorCol=Color3, floorTint=Color3|nil,
--   low=<cliff tile id>, rim=<cliff rim tile id>, lowCol=Color3 (cliff body colour), name="Candy" (part-name suffix)})
function K.addTheme(key, th) K.THEMES[key] = th return th end

function K.block(parent, name, x0, y0, z0, x1, y1, z1, color)
	local p = Instance.new("Part") p.Name = name p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth p.BottomSurface = Enum.SurfaceType.Smooth p.Material = Enum.Material.SmoothPlastic
	p.Size = Vector3.new(x1 - x0, y1 - y0, z1 - z0) p.Position = Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
	p.Color = color p.Parent = parent
	return p
end

function K.floorTex(p, th, faces)
	for _, f in ipairs(faces) do
		local t = Instance.new("Texture") t.Texture = th.floor t.Face = f t.StudsPerTileU = 8 t.StudsPerTileV = 8
		if th.floorTint then t.Color3 = th.floorTint end
		t.Parent = p
	end
end

function K.natTex(p, img, faces, rim)
	for _, f in ipairs(faces) do
		local t = Instance.new("Texture") t.Texture = img t.Face = f t.StudsPerTileU = 32 t.StudsPerTileV = 32
		t.OffsetStudsU = K.rng:NextInteger(0, 31) t.OffsetStudsV = rim and 0 or K.rng:NextInteger(0, 31) t.Parent = p
		local o = Instance.new("Texture") o.Name = "Shade" o.Texture = shadeId() o.Face = f o.StudsPerTileU = 56 o.StudsPerTileV = 56
		o.OffsetStudsU = K.rng:NextInteger(0, 13) * 4 o.OffsetStudsV = K.rng:NextInteger(0, 13) * 4 o.ZIndex = 2 o.Parent = p
	end
end

local function folder(m, n)
	local f = m:FindFirstChild(n) or Instance.new("Folder") f.Name = n f.Parent = m return f
end
K.folder = folder

-- the x extent of a stretch: lane + walls, plus the open field when there is one
function K.extent(opts)
	local fld = opts and opts.field
	local xa = (fld and fld.side < 0) and -fld.x or -K.XO
	local xb = (fld and fld.side > 0) and fld.x or K.XO
	return xa, xb
end

-- ragged lip pieces hanging from a wall's top edge: axis "x" = the face is at x = f and runs along z (a0..a1), "z" = the
-- face is at z = f and runs along x; s = which way the pieces stick out from the face (+1 / -1)
function K.drips(W, th, axis, f, s, a0, a1, topY)
	local rng = K.rng
	local function piece(u0, u1, y0, y1)
		local p
		if axis == "z" then p = K.block(W, "Drip", u0, y0, math.min(f, f + s), u1, y1, math.max(f, f + s), th.floorCol)
		else p = K.block(W, "Drip", math.min(f, f + s), y0, u0, math.max(f, f + s), y1, u1, th.floorCol) end
		p.CanCollide = false p.CanQuery = false p.CanTouch = false
		K.floorTex(p, th, { N.Front, N.Back, N.Left, N.Right, N.Top, N.Bottom })
	end
	piece(a0, a1, topY - 2, topY)
	local u = a0
	while u < a1 - 1 do
		local w = rng:NextInteger(1, 2) * (K.DRIP or 2)   -- wider drips = fewer Parts along every lip
		if u + w > a1 then w = a1 - u end
		local L = ({ 0, 1, 2, 2, 3, 4 })[rng:NextInteger(1, 6)]
		if L > 0 then piece(u, u + w, topY - 2 - L, topY - 2) end
		u += w
	end
end

-- one wall block: cliff body with the rim (the top 8 studs, lip texture + floor tile on top)
function K.seg(W, th, name, x0, y0, z0, x1, y1, z1)
	local d = K.block(W, name .. "_" .. th.name, x0, y0, z0, x1, y1 - 8, z1, th.lowCol) K.natTex(d, th.low, K.SIDES)
	local r = K.block(W, name .. "_Rim", x0, y1 - 8, z0, x1, y1, z1, th.floorCol) K.natTex(r, th.rim, K.SIDES, true)
	K.floorTex(r, th, { N.Top })
end

-- a two-tier stepped cliff (like the arena walls) along one edge of a flat area such as the spawn hub.
-- edge = { axis = "x" | "z", at = inner face coordinate, s = +1 / -1 (the side the cliff extends to), a0, a1 = the run
-- along the other axis, depth = 70 }. T1 rises to y 16 at the face, T2 to y 28 set back 28-36 studs.
function K.cliff(W, th, edge)
	local rng, FY = K.rng, K.FY
	local s, at, depth = edge.s, edge.at, edge.depth or 70
	local outer = at + s * depth
	local u = edge.a0
	while u < edge.a1 do
		local w = ({ 16, 24, 32 })[rng:NextInteger(1, 3)]
		if u + w > edge.a1 then w = edge.a1 - u end
		local f1 = at + s * ({ 0, 0, 4 })[rng:NextInteger(1, 3)]
		local f2 = at + s * (28 + ({ 0, 4, 8 })[rng:NextInteger(1, 3)])
		local function box(name, f, y0, y1)
			local a, b = math.min(f, outer), math.max(f, outer)
			if edge.axis == "x" then K.seg(W, th, name, a, y0, u, b, y1, u + w) else K.seg(W, th, name, u, y0, a, u + w, y1, b) end
		end
		box("T1", f1, FY, 16) box("T2", f2, 16, 28)
		K.drips(W, th, edge.axis, f1, -s, u, u + w, 16) K.drips(W, th, edge.axis, f2, -s, u, u + w, 28)
		u += w
	end
end

-- one arena stretch [z0, z1). opts: walls = {1, -1} sides with cliffs, field = {side, x, bound = "lane"|"field"},
-- endWall = true closes the far end (the next arena opens it again with K.openEnd)
function K.segment(m, z0, z1, th, opts)
	opts = opts or {}
	local HW, XO, FY = K.HW, K.XO, K.FY
	local rng = K.rng
	local G = folder(m, "Ground") local W = folder(m, "Walls") local B = folder(m, "Bounds")
	local walls = opts.walls or { 1, -1 }
	local fld = opts.field
	local isWall = {}
	for _, s in ipairs(walls) do isWall[s] = true end
	local xa, xb = K.extent(opts)

	local river = opts.river                       -- {cx = 44}: a shallow stream on the +x side of a canyon floor
	if river then
		local fl = K.block(G, "Floor", xa, FY - 8, z0, HW - 28, FY, z1, th.floorCol) K.floorTex(fl, th, { N.Top }) K.natTex(fl, th.rim, { N.Left }, true)
		local z, cx = z0, river.cx
		while z < z1 do
			local w = math.min(16, z1 - z)
			if cx - 9 > HW - 28 + 0.5 then                -- floor strip between the main floor and the stream
				local a = K.block(G, "FloorR", HW - 28, FY - 8, z, cx - 9, FY, z + w, th.floorCol) K.floorTex(a, th, { N.Top }) K.natTex(a, th.low, { N.Right })
			end
			local b = K.block(G, "FloorR", cx + 9, FY - 8, z, xb, FY, z + w, th.floorCol) K.floorTex(b, th, { N.Top })
			K.natTex(b, th.low, { N.Left }) K.natTex(b, th.rim, { N.Right }, true)
			local bed = K.block(G, "RiverBed", cx - 9, FY - 8, z, cx + 9, FY - 4, z + w, th.bedCol or Color3.fromRGB(104, 76, 50))
			if th.bed then local t = Instance.new("Texture") t.Texture = th.bed t.Face = N.Top t.StudsPerTileU = 8 t.StudsPerTileV = 8 t.Parent = bed end
			local wt = K.block(G, "Water", cx - 9, FY - 4, z, cx + 9, FY - 1.2, z + w, th.waterCol or Color3.fromRGB(56, 150, 200))
			wt.Transparency = 0.25 wt.CanCollide = false wt.Reflectance = 0.08
			z += w
			cx = math.clamp(cx + rng:NextInteger(-1, 1) * 2, 42, 48)   -- the skill's 40 made a zero-width strip
		end
		river.cx = cx
	else
		local fl = K.block(G, "Floor", xa, FY - 8, z0, xb, FY, z1, th.floorCol)
		K.floorTex(fl, th, { N.Top }) K.natTex(fl, th.rim, { N.Left, N.Right }, true)
	end
	local bd = K.block(G, "Body", xa, FY - 16, z0, xb, FY - 8, z1, th.lowCol) K.natTex(bd, th.low, { N.Left, N.Right, N.Bottom })
	for i, s in ipairs({ { 6, -48, -40 }, { 14, -56, -48 }, { 28, -62, -56 } }) do
		local u = K.block(G, "Under" .. i, xa + s[1], s[2], z0, xb - s[1], s[3], opts.endWall and z1 - s[1] or z1, th.lowCol)
		K.natTex(u, th.low, { N.Left, N.Right, N.Bottom, N.Back })
	end

	local function drips(axis, f, s, a0, a1, topY) K.drips(W, th, axis, f, s, a0, a1, topY) end
	local function seg(name, x0, y0, zz0, x1, y1, zz1) K.seg(W, th, name, x0, y0, zz0, x1, y1, zz1) end

	local ZE1 = opts.endWall and z1 - 16 or z1
	for _, s in ipairs(walls) do
		local z = z0
		while z < ZE1 do
			local w = ({ 16, 24, 32 })[rng:NextInteger(1, 3)]
			if z + w > ZE1 then w = ZE1 - z end
			local o1 = ({ 0, 0, 4 })[rng:NextInteger(1, 3)] local o2 = ({ 0, 4, 8 })[rng:NextInteger(1, 3)]
			local f1, f2 = HW + o1, HW + 28 + o2
			if s > 0 then seg("T1", f1, FY, z, XO, 16, z + w) seg("T2", f2, 16, z, XO, 28, z + w)
			else seg("T1", -XO, FY, z, -f1, 16, z + w) seg("T2", -XO, 16, z, -f2, 28, z + w) end
			drips("x", s * f1, -s, z, z + w, 16) drips("x", s * f2, -s, z, z + w, 28)
			z += w
		end
		task.wait()
	end
	if opts.startWall then                          -- close the start of the first arena (nothing behind it)
		seg("Start1", xa, FY, z0, xb, 16, z0 + 16) seg("Start2", xa, 16, z0, xb, 28, z0 + 8)
		drips("z", z0 + 16, 1, isWall[-1] and -HW - 4 or xa, isWall[1] and HW + 4 or xb, 16)
		drips("z", z0 + 8, 1, isWall[-1] and -HW - 36 or xa, isWall[1] and HW + 36 or xb, 28)
	end
	if opts.endWall then
		seg("End1", xa, FY, z1 - 16, xb, 16, z1) seg("End2", xa, 16, z1 - 8, xb, 28, z1)
		drips("z", z1 - 16, -1, isWall[-1] and -HW - 4 or xa, isWall[1] and HW + 4 or xb, 16)
		drips("z", z1 - 8, -1, isWall[-1] and -HW - 36 or xa, isWall[1] and HW + 36 or xb, 28)
	end
	local function bound(x0, x1)
		local p = K.block(B, "Wall", x0, FY, z0, x1, 120, z1, Color3.new(1, 1, 1))
		p.Transparency = 1 p.CanQuery = false p.CastShadow = false
	end
	if opts.fieldStartBound and fld and fld.bound ~= "field" then   -- keep players out of the field where the arena starts
		local a, b = fld.side < 0 and -fld.x or HW, fld.side < 0 and -HW or fld.x
		local p = K.block(B, "Wall", a, FY, z0, b, 120, z0 + 2, Color3.new(1, 1, 1))
		p.Transparency = 1 p.CanQuery = false p.CastShadow = false
	end
	for _, s in ipairs({ 1, -1 }) do
		if isWall[s] then
			if s > 0 then bound(XO, XO + 2) else bound(-XO - 2, -XO) end
		elseif fld and fld.side == s then
			local bx = fld.bound == "field" and fld.x or HW
			if s > 0 then bound(bx, bx + 2) else bound(-bx - 2, -bx) end
		end
	end
end

-- open an arena's end wall so the next arena continues
function K.openEnd(m, zEnd)
	for _, p in ipairs(m.Walls:GetChildren()) do
		if p:IsA("BasePart") then
			if p.Name:match("^End") then p:Destroy()
			elseif p.Name == "Drip" and p.Size.X > p.Size.Z and p.Position.Z > zEnd - 20 then p:Destroy() end
		end
	end
	for _, p in ipairs(m.Walls:GetChildren()) do
		if p:IsA("BasePart") and (p.Name:match("^T%d") or (p.Name == "Drip" and p.Size.Z > 8)) then
			local ze = p.Position.Z + p.Size.Z / 2
			if math.abs(ze - (zEnd - 16)) < 0.1 then
				p.Size = Vector3.new(p.Size.X, p.Size.Y, p.Size.Z + 16) p.Position = p.Position + Vector3.new(0, 0, 8)
			end
		end
	end
	for _, p in ipairs(m.Ground:GetChildren()) do
		if p.Name:match("^Under") then
			local zb = p.Position.Z + p.Size.Z / 2
			if zb < zEnd then
				local z0 = p.Position.Z - p.Size.Z / 2
				p.Size = Vector3.new(p.Size.X, p.Size.Y, zEnd - z0) p.Position = Vector3.new(p.Position.X, p.Position.Y, (z0 + zEnd) / 2)
			end
		end
	end
end

-- far scenery: a stepped noise mountain of studded slabs (greedy rectangles per level, like TerraceKit), for arenas
-- whose references show mountains. Keep it far out (|x| >= 290) so it never crowds the lane.
-- cfg = { x, z, r (radius), peak (height), y (base), seed, cell (4), step (4), bands = {Color3 low .. high}, cap = Color3,
--         capFrom = 0.8 (share of the height where the cap starts), name = "Mountain" }
function K.mountain(parent, cfg)
	local C, ST = cfg.cell or 4, cfg.step or 4
	local R, peak = cfg.r, cfg.peak
	local NX = math.floor(R * 2 / C)
	local H, maxL = {}, 0
	local seed = cfg.seed or 1
	for j = 0, NX - 1 do
		H[j] = {}
		for i = 0, NX - 1 do
			local dx, dz = (i + 0.5) * C - R, (j + 0.5) * C - R
			local d = math.sqrt(dx * dx + dz * dz) / R
			local n = math.noise(dx / 31.7 + seed, dz / 31.7, seed * 0.37) * 0.45 + math.noise(dx / 11.3, dz / 11.3 + seed, seed * 1.7) * 0.2
			local h = peak * math.max(0, 1 - d) ^ 1.25 * (0.85 + n)
			local L = math.max(0, math.floor(h / ST))
			H[j][i] = L
			if L > maxL then maxL = L end
		end
	end
	local m = Instance.new("Model") m.Name = cfg.name or "Mountain"
	local bands, n = cfg.bands, 0
	for L = 1, maxL do
		local f = L / maxL
		local col = (cfg.cap and f >= (cfg.capFrom or 0.8)) and cfg.cap or bands[math.clamp(math.ceil(f * #bands), 1, #bands)]
		local used = {}
		for j = 0, NX - 1 do used[j] = {} end
		for j = 0, NX - 1 do
			for i = 0, NX - 1 do
				if H[j][i] >= L and not used[j][i] then
					local w = 1
					while i + w < NX and H[j][i + w] >= L and not used[j][i + w] do w += 1 end
					local h, ok = 1, true
					while ok and j + h < NX do
						for ii = i, i + w - 1 do if H[j + h][ii] < L or used[j + h][ii] then ok = false break end end
						if ok then h += 1 end
					end
					for jj = j, j + h - 1 do for ii = i, i + w - 1 do used[jj][ii] = true end end
					local p = Instance.new("Part") p.Name = "Mountain" p.Anchored = true p.CanTouch = false p.CastShadow = true
					p.Material = Enum.Material.SmoothPlastic p.Color = col
					p.TopSurface = Enum.SurfaceType.Studs p.BottomSurface = Enum.SurfaceType.Smooth
					p.Size = Vector3.new(w * C, ST, h * C)
					p.CFrame = CFrame.new(cfg.x - R + (i + w / 2) * C, (cfg.y or 0) + (L - 0.5) * ST, cfg.z - R + (j + h / 2) * C)
					p.Parent = m
					n += 1
				end
			end
		end
	end
	m.Parent = parent
	return n
end

-- find a prop in a pack folder: a MeshPart named <n> (prep_props.lua layout) or <n>_Node.<MeshPart> (raw import)
function K.findProp(lib, n)
	local mp = lib:FindFirstChild(n)
	if mp and mp:IsA("BasePart") then return mp end
	local nd = lib:FindFirstChild(n .. "_Node")
	return nd and nd:FindFirstChildWhichIsA("MeshPart", true) or nil
end

-- prop scatter on the lane floor and the T1 ledge: flat-top check, no-overlap radius, ground-only raycast
function K.scatterer(m, sources)
	local rp = RaycastParams.new() rp.FilterType = Enum.RaycastFilterType.Include rp.FilterDescendantsInstances = { m.Ground, m.Walls }
	local placed = {}
	local function get(n)
		for _, s in ipairs(sources) do local p = K.findProp(s, n) if p then return p end end
		error("prop missing: " .. n)
	end
	local function hit(x, z) return workspace:Raycast(Vector3.new(x, 120, z), Vector3.new(0, -240, 0), rp) end
	local function flatTop(x, z, rad)
		local r = hit(x, z)
		if not r or r.Instance.Name == "Drip" or r.Instance.Name == "Water" then return nil end
		local h = r.Position.Y
		for _, o in ipairs({ { rad, 0 }, { -rad, 0 }, { 0, rad }, { 0, -rad } }) do
			local r2 = hit(x + o[1], z + o[2])
			if not r2 or r2.Instance.Name == "Water" or math.abs(r2.Position.Y - h) > 0.25 then return nil end
		end
		return h
	end
	local S = {}
	function S.put(f, n, x, z, s, hmin, hmax, gap, collide, yaw)
		local src = get(n) local v = src.Size local r = math.max(v.X, v.Z) * 0.5 * s * (gap or 1)
		for _, q in ipairs(placed) do local dx, dz = q[1] - x, q[2] - z if dx * dx + dz * dz < (q[3] + r) ^ 2 then return nil end end
		local h = flatTop(x, z, math.max(1, r * 0.35))
		if not h or h < hmin or h > hmax then return nil end
		local p = src:Clone() p:SetAttribute("Prop", n) p.Name = n p.Size = p.Size * s p.Anchored = true p.Color = Color3.new(1, 1, 1)
		p.CanCollide = collide or false p.CanTouch = false p.CanQuery = false
		if p.Size.Magnitude < 5 then p.CastShadow = false end
		p.CFrame = CFrame.new(x, h + p.Size.Y / 2, z) * CFrame.Angles(0, math.rad(yaw or K.rng:NextNumber(0, 360)), 0) p.Parent = f
		placed[#placed + 1] = { x, z, r }
		return p
	end
	function S.scatter(f, count, xr, zr, hmin, hmax, tbl, s0, s1, gap, sign)
		local n, t = 0, 0
		while n < count and t < count * 25 do
			t += 1
			local side = sign or (K.rng:NextNumber() < 0.5 and -1 or 1)
			if S.put(f, tbl[K.rng:NextInteger(1, #tbl)], side * K.rng:NextNumber(xr[1], xr[2]), K.rng:NextNumber(zr[1], zr[2]),
				K.rng:NextNumber(s0, s1), hmin, hmax, gap) then n += 1 end
			if t % 80 == 0 then task.wait() end
		end
		return n
	end
	S.get = get
	S.placed = placed
	return S
end

return K
