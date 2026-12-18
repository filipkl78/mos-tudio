--[[
	MainUI
	StarterGui > MainUI: HUD (waluty, Boost, przyciski), panel jajka, ekwipunek petów,
	ustawienia, Auto Delete, toasty, banery rzadkich petów i ogłoszenia.
	Rozmiary zaprojektowane dla 1366x768 - skrypty skalują je UIScale "AutoScale".
]]

local R = require("./R")
local Gui = require("./Gui")

local Vector2, Vector3, Color3, Enum, UDim, UDim2 = R.Vector2, R.Vector3, R.Color3, R.Enum, R.UDim, R.UDim2

local MainUI = {}

local function rgb(r: number, g: number, b: number): any
	return Color3.fromRGB(r, g, b)
end

local function hud(context: any): any
	local Theme = context.Theme
	local CurrencyConfig = context.CurrencyConfig
	local root = Gui.holder({
		Name = "HUD",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0.5, 0),
		Size = UDim2.fromOffset(270, 360),
	}, { Gui.scale("AutoScale") })

	local currencies = Gui.holder({
		Name = "Currencies",
		Size = UDim2.new(1, 0, 0, 200),
	}, { Gui.list("Vertical", 10) })
	for _, currencyId in CurrencyConfig.Order do
		local currency = CurrencyConfig.Currencies[currencyId]
		local counter = Gui.holder({
			Name = currencyId,
			LayoutOrder = currency.Order,
			Size = UDim2.fromOffset(246, 58),
		})
		local pill = Gui.frame({
			Name = "Pill",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 26, 0.5, 0),
			Size = UDim2.new(1, -26, 0, 44),
		}, {
			Gui.round(),
			Gui.gradient(Gui.vertical(Theme.Colors.PanelInnerLight, Theme.Colors.PanelBottom), 90),
		})
		local stroke = Gui.stroke(3, Color3.new(1, 1, 1), 0)
		Gui.gradient(currency.Gradient, 0).Parent = stroke
		stroke.Parent = pill
		Gui.label({
			Name = "Amount",
			Text = "0",
			Position = UDim2.fromOffset(40, 3),
			Size = UDim2.new(1, -52, 1, -6),
			TextXAlignment = Enum.TextXAlignment.Left,
			MaxTextSize = 28,
			StrokeThickness = 2.2,
		}).Parent = pill
		pill.Parent = counter

		local icon = Gui.holder({
			Name = "Icon",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 0, 0.5, 0),
			Size = UDim2.fromOffset(60, 60),
		})
		Gui.coinIcon(currencyId, "CoinIcon").Parent = icon
		Gui.scale("IconScale").Parent = icon
		icon.Parent = counter

		Gui.holder({
			Name = "Popups",
			Position = UDim2.new(1, 8, 0, 0),
			Size = UDim2.new(0, 140, 1, 0),
		}).Parent = counter
		counter.Parent = currencies
	end
	currencies.Parent = root

	local boost = Gui.frame({
		Name = "Boost",
		Position = UDim2.fromOffset(26, 210),
		Size = UDim2.fromOffset(176, 36),
	}, {
		Gui.round(),
		Gui.gradient(Gui.vertical(Theme.Buttons.Purple.Top, Theme.Buttons.Purple.Bottom), 90),
		Gui.stroke(2.5, Theme.Colors.PanelStroke, 0),
		Gui.scale("BumpScale"),
	})
	Gui.label({
		Name = "Label",
		Text = "x1 Boost",
		Position = UDim2.fromOffset(10, 4),
		Size = UDim2.new(1, -20, 1, -8),
		MaxTextSize = 22,
	}).Parent = boost
	boost.Parent = root

	local buttons = Gui.holder({
		Name = "Buttons",
		Position = UDim2.fromOffset(4, 262),
		Size = UDim2.new(1, 0, 0, 92),
	}, { Gui.list("Horizontal", 14) })
	local function iconButton(name: string, style: string, caption: string, iconFactory: (any) -> any, order: number)
		local button = Gui.button3D(name, UDim2.fromOffset(84, 84), style, "", { NoLabel = true, Radius = 20, LayoutOrder = order })
		local face = button:FindFirstChild("Face")
		local holder = Gui.holder({
			Name = "IconHolder",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.4),
			Size = UDim2.fromScale(0.5, 0.5),
		})
		iconFactory(Color3.new(1, 1, 1)).Parent = holder
		holder.Parent = face
		Gui.label({
			Name = "Caption",
			Text = caption,
			Position = UDim2.new(0, 4, 1, -27),
			Size = UDim2.new(1, -8, 0, 22),
			MaxTextSize = 18,
		}).Parent = face
		button.Parent = buttons
	end
	iconButton("PetsButton", "Purple", "Pets", Gui.pawIcon, 1)
	iconButton("SettingsButton", "Blue", "Settings", Gui.sliderIcon, 2)
	buttons.Parent = root
	return root
