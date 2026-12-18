--[[
	EggController
	Explorer: StarterPlayer > StarterPlayerScripts > Controllers > EggController

	- Stojaki jajek (tag "EggStand", atrybut "EggId"): animacja unoszenia/obrotu jajka,
	  billboard z ceną i szansami (odświeżany z EggConfig / ChanceCalculator).
	- Panel jajka (StarterGui > MainUI > EggPanel) pojawia się przy podejściu do stojaka:
	  szanse wszystkich petów, Hatch x1 / x3 / x8, Auto Hatch, Skip Animation, Auto Delete.
	- Skróty klawiszowe (PC): E = x1, R = x3, T = x8, F = Auto Hatch.
	Wszystkie zakupy i losowania wykonuje serwer (RemoteFunction HatchEgg).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")
local MarketplaceService = game:GetService("MarketplaceService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EggConfig = require(Shared.Config.EggConfig)
local PetConfig = require(Shared.Config.PetConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local CurrencyConfig = require(Shared.Config.CurrencyConfig)
local Format = require(Shared.Modules.Format)
local Theme = require(Shared.Modules.Theme)
local Remotes = require(Shared.Modules.Remotes)
local ChanceCalculator = require(Shared.Modules.ChanceCalculator)

local ClientData = require(script.Parent.ClientData)
local UIUtil = require(script.Parent.UIUtil)
local ViewportUtil = require(script.Parent.ViewportUtil)
local SoundController = require(script.Parent.SoundController)
local NotificationController = require(script.Parent.NotificationController)
local HatchController = require(script.Parent.HatchController)
local SettingsController = require(script.Parent.SettingsController)

local UITemplates = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("UI")
local CoinIcons = UITemplates:WaitForChild("CoinIcons")

local EggController = {}

local STAND_TAG = "EggStand"
local CHECK_INTERVAL = 0.15
local HATCH_BUTTONS = {
	{ Name = "Hatch1", Count = 1, Key = Enum.KeyCode.E, Style = "Green" },
	{ Name = "Hatch3", Count = 3, Key = Enum.KeyCode.R, Style = "Blue" },
	{ Name = "Hatch8", Count = 8, Key = Enum.KeyCode.T, Style = "Purple" },
}
local AUTO_KEY = Enum.KeyCode.F

type Stand = {
	Instance: Instance,
	EggId: string,
	Parts: { BasePart },
	Offsets: { CFrame },
	BasePivot: CFrame,
	RainbowParts: { BasePart },
	Phase: number,
}

local player = Players.LocalPlayer
local stands: { [Instance]: Stand } = {}
local currentEggId: string? = nil
local panel: Frame
local window: Frame
local busy = false
local autoEnabled = false
local autoRunning = false
local lastCheck = 0
local panelShown = false

-- ===== Stojaki jajek =====

local function standPosition(stand: Stand): Vector3
	local instance = stand.Instance
	if instance:IsA("Model") then
		return instance:GetPivot().Position
	elseif instance:IsA("BasePart") then
		return instance.Position
	end
	return Vector3.zero
end

local function fillCoinIcon(holder: Instance, currencyId: string)
	for _, child in holder:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local template = CoinIcons:FindFirstChild(currencyId)
	if template then
		local icon = template:Clone() :: GuiObject
		icon.Size = UDim2.fromScale(1, 1)
		icon.Position = UDim2.fromScale(0, 0)
		icon.AnchorPoint = Vector2.zero
		icon.Parent = holder
		local currency = CurrencyConfig.Get(currencyId)
		if currency and currency.Animated then
			for _, descendant in icon:GetDescendants() do
				if descendant:IsA("UIGradient") then
					UIUtil.AnimateGradient(descendant)
				end
			end
		end
	end
end

-- Uzupełnia billboard nad stojakiem aktualnymi danymi z konfiguracji.
local function refreshBillboard(instance: Instance, eggId: string)
	local egg = EggConfig.Get(eggId)
	local billboard = instance:FindFirstChild("Info", true)
	if not egg or not billboard or not billboard:IsA("BillboardGui") then
		return
	end
	local card = billboard:FindFirstChild("Card")
	if not card then
		return
	end
	local titleLabel = card:FindFirstChild("Title")
	if titleLabel and titleLabel:IsA("TextLabel") then
		titleLabel.Text = egg.DisplayName
		local gradient = titleLabel:FindFirstChildOfClass("UIGradient")
		if gradient then
			UIUtil.ApplyCurrencyGradient(gradient, egg.Currency)
		end
	end
	local price = card:FindFirstChild("Price")
	if price then
		local amount = price:FindFirstChild("Amount")
		if amount and amount:IsA("TextLabel") then
			amount.Text = Format.Commas(egg.Price)
		end
		local icon = price:FindFirstChild("Icon")
		if icon then
			fillCoinIcon(icon, egg.Currency)
		end
	end
	local list = card:FindFirstChild("List")
	if list then
		local chances = ChanceCalculator.GetChances(eggId)
		for index = 1, 12 do
			local row = list:FindFirstChild("Row" .. index)
			if row and row:IsA("GuiObject") then
				local entry = chances[index]
				row.Visible = entry ~= nil
				if entry then
					local pet = PetConfig.Get(entry.PetId) :: PetConfig.PetDefinition
					local rarity = RarityConfig.Get(entry.Rarity) :: RarityConfig.RarityDefinition
					local nameLabel = row:FindFirstChild("PetName") :: TextLabel?
					local chanceLabel = row:FindFirstChild("Chance") :: TextLabel?
					if nameLabel then
						nameLabel.Text = pet.DisplayName
						nameLabel.TextColor3 = if rarity.Id == "Secret" then Color3.fromRGB(255, 255, 255) else rarity.Color
						UIUtil.AnimateTextRainbow(nameLabel, rarity.Animated)
					end
					if chanceLabel then
						chanceLabel.Text = Format.Chance(entry.Chance)
					end
				end
			end
		end
	end
end

local function addStand(instance: Instance)
	if stands[instance] or not instance:IsDescendantOf(Workspace) then
		return
	end
	local eggId = instance:GetAttribute("EggId")
	if type(eggId) ~= "string" or not EggConfig.IsValid(eggId) then
		return
	end
	local eggModel = instance:FindFirstChild("Egg")
	local parts: { BasePart } = {}
	local offsets: { CFrame } = {}
	local rainbowParts: { BasePart } = {}
	local basePivot = CFrame.new()
	if eggModel and eggModel:IsA("Model") then
		basePivot = eggModel:GetPivot()
		for _, descendant in eggModel:GetDescendants() do
			if descendant:IsA("BasePart") then
				table.insert(parts, descendant)
				table.insert(offsets, basePivot:ToObjectSpace(descendant.CFrame))
			end
		end
	end
	-- tęczowe części całego stojaka (jajko, pierścień, podświetlenie)
	for _, descendant in instance:GetDescendants() do
		if descendant:IsA("BasePart") and descendant:GetAttribute("Rainbow") then
			table.insert(rainbowParts, descendant)
		end
	end
	stands[instance] = {
		Instance = instance,
		EggId = eggId,
		Parts = parts,
		Offsets = offsets,
		BasePivot = basePivot,
		RainbowParts = rainbowParts,
		Phase = math.random() * math.pi * 2,
	}
	refreshBillboard(instance, eggId)
end

local function removeStand(instance: Instance)
	stands[instance] = nil
end

local function animateStands()
	local now = os.clock()
	local moveParts: { BasePart } = {}
	local moveCFrames: { CFrame } = {}
	for _, stand in stands do
		if #stand.Parts > 0 then
			local pivot = stand.BasePivot
				* CFrame.new(0, math.sin(now * 1.6 + stand.Phase) * 0.35, 0)
				* CFrame.Angles(0, now * 0.6 + stand.Phase, 0)
			for index, part in stand.Parts do
				table.insert(moveParts, part)
				table.insert(moveCFrames, pivot * stand.Offsets[index])
			end
		end
		for index, part in stand.RainbowParts do
			part.Color = Theme.RainbowColor(now, index * 0.09, 0.65, 1)
		end
	end
	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- ===== Panel jajka =====

local function getButton(name: string): GuiButton
	return window:FindFirstChild("Actions"):FindFirstChild(name) :: GuiButton
end

local function hatchPassKey(count: number): string
	return tostring(count)
end

local function updateButtons()
	local eggId = currentEggId
	local egg = eggId and EggConfig.Get(eggId)
	if not egg then
		return
	end
	local balance = ClientData.GetCurrency(egg.Currency)
	for _, info in HATCH_BUTTONS do
		local button = getButton(info.Name)
		local price = egg.Price * info.Count
		local hasPass = ClientData.OwnsHatchPass(hatchPassKey(info.Count))
		local affordable = balance >= price
		UIUtil.SetDisabled(button, not affordable or not hasPass, info.Style)
		UIUtil.SetText(button, `Hatch x{info.Count}`, if hasPass then Format.Abbreviate(price) else "Gamepass")
	end
	local auto = getButton("Auto")
	UIUtil.SetButtonStyle(auto, if autoEnabled then "Green" else "Orange")
	UIUtil.SetText(auto, "Auto", if autoEnabled then "ON" else "OFF")

	local priceFrame = window:FindFirstChild("Price")
	local amount = priceFrame and priceFrame:FindFirstChild("Amount")
	if amount and amount:IsA("TextLabel") then
		amount.TextColor3 = if balance >= egg.Price then Theme.Colors.Text else Theme.Colors.Negative
	end
end

local function updateChanceOverlays()
	local chances = window:FindFirstChild("Chances")
	if not chances then
		return
	end
	for _, slot in chances:GetChildren() do
		local rarityId = slot:GetAttribute("Rarity")
		if type(rarityId) == "string" then
			local overlay = slot:FindFirstChild("DeleteOverlay")
			if overlay and overlay:IsA("GuiObject") then
				overlay.Visible = ClientData.Settings.AutoDelete[rarityId] == true
			end
		end
	end
end

local function updateOptions()
	local options = window:FindFirstChild("Options")
	if not options then
		return
	end
	local skip = options:FindFirstChild("SkipToggle")
	local box = skip and skip:FindFirstChild("Box")
	local check = box and box:FindFirstChild("Check")
	if check and check:IsA("GuiObject") then
		check.Visible = ClientData.Settings.SkipAnimation
	end
	local autoDelete = options:FindFirstChild("AutoDeleteButton")
	local badge = autoDelete and autoDelete:FindFirstChild("Badge", true)
	if badge and badge:IsA("GuiObject") then
		local count = 0
		for _, enabled in ClientData.Settings.AutoDelete do
			if enabled then
				count += 1
			end
		end
		badge.Visible = count > 0
		local label = badge:FindFirstChild("Label")
		if label and label:IsA("TextLabel") then
			label.Text = tostring(count)
		end
	end
	updateChanceOverlays()
end

local function toggleAutoDeleteForRarity(rarityId: string)
	local rarity = RarityConfig.Get(rarityId)
	if not rarity then
		return
	end
	if not rarity.CanAutoDelete then
		NotificationController.Error("CannotAutoDelete")
		return
	end
	local enabled = not ClientData.Settings.AutoDelete[rarityId]
	local ok, err = ClientData.UpdateSetting("AutoDelete", enabled, rarityId)
	if not ok then
		NotificationController.Error(err)
	else
		NotificationController.Toast(
			`Auto Delete {if enabled then "ON" else "OFF"} for {rarity.DisplayName} pets`,
			if enabled then "Warning" else "Info",
			1.8
		)
	end
end

local function buildChances(eggId: string)
	local chances = window:FindFirstChild("Chances") :: Frame
	for _, child in chances:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local template = UITemplates:FindFirstChild("ChanceSlot")
	if not template then
		return
	end
	for index, entry in ChanceCalculator.GetChances(eggId) do
		local pet = PetConfig.Get(entry.PetId) :: PetConfig.PetDefinition
		local rarity = RarityConfig.Get(entry.Rarity) :: RarityConfig.RarityDefinition
		local slot = template:Clone() :: GuiButton
		slot.Name = "Chance_" .. entry.PetId
		slot.LayoutOrder = index
		slot:SetAttribute("Rarity", rarity.Id)
		local gradient = slot:FindFirstChild("Gradient")
		if gradient and gradient:IsA("UIGradient") then
			UIUtil.ApplyRarityGradient(gradient, rarity.Id)
		end
		local stroke = slot:FindFirstChild("Stroke")
		if stroke and stroke:IsA("UIStroke") then
			stroke.Color = if rarity.Id == "Secret" then Color3.fromRGB(230, 230, 240) else rarity.Color
		end
		local chanceLabel = slot:FindFirstChild("Chance") :: TextLabel
		chanceLabel.Text = Format.Chance(entry.Chance)
		local rarityLabel = slot:FindFirstChild("Rarity") :: TextLabel
		UIUtil.SetRarityText(rarityLabel, rarity.Id)
		slot.Parent = chances
		ViewportUtil.ShowPet(slot:FindFirstChild("Viewport") :: ViewportFrame, pet.Model, { Yaw = 25, Zoom = 0.95 })
		UIUtil.BindButton(slot, function()
			toggleAutoDeleteForRarity(rarity.Id)
		end, { HoverScale = 1.08 })
	end
	updateChanceOverlays()
end

local function fillPanel(eggId: string)
	local egg = EggConfig.Get(eggId)
	if not egg then
		return
	end
	local titleLabel = window:FindFirstChild("Title") :: TextLabel
	titleLabel.Text = egg.DisplayName
	local titleGradient = titleLabel:FindFirstChildOfClass("UIGradient")
	if titleGradient then
		UIUtil.ApplyCurrencyGradient(titleGradient, egg.Currency)
	end
	local stroke = window:FindFirstChild("Stroke")
	local strokeGradient = stroke and stroke:FindFirstChildOfClass("UIGradient")
	if strokeGradient then
		UIUtil.ApplyCurrencyGradient(strokeGradient, egg.Currency)
	end
	local priceFrame = window:FindFirstChild("Price") :: Frame
	local amount = priceFrame:FindFirstChild("Amount") :: TextLabel
	amount.Text = Format.Commas(egg.Price)
	fillCoinIcon(priceFrame:FindFirstChild("Icon") :: Instance, egg.Currency)
	buildChances(eggId)
	updateButtons()
	updateOptions()
end

local function showPanel(visible: boolean)
	if visible == panelShown then
		return
	end
	panelShown = visible
	local popScale = UIUtil.GetScale(window, "PopScale")
	if visible then
		panel.Visible = true
		popScale.Scale = 0.6
		UIUtil.Tween(popScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
		SoundController.Play("Open")
	else
		local tween = UIUtil.Tween(popScale, 0.15, { Scale = 0.6 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		tween.Completed:Once(function()
			if not panelShown then
				panel.Visible = false
			end
		end)
	end
end

local function setAuto(enabled: boolean)
	autoEnabled = enabled
	updateButtons()
end

local function setCurrentEgg(eggId: string?)
	if eggId == currentEggId then
		return
	end
	currentEggId = eggId
	if eggId then
		fillPanel(eggId)
	else
		setAuto(false)
	end
end

local function promptPass(key: string)
	local pass = ClientData.HatchPasses[key]
	if pass and pass.Id > 0 then
		MarketplaceService:PromptGamePassPurchase(player, pass.Id)
	end
end

-- Zwraca true, jeśli serwer otworzył jajka.
local function hatch(count: number): boolean
	local eggId = currentEggId
	local egg = eggId and EggConfig.Get(eggId)
	if not eggId or not egg or busy or HatchController.IsPlaying() then
		return false
	end
	local passKey = hatchPassKey(count)
	if not ClientData.OwnsHatchPass(passKey) then
		NotificationController.Error("NeedGamepass")
		promptPass(passKey)
		return false
	end
	if not ClientData.CanAfford(egg.Currency, egg.Price * count) then
		NotificationController.Error("NotEnough", egg.Currency)
		return false
	end

	busy = true
	local ok, result = pcall(function()
		return Remotes.Function("HatchEgg"):InvokeServer(eggId, count)
	end)
	if not ok or type(result) ~= "table" then
		busy = false
		NotificationController.Error("Network")
		return false
	end
	if not result.Ok then
		busy = false
		NotificationController.Error(result.Error, result.Extra)
		return false
	end
	HatchController.Play(eggId, result.Results, ClientData.Settings.SkipAnimation)
	busy = false
	return true
end

local function pickAutoCount(eggId: string): number?
	local egg = EggConfig.Get(eggId)
	if not egg then
		return nil
	end
	for _, count in EggConfig.AutoHatchCounts do
		if ClientData.OwnsHatchPass(hatchPassKey(count)) and ClientData.CanAfford(egg.Currency, egg.Price * count) then
			return count
		end
	end
	return nil
end

local function runAuto()
	if autoRunning then
		return
	end
	autoRunning = true
	task.spawn(function()
		while autoEnabled do
			local eggId = currentEggId
			if not eggId then
				break
			end
			local count = pickAutoCount(eggId)
			if not count then
				local egg = EggConfig.Get(eggId)
				NotificationController.Error("NotEnough", egg and egg.Currency)
				break
			end
			if not hatch(count) then
				break
			end
			task.wait(0.12)
		end
		autoRunning = false
		setAuto(false)
	end)
end

local function toggleAuto()
	if not autoEnabled then
		if not ClientData.OwnsHatchPass("Auto") then
			NotificationController.Error("NeedGamepass")
			promptPass("Auto")
			return
		end
		setAuto(true)
		NotificationController.Toast("Auto Hatch enabled", "Success", 1.5)
		runAuto()
	else
		setAuto(false)
		NotificationController.Toast("Auto Hatch disabled", "Info", 1.5)
	end
end

local function findNearestEgg(): string?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local bestId: string? = nil
	local bestDistance = EggConfig.InteractDistance
	for _, stand in stands do
		local distance = (standPosition(stand) - root.Position).Magnitude
		if distance <= bestDistance then
			bestDistance = distance
			bestId = stand.EggId
		end
	end
	return bestId
end

function EggController.GetCurrentEgg(): string?
	return currentEggId
end

function EggController.Init()
	local playerGui = player:WaitForChild("PlayerGui")
	local mainUI = playerGui:WaitForChild("MainUI")
	panel = mainUI:WaitForChild("EggPanel") :: Frame
	window = panel:WaitForChild("Window") :: Frame
	panel.Visible = false

	for _, info in HATCH_BUTTONS do
		UIUtil.BindButton(getButton(info.Name), function()
			task.spawn(hatch, info.Count)
		end, { CallWhenDisabled = true })
		local keyHint = getButton(info.Name):FindFirstChild("KeyHint", true)
		if keyHint and keyHint:IsA("GuiObject") then
			keyHint.Visible = UserInputService.KeyboardEnabled
		end
	end
	UIUtil.BindButton(getButton("Auto"), toggleAuto)
	local autoHint = getButton("Auto"):FindFirstChild("KeyHint", true)
	if autoHint and autoHint:IsA("GuiObject") then
		autoHint.Visible = UserInputService.KeyboardEnabled
	end

	local options = window:WaitForChild("Options")
	UIUtil.BindButton(options:WaitForChild("SkipToggle") :: GuiButton, function()
		local ok, err = ClientData.UpdateSetting("SkipAnimation", not ClientData.Settings.SkipAnimation)
		if not ok then
			NotificationController.Error(err)
		end
	end, { HoverScale = 1.03 })
	UIUtil.BindButton(options:WaitForChild("AutoDeleteButton") :: GuiButton, function()
		SettingsController.OpenAutoDelete()
	end)

	ClientData.CurrencyChanged:Connect(function()
		if currentEggId then
			updateButtons()
		end
	end)
	ClientData.SettingsChanged:Connect(updateOptions)

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or not panelShown or not currentEggId then
			return
		end
		if input.KeyCode == AUTO_KEY then
			toggleAuto()
			return
		end
		for _, info in HATCH_BUTTONS do
			if input.KeyCode == info.Key then
				local button = getButton(info.Name)
				UIUtil.Bump(UIUtil.GetScale(button, "PressScale"), -0.08)
				task.spawn(hatch, info.Count)
				return
			end
		end
	end)

	for _, instance in CollectionService:GetTagged(STAND_TAG) do
		addStand(instance)
	end
	CollectionService:GetInstanceAddedSignal(STAND_TAG):Connect(addStand)
	CollectionService:GetInstanceRemovedSignal(STAND_TAG):Connect(removeStand)

	RunService.RenderStepped:Connect(function()
		animateStands()
		local now = os.clock()
		if now - lastCheck >= CHECK_INTERVAL then
			lastCheck = now
			local nearest = findNearestEgg()
			setCurrentEgg(nearest)
			showPanel(nearest ~= nil and UIUtil.GetOpenWindow() == nil and not HatchController.IsFullscreen())
		end
	end)
end

return EggController
