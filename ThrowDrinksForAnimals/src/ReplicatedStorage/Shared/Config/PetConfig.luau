--!nonstrict
-- PetConfig: companion pets hatched from eggs. Pets follow the player and give boosts.
-- They complement (never replace) the animals attracted by drinks.
--   Boost types: Cash, Training, Luck, Range, Gems
--   Boost value = RarityBase * EggWorldScale * PetTier mult * level mult * type weight

local WorldConfig = require(script.Parent.WorldConfig)

local PetConfig = {}

PetConfig.RarityBase = {
	Common = 0.08, Uncommon = 0.12, Rare = 0.2, Epic = 0.32, Legendary = 0.55,
	Mythical = 0.95, Divine = 1.6, Secret = 2.8, Cosmic = 4, Infinity = 7,
}
PetConfig.BoostTypes = { "Cash", "Training", "Luck", "Range", "Gems" }
PetConfig.BoostNames = { Cash = "Cash", Training = "Training", Luck = "Luck", Range = "Distance", Gems = "Gems" }
PetConfig.BoostIcons = { Cash = "💵", Training = "💪", Luck = "🍀", Range = "📏", Gems = "💎" }

PetConfig.Tiers = {
	{ Index = 0, Name = "Normal", Mult = 1 },
	{ Index = 1, Name = "Golden", Mult = 2.2 },
	{ Index = 2, Name = "Rainbow", Mult = 5 },
}
PetConfig.MaxTier = 2
PetConfig.FuseAmount = 3
PetConfig.LevelBonus = 0.04
PetConfig.MaxLevel = 25

function PetConfig.WorldScale(w: number): number
	return 1.45 ^ (math.clamp(w, 1, WorldConfig.Count) - 1)
end

function PetConfig.XPForLevel(level: number): number
	return math.floor(25 * (level ^ 1.4))
end

function PetConfig.GemLevelCost(level: number): number
	return 8 + level * 4
end

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

PetConfig.Pets = {}
PetConfig.Eggs = {}
PetConfig.EggOrder = {}

local function pet(id, name, rarity, boosts, model, eggWorld, scaling)
	assert(PetConfig.Pets[id] == nil, "duplicate pet " .. id)
	local def = { Id = id, Name = name, Rarity = rarity, Boosts = boosts, M = model, EggWorld = eggWorld, Scaling = scaling }
	PetConfig.Pets[id] = def
	return def
end

-- egg(id, name, world, currency, cost, colors, { {petId, name, rarity, boosts, model, chance}, ... })
local function egg(def)
	PetConfig.Eggs[def.Id] = def
	table.insert(PetConfig.EggOrder, def.Id)
	local list = {}
	for _, p in ipairs(def.PetList) do
		pet(p[1], p[2], p[3], p[4], p[5], def.World, def.Scaling)
		table.insert(list, { Id = p[1], Chance = p[6] })
	end
	def.Pets = list
	def.PetList = nil
	return def
end
PetConfig.RegisterEgg = egg

local Q, B, F, S, BL, D = "Quad", "Bird", "Fish", "Serpent", "Blob", "Dragon"

egg { Id = "MeadowEgg", Name = "Meadow Egg", World = 1, Currency = "Cash", CostFrac = 0.012, Colors = { c(130, 220, 110), c(255, 255, 255) },
	PetList = {
		{ "Puppy", "Puppy", "Common", { Cash = 1 }, { T = Q, C1 = c(220, 170, 110), C2 = c(255, 240, 220), Ears = "Floppy", Tail = "Short", Snout = 0.5 }, 40 },
		{ "Kitty", "Kitty", "Common", { Training = 1 }, { T = Q, C1 = c(140, 140, 150), C2 = c(255, 255, 255), Ears = "Pointy", Tail = "Long" }, 30 },
		{ "Bunny", "Bunny", "Uncommon", { Luck = 1 }, { T = Q, C1 = c(255, 240, 245), C2 = c(255, 180, 200), Ears = "Long", Tail = "Puff" }, 17 },
		{ "Piglet", "Piglet", "Rare", { Cash = 1.2 }, { T = Q, C1 = c(255, 180, 190), C2 = c(255, 140, 160), Ears = "Small", Tail = "Curl", Snout = 0.3 }, 9 },
		{ "Fawn", "Fawn", "Epic", { Range = 1 }, { T = Q, C1 = c(200, 140, 90), C2 = c(255, 240, 220), Ears = "Small", Tail = "Puff", Legs = 1.2, X = { "Spots" } }, 3.4 },
		{ "GoldenChick", "Golden Chick", "Legendary", { Gems = 0.6, Cash = 0.8 }, { T = B, C1 = c(255, 210, 60), C2 = c(255, 240, 150), Beak = c(255, 140, 40), Mat = "Foil" }, 0.55 },
		{ "CloverDragon", "Clover Dragon", "Mythical", { Cash = 0.7, Luck = 0.7, Training = 0.7 }, { T = D, C1 = c(80, 220, 100), C2 = c(220, 255, 200) }, 0.05 },
	} }
