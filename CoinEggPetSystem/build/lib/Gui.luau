--[[
	Gui
	Klocki do budowania interfejsu (styl premium simulator): panele z gradientem i obrysem,
	przyciski 3D, ikony monet z koroną, ikony rysowane z Frame'ów (łapka, suwaki, kłódka, ptaszek).
	Theme (kolory) jest przekazywany z modułu gry: ReplicatedStorage > Shared > Modules > Theme.
]]

local R = require("./R")

local Instance, Vector2, Color3, Enum, UDim, UDim2, Font =
	R.Instance, R.Vector2, R.Color3, R.Enum, R.UDim, R.UDim2, R.Font
local ColorSequence, ColorSequenceKeypoint, NumberSequence, NumberSequenceKeypoint =
	R.ColorSequence, R.ColorSequenceKeypoint, R.NumberSequence, R.NumberSequenceKeypoint

local Gui = {}

Gui.Font = Font.fromEnum(Enum.Font.FredokaOne)
Gui.TitleFont = Font.fromEnum(Enum.Font.LuckiestGuy)

local Theme: any = nil
local CurrencyConfig: any = nil

function Gui.Setup(context: any)
	Theme = context.Theme
	CurrencyConfig = context.CurrencyConfig
end

function Gui.new(className: string, props: { [string]: any }?, children: { any }?): any
	local instance = Instance.new(className)
	local parent = nil
	if props then
		for key, value in props do
			if key == "Parent" then
				parent = value
			else
				instance[key] = value
			end
		end
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

local function withDefaults(props: { [string]: any }?, defaults: { [string]: any }): { [string]: any }
	local merged = table.clone(defaults)
	if props then
		for key, value in props do
			merged[key] = value
		end
	end
	return merged
end

function Gui.frame(props: { [string]: any }?, children: { any }?): any
	return Gui.new("Frame", withDefaults(props, { BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1) }), children)
end

function Gui.holder(props: { [string]: any }?, children: { any }?): any
	return Gui.new("Frame", withDefaults(props, { BorderSizePixel = 0, BackgroundTransparency = 1 }), children)
end

function Gui.corner(radius: any): any
	local corner = Instance.new("UICorner")
	if typeof(radius) == "UDim" then
		corner.CornerRadius = radius
	else
		corner.CornerRadius = UDim.new(0, radius or 12)
	end
	return corner
end

function Gui.round(): any
	return Gui.corner(UDim.new(0.5, 0))
end

function Gui.stroke(thickness: number, color: any, transparency: number?, name: string?): any
	local stroke = Instance.new("UIStroke")
	stroke.Name = name or "UIStroke"
	stroke.Thickness = thickness
	stroke.Color = color or Color3.new(0, 0, 0)
	stroke.Transparency = transparency or 0
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	return stroke
end

function Gui.textStroke(thickness: number?, color: any?): any
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness or 2
	stroke.Color = color or Theme.Colors.Outline
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	return stroke
end

function Gui.gradient(color: any, rotation: number?, transparency: any?, name: string?): any
	local gradient = Instance.new("UIGradient")
	gradient.Name = name or "UIGradient"
	gradient.Color = if typeof(color) == "Color3" then ColorSequence.new(color) else color
	gradient.Rotation = rotation or 90
	if transparency then
		gradient.Transparency = transparency
	end
	return gradient
end

function Gui.vertical(top: any, bottom: any): any
	return ColorSequence.new({ ColorSequenceKeypoint.new(0, top), ColorSequenceKeypoint.new(1, bottom) })
end

function Gui.numbers(points: { { number } }): any
	local keypoints = {}
	for _, point in points do
		table.insert(keypoints, NumberSequenceKeypoint.new(point[1], point[2]))
	end
	return NumberSequence.new(keypoints)
end

function Gui.padding(top: number, bottom: number?, left: number?, right: number?): any
	return Gui.new("UIPadding", {
		PaddingTop = UDim.new(0, top),
		PaddingBottom = UDim.new(0, bottom or top),
		PaddingLeft = UDim.new(0, left or top),
		PaddingRight = UDim.new(0, right or left or top),
	})
