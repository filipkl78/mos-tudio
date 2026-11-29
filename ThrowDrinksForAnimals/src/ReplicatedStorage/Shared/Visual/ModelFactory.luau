--!nonstrict
-- ModelFactory: builds every drink, animal, pet and egg model procedurally from parts.
-- Creatures are returned together with a "rig" (hierarchical groups of parts) that
-- Visual/Animator moves every frame (idle / walk / drink / celebrate / fly / swim).
-- All parts are anchored, non-colliding and non-queryable: zero physics cost.

local Fx = require(script.Parent.Fx)

local ModelFactory = {}
local NEON_ACCENTS -- filled further below

local SMOOTH = Enum.Material.SmoothPlastic
local MATERIALS = {
	Neon = Enum.Material.Neon, Glass = Enum.Material.Glass, Metal = Enum.Material.Metal,
	Ice = Enum.Material.Ice, Foil = Enum.Material.Foil, Stone = Enum.Material.Slate,
}
local VERT = CFrame.Angles(0, 0, math.pi / 2) -- turns an X-axis cylinder upright
local BLACK = Color3.fromRGB(25, 22, 30)
local WHITE = Color3.fromRGB(255, 255, 255)
local PINK = Color3.fromRGB(255, 170, 190)

local function darker(c: Color3, f): Color3
	return c:Lerp(BLACK, f or 0.35)
end

local function newPart(shape: string, size: Vector3, color: Color3, material: Enum.Material?, transparency): BasePart
	local p
	if shape == "Wedge" then
		p = Instance.new("WedgePart")
	else
		p = Instance.new("Part")
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = Vector3.new(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05))
	p.Color = color
	p.Material = material or SMOOTH
	p.Transparency = transparency or 0
	if shape == "Ball" then
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	elseif shape == "Cyl" then
		p.Shape = Enum.PartType.Cylinder
	end
	return p
end
ModelFactory.NewPart = newPart

------------------------------------------------------------------------------------------
-- Rig helpers
------------------------------------------------------------------------------------------
local function newRig(name: string, kind: string, unit: number)
	local model = Instance.new("Model")
	model.Name = name
	local root = newPart("Block", Vector3.new(0.2, 0.2, 0.2), WHITE, nil, 1)
	root.Name = "Root"
	root.Parent = model
	model.PrimaryPart = root
	local rig = {
		Model = model, Root = root, Kind = kind, Unit = unit,
		Groups = {}, Order = {}, Rainbow = {}, Ref = {}, Phase = math.random() * 10,
	}
	rig.Groups.Root = { Name = "Root", Pivot = CFrame.new(), Parts = { root }, Offsets = { CFrame.new() } }
	table.insert(rig.Order, rig.Groups.Root)
	return rig
end

local function group(rig, name: string, parentName, pivot: CFrame)
	local g = rig.Groups[name]
	if g then
		return g
	end
	g = { Name = name, Parent = parentName or "Root", Pivot = pivot, Parts = {}, Offsets = {} }
	rig.Groups[name] = g
	table.insert(rig.Order, g)
	return g
end

local function add(rig, groupName: string, part: BasePart, cf: CFrame, partName)
	local g = rig.Groups[groupName] or rig.Groups.Root
	part.CFrame = cf
	part.Name = partName or groupName
	part.Parent = rig.Model
	table.insert(g.Parts, part)
	table.insert(g.Offsets, g.Pivot:Inverse() * cf)
	return part
end

