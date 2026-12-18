# Coin · Egg · Pet System – Roblox (Luau)

Kompletny system walut, jajek i petów w stylu Roblox Simulator, gotowy do przeniesienia na dowolną mapę.
Gotowy plik miejsca: **[`CoinEggPetSystem.rbxl`](CoinEggPetSystem.rbxl)** – otwórz go w Roblox Studio.

Plik nie zawiera mapy, terenu, budynków ani dekoracji. Jedyne elementy w `Workspace` to:
- `EggStands` – trzy stojaki jajek, czyli modele systemu jajek, które możesz przenieść w dowolne miejsce,
- `Baseplate` – zwykła płyta z pustego szablonu Studio, potrzebna tylko do testów (atrybut `TestOnly`). Możesz ją usunąć.

| Panel jajka (PC) | Ekwipunek petów | Animacja otwierania |
|---|---|---|
| ![Panel jajka](docs/previews/ui_egg_panel.jpg) | ![Ekwipunek](docs/previews/ui_inventory.jpg) | ![Hatch](docs/previews/ui_hatch.jpg) |

| Monety (wg załączonego wzoru) | Jajka | Telefon 844×390 |
|---|---|---|
| ![Monety](docs/previews/coins.jpg) | ![Jajka](docs/previews/eggs.jpg) | ![Telefon](docs/previews/ui_phone.jpg) |

![24 pety](docs/previews/pets.jpg)

> Podglądy powyżej wyrenderowano **poza Roblox Studio** (three.js i renderer HTML, który odtwarza drzewo GUI z pliku `.rbxl`).
> Służyły do sprawdzenia układu i modeli. W Studio oświetlenie, materiały Neon/Glass i czcionki wyglądają nieco inaczej.

---

## Co zawiera system

### 1. Waluty (Coin System)
- **Golden Coins** (`Gold`) – podstawowa, **Turquoise Coins** (`Turquoise`) – rzadka, **Rainbow Coins** (`Rainbow`) – najcenniejsza.
- Modele 3D monet według wzoru: fasetowany, świecący rant (Neon), wewnętrzny pierścień, wypukła korona z klejnotem, gradientowa tarcza, iskierki (ParticleEmitter) i poświata (PointLight). Tęczowa moneta płynnie zmienia kolory.
- Monety obracają się, unoszą i przy pojawieniu się spadają z odbiciem. Mają trzy rozmiary: Small, Big (x4 wartości) i Huge (x15).
- Zbieranie przez podejście do monety. Moneta wlatuje w gracza, pojawia się wybuch cząsteczek, dźwięk, napis „+X” nad monetą, a ikony monet lecą do licznika w HUD.
- Liczniki walut w GUI z animacją zwiększania salda (TweenService), podskokiem ikony i dymkiem „+X” przy liczniku.
- Mnożniki zarobków: pety, gamepass, event serwerowy, mnożnik per waluta i mnożnik strefy.
- Automatyczny zapis przez DataStoreService (szczegóły niżej).
- Zabezpieczenia: każda moneta istnieje na serwerze i ma jednorazowe Id. Serwer sprawdza odległość i limituje liczbę zebrań na sekundę.

### 2. Jajka (Egg System)
| Jajko | Cena | Pety |
|---|---:|---|
| Golden Egg | 500 Golden Coins | Golden Pup, Honey Cat, Sunny Chick, Amber Bear, Blaze Fox, Gilded Dragon, Royal Unicorn, Crown Phoenix |
| Turquoise Egg | 2 500 Turquoise Coins | Aqua Penguin, Lagoon Bunny, Crystal Slime, Frost Cat, Glacier Bear, Tidal Dragon, Abyss Angel, Aurora Phoenix |
| Rainbow Egg | 10 000 Rainbow Coins | Prism Slime, Candy Bunny, Neon Fox, Spectrum Pup, Cosmic Cat, Rainbow Dragon, Celestial Unicorn, Prism Seraph |

