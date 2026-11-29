--!nonstrict
-- Decor: procedural scenery pieces for every world theme and event.
-- Each builder: (parent: Model, cf: CFrame at ground, rng: Random, pal: palette, s: scale)
-- Pieces are anchored, mostly non-colliding and shadow-free for performance.

local Decor = {}

local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local VERT = CFrame.Angles(0, 0, math.pi / 2)

local function P(parent, shape, size, cf, color, material, opts)
	local p
	local collide = opts and opts.Collide
	if shape == "Wedge" then
		p = Instance.new("WedgePart")
	else
		p = Instance.new("Part")
		-- Roblox balls/cylinders are always round: non-uniform decorative ones become meshes
		local ellipse = (shape == "Ball" and (math.abs(size.X - size.Y) > 0.01 or math.abs(size.X - size.Z) > 0.01))
			or (shape == "Cyl" and math.abs(size.Y - size.Z) > 0.01)
		if ellipse and not collide then
			local m = Instance.new("SpecialMesh")
			m.MeshType = Enum.MeshType.Sphere
			m.Parent = p
		elseif shape == "Ball" then
			p.Shape = Enum.PartType.Ball
			local d = math.min(size.X, size.Y, size.Z)
			size = Vector3.new(d, d, d)
		elseif shape == "Cyl" then
			p.Shape = Enum.PartType.Cylinder
			local d = math.min(size.Y, size.Z)
			size = Vector3.new(size.X, d, d)
		end
	end
	p.Anchored = true
	p.CanCollide = opts and opts.Collide or false
	p.CanQuery = opts and opts.Collide or false
	p.CanTouch = false
	p.CastShadow = opts and opts.Shadow or false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or SMOOTH
	if opts and opts.Transparency then
		p.Transparency = opts.Transparency
	end
	p.Parent = parent
	return p
end
Decor.Part = P

local function mesh(p, kind)
	local m = Instance.new("SpecialMesh")
	m.MeshType = kind or Enum.MeshType.Sphere
	m.Parent = p
	return p
end

local function vary(c: Color3, rng, amt): Color3
	local h, s, v = c:ToHSV()
	return Color3.fromHSV(h, math.clamp(s + rng:NextNumber(-amt, amt), 0, 1), math.clamp(v + rng:NextNumber(-amt, amt), 0, 1))
end

local function fire(part, color)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/fire_main.dds"
	e.Rate = 12
	e.Lifetime = NumberRange.new(0.6, 1.1)
	e.Speed = NumberRange.new(4, 8)
	e.Size = NumberSequence.new(3, 0.5)
	e.LightEmission = 1
	e.Color = ColorSequence.new(color or Color3.fromRGB(255, 200, 60), Color3.fromRGB(255, 60, 20))
	e.Parent = part
end

local function smoke(part, color, rate)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Rate = rate or 4
	e.Lifetime = NumberRange.new(3, 5)
	e.Speed = NumberRange.new(6, 10)
	e.Size = NumberSequence.new(6, 16)
	e.Transparency = NumberSequence.new(0.4, 1)
	e.Color = ColorSequence.new(color or Color3.fromRGB(80, 80, 80))
	e.Parent = part
end

local function sparkle(part, color, rate)
	local e = Instance.new("ParticleEmitter")
	e.Rate = rate or 3
	e.Lifetime = NumberRange.new(1, 2)
	e.Speed = NumberRange.new(0.5, 2)
	e.Size = NumberSequence.new(1, 0)
	e.LightEmission = 1
	e.Color = ColorSequence.new(color)
	e.Parent = part
end

local B = {}

------------------------------------------------------------------------------------------
-- nature
------------------------------------------------------------------------------------------
B.OakTree = function(m, cf, rng, pal, s)
	local h = rng:NextNumber(14, 22) * s
	P(m, "Cyl", Vector3.new(h, 2.6 * s, 2.6 * s), cf * CFrame.new(0, h / 2, 0) * VERT, pal.Trunk, Enum.Material.Wood, { Collide = true })
	for i = 1, 3 do
		local r = rng:NextNumber(9, 13) * s
		P(m, "Ball", Vector3.new(r, r, r), cf * CFrame.new(rng:NextNumber(-3, 3) * s, h + rng:NextNumber(-2, 3) * s, rng:NextNumber(-3, 3) * s), vary(i == 2 and pal.Leaves2 or pal.Leaves, rng, 0.05), Enum.Material.Grass, { Shadow = i == 1 })
	end
end

B.PineTree = function(m, cf, rng, pal, s)
	local h = rng:NextNumber(18, 28) * s
	P(m, "Cyl", Vector3.new(h * 0.4, 2 * s, 2 * s), cf * CFrame.new(0, h * 0.2, 0) * VERT, pal.Trunk, Enum.Material.Wood, { Collide = true })
	for i = 0, 3 do
		local w = (12 - i * 2.6) * s
		local y = h * 0.3 + i * h * 0.17
		P(m, "Cyl", Vector3.new(h * 0.16, w, w), cf * CFrame.new(0, y, 0) * VERT, vary(pal.Leaves, rng, 0.06), Enum.Material.Grass)
	end
end

B.SnowPine = function(m, cf, rng, pal, s)
	B.PineTree(m, cf, rng, pal, s)
	P(m, "Ball", Vector3.new(6, 3, 6) * s, cf * CFrame.new(0, 26 * s, 0), Color3.fromRGB(250, 252, 255), Enum.Material.Snow)
end

B.Bush = function(m, cf, rng, pal, s)
	for _ = 1, 3 do
		local r = rng:NextNumber(3, 6) * s
		P(m, "Ball", Vector3.new(r, r, r), cf * CFrame.new(rng:NextNumber(-2, 2) * s, r * 0.35, rng:NextNumber(-2, 2) * s), vary(pal.Leaves2 or pal.Leaves, rng, 0.08), Enum.Material.Grass)
	end
end

B.Fern = function(m, cf, rng, pal, s)
	for i = 0, 4 do
		local a = i / 5 * math.pi * 2
		P(m, "Wedge", Vector3.new(0.4, 2.5, 6) * s, cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 1.2 * s, 2.5 * s) * CFrame.Angles(-0.6, 0, 0), vary(pal.Leaves2, rng, 0.06))
	end
