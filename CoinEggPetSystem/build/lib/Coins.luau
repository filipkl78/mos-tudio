--[[
	Coins
	Modele 3D monet wg załączonego wzoru: fasetowany, świecący rant, wewnętrzny pierścień,
	wypukła korona z klejnotem, gradientowa tarcza (SurfaceGui), iskierki i poświata (PointLight).
	Moneta stoi pionowo, oś tarczy = X (klient obraca ją wokół osi Y).
]]

local R = require("./R")
local Parts = require("./Parts")
local Effects = require("./Effects")

local Instance, Vector3, Vector2, CFrame, Color3, Enum, UDim, UDim2 =
	R.Instance, R.Vector3, R.Vector2, R.CFrame, R.Color3, R.Enum, R.UDim, R.UDim2
local ColorSequence, ColorSequenceKeypoint = R.ColorSequence, R.ColorSequenceKeypoint

local Coins = {}

local RIM_SEGMENTS = 10
local RIM_RADIUS = 1.42

local function rgb(r: number, g: number, b: number): any
	return Color3.fromRGB(r, g, b)
end

local function gradient3(a: any, b: any, c: any): any
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, a),
		ColorSequenceKeypoint.new(0.5, b),
		ColorSequenceKeypoint.new(1, c),
	})
end

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, rgb(255, 79, 216)),
	ColorSequenceKeypoint.new(0.2, rgb(150, 92, 255)),
	ColorSequenceKeypoint.new(0.4, rgb(63, 169, 255)),
	ColorSequenceKeypoint.new(0.6, rgb(61, 255, 154)),
	ColorSequenceKeypoint.new(0.8, rgb(255, 225, 77)),
	ColorSequenceKeypoint.new(1, rgb(255, 123, 61)),
})
Coins.Rainbow = RAINBOW

local RAINBOW_HUES = {
	rgb(255, 70, 120),
	rgb(255, 140, 60),
	rgb(255, 225, 70),
	rgb(120, 255, 110),
	rgb(50, 240, 200),
	rgb(60, 170, 255),
	rgb(120, 110, 255),
	rgb(200, 90, 255),
	rgb(255, 90, 220),
	rgb(255, 120, 160),
}

local PALETTES = {
	Gold = {
		ModelName = "GoldCoin",
		Face = rgb(255, 186, 28),
		FaceGradient = gradient3(rgb(255, 242, 160), rgb(255, 190, 20), rgb(214, 116, 0)),
		Ring = rgb(255, 232, 130),
		Rim = rgb(255, 206, 64),
		RimAlt = rgb(255, 164, 18),
		Crown = rgb(255, 238, 160),
		Gem = rgb(255, 252, 214),
		Light = rgb(255, 196, 70),
		Sparkle = ColorSequence.new(rgb(255, 250, 200), rgb(255, 200, 60)),
		Rainbow = false,
	},
	Turquoise = {
		ModelName = "TurquoiseCoin",
		Face = rgb(36, 214, 212),
		FaceGradient = gradient3(rgb(214, 255, 252), rgb(48, 228, 222), rgb(0, 132, 160)),
		Ring = rgb(180, 255, 250),
		Rim = rgb(70, 244, 234),
		RimAlt = rgb(16, 186, 200),
		Crown = rgb(214, 255, 252),
		Gem = rgb(235, 255, 255),
		Light = rgb(70, 240, 230),
		Sparkle = ColorSequence.new(rgb(230, 255, 255), rgb(60, 240, 230)),
		Rainbow = false,
	},
	Rainbow = {
		ModelName = "RainbowCoin",
		Face = rgb(214, 128, 255),
		FaceGradient = RAINBOW,
		Ring = rgb(255, 255, 255),
		Rim = rgb(255, 120, 220),
		RimAlt = rgb(120, 200, 255),
		Crown = rgb(255, 255, 255),
		Gem = rgb(255, 255, 255),
		Light = rgb(220, 140, 255),
		Sparkle = RAINBOW,
		Rainbow = true,
	},
}

