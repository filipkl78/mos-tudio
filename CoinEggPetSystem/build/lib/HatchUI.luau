--[[
	HatchUI
	StarterGui > HatchUI: pełnoekranowa nakładka animacji otwierania jajek
	(przyciemnienie, obracające się promienie, scena ze slotami, napis rzadkości, podpowiedź).
]]

local R = require("./R")
local Gui = require("./Gui")

local Vector2, Color3, Enum, UDim2 = R.Vector2, R.Color3, R.Enum, R.UDim2

local HatchUI = {}

function HatchUI.Build(context: any): any
	local Theme = context.Theme
	local screen = Gui.new("ScreenGui", {
		Name = "HatchUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 20,
	})
	local root = Gui.holder({
		Name = "Root",
		Size = UDim2.fromScale(1, 1),
		Visible = false,
	})
	Gui.frame({
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(6, 6, 18),
		BackgroundTransparency = 1,
	}).Parent = root
	Gui.new("TextButton", {
		Name = "ClickCatcher",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Visible = false,
	}).Parent = root

	local rays = Gui.holder({
		Name = "Rays",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1.6, 1.6),
		SizeConstraint = Enum.SizeConstraint.RelativeXX,
		Visible = false,
	})
	for index = 1, 12 do
		Gui.frame({
			Name = "Ray" .. index,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0.045, 0, 1, 0),
			Rotation = (index - 1) * 15,
			BackgroundTransparency = 0,
		}, {
			Gui.gradient(Color3.new(1, 1, 1), 90, Gui.numbers({ { 0, 1 }, { 0.3, 0.9 }, { 0.5, 0.25 }, { 0.7, 0.9 }, { 1, 1 } })),
		}).Parent = rays
	end
	rays.Parent = root

	Gui.holder({
		Name = "Stage",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.54),
		Size = UDim2.fromOffset(980, 540),
	}, { Gui.scale("AutoScale") }).Parent = root

	local title = Gui.label({
		Name = "Title",
		Text = "LEGENDARY!",
		Title = true,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.035),
		Size = UDim2.fromScale(0.7, 0.13),
		MaxTextSize = 96,
		StrokeThickness = 4,
		Visible = false,
	})
	Gui.gradient(context.RarityConfig.Rarities.Legendary.Gradient, 90).Parent = title
	title.Parent = root

	Gui.label({
		Name = "Hint",
		Text = "Click to skip",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.975),
		Size = UDim2.fromScale(0.4, 0.04),
		MaxTextSize = 24,
		TextColor3 = Theme.Colors.TextDim,
		Visible = false,
	}).Parent = root

	root.Parent = screen
	return screen
end

return HatchUI
