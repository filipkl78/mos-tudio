--!nonstrict
-- CodesConfig (server only, never replicated): redeemable codes.
-- Each code can be redeemed once per player. Expires = unix time (nil = never).

return {
	RELEASE = { Rewards = { Gems = 100, Boost = { Type = "Cash", Minutes = 15 } } },
	THIRSTY = { Rewards = { Gems = 50, Drink = "StarterSoda" } },
	ANIMALS = { Rewards = { Gems = 75, Animal = "CodeKitty" } },
	LUCKY = { Rewards = { Boost = { Type = "Luck", Minutes = 30 } } },
	STRONG = { Rewards = { Boost = { Type = "Training", Minutes = 30 } } },
	REBORN = { Rewards = { RebirthTokens = 2 }, MinRebirths = 1 },
	TDFA2026 = { Rewards = { Gems = 250 }, Expires = 1830297600 }, -- 2028-01-01
}
