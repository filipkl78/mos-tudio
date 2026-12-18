--[[
	CoinController
	Explorer: StarterPlayer > StarterPlayerScripts > Controllers > CoinController

	Wizualizacja monet gracza (modele 3D z ReplicatedStorage > Assets > Coins):
	- animacja pojawienia się (spadek z odbiciem), obrót, unoszenie się, tęczowe kolory,
	- wykrywanie zebrania (promień GameConfig.Coins.PickupRadius) -> CollectCoin do serwera,
	- efekty: rozbłysk cząsteczek, dźwięk, "+X" nad monetą, monety lecące do licznika w HUD.
	Saldo zmienia WYŁĄCZNIE serwer (CoinCollected / CurrencyChanged).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CurrencyConfig = require(Shared.Config.CurrencyConfig)
local GameConfig = require(Shared.Config.GameConfig)
local Format = require(Shared.Modules.Format)
local Theme = require(Shared.Modules.Theme)
local Remotes = require(Shared.Modules.Remotes)
local ModelUtil = require(Shared.Modules.ModelUtil)

local SoundController = require(script.Parent.SoundController)
local HUDController = require(script.Parent.HUDController)
local UIUtil = require(script.Parent.UIUtil)

local Assets = ReplicatedStorage:WaitForChild("Assets")
local CoinAssets = Assets:WaitForChild("Coins")
local EffectAssets = Assets:WaitForChild("Effects")
local UITemplates = Assets:WaitForChild("UI")

local CoinController = {}

local COINS = GameConfig.Coins
local DROP_TIME = 0.5
local COLLECT_TIME = 0.24
local CONFIRM_TIMEOUT = 3

type CoinVisual = {
	Id: number,
	Currency: string,
	Tier: string,
	Value: number,
	Position: Vector3,
	Model: Model,
	Root: BasePart,
	BaseScale: number,
	SpawnTime: number,
	Phase: number,
	State: "Idle" | "Collecting" | "Waiting",
	CollectStart: number,
	CollectFrom: Vector3,
	RainbowParts: { BasePart },
	SpinGradients: { UIGradient },
}

local player = Players.LocalPlayer
local coins: { [number]: CoinVisual } = {}
local coinFolder: Folder
local fxPart: BasePart
local burstAttachment: Attachment
local burstEmitters: { ParticleEmitter } = {}
local collectRemote: RemoteEvent

local function easeOutBounce(x: number): number
	local n1, d1 = 7.5625, 2.75
	if x < 1 / d1 then
		return n1 * x * x
	elseif x < 2 / d1 then
		x -= 1.5 / d1
		return n1 * x * x + 0.75
	elseif x < 2.5 / d1 then
		x -= 2.25 / d1
		return n1 * x * x + 0.9375
	end
	x -= 2.625 / d1
	return n1 * x * x + 0.984375
end

local function getRoot(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function destroyVisual(coin: CoinVisual)
	coins[coin.Id] = nil
	coin.Model:Destroy()
end

local function createVisual(data: any): CoinVisual?
	local currency = CurrencyConfig.Get(data.Currency)
	if not currency or type(data.Id) ~= "number" or typeof(data.Position) ~= "Vector3" then
		return nil
	end
	local template = CoinAssets:FindFirstChild(currency.CoinModel)
	if not template or not template:IsA("Model") then
		warn(`[CoinController] Coin model "{currency.CoinModel}" not found`)
		return nil
	end
	local model = template:Clone()
	local tier = CurrencyConfig.GetTier(data.Tier)
	if tier and tier.Scale ~= 1 then
		ModelUtil.Scale(model, tier.Scale)
	end
	if not COINS.Lights then
		for _, descendant in model:GetDescendants() do
			if descendant:IsA("Light") then
				descendant:Destroy()
			end
		end
	end
	local root = ModelUtil.PrepareVisual(model, false)
	if not root then
		model:Destroy()
		return nil
	end

	local rainbowParts: { BasePart } = {}
	local spinGradients: { UIGradient } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant:GetAttribute("Rainbow") then
			table.insert(rainbowParts, descendant)
		elseif descendant:IsA("UIGradient") and descendant:GetAttribute("Spin") then
			table.insert(spinGradients, descendant)
		end
	end

	model:PivotTo(CFrame.new(data.Position + Vector3.new(0, 4, 0)))
	model.Parent = coinFolder

	return {
		Id = data.Id,
		Currency = currency.Id,
		Tier = if tier then tier.Id else "Small",
		Value = if type(data.Value) == "number" then data.Value else 0,
		Position = data.Position,
		Model = model,
		Root = root,
		BaseScale = model:GetScale(),
		SpawnTime = os.clock(),
		Phase = math.random() * math.pi * 2,
		State = "Idle",
		CollectStart = 0,
		CollectFrom = data.Position,
		RainbowParts = rainbowParts,
		SpinGradients = spinGradients,
	}
end

local function emitBurst(currencyId: string, position: Vector3, big: boolean)
	local currency = CurrencyConfig.Get(currencyId)
	if not currency or not burstAttachment then
		return
	end
	burstAttachment.WorldPosition = position
	local colors = ColorSequence.new(currency.LightColor, currency.Color)
	for _, emitter in burstEmitters do
		emitter.Color = colors
		local amount = emitter:GetAttribute("Amount")
		local count = if type(amount) == "number" then amount else 10
		emitter:Emit(if big then count * 2 else count)
	end
end

local function floatingText(position: Vector3, text: string, color: Color3)
	local template = UITemplates:FindFirstChild("FloatingText")
	if not template or not fxPart then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Parent = fxPart
	attachment.WorldPosition = position
	local billboard = template:Clone() :: BillboardGui
	billboard.Adornee = attachment
	billboard.Parent = attachment
	local label = billboard:FindFirstChild("Label") :: TextLabel
	label.Text = text
	label.TextColor3 = color
	local scale = UIUtil.GetScale(label, "Scale")
	scale.Scale = 0.4
	UIUtil.Tween(scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	UIUtil.Tween(billboard, 0.9, { StudsOffset = Vector3.new(0, 3.2, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	UIUtil.Tween(label, 0.4, { TextTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0.55)
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke then
		UIUtil.Tween(stroke, 0.4, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0.55)
	end
	task.delay(1.1, function()
		attachment:Destroy()
	end)
end

local function startCollect(coin: CoinVisual)
	local position = coin.Root.Position
	coin.State = "Collecting"
	coin.CollectStart = os.clock()
	coin.CollectFrom = position
	local big = coin.Tier ~= "Small"
	SoundController.Play(if big then "CoinBig" else "CoinPickup")
	emitBurst(coin.Currency, position, big)
	-- na końcu: odpowiedź serwera (CoinCollected) może usunąć model monety
	collectRemote:FireServer(coin.Id)
end

local function onSpawned(list: any)
	if type(list) ~= "table" then
		return
	end
	for _, data in list do
		if type(data) == "table" and type(data.Id) == "number" then
			local existing = coins[data.Id]
			if existing then
				-- serwer przywrócił monetę (np. odrzucił zebranie) - pokaż ją ponownie
				existing.State = "Idle"
				existing.SpawnTime = os.clock()
				existing.Model:ScaleTo(existing.BaseScale)
				existing.Model.Parent = coinFolder
			else
				local visual = createVisual(data)
				if visual then
					coins[visual.Id] = visual
				end
			end
		end
	end
end

local function onRemoved(list: any)
	if type(list) ~= "table" then
		return
	end
	for _, coinId in list do
		local coin = coins[coinId]
		if coin then
			coins[coinId] = nil
			local model = coin.Model
			local startScale = model:GetScale()
			task.spawn(function()
				for step = 1, 8 do
					if not model.Parent then
						break
					end
					model:ScaleTo(startScale * (1 - step / 9))
					task.wait(0.02)
				end
				model:Destroy()
			end)
		end
	end
end

local function onCollected(coinId: any, currencyId: any, amount: any)
	if type(amount) ~= "number" or not CurrencyConfig.IsValid(currencyId) then
		return
	end
	local coin = coins[coinId]
	local position: Vector3
	if coin then
		position = coin.CollectFrom
		destroyVisual(coin)
	else
		local root = getRoot()
		position = if root then root.Position else Vector3.zero
	end
	local currency = CurrencyConfig.Get(currencyId)
	floatingText(position + Vector3.new(0, 1.5, 0), "+" .. Format.Abbreviate(amount), if currency then currency.LightColor else Theme.Colors.Positive)
	local flyCount = if coin and coin.Tier == "Huge" then 4 elseif coin and coin.Tier == "Big" then 3 else 1
	HUDController.FlyCoins(currencyId, position, flyCount)
end

local function update()
	local now = os.clock()
	local root = getRoot()
	local rootPosition = if root then root.Position else nil
	local pickupRadius = COINS.PickupRadius

	for _, coin in coins do
		if coin.State == "Idle" then
			local age = now - coin.SpawnTime
			local drop = if age < DROP_TIME then (1 - easeOutBounce(age / DROP_TIME)) * 4 else 0
			local bob = math.sin(now * 2.2 + coin.Phase) * 0.3
			coin.Root.CFrame = CFrame.new(coin.Position + Vector3.new(0, bob + drop, 0)) * CFrame.Angles(0, now * 1.9 + coin.Phase, 0)
			if rootPosition and age > 0.15 and (rootPosition - coin.Position).Magnitude <= pickupRadius then
				startCollect(coin)
			end
		elseif coin.State == "Collecting" then
			local progress = math.clamp((now - coin.CollectStart) / COLLECT_TIME, 0, 1)
			local target = rootPosition or coin.CollectFrom
			local position = coin.CollectFrom:Lerp(target, progress * progress) + Vector3.new(0, math.sin(progress * math.pi) * 2.5, 0)
			coin.Model:ScaleTo(coin.BaseScale * (1 - 0.75 * progress))
			coin.Root.CFrame = CFrame.new(position) * CFrame.Angles(0, now * 12, 0)
			if progress >= 1 then
				coin.State = "Waiting"
				coin.Model.Parent = nil
			end
		elseif coin.State == "Waiting" then
			if now - coin.CollectStart > CONFIRM_TIMEOUT then
				destroyVisual(coin)
			end
		end

		if coins[coin.Id] ~= coin then
			continue -- moneta została właśnie zebrana i usunięta
		end
		if #coin.RainbowParts > 0 and coin.State ~= "Waiting" then
			for index, part in coin.RainbowParts do
				part.Color = Theme.RainbowColor(now, index * 0.11, 0.7, 1)
			end
		end
		for _, gradient in coin.SpinGradients do
			gradient.Rotation = (now * 90 + coin.Phase * 57) % 360
		end
	end
end

function CoinController.Init()
	collectRemote = Remotes.Event("CollectCoin")

	coinFolder = Instance.new("Folder")
	coinFolder.Name = "ClientCoins"
	coinFolder.Parent = Workspace

	local fxFolder = Workspace:FindFirstChild("ClientFX") or Instance.new("Folder")
	fxFolder.Name = "ClientFX"
	fxFolder.Parent = Workspace

	local part = Instance.new("Part")
	part.Name = "CoinFX"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.CFrame = CFrame.new()
	part.Parent = fxFolder
	fxPart = part

	burstAttachment = Instance.new("Attachment")
	burstAttachment.Name = "Burst"
	burstAttachment.Parent = part
	local burstTemplate = EffectAssets:FindFirstChild("CoinBurst")
	if burstTemplate then
		for _, emitter in burstTemplate:GetChildren() do
			if emitter:IsA("ParticleEmitter") then
				local clone = emitter:Clone()
				clone.Enabled = false
				clone.Parent = burstAttachment
				table.insert(burstEmitters, clone)
			end
		end
	end

	Remotes.Event("CoinsSpawned").OnClientEvent:Connect(onSpawned)
	Remotes.Event("CoinsRemoved").OnClientEvent:Connect(onRemoved)
	Remotes.Event("CoinCollected").OnClientEvent:Connect(onCollected)
	RunService.RenderStepped:Connect(update)
end

return CoinController
