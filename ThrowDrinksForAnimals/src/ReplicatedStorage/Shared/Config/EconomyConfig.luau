--!nonstrict
-- EconomyConfig: global gameplay / economy constants.

local EconomyConfig = {
	StartingCash = 0,
	StartingGems = 25,
	StartingPower = 10,
	StartingDrink = "WaterBottle",

	-- throwing ------------------------------------------------------------------------
	ThrowCooldown = 1.5, -- seconds between throws (before upgrades)
	MinThrowCooldown = 0.55,
	AutoThrowInterval = 2.4, -- auto throw always uses this interval (+cooldown)
	AutoThrowCharge = 0.8, -- auto throws use a fixed 80% meter and can't be perfect
	ChargeCycle = 1.3, -- seconds for the power meter to go 0 -> 1 -> 0
	ChargeMin = 0.55, -- distance factor at 0% meter (100% at full meter)
	ChargeTolerance = 0.2, -- how far the client meter value may differ from the server estimate
	MaxChargeHold = 8, -- holding longer than this releases automatically
	PerfectWindow = 0.07, -- meter >= 1 - window counts as PERFECT
	PerfectMult = 1.3,
	CritChance = 0.03,
	CritMult = 2,
	LuckyThrowChance = 0.04,
	LuckyThrowLuck = 3, -- luck multiplier on lucky throws
	ComboWindow = 5, -- seconds to keep a combo alive
	ComboStep = 0.04, -- +4% distance per combo stack
	ComboMax = 25,
	MaxFlightTime = 2.6,
	MinFlightTime = 0.9,

	-- animals ------------------------------------------------------------------------
	AnimalCapacityBase = 60,
	MaxAttract = 6,

	-- pets ---------------------------------------------------------------------------
	PetSlotsBase = 3,
	PetStorageBase = 50,
	PetMaxLevel = 25,

	-- earnings -----------------------------------------------------------------------
	IncomeTick = 1,
	OfflineEarningsBase = 0.1, -- fraction of income/s earned while offline
	OfflineMaxSeconds = 8 * 3600,
	OfflineMinSeconds = 120,

	-- training -----------------------------------------------------------------------
	RepInterval = 0.42,
	MinRepInterval = 0.16,
	StationUseRadius = 18,

	-- fusion -------------------------------------------------------------------------
	FusionCostSeconds = 20, -- cash cost = income/s of the result * FusionCostSeconds
	CosmicFusionGems = 50,

	-- misc ---------------------------------------------------------------------------
	AutoSaveInterval = 150,
	LeaderboardUpdateInterval = 180,
	MaxRewardCash = 1e300,
}

return EconomyConfig