- Modele 3D jajek (pas diamentów, kropki/kryształy, korona lub kryształy na czubku) na stojakach z neonowym pierścieniem i iskierkami. Jajko unosi się i obraca.
- Nad stojakiem wisi billboard z nazwą, ceną i **szansą każdego peta**.
- Gdy podejdziesz do stojaka, pojawia się panel jajka: szanse wszystkich petów (model 3D, rzadkość, %), **Hatch x1 / x3 / x8**, **Auto Hatch**, **Skip Animation** i **Auto Delete**.
- Skróty na PC: `E` = x1, `R` = x3, `T` = x8, `F` = Auto. Na telefonie i tablecie te same przyciski są dotykowe.
- Animacja otwierania: jajka wskakują i trzęsą się coraz mocniej, potem następuje błysk i pęknięcie. Pety pojawiają się z poświatą w kolorze rzadkości. Przy rzadkich petach widać obracające się promienie i napis „LEGENDARY!”, „SECRET!” itd. Kliknięcie przyspiesza animację.
- Skip Animation: wyniki pojawiają się na chwilę w kompaktowym rzędzie, a panel jajka zostaje dostępny, więc Auto Hatch działa szybko.
- Auto Delete według rzadkości. Secret i Exclusive są chronione przed usunięciem.
- Dźwięki: lądowanie, trzęsienie, pęknięcie, odsłonięcie, fanfara rzadkości, usunięcie.

### 3. Pety (Pet System)
Rzadkości i szanse (każde jajko ma jednego peta każdej rzadkości):

| Common | Uncommon | Rare | Epic | Legendary | Mythical | Secret | Exclusive |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 45% | 25% | 15% | 8% | 4% | 2% | 0,9% | 0,1% |

- 24 modele petów zbudowane z prymitywów (pies, kot, królik, miś, lis, kurczak, pingwin, slime, smok, jednorożec, feniks, anioł). Każdy ma własną paletę i dodatki: korony, aureole, skrzydła, kryształy i ogień. Rzadsze pety są większe i mają efekty cząsteczkowe.
- Ekwipunek: siatka kart z modelem 3D, mnożnikiem i znaczkami „założony” / „zablokowany” oraz panel szczegółów.
- Dostępne akcje: **Equip, Unequip, Equip Best, Unequip All, Lock/Unlock, Delete** (Delete wymaga potwierdzenia).
- Mnożniki zarobków z założonych petów. Domyślnie sumują się addytywnie: `1 + Σ(mnożnik − 1)`.
- Pety podążają za graczem w rzędach. Przy chodzeniu podskakują, w miejscu delikatnie się unoszą, a latające szybują wyżej. Ruch jest wygładzany, a wysokość podłoża wyznacza raycast.
- Pety innych graczy są widoczne (można je wyłączyć w ustawieniach).

### 4. GUI
- Ciemne „szklane” panele z gradientowymi obrysami, przyciski 3D z gradientami, cieniem, połyskiem i animacją wciśnięcia.
- Ikony wszystkich walut zbudowane z elementów GUI, z koroną jak na monetach.
- Animacje TweenService: otwieranie okien, przyciski, liczniki, toasty, banery i rozmycie tła przy otwartym oknie.
- Powiadomienia: toasty (sukces, błąd, info), duży baner dla Legendary i rzadszych petów, ogłoszenie dla wszystkich graczy przy Secret/Exclusive (baner + wiadomość systemowa na czacie).
- Obsługa PC, telefonów i tabletów: całe GUI skaluje się do rozdzielczości (`UIScale` o nazwie `AutoScale`), a na ekranach dotykowych jest dodatkowo powiększone. Podpowiedzi klawiszy widać tylko przy klawiaturze.

---

## Szybki start w Roblox Studio

1. Otwórz `CoinEggPetSystem.rbxl` i naciśnij **Play** (F5).
2. Zbieraj monety, które pojawiają się wokół postaci.
3. Podejdź do jajka. Zobaczysz panel z szansami i przyciskami.
4. Przycisk **Pets** (po lewej) otwiera ekwipunek, a **Settings** otwiera ustawienia.