end

local function eggPanel(context: any): any
	local Theme = context.Theme
	local container, window = Gui.panel("EggPanel", UDim2.fromOffset(680, 300), {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		StrokeColors = context.CurrencyConfig.Currencies.Gold.Gradient,
	})

	local title = Gui.label({
		Name = "Title",
		Text = "Golden Egg",
		Title = true,
		Position = UDim2.fromOffset(24, 12),
		Size = UDim2.fromOffset(380, 46),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 40,
		StrokeThickness = 3,
	})
	Gui.gradient(context.CurrencyConfig.Currencies.Gold.Gradient, 90).Parent = title
	title.Parent = window

	local price = Gui.frame({
		Name = "Price",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -22, 0, 14),
		Size = UDim2.fromOffset(196, 42),
	}, {
		Gui.round(),
		Gui.gradient(Gui.vertical(Theme.Colors.PanelInnerLight, Theme.Colors.PanelBottom), 90),
		Gui.stroke(2.5, Theme.Colors.PanelStroke, 0),
	})
	local priceIcon = Gui.holder({
		Name = "Icon",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, -10, 0.5, 0),
		Size = UDim2.fromOffset(50, 50),
	})
	Gui.coinIcon("Gold", "CoinIcon").Parent = priceIcon
	priceIcon.Parent = price
	Gui.label({
		Name = "Amount",
		Text = "500",
		Position = UDim2.fromOffset(46, 5),
		Size = UDim2.new(1, -58, 1, -10),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 26,
	}).Parent = price
	price.Parent = window

	Gui.holder({
		Name = "Chances",
		Position = UDim2.fromOffset(16, 66),
		Size = UDim2.new(1, -32, 0, 102),
	}, { Gui.list("Horizontal", 6, "Center", "Center") }).Parent = window

	local options = Gui.holder({
		Name = "Options",
		Position = UDim2.fromOffset(22, 176),
		Size = UDim2.new(1, -44, 0, 30),
	})
	local skip = Gui.new("TextButton", {
		Name = "SkipToggle",
		Size = UDim2.new(0, 200, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
	})
	local box = Gui.frame({
		Name = "Box",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = Theme.Colors.PanelInner,
	}, { Gui.corner(8), Gui.stroke(2.5, rgb(140, 150, 210), 0) })
	local check = Gui.frame({
		Name = "Check",
		Size = UDim2.fromScale(1, 1),
		Visible = false,
	}, {
		Gui.corner(8),
		Gui.gradient(Gui.vertical(Theme.Buttons.Green.Top, Theme.Buttons.Green.Bottom), 90),
	})
	Gui.checkIcon(Color3.new(1, 1, 1)).Parent = check
	check.Parent = box
	box.Parent = skip
	Gui.label({
		Name = "Label",
		Text = "Skip Animation",
		Position = UDim2.fromOffset(36, 2),
		Size = UDim2.new(1, -36, 1, -4),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 20,
	}).Parent = skip
	Gui.scale("PressScale").Parent = skip
	skip.Parent = options

	Gui.label({
		Name = "Info",
		Text = "Tap a pet to toggle Auto Delete",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 10, 0, 4),
		Size = UDim2.new(0, 220, 1, -8),
		MaxTextSize = 15,
		TextColor3 = Theme.Colors.TextDim,
		StrokeThickness = 1.5,
	}).Parent = options

	local autoDelete = Gui.button3D("AutoDeleteButton", UDim2.fromOffset(150, 30), "Red", "Auto Delete", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, -2),
		Radius = 12,
		TextSize = 18,
	})
	local badge = Gui.frame({
		Name = "Badge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -2, 0, 0),
		Size = UDim2.fromOffset(24, 24),
		Visible = false,
		ZIndex = 3,
	}, { Gui.round(), Gui.stroke(2, Theme.Colors.PanelStroke, 0) })
	Gui.label({
		Name = "Label",
		Text = "0",
		Size = UDim2.fromScale(1, 1),
		TextColor3 = rgb(220, 30, 60),
		MaxTextSize = 16,
		NoStroke = true,
		ZIndex = 3,
	}).Parent = badge
	badge.Parent = autoDelete:FindFirstChild("Face")
	autoDelete.Parent = options
	options.Parent = window

	local actions = Gui.holder({
		Name = "Actions",
		Position = UDim2.fromOffset(16, 216),
		Size = UDim2.new(1, -32, 0, 64),
	}, { Gui.list("Horizontal", 12, "Center", "Top") })
	Gui.button3D("Hatch1", UDim2.fromOffset(146, 58), "Green", "Hatch x1", { Sub = "500", KeyHint = "E", LayoutOrder = 1 }).Parent = actions
	Gui.button3D("Hatch3", UDim2.fromOffset(146, 58), "Blue", "Hatch x3", { Sub = "1.5K", KeyHint = "R", LayoutOrder = 2 }).Parent = actions
	Gui.button3D("Hatch8", UDim2.fromOffset(146, 58), "Purple", "Hatch x8", { Sub = "4K", KeyHint = "T", LayoutOrder = 3 }).Parent = actions
	Gui.button3D("Auto", UDim2.fromOffset(122, 58), "Orange", "Auto", { Sub = "OFF", KeyHint = "F", LayoutOrder = 4 }).Parent = actions
	actions.Parent = window
	return container
