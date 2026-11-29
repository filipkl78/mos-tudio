--!nonstrict
-- PlayerDataService: loading, saving and replicating player data.
--  * DataStoreService with UpdateAsync + session locking (no duplication between servers)
--  * retries with exponential backoff and request-budget checks
--  * schema versioning + migrations + reconciliation of missing keys
--  * autosave (staggered), save on leave, BindToClose flush
--  * in-memory store automatically in Studio when API access is disabled
--  * batched client replication (only changed top-level keys, max 5x/second)

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Signal = require(Shared.Util.Signal)
local Net = require(Shared.Net)

local GameConfig = Content.Game
local Economy = Content.Economy

local PlayerDataService = {}
PlayerDataService.Loaded = Signal.new() -- (player, data)
PlayerDataService.Removing = Signal.new() -- (player, data)  fired before the final save
PlayerDataService.Changed = Signal.new() -- (player, key)

local S -- service registry
local profiles = {} -- [player] = profile
local store
local usingMock = false
local PRIVATE_KEYS = { Purchases = true, PurchaseLog = true, SessionLock = true }

------------------------------------------------------------------------------------------
-- Template & migrations
------------------------------------------------------------------------------------------
local function deepCopy(t)
	if type(t) ~= "table" then
		return t
	end
	local out = {}
	for k, v in pairs(t) do
		out[k] = deepCopy(v)
	end
	return out
end
PlayerDataService.DeepCopy = deepCopy

function PlayerDataService.Template()
	return {
		DataVersion = GameConfig.DataVersion,
		Cash = Economy.StartingCash,
		Gems = Economy.StartingGems,
		RebirthTokens = 0,
		WorldTokens = 0,
		EventTokens = {},
		ThrowPower = Economy.StartingPower,
		BestDistance = 0,
		Rebirths = 0,
		Drinks = { Owned = { [Economy.StartingDrink] = { Level = 0 } }, Equipped = Economy.StartingDrink },
		Animals = {},
		Favorites = {},
		Index = {},
		Pets = { Inventory = {}, Equipped = {}, NextId = 1 },
		Worlds = { Unlocked = { ["1"] = true }, Current = 1, Highest = 1, HighestEver = 1 },
		Upgrades = {},
		RebirthShop = {},
		StationLevels = {},
		WorldPerks = {},
		Quests = { Daily = { Key = "", List = {} }, Weekly = { Key = "", List = {} }, Chains = {}, Event = {} },
		Achievements = {},
		Stats = {
			TotalThrows = 0, TotalCaught = 0, TotalReps = 0, EggsHatched = 0, Fusions = 0, SecretsFound = 0,
			PerfectThrows = 0, CritThrows = 0, LegendaryCaught = 0, BossesDefeated = 0, PlayTime = 0,
			TotalCashEarned = 0, BestCombo = 0, PerfectStreak = 0,
		},
		Boosts = {},
		Settings = deepCopy(GameConfig.DefaultSettings),
		Cosmetics = {
			Titles = { Rookie = true }, Title = "Rookie",
			Trails = { None = true }, Trail = "None",
			ThrowStyles = { Auto = true, Overhand = true }, ThrowStyle = "Auto",
			LandingEffects = { Splash = true }, LandingEffect = "Splash",
		},
		Daily = { LastDay = 0, Streak = 0, BestStreak = 0 },
		Playtime = { Day = 0, Seconds = 0, Claimed = {} },
		Secrets = {},
		Codes = {},
		Collection = {},
		Showcase = {},
		Milestones = {},
		Purchases = {},
		PurchaseLog = {},
		Passes = {},
		LastOnline = 0,
		Created = os.time(),
		TutorialStep = 0,
	}
end

-- [version] = function(data) migrates FROM version-1 TO version
local MIGRATIONS = {
	-- [2] = function(data) data.NewField = data.OldField; data.OldField = nil end,
}

local function reconcile(data, template)
	for k, v in pairs(template) do
		if data[k] == nil then
			data[k] = deepCopy(v)
		elseif type(v) == "table" and type(data[k]) == "table" and next(v) ~= nil and #v == 0 then
			-- only reconcile dictionaries with known keys (not arrays / free maps)
			local isFreeMap = (k == "Owned" or k == "Inventory" or k == "Unlocked")
			if not isFreeMap then
				reconcile(data[k], v)
			end
		end
	end
end

local function migrate(data)
	local v = tonumber(data.DataVersion) or 1
	while v < GameConfig.DataVersion do
		v += 1
		local fn = MIGRATIONS[v]
		if fn then
			fn(data)
		end
	end
	data.DataVersion = GameConfig.DataVersion
	reconcile(data, PlayerDataService.Template())
	return data
end

