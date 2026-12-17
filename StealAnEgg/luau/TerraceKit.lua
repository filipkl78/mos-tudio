-- TerraceKit: noise-terraced studded landscape (from the roblox-biome-zones skill), extended for one-sided arenas.
-- cfg = { xa, xb, z0, z1, seed, step, cell, maxL, base, specks, side, col, alt, altCol, altThr, rampStart, scale, y,
--         sides, append }
--   xa..xb   outward |x| range on each side in `sides` (default {1, -1}, mirrored); the cliff side used 94..278
--   z0..z1   the arena's z range, inset ~8 studs from its ends
--   y        base height (28 = T2 wall top on a cliff side, -24 = lane level on the open field); step = slab height (3)
--   cell = grid size (4); maxL = max levels; scale = noise feature size (95 hilly .. 120 gentle)
--   rampStart: heights ramp up from this |x| (flat strip before it, no cliff)
--   base / specks / side  image ids: top tile (8 studs), speck overlay (64), side tile (32, use the cliff rim tile)
--   col      slab colour; alt / altCol / altThr  optional second patch type where noise > altThr
--   append   keep the existing Terraces folder (build the open field after the cliff side)
-- Greedy-merges equal cells into big slabs. Returns the part count.
-- M.seat(part, {folders}, sink) re-drops a part onto whatever is below it (props after terracing).
local M = {}
local function tx(p, id, face, s, ou, ov, zi, name)
	local t = Instance.new("Texture") t.Texture = id t.Face = face t.StudsPerTileU = s t.StudsPerTileV = s
	t.OffsetStudsU = ou t.OffsetStudsV = ov t.ZIndex = zi t.Name = name or "Texture" t.Parent = p
end
function M.build(zone, cfg)
	local F = zone:FindFirstChild("Terraces")
	if F and not cfg.append then F:Destroy() F = nil end
	if not F then F = Instance.new("Folder") F.Name = "Terraces" F.Parent = zone end
	local rng = Random.new(cfg.seed)
	local C, STEP = cfg.cell or 4, cfg.step or 3
	local NZ = math.floor((cfg.z1 - cfg.z0) / C)
	local total = 0
	for _, sd in ipairs(cfg.sides or { 1, -1 }) do
		local xa, xb = cfg.xa, cfg.xb
		local NX = math.floor((xb - xa) / C)
		local H, T = {}, {}
		local sc = cfg.scale or 95
		for j = 0, NZ - 1 do
			H[j] = {} T[j] = {}
			local wz = cfg.z0 + j * C + 2
			for i = 0, NX - 1 do
				local ax = xa + i * C + 2
				local n = math.noise(ax / sc, wz / sc, sd * 3.1 + cfg.seed) + 0.5 * math.noise(ax / (sc * .4), wz / (sc * .4), sd * 7.7 + cfg.seed)
					+ 0.25 * math.noise(ax / (sc * .17), wz / (sc * .17), sd * 1.3 + cfg.seed)
				local out = (ax - xa) / (xb - xa)
				local h = (n + 0.35) * 5 + out * 3.2
				h = math.min(h, (ax - (cfg.rampStart or xa)) / 4)
				H[j][i] = math.clamp(math.floor(h), 0, cfg.maxL or 7)
				T[j][i] = (cfg.alt and math.noise(ax / 40, wz / 40, cfg.seed * 2 + sd) > (cfg.altThr or 0.3)) and 2 or 1
			end
		end
		local maxL = 0
		for j = 0, NZ - 1 do for i = 0, NX - 1 do maxL = math.max(maxL, H[j][i]) end end
		for L = 1, maxL do
			local used = {}
			for j = 0, NZ - 1 do used[j] = {} end
			local hold = Instance.new("Folder") hold.Name = (sd == 1 and "R" or "L") .. L hold.Parent = F
			local n = 0
			for j = 0, NZ - 1 do
				for i = 0, NX - 1 do
					local ty = T[j][i]
					if H[j][i] >= L and not used[j][i] then
						local w = 1
						while i + w < NX and H[j][i + w] >= L and not used[j][i + w] and T[j][i + w] == ty do w += 1 end
						local h = 1
						local ok = true
						while ok and j + h < NZ do
							for ii = i, i + w - 1 do
								if H[j + h][ii] < L or used[j + h][ii] or T[j + h][ii] ~= ty then ok = false break end
							end
							if ok then h += 1 end
						end
						for jj = j, j + h - 1 do for ii = i, i + w - 1 do used[jj][ii] = true end end
						local x0 = xa + i * C local xw = w * C
						local cx = sd == 1 and x0 + xw / 2 or -(x0 + xw / 2)
						local p = Instance.new("Part") p.Name = "Terrace" p.Anchored = true p.CanTouch = false p.Material = Enum.Material.SmoothPlastic
						p.Color = ty == 2 and cfg.altCol or cfg.col p.TopSurface = Enum.SurfaceType.Smooth p.BottomSurface = Enum.SurfaceType.Smooth
						p.Size = Vector3.new(xw, STEP, h * C) p.CFrame = CFrame.new(cx, (cfg.y or 28) + (L - 1) * STEP + STEP / 2, cfg.z0 + j * C + h * C / 2)
						tx(p, ty == 2 and cfg.alt or cfg.base, Enum.NormalId.Top, 8, 0, 0, 1, "Base")
						tx(p, cfg.specks, Enum.NormalId.Top, 64, rng:NextInteger(0, 63), rng:NextInteger(0, 63), 2, "Specks")
						for _, f in ipairs({ Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Front, Enum.NormalId.Back }) do
							tx(p, cfg.side, f, 32, rng:NextInteger(0, 31), 0, 1)
						end
						p.Parent = hold n += 1 total += 1
						if n % 400 == 0 then task.wait() end
					end
				end
			end
			task.wait()
		end
	end
	return total
end
-- drop a part so its bottom sits on whatever terrace/shelf/plateau is below it
function M.seat(p, filter, sink)
	local rp = RaycastParams.new() rp.FilterType = Enum.RaycastFilterType.Include rp.FilterDescendantsInstances = filter
	local r = workspace:Raycast(Vector3.new(p.Position.X, 400, p.Position.Z), Vector3.new(0, -500, 0), rp)
	if r then
		p.CFrame = p.CFrame - Vector3.new(0, p.Position.Y, 0) + Vector3.new(0, r.Position.Y + p.Size.Y / 2 - (sink or 0.2), 0)
		return true
	end
end
return M
