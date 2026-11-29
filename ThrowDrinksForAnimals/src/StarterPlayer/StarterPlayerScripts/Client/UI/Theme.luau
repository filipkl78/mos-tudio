--!nonstrict
-- Theme: one consistent, colourful, rounded simulator look.

local Theme = {}

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

Theme.Font = Enum.Font.FredokaOne
Theme.FontBody = Enum.Font.GothamBold

Theme.Colors = {
	Ink = c(28, 26, 44), -- outlines / dark text
	Text = c(40, 38, 60),
	SubText = c(110, 112, 140),
	White = c(255, 255, 255),
	Panel = c(255, 255, 255),
	PanelAlt = c(240, 243, 252),
	PanelDark = c(222, 228, 245),
	Shade = c(15, 12, 30),

	Blue = c(64, 156, 255),
	BlueDark = c(36, 104, 220),
	Green = c(70, 210, 110),
	GreenDark = c(30, 150, 70),
	Red = c(255, 84, 104),
	RedDark = c(200, 40, 70),
	Yellow = c(255, 200, 60),
	YellowDark = c(230, 140, 20),
	Purple = c(170, 100, 255),
	PurpleDark = c(110, 50, 200),
	Pink = c(255, 110, 190),
	PinkDark = c(210, 50, 140),
	Orange = c(255, 150, 60),
	OrangeDark = c(220, 90, 20),
	Teal = c(40, 210, 210),
	TealDark = c(20, 140, 160),
	Gray = c(170, 175, 195),
	GrayDark = c(110, 115, 135),

	Cash = c(110, 220, 90),
	Gems = c(90, 200, 255),
	Rebirth = c(255, 150, 70),
	WorldToken = c(120, 230, 200),
	Event = c(255, 120, 220),
}

-- pairs used for button gradients (top, bottom)
Theme.ButtonColors = {
	Blue = { Theme.Colors.Blue, Theme.Colors.BlueDark },
	Green = { Theme.Colors.Green, Theme.Colors.GreenDark },
	Red = { Theme.Colors.Red, Theme.Colors.RedDark },
	Yellow = { Theme.Colors.Yellow, Theme.Colors.YellowDark },
	Purple = { Theme.Colors.Purple, Theme.Colors.PurpleDark },
	Pink = { Theme.Colors.Pink, Theme.Colors.PinkDark },
	Orange = { Theme.Colors.Orange, Theme.Colors.OrangeDark },
	Teal = { Theme.Colors.Teal, Theme.Colors.TealDark },
	Gray = { Theme.Colors.Gray, Theme.Colors.GrayDark },
	White = { c(255, 255, 255), c(220, 225, 240) },
}

Theme.Corner = 14
Theme.Stroke = 3

return Theme