end

B.Flowers = function(m, cf, rng, pal, s)
	local colors = { Color3.fromRGB(255, 90, 120), Color3.fromRGB(255, 220, 70), Color3.fromRGB(150, 110, 255), Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 150, 60) }
	for _ = 1, 5 do
		local off = CFrame.new(rng:NextNumber(-4, 4) * s, 0, rng:NextNumber(-4, 4) * s)
		P(m, "Cyl", Vector3.new(1.6, 0.2, 0.2) * s, cf * off * CFrame.new(0, 0.8 * s, 0) * VERT, Color3.fromRGB(70, 150, 60))
		P(m, "Ball", Vector3.new(1, 1, 1) * s, cf * off * CFrame.new(0, 1.7 * s, 0), colors[rng:NextInteger(1, #colors)], NEON)
	end
end

B.Rock = function(m, cf, rng, pal, s)
	local r = rng:NextNumber(4, 9) * s
	mesh(P(m, "Block", Vector3.new(r * 1.4, r * 0.8, r), cf * CFrame.new(0, r * 0.3, 0) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), vary(pal.Rock, rng, 0.06), Enum.Material.Slate, { Collide = true }))
end

B.LavaRock = function(m, cf, rng, pal, s)
	local r = rng:NextNumber(4, 8) * s
	mesh(P(m, "Block", Vector3.new(r * 1.3, r * 0.8, r), cf * CFrame.new(0, r * 0.3, 0), Color3.fromRGB(40, 32, 35), Enum.Material.Basalt))
	P(m, "Block", Vector3.new(r * 0.6, 0.3, r * 0.1), cf * CFrame.new(0, r * 0.62, 0) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), pal.Accent, NEON)
end

B.Mushroom = function(m, cf, rng, pal, s)
	local h = rng:NextNumber(3, 6) * s
	P(m, "Cyl", Vector3.new(h, 1.2 * s, 1.2 * s), cf * CFrame.new(0, h / 2, 0) * VERT, Color3.fromRGB(245, 240, 225))
	mesh(P(m, "Block", Vector3.new(5, 2.4, 5) * s, cf * CFrame.new(0, h, 0), rng:NextNumber() > 0.5 and Color3.fromRGB(230, 50, 50) or Color3.fromRGB(160, 90, 220)))
	for i = 0, 3 do
		local a = i * 1.6
		P(m, "Ball", Vector3.new(0.6, 0.6, 0.6) * s, cf * CFrame.new(math.cos(a) * 1.4 * s, h + 0.9 * s, math.sin(a) * 1.4 * s), Color3.new(1, 1, 1))
	end
end

B.Hill = function(m, cf, rng, pal, s)
	local r = rng:NextNumber(40, 80) * s
	mesh(P(m, "Block", Vector3.new(r * 2, r * 0.6, r * 1.6), cf * CFrame.new(0, -r * 0.08, 0), vary(pal.Ground, rng, 0.04), Enum.Material.Grass))
end

B.Lake = function(m, cf, rng, pal, s)
	local r = rng:NextNumber(40, 70) * s
	P(m, "Cyl", Vector3.new(0.6, r, r * 1.3), cf * CFrame.new(0, 0.1, 0) * VERT, pal.Water, Enum.Material.Glass, { Transparency = 0.25 })
	P(m, "Cyl", Vector3.new(0.4, r + 6, r * 1.3 + 6), cf * CFrame.new(0, 0.02, 0) * VERT, pal.Path, Enum.Material.Sand)
end

B.FrozenLake = function(m, cf, rng, pal, s)
	local r = rng:NextNumber(50, 80) * s
	P(m, "Cyl", Vector3.new(0.6, r, r * 1.2), cf * CFrame.new(0, 0.12, 0) * VERT, Color3.fromRGB(180, 225, 255), Enum.Material.Ice, { Collide = true })
end

B.Fence = function(m, cf, rng, pal, s)
	local len = 30 * s
	for i = 0, 5 do
		P(m, "Block", Vector3.new(0.8, 4, 0.8) * s, cf * CFrame.new(-len / 2 + i * len / 5, 2 * s, 0), pal.Trunk, Enum.Material.Wood)
	end
	P(m, "Block", Vector3.new(len, 0.5 * s, 0.4 * s), cf * CFrame.new(0, 3 * s, 0), pal.Trunk, Enum.Material.Wood)
	P(m, "Block", Vector3.new(len, 0.5 * s, 0.4 * s), cf * CFrame.new(0, 1.6 * s, 0), pal.Trunk, Enum.Material.Wood)
end

B.PalmTree = function(m, cf, rng, pal, s)
	local seg = cf
	local lean = rng:NextNumber(0.05, 0.15)
	for _ = 1, 6 do
		seg = seg * CFrame.Angles(lean, 0, 0) * CFrame.new(0, 3.2 * s, 0)
		P(m, "Cyl", Vector3.new(3.4 * s, 1.8 * s, 1.8 * s), seg * VERT, pal.Trunk, Enum.Material.Wood)
	end
	for i = 0, 6 do
		local a = i / 7 * math.pi * 2
		P(m, "Wedge", Vector3.new(0.4 * s, 1.5 * s, 11 * s), seg * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.5 * s, 5 * s) * CFrame.Angles(0.35, 0, 0), vary(pal.Leaves, rng, 0.06))
	end
	for i = 0, 2 do
		P(m, "Ball", Vector3.new(1.4, 1.4, 1.4) * s, seg * CFrame.new(math.cos(i * 2) * 1.2 * s, -0.8 * s, math.sin(i * 2) * 1.2 * s), Color3.fromRGB(120, 80, 40))
	end
end

B.Ocean = function(m, cf, rng, pal, s)
	P(m, "Block", Vector3.new(700, 1, 2000), cf * CFrame.new(0, -0.3, 0), pal.Water, Enum.Material.Glass, { Transparency = 0.2 })
end