end

local function inventory(context: any): any
	local Theme = context.Theme
	local container, window = Gui.panel("Inventory", UDim2.fromOffset(860, 540), {
		StrokeColors = Gui.vertical(rgb(214, 120, 255), rgb(90, 160, 255)),
	})
	local title = Gui.label({
		Name = "Title",
		Text = "PETS",
		Title = true,
		Position = UDim2.fromOffset(26, 12),
		Size = UDim2.fromOffset(170, 50),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 46,
		StrokeThickness = 3,
	})
	Gui.gradient(Gui.vertical(rgb(255, 190, 250), rgb(186, 100, 255)), 90).Parent = title
	title.Parent = window

	local stats = Gui.holder({
		Name = "Stats",
		Position = UDim2.fromOffset(200, 18),
		Size = UDim2.fromOffset(420, 40),
	}, { Gui.list("Horizontal", 8, "Left", "Center") })
	local countPill = Gui.pill("Count", UDim2.fromOffset(124, 38), "Pets 0/60")
	countPill.LayoutOrder = 1
	countPill.Parent = stats
	local equippedPill = Gui.pill("Equipped", UDim2.fromOffset(150, 38), "Equipped 0/4")
	equippedPill.LayoutOrder = 2
	equippedPill.Parent = stats
	local boostPill = Gui.pill("Boost", UDim2.fromOffset(124, 38), "x1 Boost", Gui.vertical(Theme.Buttons.Purple.Top, Theme.Buttons.Purple.Bottom))
	boostPill.LayoutOrder = 3
	boostPill.Parent = stats
	stats.Parent = window

	Gui.closeButton(UDim2.new(1, 12, 0, -12), Vector2.new(1, 0)).Parent = window

	local grid = Gui.new("ScrollingFrame", {
		Name = "Grid",
		Position = UDim2.fromOffset(20, 72),
		Size = UDim2.fromOffset(556, 396),
		BackgroundColor3 = Theme.Colors.PanelInner,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = rgb(160, 130, 255),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		VerticalScrollBarInset = Enum.ScrollBarInset.Always,
		ScrollBarImageTransparency = 0.1,
	}, {
		Gui.corner(16),
		Gui.stroke(2, Theme.Colors.PanelStroke, 0.35),
		Gui.padding(12, 12, 12, 6),
		Gui.new("UIGridLayout", {
			CellSize = UDim2.fromOffset(98, 112),
			CellPadding = UDim2.fromOffset(8, 10),
			SortOrder = Enum.SortOrder.LayoutOrder,
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
		}),
	})
	grid.Parent = window

	Gui.label({
		Name = "EmptyLabel",
		Text = "No pets yet!\nWalk up to an egg and hatch your first pet.",
		Position = UDim2.fromOffset(60, 200),
		Size = UDim2.fromOffset(476, 80),
		MaxTextSize = 24,
		TextColor3 = Theme.Colors.TextDim,
		Visible = false,
	}).Parent = window

	local toolbar = Gui.holder({
		Name = "Toolbar",
		Position = UDim2.fromOffset(20, 478),
		Size = UDim2.fromOffset(556, 48),
	}, { Gui.list("Horizontal", 14, "Left", "Top") })
	Gui.button3D("EquipBest", UDim2.fromOffset(180, 44), "Gold", "Equip Best", { LayoutOrder = 1, TextSize = 22 }).Parent = toolbar
	Gui.button3D("UnequipAll", UDim2.fromOffset(180, 44), "Orange", "Unequip All", { LayoutOrder = 2, TextSize = 22 }).Parent = toolbar
	toolbar.Parent = window

	local details = Gui.inset({
		Name = "Details",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -20, 0, 72),
		Size = UDim2.fromOffset(250, 452),
	})
	Gui.label({
		Name = "Placeholder",
		Text = "Select a pet to see its details",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -40, 0, 70),
		MaxTextSize = 22,
		TextColor3 = Theme.Colors.TextDim,
	}).Parent = details
	local content = Gui.holder({
		Name = "Content",
		Size = UDim2.fromScale(1, 1),
		Visible = false,
	})
	Gui.frame({
		Name = "Glow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 98),
		Size = UDim2.fromOffset(170, 170),
		BackgroundTransparency = 0.6,
	}, {
		Gui.round(),
		Gui.gradient(Gui.vertical(rgb(236, 240, 246), rgb(146, 156, 172)), 90),
	}).Parent = content
	Gui.new("ViewportFrame", {
		Name = "Viewport",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(206, 180),
		BackgroundTransparency = 1,
		Ambient = rgb(205, 205, 215),
		LightColor = rgb(255, 255, 255),
		LightDirection = Vector3.new(-0.4, -1, -0.6),
	}).Parent = content
	Gui.label({ Name = "PetName", Text = "Pet", Position = UDim2.fromOffset(10, 192), Size = UDim2.new(1, -20, 0, 32), MaxTextSize = 28 }).Parent = content
	Gui.label({ Name = "Rarity", Text = "Common", Position = UDim2.fromOffset(10, 224), Size = UDim2.new(1, -20, 0, 24), MaxTextSize = 22 }).Parent = content
	Gui.label({
		Name = "Multiplier",
		Text = "x1 Coins",
		Position = UDim2.fromOffset(10, 250),
		Size = UDim2.new(1, -20, 0, 24),
		MaxTextSize = 21,
		TextColor3 = rgb(255, 222, 90),
	}).Parent = content
	Gui.label({
		Name = "Origin",
		Text = "From Golden Egg",
		Position = UDim2.fromOffset(10, 275),
		Size = UDim2.new(1, -20, 0, 20),
		MaxTextSize = 16,
		TextColor3 = Theme.Colors.TextDim,
		StrokeThickness = 1.5,
	}).Parent = content
	Gui.button3D("EquipButton", UDim2.fromOffset(218, 50), "Green", "Equip", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 306),
		TextSize = 26,
	}).Parent = content
	Gui.button3D("LockButton", UDim2.fromOffset(104, 46), "Blue", "Lock", {
		Position = UDim2.fromOffset(16, 370),
		TextSize = 22,
	}).Parent = content
	Gui.button3D("DeleteButton", UDim2.fromOffset(104, 46), "Red", "Delete", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 370),
		TextSize = 22,
	}).Parent = content
	content.Parent = details
	details.Parent = window
	return container
