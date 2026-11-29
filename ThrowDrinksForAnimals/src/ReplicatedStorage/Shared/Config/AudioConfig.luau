--!nonstrict
-- AudioConfig: all sounds. Built-in "rbxasset://sounds/..." files ship with every Roblox
-- client, so the game has working audio without uploading anything.
-- Music: each world has a procedural melody (see Controllers/AudioController) played with
-- pitched instrument samples. To use real tracks instead, put an uploaded / Creator Store
-- music asset id in MusicTracks[worldKey] (e.g. "rbxassetid://1234567").

local AudioConfig = {}

local S = "rbxasset://sounds/"

AudioConfig.Sounds = {
	UIClick = { Id = S .. "button.wav", Volume = 0.35, Pitch = 1.25 },
	UIHover = { Id = S .. "clickfast.wav", Volume = 0.12, Pitch = 1.4 },
	UIOpen = { Id = S .. "electronicpingshort.wav", Volume = 0.18, Pitch = 1.6 },
	UIClose = { Id = S .. "electronicpingshort.wav", Volume = 0.14, Pitch = 1.2 },
	Error = { Id = S .. "button.wav", Volume = 0.4, Pitch = 0.55 },
	Charge = { Id = S .. "electronicpingshort.wav", Volume = 0.1, Pitch = 0.8 },
	PerfectReady = { Id = S .. "electronicpingshort.wav", Volume = 0.25, Pitch = 2.2 },

	Throw_Plastic = { Id = S .. "swordlunge.wav", Volume = 0.45, Pitch = 1.1 },
	Throw_Can = { Id = S .. "swordlunge.wav", Volume = 0.45, Pitch = 0.95 },
	Throw_Glass = { Id = S .. "swordlunge.wav", Volume = 0.45, Pitch = 1.25 },
	Throw_Wood = { Id = S .. "swordlunge.wav", Volume = 0.45, Pitch = 0.85 },
	Throw_Magic = { Id = S .. "Rocket whoosh 01.wav", Volume = 0.35, Pitch = 1.3 },
	Throw_Cosmic = { Id = S .. "Rocket whoosh 01.wav", Volume = 0.4, Pitch = 0.9 },

	Land_Plastic = { Id = S .. "splat.wav", Volume = 0.6, Pitch = 1 },
	Land_Can = { Id = S .. "collide.wav", Volume = 0.6, Pitch = 1.1 },
	Land_Glass = { Id = S .. "glassbreak.wav", Volume = 0.5, Pitch = 1.1 },
	Land_Wood = { Id = S .. "collide.wav", Volume = 0.6, Pitch = 0.7 },
	Land_Magic = { Id = S .. "electronicpingshort.wav", Volume = 0.5, Pitch = 0.6 },
	Land_Cosmic = { Id = S .. "Rocket shot.wav", Volume = 0.4, Pitch = 0.7 },

	Catch = { Id = S .. "electronicpingshort.wav", Volume = 0.3, Pitch = 1.5 },
	CatchRare = { Id = S .. "electronicpingshort.wav", Volume = 0.45, Pitch = 1.9 },
	CatchLegendary = { Id = S .. "victory.wav", Volume = 0.55, Pitch = 1 },
	CatchSecret = { Id = S .. "HalloweenGhost.wav", Volume = 0.6, Pitch = 1 },
	Coins = { Id = S .. "electronicpingshort.wav", Volume = 0.2, Pitch = 2.6 },
	Purchase = { Id = S .. "electronicpingshort.wav", Volume = 0.45, Pitch = 1.2 },
	Upgrade = { Id = S .. "electronicpingshort.wav", Volume = 0.45, Pitch = 1.7 },
	Equip = { Id = S .. "unsheath.wav", Volume = 0.35, Pitch = 1.3 },
	Train = { Id = S .. "swordslash.wav", Volume = 0.18, Pitch = 0.75 },
	PowerUp = { Id = S .. "electronicpingshort.wav", Volume = 0.15, Pitch = 2.4 },
	Rebirth = { Id = S .. "Launching rocket.wav", Volume = 0.6, Pitch = 1 },
	GateOpen = { Id = S .. "Rocket whoosh 01.wav", Volume = 0.6, Pitch = 0.6 },
	Teleport = { Id = S .. "Rocket whoosh 01.wav", Volume = 0.4, Pitch = 1.6 },
	Hatch = { Id = S .. "glassbreak.wav", Volume = 0.5, Pitch = 1.5 },
	EggShake = { Id = S .. "clickfast.wav", Volume = 0.4, Pitch = 0.8 },
	Fusion = { Id = S .. "Launching rocket.wav", Volume = 0.5, Pitch = 1.6 },
	BossSpawn = { Id = S .. "HalloweenThunder.wav", Volume = 0.7, Pitch = 1 },
	BossHit = { Id = S .. "collide.wav", Volume = 0.4, Pitch = 0.6 },
	Notify = { Id = S .. "electronicpingshort.wav", Volume = 0.22, Pitch = 1.8 },
	Reward = { Id = S .. "victory.wav", Volume = 0.45, Pitch = 1.1 },
	Secret = { Id = S .. "HalloweenGhost.wav", Volume = 0.5, Pitch = 1.2 },
	Combo = { Id = S .. "electronicpingshort.wav", Volume = 0.2, Pitch = 1 },
	Crit = { Id = S .. "Rocket shot.wav", Volume = 0.35, Pitch = 1.4 },
}