B.Waterfall = function(m, cf, rng, pal, s)
	P(m, "Block", Vector3.new(40, 60, 20) * s, cf * CFrame.new(0, 30 * s, 0), pal.Rock, Enum.Material.Slate)
	local fall = P(m, "Block", Vector3.new(16, 58, 1) * s, cf * CFrame.new(0, 29 * s, -10.6 * s), pal.Water:Lerp(Color3.new(1, 1, 1), 0.3), Enum.Material.Glass, { Transparency = 0.3 })
	local e = Instance.new("ParticleEmitter")
	e.Rate = 30
	e.Speed = NumberRange.new(10, 18)
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Lifetime = NumberRange.new(1, 2)
	e.Size = NumberSequence.new(3, 6)
	e.Transparency = NumberSequence.new(0.3, 1)
	e.Color = ColorSequence.new(Color3.new(1, 1, 1))
	e.Parent = fall
	P(m, "Cyl", Vector3.new(0.6, 30 * s, 30 * s), cf * CFrame.new(0, 0.1, -20 * s) * VERT, pal.Water, Enum.Material.Glass, { Transparency = 0.25 })
end

B.Hut = function(m, cf, rng, pal, s)
	P(m, "Block", Vector3.new(12, 8, 12) * s, cf * CFrame.new(0, 4 * s, 0), Color3.fromRGB(200, 160, 110), Enum.Material.Wood, { Collide = true })
	P(m, "Wedge", Vector3.new(14, 6, 7) * s, cf * CFrame.new(0, 11 * s, 3.5 * s) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(220, 190, 110), Enum.Material.Grass)
	P(m, "Wedge", Vector3.new(14, 6, 7) * s, cf * CFrame.new(0, 11 * s, -3.5 * s), Color3.fromRGB(220, 190, 110), Enum.Material.Grass)
end

B.Shell = function(m, cf, rng, pal, s)
	local c = ({ Color3.fromRGB(255, 200, 210), Color3.fromRGB(255, 240, 220), Color3.fromRGB(255, 170, 120) })[rng:NextInteger(1, 3)]
	mesh(P(m, "Block", Vector3.new(2.5, 1.2, 2) * s, cf * CFrame.new(0, 0.4 * s, 0), c))
end

B.Umbrella = function(m, cf, rng, pal, s)
	P(m, "Cyl", Vector3.new(10, 0.5, 0.5) * s, cf * CFrame.new(0, 5 * s, 0) * VERT, Color3.new(1, 1, 1))
	local c = ({ Color3.fromRGB(255, 80, 80), Color3.fromRGB(60, 160, 255), Color3.fromRGB(255, 210, 60) })[rng:NextInteger(1, 3)]
	mesh(P(m, "Block", Vector3.new(12, 3, 12) * s, cf * CFrame.new(0, 10 * s, 0), c))
	P(m, "Block", Vector3.new(4, 0.3, 8) * s, cf * CFrame.new(5 * s, 0.2, 0), Color3.fromRGB(255, 255, 255))
end

B.GiantTree = function(m, cf, rng, pal, s)
	local h = rng:NextNumber(40, 60) * s
	P(m, "Cyl", Vector3.new(h, 7 * s, 7 * s), cf * CFrame.new(0, h / 2, 0) * VERT, pal.Trunk, Enum.Material.Wood, { Collide = true })
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2
		P(m, "Wedge", Vector3.new(2 * s, 6 * s, 8 * s), cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 3 * s, 5 * s) * CFrame.Angles(0, math.pi, 0), pal.Trunk, Enum.Material.Wood)
	end
	for _ = 1, 4 do
		local r = rng:NextNumber(20, 30) * s
		P(m, "Ball", Vector3.new(r, r * 0.7, r), cf * CFrame.new(rng:NextNumber(-8, 8) * s, h + rng:NextNumber(-4, 4) * s, rng:NextNumber(-8, 8) * s), vary(pal.Leaves, rng, 0.05), Enum.Material.Grass, { Shadow = true })
	end
end

B.Vines = function(m, cf, rng, pal, s)
	for i = 0, 2 do
		local h = rng:NextNumber(10, 25) * s
		P(m, "Cyl", Vector3.new(h, 0.5 * s, 0.5 * s), cf * CFrame.new(i * 2 * s, h / 2 + 15 * s, 0) * VERT, pal.Leaves2, Enum.Material.Grass)
	end
	P(m, "Block", Vector3.new(10, 1, 1) * s, cf * CFrame.new(2 * s, 15 * s + 25 * s, 0), pal.Trunk, Enum.Material.Wood)
end

B.Ruins = function(m, cf, rng, pal, s)
	local stone = vary(pal.Rock, rng, 0.05)
	for i = 0, 3 do
		local h = rng:NextNumber(4, 16) * s
		P(m, "Block", Vector3.new(4, h, 4) * s, cf * CFrame.new((i - 1.5) * 8 * s, h / 2, rng:NextNumber(-2, 2) * s), stone, Enum.Material.Cobblestone, { Collide = true })
	end
	P(m, "Block", Vector3.new(30, 1.5, 12) * s, cf * CFrame.new(0, 0.5, 0), stone, Enum.Material.Cobblestone)
	P(m, "Block", Vector3.new(18, 3, 4) * s, cf * CFrame.new(-4 * s, 1.5 * s, 6 * s) * CFrame.Angles(0, 0, 0.15), stone, Enum.Material.Cobblestone)
end

B.Temple = function(m, cf, rng, pal, s)
	s *= 1.6
	local stone = pal.Rock
	for i = 0, 3 do
		local w = (60 - i * 12) * s
		P(m, "Block", Vector3.new(w, 8 * s, w), cf * CFrame.new(0, 4 * s + i * 8 * s, 0), stone, Enum.Material.Cobblestone, { Collide = true, Shadow = true })
	end
	P(m, "Block", Vector3.new(14, 12, 14) * s, cf * CFrame.new(0, 38 * s, 0), pal.Accent, Enum.Material.Foil)
	for i = -1, 1, 2 do
		for j = -1, 1, 2 do
			P(m, "Cyl", Vector3.new(30 * s, 3 * s, 3 * s), cf * CFrame.new(i * 34 * s, 15 * s, j * 34 * s) * VERT, Color3.fromRGB(245, 240, 225), Enum.Material.Marble)
		end
	end
end

