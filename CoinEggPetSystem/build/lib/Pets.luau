--[[
	Pets
	24 modele petów zbudowane z prymitywów (styl "chibi": duża okrągła głowo-tułów, błyszczące oczy).
	Gatunki: Dog, Cat, Bunny, Bear, Fox, Chick, Penguin, Slime, Dragon, Unicorn, Phoenix, Angel.
	Każdy pet = gatunek + paleta + dodatki (korona, aureola, skrzydła, kryształy, ogień).
	Model: ReplicatedStorage > Assets > Pets > <PetId>, PrimaryPart = Root, przód = -Z.
	Modele można podmienić na własne meshe - wystarczy zachować nazwę i PrimaryPart.
]]

local R = require("./R")
local Parts = require("./Parts")
local Effects = require("./Effects")

local Instance, Vector3, CFrame, Color3, Enum, ColorSequence, ColorSequenceKeypoint =
	R.Instance, R.Vector3, R.CFrame, R.Color3, R.Enum, R.ColorSequence, R.ColorSequenceKeypoint

local Pets = {}

local function rgb(r: number, g: number, b: number): any
	return Color3.fromRGB(r, g, b)
end

local NEON = Enum.Material.Neon
local GLASS = Enum.Material.Glass
local BLACK = rgb(22, 20, 30)
local WHITE = rgb(255, 255, 255)
local BLUSH = rgb(255, 140, 172)
local BODY = Vector3.new(2.5, 2.3, 2.4)
local ORIGIN = Vector3.new(0, 0, 0)

local RAINBOW = {
	rgb(255, 80, 120),
	rgb(255, 160, 60),
	rgb(255, 230, 80),
	rgb(100, 245, 130),
	rgb(70, 190, 255),
	rgb(160, 110, 255),
	rgb(245, 100, 230),
}

-- ===== Elementy wspólne =====

local function body(m: any, p: any, size: any?, center: any?): (any, any)
	local bodySize = size or BODY
	local bodyCenter = center or ORIGIN
	Parts.Ellipsoid(m, "Body", bodySize, bodyCenter, {
		Color = p.Body,
		Material = p.BodyMaterial,
		Transparency = p.BodyTransparency,
		Reflectance = p.Reflectance or 0.04,
		Rainbow = p.BodyRainbow,
	})
	return bodySize, bodyCenter
end

type FaceOptions = {
	Spacing: number?,
	Height: number?,
	EyeSize: number?,
	Size: any?,
	Center: any?,
	ZBias: number?,
	NoCheeks: boolean?,
	Mouth: boolean?,
}

local function face(m: any, p: any, o: FaceOptions)
	local size = o.Size or BODY
	local center = o.Center or ORIGIN
	local spacing = o.Spacing or 0.45
	local height = o.Height or 0.2
	local eyeSize = o.EyeSize or 0.44
	local bias = o.ZBias or 0
	for _, side in { -1, 1 } do
		local x = side * spacing
		local surface = Parts.FrontZ(size, center, x, height)
		local eyeCenter = Vector3.new(x, height, surface + eyeSize * 0.22 + bias)
		Parts.Ball(m, if side < 0 then "EyeL" else "EyeR", eyeSize, eyeCenter, {
			Color = p.Eye or BLACK,
			Reflectance = 0.1,
			Material = p.EyeMaterial,
		})
		Parts.Ball(m, "EyeShine", eyeSize * 0.36, eyeCenter + Vector3.new(eyeSize * 0.12, eyeSize * 0.16, -eyeSize * 0.36), {
			Color = WHITE,
			Material = NEON,
			CastShadow = false,
		})
		Parts.Ball(m, "EyeShineSmall", eyeSize * 0.16, eyeCenter + Vector3.new(-eyeSize * 0.14, -eyeSize * 0.15, -eyeSize * 0.42), {
			Color = WHITE,
			Material = NEON,
			CastShadow = false,
		})
		if not o.NoCheeks then
			local cx, cy = side * (spacing + 0.3), height - 0.36
			Parts.Ellipsoid(m, "Cheek", Vector3.new(0.38, 0.22, 0.16), Vector3.new(cx, cy, Parts.FrontZ(size, center, cx, cy) + 0.05 + bias), {
				Color = p.Cheek or BLUSH,
				Transparency = 0.15,
				CastShadow = false,
			})
		end
	end
	if o.Mouth then
		local my = height - 0.5
		Parts.Ellipsoid(m, "Mouth", Vector3.new(0.2, 0.1, 0.1), Vector3.new(0, my, Parts.FrontZ(size, center, 0, my) + 0.03 + bias), {
			Color = rgb(120, 40, 60),
		})
	end
end

local function feet(m: any, color: any, size: any?)
	local bodySize = size or BODY
	local bottom = -bodySize.Y / 2
	for _, side in { -1, 1 } do
		Parts.Ellipsoid(m, "FootFront", Vector3.new(0.6, 0.38, 0.72), Vector3.new(side * 0.55, bottom + 0.1, -0.5), { Color = color })
		Parts.Ellipsoid(m, "FootBack", Vector3.new(0.58, 0.36, 0.6), Vector3.new(side * 0.64, bottom + 0.14, 0.52), { Color = color })
	end
end

local function pointyEars(m: any, p: any, width: number, height: number, spread: number, tilt: number, size: any?)
	local bodySize = size or BODY
	for _, side in { -1, 1 } do
		local x = side * spread
		local baseY = Parts.TopY(bodySize, ORIGIN, x, 0.05) - 0.24
		local base = CFrame.new(x, baseY, 0.05) * CFrame.Angles(0, 0, -side * math.rad(tilt))
		Parts.Triangle(m, "Ear", width, height, 0.26, base, { Color = p.Ear or p.Body, Rainbow = p.EarRainbow })
		Parts.Triangle(m, "EarInner", width * 0.55, height * 0.62, 0.06, base * CFrame.new(0, 0.1, -0.15), {
			Color = p.Inner or BLUSH,
			Material = p.InnerMaterial,
		})
	end
