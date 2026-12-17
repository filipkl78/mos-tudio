-- LayeredFloor (ModuleScript in ServerStorage): makes long floors stop looking like one repeating tile. From the
-- roblox-biome-zones skill, extended for arenas with an open field and a different ground on plateaus / field.
-- A texture tiles across a whole part, so per-part randomising does nothing inside an 800-stud Floor. Instead:
--   M.floors(zone)  chops Ground.Floor into ~56 x 56-64 cells (lane edges are always cuts) and every Shelves.Top into
--                   cells, each with the 8-stud checker base (Top) + a 64-stud sparse speck overlay at a random offset;
--                   lane cells get `base`, open-field cells `fieldBase`, plateau tops and wall rims `topBase`
--                   (both default to `base`); Drips keep the lane base.
--   M.patches(zone) world-space math.noise patch parts (0.2 thick, 4-stud greedy rectangles, no-checker tiles) over the
--                   lane x -hw..hw, for big organic variation; never over a stream (RiverBed).
-- Reads image ids from attributes on ServerStorage.LayeredFloorTex (a Folder), named in the arena's CFG entry:
--   M.CFG.Meadow = { base="meadow_base", specks="meadow_specks", seed=71, fieldBase=nil, topBase=nil, hw=60, fy=-24,
--     patches = { {tex="meadow_lush", col=Color3.fromRGB(88,184,46), scale=26, thr=0.38, off=19}, ... } }
-- scale = noise feature size in studs (bigger = bigger blobs), thr = noise cut (higher = fewer patches, ~0.15-0.4),
-- off = noise seed offset so two patch types do not line up. The FIRST matching patch type wins.
local M = {}
local CFG = {}
M.CFG = CFG
local function TEX() return game:GetService("ServerStorage"):FindFirstChild("LayeredFloorTex") end
local function id(name) local t = TEX() return name and t and t:GetAttribute(name) or "" end
M.id = id

local function tex(parent, img, face, s, ou, ov, z, name)
	local t = Instance.new("Texture") t.Name = name or "Texture" t.Texture = img t.Face = face
	t.StudsPerTileU = s t.StudsPerTileV = s t.OffsetStudsU = ou or 0 t.OffsetStudsV = ov or 0 t.ZIndex = z or 1
	t.Parent = parent
	return t
end
M.tex = tex

-- split a big box part into a grid of cells; keeps side textures only on the outer boundary.
-- baseFor(a, b) gives the base tile attribute name for the cell spanning x a..b.
local function chop(p, xs, zs, cfg, rng, holder, baseFor)
	local sp = id(cfg.specks)
	local cy, sy = p.Position.Y, p.Size.Y
	local x0, x1 = p.Position.X - p.Size.X / 2, p.Position.X + p.Size.X / 2
	local z0, z1 = p.Position.Z - p.Size.Z / 2, p.Position.Z + p.Size.Z / 2
	local n = 0
	for i = 1, #xs - 1 do
		for j = 1, #zs - 1 do
			local a, b, c, d = xs[i], xs[i + 1], zs[j], zs[j + 1]
			local q = p:Clone()
			for _, ch in ipairs(q:GetChildren()) do
				if ch:IsA("Texture") then
					local f = ch.Face
					local keep = (f == Enum.NormalId.Bottom)
						or (f == Enum.NormalId.Left and math.abs(a - x0) < 0.01) or (f == Enum.NormalId.Right and math.abs(b - x1) < 0.01)
						or (f == Enum.NormalId.Front and math.abs(c - z0) < 0.01) or (f == Enum.NormalId.Back and math.abs(d - z1) < 0.01)
					if not keep then ch:Destroy() end
				end
			end
			q.Size = Vector3.new(b - a, sy, d - c)
			q.CFrame = CFrame.new((a + b) / 2, cy, (c + d) / 2)
			q.Name = p.Name .. "Cell"
			tex(q, id(baseFor(a, b)), Enum.NormalId.Top, 8, 0, 0, 1, "Base")
			tex(q, sp, Enum.NormalId.Top, 64, rng:NextInteger(0, 63), rng:NextInteger(0, 63), 2, "Specks")
			q.Parent = holder
			n += 1
		end
	end
	p:Destroy()
	return n
end

