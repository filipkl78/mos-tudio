--[[
	EggService
	Explorer: ServerScriptService > Services > EggService

	Otwieranie jajek - w całości po stronie serwera:
	1. walidacja (limit wywołań, Id jajka, ilość 1/3/8, gamepass, cooldown),
	2. weryfikacja odległości od stojaka jajka (Workspace > EggStands, tag "EggStand"),
	3. losowanie petów (ChanceCalculator + Random serwera),
	4. Auto Delete wg rzadkości (ustawienia zapisane na serwerze),
	5. sprawdzenie miejsca w ekwipunku, pobranie opłaty i dodanie petów - bez wstrzymywania
	   wątku pomiędzy sprawdzeniem salda a zapisem (brak możliwości duplikacji).
	Klient otrzymuje wyłącznie wynik do animacji.
]]

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EggConfig = require(Shared.Config.EggConfig)
local PetConfig = require(Shared.Config.PetConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local GameConfig = require(Shared.Config.GameConfig)
local ChanceCalculator = require(Shared.Modules.ChanceCalculator)
local Remotes = require(Shared.Modules.Remotes)

local PetInventory = require(ServerScriptService.Modules.PetInventory)
local RateLimiter = require(ServerScriptService.Modules.RateLimiter)
local DataService = require(script.Parent.DataService)
local CurrencyService = require(script.Parent.CurrencyService)
local GamepassService = require(script.Parent.GamepassService)
local PetService = require(script.Parent.PetService)

local EggService = {}

local STAND_TAG = "EggStand"

local rng = Random.new()
local limiter = RateLimiter.new(GameConfig.RateLimits.HatchEgg.Rate, GameConfig.RateLimits.HatchEgg.Burst)
local lastHatch: { [Player]: number } = {}
local announcement: RemoteEvent

export type HatchResult = {
	PetId: string,
	Uid: string?,
	Deleted: boolean,
}

local function fail(code: string, extra: any?)
	return { Ok = false, Error = code, Extra = extra }
end

local function getStandPosition(stand: Instance): Vector3?
	if stand:IsA("Model") then
		return stand:GetPivot().Position
	elseif stand:IsA("BasePart") then
		return stand.Position
	end
	return nil
end

-- Najbliższy stojak danego jajka (może być kilka stojaków tego samego jajka na mapie).
local function distanceToEgg(eggId: string, position: Vector3): number
	local best = math.huge
	for _, stand in CollectionService:GetTagged(STAND_TAG) do
		if stand:GetAttribute("EggId") == eggId and stand:IsDescendantOf(workspace) then
			local standPosition = getStandPosition(stand)
			if standPosition then
				best = math.min(best, (standPosition - position).Magnitude)
			end
		end
	end
	return best
end

local function hatch(player: Player, eggId: any, count: any)
	if not limiter:Check(player) then
		return fail("TooFast")
	end
	if not EggConfig.IsValid(eggId) then
		return fail("InvalidEgg")
	end
	if not EggConfig.IsValidCount(count) then
		return fail("InvalidCount")
	end
	local egg = EggConfig.Get(eggId) :: EggConfig.EggDefinition

	-- Gamepass dla x3 / x8 (może wstrzymać wątek - przed jakąkolwiek zmianą danych).
	local requiredPass = EggConfig.Gamepasses[count]
	if requiredPass and requiredPass > 0 and not GamepassService:Owns(player, requiredPass) then
		return fail("NeedGamepass", requiredPass)
	end

	local profile = DataService:GetProfile(player)
	if not profile then
		return fail("NotLoaded")
	end
	local data = profile.Data

	local now = os.clock()
	if lastHatch[player] and now - lastHatch[player] < EggConfig.HatchCooldown then
		return fail("TooFast")
	end

	if EggConfig.RequireProximity then
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			return fail("TooFar")
		end
		if distanceToEgg(eggId, root.Position) > EggConfig.ServerMaxDistance then
			return fail("TooFar")
		end
	end

	local price = egg.Price * count
	if not CurrencyService:CanAfford(player, egg.Currency, price) then
		return fail("NotEnough", egg.Currency)
	end

	-- Losowanie (bez zmian w danych, dopóki wszystko się nie zgadza).
	local rolls: { HatchResult } = {}
	local keptCount = 0
	for _ = 1, count do
		local petId = ChanceCalculator.Roll(eggId, rng)
		local pet = petId and PetConfig.Get(petId)
		local rarity = pet and RarityConfig.Get(pet.Rarity)
		if not petId or not pet or not rarity then
			return fail("InvalidEgg")
		end
		local deleted = data.Settings.AutoDelete[pet.Rarity] == true and rarity.CanAutoDelete
		if not deleted then
			keptCount += 1
		end
		table.insert(rolls, { PetId = petId, Uid = nil, Deleted = deleted })
	end

	if not PetInventory.HasSpace(data, keptCount, PetConfig.MaxInventory) then
		return fail("InventoryFull")
	end

	-- Opłata i dodanie petów (atomowo - bez yieldów).
	if not CurrencyService:Spend(player, egg.Currency, price, "Egg") then
		return fail("NotEnough", egg.Currency)
	end
	lastHatch[player] = now

	local timestamp = os.time()
	for _, roll in rolls do
		if not roll.Deleted then
			roll.Uid = PetInventory.Add(data, roll.PetId, timestamp)
		else
			data.Stats.PetsDeleted += 1
		end
		data.Stats.PetsHatched += 1
	end
	data.Stats.EggsOpened += count

	PetService:Sync(player)

	for _, roll in rolls do
		local pet = PetConfig.Get(roll.PetId) :: PetConfig.PetDefinition
		local rarity = RarityConfig.Get(pet.Rarity) :: RarityConfig.RarityDefinition
		if rarity.Announce then
			announcement:FireAllClients(player.DisplayName, roll.PetId, eggId, player.UserId)
		end
	end

	return { Ok = true, EggId = eggId, Count = count, Results = rolls }
end

function EggService:Init()
	announcement = Remotes.Event("Announcement")
	Remotes.Function("HatchEgg").OnServerInvoke = hatch
	Players.PlayerRemoving:Connect(function(player)
		lastHatch[player] = nil
	end)
end

return EggService
