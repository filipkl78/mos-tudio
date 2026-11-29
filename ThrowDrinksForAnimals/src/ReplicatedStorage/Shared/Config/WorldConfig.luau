--!nonstrict
-- WorldConfig: the 10 worlds. Every world is a separate, self-contained map
-- (hub + 6-zone throwing field + scenery + secret cave) placed far apart.
--
-- Layout (local space, +Z = throw direction):
--   Hub      : square platform centred on Origin
--   ThrowPad : at hub front edge (z = +HubHalf - 18)
--   Field    : z from FieldStart to FieldStart + ZoneLength*ZoneCount, width FieldWidth
--   Secret   : underground cave at Origin + (0, SecretDepth, 0)

local WorldConfig = {}

WorldConfig.ZoneCount = 6
WorldConfig.ZoneLength = 260 -- studs per zone
WorldConfig.FieldWidth = 220
WorldConfig.HubHalf = 120 -- hub is 240x240 (lobby bigger)
WorldConfig.LobbyHubHalf = 170
WorldConfig.FieldStart = 30 -- studs in front of the hub edge where the field begins
WorldConfig.WorldSpacing = 2600
WorldConfig.SecretDepth = -380
WorldConfig.ThrowPadRadius = 24 -- server side tolerance (studs) to allow throws (pad radius 19 + 5)
WorldConfig.ZoneDistanceMultipliers = { 0, 1, 2.4, 4.5, 8, 13 }
WorldConfig.ZoneNames = { "Meadow Edge", "Near Field", "Mid Field", "Far Field", "Deep Wilds", "The Edge" }
-- themed zone names per world (falls back to ZoneNames)
WorldConfig.ThemeZoneNames = {
	Green = { "Meadow Edge", "Flower Field", "Oak Grove", "Misty Hills", "Deep Wilds", "The Edge" },
	Tropical = { "Sunny Shore", "Palm Beach", "Coral Coast", "Lagoon", "Volcano Bay", "Paradise Point" },
	Jungle = { "Jungle Gate", "Fern Valley", "Vine Maze", "Ancient Ruins", "Temple Grounds", "Heart of the Jungle" },
	Frozen = { "Frost Gate", "Snowy Field", "Ice Plains", "Glacier Pass", "Blizzard Peaks", "Frozen Throne" },
	Candy = { "Sugar Gate", "Lollipop Lane", "Gumdrop Hills", "Chocolate River", "Cupcake Town", "Candy Castle" },
	Desert = { "Oasis Gate", "Dune Sea", "Cactus Flats", "Pyramid Road", "Pharaoh Valley", "Golden Sands" },
	Volcano = { "Ash Gate", "Ember Fields", "Lava Flows", "Obsidian Rift", "Magma Core", "Inferno Peak" },
	Cyber = { "Data Gate", "Neon Streets", "Circuit Park", "Server Farm", "Mainframe", "The Grid" },
	Galaxy = { "Launch Pad", "Moon Base", "Asteroid Belt", "Nebula", "Black Hole", "Edge of Space" },
	Divine = { "Heaven's Gate", "Cloud Gardens", "Golden Steps", "Angel Plaza", "Celestial Hall", "Infinity" },
}

-- Distance (meters) at which zone 2 starts, per world. Zone k starts at Base * ZoneDistanceMultipliers[k].
-- Tuned by tests/balance_sim.luau
local DISTANCE_BASE = { 80, 5.5e3, 4e5, 2.9e7, 2e9, 1.4e11, 1e13, 7e14, 5e16, 3.6e18 }

local REQ_POWER = { 0, 1e3, 1.2e4, 1.5e5, 2e6, 2.5e7, 3e8, 4e9, 5e10, 6e11 }
local REQ_CASH = { 0, 8e4, 2.5e7, 4e9, 6e11, 9e13, 1.3e16, 1.5e18, 1.2e20, 8e21 }
local REQ_SPECIES = { 0, 6, 7, 7, 8, 8, 8, 9, 9, 9 }
local INCOME_SCALE = { 1, 15, 225, 3.4e3, 5e4, 7.6e5, 1.1e7, 1.7e8, 2.6e9, 3.8e10 }

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

