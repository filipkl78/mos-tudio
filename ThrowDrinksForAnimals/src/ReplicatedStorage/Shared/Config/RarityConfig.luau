--!nonstrict
-- RarityConfig: the 10 rarity tiers shared by drinks, animals and pets.
--   Weight        base spawn weight of an animal of this rarity inside a zone pool
--   LuckPower     how strongly Luck multiplies this rarity's weight (weight * luck^LuckPower)
--   GemsOnCatch   gems granted the first time AND every time an animal of this rarity is caught
--   Announce      "None" | "Server" | "Global"  (global uses MessagingService)
--   Cinematic     catch presentation: 0 = small card, 1 = flash, 2 = full cinematic

local RarityConfig = {}

RarityConfig.Order = {
	"Common", "Uncommon", "Rare", "Epic", "Legendary",
	"Mythical", "Divine", "Secret", "Cosmic", "Infinity",
}

RarityConfig.Rarities = {
	Common = {
		Color = Color3.fromRGB(196, 204, 214), Accent = Color3.fromRGB(140, 150, 165),
		Weight = 1000, LuckPower = 0, GemsOnCatch = 0, Announce = "None", Cinematic = 0, Glow = false,
	},
	Uncommon = {
		Color = Color3.fromRGB(92, 222, 102), Accent = Color3.fromRGB(40, 160, 60),
		Weight = 420, LuckPower = 0.35, GemsOnCatch = 0, Announce = "None", Cinematic = 0, Glow = false,
	},
	Rare = {
		Color = Color3.fromRGB(64, 156, 255), Accent = Color3.fromRGB(30, 90, 220),
		Weight = 140, LuckPower = 0.6, GemsOnCatch = 1, Announce = "None", Cinematic = 0, Glow = false,
	},
	Epic = {
		Color = Color3.fromRGB(176, 86, 255), Accent = Color3.fromRGB(110, 40, 200),
		Weight = 38, LuckPower = 0.8, GemsOnCatch = 2, Announce = "None", Cinematic = 0, Glow = true,
	},
	Legendary = {
		Color = Color3.fromRGB(255, 192, 40), Accent = Color3.fromRGB(230, 120, 20),
		Weight = 8, LuckPower = 1, GemsOnCatch = 6, Announce = "Server", Cinematic = 1, Glow = true,
	},
	Mythical = {
		Color = Color3.fromRGB(255, 64, 118), Accent = Color3.fromRGB(190, 20, 70),
		Weight = 1.6, LuckPower = 1.1, GemsOnCatch = 18, Announce = "Server", Cinematic = 1, Glow = true,
	},
	Divine = {
		Color = Color3.fromRGB(255, 246, 180), Accent = Color3.fromRGB(255, 205, 90),
		Weight = 0.28, LuckPower = 1.2, GemsOnCatch = 45, Announce = "Server", Cinematic = 2, Glow = true,
	},
	Secret = {
		Color = Color3.fromRGB(40, 36, 52), Accent = Color3.fromRGB(255, 50, 80),
		Weight = 0.03, LuckPower = 1.25, GemsOnCatch = 150, Announce = "Global", Cinematic = 2, Glow = true,
	},
	Cosmic = {
		Color = Color3.fromRGB(70, 210, 255), Accent = Color3.fromRGB(150, 70, 255),
		Weight = 0.012, LuckPower = 1.3, GemsOnCatch = 320, Announce = "Global", Cinematic = 2, Glow = true,
	},
	Infinity = {
		Color = Color3.fromRGB(255, 255, 255), Accent = Color3.fromRGB(255, 120, 230),
		Weight = 0.0015, LuckPower = 1.35, GemsOnCatch = 1000, Announce = "Global", Cinematic = 2, Glow = true,
		Rainbow = true,
	},
}

RarityConfig.IndexOf = {}
for i, name in ipairs(RarityConfig.Order) do
	RarityConfig.IndexOf[name] = i
	RarityConfig.Rarities[name].Name = name
	RarityConfig.Rarities[name].Index = i
end

function RarityConfig.Get(name: string)
	return RarityConfig.Rarities[name] or RarityConfig.Rarities.Common
end

function RarityConfig.Index(name: string): number
	return RarityConfig.IndexOf[name] or 1
end

function RarityConfig.Color(name: string): Color3
	return RarityConfig.Get(name).Color
end

-- Rainbow helper for Infinity rarity (time-animated colour)
function RarityConfig.RainbowColor(t: number, offset): Color3
	return Color3.fromHSV(((t * 0.25) + (offset or 0)) % 1, 0.75, 1)
end

return RarityConfig
