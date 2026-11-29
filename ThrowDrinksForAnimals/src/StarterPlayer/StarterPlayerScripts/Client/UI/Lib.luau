--!nonstrict
-- Lib: small declarative UI toolkit used by every menu.
--   Lib.New(class, props, children)  with helper props:
--     Corner, Stroke, StrokeColor, Gradient {c1, c2, rot}, Padding, List {...}, Grid {...},
--     MaxText, OnClick, Hover, Aspect
-- plus components: Button, Window, Tabs, Scroll, Progress, Toggle, Slider, Card, Viewport...

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Theme)
local C = Theme.Colors

local Lib = {}
Lib.Theme = Theme
Lib.ClickSound = nil -- set by AudioController: function()

local SPECIAL = {
	Corner = true, Stroke = true, StrokeColor = true, Gradient = true, Padding = true, List = true,
	Grid = true, MaxText = true, OnClick = true, Hover = true, Aspect = true, Children = true, Scale = true,
}

function Lib.New(class: string, props, children)
	local inst = Instance.new(class)
	props = props or {}
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
	end
	if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
		inst.Font = Theme.Font
		inst.TextColor3 = C.White
		inst.TextScaled = true
		inst.BackgroundTransparency = 1
	end
	if inst:IsA("ImageLabel") or inst:IsA("ImageButton") or inst:IsA("ViewportFrame") then
		inst.BackgroundTransparency = 1
	end
	if inst:IsA("TextButton") or inst:IsA("ImageButton") then
		inst.AutoButtonColor = false
	end
	for k, v in pairs(props) do
		if not SPECIAL[k] and k ~= "Parent" then
			inst[k] = v
		end
	end
	if props.Corner then
		local corner = Instance.new("UICorner")
		local radius: any = props.Corner
		if typeof(radius) == "UDim" then
			corner.CornerRadius = radius
		else
			corner.CornerRadius = UDim.new(0, tonumber(radius) or 0)
		end
		corner.Parent = inst
	end
	if props.Stroke then
		local s = Instance.new("UIStroke")
		s.Thickness = type(props.Stroke) == "number" and props.Stroke or Theme.Stroke
		s.Color = props.StrokeColor or C.Ink
		s.ApplyStrokeMode = (inst:IsA("TextLabel") or inst:IsA("TextBox")) and props.TextStroke and Enum.ApplyStrokeMode.Contextual or Enum.ApplyStrokeMode.Border
		s.LineJoinMode = Enum.LineJoinMode.Round
		s.Parent = inst
	end
	if props.Gradient then
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new(props.Gradient[1], props.Gradient[2] or props.Gradient[1])
		g.Rotation = props.Gradient[3] or 90
		g.Parent = inst
	end
	if props.Padding then
		local p = Instance.new("UIPadding")
		local v = props.Padding
		if type(v) == "number" then
			v = { v, v, v, v }
		end
		p.PaddingTop = UDim.new(0, v[1])
		p.PaddingRight = UDim.new(0, v[2])
		p.PaddingBottom = UDim.new(0, v[3])
		p.PaddingLeft = UDim.new(0, v[4])
		p.Parent = inst
	end
	if props.List then
		local l = Instance.new("UIListLayout")
		l.FillDirection = props.List.Dir or Enum.FillDirection.Vertical
		l.Padding = UDim.new(0, props.List.Padding or 6)
		l.HorizontalAlignment = props.List.HAlign or Enum.HorizontalAlignment.Left
		l.VerticalAlignment = props.List.VAlign or Enum.VerticalAlignment.Top
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.Parent = inst
	end
	if props.Grid then
		local g = Instance.new("UIGridLayout")
		g.CellSize = props.Grid.Cell or UDim2.fromOffset(110, 130)
		g.CellPadding = props.Grid.Padding or UDim2.fromOffset(8, 8)
		g.SortOrder = Enum.SortOrder.LayoutOrder
		g.HorizontalAlignment = props.Grid.HAlign or Enum.HorizontalAlignment.Left
		g.Parent = inst
	end
	if props.MaxText then
		local t = Instance.new("UITextSizeConstraint")
		t.MaxTextSize = props.MaxText
		t.MinTextSize = math.min(8, props.MaxText)
		t.Parent = inst
	end
	if props.Aspect then
		local a = Instance.new("UIAspectRatioConstraint")
		a.AspectRatio = props.Aspect
		a.Parent = inst
	end
	if props.Hover or props.OnClick then
		Lib.Interactive(inst, props.OnClick)
	end
	for _, child in ipairs(children or {}) do
		child.Parent = inst
	end
	if props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