B.Column = function(m, cf, rng, pal, s)
	local h = rng:NextNumber(14, 26) * s
	P(m, "Cyl", Vector3.new(h, 3 * s, 3 * s), cf * CFrame.new(0, h / 2, 0) * VERT, Color3.fromRGB(250, 248, 240), Enum.Material.Marble, { Collide = true })
	P(m, "Block", Vector3.new(4.5, 1.2, 4.5) * s, cf * CFrame.new(0, h, 0), pal.Accent, Enum.Material.Foil)
	P(m, "Block", Vector3.new(4.5, 1.2, 4.5) * s, cf * CFrame.new(0, 0.6, 0), Color3.fromRGB(240, 236, 225), Enum.Material.Marble)
end

------------------------------------------------------------------------------------------
-- frozen
------------------------------------------------------------------------------------------
B.IceSpike = function(m, cf, rng, pal, s)
	local h = rng:NextNumber(8, 22) * s
	P(m, "Wedge", Vector3.new(3 * s, h, 3 * s), cf * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), Color3.fromRGB(170, 220, 255), Enum.Material.Ice)
	P(m, "Wedge", Vector3.new(3 * s, h, 3 * s), cf * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, rng:NextNumber(0, 6) + math.pi, 0), Color3.fromRGB(200, 235, 255), Enum.Material.Glass, { Transparency = 0.3 })
end

B.Igloo = function(m, cf, rng, pal, s)
	mesh(P(m, "Block", Vector3.new(16, 12, 16) * s, cf * CFrame.new(0, 2 * s, 0), Color3.fromRGB(245, 250, 255), Enum.Material.Snow, { Collide = true }))
	mesh(P(m, "Block", Vector3.new(6, 6, 6) * s, cf * CFrame.new(0, 1.5 * s, -7 * s), Color3.fromRGB(235, 245, 255), Enum.Material.Snow))
	P(m, "Block", Vector3.new(3, 4, 1) * s, cf * CFrame.new(0, 2 * s, -10 * s), Color3.fromRGB(40, 50, 70))
end

B.Snowman = function(m, cf, rng, pal, s)
	local w = Color3.fromRGB(250, 252, 255)
	P(m, "Ball", Vector3.new(6, 6, 6) * s, cf * CFrame.new(0, 3 * s, 0), w, Enum.Material.Snow)
	P(m, "Ball", Vector3.new(4.5, 4.5, 4.5) * s, cf * CFrame.new(0, 7.5 * s, 0), w, Enum.Material.Snow)
	P(m, "Ball", Vector3.new(3.2, 3.2, 3.2) * s, cf * CFrame.new(0, 10.8 * s, 0), w, Enum.Material.Snow)
	P(m, "Wedge", Vector3.new(0.5, 0.5, 1.8) * s, cf * CFrame.new(0, 10.8 * s, -2 * s), Color3.fromRGB(255, 140, 40))
	P(m, "Cyl", Vector3.new(0.6, 3.6, 3.6) * s, cf * CFrame.new(0, 12.4 * s, 0) * VERT, Color3.fromRGB(30, 30, 35))
	P(m, "Cyl", Vector3.new(2.2, 2.4, 2.4) * s, cf * CFrame.new(0, 13.6 * s, 0) * VERT, Color3.fromRGB(30, 30, 35))
end

B.IceArch = function(m, cf, rng, pal, s)
	for i = 0, 8 do
		local a = i / 8 * math.pi
		P(m, "Block", Vector3.new(6, 6, 6) * s, cf * CFrame.new(math.cos(a) * 16 * s, math.sin(a) * 16 * s + 2 * s, 0) * CFrame.Angles(0, 0, a), Color3.fromRGB(180, 225, 255), Enum.Material.Ice)
	end
end

------------------------------------------------------------------------------------------
-- candy
------------------------------------------------------------------------------------------
B.CandyCane = function(m, cf, rng, pal, s)
	local h = rng:NextNumber(10, 18) * s
	for i = 0, 5 do
		P(m, "Cyl", Vector3.new(h / 6, 1.6 * s, 1.6 * s), cf * CFrame.new(0, h / 12 + i * h / 6, 0) * VERT, i % 2 == 0 and Color3.fromRGB(230, 30, 50) or Color3.new(1, 1, 1))
	end
	for i = 0, 4 do
		local a = i / 4 * math.pi
		P(m, "Ball", Vector3.new(1.7, 1.7, 1.7) * s, cf * CFrame.new(math.cos(a) * 2.5 * s - 2.5 * s, h + math.sin(a) * 2.5 * s, 0), i % 2 == 0 and Color3.fromRGB(230, 30, 50) or Color3.new(1, 1, 1))
	end
end

B.Lollipop = function(m, cf, rng, pal, s)
	local h = rng:NextNumber(8, 14) * s
	P(m, "Cyl", Vector3.new(h, 0.6 * s, 0.6 * s), cf * CFrame.new(0, h / 2, 0) * VERT, Color3.new(1, 1, 1))
	local colors = { Color3.fromRGB(255, 80, 170), Color3.fromRGB(80, 200, 255), Color3.fromRGB(255, 220, 60), Color3.fromRGB(140, 255, 120) }
	local c = colors[rng:NextInteger(1, #colors)]
	P(m, "Cyl", Vector3.new(1.2, 7, 7) * s, cf * CFrame.new(0, h + 2.5 * s, 0) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), c)
	P(m, "Cyl", Vector3.new(1.3, 4, 4) * s, cf * CFrame.new(0, h + 2.5 * s, 0) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), Color3.new(1, 1, 1))
end

B.GumdropTree = function(m, cf, rng, pal, s)
	local h = rng:NextNumber(10, 16) * s
	P(m, "Cyl", Vector3.new(h, 1.6 * s, 1.6 * s), cf * CFrame.new(0, h / 2, 0) * VERT, Color3.fromRGB(255, 240, 220))
	local r = rng:NextNumber(10, 14) * s
	P(m, "Ball", Vector3.new(r, r, r), cf * CFrame.new(0, h + r * 0.3, 0), vary(pal.Leaves2, rng, 0.1), Enum.Material.Glass, { Transparency = 0.1 })
end

