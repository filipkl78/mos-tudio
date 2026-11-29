--!nonstrict
-- AnimalConfig: every animal that can be attracted by a thrown drink.
--
--   Zone      the field zone (1..6) where the animal starts to appear. A zone's spawn pool
--             contains animals of that zone (x1) and every earlier zone with a decaying
--             factor (ZoneDecay), so every species can always be found. Animals of the NEXT
--             zone can rarely appear too (x0.08). Secret/Cosmic/Infinity animals appear in
--             their zone and beyond.
--   IncomeMult multiplier on top of world IncomeScale * RarityIncome[rarity]
--   Trait     unique trait type; owning at least one of this species grants the bonus once
--   M         procedural model description (see Visual/ModelFactory)
--
-- Fusion tiers (5 identical -> next tier): Normal, Silver, Golden, Rainbow, Cosmic.

local WorldConfig = require(script.Parent.WorldConfig)

local AnimalConfig = {}

AnimalConfig.RarityIncome = {
	Common = 1, Uncommon = 2.6, Rare = 7, Epic = 20, Legendary = 60, Mythical = 190,
	Divine = 650, Secret = 2400, Cosmic = 7000, Infinity = 25000,
}

AnimalConfig.TraitValue = {
	Common = 0.01, Uncommon = 0.015, Rare = 0.02, Epic = 0.03, Legendary = 0.05, Mythical = 0.08,
	Divine = 0.12, Secret = 0.2, Cosmic = 0.25, Infinity = 0.5,
}

AnimalConfig.Traits = {
	Cash = { Name = "Golden Fur", Desc = "+%s Cash income" },
	Luck = { Name = "Lucky Charm", Desc = "+%s Luck" },
	Power = { Name = "Mighty Spirit", Desc = "+%s Training gains" },
	Distance = { Name = "Tailwind", Desc = "+%s Throw distance" },
	Gems = { Name = "Gem Sniffer", Desc = "+%s Gems from catches" },
	Crit = { Name = "Sharp Eye", Desc = "+%s Critical throw chance" },
	Value = { Name = "Treasure Hunter", Desc = "+%s Cash per throw" },
}

AnimalConfig.Tiers = {
	{ Index = 0, Name = "Normal", Mult = 1, Color = nil },
	{ Index = 1, Name = "Silver", Mult = 6, Color = Color3.fromRGB(215, 225, 240) },
	{ Index = 2, Name = "Golden", Mult = 40, Color = Color3.fromRGB(255, 200, 40) },
	{ Index = 3, Name = "Rainbow", Mult = 250, Color = Color3.fromRGB(255, 120, 220) },
	{ Index = 4, Name = "Cosmic", Mult = 1500, Color = Color3.fromRGB(110, 90, 255) },
}
AnimalConfig.MaxTier = 4
AnimalConfig.ZoneDecay = { 1, 0.6, 0.35, 0.2, 0.12, 0.07 }
AnimalConfig.FuseAmount = 5
AnimalConfig.SellSeconds = 30 -- sell value = income/s * SellSeconds

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

AnimalConfig.Animals = {}
AnimalConfig.Order = {}
AnimalConfig.ByWorld = {}

local function add(def)
	assert(AnimalConfig.Animals[def.Id] == nil, "duplicate animal " .. def.Id)
	def.IncomeMult = def.IncomeMult or 1
	def.Description = def.Description or ""
	AnimalConfig.Animals[def.Id] = def
	table.insert(AnimalConfig.Order, def.Id)
	local w = def.World or 0
	AnimalConfig.ByWorld[w] = AnimalConfig.ByWorld[w] or {}
	table.insert(AnimalConfig.ByWorld[w], def)
	return def
end

-- compact constructor: A(world, zone, id, name, rarity, incomeMult, trait, model, description)
local function A(world, zone, id, name, rarity, mult, trait, model, desc)
	return add({
		Id = id, Name = name, Rarity = rarity, World = world, Zone = zone,
		IncomeMult = mult, Trait = trait, M = model, Description = desc,
	})
end

------------------------------------------------------------------------------------------
-- WORLD 1 : GREEN PARADISE
------------------------------------------------------------------------------------------
A(1, 1, "Rabbit", "Rabbit", "Common", 1.0, "Distance", { T = "Quad", C1 = c(235, 235, 240), C2 = c(255, 190, 205), S = 0.7, Ears = "Long", Tail = "Puff", Legs = 0.6, Snout = 0.2 }, "Hops toward any drink in sight.")
A(1, 1, "Cat", "Cat", "Common", 1.1, "Luck", { T = "Quad", C1 = c(240, 160, 80), C2 = c(255, 240, 220), S = 0.75, Ears = "Pointy", Tail = "Long", Legs = 0.8, Snout = 0.2, X = { "Stripes" } }, "Curious, fluffy and always hungry.")
A(1, 2, "Dog", "Dog", "Common", 1.25, "Value", { T = "Quad", C1 = c(180, 125, 75), C2 = c(245, 225, 190), S = 0.9, Ears = "Floppy", Tail = "Short", Legs = 0.9, Snout = 0.6 }, "A loyal friend that fetches every bottle.")
A(1, 2, "Fox", "Fox", "Uncommon", 1.0, "Luck", { T = "Quad", C1 = c(240, 120, 40), C2 = c(255, 245, 235), S = 0.85, Ears = "Pointy", Tail = "Fluffy", Legs = 0.8, Snout = 0.7 }, "Clever and quick. Brings good luck.")
A(1, 3, "Deer", "Deer", "Uncommon", 1.15, "Distance", { T = "Quad", C1 = c(190, 130, 80), C2 = c(250, 235, 210), S = 1.1, Ears = "Small", Tail = "Puff", Legs = 1.4, Neck = 0.8, Snout = 0.5, Horns = "Antlers", X = { "Spots" } }, "Graceful runner of the meadows.")
A(1, 3, "Panda", "Panda", "Rare", 1.0, "Cash", { T = "Quad", C1 = c(245, 245, 245), C2 = c(30, 30, 35), S = 1.15, Ears = "Round", Tail = "Short", Legs = 0.7, Snout = 0.3, X = { "Patches" } }, "Lazy, round and worth a lot of cash.")
A(1, 4, "Monkey", "Monkey", "Rare", 1.15, "Crit", { T = "Biped", C1 = c(150, 100, 60), C2 = c(240, 200, 160), S = 0.9, Ears = "Round", Tail = "Long" }, "Swings through the trees for a sip.")
A(1, 4, "Wolf", "Wolf", "Epic", 1.0, "Power", { T = "Quad", C1 = c(120, 125, 135), C2 = c(225, 225, 230), S = 1.15, Ears = "Pointy", Tail = "Fluffy", Legs = 1.0, Snout = 0.8 }, "Leader of the forest pack.")
A(1, 5, "Owl", "Owl", "Epic", 1.15, "Gems", { T = "Bird", C1 = c(150, 110, 70), C2 = c(240, 220, 180), S = 0.9, Ears = "Tufts", Beak = c(255, 190, 60) }, "Sees every drink from miles away.")
A(1, 5, "Bear", "Bear", "Legendary", 1.0, "Power", { T = "Quad", C1 = c(120, 80, 50), C2 = c(200, 160, 120), S = 1.6, Ears = "Round", Tail = "Short", Legs = 0.9, Snout = 0.5 }, "The mighty king of Green Paradise.")
A(1, 6, "Tiger", "Tiger", "Mythical", 1.0, "Crit", { T = "Quad", C1 = c(255, 140, 30), C2 = c(255, 250, 240), C3 = c(30, 25, 25), S = 1.45, Ears = "Round", Tail = "Long", Legs = 1.0, Snout = 0.5, X = { "Stripes" } }, "A rare predator that only appears at The Edge.")
A(1, 4, "CloverUnicorn", "Clover Unicorn", "Secret", 1.0, "Luck", { T = "Quad", C1 = c(220, 255, 220), C2 = c(90, 220, 110), C3 = c(255, 230, 120), S = 1.3, Ears = "Pointy", Tail = "Fluffy", Legs = 1.3, Neck = 0.9, Snout = 0.6, Horns = "Unicorn", X = { "Mane", "Glow" } }, "A legendary four-leaf unicorn. Almost nobody has seen one.")

