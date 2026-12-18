--[[
	UIUtil
	Explorer: StarterPlayer > StarterPlayerScripts > Controllers > UIUtil

	Wspólne narzędzia GUI:
	- animacje TweenService (hover / press przycisków, otwieranie okien, potrząsanie),
	- skalowanie GUI do rozdzielczości (UIScale o nazwie "AutoScale" - PC, telefon, tablet),
	- gradienty rzadkości i animowane tęczowe gradienty,
	- rozmycie tła przy otwartym oknie.

	Struktura przycisku 3D (tworzona w pliku .rbxl):
		Button (TextButton, przezroczysty)
			Shadow (Frame) - "spód" przycisku
			Face (Frame) + UIGradient + UIStroke - wierzch
				Label (TextLabel), opcjonalnie Sub (TextLabel), KeyHint (TextLabel), Icon (Frame)
			PressScale (UIScale)
]]

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Modules.Theme)
local GameConfig = require(Shared.Config.GameConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local CurrencyConfig = require(Shared.Config.CurrencyConfig)

local SoundController = require(script.Parent.SoundController)

local UIUtil = {}

local FACE_PRESS_OFFSET = 4

local scaledRoots: { Instance } = {}
local currentScale = 1
local rainbowGradients: { [UIGradient]: number } = setmetatable({}, { __mode = "k" }) :: any
local rainbowTexts: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local openWindow: GuiObject? = nil
local blur: BlurEffect? = nil

UIUtil.WindowOpened = nil :: ((GuiObject) -> ())?

function UIUtil.Tween(instance: Instance, duration: number, properties: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?, delayTime: number?): Tween
	local info = TweenInfo.new(duration, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out, 0, false, delayTime or 0)
	local tween = TweenService:Create(instance, info, properties)
	tween:Play()
	return tween
end

local function getScale(guiObject: Instance, name: string): UIScale
	local scale = guiObject:FindFirstChild(name)
	if scale and scale:IsA("UIScale") then
		return scale
	end
	local created = Instance.new("UIScale")
	created.Name = name
	created.Parent = guiObject
	return created
end
UIUtil.GetScale = getScale

-- Podpina animacje i dźwięk do przycisku. callback wywoływany przy Activated (mysz, dotyk, gamepad).
function UIUtil.BindButton(button: GuiButton, callback: () -> (), options: { Sound: string?, HoverScale: number?, CallWhenDisabled: boolean? }?)
	local pressScale = getScale(button, "PressScale")
	local face = button:FindFirstChild("Face") :: GuiObject?
	local faceRest = if face then face.Position else nil
	local hoverScale = if options and options.HoverScale then options.HoverScale else 1.05
	local hovering = false

	local function release()
		UIUtil.Tween(pressScale, 0.12, { Scale = if hovering then hoverScale else 1 }, Enum.EasingStyle.Back)
		if face and faceRest then
			UIUtil.Tween(face, 0.1, { Position = faceRest })
		end
	end

	button.MouseEnter:Connect(function()
		hovering = true
		if button:GetAttribute("Disabled") then
			return
		end
		UIUtil.Tween(pressScale, 0.12, { Scale = hoverScale }, Enum.EasingStyle.Back)
		SoundController.Play("Hover")
	end)
	button.MouseLeave:Connect(function()
		hovering = false
		release()
	end)
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			UIUtil.Tween(pressScale, 0.08, { Scale = 0.94 })
			if face and faceRest then
				UIUtil.Tween(face, 0.06, { Position = faceRest + UDim2.fromOffset(0, FACE_PRESS_OFFSET) })
			end
		end
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			release()
		end
	end)
	button.Activated:Connect(function()
		if button:GetAttribute("Disabled") then
			SoundController.Play("Error")
			UIUtil.Shake(button)
			if options and options.CallWhenDisabled then
				callback()
			end
			return
		end
		SoundController.Play(if options and options.Sound then options.Sound else "Click")
		callback()
	end)
