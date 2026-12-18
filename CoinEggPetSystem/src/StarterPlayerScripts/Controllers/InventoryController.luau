--[[
	InventoryController
	Explorer: StarterPlayer > StarterPlayerScripts > Controllers > InventoryController

	Ekwipunek petów (StarterGui > MainUI > Inventory):
	siatka kart petów (model 3D, rzadkość, mnożnik, znaczki Equipped / Locked),
	panel szczegółów oraz akcje Equip / Unequip / Lock / Unlock / Delete (z potwierdzeniem),
	Equip Best i Unequip All. Każda akcja jest wykonywana i weryfikowana przez serwer (PetAction).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PetConfig = require(Shared.Config.PetConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local EggConfig = require(Shared.Config.EggConfig)
local Format = require(Shared.Modules.Format)
local Remotes = require(Shared.Modules.Remotes)

local ClientData = require(script.Parent.ClientData)
local UIUtil = require(script.Parent.UIUtil)
local ViewportUtil = require(script.Parent.ViewportUtil)
local SoundController = require(script.Parent.SoundController)
local NotificationController = require(script.Parent.NotificationController)

local UITemplates = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("UI")

local InventoryController = {}

local DELETE_CONFIRM_TIME = 3

local container: Frame
local window: Frame
local grid: ScrollingFrame
local details: Frame
local emptyLabel: TextLabel
local stats: Frame
local cards: { [string]: GuiButton } = {}
local selectedUid: string? = nil
local actionBusy = false
local deleteConfirmUid: string? = nil
local deleteConfirmUntil = 0
local detailModel: Model? = nil
local detailPetId: string? = nil

local function sortedPets(): { ClientData.ClientPet }
	local list = table.clone(ClientData.Pets)
	table.sort(list, function(a, b)
		if a.Equipped ~= b.Equipped then
			return a.Equipped
		end
		local petA = PetConfig.Get(a.Id) :: PetConfig.PetDefinition
		local petB = PetConfig.Get(b.Id) :: PetConfig.PetDefinition
		if petA.Multiplier ~= petB.Multiplier then
			return petA.Multiplier > petB.Multiplier
		end
		local rarityA, rarityB = RarityConfig.GetOrder(petA.Rarity), RarityConfig.GetOrder(petB.Rarity)
		if rarityA ~= rarityB then
			return rarityA > rarityB
		end
		local numberA = tonumber(string.match(a.Uid, "%d+")) or 0
		local numberB = tonumber(string.match(b.Uid, "%d+")) or 0
		return numberA < numberB
	end)
	return list
end

local function petAction(action: string, uid: string?): boolean
	if actionBusy then
		return false
	end
	actionBusy = true
	local ok, result = pcall(function()
		return Remotes.Function("PetAction"):InvokeServer(action, uid)
	end)
	actionBusy = false
	if not ok or type(result) ~= "table" then
		NotificationController.Error("Network")
		return false
	end
	if not result.Ok then
		NotificationController.Error(result.Error)
		return false
	end
	return true
end

local function updateCard(card: GuiButton, pet: ClientData.ClientPet)
	local definition = PetConfig.Get(pet.Id) :: PetConfig.PetDefinition
	local rarity = RarityConfig.Get(definition.Rarity) :: RarityConfig.RarityDefinition
	local multiplier = card:FindFirstChild("Multiplier") :: TextLabel
	multiplier.Text = Format.Multiplier(definition.Multiplier)
	local equippedBadge = card:FindFirstChild("EquippedBadge") :: GuiObject
	equippedBadge.Visible = pet.Equipped
	local lockBadge = card:FindFirstChild("LockBadge") :: GuiObject
	lockBadge.Visible = pet.Locked
	local stroke = card:FindFirstChild("Stroke") :: UIStroke
	if pet.Uid == selectedUid then
		stroke.Color = Color3.fromRGB(255, 255, 255)
		stroke.Thickness = 4
	else
		stroke.Color = if rarity.Id == "Secret" then Color3.fromRGB(210, 210, 225) else rarity.Color
		stroke.Thickness = 2.5
	end
end

local refreshDetails: () -> ()

local function selectPet(uid: string?)
	selectedUid = uid
	deleteConfirmUid = nil
	for cardUid, card in cards do
		local pet = ClientData.PetsByUid[cardUid]
		if pet then
			updateCard(card, pet)
		end
	end
	refreshDetails()
end

local function createCard(pet: ClientData.ClientPet): GuiButton
	local template = UITemplates:WaitForChild("PetCard")
	local card = template:Clone() :: GuiButton
	card.Name = pet.Uid
	local definition = PetConfig.Get(pet.Id) :: PetConfig.PetDefinition
	local gradient = card:FindFirstChild("Gradient")
	if gradient and gradient:IsA("UIGradient") then
		UIUtil.ApplyRarityGradient(gradient, definition.Rarity)
	end
	card.Parent = grid
	ViewportUtil.ShowPet(card:FindFirstChild("Viewport") :: ViewportFrame, definition.Model, { Yaw = 22, Zoom = 0.92 })
	UIUtil.BindButton(card, function()
		selectPet(pet.Uid)
	end, { HoverScale = 1.06 })
	return card
end

local function setButton(button: GuiButton, text: string, style: string, disabled: boolean?)
	UIUtil.SetText(button, text)
	UIUtil.SetButtonStyle(button, style)
	button:SetAttribute("Disabled", disabled == true)
	if disabled then
		UIUtil.SetButtonStyle(button, "Gray")
	end
end

refreshDetails = function()
	local placeholder = details:FindFirstChild("Placeholder") :: GuiObject
	local content = details:FindFirstChild("Content") :: GuiObject
	local pet = if selectedUid then ClientData.PetsByUid[selectedUid] else nil
	if not pet then
		placeholder.Visible = true
		content.Visible = false
		detailModel = nil
		detailPetId = nil
		return
	end
	placeholder.Visible = false
	content.Visible = true

	local definition = PetConfig.Get(pet.Id) :: PetConfig.PetDefinition
	local rarity = RarityConfig.Get(definition.Rarity) :: RarityConfig.RarityDefinition
	if detailPetId ~= pet.Id then
		detailPetId = pet.Id
		detailModel = ViewportUtil.ShowPet(content:FindFirstChild("Viewport") :: ViewportFrame, definition.Model, { Yaw = 22, Zoom = 0.9 })
	end
	local glow = content:FindFirstChild("Glow")
	local glowGradient = glow and glow:FindFirstChildOfClass("UIGradient")
	if glowGradient then
		UIUtil.ApplyRarityGradient(glowGradient, rarity.Id)
	end

	local petNameLabel = content:FindFirstChild("PetName") :: TextLabel
	local rarityLabel = content:FindFirstChild("Rarity") :: TextLabel
	local multiplierLabel = content:FindFirstChild("Multiplier") :: TextLabel
	local originLabel = content:FindFirstChild("Origin") :: TextLabel
	local egg = EggConfig.Get(definition.Egg)
	petNameLabel.Text = definition.DisplayName
	UIUtil.SetRarityText(rarityLabel, rarity.Id)
	multiplierLabel.Text = Format.Multiplier(definition.Multiplier) .. " Coins"
	originLabel.Text = if egg then "From " .. egg.DisplayName else ""

	local equipButton = content:FindFirstChild("EquipButton") :: GuiButton
	local lockButton = content:FindFirstChild("LockButton") :: GuiButton
	local deleteButton = content:FindFirstChild("DeleteButton") :: GuiButton
	if pet.Equipped then
		setButton(equipButton, "Unequip", "Orange")
	else
		setButton(equipButton, "Equip", "Green", ClientData.EquippedCount() >= ClientData.MaxEquipped)
	end
	setButton(lockButton, if pet.Locked then "Unlock" else "Lock", if pet.Locked then "Gold" else "Blue")
	local confirming = deleteConfirmUid == pet.Uid and os.clock() < deleteConfirmUntil
	setButton(deleteButton, if confirming then "Sure?" else "Delete", if confirming then "Pink" else "Red", pet.Locked)
end

local function refreshStats()
	local count = stats:FindFirstChild("Count")
	local equipped = stats:FindFirstChild("Equipped")
	local boost = stats:FindFirstChild("Boost")
	local function setLabel(frame: Instance?, text: string)
		local label = frame and frame:FindFirstChild("Label")
		if label and label:IsA("TextLabel") then
			label.Text = text
		end
	end
	setLabel(count, `Pets {ClientData.PetCount()}/{ClientData.MaxInventory}`)
	setLabel(equipped, `Equipped {ClientData.EquippedCount()}/{ClientData.MaxEquipped}`)
	setLabel(boost, Format.Multiplier(ClientData.Multipliers.Overall or 1) .. " Boost")
	if count and count:IsA("GuiObject") then
		local full = ClientData.PetCount() >= ClientData.MaxInventory
		local label = count:FindFirstChild("Label")
		if label and label:IsA("TextLabel") then
			label.TextColor3 = if full then Color3.fromRGB(255, 110, 110) else Color3.fromRGB(255, 255, 255)
		end
	end
end

local function refresh()
	local seen: { [string]: boolean } = {}
	for index, pet in sortedPets() do
		local card = cards[pet.Uid]
		if not card then
			card = createCard(pet)
			cards[pet.Uid] = card
		end
		card.LayoutOrder = index
		updateCard(card, pet)
		seen[pet.Uid] = true
	end
	for uid, card in cards do
		if not seen[uid] then
			card:Destroy()
			cards[uid] = nil
		end
	end
	if selectedUid and not ClientData.PetsByUid[selectedUid] then
		selectedUid = nil
	end
	emptyLabel.Visible = ClientData.PetCount() == 0
	refreshStats()
	refreshDetails()
end

function InventoryController.Open()
	UIUtil.OpenWindow(container)
end

function InventoryController.Toggle()
	UIUtil.ToggleWindow(container)
end

function InventoryController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local mainUI = playerGui:WaitForChild("MainUI")
	container = mainUI:WaitForChild("Inventory") :: Frame
	window = container:WaitForChild("Window") :: Frame
	grid = window:WaitForChild("Grid") :: ScrollingFrame
	details = window:WaitForChild("Details") :: Frame
	emptyLabel = window:WaitForChild("EmptyLabel") :: TextLabel
	stats = window:WaitForChild("Stats") :: Frame
	container.Visible = false

	UIUtil.BindButton(window:WaitForChild("Close") :: GuiButton, function()
		UIUtil.CloseWindow(container)
	end)

	local toolbar = window:WaitForChild("Toolbar")
	UIUtil.BindButton(toolbar:WaitForChild("EquipBest") :: GuiButton, function()
		if ClientData.PetCount() == 0 then
			NotificationController.Toast("You don't have any pets yet!", "Info")
			return
		end
		if petAction("EquipBest") then
			SoundController.Play("Equip")
			NotificationController.Toast("Equipped your best pets!", "Success", 1.8)
		end
	end)
	UIUtil.BindButton(toolbar:WaitForChild("UnequipAll") :: GuiButton, function()
		if petAction("UnequipAll") then
			NotificationController.Toast("All pets unequipped", "Info", 1.6)
		end
	end)

	local content = details:WaitForChild("Content")
	UIUtil.BindButton(content:WaitForChild("EquipButton") :: GuiButton, function()
		local pet = selectedUid and ClientData.PetsByUid[selectedUid]
		if not pet then
			return
		end
		if not pet.Equipped and ClientData.EquippedCount() >= ClientData.MaxEquipped then
			NotificationController.Error("EquipLimit")
			return
		end
		if petAction(if pet.Equipped then "Unequip" else "Equip", pet.Uid) then
			SoundController.Play("Equip")
		end
	end, { CallWhenDisabled = true })
	UIUtil.BindButton(content:WaitForChild("LockButton") :: GuiButton, function()
		local pet = selectedUid and ClientData.PetsByUid[selectedUid]
		if pet then
			petAction(if pet.Locked then "Unlock" else "Lock", pet.Uid)
		end
	end)
	UIUtil.BindButton(content:WaitForChild("DeleteButton") :: GuiButton, function()
		local pet = selectedUid and ClientData.PetsByUid[selectedUid]
		if not pet then
			return
		end
		if pet.Locked then
			NotificationController.Error("PetLocked")
			return
		end
		local now = os.clock()
		if deleteConfirmUid == pet.Uid and now < deleteConfirmUntil then
			deleteConfirmUid = nil
			if petAction("Delete", pet.Uid) then
				SoundController.Play("Delete")
				NotificationController.Toast("Pet deleted", "Info", 1.5)
			end
		else
			deleteConfirmUid = pet.Uid
			deleteConfirmUntil = now + DELETE_CONFIRM_TIME
			refreshDetails()
			task.delay(DELETE_CONFIRM_TIME + 0.05, function()
				if deleteConfirmUid == pet.Uid and os.clock() >= deleteConfirmUntil then
					deleteConfirmUid = nil
					refreshDetails()
				end
			end)
		end
	end, { CallWhenDisabled = true })

	ClientData.InventoryChanged:Connect(refresh)
	ClientData.MultipliersChanged:Connect(refreshStats)
	refresh()

	-- Powolny obrót modelu w panelu szczegółów.
	RunService.RenderStepped:Connect(function()
		if container.Visible and detailModel and detailModel.Parent then
			local viewport = detailModel.Parent :: ViewportFrame
			ViewportUtil.FrameModel(viewport, detailModel, { Yaw = 22 + math.sin(os.clock() * 0.8) * 35, Zoom = 0.9 })
		end
	end)
end

return InventoryController