**Tryb testowy:** w Studio gracz dostaje od razu 50 000 Gold, 60 000 Turquoise i 250 000 Rainbow (`GameConfig.Debug`), żeby od razu przetestować wszystkie jajka. Działa to wyłącznie w Studio (`RunService:IsStudio()`), nigdy na serwerach publicznych. Przed publikacją ustaw `GameConfig.Debug.Enabled = false`.

**Zapis danych w Studio:** opublikuj miejsce (*File → Publish to Roblox*) i włącz *Game Settings → Security → Enable Studio Access to API Services*. Bez tego gra działa normalnie, ale dane nie są zapisywane i gracz widzi o tym komunikat. Pusty profil nigdy nie nadpisze prawdziwych danych.

### Przeniesienie do własnej gry
1. Skopiuj do swojego miejsca:
   - `ReplicatedStorage`: `Shared`, `Remotes`, `Assets`,
   - `ServerScriptService`: `Main`, `Services`, `Modules`,
   - `StarterGui`: `MainUI`, `HatchUI`,
   - `StarterPlayer > StarterPlayerScripts`: `ClientMain`, `Controllers`,
   - `Workspace`: `EggStands` (ustaw stojaki w wybranych miejscach mapy).
2. Usuń `Baseplate`, jeśli masz własną mapę.
3. Opcjonalnie dodaj strefy monet (patrz niżej). Bez stref monety pojawiają się wokół gracza na dowolnym podłożu.

---

## Struktura w Explorerze

```text
ReplicatedStorage
├─ Shared
│  ├─ Config                      ← wszystko, co konfigurujesz
│  │  ├─ CurrencyConfig           waluty, wartości monet, rozmiary monet
│  │  ├─ RarityConfig             rzadkości, szanse, kolory, Auto Delete / ogłoszenia
│  │  ├─ PetConfig                pety, mnożniki, limity ekwipunku
│  │  ├─ EggConfig                jajka, ceny, pety w jajkach, gamepassy, odległości, cooldown
│  │  ├─ MultiplierConfig         sposób łączenia mnożników, event, gamepassy x2
│  │  ├─ GameConfig               DataStore, spawn monet, pety, skalowanie GUI, limity, tryb testowy
│  │  └─ SoundConfig              dźwięki (Id, głośność, wysokość)
│  └─ Modules
│     ├─ ChanceCalculator         szanse i losowanie (wspólne dla serwera i GUI)
│     ├─ MultiplierMath           obliczenia mnożników
│     ├─ Format                   1.25K / 3.4M, szanse, mnożniki
│     ├─ Remotes                  dostęp do RemoteEventów / RemoteFunction
│     ├─ ModelUtil                przygotowanie modeli (spawanie, skalowanie)
│     ├─ Signal                   lekkie zdarzenia
│     └─ Theme                    kolory i style przycisków
├─ Remotes                        RemoteEvent / RemoteFunction (lista niżej)
└─ Assets
   ├─ Coins                       GoldCoin, TurquoiseCoin, RainbowCoin
   ├─ Eggs                        GoldenEgg, TurquoiseEgg, RainbowEgg
   ├─ Pets                        24 modele petów (nazwa = PetConfig.Model)
   ├─ Effects                     CoinBurst (cząsteczki zebrania monety)
   └─ UI                          szablony: CoinIcons, ChanceSlot, PetCard, RarityToggle,
                                  Toast, GainPopup, FloatingText, HatchSlot

ServerScriptService
├─ Main (Script)                  start serwera + GetData
├─ Services
│  ├─ DataService                 profile, blokada sesji, autozapis, BindToClose
│  ├─ CurrencyService             jedyne miejsce zmiany salda + leaderstats
│  ├─ MultiplierService           mnożniki gracza
│  ├─ GamepassService             posiadanie gamepassów (cache)
│  ├─ CoinService                 spawn i zbieranie monet
│  ├─ EggService                  otwieranie jajek (losowanie, opłata, Auto Delete)
│  ├─ PetService                  akcje ekwipunku, replikacja założonych petów
│  └─ SettingsService             ustawienia gracza
└─ Modules
   ├─ DataTemplate                domyślny profil, migracje, naprawa danych
   ├─ PetInventory                logika ekwipunku
   ├─ RateLimiter                 limiter wywołań
   └─ Validation                  walidacja argumentów

StarterGui
├─ MainUI (ScreenGui)             HUD, EggPanel, Inventory, Settings, AutoDeletePopup,
│                                 Toasts, RareBanner, Announcement, FlyLayer
└─ HatchUI (ScreenGui)            animacja otwierania jajek

StarterPlayer > StarterPlayerScripts
├─ ClientMain (LocalScript)       start klienta
└─ Controllers                    ClientData, UIUtil, SoundController, ViewportUtil,
                                  NotificationController, HUDController, CoinController,
                                  EggController, HatchController, InventoryController,
                                  PetFollowController, SettingsController

Workspace
├─ EggStands                      GoldenEgg / TurquoiseEgg / RainbowEgg (tag "EggStand", atrybut EggId)
└─ Baseplate                      tylko do testów
```