egg { Id = "BeachEgg", Name = "Beach Egg", World = 2, Currency = "Cash", CostFrac = 0.012, Colors = { c(255, 220, 140), c(60, 200, 230) },
	PetList = {
		{ "Starfish", "Starfish", "Common", { Cash = 1 }, { T = BL, C1 = c(255, 140, 80), C2 = c(255, 200, 120), X = { "Star" } }, 40 },
		{ "Crabby", "Crabby", "Common", { Training = 1 }, { T = "Bug", C1 = c(255, 90, 60), C2 = c(255, 180, 140), X = { "Claws" } }, 30 },
		{ "PufferFish", "Puffer Fish", "Uncommon", { Luck = 1 }, { T = F, C1 = c(255, 230, 120), C2 = c(255, 255, 220), X = { "Spikes" } }, 17 },
		{ "SeaTurtle", "Sea Turtle", "Rare", { Range = 1 }, { T = Q, C1 = c(110, 200, 140), C2 = c(80, 150, 100), Ears = "None", Legs = 0.4, X = { "Shell" } }, 9 },
		{ "Octopus", "Octopus", "Epic", { Cash = 1.2 }, { T = BL, C1 = c(200, 90, 220), C2 = c(255, 170, 240), X = { "Tentacles" } }, 3.4 },
		{ "PearlSeahorse", "Pearl Seahorse", "Legendary", { Luck = 1.1 }, { T = F, C1 = c(255, 240, 250), C2 = c(255, 200, 230), X = { "Seahorse", "Glow" } }, 0.55 },
		{ "LeviathanPup", "Leviathan Pup", "Mythical", { Cash = 0.8, Range = 0.8 }, { T = S, C1 = c(40, 140, 220), C2 = c(140, 240, 255), Mat = "Glass", X = { "Glow" } }, 0.05 },
	} }
egg { Id = "JungleEgg", Name = "Jungle Egg", World = 3, Currency = "Cash", CostFrac = 0.012, Colors = { c(60, 150, 60), c(240, 200, 80) },
	PetList = {
		{ "TreeFrog", "Tree Frog", "Common", { Range = 1 }, { T = Q, C1 = c(100, 230, 80), C2 = c(255, 120, 60), Ears = "None", Tail = "None", Legs = 0.45, X = { "BigEyes" } }, 40 },
		{ "BabyMonkey", "Baby Monkey", "Common", { Training = 1 }, { T = "Biped", C1 = c(160, 110, 70), C2 = c(240, 210, 170), Ears = "Round", Tail = "Long" }, 30 },
		{ "ToucanChick", "Toucan Chick", "Uncommon", { Gems = 0.8 }, { T = B, C1 = c(40, 40, 45), C2 = c(255, 250, 230), Beak = c(255, 150, 30), X = { "BigBeak" } }, 17 },
		{ "TigerCub", "Tiger Cub", "Rare", { Cash = 1 }, { T = Q, C1 = c(255, 150, 40), C2 = c(255, 250, 240), C3 = c(30, 30, 30), Ears = "Round", Tail = "Long", X = { "Stripes" } }, 9 },
		{ "GorillaJr", "Gorilla Jr", "Epic", { Training = 1.2 }, { T = "Biped", C1 = c(60, 60, 65), C2 = c(120, 120, 125), Ears = "Round" }, 3.4 },
		{ "JadeSnake", "Jade Snake", "Legendary", { Luck = 1.1 }, { T = S, C1 = c(60, 220, 140), C2 = c(200, 255, 220), Mat = "Glass" }, 0.55 },
		{ "AncientIdol", "Ancient Idol", "Mythical", { Cash = 0.7, Gems = 0.7, Luck = 0.7 }, { T = BL, C1 = c(160, 150, 120), C2 = c(90, 230, 130), Mat = "Stone", X = { "GlowEyes", "Glow" } }, 0.05 },
	} }