end

function Gui.list(direction: string, padding: number, horizontal: string?, vertical: string?): any
	return Gui.new("UIListLayout", {
		FillDirection = if direction == "Horizontal" then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		Padding = UDim.new(0, padding),
		HorizontalAlignment = Enum.HorizontalAlignment[horizontal or "Left"],
		VerticalAlignment = Enum.VerticalAlignment[vertical or "Top"],
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
end

function Gui.scale(name: string, value: number?): any
	return Gui.new("UIScale", { Name = name, Scale = value or 1 })
end

function Gui.textLimit(maxSize: number, minSize: number?): any
	return Gui.new("UITextSizeConstraint", { MaxTextSize = maxSize, MinTextSize = minSize or 1 })
end

export type LabelProps = { [string]: any }

-- TextLabel: przezroczyste tło, Fredoka One, skalowany tekst z obrysem.
function Gui.label(props: LabelProps): any
	local maxSize = props.MaxTextSize or 32
	local strokeThickness = props.StrokeThickness
	local strokeColor = props.StrokeColor
	local noStroke = props.NoStroke
	local title = props.Title
	local clean = table.clone(props)
	clean.MaxTextSize = nil
	clean.StrokeThickness = nil
	clean.StrokeColor = nil
	clean.NoStroke = nil
	clean.Title = nil
	local label = Gui.new("TextLabel", withDefaults(clean, {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = if title then Gui.TitleFont else Gui.Font,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		Text = "",
	}))
	Gui.textLimit(maxSize).Parent = label
	if not noStroke then
		Gui.textStroke(strokeThickness or 2, strokeColor).Parent = label
	end
	return label
end

-- ===== Panele =====

export type PanelOptions = {
	AnchorPoint: any?,
	Position: any?,
	Radius: number?,
	StrokeColors: any?,
	Visible: boolean?,
	ZIndex: number?,
}

-- Zwraca (kontener z UIScale "AutoScale", okno "Window" z UIScale "PopScale").
function Gui.panel(name: string, size: any, options: PanelOptions?): (any, any)
	local o = options or {}
	local container = Gui.holder({
		Name = name,
		Size = size,
		AnchorPoint = o.AnchorPoint or Vector2.new(0.5, 0.5),
		Position = o.Position or UDim2.fromScale(0.5, 0.5),
		Visible = if o.Visible == nil then false else o.Visible,
	}, { Gui.scale("AutoScale") })
	local window = Gui.frame({
		Name = "Window",
		Size = UDim2.fromScale(1, 1),
		Active = true,
	}, {
		Gui.corner(o.Radius or 24),
		Gui.gradient(Gui.vertical(Theme.Colors.PanelTop, Theme.Colors.PanelBottom), 90),
		Gui.scale("PopScale"),
	})
	local stroke = Gui.stroke(3.5, Color3.new(1, 1, 1), 0, "Stroke")
	Gui.gradient(o.StrokeColors or Gui.vertical(Color3.fromRGB(150, 120, 255), Color3.fromRGB(70, 200, 255)), 45).Parent = stroke
	stroke.Parent = window
	-- połysk szkła u góry panelu
	Gui.frame({
		Name = "Gloss",
		Size = UDim2.new(1, -20, 0, 46),
		Position = UDim2.fromOffset(10, 6),
		BackgroundTransparency = 0.93,
	}, { Gui.corner(18) }).Parent = window
	window.Parent = container
	return container, window
end

-- Ciemna "wnęka" wewnątrz panelu (np. tło listy).
function Gui.inset(props: { [string]: any }, children: { any }?): any
	local radius = props.Radius or 16
	local clean = table.clone(props)
	clean.Radius = nil
	local frame = Gui.frame(withDefaults(clean, {
		BackgroundColor3 = Theme.Colors.PanelInner,
		BackgroundTransparency = 0.05,
	}), children)
	Gui.corner(radius).Parent = frame
	Gui.stroke(2, Theme.Colors.PanelStroke, 0.35).Parent = frame
	return frame
end

function Gui.pill(name: string, size: any, text: string, colors: any?, props: { [string]: any }?): any
	local frame = Gui.frame(withDefaults(props, {
		Name = name,
		Size = size,
		BackgroundColor3 = Color3.new(1, 1, 1),
	}), {
		Gui.round(),
		Gui.gradient(colors or Gui.vertical(Theme.Colors.PanelInnerLight, Theme.Colors.PanelInner), 90),
		Gui.stroke(2, Theme.Colors.PanelStroke, 0.2),
	})
	Gui.label({
		Name = "Label",
		Text = text,
		Size = UDim2.new(1, -18, 1, -8),
		Position = UDim2.fromOffset(9, 4),
		MaxTextSize = 22,
	}).Parent = frame
	return frame
end

-- ===== Przyciski =====

export type ButtonOptions = {
	Sub: string?,
	KeyHint: string?,
	Radius: number?,
	TextSize: number?,
	Position: any?,
	AnchorPoint: any?,
	LayoutOrder: number?,
	NoLabel: boolean?,
	LabelPosition: any?,
	LabelSize: any?,
}

function Gui.button3D(name: string, size: any, styleName: string, text: string, options: ButtonOptions?): any
	local o = options or {}
	local style = Theme.Buttons[styleName] or Theme.Buttons.Gray
	local radius = o.Radius or 14
	local button = Gui.new("TextButton", {
		Name = name,
		Size = size,
		Position = o.Position or UDim2.new(),
		AnchorPoint = o.AnchorPoint or Vector2.new(),
		LayoutOrder = o.LayoutOrder or 0,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Selectable = true,
	})
	button:SetAttribute("Style", styleName)
	Gui.frame({
		Name = "Shadow",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, 5),
		BackgroundColor3 = style.Shadow,
	}, { Gui.corner(radius) }).Parent = button
	local face = Gui.frame({
		Name = "Face",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, 0),
	}, {
		Gui.corner(radius),
		Gui.gradient(Gui.vertical(style.Top, style.Bottom), 90),
		Gui.stroke(2.5, Theme.Colors.PanelStroke, 0.1),
	})
	Gui.frame({
		Name = "Shine",
		Size = UDim2.new(1, -12, 0.4, 0),
		Position = UDim2.fromOffset(6, 4),
		BackgroundTransparency = 0.72,
	}, { Gui.corner(math.max(radius - 5, 4)) }).Parent = face
	if not o.NoLabel then
		local hasSub = o.Sub ~= nil
		Gui.label({
			Name = "Label",
			Text = text,
			Size = o.LabelSize or (if hasSub then UDim2.new(1, -14, 0.56, 0) else UDim2.new(1, -16, 1, -10)),
			Position = o.LabelPosition or (if hasSub then UDim2.new(0, 7, 0.06, 0) else UDim2.fromOffset(8, 5)),
			MaxTextSize = o.TextSize or 26,
			StrokeThickness = 2.2,
		}).Parent = face
		if hasSub then
			Gui.label({
				Name = "Sub",
				Text = o.Sub,
				Size = UDim2.new(1, -14, 0.32, 0),
				Position = UDim2.new(0, 7, 0.6, 0),
				MaxTextSize = 18,
				TextColor3 = Color3.fromRGB(255, 255, 255),
				TextTransparency = 0.05,
				StrokeThickness = 1.6,
			}).Parent = face
		end
	end
	if o.KeyHint then
		local hint = Gui.frame({
			Name = "KeyHint",
			Size = UDim2.fromOffset(26, 26),
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 6, 0, -9),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			ZIndex = 3,
		}, {
			Gui.corner(8),
			Gui.stroke(2, Theme.Colors.PanelStroke, 0),
		})
		Gui.label({
			Name = "Key",
			Text = o.KeyHint,
			Size = UDim2.fromScale(1, 1),
			TextColor3 = Theme.Colors.TextDark,
			MaxTextSize = 18,
			NoStroke = true,
			ZIndex = 3,
		}).Parent = hint
		hint.Parent = face
	end
	face.Parent = button
	Gui.scale("PressScale").Parent = button
	return button