-- removes NaN/inf and non-string-keyed holes so the data always serializes
local function sanitize(t, depth)
	depth = depth or 0
	if depth > 12 then
		return
	end
	for k, v in pairs(t) do
		local tv = type(v)
		if tv == "number" then
			if v ~= v or v == math.huge or v == -math.huge then
				t[k] = 0
			end
		elseif tv == "table" then
			sanitize(v, depth + 1)
		elseif tv ~= "string" and tv ~= "boolean" then
			t[k] = nil
		end
	end
end

------------------------------------------------------------------------------------------
-- Store (real or in-memory)
------------------------------------------------------------------------------------------
local MockStore = {}
MockStore.__index = MockStore
function MockStore.new()
	return setmetatable({ data = {} }, MockStore)
end
function MockStore:UpdateAsync(key, fn)
	local old = self.data[key] and HttpService:JSONDecode(self.data[key]) or nil
	local new = fn(old)
	if new ~= nil then
		self.data[key] = HttpService:JSONEncode(new)
	end
	return new
end

local function initStore()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(GameConfig.DataStoreName)
	end)
	if ok and result then
		store = result
		if RunService:IsStudio() then
			-- verify API access in Studio; fall back to memory if disabled
			local testOk = pcall(function()
				result:GetAsync("__studio_access_test")
			end)
			if not testOk then
				store = MockStore.new()
				usingMock = true
			end
		end
	else
		store = MockStore.new()
		usingMock = true
	end
	if usingMock then
		warn("[PlayerData] Using in-memory data store (Studio API access disabled or unavailable). Progress will not persist.")
	end
end

local function budgetOk(): boolean
	if usingMock then
		return true
	end
	local ok, budget = pcall(function()
		return DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.UpdateAsync)
	end)
	return not ok or budget > 2
end

local function keyFor(userId: number): string
	return "Player_" .. tostring(userId)
end

------------------------------------------------------------------------------------------
-- Load / Save
------------------------------------------------------------------------------------------
local function load(player: Player)
	local key = keyFor(player.UserId)
	local attempts = 0
	while player.Parent do
		attempts += 1
		local locked = false
		local loaded
		local ok, err = pcall(function()
			store:UpdateAsync(key, function(old)
				if old and old.SessionLock and old.SessionLock.JobId ~= game.JobId
					and os.time() - (old.SessionLock.Time or 0) < GameConfig.SessionLockTimeout then
					locked = true
					return nil
				end
				local data = old or PlayerDataService.Template()
				data.SessionLock = { JobId = game.JobId, Time = os.time() }
				loaded = data
				return data
			end)
		end)
		if ok and loaded then
			return loaded
		end
		if not ok then
			warn(("[PlayerData] load attempt %d failed for %s: %s"):format(attempts, player.Name, tostring(err)))
		end
		if attempts >= 6 then
			break
		end
		task.wait(locked and 5 or math.min(2 ^ attempts, 10))
	end
	return nil
end

local function save(player: Player, release: boolean): boolean
	local profile = profiles[player]
	if not profile or profile.Released then
		return false
	end
	local data = profile.Data
	data.LastOnline = os.time()
	sanitize(data)
	local key = keyFor(player.UserId)
	local success = false
	for attempt = 1, 4 do
		local ok, err = pcall(function()
			store:UpdateAsync(key, function(old)
				if old and old.SessionLock and old.SessionLock.JobId ~= game.JobId then
					-- another server owns this data: never overwrite it
					return nil
				end
				local out = deepCopy(data)
				out.SessionLock = (not release) and { JobId = game.JobId, Time = os.time() } or nil
				return out
			end)
		end)
		if ok then
			success = true
			break
		end
		warn(("[PlayerData] save attempt %d failed for %s: %s"):format(attempt, player.Name, tostring(err)))
		task.wait(attempt * 1.5)
	end
	profile.LastSave = os.clock()
	if release then
		profile.Released = true
	end
	return success
end
PlayerDataService.Save = save

------------------------------------------------------------------------------------------
-- Replication
------------------------------------------------------------------------------------------
local syncRemote

local function publicCopy(data)
	local out = {}
	for k, v in pairs(data) do
		if not PRIVATE_KEYS[k] then
			out[k] = v
		end
	end
	return out
end

function PlayerDataService.SyncFull(player: Player)
	local profile = profiles[player]
	if profile then
		syncRemote:FireClient(player, { Full = true, Data = publicCopy(profile.Data), ServerTime = os.time() })
		table.clear(profile.Dirty)
	end
end

-- mark a top-level key as changed: it will be replicated in the next flush
function PlayerDataService.MarkDirty(player: Player, key: string)
	local profile = profiles[player]
	if profile and not PRIVATE_KEYS[key] then
		profile.Dirty[key] = true
		PlayerDataService.Changed:Fire(player, key)
	end
end