local function zcuts(z0, z1, rng)
	local t, z = { z0 }, z0
	while z1 - z > 72 do z += (rng:NextNumber() < 0.5 and 56 or 64) table.insert(t, z) end
	table.insert(t, z1)
	return t
end

-- x cuts: the part's ends, the lane edges and centre, then every 56 studs outward (on the 8-stud lattice)
local function xcuts(x0, x1, hw)
	local s = { [x0] = true, [x1] = true }
	for _, c in ipairs({ -hw, 0, hw }) do if c > x0 and c < x1 then s[c] = true end end
	local x = -hw - 56
	while x > x0 + 16 do s[x] = true x -= 56 end
	x = hw + 56
	while x < x1 - 16 do s[x] = true x += 56 end
	local t = {}
	for k in pairs(s) do table.insert(t, k) end
	table.sort(t)
	return t
end

local function swapTop(p, baseName, specksName, rng)
	for _, ch in ipairs(p:GetChildren()) do
		if ch:IsA("Texture") and ch.Face == Enum.NormalId.Top then ch:Destroy() end
	end
	tex(p, id(baseName), Enum.NormalId.Top, 8, 0, 0, 1, "Base")
	if specksName then tex(p, id(specksName), Enum.NormalId.Top, 64, rng:NextInteger(0, 63), rng:NextInteger(0, 63), 2, "Specks") end
end

function M.floors(zoneName)
	local cfg = CFG[zoneName]
	local A = workspace.Arenas[zoneName]
	local rng = Random.new(cfg.seed)
	local hw = cfg.hw or 60
	local fieldBase, topBase = cfg.fieldBase or cfg.base, cfg.topBase or cfg.base
	local G = A.Ground
	local fl = G:FindFirstChild("Floor")
	local cells = 0
	if fl then
		local z0, z1 = fl.Position.Z - fl.Size.Z / 2, fl.Position.Z + fl.Size.Z / 2
		local x0, x1 = fl.Position.X - fl.Size.X / 2, fl.Position.X + fl.Size.X / 2
		local holder = Instance.new("Folder") holder.Name = "FloorCells"
		cells += chop(fl, xcuts(x0, x1, hw), zcuts(z0, z1, rng), cfg, rng, holder, function(a, b)
			return (a >= -hw - 0.01 and b <= hw + 0.01) and cfg.base or fieldBase
		end)
		holder.Parent = G
	end
	task.wait()
	local shelves = A:FindFirstChild("Shelves")
	for _, top in ipairs(shelves and shelves:GetChildren() or {}) do
		if top.Name == "Top" and top:IsA("BasePart") then
			local z0, z1 = top.Position.Z - top.Size.Z / 2, top.Position.Z + top.Size.Z / 2
			local x0, x1 = top.Position.X - top.Size.X / 2, top.Position.X + top.Size.X / 2
			local xs = top.Position.X > 0 and { x0, x0 + 56, x0 + 112, x1 } or { x0, x1 - 112, x1 - 56, x1 }
			local holder = Instance.new("Folder") holder.Name = "TopCells"
			cells += chop(top, xs, zcuts(z0, z1, rng), cfg, rng, holder, function() return topBase end)
			holder.Parent = shelves
			task.wait()
		end
	end
	local swapped = 0
	for _, p in ipairs(G:GetChildren()) do                 -- floor strips beside a stream
		if p.Name == "FloorR" then swapTop(p, cfg.base, cfg.specks, rng) swapped += 1 end
	end
	for i, p in ipairs(A.Walls:GetDescendants()) do
		if p:IsA("BasePart") and p.Name:find("Rim") then swapTop(p, topBase, cfg.specks, rng) swapped += 1
		elseif p:IsA("BasePart") and p.Name == "Drip" then swapTop(p, cfg.base, nil, rng) swapped += 1 end
		if i % 800 == 0 then task.wait() end
	end
	return ("cells %d, swapped %d"):format(cells, swapped)
end