end

function UIUtil.SetButtonStyle(button: Instance, styleName: string)
	local style = Theme.Buttons[styleName] or Theme.Buttons.Gray
	local face = button:FindFirstChild("Face")
	local shadow = button:FindFirstChild("Shadow")
	if face then
		local gradient = face:FindFirstChildOfClass("UIGradient")
		if gradient then
			gradient.Color = Theme.Gradient(style.Top, style.Bottom)
		end
	end
	if shadow and shadow:IsA("GuiObject") then
		shadow.BackgroundColor3 = style.Shadow
	end
	button:SetAttribute("Style", styleName)
end

function UIUtil.SetDisabled(button: Instance, disabled: boolean, enabledStyle: string?)
	button:SetAttribute("Disabled", disabled)
	if disabled then
		UIUtil.SetButtonStyle(button, "Gray")
	elseif enabledStyle then
		UIUtil.SetButtonStyle(button, enabledStyle)
	end
end

function UIUtil.SetText(button: Instance, text: string, sub: string?)
	local face = button:FindFirstChild("Face") or button
	local label = face:FindFirstChild("Label")
	if label and label:IsA("TextLabel") then
		label.Text = text
	end
	if sub then
		local subLabel = face:FindFirstChild("Sub")
		if subLabel and subLabel:IsA("TextLabel") then
			subLabel.Text = sub
		end
	end
end

function UIUtil.Shake(guiObject: GuiObject)
	if guiObject:GetAttribute("Shaking") then
		return
	end
	guiObject:SetAttribute("Shaking", true)
	local origin = guiObject.Position
	task.spawn(function()
		for _, offset in { 8, -7, 5, -4, 2, 0 } do
			guiObject.Position = origin + UDim2.fromOffset(offset, 0)
			task.wait(0.035)
		end
		guiObject.Position = origin
		guiObject:SetAttribute("Shaking", nil)
	end)
end

function UIUtil.Bump(scale: UIScale, amount: number?)
	scale.Scale = 1 + (amount or 0.18)
	UIUtil.Tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
end

-- ===== Skalowanie GUI =====

local function computeScale(): number
	local camera = Workspace.CurrentCamera
	if not camera then
		return 1
	end
	local viewport = camera.ViewportSize
	local reference = GameConfig.UI.ReferenceResolution
	local scale = math.min(viewport.X / reference.X, viewport.Y / reference.Y)
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		scale *= GameConfig.UI.TouchScaleBoost
	end
	return math.clamp(scale, GameConfig.UI.MinScale, GameConfig.UI.MaxScale)
end

local function applyScale(root: Instance)
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("UIScale") and descendant.Name == "AutoScale" then
			descendant.Scale = currentScale
		end
	end
end

function UIUtil.GetUIScale(): number
	return currentScale
end

-- Rejestruje ScreenGui do automatycznego skalowania (wszystkie UIScale o nazwie "AutoScale").
function UIUtil.RegisterScaledGui(root: Instance)
	table.insert(scaledRoots, root)
	applyScale(root)
end

local function updateAllScales()
	currentScale = computeScale()
	for _, root in scaledRoots do
		applyScale(root)
	end
end

-- ===== Gradienty rzadkości / walut =====

function UIUtil.ApplyRarityGradient(gradient: UIGradient, rarityId: string)
	local rarity = RarityConfig.Get(rarityId)
	if not rarity then
		return
	end
	gradient.Color = rarity.Gradient
	if rarity.Animated then
		rainbowGradients[gradient] = 0
	else
		rainbowGradients[gradient] = nil
	end
end

function UIUtil.ApplyCurrencyGradient(gradient: UIGradient, currencyId: string)
	local currency = CurrencyConfig.Get(currencyId)
	if not currency then
		return
	end
	gradient.Color = currency.Gradient
	if currency.Animated then
		rainbowGradients[gradient] = 0
	else
		rainbowGradients[gradient] = nil
	end