egg { Id = "SnowEgg", Name = "Snow Egg", World = 4, Currency = "Cash", CostFrac = 0.012, Colors = { c(230, 245, 255), c(120, 190, 255) },
	PetList = {
		{ "SnowballSeal", "Snowball Seal", "Common", { Cash = 1 }, { T = F, C1 = c(240, 245, 255), C2 = c(200, 215, 230), X = { "Flippers" } }, 40 },
		{ "BabyPenguin", "Baby Penguin", "Common", { Training = 1 }, { T = "Biped", C1 = c(40, 40, 50), C2 = c(255, 255, 255), Beak = c(255, 170, 40) }, 30 },
		{ "IceBunny", "Ice Bunny", "Uncommon", { Luck = 1 }, { T = Q, C1 = c(200, 235, 255), C2 = c(255, 255, 255), Ears = "Long", Tail = "Puff", Mat = "Glass" }, 17 },
		{ "Husky", "Husky", "Rare", { Range = 1 }, { T = Q, C1 = c(120, 130, 145), C2 = c(255, 255, 255), Ears = "Pointy", Tail = "Fluffy", Snout = 0.6 }, 9 },
		{ "FrostFox", "Frost Fox", "Epic", { Luck = 1.2 }, { T = Q, C1 = c(170, 220, 255), C2 = c(255, 255, 255), Ears = "Pointy", Tail = "Fluffy", Snout = 0.7, X = { "Glow" } }, 3.4 },
		{ "CrystalOwl", "Crystal Owl", "Legendary", { Gems = 1 }, { T = B, C1 = c(180, 230, 255), C2 = c(255, 255, 255), Ears = "Tufts", Beak = c(120, 200, 255), Mat = "Glass", X = { "Glow" } }, 0.55 },
		{ "IceDragon", "Ice Dragon", "Mythical", { Cash = 0.8, Training = 0.8 }, { T = D, C1 = c(140, 210, 255), C2 = c(240, 250, 255), Mat = "Ice" }, 0.05 },
	} }
egg { Id = "CandyEgg", Name = "Candy Egg", World = 5, Currency = "Cash", CostFrac = 0.012, Colors = { c(255, 160, 210), c(120, 220, 255) },
	PetList = {
		{ "Gumdrop", "Gumdrop", "Common", { Cash = 1 }, { T = BL, C1 = c(255, 80, 120), C2 = c(255, 200, 220), Mat = "Glass" }, 40 },
		{ "JellyBeanPup", "Jelly Bean Pup", "Common", { Training = 1 }, { T = Q, C1 = c(120, 220, 120), C2 = c(255, 255, 140), Ears = "Floppy", Tail = "Short", Mat = "Glass" }, 30 },
		{ "DonutCat", "Donut Cat", "Uncommon", { Luck = 1 }, { T = Q, C1 = c(230, 180, 120), C2 = c(255, 120, 200), Ears = "Pointy", Tail = "Long", X = { "Spots" } }, 17 },
		{ "MarshmallowBear", "Marshmallow Bear", "Rare", { Cash = 1.2 }, { T = "Biped", C1 = c(255, 250, 250), C2 = c(255, 200, 220), Ears = "Round" }, 9 },
		{ "CupcakeDragon", "Cupcake Dragon", "Epic", { Range = 1.2 }, { T = D, C1 = c(255, 170, 220), C2 = c(255, 240, 200), X = { "Cherry" } }, 3.4 },
		{ "RainbowPony", "Rainbow Pony", "Legendary", { Luck = 1.2 }, { T = Q, C1 = c(255, 255, 255), C2 = c(255, 120, 200), Ears = "Pointy", Tail = "Fluffy", Legs = 1.1, X = { "Mane", "Rainbow" } }, 0.55 },
		{ "SugarSpirit", "Sugar Spirit", "Mythical", { Cash = 0.8, Gems = 0.8 }, { T = BL, C1 = c(255, 220, 250), C2 = c(255, 120, 200), Mat = "Neon", X = { "Glow" } }, 0.05 },
	} }