function Lib.Tween(obj, time, goal, style, dir)
	local tw = TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
	tw:Play()
	return tw
end

-- hover grow + press squish + click sound
function Lib.Interactive(btn: GuiObject, onClick)
	local scale = btn:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = btn
	btn.MouseEnter:Connect(function()
		Lib.Tween(scale, 0.12, { Scale = 1.06 })
	end)
	btn.MouseLeave:Connect(function()
		Lib.Tween(scale, 0.12, { Scale = 1 })
	end)
	if btn:IsA("GuiButton") then
		btn.MouseButton1Down:Connect(function()
			Lib.Tween(scale, 0.08, { Scale = 0.94 })
		end)
		btn.MouseButton1Up:Connect(function()
			Lib.Tween(scale, 0.12, { Scale = 1.04 })
		end)
		btn.SelectionGained:Connect(function()
			Lib.Tween(scale, 0.12, { Scale = 1.06 })
		end)
		btn.SelectionLost:Connect(function()
			Lib.Tween(scale, 0.12, { Scale = 1 })
		end)
		if onClick then
			btn.Activated:Connect(function()
				if Lib.ClickSound then
					Lib.ClickSound()
				end
				onClick()
			end)
		end
	end
end

function Lib.Text(props)
	props.TextStrokeTransparency = props.TextStrokeTransparency or 0
	props.TextStrokeColor3 = props.TextStrokeColor3 or C.Ink
	return Lib.New("TextLabel", props)
end

function Lib.DarkText(props)
	props.TextColor3 = props.TextColor3 or C.Text
	props.TextStrokeTransparency = 1
	return Lib.New("TextLabel", props)
end

-- chunky gradient button
function Lib.Button(props)
	local colors = Theme.ButtonColors[props.Color or "Blue"] or Theme.ButtonColors.Blue
	local btn = Lib.New("TextButton", {
		Name = props.Name or "Button",
		Size = props.Size or UDim2.fromOffset(140, 44),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		BackgroundColor3 = C.White,
		BackgroundTransparency = 0,
		Text = "",
		Corner = props.Corner or 12,
		Stroke = 3,
		Gradient = { colors[1], colors[2], 90 },
		OnClick = props.OnClick,
		Visible = props.Visible ~= false,
		ZIndex = props.ZIndex,
		Parent = props.Parent,
	})
	local label = Lib.Text({
		Name = "Label",
		Size = UDim2.new(1, -12, 1, -8),
		Position = UDim2.fromOffset(6, 4),
		Text = props.Text or "",
		MaxText = props.TextSize or 26,
		ZIndex = props.ZIndex,
		Parent = btn,
	})
	btn:SetAttribute("Color", props.Color or "Blue")
	return btn, label
end

function Lib.SetButtonColor(btn: GuiObject, colorName: string)
	local colors = Theme.ButtonColors[colorName] or Theme.ButtonColors.Blue
	local g = btn:FindFirstChildOfClass("UIGradient")
	if g then
		g.Color = ColorSequence.new(colors[1], colors[2])
	end
	btn:SetAttribute("Color", colorName)
end

function Lib.SetButtonText(btn: GuiObject, text: string)
	local l = btn:FindFirstChild("Label")
	if l then
		l.Text = text
	end
end

