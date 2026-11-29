--!nonstrict
-- GameConfig: global flags, data versioning and default player settings.

local GameConfig = {
	GameName = "THROW DRINKS FOR ANIMALS",
	Version = "1.0.0",

	-- Persistent data ----------------------------------------------------------------
	DataVersion = 1, -- bump + add a migration in PlayerDataService when the schema changes
	DataStoreName = "TDFA_PlayerData_v1",
	SessionLockTimeout = 1800, -- seconds; a lock older than this is considered dead

	-- Studio: if API access is disabled the game automatically uses an in-memory store
	StudioSimulatePurchases = true,

	-- Leaderboards (OrderedDataStore names)
	Leaderboards = {
		{ Id = "Power", Name = "Highest Throw Power", Icon = "💪", Store = "TDFA_LB_Power_v1", Encode = "Log" },
		{ Id = "Rebirths", Name = "Most Rebirths", Icon = "♻️", Store = "TDFA_LB_Rebirths_v1", Encode = "Int" },
		{ Id = "Animals", Name = "Most Animals", Icon = "🐾", Store = "TDFA_LB_Animals_v1", Encode = "Int" },
		{ Id = "Cash", Name = "Highest Cash", Icon = "💰", Store = "TDFA_LB_Cash_v1", Encode = "Log" },
		{ Id = "Distance", Name = "Best Throw Distance", Icon = "📏", Store = "TDFA_LB_Distance_v1", Encode = "Log" },
		{ Id = "Worlds", Name = "Most Worlds Unlocked", Icon = "🌍", Store = "TDFA_LB_Worlds_v1", Encode = "Int" },
	},

	-- Admins (UserIds) may use the /tdfa chat commands for testing
	Admins = {},

	-- Force an event for testing, e.g. "Halloween" (nil = automatic schedule)
	ForceEvent = nil,

	-- Secret boss events
	BossIntervalMin = 15 * 60,
	BossIntervalMax = 25 * 60,
	BossDuration = 6 * 60,

	DefaultSettings = {
		Music = 0.5,
		SFX = 0.8,
		Ambient = 0.5,
		LowGraphics = false,
		ShowOthersThrows = true,
		FollowCamera = true,
		AutoEquipPets = true,
		AutoThrow = false,
		AutoTrain = false,
		ReplaceWorst = true,
		AutoSell = {}, -- [rarity] = true
		ShowTitles = true,
	},
}

return GameConfig