egg { Id = "DesertEgg", Name = "Desert Egg", World = 6, Currency = "Cash", CostFrac = 0.012, Colors = { c(240, 200, 120), c(60, 140, 220) },
	PetList = {
		{ "SandMouse", "Sand Mouse", "Common", { Range = 1 }, { T = Q, C1 = c(230, 200, 150), C2 = c(255, 220, 220), Ears = "Round", Tail = "Thin" }, 40 },
		{ "BabyCamel", "Baby Camel", "Common", { Cash = 1 }, { T = Q, C1 = c(220, 180, 120), C2 = c(245, 220, 170), Ears = "Small", Legs = 1.2, Neck = 0.8, X = { "Hump" } }, 30 },
		{ "Scarab", "Scarab", "Uncommon", { Gems = 0.8 }, { T = "Bug", C1 = c(40, 160, 200), C2 = c(255, 210, 80), Mat = "Metal" }, 17 },
		{ "FennecKit", "Fennec Kit", "Rare", { Luck = 1 }, { T = Q, C1 = c(245, 215, 165), C2 = c(255, 250, 235), Ears = "Huge", Tail = "Fluffy" }, 9 },
		{ "SphinxCub", "Sphinx Cub", "Epic", { Training = 1.2 }, { T = Q, C1 = c(235, 195, 125), C2 = c(60, 120, 220), Ears = "Big", Tail = "Long", X = { "Headdress" } }, 3.4 },
		{ "MummyCat", "Mummy Cat", "Legendary", { Cash = 1.1 }, { T = Q, C1 = c(240, 235, 215), C2 = c(200, 190, 160), Ears = "Pointy", Tail = "Long", X = { "GlowEyes" } }, 0.55 },
		{ "SunGodFalcon", "Sun God Falcon", "Mythical", { Range = 0.8, Luck = 0.8 }, { T = B, C1 = c(255, 210, 80), C2 = c(60, 120, 220), Beak = c(255, 240, 150), Mat = "Foil", X = { "Halo" } }, 0.05 },
	} }
egg { Id = "LavaEgg", Name = "Lava Egg", World = 7, Currency = "Cash", CostFrac = 0.012, Colors = { c(80, 50, 50), c(255, 120, 30) },
	PetList = {
		{ "EmberPup", "Ember Pup", "Common", { Training = 1 }, { T = Q, C1 = c(255, 110, 40), C2 = c(255, 220, 120), Ears = "Pointy", Tail = "Flame" }, 40 },
		{ "LavaSlime", "Lava Slime", "Common", { Cash = 1 }, { T = BL, C1 = c(255, 90, 20), C2 = c(255, 200, 60), Mat = "Neon" }, 30 },
		{ "FireBat", "Fire Bat", "Uncommon", { Luck = 1 }, { T = B, C1 = c(80, 40, 40), C2 = c(255, 120, 40), Ears = "Pointy", X = { "BatWings" } }, 17 },
		{ "MagmaCub", "Magma Cub", "Rare", { Cash = 1.2 }, { T = Q, C1 = c(60, 40, 40), C2 = c(255, 120, 30), Ears = "Round", Tail = "Short", X = { "Cracks" } }, 9 },
		{ "FlameWolf", "Flame Wolf", "Epic", { Range = 1.2 }, { T = Q, C1 = c(255, 80, 30), C2 = c(255, 200, 80), Ears = "Pointy", Tail = "Flame", Snout = 0.8, X = { "Glow" } }, 3.4 },
		{ "PhoenixChick", "Phoenix Chick", "Legendary", { Gems = 1 }, { T = B, C1 = c(255, 120, 30), C2 = c(255, 230, 80), Beak = c(255, 255, 200), Mat = "Neon", X = { "FlameTail" } }, 0.55 },
		{ "InfernoWyvern", "Inferno Wyvern", "Mythical", { Cash = 0.8, Training = 0.8 }, { T = D, C1 = c(200, 40, 20), C2 = c(255, 180, 40), X = { "Glow" } }, 0.05 },
	} }
