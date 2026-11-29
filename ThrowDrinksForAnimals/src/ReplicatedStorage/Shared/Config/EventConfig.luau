--!nonstrict
-- EventConfig: limited-time events. Each event has its own location (built from its
-- theme), event currency, drinks, exclusive animals, egg, shop, quests and a time window.
--
-- ADDING AN EVENT: append a new entry to EventConfig.Events (copy an existing one).
-- Drinks / animals / pets listed here are registered automatically; the event area,
-- shop, quests and Index tab are generated from this data. No other code changes needed.

local DrinkConfig = require(script.Parent.DrinkConfig)
local AnimalConfig = require(script.Parent.AnimalConfig)
local PetConfig = require(script.Parent.PetConfig)

local EventConfig = {}

EventConfig.ZoneCount = 4
EventConfig.HubHalf = 90
EventConfig.ZoneLength = 230
EventConfig.FieldWidth = 200
EventConfig.ZoneDistanceMultipliers = { 0, 1.2, 3.5, 8 }
EventConfig.WorldIdOffset = 100 -- event animals use World = 100 + event index

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

EventConfig.Events = {
	{
		Id = "Halloween", Name = "Halloween Event", Currency = "Candy Corn", CurrencyIcon = "🍬",
		Schedule = { StartMonth = 10, StartDay = 10, EndMonth = 11, EndDay = 10 },
		Palette = { Ground = c(70, 60, 80), Ground2 = c(60, 50, 70), Accent = c(255, 140, 30), Trunk = c(50, 40, 40), Leaves = c(255, 120, 30), Hub = c(60, 50, 70), HubTrim = c(255, 140, 30), Water = c(120, 255, 80) },
		Decor = { { Kind = "Pumpkin", Count = 50 }, { Kind = "DeadTree", Count = 40 }, { Kind = "Gravestone", Count = 40 }, { Kind = "Ghost", Count = 12 } },
		Lighting = { ClockTime = 21, Brightness = 1.2, Ambient = c(90, 70, 110), OutdoorAmbient = c(100, 80, 120), FogColor = c(60, 40, 80), FogEnd = 1500, AtmosphereDensity = 0.5, AtmosphereColor = c(140, 90, 180), AtmosphereDecay = c(60, 30, 80), Haze = 2.5, Glare = 0, Tint = c(255, 230, 220), Saturation = 0.1, Contrast = 0.15 },
		Music = { Tempo = 100, Root = -2, Scale = { 0, 1, 3, 6, 7, 10 }, Voice = "Pluck", Mood = "Spooky" },
		Drinks = {
			{ Id = "PumpkinSpiceSoda", Name = "Pumpkin Spice Soda", Rarity = "Legendary", Cost = 150, P = 1.15, D = 1.7, R = 20, L = 1.4, RB = 0.04, V = 7, Kind = "Can", Liquid = c(255, 140, 30), Body = c(40, 30, 40), Cap = c(255, 140, 30), Fx = "Fire" },
			{ Id = "WitchsBrew", Name = "Witch's Brew", Rarity = "Mythical", Cost = 600, P = 1.2, D = 1.9, R = 24, L = 1.8, RB = 0.06, V = 8, Kind = "Potion", Liquid = c(120, 255, 80), Body = c(80, 40, 120), Cap = c(40, 30, 40), Fx = "Void" },
		},
		Animals = {
			{ Id = "PumpkinCat", Name = "Pumpkin Cat", Rarity = "Common", Zone = 1, Trait = "Value", M = { T = "Quad", C1 = c(255, 140, 30), C2 = c(40, 30, 30), S = 0.8, Ears = "Pointy", Tail = "Long" } },
			{ Id = "BatPup", Name = "Bat Pup", Rarity = "Uncommon", Zone = 2, Trait = "Luck", M = { T = "Bird", C1 = c(60, 40, 70), C2 = c(255, 140, 30), S = 0.7, Ears = "Pointy", X = { "BatWings" } } },
			{ Id = "GhostFox", Name = "Ghost Fox", Rarity = "Epic", Zone = 3, Trait = "Crit", M = { T = "Quad", C1 = c(230, 240, 255), C2 = c(140, 255, 200), S = 0.9, Ears = "Pointy", Tail = "Fluffy", Mat = "Glass", X = { "GlowEyes", "Glow" } } },
			{ Id = "SkeletonDog", Name = "Skeleton Dog", Rarity = "Legendary", Zone = 4, Trait = "Power", M = { T = "Quad", C1 = c(240, 235, 220), C2 = c(30, 30, 30), S = 1.0, Ears = "Pointy", Tail = "Thin", Snout = 0.7, X = { "GlowEyes" } } },
			{ Id = "HeadlessHorse", Name = "Headless Horse", Rarity = "Mythical", Zone = 4, Trait = "Distance", M = { T = "Quad", C1 = c(30, 25, 35), C2 = c(255, 120, 30), S = 1.5, Ears = "Pointy", Tail = "Flame", Legs = 1.4, Neck = 0.9, X = { "Mane", "Glow", "Headless" } } },
			{ Id = "PumpkinKing", Name = "The Pumpkin King", Rarity = "Secret", Zone = 4, Trait = "Cash", M = { T = "Biped", C1 = c(255, 130, 20), C2 = c(40, 30, 40), S = 1.6, Ears = "None", Tail = "None", X = { "Crown", "Cape", "GlowEyes", "Glow" } } },
		},
		Egg = { Id = "SpookyEgg", Name = "Spooky Egg", Cost = 250, Colors = { c(255, 130, 30), c(60, 40, 70) }, Pets = {
			{ "JackOLantern", "Jack-o'-Lantern", "Rare", { Cash = 1.2 }, { T = "Blob", C1 = c(255, 130, 20), C2 = c(255, 230, 80), X = { "GlowEyes" } }, 60 },
			{ "WitchCat", "Witch Cat", "Epic", { Luck = 1.2 }, { T = "Quad", C1 = c(30, 25, 35), C2 = c(160, 80, 255), Ears = "Pointy", Tail = "Long", X = { "WitchHat" } }, 30 },
			{ "Phantom", "Phantom", "Legendary", { Training = 1.3 }, { T = "Blob", C1 = c(230, 240, 255), C2 = c(140, 255, 200), Mat = "Glass", X = { "GlowEyes", "Glow" } }, 9 },
			{ "ReaperDragon", "Reaper Dragon", "Mythical", { Cash = 1, Luck = 1 }, { T = "Dragon", C1 = c(30, 25, 35), C2 = c(120, 255, 80), X = { "Glow" } }, 1 },
		} },
		Shop = {
			{ Type = "Drink", Id = "PumpkinSpiceSoda" }, { Type = "Drink", Id = "WitchsBrew" },
			{ Type = "Boost", Boost = "Luck", Minutes = 15, Cost = 60 }, { Type = "Gems", Amount = 100, Cost = 120 },
			{ Type = "Title", Title = "Pumpkin King", Cost = 1000 },
		},
		Quests = {
			{ Name = "Trick or Throw", Desc = "Throw %s drinks at the event", Event = "EventThrow", Target = 150, Reward = { EventTokens = 80, Gems = 30 } },
			{ Name = "Spooky Friends", Desc = "Attract %s event animals", Event = "EventCatch", Target = 100, Reward = { EventTokens = 120, Gems = 40 } },
			{ Name = "Monster Mash", Desc = "Attract %s Legendary+ event animals", Event = "EventCatch", Target = 3, Filter = { MinRarity = "Legendary" }, Reward = { EventTokens = 300, Gems = 100 } },
		},
	},
	{
		Id = "Christmas", Name = "Christmas Event", Currency = "Snowflakes", CurrencyIcon = "❄️",
		Schedule = { StartMonth = 12, StartDay = 1, EndMonth = 1, EndDay = 7 },
		Palette = { Ground = c(245, 250, 255), Ground2 = c(230, 240, 250), Accent = c(230, 40, 50), Trunk = c(110, 80, 60), Leaves = c(40, 140, 70), Hub = c(255, 255, 255), HubTrim = c(230, 40, 50), Water = c(180, 230, 255) },
		Decor = { { Kind = "ChristmasTree", Count = 40 }, { Kind = "Present", Count = 60 }, { Kind = "Snowman", Count = 20 }, { Kind = "CandyCane", Count = 30 } },
		Lighting = { ClockTime = 18, Brightness = 1.8, Ambient = c(140, 140, 170), OutdoorAmbient = c(160, 160, 190), FogColor = c(200, 210, 240), FogEnd = 1800, AtmosphereDensity = 0.45, AtmosphereColor = c(220, 230, 255), AtmosphereDecay = c(140, 160, 220), Haze = 2, Glare = 0.3, Tint = c(255, 245, 245), Saturation = 0.15, Contrast = 0.05 },
		Music = { Tempo = 118, Root = 0, Scale = { 0, 2, 4, 5, 7, 9, 11 }, Voice = "Bell", Mood = "Festive" },
		Drinks = {
			{ Id = "CandyCaneCocoa", Name = "Candy Cane Cocoa", Rarity = "Legendary", Cost = 150, P = 1.15, D = 1.7, R = 22, L = 1.4, RB = 0.04, V = 7, Kind = "Mug", Liquid = c(110, 60, 30), Body = c(230, 40, 50), Cap = c(255, 255, 255), Fx = "Candy" },
			{ Id = "FrostyFizz", Name = "Frosty Fizz", Rarity = "Mythical", Cost = 600, P = 1.2, D = 1.9, R = 20, L = 1.8, RB = 0.06, V = 8, Kind = "Bottle", Liquid = c(180, 230, 255), Body = c(255, 255, 255), Cap = c(230, 40, 50), Fx = "Frost" },
		},
		Animals = {
			{ Id = "ElfPup", Name = "Elf Pup", Rarity = "Common", Zone = 1, Trait = "Value", M = { T = "Quad", C1 = c(60, 180, 80), C2 = c(230, 40, 50), S = 0.8, Ears = "Pointy", Tail = "Short", X = { "SantaHat" } } },
			{ Id = "SnowmanBird", Name = "Snow Robin", Rarity = "Uncommon", Zone = 2, Trait = "Luck", M = { T = "Bird", C1 = c(150, 100, 70), C2 = c(230, 60, 40), S = 0.7, Beak = c(255, 190, 60) } },
			{ Id = "GingerbreadFox", Name = "Gingerbread Fox", Rarity = "Epic", Zone = 3, Trait = "Cash", M = { T = "Quad", C1 = c(190, 120, 60), C2 = c(255, 255, 255), S = 0.9, Ears = "Pointy", Tail = "Fluffy", Snout = 0.7 } },
			{ Id = "RudolphReindeer", Name = "Red-Nosed Reindeer", Rarity = "Legendary", Zone = 4, Trait = "Distance", M = { T = "Quad", C1 = c(150, 100, 70), C2 = c(240, 220, 200), S = 1.2, Ears = "Small", Tail = "Puff", Legs = 1.3, Neck = 0.8, Snout = 0.5, Horns = "Antlers", X = { "RedNose" } } },
			{ Id = "PolarExpress", Name = "Aurora Polar Bear", Rarity = "Mythical", Zone = 4, Trait = "Power", M = { T = "Quad", C1 = c(250, 250, 255), C2 = c(120, 255, 200), S = 1.6, Ears = "Round", Tail = "Short", X = { "SantaHat", "Glow" } } },
			{ Id = "SantaClaws", Name = "Santa Claws", Rarity = "Secret", Zone = 4, Trait = "Gems", M = { T = "Biped", C1 = c(230, 40, 50), C2 = c(255, 255, 255), S = 1.5, Ears = "Round", Tail = "None", X = { "SantaHat", "Glow" } } },
		},
		Egg = { Id = "GiftEgg", Name = "Gift Egg", Cost = 250, Colors = { c(230, 40, 50), c(60, 180, 80) }, Pets = {
			{ "Snowflake", "Snowflake Sprite", "Rare", { Luck = 1.2 }, { T = "Blob", C1 = c(220, 240, 255), C2 = c(255, 255, 255), Mat = "Glass", X = { "Star" } }, 60 },
			{ "PresentPup", "Present Pup", "Epic", { Cash = 1.2 }, { T = "Quad", C1 = c(230, 40, 50), C2 = c(255, 220, 60), Ears = "Floppy", Tail = "Short" }, 30 },
			{ "NutcrackerBear", "Nutcracker Bear", "Legendary", { Training = 1.3 }, { T = "Biped", C1 = c(200, 30, 40), C2 = c(255, 210, 80), Ears = "Round" }, 9 },
			{ "NorthStarDragon", "North Star Dragon", "Mythical", { Cash = 1, Luck = 1 }, { T = "Dragon", C1 = c(240, 250, 255), C2 = c(255, 220, 80), Mat = "Glass", X = { "Glow" } }, 1 },
		} },
		Shop = {
			{ Type = "Drink", Id = "CandyCaneCocoa" }, { Type = "Drink", Id = "FrostyFizz" },
			{ Type = "Boost", Boost = "Cash", Minutes = 15, Cost = 60 }, { Type = "Gems", Amount = 100, Cost = 120 },
			{ Type = "Title", Title = "Snow Angel", Cost = 1000 },
		},
		Quests = {
			{ Name = "Snowball Fight", Desc = "Throw %s drinks at the event", Event = "EventThrow", Target = 150, Reward = { EventTokens = 80, Gems = 30 } },
			{ Name = "Holiday Helpers", Desc = "Attract %s event animals", Event = "EventCatch", Target = 100, Reward = { EventTokens = 120, Gems = 40 } },
			{ Name = "Christmas Miracle", Desc = "Attract %s Legendary+ event animals", Event = "EventCatch", Target = 3, Filter = { MinRarity = "Legendary" }, Reward = { EventTokens = 300, Gems = 100 } },
		},
	},
	{
		Id = "Easter", Name = "Easter Event", Currency = "Easter Eggs", CurrencyIcon = "🥚",
		Schedule = { StartMonth = 3, StartDay = 25, EndMonth = 4, EndDay = 25 },
		Palette = { Ground = c(170, 230, 150), Ground2 = c(160, 220, 140), Accent = c(255, 180, 220), Trunk = c(200, 160, 120), Leaves = c(255, 200, 230), Hub = c(255, 250, 230), HubTrim = c(180, 140, 255), Water = c(150, 220, 255) },
		Decor = { { Kind = "EasterEgg", Count = 80 }, { Kind = "Flowers", Count = 100 }, { Kind = "OakTree", Count = 30 }, { Kind = "Bush", Count = 40 } },
		Lighting = { ClockTime = 11, Brightness = 2.8, Ambient = c(150, 140, 150), OutdoorAmbient = c(180, 170, 180), FogColor = c(255, 240, 250), FogEnd = 2500, AtmosphereDensity = 0.3, AtmosphereColor = c(255, 235, 250), AtmosphereDecay = c(200, 170, 230), Haze = 1, Glare = 0.2, Tint = c(255, 250, 255), Saturation = 0.3, Contrast = 0 },
		Music = { Tempo = 124, Root = 5, Scale = { 0, 2, 4, 7, 9 }, Voice = "Marimba", Mood = "Spring" },
		Drinks = {
			{ Id = "CarrotJuice", Name = "Bunny Carrot Juice", Rarity = "Legendary", Cost = 150, P = 1.15, D = 1.7, R = 22, L = 1.4, RB = 0.04, V = 7, Kind = "Carton", Liquid = c(255, 140, 40), Body = c(255, 160, 60), Cap = c(80, 200, 80), Fx = "Leaves" },
			{ Id = "EggCreamSoda", Name = "Egg Cream Soda", Rarity = "Mythical", Cost = 600, P = 1.2, D = 1.9, R = 20, L = 1.8, RB = 0.06, V = 8, Kind = "Glass", Liquid = c(255, 230, 200), Body = c(255, 250, 255), Cap = c(255, 170, 220), Fx = "Candy" },
		},
		Animals = {
			{ Id = "EasterChick", Name = "Easter Chick", Rarity = "Common", Zone = 1, Trait = "Value", M = { T = "Bird", C1 = c(255, 230, 80), C2 = c(255, 250, 200), S = 0.6, Beak = c(255, 150, 40) } },
			{ Id = "PastelLamb", Name = "Pastel Lamb", Rarity = "Uncommon", Zone = 2, Trait = "Cash", M = { T = "Quad", C1 = c(255, 230, 245), C2 = c(200, 180, 255), S = 0.9, Ears = "Floppy", Tail = "Puff", Legs = 0.6, X = { "Wool" } } },
			{ Id = "BasketBunny", Name = "Basket Bunny", Rarity = "Epic", Zone = 3, Trait = "Luck", M = { T = "Quad", C1 = c(255, 255, 255), C2 = c(255, 180, 220), S = 0.85, Ears = "Long", Tail = "Puff", Legs = 0.6 } },
			{ Id = "GoldenHare", Name = "Golden Hare", Rarity = "Legendary", Zone = 4, Trait = "Distance", M = { T = "Quad", C1 = c(255, 210, 70), C2 = c(255, 245, 200), S = 1.0, Ears = "Long", Tail = "Puff", Legs = 0.8, Mat = "Foil", X = { "Glow" } } },
			{ Id = "FabergeDragon", Name = "Fabergé Dragon", Rarity = "Mythical", Zone = 4, Trait = "Gems", M = { T = "Dragon", C1 = c(120, 200, 255), C2 = c(255, 210, 80), S = 1.5, Mat = "Foil", X = { "Spots", "Glow" } } },
			{ Id = "EasterBunnyKing", Name = "Easter Bunny King", Rarity = "Secret", Zone = 4, Trait = "Luck", M = { T = "Biped", C1 = c(255, 250, 255), C2 = c(255, 180, 230), S = 1.4, Ears = "Long", Tail = "None", X = { "Crown", "Glow" } } },
		},
		Egg = { Id = "PastelEgg", Name = "Pastel Egg", Cost = 250, Colors = { c(255, 190, 230), c(180, 230, 255) }, Pets = {
			{ "ChocoBunny", "Chocolate Bunny", "Rare", { Cash = 1.2 }, { T = "Quad", C1 = c(120, 70, 40), C2 = c(200, 150, 100), Ears = "Long", Tail = "Puff" }, 60 },
			{ "SpringFawn", "Spring Fawn", "Epic", { Range = 1.2 }, { T = "Quad", C1 = c(230, 180, 140), C2 = c(255, 220, 240), Ears = "Small", Legs = 1.2, X = { "Spots" } }, 30 },
			{ "EggGolem", "Egg Golem", "Legendary", { Training = 1.3 }, { T = "Biped", C1 = c(180, 230, 255), C2 = c(255, 190, 230), Ears = "None", X = { "Spots" } }, 9 },
			{ "BloomDragon", "Bloom Dragon", "Mythical", { Cash = 1, Luck = 1 }, { T = "Dragon", C1 = c(255, 190, 230), C2 = c(170, 240, 160), X = { "Glow" } }, 1 },
		} },
		Shop = {
			{ Type = "Drink", Id = "CarrotJuice" }, { Type = "Drink", Id = "EggCreamSoda" },
			{ Type = "Boost", Boost = "Luck", Minutes = 15, Cost = 60 }, { Type = "Gems", Amount = 100, Cost = 120 },
			{ Type = "Title", Title = "Egg Hunter", Cost = 1000 },
		},
		Quests = {
			{ Name = "Egg Toss", Desc = "Throw %s drinks at the event", Event = "EventThrow", Target = 150, Reward = { EventTokens = 80, Gems = 30 } },
			{ Name = "Spring Friends", Desc = "Attract %s event animals", Event = "EventCatch", Target = 100, Reward = { EventTokens = 120, Gems = 40 } },
			{ Name = "Golden Hunt", Desc = "Attract %s Legendary+ event animals", Event = "EventCatch", Target = 3, Filter = { MinRarity = "Legendary" }, Reward = { EventTokens = 300, Gems = 100 } },
		},
	},
	{
		Id = "Summer", Name = "Summer Event", Currency = "Sea Shells", CurrencyIcon = "🐚",
		Schedule = { StartMonth = 6, StartDay = 20, EndMonth = 8, EndDay = 31 },
		Palette = { Ground = c(255, 230, 160), Ground2 = c(250, 220, 150), Accent = c(255, 90, 90), Trunk = c(160, 120, 70), Leaves = c(40, 190, 90), Hub = c(255, 245, 220), HubTrim = c(40, 200, 230), Water = c(40, 200, 240) },
		Decor = { { Kind = "PalmTree", Count = 50 }, { Kind = "Umbrella", Count = 30 }, { Kind = "Shell", Count = 60 }, { Kind = "Ocean", Count = 1 } },
		Lighting = { ClockTime = 14, Brightness = 3.4, Ambient = c(150, 130, 110), OutdoorAmbient = c(190, 170, 150), FogColor = c(210, 245, 255), FogEnd = 3000, AtmosphereDensity = 0.25, AtmosphereColor = c(255, 245, 220), AtmosphereDecay = c(120, 210, 240), Haze = 0.8, Glare = 0.8, Tint = c(255, 250, 235), Saturation = 0.3, Contrast = 0.05 },
		Music = { Tempo = 126, Root = 2, Scale = { 0, 2, 4, 7, 9 }, Voice = "Marimba", Mood = "Beach" },
		Drinks = {
			{ Id = "SunnySlushie", Name = "Sunny Slushie", Rarity = "Legendary", Cost = 150, P = 1.15, D = 1.7, R = 22, L = 1.4, RB = 0.04, V = 7, Kind = "Cup", Liquid = c(255, 90, 120), Body = c(255, 255, 255), Cap = c(255, 220, 60), Fx = "Frost" },
			{ Id = "WatermelonSplash", Name = "Watermelon Splash", Rarity = "Mythical", Cost = 600, P = 1.2, D = 1.9, R = 24, L = 1.8, RB = 0.06, V = 8, Kind = "Glass", Liquid = c(255, 70, 90), Body = c(80, 200, 90), Cap = c(30, 30, 30), Fx = "Drops" },
		},
		Animals = {
			{ Id = "BeachCrab", Name = "Sunbathing Crab", Rarity = "Common", Zone = 1, Trait = "Value", M = { T = "Bug", C1 = c(255, 110, 70), C2 = c(220, 70, 45), S = 0.7, X = { "Claws", "Sunglasses" } } },
			{ Id = "SurfPenguin", Name = "Surfing Penguin", Rarity = "Uncommon", Zone = 2, Trait = "Distance", M = { T = "Biped", C1 = c(30, 30, 40), C2 = c(255, 255, 255), S = 0.75, Beak = c(255, 170, 40), X = { "Sunglasses" } } },
			{ Id = "CoolDolphin", Name = "Cool Dolphin", Rarity = "Epic", Zone = 3, Trait = "Luck", M = { T = "Fish", C1 = c(80, 170, 255), C2 = c(230, 240, 255), S = 1.2, X = { "DorsalFin", "Sunglasses" } } },
			{ Id = "TikiTurtle", Name = "Tiki Turtle", Rarity = "Legendary", Zone = 4, Trait = "Cash", M = { T = "Quad", C1 = c(90, 200, 120), C2 = c(255, 160, 60), S = 1.1, Ears = "None", Legs = 0.4, X = { "Shell", "Glow" } } },
			{ Id = "SunWhale", Name = "Sun Whale", Rarity = "Mythical", Zone = 4, Trait = "Power", M = { T = "Fish", C1 = c(255, 200, 60), C2 = c(255, 120, 60), S = 2.0, X = { "Whale", "Glow" } } },
			{ Id = "KingNeptuna", Name = "King Neptuna", Rarity = "Secret", Zone = 4, Trait = "Gems", M = { T = "Blob", C1 = c(40, 160, 220), C2 = c(255, 220, 80), S = 1.6, X = { "Tentacles", "Crown", "Glow" } } },
		},
		Egg = { Id = "SunnyEgg", Name = "Sunny Egg", Cost = 250, Colors = { c(255, 220, 60), c(40, 200, 240) }, Pets = {
			{ "Coconut", "Coconut Buddy", "Rare", { Cash = 1.2 }, { T = "Blob", C1 = c(130, 90, 50), C2 = c(250, 250, 240) }, 60 },
			{ "SurfCorgi", "Surf Corgi", "Epic", { Range = 1.2 }, { T = "Quad", C1 = c(240, 170, 90), C2 = c(255, 255, 255), Ears = "Pointy", Legs = 0.5, X = { "Sunglasses" } }, 30 },
			{ "FlamingoFloat", "Flamingo Float", "Legendary", { Luck = 1.3 }, { T = "Bird", C1 = c(255, 130, 180), C2 = c(255, 200, 220), Beak = c(40, 40, 40), Mat = "Glass" }, 9 },
			{ "TsunamiDragon", "Tsunami Dragon", "Mythical", { Cash = 1, Training = 1 }, { T = "Dragon", C1 = c(40, 160, 230), C2 = c(200, 250, 255), Mat = "Glass", X = { "Glow" } }, 1 },
		} },
		Shop = {
			{ Type = "Drink", Id = "SunnySlushie" }, { Type = "Drink", Id = "WatermelonSplash" },
			{ Type = "Boost", Boost = "Cash", Minutes = 15, Cost = 60 }, { Type = "Gems", Amount = 100, Cost = 120 },
			{ Type = "Title", Title = "Beach Legend", Cost = 1000 },
		},
		Quests = {
			{ Name = "Beach Toss", Desc = "Throw %s drinks at the event", Event = "EventThrow", Target = 150, Reward = { EventTokens = 80, Gems = 30 } },
			{ Name = "Summer Crew", Desc = "Attract %s event animals", Event = "EventCatch", Target = 100, Reward = { EventTokens = 120, Gems = 40 } },
			{ Name = "Heatwave", Desc = "Attract %s Legendary+ event animals", Event = "EventCatch", Target = 3, Filter = { MinRarity = "Legendary" }, Reward = { EventTokens = 300, Gems = 100 } },
		},
	},
	{
		Id = "Space", Name = "Space Event", Currency = "Stardust", CurrencyIcon = "🌠", Rotating = true,
		Palette = { Ground = c(150, 150, 165), Ground2 = c(135, 135, 150), Accent = c(120, 200, 255), Trunk = c(90, 90, 100), Leaves = c(120, 200, 255), Hub = c(110, 110, 125), HubTrim = c(255, 120, 60), Water = c(60, 40, 120) },
		Decor = { { Kind = "Crater", Count = 40 }, { Kind = "Rocket", Count = 8 }, { Kind = "Planet", Count = 6 }, { Kind = "Star", Count = 100 }, { Kind = "Meteor", Count = 30 } },
		Lighting = { ClockTime = 0, Brightness = 1.4, Ambient = c(110, 110, 140), OutdoorAmbient = c(130, 130, 160), FogColor = c(20, 20, 40), FogEnd = 2500, AtmosphereDensity = 0.2, AtmosphereColor = c(120, 140, 255), AtmosphereDecay = c(30, 30, 80), Haze = 0.5, Glare = 0.3, Tint = c(235, 240, 255), Saturation = 0.1, Contrast = 0.1, StarCount = 6000 },
		Music = { Tempo = 90, Root = 3, Scale = { 0, 2, 4, 6, 7, 9 }, Voice = "Synth", Mood = "Spacey" },
		Drinks = {
			{ Id = "RocketFuel", Name = "Rocket Fuel", Rarity = "Legendary", Cost = 150, P = 1.2, D = 1.75, R = 18, L = 1.35, RB = 0.04, V = 7, Kind = "Flask", Liquid = c(255, 120, 40), Body = c(220, 220, 230), Cap = c(255, 60, 40), Fx = "Fire" },
			{ Id = "MoonMilk", Name = "Moon Milk", Rarity = "Mythical", Cost = 600, P = 1.2, D = 1.9, R = 22, L = 1.8, RB = 0.06, V = 8, Kind = "MilkBottle", Liquid = c(230, 230, 255), Body = c(200, 200, 230), Cap = c(120, 200, 255), Fx = "Stars" },
		},
		Animals = {
			{ Id = "MoonMouse", Name = "Moon Mouse", Rarity = "Common", Zone = 1, Trait = "Value", M = { T = "Quad", C1 = c(200, 200, 215), C2 = c(255, 200, 220), S = 0.6, Ears = "Round", Tail = "Thin", X = { "Helmet" } } },
			{ Id = "AlienFrog", Name = "Alien Frog", Rarity = "Uncommon", Zone = 2, Trait = "Luck", M = { T = "Quad", C1 = c(140, 255, 120), C2 = c(60, 200, 255), S = 0.7, Ears = "None", Tail = "None", Legs = 0.45, X = { "Antenna", "BigEyes" } } },
			{ Id = "RocketCorgi", Name = "Rocket Corgi", Rarity = "Epic", Zone = 3, Trait = "Distance", M = { T = "Quad", C1 = c(240, 170, 90), C2 = c(255, 255, 255), S = 0.8, Ears = "Pointy", Tail = "Short", Legs = 0.5, X = { "Helmet", "Jetpack" } } },
			{ Id = "UFOcat", Name = "UFO Cat", Rarity = "Legendary", Zone = 4, Trait = "Crit", M = { T = "Quad", C1 = c(180, 190, 210), C2 = c(120, 255, 200), S = 0.9, Ears = "Pointy", Tail = "Long", X = { "UFO", "Glow" } } },
			{ Id = "StarWhale", Name = "Star Whale", Rarity = "Mythical", Zone = 4, Trait = "Cash", M = { T = "Fish", C1 = c(40, 40, 120), C2 = c(255, 240, 150), S = 2.0, X = { "Whale", "Stars", "Glow" } } },
			{ Id = "CosmoKing", Name = "Cosmo King", Rarity = "Secret", Zone = 4, Trait = "Power", M = { T = "Biped", C1 = c(120, 255, 120), C2 = c(60, 60, 90), S = 1.5, Ears = "None", Tail = "None", X = { "Antenna", "Crown", "Glow" } } },
		},
		Egg = { Id = "AstroEgg", Name = "Astro Egg", Cost = 250, Colors = { c(200, 200, 215), c(120, 200, 255) }, Pets = {
			{ "MiniRocket", "Mini Rocket", "Rare", { Range = 1.2 }, { T = "Blob", C1 = c(230, 230, 240), C2 = c(255, 80, 60), X = { "Jetpack" } }, 60 },
			{ "AstroHamster", "Astro Hamster", "Epic", { Training = 1.2 }, { T = "Quad", C1 = c(240, 190, 120), C2 = c(255, 255, 255), Ears = "Round", Legs = 0.4, X = { "Helmet" } }, 30 },
			{ "Satellite", "Satellite Buddy", "Legendary", { Gems = 1.1 }, { T = "Blob", C1 = c(180, 185, 200), C2 = c(60, 120, 255), Mat = "Metal", X = { "Antenna", "Rings" } }, 9 },
			{ "GalaxyGriffin", "Galaxy Griffin", "Mythical", { Cash = 1, Luck = 1 }, { T = "Quad", C1 = c(60, 40, 150), C2 = c(255, 220, 120), Ears = "Tufts", Beak = c(255, 220, 120), X = { "Wings", "Stars" } }, 1 },
		} },
		Shop = {
			{ Type = "Drink", Id = "RocketFuel" }, { Type = "Drink", Id = "MoonMilk" },
			{ Type = "Boost", Boost = "Training", Minutes = 15, Cost = 60 }, { Type = "Gems", Amount = 100, Cost = 120 },
			{ Type = "Title", Title = "Astronaut", Cost = 1000 },
		},
		Quests = {
			{ Name = "Liftoff", Desc = "Throw %s drinks at the event", Event = "EventThrow", Target = 150, Reward = { EventTokens = 80, Gems = 30 } },
			{ Name = "First Contact", Desc = "Attract %s event animals", Event = "EventCatch", Target = 100, Reward = { EventTokens = 120, Gems = 40 } },
			{ Name = "To The Stars", Desc = "Attract %s Legendary+ event animals", Event = "EventCatch", Target = 3, Filter = { MinRarity = "Legendary" }, Reward = { EventTokens = 300, Gems = 100 } },
		},
	},
	{
		Id = "Rainbow", Name = "Rainbow Event", Currency = "Rainbow Shards", CurrencyIcon = "🌈", Rotating = true,
		Palette = { Ground = c(255, 255, 255), Ground2 = c(245, 245, 255), Accent = c(255, 80, 200), Trunk = c(255, 255, 255), Leaves = c(120, 220, 255), Hub = c(255, 255, 255), HubTrim = c(255, 120, 220), Water = c(140, 200, 255) },
		Decor = { { Kind = "RainbowArch", Count = 12 }, { Kind = "Cloud", Count = 60 }, { Kind = "PrismCrystal", Count = 50 }, { Kind = "Flowers", Count = 60 } },
		Lighting = { ClockTime = 12, Brightness = 3, Ambient = c(170, 160, 180), OutdoorAmbient = c(200, 190, 210), FogColor = c(255, 240, 255), FogEnd = 2600, AtmosphereDensity = 0.3, AtmosphereColor = c(255, 230, 255), AtmosphereDecay = c(200, 180, 255), Haze = 1.2, Glare = 0.5, Tint = c(255, 250, 255), Saturation = 0.45, Contrast = 0.05 },
		Music = { Tempo = 132, Root = 7, Scale = { 0, 2, 4, 5, 7, 9, 11 }, Voice = "Bell", Mood = "Bouncy" },
		Drinks = {
			{ Id = "PrismPop", Name = "Prism Pop", Rarity = "Legendary", Cost = 150, P = 1.15, D = 1.7, R = 22, L = 1.45, RB = 0.05, V = 7, Kind = "Can", Liquid = c(255, 120, 230), Body = c(255, 255, 255), Cap = c(120, 220, 255), Fx = "Rainbow" },
			{ Id = "RainbowLightning", Name = "Rainbow Lightning", Rarity = "Mythical", Cost = 600, P = 1.25, D = 1.95, R = 20, L = 1.8, RB = 0.07, V = 8, Kind = "Orb", Liquid = c(255, 255, 255), Body = c(200, 160, 255), Cap = c(255, 230, 120), Fx = "Rainbow" },
		},
		Animals = {
			{ Id = "PrismBunny", Name = "Prism Bunny", Rarity = "Common", Zone = 1, Trait = "Luck", M = { T = "Quad", C1 = c(255, 200, 240), C2 = c(200, 240, 255), S = 0.75, Ears = "Long", Tail = "Puff", Legs = 0.6, Mat = "Glass" } },
			{ Id = "ColorParrot", Name = "Color Parrot", Rarity = "Uncommon", Zone = 2, Trait = "Gems", M = { T = "Bird", C1 = c(255, 80, 80), C2 = c(80, 200, 255), C3 = c(255, 230, 60), S = 0.8, Beak = c(60, 60, 60), X = { "Crest", "Rainbow" } } },
			{ Id = "SpectrumFox", Name = "Spectrum Fox", Rarity = "Epic", Zone = 3, Trait = "Crit", M = { T = "Quad", C1 = c(255, 120, 200), C2 = c(255, 255, 255), S = 0.9, Ears = "Pointy", Tail = "Fluffy", Snout = 0.7, X = { "Rainbow" } } },
			{ Id = "RainbowUnicorn", Name = "Rainbow Unicorn", Rarity = "Legendary", Zone = 4, Trait = "Luck", M = { T = "Quad", C1 = c(255, 255, 255), C2 = c(255, 120, 220), S = 1.3, Ears = "Pointy", Tail = "Fluffy", Legs = 1.2, Neck = 0.8, Snout = 0.6, Horns = "Unicorn", X = { "Mane", "Rainbow", "Glow" } } },
			{ Id = "PrismDragon", Name = "Prism Dragon", Rarity = "Mythical", Zone = 4, Trait = "Distance", M = { T = "Dragon", C1 = c(255, 255, 255), C2 = c(120, 220, 255), S = 1.7, Mat = "Glass", X = { "Rainbow", "Glow" } } },
			{ Id = "ChromaTitan", Name = "Chroma Titan", Rarity = "Secret", Zone = 4, Trait = "Cash", M = { T = "Biped", C1 = c(255, 255, 255), C2 = c(255, 120, 230), S = 1.7, Ears = "None", Tail = "None", Mat = "Neon", X = { "Rainbow", "Crown", "Glow" } } },
		},
		Egg = { Id = "PrismEgg", Name = "Prism Egg", Cost = 250, Colors = { c(255, 120, 220), c(120, 220, 255) }, Pets = {
			{ "ColorBlob", "Color Blob", "Rare", { Luck = 1.2 }, { T = "Blob", C1 = c(255, 120, 220), C2 = c(120, 220, 255), Mat = "Glass", X = { "Rainbow" } }, 60 },
			{ "RainbowKitty", "Rainbow Kitty", "Epic", { Cash = 1.2 }, { T = "Quad", C1 = c(255, 255, 255), C2 = c(255, 120, 200), Ears = "Pointy", Tail = "Long", X = { "Rainbow" } }, 30 },
			{ "PrismOwl", "Prism Owl", "Legendary", { Gems = 1.1 }, { T = "Bird", C1 = c(220, 230, 255), C2 = c(255, 160, 230), Ears = "Tufts", Beak = c(255, 230, 120), Mat = "Glass" }, 9 },
			{ "ChromaPhoenix", "Chroma Phoenix", "Mythical", { Cash = 1, Luck = 1 }, { T = "Bird", C1 = c(255, 255, 255), C2 = c(255, 120, 230), Beak = c(255, 255, 255), Mat = "Neon", X = { "FlameTail", "Rainbow" } }, 1 },
		} },
		Shop = {
			{ Type = "Drink", Id = "PrismPop" }, { Type = "Drink", Id = "RainbowLightning" },
			{ Type = "Boost", Boost = "Luck", Minutes = 15, Cost = 60 }, { Type = "Gems", Amount = 100, Cost = 120 },
			{ Type = "Title", Title = "Prism Master", Cost = 1000 },
		},
		Quests = {
			{ Name = "Color Toss", Desc = "Throw %s drinks at the event", Event = "EventThrow", Target = 150, Reward = { EventTokens = 80, Gems = 30 } },
			{ Name = "Colorful Crew", Desc = "Attract %s event animals", Event = "EventCatch", Target = 100, Reward = { EventTokens = 120, Gems = 40 } },
			{ Name = "End of the Rainbow", Desc = "Attract %s Legendary+ event animals", Event = "EventCatch", Target = 3, Filter = { MinRarity = "Legendary" }, Reward = { EventTokens = 300, Gems = 100 } },
		},
	},
}