end

local function settings(context: any): any
	local Theme = context.Theme
	local container, window = Gui.panel("Settings", UDim2.fromOffset(460, 340), {
		StrokeColors = Gui.vertical(rgb(110, 214, 255), rgb(126, 92, 255)),
	})
	local title = Gui.label({
		Name = "Title",
		Text = "SETTINGS",
		Title = true,
		Position = UDim2.fromOffset(24, 14),
		Size = UDim2.fromOffset(300, 46),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 40,
		StrokeThickness = 3,
	})
	Gui.gradient(Gui.vertical(rgb(190, 240, 255), rgb(110, 160, 255)), 90).Parent = title
	title.Parent = window
	Gui.closeButton(UDim2.new(1, 12, 0, -12), Vector2.new(1, 0)).Parent = window

	local list = Gui.holder({
		Name = "List",
		Position = UDim2.fromOffset(22, 80),
		Size = UDim2.new(1, -44, 1, -100),
	}, { Gui.list("Vertical", 12) })
	for index, entry in {
		{ "SkipAnimation", "Skip Egg Animation" },
		{ "ShowOtherPets", "Show Other Players' Pets" },
		{ "SoundEffects", "Sound Effects" },
	} do
		local row = Gui.inset({
			Name = entry[1],
			LayoutOrder = index,
			Size = UDim2.new(1, 0, 0, 64),
		})
		Gui.label({
			Name = "Label",
			Text = entry[2],
			Position = UDim2.fromOffset(16, 8),
			Size = UDim2.new(1, -140, 1, -16),
			TextXAlignment = Enum.TextXAlignment.Left,
			MaxTextSize = 22,
		}).Parent = row
		Gui.switch("Switch", UDim2.fromOffset(94, 40), {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -14, 0.5, 0),
		}).Parent = row
		row.Parent = list
	end
	list.Parent = window
	return container
