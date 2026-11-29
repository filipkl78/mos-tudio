--!nonstrict
-- Visual preview exporter: builds models with the REAL game code (ModelFactory, Animator,
-- WorldBuilder, Decor) inside the mock Roblox environment and writes them as JSON for the
-- three.js renderer (tests/preview/render.mjs).
--
--   lune run tests/preview/export.luau models           -> tests/preview/out/models.json
--   lune run tests/preview/export.luau world <1..10>    -> tests/preview/out/world<N>.json
--   lune run tests/preview/export.luau event <EventId>  -> tests/preview/out/event.json
--
-- Part record (flat array):
--   { kind, sx, sy, sz, px, py, pz, r00, r01, r02, r10, r11, r12, r20, r21, r22, rgb, mat, transparency, reflectance }
--   kind: 0 Block, 1 Ball, 2 Cylinder (X axis), 3 Wedge, 4 CornerWedge, 5 Ellipsoid (SpecialMesh Sphere)

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Env = require("../mock/env")

local V3, C3 = roblox.Vector3, roblox.Color3
local CF = Env.CFrame -- correct lookAt (see tests/mock/env.luau)
Env.Mount("src")
local game = Env.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Enum = Env.Enum

local OUT = "tests/preview/out"
if not fs.isDir(OUT) then
	fs.writeDir(OUT)
end

local function req(ctx, inst)
	return Env.WithContext(ctx, function()
		return Env.Require(inst)
	end)
end

local Content = req("Client", RS.Shared.Content)
local MF = req("Client", RS.Shared.Visual.ModelFactory)
local Animator = req("Client", RS.Shared.Visual.Animator)

------------------------------------------------------------------------------------------
-- Serialisation
------------------------------------------------------------------------------------------
local MATS, MATIDX = {}, {}
local warnings = {}
local function warnOnce(key, msg)
	if not warnings[key] then
		warnings[key] = msg
	end
end

local function matIndex(m)
	local name = m.Name
	local i = MATIDX[name]
	if not i then
		table.insert(MATS, name)
		i = #MATS
		MATIDX[name] = i
	end
	return i - 1
end

local function rgb(c)
	return math.floor(math.clamp(c.R, 0, 1) * 255 + 0.5) * 65536 + math.floor(math.clamp(c.G, 0, 1) * 255 + 0.5) * 256 + math.floor(math.clamp(c.B, 0, 1) * 255 + 0.5)
end

local function r4(x)
	return math.floor(x * 1000 + 0.5) / 1000
end

local function isBasePart(inst)
	return inst:IsA("BasePart")
end

local function partRecord(p, origin)
	local class = p.ClassName
	local t = p.Transparency
	if t >= 0.999 then
		return nil
	end
	local size = p.Size
	local kind = 0
	if class == "WedgePart" then
		kind = 3
	elseif class == "CornerWedgePart" then
		kind = 4
	elseif class == "Part" or class == "SpawnLocation" then
		local shape = p.Shape
		if shape == Enum.PartType.Ball then
			kind = 1
			if math.abs(size.X - size.Y) > 0.01 or math.abs(size.X - size.Z) > 0.01 then
				warnOnce("ball:" .. p:GetFullName(), ("non-uniform Ball part %s size %s (Roblox renders a sphere of the smallest axis)"):format(p:GetFullName(), tostring(size)))
			end
		elseif shape == Enum.PartType.Cylinder then
			kind = 2
			if math.abs(size.Y - size.Z) > 0.01 then
				warnOnce("cyl:" .. p:GetFullName(), ("non-round Cylinder %s size %s (Roblox uses min(Y,Z) as diameter)"):format(p:GetFullName(), tostring(size)))
			end
		elseif shape == Enum.PartType.Wedge then
			kind = 3
		elseif shape == Enum.PartType.CornerWedge then
			kind = 4
		end
	end
	local mesh = p:FindFirstChildOfClass("SpecialMesh")
	if mesh then
		local mt = mesh.MeshType.Name
		local sc = mesh.Scale
		size = V3.new(size.X * sc.X, size.Y * sc.Y, size.Z * sc.Z)
		if mt == "Sphere" then
			kind = 5
		elseif mt == "Brick" then
			kind = 0
		elseif mt == "Wedge" then
			kind = 3
		elseif mt == "Cylinder" then
			kind = 2
		end
	end
	local cf = p.CFrame
	if origin then
		cf = CF.new(-origin) * cf
	end
	local x, y, z, a, b, c, d, e, f, g, h, i = cf:GetComponents()
	return {
		kind, r4(size.X), r4(size.Y), r4(size.Z), r4(x), r4(y), r4(z),
		r4(a), r4(b), r4(c), r4(d), r4(e), r4(f), r4(g), r4(h), r4(i),
		rgb(p.Color), matIndex(p.Material), r4(t), r4(p.Reflectance),
	}