-- registration ----------------------------------------------------------------------
EventConfig.ById = {}
for index, ev in ipairs(EventConfig.Events) do
	ev.Index = index
	ev.WorldId = EventConfig.WorldIdOffset + index
	EventConfig.ById[ev.Id] = ev
	for _, d in ipairs(ev.Drinks) do
		d.World = 1
		d.Source = "Event"
		d.Event = ev.Id
		d.Scaling = true
		d.Description = "Limited " .. ev.Name .. " drink. Scales with your best world."
		DrinkConfig.Register(d)
	end
	for _, a in ipairs(ev.Animals) do
		a.World = ev.WorldId
		a.Event = ev.Id
		a.Exclusive = true
		a.Source = "Event"
		a.IncomeMult = 1.2
		a.Description = "Exclusive " .. ev.Name .. " animal."
		AnimalConfig.Register(a)
	end
	PetConfig.RegisterEgg({
		Id = ev.Egg.Id, Name = ev.Egg.Name, World = 1, Currency = "EventTokens", Event = ev.Id,
		Cost = ev.Egg.Cost, Scaling = true, Colors = ev.Egg.Colors, PetList = ev.Egg.Pets,
	})
	for i, q in ipairs(ev.Quests) do
		q.Id = ev.Id .. "_Q" .. i
		q.Category = "Event"
		q.EventId = ev.Id
	end
