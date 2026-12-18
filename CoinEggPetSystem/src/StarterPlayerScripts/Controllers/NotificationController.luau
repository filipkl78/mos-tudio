--[[
	NotificationController
	Explorer: StarterPlayer > StarterPlayerScripts > Controllers > NotificationController

	- Toasty (krótkie komunikaty u góry ekranu): sukces, błąd, info, ostrzeżenie, rzadkość.
	- Baner rzadkiego peta (Legendary i rzadsze - RarityConfig.Celebrate).
	- Ogłoszenia serwerowe (Secret / Exclusive - RarityConfig.Announce) + wiadomość systemowa na czacie.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Modules.Theme)
local Format = require(Shared.Modules.Format)
local Remotes = require(Shared.Modules.Remotes)
local ChanceCalculator = require(Shared.Modules.ChanceCalculator)
local PetConfig = require(Shared.Config.PetConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local CurrencyConfig = require(Shared.Config.CurrencyConfig)
local EggConfig = require(Shared.Config.EggConfig)

local UIUtil = require(script.Parent.UIUtil)
local SoundController = require(script.Parent.SoundController)
local ViewportUtil = require(script.Parent.ViewportUtil)
local ClientData = require(script.Parent.ClientData)

local UITemplates = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("UI")

local NotificationController = {}

local MAX_TOASTS = 4
local KIND_STYLES = {
	Success = "Green",
	Error = "Red",
	Info = "Blue",
	Warning = "Orange",
}

local ERROR_MESSAGES = {
	TooFast = "Slow down a little!",
	InvalidEgg = "This egg does not exist.",
	InvalidCount = "Invalid hatch amount.",
	InvalidRequest = "Invalid request.",
	NeedGamepass = "You need a gamepass to use this!",
	NotLoaded = "Your data is still loading...",
	TooFar = "Move closer to the egg!",
	InventoryFull = "Your pet inventory is full! Delete some pets.",
	PetNotFound = "Pet not found.",
	PetLocked = "This pet is locked! Unlock it first.",
	UnknownPet = "This pet is no longer available.",
	CannotAutoDelete = "This rarity is protected from Auto Delete.",
	Network = "Connection problem - try again.",
}

local mainUI: ScreenGui
local toastContainer: Frame
local rareBanner: Frame
local announcementFrame: Frame
local toastOrder = 0
local bannerQueue: { () -> () } = {}
local bannerRunning = false

function NotificationController.Toast(text: string, kind: string?, duration: number?)
	local template = UITemplates:FindFirstChild("Toast")
	if not template or not toastContainer then
		return
	end
	local toast = template:Clone() :: Frame
	toastOrder += 1
	toast.LayoutOrder = toastOrder
	local label = toast:FindFirstChild("Label") :: TextLabel
	label.Text = text

	local gradient = toast:FindFirstChild("Gradient") :: UIGradient
	local kindName = kind or "Info"
	if RarityConfig.IsValid(kindName) then
		UIUtil.ApplyRarityGradient(gradient, kindName)
		local rarity = RarityConfig.Get(kindName)
		if rarity and kindName == "Secret" then
			label.TextColor3 = Color3.new(1, 1, 1)
		end
	else
		local style = Theme.Buttons[KIND_STYLES[kindName] or "Blue"]
		gradient.Color = Theme.Gradient(style.Top, style.Bottom)
	end

	-- usuń najstarsze, jeśli jest ich za dużo
	local existing = {}
	for _, child in toastContainer:GetChildren() do
		if child:IsA("Frame") then
			table.insert(existing, child)
		end
	end
	table.sort(existing, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for index = 1, #existing - MAX_TOASTS + 1 do
		existing[index]:Destroy()
	end

	local scale = UIUtil.GetScale(toast, "Scale")
	scale.Scale = 0.6
	toast.Parent = toastContainer
	UIUtil.Tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)

	task.delay(duration or 2.6, function()
		if not toast.Parent then
			return
		end
		UIUtil.Tween(scale, 0.18, { Scale = 0.5 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		UIUtil.Tween(toast, 0.18, { BackgroundTransparency = 1 })
		UIUtil.Tween(label, 0.18, { TextTransparency = 1 })
		task.wait(0.2)
		toast:Destroy()
	end)
end

function NotificationController.Error(code: string?, extra: any?)
	local message = ERROR_MESSAGES[code or ""] or "Something went wrong."
	if code == "NotEnough" then
		local currency = if type(extra) == "string" then CurrencyConfig.Get(extra) else nil
		message = if currency then `Not enough {currency.DisplayName}!` else "You can't afford this!"
	elseif code == "EquipLimit" then
		message = `You can equip up to {ClientData.MaxEquipped} pets!`
	end
	SoundController.Play("Error")
	NotificationController.Toast(message, "Error")
end

-- ===== Banery =====

local function runBannerQueue()
	if bannerRunning then
		return
	end
	bannerRunning = true
	task.spawn(function()
		while #bannerQueue > 0 do
			local show = table.remove(bannerQueue, 1)
			if show then
				show()
			end
		end
		bannerRunning = false
	end)
end

local function playBanner(frame: Frame, holdTime: number)
	local card = frame:FindFirstChild("Card") :: Frame
	local popScale = UIUtil.GetScale(card, "PopScale")
	local shine = card:FindFirstChild("Shine") :: Frame?
	popScale.Scale = 0.3
	frame.Visible = true
	UIUtil.Tween(popScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	if shine then
		shine.Position = UDim2.new(-0.3, 0, 0.5, 0)
		UIUtil.Tween(shine, 0.9, { Position = UDim2.new(1.3, 0, 0.5, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, 0.2)
	end
	task.wait(holdTime)
	local tween = UIUtil.Tween(popScale, 0.2, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	tween.Completed:Wait()
	frame.Visible = false
end

local function fillBanner(frame: Frame, petId: string, title: string, subtitle: string)
	local pet = PetConfig.Get(petId)
	local rarity = pet and RarityConfig.Get(pet.Rarity)
	if not pet or not rarity then
		return
	end
	local card = frame:FindFirstChild("Card") :: Frame
	local gradient = card:FindFirstChild("Gradient") :: UIGradient
	UIUtil.ApplyRarityGradient(gradient, rarity.Id)
	local titleLabel = card:FindFirstChild("Title") :: TextLabel?
	if titleLabel then
		titleLabel.Text = title
		local stroke = titleLabel:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = if rarity.Id == "Secret" then Color3.fromRGB(255, 60, 60) else Theme.Colors.Outline
		end
	end
	local subtitleLabel = card:FindFirstChild("Subtitle") :: TextLabel?
	if subtitleLabel then
		subtitleLabel.Text = subtitle
	end
	local viewport = card:FindFirstChild("Viewport") :: ViewportFrame?
	if viewport then
		ViewportUtil.ShowPet(viewport, pet.Model, { Yaw = 25, Zoom = 0.95 })
	end
end

-- Duży baner po wylosowaniu rzadkiego peta przez lokalnego gracza.
function NotificationController.RareHatch(petId: string, eggId: string)
	local pet = PetConfig.Get(petId)
	local rarity = pet and RarityConfig.Get(pet.Rarity)
	if not pet or not rarity or not rareBanner then
		return
	end
	local chance = ChanceCalculator.GetPetChance(eggId, petId)
	table.insert(bannerQueue, function()
		fillBanner(rareBanner, petId, string.upper(rarity.DisplayName) .. "!", `You hatched {pet.DisplayName}! ({Format.Chance(chance)})`)
		SoundController.Play("RareReveal")
		playBanner(rareBanner, 2.3)
	end)
	runBannerQueue()
end

local function toHex(color: Color3): string
	return string.format("#%02X%02X%02X", math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5))
end

local function escapeRichText(text: string): string
	text = string.gsub(text, "&", "&amp;")
	text = string.gsub(text, "<", "&lt;")
	text = string.gsub(text, ">", "&gt;")
	return text
end

-- Ogłoszenie dla wszystkich graczy (Secret / Exclusive).
function NotificationController.Announce(playerName: string, petId: string, eggId: string, userId: number?)
	local pet = PetConfig.Get(petId)
	local rarity = pet and RarityConfig.Get(pet.Rarity)
	local egg = EggConfig.Get(eggId)
	if not pet or not rarity or type(playerName) ~= "string" then
		return
	end
	local chance = ChanceCalculator.GetPetChance(eggId, petId)
	local rarityColor = if rarity.Id == "Secret" then Color3.fromRGB(255, 80, 80) else rarity.Color
	local safeName = escapeRichText(playerName)
	local text = string.format(
		'<b>%s</b> hatched a <font color="%s"><b>%s</b></font> %s! (%s)',
		safeName,
		toHex(rarityColor),
		string.upper(rarity.DisplayName),
		pet.DisplayName,
		Format.Chance(chance)
	)

	-- wiadomość systemowa na czacie
	pcall(function()
		if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
			local channels = TextChatService:FindFirstChild("TextChannels")
			local system = channels and channels:FindFirstChild("RBXSystem")
			if system and system:IsA("TextChannel") then
				local eggText = if egg then ` from {egg.DisplayName}` else ""
				system:DisplaySystemMessage(`<font color="{toHex(rarityColor)}">[{string.upper(rarity.DisplayName)}]</font> {safeName} hatched {pet.DisplayName}{eggText}!`)
			end
		end
	end)

	if not announcementFrame or userId == Players.LocalPlayer.UserId then
		return -- lokalny gracz widzi duży baner RareHatch
	end
	table.insert(bannerQueue, function()
		local card = announcementFrame:FindFirstChild("Card") :: Frame
		local label = card:FindFirstChild("Label") :: TextLabel
		label.Text = text
		local gradient = card:FindFirstChild("Gradient") :: UIGradient
		UIUtil.ApplyRarityGradient(gradient, rarity.Id)
		local viewport = card:FindFirstChild("Viewport") :: ViewportFrame?
		if viewport then
			ViewportUtil.ShowPet(viewport, pet.Model, { Yaw = 25 })
		end
		SoundController.Play("Announcement")
		playBanner(announcementFrame, 2.6)
	end)
	runBannerQueue()
end

function NotificationController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	mainUI = playerGui:WaitForChild("MainUI") :: ScreenGui
	toastContainer = mainUI:WaitForChild("Toasts") :: Frame
	rareBanner = mainUI:WaitForChild("RareBanner") :: Frame
	announcementFrame = mainUI:WaitForChild("Announcement") :: Frame

	Remotes.Event("Notify").OnClientEvent:Connect(function(message, kind)
		if type(message) == "string" then
			NotificationController.Toast(message, if type(kind) == "string" then kind else "Info", 3.5)
		end
	end)
	Remotes.Event("Announcement").OnClientEvent:Connect(function(playerName, petId, eggId, userId)
		NotificationController.Announce(playerName, petId, eggId, if type(userId) == "number" then userId else nil)
	end)
end

return NotificationController