end

local function autoDeletePopup(context: any): any
	local Theme = context.Theme
	local container, window = Gui.panel("AutoDeletePopup", UDim2.fromOffset(500, 430), {
		StrokeColors = Gui.vertical(rgb(255, 128, 128), rgb(222, 30, 64)),
	})
	local title = Gui.label({
		Name = "Title",
		Text = "AUTO DELETE",
		Title = true,
		Position = UDim2.fromOffset(24, 14),
		Size = UDim2.fromOffset(330, 44),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 38,
		StrokeThickness = 3,
	})
	Gui.gradient(Gui.vertical(rgb(255, 190, 190), rgb(255, 80, 100)), 90).Parent = title
	title.Parent = window
	Gui.closeButton(UDim2.new(1, 12, 0, -12), Vector2.new(1, 0)).Parent = window
	Gui.label({
		Name = "Description",
		Text = "Pets of the selected rarities are deleted right after hatching.\nSecret and Exclusive pets are always kept.",
		Position = UDim2.fromOffset(24, 62),
		Size = UDim2.new(1, -48, 0, 42),
		MaxTextSize = 16,
		TextColor3 = Theme.Colors.TextDim,
		StrokeThickness = 1.5,
	}).Parent = window
	Gui.holder({
		Name = "List",
		Position = UDim2.fromOffset(20, 114),
		Size = UDim2.new(1, -40, 1, -132),
	}, {
		Gui.new("UIGridLayout", {
			CellSize = UDim2.fromOffset(222, 60),
			CellPadding = UDim2.fromOffset(16, 12),
			SortOrder = Enum.SortOrder.LayoutOrder,
			FillDirection = Enum.FillDirection.Horizontal,
		}),
	}).Parent = window
	return container
