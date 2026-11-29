--!nonstrict
-- CosmeticConfig: titles, character trails, throw styles and landing effects.
-- Source tells the UI how a cosmetic is unlocked; "Gems" items are bought in the Shop.

local CosmeticConfig = {}

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

CosmeticConfig.Titles = {
	-- titles from achievements / quests / rebirth are granted by those systems by name
	Rookie = { Name = "Rookie", Color = c(200, 210, 220), Source = "Default" },
	VIP = { Name = "VIP", Color = c(255, 210, 60), Source = "GamePass" },
	["Drink Slinger"] = { Name = "Drink Slinger", Color = c(120, 220, 255), Source = "Gems", Price = 150 },
	["Animal Lover"] = { Name = "Animal Lover", Color = c(255, 140, 180), Source = "Gems", Price = 150 },
	["Big Spender"] = { Name = "Big Spender", Color = c(120, 255, 140), Source = "Gems", Price = 1000 },
}
-- titles granted by other systems (color picked from a palette)
local GRANTED = {
	"Reborn", "Phoenix", "Ascended", "Infinite Soul", "Throw Master", "Collector", "Titan", "Reincarnated",
	"Secret Keeper", "Mythbuster", "Arm of Legend", "Animal Whisperer", "Professor", "Muscle Machine",
	"Unstoppable", "Sky Breaker", "Eternal", "Traveler", "Egg Master", "Mad Scientist", "Explorer",
	"Perfectionist", "Legend Finder", "Boss Hunter", "No-Lifer", "Loyal", "Tycoon", "World Champion",
	"Pumpkin King", "Snow Angel", "Egg Hunter", "Beach Legend", "Astronaut", "Prism Master",
}
local palette = { c(255, 120, 80), c(255, 200, 60), c(120, 255, 160), c(100, 200, 255), c(200, 120, 255), c(255, 100, 200) }
for i, name in ipairs(GRANTED) do
	if not CosmeticConfig.Titles[name] then
		CosmeticConfig.Titles[name] = { Name = name, Color = palette[(i % #palette) + 1], Source = "Unlock" }
	end
end

CosmeticConfig.Trails = {
	None = { Name = "None", Colors = nil, Source = "Default", Order = 0 },
	Sparkle = { Name = "Sparkle Trail", Colors = { c(255, 255, 255), c(180, 220, 255) }, Source = "Gems", Price = 200, Order = 1 },
	Fire = { Name = "Fire Trail", Colors = { c(255, 220, 60), c(255, 60, 20) }, Source = "Gems", Price = 400, Order = 2 },
	Ocean = { Name = "Ocean Trail", Colors = { c(80, 230, 255), c(20, 80, 220) }, Source = "Gems", Price = 400, Order = 3 },
	Toxic = { Name = "Toxic Trail", Colors = { c(180, 255, 60), c(40, 160, 40) }, Source = "Gems", Price = 600, Order = 4 },
	Rainbow = { Name = "Rainbow Trail", Colors = { c(255, 60, 60), c(255, 220, 60), c(60, 255, 120), c(60, 160, 255), c(200, 80, 255) }, Source = "Gems", Price = 1500, Order = 5 },
	Galaxy = { Name = "Galaxy Trail", Colors = { c(120, 60, 255), c(255, 120, 230) }, Source = "Gems", Price = 2500, Order = 6 },
	PhoenixFlames = { Name = "Phoenix Flames", Colors = { c(255, 240, 120), c(255, 80, 20) }, Source = "Rebirth", Order = 7 },
	VIPGold = { Name = "VIP Gold", Colors = { c(255, 240, 150), c(255, 180, 30) }, Source = "GamePass", Order = 8 },
}

CosmeticConfig.ThrowStyles = {
	Auto = { Name = "Drink Default", Desc = "Each drink category uses its own animation.", Source = "Default", Order = 0 },
	Overhand = { Name = "Overhand", Desc = "Classic overhand throw.", Source = "Default", Order = 1 },
	Sidearm = { Name = "Sidearm", Desc = "A sneaky sidearm toss.", Source = "Gems", Price = 100, Order = 2 },
	Lob = { Name = "Lob", Desc = "A gentle, high lob.", Source = "Gems", Price = 100, Order = 3 },
	Spin = { Name = "Spin Throw", Desc = "Spin around before throwing.", Source = "Gems", Price = 300, Order = 4 },
	Slam = { Name = "Slam Dunk", Desc = "Jump and slam the drink forward.", Source = "Gems", Price = 600, Order = 5 },
}

CosmeticConfig.LandingEffects = {
	Splash = { Name = "Splash", Source = "Default", Colors = { c(120, 200, 255) }, Order = 0 },
	Stars = { Name = "Stars", Source = "Gems", Price = 200, Colors = { c(255, 240, 120) }, Order = 1 },
	Hearts = { Name = "Hearts", Source = "Gems", Price = 200, Colors = { c(255, 100, 150) }, Order = 2 },
	Confetti = { Name = "Confetti", Source = "Gems", Price = 400, Colors = { c(255, 80, 80), c(80, 200, 255), c(255, 230, 60) }, Order = 3 },
	Lightning = { Name = "Lightning", Source = "Gems", Price = 800, Colors = { c(180, 230, 255) }, Order = 4 },
	Fireworks = { Name = "Fireworks", Source = "Gems", Price = 1200, Colors = { c(255, 120, 60), c(120, 255, 200), c(200, 120, 255) }, Order = 5 },
	Supernova = { Name = "Supernova", Source = "Rebirth", Colors = { c(255, 240, 200), c(255, 120, 60) }, Order = 6 },
}

function CosmeticConfig.Get(category: string, id: string)
	local list = CosmeticConfig[category]
	return list and list[id]
end

return CosmeticConfig
