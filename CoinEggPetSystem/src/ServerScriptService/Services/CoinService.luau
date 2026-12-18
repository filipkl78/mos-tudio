--[[
	CoinService
	Explorer: ServerScriptService > Services > CoinService

	Spawn i zbieranie monet. Każdy gracz ma WŁASNY zestaw monet:
	- serwer losuje pozycję, walutę, rozmiar i wartość monety i zapamiętuje ją (źródło prawdy),
	- klient tylko wyświetla model 3D (CoinsSpawned) i zgłasza próbę zebrania (CollectCoin),
	- serwer sprawdza: czy moneta istnieje (jednorazowe Id - brak duplikacji),
	  czy gracz jest wystarczająco blisko, limit wywołań na sekundę; dopiero wtedy wypłaca
	  wartość * mnożniki gracza.

	Gdzie pojawiają się monety:
	- jeśli na mapie są Party z tagiem GameConfig.Coins.ZoneTag ("CoinZone") - wewnątrz tych stref,
	  na powierzchni znalezionej raycastem w dół (atrybuty strefy: Currencies, ValueMultiplier, Weight),
	- w przeciwnym razie wokół gracza, na podłożu znalezionym raycastem (działa na każdej mapie).
]]

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local CurrencyConfig = require(Shared.Config.CurrencyConfig)
local Remotes = require(Shared.Modules.Remotes)

local RateLimiter = require(ServerScriptService.Modules.RateLimiter)
local Validation = require(ServerScriptService.Modules.Validation)
local DataService = require(script.Parent.DataService)
local CurrencyService = require(script.Parent.CurrencyService)
local MultiplierService = require(script.Parent.MultiplierService)

type Coin = {
	Id: number,
	Currency: string,
	Tier: string,
	Value: number,
	Position: Vector3,
	SpawnedAt: number,
	NeedsResend: boolean,
}

type State = {
	Coins: { [number]: Coin },
	Count: number,
	NextId: number,
	NextSpawn: number,
	Ready: boolean,
	InitialSpawned: boolean,
}

local CoinService = {}

local COINS = GameConfig.Coins
local STEP_INTERVAL = 0.25
local MIN_COIN_SPACING = 3.5

local states: { [Player]: State } = {}
local rng = Random.new()
local limiter = RateLimiter.new(GameConfig.RateLimits.CollectCoin.Rate, GameConfig.RateLimits.CollectCoin.Burst)
local raycastParams = RaycastParams.new()
raycastParams.FilterType = Enum.RaycastFilterType.Exclude
raycastParams.IgnoreWater = false

local coinsSpawned: RemoteEvent
local coinsRemoved: RemoteEvent
local coinCollected: RemoteEvent

