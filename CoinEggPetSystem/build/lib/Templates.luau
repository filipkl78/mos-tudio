--[[
	Templates
	Szablony elementów GUI klonowanych przez skrypty klienta:
	ReplicatedStorage > Assets > UI (CoinIcons, ChanceSlot, PetCard, RarityToggle, Toast,
	GainPopup, FloatingText, HatchSlot).
]]

local R = require("./R")
local Gui = require("./Gui")

local Vector2, Vector3, Color3, Enum, UDim, UDim2 = R.Vector2, R.Vector3, R.Color3, R.Enum, R.UDim, R.UDim2

local Templates = {}

local function rgb(r: number, g: number, b: number): any
	return Color3.fromRGB(r, g, b)
end

local function coinIcons(context: any): any
	local folder = Gui.new("Folder", { Name = "CoinIcons" })
	for _, currencyId in context.CurrencyConfig.Order do
		Gui.coinIcon(currencyId).Parent = folder
	end
	return folder
end

local function chanceSlot(context: any): any
	local Theme = context.Theme
	local slot = Gui.new("TextButton", {
		Name = "ChanceSlot",
		Size = UDim2.fromOffset(74, 98),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
	}, {
		Gui.corner(14),
		Gui.gradient(Gui.vertical(rgb(236, 240, 246), rgb(146, 156, 172)), 90, nil, "Gradient"),
		Gui.stroke(2.5, rgb(196, 204, 216), 0, "Stroke"),
	})
	Gui.new("ViewportFrame", {
		Name = "Viewport",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 2),
		Size = UDim2.fromOffset(70, 58),
		BackgroundTransparency = 1,
		Ambient = rgb(200, 200, 210),
		LightColor = rgb(255, 255, 255),
		LightDirection = Vector3.new(-0.4, -1, -0.6),
	}).Parent = slot
	Gui.frame({
		Name = "Footer",
		Position = UDim2.fromOffset(3, 58),
		Size = UDim2.new(1, -6, 0, 37),
		BackgroundColor3 = Theme.Colors.PanelBottom,
		BackgroundTransparency = 0.35,
	}, { Gui.corner(10) }).Parent = slot
	Gui.label({
		Name = "Rarity",
		Text = "Common",
		Position = UDim2.fromOffset(4, 60),
		Size = UDim2.new(1, -8, 0, 15),
		MaxTextSize = 13,
		StrokeThickness = 1.5,
	}).Parent = slot
	Gui.label({
		Name = "Chance",
		Text = "45%",
		Position = UDim2.fromOffset(4, 74),
		Size = UDim2.new(1, -8, 0, 20),
		MaxTextSize = 18,
	}).Parent = slot
	local overlay = Gui.frame({
		Name = "DeleteOverlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = rgb(206, 20, 48),
		BackgroundTransparency = 0.3,
		Visible = false,
		ZIndex = 2,
	}, { Gui.corner(14) })
	for _, rotation in { 45, -45 } do
		Gui.frame({
			Name = "Cross",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.36),
			Size = UDim2.fromOffset(46, 7),
			Rotation = rotation,
			ZIndex = 2,
		}, { Gui.corner(4) }).Parent = overlay
	end
	Gui.label({
		Name = "Label",
		Text = "AUTO DEL",
		Position = UDim2.fromOffset(2, 66),
		Size = UDim2.new(1, -4, 0, 22),
		MaxTextSize = 15,
		ZIndex = 2,
	}).Parent = overlay
	overlay.Parent = slot
	Gui.scale("PressScale").Parent = slot
	return slot
end