WorldConfig.Worlds = {
	{
		Key = "GreenParadise",
		Name = "Green Paradise",
		Description = "A friendly land of forests, meadows and calm lakes. Every journey begins here.",
		Theme = "Green",
		IsLobby = true,
		Palette = {
			Ground = c(106, 190, 82), Ground2 = c(94, 176, 72), Path = c(222, 196, 140), Accent = c(255, 214, 90),
			Water = c(80, 170, 235), Rock = c(150, 150, 160), Trunk = c(120, 82, 50), Leaves = c(70, 160, 70),
			Leaves2 = c(110, 200, 90), Hub = c(236, 230, 214), HubTrim = c(255, 196, 70), Sky = c(150, 210, 255),
		},
		GroundMaterial = Enum.Material.Grass,
		Decor = {
			{ Kind = "OakTree", Count = 70 }, { Kind = "PineTree", Count = 30 }, { Kind = "Bush", Count = 60 },
			{ Kind = "Flowers", Count = 80 }, { Kind = "Rock", Count = 30 }, { Kind = "Lake", Count = 3 },
			{ Kind = "Fence", Count = 14 }, { Kind = "Mushroom", Count = 20 }, { Kind = "Hill", Count = 8 },
		},
		Lighting = {
			ClockTime = 13.5, Brightness = 2.6, Ambient = c(120, 120, 130), OutdoorAmbient = c(150, 150, 160),
			FogColor = c(190, 225, 255), FogEnd = 3000, AtmosphereDensity = 0.28, AtmosphereColor = c(200, 230, 255),
			AtmosphereDecay = c(120, 170, 210), Haze = 1, Glare = 0.2, Tint = c(255, 255, 250), Saturation = 0.15, Contrast = 0.05,
		},
		Music = { Tempo = 112, Root = 0, Scale = { 0, 2, 4, 7, 9 }, Voice = "Bell", Mood = "Happy" },
		Ambient = "Birds",
		Secret = { Name = "Hollow Oak", Style = "TreeHollow", Zone = 3, Side = -1 },
	},
	{
		Key = "TropicalIsland",
		Name = "Tropical Island",
		Description = "Sunny beaches, palm groves and roaring waterfalls full of exotic critters.",
		Theme = "Tropical",
		Palette = {
			Ground = c(240, 222, 160), Ground2 = c(230, 210, 145), Path = c(250, 236, 190), Accent = c(255, 120, 80),
			Water = c(40, 200, 230), Rock = c(170, 150, 120), Trunk = c(150, 110, 70), Leaves = c(40, 180, 90),
			Leaves2 = c(90, 210, 110), Hub = c(255, 240, 205), HubTrim = c(255, 140, 90), Sky = c(120, 220, 255),
		},
		GroundMaterial = Enum.Material.Sand,
		Decor = {
			{ Kind = "PalmTree", Count = 80 }, { Kind = "Ocean", Count = 1 }, { Kind = "Waterfall", Count = 2 },
			{ Kind = "Hut", Count = 8 }, { Kind = "Rock", Count = 25 }, { Kind = "Bush", Count = 40 },
			{ Kind = "Shell", Count = 40 }, { Kind = "Umbrella", Count = 10 }, { Kind = "Hill", Count = 6 },
		},
		Lighting = {
			ClockTime = 15, Brightness = 3, Ambient = c(130, 120, 110), OutdoorAmbient = c(170, 160, 140),
			FogColor = c(200, 240, 255), FogEnd = 3200, AtmosphereDensity = 0.25, AtmosphereColor = c(255, 240, 210),
			AtmosphereDecay = c(110, 200, 230), Haze = 0.8, Glare = 0.6, Tint = c(255, 250, 235), Saturation = 0.25, Contrast = 0.05,
		},
		Music = { Tempo = 120, Root = 2, Scale = { 0, 2, 4, 7, 9 }, Voice = "Marimba", Mood = "Beach" },
		Ambient = "Waves",
		Secret = { Name = "Behind the Waterfall", Style = "Waterfall", Zone = 4, Side = 1 },
	},
	{
		Key = "WildJungle",
		Name = "Wild Jungle",
		Description = "Dense jungle, ancient ruins and giant trees. Something big watches from the shadows.",
		Theme = "Jungle",
		Palette = {
			Ground = c(60, 120, 50), Ground2 = c(52, 108, 44), Path = c(130, 100, 70), Accent = c(230, 200, 80),
			Water = c(60, 140, 120), Rock = c(110, 120, 100), Trunk = c(90, 60, 40), Leaves = c(30, 110, 40),
			Leaves2 = c(60, 150, 50), Hub = c(170, 160, 130), HubTrim = c(220, 180, 70), Sky = c(140, 200, 160),
		},
		GroundMaterial = Enum.Material.LeafyGrass,
		Decor = {
			{ Kind = "GiantTree", Count = 45 }, { Kind = "Vines", Count = 40 }, { Kind = "Ruins", Count = 14 },
			{ Kind = "Fern", Count = 90 }, { Kind = "Rock", Count = 25 }, { Kind = "Temple", Count = 1 },
			{ Kind = "Lake", Count = 2 }, { Kind = "Mushroom", Count = 25 },
		},
		Lighting = {
			ClockTime = 12, Brightness = 2, Ambient = c(90, 110, 90), OutdoorAmbient = c(110, 140, 110),
			FogColor = c(140, 180, 140), FogEnd = 2200, AtmosphereDensity = 0.42, AtmosphereColor = c(170, 220, 170),
			AtmosphereDecay = c(80, 140, 90), Haze = 2, Glare = 0, Tint = c(240, 255, 235), Saturation = 0.2, Contrast = 0.1,
		},
		Music = { Tempo = 104, Root = -3, Scale = { 0, 3, 5, 7, 10 }, Voice = "Pluck", Mood = "Mysterious" },
		Ambient = "Jungle",
		Secret = { Name = "Sunken Temple", Style = "Ruins", Zone = 5, Side = -1 },
	},
	{
		Key = "FrozenKingdom",
		Name = "Frozen Kingdom",
		Description = "A kingdom of ice and snow with frozen lakes and glittering crystal caves.",
		Theme = "Frozen",
		Palette = {
			Ground = c(235, 245, 255), Ground2 = c(220, 235, 250), Path = c(190, 215, 240), Accent = c(120, 200, 255),
			Water = c(160, 220, 255), Rock = c(170, 190, 210), Trunk = c(110, 90, 80), Leaves = c(60, 110, 90),
			Leaves2 = c(230, 245, 255), Hub = c(210, 230, 250), HubTrim = c(100, 180, 255), Sky = c(200, 225, 255),
		},
		GroundMaterial = Enum.Material.Snow,
		Decor = {
			{ Kind = "SnowPine", Count = 70 }, { Kind = "IceSpike", Count = 50 }, { Kind = "FrozenLake", Count = 3 },
			{ Kind = "Igloo", Count = 8 }, { Kind = "Snowman", Count = 12 }, { Kind = "IceArch", Count = 6 },
			{ Kind = "Rock", Count = 20 }, { Kind = "Hill", Count = 10 },
		},
		Lighting = {
			ClockTime = 10, Brightness = 2.8, Ambient = c(140, 150, 170), OutdoorAmbient = c(170, 185, 210),
			FogColor = c(220, 235, 255), FogEnd = 2400, AtmosphereDensity = 0.4, AtmosphereColor = c(230, 240, 255),
			AtmosphereDecay = c(160, 190, 230), Haze = 2.2, Glare = 0.4, Tint = c(235, 245, 255), Saturation = -0.05, Contrast = 0.05,
		},
		Music = { Tempo = 92, Root = 5, Scale = { 0, 2, 3, 7, 8 }, Voice = "Crystal", Mood = "Calm" },
		Ambient = "Wind",
		Secret = { Name = "Crystal Cavern", Style = "IceCave", Zone = 4, Side = -1 },
	},
	{
		Key = "CandyLand",
		Name = "Candy Land",
		Description = "Sweet candy houses, chocolate rivers and lollipop forests. Watch your teeth!",
		Theme = "Candy",
		Palette = {
			Ground = c(255, 182, 213), Ground2 = c(255, 168, 204), Path = c(255, 240, 200), Accent = c(120, 220, 255),
			Water = c(120, 70, 40), Rock = c(255, 220, 240), Trunk = c(255, 255, 255), Leaves = c(255, 90, 150),
			Leaves2 = c(140, 230, 200), Hub = c(255, 230, 245), HubTrim = c(255, 100, 170), Sky = c(255, 210, 240),
		},
		GroundMaterial = Enum.Material.SmoothPlastic,
		Decor = {
			{ Kind = "CandyCane", Count = 45 }, { Kind = "Lollipop", Count = 50 }, { Kind = "GumdropTree", Count = 40 },
			{ Kind = "ChocolateRiver", Count = 2 }, { Kind = "CupcakeHouse", Count = 8 }, { Kind = "Donut", Count = 14 },
			{ Kind = "IceCream", Count = 14 }, { Kind = "Gumdrop", Count = 50 },
		},
		Lighting = {
			ClockTime = 14, Brightness = 2.8, Ambient = c(150, 120, 140), OutdoorAmbient = c(190, 160, 180),
			FogColor = c(255, 220, 240), FogEnd = 2800, AtmosphereDensity = 0.3, AtmosphereColor = c(255, 220, 240),
			AtmosphereDecay = c(255, 150, 200), Haze = 1.2, Glare = 0.3, Tint = c(255, 245, 250), Saturation = 0.35, Contrast = 0.02,
		},
		Music = { Tempo = 128, Root = 7, Scale = { 0, 2, 4, 5, 7, 9, 11 }, Voice = "Bell", Mood = "Bouncy" },
		Ambient = "Sparkle",
		Secret = { Name = "Gingerbread Vault", Style = "CandyVault", Zone = 5, Side = 1 },
	},
	{
		Key = "DesertEmpire",
		Name = "Desert Empire",
		Description = "An endless desert of pyramids, hidden oases and the ruins of a forgotten empire.",
		Theme = "Desert",
		Palette = {
			Ground = c(236, 196, 120), Ground2 = c(226, 184, 108), Path = c(200, 160, 100), Accent = c(60, 170, 200),
			Water = c(60, 190, 210), Rock = c(200, 150, 90), Trunk = c(140, 100, 60), Leaves = c(80, 150, 60),
			Leaves2 = c(110, 170, 70), Hub = c(240, 220, 170), HubTrim = c(60, 140, 200), Sky = c(255, 225, 170),
		},
		GroundMaterial = Enum.Material.Sand,
		Decor = {
			{ Kind = "Pyramid", Count = 5 }, { Kind = "Cactus", Count = 70 }, { Kind = "Oasis", Count = 3 },
			{ Kind = "Obelisk", Count = 14 }, { Kind = "Dune", Count = 24 }, { Kind = "Ruins", Count = 12 },
			{ Kind = "Rock", Count = 25 }, { Kind = "PalmTree", Count = 12 },
		},
		Lighting = {
			ClockTime = 16.2, Brightness = 3.2, Ambient = c(150, 120, 90), OutdoorAmbient = c(200, 170, 130),
			FogColor = c(255, 220, 170), FogEnd = 2600, AtmosphereDensity = 0.38, AtmosphereColor = c(255, 220, 170),
			AtmosphereDecay = c(230, 160, 90), Haze = 2.5, Glare = 0.8, Tint = c(255, 240, 220), Saturation = 0.1, Contrast = 0.1,
		},
		Music = { Tempo = 98, Root = 2, Scale = { 0, 1, 4, 5, 7, 8, 10 }, Voice = "Pluck", Mood = "Exotic" },
		Ambient = "Wind",
		Secret = { Name = "Pharaoh's Tomb", Style = "Tomb", Zone = 3, Side = 1 },
	},
	{
		Key = "VolcanoWorld",
		Name = "Volcano World",
		Description = "Rivers of lava, smoking volcanoes and fiery beasts of immense power.",
		Theme = "Volcano",
		Palette = {
			Ground = c(60, 50, 52), Ground2 = c(72, 58, 56), Path = c(110, 80, 70), Accent = c(255, 110, 30),
			Water = c(255, 90, 20), Rock = c(40, 36, 40), Trunk = c(50, 40, 40), Leaves = c(255, 120, 40),
			Leaves2 = c(255, 180, 60), Hub = c(90, 76, 74), HubTrim = c(255, 120, 40), Sky = c(255, 140, 90),
		},
		GroundMaterial = Enum.Material.Basalt,
		Decor = {
			{ Kind = "Volcano", Count = 3 }, { Kind = "LavaRiver", Count = 3 }, { Kind = "ObsidianSpike", Count = 60 },
			{ Kind = "LavaRock", Count = 50 }, { Kind = "DeadTree", Count = 30 }, { Kind = "FireVent", Count = 16 },
			{ Kind = "Hill", Count = 8 },
		},
		Lighting = {
			ClockTime = 18.3, Brightness = 2, Ambient = c(120, 70, 60), OutdoorAmbient = c(150, 90, 70),
			FogColor = c(120, 60, 40), FogEnd = 2000, AtmosphereDensity = 0.5, AtmosphereColor = c(255, 140, 90),
			AtmosphereDecay = c(120, 40, 30), Haze = 3, Glare = 0.5, Tint = c(255, 225, 210), Saturation = 0.2, Contrast = 0.15,
		},
		Music = { Tempo = 136, Root = -5, Scale = { 0, 1, 3, 5, 7, 8, 10 }, Voice = "Bass", Mood = "Intense" },
		Ambient = "Lava",
		Secret = { Name = "Magma Core", Style = "LavaCave", Zone = 5, Side = -1 },
	},
	{
		Key = "CyberCity",
		Name = "Cyber City",
		Description = "A futuristic neon city of skyscrapers, holograms and robotic animals.",
		Theme = "Cyber",
		Palette = {
			Ground = c(30, 32, 44), Ground2 = c(36, 38, 52), Path = c(60, 64, 84), Accent = c(0, 255, 230),
			Water = c(0, 200, 255), Rock = c(70, 74, 90), Trunk = c(60, 60, 70), Leaves = c(255, 0, 200),
			Leaves2 = c(0, 255, 200), Hub = c(48, 50, 66), HubTrim = c(0, 230, 255), Sky = c(40, 20, 80),
		},
		GroundMaterial = Enum.Material.DiamondPlate,
		Decor = {
			{ Kind = "Skyscraper", Count = 40 }, { Kind = "NeonTree", Count = 40 }, { Kind = "HoloSign", Count = 20 },
			{ Kind = "NeonGrid", Count = 1 }, { Kind = "Antenna", Count = 20 }, { Kind = "DataCrystal", Count = 30 },
		},
		Lighting = {
			ClockTime = 0.5, Brightness = 1.4, Ambient = c(80, 70, 120), OutdoorAmbient = c(90, 80, 140),
			FogColor = c(40, 20, 70), FogEnd = 2200, AtmosphereDensity = 0.42, AtmosphereColor = c(150, 80, 255),
			AtmosphereDecay = c(40, 0, 90), Haze = 2, Glare = 1, Tint = c(230, 235, 255), Saturation = 0.3, Contrast = 0.15,
		},
		Music = { Tempo = 140, Root = 0, Scale = { 0, 3, 5, 7, 10 }, Voice = "Synth", Mood = "Electro" },
		Ambient = "Hum",
		Secret = { Name = "Glitch Server Room", Style = "ServerRoom", Zone = 4, Side = 1 },
	},
	{
		Key = "GalaxyWorld",
		Name = "Galaxy World",
		Description = "Floating cosmic islands among planets, stars and swirling nebulae.",
		Theme = "Galaxy",
		Palette = {
			Ground = c(56, 40, 96), Ground2 = c(64, 46, 110), Path = c(120, 100, 200), Accent = c(255, 230, 120),
			Water = c(120, 80, 255), Rock = c(90, 80, 140), Trunk = c(80, 70, 130), Leaves = c(120, 220, 255),
			Leaves2 = c(255, 120, 230), Hub = c(70, 60, 120), HubTrim = c(160, 220, 255), Sky = c(20, 10, 40),
		},
		GroundMaterial = Enum.Material.Slate,
		Decor = {
			{ Kind = "Planet", Count = 10 }, { Kind = "StarCrystal", Count = 60 }, { Kind = "Nebula", Count = 10 },
			{ Kind = "FloatingIsland", Count = 18 }, { Kind = "Meteor", Count = 30 }, { Kind = "Star", Count = 120 },
		},
		Lighting = {
			ClockTime = 0, Brightness = 1.2, Ambient = c(100, 90, 150), OutdoorAmbient = c(110, 100, 170),
			FogColor = c(30, 20, 60), FogEnd = 3000, AtmosphereDensity = 0.3, AtmosphereColor = c(140, 110, 255),
			AtmosphereDecay = c(40, 20, 90), Haze = 1, Glare = 0.5, Tint = c(235, 230, 255), Saturation = 0.3, Contrast = 0.1,
			StarCount = 5000,
		},
		Music = { Tempo = 84, Root = 4, Scale = { 0, 2, 4, 6, 7, 9, 11 }, Voice = "Crystal", Mood = "Spacey" },
		Ambient = "Space",
		Secret = { Name = "Event Horizon", Style = "Void", Zone = 6, Side = -1 },
	},
	{
		Key = "DivineRealm",
		Name = "Divine Realm",
		Description = "The heavenly realm of golden temples, floating isles and divine creatures.",
		Theme = "Divine",
		Palette = {
			Ground = c(250, 248, 240), Ground2 = c(242, 238, 226), Path = c(255, 220, 120), Accent = c(255, 210, 80),
			Water = c(200, 240, 255), Rock = c(235, 230, 215), Trunk = c(255, 230, 170), Leaves = c(255, 255, 255),
			Leaves2 = c(255, 235, 160), Hub = c(255, 252, 240), HubTrim = c(255, 200, 60), Sky = c(255, 245, 220),
		},
		GroundMaterial = Enum.Material.Marble,
		Decor = {
			{ Kind = "Temple", Count = 3 }, { Kind = "Column", Count = 40 }, { Kind = "Cloud", Count = 60 },
			{ Kind = "FloatingIsland", Count = 16 }, { Kind = "LightBeam", Count = 14 }, { Kind = "GoldenStatue", Count = 12 },
			{ Kind = "Waterfall", Count = 2 },
		},
		Lighting = {
			ClockTime = 9, Brightness = 3.4, Ambient = c(170, 160, 140), OutdoorAmbient = c(210, 200, 180),
			FogColor = c(255, 248, 225), FogEnd = 2800, AtmosphereDensity = 0.35, AtmosphereColor = c(255, 245, 215),
			AtmosphereDecay = c(255, 220, 150), Haze = 2, Glare = 1, Tint = c(255, 250, 235), Saturation = 0.05, Contrast = 0.05,
		},
		Music = { Tempo = 76, Root = 7, Scale = { 0, 2, 4, 5, 7, 9, 11 }, Voice = "Choir", Mood = "Heavenly" },
		Ambient = "Heaven",
		Secret = { Name = "Throne of Infinity", Style = "Throne", Zone = 6, Side = 1 },
	},
}