end

-- Okrągły czerwony przycisk zamknięcia z "X".
function Gui.closeButton(position: any?, anchor: any?): any
	local button = Gui.button3D("Close", UDim2.fromOffset(48, 48), "Red", "", {
		Radius = 24,
		NoLabel = true,
		Position = position or UDim2.new(1, -10, 0, 10),
		AnchorPoint = anchor or Vector2.new(1, 0),
	})
	local face = button:FindFirstChild("Face")
	for _, rotation in { 45, -45 } do
		Gui.frame({
			Name = "Cross",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0.58, 0, 0, 7),
			Rotation = rotation,
			BackgroundColor3 = Color3.new(1, 1, 1),
		}, { Gui.corner(4), Gui.stroke(1.5, Theme.Colors.PanelStroke, 0.3) }).Parent = face
	end
	return button
end

-- ===== Ikony =====

-- Ikona monety (okrąg z gradientem waluty, pierścień, korona z klejnotem, połysk).
function Gui.coinIcon(currencyId: string, name: string?): any
	local currency = CurrencyConfig.Currencies[currencyId]
	local icon = Gui.frame({
		Name = name or currencyId,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
	}, {
		Gui.round(),
		Gui.gradient(currency.Gradient, 45),
		Gui.stroke(2, currency.DarkColor, 0),
	})
	Gui.frame({
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.74, 0.74),
		BackgroundTransparency = 1,
	}, {
		Gui.round(),
		Gui.stroke(1.6, currency.LightColor, 0.05),
	}).Parent = icon
	local crown = Gui.holder({
		Name = "Crown",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.54),
		Size = UDim2.fromScale(0.48, 0.34),
	})
	local crownColor = currency.LightColor
	for _, prong in {
		{ X = 0.14, Y = 0.58, S = 0.5 },
		{ X = 0.86, Y = 0.58, S = 0.5 },
		{ X = 0.5, Y = 0.42, S = 0.66 },
	} do
		Gui.frame({
			Name = "Prong",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(prong.X, prong.Y),
			Size = UDim2.fromScale(prong.S, prong.S),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			Rotation = 45,
			BackgroundColor3 = crownColor,
		}).Parent = crown
	end
	Gui.frame({
		Name = "Band",
		Position = UDim2.fromScale(0, 0.58),
		Size = UDim2.fromScale(1, 0.42),
		BackgroundColor3 = crownColor,
	}, { Gui.corner(2) }).Parent = crown
	Gui.frame({
		Name = "Gem",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.44),
		Size = UDim2.fromScale(0.28, 0.28),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		Rotation = 45,
		BackgroundColor3 = currency.DarkColor,
	}).Parent = crown
	crown.Parent = icon
	Gui.frame({
		Name = "Shine",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.3, 0.24),
		Size = UDim2.fromScale(0.3, 0.14),
		Rotation = -35,
		BackgroundTransparency = 0.35,
	}, { Gui.round() }).Parent = icon
	return icon