-- Procedural music instruments (sample + pitch that corresponds to the scale root)
AudioConfig.Voices = {
	Bell = { Id = S .. "electronicpingshort.wav", Base = 1.0, Volume = 0.12 },
	Marimba = { Id = S .. "electronicpingshort.wav", Base = 0.75, Volume = 0.13 },
	Pluck = { Id = S .. "electronicpingshort.wav", Base = 0.6, Volume = 0.12 },
	Crystal = { Id = S .. "electronicpingshort.wav", Base = 1.3, Volume = 0.1 },
	Synth = { Id = S .. "electronicpingshort.wav", Base = 0.9, Volume = 0.12 },
	Bass = { Id = S .. "electronicpingshort.wav", Base = 0.45, Volume = 0.14 },
	Choir = { Id = S .. "electronicpingshort.wav", Base = 0.8, Volume = 0.11 },
}

-- Optional real music tracks per world / event key (leave "" for procedural music)
AudioConfig.MusicTracks = {
	GreenParadise = "", TropicalIsland = "", WildJungle = "", FrozenKingdom = "", CandyLand = "",
	DesertEmpire = "", VolcanoWorld = "", CyberCity = "", GalaxyWorld = "", DivineRealm = "",
	Event = "",
}

-- Ambient layers: random short sounds played around the listener
AudioConfig.Ambients = {
	Birds = { { Id = S .. "electronicpingshort.wav", Pitch = { 2.6, 3.4 }, Volume = 0.05, Every = { 1.5, 4 }, Burst = 3 } },
	Waves = { { Id = S .. "impact_water.mp3", Pitch = { 0.5, 0.7 }, Volume = 0.12, Every = { 3, 6 }, Burst = 1 } },
	Jungle = { { Id = S .. "electronicpingshort.wav", Pitch = { 2.2, 3.6 }, Volume = 0.05, Every = { 1, 3 }, Burst = 4 }, { Id = S .. "collide.wav", Pitch = { 0.4, 0.5 }, Volume = 0.05, Every = { 4, 8 }, Burst = 2 } },
	Wind = { { Id = S .. "Rocket whoosh 01.wav", Pitch = { 0.3, 0.45 }, Volume = 0.06, Every = { 4, 9 }, Burst = 1 } },
	Sparkle = { { Id = S .. "electronicpingshort.wav", Pitch = { 3, 4 }, Volume = 0.04, Every = { 1, 3 }, Burst = 2 } },
	Lava = { { Id = S .. "Rocket shot.wav", Pitch = { 0.3, 0.4 }, Volume = 0.06, Every = { 3, 7 }, Burst = 1 } },
	Hum = { { Id = S .. "electronicpingshort.wav", Pitch = { 0.3, 0.35 }, Volume = 0.05, Every = { 2, 4 }, Burst = 1 } },
	Space = { { Id = S .. "electronicpingshort.wav", Pitch = { 0.4, 0.6 }, Volume = 0.04, Every = { 3, 6 }, Burst = 2 } },
	Heaven = { { Id = S .. "electronicpingshort.wav", Pitch = { 1.8, 2.4 }, Volume = 0.04, Every = { 2, 4 }, Burst = 3 } },
}

return AudioConfig