WorldConfig.Count = #WorldConfig.Worlds
WorldConfig.ByKey = {}

for id, world in ipairs(WorldConfig.Worlds) do
	world.Id = id
	world.Origin = Vector3.new((id - 1) * WorldConfig.WorldSpacing, 0, 0)
	world.HubHalf = world.IsLobby and WorldConfig.LobbyHubHalf or WorldConfig.HubHalf
	world.DistanceBase = DISTANCE_BASE[id]
	world.IncomeScale = INCOME_SCALE[id]
	world.Requirements = {
		Power = REQ_POWER[id],
		Cash = REQ_CASH[id],
		Species = REQ_SPECIES[id], -- discovered species in the previous world
	}
	-- power needed for the next world (used to scale training stations / quests)
	world.NextPower = REQ_POWER[id + 1] or REQ_POWER[id] * 12
	world.NextCash = REQ_CASH[id + 1] or REQ_CASH[id] * 30
	world.Zones = {}
	for z = 1, WorldConfig.ZoneCount do
		world.Zones[z] = {
			Index = z,
			Name = (WorldConfig.ThemeZoneNames[world.Theme] or WorldConfig.ZoneNames)[z] or WorldConfig.ZoneNames[z],
			Start = world.DistanceBase * WorldConfig.ZoneDistanceMultipliers[z],
			-- cash multiplier of the drink "value" when landing in this zone
			ValueMult = 1 + (z - 1) * 0.6,
		}
	end
	WorldConfig.ByKey[world.Key] = world