local function finalize(rig)
	rig.AllParts = {}
	for _, g in ipairs(rig.Order) do
		local parent = rig.Groups[g.Parent]
		g.RelPivot = (g.Name == "Root") and CFrame.new() or (parent and parent.Pivot:Inverse() * g.Pivot or g.Pivot)
		for _, p in ipairs(g.Parts) do
			table.insert(rig.AllParts, p)
		end
	end
	rig.Frames = table.create(#rig.AllParts)
	return rig
end

-- "Neon" creatures keep a shaded body; their accents glow instead (see NEON_ACCENTS)
local function mat(m)
	if m and m.Mat == "Neon" then
		return SMOOTH
	end
	return m and MATERIALS[m.Mat] or SMOOTH
end

------------------------------------------------------------------------------------------
-- Shared creature parts: eyes, ears, snout, horns, tails
------------------------------------------------------------------------------------------
local function eyes(rig, g: string, headCF: CFrame, hs: number, m, scale)
	local x = m.X or {}
	local big = table.find(x, "BigEyes") ~= nil
	local glow = table.find(x, "GlowEyes") ~= nil
	local es = hs * (big and 0.3 or 0.2) * (scale or 1)
	local color = glow and (m.C3 or Color3.fromRGB(255, 60, 60)) or BLACK
	for _, side in ipairs({ -1, 1 }) do
		local cf = headCF * CFrame.new(side * hs * 0.24, hs * 0.08, -hs * 0.4)
		if big then
			add(rig, g, newPart("Ball", Vector3.new(es * 1.3, es * 1.3, es * 1.3), WHITE), cf * CFrame.new(0, es * 0.2, 0), "EyeWhite")
			cf = cf * CFrame.new(0, es * 0.2, -es * 0.3)
		end
		local e = add(rig, g, newPart("Ball", Vector3.new(es, es, es * 0.7), color, glow and Enum.Material.Neon or SMOOTH), cf, "Eye")
		e:SetAttribute("Eye", true)
		if not glow then
			local hl = add(rig, g, newPart("Ball", Vector3.new(es * 0.35, es * 0.35, es * 0.2), WHITE, Enum.Material.Neon), cf * CFrame.new(es * 0.15, es * 0.18, -es * 0.32), "EyeShine")
			hl:SetAttribute("Eye", true)
		end
	end
	if table.find(x, "Mask") then
		add(rig, g, newPart("Ball", Vector3.new(hs * 0.85, hs * 0.22, hs * 0.5), darker(m.C1, 0.6)), headCF * CFrame.new(0, hs * 0.08, -hs * 0.25), "Mask")
	end
	if table.find(x, "Visor") then
		add(rig, g, newPart("Block", Vector3.new(hs * 0.9, hs * 0.18, hs * 0.2), m.C2, Enum.Material.Neon), headCF * CFrame.new(0, hs * 0.1, -hs * 0.42), "Visor")
	end
	if table.find(x, "Sunglasses") then
		add(rig, g, newPart("Block", Vector3.new(hs * 0.9, hs * 0.16, hs * 0.1), BLACK, Enum.Material.Glass), headCF * CFrame.new(0, hs * 0.1, -hs * 0.48), "Glasses")
	end
end

local function ears(rig, g: string, headCF: CFrame, hs: number, m)
	local t = m.Ears or "None"
	local c1, c2 = m.C1, m.C2
	local mm = mat(m)
	for _, side in ipairs({ -1, 1 }) do
		if t == "Long" then
			local cf = headCF * CFrame.new(side * hs * 0.2, hs * 0.65, hs * 0.05) * CFrame.Angles(0.15, 0, side * -0.12)
			add(rig, g, newPart("Ball", Vector3.new(hs * 0.22, hs * 0.85, hs * 0.12), c1, mm), cf, "Ear")
			add(rig, g, newPart("Ball", Vector3.new(hs * 0.12, hs * 0.65, hs * 0.06), c2), cf * CFrame.new(0, 0, -hs * 0.04), "EarInner")
		elseif t == "Pointy" or t == "Tufts" or t == "Huge" then
			local s = (t == "Huge" and 1.9) or (t == "Tufts" and 0.55) or 1
			local cf = headCF * CFrame.new(side * hs * 0.3, hs * (0.42 + 0.1 * s), 0) * CFrame.Angles(0, 0, side * -0.25)
			add(rig, g, newPart("Wedge", Vector3.new(hs * 0.12, hs * 0.34 * s, hs * 0.26 * s), c1, mm), cf * CFrame.Angles(0, math.pi, 0), "Ear")
			if t ~= "Tufts" then
				add(rig, g, newPart("Wedge", Vector3.new(hs * 0.06, hs * 0.22 * s, hs * 0.15 * s), PINK:Lerp(c2, 0.5)), cf * CFrame.new(0, -hs * 0.03 * s, -hs * 0.05) * CFrame.Angles(0, math.pi, 0), "EarInner")
			end
		elseif t == "Round" or t == "Small" then
			local s = t == "Small" and 0.65 or 1
			add(rig, g, newPart("Ball", Vector3.new(hs * 0.3 * s, hs * 0.3 * s, hs * 0.12), c1, mm), headCF * CFrame.new(side * hs * 0.33, hs * 0.38, 0.02), "Ear")
		elseif t == "Floppy" then
			add(rig, g, newPart("Ball", Vector3.new(hs * 0.16, hs * 0.6, hs * 0.32), darker(c1, 0.2), mm), headCF * CFrame.new(side * hs * 0.48, hs * 0.05, 0) * CFrame.Angles(0, 0, side * 0.25), "Ear")
		elseif t == "Big" then
			add(rig, g, newPart("Ball", Vector3.new(hs * 0.12, hs * 0.95, hs * 0.85), c1, mm), headCF * CFrame.new(side * hs * 0.55, hs * 0.05, hs * 0.1) * CFrame.Angles(0, side * 0.35, 0), "Ear")
		end
	end
end

local function horns(rig, g: string, headCF: CFrame, hs: number, m)
	local t = m.Horns
	if not t then
		return
	end
	local c = m.C3 or Color3.fromRGB(235, 225, 200)
	if t == "Antlers" then
		local ac = m.C3 or Color3.fromRGB(150, 110, 70)
		for _, side in ipairs({ -1, 1 }) do
			local base = headCF * CFrame.new(side * hs * 0.22, hs * 0.45, hs * 0.05) * CFrame.Angles(0, 0, side * -0.45)
			add(rig, g, newPart("Cyl", Vector3.new(hs * 0.7, hs * 0.09, hs * 0.09), ac), base * CFrame.new(0, hs * 0.3, 0) * VERT, "Antler")
			add(rig, g, newPart("Cyl", Vector3.new(hs * 0.35, hs * 0.07, hs * 0.07), ac), base * CFrame.new(0, hs * 0.4, 0) * CFrame.Angles(0, 0, side * 0.9) * CFrame.new(0, hs * 0.15, 0) * VERT, "Antler")
			add(rig, g, newPart("Cyl", Vector3.new(hs * 0.3, hs * 0.07, hs * 0.07), ac), base * CFrame.new(0, hs * 0.55, 0) * CFrame.Angles(0.6, 0, 0) * CFrame.new(0, hs * 0.12, 0) * VERT, "Antler")
		end
	elseif t == "Horns" or t == "Ram" then
		for _, side in ipairs({ -1, 1 }) do
			add(rig, g, newPart("Wedge", Vector3.new(hs * 0.12, hs * 0.4, hs * 0.18), c), headCF * CFrame.new(side * hs * 0.22, hs * 0.6, hs * 0.05) * CFrame.Angles(-0.3, 0, side * -0.3), "Horn")
		end
	elseif t == "Unicorn" then
		local hc = m.C3 or Color3.fromRGB(255, 230, 120)
		local base = headCF * CFrame.new(0, hs * 0.55, -hs * 0.25) * CFrame.Angles(-0.45, 0, 0)
		for i = 0, 2 do
			local w = hs * (0.16 - i * 0.04)
			add(rig, g, newPart("Cyl", Vector3.new(hs * 0.22, w, w), i % 2 == 0 and hc or WHITE, Enum.Material.Neon), base * CFrame.new(0, hs * (0.1 + i * 0.2), 0) * VERT, "Horn")
		end
	elseif t == "Rhino" then
		add(rig, g, newPart("Wedge", Vector3.new(hs * 0.18, hs * 0.5, hs * 0.3), c), headCF * CFrame.new(0, hs * 0.1, -hs * 0.75) * CFrame.Angles(0, math.pi, 0), "Horn")
	end
end

local function snout(rig, g: string, headCF: CFrame, hs: number, m)
	local len = m.Snout or 0.3
	if len <= 0 then
		return
	end
	local sl = hs * (0.25 + len * 0.45)
	local cf = headCF * CFrame.new(0, -hs * 0.12, -hs * 0.38 - sl * 0.35)
	add(rig, g, newPart("Ball", Vector3.new(hs * 0.46, hs * 0.36, sl), m.C2:Lerp(m.C1, 0.4), mat(m)), cf, "Snout")
	add(rig, g, newPart("Ball", Vector3.new(hs * 0.16, hs * 0.12, hs * 0.1), BLACK), cf * CFrame.new(0, hs * 0.1, -sl * 0.45), "Nose")
	local x = m.X or {}
	if table.find(x, "RedNose") then
		add(rig, g, newPart("Ball", Vector3.new(hs * 0.2, hs * 0.2, hs * 0.2), Color3.fromRGB(255, 30, 30), Enum.Material.Neon), cf * CFrame.new(0, hs * 0.1, -sl * 0.5), "RedNose")
	end
	if table.find(x, "Trunk") then
		local tc = m.C1
		local seg = cf * CFrame.new(0, -hs * 0.05, -sl * 0.4)
		for i = 1, 4 do
			local w = hs * (0.26 - i * 0.03)
			seg = seg * CFrame.Angles(0.35, 0, 0) * CFrame.new(0, -hs * 0.18, -hs * 0.05)
			add(rig, g, newPart("Cyl", Vector3.new(hs * 0.3, w, w), tc, mat(m)), seg * VERT, "Trunk")
		end
	end
	if table.find(x, "Tusks") then
		for _, side in ipairs({ -1, 1 }) do
			add(rig, g, newPart("Cyl", Vector3.new(hs * 0.5, hs * 0.08, hs * 0.08), Color3.fromRGB(250, 245, 230)), cf * CFrame.new(side * hs * 0.2, -hs * 0.2, -sl * 0.2) * CFrame.Angles(0.9, 0, 0) * VERT, "Tusk")
		end
	end
end

-- two-wedge beak (upper + lower mandible) pointing forward (-Z) from faceCF
local function beak(rig, g: string, faceCF: CFrame, hs: number, color: Color3, scale)
	scale = scale or 1
	local k = math.sqrt(scale)
	local w, h, l = hs * 0.26 * k, hs * 0.14 * k, hs * 0.36 * scale
	local base = faceCF * CFrame.new(0, 0, -l * 0.5)
	add(rig, g, newPart("Wedge", Vector3.new(w, h, l), color), base * CFrame.new(0, h * 0.5, 0), "Beak")
	add(rig, g, newPart("Wedge", Vector3.new(w * 0.85, h * 0.8, l * 0.8), darker(color, 0.15)), base * CFrame.new(0, -h * 0.4, l * 0.1) * CFrame.Angles(0, 0, math.pi), "Beak")
end

-- a continuous chain of cylinders (tails): each segment starts where the previous one ended
local function chain(rig, g: string, startCF: CFrame, segs: number, segLen: number, width: number, bend: number, colorAt, mm)
	local cf = startCF
	for i = 1, segs do
		local w = width * (1 - (i - 1) / segs * 0.35)
		add(rig, g, newPart("Cyl", Vector3.new(segLen + w * 0.7, w, w), colorAt(i), mm), cf * CFrame.new(0, 0, segLen * 0.5) * CFrame.Angles(0, math.pi / 2, 0), "TailSeg")
		cf = cf * CFrame.new(0, 0, segLen) * CFrame.Angles(bend, 0, 0)
	end
	return cf
end

local function tail(rig, tailCF: CFrame, u: number, m)
	local t = m.Tail or "Short"
	local c1, c2 = m.C1, m.C2
	local mm = mat(m)
	if t == "None" then
		return
	end
	group(rig, "Tail", "Body", tailCF)
	if t == "Short" then
		add(rig, "Tail", newPart("Ball", Vector3.new(u * 0.2, u * 0.2, u * 0.25), c1, mm), tailCF * CFrame.new(0, 0, u * 0.08))
	elseif t == "Puff" then
		add(rig, "Tail", newPart("Ball", Vector3.new(u * 0.3, u * 0.3, u * 0.3), c2), tailCF * CFrame.new(0, 0, u * 0.1))
	elseif t == "Long" or t == "Ringed" then
		-- S-curve: leaves the body pointing back/down, then curls upwards
		local ringed = t == "Ringed"
		chain(rig, "Tail", tailCF * CFrame.Angles(ringed and 0.2 or 0.55, 0, 0), 5, u * 0.18, u * (ringed and 0.13 or 0.11), ringed and -0.36 or -0.32, function(i)
			return (ringed and i % 2 == 0) and c2 or c1
		end, mm)
	elseif t == "Thin" then
		-- thin hanging tail with a tuft (rhino, elephant, boar, camel...)
		local tip = chain(rig, "Tail", tailCF * CFrame.Angles(1.0, 0, 0), 3, u * 0.16, u * 0.06, -0.12, function()
			return c1
		end, mm)
		add(rig, "Tail", newPart("Ball", Vector3.new(u * 0.12, u * 0.12, u * 0.16), darker(c1, 0.35), mm), tip, "Tuft")
	elseif t == "Fluffy" then
		local cf = tailCF * CFrame.Angles(0.7, 0, 0) * CFrame.new(0, 0, u * 0.35)
		add(rig, "Tail", newPart("Ball", Vector3.new(u * 0.32, u * 0.32, u * 0.75), c1, mm), cf)
		add(rig, "Tail", newPart("Ball", Vector3.new(u * 0.22, u * 0.22, u * 0.3), c2), cf * CFrame.new(0, 0, u * 0.3))
	elseif t == "Curl" then
		local cf = tailCF
		for i = 1, 5 do
			cf = cf * CFrame.Angles(-0.55, 0, 0) * CFrame.new(0, 0, u * 0.12)
			add(rig, "Tail", newPart("Ball", Vector3.new(u * 0.12, u * 0.12, u * 0.14), c1, mm), cf)
		end
	elseif t == "Flame" then
		local cf = tailCF * CFrame.Angles(0.8, 0, 0) * CFrame.new(0, 0, u * 0.35)
		add(rig, "Tail", newPart("Ball", Vector3.new(u * 0.26, u * 0.26, u * 0.7), c1, mm), cf)
		local tip = add(rig, "Tail", newPart("Ball", Vector3.new(u * 0.3, u * 0.3, u * 0.4), Color3.fromRGB(255, 170, 40), Enum.Material.Neon), cf * CFrame.new(0, 0, u * 0.35))
		tip:SetAttribute("Fx", "Fire")
	end
end

------------------------------------------------------------------------------------------
-- Features shared by many creature types
------------------------------------------------------------------------------------------
local function headFeatures(rig, g: string, headCF: CFrame, hs: number, m)
	local x = m.X or {}
	local function has(name)
		return table.find(x, name) ~= nil
	end
	if has("Halo") then
		local hcf = headCF * CFrame.new(0, hs * 0.95, 0)
		for i = 0, 9 do
			local a = i / 10 * math.pi * 2
			add(rig, g, newPart("Ball", Vector3.new(hs * 0.13, hs * 0.08, hs * 0.13), Color3.fromRGB(255, 230, 110), Enum.Material.Neon), hcf * CFrame.new(math.cos(a) * hs * 0.38, 0, math.sin(a) * hs * 0.38), "Halo")
		end
	end
	if has("Crown") then
		local gold = Color3.fromRGB(255, 205, 50)
		local ccf = headCF * CFrame.new(0, hs * 0.55, 0)
		add(rig, g, newPart("Cyl", Vector3.new(hs * 0.16, hs * 0.55, hs * 0.55), gold, Enum.Material.Foil), ccf * VERT, "Crown")
		for i = 0, 4 do
			local a = i / 5 * math.pi * 2
			add(rig, g, newPart("Wedge", Vector3.new(hs * 0.08, hs * 0.2, hs * 0.12), gold, Enum.Material.Foil), ccf * CFrame.new(math.cos(a) * hs * 0.24, hs * 0.16, math.sin(a) * hs * 0.24) * CFrame.Angles(0, -a, 0), "Crown")
		end
		add(rig, g, newPart("Ball", Vector3.new(hs * 0.1, hs * 0.1, hs * 0.1), Color3.fromRGB(255, 40, 80), Enum.Material.Neon), ccf * CFrame.new(0, 0, -hs * 0.28), "Gem")
	end
	if has("Mane") then
		add(rig, g, newPart("Ball", Vector3.new(hs * 1.35, hs * 1.3, hs * 0.8), m.C3 or darker(m.C1, 0.3), mat(m)), headCF * CFrame.new(0, hs * 0.05, hs * 0.28), "Mane")
	end
	if has("Antenna") then
		add(rig, g, newPart("Cyl", Vector3.new(hs * 0.45, hs * 0.05, hs * 0.05), Color3.fromRGB(80, 80, 90)), headCF * CFrame.new(0, hs * 0.7, 0) * VERT, "Antenna")
		add(rig, g, newPart("Ball", Vector3.new(hs * 0.14, hs * 0.14, hs * 0.14), m.C2, Enum.Material.Neon), headCF * CFrame.new(0, hs * 0.95, 0), "AntennaTip")
	end
	if has("Propeller") then
		add(rig, g, newPart("Block", Vector3.new(hs * 1.2, hs * 0.04, hs * 0.12), Color3.fromRGB(80, 80, 90), Enum.Material.Metal), headCF * CFrame.new(0, hs * 0.65, 0), "Propeller")
	end
	if has("Helmet") then
		add(rig, g, newPart("Ball", Vector3.new(hs * 1.25, hs * 1.25, hs * 1.25), Color3.fromRGB(200, 230, 255), Enum.Material.Glass, 0.6), headCF, "Helmet")
	end
	if has("Crescent") then
		add(rig, g, newPart("Ball", Vector3.new(hs * 0.25, hs * 0.25, hs * 0.08), Color3.fromRGB(255, 240, 150), Enum.Material.Neon), headCF * CFrame.new(0, hs * 0.3, -hs * 0.42), "Moon")
	end
	if has("Crest") then
		for i = 0, 2 do
			add(rig, g, newPart("Wedge", Vector3.new(hs * 0.06, hs * 0.35, hs * 0.25), m.C3 or m.C2), headCF * CFrame.new(0, hs * 0.55, hs * (0.05 + i * 0.12)) * CFrame.Angles(0.4 + i * 0.2, math.pi, 0), "Crest")
		end
	end
	if has("CoconutHat") then
		add(rig, g, newPart("Ball", Vector3.new(hs * 0.9, hs * 0.5, hs * 0.9), Color3.fromRGB(120, 80, 45)), headCF * CFrame.new(0, hs * 0.45, 0), "Hat")
	end
	if has("Headdress") then
		local gold, blue = Color3.fromRGB(255, 205, 60), m.C2
		for i = 0, 3 do
			add(rig, g, newPart("Block", Vector3.new(hs * 1.05, hs * 0.16, hs * 0.5), i % 2 == 0 and gold or blue), headCF * CFrame.new(0, hs * (0.3 - i * 0.18), hs * 0.25), "Headdress")
		end
	end
	if has("Cherry") then
		add(rig, g, newPart("Ball", Vector3.new(hs * 0.3, hs * 0.3, hs * 0.3), Color3.fromRGB(230, 20, 40)), headCF * CFrame.new(0, hs * 0.65, 0), "Cherry")
	end
	if has("WitchHat") or has("SantaHat") then
		local col = has("SantaHat") and Color3.fromRGB(220, 30, 40) or Color3.fromRGB(40, 30, 50)
		add(rig, g, newPart("Cyl", Vector3.new(hs * 0.1, hs * 0.9, hs * 0.9), has("SantaHat") and WHITE or col), headCF * CFrame.new(0, hs * 0.48, 0) * VERT, "Hat")
		add(rig, g, newPart("Wedge", Vector3.new(hs * 0.5, hs * 0.7, hs * 0.5), col), headCF * CFrame.new(0, hs * 0.85, 0), "Hat")
	end
	if has("Headband") then
		add(rig, g, newPart("Cyl", Vector3.new(hs * 0.15, hs * 1.02, hs * 1.02), Color3.fromRGB(255, 60, 40)), headCF * CFrame.new(0, hs * 0.25, 0) * VERT, "Headband")
	end
	if has("BaldHead") then
		add(rig, g, newPart("Ball", Vector3.new(hs * 0.9, hs * 0.6, hs * 0.9), Color3.fromRGB(255, 190, 190)), headCF * CFrame.new(0, hs * 0.2, 0), "Bald")
	end
	if has("Hood") then
		add(rig, g, newPart("Ball", Vector3.new(hs * 1.6, hs * 1.3, hs * 0.2), m.C2), headCF * CFrame.new(0, -hs * 0.1, hs * 0.35), "Hood")
	end
end

local function bodyFeatures(rig, g: string, bodyCF: CFrame, size: Vector3, m)
	local x = m.X or {}
	local function has(name)
		return table.find(x, name) ~= nil
	end
	local sx, sy, sz = size.X, size.Y, size.Z
	local c1, c2 = m.C1, m.C2
	local c3 = m.C3 or darker(c1, 0.55)
	if has("Stripes") then
		for i = -1, 1 do
			add(rig, g, newPart("Ball", Vector3.new(sx * 1.03, sy * 1.03, sz * 0.12), c3), bodyCF * CFrame.new(0, 0, i * sz * 0.25), "Stripe")
		end
	end
	if has("Spots") then
		local rng = Random.new(#m.C1:ToHex() + math.floor(sx * 100))
		for _ = 1, 6 do
			local a = rng:NextNumber(-1.2, 1.2)
			local zz = rng:NextNumber(-0.35, 0.35) * sz
			add(rig, g, newPart("Ball", Vector3.new(sx * 0.22, sy * 0.06, sx * 0.22), c3), bodyCF * CFrame.new(math.sin(a) * sx * 0.48, math.cos(a) * sy * 0.48, zz) * CFrame.Angles(0, 0, -a), "Spot")
		end
	end
	if has("Patches") then
		add(rig, g, newPart("Ball", Vector3.new(sx * 1.04, sy * 0.55, sz * 0.4), c2), bodyCF * CFrame.new(0, sy * 0.05, -sz * 0.2), "Patch")
	end
	if has("Hump") then
		add(rig, g, newPart("Ball", Vector3.new(sx * 0.6, sy * 0.6, sz * 0.4), c1, mat(m)), bodyCF * CFrame.new(0, sy * 0.45, 0), "Hump")
	end
	if has("Shell") then
		local sc = c2
		add(rig, g, newPart("Ball", Vector3.new(sx * 1.25, sy * 1.0, sz * 1.15), sc), bodyCF * CFrame.new(0, sy * 0.25, 0), "Shell")
		for i = -1, 1 do
			add(rig, g, newPart("Ball", Vector3.new(sx * 0.35, sy * 0.15, sz * 0.3), darker(sc, 0.2)), bodyCF * CFrame.new(i * sx * 0.3, sy * 0.72, 0), "ShellPlate")
		end
	end
	if has("Wool") or has("Fur") then
		local wc = has("Fur") and darker(c1, 0.1) or c1
		for i = 0, 7 do
			local a = i / 8 * math.pi * 2
			add(rig, g, newPart("Ball", Vector3.new(sx * 0.55, sy * 0.55, sz * 0.4), wc, mat(m)), bodyCF * CFrame.new(math.cos(a) * sx * 0.32, sy * 0.22 + math.sin(a) * sy * 0.1, math.sin(a) * sz * 0.3), "Wool")
		end
	end
	if has("Spikes") then
		for i = -2, 2 do
			add(rig, g, newPart("Wedge", Vector3.new(sx * 0.1, sy * 0.35, sz * 0.18), c3), bodyCF * CFrame.new(0, sy * 0.55, i * sz * 0.18) * CFrame.Angles(0, math.pi, 0), "Spike")
		end
	end
	if has("Crystals") then
		for i = 0, 4 do
			local a = i / 5 * math.pi * 2
			add(rig, g, newPart("Wedge", Vector3.new(sx * 0.12, sy * 0.5, sz * 0.15), c2, Enum.Material.Glass, 0.2), bodyCF * CFrame.new(math.cos(a) * sx * 0.3, sy * 0.45, math.sin(a) * sz * 0.3) * CFrame.Angles(0, -a, 0.3), "Crystal")
		end
	end
	if has("Cracks") or has("Circuits") then
		local cc = has("Circuits") and (m.C3 or c2) or c2
		for i = 0, 6 do
			local a = -1.25 + (i % 4) * 0.83 -- around the top and sides (0 = top)
			local zz = (i - 3) * sz * 0.12
			local yaw = (i % 2 == 0) and 0.5 or -0.5
			add(rig, g, newPart("Ball", Vector3.new(sx * 0.07, sy * 0.06, sz * 0.3), cc, Enum.Material.Neon), bodyCF * CFrame.new(math.sin(a) * sx * 0.47, math.cos(a) * sy * 0.47, zz) * CFrame.Angles(0, 0, -a) * CFrame.Angles(0, yaw, 0), "Crack")
		end
	end
	if has("Stars") then
		for i = 0, 4 do
			local a = i * 1.3
			add(rig, g, newPart("Ball", Vector3.new(sx * 0.1, sx * 0.1, sx * 0.1), Color3.fromRGB(255, 245, 170), Enum.Material.Neon), bodyCF * CFrame.new(math.cos(a) * sx * 0.5, math.sin(a) * sy * 0.45, (i - 2) * sz * 0.15), "Star")
		end
	end
	if has("Rings") then
		add(rig, g, newPart("Cyl", Vector3.new(sy * 0.05, sx * 2.0, sx * 2.0), Color3.fromRGB(230, 200, 140), nil, 0.2), bodyCF * CFrame.Angles(0.25, 0, 0) * VERT, "Ring")
	end
	if has("Cape") then
		add(rig, g, newPart("Wedge", Vector3.new(sx * 1.1, sy * 1.2, sz * 0.12), Color3.fromRGB(200, 30, 50)), bodyCF * CFrame.new(0, -sy * 0.05, sz * 0.5) * CFrame.Angles(0.1, 0, 0), "Cape")
	end
	if has("Collar") then
		add(rig, g, newPart("Cyl", Vector3.new(sy * 0.12, sx * 0.75, sx * 0.75), Color3.fromRGB(255, 200, 50), Enum.Material.Foil), bodyCF * CFrame.new(0, sy * 0.25, -sz * 0.42) * CFrame.Angles(0.5, 0, 0) * VERT, "Collar")
	end
	if has("Jetpack") then
		for _, side in ipairs({ -1, 1 }) do
			local jp = add(rig, g, newPart("Cyl", Vector3.new(sy * 0.6, sx * 0.25, sx * 0.25), Color3.fromRGB(200, 200, 210), Enum.Material.Metal), bodyCF * CFrame.new(side * sx * 0.2, sy * 0.3, sz * 0.45) * VERT, "Jetpack")
			jp:SetAttribute("Fx", "Fire")
		end
	end
	if has("UFO") then
		add(rig, g, newPart("Cyl", Vector3.new(sy * 0.15, sx * 2.2, sx * 2.2), Color3.fromRGB(180, 185, 200), Enum.Material.Metal), bodyCF * CFrame.new(0, -sy * 0.55, 0) * VERT, "Saucer")
		add(rig, g, newPart("Cyl", Vector3.new(sy * 0.05, sx * 2.3, sx * 2.3), Color3.fromRGB(120, 255, 200), Enum.Material.Neon), bodyCF * CFrame.new(0, -sy * 0.55, 0) * VERT, "SaucerRing")
	end
	if has("Glitch") then
		local rng = Random.new(77)
		for _ = 1, 6 do
			add(rig, g, newPart("Block", Vector3.new(sx * 0.25, sx * 0.25, sx * 0.25), rng:NextNumber() > 0.5 and c1 or c2, Enum.Material.Neon), bodyCF * CFrame.new(rng:NextNumber(-0.7, 0.7) * sx, rng:NextNumber(-0.4, 0.8) * sy, rng:NextNumber(-0.6, 0.6) * sz), "Glitch")
		end
	end
end

local function wings(rig, bodyCF: CFrame, size: Vector3, m, kind: string)
	local x = m.X or {}
	local bat = table.find(x, "BatWings") ~= nil or kind == "Dragon"
	local extra = table.find(x, "ExtraWings") ~= nil
	local wc = bat and darker(m.C2, 0.1) or m.C2:Lerp(WHITE, 0.4)
	local span = size.X * (kind == "Dragon" and 1.6 or 1.1)
	local sets = extra and 2 or 1
	-- feathered wings: folded along the body for birds (Animator flaps them open),
	-- raised up and out for winged quadrupeds / bipeds (pegasus, griffin, angel)
	local folded = kind == "Bird"
	local spread = folded and 0 or 0.45
	local wingMain, wingTip
	if folded then
		wingMain = (m.Mat == "Neon" or m.Mat == "Glass") and m.C1 or darker(m.C1, 0.1)
		wingTip = m.C3 or m.C2
	else
		wingMain = m.C2:Lerp(WHITE, 0.5)
		wingTip = WHITE:Lerp(m.C2, 0.2)
	end
	for set = 1, sets do
		for _, side in ipairs({ -1, 1 }) do
			local name = side < 0 and "WingL" or "WingR"
			if set == 2 then
				name ..= "2"
			end
			local pivot = bodyCF * CFrame.new(side * size.X * 0.38, size.Y * 0.25, -size.Z * 0.05 + (set - 1) * size.Z * 0.28)
			if not bat then
				local py = folded and size.Y * 0.22 or size.Y * 0.32
				local pz = -size.Z * 0.1 + (set - 1) * size.Z * 0.25
				if kind == "Biped" then
					-- angel wings grow from the upper back, behind the shoulders
					py, pz = size.Y * 0.28, size.Z * 0.3 + (set - 1) * size.Z * 0.1
				end
				pivot = bodyCF * CFrame.new(side * size.X * (kind == "Biped" and 0.22 or 0.36), py, pz) * CFrame.Angles(0, 0, side * (spread + (set - 1) * 0.35))
			end
			group(rig, name, "Body", pivot)
			if bat then
				-- leathery wing: arm bone along the leading edge, membrane behind it, two finger bones
				local wf = pivot * CFrame.Angles(0, 0, side * 0.35)
				local bone = darker(m.C1, 0.2)
				local bw = math.max(size.Z * 0.07, 0.05)
				add(rig, name, newPart("Cyl", Vector3.new(span, bw, bw), bone), wf * CFrame.new(side * span * 0.5, 0, 0), "WingBone")
				add(rig, name, newPart("Ball", Vector3.new(span * 0.98, math.max(span * 0.035, 0.05), span * 0.62), wc, nil, 0.05), wf * CFrame.new(side * span * 0.5, -bw * 0.3, span * 0.27), "Wing")
				local wrist = Vector3.new(side * span * 0.62, 0, 0)
				for _, tip in ipairs({ Vector3.new(side * span * 0.25, 0, span * 0.52), Vector3.new(side * span * 0.9, 0, span * 0.42) }) do
					local a, b = (wf * CFrame.new(wrist)).Position, (wf * CFrame.new(tip)).Position
					add(rig, name, newPart("Cyl", Vector3.new((b - a).Magnitude, bw * 0.6, bw * 0.6), bone), CFrame.lookAt(a:Lerp(b, 0.5), b) * CFrame.Angles(0, math.pi / 2, 0), "WingBone")
				end
				add(rig, name, newPart("Wedge", Vector3.new(bw * 0.8, bw * 2.4, bw * 2), bone), wf * CFrame.new(side * span, bw, 0), "WingClaw")
			else
				local wl = size.Z * (folded and 0.9 or 1.05)
				local wh = size.Y * (folded and 0.62 or 0.85)
				local th = math.max(size.X * 0.1, 0.06)
				local wcf
				if folded then
					wcf = pivot * CFrame.new(side * size.X * 0.1, -wh * 0.4, wl * 0.15) * CFrame.Angles(-0.35, 0, 0)
				else
					-- raised and swept back over the body (pegasus / griffin / angel wings)
					wcf = pivot * CFrame.new(side * size.X * 0.12, wh * 0.3, wl * 0.24) * CFrame.Angles(kind == "Biped" and -1.0 or -0.6, 0, 0)
				end
				add(rig, name, newPart("Ball", Vector3.new(th, wh, wl), wingMain, mat(m)), wcf, "Wing")
				add(rig, name, newPart("Ball", Vector3.new(th * 0.9, wh * 0.55, wl * 0.72), wingTip, mat(m)), wcf * CFrame.new(side * th * 0.2, -wh * 0.26, wl * 0.2), "Feathers")
			end
		end
	end
end

------------------------------------------------------------------------------------------
-- Creature body plans
------------------------------------------------------------------------------------------
local function buildQuad(rig, m, u, dragon)
	local legLen = u * 0.55 * (m.Legs or (dragon and 0.85 or 1))
	local bl, bw, bh = u * (dragon and 1.8 or 1.5), u * 0.85, u * 0.8
	local bodyY = legLen + bh * 0.42
	local bodyCF = CFrame.new(0, bodyY, 0)
	local mm = mat(m)
	group(rig, "Body", "Root", bodyCF)
	add(rig, "Body", newPart("Ball", Vector3.new(bw, bh, bl), m.C1, mm), bodyCF, "Torso")
	add(rig, "Body", newPart("Ball", Vector3.new(bw * 0.8, bh * 0.6, bl * 0.75), m.C2, mm), bodyCF * CFrame.new(0, -bh * 0.18, -bl * 0.03), "Belly")
	-- legs (pivot at hip, attached to root so feet stay planted)
	local legColor = (m.X and table.find(m.X, "Patches")) and m.C2 or m.C1
	for _, leg in ipairs({ { "LegFL", -1, -1 }, { "LegFR", 1, -1 }, { "LegBL", -1, 1 }, { "LegBR", 1, 1 } }) do
		local hip = CFrame.new(leg[2] * bw * 0.3, legLen, leg[3] * bl * 0.3)
		group(rig, leg[1], "Root", hip)
		local r = u * 0.2 * (dragon and 1.3 or 1)
		add(rig, leg[1], newPart("Cyl", Vector3.new(legLen + r * 0.6, r, r), legColor, mm), hip * CFrame.new(0, -legLen * 0.5, 0) * VERT, "Leg")
		add(rig, leg[1], newPart("Ball", Vector3.new(r * 1.25, r * 0.7, r * 1.45), darker(legColor, 0.25), mm), hip * CFrame.new(0, -legLen + r * 0.3, -r * 0.15), "Foot")
	end
	-- neck + head
	local neck = m.Neck or (dragon and 0.5 or 0)
	local hs = u * (dragon and 0.62 or 0.64)
	local neckBase = bodyCF * CFrame.new(0, bh * 0.2, -bl * 0.4)
	local headCF = neckBase * CFrame.new(0, hs * 0.35 + neck * u * 0.55, -hs * 0.25 - neck * u * 0.1)
	group(rig, "Head", "Body", neckBase)
	if neck > 0.25 then
		local len = (headCF.Position - neckBase.Position).Magnitude
		local mid = neckBase:Lerp(headCF, 0.5)
		add(rig, "Head", newPart("Cyl", Vector3.new(len, hs * 0.42, hs * 0.42), m.C1, mm), CFrame.lookAt(mid.Position, headCF.Position) * CFrame.Angles(0, math.pi / 2, 0), "Neck")
	end
	if m.X and table.find(m.X, "Headless") then
		-- no head: a ghostly flame burns above the neck
		local flame = add(rig, "Head", newPart("Ball", Vector3.new(hs * 0.7, hs * 0.9, hs * 0.7), m.C2, Enum.Material.Neon, 0.15), headCF * CFrame.new(0, -hs * 0.1, 0), "HeadFlame")
		flame:SetAttribute("Fx", "Fire")
		add(rig, "Head", newPart("Ball", Vector3.new(hs * 0.4, hs * 0.55, hs * 0.4), Color3.fromRGB(255, 240, 150), Enum.Material.Neon), headCF * CFrame.new(0, -hs * 0.05, 0), "HeadFlame")
	else
		add(rig, "Head", newPart("Ball", Vector3.new(hs, hs * 0.92, hs * 0.95), m.C1, mm), headCF, "HeadMain")
		snout(rig, "Head", headCF, hs, m)
		eyes(rig, "Head", headCF, hs, m)
		ears(rig, "Head", headCF, hs, m)
		horns(rig, "Head", headCF, hs, m)
	end
	if m.Beak then
		beak(rig, "Head", headCF * CFrame.new(0, -hs * 0.08, -hs * 0.42), hs, m.Beak, 1.1)
	end
	if dragon then
		for _, side in ipairs({ -1, 1 }) do
			add(rig, "Head", newPart("Wedge", Vector3.new(hs * 0.12, hs * 0.55, hs * 0.2), m.C3 or m.C2), headCF * CFrame.new(side * hs * 0.25, hs * 0.5, hs * 0.2) * CFrame.Angles(-0.8, 0, side * -0.2), "Horn")
		end
		add(rig, "Head", newPart("Ball", Vector3.new(hs * 0.55, hs * 0.4, hs * 0.75), m.C1, mm), headCF * CFrame.new(0, -hs * 0.12, -hs * 0.55), "Jaw")
	end
	headFeatures(rig, "Head", headCF, hs, m)
	bodyFeatures(rig, "Body", bodyCF, Vector3.new(bw, bh, bl), m)
	local x = m.X or {}
	if dragon or table.find(x, "Wings") or table.find(x, "BatWings") then
		wings(rig, bodyCF, Vector3.new(bw, bh, bl), m, dragon and "Dragon" or "Quad")
	end
	if dragon then
		m = table.clone(m)
		m.Tail = m.Tail or "Long"
		if not table.find(x, "Spikes") then
			for i = -1, 1 do
				add(rig, "Body", newPart("Wedge", Vector3.new(bw * 0.1, bh * 0.3, bl * 0.16), m.C2), bodyCF * CFrame.new(0, bh * 0.5, i * bl * 0.2) * CFrame.Angles(0, math.pi, 0), "Spike")
			end
		end
	end
	tail(rig, bodyCF * CFrame.new(0, bh * 0.1, bl * 0.48), u * (dragon and 1.4 or 1), m)
	rig.Ref = { BodyCF = bodyCF, HeadCF = headCF, HeadSize = hs, Height = headCF.Position.Y + hs * 0.6 }
end

local function buildBiped(rig, m, u)
	local legLen = u * 0.38
	local bw, bh, bd = u * 0.9, u * 1.0, u * 0.75
	local bodyY = legLen + bh * 0.48
	local bodyCF = CFrame.new(0, bodyY, 0)
	local mm = mat(m)
	group(rig, "Body", "Root", bodyCF)
	add(rig, "Body", newPart("Ball", Vector3.new(bw, bh, bd), m.C1, mm), bodyCF, "Torso")
	add(rig, "Body", newPart("Ball", Vector3.new(bw * 0.7, bh * 0.7, bd * 0.4), m.C2, mm), bodyCF * CFrame.new(0, -bh * 0.05, -bd * 0.32), "Belly")
	for _, leg in ipairs({ { "LegL", -1 }, { "LegR", 1 } }) do
		local hip = CFrame.new(leg[2] * bw * 0.24, legLen, 0)
		group(rig, leg[1], "Root", hip)
		local r = u * 0.26
		add(rig, leg[1], newPart("Cyl", Vector3.new(legLen + r * 0.4, r, r), darker(m.C1, 0.1), mm), hip * CFrame.new(0, -legLen * 0.5, 0) * VERT, "Leg")
		add(rig, leg[1], newPart("Ball", Vector3.new(r * 1.2, r * 0.6, r * 1.5), darker(m.C1, 0.3), mm), hip * CFrame.new(0, -legLen + r * 0.25, -r * 0.2), "Foot")
	end
	for _, arm in ipairs({ { "ArmL", -1 }, { "ArmR", 1 } }) do
		local shoulder = bodyCF * CFrame.new(arm[2] * bw * 0.48, bh * 0.25, 0)
		group(rig, arm[1], "Body", shoulder)
		local r = u * 0.2
		add(rig, arm[1], newPart("Cyl", Vector3.new(u * 0.62, r, r), m.C1, mm), shoulder * CFrame.new(arm[2] * r * 0.2, -u * 0.28, 0) * CFrame.Angles(0, 0, arm[2] * 0.15) * VERT, "Arm")
		add(rig, arm[1], newPart("Ball", Vector3.new(r * 1.3, r * 1.3, r * 1.3), darker(m.C1, 0.2), mm), shoulder * CFrame.new(arm[2] * r * 0.4, -u * 0.6, 0), "Hand")
	end
	local hs = u * 0.72
	local neckBase = bodyCF * CFrame.new(0, bh * 0.45, 0)
	local headCF = neckBase * CFrame.new(0, hs * 0.4, 0)
	group(rig, "Head", "Body", neckBase)
	add(rig, "Head", newPart("Ball", Vector3.new(hs, hs * 0.95, hs * 0.9), m.C1, mm), headCF, "HeadMain")
	if m.Beak then
		beak(rig, "Head", headCF * CFrame.new(0, -hs * 0.1, -hs * 0.4), hs, m.Beak, 1)
	else
		add(rig, "Head", newPart("Ball", Vector3.new(hs * 0.55, hs * 0.38, hs * 0.3), m.C2, mm), headCF * CFrame.new(0, -hs * 0.15, -hs * 0.38), "Muzzle")
		add(rig, "Head", newPart("Ball", Vector3.new(hs * 0.15, hs * 0.1, hs * 0.08), BLACK), headCF * CFrame.new(0, -hs * 0.08, -hs * 0.53), "Nose")
	end
	eyes(rig, "Head", headCF, hs, m)
	ears(rig, "Head", headCF, hs, m)
	headFeatures(rig, "Head", headCF, hs, m)
	local x = m.X or {}
	if table.find(x, "Horns") then
		for _, side in ipairs({ -1, 1 }) do
			add(rig, "Head", newPart("Wedge", Vector3.new(hs * 0.12, hs * 0.4, hs * 0.18), m.C2), headCF * CFrame.new(side * hs * 0.3, hs * 0.5, 0) * CFrame.Angles(0, 0, side * -0.4), "Horn")
		end
	end
	bodyFeatures(rig, "Body", bodyCF, Vector3.new(bw, bh, bd), m)
	if table.find(x, "Wings") then
		wings(rig, bodyCF, Vector3.new(bw, bh, bd), m, "Biped")
	end
	tail(rig, bodyCF * CFrame.new(0, -bh * 0.3, bd * 0.45), u, m)
	rig.Ref = { BodyCF = bodyCF, HeadCF = headCF, HeadSize = hs, Height = headCF.Position.Y + hs * 0.6 }
end

local function buildBird(rig, m, u)
	local legLen = u * 0.32 * (m.Legs or 1)
	local bw, bh, bl = u * 0.75, u * 0.8, u * 1.0
	local bodyY = legLen + bh * 0.45
	local bodyCF = CFrame.new(0, bodyY, 0) * CFrame.Angles(-0.15, 0, 0)
	local mm = mat(m)
	group(rig, "Body", "Root", bodyCF)
	add(rig, "Body", newPart("Ball", Vector3.new(bw, bh, bl), m.C1, mm), bodyCF, "Torso")
	add(rig, "Body", newPart("Ball", Vector3.new(bw * 0.75, bh * 0.7, bl * 0.6), m.C2, mm), bodyCF * CFrame.new(0, -bh * 0.08, -bl * 0.2), "Belly")
	for _, leg in ipairs({ { "LegL", -1 }, { "LegR", 1 } }) do
		local hip = CFrame.new(leg[2] * bw * 0.18, legLen, 0)
		group(rig, leg[1], "Root", hip)
		local lc = m.Beak or Color3.fromRGB(255, 170, 60)
		add(rig, leg[1], newPart("Cyl", Vector3.new(legLen, u * 0.06, u * 0.06), lc), hip * CFrame.new(0, -legLen * 0.5, 0) * VERT, "Leg")
		add(rig, leg[1], newPart("Wedge", Vector3.new(u * 0.2, u * 0.05, u * 0.22), lc), hip * CFrame.new(0, -legLen + u * 0.02, -u * 0.06) * CFrame.Angles(0, math.pi, 0), "Foot")
	end
	local neck = m.Neck or 0
	local hs = u * 0.55
	local neckBase = bodyCF * CFrame.new(0, bh * 0.3, -bl * 0.35)
	local headCF = CFrame.new((neckBase * CFrame.new(0, hs * 0.4 + neck * u * 0.7, -hs * 0.1)).Position)
	group(rig, "Head", "Body", neckBase)
	if neck > 0.3 then
		local len = (headCF.Position - neckBase.Position).Magnitude
		add(rig, "Head", newPart("Cyl", Vector3.new(len, hs * 0.3, hs * 0.3), m.C1, mm), CFrame.lookAt(neckBase:Lerp(headCF, 0.5).Position, headCF.Position) * CFrame.Angles(0, math.pi / 2, 0), "Neck")
	end
	add(rig, "Head", newPart("Ball", Vector3.new(hs, hs, hs), m.C1, mm), headCF, "HeadMain")
	local x = m.X or {}
	local beakScale = table.find(x, "BigBeak") and 2.2 or 1
	beak(rig, "Head", headCF * CFrame.new(0, -hs * 0.06, -hs * 0.4), hs, m.Beak or Color3.fromRGB(255, 180, 50), beakScale)
	eyes(rig, "Head", headCF, hs, m)
	ears(rig, "Head", headCF, hs, m)
	headFeatures(rig, "Head", headCF, hs, m)
	wings(rig, bodyCF, Vector3.new(bw, bh, bl), m, "Bird")
	group(rig, "Tail", "Body", bodyCF * CFrame.new(0, 0, bl * 0.45))
	if table.find(x, "FlameTail") then
		local tip = add(rig, "Tail", newPart("Ball", Vector3.new(bw * 0.5, bh * 0.2, bl * 0.9), m.C2, Enum.Material.Neon), bodyCF * CFrame.new(0, bh * 0.05, bl * 0.8) * CFrame.Angles(0.3, 0, 0), "TailFeathers")
		tip:SetAttribute("Fx", "Fire")
	else
		for i = -1, 1 do
			add(rig, "Tail", newPart("Wedge", Vector3.new(bw * 0.2, bh * 0.08, bl * 0.5), i == 0 and (m.C3 or m.C2) or m.C1), bodyCF * CFrame.new(i * bw * 0.15, bh * 0.05, bl * 0.65) * CFrame.Angles(0.35, i * 0.3, 0), "TailFeathers")
		end
	end
	bodyFeatures(rig, "Body", bodyCF, Vector3.new(bw, bh, bl), m)
	rig.Ref = { BodyCF = bodyCF, HeadCF = headCF, HeadSize = hs, Height = headCF.Position.Y + hs * 0.6 }
end

local function buildFish(rig, m, u)
	local x = m.X or {}
	local whale = table.find(x, "Whale") ~= nil
	local ray = table.find(x, "Ray") ~= nil
	local seahorse = table.find(x, "Seahorse") ~= nil
	local mm = mat(m)
	local bw, bh, bl = u * 0.85, u * 0.8, u * 1.7
	if whale then
		bw, bh, bl = u * 1.3, u * 1.15, u * 2.4
	elseif ray then
		bw, bh, bl = u * 2.2, u * 0.25, u * 1.3
	elseif seahorse then
		bw, bh, bl = u * 0.6, u * 1.3, u * 0.6
	end
	local float = u * 0.9 + bh * 0.5
	local bodyCF = CFrame.new(0, float, 0)
	group(rig, "Body", "Root", bodyCF)
	add(rig, "Body", newPart("Ball", Vector3.new(bw, bh, bl), m.C1, mm), bodyCF, "Torso")
	add(rig, "Body", newPart("Ball", Vector3.new(bw * 0.85, bh * 0.55, bl * 0.85), m.C2, mm), bodyCF * CFrame.new(0, -bh * 0.22, 0), "Belly")
	local headCF = bodyCF * CFrame.new(0, bh * 0.1, -bl * 0.32)
	local hs = math.min(bw, bh) * 0.9
	if ray then
		hs = u * 0.42
		headCF = bodyCF * CFrame.new(0, bh * 0.25, -bl * 0.36)
		for _, side in ipairs({ -1, 1 }) do
			add(rig, "Body", newPart("Ball", Vector3.new(bw * 0.5, bh * 0.5, bl * 0.5), m.C1, mm), bodyCF * CFrame.new(side * bw * 0.4, bh * 0.08, bl * 0.12) * CFrame.Angles(0, side * 0.35, side * 0.22), "WingTip")
			add(rig, "Body", newPart("Ball", Vector3.new(u * 0.12, u * 0.1, u * 0.38), darker(m.C1, 0.15), mm), bodyCF * CFrame.new(side * bw * 0.13, 0, -bl * 0.5) * CFrame.Angles(0, side * 0.2, 0), "Fin")
		end
	end
	if seahorse then
		headCF = bodyCF * CFrame.new(0, bh * 0.5, -bl * 0.25)
		add(rig, "Body", newPart("Ball", Vector3.new(hs * 0.8, hs * 0.8, hs * 1.2), m.C1, mm), headCF * CFrame.Angles(0.5, 0, 0), "HeadMain")
		add(rig, "Body", newPart("Cyl", Vector3.new(hs * 0.6, hs * 0.25, hs * 0.25), m.C2), headCF * CFrame.new(0, -hs * 0.1, -hs * 0.6) * CFrame.Angles(0, math.pi / 2, 0), "Snout")
	end
	eyes(rig, "Body", headCF * CFrame.new(0, 0, -hs * 0.05), hs * (ray and 0.6 or 1), m, whale and 0.7 or 1)
	headFeatures(rig, "Body", headCF, hs, m)
	-- tail fin
	group(rig, "Tail", "Body", bodyCF * CFrame.new(0, 0, bl * 0.45))
	if seahorse then
		local cf = bodyCF * CFrame.new(0, -bh * 0.45, 0)
		for i = 1, 5 do
			cf = cf * CFrame.Angles(0.5, 0, 0) * CFrame.new(0, -u * 0.1, u * 0.05)
			add(rig, "Tail", newPart("Ball", Vector3.new(u * 0.2, u * 0.2, u * 0.2), m.C1, mm), cf, "TailSeg")
		end
	elseif ray then
		add(rig, "Tail", newPart("Cyl", Vector3.new(bl * 0.9, u * 0.06, u * 0.06), m.C1), bodyCF * CFrame.new(0, 0, bl * 0.9) * CFrame.Angles(0, math.pi / 2, 0), "TailFin")
	else
		local fs = whale and 1.6 or 1
		for _, side in ipairs({ -1, 1 }) do
			add(rig, "Tail", newPart("Wedge", Vector3.new(u * 0.08, u * 0.45 * fs, u * 0.5 * fs), m.C1, mm), bodyCF * CFrame.new(0, side * u * 0.18 * fs, bl * 0.58) * CFrame.Angles(side * 0.6, 0, 0), "TailFin")
		end
	end
	if table.find(x, "DorsalFin") then
		add(rig, "Body", newPart("Wedge", Vector3.new(u * 0.08, bh * 0.55, bl * 0.3), m.C1, mm), bodyCF * CFrame.new(0, bh * 0.6, bl * 0.05), "Dorsal")
	end
	if not ray and not seahorse then
		for _, side in ipairs({ -1, 1 }) do
			local fl = table.find(x, "Flippers") and 1.6 or 1
			add(rig, "Body", newPart("Ball", Vector3.new(u * 0.45 * fl, u * 0.06, u * 0.25 * fl), darker(m.C1, 0.15)), bodyCF * CFrame.new(side * bw * 0.5, -bh * 0.2, -bl * 0.1) * CFrame.Angles(0, side * 0.4, side * -0.4), "SideFin")
		end
	end
	if table.find(x, "Teeth") then
		for i = -2, 2 do
			add(rig, "Body", newPart("Wedge", Vector3.new(u * 0.06, u * 0.1, u * 0.06), WHITE), headCF * CFrame.new(i * hs * 0.1, -hs * 0.25, -hs * 0.45) * CFrame.Angles(math.pi, 0, 0), "Tooth")
		end
	end
	if table.find(x, "Tusks") then
		for _, side in ipairs({ -1, 1 }) do
			add(rig, "Body", newPart("Cyl", Vector3.new(u * 0.55, u * 0.08, u * 0.08), Color3.fromRGB(250, 245, 230)), headCF * CFrame.new(side * hs * 0.18, -hs * 0.45, -hs * 0.3) * VERT, "Tusk")
		end
	end
	bodyFeatures(rig, "Body", bodyCF, Vector3.new(bw, bh, bl), m)
	rig.Ref = { BodyCF = bodyCF, HeadCF = headCF, HeadSize = hs, Height = float + bh * 0.7 }
end

local function buildSerpent(rig, m, u)
	local mm = mat(m)
	local segs = 7
	local headY = u * 0.45
	local pos = 0
	for i = 1, segs do
		local r = u * (0.42 - i * 0.035)
		local cf = CFrame.new(0, r, pos)
		local name = "Seg" .. i
		group(rig, name, "Root", cf)
		add(rig, name, newPart("Ball", Vector3.new(r * 2, r * 2, r * 2.4), i % 2 == 0 and m.C1 or darker(m.C1, 0.08), mm), cf, "Segment")
		add(rig, name, newPart("Ball", Vector3.new(r * 1.6, r * 0.9, r * 2.2), m.C2, mm), cf * CFrame.new(0, -r * 0.45, 0), "Belly")
		pos += r * 1.7
	end
	local hs = u * 0.7
	local headCF = CFrame.new(0, headY + u * 0.25, -u * 0.55)
	group(rig, "Head", "Root", CFrame.new(0, headY, -u * 0.3))
	add(rig, "Head", newPart("Ball", Vector3.new(hs, hs * 0.7, hs * 1.1), m.C1, mm), headCF, "HeadMain")
	add(rig, "Head", newPart("Block", Vector3.new(hs * 0.05, hs * 0.05, hs * 0.35), Color3.fromRGB(255, 60, 90)), headCF * CFrame.new(0, -hs * 0.15, -hs * 0.65), "Tongue")
	eyes(rig, "Head", headCF, hs, m)
	headFeatures(rig, "Head", headCF, hs, m)
	bodyFeatures(rig, "Seg2", CFrame.new(0, u * 0.35, u * 0.6), Vector3.new(u * 0.7, u * 0.7, u * 0.8), m)
	rig.Ref = { BodyCF = CFrame.new(0, u * 0.4, u * 0.5), HeadCF = headCF, HeadSize = hs, Height = headCF.Position.Y + hs * 0.6 }
end

local function buildBlob(rig, m, u)
	local mm = mat(m)
	local x = m.X or {}
	local bw, bh, bd = u * 1.3, u * 1.15, u * 1.2
	local bodyCF = CFrame.new(0, bh * 0.55, 0)
	group(rig, "Body", "Root", bodyCF)
	if table.find(x, "Star") then
		add(rig, "Body", newPart("Ball", Vector3.new(bw * 0.7, bh * 0.7, bd * 0.4), m.C1, mm), bodyCF, "Torso")
		for i = 0, 4 do
			local a = i / 5 * math.pi * 2
			add(rig, "Body", newPart("Wedge", Vector3.new(bd * 0.25, bw * 0.45, bh * 0.35), m.C1, mm), bodyCF * CFrame.Angles(0, 0, a) * CFrame.new(0, bh * 0.5, 0) * CFrame.Angles(0, math.pi / 2, 0), "Arm")
		end
	else
		add(rig, "Body", newPart("Ball", Vector3.new(bw, bh, bd), m.C1, mm, mm == Enum.Material.Glass and 0.15 or 0), bodyCF, "Torso")
		add(rig, "Body", newPart("Ball", Vector3.new(bw * 0.7, bh * 0.5, bd * 0.3), m.C2, mm), bodyCF * CFrame.new(0, -bh * 0.15, -bd * 0.38), "Belly")
	end
	local headCF = bodyCF * CFrame.new(0, bh * 0.15, -bd * 0.1)
	eyes(rig, "Body", headCF, bw * 0.9, m)
	headFeatures(rig, "Body", bodyCF * CFrame.new(0, bh * 0.1, 0), bw * 0.8, m)
	if table.find(x, "Tentacles") then
		for i = 0, 5 do
			local a = i / 6 * math.pi * 2
			local name = "Tent" .. i
			local pivot = bodyCF * CFrame.new(math.cos(a) * bw * 0.35, -bh * 0.35, math.sin(a) * bd * 0.35)
			group(rig, name, "Body", pivot)
			add(rig, name, newPart("Cyl", Vector3.new(u * 0.8, u * 0.18, u * 0.18), m.C2:Lerp(m.C1, 0.5), mm), pivot * CFrame.Angles(0, -a, 0) * CFrame.new(u * 0.35, -u * 0.1, 0) * CFrame.Angles(0, 0, -0.5), "Tentacle")
		end
	end
	bodyFeatures(rig, "Body", bodyCF, Vector3.new(bw, bh, bd), m)
	rig.Ref = { BodyCF = bodyCF, HeadCF = headCF, HeadSize = bw * 0.8, Height = bh * 1.15 }
end

local function buildBug(rig, m, u)
	local mm = mat(m)
	local x = m.X or {}
	local bw, bh, bl = u * 1.0, u * 0.45, u * 1.15
	local bodyCF = CFrame.new(0, u * 0.38, 0)
	group(rig, "Body", "Root", bodyCF)
	add(rig, "Body", newPart("Ball", Vector3.new(bw, bh, bl), m.C1, mm), bodyCF, "Torso")
	add(rig, "Body", newPart("Ball", Vector3.new(bw * 0.86, bh * 0.62, bl * 0.84), m.C2, mm), bodyCF * CFrame.new(0, bh * 0.22, 0.02 * bl), "Back")
	local hs = u * 0.45
	local headCF = bodyCF * CFrame.new(0, bh * 0.1, -bl * 0.5)
	group(rig, "Head", "Body", headCF)
	add(rig, "Head", newPart("Ball", Vector3.new(hs * 1.2, hs * 0.8, hs), m.C1, mm), headCF, "HeadMain")
	eyes(rig, "Head", headCF * CFrame.new(0, hs * 0.2, 0), hs, m)
	headFeatures(rig, "Head", headCF, hs, m)
	if table.find(x, "Horns") then
		add(rig, "Head", newPart("Wedge", Vector3.new(hs * 0.15, hs * 0.6, hs * 0.3), m.C2, mm), headCF * CFrame.new(0, hs * 0.4, -hs * 0.3), "Horn")
	end
	for _, side in ipairs({ -1, 1 }) do
		for i = -1, 1 do
			local name = (side < 0 and "LegL" or "LegR") .. (i + 2)
			local hip = bodyCF * CFrame.new(side * bw * 0.4, -bh * 0.1, i * bl * 0.28)
			group(rig, name, "Body", hip)
			add(rig, name, newPart("Cyl", Vector3.new(u * 0.55, u * 0.07, u * 0.07), darker(m.C1, 0.2), mm), hip * CFrame.Angles(0, 0, side * -0.7) * CFrame.new(side * u * 0.22, 0, 0), "Leg")
		end
		if table.find(x, "Claws") then
			local name = side < 0 and "ArmL" or "ArmR"
			local pivot = bodyCF * CFrame.new(side * bw * 0.36, -bh * 0.05, -bl * 0.36)
			group(rig, name, "Body", pivot)
			local clawPos = (pivot * CFrame.new(side * u * 0.2, u * 0.06, -u * 0.4)).Position
			local dir = (clawPos - pivot.Position).Unit
			add(rig, name, newPart("Cyl", Vector3.new((clawPos - pivot.Position).Magnitude, u * 0.11, u * 0.11), m.C1, mm), CFrame.lookAt(pivot.Position:Lerp(clawPos, 0.5), clawPos) * CFrame.Angles(0, math.pi / 2, 0), "ClawArm")
			local ccf = CFrame.lookAt(clawPos, clawPos + dir)
			add(rig, name, newPart("Ball", Vector3.new(u * 0.3, u * 0.17, u * 0.42), m.C1, mm), ccf * CFrame.new(0, -u * 0.03, -u * 0.14), "Claw")
			add(rig, name, newPart("Ball", Vector3.new(u * 0.2, u * 0.12, u * 0.32), darker(m.C1, 0.12), mm), ccf * CFrame.new(0, u * 0.09, -u * 0.16) * CFrame.Angles(0.35, 0, 0), "Claw")
		end
	end
	if table.find(x, "Stinger") then
		group(rig, "Tail", "Body", bodyCF * CFrame.new(0, 0, bl * 0.45))
		local cf = bodyCF * CFrame.new(0, 0, bl * 0.45)
		for i = 1, 5 do
			cf = cf * CFrame.Angles(0.45, 0, 0) * CFrame.new(0, u * 0.05, u * 0.15)
			add(rig, "Tail", newPart("Ball", Vector3.new(u * 0.2, u * 0.2, u * 0.22), m.C1, mm), cf, "TailSeg")
		end
		add(rig, "Tail", newPart("Wedge", Vector3.new(u * 0.08, u * 0.2, u * 0.15), darker(m.C1, 0.5)), cf * CFrame.new(0, 0, -u * 0.12) * CFrame.Angles(math.pi, 0, 0), "Stinger")
	end
	bodyFeatures(rig, "Body", bodyCF, Vector3.new(bw, bh, bl), m)
	rig.Ref = { BodyCF = bodyCF, HeadCF = headCF, HeadSize = hs, Height = u * 0.8 }
end

local BUILDERS = {
	Quad = function(rig, m, u)
		buildQuad(rig, m, u, false)
	end,
	Dragon = function(rig, m, u)
		buildQuad(rig, m, u, true)
	end,
	Biped = buildBiped,
	Bird = buildBird,
	Fish = buildFish,
	Serpent = buildSerpent,
	Blob = buildBlob,
	Bug = buildBug,
}

------------------------------------------------------------------------------------------
-- Tier & rarity styling
------------------------------------------------------------------------------------------
local TIER_STYLE = {
	[1] = { Color = Color3.fromRGB(215, 225, 240), Blend = 0.55, Reflect = 0.15, Fx = "Sparkle", FxColor = Color3.fromRGB(230, 240, 255) },
	[2] = { Color = Color3.fromRGB(255, 200, 40), Blend = 0.65, Reflect = 0.25, Fx = "Gold" },
	[3] = { Rainbow = true, Blend = 0.6, Fx = "Rainbow" },
	[4] = { Color = Color3.fromRGB(60, 40, 140), Blend = 0.6, Neon = Color3.fromRGB(120, 200, 255), Fx = "Stars" },
}

local function bodyPart(rig): BasePart?
	return rig.Model:FindFirstChild("Torso") or rig.Model:FindFirstChild("Segment")
end

-- tier: animal fusion tier (0..4) or pet tier mapped (0, 2, 3)
function ModelFactory.ApplyTier(rig, tier: number, noFx)
	local style = TIER_STYLE[tier]
	if not style then
		return
	end
	for i, p in ipairs(rig.AllParts or rig.Model:GetDescendants()) do
		if p:IsA("BasePart") and p ~= rig.Root and not p:GetAttribute("Eye") then
			if style.Rainbow then
				table.insert(rig.Rainbow, { Part = p, Offset = (i % 12) / 12, Base = p.Color })
			elseif style.Color then
				p.Color = p.Color:Lerp(style.Color, style.Blend)
				p.Reflectance = style.Reflect or 0
				if style.Neon and (i % 4 == 0) then
					p.Material = Enum.Material.Neon
					p.Color = style.Neon
				end
			end
		end
	end
	local body = bodyPart(rig)
	if body and not noFx then
		local e = Fx.Emitter(body, style.Fx, style.FxColor, rig.Unit * 0.6)
		e.Rate = 6
	end
end

function ModelFactory.ApplyRarity(rig, rarityName: string, rarityColor: Color3, noFx)
	if noFx then
		return
	end
	local body = bodyPart(rig)
	if not body then
		return
	end
	local idx = ({ Epic = 4, Legendary = 5, Mythical = 6, Divine = 7, Secret = 8, Cosmic = 9, Infinity = 10 })[rarityName] or 0
	if idx >= 4 then
		local e = Fx.Emitter(body, rarityName == "Infinity" and "Rainbow" or (rarityName == "Secret" and "Void" or "Sparkle"), rarityColor, rig.Unit * 0.7)
		e.Rate = 2 + (idx - 4) * 2
	end
	if idx >= 5 then
		local light = Instance.new("PointLight")
		light.Color = rarityColor
		light.Range = rig.Unit * 6
		light.Brightness = 1 + (idx - 5) * 0.3
		light.Parent = body
	end
	if rarityName == "Infinity" then
		for i, p in ipairs(rig.AllParts) do
			if i % 3 == 0 and p ~= rig.Root and not p:GetAttribute("Eye") then
				table.insert(rig.Rainbow, { Part = p, Offset = (i % 10) / 10, Base = p.Color })
			end
		end
	end
end

-- parts that glow on creatures with Mat = "Neon"
NEON_ACCENTS = {
	Belly = true, Feathers = true, TailFeathers = true, Crest = true, Mane = true, Stripe = true, Spot = true,
	Crack = true, Tuft = true, Horn = true, WingClaw = true, Fin = true, Dorsal = true, Wing = false,
}

-- particle tags placed by builders (flame tails, jetpacks)
local function applyTaggedFx(rig, noFx)
	if noFx then
		return
	end
	for _, p in ipairs(rig.AllParts) do
		local fx = p:GetAttribute("Fx")
		if fx then
			local e = Fx.Emitter(p, fx, nil, rig.Unit * 0.4)
			e.Rate = 10
		end
	end
	local m = rig.Def and rig.Def.M
	if m and m.X and table.find(m.X, "Rainbow") then
		for i, p in ipairs(rig.AllParts) do
			if p ~= rig.Root and not p:GetAttribute("Eye") and i % 2 == 0 then
				table.insert(rig.Rainbow, { Part = p, Offset = (i % 8) / 8, Base = p.Color })
			end
		end
	end
end

------------------------------------------------------------------------------------------
-- Public creature builders
------------------------------------------------------------------------------------------
-- opts: { Scale = number, NoFx = bool, RarityColor = Color3 }
function ModelFactory.BuildCreature(def, unitScale: number, opts)
	opts = opts or {}
	local m = def.M
	local u = 1.6 * (m.S or 1) * unitScale * (opts.Scale or 1)
	local rig = newRig(def.Id or "Creature", m.T, u)
	rig.Def = def
	local builder = BUILDERS[m.T] or BUILDERS.Quad
	builder(rig, m, u)
	finalize(rig)
	local x = m.X or {}
	if m.Mat == "Neon" then
		for _, p in ipairs(rig.AllParts) do
			if NEON_ACCENTS[p.Name] then
				p.Material = Enum.Material.Neon
			end
		end
	end
	if table.find(x, "Glow") and not opts.NoFx then
		local body = bodyPart(rig)
		if body then
			local light = Instance.new("PointLight")
			light.Color = m.C2 or m.C1
			light.Range = u * 4
			light.Brightness = 1.2
			light.Parent = body
		end
	end
	applyTaggedFx(rig, opts.NoFx)
	-- rest pose
	local Animator = require(script.Parent.Animator)
	Animator.Pose(rig, CFrame.new(), "Idle", 0)
	return rig
end

function ModelFactory.BuildAnimal(def, tier, opts)
	opts = opts or {}
	local rig = ModelFactory.BuildCreature(def, 1, opts)
	if (tier or 0) > 0 then
		ModelFactory.ApplyTier(rig, tier, opts.NoFx)
	end
	if opts.RarityColor then
		ModelFactory.ApplyRarity(rig, def.Rarity, opts.RarityColor, opts.NoFx)
	end
	rig.Model:SetAttribute("AnimalId", def.Id)
	return rig
end

-- pets are chibi versions (smaller, bigger heads come naturally from the unit scale)
function ModelFactory.BuildPet(def, tier, opts)
	opts = opts or {}
	local rig = ModelFactory.BuildCreature(def, 0.55, opts)
	local mapped = ({ [1] = 2, [2] = 3 })[tier or 0]
	if mapped then
		ModelFactory.ApplyTier(rig, mapped, opts.NoFx)
	end
	if opts.RarityColor then
		ModelFactory.ApplyRarity(rig, def.Rarity, opts.RarityColor, opts.NoFx)
	end
	rig.Model:SetAttribute("PetId", def.Id)
	return rig
end

------------------------------------------------------------------------------------------
-- Drinks
------------------------------------------------------------------------------------------
local function dpart(model, shape, size, color, material, transparency, cf, name)
	local p = newPart(shape, size, color, material, transparency)
	p.CFrame = cf
	p.Name = name or "Part"
	p.Parent = model
	return p
end

-- Builds a drink model ~1.2 studs tall (times scale). PrimaryPart "Root" at its centre.
function ModelFactory.BuildDrink(def, opts)
	opts = opts or {}
	local s = opts.Scale or 1
	local model = Instance.new("Model")
	model.Name = def.Id
	local root = dpart(model, "Block", Vector3.new(0.1, 0.1, 0.1) * s, WHITE, nil, 1, CFrame.new(), "Root")
	model.PrimaryPart = root
	local liquid, body, cap, label = def.Liquid, def.Body, def.Cap, def.Label or def.Liquid
	local glass = Enum.Material.Glass
	local kind = def.Kind
	local neonLiquid = def.Rarity == "Cosmic" or def.Rarity == "Infinity" or def.Rarity == "Divine" or def.Rarity == "Secret"
	local liqMat = neonLiquid and Enum.Material.Neon or SMOOTH
	local function P(shape, size, color, material, transparency, cf, name)
		return dpart(model, shape, size * s, color, material, transparency, CFrame.new(cf.Position * s) * cf.Rotation, name)
	end
	if kind == "Bottle" or kind == "MilkBottle" then
		local wide = kind == "MilkBottle" and 1.25 or 1
		P("Cyl", Vector3.new(0.7, 0.5 * wide, 0.5 * wide), body, glass, 0.35, CFrame.new(0, -0.2, 0) * VERT, "Body")
		P("Ball", Vector3.new(0.5 * wide, 0.36, 0.5 * wide), body, glass, 0.35, CFrame.new(0, 0.15, 0), "Shoulder")
		P("Cyl", Vector3.new(0.6, 0.44 * wide, 0.44 * wide), liquid, liqMat, 0.05, CFrame.new(0, -0.24, 0) * VERT, "Liquid")
		P("Ball", Vector3.new(0.44 * wide, 0.26, 0.44 * wide), liquid, liqMat, 0.05, CFrame.new(0, 0.06, 0), "Liquid")
		P("Cyl", Vector3.new(0.3, 0.52 * wide, 0.52 * wide), label, SMOOTH, 0, CFrame.new(0, -0.22, 0) * VERT, "Label")
		P("Cyl", Vector3.new(0.26, 0.22, 0.22), body, glass, 0.35, CFrame.new(0, 0.38, 0) * VERT, "Neck")
		P("Cyl", Vector3.new(0.12, 0.27, 0.27), cap, SMOOTH, 0, CFrame.new(0, 0.55, 0) * VERT, "Cap")
	elseif kind == "Carton" then
		P("Block", Vector3.new(0.5, 0.7, 0.5), body, SMOOTH, 0, CFrame.new(0, -0.15, 0), "Body")
		P("Block", Vector3.new(0.52, 0.25, 0.52), label, SMOOTH, 0, CFrame.new(0, -0.1, 0), "Label")
		P("Wedge", Vector3.new(0.5, 0.25, 0.25), body, SMOOTH, 0, CFrame.new(0, 0.325, -0.125), "Roof")
		P("Wedge", Vector3.new(0.5, 0.25, 0.25), body, SMOOTH, 0, CFrame.new(0, 0.325, 0.125) * CFrame.Angles(0, math.pi, 0), "Roof")
		P("Cyl", Vector3.new(0.1, 0.14, 0.14), cap, SMOOTH, 0, CFrame.new(0, 0.42, 0) * VERT, "Cap")
	elseif kind == "Can" then
		P("Cyl", Vector3.new(0.8, 0.5, 0.5), body, Enum.Material.Metal, 0, CFrame.new(0, -0.1, 0) * VERT, "Body")
		P("Cyl", Vector3.new(0.35, 0.51, 0.51), liquid, liqMat, 0, CFrame.new(0, -0.1, 0) * VERT, "Label")
		P("Cyl", Vector3.new(0.05, 0.44, 0.44), Color3.fromRGB(210, 210, 220), Enum.Material.Metal, 0, CFrame.new(0, 0.32, 0) * VERT, "Top")
		P("Block", Vector3.new(0.1, 0.03, 0.16), cap, Enum.Material.Metal, 0, CFrame.new(0, 0.35, 0.06), "Tab")
	elseif kind == "Cup" or kind == "BubbleTea" then
		local clear = kind == "BubbleTea"
		P("Cyl", Vector3.new(0.85, 0.5, 0.5), clear and WHITE or body, clear and glass or SMOOTH, clear and 0.55 or 0, CFrame.new(0, -0.1, 0) * VERT, "Body")
		P("Cyl", Vector3.new(0.7, 0.44, 0.44), liquid, liqMat, 0, CFrame.new(0, -0.15, 0) * VERT, "Liquid")
		if not clear then
			P("Cyl", Vector3.new(0.2, 0.52, 0.52), label, SMOOTH, 0, CFrame.new(0, -0.05, 0) * VERT, "Label")
		else
			for i = 0, 5 do
				local a = i / 6 * math.pi * 2
				P("Ball", Vector3.new(0.1, 0.1, 0.1), Color3.fromRGB(40, 25, 20), SMOOTH, 0, CFrame.new(math.cos(a) * 0.12, -0.45, math.sin(a) * 0.12), "Boba")
			end
		end
		P("Ball", Vector3.new(0.52, 0.18, 0.52), cap, clear and glass or SMOOTH, clear and 0.3 or 0, CFrame.new(0, 0.34, 0), "Lid")
		P("Cyl", Vector3.new(0.6, clear and 0.1 or 0.06, clear and 0.1 or 0.06), cap:Lerp(WHITE, 0.3), SMOOTH, 0, CFrame.new(0.06, 0.58, 0) * CFrame.Angles(0, 0, 0.15) * VERT, "Straw")
	elseif kind == "Mug" then
		P("Cyl", Vector3.new(0.7, 0.55, 0.55), body, Enum.Material.SmoothPlastic, 0, CFrame.new(0, -0.1, 0) * VERT, "Body")
		P("Cyl", Vector3.new(0.04, 0.47, 0.47), liquid, liqMat, 0, CFrame.new(0, 0.24, 0) * VERT, "Liquid")
		P("Block", Vector3.new(0.08, 0.35, 0.08), body, Enum.Material.SmoothPlastic, 0, CFrame.new(0.38, -0.1, 0), "Handle")
		P("Block", Vector3.new(0.15, 0.06, 0.08), body, Enum.Material.SmoothPlastic, 0, CFrame.new(0.32, 0.08, 0), "Handle")
		P("Block", Vector3.new(0.15, 0.06, 0.08), body, Enum.Material.SmoothPlastic, 0, CFrame.new(0.32, -0.28, 0), "Handle")
		P("Ball", Vector3.new(0.25, 0.12, 0.25), cap, SMOOTH, 0, CFrame.new(0, 0.3, 0), "Topping")
	elseif kind == "Glass" then
		P("Cyl", Vector3.new(0.8, 0.46, 0.46), body, glass, 0.6, CFrame.new(0, -0.1, 0) * VERT, "Body")
		P("Cyl", Vector3.new(0.6, 0.4, 0.4), liquid, liqMat, 0.1, CFrame.new(0, -0.18, 0) * VERT, "Liquid")
		P("Cyl", Vector3.new(0.05, 0.3, 0.3), cap, SMOOTH, 0, CFrame.new(0.2, 0.3, 0) * CFrame.Angles(0, 0, 0.3), "Slice")
		P("Cyl", Vector3.new(0.7, 0.05, 0.05), WHITE, SMOOTH, 0, CFrame.new(-0.08, 0.35, 0) * CFrame.Angles(0, 0, -0.2) * VERT, "Straw")
	elseif kind == "Coconut" then
		P("Ball", Vector3.new(0.7, 0.65, 0.7), body, SMOOTH, 0, CFrame.new(0, -0.1, 0), "Body")
		P("Cyl", Vector3.new(0.04, 0.35, 0.35), liquid, SMOOTH, 0, CFrame.new(0, 0.22, 0) * VERT, "Liquid")
		P("Cyl", Vector3.new(0.6, 0.05, 0.05), Color3.fromRGB(255, 120, 150), SMOOTH, 0, CFrame.new(0.05, 0.4, 0) * CFrame.Angles(0, 0, 0.2) * VERT, "Straw")
		P("Wedge", Vector3.new(0.35, 0.12, 0.2), cap, SMOOTH, 0, CFrame.new(-0.12, 0.45, 0), "Umbrella")
	elseif kind == "Chalice" then
		P("Ball", Vector3.new(0.65, 0.45, 0.65), body, Enum.Material.Foil, 0, CFrame.new(0, 0.12, 0), "Bowl")
		P("Cyl", Vector3.new(0.04, 0.44, 0.44), liquid, Enum.Material.Neon, 0, CFrame.new(0, 0.28, 0) * VERT, "Liquid")
		P("Cyl", Vector3.new(0.45, 0.12, 0.12), body, Enum.Material.Foil, 0, CFrame.new(0, -0.22, 0) * VERT, "Stem")
		P("Cyl", Vector3.new(0.06, 0.4, 0.4), body, Enum.Material.Foil, 0, CFrame.new(0, -0.45, 0) * VERT, "Base")
		P("Ball", Vector3.new(0.1, 0.1, 0.1), cap, Enum.Material.Neon, 0, CFrame.new(0, 0.12, -0.32), "Gem")
	elseif kind == "Potion" then
		P("Ball", Vector3.new(0.62, 0.62, 0.62), body, glass, 0.45, CFrame.new(0, -0.15, 0), "Body")
		P("Ball", Vector3.new(0.52, 0.48, 0.52), liquid, Enum.Material.Neon, 0.1, CFrame.new(0, -0.2, 0), "Liquid")
		P("Cyl", Vector3.new(0.3, 0.2, 0.2), body, glass, 0.4, CFrame.new(0, 0.25, 0) * VERT, "Neck")
		P("Cyl", Vector3.new(0.14, 0.22, 0.22), cap, Enum.Material.Wood, 0, CFrame.new(0, 0.44, 0) * VERT, "Cork")
	elseif kind == "Flask" then
		P("Cyl", Vector3.new(0.4, 0.62, 0.62), body, glass, 0.45, CFrame.new(0, -0.3, 0) * VERT, "Body")
		P("Cyl", Vector3.new(0.34, 0.56, 0.56), liquid, Enum.Material.Neon, 0.05, CFrame.new(0, -0.32, 0) * VERT, "Liquid")
		P("Ball", Vector3.new(0.62, 0.35, 0.62), body, glass, 0.45, CFrame.new(0, -0.08, 0), "Shoulder")
		P("Cyl", Vector3.new(0.45, 0.18, 0.18), body, glass, 0.4, CFrame.new(0, 0.2, 0) * VERT, "Neck")
		P("Cyl", Vector3.new(0.1, 0.22, 0.22), cap, SMOOTH, 0, CFrame.new(0, 0.45, 0) * VERT, "Cap")
	elseif kind == "Orb" then
		P("Ball", Vector3.new(0.75, 0.75, 0.75), body, glass, 0.5, CFrame.new(0, 0, 0), "Body")
		P("Ball", Vector3.new(0.45, 0.45, 0.45), liquid, Enum.Material.Neon, 0, CFrame.new(0, 0, 0), "Liquid")
		-- orbiting ring made of short tangent segments (no torus primitive in Roblox)
		local ringCF = CFrame.Angles(0.45, 0, 0.2)
		for i = 0, 13 do
			local a = i / 14 * math.pi * 2
			P("Cyl", Vector3.new(0.24, 0.05, 0.05), cap, Enum.Material.Neon, 0.1, ringCF * CFrame.new(math.cos(a) * 0.52, 0, math.sin(a) * 0.52) * CFrame.Angles(0, -a + math.pi / 2, 0), "Ring")
		end
		P("Cyl", Vector3.new(0.12, 0.25, 0.25), cap, Enum.Material.Foil, 0, CFrame.new(0, 0.42, 0) * VERT, "Cap")
	else
		P("Cyl", Vector3.new(0.8, 0.5, 0.5), body, glass, 0.3, CFrame.new() * VERT, "Body")
	end
	if not opts.NoFx and opts.Fx ~= false then
		local liquidPart = model:FindFirstChild("Liquid") or model:FindFirstChild("Body")
		if liquidPart and (opts.Fx or neonLiquid) then
			local e = Fx.Emitter(liquidPart, def.Fx, liquid, 0.5 * s)
			e.Rate = opts.FxRate or 4
		end
	end
	if neonLiquid and not opts.NoFx then
		local light = Instance.new("PointLight")
		light.Color = liquid
		light.Range = 5 * s
		light.Brightness = 0.8
		light.Parent = root
	end
	return model
end

------------------------------------------------------------------------------------------
-- Eggs
------------------------------------------------------------------------------------------
function ModelFactory.BuildEgg(eggDef, opts)
	opts = opts or {}
	local s = opts.Scale or 1
	local model = Instance.new("Model")
	model.Name = eggDef.Id
	local c1 = eggDef.Colors and eggDef.Colors[1] or WHITE
	local c2 = eggDef.Colors and eggDef.Colors[2] or PINK
	local shell = newPart("Ball", Vector3.new(1.6, 2.0, 1.6) * s, c1)
	shell.Name = "Shell"
	shell.CFrame = CFrame.new(0, 1.0 * s, 0)
	shell.Parent = model
	model.PrimaryPart = shell
	local rng = Random.new(#eggDef.Id)
	for i = 1, 7 do
		local a = rng:NextNumber(0, math.pi * 2)
		local y = rng:NextNumber(-0.6, 0.7)
		local r = math.sqrt(math.max(0.05, 1 - (y / 1.0) ^ 2)) * 0.8
		local spot = newPart("Ball", Vector3.new(0.4, 0.4, 0.12) * s, c2)
		spot.Name = "Spot"
		-- lie flat on the shell: face along the ellipsoid's surface normal (radii 0.8 / 1.0)
		local px, pz = math.cos(a) * r, math.sin(a) * r
		local normal = Vector3.new(px / 0.64, y, pz / 0.64).Unit
		local pos = Vector3.new(px, 1.0 + y, pz) * s
		spot.CFrame = CFrame.lookAt(pos, pos - normal)
		spot.Parent = model
	end
	local band = newPart("Cyl", Vector3.new(0.18, 1.62, 1.62) * s, c2:Lerp(WHITE, 0.3))
	band.Name = "Band"
	band.CFrame = CFrame.new(0, 0.95 * s, 0) * VERT
	band.Parent = model
	if eggDef.Currency == "Gems" or eggDef.Event then
		local e = Fx.Emitter(shell, "Sparkle", c2, s)
		e.Rate = 5
	end
	return model
end

return ModelFactory