end

-- Łapka (przycisk Pets).
function Gui.pawIcon(color: any): any
	local icon = Gui.holder({ Name = "Icon", Size = UDim2.fromScale(1, 1) })
	local function blob(name: string, x: number, y: number, w: number, h: number, rotation: number?)
		Gui.frame({
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(x, y),
			Size = UDim2.fromScale(w, h),
			Rotation = rotation or 0,
			BackgroundColor3 = color,
		}, { Gui.round(), Gui.stroke(2, Theme.Colors.PanelStroke, 0.15) }).Parent = icon
	end
	blob("Pad", 0.5, 0.64, 0.5, 0.4)
	blob("Toe1", 0.2, 0.42, 0.18, 0.24, -25)
	blob("Toe2", 0.38, 0.22, 0.19, 0.25, -8)
	blob("Toe3", 0.62, 0.22, 0.19, 0.25, 8)
	blob("Toe4", 0.8, 0.42, 0.18, 0.24, 25)
	return icon
end

-- Suwaki (przycisk Settings).
function Gui.sliderIcon(color: any): any
	local icon = Gui.holder({ Name = "Icon", Size = UDim2.fromScale(1, 1) })
	for index, knobX in { 0.32, 0.68, 0.45 } do
		local y = 0.22 + (index - 1) * 0.28
		Gui.frame({
			Name = "Bar" .. index,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, y),
			Size = UDim2.fromScale(0.78, 0.1),
			BackgroundColor3 = color,
		}, { Gui.round(), Gui.stroke(1.5, Theme.Colors.PanelStroke, 0.2) }).Parent = icon
		Gui.frame({
			Name = "Knob" .. index,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(knobX, y),
			Size = UDim2.fromScale(0.24, 0.24),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			BackgroundColor3 = color,
		}, { Gui.round(), Gui.stroke(2, Theme.Colors.PanelStroke, 0) }).Parent = icon
	end
	return icon