end

function WorldConfig.Get(id: number)
	return WorldConfig.Worlds[id]
end

-- returns zone index (1..6) for a distance in meters
function WorldConfig.ZoneForDistance(world, distance: number): number
	local zone = 1
	for z = 1, WorldConfig.ZoneCount do
		if distance >= world.Zones[z].Start then
			zone = z
		end
	end
	return zone
end

-- Local Z (studs from field start) for a distance in meters. Each zone occupies
-- ZoneLength studs regardless of its numeric span; the last zone is asymptotic.
function WorldConfig.DistanceToFieldStuds(world, distance: number): number
	local zl = WorldConfig.ZoneLength
	local zones = world.Zones
	local n = WorldConfig.ZoneCount
	for z = 1, n - 1 do
		local a, b = zones[z].Start, zones[z + 1].Start
		if distance < b then
			local t = (distance - a) / math.max(b - a, 1e-9)
			return (z - 1) * zl + math.clamp(t, 0, 1) * zl
		end
	end
	local last = zones[n].Start
	local over = (distance - last) / math.max(last, 1e-9)
	local t = 1 - math.exp(-over * 1.2)
	return (n - 1) * zl + math.clamp(t, 0, 0.97) * zl
end

function WorldConfig.FieldLength(): number
	return WorldConfig.ZoneLength * WorldConfig.ZoneCount