end

local function toasts(): any
	return Gui.holder({
		Name = "Toasts",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(480, 260),
	}, {
		Gui.scale("AutoScale"),
		Gui.list("Vertical", 8, "Center", "Top"),
	})
end

local function banner(name: string, size: any, position: any, context: any, rich: boolean): any
	local Theme = context.Theme
	local container = Gui.holder({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = position,
		Size = size,
		Visible = false,
	}, { Gui.scale("AutoScale") })
	local card = Gui.frame({
		Name = "Card",
		Size = UDim2.fromScale(1, 1),
		ClipsDescendants = true,
	}, {
		Gui.corner(if rich then 18 else 24),
		Gui.gradient(Gui.vertical(rgb(255, 238, 120), rgb(255, 118, 18)), 90, nil, "Gradient"),
		Gui.stroke(if rich then 3 else 4, Color3.new(1, 1, 1), 0),
		Gui.scale("PopScale"),
	})
	Gui.frame({
		Name = "Shade",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = rgb(0, 0, 0),
		BackgroundTransparency = 0.72,
	}, { Gui.corner(if rich then 18 else 24) }).Parent = card
	local viewportSize = if rich then 56 else 104
	Gui.new("ViewportFrame", {
		Name = "Viewport",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, if rich then 6 else 12, 0.5, 0),
		Size = UDim2.fromOffset(viewportSize, viewportSize),
		BackgroundTransparency = 1,
		Ambient = rgb(205, 205, 215),
		LightColor = rgb(255, 255, 255),
		LightDirection = Vector3.new(-0.4, -1, -0.6),
	}).Parent = card
	if rich then
		Gui.label({
			Name = "Label",
			Text = "Player hatched a SECRET pet!",
			RichText = true,
			Position = UDim2.fromOffset(70, 8),
			Size = UDim2.new(1, -84, 1, -16),
			TextXAlignment = Enum.TextXAlignment.Left,
			MaxTextSize = 22,
		}).Parent = card
	else
		Gui.label({
			Name = "Title",
			Text = "LEGENDARY!",
			Title = true,
			Position = UDim2.fromOffset(126, 10),
			Size = UDim2.new(1, -142, 0, 58),
			MaxTextSize = 52,
			StrokeThickness = 3.5,
		}).Parent = card
		Gui.label({
			Name = "Subtitle",
			Text = "You hatched a pet!",
			Position = UDim2.fromOffset(126, 68),
			Size = UDim2.new(1, -142, 0, 36),
			MaxTextSize = 26,
			StrokeThickness = 2.5,
		}).Parent = card
	end
	Gui.frame({
		Name = "Shine",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(-0.3, 0.5),
		Size = UDim2.new(0, 70, 1, -20),
		BackgroundTransparency = 0.4,
	}, {
		Gui.gradient(Color3.new(1, 1, 1), 0, Gui.numbers({ { 0, 1 }, { 0.5, 0.2 }, { 1, 1 } })),
	}).Parent = card
	card.Parent = container
	return container
end

function MainUI.Build(context: any): any
	local screen = Gui.new("ScreenGui", {
		Name = "MainUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 5,
	})
	hud(context).Parent = screen
	eggPanel(context).Parent = screen
	inventory(context).Parent = screen
	settings(context).Parent = screen
	autoDeletePopup(context).Parent = screen
	toasts().Parent = screen
	banner("RareBanner", UDim2.fromOffset(640, 124), UDim2.new(0.5, 0, 0.2, 0), context, false).Parent = screen
	banner("Announcement", UDim2.fromOffset(620, 66), UDim2.new(0.5, 0, 0.2, 0), context, true).Parent = screen
	Gui.holder({
		Name = "FlyLayer",
		Size = UDim2.fromScale(1, 1),
	}).Parent = screen
	return screen
end

return MainUI