B.Gumdrop = function(m, cf, rng, pal, s)
	local colors = { Color3.fromRGB(255, 60, 80), Color3.fromRGB(80, 220, 120), Color3.fromRGB(255, 200, 40), Color3.fromRGB(150, 90, 255) }
	mesh(P(m, "Block", Vector3.new(3, 3, 3) * s, cf * CFrame.new(0, 1 * s, 0), colors[rng:NextInteger(1, #colors)], Enum.Material.Glass))
end

B.ChocolateRiver = function(m, cf, rng, pal, s)
	P(m, "Block", Vector3.new(40, 0.8, 1600), cf * CFrame.new(0, 0.1, 0), Color3.fromRGB(110, 60, 30), Enum.Material.SmoothPlastic)
	P(m, "Block", Vector3.new(46, 0.5, 1600), cf * CFrame.new(0, 0.02, 0), Color3.fromRGB(255, 230, 200))
end

B.CupcakeHouse = function(m, cf, rng, pal, s)
	P(m, "Cyl", Vector3.new(12, 16, 16) * s, cf * CFrame.new(0, 6 * s, 0) * VERT, Color3.fromRGB(255, 190, 220), nil, { Collide = true })
	mesh(P(m, "Block", Vector3.new(20, 12, 20) * s, cf * CFrame.new(0, 14 * s, 0), Color3.fromRGB(255, 250, 240)))
	P(m, "Ball", Vector3.new(4, 4, 4) * s, cf * CFrame.new(0, 21 * s, 0), Color3.fromRGB(230, 20, 40))
	P(m, "Block", Vector3.new(4, 6, 1) * s, cf * CFrame.new(0, 3 * s, -8 * s), Color3.fromRGB(140, 80, 50))
end

B.Donut = function(m, cf, rng, pal, s)
	local c = ({ Color3.fromRGB(255, 130, 190), Color3.fromRGB(120, 70, 40), Color3.fromRGB(255, 250, 230) })[rng:NextInteger(1, 3)]
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		P(m, "Ball", Vector3.new(4, 4, 4) * s, cf * CFrame.new(math.cos(a) * 4 * s, 6 * s + math.sin(a) * 4 * s, 0), c)
	end
end

B.IceCream = function(m, cf, rng, pal, s)
	P(m, "Wedge", Vector3.new(4, 8, 4) * s, cf * CFrame.new(0, 4 * s, 0) * CFrame.Angles(math.pi, 0, 0), Color3.fromRGB(220, 170, 100))
	local colors = { Color3.fromRGB(255, 200, 220), Color3.fromRGB(180, 240, 200), Color3.fromRGB(140, 90, 60) }
	for i = 0, 2 do
		P(m, "Ball", Vector3.new(4.5, 4.5, 4.5) * s, cf * CFrame.new(0, 9 * s + i * 3.2 * s, 0), colors[(i % 3) + 1])
	end
end

------------------------------------------------------------------------------------------
-- desert
------------------------------------------------------------------------------------------
B.Pyramid = function(m, cf, rng, pal, s)
	s *= rng:NextNumber(1.2, 2)
	for i = 0, 7 do
		local w = (80 - i * 10) * s
		P(m, "Block", Vector3.new(w, 6 * s, w), cf * CFrame.new(0, 3 * s + i * 6 * s, 0), vary(Color3.fromRGB(225, 190, 120), rng, 0.02), Enum.Material.Sandstone, { Collide = true, Shadow = true })
	end
	P(m, "Block", Vector3.new(8, 4, 8) * s, cf * CFrame.new(0, 50 * s, 0), Color3.fromRGB(255, 210, 60), Enum.Material.Foil)
end

B.Cactus = function(m, cf, rng, pal, s)
	local h = rng:NextNumber(8, 16) * s
	local c = Color3.fromRGB(80, 160, 70)
	P(m, "Cyl", Vector3.new(h, 2.4 * s, 2.4 * s), cf * CFrame.new(0, h / 2, 0) * VERT, c, nil, { Collide = true })
	P(m, "Ball", Vector3.new(2.4, 2.4, 2.4) * s, cf * CFrame.new(0, h, 0), c)
	for _, side in ipairs({ -1, 1 }) do
		local y = rng:NextNumber(0.35, 0.6) * h
		P(m, "Cyl", Vector3.new(3 * s, 1.6 * s, 1.6 * s), cf * CFrame.new(side * 2.4 * s, y, 0), c)
		P(m, "Cyl", Vector3.new(4 * s, 1.6 * s, 1.6 * s), cf * CFrame.new(side * 3.6 * s, y + 2 * s, 0) * VERT, c)
	end
	if rng:NextNumber() > 0.6 then
		P(m, "Ball", Vector3.new(1.2, 1.2, 1.2) * s, cf * CFrame.new(0, h + 1 * s, 0), Color3.fromRGB(255, 120, 180), NEON)
	end
end

B.Oasis = function(m, cf, rng, pal, s)
	B.Lake(m, cf, rng, pal, s * 0.7)
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2
		B.PalmTree(m, cf * CFrame.new(math.cos(a) * 30 * s, 0, math.sin(a) * 30 * s), rng, pal, s)
	end
end

B.Obelisk = function(m, cf, rng, pal, s)
	local h = rng:NextNumber(24, 40) * s
	P(m, "Block", Vector3.new(5 * s, h, 5 * s), cf * CFrame.new(0, h / 2, 0), Color3.fromRGB(215, 180, 115), Enum.Material.Sandstone, { Collide = true })
	P(m, "Wedge", Vector3.new(5, 4, 2.5) * s, cf * CFrame.new(0, h + 2 * s, -1.25 * s), Color3.fromRGB(255, 210, 60), Enum.Material.Foil)
	P(m, "Wedge", Vector3.new(5, 4, 2.5) * s, cf * CFrame.new(0, h + 2 * s, 1.25 * s) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(255, 210, 60), Enum.Material.Foil)
end

B.Dune = function(m, cf, rng, pal, s)
	local r = rng:NextNumber(30, 60) * s
	mesh(P(m, "Block", Vector3.new(r * 2.2, r * 0.5, r), cf * CFrame.new(0, -r * 0.05, 0) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), vary(pal.Ground, rng, 0.03), Enum.Material.Sand))
end

------------------------------------------------------------------------------------------
-- volcano
------------------------------------------------------------------------------------------
B.Volcano = function(m, cf, rng, pal, s)
	s *= rng:NextNumber(1.2, 1.8)
	for i = 0, 6 do
		local w = (120 - i * 15) * s
		P(m, "Cyl", Vector3.new(12 * s, w, w), cf * CFrame.new(0, 6 * s + i * 12 * s, 0) * VERT, vary(Color3.fromRGB(70, 55, 55), rng, 0.03), Enum.Material.Basalt, { Collide = true, Shadow = true })
	end
	local crater = P(m, "Cyl", Vector3.new(2, 26 * s, 26 * s), cf * CFrame.new(0, 85 * s, 0) * VERT, Color3.fromRGB(255, 100, 20), NEON)
	smoke(crater, Color3.fromRGB(70, 60, 60), 6)
	fire(crater)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 120, 40)
	light.Range = 60
	light.Brightness = 3
	light.Parent = crater
end

B.LavaRiver = function(m, cf, rng, pal, s)
	local r = P(m, "Block", Vector3.new(26, 0.8, 1600), cf * CFrame.new(0, 0.1, 0), Color3.fromRGB(255, 100, 20), NEON)
	local light = Instance.new("SurfaceLight")
	light.Face = Enum.NormalId.Top
	light.Color = Color3.fromRGB(255, 120, 40)
	light.Range = 20
	light.Brightness = 2
	light.Parent = r
end

B.ObsidianSpike = function(m, cf, rng, pal, s)
	local h = rng:NextNumber(8, 20) * s
	P(m, "Wedge", Vector3.new(3 * s, h, 4 * s), cf * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, rng:NextNumber(0, 6), rng:NextNumber(-0.2, 0.2)), Color3.fromRGB(25, 20, 35), Enum.Material.Glass)
end

B.DeadTree = function(m, cf, rng, pal, s)
	local h = rng:NextNumber(10, 18) * s
	local c = Color3.fromRGB(60, 45, 40)
	P(m, "Cyl", Vector3.new(h, 1.6 * s, 1.6 * s), cf * CFrame.new(0, h / 2, 0) * VERT, c, Enum.Material.Wood)
	for i = 0, 2 do
		local a = i * 2.1
		P(m, "Cyl", Vector3.new(6 * s, 0.8 * s, 0.8 * s), cf * CFrame.new(math.cos(a) * 2 * s, h * (0.6 + i * 0.12), math.sin(a) * 2 * s) * CFrame.Angles(0, -a, 0.6), c, Enum.Material.Wood)
	end
end

B.FireVent = function(m, cf, rng, pal, s)
	P(m, "Cyl", Vector3.new(1, 8, 8) * s, cf * CFrame.new(0, 0.3, 0) * VERT, Color3.fromRGB(40, 30, 30), Enum.Material.Basalt)
	local core = P(m, "Cyl", Vector3.new(1.1, 4, 4) * s, cf * CFrame.new(0, 0.35, 0) * VERT, Color3.fromRGB(255, 120, 30), NEON)
	fire(core)
end

------------------------------------------------------------------------------------------
-- cyber
------------------------------------------------------------------------------------------
B.Skyscraper = function(m, cf, rng, pal, s)
	local h = rng:NextNumber(60, 160) * s
	local w = rng:NextNumber(20, 36) * s
	P(m, "Block", Vector3.new(w, h, w), cf * CFrame.new(0, h / 2, 0), vary(Color3.fromRGB(40, 44, 60), rng, 0.04), Enum.Material.Glass, { Collide = true, Shadow = true })
	local accent = rng:NextNumber() > 0.5 and pal.Accent or pal.Leaves
	for i = 1, math.floor(h / 20) do
		P(m, "Block", Vector3.new(w + 0.4, 0.6, w + 0.4), cf * CFrame.new(0, i * 20, 0), accent, NEON)
	end
	P(m, "Cyl", Vector3.new(12, 1, 1) * s, cf * CFrame.new(0, h + 6 * s, 0) * VERT, Color3.fromRGB(150, 150, 160), Enum.Material.Metal)
	P(m, "Ball", Vector3.new(2, 2, 2) * s, cf * CFrame.new(0, h + 12 * s, 0), Color3.fromRGB(255, 40, 60), NEON)
end

B.NeonTree = function(m, cf, rng, pal, s)
	local h = rng:NextNumber(10, 18) * s
	P(m, "Cyl", Vector3.new(h, 1.2 * s, 1.2 * s), cf * CFrame.new(0, h / 2, 0) * VERT, Color3.fromRGB(60, 60, 75), Enum.Material.Metal)
	local c = rng:NextNumber() > 0.5 and pal.Leaves or pal.Leaves2
	P(m, "Ball", Vector3.new(8, 8, 8) * s, cf * CFrame.new(0, h + 2 * s, 0), c, NEON, { Transparency = 0.2 })
end

B.HoloSign = function(m, cf, rng, pal, s)
	P(m, "Cyl", Vector3.new(14, 1, 1) * s, cf * CFrame.new(0, 7 * s, 0) * VERT, Color3.fromRGB(80, 80, 95), Enum.Material.Metal)
	local board = P(m, "Block", Vector3.new(16, 8, 0.4) * s, cf * CFrame.new(0, 18 * s, 0), pal.Accent, NEON, { Transparency = 0.35 })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.Parent = board
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	local words = { "DRINK!", "NEON SODA", "BYTE JUICE", "+1 ANIMAL", "THROW!", "CYBER CITY", "OVERCLOCK" }
	t.Text = words[rng:NextInteger(1, #words)]
	t.Parent = gui
end

B.NeonGrid = function(m, cf, rng, pal, s)
	for i = -6, 6 do
		P(m, "Block", Vector3.new(0.4, 0.1, 1600), cf * CFrame.new(i * 18, 0.06, 0), pal.Accent, NEON, { Transparency = 0.4 })
	end
	for j = 0, 40 do
		P(m, "Block", Vector3.new(220, 0.1, 0.4), cf * CFrame.new(0, 0.06, -800 + j * 40), pal.Accent, NEON, { Transparency = 0.5 })
	end
end

B.Antenna = function(m, cf, rng, pal, s)
	local h = rng:NextNumber(20, 40) * s
	P(m, "Block", Vector3.new(1 * s, h, 1 * s), cf * CFrame.new(0, h / 2, 0), Color3.fromRGB(120, 120, 135), Enum.Material.Metal)
	for i = 1, 3 do
		P(m, "Block", Vector3.new(6 - i, 0.4, 0.4) * s, cf * CFrame.new(0, h * (0.5 + i * 0.12), 0), Color3.fromRGB(120, 120, 135), Enum.Material.Metal)
	end
	P(m, "Ball", Vector3.new(1.6, 1.6, 1.6) * s, cf * CFrame.new(0, h + 1, 0), Color3.fromRGB(255, 40, 60), NEON)
end

B.DataCrystal = function(m, cf, rng, pal, s)
	local h = rng:NextNumber(4, 9) * s
	local c = rng:NextNumber() > 0.5 and pal.Accent or pal.Leaves
	P(m, "Block", Vector3.new(2 * s, h, 2 * s), cf * CFrame.new(0, h / 2 + 2 * s, 0) * CFrame.Angles(0, 0.7, 0.7), c, NEON, { Transparency = 0.2 })
end

------------------------------------------------------------------------------------------
-- galaxy / divine
------------------------------------------------------------------------------------------
B.Planet = function(m, cf, rng, pal, s)
	local r = rng:NextNumber(30, 70) * s
	local c = Color3.fromHSV(rng:NextNumber(), 0.5, 0.85)
	P(m, "Ball", Vector3.new(r, r, r), cf * CFrame.new(0, rng:NextNumber(80, 180) * s, 0), c, Enum.Material.SmoothPlastic)
	if rng:NextNumber() > 0.4 then
		P(m, "Cyl", Vector3.new(0.6, r * 1.8, r * 1.8), cf * CFrame.new(0, rng:NextNumber(80, 180) * s, 0) * CFrame.Angles(0.3, 0, 0) * VERT, c:Lerp(Color3.new(1, 1, 1), 0.4), nil, { Transparency = 0.3 })
	end
end

B.StarCrystal = function(m, cf, rng, pal, s)
	local h = rng:NextNumber(6, 16) * s
	local c = rng:NextNumber() > 0.5 and pal.Leaves or pal.Leaves2
	local p = P(m, "Block", Vector3.new(3 * s, h, 3 * s), cf * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, rng:NextNumber(0, 3), rng:NextNumber(-0.3, 0.3)), c, NEON, { Transparency = 0.15 })
	if rng:NextNumber() > 0.7 then
		sparkle(p, c, 2)
	end
end

B.Nebula = function(m, cf, rng, pal, s)
	local r = rng:NextNumber(60, 120) * s
	P(m, "Ball", Vector3.new(r, r, r), cf * CFrame.new(0, rng:NextNumber(60, 140) * s, 0), Color3.fromHSV(rng:NextNumber(0.7, 0.95), 0.6, 1), NEON, { Transparency = 0.85 })
end

B.FloatingIsland = function(m, cf, rng, pal, s)
	local r = rng:NextNumber(20, 40) * s
	local y = rng:NextNumber(30, 90) * s
	P(m, "Cyl", Vector3.new(4 * s, r, r), cf * CFrame.new(0, y, 0) * VERT, pal.Ground, Enum.Material.Grass)
	P(m, "Wedge", Vector3.new(r * 0.7, r * 0.6, r * 0.7), cf * CFrame.new(0, y - r * 0.32, 0) * CFrame.Angles(math.pi, 0, 0), pal.Rock, Enum.Material.Slate)
	if rng:NextNumber() > 0.5 then
		local tree = rng:NextNumber() > 0.5 and B.OakTree or B.StarCrystal
		tree(m, cf * CFrame.new(0, y + 2 * s, 0), rng, pal, s * 0.6)
	end
end

B.Meteor = function(m, cf, rng, pal, s)
	local r = rng:NextNumber(3, 8) * s
	mesh(P(m, "Block", Vector3.new(r, r * 0.8, r), cf * CFrame.new(0, r * 0.3 + (rng:NextNumber() > 0.6 and rng:NextNumber(20, 60) or 0), 0), Color3.fromRGB(80, 70, 90), Enum.Material.Slate))
end

B.Star = function(m, cf, rng, pal, s)
	P(m, "Ball", Vector3.new(1.5, 1.5, 1.5) * s, cf * CFrame.new(0, rng:NextNumber(40, 220), 0), Color3.fromRGB(255, 250, 220), NEON)
end

B.Cloud = function(m, cf, rng, pal, s)
	local y = rng:NextNumber(-8, 50) * s
	for i = 0, 3 do
		local r = rng:NextNumber(12, 20) * s
		P(m, "Ball", Vector3.new(r, r * 0.7, r), cf * CFrame.new((i - 1.5) * 9 * s, y + rng:NextNumber(-2, 2), rng:NextNumber(-4, 4)), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, { Transparency = 0.1 })
	end
end

B.LightBeam = function(m, cf, rng, pal, s)
	P(m, "Cyl", Vector3.new(300, 10 * s, 10 * s), cf * CFrame.new(0, 150, 0) * VERT, Color3.fromRGB(255, 245, 200), NEON, { Transparency = 0.8 })
end

B.GoldenStatue = function(m, cf, rng, pal, s)
	local gold = Color3.fromRGB(255, 205, 70)
	P(m, "Block", Vector3.new(8, 4, 8) * s, cf * CFrame.new(0, 2 * s, 0), Color3.fromRGB(245, 240, 230), Enum.Material.Marble, { Collide = true })
	mesh(P(m, "Block", Vector3.new(4, 8, 3) * s, cf * CFrame.new(0, 8 * s, 0), gold, Enum.Material.Foil))
	P(m, "Ball", Vector3.new(3, 3, 3) * s, cf * CFrame.new(0, 13.5 * s, 0), gold, Enum.Material.Foil)
	for _, side in ipairs({ -1, 1 }) do
		P(m, "Wedge", Vector3.new(0.5, 6, 5) * s, cf * CFrame.new(side * 3 * s, 10 * s, 1 * s) * CFrame.Angles(0, side * 0.5, 0), gold, Enum.Material.Foil)
	end
end

------------------------------------------------------------------------------------------
-- events
------------------------------------------------------------------------------------------
B.Pumpkin = function(m, cf, rng, pal, s)
	local r = rng:NextNumber(3, 6) * s
	local p = P(m, "Ball", Vector3.new(r, r, r), cf * CFrame.new(0, r * 0.45, 0), Color3.fromRGB(255, 130, 20))
	P(m, "Cyl", Vector3.new(1.2, 0.5, 0.5) * s, cf * CFrame.new(0, r + 0.3, 0) * VERT, Color3.fromRGB(60, 120, 40))
	if rng:NextNumber() > 0.5 then
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 150, 50)
		l.Range = 12
		l.Parent = p
	end
end

B.Gravestone = function(m, cf, rng, pal, s)
	P(m, "Block", Vector3.new(4, 5, 1) * s, cf * CFrame.new(0, 2.5 * s, 0) * CFrame.Angles(0, 0, rng:NextNumber(-0.1, 0.1)), Color3.fromRGB(130, 130, 140), Enum.Material.Slate)
	P(m, "Cyl", Vector3.new(1, 4, 4) * s, cf * CFrame.new(0, 5 * s, 0) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(130, 130, 140), Enum.Material.Slate)
end

B.Ghost = function(m, cf, rng, pal, s)
	local y = rng:NextNumber(6, 14) * s
	local g = P(m, "Ball", Vector3.new(4, 6, 4) * s, cf * CFrame.new(0, y, 0), Color3.fromRGB(240, 245, 255), NEON, { Transparency = 0.4 })
	sparkle(g, Color3.fromRGB(180, 255, 220), 2)
end

B.ChristmasTree = function(m, cf, rng, pal, s)
	B.PineTree(m, cf, rng, pal, s)
	for i = 0, 7 do
		local a = i * 0.9
		P(m, "Ball", Vector3.new(1.2, 1.2, 1.2) * s, cf * CFrame.new(math.cos(a) * 4 * s, 8 * s + i * 1.8 * s, math.sin(a) * 4 * s), Color3.fromHSV((i * 0.13) % 1, 0.8, 1), NEON)
	end
	P(m, "Ball", Vector3.new(2.5, 2.5, 2.5) * s, cf * CFrame.new(0, 26 * s, 0), Color3.fromRGB(255, 220, 60), NEON)
end

B.Present = function(m, cf, rng, pal, s)
	local c = Color3.fromHSV(rng:NextNumber(), 0.7, 0.95)
	local w = rng:NextNumber(2.5, 5) * s
	P(m, "Block", Vector3.new(w, w, w), cf * CFrame.new(0, w / 2, 0) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), c)
	P(m, "Block", Vector3.new(w + 0.1, w * 0.2, w * 0.2), cf * CFrame.new(0, w / 2, 0), Color3.fromRGB(255, 230, 80))
	P(m, "Block", Vector3.new(w * 0.2, w + 0.1, w * 0.2), cf * CFrame.new(0, w / 2, 0), Color3.fromRGB(255, 230, 80))