-- big round icon button used by the HUD rails
function Lib.IconButton(props)
	local colors = Theme.ButtonColors[props.Color or "White"]
	local btn = Lib.New("TextButton", {
		Name = props.Name or "IconButton",
		Size = props.Size or UDim2.fromOffset(66, 66),
		Position = props.Position,
		LayoutOrder = props.LayoutOrder,
		BackgroundColor3 = C.White,
		BackgroundTransparency = 0,
		Text = "",
		Corner = 18,
		Stroke = 3,
		Gradient = { colors[1], colors[2], 90 },
		OnClick = props.OnClick,
		Parent = props.Parent,
	})
	Lib.New("TextLabel", {
		Name = "Icon",
		Size = UDim2.new(1, 0, 0.66, 0),
		Position = UDim2.fromScale(0, 0.04),
		Text = props.Icon or "?",
		TextColor3 = C.White,
		Parent = btn,
	})
	Lib.Text({
		Name = "Label",
		Size = UDim2.new(1.2, 0, 0.32, 0),
		Position = UDim2.new(-0.1, 0, 0.7, 0),
		Text = props.Text or "",
		MaxText = 16,
		Parent = btn,
	})
	local badge = Lib.New("TextLabel", {
		Name = "Badge",
		Size = UDim2.fromOffset(22, 22),
		Position = UDim2.new(1, -14, 0, -8),
		BackgroundColor3 = C.Red,
		BackgroundTransparency = 0,
		Text = "!",
		Corner = 11,
		Stroke = 2,
		Visible = false,
		ZIndex = 5,
		Parent = btn,
	})
	badge.TextColor3 = C.White
	return btn
end

function Lib.SetBadge(btn: GuiObject, value)
	local badge = btn:FindFirstChild("Badge")
	if badge then
		badge.Visible = value ~= nil and value ~= false and value ~= 0
		if type(value) == "number" then
			badge.Text = value > 9 and "9+" or tostring(value)
		else
			badge.Text = "!"
		end
	end
end

-- white rounded panel
function Lib.Panel(props)
	props.BackgroundColor3 = props.BackgroundColor3 or C.Panel
	props.BackgroundTransparency = props.BackgroundTransparency or 0
	props.Corner = props.Corner or Theme.Corner
	if props.Stroke == nil then
		props.Stroke = 3
	end
	return Lib.New("Frame", props)
end

function Lib.Scroll(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.ScrollBarThickness = props.ScrollBarThickness or 8
	props.ScrollBarImageColor3 = props.ScrollBarImageColor3 or C.GrayDark
	props.AutomaticCanvasSize = props.AutomaticCanvasSize or Enum.AutomaticSize.Y
	props.CanvasSize = props.CanvasSize or UDim2.new()
	props.ScrollingDirection = props.ScrollingDirection or Enum.ScrollingDirection.Y
	props.ElasticBehavior = Enum.ElasticBehavior.Always
	props.Selectable = false
	return Lib.New("ScrollingFrame", props)
end

-- removes all content children but keeps styling / layout objects (UICorner, UIStroke,
-- UIGradient, UIPadding, layouts, constraints, UIScale)
function Lib.Clear(parent: Instance, _keepLayouts)
	for _, c in ipairs(parent:GetChildren()) do
		if not c:IsA("UIComponent") then
			c:Destroy()
		end
	end
end

-- progress bar: returns frame + setter(fraction, text, colorOverride)
function Lib.Progress(props)
	local frame = Lib.New("Frame", {
		Name = props.Name or "Progress",
		Size = props.Size or UDim2.new(1, 0, 0, 22),
		Position = props.Position,
		LayoutOrder = props.LayoutOrder,
		BackgroundColor3 = C.PanelDark,
		BackgroundTransparency = 0,
		Corner = 10,
		Stroke = 2,
		Parent = props.Parent,
	})
	local fill = Lib.New("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = C.White,
		BackgroundTransparency = 0,
		Corner = 10,
		Gradient = { props.Color or C.Green, (props.Color or C.Green):Lerp(C.Ink, 0.25), 90 },
		Parent = frame,
	})
	local label = Lib.Text({ Name = "Label", Size = UDim2.new(1, -8, 1, -4), Position = UDim2.fromOffset(4, 2), Text = "", MaxText = 18, ZIndex = 3, Parent = frame })
	local function set(fraction, text, color)
		fraction = math.clamp(fraction or 0, 0, 1)
		Lib.Tween(fill, 0.25, { Size = UDim2.fromScale(fraction, 1) })
		fill.Visible = fraction > 0.001
		if text then
			label.Text = text
		end
		if color then
			local g = fill:FindFirstChildOfClass("UIGradient")
			g.Color = ColorSequence.new(color, color:Lerp(C.Ink, 0.25))
		end
	end
	return frame, set