end

-- World-space CFrame of the throw pad (looking down the field)
function WorldConfig.ThrowPadCFrame(world): CFrame
	local p = world.Origin + Vector3.new(0, 1, world.HubHalf - 18)
	return CFrame.lookAt(p, p + Vector3.new(0, 0, 1))
end

-- World-space position on the field for a distance + lateral offset (studs)
function WorldConfig.FieldPosition(world, distance: number, lateral): Vector3
	local z = world.HubHalf + WorldConfig.FieldStart + WorldConfig.DistanceToFieldStuds(world, distance)
	return world.Origin + Vector3.new(lateral or 0, 0, z)
end

function WorldConfig.SpawnCFrame(world): CFrame
	local p = world.Origin + Vector3.new(0, 4, world.HubHalf - 46)
	return CFrame.lookAt(p, p + Vector3.new(0, 0, 1))
end

function WorldConfig.SecretOrigin(world): Vector3
	return world.Origin + Vector3.new(0, WorldConfig.SecretDepth, 0)
end

-- Local positions of hub features (relative to world.Origin). Shared so the server
-- builder, the server validators and the client all agree on where things are.
function WorldConfig.HubLayout(world)
	local h = world.HubHalf
	local layout = {
		ThrowPad = Vector3.new(0, 0, h - 18),
		Spawn = Vector3.new(0, 0, h - 46),
		DrinkShop = Vector3.new(h - 42, 0, h - 70),
		EggStation = Vector3.new(h - 42, 0, -10),
		QuestBoard = Vector3.new(36, 0, -h + 34),
		Gate = Vector3.new(0, 0, -h + 12),
		LobbyPortal = Vector3.new(-40, 0, -h + 26),
		SecretEntrance = nil,
	}
	if world.IsLobby then
		layout.FusionLab = Vector3.new(h - 46, 0, -h + 70)
		layout.RebirthAltar = Vector3.new(-70, 0, 40)
		layout.EventPortal = Vector3.new(60, 0, 30)
		layout.Leaderboards = Vector3.new(0, 0, -h + 30) -- row of boards along the back wall
		layout.TradingPost = Vector3.new(50, 0, -70)
		layout.QuestBoard = Vector3.new(-60, 0, -90)
		layout.LobbyPortal = nil
	end
	return layout
end

function WorldConfig.HubPosition(world, feature: string): Vector3?
	local p = WorldConfig.HubLayout(world)[feature]
	return p and (world.Origin + p) or nil
end

-- The event area lives far away from all worlds
WorldConfig.EventOrigin = Vector3.new(-3000, 0, 0)

return WorldConfig