end

B.EasterEgg = function(m, cf, rng, pal, s)
	local c = Color3.fromHSV(rng:NextNumber(), 0.35, 1)
	mesh(P(m, "Block", Vector3.new(3, 4, 3) * s, cf * CFrame.new(0, 2 * s, 0), c))
	mesh(P(m, "Block", Vector3.new(3.1, 0.6, 3.1) * s, cf * CFrame.new(0, 2 * s, 0), Color3.fromHSV(rng:NextNumber(), 0.5, 1)))
end

B.Crater = function(m, cf, rng, pal, s)
	local r = rng:NextNumber(14, 30) * s
	P(m, "Cyl", Vector3.new(0.4, r, r), cf * CFrame.new(0, 0.05, 0) * VERT, vary(pal.Ground, rng, 0.08), Enum.Material.Slate)
	P(m, "Cyl", Vector3.new(1.5, r + 4, r + 4), cf * CFrame.new(0, 0.3, 0) * VERT, vary(pal.Ground2, rng, 0.05), Enum.Material.Slate)
end

B.Rocket = function(m, cf, rng, pal, s)
	P(m, "Cyl", Vector3.new(30, 8, 8) * s, cf * CFrame.new(0, 17 * s, 0) * VERT, Color3.fromRGB(240, 240, 245), Enum.Material.Metal, { Collide = true })
	P(m, "Wedge", Vector3.new(8, 8, 4) * s, cf * CFrame.new(0, 36 * s, -2 * s), Color3.fromRGB(230, 50, 50))
	P(m, "Wedge", Vector3.new(8, 8, 4) * s, cf * CFrame.new(0, 36 * s, 2 * s) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(230, 50, 50))
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2
		P(m, "Wedge", Vector3.new(1, 8, 6) * s, cf * CFrame.Angles(0, a, 0) * CFrame.new(0, 4 * s, 5 * s), Color3.fromRGB(230, 50, 50))
	end