local function petCard(context: any): any
	local Theme = context.Theme
	local card = Gui.new("TextButton", {
		Name = "PetCard",
		Size = UDim2.fromOffset(98, 112),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
	}, {
		Gui.corner(16),
		Gui.gradient(Gui.vertical(rgb(236, 240, 246), rgb(146, 156, 172)), 90, nil, "Gradient"),
		Gui.stroke(2.5, rgb(196, 204, 216), 0, "Stroke"),
	})
	Gui.frame({
		Name = "Backdrop",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.fromOffset(78, 78),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.7,
	}, { Gui.round() }).Parent = card
	Gui.new("ViewportFrame", {
		Name = "Viewport",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 2),
		Size = UDim2.fromOffset(92, 82),
		BackgroundTransparency = 1,
		Ambient = rgb(200, 200, 210),
		LightColor = rgb(255, 255, 255),
		LightDirection = Vector3.new(-0.4, -1, -0.6),
	}).Parent = card
	Gui.frame({
		Name = "Footer",
		Position = UDim2.new(0, 4, 1, -28),
		Size = UDim2.new(1, -8, 0, 24),
		BackgroundColor3 = Theme.Colors.PanelBottom,
		BackgroundTransparency = 0.35,
	}, { Gui.round() }).Parent = card
	Gui.label({
		Name = "Multiplier",
		Text = "x1",
		Position = UDim2.new(0, 6, 1, -27),
		Size = UDim2.new(1, -12, 0, 22),
		MaxTextSize = 19,
	}).Parent = card
	local equipped = Gui.frame({
		Name = "EquippedBadge",
		Size = UDim2.fromOffset(30, 30),
		Position = UDim2.fromOffset(-7, -7),
		Visible = false,
		ZIndex = 2,
	}, {
		Gui.round(),
		Gui.gradient(Gui.vertical(Theme.Buttons.Green.Top, Theme.Buttons.Green.Bottom), 90),
		Gui.stroke(2.5, Theme.Colors.PanelStroke, 0),
	})
	local check = Gui.checkIcon(Color3.new(1, 1, 1))
	check.ZIndex = 2
	for _, child in check:GetChildren() do
		child.ZIndex = 2
	end
	check.Parent = equipped
	equipped.Parent = card
	local lock = Gui.frame({
		Name = "LockBadge",
		Size = UDim2.fromOffset(30, 30),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 7, 0, -7),
		BackgroundColor3 = Theme.Colors.PanelBottom,
		Visible = false,
		ZIndex = 2,
	}, {
		Gui.round(),
		Gui.stroke(2.5, Theme.Colors.PanelStroke, 0),
	})
	local lockIcon = Gui.lockIcon(rgb(255, 210, 70))
	lockIcon.Size = UDim2.fromScale(0.72, 0.72)
	lockIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	lockIcon.Position = UDim2.fromScale(0.5, 0.5)
	lockIcon.Parent = lock
	lock.Parent = card
	Gui.scale("PressScale").Parent = card
	return card
end

local function rarityToggle(context: any): any
	local Theme = context.Theme
	local toggle = Gui.new("TextButton", {
		Name = "RarityToggle",
		Size = UDim2.fromOffset(222, 60),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
	}, {
		Gui.corner(16),
		Gui.gradient(Gui.vertical(rgb(236, 240, 246), rgb(146, 156, 172)), 90, nil, "Gradient"),
		Gui.stroke(2.5, Theme.Colors.PanelStroke, 0),
	})
	Gui.frame({
		Name = "Shade",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = rgb(0, 0, 0),
		BackgroundTransparency = 0.6,
	}, { Gui.corner(16) }).Parent = toggle
	Gui.label({
		Name = "RarityName",
		Text = "Common",
		Position = UDim2.fromOffset(14, 6),
		Size = UDim2.fromOffset(110, 28),
		MaxTextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Left,
	}).Parent = toggle
	Gui.label({
		Name = "Chance",
		Text = "45%",
		Position = UDim2.fromOffset(14, 33),
		Size = UDim2.fromOffset(110, 20),
		MaxTextSize = 16,
		TextColor3 = Theme.Colors.TextDim,
		TextXAlignment = Enum.TextXAlignment.Left,
	}).Parent = toggle
	Gui.switch("Switch", UDim2.fromOffset(82, 36), {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
	}, true).Parent = toggle
	local protected = Gui.frame({
		Name = "Protected",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(86, 34),
		BackgroundColor3 = Theme.Colors.PanelBottom,
		Visible = false,
	}, { Gui.round(), Gui.stroke(2, rgb(255, 210, 70), 0) })
	local lockIcon = Gui.lockIcon(rgb(255, 210, 70))
	lockIcon.Size = UDim2.fromOffset(22, 22)
	lockIcon.Position = UDim2.new(0, 8, 0.5, -11)
	lockIcon.Parent = protected
	Gui.label({
		Name = "Label",
		Text = "KEPT",
		Position = UDim2.fromOffset(32, 4),
		Size = UDim2.new(1, -38, 1, -8),
		MaxTextSize = 16,
		TextColor3 = rgb(255, 220, 110),
	}).Parent = protected
	protected.Parent = toggle
	Gui.scale("PressScale").Parent = toggle
	return toggle