------------------------------------------------------------------------------------------
-- WORLD 2 : TROPICAL ISLAND
------------------------------------------------------------------------------------------
A(2, 1, "Crab", "Crab", "Common", 1.0, "Value", { T = "Bug", C1 = c(240, 70, 50), C2 = c(255, 180, 140), S = 0.7, X = { "Claws" } }, "Scuttles sideways toward spilled drinks.")
A(2, 1, "Seagull", "Seagull", "Common", 1.1, "Distance", { T = "Bird", C1 = c(245, 245, 250), C2 = c(150, 155, 165), S = 0.8, Beak = c(255, 200, 60) }, "Steals anything that flies.")
A(2, 2, "Turtle", "Turtle", "Common", 1.25, "Cash", { T = "Quad", C1 = c(120, 190, 90), C2 = c(90, 140, 60), S = 0.85, Ears = "None", Tail = "Short", Legs = 0.4, Snout = 0.3, X = { "Shell" } }, "Slow but very valuable.")
A(2, 2, "Flamingo", "Flamingo", "Uncommon", 1.0, "Luck", { T = "Bird", C1 = c(255, 130, 170), C2 = c(255, 190, 210), S = 1.1, Legs = 2.2, Neck = 1.2, Beak = c(40, 40, 40) }, "Stands on one leg next to the drink.")
A(2, 3, "Parrot", "Parrot", "Uncommon", 1.15, "Gems", { T = "Bird", C1 = c(230, 40, 40), C2 = c(40, 140, 255), C3 = c(255, 220, 40), S = 0.8, Beak = c(60, 60, 60), X = { "Crest" } }, "Repeats 'DRINK! DRINK!'")
A(2, 3, "Toucan", "Toucan", "Rare", 1.0, "Value", { T = "Bird", C1 = c(30, 30, 35), C2 = c(255, 250, 230), S = 0.85, Beak = c(255, 150, 30), X = { "BigBeak" } }, "Its huge beak can hold a whole juice box.")
A(2, 4, "Dolphin", "Dolphin", "Rare", 1.15, "Distance", { T = "Fish", C1 = c(110, 150, 200), C2 = c(220, 230, 240), S = 1.2, X = { "DorsalFin" } }, "Jumps out of the waves for a splash.")
A(2, 4, "CoconutMonkey", "Coconut Monkey", "Epic", 1.0, "Crit", { T = "Biped", C1 = c(130, 85, 50), C2 = c(230, 200, 160), S = 0.95, Ears = "Round", Tail = "Long", X = { "CoconutHat" } }, "Wears a coconut helmet. Very proud of it.")
A(2, 5, "Shark", "Shark", "Epic", 1.15, "Power", { T = "Fish", C1 = c(110, 120, 140), C2 = c(235, 235, 240), S = 1.5, X = { "DorsalFin", "Teeth" } }, "Smells drinks from 3 kilometers away.")
A(2, 5, "MantaRay", "Manta Ray", "Legendary", 1.0, "Luck", { T = "Fish", C1 = c(40, 50, 80), C2 = c(230, 235, 245), S = 1.6, X = { "Ray" } }, "Glides gracefully over the reef.")
A(2, 6, "GoldenSeahorse", "Golden Seahorse", "Mythical", 1.0, "Cash", { T = "Fish", C1 = c(255, 200, 50), C2 = c(255, 240, 160), S = 1.0, X = { "Seahorse", "Glow" } }, "Shines like treasure under the sea.")
A(2, 4, "IslandKraken", "Island Kraken", "Secret", 1.0, "Power", { T = "Blob", C1 = c(150, 60, 190), C2 = c(255, 160, 220), S = 1.7, X = { "Tentacles", "Glow" } }, "The terror of the deep. Loves tropical juice.")

------------------------------------------------------------------------------------------
-- WORLD 3 : WILD JUNGLE
------------------------------------------------------------------------------------------
A(3, 1, "Frog", "Frog", "Common", 1.0, "Distance", { T = "Quad", C1 = c(90, 200, 70), C2 = c(220, 240, 150), S = 0.6, Ears = "None", Tail = "None", Legs = 0.45, Snout = 0.1, X = { "BigEyes" } }, "Leaps huge distances.")
A(3, 1, "Lemur", "Lemur", "Common", 1.1, "Luck", { T = "Quad", C1 = c(150, 150, 160), C2 = c(250, 250, 250), S = 0.7, Ears = "Round", Tail = "Ringed", Legs = 0.8, Snout = 0.4, X = { "BigEyes" } }, "Its ringed tail is a sign of luck.")
A(3, 2, "Python", "Python", "Common", 1.25, "Crit", { T = "Serpent", C1 = c(120, 160, 60), C2 = c(220, 210, 120), S = 1.0, X = { "Spots" } }, "Coils around the drink and refuses to let go.")
A(3, 2, "Sloth", "Sloth", "Uncommon", 1.0, "Cash", { T = "Biped", C1 = c(160, 130, 100), C2 = c(230, 210, 180), S = 0.9, Ears = "None", Tail = "None", X = { "Mask" } }, "Takes forever to arrive. Worth the wait.")
A(3, 3, "Chameleon", "Chameleon", "Uncommon", 1.15, "Gems", { T = "Quad", C1 = c(60, 220, 120), C2 = c(255, 200, 60), S = 0.7, Ears = "None", Tail = "Curl", Legs = 0.6, Snout = 0.3, X = { "BigEyes", "Crest" } }, "Changes color to match the drink.")
A(3, 3, "Jaguar", "Jaguar", "Rare", 1.0, "Crit", { T = "Quad", C1 = c(240, 180, 70), C2 = c(255, 240, 210), C3 = c(60, 40, 20), S = 1.2, Ears = "Round", Tail = "Long", Legs = 1.0, Snout = 0.5, X = { "Spots" } }, "The silent hunter of the jungle.")
A(3, 4, "Gorilla", "Gorilla", "Rare", 1.15, "Power", { T = "Biped", C1 = c(50, 50, 55), C2 = c(110, 110, 115), S = 1.5, Ears = "Round", Tail = "None" }, "Can throw drinks back even further.")
A(3, 4, "Elephant", "Elephant", "Epic", 1.0, "Cash", { T = "Quad", C1 = c(150, 150, 160), C2 = c(200, 200, 205), S = 1.9, Ears = "Big", Tail = "Thin", Legs = 1.1, Snout = 0.2, X = { "Trunk", "Tusks" } }, "Drinks the whole bottle in one go.")
A(3, 5, "Rhino", "Rhino", "Epic", 1.15, "Distance", { T = "Quad", C1 = c(130, 130, 140), C2 = c(170, 170, 175), S = 1.7, Ears = "Small", Tail = "Thin", Legs = 0.9, Snout = 0.6, Horns = "Rhino" }, "Charges straight at the drink.")
A(3, 5, "ShadowPanther", "Shadow Panther", "Legendary", 1.0, "Crit", { T = "Quad", C1 = c(25, 20, 35), C2 = c(60, 40, 90), C3 = c(190, 80, 255), S = 1.35, Ears = "Round", Tail = "Long", Legs = 1.0, Snout = 0.5, X = { "GlowEyes", "Glow" } }, "Only its glowing eyes betray it.")
A(3, 6, "EmeraldJaguar", "Emerald Jaguar", "Mythical", 1.0, "Luck", { T = "Quad", C1 = c(40, 220, 120), C2 = c(200, 255, 220), C3 = c(10, 120, 60), S = 1.4, Ears = "Round", Tail = "Long", Legs = 1.0, Snout = 0.5, Mat = "Glass", X = { "Spots", "Glow" } }, "A living gemstone of the ancient temple.")
A(3, 4, "TempleGuardian", "Temple Guardian", "Secret", 1.0, "Power", { T = "Quad", C1 = c(150, 150, 130), C2 = c(90, 200, 120), C3 = c(255, 220, 80), S = 1.8, Ears = "Pointy", Tail = "Long", Legs = 1.1, Snout = 0.4, Mat = "Stone", X = { "Crown", "GlowEyes", "Glow" } }, "A stone beast awakened by an ancient drink.")