end

B.RainbowArch = function(m, cf, rng, pal, s)
	for band = 0, 5 do
		local c = Color3.fromHSV(band / 6, 0.7, 1)
		local r = (40 - band * 3) * s
		for i = 0, 12 do
			local a = i / 12 * math.pi
			P(m, "Block", Vector3.new(4, 3, 3) * s, cf * CFrame.new(math.cos(a) * r, math.sin(a) * r, 0) * CFrame.Angles(0, 0, a), c, NEON, { Transparency = 0.15 })
		end
	end
end

B.PrismCrystal = function(m, cf, rng, pal, s)
	local h = rng:NextNumber(5, 12) * s
	P(m, "Block", Vector3.new(2.5 * s, h, 2.5 * s), cf * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, 0.78, 0), Color3.fromHSV(rng:NextNumber(), 0.5, 1), Enum.Material.Glass, { Transparency = 0.2 })
end

Decor.Builders = B

-- kinds that need special placement (handled by WorldBuilder)
Decor.Large = { Lake = 90, FrozenLake = 90, Oasis = 70, Temple = 110, Pyramid = 120, Volcano = 160, Hill = 90, Waterfall = 40, Dune = 70 }
Decor.Strips = { Ocean = true, ChocolateRiver = true, LavaRiver = true, NeonGrid = true }
Decor.Sky = { Planet = true, Nebula = true, Star = true, Cloud = true, LightBeam = true, FloatingIsland = true }

function Decor.Build(kind: string, parent, cf, rng, pal, scale)
	local fn = B[kind]
	if not fn then
		return false
	end
	fn(parent, cf, rng, pal, scale or 1)
	return true
end

Decor.Fire = fire
Decor.Smoke = smoke
Decor.Sparkle = sparkle
return Decor