end

-- Ptaszek (znaczek "założony").
function Gui.checkIcon(color: any): any
	local icon = Gui.holder({ Name = "Check", Size = UDim2.fromScale(1, 1) })
	Gui.frame({
		Name = "Short",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.36, 0.56),
		Size = UDim2.fromScale(0.34, 0.13),
		Rotation = 45,
		BackgroundColor3 = color,
	}, { Gui.round() }).Parent = icon
	Gui.frame({
		Name = "Long",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.58, 0.46),
		Size = UDim2.fromScale(0.56, 0.13),
		Rotation = -50,
		BackgroundColor3 = color,
	}, { Gui.round() }).Parent = icon
	return icon
end

-- Kłódka.
function Gui.lockIcon(color: any): any
	local icon = Gui.holder({ Name = "Lock", Size = UDim2.fromScale(1, 1) })
	Gui.frame({
		Name = "Shackle",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromScale(0.44, 0.5),
		BackgroundTransparency = 1,
	}, { Gui.round(), Gui.stroke(3, color, 0) }).Parent = icon
	local body = Gui.frame({
		Name = "Body",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.66),
		Size = UDim2.fromScale(0.66, 0.46),
		BackgroundColor3 = color,
	}, { Gui.corner(UDim.new(0.2, 0)), Gui.stroke(1.5, Theme.Colors.PanelStroke, 0.2) })
	Gui.frame({
		Name = "Keyhole",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromScale(0.2, 0.32),
		BackgroundColor3 = Theme.Colors.PanelStroke,
	}, { Gui.round() }).Parent = body
	body.Parent = icon
	return icon
end

-- Przełącznik ON/OFF (Switch > Track > Knob, State).
-- asFrame = true tworzy Frame (gdy przełącznik leży wewnątrz innego przycisku).
function Gui.switch(name: string, size: any, props: { [string]: any }?, asFrame: boolean?): any
	local switch
	if asFrame then
		switch = Gui.holder(withDefaults(props, { Name = name, Size = size }))
	else
		switch = Gui.new("TextButton", withDefaults(props, {
			Name = name,
			Size = size,
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
		}))
	end
	local track = Gui.frame({
		Name = "Track",
		Size = UDim2.fromScale(1, 1),
	}, {
		Gui.round(),
		Gui.gradient(Gui.vertical(Theme.Buttons.Gray.Top, Theme.Buttons.Gray.Bottom), 90),
		Gui.stroke(2.5, Theme.Colors.PanelStroke, 0.05),
	})
	Gui.label({
		Name = "State",
		Text = "OFF",
		Size = UDim2.new(0, 30, 1, 0),
		Position = UDim2.new(1, -40, 0, 0),
		MaxTextSize = 15,
		StrokeThickness = 1.5,
	}).Parent = track
	Gui.frame({
		Name = "Knob",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.new(1, -6, 1, -6),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		BackgroundColor3 = Color3.new(1, 1, 1),
	}, { Gui.round(), Gui.stroke(2, Theme.Colors.PanelStroke, 0.1) }).Parent = track
	track.Parent = switch
	Gui.scale("PressScale").Parent = switch
	return switch
end

return Gui