### Komunikacja klient–serwer (`ReplicatedStorage > Remotes`)

| Nazwa | Typ | Kierunek | Opis |
|---|---|---|---|
| `GetData` | RemoteFunction | K → S | pełny stan gracza po wejściu (czeka na wczytanie profilu) |
| `HatchEgg` | RemoteFunction | K → S | `(eggId, count)` – otwarcie 1/3/8 jajek, zwraca wyniki do animacji |
| `PetAction` | RemoteFunction | K → S | `(action, uid)` – Equip, Unequip, Lock, Unlock, Delete, EquipBest, UnequipAll |
| `UpdateSetting` | RemoteFunction | K → S | `(key, value, subKey)` – SkipAnimation, ShowOtherPets, SoundEffects, AutoDelete |
| `CollectCoin` | RemoteEvent | K → S | `(coinId)` – próba zebrania monety |
| `CurrencyChanged` | RemoteEvent | S → K | `(currencyId, saldo, zmiana, źródło)` |
| `InventoryChanged` | RemoteEvent | S → K | lista petów |
| `MultipliersChanged` | RemoteEvent | S → K | mnożniki do wyświetlenia |
| `CoinsSpawned` / `CoinsRemoved` / `CoinCollected` | RemoteEvent | S → K | monety gracza |
| `Announcement` | RemoteEvent | S → wszyscy | ogłoszenie Secret/Exclusive |
| `Notify`, `SettingsChanged` | RemoteEvent | S → K | komunikaty i ustawienia (do wykorzystania przez inne systemy) |

Założone pety są replikowane atrybutem gracza `EquippedPets` (JSON), który ustawia serwer. Każdy klient renderuje pety lokalnie.

---

## Konfiguracja

Wszystkie ustawienia są w `ReplicatedStorage > Shared > Config`. Komentarze w modułach są po polsku.