end

function Lib.Toggle(props)
	local frame = Lib.New("Frame", { Name = props.Name or "Toggle", Size = props.Size or UDim2.new(1, 0, 0, 44), LayoutOrder = props.LayoutOrder, BackgroundTransparency = 1, Parent = props.Parent })
	Lib.DarkText({ Size = UDim2.new(1, -90, 1, 0), Text = props.Text, TextXAlignment = Enum.TextXAlignment.Left, MaxText = 22, Parent = frame })
	local value = props.Value == true
	local btn, label = Lib.Button({ Size = UDim2.fromOffset(80, 36), Position = UDim2.new(1, -80, 0.5, -18), Color = value and "Green" or "Gray", Text = value and "ON" or "OFF", TextSize = 20, Parent = frame })
	local function set(v)
		value = v
		Lib.SetButtonColor(btn, value and "Green" or "Gray")
		label.Text = value and "ON" or "OFF"
	end
	btn.Activated:Connect(function()
		set(not value)
		if props.OnChange then
			props.OnChange(value)
		end
	end)
	return frame, set
end

function Lib.Slider(props)
	local frame = Lib.New("Frame", { Name = props.Name or "Slider", Size = props.Size or UDim2.new(1, 0, 0, 50), LayoutOrder = props.LayoutOrder, BackgroundTransparency = 1, Parent = props.Parent })
	local title = Lib.DarkText({ Size = UDim2.new(0.45, 0, 1, 0), Text = props.Text, TextXAlignment = Enum.TextXAlignment.Left, MaxText = 22, Parent = frame })
	local bar = Lib.New("TextButton", { Size = UDim2.new(0.5, 0, 0, 14), Position = UDim2.new(0.47, 0, 0.5, -7), BackgroundColor3 = C.PanelDark, BackgroundTransparency = 0, Text = "", Corner = 7, Stroke = 2, Parent = frame })
	local fill = Lib.New("Frame", { Size = UDim2.fromScale(props.Value or 0.5, 1), BackgroundColor3 = C.Blue, BackgroundTransparency = 0, Corner = 7, Parent = bar })
	local knob = Lib.New("Frame", { Size = UDim2.fromOffset(26, 26), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(props.Value or 0.5, 0, 0.5, 0), BackgroundColor3 = C.White, BackgroundTransparency = 0, Corner = 13, Stroke = 3, Parent = bar })
	local value = props.Value or 0.5
	local dragging = false
	local function set(v, fire)
		value = math.clamp(v, 0, 1)
		fill.Size = UDim2.fromScale(value, 1)
		knob.Position = UDim2.new(value, 0, 0.5, 0)
		title.Text = props.Text .. "  " .. math.floor(value * 100) .. "%"
		if fire and props.OnChange then
			props.OnChange(value)
		end
	end
	local function fromInput(input)
		local rel = (input.Position.X - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1)
		set(rel, true)
	end
	bar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			fromInput(input)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			fromInput(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if dragging and props.OnRelease then
				props.OnRelease(value)
			end
			dragging = false
		end
	end)
	-- gamepad: left/right while selected
	bar.SelectionGained:Connect(function() end)
	set(value, false)
	return frame, set
end

function Lib.SearchBox(props)
	local box = Lib.New("TextBox", {
		Name = "Search",
		Size = props.Size or UDim2.fromOffset(200, 36),
		Position = props.Position,
		BackgroundColor3 = C.PanelAlt,
		BackgroundTransparency = 0,
		PlaceholderText = props.Placeholder or "🔍 Search...",
		PlaceholderColor3 = C.SubText,
		Text = "",
		TextColor3 = C.Text,
		ClearTextOnFocus = false,
		Corner = 10,
		Stroke = 2,
		MaxText = 20,
		Padding = { 2, 8, 2, 8 },
		LayoutOrder = props.LayoutOrder,
		Parent = props.Parent,
	})
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if props.OnChange then
			props.OnChange(string.lower(box.Text))
		end
	end)
	return box
end