egg { Id = "TechEgg", Name = "Tech Egg", World = 8, Currency = "Cash", CostFrac = 0.012, Colors = { c(40, 44, 60), c(0, 255, 230) },
	PetList = {
		{ "BitBot", "Bit Bot", "Common", { Cash = 1 }, { T = BL, C1 = c(180, 185, 200), C2 = c(0, 230, 255), Mat = "Metal", X = { "Antenna" } }, 40 },
		{ "DronePup", "Drone Pup", "Common", { Range = 1 }, { T = Q, C1 = c(200, 205, 215), C2 = c(255, 0, 200), Ears = "Pointy", Mat = "Metal", X = { "Propeller" } }, 30 },
		{ "HoloCat", "Hologram Cat", "Uncommon", { Luck = 1 }, { T = Q, C1 = c(0, 230, 255), C2 = c(200, 255, 255), Ears = "Pointy", Tail = "Long", Mat = "Glass" }, 17 },
		{ "RoboPanda", "Robo Panda", "Rare", { Training = 1.2 }, { T = Q, C1 = c(230, 235, 240), C2 = c(30, 30, 40), Ears = "Round", Mat = "Metal", X = { "Patches" } }, 9 },
		{ "MechRaptor", "Mech Raptor", "Epic", { Cash = 1.2 }, { T = "Biped", C1 = c(80, 90, 110), C2 = c(255, 60, 60), Tail = "Long", Mat = "Metal", X = { "Visor" } }, 3.4 },
		{ "NanoDragon", "Nano Dragon", "Legendary", { Luck = 1.1 }, { T = D, C1 = c(60, 70, 90), C2 = c(0, 255, 200), Mat = "Metal", X = { "Circuits" } }, 0.55 },
		{ "QuantumCore", "Quantum Core", "Mythical", { Cash = 0.8, Gems = 0.8 }, { T = BL, C1 = c(120, 60, 255), C2 = c(0, 255, 255), Mat = "Neon", X = { "Rings", "Glow" } }, 0.05 },
	} }
egg { Id = "CosmicEgg", Name = "Cosmic Egg", World = 9, Currency = "Cash", CostFrac = 0.012, Colors = { c(60, 40, 120), c(255, 220, 120) },
	PetList = {
		{ "StarBlob", "Star Blob", "Common", { Cash = 1 }, { T = BL, C1 = c(255, 230, 120), C2 = c(255, 255, 220), Mat = "Neon", X = { "Star" } }, 40 },
		{ "AlienPup", "Alien Pup", "Common", { Training = 1 }, { T = Q, C1 = c(140, 255, 120), C2 = c(60, 60, 80), Ears = "Pointy", X = { "Antenna", "BigEyes" } }, 30 },
		{ "MoonBunny", "Moon Bunny", "Uncommon", { Luck = 1 }, { T = Q, C1 = c(220, 220, 235), C2 = c(255, 240, 160), Ears = "Long", Tail = "Puff", X = { "Crescent" } }, 17 },
		{ "CometCat", "Comet Cat", "Rare", { Range = 1.2 }, { T = Q, C1 = c(120, 180, 255), C2 = c(255, 255, 255), Ears = "Pointy", Tail = "Flame" }, 9 },
		{ "NebulaOwl", "Nebula Owl", "Epic", { Gems = 1 }, { T = B, C1 = c(200, 90, 255), C2 = c(255, 160, 230), Ears = "Tufts", Beak = c(255, 240, 160), X = { "Stars" } }, 3.4 },
		{ "GalaxyKitsune", "Galaxy Kitsune", "Legendary", { Luck = 1.2 }, { T = Q, C1 = c(80, 50, 180), C2 = c(255, 140, 230), Ears = "Pointy", Tail = "Fluffy", Snout = 0.7, X = { "Stars", "Glow" } }, 0.55 },
		{ "VoidDragon", "Void Dragon", "Mythical", { Cash = 0.8, Range = 0.8 }, { T = D, C1 = c(20, 10, 40), C2 = c(180, 80, 255), Mat = "Neon", X = { "Glow" } }, 0.05 },
	} }