end

local FACES = { Front = true, Back = true, Left = true, Right = true, Top = true, Bottom = true }

-- Collects parts, lights, surface texts and billboards below `root`
local function collect(root, origin, opts)
	opts = opts or {}
	local out = { parts = {}, lights = {}, texts = {}, boards = {} }
	local index = {}
	local list = root:GetDescendants()
	if isBasePart(root) then
		table.insert(list, 1, root)
	end
	for _, inst in ipairs(list) do
		if isBasePart(inst) then
			local rec = partRecord(inst, origin)
			if rec then
				table.insert(out.parts, rec)
				index[inst] = #out.parts - 1
			end
		end
	end
	for _, inst in ipairs(list) do
		local cls = inst.ClassName
		if (cls == "PointLight" or cls == "SurfaceLight" or cls == "SpotLight") and inst.Parent and isBasePart(inst.Parent) and inst.Enabled then
			local pos = inst.Parent.Position - (origin or V3.zero)
			table.insert(out.lights, { r4(pos.X), r4(pos.Y), r4(pos.Z), rgb(inst.Color), r4(inst.Range), r4(inst.Brightness) })
		elseif cls == "SurfaceGui" and inst.Parent and index[inst.Parent] then
			local labels = {}
			for _, d in ipairs(inst:GetDescendants()) do
				if d:IsA("TextLabel") then
					table.insert(labels, d)
				end
			end
			local face = inst.Face.Name
			if #labels > 0 and FACES[face] then
				local label = labels[1]
				local rec = {
					part = index[inst.Parent], face = face, text = label.Text,
					color = rgb(label.TextColor3), stroke = label.TextStrokeTransparency < 1 and rgb(label.TextStrokeColor3) or nil,
					bg = label.BackgroundTransparency < 1 and rgb(label.BackgroundColor3) or nil,
					ppm = inst.PixelsPerStud,
				}
				if #labels > 1 then
					-- stacked list (leaderboards): background frame + one line per label
					local frame = inst:FindFirstChildWhichIsA("Frame")
					rec.bg = frame and frame.BackgroundTransparency < 1 and rgb(frame.BackgroundColor3) or rec.bg
					rec.lines = {}
					for _, l in ipairs(labels) do
						table.insert(rec.lines, {
							text = l.Text, color = rgb(l.TextColor3), h = l.Size.Y.Scale,
							bg = l.BackgroundTransparency < 1 and rgb(l.BackgroundColor3) or nil,
							left = l.TextXAlignment == Enum.TextXAlignment.Left,
						})
					end
				end
				table.insert(out.texts, rec)
			end
		elseif cls == "BillboardGui" and inst.Parent and isBasePart(inst.Parent) and not opts.NoBoards then
			local lines = {}
			for _, ch in ipairs(inst:GetChildren()) do
				if ch:IsA("TextLabel") then
					table.insert(lines, { text = ch.Text, color = rgb(ch.TextColor3), h = ch.Size.Y.Scale })
				end
			end
			if #lines > 0 then
				local pos = inst.Parent.Position + inst.StudsOffset - (origin or V3.zero)
				local sz = inst.Size
				table.insert(out.boards, {
					pos = { r4(pos.X), r4(pos.Y), r4(pos.Z) },
					px = { sz.X.Offset, sz.Y.Offset }, studs = { sz.X.Scale, sz.Y.Scale },
					maxDist = inst.MaxDistance, lines = lines,
				})
			end
		end
	end
	return out
end

