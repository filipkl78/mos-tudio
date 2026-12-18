--[[
	HUDController
	Explorer: StarterPlayer > StarterPlayerScripts > Controllers > HUDController

	Liczniki walut (animowane zwiększanie salda), "+X" przy liczniku, mnożnik (Boost),
	przyciski Pets / Settings oraz efekt monet lecących do licznika po zebraniu.
	GUI: StarterGui > MainUI > HUD
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CurrencyConfig = require(Shared.Config.CurrencyConfig)
local Format = require(Shared.Modules.Format)
local Theme = require(Shared.Modules.Theme)

local ClientData = require(script.Parent.ClientData)
local UIUtil = require(script.Parent.UIUtil)
local InventoryController = require(script.Parent.InventoryController)
local SettingsController = require(script.Parent.SettingsController)

local UITemplates = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("UI")
local CoinIcons = UITemplates:WaitForChild("CoinIcons")

local HUDController = {}

local MAX_FLYING = 18
local GAIN_MERGE_TIME = 0.35

type Counter = {
	Frame: Frame,
	Amount: TextLabel,
	Icon: GuiObject,
	IconScale: UIScale,
	Popups: Frame,
	Display: NumberValue,
	LastGain: { Label: TextLabel, Amount: number, Time: number }?,
}

local counters: { [string]: Counter } = {}
local flyLayer: Frame
local boostLabel: TextLabel
local flyingCount = 0

local function setAmountText(counter: Counter, value: number)
	counter.Amount.Text = Format.Currency(math.floor(value + 0.5))
end

local function showGain(counter: Counter, currencyId: string, delta: number)
	local now = os.clock()
	local last = counter.LastGain
	if delta > 0 and last and last.Label.Parent and now - last.Time < GAIN_MERGE_TIME then
		last.Amount += delta
		last.Time = now
		last.Label.Text = "+" .. Format.Abbreviate(last.Amount)
		return
	end
	local template = UITemplates:FindFirstChild("GainPopup")
	if not template then
		return
	end
	local label = template:Clone() :: TextLabel
	local currency = CurrencyConfig.Get(currencyId)
	if delta > 0 then
		label.Text = "+" .. Format.Abbreviate(delta)
		label.TextColor3 = if currency then currency.LightColor else Theme.Colors.Positive
	else
		label.Text = "-" .. Format.Abbreviate(-delta)
		label.TextColor3 = Theme.Colors.Negative
	end
	label.Position = UDim2.new(0, 0, 0.5, 0)
	label.Parent = counter.Popups
	if delta > 0 then
		counter.LastGain = { Label = label, Amount = delta, Time = now }
	end
	UIUtil.Tween(label, 0.9, { Position = UDim2.new(0, 10, 0.5, -34), TextTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0.35)
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke then
		UIUtil.Tween(stroke, 0.9, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0.35)
	end
	task.delay(1.4, function()
		label:Destroy()
	end)
end

local function onCurrencyChanged(currencyId: string, amount: number, delta: number, source: string?)
	local counter = counters[currencyId]
	if not counter then
		return
	end
	UIUtil.Tween(counter.Display, 0.45, { Value = amount }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	if delta ~= 0 then
		showGain(counter, currencyId, delta)
	end
	if delta > 0 and source ~= "Coin" then
		UIUtil.Bump(counter.IconScale, 0.22)
	end
end

local function updateBoost()
	if boostLabel then
		boostLabel.Text = Format.Multiplier(ClientData.Multipliers.Overall or 1) .. " Boost"
	end
end

-- Pozycja środka elementu GUI w układzie współrzędnych MainUI.
local function guiCenter(guiObject: GuiObject): Vector2
	return guiObject.AbsolutePosition + guiObject.AbsoluteSize / 2
end

-- Ikony monet lecące od miejsca zebrania monety do licznika waluty.
function HUDController.FlyCoins(currencyId: string, worldPosition: Vector3, count: number?)
	local counter = counters[currencyId]
	local template = CoinIcons:FindFirstChild(currencyId)
	local camera = Workspace.CurrentCamera
	if not counter or not template or not camera or not flyLayer then
		return
	end
	local screenPoint, onScreen = camera:WorldToViewportPoint(worldPosition)
	if not onScreen then
		return
	end
	local inset = GuiService:GetGuiInset()
	local layerOrigin = flyLayer.AbsolutePosition
	local start = Vector2.new(screenPoint.X, screenPoint.Y) - inset - layerOrigin
	local target = guiCenter(counter.Icon) - layerOrigin
	local size = math.floor(34 * UIUtil.GetUIScale())

	for index = 1, math.clamp(count or 1, 1, 4) do
		if flyingCount >= MAX_FLYING then
			break
		end
		flyingCount += 1
		local icon = template:Clone() :: GuiObject
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Size = UDim2.fromOffset(size, size)
		icon.Position = UDim2.fromOffset(start.X, start.Y)
		icon.Parent = flyLayer
		local burst = start + Vector2.new(math.random(-60, 60), math.random(-70, -20))
		task.spawn(function()
			task.wait((index - 1) * 0.05)
			local out = UIUtil.Tween(icon, 0.22, { Position = UDim2.fromOffset(burst.X, burst.Y) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			out.Completed:Wait()
			local fly = UIUtil.Tween(icon, 0.42, {
				Position = UDim2.fromOffset(target.X, target.Y),
				Size = UDim2.fromOffset(size * 0.7, size * 0.7),
			}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			fly.Completed:Wait()
			icon:Destroy()
			flyingCount -= 1
			UIUtil.Bump(counter.IconScale, 0.16)
		end)
	end
end

function HUDController.GetCounterIcon(currencyId: string): GuiObject?
	local counter = counters[currencyId]
	return if counter then counter.Icon else nil
end

function HUDController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local mainUI = playerGui:WaitForChild("MainUI")
	local hud = mainUI:WaitForChild("HUD")
	flyLayer = mainUI:WaitForChild("FlyLayer") :: Frame
	local currencies = hud:WaitForChild("Currencies")

	for _, currencyId in CurrencyConfig.Order do
		local frame = currencies:FindFirstChild(currencyId) :: Frame?
		if frame then
			local pill = frame:WaitForChild("Pill")
			local icon = frame:WaitForChild("Icon") :: GuiObject
			local display = Instance.new("NumberValue")
			display.Name = currencyId .. "Display"
			display.Value = ClientData.GetCurrency(currencyId)
			local counter: Counter = {
				Frame = frame,
				Amount = pill:WaitForChild("Amount") :: TextLabel,
				Icon = icon,
				IconScale = UIUtil.GetScale(icon, "IconScale"),
				Popups = frame:WaitForChild("Popups") :: Frame,
				Display = display,
				LastGain = nil,
			}
			counters[currencyId] = counter
			display.Changed:Connect(function(value)
				setAmountText(counter, value)
			end)
			setAmountText(counter, display.Value)

			local currency = CurrencyConfig.Get(currencyId)
			if currency and currency.Animated then
				for _, descendant in icon:GetDescendants() do
					if descendant:IsA("UIGradient") then
						UIUtil.AnimateGradient(descendant)
					end
				end
				local stroke = pill:FindFirstChildOfClass("UIStroke")
				local strokeGradient = stroke and stroke:FindFirstChildOfClass("UIGradient")
				if strokeGradient then
					UIUtil.AnimateGradient(strokeGradient)
				end
			end
		end
	end

	local boost = hud:WaitForChild("Boost")
	boostLabel = boost:WaitForChild("Label") :: TextLabel
	updateBoost()
	ClientData.MultipliersChanged:Connect(function()
		updateBoost()
		UIUtil.Bump(UIUtil.GetScale(boost, "BumpScale"), 0.15)
	end)

	ClientData.CurrencyChanged:Connect(onCurrencyChanged)

	local buttons = hud:WaitForChild("Buttons")
	UIUtil.BindButton(buttons:WaitForChild("PetsButton") :: GuiButton, function()
		InventoryController.Toggle()
	end)
	UIUtil.BindButton(buttons:WaitForChild("SettingsButton") :: GuiButton, function()
		SettingsController.Toggle()
	end)

end

return HUDController