egg { Id = "HeavenEgg", Name = "Heaven Egg", World = 10, Currency = "Cash", CostFrac = 0.012, Colors = { c(255, 250, 235), c(255, 210, 80) },
	PetList = {
		{ "CloudPuff", "Cloud Puff", "Common", { Cash = 1 }, { T = BL, C1 = c(255, 255, 255), C2 = c(220, 230, 255), X = { "Wool" } }, 40 },
		{ "CherubPup", "Cherub Pup", "Common", { Training = 1 }, { T = Q, C1 = c(255, 245, 230), C2 = c(255, 210, 120), Ears = "Floppy", X = { "Wings", "Halo" } }, 30 },
		{ "HaloBunny", "Halo Bunny", "Uncommon", { Luck = 1 }, { T = Q, C1 = c(255, 255, 255), C2 = c(255, 220, 140), Ears = "Long", Tail = "Puff", X = { "Halo" } }, 17 },
		{ "AngelKitten", "Angel Kitten", "Rare", { Gems = 1 }, { T = Q, C1 = c(255, 250, 245), C2 = c(255, 220, 160), Ears = "Pointy", Tail = "Long", X = { "Wings", "Halo" } }, 9 },
		{ "SeraphFox", "Seraph Fox", "Epic", { Range = 1.2 }, { T = Q, C1 = c(255, 255, 255), C2 = c(255, 200, 80), Ears = "Pointy", Tail = "Fluffy", X = { "Wings", "Glow" } }, 3.4 },
		{ "DivinePegasus", "Divine Pegasus", "Legendary", { Cash = 1.2 }, { T = Q, C1 = c(255, 255, 255), C2 = c(255, 210, 90), Ears = "Pointy", Tail = "Fluffy", Legs = 1.3, Neck = 0.8, X = { "Wings", "Mane", "Halo" } }, 0.55 },
		{ "InfinityWisp", "Infinity Wisp", "Mythical", { Cash = 0.8, Luck = 0.8, Training = 0.8 }, { T = BL, C1 = c(255, 255, 255), C2 = c(255, 140, 230), Mat = "Neon", X = { "Rainbow", "Glow" } }, 0.05 },
	} }

-- Premium gem eggs (pets scale with your highest world)
egg { Id = "GemEgg", Name = "Gem Egg", World = 1, Currency = "Gems", Cost = 100, Scaling = true, Colors = { c(255, 80, 120), c(80, 200, 255) },
	PetList = {
		{ "RubyCat", "Ruby Cat", "Rare", { Cash = 1.2 }, { T = Q, C1 = c(230, 30, 60), C2 = c(255, 140, 160), Ears = "Pointy", Tail = "Long", Mat = "Glass" }, 60 },
		{ "EmeraldDog", "Emerald Dog", "Epic", { Luck = 1.1 }, { T = Q, C1 = c(30, 200, 90), C2 = c(180, 255, 200), Ears = "Floppy", Tail = "Short", Mat = "Glass" }, 30 },
		{ "SapphireBunny", "Sapphire Bunny", "Legendary", { Training = 1.2 }, { T = Q, C1 = c(40, 90, 230), C2 = c(160, 200, 255), Ears = "Long", Tail = "Puff", Mat = "Glass" }, 9 },
		{ "DiamondDragon", "Diamond Dragon", "Mythical", { Cash = 0.9, Luck = 0.9 }, { T = D, C1 = c(220, 245, 255), C2 = c(255, 255, 255), Mat = "Glass", X = { "Glow" } }, 1 },
	} }