------------------------------------------------------------------------------------------
-- WORLD 4 : FROZEN KINGDOM
------------------------------------------------------------------------------------------
A(4, 1, "Penguin", "Penguin", "Common", 1.0, "Value", { T = "Biped", C1 = c(30, 30, 40), C2 = c(250, 250, 250), S = 0.7, Ears = "None", Tail = "None", Beak = c(255, 170, 40) }, "Slides in on its belly.")
A(4, 1, "ArcticFox", "Arctic Fox", "Common", 1.1, "Luck", { T = "Quad", C1 = c(245, 248, 255), C2 = c(220, 230, 245), S = 0.8, Ears = "Pointy", Tail = "Fluffy", Legs = 0.8, Snout = 0.6 }, "Invisible in the snow.")
A(4, 2, "SnowHare", "Snow Hare", "Common", 1.25, "Distance", { T = "Quad", C1 = c(250, 250, 255), C2 = c(200, 220, 240), S = 0.75, Ears = "Long", Tail = "Puff", Legs = 0.7, Snout = 0.2 }, "Bounces through snowdrifts.")
A(4, 2, "Seal", "Seal", "Uncommon", 1.0, "Cash", { T = "Fish", C1 = c(150, 160, 175), C2 = c(210, 215, 225), S = 1.0, X = { "Flippers" } }, "Claps for every perfect throw.")
A(4, 3, "Reindeer", "Reindeer", "Uncommon", 1.15, "Distance", { T = "Quad", C1 = c(150, 100, 70), C2 = c(240, 230, 220), S = 1.2, Ears = "Small", Tail = "Puff", Legs = 1.3, Neck = 0.8, Snout = 0.5, Horns = "Antlers" }, "Pulls sleighs full of drinks.")
A(4, 3, "PolarBear", "Polar Bear", "Rare", 1.0, "Power", { T = "Quad", C1 = c(245, 245, 240), C2 = c(220, 220, 215), S = 1.6, Ears = "Round", Tail = "Short", Legs = 0.9, Snout = 0.5 }, "The strongest swimmer of the north.")
A(4, 4, "SnowOwl", "Snow Owl", "Rare", 1.15, "Gems", { T = "Bird", C1 = c(250, 250, 255), C2 = c(200, 210, 220), S = 0.9, Ears = "Tufts", Beak = c(60, 60, 60) }, "Watches the frozen field silently.")
A(4, 4, "Walrus", "Walrus", "Epic", 1.0, "Cash", { T = "Fish", C1 = c(160, 110, 80), C2 = c(200, 160, 130), S = 1.5, X = { "Flippers", "Tusks" } }, "Huge, heavy and worth a fortune.")
A(4, 5, "Yeti", "Yeti", "Epic", 1.15, "Power", { T = "Biped", C1 = c(240, 245, 255), C2 = c(140, 180, 230), S = 1.7, Ears = "None", Tail = "None", X = { "Horns" } }, "They said it wasn't real.")
A(4, 5, "CrystalWolf", "Crystal Wolf", "Legendary", 1.0, "Crit", { T = "Quad", C1 = c(150, 230, 255), C2 = c(230, 250, 255), S = 1.3, Ears = "Pointy", Tail = "Fluffy", Legs = 1.0, Snout = 0.8, Mat = "Glass", X = { "Spikes", "Glow" } }, "Made of living ice crystal.")
A(4, 6, "FrostMammoth", "Frost Mammoth", "Mythical", 1.0, "Cash", { T = "Quad", C1 = c(140, 100, 80), C2 = c(200, 230, 255), S = 2.1, Ears = "Small", Tail = "Thin", Legs = 1.1, Snout = 0.2, X = { "Trunk", "Tusks", "Fur" } }, "An ancient giant frozen in time.")
A(4, 4, "AuroraSpirit", "Aurora Spirit", "Secret", 1.0, "Luck", { T = "Quad", C1 = c(120, 255, 200), C2 = c(200, 120, 255), S = 1.4, Ears = "Pointy", Tail = "Fluffy", Legs = 1.2, Neck = 0.6, Snout = 0.6, Mat = "Neon", X = { "Halo", "Glow" } }, "Born from the northern lights.")