end

local function crown(m: any, y: number, color: any, gem: any, z: number?)
	local base = Vector3.new(0, y, z or 0.05)
	Parts.VerticalDisc(m, "CrownBase", 0.24, 0.86, base, { Color = color, Reflectance = 0.35 })
	for index = 1, 5 do
		local angle = (index - 1) / 5 * math.pi * 2
		local offset = Vector3.new(math.sin(angle) * 0.36, 0, -math.cos(angle) * 0.36)
		local position = base + Vector3.new(0, 0.2, 0) + offset
		Parts.Block(m, "CrownProng", Vector3.new(0.24, 0.24, 0.08), CFrame.lookAt(position, position + offset) * CFrame.Angles(0, 0, math.rad(45)), {
			Color = color,
			Reflectance = 0.35,
		})
	end
	Parts.Ball(m, "CrownGem", 0.26, base + Vector3.new(0, 0.26, 0), { Color = gem, Material = NEON })
end

local function halo(m: any, y: number, color: any, rainbow: boolean?)
	local count = 12
	for index = 1, count do
		local angle = (index - 1) / count * math.pi * 2
		local cframe = CFrame.new(0, y, 0.12) * CFrame.Angles(math.rad(-12), 0, 0) * CFrame.new(math.cos(angle) * 0.62, 0, math.sin(angle) * 0.62)
		Parts.Ball(m, "Halo", 0.2, cframe, {
			Color = if rainbow then RAINBOW[(index - 1) % #RAINBOW + 1] else color,
			Material = NEON,
			Rainbow = rainbow,
			CastShadow = false,
		})
	end
end

-- Skrzydła z piór: 3 pióra na stronę, rozłożone wachlarzem.
local function featherWings(m: any, colors: { any }, scale: number?, y: number?, rainbow: boolean?, material: any?)
	local s = scale or 1
	for _, side in { -1, 1 } do
		local shoulder = CFrame.new(side * 0.95, y or 0.45, 0.45) * CFrame.Angles(0, side * math.rad(28), 0)
		for index, angle in { 22, 50, 78 } do
			local length = (1.55 - (index - 1) * 0.2) * s
			Parts.Ellipsoid(m, "Feather", Vector3.new(0.16, length, 0.6 * s),
				shoulder * CFrame.Angles(0, 0, -side * math.rad(angle)) * CFrame.new(0, length / 2, 0), {
					Color = colors[(index - 1) % #colors + 1],
					Material = material or NEON,
					Rainbow = rainbow,
					CastShadow = false,
				})
		end
	end
end

local function crystals(m: any, color: any, positions: { any })
	for index, cframe in positions do
		Parts.Crystal(m, "Crystal" .. index, 0.34, 0.85, cframe, { Color = color, Material = NEON, Transparency = 0.12 })
	end
end

local function stars(m: any, color: any, size: any)
	local points = { { 0.6, 0.6, 0 }, { -0.7, 0.3, 0.2 }, { 0.2, -0.5, 0 }, { -0.4, 0.85, 0.3 }, { 0.85, -0.2, 0.4 } }
	for index, point in points do
		local x, y = point[1], point[2]
		Parts.Ball(m, "Star" .. index, 0.14, Vector3.new(x, y, Parts.FrontZ(size, ORIGIN, x, y) + 0.04 + point[3] * 0), {
			Color = color,
			Material = NEON,
			CastShadow = false,
		})
	end
end

-- ===== Gatunki =====

local Species = {}

function Species.Dog(m: any, p: any)
	body(m, p)
	local muzzleY = -0.34
	local muzzleCenter = Vector3.new(0, muzzleY, Parts.FrontZ(BODY, ORIGIN, 0, muzzleY) + 0.2)
	Parts.Ellipsoid(m, "Muzzle", Vector3.new(1.05, 0.66, 0.74), muzzleCenter, { Color = p.Belly })
	Parts.Ellipsoid(m, "Nose", Vector3.new(0.36, 0.24, 0.24), Vector3.new(0, -0.17, muzzleCenter.Z - 0.3), { Color = BLACK, Reflectance = 0.2 })
	Parts.Ellipsoid(m, "Tongue", Vector3.new(0.22, 0.14, 0.12), Vector3.new(0, -0.6, muzzleCenter.Z - 0.2), { Color = rgb(255, 110, 140) })
	face(m, p, { Spacing = 0.46, Height = 0.24 })
	for _, side in { -1, 1 } do
		Parts.Ellipsoid(m, "Ear", Vector3.new(0.48, 1.12, 0.36), CFrame.new(side * 1.1, 0.22, 0.02) * CFrame.Angles(0, 0, side * math.rad(18)), {
			Color = p.Ear,
			Rainbow = p.EarRainbow,
		})
	end
	Parts.Ellipsoid(m, "Tail", Vector3.new(0.32, 0.32, 0.85), CFrame.new(0, 0.25, 1.25) * CFrame.Angles(math.rad(-40), 0, 0), { Color = p.Ear, Rainbow = p.EarRainbow })
	feet(m, p.Belly)
	Parts.Ball(m, "Tag", 0.3, Vector3.new(0, -0.86, Parts.FrontZ(BODY, ORIGIN, 0, -0.86) + 0.02), {
		Color = p.Accent,
		Material = NEON,
		Rainbow = p.AccentRainbow,
	})
end

function Species.Cat(m: any, p: any)
	local size = Vector3.new(2.5, 2.25, 2.4)
	body(m, p, size)
	face(m, p, { Spacing = 0.46, Height = 0.2, Size = size })
	for _, side in { -1, 1 } do
		local x, y = side * 0.17, -0.3
		Parts.Ellipsoid(m, "Pad", Vector3.new(0.42, 0.32, 0.26), Vector3.new(x, y, Parts.FrontZ(size, ORIGIN, x, y) + 0.06), { Color = p.Belly })
		for index = 1, 2 do
			local wy = -0.26 + (index - 1) * 0.12
			local wx = side * 0.66
			Parts.Block(m, "Whisker", Vector3.new(0.5, 0.035, 0.035),
				CFrame.new(wx, wy, Parts.FrontZ(size, ORIGIN, wx, wy) - 0.02) * CFrame.Angles(0, -side * math.rad(18), side * math.rad(if index == 1 then -10 else 10)), {
					Color = p.Whisker or rgb(60, 50, 70),
					CastShadow = false,
				})
		end
	end
	Parts.Ellipsoid(m, "Nose", Vector3.new(0.22, 0.14, 0.12), Vector3.new(0, -0.15, Parts.FrontZ(size, ORIGIN, 0, -0.15) - 0.02), { Color = p.NoseColor or BLUSH })
	pointyEars(m, p, 0.8, 0.84, 0.62, 16, size)
	Parts.Ellipsoid(m, "Tail", Vector3.new(0.3, 1.05, 0.3), CFrame.new(0.32, 0.15, 1.22) * CFrame.Angles(math.rad(25), 0, math.rad(-20)), { Color = p.Body })
	Parts.Ellipsoid(m, "TailTip", Vector3.new(0.36, 0.5, 0.36), CFrame.new(0.52, 0.7, 1.42) * CFrame.Angles(math.rad(25), 0, math.rad(-20)), {
		Color = p.Accent,
		Material = p.AccentMaterial,
	})
	feet(m, p.Belly, size)
	if p.Stripes then
		for index = -1, 1 do
			local x, y = index * 0.2, 0.78
			Parts.Ellipsoid(m, "Stripe", Vector3.new(0.12, 0.34, 0.12), CFrame.new(x, y, Parts.FrontZ(size, ORIGIN, x, y) + 0.04) * CFrame.Angles(math.rad(-35), 0, 0), {
				Color = p.Stripes,
				Material = p.StripeMaterial,
			})
		end
	end
end

function Species.Bunny(m: any, p: any)
	local size = Vector3.new(2.4, 2.25, 2.35)
	body(m, p, size)
	face(m, p, { Spacing = 0.42, Height = 0.2, Size = size })
	for _, side in { -1, 1 } do
		local x, y = side * 0.16, -0.3
		Parts.Ellipsoid(m, "Pad", Vector3.new(0.4, 0.3, 0.24), Vector3.new(x, y, Parts.FrontZ(size, ORIGIN, x, y) + 0.06), { Color = p.Belly })
		local base = CFrame.new(side * 0.42, 0.86, 0.12) * CFrame.Angles(math.rad(-6), 0, -side * math.rad(12))
		Parts.Ellipsoid(m, "Ear", Vector3.new(0.5, 1.6, 0.32), base * CFrame.new(0, 0.72, 0), { Color = p.Ear, Rainbow = p.EarRainbow })
		Parts.Ellipsoid(m, "EarInner", Vector3.new(0.28, 1.15, 0.12), base * CFrame.new(0, 0.74, -0.13), { Color = p.Inner or BLUSH })
	end
	Parts.Ball(m, "Nose", 0.2, Vector3.new(0, -0.13, Parts.FrontZ(size, ORIGIN, 0, -0.13) - 0.03), { Color = p.Inner or BLUSH })
	Parts.Block(m, "Teeth", Vector3.new(0.22, 0.17, 0.06), Vector3.new(0, -0.48, Parts.FrontZ(size, ORIGIN, 0, -0.48) - 0.01), { Color = WHITE })
	Parts.Ball(m, "Tail", 0.72, Vector3.new(0, -0.35, 1.16), { Color = p.Tail or WHITE })
	feet(m, p.Belly, size)
end

function Species.Bear(m: any, p: any)
	local size = Vector3.new(2.6, 2.35, 2.45)
	body(m, p, size)
	face(m, p, { Spacing = 0.48, Height = 0.26, Size = size })
	local muzzleY = -0.32
	local muzzle = Vector3.new(0, muzzleY, Parts.FrontZ(size, ORIGIN, 0, muzzleY) + 0.2)
	Parts.Ellipsoid(m, "Muzzle", Vector3.new(1.04, 0.72, 0.64), muzzle, { Color = p.Belly })
	Parts.Ellipsoid(m, "Nose", Vector3.new(0.42, 0.27, 0.24), Vector3.new(0, -0.15, muzzle.Z - 0.26), { Color = p.NoseColor or BLACK, Reflectance = 0.2 })
	for _, side in { -1, 1 } do
		local x = side * 0.82
		local y = Parts.TopY(size, ORIGIN, x, 0.05) - 0.1
		Parts.Ball(m, "Ear", 0.76, Vector3.new(x, y, 0.05), { Color = p.Ear or p.Body })
		Parts.Ball(m, "EarInner", 0.44, Vector3.new(x, y, -0.16), { Color = p.Inner })
	end
	Parts.Ball(m, "Tail", 0.46, Vector3.new(0, -0.35, 1.25), { Color = p.Body })
	feet(m, p.Belly, size)
	if p.Crystals then
		crystals(m, p.Crystals, {
			CFrame.new(0, 1.05, 0.55) * CFrame.Angles(math.rad(25), 0, 0),
			CFrame.new(-0.45, 0.85, 0.75) * CFrame.Angles(math.rad(30), 0, math.rad(25)),
			CFrame.new(0.45, 0.85, 0.75) * CFrame.Angles(math.rad(30), 0, math.rad(-25)),
		})
	end
end

function Species.Fox(m: any, p: any)
	body(m, p)
	face(m, p, { Spacing = 0.46, Height = 0.22, NoCheeks = true })
	for _, side in { -1, 1 } do
		local x, y = side * 0.5, -0.38
		Parts.Ellipsoid(m, "Cheek", Vector3.new(0.75, 0.55, 0.5), Vector3.new(x, y, Parts.FrontZ(BODY, ORIGIN, x, y) + 0.18), { Color = p.Belly })
	end
	local snoutY = -0.3
	local snout = Vector3.new(0, snoutY, Parts.FrontZ(BODY, ORIGIN, 0, snoutY) + 0.06)
	Parts.Ellipsoid(m, "Snout", Vector3.new(0.72, 0.46, 0.85), snout, { Color = p.Belly })
	Parts.Ball(m, "Nose", 0.26, Vector3.new(0, -0.2, snout.Z - 0.4), { Color = BLACK, Reflectance = 0.2 })
	pointyEars(m, p, 0.86, 1.02, 0.6, 14)
	local tailCFrame = CFrame.new(0, 0.22, 1.42) * CFrame.Angles(math.rad(-35), 0, 0)
	Parts.Ellipsoid(m, "Tail", Vector3.new(0.95, 0.95, 1.9), tailCFrame, { Color = p.Body })
	local tip = Parts.Ellipsoid(m, "TailTip", Vector3.new(0.8, 0.8, 0.85), tailCFrame * CFrame.new(0, 0, 0.78), {
		Color = p.TailTip or WHITE,
		Material = p.TailTipMaterial,
	})
	feet(m, p.Feet or p.Body)
	if p.Fire then
		Effects.Fire(tip, p.Fire, 14)
	end
end

function Species.Chick(m: any, p: any)
	local size = Vector3.new(2.3, 2.2, 2.3)
	body(m, p, size)
	face(m, p, { Spacing = 0.44, Height = 0.26, Size = size })
	local beakY = -0.06
	local beakZ = Parts.FrontZ(size, ORIGIN, 0, beakY)
	Parts.Ellipsoid(m, "BeakTop", Vector3.new(0.52, 0.26, 0.56), Vector3.new(0, beakY, beakZ - 0.06), { Color = p.Beak })
	Parts.Ellipsoid(m, "BeakBottom", Vector3.new(0.38, 0.16, 0.4), Vector3.new(0, beakY - 0.16, beakZ - 0.01), { Color = p.BeakDark or p.Beak })
	for _, side in { -1, 1 } do
		Parts.Ellipsoid(m, "Wing", Vector3.new(0.34, 0.95, 0.78), CFrame.new(side * 1.1, -0.15, 0.12) * CFrame.Angles(0, 0, side * math.rad(28)), { Color = p.Wing })
		Parts.Ellipsoid(m, "Foot", Vector3.new(0.5, 0.18, 0.62), Vector3.new(side * 0.42, -1.12, -0.35), { Color = p.Beak })
	end
	for index, angle in { -28, 0, 28 } do
		Parts.Ellipsoid(m, "Tuft" .. index, Vector3.new(0.18, 0.6, 0.18), CFrame.new(0, 1.12, 0.05) * CFrame.Angles(0, 0, math.rad(angle)) * CFrame.new(0, 0.26, 0), {
			Color = p.Tuft or p.Wing,
			Material = p.TuftMaterial,
		})
	end
	Parts.Ellipsoid(m, "TailFeathers", Vector3.new(0.6, 0.3, 0.5), CFrame.new(0, -0.1, 1.15) * CFrame.Angles(math.rad(-30), 0, 0), { Color = p.Wing })
end

function Species.Penguin(m: any, p: any)
	local size = Vector3.new(2.3, 2.6, 2.2)
	body(m, p, size)
	local bellyCenter = Vector3.new(0, -0.35, Parts.FrontZ(size, ORIGIN, 0, -0.35) + 0.36)
	Parts.Ellipsoid(m, "Belly", Vector3.new(1.75, 1.8, 0.8), bellyCenter, { Color = p.Belly })
	for _, side in { -1, 1 } do
		local x, y = side * 0.36, 0.42
		Parts.Ellipsoid(m, "FacePatch", Vector3.new(0.7, 0.78, 0.5), Vector3.new(x, y, Parts.FrontZ(size, ORIGIN, x, y) + 0.18), { Color = p.Belly })
	end
	face(m, p, { Spacing = 0.38, Height = 0.44, Size = size, ZBias = -0.06 })
	Parts.Ellipsoid(m, "Beak", Vector3.new(0.48, 0.24, 0.5), Vector3.new(0, 0.1, Parts.FrontZ(size, ORIGIN, 0, 0.1) - 0.12), { Color = p.Beak })
	for _, side in { -1, 1 } do
		Parts.Ellipsoid(m, "Flipper", Vector3.new(0.26, 1.15, 0.62), CFrame.new(side * 1.12, -0.25, 0.05) * CFrame.Angles(0, 0, side * math.rad(22)), { Color = p.Body })
		Parts.Ellipsoid(m, "Foot", Vector3.new(0.6, 0.2, 0.72), Vector3.new(side * 0.45, -1.3, -0.28), { Color = p.Beak })
	end
	if p.Scarf then
		Parts.VerticalDisc(m, "Scarf", 0.28, 2.05, Vector3.new(0, -0.1, 0.02), { Color = p.Scarf, Material = p.ScarfMaterial })
	end
end

function Species.Slime(m: any, p: any)
	local size = Vector3.new(2.8, 2.0, 2.7)
	local center = Vector3.new(0, -0.3, 0)
	local glassProps = {
		Color = p.Body,
		Material = GLASS,
		Transparency = 0.22,
		Reflectance = 0.2,
		Rainbow = p.BodyRainbow,
	}
	Parts.Ellipsoid(m, "Body", size, center, glassProps)
	Parts.Ellipsoid(m, "Drip", Vector3.new(1.05, 1.05, 1.05), Vector3.new(0.1, 0.62, 0.15), glassProps)
	-- świecące "serce" w dolnej, tylnej części galaretki (nie zasłania oczu)
	Parts.Ellipsoid(m, "Core", Vector3.new(1.2, 0.7, 1.1), Vector3.new(0, -0.78, 0.38), {
		Color = p.Core,
		Material = NEON,
		Transparency = 0.1,
		Rainbow = p.CoreRainbow,
	})
	face(m, p, { Spacing = 0.52, Height = -0.08, Size = size, Center = center, Mouth = true })
	for index, position in { Vector3.new(0.6, 0.0, 0.5), Vector3.new(-0.55, -0.55, 0.4), Vector3.new(0.2, 0.75, 0.2) } do
		Parts.Ball(m, "Bubble" .. index, 0.26 - index * 0.04, position, { Color = WHITE, Transparency = 0.35, CastShadow = false })
	end
	if p.Crystals then
		crystals(m, p.Crystals, {
			CFrame.new(0, 1.02, 0.25),
			CFrame.new(-0.42, 0.76, 0.35) * CFrame.Angles(0, 0, math.rad(30)),
			CFrame.new(0.42, 0.74, 0.3) * CFrame.Angles(0, 0, math.rad(-30)),
		})
	end
end

function Species.Dragon(m: any, p: any)
	body(m, p)
	face(m, p, { Spacing = 0.48, Height = 0.3, EyeSize = 0.42 })
	local snoutY = -0.3
	local snout = Vector3.new(0, snoutY, Parts.FrontZ(BODY, ORIGIN, 0, snoutY) + 0.22)
	Parts.Ellipsoid(m, "Snout", Vector3.new(1.15, 0.72, 0.9), snout, { Color = p.Belly })
	for _, side in { -1, 1 } do
		Parts.Ball(m, "Nostril", 0.12, Vector3.new(side * 0.2, -0.16, snout.Z - 0.42), { Color = BLACK })
		Parts.Ellipsoid(m, "Horn", Vector3.new(0.26, 0.95, 0.26), CFrame.new(side * 0.5, 1.12, 0.2) * CFrame.Angles(math.rad(28), 0, -side * math.rad(14)), {
			Color = p.Horn,
			Material = p.HornMaterial,
		})
		local shoulder = CFrame.new(side * 0.95, 0.55, 0.55) * CFrame.Angles(0, side * math.rad(25), 0)
		Parts.Ellipsoid(m, "WingA", Vector3.new(0.12, 1.55, 1.05), shoulder * CFrame.Angles(0, 0, -side * math.rad(55)) * CFrame.new(0, 0.72, 0), {
			Color = p.Wing,
			Material = p.WingMaterial,
			Rainbow = p.WingRainbow,
		})
		Parts.Ellipsoid(m, "WingB", Vector3.new(0.12, 1.15, 0.9), shoulder * CFrame.Angles(0, 0, -side * math.rad(95)) * CFrame.new(0, 0.52, 0.12), {
			Color = p.Wing2 or p.Wing,
			Material = p.WingMaterial,
			Rainbow = p.WingRainbow,
		})
		Parts.Ellipsoid(m, "WingBone", Vector3.new(0.2, 1.65, 0.2), shoulder * CFrame.Angles(0, 0, -side * math.rad(55)) * CFrame.new(0, 0.78, -0.5), { Color = p.Horn })
	end
	for index, position in { Vector3.new(0, 1.1, 0.32), Vector3.new(0, 0.86, 0.84), Vector3.new(0, 0.42, 1.14) } do
		Parts.Block(m, "Spike" .. index, Vector3.new(0.12, 0.36, 0.36), CFrame.new(position) * CFrame.Angles(math.rad(45), 0, 0), {
			Color = if p.SpikeRainbow then RAINBOW[index * 2] else p.Spike,
			Material = NEON,
			Rainbow = p.SpikeRainbow,
		})
	end
	local tail = CFrame.new(0, -0.55, 1.3) * CFrame.Angles(math.rad(-15), 0, 0)
	Parts.Ellipsoid(m, "Tail", Vector3.new(0.42, 0.42, 1.3), tail, { Color = p.Body })
	Parts.Block(m, "TailTip", Vector3.new(0.12, 0.42, 0.42), tail * CFrame.new(0, 0, 0.72) * CFrame.Angles(math.rad(45), 0, 0), {
		Color = p.Spike,
		Material = NEON,
		Rainbow = p.SpikeRainbow,
	})
	feet(m, p.Belly)
end

function Species.Unicorn(m: any, p: any)
	body(m, p)
	face(m, p, { Spacing = 0.46, Height = 0.26 })
	local snoutY = -0.36
	local snout = Vector3.new(0, snoutY, Parts.FrontZ(BODY, ORIGIN, 0, snoutY) + 0.22)
	Parts.Ellipsoid(m, "Snout", Vector3.new(1.0, 0.72, 0.82), snout, { Color = p.Snout })
	for _, side in { -1, 1 } do
		Parts.Ball(m, "Nostril", 0.11, Vector3.new(side * 0.2, -0.3, snout.Z - 0.38), { Color = rgb(150, 90, 110) })
	end
	local hornBase = CFrame.new(0, 0.98, -0.42) * CFrame.Angles(math.rad(-22), 0, 0)
	Parts.Ellipsoid(m, "Horn", Vector3.new(0.3, 1.3, 0.3), hornBase * CFrame.new(0, 0.62, 0), { Color = p.Horn, Material = NEON })
	for index = 1, 2 do
		Parts.Cylinder(m, "HornRing" .. index, 0.06, 0.3 - index * 0.06, hornBase * CFrame.new(0, 0.3 + index * 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Color = p.HornRing or rgb(255, 170, 40),
			CastShadow = false,
		})
	end
	pointyEars(m, p, 0.5, 0.62, 0.66, 22)
	local maneColors = p.Mane
	local manePoints = {
		{ Vector3.new(0, 1.06, 0.18), 0.68 },
		{ Vector3.new(0, 0.98, 0.6), 0.66 },
		{ Vector3.new(0, 0.74, 0.96), 0.62 },
		{ Vector3.new(0, 0.36, 1.16), 0.58 },
		{ Vector3.new(0, -0.04, 1.22), 0.52 },
	}
	for index, point in manePoints do
		Parts.Ball(m, "Mane" .. index, point[2], point[1], {
			Color = maneColors[(index - 1) % #maneColors + 1],
			Material = p.ManeMaterial,
			Rainbow = p.ManeRainbow,
		})
	end
	for index, position in { Vector3.new(0, -0.45, 1.3), Vector3.new(0.12, -0.78, 1.46), Vector3.new(0.22, -1.02, 1.42) } do
		Parts.Ball(m, "TailPuff" .. index, 0.58 - index * 0.06, position, {
			Color = maneColors[(index + 1) % #maneColors + 1],
			Material = p.ManeMaterial,
			Rainbow = p.ManeRainbow,
		})
	end
	feet(m, p.Hoof or p.Body)
	if p.Crown then
		crown(m, 1.18, p.Crown, p.CrownGem or WHITE, 0.32)
	end
	if p.Wings then
		featherWings(m, p.Wings, 0.95, 0.55, false, NEON)
	end
end

function Species.Phoenix(m: any, p: any)
	local size = Vector3.new(2.3, 2.25, 2.3)
	body(m, p, size)
	face(m, p, { Spacing = 0.44, Height = 0.28, Size = size })
	local beakZ = Parts.FrontZ(size, ORIGIN, 0, -0.06)
	Parts.Ellipsoid(m, "BeakTop", Vector3.new(0.48, 0.3, 0.58), Vector3.new(0, -0.06, beakZ - 0.1), { Color = p.Beak })
	Parts.Ellipsoid(m, "BeakBottom", Vector3.new(0.34, 0.16, 0.4), Vector3.new(0, -0.24, beakZ - 0.02), { Color = p.Beak })
	for index, angle in { -24, 0, 24 } do
		Parts.Ellipsoid(m, "Crest" .. index, Vector3.new(0.16, 0.9, 0.34), CFrame.new(0, 1.05, 0.15) * CFrame.Angles(math.rad(-30), 0, math.rad(angle)) * CFrame.new(0, 0.4, 0), {
			Color = p.Crest,
			Material = NEON,
			Rainbow = p.FeatherRainbow,
		})
	end
	featherWings(m, p.Wing, 1.05, 0.4, p.FeatherRainbow, NEON)
	for index, yaw in { -22, 0, 22 } do
		local length = if index == 2 then 1.9 else 1.5
		Parts.Ellipsoid(m, "TailFeather" .. index, Vector3.new(0.24, 0.3, length),
			CFrame.new(0, -0.3, 1.0) * CFrame.Angles(math.rad(-20), math.rad(yaw), 0) * CFrame.new(0, 0, length / 2), {
				Color = p.Tail[(index - 1) % #p.Tail + 1],
				Material = NEON,
				Rainbow = p.FeatherRainbow,
			})
	end
	for _, side in { -1, 1 } do
		Parts.Ellipsoid(m, "Foot", Vector3.new(0.42, 0.18, 0.52), Vector3.new(side * 0.4, -1.14, -0.3), { Color = p.Beak })
	end
	if p.Crown then
		crown(m, 1.2, p.Crown, p.CrownGem or WHITE, -0.05)
	end
	local bodyPart = m:FindFirstChild("Body")
	if bodyPart and p.Fire then
		Effects.Fire(bodyPart, p.Fire, 10)
	end
end

function Species.Angel(m: any, p: any)
	body(m, p)
	face(m, p, { Spacing = 0.46, Height = 0.2 })
	Parts.Ellipsoid(m, "Nose", Vector3.new(0.2, 0.13, 0.12), Vector3.new(0, -0.14, Parts.FrontZ(BODY, ORIGIN, 0, -0.14) - 0.02), { Color = p.NoseColor or BLUSH })
	pointyEars(m, p, 0.76, 0.8, 0.62, 16)
	halo(m, 1.78, p.Halo, p.HaloRainbow)
	featherWings(m, p.Wing, 1.15, 0.45, p.WingRainbow, p.WingMaterial or NEON)
	if p.DoubleWings then
		featherWings(m, p.Wing, 0.8, -0.25, p.WingRainbow, p.WingMaterial or NEON)
	end
	Parts.Ellipsoid(m, "Tail", Vector3.new(0.28, 0.9, 0.28), CFrame.new(0, -0.3, 1.22) * CFrame.Angles(math.rad(35), 0, 0), { Color = p.Body })
	feet(m, p.Belly or p.Body)
end

-- ===== Definicje 24 petów =====

local DEFINITIONS = {
	-- GOLDEN EGG
	GoldenPup = { Species = "Dog", Body = rgb(255, 204, 72), Belly = rgb(255, 242, 206), Ear = rgb(222, 140, 34), Accent = rgb(255, 250, 214) },
	HoneyCat = { Species = "Cat", Body = rgb(255, 178, 58), Belly = rgb(255, 242, 210), Ear = rgb(238, 146, 38), Inner = rgb(255, 166, 176), Accent = rgb(214, 112, 22), Stripes = rgb(214, 112, 22) },
	SunnyChick = { Species = "Chick", Body = rgb(255, 224, 64), Beak = rgb(255, 146, 34), BeakDark = rgb(232, 110, 20), Wing = rgb(255, 196, 40), Tuft = rgb(255, 244, 150), TuftMaterial = NEON },
	AmberBear = { Species = "Bear", Body = rgb(206, 126, 42), Belly = rgb(255, 214, 152), Inner = rgb(255, 184, 126), NoseColor = rgb(70, 36, 16) },
	BlazeFox = { Species = "Fox", Body = rgb(255, 112, 30), Belly = rgb(255, 246, 232), Ear = rgb(255, 96, 22), Inner = rgb(70, 22, 10), Feet = rgb(70, 30, 20), TailTip = rgb(255, 214, 90), TailTipMaterial = NEON, Fire = ColorSequence.new(rgb(255, 220, 80), rgb(255, 70, 20)) },
	GildedDragon = { Species = "Dragon", Body = rgb(255, 196, 42), Belly = rgb(255, 242, 176), Horn = rgb(255, 252, 230), HornMaterial = NEON, Wing = rgb(255, 150, 24), Wing2 = rgb(255, 120, 10), Spike = rgb(255, 120, 0) },
	RoyalUnicorn = { Species = "Unicorn", Body = rgb(255, 250, 246), Snout = rgb(255, 222, 232), Horn = rgb(255, 214, 70), Ear = rgb(255, 250, 246), Inner = rgb(255, 190, 210), Mane = { rgb(150, 64, 224), rgb(196, 110, 255), rgb(255, 214, 90) }, Hoof = rgb(255, 214, 120), Crown = rgb(255, 206, 60), CrownGem = rgb(220, 60, 120) },
	CrownPhoenix = { Species = "Phoenix", Body = rgb(255, 92, 44), Beak = rgb(255, 214, 80), Crest = rgb(255, 232, 96), Wing = { rgb(255, 176, 40), rgb(255, 120, 30), rgb(255, 70, 40) }, Tail = { rgb(255, 210, 60), rgb(255, 80, 40), rgb(255, 210, 60) }, Crown = rgb(255, 206, 60), CrownGem = rgb(255, 255, 230), Fire = ColorSequence.new(rgb(255, 230, 120), rgb(255, 60, 30)) },

	-- TURQUOISE EGG
	AquaPenguin = { Species = "Penguin", Body = rgb(26, 116, 140), Belly = rgb(246, 255, 255), Beak = rgb(255, 172, 52), Scarf = rgb(60, 240, 230), ScarfMaterial = NEON },
	LagoonBunny = { Species = "Bunny", Body = rgb(126, 232, 226), Belly = rgb(246, 255, 255), Ear = rgb(126, 232, 226), Inner = rgb(255, 176, 206), Tail = rgb(246, 255, 255) },
	CrystalSlime = { Species = "Slime", Body = rgb(110, 250, 240), Core = rgb(20, 200, 212), Crystals = rgb(200, 255, 255) },
	FrostCat = { Species = "Cat", Body = rgb(214, 246, 255), Belly = rgb(255, 255, 255), Ear = rgb(160, 224, 255), Inner = rgb(120, 206, 255), InnerMaterial = NEON, Accent = rgb(110, 210, 255), AccentMaterial = NEON, Stripes = rgb(90, 190, 255), StripeMaterial = NEON, NoseColor = rgb(120, 200, 255) },
	GlacierBear = { Species = "Bear", Body = rgb(176, 236, 255), Belly = rgb(246, 255, 255), Inner = rgb(100, 204, 244), Crystals = rgb(120, 240, 255) },
	TidalDragon = { Species = "Dragon", Body = rgb(22, 160, 204), Belly = rgb(156, 250, 240), Horn = rgb(236, 255, 255), HornMaterial = NEON, Wing = rgb(0, 222, 212), Wing2 = rgb(0, 176, 200), WingMaterial = NEON, Spike = rgb(120, 255, 240) },
	AbyssAngel = { Species = "Angel", Body = rgb(34, 42, 86), Belly = rgb(52, 64, 120), Ear = rgb(34, 42, 86), Inner = rgb(0, 232, 255), InnerMaterial = NEON, Eye = rgb(0, 236, 255), EyeMaterial = NEON, Halo = rgb(0, 236, 255), Wing = { rgb(40, 62, 126), rgb(0, 200, 240), rgb(40, 62, 126) }, Cheek = rgb(0, 200, 240) },
	AuroraPhoenix = { Species = "Phoenix", Body = rgb(60, 220, 200), Beak = rgb(240, 250, 255), Crest = rgb(160, 255, 230), Wing = { rgb(120, 255, 200), rgb(140, 120, 255), rgb(255, 120, 220) }, Tail = { rgb(140, 120, 255), rgb(120, 255, 200), rgb(255, 120, 220) }, Fire = ColorSequence.new(rgb(140, 255, 230), rgb(150, 110, 255)) },

	-- RAINBOW EGG
	PrismSlime = { Species = "Slime", Body = rgb(255, 204, 250), Core = rgb(255, 120, 220), CoreRainbow = true },
	CandyBunny = { Species = "Bunny", Body = rgb(255, 196, 228), Belly = rgb(255, 255, 255), Ear = rgb(172, 222, 255), Inner = rgb(255, 150, 204), Tail = rgb(255, 255, 255) },
	NeonFox = { Species = "Fox", Body = rgb(142, 72, 255), Belly = rgb(255, 214, 246), Ear = rgb(142, 72, 255), Inner = rgb(0, 236, 255), InnerMaterial = NEON, Feet = rgb(60, 30, 120), TailTip = rgb(255, 100, 230), TailTipMaterial = NEON },
	SpectrumPup = { Species = "Dog", Body = rgb(255, 255, 255), Belly = rgb(255, 236, 250), Ear = rgb(255, 120, 220), EarRainbow = true, Accent = rgb(120, 220, 255), AccentRainbow = true },
	CosmicCat = { Species = "Cat", Body = rgb(46, 34, 100), Belly = rgb(84, 68, 160), Ear = rgb(46, 34, 100), Inner = rgb(255, 110, 230), InnerMaterial = NEON, Accent = rgb(110, 240, 255), AccentMaterial = NEON, Stripes = rgb(110, 240, 255), StripeMaterial = NEON, Whisker = rgb(210, 220, 255), Stars = rgb(255, 255, 255) },
	RainbowDragon = { Species = "Dragon", Body = rgb(255, 136, 206), Belly = rgb(255, 236, 250), Horn = rgb(255, 255, 255), HornMaterial = NEON, Wing = rgb(140, 170, 255), WingMaterial = NEON, WingRainbow = true, Spike = rgb(255, 230, 90), SpikeRainbow = true },
	CelestialUnicorn = { Species = "Unicorn", Body = rgb(232, 240, 255), Snout = rgb(214, 226, 255), Horn = rgb(255, 255, 255), Ear = rgb(232, 240, 255), Inner = rgb(190, 200, 255), Mane = { rgb(255, 170, 220), rgb(170, 200, 255), rgb(170, 255, 220), rgb(255, 240, 170) }, ManeMaterial = NEON, Hoof = rgb(200, 210, 255), Wings = { rgb(255, 255, 255), rgb(220, 230, 255), rgb(255, 240, 250) } },
	PrismSeraph = { Species = "Angel", Body = rgb(255, 252, 255), Belly = rgb(255, 240, 252), Ear = rgb(255, 252, 255), Inner = rgb(255, 150, 230), Halo = rgb(255, 230, 120), HaloRainbow = true, Wing = { rgb(255, 120, 200), rgb(120, 200, 255), rgb(255, 230, 120) }, WingRainbow = true, DoubleWings = true },
}
Pets.Definitions = DEFINITIONS

local RAINBOW_SEQUENCE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, rgb(255, 79, 216)),
	ColorSequenceKeypoint.new(0.25, rgb(63, 169, 255)),
	ColorSequenceKeypoint.new(0.5, rgb(61, 255, 154)),
	ColorSequenceKeypoint.new(0.75, rgb(255, 225, 77)),
	ColorSequenceKeypoint.new(1, rgb(255, 123, 61)),
})

-- Efekty zależne od rzadkości (widoczne tylko w świecie, nie w ViewportFrame).
local function addRarityEffects(model: any, rarity: any)
	local bodyPart = model:FindFirstChild("Body")
	if not bodyPart or rarity.Order < 5 then
		return
	end
	if rarity.Animated then
		Effects.Sparkles(bodyPart, RAINBOW_SEQUENCE, { Rate = 9, Size = 0.5, Surface = true })
	elseif rarity.Id == "Secret" then
		Effects.Aura(bodyPart, ColorSequence.new(rgb(30, 30, 40), rgb(120, 0, 30)))
		Effects.Sparkles(bodyPart, rgb(255, 255, 255), { Rate = 5, Size = 0.4, Surface = true })
	else
		Effects.Sparkles(bodyPart, rarity.Color, { Rate = if rarity.Order >= 6 then 7 else 4, Size = 0.42, Surface = true })
	end
end

function Pets.BuildPet(petId: string, context: any): any
	local definition = DEFINITIONS[petId]
	assert(definition, "No visual definition for pet " .. petId)
	local builder = Species[definition.Species]
	assert(builder, "Unknown species " .. tostring(definition.Species))
	local config = context.PetConfig.Pets[petId]
	local model = Parts.Model(config and config.Model or petId)
	model:SetAttribute("PetId", petId)
	model:SetAttribute("Species", definition.Species)
	Parts.Root(model)
	builder(model, definition)
	if definition.Stars then
		stars(model, definition.Stars, Vector3.new(2.5, 2.25, 2.4))
	end
	if config then
		addRarityEffects(model, context.RarityConfig.Rarities[config.Rarity])
	end
	model.WorldPivot = CFrame.new()
	return model
end

function Pets.Build(context: any): any
	local folder = Instance.new("Folder")
	folder.Name = "Pets"
	local ids = {}
	for petId in context.PetConfig.Pets do
		table.insert(ids, petId)
	end
	table.sort(ids)
	for _, petId in ids do
		Pets.BuildPet(petId, context).Parent = folder
	end
	return folder
end

return Pets