local function getRootPart(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			return root
		end
	end
	return nil
end

local function toClient(coin: Coin)
	return {
		Id = coin.Id,
		Currency = coin.Currency,
		Tier = coin.Tier,
		Value = coin.Value,
		Position = coin.Position,
	}
end

local function pickWeighted<T>(items: { T }, getWeight: (T) -> number): T?
	local total = 0
	for _, item in items do
		total += math.max(getWeight(item), 0)
	end
	if total <= 0 then
		return items[1]
	end
	local roll = rng:NextNumber() * total
	for _, item in items do
		roll -= math.max(getWeight(item), 0)
		if roll < 0 then
			return item
		end
	end
	return items[#items]
end

local function pickCurrency(allowed: { string }?): string
	local candidates: { string } = {}
	for _, currencyId in CurrencyConfig.Order do
		if not allowed or table.find(allowed, currencyId) then
			table.insert(candidates, currencyId)
		end
	end
	if #candidates == 0 then
		candidates = table.clone(CurrencyConfig.Order)
	end
	return pickWeighted(candidates, function(currencyId: string)
		local definition = CurrencyConfig.Get(currencyId)
		return if definition then definition.SpawnWeight else 0
	end) :: string
end

local function getZones(): { BasePart }
	local zones: { BasePart } = {}
	if not COINS.UseZones then
		return zones
	end
	for _, instance in CollectionService:GetTagged(COINS.ZoneTag) do
		if instance:IsA("BasePart") and instance:IsDescendantOf(workspace) then
			table.insert(zones, instance)
		end
	end
	return zones
end

local function refreshRaycastFilter()
	local ignore: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	for _, zone in CollectionService:GetTagged(COINS.ZoneTag) do
		table.insert(ignore, zone)
	end
	raycastParams.FilterDescendantsInstances = ignore
end

local function findGround(origin: Vector3, depth: number): Vector3?
	local result = workspace:Raycast(origin, Vector3.new(0, -depth, 0), raycastParams)
	if result and result.Normal.Y > 0.55 then
		return result.Position
	end
	return nil
end

local function parseCurrencies(value: any): { string }?
	if type(value) ~= "string" or value == "" then
		return nil
	end
	local list: { string } = {}
	for entry in string.gmatch(value, "[^,%s]+") do
		if CurrencyConfig.IsValid(entry) then
			table.insert(list, entry)
		end
	end
	return if #list > 0 then list else nil
end

-- Zwraca (pozycja na ziemi?, dozwolone waluty?, mnożnik wartości).
local function choosePosition(root: BasePart, zones: { BasePart }): (Vector3?, { string }?, number)
	if #zones > 0 then
		local zone = pickWeighted(zones, function(part: BasePart)
			local weight = part:GetAttribute("Weight")
			return if type(weight) == "number" then weight else 1
		end) :: BasePart
		local size = zone.Size
		local localPoint = Vector3.new(rng:NextNumber(-0.5, 0.5) * size.X, size.Y / 2, rng:NextNumber(-0.5, 0.5) * size.Z)
		local top = zone.CFrame:PointToWorldSpace(localPoint)
		local ground = findGround(top + Vector3.new(0, 2, 0), size.Y + 80)
		local multiplier = zone:GetAttribute("ValueMultiplier")
		return ground, parseCurrencies(zone:GetAttribute("Currencies")), if type(multiplier) == "number" and multiplier > 0 then multiplier else 1
	end

	local angle = rng:NextNumber(0, math.pi * 2)
	local radius = rng:NextNumber(COINS.MinSpawnRadius, COINS.MaxSpawnRadius)
	local origin = root.Position + Vector3.new(math.cos(angle) * radius, 25, math.sin(angle) * radius)
	return findGround(origin, 90), nil, 1
end

local function spawnCoin(state: State, root: BasePart, zones: { BasePart }): Coin?
	for _ = 1, COINS.SpawnAttempts do
		local ground, allowed, valueMultiplier = choosePosition(root, zones)
		if ground then
			local position = ground + Vector3.new(0, COINS.HoverHeight, 0)
			local blocked = false
			for _, other in state.Coins do
				if (other.Position - position).Magnitude < MIN_COIN_SPACING then
					blocked = true
					break
				end
			end
			if not blocked then
				local currencyId = pickCurrency(allowed)
				local definition = CurrencyConfig.Get(currencyId) :: CurrencyConfig.CurrencyDefinition
				local tier = pickWeighted(CurrencyConfig.CoinTiers, function(entry)
					return entry.Weight
				end) :: CurrencyConfig.CoinTier
				local baseValue = rng:NextInteger(definition.CoinValue.Min, definition.CoinValue.Max)
				state.NextId += 1
				local coin: Coin = {
					Id = state.NextId,
					Currency = currencyId,
					Tier = tier.Id,
					Value = math.max(1, math.floor(baseValue * tier.ValueMultiplier * valueMultiplier + 0.5)),
					Position = position,
					SpawnedAt = os.clock(),
					NeedsResend = false,
				}
				state.Coins[coin.Id] = coin
				state.Count += 1
				return coin
			end
		end
	end
	return nil
end

local function removeCoin(state: State, coinId: number)
	if state.Coins[coinId] then
		state.Coins[coinId] = nil
		state.Count -= 1
	end
end

local function stepPlayer(player: Player, state: State, zones: { BasePart }, now: number)
	local root = getRootPart(player)
	if not root then
		return
	end

	-- 1. Usuwanie monet (za daleko w trybie "wokół gracza" albo po czasie życia).
	local removed: { number } = {}
	local resend = {}
	for coinId, coin in state.Coins do
		local expired = COINS.Lifetime > 0 and now - coin.SpawnedAt > COINS.Lifetime
		local tooFar = #zones == 0 and (coin.Position - root.Position).Magnitude > COINS.DespawnDistance
		if expired or tooFar then
			removeCoin(state, coinId)
			table.insert(removed, coinId)
		elseif coin.NeedsResend then
			coin.NeedsResend = false
			table.insert(resend, toClient(coin))
		end
	end
	if #removed > 0 then
		coinsRemoved:FireClient(player, removed)
	end

	-- 2. Spawn nowych monet.
	local spawned = resend
	if state.Count < COINS.MaxPerPlayer and now >= state.NextSpawn then
		local amount = 1
		if not state.InitialSpawned then
			amount = COINS.InitialBurst
			state.InitialSpawned = true
		end
		for _ = 1, math.min(amount, COINS.MaxPerPlayer - state.Count) do
			local coin = spawnCoin(state, root, zones)
			if coin then
				table.insert(spawned, toClient(coin))
			end
		end
		state.NextSpawn = now + COINS.SpawnInterval
	end
	if #spawned > 0 then
		coinsSpawned:FireClient(player, spawned)
	end
end

local function step()
	refreshRaycastFilter()
	local zones = getZones()
	local now = os.clock()
	for player, state in states do
		if state.Ready and player.Parent == Players and DataService:IsLoaded(player) then
			stepPlayer(player, state, zones, now)
		end
	end
end

local function onCollect(player: Player, coinId: any)
	if not Validation.IsInteger(coinId) then
		return
	end
	local state = states[player]
	if not state then
		return
	end
	local coin = state.Coins[coinId]
	if not coin then
		return -- już zebrana / nie istnieje: nic nie wypłacamy
	end
	if not limiter:Check(player) then
		coin.NeedsResend = true -- klient ukrył monetę - przywrócimy ją w następnym kroku
		return
	end
	local root = getRootPart(player)
	if not root or (root.Position - coin.Position).Magnitude > COINS.PickupRadius + COINS.ServerTolerance then
		coin.NeedsResend = true
		return
	end

	removeCoin(state, coinId)
	local amount = math.max(1, math.floor(coin.Value * MultiplierService:Get(player, coin.Currency) + 0.5))
	local ok = CurrencyService:Add(player, coin.Currency, amount, "Coin")
	if ok then
		local data = DataService:GetData(player)
		if data then
			data.Stats.CoinsCollected += 1
		end
		coinCollected:FireClient(player, coinId, coin.Currency, amount)
	end
end

-- Wywoływane, gdy klient pobrał dane (GetData) i jest gotowy na monety.
function CoinService:SetClientReady(player: Player)
	local state = states[player]
	if not state then
		return
	end
	if state.Ready then
		-- ponowna synchronizacja (np. ponowne GetData) - wysyłamy wszystkie istniejące monety
		local list = {}
		for _, coin in state.Coins do
			table.insert(list, toClient(coin))
		end
		if #list > 0 then
			coinsSpawned:FireClient(player, list)
		end
		return
	end
	state.Ready = true
end

function CoinService:Init()
	coinsSpawned = Remotes.Event("CoinsSpawned")
	coinsRemoved = Remotes.Event("CoinsRemoved")
	coinCollected = Remotes.Event("CoinCollected")

	local function onPlayerAdded(player: Player)
		states[player] = {
			Coins = {},
			Count = 0,
			NextId = 0,
			NextSpawn = 0,
			Ready = false,
			InitialSpawned = false,
		}
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		if not states[player] then
			onPlayerAdded(player)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)

	Remotes.Event("CollectCoin").OnServerEvent:Connect(onCollect)

	if not COINS.Enabled then
		return
	end
	task.spawn(function()
		while true do
			local ok, err = pcall(step)
			if not ok then
				warn("[CoinService] step error:", err)
			end
			task.wait(STEP_INTERVAL)
		end
	end)
end

return CoinService