------------------------------------------------------------------------------------------
-- WORLD 5 : CANDY LAND
------------------------------------------------------------------------------------------
A(5, 1, "GummyBear", "Gummy Bear", "Common", 1.0, "Value", { T = "Biped", C1 = c(255, 60, 70), C2 = c(255, 120, 120), S = 0.8, Ears = "Round", Tail = "None", Mat = "Glass" }, "Chewy and adorable.")
A(5, 1, "CandyCat", "Candy Cat", "Common", 1.1, "Luck", { T = "Quad", C1 = c(255, 170, 210), C2 = c(255, 255, 255), S = 0.75, Ears = "Pointy", Tail = "Long", Legs = 0.8, Snout = 0.2, X = { "Stripes" } }, "Striped like a candy cane.")
A(5, 2, "MarshmallowSheep", "Marshmallow Sheep", "Common", 1.25, "Cash", { T = "Quad", C1 = c(255, 250, 245), C2 = c(255, 210, 230), S = 1.0, Ears = "Floppy", Tail = "Puff", Legs = 0.6, Snout = 0.3, X = { "Wool" } }, "Soft, sweet and very fluffy.")
A(5, 2, "CookieDog", "Cookie Dog", "Uncommon", 1.0, "Value", { T = "Quad", C1 = c(200, 150, 90), C2 = c(90, 50, 30), S = 0.9, Ears = "Floppy", Tail = "Short", Legs = 0.9, Snout = 0.6, X = { "Spots" } }, "Its spots are chocolate chips.")
A(5, 3, "CupcakeBunny", "Cupcake Bunny", "Uncommon", 1.15, "Distance", { T = "Quad", C1 = c(255, 200, 230), C2 = c(255, 120, 180), S = 0.8, Ears = "Long", Tail = "Puff", Legs = 0.6, Snout = 0.2, X = { "Cherry" } }, "Has a cherry on top.")
A(5, 3, "JellyFox", "Jelly Fox", "Rare", 1.0, "Luck", { T = "Quad", C1 = c(80, 170, 255), C2 = c(180, 220, 255), S = 0.9, Ears = "Pointy", Tail = "Fluffy", Legs = 0.8, Snout = 0.7, Mat = "Glass" }, "Wobbles when it walks.")
A(5, 4, "ChocolateMoose", "Chocolate Moose", "Rare", 1.15, "Power", { T = "Quad", C1 = c(110, 65, 35), C2 = c(200, 150, 100), S = 1.5, Ears = "Small", Tail = "Short", Legs = 1.3, Neck = 0.6, Snout = 0.6, Horns = "Antlers" }, "100% dark chocolate.")
A(5, 4, "SprinkleDragon", "Sprinkle Dragon", "Epic", 1.0, "Crit", { T = "Dragon", C1 = c(255, 150, 220), C2 = c(255, 255, 200), S = 1.3, X = { "Spots" } }, "Breathes rainbow sprinkles.")
A(5, 5, "LollipopUnicorn", "Lollipop Unicorn", "Epic", 1.15, "Gems", { T = "Quad", C1 = c(255, 255, 255), C2 = c(255, 120, 200), C3 = c(120, 220, 255), S = 1.2, Ears = "Pointy", Tail = "Fluffy", Legs = 1.2, Neck = 0.8, Snout = 0.6, Horns = "Unicorn", X = { "Mane" } }, "Its horn is a swirly lollipop.")
A(5, 5, "CottonCandyUnicorn", "Cotton Candy Unicorn", "Legendary", 1.0, "Luck", { T = "Quad", C1 = c(255, 180, 230), C2 = c(160, 220, 255), C3 = c(255, 240, 120), S = 1.35, Ears = "Pointy", Tail = "Fluffy", Legs = 1.2, Neck = 0.8, Snout = 0.6, Horns = "Unicorn", X = { "Mane", "Wings", "Glow" } }, "Flies on wings of spun sugar.")
A(5, 6, "RainbowGummyWhale", "Rainbow Gummy Whale", "Mythical", 1.0, "Cash", { T = "Fish", C1 = c(255, 90, 160), C2 = c(120, 220, 255), S = 2.0, Mat = "Glass", X = { "Whale", "Rainbow" } }, "The biggest gummy in the world.")
A(5, 6, "SugarGolem", "Sugar Golem", "Divine", 1.0, "Power", { T = "Biped", C1 = c(255, 230, 240), C2 = c(255, 100, 170), S = 1.9, Ears = "None", Tail = "None", X = { "Crystals", "Glow" } }, "A colossus of crystallized sugar.")
A(5, 4, "SugarOverlord", "Sugar Overlord", "Secret", 1.0, "Cash", { T = "Biped", C1 = c(255, 80, 160), C2 = c(255, 240, 120), S = 1.6, Ears = "Round", Tail = "None", X = { "Crown", "Cape", "Glow" } }, "Rules Candy Land from the Gingerbread Vault.")

------------------------------------------------------------------------------------------
-- WORLD 6 : DESERT EMPIRE
------------------------------------------------------------------------------------------
A(6, 1, "Camel", "Camel", "Common", 1.0, "Value", { T = "Quad", C1 = c(210, 170, 110), C2 = c(240, 210, 160), S = 1.3, Ears = "Small", Tail = "Thin", Legs = 1.4, Neck = 1.0, Snout = 0.6, X = { "Hump" } }, "Never thirsty. Still wants your drink.")
A(6, 1, "Scorpion", "Scorpion", "Common", 1.1, "Crit", { T = "Bug", C1 = c(200, 120, 40), C2 = c(150, 80, 30), S = 0.8, X = { "Claws", "Stinger" } }, "Pinches the bottle open.")
A(6, 2, "Meerkat", "Meerkat", "Common", 1.25, "Luck", { T = "Biped", C1 = c(210, 170, 120), C2 = c(240, 220, 180), S = 0.65, Ears = "Small", Tail = "Thin", X = { "Mask" } }, "Always on lookout duty.")
A(6, 2, "FennecFox", "Fennec Fox", "Uncommon", 1.0, "Distance", { T = "Quad", C1 = c(240, 210, 160), C2 = c(255, 245, 230), S = 0.7, Ears = "Huge", Tail = "Fluffy", Legs = 0.8, Snout = 0.5 }, "Hears a bottle open from a kilometer away.")
A(6, 3, "Cobra", "Cobra", "Uncommon", 1.15, "Crit", { T = "Serpent", C1 = c(190, 150, 70), C2 = c(240, 220, 150), S = 1.0, X = { "Hood" } }, "Dances to the sound of fizz.")
A(6, 3, "Vulture", "Vulture", "Rare", 1.0, "Gems", { T = "Bird", C1 = c(70, 55, 50), C2 = c(255, 200, 200), S = 1.1, Beak = c(220, 200, 150), X = { "BaldHead" } }, "Circles over every throw.")
A(6, 4, "DesertLion", "Desert Lion", "Rare", 1.15, "Power", { T = "Quad", C1 = c(220, 170, 90), C2 = c(250, 230, 190), C3 = c(150, 90, 40), S = 1.5, Ears = "Round", Tail = "Long", Legs = 1.0, Snout = 0.5, X = { "Mane" } }, "King of the dunes.")
A(6, 4, "SphinxCat", "Sphinx Cat", "Epic", 1.0, "Luck", { T = "Quad", C1 = c(230, 190, 120), C2 = c(60, 120, 220), C3 = c(255, 210, 60), S = 1.1, Ears = "Big", Tail = "Long", Legs = 0.9, Snout = 0.2, X = { "Headdress" } }, "Asks a riddle before drinking.")
A(6, 5, "ScarabBeetle", "Scarab Beetle", "Epic", 1.15, "Cash", { T = "Bug", C1 = c(40, 120, 200), C2 = c(255, 200, 60), S = 0.95, Mat = "Metal", X = { "Horns" } }, "A shiny sacred beetle.")
A(6, 5, "AnubisJackal", "Anubis Jackal", "Legendary", 1.0, "Power", { T = "Quad", C1 = c(30, 30, 35), C2 = c(255, 200, 60), S = 1.3, Ears = "Huge", Tail = "Thin", Legs = 1.2, Neck = 0.5, Snout = 0.9, X = { "Collar", "GlowEyes" } }, "Guardian of the pharaoh's tomb.")
A(6, 6, "GoldenGriffin", "Golden Griffin", "Mythical", 1.0, "Distance", { T = "Quad", C1 = c(255, 200, 60), C2 = c(255, 245, 210), C3 = c(255, 160, 40), S = 1.6, Ears = "Tufts", Tail = "Long", Legs = 1.0, Snout = 0.3, Beak = c(255, 220, 90), X = { "Wings", "Glow" } }, "Half eagle, half lion, all gold.")
A(6, 6, "SunSerpent", "Sun Serpent", "Divine", 1.0, "Crit", { T = "Serpent", C1 = c(255, 220, 80), C2 = c(255, 140, 40), S = 1.5, Mat = "Neon", X = { "Hood", "Halo" } }, "Worshipped by the ancient empire.")
A(6, 4, "PharaohScarab", "Pharaoh Scarab", "Secret", 1.0, "Gems", { T = "Bug", C1 = c(255, 210, 60), C2 = c(30, 80, 200), S = 1.4, Mat = "Metal", X = { "Crown", "Glow" } }, "Holds the key to the pharaoh's riches.")

