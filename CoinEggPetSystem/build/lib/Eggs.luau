--[[
	Eggs
	Modele 3D jajek (ReplicatedStorage > Assets > Eggs) i stojaki jajek (Workspace > EggStands)
	z billboardem: nazwa, cena oraz szanse każdego peta.
]]

local R = require("./R")
local Parts = require("./Parts")
local Effects = require("./Effects")
local Gui = require("./Gui")

local Instance, Vector3, Vector2, CFrame, Color3, Enum, UDim, UDim2 =
	R.Instance, R.Vector3, R.Vector2, R.CFrame, R.Color3, R.Enum, R.UDim, R.UDim2

local Eggs = {}

local LOWER = { Size = Vector3.new(3.4, 3.2, 3.4), Center = Vector3.new(0, -0.55, 0) }
local UPPER = { Size = Vector3.new(3.0, 4.2, 3.0), Center = Vector3.new(0, 0.25, 0) }

local function rgb(r: number, g: number, b: number): any
	return Color3.fromRGB(r, g, b)
end

local HUES = {
	rgb(255, 70, 110),
	rgb(255, 150, 50),
	rgb(255, 228, 70),
	rgb(90, 245, 120),
	rgb(60, 190, 255),
	rgb(150, 100, 255),
	rgb(240, 90, 230),
}

local THEMES = {
	GoldenEgg = {
		Body = rgb(255, 190, 38),
		BodyMaterial = Enum.Material.SmoothPlastic,
		Reflectance = 0.22,
		Band = rgb(255, 246, 176),
		Spot = rgb(232, 132, 8),
		Accent = rgb(255, 226, 120),
		Glow = rgb(255, 200, 70),
		Top = "Crown",
	},
	TurquoiseEgg = {
		Body = rgb(96, 246, 236),
		BodyMaterial = Enum.Material.Glass,
		Transparency = 0.25,
		Reflectance = 0.25,
		Core = rgb(16, 196, 206),
		Band = rgb(214, 255, 255),
		Spot = rgb(0, 150, 176),
		Accent = rgb(170, 255, 250),
		Glow = rgb(60, 240, 230),
		Top = "Crystals",
	},
	RainbowEgg = {
		Body = rgb(255, 186, 244),
		BodyMaterial = Enum.Material.SmoothPlastic,
		Reflectance = 0.15,
		Band = rgb(255, 255, 255),
		Spot = nil,
		Accent = rgb(255, 250, 255),
		Glow = rgb(220, 140, 255),
		Top = "RainbowCrown",
		Rainbow = true,
	},
}
Eggs.Themes = THEMES

-- promień jajka (oba elipsoidy) na wysokości y
local function radiusAt(y: number): number
	local function radius(shape): number
		local ny = (y - shape.Center.Y) / (shape.Size.Y / 2)
		if math.abs(ny) >= 1 then
			return 0
		end
		return (shape.Size.X / 2) * math.sqrt(1 - ny * ny)
	end
	return math.max(radius(LOWER), radius(UPPER))
end

-- CFrame na powierzchni jajka, oś -Z (LookVector) skierowana na zewnątrz.
local function surfaceCFrame(angleDegrees: number, y: number, inset: number?): any
	local angle = math.rad(angleDegrees)
	local radius = radiusAt(y) - (inset or 0)
	local outward = Vector3.new(math.sin(angle), 0, -math.cos(angle))
	-- nachylenie normalnej zależne od wysokości (przybliżenie elipsoidy)
	local slope = (y - 0.1) / 2.6
	local normal = (outward + Vector3.new(0, slope, 0)).Unit
	local point = Vector3.new(outward.X * radius, y, outward.Z * radius)
	return CFrame.lookAt(point, point + normal)
end