-- cycling button used for sort / filter choices
function Lib.Cycle(props)
	local idx = 1
	local btn, label = Lib.Button({ Size = props.Size or UDim2.fromOffset(150, 36), Position = props.Position, Color = props.Color or "Purple", Text = props.Prefix .. props.Options[1], TextSize = 18, LayoutOrder = props.LayoutOrder, Parent = props.Parent })
	btn.Activated:Connect(function()
		idx = idx % #props.Options + 1
		label.Text = props.Prefix .. props.Options[idx]
		props.OnChange(props.Options[idx])
	end)
	return btn
end

------------------------------------------------------------------------------------------
-- Viewport icons (real 3D models as icons)
------------------------------------------------------------------------------------------
function Lib.FitCamera(vp: ViewportFrame, model: Model, angle)
	local cam = vp.CurrentCamera or Instance.new("Camera")
	cam.FieldOfView = 35
	cam.Parent = vp
	vp.CurrentCamera = cam
	local cf, size = model:GetBoundingBox()
	local radius = size.Magnitude * 0.5
	local dist = radius / math.tan(math.rad(cam.FieldOfView / 2)) * (angle and angle.Zoom or 1.05)
	local dir = (angle and angle.Dir or Vector3.new(0.55, 0.3, -1)).Unit
	cam.CFrame = CFrame.lookAt(cf.Position + dir * dist, cf.Position)
	return cam
end

-- builder: function() -> Model ; opts: {Silhouette, Size, Position, Spin, Dir}
function Lib.Viewport(props, builder)
	local vp = Lib.New("ViewportFrame", {
		Name = props.Name or "Icon",
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		Ambient = Color3.fromRGB(190, 190, 200),
		LightColor = Color3.fromRGB(255, 250, 240),
		LightDirection = Vector3.new(-1, -2, -1),
		ZIndex = props.ZIndex,
		Parent = props.Parent,
	})
	local ok, model = pcall(builder)
	if ok and model then
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("BillboardGui") then
				d:Destroy()
			end
		end
		model.Parent = vp
		Lib.FitCamera(vp, model, { Dir = props.Dir })
		if props.Silhouette then
			vp.ImageColor3 = Color3.new(0, 0, 0)
			vp.ImageTransparency = 0.35
		end
	end
	return vp
end

-- standard item card used in grids
function Lib.Card(props)
	local rc = props.RarityColor or C.Gray
	local card = Lib.New("TextButton", {
		Name = props.Name or "Card",
		Size = props.Size or UDim2.fromOffset(110, 130),
		LayoutOrder = props.LayoutOrder,
		BackgroundColor3 = C.White,
		BackgroundTransparency = 0,
		Text = "",
		Corner = 12,
		Stroke = 3,
		Gradient = { rc:Lerp(C.White, 0.55), rc:Lerp(C.White, 0.15), 90 },
		OnClick = props.OnClick,
		Parent = props.Parent,
	})
	if props.Builder then
		Lib.Viewport({ Size = UDim2.new(1, -10, 0.62, 0), Position = UDim2.fromOffset(5, 4), Silhouette = props.Silhouette, Parent = card }, props.Builder)
	elseif props.Icon then
		Lib.New("TextLabel", { Size = UDim2.new(1, -10, 0.58, 0), Position = UDim2.fromOffset(5, 6), Text = props.Icon, Parent = card })
	end
	Lib.Text({ Name = "Title", Size = UDim2.new(1, -8, 0.18, 0), Position = UDim2.new(0, 4, 0.62, 0), Text = props.Title or "", MaxText = 18, Parent = card })
	Lib.Text({ Name = "Sub", Size = UDim2.new(1, -8, 0.16, 0), Position = UDim2.new(0, 4, 0.8, 0), Text = props.Sub or "", MaxText = 15, TextColor3 = props.SubColor or C.White, Parent = card })
	if props.Badge then
		Lib.Text({ Name = "Badge", Size = UDim2.fromOffset(46, 22), Position = UDim2.new(1, -50, 0, 4), BackgroundColor3 = props.BadgeColor or C.Ink, BackgroundTransparency = 0.1, Text = props.Badge, MaxText = 14, Corner = 8, ZIndex = 3, Parent = card })
	end
	if props.Corner2 then
		Lib.Text({ Name = "Corner2", Size = UDim2.fromOffset(30, 22), Position = UDim2.fromOffset(4, 4), Text = props.Corner2, MaxText = 18, ZIndex = 3, Parent = card })
	end
	return card