------------------------------------------------------------------------------------------
-- WORLD 7 : VOLCANO WORLD
------------------------------------------------------------------------------------------
A(7, 1, "LavaLizard", "Lava Lizard", "Common", 1.0, "Distance", { T = "Quad", C1 = c(200, 60, 30), C2 = c(255, 160, 50), S = 0.7, Ears = "None", Tail = "Long", Legs = 0.45, Snout = 0.5, X = { "Spikes" } }, "Basks on hot rocks.")
A(7, 1, "FireSalamander", "Fire Salamander", "Common", 1.1, "Crit", { T = "Quad", C1 = c(30, 30, 30), C2 = c(255, 170, 30), S = 0.7, Ears = "None", Tail = "Long", Legs = 0.45, Snout = 0.4, X = { "Spots" } }, "Its spots glow like embers.")
A(7, 2, "AshBat", "Ash Bat", "Common", 1.25, "Luck", { T = "Bird", C1 = c(70, 65, 70), C2 = c(150, 80, 80), S = 0.7, Ears = "Pointy", Beak = c(70, 65, 70), X = { "BatWings" } }, "Swarms through volcanic smoke.")
A(7, 2, "MagmaToad", "Magma Toad", "Uncommon", 1.0, "Cash", { T = "Quad", C1 = c(120, 40, 30), C2 = c(255, 120, 40), S = 0.8, Ears = "None", Tail = "None", Legs = 0.45, Snout = 0.1, X = { "BigEyes", "Cracks" } }, "Burps fireballs.")
A(7, 3, "ObsidianBoar", "Obsidian Boar", "Uncommon", 1.15, "Power", { T = "Quad", C1 = c(30, 25, 35), C2 = c(255, 110, 40), S = 1.1, Ears = "Small", Tail = "Thin", Legs = 0.7, Snout = 0.6, X = { "Tusks", "Cracks" } }, "Hard as volcanic glass.")
A(7, 3, "FireFox", "Fire Fox", "Rare", 1.0, "Distance", { T = "Quad", C1 = c(255, 90, 30), C2 = c(255, 220, 120), S = 0.9, Ears = "Pointy", Tail = "Flame", Legs = 0.8, Snout = 0.7, X = { "Glow" } }, "Its tail is a living flame.")
A(7, 4, "InfernoWolf", "Inferno Wolf", "Rare", 1.15, "Crit", { T = "Quad", C1 = c(80, 20, 20), C2 = c(255, 100, 30), S = 1.25, Ears = "Pointy", Tail = "Flame", Legs = 1.0, Snout = 0.8, X = { "GlowEyes", "Cracks" } }, "Howls at the lava moon.")
A(7, 4, "LavaGolem", "Lava Golem", "Epic", 1.0, "Power", { T = "Biped", C1 = c(50, 40, 40), C2 = c(255, 110, 30), S = 1.8, Ears = "None", Tail = "None", X = { "Cracks", "Glow" } }, "Molten rock that walks.")
A(7, 5, "MagmaRhino", "Magma Rhino", "Epic", 1.15, "Cash", { T = "Quad", C1 = c(60, 45, 45), C2 = c(255, 120, 30), S = 1.8, Ears = "Small", Tail = "Thin", Legs = 0.9, Snout = 0.6, Horns = "Rhino", X = { "Cracks" } }, "Charges through rivers of lava.")
A(7, 5, "Phoenix", "Phoenix", "Legendary", 1.0, "Luck", { T = "Bird", C1 = c(255, 110, 30), C2 = c(255, 220, 60), S = 1.3, Beak = c(255, 230, 120), Mat = "Neon", X = { "Crest", "FlameTail", "Glow" } }, "Reborn from its own ashes.")
A(7, 6, "VolcanoDragon", "Volcano Dragon", "Mythical", 1.0, "Power", { T = "Dragon", C1 = c(180, 30, 20), C2 = c(255, 170, 40), S = 1.9, X = { "Spikes", "Glow" } }, "Sleeps inside the largest volcano.")
A(7, 6, "MoltenTitan", "Molten Titan", "Divine", 1.0, "Cash", { T = "Biped", C1 = c(40, 30, 30), C2 = c(255, 160, 40), S = 2.2, Ears = "None", Tail = "None", X = { "Cracks", "Crown", "Glow" } }, "The volcano itself in living form.")
A(7, 4, "CoreLeviathan", "Core Leviathan", "Secret", 1.0, "Distance", { T = "Serpent", C1 = c(255, 80, 10), C2 = c(255, 220, 80), S = 2.0, Mat = "Neon", X = { "Spikes", "Glow" } }, "Swims through the molten core of the world.")