-- world-space noise patches on the lane floor (x -hw..hw)
function M.patches(zoneName)
	local cfg = CFG[zoneName]
	local A = workspace.Arenas[zoneName]
	local G = A.Ground
	local hw, fy = cfg.hw or 60, cfg.fy or -24
	local old = G:FindFirstChild("Patches") if old then old:Destroy() end
	local z0, z1 = 1e9, -1e9
	local cells = G:FindFirstChild("FloorCells")
	for _, c in ipairs(cells and cells:GetChildren() or {}) do
		z0 = math.min(z0, c.Position.Z - c.Size.Z / 2) z1 = math.max(z1, c.Position.Z + c.Size.Z / 2)
	end
	for _, c in ipairs(G:GetChildren()) do                 -- floor strips beside a stream count too
		if c.Name == "FloorR" then z0 = math.min(z0, c.Position.Z - c.Size.Z / 2) z1 = math.max(z1, c.Position.Z + c.Size.Z / 2) end
	end
	local river = {}                                       -- stream extent per 4-stud row (no patches over the water)
	for _, p in ipairs(G:GetChildren()) do
		if p.Name == "RiverBed" then
			local a, b = p.Position.X - p.Size.X / 2 - 4, p.Position.X + p.Size.X / 2 + 4
			for z = math.floor((p.Position.Z - p.Size.Z / 2 - z0) / 4) - 1, math.ceil((p.Position.Z + p.Size.Z / 2 - z0) / 4) + 1 do
				local r = river[z]
				if r then r[1] = math.min(r[1], a) r[2] = math.max(r[2], b) else river[z] = { a, b } end
			end
		end
	end
	local X0, NX, NZ = -hw, math.floor(hw * 2 / 4), math.floor((z1 - z0) / 4)
	local grid = {}
	local seed = cfg.seed * 13.37
	for j = 0, NZ - 1 do
		local row = {} grid[j] = row
		local wz = z0 + j * 4 + 2
		for i = 0, NX - 1 do
			local wx = X0 + i * 4 + 2
			local v = 0
			local r = river[j]
			for k, pc in ipairs((r and wx > r[1] and wx < r[2]) and {} or cfg.patches) do
				local s = pc.scale
				local n = math.noise(wx / s, wz / s, seed + pc.off) + 0.45 * math.noise(wx / (s * 0.4), wz / (s * 0.4), seed + pc.off + 9.1)
					+ 0.2 * math.noise(wx / (s * 0.15), wz / (s * 0.15), seed + pc.off + 3.3)
				if n > pc.thr then v = k break end
			end
			row[i] = v
		end
	end
	local holder = Instance.new("Folder") holder.Name = "Patches"
	local used, n = {}, 0
	for j = 0, NZ - 1 do used[j] = {} end
	local pending = Instance.new("Folder") pending.Name = "P"
	for j = 0, NZ - 1 do
		for i = 0, NX - 1 do
			local v = grid[j][i]
			if v > 0 and not used[j][i] then
				local w = 1
				while i + w < NX and grid[j][i + w] == v and not used[j][i + w] do w += 1 end
				local h = 1
				local ok = true
				while ok and j + h < NZ do
					for ii = i, i + w - 1 do if grid[j + h][ii] ~= v or used[j + h][ii] then ok = false break end end
					if ok then h += 1 end
				end
				for jj = j, j + h - 1 do for ii = i, i + w - 1 do used[jj][ii] = true end end
				local pc = cfg.patches[v]
				local p = Instance.new("Part")
				p.Name = "Patch" p.Anchored = true p.CanCollide = false p.CanTouch = false p.CanQuery = false p.CastShadow = false
				p.Material = Enum.Material.SmoothPlastic p.Color = pc.col
				p.TopSurface = Enum.SurfaceType.Smooth p.BottomSurface = Enum.SurfaceType.Smooth
				p.Size = Vector3.new(w * 4, 0.2, h * 4)
				p.CFrame = CFrame.new(X0 + i * 4 + w * 2, fy + 0.1, z0 + j * 4 + h * 2)
				tex(p, id(pc.tex), Enum.NormalId.Top, 8, 0, 0, 1, "Base")
				tex(p, id(cfg.specks), Enum.NormalId.Top, 64, math.random(0, 63), math.random(0, 63), 2, "Specks")
				p.Parent = pending
				n += 1
				if n % 300 == 0 then pending.Parent = holder pending = Instance.new("Folder") pending.Name = "P" task.wait() end
			end
		end
	end
	pending.Parent = holder
	holder.Parent = G
	return ("patches %d over %dx%d cells"):format(n, NX, NZ)
end
return M
