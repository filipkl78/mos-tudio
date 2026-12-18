--!strict
--[[
	GameConfig
	Explorer: ReplicatedStorage > Shared > Config > GameConfig

	Ustawienia ogólne: zapis danych, spawn monet, pety, GUI, limity wywołań i tryb testowy.
]]

local GameConfig = {}

GameConfig.Data = {
	-- Zmiana nazwy = nowa, pusta baza danych graczy.
	DataStoreName = "CoinEggPet_PlayerData_v1",
	KeyPrefix = "Player_",
	-- Autozapis (sekundy). Każdy zapis odświeża też blokadę sesji.
	AutoSaveInterval = 90,
	-- Po ilu sekundach blokada sesji innego serwera uznawana jest za martwą (np. crash serwera).
	SessionLockTimeout = 600,
	-- Ile razy próbować wczytać dane (gdy blokuje je inny serwer albo DataStore nie odpowiada).
	LoadAttempts = 6,
	LoadRetryDelay = 4,
	SaveAttempts = 3,
}

GameConfig.Coins = {
	Enabled = true,
	-- Maksymalna liczba monet jednocześnie dla jednego gracza (każdy gracz ma własne monety).
	MaxPerPlayer = 24,
	-- Co ile sekund dochodzi nowa moneta (do limitu MaxPerPlayer).
	SpawnInterval = 0.7,
	-- Ile monet pojawia się od razu po wejściu do gry.
	InitialBurst = 10,
	-- Tryb "wokół gracza" (gdy na mapie nie ma stref z tagiem ZoneTag).
	MinSpawnRadius = 10,
	MaxSpawnRadius = 48,
	DespawnDistance = 110,
	-- Monety znikają po tym czasie (s) i pojawiają się nowe. 0 = nigdy.
	Lifetime = 150,
	-- Wysokość unoszenia się monety nad ziemią (studs).
	HoverHeight = 2.3,
	-- Promień zbierania po stronie klienta.
	PickupRadius = 6.5,
	-- Dodatkowy zapas odległości akceptowany przez serwer (opóźnienie sieci).
	ServerTolerance = 6,
	-- Tag CollectionService dla stref spawnu (dowolne niewidoczne Party nad podłożem mapy).
	-- Atrybuty strefy (opcjonalne): Currencies = "Gold,Turquoise", ValueMultiplier = 2, Weight = 1
	ZoneTag = "CoinZone",
	UseZones = true,
	SpawnAttempts = 6,
	-- PointLight w monetach (wyłącz dla słabszych urządzeń).
	Lights = true,
}

GameConfig.Pets = {
	-- Odległość pierwszego rzędu petów za graczem.
	FollowDistance = 6,
	-- Odstęp między petami w rzędzie.
	Spacing = 4.4,
	-- Pety w rzędzie (kolejne pety tworzą następny rząd).
	PerRow = 4,
	RowSpacing = 4.5,
	-- Wysokość środka peta nad ziemią.
	GroundHeight = 1.7,
	FlyingHeight = 3.6,
	-- Płynność podążania (większa = szybciej dogania).
	FollowSmoothing = 9,
	-- Maksymalna odległość renderowania petów innych graczy.
	RenderDistance = 220,
}

GameConfig.UI = {
	ReferenceResolution = Vector2.new(1366, 768),
	MinScale = 0.55,
	MaxScale = 1.3,
	-- Dodatkowe powiększenie GUI na ekranach dotykowych (telefony / tablety).
	TouchScaleBoost = 1.2,
}

-- Limity wywołań RemoteEventów / RemoteFunction (Rate = tokeny na sekundę, Burst = pojemność).
GameConfig.RateLimits = {
	CollectCoin = { Rate = 15, Burst = 25 },
	HatchEgg = { Rate = 4, Burst = 4 },
	PetAction = { Rate = 8, Burst = 12 },
	UpdateSetting = { Rate = 6, Burst = 10 },
	GetData = { Rate = 0.5, Burst = 3 },
}

GameConfig.Leaderstats = true

-- TRYB TESTOWY (działa WYŁĄCZNIE w Roblox Studio - RunService:IsStudio()).
-- Uzupełnia saldo do podanych wartości, aby od razu przetestować wszystkie jajka.
-- Na serwerach publicznych nie ma żadnego efektu. Ustaw Enabled = false, aby wyłączyć.
GameConfig.Debug = {
	Enabled = true,
	StudioStartingCurrency = {
		Gold = 50000,
		Turquoise = 60000,
		Rainbow = 250000,
	},
}

return GameConfig