------------------------------------------------------------------------------------------
-- WORLD 8 : CYBER CITY
------------------------------------------------------------------------------------------
A(8, 1, "RoboPup", "Robo Pup", "Common", 1.0, "Value", { T = "Quad", C1 = c(170, 175, 190), C2 = c(0, 230, 255), S = 0.85, Ears = "Pointy", Tail = "Short", Legs = 0.8, Snout = 0.5, Mat = "Metal", X = { "Antenna" } }, "Beep boop. Wants juice.")
A(8, 1, "CyberCat", "Cyber Cat", "Common", 1.1, "Luck", { T = "Quad", C1 = c(60, 60, 80), C2 = c(255, 0, 200), S = 0.75, Ears = "Pointy", Tail = "Long", Legs = 0.8, Snout = 0.2, Mat = "Metal", X = { "Visor" } }, "Nine lives, all backed up to the cloud.")
A(8, 2, "DroneBird", "Drone Bird", "Common", 1.25, "Distance", { T = "Bird", C1 = c(200, 205, 215), C2 = c(0, 255, 160), S = 0.8, Beak = c(80, 80, 90), Mat = "Metal", X = { "Propeller" } }, "Delivers drinks by air.")
A(8, 2, "NeonBunny", "Neon Bunny", "Uncommon", 1.0, "Gems", { T = "Quad", C1 = c(255, 60, 200), C2 = c(0, 230, 255), S = 0.75, Ears = "Long", Tail = "Puff", Legs = 0.6, Snout = 0.2, Mat = "Neon" }, "Glows brighter after every sip.")
A(8, 3, "MechaFox", "Mecha Fox", "Uncommon", 1.15, "Crit", { T = "Quad", C1 = c(255, 140, 40), C2 = c(60, 60, 70), S = 0.9, Ears = "Pointy", Tail = "Fluffy", Legs = 0.8, Snout = 0.7, Mat = "Metal", X = { "Visor" } }, "Calculates the perfect drink trajectory.")
A(8, 3, "CircuitPanda", "Circuit Panda", "Rare", 1.0, "Cash", { T = "Quad", C1 = c(230, 235, 240), C2 = c(20, 30, 40), C3 = c(0, 255, 120), S = 1.15, Ears = "Round", Tail = "Short", Legs = 0.7, Snout = 0.3, Mat = "Metal", X = { "Patches", "Circuits" } }, "Runs on bamboo-powered batteries.")
A(8, 4, "LaserTiger", "Laser Tiger", "Rare", 1.15, "Crit", { T = "Quad", C1 = c(40, 40, 60), C2 = c(255, 40, 120), C3 = c(255, 40, 120), S = 1.35, Ears = "Round", Tail = "Long", Legs = 1.0, Snout = 0.5, Mat = "Metal", X = { "Stripes", "GlowEyes" } }, "Its stripes are lasers.")
A(8, 4, "MechGorilla", "Mech Gorilla", "Epic", 1.0, "Power", { T = "Biped", C1 = c(80, 85, 100), C2 = c(0, 200, 255), S = 1.7, Ears = "None", Tail = "None", Mat = "Metal", X = { "Visor", "Circuits" } }, "Titanium fists. Gentle heart.")
A(8, 5, "HoloShark", "Holo Shark", "Epic", 1.15, "Distance", { T = "Fish", C1 = c(0, 200, 255), C2 = c(150, 240, 255), S = 1.5, Mat = "Glass", X = { "DorsalFin", "Glow" } }, "Swims through the air as a hologram.")
A(8, 5, "HologramDeer", "Hologram Deer", "Legendary", 1.0, "Luck", { T = "Quad", C1 = c(0, 255, 230), C2 = c(180, 255, 255), S = 1.2, Ears = "Small", Tail = "Puff", Legs = 1.4, Neck = 0.8, Snout = 0.5, Horns = "Antlers", Mat = "Glass", X = { "Glow" } }, "A beautiful glitch in the system.")
A(8, 6, "CyberDragon", "Cyber Dragon", "Mythical", 1.0, "Crit", { T = "Dragon", C1 = c(60, 70, 90), C2 = c(0, 255, 230), S = 1.9, Mat = "Metal", X = { "Circuits", "Glow" } }, "Version 9.0 of the legendary dragon.")
A(8, 6, "QuantumOwl", "Quantum Owl", "Divine", 1.0, "Gems", { T = "Bird", C1 = c(120, 60, 255), C2 = c(0, 255, 255), S = 1.2, Ears = "Tufts", Beak = c(255, 255, 255), Mat = "Neon", X = { "Halo", "Glow" } }, "Exists in all branches of the city at once.")
A(8, 6, "MainframeTitan", "Mainframe Titan", "Cosmic", 1.0, "Cash", { T = "Biped", C1 = c(30, 30, 40), C2 = c(0, 255, 200), S = 2.3, Ears = "None", Tail = "None", Mat = "Metal", X = { "Circuits", "Visor", "Glow" } }, "The city's supercomputer, awakened.")
A(8, 4, "GlitchEntity", "Glitch Entity", "Secret", 1.0, "Crit", { T = "Blob", C1 = c(0, 255, 120), C2 = c(255, 0, 200), S = 1.5, Mat = "Neon", X = { "Glitch", "Glow" } }, "ERROR: ANIMAL NOT FOUND")

------------------------------------------------------------------------------------------
-- WORLD 9 : GALAXY WORLD
------------------------------------------------------------------------------------------
A(9, 1, "StarBunny", "Star Bunny", "Common", 1.0, "Distance", { T = "Quad", C1 = c(180, 150, 255), C2 = c(255, 240, 150), S = 0.75, Ears = "Long", Tail = "Puff", Legs = 0.6, Snout = 0.2, X = { "Stars" } }, "Hops between asteroids.")
A(9, 1, "MoonCat", "Moon Cat", "Common", 1.1, "Luck", { T = "Quad", C1 = c(200, 200, 215), C2 = c(140, 140, 160), S = 0.75, Ears = "Pointy", Tail = "Long", Legs = 0.8, Snout = 0.2, X = { "Crescent" } }, "Lives on the dark side of the moon.")
A(9, 2, "CometBird", "Comet Bird", "Common", 1.25, "Distance", { T = "Bird", C1 = c(120, 200, 255), C2 = c(255, 255, 255), S = 0.85, Beak = c(255, 230, 120), X = { "FlameTail", "Glow" } }, "Leaves a trail of stardust.")
A(9, 2, "NebulaFox", "Nebula Fox", "Uncommon", 1.0, "Gems", { T = "Quad", C1 = c(200, 90, 255), C2 = c(255, 140, 220), S = 0.9, Ears = "Pointy", Tail = "Fluffy", Legs = 0.8, Snout = 0.7, X = { "Stars", "Glow" } }, "Made of colourful star clouds.")
A(9, 3, "AstroPup", "Astro Pup", "Uncommon", 1.15, "Value", { T = "Quad", C1 = c(240, 240, 245), C2 = c(255, 130, 40), S = 0.9, Ears = "Floppy", Tail = "Short", Legs = 0.8, Snout = 0.5, X = { "Helmet" } }, "First dog to throw a drink in space.")
A(9, 3, "CelestialDeer", "Celestial Deer", "Rare", 1.0, "Luck", { T = "Quad", C1 = c(240, 245, 255), C2 = c(120, 180, 255), S = 1.2, Ears = "Small", Tail = "Puff", Legs = 1.4, Neck = 0.8, Snout = 0.5, Horns = "Antlers", X = { "Stars", "Glow" } }, "Its antlers hold constellations.")
A(9, 4, "MeteorWolf", "Meteor Wolf", "Rare", 1.15, "Power", { T = "Quad", C1 = c(70, 60, 80), C2 = c(255, 150, 60), S = 1.25, Ears = "Pointy", Tail = "Flame", Legs = 1.0, Snout = 0.8, Mat = "Stone", X = { "Cracks" } }, "Crashed down from the sky.")
A(9, 4, "GalaxyWhale", "Galaxy Whale", "Epic", 1.0, "Cash", { T = "Fish", C1 = c(60, 40, 150), C2 = c(150, 120, 255), S = 2.3, X = { "Whale", "Stars", "Glow" } }, "Swims through the cosmos.")
A(9, 5, "SaturnTurtle", "Saturn Turtle", "Epic", 1.15, "Cash", { T = "Quad", C1 = c(230, 200, 140), C2 = c(200, 160, 100), S = 1.3, Ears = "None", Tail = "Short", Legs = 0.4, Snout = 0.3, X = { "Shell", "Rings" } }, "Carries a planet on its back.")
A(9, 5, "VoidSerpent", "Void Serpent", "Legendary", 1.0, "Crit", { T = "Serpent", C1 = c(20, 10, 40), C2 = c(160, 60, 255), S = 1.8, Mat = "Neon", X = { "Stars", "Glow" } }, "Slithers between dimensions.")
A(9, 6, "SupernovaPhoenix", "Supernova Phoenix", "Mythical", 1.0, "Luck", { T = "Bird", C1 = c(255, 240, 160), C2 = c(255, 90, 60), S = 1.5, Beak = c(255, 255, 255), Mat = "Neon", X = { "Crest", "FlameTail", "Glow" } }, "Explodes with light when it lands.")
A(9, 6, "CosmicDragon", "Cosmic Dragon", "Divine", 1.0, "Distance", { T = "Dragon", C1 = c(40, 60, 180), C2 = c(120, 230, 255), S = 2.0, X = { "Stars", "Glow" } }, "Guardian of the galactic core.")
A(9, 6, "GalacticEmperor", "Galactic Emperor", "Cosmic", 1.0, "Power", { T = "Biped", C1 = c(60, 30, 120), C2 = c(255, 220, 100), S = 2.0, Ears = "Pointy", Tail = "None", X = { "Crown", "Cape", "Stars", "Glow" } }, "Rules every star you can see.")
A(9, 4, "BlackHoleBeast", "Black Hole Beast", "Secret", 1.0, "Gems", { T = "Blob", C1 = c(10, 5, 20), C2 = c(255, 140, 40), S = 1.8, Mat = "Neon", X = { "Rings", "Glow" } }, "Swallows drinks... and light itself.")