end

local function toast(context: any): any
	local Theme = context.Theme
	local frame = Gui.frame({
		Name = "Toast",
		Size = UDim2.fromOffset(440, 46),
	}, {
		Gui.round(),
		Gui.gradient(Gui.vertical(Theme.Buttons.Blue.Top, Theme.Buttons.Blue.Bottom), 90, nil, "Gradient"),
		Gui.stroke(2.5, Theme.Colors.PanelStroke, 0),
	})
	Gui.label({
		Name = "Label",
		Text = "Notification",
		Position = UDim2.fromOffset(16, 5),
		Size = UDim2.new(1, -32, 1, -10),
		MaxTextSize = 21,
	}).Parent = frame
	return frame
end

local function gainPopup(): any
	return Gui.label({
		Name = "GainPopup",
		Text = "+0",
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(130, 30),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 26,
		StrokeThickness = 2.5,
	})
end

local function floatingText(): any
	local billboard = Gui.new("BillboardGui", {
		Name = "FloatingText",
		Size = UDim2.fromOffset(190, 50),
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = 140,
		ResetOnSpawn = false,
	})
	Gui.label({
		Name = "Label",
		Text = "+0",
		Size = UDim2.fromScale(1, 1),
		MaxTextSize = 38,
		StrokeThickness = 3,
	}).Parent = billboard
	return billboard
end

local function hatchSlot(context: any): any
	local Theme = context.Theme
	local slot = Gui.holder({
		Name = "HatchSlot",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(240, 314),
	})
	local square = Gui.holder({
		Name = "Square",
		Size = UDim2.fromScale(1, 1),
		SizeConstraint = Enum.SizeConstraint.RelativeXX,
	})
	local glow = Gui.frame({
		Name = "Glow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1.12, 1.12),
		BackgroundTransparency = 0.45,
		Visible = false,
	}, {
		Gui.round(),
		Gui.gradient(Gui.vertical(rgb(255, 255, 255), rgb(200, 200, 200)), 90),
	})
	Gui.frame({
		Name = "Core",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.72, 0.72),
		BackgroundTransparency = 0.55,
	}, { Gui.round() }).Parent = glow
	glow.Parent = square
	Gui.new("ViewportFrame", {
		Name = "Viewport",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Ambient = rgb(205, 205, 215),
		LightColor = rgb(255, 255, 255),
		LightDirection = Vector3.new(-0.4, -1, -0.6),
	}).Parent = square
	Gui.frame({
		Name = "Flash",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.95, 0.95),
		BackgroundTransparency = 1,
	}, { Gui.round() }).Parent = square
	Gui.label({
		Name = "Deleted",
		Text = "DELETED",
		Title = true,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 0.24),
		Rotation = -14,
		TextColor3 = rgb(255, 64, 76),
		MaxTextSize = 52,
		StrokeThickness = 3,
		StrokeColor = rgb(255, 255, 255),
		Visible = false,
	}).Parent = square
	square.Parent = slot
	local info = Gui.holder({
		Name = "Info",
		Position = UDim2.new(0, 0, 1, -74),
		Size = UDim2.new(1, 0, 0, 74),
	})
	Gui.label({ Name = "PetName", Text = "Pet", Size = UDim2.new(1, 0, 0, 30), MaxTextSize = 28 }).Parent = info
	Gui.label({ Name = "Rarity", Text = "Common", Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 24), MaxTextSize = 22 }).Parent = info
	Gui.label({
		Name = "Chance",
		Text = "45%",
		Position = UDim2.fromOffset(0, 54),
		Size = UDim2.new(1, 0, 0, 20),
		MaxTextSize = 17,
		TextColor3 = Theme.Colors.TextDim,
	}).Parent = info
	info.Parent = slot
	return slot
end

function Templates.Build(context: any): any
	local folder = Gui.new("Folder", { Name = "UI" })
	coinIcons(context).Parent = folder
	chanceSlot(context).Parent = folder
	petCard(context).Parent = folder
	rarityToggle(context).Parent = folder
	toast(context).Parent = folder
	gainPopup().Parent = folder
	floatingText().Parent = folder
	hatchSlot(context).Parent = folder
	return folder
end

return Templates
