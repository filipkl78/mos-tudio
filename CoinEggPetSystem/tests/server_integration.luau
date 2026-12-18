--[[
	Test integracyjny serwera (Lune).
	Uruchamia PRAWDZIWE skrypty serwera z pliku CoinEggPetSystem.rbxl (Main + serwisy)
	na atrapach usług Roblox: Players, DataStoreService (w pamięci, z serializacją JSON),
	RemoteEvent/RemoteFunction, RunService, MarketplaceService, CollectionService, Raycast.

	Symuluje: wejście gracza, GetData, spawn i zbieranie monet, otwieranie jajek, Auto Delete,
	akcje na petach, mnożniki, zapis/odczyt danych, blokadę sesji, awarię DataStore
	oraz próby exploitów (podwójne zebranie, złe argumenty, spam, brak środków, odległość).

	Uruchomienie z katalogu CoinEggPetSystem:
		lune run build/build.luau
		lune run tests/server_integration.luau
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local task = require("@lune/task")

local ModuleRunner = require("../build/lib/ModuleRunner")

local ROOT = process.args[1] or "."
local game = roblox.deserializePlace(fs.readFile(ROOT .. "/CoinEggPetSystem.rbxl"))
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local realPlayers = game:GetService("Players")
local realWorkspace = game:GetService("Workspace")
local remotesFolder = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")

-- ===== Atrapy =====

local function newSignal()
	local signal = { Handlers = {} }
	function signal:Connect(callback)
		local entry = { Callback = callback, Connected = true }
		table.insert(self.Handlers, entry)
		return {
			Disconnect = function()
				entry.Connected = false
			end,
		}
	end
	function signal:Once(callback)
		local connection
		connection = self:Connect(function(...)
			connection.Disconnect()
			callback(...)
		end)
		return connection
	end
	function signal:Fire(...)
		for _, entry in table.clone(self.Handlers) do
			if entry.Connected then
				task.spawn(entry.Callback, ...)
			end
		end
	end
	return signal
end

local playerAdded, playerRemoving = newSignal(), newSignal()
local purchaseFinished = newSignal()
local bindToClose = {}
local kicked: { [any]: string } = {}
local inbox: { [any]: { { Name: string, Args: { any } } } } = {}
local eventSignals: { [any]: any } = {}
local functionHandlers: { [any]: any } = {}
local isStudio = false
local jobId = "server-A"

local function record(player: any, remoteName: string, ...: any)
	inbox[player] = inbox[player] or {}
	table.insert(inbox[player], { Name = remoteName, Args = table.pack(...) })
end

local leave: (any) -> ()

local function groundRaycast(_, origin, direction)
	if direction.Y < 0 and origin.Y + direction.Y <= 0 and origin.Y >= 0 then
		return { Position = Vector3.new(origin.X, 0, origin.Z), Normal = Vector3.new(0, 1, 0), Instance = nil }
	end
	return nil
end

local stores: { [string]: { Data: { [string]: string }, Failures: number, Writes: number } } = {}
local DataStoreService = {}
function DataStoreService:GetDataStore(name: string)
	stores[name] = stores[name] or { Data = {}, Failures = 0, Writes = 0 }
	local store = stores[name]
	return {
		UpdateAsync = function(_, key: string, transform)
			if store.Failures > 0 then
				store.Failures -= 1
				error("502: API Services rejected request (mock)")
			end
			local current = if store.Data[key] then serde.decode("json", store.Data[key]) else nil
			local result = transform(current)
			if result ~= nil then
				store.Data[key] = serde.encode("json", result) -- wymusza dane możliwe do zapisu w JSON
				store.Writes += 1
			end
			return result
		end,
	}
end

local hooks = {
	Services = {
		DataStoreService = DataStoreService,
		RunService = {
			IsStudio = function()
				return isStudio
			end,
			IsServer = function()
				return true
			end,
		},
		MarketplaceService = {
			UserOwnsGamePassAsync = function()
				return false
			end,
			PromptGamePassPurchaseFinished = purchaseFinished,
		},
		CollectionService = {
			GetTagged = function(_, tag: string)
				local list = {}
				for _, descendant in game:GetDescendants() do
					if descendant:HasTag(tag) then
						table.insert(list, ModuleRunner.Wrap(descendant))
					end
				end
				return list
			end,
		},
		HttpService = {
			JSONEncode = function(_, value)
				return serde.encode("json", value)
			end,
			JSONDecode = function(_, value)
				return serde.decode("json", value)
			end,
			GenerateGUID = function()
				return "guid-" .. tostring(math.random(1, 1e9))
			end,
		},
	},
	Globals = {
		task = task,
		RaycastParams = {
			new = function()
				return { FilterType = nil, FilterDescendantsInstances = {}, IgnoreWater = false }
			end,
		},
		Instance = {
			new = function(className: string)
				return ModuleRunner.Wrap(roblox.Instance.new(className))
			end,
		},
	},
	Index = function(instance: any, key: string): (boolean, any)
		local className = instance.ClassName
		if instance == realPlayers then
			if key == "PlayerAdded" then
				return true, playerAdded
			elseif key == "PlayerRemoving" then
				return true, playerRemoving
			elseif key == "GetPlayers" then
				return true, function()
					local list = {}
					for _, child in realPlayers:GetChildren() do
						if child.ClassName == "Player" then
							table.insert(list, ModuleRunner.Wrap(child))
						end
					end
					return list
				end
			end
		elseif className == "DataModel" then
			if key == "JobId" then
				return true, jobId
			elseif key == "BindToClose" then
				return true, function(_, callback)
					table.insert(bindToClose, callback)
				end
			end
		elseif className == "Player" and key == "Kick" then
			return true, function(_, message)
				kicked[instance] = message or ""
				task.defer(leave, instance)
			end
		elseif className == "Humanoid" and key == "Health" then
			return true, 100
		elseif className == "Workspace" and key == "Raycast" then
			return true, groundRaycast
		elseif className == "Model" and key == "GetPivot" then
			return true, function()
				return if instance.PrimaryPart then instance.PrimaryPart.CFrame else instance.WorldPivot
			end
		elseif className == "RemoteEvent" then
			if key == "OnServerEvent" then
				eventSignals[instance] = eventSignals[instance] or newSignal()
				return true, eventSignals[instance]
			elseif key == "FireClient" then
				return true, function(_, player, ...)
					record(ModuleRunner.Unwrap(player), instance.Name, ...)
				end
			elseif key == "FireAllClients" then
				return true, function(_, ...)
					for _, child in realPlayers:GetChildren() do
						record(child, instance.Name, ...)
					end
				end
			end
		elseif className == "RemoteFunction" and key == "OnServerInvoke" then
			return true, functionHandlers[instance]
		elseif key == "Position" and instance:IsA("BasePart") then
			return true, instance.CFrame.Position
		end
		return false, nil
	end,
	NewIndex = function(instance: any, key: string, value: any): boolean
		if instance.ClassName == "RemoteFunction" and key == "OnServerInvoke" then
			functionHandlers[instance] = value
			return true
		end
		return false
	end,
}
ModuleRunner.SetHooks(hooks)

-- ===== Pomocnicze =====

local passed, failed = 0, 0
local function check(condition: any, label: string)
	if condition then
		passed += 1
		print("  PASS  " .. label)
	else
		failed += 1
		print("  FAIL  " .. label)
	end
end

local function waitUntil(predicate: () -> boolean, timeout: number?): boolean
	local deadline = os.clock() + (timeout or 3)
	while os.clock() < deadline do
		if predicate() then
			return true
		end
		task.wait(0.05)
	end
	return predicate()
end

local function invoke(remoteName: string, player: any, ...: any): any
	local handler = functionHandlers[remotesFolder:FindFirstChild(remoteName)]
	assert(handler, "no handler for " .. remoteName)
	return handler(ModuleRunner.Wrap(player), ...)
end

local function fire(remoteName: string, player: any, ...: any)
	local signal = eventSignals[remotesFolder:FindFirstChild(remoteName)]
	assert(signal, "no listener for " .. remoteName)
	signal:Fire(ModuleRunner.Wrap(player), ...)
end

local function messages(player: any, remoteName: string): { { any } }
	local list = {}
	for _, entry in inbox[player] or {} do
		if entry.Name == remoteName then
			table.insert(list, entry.Args)
		end
	end
	return list
end

local function setPosition(player: any, position: any)
	local root = player.Character:FindFirstChild("HumanoidRootPart")
	root.CFrame = CFrame.new(position)
end

local function join(name: string, userId: number, position: any): any
	local player = roblox.Instance.new("Player")
	player.Name = name
	player.DisplayName = name
	player.UserId = userId
	local character = roblox.Instance.new("Model")
	character.Name = name
	local root = roblox.Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.CFrame = CFrame.new(position)
	root.Parent = character
	roblox.Instance.new("Humanoid").Parent = character
	character.Parent = realWorkspace
	player.Character = character
	player.Parent = realPlayers
	inbox[player] = {}
	playerAdded:Fire(ModuleRunner.Wrap(player))
	return player
end

leave = function(player: any)
	if player.Parent ~= realPlayers then
		return
	end
	playerRemoving:Fire(ModuleRunner.Wrap(player))
	task.wait(0.05)
	player.Parent = nil
	if player.Character then
		player.Character.Parent = nil
	end
end

-- ===== Start serwera =====

local ServerScriptService = game:GetService("ServerScriptService")
local Shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
local GameConfig = ModuleRunner.Require(Shared.Config.GameConfig, game)
local PetConfig = ModuleRunner.Require(Shared.Config.PetConfig, game)
local EggConfig = ModuleRunner.Require(Shared.Config.EggConfig, game)
GameConfig.Data.LoadRetryDelay = 0.05
GameConfig.Data.LoadAttempts = 3
GameConfig.Coins.SpawnInterval = 0.05

ModuleRunner.RunScript(ServerScriptService:FindFirstChild("Main"), game)
local Services = ServerScriptService:FindFirstChild("Services")
local DataService = ModuleRunner.Require(Services.DataService, game)
local CurrencyService = ModuleRunner.Require(Services.CurrencyService, game)
local MultiplierService = ModuleRunner.Require(Services.MultiplierService, game)

local storeName = GameConfig.Data.DataStoreName
local function storedData(userId: number): any
	local raw = stores[storeName] and stores[storeName].Data[GameConfig.Data.KeyPrefix .. userId]
	return if raw then serde.decode("json", raw) else nil
end

local goldenStand = realWorkspace:FindFirstChild("EggStands"):FindFirstChild("GoldenEgg")
local standPosition = goldenStand.PrimaryPart.CFrame.Position

print("== Wejście gracza i GetData ==")
local alice = join("Alice", 1001, Vector3.new(0, 3, 0))
check(waitUntil(function()
	return DataService:IsLoaded(ModuleRunner.Wrap(alice))
end), "profile loads")
local snapshot = invoke("GetData", alice)
check(type(snapshot) == "table" and snapshot.Currencies.Gold == 0, "GetData returns a fresh profile")
check(snapshot.CanSave == true, "profile can be saved")
check(snapshot.MaxEquipped == PetConfig.MaxEquipped and #snapshot.Pets == 0, "limits and empty inventory")
local leaderstats = alice:FindFirstChild("leaderstats")
check(leaderstats and leaderstats:FindFirstChild("Gold") and leaderstats:FindFirstChild("Rainbow"), "leaderstats created")
local lockData = storedData(1001)
check(lockData and lockData.SessionLock and lockData.SessionLock.Id == "server-A", "session lock written on load")

print("== Monety ==")
check(waitUntil(function()
	return #messages(alice, "CoinsSpawned") > 0
end), "coins spawn after GetData")
local coins = {}
for _, args in messages(alice, "CoinsSpawned") do
	for _, coin in args[1] do
		coins[coin.Id] = coin
	end
end
local count, nearPlayer = 0, true
for _, coin in coins do
	count += 1
	local flat = Vector3.new(coin.Position.X, 0, coin.Position.Z)
	nearPlayer = nearPlayer and flat.Magnitude >= GameConfig.Coins.MinSpawnRadius - 0.01 and flat.Magnitude <= GameConfig.Coins.MaxSpawnRadius + 0.01
	nearPlayer = nearPlayer and math.abs(coin.Position.Y - GameConfig.Coins.HoverHeight) < 1e-4
end
check(count >= GameConfig.Coins.InitialBurst, "initial burst of coins (" .. count .. ")")
check(nearPlayer, "coins spawn on the ground in a ring around the player")

-- moneta poza zasięgiem serwera (PickupRadius + ServerTolerance)
local limit = GameConfig.Coins.PickupRadius + GameConfig.Coins.ServerTolerance
local firstId, firstCoin
for id, coin in coins do
	if (coin.Position - Vector3.new(0, 3, 0)).Magnitude > limit + 1 then
		firstId, firstCoin = id, coin
		break
	end
end
assert(firstId, "no coin outside the pickup limit")
local spawnedBefore = #messages(alice, "CoinsSpawned")
fire("CollectCoin", alice, firstId)
task.wait(0.05)
check(CurrencyService:Get(ModuleRunner.Wrap(alice), firstCoin.Currency) == 0, "far coin is not paid out")
check(waitUntil(function()
	local list = messages(alice, "CoinsSpawned")
	for index = spawnedBefore + 1, #list do
		for _, coin in list[index][1] do
			if coin.Id == firstId then
				return true
			end
		end
	end
	return false
end), "rejected coin is re-sent to the client")

setPosition(alice, firstCoin.Position)
fire("CollectCoin", alice, firstId)
task.wait(0.05)
local paid = CurrencyService:Get(ModuleRunner.Wrap(alice), firstCoin.Currency)
local multiplier = MultiplierService:Get(ModuleRunner.Wrap(alice), firstCoin.Currency)
check(paid == math.floor(firstCoin.Value * multiplier + 0.5) and paid > 0, "coin pays value * multiplier (" .. paid .. ")")
check(#messages(alice, "CoinCollected") == 1, "CoinCollected sent once")
fire("CollectCoin", alice, firstId)
task.wait(0.05)
check(CurrencyService:Get(ModuleRunner.Wrap(alice), firstCoin.Currency) == paid, "same coin cannot be collected twice")
for _, bad in { "1", 0 / 0, math.huge, 1.5, -1, {}, true } do
	fire("CollectCoin", alice, bad)
end
task.wait(0.05)
check(CurrencyService:Get(ModuleRunner.Wrap(alice), firstCoin.Currency) == paid, "hostile CollectCoin arguments are ignored")

print("== Jajka ==")
setPosition(alice, standPosition + Vector3.new(0, 3, 6))
local result = invoke("HatchEgg", alice, "GoldenEgg", 1)
check(result.Ok == false and result.Error == "NotEnough", "cannot hatch without coins")
CurrencyService:Add(ModuleRunner.Wrap(alice), "Gold", 200000, "Test")
setPosition(alice, Vector3.new(0, 3, 0))
task.wait(0.5)
result = invoke("HatchEgg", alice, "GoldenEgg", 1)
check(result.Ok == false and result.Error == "TooFar", "must stand next to the egg")
setPosition(alice, standPosition + Vector3.new(0, 3, 6))
task.wait(0.5)
local goldBefore = CurrencyService:Get(ModuleRunner.Wrap(alice), "Gold")
result = invoke("HatchEgg", alice, "GoldenEgg", 1)
check(result.Ok == true and #result.Results == 1 and result.Results[1].Uid ~= nil, "hatch x1")
check(CurrencyService:Get(ModuleRunner.Wrap(alice), "Gold") == goldBefore - 500, "hatch x1 costs 500 Gold")
result = invoke("HatchEgg", alice, "GoldenEgg", 1)
check(result.Ok == false and result.Error == "TooFast", "server-side hatch cooldown")
task.wait(0.5)
result = invoke("HatchEgg", alice, "GoldenEgg", 8)
check(result.Ok == true and #result.Results == 8, "hatch x8")
check(CurrencyService:Get(ModuleRunner.Wrap(alice), "Gold") == goldBefore - 500 - 4000, "hatch x8 costs 4000 Gold")
task.wait(0.5)
result = invoke("HatchEgg", alice, "GoldenEgg", 3)
check(result.Ok == true and #result.Results == 3, "hatch x3")
local petCount = #invoke("GetData", alice).Pets
check(petCount == 12, "12 pets in inventory (" .. petCount .. ")")
for _, args in { { "GoldenEgg", 2 }, { "GoldenEgg", 0 / 0 }, { "GoldenEgg", "8" }, { "Nope", 1 }, { nil, 1 }, { "GoldenEgg", -8 } } do
	task.wait(0.3)
	local response = invoke("HatchEgg", alice, args[1], args[2])
	check(response.Ok == false and (response.Error == "InvalidCount" or response.Error == "InvalidEgg"), "rejects hatch(" .. tostring(args[1]) .. ", " .. tostring(args[2]) .. ")")
end
task.wait(0.3)
result = invoke("HatchEgg", alice, "TurquoiseEgg", 1)
check(result.Ok == false and (result.Error == "TooFar" or result.Error == "NotEnough"), "other egg's stand is too far / not affordable")

print("== Auto Delete ==")
local setting = invoke("UpdateSetting", alice, "AutoDelete", true, "Common")
check(setting.Ok == true and setting.Settings.AutoDelete.Common == true, "enable Auto Delete for Common")
setting = invoke("UpdateSetting", alice, "AutoDelete", true, "Secret")
check(setting.Ok == false and setting.Error == "CannotAutoDelete", "Secret cannot be auto-deleted")
setting = invoke("UpdateSetting", alice, "Gold", true)
check(setting.Ok == false, "unknown setting rejected")
setting = invoke("UpdateSetting", alice, "SkipAnimation", "yes")
check(setting.Ok == false, "non-boolean setting rejected")
local deletedCommons, keptCommons = 0, 0
for _ = 1, 4 do
	task.wait(0.5)
	local response = invoke("HatchEgg", alice, "GoldenEgg", 8)
	if response.Ok then
		for _, roll in response.Results do
			if PetConfig.Pets[roll.PetId].Rarity == "Common" then
				if roll.Deleted and roll.Uid == nil then
					deletedCommons += 1
				else
					keptCommons += 1
				end
			end
		end
	end
end
check(deletedCommons > 0 and keptCommons == 0, "Common pets auto-deleted (" .. deletedCommons .. ")")
invoke("UpdateSetting", alice, "AutoDelete", false, "Common")

print("== Pełny ekwipunek ==")
local inventoryCount = #invoke("GetData", alice).Pets
local originalMax = PetConfig.MaxInventory
PetConfig.MaxInventory = inventoryCount + 2
task.wait(0.5)
local goldBeforeFull = CurrencyService:Get(ModuleRunner.Wrap(alice), "Gold")
result = invoke("HatchEgg", alice, "GoldenEgg", 3)
check(result.Ok == false and result.Error == "InventoryFull", "hatch blocked when inventory is full")
check(CurrencyService:Get(ModuleRunner.Wrap(alice), "Gold") == goldBeforeFull, "no coins taken when hatch fails")
PetConfig.MaxInventory = originalMax

print("== Pety ==")
local action = invoke("PetAction", alice, "EquipBest")
check(action.Ok == true, "Equip Best")
local equipped = serde.decode("json", alice:GetAttribute("EquippedPets"))
check(#equipped == PetConfig.MaxEquipped, "EquippedPets attribute replicated (" .. #equipped .. ")")
local pets = invoke("GetData", alice).Pets
local equippedMultiplier = MultiplierService:GetSnapshot(ModuleRunner.Wrap(alice)).Pets
check(equippedMultiplier > 1, "pet multiplier applied (x" .. string.format("%.2f", equippedMultiplier) .. ")")
check(#messages(alice, "MultipliersChanged") > 0, "MultipliersChanged sent to client")
local unequipped
for _, pet in pets do
	if not pet.Equipped then
		unequipped = pet
		break
	end
end
task.wait(0.2)
action = invoke("PetAction", alice, "Equip", unequipped.Uid)
check(action.Ok == false and action.Error == "EquipLimit", "cannot exceed equip limit")
task.wait(0.2)
check(invoke("PetAction", alice, "Lock", unequipped.Uid).Ok, "lock pet")
task.wait(0.2)
action = invoke("PetAction", alice, "Delete", unequipped.Uid)
check(action.Ok == false and action.Error == "PetLocked", "locked pet cannot be deleted")
task.wait(0.2)
check(invoke("PetAction", alice, "Unlock", unequipped.Uid).Ok, "unlock pet")
task.wait(0.2)
check(invoke("PetAction", alice, "Delete", unequipped.Uid).Ok, "delete pet")
task.wait(0.2)
action = invoke("PetAction", alice, "Delete", unequipped.Uid)
check(action.Ok == false and action.Error == "PetNotFound", "deleted pet is gone")
task.wait(0.2)
for _, bad in { { "Delete", "P99999" }, { "Delete", "hack" }, { "Delete", 5 }, { "Explode", nil }, { 42, "P1" } } do
	local response = invoke("PetAction", alice, bad[1], bad[2])
	check(response.Ok == false, "rejects PetAction(" .. tostring(bad[1]) .. ", " .. tostring(bad[2]) .. ")")
	task.wait(0.15)
end
task.wait(1)
local throttled = false
for _ = 1, 30 do
	local response = invoke("PetAction", alice, "UnequipAll")
	if response.Error == "TooFast" then
		throttled = true
	end
end
check(throttled, "PetAction spam is rate limited")
task.wait(1)
check(invoke("PetAction", alice, "EquipBest").Ok, "equip best again after cooldown")

print("== Zapis i ponowne wejście ==")
local beforeLeave = invoke("GetData", alice)
leave(alice)
task.wait(0.1)
local saved = storedData(1001)
check(saved and saved.SessionLock == nil, "session lock released on leave")
check(saved and saved.Currencies.Gold == beforeLeave.Currencies.Gold, "Gold saved")
local savedPetCount = 0
for _ in saved.Pets do
	savedPetCount += 1
end
check(savedPetCount == #beforeLeave.Pets, "pets saved (" .. savedPetCount .. ")")

local alice2 = join("Alice", 1001, standPosition + Vector3.new(0, 3, 6))
check(waitUntil(function()
	return DataService:IsLoaded(ModuleRunner.Wrap(alice2))
end), "profile reloads")
local reloaded = invoke("GetData", alice2)
check(reloaded.Currencies.Gold == beforeLeave.Currencies.Gold and #reloaded.Pets == #beforeLeave.Pets, "data identical after rejoin")
local equippedAfter = 0
for _, pet in reloaded.Pets do
	if pet.Equipped then
		equippedAfter += 1
	end
end
check(equippedAfter == PetConfig.MaxEquipped, "equipped pets restored")

print("== Blokada sesji (server hop) ==")
local key = GameConfig.Data.KeyPrefix .. "2002"
stores[storeName].Data[key] = serde.encode("json", {
	Version = 1,
	Currencies = { Gold = 777, Turquoise = 0, Rainbow = 0 },
	Pets = {},
	NextPetUid = 1,
	SessionLock = { Id = "server-B", Time = os.time() },
})
local bob = join("Bob", 2002, Vector3.new(0, 3, 0))
check(waitUntil(function()
	return kicked[bob] ~= nil
end, 5), "player kicked while another server holds the session")
check(not DataService:IsLoaded(ModuleRunner.Wrap(bob)), "locked profile not loaded")
check(serde.decode("json", stores[storeName].Data[key]).SessionLock.Id == "server-B", "foreign lock untouched")

stores[storeName].Data[key] = serde.encode("json", {
	Version = 1,
	Currencies = { Gold = 777, Turquoise = 0, Rainbow = 0 },
	Pets = {},
	NextPetUid = 1,
	SessionLock = { Id = "server-B", Time = os.time() - 100000 },
})
local bob2 = join("Bob", 2002, Vector3.new(0, 3, 0))
check(waitUntil(function()
	return DataService:IsLoaded(ModuleRunner.Wrap(bob2))
end, 5), "stale lock from a crashed server is taken over")
check(invoke("GetData", bob2).Currencies.Gold == 777, "data from the crashed server preserved")

print("== Awaria DataStore ==")
stores[storeName].Failures = 100
local carol = join("Carol", 3003, Vector3.new(0, 3, 0))
check(waitUntil(function()
	return DataService:IsLoaded(ModuleRunner.Wrap(carol))
end, 5), "temporary profile when DataStore is down")
check(invoke("GetData", carol).CanSave == false, "client told that data won't be saved")
stores[storeName].Failures = 0
local writesBefore = stores[storeName].Writes
leave(carol)
task.wait(0.1)
check(stores[storeName].Writes == writesBefore and storedData(3003) == nil, "temporary profile is never written")

print("== Tryb testowy Studio ==")
isStudio = true
local dave = join("Dave", 4004, Vector3.new(0, 3, 0))
waitUntil(function()
	return DataService:IsLoaded(ModuleRunner.Wrap(dave))
end)
check(invoke("GetData", dave).Currencies.Rainbow == GameConfig.Debug.StudioStartingCurrency.Rainbow, "Studio test currency applied only in Studio")
isStudio = false

print("== Zamknięcie serwera ==")
CurrencyService:Add(ModuleRunner.Wrap(bob2), "Gold", 1000, "Test")
for _, callback in bindToClose do
	callback()
end
local bobSaved = storedData(2002)
check(bobSaved and bobSaved.Currencies.Gold == 1777 and bobSaved.SessionLock == nil, "BindToClose saves and releases every profile")
check(EggConfig.Eggs.GoldenEgg.Price == 500, "config untouched")

print(string.format("\n%d passed, %d failed", passed, failed))
process.exit(if failed > 0 then 1 else 0)
