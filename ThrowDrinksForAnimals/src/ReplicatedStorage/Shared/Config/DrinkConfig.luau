--!nonstrict
-- DrinkConfig: every drink in the game.
--
-- Stat keys (per drink, relative numbers that are scaled by the world tables below):
--   P   Throw Power Multiplier (multiplies Throw Power; also drives boss damage)
--   D   Distance Multiplier (relative to the world's base; final = D * WORLD_DISTANCE[world])
--   R   Attraction Radius in studs (bigger radius -> more animals attracted per throw)
--   L   Animal Luck multiplier (rare animal weights * luck^LuckPower)
--   RB  Rarity Bonus: chance that an attracted animal arrives as a Silver variant (1/8 of it for Golden)
--   V   Value: cash per throw (relative, final = V * world IncomeScale * zone value mult)
--   PriceFrac  price as a fraction of the cash needed to unlock the NEXT world
--
-- Source: "Shop" (cash, world shop), "Secret" (secret chest), "Event" (event tokens),
--         "Quest", "Achievement", "Code", "Rebirth".  Non-shop drinks survive rebirth.
-- Scaling drinks (event/quest/...) scale with the player's highest unlocked world.

local WorldConfig = require(script.Parent.WorldConfig)

local DrinkConfig = {}

-- base distance multiplier per world (best drinks of a world reach ~2x this)
DrinkConfig.WorldDistance = { 1, 2.2, 4.6, 9.5, 20, 42, 88, 185, 390, 820 }

DrinkConfig.MaxLevel = 10
DrinkConfig.LevelStatBonus = 0.08 -- +8% power & distance per drink level
DrinkConfig.LevelLuckBonus = 0.04

-- throw animation per drink kind (the "category" of the drink)
DrinkConfig.KindAnimation = {
	Bottle = "Overhand", MilkBottle = "Overhand", Carton = "Overhand",
	Can = "Sidearm", Cup = "Sidearm", BubbleTea = "Sidearm", Mug = "Sidearm",
	Glass = "Lob", Coconut = "Lob", Chalice = "Lob",
	Potion = "Spin", Flask = "Spin", Orb = "Slam",
}

DrinkConfig.KindSound = {
	Bottle = "Plastic", MilkBottle = "Glass", Carton = "Plastic", Can = "Can", Cup = "Plastic",
	BubbleTea = "Plastic", Mug = "Glass", Glass = "Glass", Coconut = "Wood", Chalice = "Magic",
	Potion = "Magic", Flask = "Magic", Orb = "Cosmic",
}

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

DrinkConfig.Drinks = {}
DrinkConfig.Order = {}

local function add(def)
	assert(DrinkConfig.Drinks[def.Id] == nil, "duplicate drink " .. def.Id)
	def.Source = def.Source or "Shop"
	def.Kind = def.Kind or "Bottle"
	def.Anim = def.Anim or DrinkConfig.KindAnimation[def.Kind] or "Overhand"
	def.Sound = def.Sound or DrinkConfig.KindSound[def.Kind] or "Plastic"
	def.Fx = def.Fx or "Drops"
	def.Body = def.Body or c(235, 245, 255)
	def.Cap = def.Cap or c(255, 255, 255)
	def.Label = def.Label or def.Liquid
	def.Description = def.Description or ""
	DrinkConfig.Drinks[def.Id] = def
	table.insert(DrinkConfig.Order, def.Id)
	return def
end

------------------------------------------------------------------------------------------
-- WORLD 1 : GREEN PARADISE
------------------------------------------------------------------------------------------
add { Id = "WaterBottle", Name = "Water Bottle", Rarity = "Common", World = 1, PriceFrac = 0,
	P = 1.00, D = 1.00, R = 12, L = 1.00, RB = 0.00, V = 2,
	Kind = "Bottle", Liquid = c(140, 210, 255), Body = c(200, 235, 255), Cap = c(40, 120, 255), Fx = "Drops",
	Description = "Crystal clear. Every legend starts with a sip of water." }
add { Id = "AppleJuice", Name = "Apple Juice", Rarity = "Common", World = 1, PriceFrac = 0.012,
	P = 1.04, D = 1.15, R = 12, L = 1.05, RB = 0.00, V = 3,
	Kind = "Carton", Liquid = c(240, 190, 60), Body = c(120, 200, 80), Cap = c(230, 40, 40), Fx = "Drops",
	Description = "Fresh pressed apples. Rabbits go crazy for it." }
add { Id = "OrangeJuice", Name = "Orange Juice", Rarity = "Uncommon", World = 1, PriceFrac = 0.04,
	P = 1.07, D = 1.32, R = 14, L = 1.08, RB = 0.01, V = 4,
	Kind = "Carton", Liquid = c(255, 150, 30), Body = c(255, 170, 40), Cap = c(60, 170, 60), Fx = "Drops",
	Description = "Packed with vitamin C and a little extra throwing zest." }
add { Id = "Lemonade", Name = "Lemonade", Rarity = "Uncommon", World = 1, PriceFrac = 0.11,
	P = 1.10, D = 1.45, R = 22, L = 1.12, RB = 0.01, V = 5,
	Kind = "Glass", Liquid = c(255, 240, 120), Body = c(230, 250, 255), Cap = c(255, 230, 60), Fx = "Bubbles",
	Description = "Sweet and sour. Its scent attracts animals from far away." }
add { Id = "Milk", Name = "Milk", Rarity = "Rare", World = 1, PriceFrac = 0.3,
	P = 1.12, D = 1.55, R = 16, L = 1.45, RB = 0.03, V = 6,
	Kind = "MilkBottle", Liquid = c(250, 250, 250), Body = c(240, 248, 255), Cap = c(60, 140, 255), Fx = "Sparkle",
	Description = "Fresh farm milk. Rare animals simply cannot resist it." }
add { Id = "StrawberryJuice", Name = "Strawberry Juice", Rarity = "Rare", World = 1, PriceFrac = 0.65,
	P = 1.18, D = 1.95, R = 18, L = 1.2, RB = 0.02, V = 8,
	Kind = "Bottle", Liquid = c(255, 70, 110), Body = c(255, 200, 215), Cap = c(80, 190, 80), Fx = "Sparkle",
	Description = "The strongest drink of the meadows. Throws really far!" }

------------------------------------------------------------------------------------------
-- WORLD 2 : TROPICAL ISLAND
------------------------------------------------------------------------------------------
add { Id = "CoconutWater", Name = "Coconut Water", Rarity = "Uncommon", World = 2, PriceFrac = 0.004,
	P = 1.0, D = 1.0, R = 14, L = 1.1, RB = 0.01, V = 2,
	Kind = "Coconut", Liquid = c(250, 250, 240), Body = c(130, 90, 50), Cap = c(80, 200, 90), Fx = "Drops",
	Description = "Straight from the palm tree." }
add { Id = "LemonSoda", Name = "Lemon Soda", Rarity = "Uncommon", World = 2, PriceFrac = 0.015,
	P = 1.04, D = 1.16, R = 14, L = 1.1, RB = 0.01, V = 3,
	Kind = "Can", Liquid = c(240, 255, 120), Body = c(250, 240, 80), Cap = c(200, 200, 200), Fx = "Bubbles",
	Description = "Fizzy, zesty and loud when it lands." }
add { Id = "PineapplePunch", Name = "Pineapple Punch", Rarity = "Rare", World = 2, PriceFrac = 0.05,
	P = 1.08, D = 1.3, R = 22, L = 1.15, RB = 0.02, V = 4,
	Kind = "Cup", Liquid = c(255, 210, 60), Body = c(255, 230, 120), Cap = c(255, 120, 60), Fx = "Drops",
	Description = "A wide splash that attracts whole groups of animals." }
add { Id = "IcedTea", Name = "Iced Tea", Rarity = "Rare", World = 2, PriceFrac = 0.14,
	P = 1.1, D = 1.45, R = 16, L = 1.25, RB = 0.03, V = 5,
	Kind = "Glass", Liquid = c(190, 110, 40), Body = c(230, 250, 255), Cap = c(255, 250, 220), Fx = "Frost",
	Description = "Chilled with ice cubes. Refreshing in the tropical heat." }
add { Id = "TropicalJuice", Name = "Tropical Juice", Rarity = "Epic", World = 2, PriceFrac = 0.35,
	P = 1.14, D = 1.62, R = 18, L = 1.3, RB = 0.03, V = 6,
	Kind = "Bottle", Liquid = c(255, 120, 70), Body = c(255, 200, 150), Cap = c(40, 200, 160), Fx = "Sparkle",
	Description = "Mango, passion fruit and guava. Pure island energy." }
add { Id = "MangoSmoothie", Name = "Mango Smoothie", Rarity = "Epic", World = 2, PriceFrac = 0.75,
	P = 1.2, D = 1.92, R = 18, L = 1.25, RB = 0.03, V = 8,
	Kind = "Cup", Liquid = c(255, 180, 40), Body = c(255, 240, 200), Cap = c(255, 90, 120), Fx = "Sparkle",
	Description = "Thick, sweet and incredibly aerodynamic." }

------------------------------------------------------------------------------------------
-- WORLD 3 : WILD JUNGLE
------------------------------------------------------------------------------------------
add { Id = "Cola", Name = "Cola", Rarity = "Rare", World = 3, PriceFrac = 0.004,
	P = 1.0, D = 1.0, R = 14, L = 1.1, RB = 0.01, V = 2,
	Kind = "Bottle", Liquid = c(70, 30, 20), Body = c(110, 60, 40), Cap = c(230, 30, 40), Fx = "Bubbles",
	Description = "The classic fizzy drink. Jungle frogs love the bubbles." }
add { Id = "GrapeSoda", Name = "Grape Soda", Rarity = "Rare", World = 3, PriceFrac = 0.015,
	P = 1.04, D = 1.16, R = 14, L = 1.15, RB = 0.02, V = 3,
	Kind = "Can", Liquid = c(130, 50, 180), Body = c(150, 70, 200), Cap = c(210, 210, 220), Fx = "Bubbles",
	Description = "Purple and proud." }
add { Id = "BubbleTea", Name = "Bubble Tea", Rarity = "Epic", World = 3, PriceFrac = 0.05,
	P = 1.07, D = 1.28, R = 24, L = 1.2, RB = 0.03, V = 4,
	Kind = "BubbleTea", Liquid = c(220, 180, 140), Body = c(240, 240, 250), Cap = c(255, 150, 190), Fx = "Bubbles",
	Description = "Chewy tapioca pearls scatter on landing and lure many animals." }
add { Id = "JungleBrew", Name = "Jungle Brew", Rarity = "Epic", World = 3, PriceFrac = 0.14,
	P = 1.1, D = 1.42, R = 18, L = 1.45, RB = 0.04, V = 5,
	Kind = "Mug", Liquid = c(80, 160, 60), Body = c(140, 100, 70), Cap = c(90, 200, 70), Fx = "Leaves",
	Description = "A secret herbal recipe from the ruins. Smells mysterious." }
add { Id = "EnergyDrink", Name = "Energy Drink", Rarity = "Legendary", World = 3, PriceFrac = 0.36,
	P = 1.2, D = 1.66, R = 16, L = 1.25, RB = 0.03, V = 6,
	Kind = "Can", Liquid = c(150, 255, 60), Body = c(30, 30, 40), Cap = c(150, 255, 60), Fx = "Electric",
	Description = "Maximum caffeine. Maximum distance." }
add { Id = "VineTonic", Name = "Vine Tonic", Rarity = "Legendary", World = 3, PriceFrac = 0.78,
	P = 1.24, D = 1.95, R = 20, L = 1.35, RB = 0.04, V = 8,
	Kind = "Potion", Liquid = c(60, 220, 120), Body = c(200, 255, 220), Cap = c(120, 80, 40), Fx = "Leaves",
	Description = "Brewed from the oldest vines of the jungle." }

------------------------------------------------------------------------------------------
-- WORLD 4 : FROZEN KINGDOM
------------------------------------------------------------------------------------------
add { Id = "FrostSoda", Name = "Frost Soda", Rarity = "Rare", World = 4, PriceFrac = 0.004,
	P = 1.0, D = 1.0, R = 14, L = 1.1, RB = 0.02, V = 2,
	Kind = "Can", Liquid = c(170, 230, 255), Body = c(120, 200, 255), Cap = c(240, 250, 255), Fx = "Frost",
	Description = "So cold it fogs the air as it flies." }
add { Id = "HotCocoa", Name = "Hot Cocoa", Rarity = "Epic", World = 4, PriceFrac = 0.015,
	P = 1.05, D = 1.15, R = 22, L = 1.15, RB = 0.02, V = 3,
	Kind = "Mug", Liquid = c(110, 60, 30), Body = c(220, 60, 60), Cap = c(255, 255, 255), Fx = "Steam",
	Description = "Warm and cozy. Freezing animals gather around it." }
add { Id = "GlacierWater", Name = "Glacier Water", Rarity = "Epic", World = 4, PriceFrac = 0.05,
	P = 1.08, D = 1.3, R = 14, L = 1.3, RB = 0.03, V = 4,
	Kind = "Bottle", Liquid = c(200, 245, 255), Body = c(220, 250, 255), Cap = c(80, 160, 255), Fx = "Frost",
	Description = "Melted from ten-thousand-year-old ice." }
add { Id = "BlizzardSlush", Name = "Blizzard Slush", Rarity = "Legendary", World = 4, PriceFrac = 0.14,
	P = 1.12, D = 1.48, R = 20, L = 1.25, RB = 0.03, V = 5,
	Kind = "Cup", Liquid = c(80, 180, 255), Body = c(230, 245, 255), Cap = c(255, 255, 255), Fx = "Frost",
	Description = "A swirling storm of slush." }
add { Id = "DiamondWater", Name = "Diamond Water", Rarity = "Legendary", World = 4, PriceFrac = 0.36,
	P = 1.16, D = 1.65, R = 14, L = 1.55, RB = 0.05, V = 6,
	Kind = "Bottle", Liquid = c(230, 250, 255), Body = c(200, 240, 255), Cap = c(120, 230, 255), Fx = "Sparkle",
	Description = "Infused with diamond dust. Glitters in flight." }
add { Id = "AuroraShake", Name = "Aurora Shake", Rarity = "Mythical", World = 4, PriceFrac = 0.8,
	P = 1.22, D = 1.97, R = 20, L = 1.35, RB = 0.04, V = 8,
	Kind = "Cup", Liquid = c(120, 255, 200), Body = c(200, 220, 255), Cap = c(200, 120, 255), Fx = "Aurora",
	Description = "Captures the northern lights in a cup." }

------------------------------------------------------------------------------------------
-- WORLD 5 : CANDY LAND
------------------------------------------------------------------------------------------
add { Id = "CottonCandyFizz", Name = "Cotton Candy Fizz", Rarity = "Epic", World = 5, PriceFrac = 0.004,
	P = 1.0, D = 1.0, R = 16, L = 1.15, RB = 0.02, V = 2,
	Kind = "Bottle", Liquid = c(255, 170, 220), Body = c(255, 220, 240), Cap = c(120, 210, 255), Fx = "Candy",
	Description = "Fluffy fizz in pink and blue." }
add { Id = "ChocolateMilk", Name = "Chocolate Milk", Rarity = "Epic", World = 5, PriceFrac = 0.015,
	P = 1.05, D = 1.16, R = 16, L = 1.3, RB = 0.03, V = 3,
	Kind = "MilkBottle", Liquid = c(120, 70, 40), Body = c(240, 230, 220), Cap = c(110, 60, 30), Fx = "Candy",
	Description = "Rich chocolate made from the chocolate river itself." }
add { Id = "BubblegumSoda", Name = "Bubblegum Soda", Rarity = "Legendary", World = 5, PriceFrac = 0.05,
	P = 1.08, D = 1.3, R = 26, L = 1.15, RB = 0.03, V = 4,
	Kind = "Can", Liquid = c(255, 120, 200), Body = c(255, 140, 210), Cap = c(255, 255, 255), Fx = "Bubbles",
	Description = "Pops into a giant sticky bubble that catches whole herds." }
add { Id = "RainbowJuice", Name = "Rainbow Juice", Rarity = "Legendary", World = 5, PriceFrac = 0.14,
	P = 1.12, D = 1.45, R = 18, L = 1.5, RB = 0.05, V = 5,
	Kind = "Bottle", Liquid = c(255, 90, 90), Body = c(255, 255, 255), Cap = c(255, 220, 60), Fx = "Rainbow",
	Description = "Seven flavours, seven colours, seven times the luck." }
add { Id = "CandyPotion", Name = "Candy Potion", Rarity = "Mythical", World = 5, PriceFrac = 0.36,
	P = 1.18, D = 1.66, R = 18, L = 1.3, RB = 0.04, V = 6,
	Kind = "Potion", Liquid = c(255, 80, 160), Body = c(255, 210, 240), Cap = c(255, 255, 255), Fx = "Candy",
	Description = "Bubbling with liquid sugar magic." }
add { Id = "SugarRush", Name = "Sugar Rush", Rarity = "Mythical", World = 5, PriceFrac = 0.8,
	P = 1.25, D = 1.98, R = 18, L = 1.3, RB = 0.04, V = 8,
	Kind = "Can", Liquid = c(255, 60, 120), Body = c(255, 230, 60), Cap = c(255, 60, 120), Fx = "Electric",
	Description = "So much sugar the can vibrates." }

------------------------------------------------------------------------------------------
-- WORLD 6 : DESERT EMPIRE
------------------------------------------------------------------------------------------
add { Id = "CactusCooler", Name = "Cactus Cooler", Rarity = "Legendary", World = 6, PriceFrac = 0.004,
	P = 1.0, D = 1.0, R = 16, L = 1.15, RB = 0.02, V = 2,
	Kind = "Bottle", Liquid = c(150, 230, 90), Body = c(90, 170, 80), Cap = c(255, 120, 160), Fx = "Drops",
	Description = "Squeezed from the prickliest cactus." }
add { Id = "OasisWater", Name = "Oasis Water", Rarity = "Legendary", World = 6, PriceFrac = 0.015,
	P = 1.04, D = 1.15, R = 24, L = 1.2, RB = 0.03, V = 3,
	Kind = "Glass", Liquid = c(80, 210, 230), Body = c(240, 255, 255), Cap = c(255, 220, 120), Fx = "Drops",
	Description = "The rarest thing in the desert: water. Everyone comes running." }
add { Id = "GoldenCola", Name = "Golden Cola", Rarity = "Mythical", World = 6, PriceFrac = 0.05,
	P = 1.1, D = 1.32, R = 16, L = 1.25, RB = 0.03, V = 6,
	Kind = "Bottle", Liquid = c(255, 200, 40), Body = c(255, 215, 90), Cap = c(255, 255, 255), Fx = "Gold",
	Description = "Cola brewed with liquid gold. Lands with a shower of coins." }
add { Id = "PharaohsPotion", Name = "Pharaoh's Potion", Rarity = "Mythical", World = 6, PriceFrac = 0.14,
	P = 1.12, D = 1.45, R = 18, L = 1.55, RB = 0.05, V = 5,
	Kind = "Potion", Liquid = c(60, 120, 255), Body = c(255, 220, 120), Cap = c(60, 120, 255), Fx = "Sand",
	Description = "The royal elixir of a forgotten empire." }
add { Id = "MirageTonic", Name = "Mirage Tonic", Rarity = "Mythical", World = 6, PriceFrac = 0.36,
	P = 1.18, D = 1.68, R = 20, L = 1.3, RB = 0.04, V = 6,
	Kind = "Flask", Liquid = c(255, 170, 90), Body = c(255, 240, 220), Cap = c(200, 120, 60), Fx = "Sand",
	Description = "Is it really there? The animals think so." }
add { Id = "SunElixir", Name = "Sun Elixir", Rarity = "Divine", World = 6, PriceFrac = 0.8,
	P = 1.25, D = 2.0, R = 18, L = 1.35, RB = 0.04, V = 8,
	Kind = "Chalice", Liquid = c(255, 230, 90), Body = c(255, 200, 60), Cap = c(255, 255, 200), Fx = "Holy",
	Description = "Holds the heat of the desert sun." }

------------------------------------------------------------------------------------------
-- WORLD 7 : VOLCANO WORLD
------------------------------------------------------------------------------------------
add { Id = "LavaLemonade", Name = "Lava Lemonade", Rarity = "Legendary", World = 7, PriceFrac = 0.004,
	P = 1.0, D = 1.0, R = 16, L = 1.15, RB = 0.02, V = 2,
	Kind = "Glass", Liquid = c(255, 120, 30), Body = c(255, 220, 200), Cap = c(255, 230, 60), Fx = "Fire",
	Description = "Spicy lemonade. Do not drink it, just throw it." }
add { Id = "MagmaSoda", Name = "Magma Soda", Rarity = "Mythical", World = 7, PriceFrac = 0.015,
	P = 1.05, D = 1.16, R = 16, L = 1.25, RB = 0.03, V = 3,
	Kind = "Can", Liquid = c(255, 80, 20), Body = c(60, 40, 40), Cap = c(255, 120, 40), Fx = "Fire",
	Description = "Bubbling magma in a can." }
add { Id = "EmberTea", Name = "Ember Tea", Rarity = "Mythical", World = 7, PriceFrac = 0.05,
	P = 1.08, D = 1.3, R = 24, L = 1.2, RB = 0.03, V = 4,
	Kind = "Mug", Liquid = c(200, 60, 20), Body = c(40, 30, 30), Cap = c(255, 150, 60), Fx = "Steam",
	Description = "Brewed over volcanic vents." }
add { Id = "DragonEnergy", Name = "Dragon Energy", Rarity = "Divine", World = 7, PriceFrac = 0.14,
	P = 1.15, D = 1.48, R = 16, L = 1.3, RB = 0.04, V = 5,
	Kind = "Can", Liquid = c(255, 40, 40), Body = c(30, 20, 20), Cap = c(255, 200, 40), Fx = "Fire",
	Description = "The roar of a dragon in every sip." }
add { Id = "InfernoPunch", Name = "Inferno Punch", Rarity = "Divine", World = 7, PriceFrac = 0.36,
	P = 1.18, D = 1.64, R = 20, L = 1.45, RB = 0.05, V = 6,
	Kind = "Cup", Liquid = c(255, 90, 30), Body = c(255, 200, 150), Cap = c(255, 40, 40), Fx = "Fire",
	Description = "Leaves a trail of flames across the sky." }
add { Id = "PhoenixTears", Name = "Phoenix Tears", Rarity = "Divine", World = 7, PriceFrac = 0.8,
	P = 1.26, D = 2.0, R = 18, L = 1.35, RB = 0.05, V = 8,
	Kind = "Potion", Liquid = c(255, 180, 60), Body = c(255, 240, 200), Cap = c(255, 80, 30), Fx = "Fire",
	Description = "A single tear of the eternal phoenix." }

------------------------------------------------------------------------------------------
-- WORLD 8 : CYBER CITY
------------------------------------------------------------------------------------------
add { Id = "NeonSoda", Name = "Neon Soda", Rarity = "Mythical", World = 8, PriceFrac = 0.004,
	P = 1.0, D = 1.0, R = 16, L = 1.15, RB = 0.02, V = 2,
	Kind = "Can", Liquid = c(0, 255, 230), Body = c(30, 30, 40), Cap = c(255, 0, 200), Fx = "Electric",
	Description = "Glows in the dark. Glows in the light too." }
add { Id = "CircuitCola", Name = "Circuit Cola", Rarity = "Mythical", World = 8, PriceFrac = 0.015,
	P = 1.05, D = 1.16, R = 16, L = 1.25, RB = 0.03, V = 3,
	Kind = "Bottle", Liquid = c(40, 255, 120), Body = c(40, 50, 60), Cap = c(0, 255, 120), Fx = "Electric",
	Description = "Electrolytes. Literally." }
add { Id = "ByteJuice", Name = "Byte Juice", Rarity = "Divine", World = 8, PriceFrac = 0.05,
	P = 1.08, D = 1.3, R = 26, L = 1.2, RB = 0.03, V = 4,
	Kind = "Carton", Liquid = c(80, 160, 255), Body = c(40, 60, 120), Cap = c(0, 255, 255), Fx = "Electric",
	Description = "Downloads animals straight to your collection." }
add { Id = "PlasmaDrink", Name = "Plasma Drink", Rarity = "Divine", World = 8, PriceFrac = 0.14,
	P = 1.14, D = 1.48, R = 16, L = 1.3, RB = 0.04, V = 5,
	Kind = "Flask", Liquid = c(200, 80, 255), Body = c(220, 220, 255), Cap = c(0, 230, 255), Fx = "Plasma",
	Description = "Contained plasma. Handle with care." }
add { Id = "OverclockEnergy", Name = "Overclock Energy", Rarity = "Divine", World = 8, PriceFrac = 0.36,
	P = 1.2, D = 1.66, R = 16, L = 1.45, RB = 0.05, V = 6,
	Kind = "Can", Liquid = c(255, 230, 0), Body = c(20, 20, 30), Cap = c(255, 230, 0), Fx = "Electric",
	Description = "Pushes your arm beyond its limits." }
add { Id = "QuantumShake", Name = "Quantum Shake", Rarity = "Cosmic", World = 8, PriceFrac = 0.8,
	P = 1.26, D = 2.0, R = 20, L = 1.4, RB = 0.05, V = 8,
	Kind = "Cup", Liquid = c(120, 255, 255), Body = c(40, 40, 80), Cap = c(255, 80, 255), Fx = "Plasma",
	Description = "Exists in two places at once until it lands." }

------------------------------------------------------------------------------------------
-- WORLD 9 : GALAXY WORLD
------------------------------------------------------------------------------------------
add { Id = "GalaxySoda", Name = "Galaxy Soda", Rarity = "Divine", World = 9, PriceFrac = 0.004,
	P = 1.0, D = 1.0, R = 16, L = 1.15, RB = 0.02, V = 2,
	Kind = "Bottle", Liquid = c(100, 60, 220), Body = c(40, 30, 80), Cap = c(255, 230, 120), Fx = "Stars",
	Description = "A whole galaxy swirls inside." }
add { Id = "StardustMilk", Name = "Stardust Milk", Rarity = "Divine", World = 9, PriceFrac = 0.015,
	P = 1.05, D = 1.16, R = 16, L = 1.3, RB = 0.03, V = 3,
	Kind = "MilkBottle", Liquid = c(240, 230, 255), Body = c(200, 190, 255), Cap = c(255, 220, 100), Fx = "Stars",
	Description = "Milk from the Milky Way." }
add { Id = "NebulaNectar", Name = "Nebula Nectar", Rarity = "Divine", World = 9, PriceFrac = 0.05,
	P = 1.08, D = 1.3, R = 26, L = 1.2, RB = 0.03, V = 4,
	Kind = "Glass", Liquid = c(255, 90, 200), Body = c(220, 200, 255), Cap = c(120, 200, 255), Fx = "Nebula",
	Description = "A cloud of cosmic sweetness." }
add { Id = "CosmicElixir", Name = "Cosmic Elixir", Rarity = "Cosmic", World = 9, PriceFrac = 0.14,
	P = 1.14, D = 1.48, R = 16, L = 1.45, RB = 0.05, V = 5,
	Kind = "Potion", Liquid = c(60, 200, 255), Body = c(180, 160, 255), Cap = c(255, 255, 255), Fx = "Stars",
	Description = "Distilled from the light of a thousand stars." }
add { Id = "SupernovaShot", Name = "Supernova Shot", Rarity = "Cosmic", World = 9, PriceFrac = 0.36,
	P = 1.22, D = 1.66, R = 16, L = 1.3, RB = 0.04, V = 6,
	Kind = "Flask", Liquid = c(255, 200, 80), Body = c(255, 240, 220), Cap = c(255, 80, 40), Fx = "Fire",
	Description = "Explodes like a dying star." }
add { Id = "UniversePotion", Name = "Universe Potion", Rarity = "Cosmic", World = 9, PriceFrac = 0.8,
	P = 1.27, D = 2.0, R = 20, L = 1.4, RB = 0.05, V = 8,
	Kind = "Orb", Liquid = c(80, 40, 200), Body = c(140, 120, 255), Cap = c(255, 240, 160), Fx = "Nebula",
	Description = "Contains an entire universe. Probably." }

------------------------------------------------------------------------------------------
-- WORLD 10 : DIVINE REALM
------------------------------------------------------------------------------------------
add { Id = "CelestialDrink", Name = "Celestial Drink", Rarity = "Cosmic", World = 10, PriceFrac = 0.004,
	P = 1.0, D = 1.0, R = 16, L = 1.15, RB = 0.02, V = 2,
	Kind = "Chalice", Liquid = c(220, 240, 255), Body = c(255, 220, 120), Cap = c(255, 255, 255), Fx = "Holy",
	Description = "Served at the gates of heaven." }
add { Id = "DivineNectar", Name = "Divine Nectar", Rarity = "Cosmic", World = 10, PriceFrac = 0.015,
	P = 1.05, D = 1.16, R = 18, L = 1.3, RB = 0.03, V = 3,
	Kind = "Glass", Liquid = c(255, 230, 140), Body = c(255, 250, 230), Cap = c(255, 210, 80), Fx = "Holy",
	Description = "The drink of the gods." }
add { Id = "AngelsAmbrosia", Name = "Angel's Ambrosia", Rarity = "Cosmic", World = 10, PriceFrac = 0.05,
	P = 1.08, D = 1.3, R = 28, L = 1.25, RB = 0.03, V = 4,
	Kind = "Chalice", Liquid = c(255, 250, 255), Body = c(255, 255, 255), Cap = c(255, 220, 120), Fx = "Feathers",
	Description = "Feathers fall wherever it lands." }
add { Id = "EternalElixir", Name = "Eternal Elixir", Rarity = "Infinity", World = 10, PriceFrac = 0.14,
	P = 1.15, D = 1.48, R = 16, L = 1.5, RB = 0.06, V = 5,
	Kind = "Potion", Liquid = c(255, 255, 255), Body = c(255, 230, 180), Cap = c(255, 200, 60), Fx = "Holy",
	Description = "Never empties. Never fades." }
add { Id = "InfinitySoda", Name = "Infinity Soda", Rarity = "Infinity", World = 10, PriceFrac = 0.36,
	P = 1.22, D = 1.66, R = 18, L = 1.35, RB = 0.05, V = 6,
	Kind = "Can", Liquid = c(255, 120, 230), Body = c(30, 20, 50), Cap = c(255, 255, 255), Fx = "Rainbow",
	Description = "A soda without an end." }
add { Id = "OmniverseElixir", Name = "Omniverse Elixir", Rarity = "Infinity", World = 10, PriceFrac = 0.8,
	P = 1.3, D = 2.05, R = 22, L = 1.5, RB = 0.06, V = 9,
	Kind = "Orb", Liquid = c(255, 255, 255), Body = c(180, 140, 255), Cap = c(255, 220, 100), Fx = "Rainbow",
	Description = "The final drink. Every universe at once." }

------------------------------------------------------------------------------------------
-- SECRET DRINKS (one hidden in every world's secret cave, kept forever)
------------------------------------------------------------------------------------------
local secrets = {
	{ "CloverDew", "Clover Dew", 1, "Bottle", c(120, 255, 140), "Stars" },
	{ "MermaidTears", "Mermaid Tears", 2, "Potion", c(80, 230, 255), "Bubbles" },
	{ "AncientSap", "Ancient Sap", 3, "Flask", c(230, 170, 40), "Leaves" },
	{ "FrozenTime", "Frozen Time", 4, "Orb", c(200, 240, 255), "Frost" },
	{ "SugarCrystalSoda", "Sugar Crystal Soda", 5, "Can", c(255, 160, 230), "Candy" },
	{ "SphinxRiddle", "Sphinx Riddle", 6, "Chalice", c(255, 210, 80), "Sand" },
	{ "CoreMagma", "Core Magma", 7, "Orb", c(255, 80, 10), "Fire" },
	{ "GlitchJuice", "Glitch.exe Juice", 8, "Carton", c(0, 255, 120), "Plasma" },
	{ "BlackHoleBrew", "Black Hole Brew", 9, "Orb", c(30, 10, 60), "Void" },
	{ "ThroneNectar", "Throne Nectar", 10, "Chalice", c(255, 240, 180), "Holy" },
}
for _, s in ipairs(secrets) do
	add { Id = s[1], Name = s[2], Rarity = "Secret", World = s[3], Source = "Secret", PriceFrac = 0,
		P = 1.12, D = 1.55, R = 22, L = 2.6, RB = 0.1, V = 7,
		Kind = s[4], Liquid = s[5], Body = c(40, 36, 52), Cap = c(255, 50, 80), Fx = s[6],
		Description = "A secret drink hidden somewhere in " .. WorldConfig.Worlds[s[3]].Name .. ". Huge luck bonus." }
end

------------------------------------------------------------------------------------------
-- EXCLUSIVE DRINKS (quests, achievements, rebirth, codes) - scale with your highest world
------------------------------------------------------------------------------------------
add { Id = "ChampionsCola", Name = "Champion's Cola", Rarity = "Legendary", World = 1, Source = "Quest", Scaling = true,
	P = 1.15, D = 1.75, R = 18, L = 1.3, RB = 0.04, V = 7,
	Kind = "Bottle", Liquid = c(255, 200, 40), Body = c(200, 30, 40), Cap = c(255, 215, 0), Fx = "Gold",
	Description = "Reward for mastering the throw. Scales with your best world." }
add { Id = "CollectorsSmoothie", Name = "Collector's Smoothie", Rarity = "Mythical", World = 1, Source = "Quest", Scaling = true,
	P = 1.1, D = 1.5, R = 30, L = 1.8, RB = 0.06, V = 6,
	Kind = "Cup", Liquid = c(180, 120, 255), Body = c(255, 240, 255), Cap = c(255, 200, 60), Fx = "Sparkle",
	Description = "For true animal collectors. Huge attraction radius." }
add { Id = "ProteinShake", Name = "Trainer's Protein Shake", Rarity = "Epic", World = 1, Source = "Quest", Scaling = true,
	P = 1.35, D = 1.6, R = 14, L = 1.2, RB = 0.03, V = 6,
	Kind = "Flask", Liquid = c(240, 220, 200), Body = c(60, 60, 70), Cap = c(255, 120, 40), Fx = "Drops",
	Description = "Pure gains. Massive throw power multiplier." }
add { Id = "RebornElixir", Name = "Reborn Elixir", Rarity = "Divine", World = 1, Source = "Rebirth", Scaling = true,
	P = 1.25, D = 1.85, R = 20, L = 1.6, RB = 0.06, V = 8,
	Kind = "Potion", Liquid = c(255, 120, 60), Body = c(255, 220, 160), Cap = c(255, 255, 255), Fx = "Fire",
	Description = "Rebirth milestone reward. Rises from the ashes with you." }
add { Id = "LegendsLemonade", Name = "Legend's Lemonade", Rarity = "Mythical", World = 1, Source = "Achievement", Scaling = true,
	P = 1.18, D = 1.8, R = 20, L = 1.5, RB = 0.05, V = 8,
	Kind = "Glass", Liquid = c(255, 250, 140), Body = c(255, 255, 255), Cap = c(255, 200, 40), Fx = "Gold",
	Description = "Only true legends earn this lemonade." }
add { Id = "StarterSoda", Name = "Starter Soda", Rarity = "Rare", World = 1, Source = "Code", Scaling = true,
	P = 1.06, D = 1.4, R = 18, L = 1.25, RB = 0.02, V = 5,
	Kind = "Can", Liquid = c(80, 200, 255), Body = c(255, 255, 255), Cap = c(80, 200, 255), Fx = "Bubbles",
	Description = "A gift for new throwers. Scales with your best world." }
add { Id = "BossSlayerBrew", Name = "Boss Slayer Brew", Rarity = "Mythical", World = 1, Source = "Quest", Scaling = true,
	P = 1.6, D = 1.5, R = 16, L = 1.3, RB = 0.04, V = 7,
	Kind = "Orb", Liquid = c(200, 30, 30), Body = c(30, 30, 30), Cap = c(255, 60, 60), Fx = "Fire",
	Description = "Deals massive damage to secret bosses." }

-- Event drinks are registered by EventConfig (it calls DrinkConfig.Register)
function DrinkConfig.Register(def)
	return add(def)
end

------------------------------------------------------------------------------------------
-- Derived values & helpers
------------------------------------------------------------------------------------------
function DrinkConfig.Get(id: string)
	return DrinkConfig.Drinks[id]
end

function DrinkConfig.GetPrice(def): number
	if def.Source ~= "Shop" then
		return 0
	end
	local world = WorldConfig.Worlds[def.World]
	local price = (def.PriceFrac or 0) * world.NextCash
	if price <= 0 then
		return 0
	end
	-- round to 2 significant digits for clean prices
	local mag = 10 ^ math.max(0, math.floor(math.log10(price)) - 1)
	return math.floor(price / mag + 0.5) * mag
end

function DrinkConfig.GetUpgradeCost(def, level: number): number
	local world = WorldConfig.Worlds[def.World]
	local base = math.max(DrinkConfig.GetPrice(def) * 0.25, world.NextCash * 0.004, 50)
	local cost = base * (1.65 ^ level)
	local mag = 10 ^ math.max(0, math.floor(math.log10(cost)) - 1)
	return math.floor(cost / mag + 0.5) * mag
end

-- Final stats of a drink for a given level. highestWorld is used by scaling drinks.
function DrinkConfig.GetStats(def, level, highestWorld)
	level = math.clamp(level or 0, 0, DrinkConfig.MaxLevel)
	local w = def.World
	if def.Scaling then
		w = math.clamp(highestWorld or 1, 1, WorldConfig.Count)
	end
	local world = WorldConfig.Worlds[w]
	local lvl = 1 + level * DrinkConfig.LevelStatBonus
	return {
		PowerMult = def.P * lvl,
		DistanceMult = def.D * DrinkConfig.WorldDistance[w] * lvl,
		Radius = def.R,
		Luck = def.L * (1 + level * DrinkConfig.LevelLuckBonus),
		RarityBonus = def.RB,
		Value = def.V * world.IncomeScale * (1 + level * 0.1),
		World = w,
	}
end

function DrinkConfig.GetByWorld(worldId: number)
	local list = {}
	for _, id in ipairs(DrinkConfig.Order) do
		local d = DrinkConfig.Drinks[id]
		if d.World == worldId and d.Source == "Shop" then
			table.insert(list, d)
		end
	end
	return list
end

-- Number of animals attracted by a radius (before upgrades)
function DrinkConfig.AttractCount(radius: number): number
	return 1 + math.floor(math.max(0, radius - 12) / 10)
end

return DrinkConfig
