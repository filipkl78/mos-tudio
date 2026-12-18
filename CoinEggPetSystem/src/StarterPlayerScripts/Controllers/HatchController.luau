--[[
	HatchController
	Explorer: StarterPlayer > StarterPlayerScripts > Controllers > HatchController

	Animacja otwierania jajek (StarterGui > HatchUI). Dane (jakie pety wypadły) pochodzą
	wyłącznie z serwera - tutaj jest tylko prezentacja:
	- tryb pełny: jajka wskakują, trzęsą się coraz mocniej, błysk, pękają, pojawiają się pety,
	  promienie w kolorze rzadkości, napis "LEGENDARY!" itp., kliknięcie przyspiesza / zamyka,
	- tryb Skip Animation: szybki podgląd wyników bez trzęsienia jajek.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EggConfig = require(Shared.Config.EggConfig)
local PetConfig = require(Shared.Config.PetConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local Format = require(Shared.Modules.Format)
local ChanceCalculator = require(Shared.Modules.ChanceCalculator)

local UIUtil = require(script.Parent.UIUtil)
local ViewportUtil = require(script.Parent.ViewportUtil)
local SoundController = require(script.Parent.SoundController)
local NotificationController = require(script.Parent.NotificationController)

local UITemplates = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("UI")

local HatchController = {}

local INFO_HEIGHT = 74

type Result = {
	PetId: string,
	Uid: string?,
	Deleted: boolean,
}

type Slot = {
	Frame: Frame,
	Viewport: ViewportFrame,
	ViewportScale: UIScale,
	SlotScale: UIScale,
	Glow: Frame,
	Flash: Frame,
	Info: Frame,
	Deleted: TextLabel,
	Result: Result,
}

local hatchUI: ScreenGui
local root: Frame
local dim: Frame
local rays: Frame
local stage: Frame
local title: TextLabel
local hint: TextLabel
local clickCatcher: TextButton
local playing = false
local fullscreen = false
local skipRequested = false
local raysConnection: RBXScriptConnection? = nil

function HatchController.IsPlaying(): boolean
	return playing
end

-- true podczas pełnej animacji (panel jajka jest wtedy ukrywany)
function HatchController.IsFullscreen(): boolean
	return fullscreen
end

local function waitOrSkip(duration: number)
	local deadline = os.clock() + duration
	while os.clock() < deadline and not skipRequested do
		task.wait()
	end
end

local function layoutFor(count: number, quick: boolean): (number, { Vector2 })
	local width: number
	local positions: { Vector2 } = {}
	if quick then
		-- tryb Skip Animation: jeden kompaktowy rząd u góry ekranu (panel jajka zostaje widoczny)
		width = if count >= 8 then 92 elseif count >= 3 then 120 else 150
		local spacing = 12
		local total = count * width + (count - 1) * spacing
		for index = 1, count do
			positions[index] = Vector2.new(-total / 2 + width / 2 + (index - 1) * (width + spacing), 0)
		end
		return width, positions
	end
	if count == 1 then
		width = if quick then 210 else 300
		positions[1] = Vector2.zero
	elseif count <= 3 then
		width = if quick then 170 else 250
		local spacing = 26
		local total = count * width + (count - 1) * spacing
		for index = 1, count do
			positions[index] = Vector2.new(-total / 2 + width / 2 + (index - 1) * (width + spacing), 0)
		end
	else
		width = if quick then 132 else 178
		local columns = 4
		local rows = math.ceil(count / columns)
		local spacingX, spacingY = 18, 14
		local height = width + INFO_HEIGHT
		for index = 1, count do
			local row = math.floor((index - 1) / columns)
			local inRow = math.min(columns, count - row * columns)
			local column = (index - 1) % columns
			local rowWidth = inRow * width + (inRow - 1) * spacingX
			local totalHeight = rows * height + (rows - 1) * spacingY
			positions[index] = Vector2.new(
				-rowWidth / 2 + width / 2 + column * (width + spacingX),
				-totalHeight / 2 + height / 2 + row * (height + spacingY)
			)
		end
	end
	return width, positions
end

local function setInfoVisible(slot: Slot, visible: boolean, duration: number?)
	for _, child in slot.Info:GetChildren() do
		if child:IsA("TextLabel") then
			local stroke = child:FindFirstChildOfClass("UIStroke")
			if duration and duration > 0 then
				UIUtil.Tween(child, duration, { TextTransparency = if visible then 0 else 1 })
				if stroke then
					UIUtil.Tween(stroke, duration, { Transparency = if visible then 0 else 1 })
				end
			else
				child.TextTransparency = if visible then 0 else 1
				if stroke then
					stroke.Transparency = if visible then 0 else 1
				end
			end
		end
	end
end

local function fillInfo(slot: Slot, eggId: string)
	local pet = PetConfig.Get(slot.Result.PetId) :: PetConfig.PetDefinition
	local petName = slot.Info:FindFirstChild("PetName") :: TextLabel
	local rarityLabel = slot.Info:FindFirstChild("Rarity") :: TextLabel
	local chanceLabel = slot.Info:FindFirstChild("Chance") :: TextLabel
	petName.Text = pet.DisplayName
	UIUtil.SetRarityText(rarityLabel, pet.Rarity)
	local chance = ChanceCalculator.GetPetChance(eggId, slot.Result.PetId)
	chanceLabel.Text = `{Format.Chance(chance)}  •  {Format.Multiplier(pet.Multiplier)}`
end

local function createSlots(eggId: string, results: { Result }, quick: boolean): { Slot }
	local template = UITemplates:FindFirstChild("HatchSlot")
	local slots: { Slot } = {}
	if not template then
		return slots
	end
	local width, positions = layoutFor(#results, quick)
	for index, result in results do
		local frame = template:Clone() :: Frame
		frame.Name = "Slot" .. index
		frame.Size = UDim2.fromOffset(width, width + INFO_HEIGHT)
		frame.Position = UDim2.new(0.5, positions[index].X, 0.5, positions[index].Y)
		local viewport = frame:FindFirstChild("Viewport", true) :: ViewportFrame
		local slot: Slot = {
			Frame = frame,
			Viewport = viewport,
			ViewportScale = UIUtil.GetScale(viewport, "ViewportScale"),
			SlotScale = UIUtil.GetScale(frame, "SlotScale"),
			Glow = frame:FindFirstChild("Glow", true) :: Frame,
			Flash = frame:FindFirstChild("Flash", true) :: Frame,
			Info = frame:FindFirstChild("Info", true) :: Frame,
			Deleted = frame:FindFirstChild("Deleted", true) :: TextLabel,
			Result = result,
		}
		slot.Glow.Visible = false
		slot.Deleted.Visible = false
		setInfoVisible(slot, false)
		fillInfo(slot, eggId)
		frame.Parent = stage
		table.insert(slots, slot)
	end
	return slots
end

local function revealSlot(slot: Slot, duration: number)
	local pet = PetConfig.Get(slot.Result.PetId) :: PetConfig.PetDefinition
	local rarity = RarityConfig.Get(pet.Rarity) :: RarityConfig.RarityDefinition
	slot.Viewport.Rotation = 0
	ViewportUtil.ShowPet(slot.Viewport, pet.Model, { Yaw = 24, Pitch = 10, Zoom = 0.92 })
	slot.ViewportScale.Scale = 0.25
	UIUtil.Tween(slot.ViewportScale, duration, { Scale = 1 }, Enum.EasingStyle.Back)

	slot.Glow.Visible = true
	slot.Glow.BackgroundColor3 = rarity.Color
	local glowGradient = slot.Glow:FindFirstChildOfClass("UIGradient")
	if glowGradient then
		UIUtil.ApplyRarityGradient(glowGradient, rarity.Id)
	end
	local glowScale = UIUtil.GetScale(slot.Glow, "GlowScale")
	glowScale.Scale = 0.2
	UIUtil.Tween(glowScale, duration + 0.1, { Scale = 1 }, Enum.EasingStyle.Back)

	setInfoVisible(slot, true, 0.25)

	if slot.Result.Deleted then
		slot.Viewport.ImageTransparency = 0.45
		slot.Deleted.Visible = true
		local stampScale = UIUtil.GetScale(slot.Deleted, "StampScale")
		stampScale.Scale = 2.2
		UIUtil.Tween(stampScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out, 0.25)
	else
		slot.Viewport.ImageTransparency = 0
	end
end

local function bestRarity(results: { Result }): RarityConfig.RarityDefinition?
	local best: RarityConfig.RarityDefinition? = nil
	for _, result in results do
		local pet = PetConfig.Get(result.PetId)
		local rarity = pet and RarityConfig.Get(pet.Rarity)
		if rarity and not result.Deleted and (not best or rarity.Order > best.Order) then
			best = rarity
		end
	end
	return best
end

local function startRays(rarity: RarityConfig.RarityDefinition)
	rays.Visible = true
	for _, ray in rays:GetChildren() do
		local gradient = ray:FindFirstChildOfClass("UIGradient")
		if gradient then
			-- bez animacji obrotu: gradient promienia steruje też przezroczystością końców
			gradient.Color = if rarity.Animated then rarity.Gradient else ColorSequence.new(rarity.Color)
		end
	end
	local raysScale = UIUtil.GetScale(rays, "RaysScale")
	raysScale.Scale = 0.3
	UIUtil.Tween(raysScale, 0.6, { Scale = 1 }, Enum.EasingStyle.Back)
	if raysConnection then
		raysConnection:Disconnect()
	end
	raysConnection = RunService.RenderStepped:Connect(function()
		rays.Rotation = (os.clock() * 22) % 360
	end)
end

local function showTitle(rarity: RarityConfig.RarityDefinition)
	title.Text = string.upper(rarity.DisplayName) .. "!"
	local gradient = title:FindFirstChildOfClass("UIGradient")
	if gradient then
		UIUtil.ApplyRarityGradient(gradient, rarity.Id)
	end
	local stroke = title:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = if rarity.Id == "Secret" then Color3.fromRGB(255, 60, 60) else Color3.fromRGB(20, 16, 40)
	end
	title.Visible = true
	local titleScale = UIUtil.GetScale(title, "TitleScale")
	titleScale.Scale = 0.2
	UIUtil.Tween(titleScale, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
end

local function cleanup()
	if raysConnection then
		raysConnection:Disconnect()
		raysConnection = nil
	end
	for _, child in stage:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	rays.Visible = false
	title.Visible = false
	hint.Visible = false
	clickCatcher.Visible = false
	dim.BackgroundTransparency = 1
	root.Visible = false
end

local function fadeOut()
	UIUtil.Tween(dim, 0.25, { BackgroundTransparency = 1 })
	for _, child in stage:GetChildren() do
		local scale = child:FindFirstChild("SlotScale")
		if scale and scale:IsA("UIScale") then
			UIUtil.Tween(scale, 0.22, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		end
	end
	if title.Visible then
		UIUtil.Tween(UIUtil.GetScale(title, "TitleScale"), 0.2, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	end
	if rays.Visible then
		UIUtil.Tween(UIUtil.GetScale(rays, "RaysScale"), 0.25, { Scale = 0 })
	end
	task.wait(0.27)
end

local STAGE_FULL = UDim2.fromScale(0.5, 0.54)
local STAGE_QUICK = UDim2.fromScale(0.5, 0.25)

local function playFull(eggId: string, results: { Result })
	local egg = EggConfig.Get(eggId) :: EggConfig.EggDefinition
	stage.Position = STAGE_FULL
	root.Visible = true
	clickCatcher.Visible = true
	hint.Visible = true
	hint.Text = "Click to skip"
	UIUtil.Tween(dim, 0.25, { BackgroundTransparency = 0.2 })

	local slots = createSlots(eggId, results, false)
	for index, slot in slots do
		ViewportUtil.ShowEgg(slot.Viewport, egg.Model, { Yaw = 0, Pitch = 6, Zoom = 1.02 })
		slot.SlotScale.Scale = 0
		UIUtil.Tween(slot.SlotScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out, (index - 1) * 0.04)
	end
	SoundController.Play("EggLand")
	waitOrSkip(0.45)

	-- Trzęsienie jajek, coraz mocniej i szybciej.
	local wobbles = { 7, -9, 11, -13, 15, -17, 19, -21, 12 }
	for index, angle in wobbles do
		if skipRequested then
			break
		end
		local duration = math.max(0.16 - index * 0.011, 0.07)
		for _, slot in slots do
			UIUtil.Tween(slot.Viewport, duration, { Rotation = angle }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			UIUtil.Tween(slot.ViewportScale, duration, { Scale = 1 + index * 0.012 }, Enum.EasingStyle.Sine)
		end
		SoundController.Play("EggShake")
		waitOrSkip(duration)
	end
	skipRequested = false

	-- Błysk i pęknięcie.
	for _, slot in slots do
		slot.Viewport.Rotation = 0
		slot.Flash.BackgroundTransparency = 0
		UIUtil.Tween(slot.Flash, 0.45, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0.05)
	end
	SoundController.Play("EggCrack")

	local best = bestRarity(results)
	for _, slot in slots do
		revealSlot(slot, 0.45)
	end

	local celebrate = best ~= nil and best.Celebrate
	if celebrate and best then
		startRays(best)
		showTitle(best)
		SoundController.Play("RareReveal")
	else
		SoundController.Play("Reveal")
	end
	local anyDeleted = false
	for _, result in results do
		anyDeleted = anyDeleted or result.Deleted
	end
	if anyDeleted then
		task.delay(0.3, SoundController.Play, "Deleted")
	end

	hint.Text = "Click to continue"
	waitOrSkip(if celebrate then 2.6 else 1.7)
	fadeOut()
end

local function playQuick(eggId: string, results: { Result })
	stage.Position = STAGE_QUICK
	root.Visible = true
	clickCatcher.Visible = false
	hint.Visible = false
	local slots = createSlots(eggId, results, true)
	for index, slot in slots do
		slot.SlotScale.Scale = 0
		UIUtil.Tween(slot.SlotScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out, (index - 1) * 0.02)
		revealSlot(slot, 0.25)
	end
	SoundController.Play("Reveal")
	task.wait(0.95)
	fadeOut()

	for _, result in results do
		local pet = PetConfig.Get(result.PetId)
		local rarity = pet and RarityConfig.Get(pet.Rarity)
		if rarity and rarity.Celebrate and not result.Deleted then
			NotificationController.RareHatch(result.PetId, eggId)
		end
	end
end

-- Odtwarza animację i czeka na jej koniec.
function HatchController.Play(eggId: string, results: { Result }, skipAnimation: boolean)
	if playing or type(results) ~= "table" or #results == 0 then
		return
	end
	playing = true
	fullscreen = not skipAnimation
	skipRequested = false
	local ok, err = pcall(function()
		if skipAnimation then
			playQuick(eggId, results)
		else
			playFull(eggId, results)
		end
	end)
	if not ok then
		warn("[HatchController] animation error:", err)
	end
	cleanup()
	playing = false
	fullscreen = false
end

function HatchController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	hatchUI = playerGui:WaitForChild("HatchUI") :: ScreenGui
	root = hatchUI:WaitForChild("Root") :: Frame
	dim = root:WaitForChild("Dim") :: Frame
	rays = root:WaitForChild("Rays") :: Frame
	stage = root:WaitForChild("Stage") :: Frame
	title = root:WaitForChild("Title") :: TextLabel
	hint = root:WaitForChild("Hint") :: TextLabel
	clickCatcher = root:WaitForChild("ClickCatcher") :: TextButton

	clickCatcher.Activated:Connect(function()
		if playing then
			skipRequested = true
		end
	end)
	cleanup()
end

return HatchController