end

-- centred modal window with title bar and close button
function Lib.Window(props)
	local root = Lib.Panel({
		Name = props.Name or "Window",
		Size = props.Size or UDim2.fromOffset(860, 540),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		BackgroundColor3 = C.Panel,
		Visible = false,
		Parent = props.Parent,
	})
	local accent = props.Color or C.Blue
	local header = Lib.New("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 56),
		BackgroundColor3 = C.White,
		BackgroundTransparency = 0,
		Corner = Theme.Corner,
		Gradient = { accent, accent:Lerp(C.Ink, 0.3), 90 },
		Parent = root,
	})
	Lib.New("Frame", { Size = UDim2.new(1, 0, 0, 14), Position = UDim2.new(0, 0, 1, -14), BackgroundColor3 = accent:Lerp(C.Ink, 0.3), BackgroundTransparency = 0, Parent = header })
	Lib.Text({ Name = "Title", Size = UDim2.new(1, -140, 0, 40), Position = UDim2.fromOffset(18, 8), Text = (props.Icon and (props.Icon .. "  ") or "") .. (props.Title or ""), TextXAlignment = Enum.TextXAlignment.Left, MaxText = 32, Parent = header })
	local close = Lib.Button({ Name = "Close", Size = UDim2.fromOffset(44, 44), Position = UDim2.new(1, -52, 0, 6), Color = "Red", Text = "✕", TextSize = 24, Parent = header })
	local content = Lib.New("Frame", {
		Name = "Content",
		Size = UDim2.new(1, -24, 1, -72),
		Position = UDim2.fromOffset(12, 64),
		BackgroundTransparency = 1,
		Parent = root,
	})
	local scale = Instance.new("UIScale")
	scale.Parent = root
	return root, content, close, header
end

-- tab bar: tabs = { {Id, Text}, ... } ; returns frame, select(id)
function Lib.Tabs(props)
	local bar = Lib.New("ScrollingFrame", {
		Name = "Tabs",
		Size = props.Size or UDim2.new(1, 0, 0, 42),
		Position = props.Position,
		BackgroundTransparency = 1,
		ScrollBarThickness = 0,
		ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(),
		List = { Dir = Enum.FillDirection.Horizontal, Padding = 6 },
		Parent = props.Parent,
	})
	local buttons = {}
	local current
	local function select(id)
		current = id
		for tid, b in pairs(buttons) do
			Lib.SetButtonColor(b, tid == id and (props.ActiveColor or "Yellow") or (props.Color or "Blue"))
		end
		if props.OnSelect then
			props.OnSelect(id)
		end
	end
	for i, tab in ipairs(props.Tabs) do
		local w = tab.Width or math.max(90, #tab.Text * 11 + 30)
		local b = Lib.Button({ Size = UDim2.fromOffset(w, 38), Text = tab.Text, TextSize = 18, Color = props.Color or "Blue", LayoutOrder = i, Parent = bar })
		buttons[tab.Id] = b
		b.Activated:Connect(function()
			select(tab.Id)
		end)
	end
	return bar, select, function()
		return current
	end, buttons
end

-- small stat row: icon + label + value
function Lib.StatRow(props)
	local row = Lib.New("Frame", { Name = props.Name or "Stat", Size = props.Size or UDim2.new(1, 0, 0, 30), LayoutOrder = props.LayoutOrder, BackgroundTransparency = 1, Parent = props.Parent })
	Lib.DarkText({ Name = "Key", Size = UDim2.new(0.55, 0, 1, 0), Text = props.Label, TextXAlignment = Enum.TextXAlignment.Left, MaxText = 19, TextColor3 = C.SubText, Parent = row })
	local value = Lib.DarkText({ Name = "Value", Size = UDim2.new(0.45, 0, 1, 0), Position = UDim2.fromScale(0.55, 0), Text = props.Value or "", TextXAlignment = Enum.TextXAlignment.Right, MaxText = 19, Parent = row })
	return row, value
end

return Lib