------------------------------------------------------------------------------------------
-- WORLD 10 : DIVINE REALM
------------------------------------------------------------------------------------------
A(10, 1, "AngelBunny", "Angel Bunny", "Common", 1.0, "Luck", { T = "Quad", C1 = c(255, 255, 255), C2 = c(255, 230, 160), S = 0.75, Ears = "Long", Tail = "Puff", Legs = 0.6, Snout = 0.2, X = { "Wings", "Halo" } }, "Hops on tiny wings.")
A(10, 1, "HaloCat", "Halo Cat", "Common", 1.1, "Value", { T = "Quad", C1 = c(255, 250, 240), C2 = c(255, 220, 120), S = 0.75, Ears = "Pointy", Tail = "Long", Legs = 0.8, Snout = 0.2, X = { "Halo" } }, "A purr-fectly holy cat.")
A(10, 2, "CloudSheep", "Cloud Sheep", "Common", 1.25, "Cash", { T = "Quad", C1 = c(255, 255, 255), C2 = c(220, 230, 255), S = 1.0, Ears = "Floppy", Tail = "Puff", Legs = 0.6, Snout = 0.3, X = { "Wool", "Glow" } }, "Made of real clouds.")
A(10, 2, "HolyDeer", "Holy Deer", "Uncommon", 1.0, "Distance", { T = "Quad", C1 = c(255, 250, 235), C2 = c(255, 210, 90), S = 1.2, Ears = "Small", Tail = "Puff", Legs = 1.4, Neck = 0.8, Snout = 0.5, Horns = "Antlers", X = { "Halo" } }, "Golden antlers shine with light.")
A(10, 3, "SeraphOwl", "Seraph Owl", "Uncommon", 1.15, "Gems", { T = "Bird", C1 = c(255, 255, 255), C2 = c(255, 220, 120), S = 1.0, Ears = "Tufts", Beak = c(255, 210, 90), X = { "ExtraWings", "Halo" } }, "Has six wings. Uses all of them.")
A(10, 3, "GoldenLion", "Golden Lion", "Rare", 1.0, "Power", { T = "Quad", C1 = c(255, 210, 90), C2 = c(255, 245, 210), C3 = c(255, 170, 40), S = 1.5, Ears = "Round", Tail = "Long", Legs = 1.0, Snout = 0.5, Mat = "Foil", X = { "Mane", "Glow" } }, "A lion forged from heavenly gold.")
A(10, 4, "Pegasus", "Pegasus", "Rare", 1.15, "Distance", { T = "Quad", C1 = c(255, 255, 255), C2 = c(200, 220, 255), S = 1.4, Ears = "Pointy", Tail = "Fluffy", Legs = 1.4, Neck = 0.9, Snout = 0.6, X = { "Wings", "Mane" } }, "The winged horse of the heavens.")
A(10, 4, "DivineGriffin", "Divine Griffin", "Epic", 1.0, "Crit", { T = "Quad", C1 = c(255, 250, 240), C2 = c(255, 210, 90), S = 1.6, Ears = "Tufts", Tail = "Long", Legs = 1.0, Snout = 0.3, Beak = c(255, 220, 90), X = { "Wings", "Halo" } }, "Guardian of the temple gates.")
A(10, 5, "ArchangelWolf", "Archangel Wolf", "Epic", 1.15, "Power", { T = "Quad", C1 = c(245, 245, 255), C2 = c(255, 220, 120), S = 1.4, Ears = "Pointy", Tail = "Fluffy", Legs = 1.1, Snout = 0.8, X = { "Wings", "Halo", "Glow" } }, "Leads the heavenly hunt.")
A(10, 5, "CelestialDragon", "Celestial Dragon", "Legendary", 1.0, "Luck", { T = "Dragon", C1 = c(255, 250, 235), C2 = c(255, 200, 80), S = 2.0, X = { "Halo", "Glow" } }, "Circles the divine temples.")
A(10, 6, "EternalPhoenix", "Eternal Phoenix", "Mythical", 1.0, "Cash", { T = "Bird", C1 = c(255, 255, 220), C2 = c(255, 180, 60), S = 1.6, Beak = c(255, 255, 255), Mat = "Neon", X = { "Crest", "FlameTail", "Halo", "Glow" } }, "Has never once died.")
A(10, 6, "ThroneGuardian", "Throne Guardian", "Divine", 1.0, "Power", { T = "Biped", C1 = c(255, 210, 90), C2 = c(255, 255, 255), S = 2.1, Ears = "None", Tail = "None", Mat = "Foil", X = { "Wings", "Halo", "Glow" } }, "Protects the Throne of Infinity.")
A(10, 6, "OmniverseWhale", "Omniverse Whale", "Cosmic", 1.0, "Cash", { T = "Fish", C1 = c(255, 255, 255), C2 = c(200, 150, 255), S = 2.6, Mat = "Neon", X = { "Whale", "Rainbow", "Halo", "Glow" } }, "Every universe is a drop of water to it.")
A(10, 6, "InfinityDragon", "Infinity Dragon", "Infinity", 1.0, "Luck", { T = "Dragon", C1 = c(255, 255, 255), C2 = c(255, 120, 230), S = 2.4, Mat = "Neon", X = { "Rainbow", "Halo", "Crown", "Glow" } }, "Infinite power. Infinite thirst.")
A(10, 6, "Omnibeast", "The Omnibeast", "Infinity", 1.05, "Cash", { T = "Quad", C1 = c(255, 255, 255), C2 = c(120, 230, 255), S = 2.2, Ears = "Pointy", Tail = "Fluffy", Legs = 1.3, Neck = 0.8, Snout = 0.6, Horns = "Unicorn", Mat = "Neon", X = { "Rainbow", "Wings", "Crown", "Halo", "Glow" } }, "The final animal. The beginning and the end.")
A(10, 4, "HeavensGatekeeper", "Heaven's Gatekeeper", "Secret", 1.0, "Luck", { T = "Biped", C1 = c(255, 230, 150), C2 = c(255, 255, 255), S = 1.9, Ears = "None", Tail = "None", Mat = "Foil", X = { "Wings", "Halo", "Crown", "Glow" } }, "Opens the gates only for the worthy.")