egg { Id = "MegaGemEgg", Name = "Mega Gem Egg", World = 1, Currency = "Gems", Cost = 450, Scaling = true, Colors = { c(170, 80, 255), c(255, 220, 80) },
	PetList = {
		{ "AmethystFox", "Amethyst Fox", "Epic", { Range = 1.3 }, { T = Q, C1 = c(160, 80, 230), C2 = c(230, 200, 255), Ears = "Pointy", Tail = "Fluffy", Mat = "Glass" }, 60 },
		{ "TopazLion", "Topaz Lion", "Legendary", { Cash = 1.3 }, { T = Q, C1 = c(255, 190, 60), C2 = c(255, 240, 180), Ears = "Round", Tail = "Long", Mat = "Glass", X = { "Mane" } }, 30 },
		{ "OpalUnicorn", "Opal Unicorn", "Mythical", { Luck = 1.3 }, { T = Q, C1 = c(240, 240, 255), C2 = c(255, 180, 230), Ears = "Pointy", Tail = "Fluffy", Legs = 1.2, Horns = "Unicorn", Mat = "Glass", X = { "Mane" } }, 9 },
		{ "PrismaticDragon", "Prismatic Dragon", "Divine", { Cash = 1, Training = 1, Luck = 1 }, { T = D, C1 = c(255, 255, 255), C2 = c(120, 230, 255), Mat = "Glass", X = { "Rainbow", "Glow" } }, 1 },
	} }
egg { Id = "DivineGemEgg", Name = "Divine Gem Egg", World = 1, Currency = "Gems", Cost = 1500, Scaling = true, Colors = { c(255, 250, 220), c(255, 190, 40) },
	PetList = {
		{ "CelestialCat", "Celestial Cat", "Legendary", { Cash = 1.5 }, { T = Q, C1 = c(255, 250, 235), C2 = c(255, 210, 90), Ears = "Pointy", Tail = "Long", X = { "Halo", "Glow" } }, 60 },
		{ "ArchangelPup", "Archangel Pup", "Mythical", { Training = 1.5 }, { T = Q, C1 = c(255, 255, 255), C2 = c(255, 220, 120), Ears = "Floppy", Tail = "Fluffy", X = { "Wings", "Halo" } }, 30 },
		{ "DivineKirin", "Divine Kirin", "Divine", { Luck = 1.5, Range = 1 }, { T = Q, C1 = c(255, 230, 150), C2 = c(255, 255, 255), Ears = "Pointy", Tail = "Fluffy", Legs = 1.3, Neck = 0.7, Horns = "Unicorn", Mat = "Foil", X = { "Mane", "Glow" } }, 9 },
		{ "InfinityPhoenix", "Infinity Phoenix", "Secret", { Cash = 1.2, Luck = 1.2, Training = 1.2, Gems = 0.8 }, { T = B, C1 = c(255, 255, 255), C2 = c(255, 120, 230), Beak = c(255, 255, 255), Mat = "Neon", X = { "Crest", "FlameTail", "Rainbow", "Glow" } }, 1 },
	} }

------------------------------------------------------------------------------------------
function PetConfig.Get(id: string)
	return PetConfig.Pets[id]
end

function PetConfig.GetEgg(id: string)
	return PetConfig.Eggs[id]
end

function PetConfig.GetEggCost(eggDef): number
	if eggDef.Cost then
		return eggDef.Cost
	end
	local world = WorldConfig.Worlds[eggDef.World]
	local cost = world.NextCash * (eggDef.CostFrac or 0.01)
	local mag = 10 ^ math.max(0, math.floor(math.log10(cost)) - 1)
	return math.floor(cost / mag + 0.5) * mag
end

-- Returns a table of boost fractions for a pet instance { Cash = 0.25, ... }
function PetConfig.GetBoosts(def, tier, level, highestWorld)
	local w = def.EggWorld or 1
	if def.Scaling then
		w = highestWorld or 1
	end
	local base = (PetConfig.RarityBase[def.Rarity] or 0.1) * PetConfig.WorldScale(w)
	local tierMult = (PetConfig.Tiers[(tier or 0) + 1] or PetConfig.Tiers[1]).Mult
	local levelMult = 1 + ((level or 1) - 1) * PetConfig.LevelBonus
	local out = {}
	for boostType, weight in pairs(def.Boosts) do
		out[boostType] = base * weight * tierMult * levelMult
	end
	return out
end

-- total "power score" used for Equip Best and sorting
function PetConfig.GetScore(def, tier, level, highestWorld): number
	local total = 0
	for _, v in pairs(PetConfig.GetBoosts(def, tier, level, highestWorld)) do
		total += v
	end
	return total
end

return PetConfig