-- Gradientowa tarcza po obu stronach monety.
local function addFaceGradient(part: any, palette: any)
	for _, face in { Enum.NormalId.Right, Enum.NormalId.Left } do
		local surface = Instance.new("SurfaceGui")
		surface.Name = "Face" .. face.Name
		surface.Face = face
		surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		surface.PixelsPerStud = 60
		surface.LightInfluence = 0.35
		surface.Brightness = 1.6
		surface.ZOffset = 1
		surface.Adornee = part
		local disc = Instance.new("Frame")
		disc.Name = "Disc"
		disc.AnchorPoint = Vector2.new(0.5, 0.5)
		disc.Position = UDim2.fromScale(0.5, 0.5)
		disc.Size = UDim2.fromScale(1, 1)
		disc.BorderSizePixel = 0
		disc.BackgroundColor3 = Color3.new(1, 1, 1)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = disc
		local gradient = Instance.new("UIGradient")
		gradient.Color = palette.FaceGradient
		gradient.Rotation = 45
		if palette.Rainbow then
			gradient:SetAttribute("Spin", true)
		end
		gradient.Parent = disc
		local shine = Instance.new("Frame")
		shine.Name = "Shine"
		shine.AnchorPoint = Vector2.new(0.5, 0.5)
		shine.Position = UDim2.fromScale(0.34, 0.3)
		shine.Size = UDim2.fromScale(0.3, 0.16)
		shine.Rotation = -35
		shine.BackgroundColor3 = Color3.new(1, 1, 1)
		shine.BackgroundTransparency = 0.55
		shine.BorderSizePixel = 0
		local shineCorner = Instance.new("UICorner")
		shineCorner.CornerRadius = UDim.new(0.5, 0)
		shineCorner.Parent = shine
		shine.Parent = disc
		disc.Parent = surface
		surface.Parent = part
	end
end

local function buildCoin(currencyId: string): any
	local palette = PALETTES[currencyId]
	local model = Parts.Model(palette.ModelName)
	model:SetAttribute("Currency", currencyId)
	local root = Parts.Root(model)

	local face = Parts.Cylinder(model, "Face", 0.5, 2.72, CFrame.new(), {
		Color = palette.Face,
		Reflectance = 0.2,
		CastShadow = false,
	})
	Parts.Cylinder(model, "Ring", 0.56, 2.26, CFrame.new(), {
		Color = palette.Ring,
		Material = Enum.Material.Neon,
		CastShadow = false,
		Rainbow = palette.Rainbow,
	})
	local inner = Parts.Cylinder(model, "Inner", 0.6, 2.02, CFrame.new(), {
		Color = palette.Face,
		Reflectance = 0.15,
		CastShadow = false,
	})
	addFaceGradient(inner, palette)

	-- Fasetowany rant (naprzemienne odcienie jak szlif kryształu).
	local segmentLength = 2 * RIM_RADIUS * math.tan(math.pi / RIM_SEGMENTS) + 0.04
	for index = 1, RIM_SEGMENTS do
		local angle = (index - 1) / RIM_SEGMENTS * math.pi * 2
		local color = if palette.Rainbow
			then RAINBOW_HUES[(index - 1) % #RAINBOW_HUES + 1]
			elseif index % 2 == 0 then palette.RimAlt
			else palette.Rim
		Parts.Block(model, "Rim" .. index, Vector3.new(0.62, 0.34, segmentLength), CFrame.Angles(angle, 0, 0) * CFrame.new(0, RIM_RADIUS, 0), {
			Color = color,
			Material = Enum.Material.Neon,
			CastShadow = false,
			Rainbow = palette.Rainbow,
		})
	end

	-- Korona (wystaje po obu stronach tarczy).
	local crownProps = { Color = palette.Crown, Reflectance = 0.3, CastShadow = false }
	Parts.Block(model, "CrownBand", Vector3.new(0.7, 0.3, 1.16), CFrame.new(0, -0.27, 0), crownProps)
	Parts.Block(model, "CrownLeft", Vector3.new(0.7, 0.36, 0.36), CFrame.new(0, -0.08, -0.42) * CFrame.Angles(math.rad(45), 0, 0), crownProps)
	Parts.Block(model, "CrownRight", Vector3.new(0.7, 0.36, 0.36), CFrame.new(0, -0.08, 0.42) * CFrame.Angles(math.rad(45), 0, 0), crownProps)
	Parts.Block(model, "CrownMiddle", Vector3.new(0.7, 0.44, 0.44), CFrame.new(0, 0.04, 0) * CFrame.Angles(math.rad(45), 0, 0), crownProps)
	Parts.Block(model, "CrownGem", Vector3.new(0.76, 0.2, 0.2), CFrame.new(0, 0.05, 0) * CFrame.Angles(math.rad(45), 0, 0), {
		Color = palette.Gem,
		Material = Enum.Material.Neon,
		CastShadow = false,
		Rainbow = palette.Rainbow,
	})

	Effects.Sparkles(face, palette.Sparkle, { Rate = 3, Size = 0.4, Speed = 0.8 })
	Parts.Light(root, palette.Light, 1.4, 9)

	model.WorldPivot = CFrame.new()
	return model
end

function Coins.Build(): any
	local folder = Instance.new("Folder")
	folder.Name = "Coins"
	for _, currencyId in { "Gold", "Turquoise", "Rainbow" } do
		buildCoin(currencyId).Parent = folder
	end
	return folder
end

return Coins