- **Ceny i pety jajek** – `EggConfig.Eggs[...]`: `Price`, `Currency`, `Pets`. Opcjonalne `Weights` dzielą szansę rzadkości między kilka petów tej samej rzadkości.
- **Szanse rzadkości** – `RarityConfig.Rarities[...].Chance`. Jeśli jajku brakuje jakiejś rzadkości, szanse są normalizowane do 100%.
- **Mnożniki petów** – `PetConfig.Pets[...].Multiplier`. Sposób łączenia ustawiasz w `MultiplierConfig.PetStacking` (`"Additive"` lub `"Multiplicative"`).
- **Limity** – `PetConfig.MaxEquipped` (4) i `PetConfig.MaxInventory` (60).
- **Ekonomia monet** – `CurrencyConfig.Currencies[...]`: `CoinValue`, `SpawnWeight`, a także `CurrencyConfig.CoinTiers`.
- **Spawn monet** – `GameConfig.Coins`: limit monet na gracza, tempo, promienie, czas życia, promień zbierania, tolerancja serwera.
- **Event x2** – `MultiplierConfig.Event.Multiplier` albo w trakcie gry `MultiplierService:SetEventMultiplier(2)`.
- **Gamepassy** – w `EggConfig.Gamepasses` wpisz Id dla Hatch x3, x8 i Auto (0 = funkcja darmowa), a w `MultiplierConfig.Gamepasses` gamepassy typu „x2 Coins”. Klient sam proponuje zakup.
- **Skalowanie GUI** – `GameConfig.UI` (rozdzielczość referencyjna 1366×768, min/max, powiększenie dotykowe).

### Dodanie nowego peta
1. Dodaj wpis w `PetConfig.Pets` (Id, DisplayName, Rarity, Multiplier, Egg, Model, Flying).
2. Dodaj Id peta do listy `Pets` wybranego jajka w `EggConfig`.
3. Wstaw model do `ReplicatedStorage > Assets > Pets`. Nazwa ma być taka jak `Model`, model musi mieć ustawiony `PrimaryPart`, a przód modelu to oś −Z. Może to być dowolny MeshPart lub model, skrypty same go spawają i skalują.

### Dodanie nowego jajka
1. Dodaj wpis w `EggConfig.Eggs` i model jajka w `Assets > Eggs`.
2. Postaw na mapie model stojaka z tagiem **`EggStand`** i atrybutem **`EggId`** (najprościej skopiuj istniejący stojak). Opcjonalnie dodaj w nim BillboardGui `Info`, który skrypt sam wypełni.

### Strefy monet (opcjonalnie)
Dodaj niewidoczne części (`Transparency = 1`, `CanCollide = false`) nad podłożem mapy i nadaj im tag **`CoinZone`**. Wtedy monety pojawiają się tylko w strefach, na powierzchni znalezionej raycastem. Atrybuty strefy:
- `Currencies` (np. `"Turquoise,Rainbow"`) – waluty w tej strefie,
- `ValueMultiplier` (np. `3`) – mnożnik wartości monet,
- `Weight` – jak często wybierana jest strefa.

### Dźwięki
Domyślnie użyto dźwięków wbudowanych w klienta Roblox (`rbxasset://sounds/...`), które działają zawsze bez uploadu. Wersje różnią się wysokością tonu i układem w „arpeggio”. W `SoundConfig` możesz podmienić `Id` na dźwięki z Creator Store (`rbxassetid://...`).

---

## Bezpieczeństwo (serwer jest źródłem prawdy)

- Klient nigdy nie wysyła kwot, cen ani wyników losowania. Saldo zmienia wyłącznie `CurrencyService`.
- Każdy argument z klienta jest walidowany: typy, NaN, nieskończoności, długość stringów i format Id peta.
- Limity wywołań na gracza dla każdego remote'a (`GameConfig.RateLimits`) oraz cooldown otwierania jajek na serwerze.
- **Monety:** jednorazowe Id po stronie serwera, więc podwójne zebranie jest niemożliwe. Serwer sprawdza odległość postaci (promień + tolerancja). Odrzuconą monetę wysyła ponownie klientowi.
- **Jajka:** serwer sprawdza odległość od stojaka, gamepass, saldo i miejsce w ekwipunku. Losuje własnym `Random`, a opłatę pobiera i dodaje pety atomowo (bez yieldów), więc duplikacja jest niemożliwa. Jeśli coś się nie zgadza, nie pobiera monet.
- **Pety:** serwer sprawdza własność (uid w profilu gracza), blokadę przed usunięciem i limit założonych.
- **Dane:** blokada sesji chroni przed duplikowaniem przez szybkie przeskakiwanie między serwerami (szczegóły poniżej).