local function merge(into, extra)
	local base = #into.parts
	for _, p in ipairs(extra.parts) do
		table.insert(into.parts, p)
	end
	for _, l in ipairs(extra.lights) do
		table.insert(into.lights, l)
	end
	for _, t in ipairs(extra.texts) do
		t.part += base
		table.insert(into.texts, t)
	end
	for _, b in ipairs(extra.boards) do
		table.insert(into.boards, b)
	end
end

local function hex(c)
	return ("#%02x%02x%02x"):format(math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

local function rarityColor(name)
	local r = Content.Rarity.Get(name)
	return r and r.Color or C3.new(1, 1, 1)
end

-- Builds a model in the client context (ModelFactory is shared code)
local function build(fn)
	return Env.WithContext("Client", fn)
end

local function itemFromRig(rig, name, sub, color, extra)
	local data = collect(rig.Model)
	rig.Model:Destroy()
	local item = { name = name, sub = sub, color = color, parts = data.parts, lights = data.lights }
	for k, v in pairs(extra or {}) do
		item[k] = v
	end
	return item
end

------------------------------------------------------------------------------------------
-- Model sheets
------------------------------------------------------------------------------------------
local function exportModels()
	local groups = {}
	local Animal, Drink, Pet = Content.Animal, Content.Drink, Content.Pet
	-- animals per world (+ events)
	for w = 1, Content.World.Count do
		local world = Content.World.Get(w)
		local items = {}
		for _, def in ipairs(Animal.ByWorld[w] or {}) do
			local rig = build(function()
				return MF.BuildAnimal(def, 0, { RarityColor = rarityColor(def.Rarity) })
			end)
			table.insert(items, itemFromRig(rig, def.Name, def.Rarity .. " · zone " .. def.Zone .. " · " .. def.M.T, hex(rarityColor(def.Rarity))))
		end
		table.insert(groups, { id = "animals_w" .. w, title = ("Animals — World %d: %s"):format(w, world.Name), items = items })
	end
	local allAnimals = {}
	for _, id in ipairs(Animal.Order) do
		table.insert(allAnimals, Animal.Animals[id])
	end
	local evItems = {}
	for _, def in ipairs(allAnimals) do
		if def.Event then
			local rig = build(function()
				return MF.BuildAnimal(def, 0, { RarityColor = rarityColor(def.Rarity) })
			end)
			table.insert(evItems, itemFromRig(rig, def.Name, def.Rarity .. " · " .. tostring(def.Event) .. " · " .. def.M.T, hex(rarityColor(def.Rarity))))
		end
	end
	if #evItems > 0 then
		table.insert(groups, { id = "animals_events", title = "Animals — events", items = evItems })
	end
	-- fusion tiers of a few animals
	do
		local items = {}
		local picks = {}
		local _ = allAnimals
		for _, w in ipairs({ 1, 5, 9 }) do
			local list = Animal.ByWorld[w]
			if list and list[1] then
				table.insert(picks, list[1])
			end
		end
		for _, def in ipairs(picks) do
			for tier = 0, 4 do
				local rig = build(function()
					return MF.BuildAnimal(def, tier, { RarityColor = rarityColor(def.Rarity) })
				end)
				build(function()
					Animator.Pose(rig, CF.new(), "Idle", 0)
				end)
				table.insert(items, itemFromRig(rig, def.Name, "Tier " .. tier .. " " .. (Animal.Tiers[tier + 1] and Animal.Tiers[tier + 1].Name or ""), hex(rarityColor(def.Rarity))))
			end
		end
		table.insert(groups, { id = "tiers", title = "Fusion tiers (Normal → Rainbow/Cosmic)", items = items })
	end
	-- animation poses: one creature per body type
	do
		local items = {}
		local seen = {}
		for _, def in ipairs(allAnimals) do
			local t = def.M.T
			if not seen[t] then
				seen[t] = true
				for _, state in ipairs({ "Idle", "Walk", "Run", "Drink", "Celebrate", "Sit" }) do
					local rig = build(function()
						return MF.BuildAnimal(def, 0, { NoFx = true })
					end)
					build(function()
						Animator.Pose(rig, CF.new(), state, 0.35, 1)
					end)
					table.insert(items, itemFromRig(rig, def.Name .. " — " .. state, t, "#ffffff"))
				end
			end
		end
		table.insert(groups, { id = "poses", title = "Animator poses per body type", items = items })
	end
	-- drinks per world
	for w = 1, Content.World.Count do
		local items = {}
		for _, def in ipairs(Drink.GetByWorld(w)) do
			local model = build(function()
				return MF.BuildDrink(def, { Scale = 1 })
			end)
			local data = collect(model)
			model:Destroy()
			table.insert(items, { name = def.Name, sub = def.Rarity .. " · " .. def.Kind, color = hex(rarityColor(def.Rarity)), parts = data.parts, lights = data.lights })
		end
		table.insert(groups, { id = "drinks_w" .. w, title = ("Drinks — World %d: %s"):format(w, Content.World.Get(w).Name), items = items })
	end
	-- pets
	do
		local items = {}
		local petList = {}
		for _, eggId in ipairs(Pet.EggOrder) do
			for _, entry in ipairs(Pet.GetEgg(eggId).Pets) do
				table.insert(petList, Pet.Get(entry.Id))
			end
		end
		for _, def in ipairs(petList) do
			local rig = build(function()
				return MF.BuildPet(def, 0, { RarityColor = rarityColor(def.Rarity) })
			end)
			table.insert(items, itemFromRig(rig, def.Name, def.Rarity .. " · " .. def.M.T, hex(rarityColor(def.Rarity))))
		end
		-- split into sheets of 36
		local n = 0
		for i = 1, #items, 36 do
			n += 1
			table.insert(groups, { id = "pets_" .. n, title = "Pets (" .. i .. "–" .. math.min(#items, i + 35) .. ")", items = table.move(items, i, math.min(#items, i + 35), 1, {}) })
		end
	end
	-- eggs
	do
		local items = {}
		for _, id in ipairs(Pet.EggOrder) do
			local egg = Pet.GetEgg(id)
			local model = build(function()
				return MF.BuildEgg(egg, { Scale = 1 })
			end)
			local data = collect(model)
			model:Destroy()
			table.insert(items, { name = egg.Name, sub = egg.Currency, color = "#ffffff", parts = data.parts, lights = data.lights })
		end
		table.insert(groups, { id = "eggs", title = "Eggs", items = items })
	end
	return { materials = MATS, groups = groups }
end

------------------------------------------------------------------------------------------
-- Worlds
------------------------------------------------------------------------------------------
local function runUntil(flag, limit)
	local t0 = Env.Now()
	while not flag() and Env.Now() - t0 < (limit or 600) do
		Env.Advance(0.1)
	end
end

-- simple blocky avatar (R15 proportions, ~5.5 studs tall) holding the world's first drink
local function avatar(parent, cf, drinkDef)
	local function part(name, size, offset, color)
		local p = Env.Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf * offset
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Parent = parent
		return p
	end
	local skin, shirt, pants = C3.fromRGB(255, 205, 150), C3.fromRGB(40, 140, 255), C3.fromRGB(40, 50, 80)
	part("LeftLeg", V3.new(0.95, 2, 1), CF.new(-0.5, 1, 0), pants)
	part("RightLeg", V3.new(0.95, 2, 1), CF.new(0.5, 1, 0), pants)
	part("Torso", V3.new(2, 2, 1), CF.new(0, 3, 0), shirt)
	part("LeftArm", V3.new(1, 2, 1), CF.new(-1.5, 3, 0), skin)
	part("RightArm", V3.new(1, 2, 1), CF.new(1.5, 3.3, -0.4) * CF.Angles(math.rad(50), 0, 0), skin)
	local head = part("Head", V3.new(1.2, 1.2, 1.2), CF.new(0, 4.6, 0), skin)
	local m = Env.Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Scale = V3.new(1.25, 1.1, 1.25)
	m.Parent = head
	if drinkDef then
		local drink = build(function()
			return MF.BuildDrink(drinkDef, { Scale = 1.1, NoFx = true })
		end)
		drink:PivotTo(cf * CF.new(1.6, 3.4, -1.6))
		drink.Parent = parent
	end
end

local function populate(parent, world, originOffset)
	-- ambient animals like AnimalVisualController (2 per zone) + a cluster that just drank
	local rng = Env.Random and Env.Random.new(world.Id) or nil
	local rnd = roblox and nil
	local seed = world.Id * 1234567
	local function rand(a, b)
		seed = (seed * 16807) % 2147483647
		return a + (b - a) * (seed / 2147483647)
	end
	local Animal, Rarity, W = Content.Animal, Content.Rarity, Content.World
	for zone = 1, 6 do
		local pool = {}
		for _, def in ipairs(Animal.ByWorld[world.Id] or {}) do
			if def.Zone <= zone and Rarity.Index(def.Rarity) <= 4 then
				table.insert(pool, def)
			end
		end
		local z0 = world.HubHalf + W.FieldStart + (zone - 1) * W.ZoneLength
		local centre = world.Origin + V3.new(0, 0, z0 + W.ZoneLength / 2)
		for k = 1, (zone == 1 and 6 or 4) do
			local def = pool[math.floor(rand(1, #pool + 0.999))]
			if def then
				local rig = build(function()
					return MF.BuildAnimal(def, 0, { RarityColor = rarityColor(def.Rarity) })
				end)
				local pos = centre + V3.new(rand(-90, 90), 0, rand(-110, 110))
				build(function()
					Animator.Pose(rig, CF.new(pos) * CF.Angles(0, rand(0, math.pi * 2), 0), k % 2 == 1 and "Idle" or "Walk", rand(0, 3), 1)
				end)
				rig.Model.Parent = parent
			end
		end
	end
	-- a group drinking near the first landing spot (what the player sees after a throw)
	local land = W.FieldPosition(world, world.DistanceBase * 0.5, 0)
	local pool = Animal.ByWorld[world.Id] or {}
	for k = 1, 5 do
		local def = pool[((k * 3) % #pool) + 1]
		local rig = build(function()
			return MF.BuildAnimal(def, 0, { RarityColor = rarityColor(def.Rarity) })
		end)
		local a = k / 5 * math.pi * 2
		local pos = land + V3.new(math.cos(a) * 7, 0, math.sin(a) * 7)
		build(function()
			Animator.Pose(rig, CF.lookAt(pos, V3.new(land.X, pos.Y, land.Z)), "Drink", k, 1)
		end)
		rig.Model.Parent = parent
	end
	local drink = build(function()
		return MF.BuildDrink(Content.Drink.GetByWorld(world.Id)[1], { Scale = 2, NoFx = true })
	end)
	drink:PivotTo(CF.new(land + V3.new(0, 1.2, 0)) * CF.Angles(0, 0, math.rad(80)))
	drink.Parent = parent
end

local function shotsFor(world, isEvent)
	local O = world.Origin
	local h = world.HubHalf
	local W = Content.World
	local spawn = O + V3.new(0, 0, h - 46)
	local pad = O + V3.new(0, 0, h - 18)
	local function v(p)
		local q = p - O
		return { r4(q.X), r4(q.Y), r4(q.Z) }
	end
	local fieldMid = O + V3.new(0, 0, h + W.FieldStart + W.ZoneLength * 1.5)
	local shots = {
		{ name = "player", pos = v(spawn + V3.new(4, 14, -26)), target = v(pad + V3.new(0, 4, 60)), fov = 70 },
		{ name = "hub", pos = v(O + V3.new(-h * 0.9, h * 0.75, -h * 1.15)), target = v(O + V3.new(0, 0, h * 0.15)), fov = 60 },
		{ name = "throw", pos = v(pad + V3.new(-10, 40, -40)), target = v(fieldMid), fov = 65 },
		{ name = "overview", pos = v(O + V3.new(-520, 520, -h - 260)), target = v(O + V3.new(0, 0, h + W.FieldLength() * 0.45)), fov = 55 },
	}
	if not isEvent then
		table.insert(shots, { name = "gate", pos = v(O + V3.new(14, 16, -h + 60)), target = v(O + V3.new(0, 10, -h + 10)), fov = 70 })
		local st1 = Content.Training.LocalPosition(world, 1)
		table.insert(shots, { name = "stations", pos = v(O + V3.new(st1.X + 46, 20, st1.Z - 26)), target = v(O + V3.new(st1.X, 3, st1.Z + 50)), fov = 70 })
		table.insert(shots, { name = "shops", pos = v(O + V3.new(h - 100, 20, -50)), target = v(O + V3.new(h - 42, 4, 30)), fov = 70 })
		table.insert(shots, { name = "fountain", pos = v(O + V3.new(30, 14, 44)), target = v(O + V3.new(0, 8, 0)), fov = 65 })
		local L = Content.World.HubLayout(world)
		local function feature(name, key, dx, dy, dz)
			local p = L[key]
			if p then
				table.insert(shots, { name = name, pos = v(O + p + V3.new(dx, dy, dz)), target = v(O + p + V3.new(0, 6, 0)), fov = 60 })
			end
		end
		feature("pad", "ThrowPad", 26, 16, -34)
		feature("eggs", "EggStation", -40, 16, 22)
		feature("drinkshop", "DrinkShop", -36, 14, -26)
		feature("questboard", "QuestBoard", -10, 12, 34)
		feature("fusionlab", "FusionLab", -40, 18, 30)
		feature("rebirth", "RebirthAltar", 30, 16, 30)
		feature("eventportal", "EventPortal", -24, 12, 30)
		feature("trading", "TradingPost", -30, 14, 26)
	end
	return shots
end

local function exportWorld(worldId)
	local world = Content.World.Get(worldId)
	local WB = Env.WithContext("Server", function()
		return Env.Require(SSS.Server.World.WorldBuilder)
	end)
	local done = false
	Env.Run("Server", function()
		WB.Init({})
		WB.BuildWorld(world)
		done = true
	end)
	runUntil(function()
		return done
	end)
	assert(done, "world build did not finish")
	local root = Env.workspace.Worlds["World" .. worldId]
	-- client-side visuals
	local extras = Env.Instance.new("Model")
	extras.Name = "PreviewExtras"
	local spawnCF = CF.lookAt(world.Origin + V3.new(0, 0, world.HubHalf - 20), world.Origin + V3.new(0, 0, world.HubHalf + 100))
	avatar(extras, spawnCF, Content.Drink.GetByWorld(worldId)[1])
	populate(extras, world)
	extras.Parent = Env.workspace
	local data = collect(root, world.Origin)
	merge(data, collect(extras, world.Origin))
	local L = world.Lighting or {}
	local function col(c, d)
		return hex(c or d)
	end
	return {
		materials = MATS, name = world.Name, id = world.Id,
		parts = data.parts, lights = data.lights, texts = data.texts, boards = data.boards,
		lighting = {
			clock = L.ClockTime or 14, brightness = L.Brightness or 2,
			ambient = col(L.Ambient, C3.fromRGB(120, 120, 130)), outdoor = col(L.OutdoorAmbient, C3.fromRGB(150, 150, 160)),
			fog = col(L.FogColor, C3.new(1, 1, 1)), fogEnd = L.FogEnd or 3000,
			atmosphere = col(L.AtmosphereColor, C3.fromRGB(200, 220, 255)), density = L.AtmosphereDensity or 0.3,
			sky = col(world.Palette.Sky, C3.fromRGB(150, 210, 255)),
		},
		shots = shotsFor(world),
	}
end

------------------------------------------------------------------------------------------
local args = process.args
local what = args[1] or "models"
local started = os.clock()
local result, file
if what == "models" then
	result = exportModels()
	file = OUT .. "/models.json"
elseif what == "world" then
	local id = tonumber(args[2]) or 1
	result = exportWorld(id)
	file = OUT .. "/world" .. id .. ".json"
else
	error("unknown export target " .. tostring(what))
end
fs.writeFile(file, serde.encode("json", result))
local n = 0
for _ in pairs(warnings) do
	n += 1
end
print(("wrote %s (%.1f KB) in %.1fs"):format(file, #fs.readFile(file) / 1024, os.clock() - started))
if n > 0 then
	print(n .. " geometry warnings:")
	local shown = 0
	for _, msg in pairs(warnings) do
		shown += 1
		if shown <= 25 then
			print("  ! " .. msg)
		end
	end
end
for _, e in ipairs(Env.Errors) do
	print("  runtime error: " .. tostring(e))
end