local function flush()
	for player, profile in pairs(profiles) do
		if next(profile.Dirty) then
			local partial = {}
			for key in pairs(profile.Dirty) do
				partial[key] = profile.Data[key]
			end
			table.clear(profile.Dirty)
			syncRemote:FireClient(player, { Full = false, Data = partial, ServerTime = os.time() })
		end
	end
end

------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------
function PlayerDataService.Get(player: Player)
	local p = profiles[player]
	return p and not p.Released and p.Data or nil
end

function PlayerDataService.WaitFor(player: Player, timeout)
	local start = os.clock()
	while player.Parent and not PlayerDataService.Get(player) do
		if os.clock() - start > (timeout or 30) then
			return nil
		end
		task.wait(0.1)
	end
	return PlayerDataService.Get(player)
end

function PlayerDataService.IsUsingMock(): boolean
	return usingMock
end

function PlayerDataService.AllLoaded()
	local out = {}
	for player, profile in pairs(profiles) do
		if not profile.Released then
			out[player] = profile.Data
		end
	end
	return out
end

-- currency helpers -------------------------------------------------------------------
-- currency: "Cash" | "Gems" | "RebirthTokens" | "WorldTokens" | "Event:<id>"
local function currencyRef(data, currency: string)
	local eventId = string.match(currency, "^Event:(.+)$")
	if eventId then
		return data.EventTokens, eventId
	end
	return data, currency
end

function PlayerDataService.GetBalance(player: Player, currency: string): number
	local data = PlayerDataService.Get(player)
	if not data then
		return 0
	end
	local t, k = currencyRef(data, currency)
	return t[k] or 0
end

function PlayerDataService.Add(player: Player, currency: string, amount: number, source)
	local data = PlayerDataService.Get(player)
	if not data or type(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		return false
	end
	local t, k = currencyRef(data, currency)
	t[k] = math.min((t[k] or 0) + amount, Economy.MaxRewardCash)
	if currency == "Cash" then
		data.Stats.TotalCashEarned += amount
		PlayerDataService.MarkDirty(player, "Stats")
	end
	PlayerDataService.MarkDirty(player, currency:sub(1, 6) == "Event:" and "EventTokens" or currency)
	PlayerDataService.CurrencyAdded:Fire(player, currency, amount, source)
	return true
end

function PlayerDataService.CanAfford(player: Player, currency: string, amount: number): boolean
	return PlayerDataService.GetBalance(player, currency) >= amount
end

function PlayerDataService.Spend(player: Player, currency: string, amount: number): boolean
	local data = PlayerDataService.Get(player)
	if not data or type(amount) ~= "number" or amount ~= amount or amount < 0 then
		return false
	end
	local t, k = currencyRef(data, currency)
	if (t[k] or 0) < amount then
		return false
	end
	t[k] = (t[k] or 0) - amount
	PlayerDataService.MarkDirty(player, currency:sub(1, 6) == "Event:" and "EventTokens" or currency)
	return true
end

PlayerDataService.CurrencyAdded = Signal.new() -- (player, currency, amount, source)

------------------------------------------------------------------------------------------
-- Lifecycle
------------------------------------------------------------------------------------------
local function onPlayerAdded(player: Player)
	local data = load(player)
	if not player.Parent then
		return
	end
	if not data then
		player:Kick("We couldn't load your data (it may still be saving in another server). Please rejoin in a moment.")
		return
	end
	migrate(data)
	data.SessionLock = nil
	profiles[player] = { Data = data, Dirty = {}, LastSave = os.clock(), Released = false }
	player:SetAttribute("DataLoaded", true)
	PlayerDataService.Loaded:Fire(player, data)
	PlayerDataService.SyncFull(player)
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	PlayerDataService.Removing:Fire(player, profile.Data)
	save(player, true)
	profiles[player] = nil
end

function PlayerDataService.Init(registry)
	S = registry
	initStore()
end

function PlayerDataService.Start()
	syncRemote = Net.Get("DataSync")
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, p)
	end

	-- replication flush (5x per second, only changed keys)
	task.spawn(function()
		while true do
			task.wait(0.2)
			flush()
		end
	end)

	-- staggered autosave
	task.spawn(function()
		while true do
			task.wait(10)
			local now = os.clock()
			for player, profile in pairs(profiles) do
				if not profile.Released and now - profile.LastSave >= Economy.AutoSaveInterval and budgetOk() then
					task.spawn(save, player, false)
					task.wait(1)
				end
			end
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for player in pairs(profiles) do
			pending += 1
			task.spawn(function()
				local profile = profiles[player]
				if profile then
					PlayerDataService.Removing:Fire(player, profile.Data)
				end
				save(player, true)
				pending -= 1
			end)
		end
		local start = os.clock()
		while pending > 0 and os.clock() - start < 25 do
			task.wait(0.1)
		end
	end)
end

return PlayerDataService