------------------------------------------------------------------------------------------
-- EXCLUSIVE ANIMALS (quest / boss / achievement / login / code rewards, scale with highest world)
------------------------------------------------------------------------------------------
local function X(id, name, rarity, trait, source, model, desc)
	local def = add({ Id = id, Name = name, Rarity = rarity, World = 0, Zone = 0, IncomeMult = 1.2,
		Trait = trait, M = model, Description = desc, Exclusive = true, Source = source, Scaling = true })
	return def
end

X("QuestOwl", "Quest Owl", "Legendary", "Gems", "Quest", { T = "Bird", C1 = c(120, 90, 200), C2 = c(255, 220, 120), S = 1.0, Ears = "Tufts", Beak = c(255, 200, 60), X = { "Glow" } }, "Reward for completing the Throw Master quest line.")
X("TrainerGorilla", "Trainer Gorilla", "Epic", "Power", "Quest", { T = "Biped", C1 = c(60, 60, 70), C2 = c(255, 90, 40), S = 1.5, Ears = "Round", Tail = "None", X = { "Headband" } }, "Reward for completing the training quest line.")
X("CollectorFox", "Collector Fox", "Mythical", "Luck", "Quest", { T = "Quad", C1 = c(120, 60, 220), C2 = c(255, 230, 120), S = 0.95, Ears = "Pointy", Tail = "Fluffy", Legs = 0.8, Snout = 0.7, X = { "Glow", "Stars" } }, "Reward for completing the collection quest line.")
X("RebirthPhoenix", "Rebirth Phoenix", "Divine", "Cash", "Quest", { T = "Bird", C1 = c(255, 60, 40), C2 = c(255, 220, 60), S = 1.3, Beak = c(255, 255, 200), Mat = "Neon", X = { "Crest", "FlameTail", "Glow" } }, "Reward for completing the rebirth quest line.")
X("BossBearKing", "Bear King", "Secret", "Power", "Boss", { T = "Quad", C1 = c(100, 60, 40), C2 = c(255, 200, 60), S = 1.9, Ears = "Round", Tail = "Short", Legs = 0.9, Snout = 0.5, X = { "Crown", "Cape", "Glow" } }, "Rare drop from defeating a Secret Boss.")
X("TitanRhino", "Titan Rhino", "Mythical", "Distance", "Boss", { T = "Quad", C1 = c(90, 90, 110), C2 = c(255, 80, 80), S = 2.0, Ears = "Small", Tail = "Thin", Legs = 0.9, Snout = 0.6, Horns = "Rhino", Mat = "Metal", X = { "Spikes" } }, "Dropped by bosses for top damage dealers.")
X("GoldenRetriever", "Golden Retriever", "Legendary", "Value", "Achievement", { T = "Quad", C1 = c(255, 200, 80), C2 = c(255, 240, 200), S = 1.0, Ears = "Floppy", Tail = "Fluffy", Legs = 0.9, Snout = 0.6, Mat = "Foil", X = { "Glow" } }, "Achievement reward: catch 1,000 animals.")
X("LoyalPup", "Loyal Pup", "Epic", "Cash", "Login", { T = "Quad", C1 = c(255, 250, 245), C2 = c(255, 120, 120), S = 0.8, Ears = "Floppy", Tail = "Short", Legs = 0.8, Snout = 0.5, X = { "Collar" } }, "7-day login streak reward.")
X("CodeKitty", "Code Kitty", "Rare", "Luck", "Code", { T = "Quad", C1 = c(40, 40, 50), C2 = c(0, 255, 120), S = 0.75, Ears = "Pointy", Tail = "Long", Legs = 0.8, Snout = 0.2, X = { "Visor" } }, "Secret code reward.")

-- Event animals are registered by EventConfig
function AnimalConfig.Register(def)
	def.Scaling = true
	return add(def)
end

------------------------------------------------------------------------------------------
-- helpers
------------------------------------------------------------------------------------------
function AnimalConfig.Get(id: string)
	return AnimalConfig.Animals[id]
end

function AnimalConfig.Key(id: string, tier): string
	return id .. ":" .. tostring(tier or 0)
end

function AnimalConfig.ParseKey(key: string): (string?, number)
	local id, tier = string.match(key, "^(.+):(%d)$")
	return id, tonumber(tier) or 0
end

function AnimalConfig.GetTier(tier: number)
	return AnimalConfig.Tiers[(tier or 0) + 1] or AnimalConfig.Tiers[1]
end

-- base income per second of ONE animal (before global multipliers)
function AnimalConfig.GetIncome(def, tier, highestWorld): number
	local w = def.World
	if def.Scaling or w == 0 then
		w = math.clamp(highestWorld or 1, 1, WorldConfig.Count)
	end
	local scale = WorldConfig.Worlds[w].IncomeScale
	return scale * (AnimalConfig.RarityIncome[def.Rarity] or 1) * def.IncomeMult * AnimalConfig.GetTier(tier or 0).Mult
end

function AnimalConfig.GetSellValue(def, tier, highestWorld): number
	return math.floor(AnimalConfig.GetIncome(def, tier, highestWorld) * AnimalConfig.SellSeconds)
end

function AnimalConfig.GetTraitValue(def): number
	return AnimalConfig.TraitValue[def.Rarity] or 0.01
end

-- the weighted spawn pool for a world zone: array of { Animal = def, Weight = baseWeight }
-- (RarityConfig weights are applied by Formulas so luck can be included)
local poolCache = {}
function AnimalConfig.GetZonePool(worldId: number, zone: number)
	local key = worldId .. "_" .. zone
	if poolCache[key] then
		return poolCache[key]
	end
	local pool = {}
	for _, def in ipairs(AnimalConfig.ByWorld[worldId] or {}) do
		local factor = 0
		local special = def.Rarity == "Secret" or def.Rarity == "Cosmic" or def.Rarity == "Infinity"
		if special then
			factor = zone >= def.Zone and 1 or 0
		else
			local diff = zone - def.Zone
			if diff >= 0 then
				factor = AnimalConfig.ZoneDecay[diff + 1] or 0.05
			elseif diff == -1 then
				factor = 0.08
			end
		end
		if factor > 0 then
			table.insert(pool, { Animal = def, ZoneFactor = factor })
		end
	end
	poolCache[key] = pool
	return pool
end

function AnimalConfig.ClearPoolCache()
	table.clear(poolCache)
end

return AnimalConfig
