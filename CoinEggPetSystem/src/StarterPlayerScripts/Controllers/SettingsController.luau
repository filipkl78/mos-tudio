--[[
	SettingsController
	Explorer: StarterPlayer > StarterPlayerScripts > Controllers > SettingsController

	Okno ustawień (StarterGui > MainUI > Settings) i okno Auto Delete (MainUI > AutoDeletePopup).
	Ustawienia zapisuje serwer (UpdateSetting) - przełączniki aktualizują się optymistycznie.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RarityConfig = require(Shared.Config.RarityConfig)
local Format = require(Shared.Modules.Format)
local Theme = require(Shared.Modules.Theme)

local ClientData = require(script.Parent.ClientData)
local UIUtil = require(script.Parent.UIUtil)
local NotificationController = require(script.Parent.NotificationController)

local UITemplates = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("UI")

local SettingsController = {}

local BOOLEAN_SETTINGS = { "SkipAnimation", "ShowOtherPets", "SoundEffects" }

local settingsContainer: Frame
local autoDeleteContainer: Frame
local switches: { [string]: GuiButton } = {}
local rarityToggles: { [string]: GuiButton } = {}

local function setSwitchVisual(switch: Instance, enabled: boolean, animate: boolean)
	local track = switch:FindFirstChild("Track")
	local knob = track and track:FindFirstChild("Knob")
	if not track or not knob or not knob:IsA("GuiObject") then
		return
	end
	local gradient = track:FindFirstChildOfClass("UIGradient")
	local style = Theme.Buttons[if enabled then "Green" else "Gray"]
	if gradient then
		gradient.Color = Theme.Gradient(style.Top, style.Bottom)
	end
	local target = if enabled then UDim2.new(1, -3, 0.5, 0) else UDim2.new(0, 3, 0.5, 0)
	local anchor = if enabled then Vector2.new(1, 0.5) else Vector2.new(0, 0.5)
	if animate then
		knob.AnchorPoint = anchor
		UIUtil.Tween(knob, 0.18, { Position = target }, Enum.EasingStyle.Back)
	else
		knob.AnchorPoint = anchor
		knob.Position = target
	end
	local stateLabel = track:FindFirstChild("State")
	if stateLabel and stateLabel:IsA("TextLabel") then
		stateLabel.Text = if enabled then "ON" else "OFF"
		stateLabel.Position = if enabled then UDim2.new(0, 10, 0, 0) else UDim2.new(1, -40, 0, 0)
	end
end

local function refresh(animate: boolean)
	for key, switch in switches do
		setSwitchVisual(switch, (ClientData.Settings :: any)[key] == true, animate)
	end
	for rarityId, toggle in rarityToggles do
		local rarity = RarityConfig.Get(rarityId)
		local switch = toggle:FindFirstChild("Switch")
		if switch and rarity and rarity.CanAutoDelete then
			setSwitchVisual(switch, ClientData.Settings.AutoDelete[rarityId] == true, animate)
		end
	end
end

local function buildAutoDeleteList()
	local window = autoDeleteContainer:WaitForChild("Window")
	local list = window:WaitForChild("List")
	local template = UITemplates:FindFirstChild("RarityToggle")
	if not template then
		return
	end
	for index, rarityId in RarityConfig.Order do
		local rarity = RarityConfig.Get(rarityId) :: RarityConfig.RarityDefinition
		local toggle = template:Clone() :: GuiButton
		toggle.Name = rarityId
		toggle.LayoutOrder = index
		local gradient = toggle:FindFirstChild("Gradient")
		if gradient and gradient:IsA("UIGradient") then
			UIUtil.ApplyRarityGradient(gradient, rarityId)
		end
		local nameLabel = toggle:FindFirstChild("RarityName") :: TextLabel
		nameLabel.Text = rarity.DisplayName
		if rarityId == "Secret" then
			nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
		end
		local chanceLabel = toggle:FindFirstChild("Chance") :: TextLabel
		chanceLabel.Text = Format.Chance(rarity.Chance)
		local switch = toggle:FindFirstChild("Switch") :: GuiObject
		local protected = toggle:FindFirstChild("Protected") :: GuiObject
		switch.Visible = rarity.CanAutoDelete
		protected.Visible = not rarity.CanAutoDelete
		toggle.Parent = list
		rarityToggles[rarityId] = toggle

		UIUtil.BindButton(toggle, function()
			if not rarity.CanAutoDelete then
				NotificationController.Error("CannotAutoDelete")
				return
			end
			local enabled = not ClientData.Settings.AutoDelete[rarityId]
			local ok, err = ClientData.UpdateSetting("AutoDelete", enabled, rarityId)
			if not ok then
				NotificationController.Error(err)
			end
		end, { HoverScale = 1.03 })
	end
end

function SettingsController.Toggle()
	UIUtil.ToggleWindow(settingsContainer)
end

function SettingsController.OpenAutoDelete()
	UIUtil.OpenWindow(autoDeleteContainer)
end

function SettingsController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local mainUI = playerGui:WaitForChild("MainUI")
	settingsContainer = mainUI:WaitForChild("Settings") :: Frame
	autoDeleteContainer = mainUI:WaitForChild("AutoDeletePopup") :: Frame
	settingsContainer.Visible = false
	autoDeleteContainer.Visible = false

	local settingsWindow = settingsContainer:WaitForChild("Window")
	UIUtil.BindButton(settingsWindow:WaitForChild("Close") :: GuiButton, function()
		UIUtil.CloseWindow(settingsContainer)
	end)
	local list = settingsWindow:WaitForChild("List")
	for _, key in BOOLEAN_SETTINGS do
		local row = list:FindFirstChild(key)
		local switch = row and row:FindFirstChild("Switch")
		if switch and switch:IsA("GuiButton") then
			switches[key] = switch
			UIUtil.BindButton(switch, function()
				local current = (ClientData.Settings :: any)[key] == true
				local ok, err = ClientData.UpdateSetting(key, not current)
				if not ok then
					NotificationController.Error(err)
				end
			end, { HoverScale = 1.04 })
		end
	end

	local autoDeleteWindow = autoDeleteContainer:WaitForChild("Window")
	UIUtil.BindButton(autoDeleteWindow:WaitForChild("Close") :: GuiButton, function()
		UIUtil.CloseWindow(autoDeleteContainer)
	end)
	buildAutoDeleteList()

	ClientData.SettingsChanged:Connect(function()
		refresh(true)
	end)
	refresh(false)
end

return SettingsController