## Zapis danych (DataStoreService)
- Profil: waluty, pety (`P1`, `P2`, …: Id, Locked, Equipped), ustawienia, statystyki, wersja danych.
- `UpdateAsync` przy każdym zapisie. Autozapis co 90 s, zapis przy wyjściu gracza i przy zamykaniu serwera (`BindToClose`).
- **Blokada sesji:** profil należy do jednego serwera. Jeśli inny serwer jeszcze go trzyma, nowy serwer ponawia próby, a potem wyrzuca gracza z komunikatem „spróbuj ponownie”. Blokadę martwego serwera (po crashu) przejmuje po `SessionLockTimeout`.
- Uszkodzone lub stare dane są naprawiane (`DataTemplate.Reconcile`). Migracje dodajesz w `DataTemplate.Migrations` i zwiększasz `Version`.
- Gdy DataStore nie działa, gracz dostaje profil tymczasowy, który nigdy nie jest zapisywany, i widzi o tym komunikat.

---

## Dla programistów: źródła, budowanie, testy

Kod źródłowy leży w `src/` (konwencja Rojo: `*.server.luau` → Script, `*.client.luau` → LocalScript, `*.luau` → ModuleScript).
Plik `.rbxl` jest generowany skryptem [Lune](https://github.com/lune-org/lune), który buduje też modele 3D, GUI, remote'y i stojaki:

```bash
lune run build/build.luau
```

Testy (Lune) wczytują zbudowany plik `.rbxl` i uruchamiają prawdziwe skrypty gry:

```bash
lune run tests/run.luau
```

```bash
lune run tests/server_integration.luau
```

```bash
lune run tests/client_smoke.luau
```

- `tests/run.luau` – 23 testy logiki: konfiguracja zgodna ze specyfikacją, szanse (400 000 losowań), mnożniki, ekwipunek, naprawa danych, limiter, formatowanie.
- `tests/server_integration.luau` – 72 sprawdzenia całego serwera na atrapach usług Roblox (DataStore w pamięci z serializacją JSON). Obejmują monety, jajka, Auto Delete, akcje petów, zapis i ponowne wejście, blokadę sesji, awarię DataStore, `BindToClose` oraz próby exploitów.
- `tests/client_smoke.luau` – 43 sprawdzenia: serwer i **klient (wszystkie kontrolery)** w jednym procesie. Test klika przyciski GUI i przechodzi całą ścieżkę: monety, panel jajka, wyklucie (obie animacje), ekwipunek, pety w świecie, ustawienia, Auto Delete, Auto Hatch i ogłoszenia. Sprawdza też brak błędów wykonania.

Jeśli edytujesz skrypty bezpośrednio w Studio, pliki w `src/` się zdezaktualizują. Wybierz jeden sposób pracy: Studio albo `src/` + `build.luau` (lub Rojo).

## Weryfikacja i znane ograniczenia
- **Plik nie był uruchomiony w Roblox Studio** (to środowisko nie ma Studio). Zweryfikowano go:
  - wczytaniem zbudowanego `.rbxl`,
  - analizą typów `luau-lsp` z definicjami API Roblox (bez błędów),
  - 138 automatycznymi sprawdzeniami opisanymi wyżej,
  - renderami modeli i układu GUI (desktop i telefon).
- Atrapy w testach odtwarzają zachowanie usług Roblox, ale nie są nimi. Przy pierwszym uruchomieniu w Studio sprawdź Output pod kątem ostrzeżeń.
- Modele monet, jajek i petów są zbudowane z części (bez uploadowanych meshy). Możesz je podmienić na własne modele o tych samych nazwach.
- Wbudowanych dźwięków klienta jest tylko kilka, więc efekty audio są proste. Podmień je w `SoundConfig`.
- Monety są osobne dla każdego gracza (każdy widzi i zbiera własne). To upraszcza ochronę przed exploitami i działa na każdej mapie.
- Ogłoszenia na czacie korzystają z `TextChatService` (domyślny czat Roblox).