end

function UIUtil.AnimateGradient(gradient: UIGradient, enabled: boolean?)
	rainbowGradients[gradient] = if enabled == false then nil else 0
end

-- Tekst zmieniający kolor tęczowo (np. nazwa rzadkości Exclusive).
function UIUtil.AnimateTextRainbow(label: Instance, enabled: boolean)
	rainbowTexts[label] = if enabled then 0 else nil
end

function UIUtil.SetRarityText(label: TextLabel, rarityId: string)
	local rarity = RarityConfig.Get(rarityId)
	if not rarity then
		return
	end
	label.Text = rarity.DisplayName
	label.TextColor3 = rarity.Color
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = rarity.StrokeColor
	end
	UIUtil.AnimateTextRainbow(label, rarity.Animated)
end

-- ===== Okna =====

local function getBlur(): BlurEffect?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	if blur and blur.Parent == camera then
		return blur
	end
	local effect = Instance.new("BlurEffect")
	effect.Name = "WindowBlur"
	effect.Size = 0
	effect.Parent = camera
	blur = effect
	return effect
end

local function windowContent(container: GuiObject): GuiObject
	local window = container:FindFirstChild("Window")
	return if window and window:IsA("GuiObject") then window else container
end

function UIUtil.GetOpenWindow(): GuiObject?
	return openWindow
end

function UIUtil.IsOpen(container: GuiObject): boolean
	return openWindow == container and container.Visible
end

function UIUtil.OpenWindow(container: GuiObject)
	if openWindow == container and container.Visible then
		return
	end
	if openWindow and openWindow ~= container then
		UIUtil.CloseWindow(openWindow, true)
	end
	openWindow = container
	local popScale = getScale(windowContent(container), "PopScale")
	popScale.Scale = 0.82
	container.Visible = true
	UIUtil.Tween(popScale, 0.32, { Scale = 1 }, Enum.EasingStyle.Back)
	local effect = getBlur()
	if effect then
		UIUtil.Tween(effect, 0.25, { Size = 14 })
	end
	SoundController.Play("Open")
	if UIUtil.WindowOpened then
		UIUtil.WindowOpened(container)
	end
end

function UIUtil.CloseWindow(container: GuiObject, instant: boolean?)
	if openWindow == container then
		openWindow = nil
		local effect = getBlur()
		if effect then
			UIUtil.Tween(effect, 0.2, { Size = 0 })
		end
	end
	if not container.Visible then
		return
	end
	if instant then
		container.Visible = false
		return
	end
	local popScale = getScale(windowContent(container), "PopScale")
	SoundController.Play("Close")
	local tween = UIUtil.Tween(popScale, 0.14, { Scale = 0.85 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween.Completed:Once(function()
		if openWindow ~= container then
			container.Visible = false
		end
		popScale.Scale = 1
	end)
end

function UIUtil.ToggleWindow(container: GuiObject)
	if UIUtil.IsOpen(container) then
		UIUtil.CloseWindow(container)
	else
		UIUtil.OpenWindow(container)
	end
end

function UIUtil.Init()
	local camera = Workspace.CurrentCamera
	local function hookCamera(cam: Camera?)
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateAllScales)
		end
	end
	hookCamera(camera)
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		hookCamera(Workspace.CurrentCamera)
		updateAllScales()
	end)
	updateAllScales()

	-- Animacja tęczowych gradientów i tekstów (jedna pętla dla całego GUI).
	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		for gradient in rainbowGradients do
			if gradient.Parent then
				gradient.Rotation = (t * 70) % 360
			end
		end
		for label in rainbowTexts do
			if label.Parent and label:IsA("TextLabel") then
				label.TextColor3 = Theme.RainbowColor(t, 0, 0.7, 1)
			end
		end
	end)
end

return UIUtil