local function addCrown(model: any, y: number, color: any, gemColor: any, rainbow: boolean?)
	Parts.VerticalDisc(model, "CrownBase", 0.36, 1.3, Vector3.new(0, y, 0), {
		Color = color,
		Material = Enum.Material.SmoothPlastic,
		Reflectance = 0.35,
	})
	for index = 1, 5 do
		local angle = (index - 1) / 5 * math.pi * 2
		local offset = Vector3.new(math.sin(angle) * 0.5, 0, -math.cos(angle) * 0.5)
		local position = Vector3.new(0, y + 0.3, 0) + offset
		Parts.Block(model, "CrownProng" .. index, Vector3.new(0.36, 0.36, 0.12),
			CFrame.lookAt(position, position + offset) * CFrame.Angles(0, 0, math.rad(45)), {
				Color = color,
				Reflectance = 0.35,
			})
		Parts.Ball(model, "CrownJewel" .. index, 0.16, position + Vector3.new(0, 0.26, 0) + offset * 0.1, {
			Color = if rainbow then HUES[(index - 1) % #HUES + 1] else gemColor,
			Material = Enum.Material.Neon,
			Rainbow = rainbow,
		})
	end
	Parts.Ball(model, "CrownGem", 0.42, Vector3.new(0, y + 0.42, 0), {
		Color = gemColor,
		Material = Enum.Material.Neon,
		Rainbow = rainbow,
	})
end

function Eggs.BuildEgg(eggId: string): any
	local theme = THEMES[eggId]
	assert(theme, "No egg theme for " .. eggId)
	local model = Parts.Model(eggId)
	model:SetAttribute("EggId", eggId)
	local root = Parts.Root(model)

	local bodyProps = {
		Color = theme.Body,
		Material = theme.BodyMaterial,
		Reflectance = theme.Reflectance,
		Transparency = theme.Transparency,
		Rainbow = theme.Rainbow,
	}
	Parts.Ellipsoid(model, "ShellLower", LOWER.Size, LOWER.Center, bodyProps)
	Parts.Ellipsoid(model, "ShellUpper", UPPER.Size, UPPER.Center, bodyProps)
	if theme.Core then
		Parts.Ellipsoid(model, "Core", Vector3.new(2.3, 3.2, 2.3), Vector3.new(0, -0.15, 0), {
			Color = theme.Core,
			Material = Enum.Material.Neon,
			Transparency = 0.15,
		})
	end

	-- Pas z diamentów
	local bandCount = 12
	for index = 1, bandCount do
		local angle = (index - 1) / bandCount * 360
		Parts.Block(model, "Band" .. index, Vector3.new(0.46, 0.46, 0.2), surfaceCFrame(angle, -0.15, 0.07) * CFrame.Angles(0, 0, math.rad(45)), {
			Color = if theme.Rainbow then HUES[(index - 1) % #HUES + 1] else theme.Band,
			Material = Enum.Material.Neon,
			Rainbow = theme.Rainbow,
		})
		-- drugi, mniejszy rząd przesunięty o pół kroku (zygzak)
		Parts.Block(model, "BandSmall" .. index, Vector3.new(0.26, 0.26, 0.16), surfaceCFrame(angle + 180 / bandCount, 0.32, 0.06) * CFrame.Angles(0, 0, math.rad(45)), {
			Color = if theme.Rainbow then HUES[index % #HUES + 1] else theme.Accent,
			Material = Enum.Material.Neon,
			Rainbow = theme.Rainbow,
		})
	end

	-- Kropki / kryształki na skorupce
	local spots = {
		{ 35, 1.1, 0.8 },
		{ 145, 0.85, 0.7 },
		{ 255, 1.25, 0.6 },
		{ 320, -1.05, 0.75 },
		{ 95, -1.2, 0.65 },
		{ 205, -0.95, 0.8 },
	}
	for index, spot in spots do
		local color = if theme.Spot then theme.Spot else HUES[(index - 1) % #HUES + 1]
		if eggId == "TurquoiseEgg" then
			Parts.Block(model, "Spot" .. index, Vector3.new(spot[3] * 0.7, spot[3] * 0.7, 0.2), surfaceCFrame(spot[1], spot[2], 0.03) * CFrame.Angles(0, 0, math.rad(45)), {
				Color = color,
				Material = Enum.Material.Neon,
			})
		else
			Parts.Ellipsoid(model, "Spot" .. index, Vector3.new(spot[3], spot[3], 0.3), surfaceCFrame(spot[1], spot[2], 0.1), {
				Color = color,
				Material = Enum.Material.SmoothPlastic,
				Reflectance = 0.1,
			})
		end
	end

	-- Ozdoba na czubku
	if theme.Top == "Crown" then
		addCrown(model, 2.28, theme.Accent, rgb(255, 255, 230), false)
	elseif theme.Top == "RainbowCrown" then
		addCrown(model, 2.28, rgb(255, 248, 255), rgb(255, 120, 230), true)
	elseif theme.Top == "Crystals" then
		local crystalProps = { Color = theme.Accent, Material = Enum.Material.Neon, Transparency = 0.1 }
		Parts.Crystal(model, "CrystalMain", 0.42, 1.2, CFrame.new(0, 2.6, 0), crystalProps)
		Parts.Crystal(model, "CrystalLeft", 0.3, 0.8, CFrame.new(-0.32, 2.36, 0.08) * CFrame.Angles(0, 0, math.rad(28)), crystalProps)
		Parts.Crystal(model, "CrystalRight", 0.3, 0.8, CFrame.new(0.32, 2.36, -0.06) * CFrame.Angles(0, 0, math.rad(-28)), crystalProps)
		Parts.Crystal(model, "CrystalBack", 0.26, 0.7, CFrame.new(0.04, 2.34, 0.34) * CFrame.Angles(math.rad(-26), 0, 0), crystalProps)
	end

	-- połysk
	Parts.Ellipsoid(model, "Highlight", Vector3.new(0.5, 0.95, 0.2), surfaceCFrame(-28, 1.15, 0.06), {
		Color = Color3.new(1, 1, 1),
		Material = Enum.Material.Neon,
		Transparency = 0.45,
		CastShadow = false,
	})

	Parts.Light(root, theme.Glow, 1.3, 12)
	model.WorldPivot = CFrame.new()
	return model
end

function Eggs.Build(eggIds: { string }): any
	local folder = Instance.new("Folder")
	folder.Name = "Eggs"
	for _, eggId in eggIds do
		Eggs.BuildEgg(eggId).Parent = folder
	end
	return folder
end

-- ===== Billboard nad stojakiem =====

function Eggs.BuildBillboard(eggId: string, context: any): any
	local egg = context.EggConfig.Eggs[eggId]
	local currency = context.CurrencyConfig.Currencies[egg.Currency]
	local Theme = context.Theme

	local billboard = Gui.new("BillboardGui", {
		Name = "Info",
		Size = UDim2.fromScale(11, 9.4),
		StudsOffset = Vector3.new(0, 0, 0),
		LightInfluence = 0,
		MaxDistance = 110,
		AlwaysOnTop = false,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local card = Gui.frame({
		Name = "Card",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0.08,
	}, {
		Gui.corner(UDim.new(0.08, 0)),
		Gui.gradient(Gui.vertical(Theme.Colors.PanelTop, Theme.Colors.PanelBottom), 90),
	})
	local stroke = Gui.stroke(4, Color3.new(1, 1, 1), 0, "Stroke")
	Gui.gradient(currency.Gradient, 45).Parent = stroke
	stroke.Parent = card

	local title = Gui.label({
		Name = "Title",
		Text = egg.DisplayName,
		Title = true,
		Size = UDim2.fromScale(0.92, 0.15),
		Position = UDim2.fromScale(0.04, 0.025),
		MaxTextSize = 100,
		StrokeThickness = 3,
	})
	Gui.gradient(currency.Gradient, 90).Parent = title
	title.Parent = card

	local price = Gui.holder({
		Name = "Price",
		Size = UDim2.fromScale(0.6, 0.12),
		Position = UDim2.fromScale(0.2, 0.18),
	})
	local icon = Gui.holder({
		Name = "Icon",
		Size = UDim2.fromScale(1, 1),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
	})
	Gui.coinIcon(egg.Currency, "CoinIcon").Parent = icon
	icon.Parent = price
	Gui.label({
		Name = "Amount",
		Text = context.Format.Commas(egg.Price),
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.fromScale(0.2, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 80,
		StrokeThickness = 3,
	}).Parent = price
	price.Parent = card

	local list = Gui.holder({
		Name = "List",
		Size = UDim2.fromScale(0.92, 0.63),
		Position = UDim2.fromScale(0.04, 0.34),
	})
	Gui.new("UIGridLayout", {
		CellSize = UDim2.fromScale(0.485, 0.235),
		CellPadding = UDim2.fromScale(0.03, 0.018),
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = Enum.FillDirection.Horizontal,
	}).Parent = list
	local chances = context.ChanceCalculator.GetChances(eggId)
	for index = 1, 8 do
		local entry = chances[index]
		local row = Gui.frame({
			Name = "Row" .. index,
			LayoutOrder = index,
			BackgroundColor3 = Theme.Colors.PanelInner,
			BackgroundTransparency = 0.15,
			Visible = entry ~= nil,
		}, { Gui.corner(UDim.new(0.25, 0)) })
		local petName = "?"
		local nameColor = Color3.new(1, 1, 1)
		local chanceText = ""
		if entry then
			local pet = context.PetConfig.Pets[entry.PetId]
			local rarity = context.RarityConfig.Rarities[entry.Rarity]
			petName = pet.DisplayName
			nameColor = if rarity.Id == "Secret" then Color3.new(1, 1, 1) else rarity.Color
			chanceText = context.Format.Chance(entry.Chance)
		end
		Gui.label({
			Name = "PetName",
			Text = petName,
			TextColor3 = nameColor,
			Size = UDim2.fromScale(0.66, 0.8),
			Position = UDim2.fromScale(0.05, 0.1),
			TextXAlignment = Enum.TextXAlignment.Left,
			MaxTextSize = 60,
			StrokeThickness = 2,
		}).Parent = row
		Gui.label({
			Name = "Chance",
			Text = chanceText,
			Size = UDim2.fromScale(0.27, 0.8),
			Position = UDim2.fromScale(0.7, 0.1),
			TextXAlignment = Enum.TextXAlignment.Right,
			MaxTextSize = 60,
			StrokeThickness = 2,
		}).Parent = row
		row.Parent = list
	end
	list.Parent = card
	card.Parent = billboard
	return billboard
end

-- ===== Stojak jajka (Workspace) =====

function Eggs.BuildStand(eggId: string, eggTemplate: any, position: any, context: any): any
	local theme = THEMES[eggId]
	local stand = Parts.Model(eggId)
	stand:SetAttribute("EggId", eggId)
	stand:AddTag("EggStand")
	stand.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local base = Parts.VerticalDisc(stand, "Base", 1.2, 9, position + Vector3.new(0, 0.6, 0), {
		Color = rgb(32, 34, 68),
		CanCollide = true,
	})
	Parts.VerticalDisc(stand, "Ring", 0.5, 9.5, position + Vector3.new(0, 1.0, 0), {
		Color = theme.Glow,
		Material = Enum.Material.Neon,
		CastShadow = false,
		Rainbow = theme.Rainbow,
	})
	Parts.VerticalDisc(stand, "Top", 0.3, 8.2, position + Vector3.new(0, 1.3, 0), {
		Color = rgb(52, 56, 108),
		CanCollide = true,
	})
	Parts.VerticalDisc(stand, "GlowPad", 0.34, 4.6, position + Vector3.new(0, 1.32, 0), {
		Color = theme.Glow,
		Material = Enum.Material.Neon,
		Transparency = 0.3,
		CastShadow = false,
		Rainbow = theme.Rainbow,
	})

	local egg = eggTemplate:Clone()
	egg.Name = "Egg"
	Parts.PivotModel(egg, CFrame.new(position + Vector3.new(0, 4.9, 0)))
	egg.Parent = stand
	local shell = egg:FindFirstChild("ShellUpper")
	if shell then
		Effects.Sparkles(shell, if theme.Rainbow then context.CurrencyConfig.Currencies.Rainbow.Gradient else theme.Glow, {
			Rate = 5,
			Size = 0.55,
			Speed = 1.2,
			Surface = true,
		})
	end

	local anchor = Parts.Block(stand, "BillboardAnchor", Vector3.new(0.2, 0.2, 0.2), position + Vector3.new(0, 13.4, 0), {
		Transparency = 1,
		CastShadow = false,
	})
	Eggs.BuildBillboard(eggId, context).Parent = anchor

	stand.PrimaryPart = base
	return stand
end

return Eggs
