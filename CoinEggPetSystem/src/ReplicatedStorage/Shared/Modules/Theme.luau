--!strict
--[[
	Theme
	Explorer: ReplicatedStorage > Shared > Modules > Theme

	Kolory i czcionki interfejsu (ciemne, "szklane" panele + kolorowe gradienty przycisków).
	Używane przez skrypty klienta przy zmianach stanu (np. przycisk wyłączony) - zmiana kolorów
	tutaj zmienia wygląd dynamicznych elementów GUI.
]]

export type ButtonStyle = {
	Top: Color3,
	Bottom: Color3,
	Shadow: Color3,
}

local Theme = {}

Theme.Font = Enum.Font.FredokaOne
Theme.TitleFont = Enum.Font.LuckiestGuy

Theme.Colors = {
	PanelTop = Color3.fromRGB(44, 48, 96),
	PanelBottom = Color3.fromRGB(19, 21, 46),
	PanelInner = Color3.fromRGB(26, 29, 62),
	PanelInnerLight = Color3.fromRGB(38, 42, 86),
	PanelStroke = Color3.fromRGB(8, 8, 22),
	Accent = Color3.fromRGB(126, 92, 255),
	Text = Color3.fromRGB(255, 255, 255),
	TextDim = Color3.fromRGB(178, 186, 226),
	TextDark = Color3.fromRGB(16, 16, 34),
	Outline = Color3.fromRGB(14, 14, 30),
	Positive = Color3.fromRGB(110, 255, 130),
	Negative = Color3.fromRGB(255, 92, 92),
	Shadow = Color3.fromRGB(0, 0, 0),
}

Theme.Buttons = {
	Green = { Top = Color3.fromRGB(128, 255, 120), Bottom = Color3.fromRGB(26, 190, 74), Shadow = Color3.fromRGB(10, 112, 44) },
	Blue = { Top = Color3.fromRGB(110, 214, 255), Bottom = Color3.fromRGB(30, 110, 255), Shadow = Color3.fromRGB(14, 58, 160) },
	Purple = { Top = Color3.fromRGB(222, 140, 255), Bottom = Color3.fromRGB(124, 44, 255), Shadow = Color3.fromRGB(70, 20, 160) },
	Orange = { Top = Color3.fromRGB(255, 214, 92), Bottom = Color3.fromRGB(255, 124, 26), Shadow = Color3.fromRGB(170, 70, 6) },
	Red = { Top = Color3.fromRGB(255, 128, 128), Bottom = Color3.fromRGB(222, 30, 64), Shadow = Color3.fromRGB(132, 12, 36) },
	Gold = { Top = Color3.fromRGB(255, 240, 128), Bottom = Color3.fromRGB(255, 170, 0), Shadow = Color3.fromRGB(168, 96, 0) },
	Teal = { Top = Color3.fromRGB(128, 255, 236), Bottom = Color3.fromRGB(0, 182, 196), Shadow = Color3.fromRGB(0, 100, 116) },
	Pink = { Top = Color3.fromRGB(255, 160, 220), Bottom = Color3.fromRGB(240, 60, 160), Shadow = Color3.fromRGB(140, 20, 90) },
	Gray = { Top = Color3.fromRGB(150, 156, 182), Bottom = Color3.fromRGB(88, 94, 122), Shadow = Color3.fromRGB(46, 50, 70) },
	Dark = { Top = Color3.fromRGB(70, 76, 128), Bottom = Color3.fromRGB(40, 44, 84), Shadow = Color3.fromRGB(20, 22, 46) },
} :: { [string]: ButtonStyle }

function Theme.Gradient(top: Color3, bottom: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, top),
		ColorSequenceKeypoint.new(1, bottom),
	})
end

function Theme.ButtonGradient(styleName: string): ColorSequence
	local style = Theme.Buttons[styleName] or Theme.Buttons.Gray
	return Theme.Gradient(style.Top, style.Bottom)
end

-- Kolor tęczy zależny od czasu (animowane elementy Exclusive / Rainbow).
function Theme.RainbowColor(t: number, offset: number?, saturation: number?, value: number?): Color3
	local hue = (t * 0.25 + (offset or 0)) % 1
	return Color3.fromHSV(hue, saturation or 0.75, value or 1)
end

return Theme