end

function EventConfig.Get(id: string)
	return EventConfig.ById[id]
end

local function dayOfYear(month: number, day: number): number
	return month * 100 + day
end

-- Returns (eventDef, endsAtUnix) for the given unix time, never nil.
function EventConfig.GetActive(now: number, forcedId)
	if forcedId and EventConfig.ById[forcedId] then
		return EventConfig.ById[forcedId], now + 7 * 86400
	end
	local t = os.date("!*t", now)
	local today = dayOfYear(t.month, t.day)
	for _, ev in ipairs(EventConfig.Events) do
		local s = ev.Schedule
		if s then
			local a, b = dayOfYear(s.StartMonth, s.StartDay), dayOfYear(s.EndMonth, s.EndDay)
			local active
			if a <= b then
				active = today >= a and today <= b
			else
				active = today >= a or today <= b -- wraps over new year
			end
			if active then
				local endYear = t.year
				if a > b and today >= a then
					endYear += 1
				end
				local endsAt = os.time({ year = endYear, month = s.EndMonth, day = s.EndDay, hour = 23, min = 59, sec = 59 })
				return ev, endsAt
			end
		end
	end
	-- rotating weekly events (weeks start on Monday 00:00 UTC)
	local rotating = {}
	for _, ev in ipairs(EventConfig.Events) do
		if ev.Rotating then
			table.insert(rotating, ev)
		end
	end
	local firstMonday = 345600 -- 1970-01-05 00:00 UTC
	local week = math.floor((now - firstMonday) / 604800)
	local ev = rotating[(week % #rotating) + 1]
	return ev, firstMonday + (week + 1) * 604800
end

-- local layout of the event area (relative to WorldConfig.EventOrigin)
function EventConfig.PadLocal(): Vector3
	return Vector3.new(0, 0, EventConfig.HubHalf - 18)
end
function EventConfig.SpawnLocal(): Vector3
	return Vector3.new(0, 0, EventConfig.HubHalf - 44)
end
function EventConfig.ShopLocal(): Vector3
	return Vector3.new(EventConfig.HubHalf - 30, 0, 10)
end
function EventConfig.EggLocal(): Vector3
	return Vector3.new(-EventConfig.HubHalf + 30, 0, 10)
end
function EventConfig.ExitLocal(): Vector3
	return Vector3.new(0, 0, -EventConfig.HubHalf + 16)
end
-- local Z on the event field for a distance and the zone starts
function EventConfig.FieldStuds(starts, distance: number): number
	local zl = EventConfig.ZoneLength
	local n = EventConfig.ZoneCount
	for z = 1, n - 1 do
		if distance < starts[z + 1] then
			local t = (distance - starts[z]) / math.max(starts[z + 1] - starts[z], 1e-9)
			return (z - 1) * zl + math.clamp(t, 0, 1) * zl
		end
	end
	local over = (distance - starts[n]) / math.max(starts[n], 1e-9)
	return (n - 1) * zl + math.clamp(1 - math.exp(-over * 1.2), 0, 0.97) * zl
end

-- event zone thresholds scale with the player's highest world
function EventConfig.ZoneStarts(worldDistanceBase: number)
	local out = {}
	for z = 1, EventConfig.ZoneCount do
		out[z] = worldDistanceBase * EventConfig.ZoneDistanceMultipliers[z]
	end
	return out
end

return EventConfig
