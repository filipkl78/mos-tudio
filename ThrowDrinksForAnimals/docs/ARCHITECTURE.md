# Architektura — THROW DRINKS FOR ANIMALS

## Drzewo projektu (Rojo)

```
src/
  ReplicatedStorage/Shared/        (współdzielone serwer + klient)
    Content.luau                   jedno wejście do wszystkich configów (rejestruje eventy)
    Net.luau                       lista RemoteEventów / RemoteFunction
    Config/                        Rarity, World, Drink, Animal, Pet, Upgrade, Training, Rebirth,
                                   Quest, Achievement, Event, Cosmetic, Monetization, Audio, Reward,
                                   Economy, Game
    Util/  Format, Signal, WeightedRandom, Formulas (cała matematyka gry)
    Visual/ ModelFactory (proceduralne modele), Animator (animacje), Fx (cząsteczki)
  ServerScriptService/Server/
    MainServer.server.luau         bootstrap: Net.Init → Init(S) → lobby → Start → reszta światów
    Services/*                     ~28 serwisów (patrz niżej), wspólny rejestr `S`
    World/WorldBuilder, Decor      generator 10 światów + lobby + strefa eventu
  ServerStorage/ServerData/CodesConfig.luau   kody (niewidoczne dla klienta)
  StarterPlayer/StarterPlayerScripts/Client/
    ClientMain.client.luau         bootstrap klienta
    Controllers/*                  dane, rzut, efekty, animacje, audio, pety, zwierzęta, świat...
    UI/*                           biblioteka UI, HUD, menu
```

## Zasada bezpieczeństwa
Klient **nigdy** nie decyduje o wyniku. Wysyła tylko intencje:
* `ThrowCharge` / `ThrowRelease {Meter, Auto}` — serwer sam liczy czas ładowania (miernik), sprawdza
  pozycję (pad), cooldown, liczy dystans, strefę, zwierzęta i nagrody.
* `TrainRep` — serwer sprawdza sesję stanowiska, dystans i interwał.
* `Action:InvokeServer(name, payload)` — router z rate-limitem per akcja, walidacją typów i `pcall`.

## Remotes (`ReplicatedStorage.Remotes`)
| Nazwa | Kierunek | Treść |
|---|---|---|
| ThrowCharge | C→S | — |
| ThrowRelease | C→S | `{Meter:number, Auto:bool}` |
| ThrowResult | S→C | `{Ok, Distance, Zone, ZoneName, Origin, Landing, Flight, Perfect, Crit, Lucky, Combo, Cash, Gems, Tokens, NewBest, Animals={{Id,Tier,New,Result}}, Drink, Boss}` |
| ThrowVisual | S→C | `{UserId, Drink, From, To, Flight, Trail, Landing}` (rzuty innych graczy) |
| TrainRep | C→S | — |
| DataSync | S→C | `{Full:bool, Data:table, ServerTime}` (pełna lub częściowa replika) |
| Notify | S→C | `{Type="Toast"/"Popup"/"Announce", Text, Kind, Icon, Title, Lines, Color}` |
| Fx | S→C | `{Type="Travel"/"GateOpen"/"Rebirth"/"Fusion"/"PetFusion"/"Secret"/"Teleport"/"BossSpawn"/"BossEnd"/"TradeInvite"/"TradeUpdate"/"TradeClosed", ...}` |
| Action (RF) | C→S | `(name, payload) -> {Ok, Error?, ...}` |

## Akcje (`Action`)
Drinks: `BuyDrink{Id}` `EquipDrink{Id}` `UpgradeDrink{Id}` `EquipBestDrink`
Animals: `SellAnimal{Key,Amount}` `SellAllAnimals{MaxRarity}` `FavoriteAnimal{Key}` `SetShowcase{Keys}` `ClaimCollection{World,Percent}`
Fusion: `FuseAnimal{Key}` `FuseAllAnimals`
Pets: `HatchEgg{Egg,Count}` `EquipPet{Uid}` `UnequipPet{Uid}` `UnequipAllPets` `EquipBestPets` `LockPet{Uid}` `DeletePets{Uids}` `UpgradePet{Uid}` `FusePets{Uid}`
Trade: `TradeRequest{UserId}` `TradeRespond{Accept}` `TradeSetOffer{Uids}` `TradeReady{Ready}` `TradeCancel`
Upgrades: `BuyUpgrade{Id,Count}` `BuyWorldPerk{Id}`
Training: `StartTraining{Station}` `StopTraining` `UpgradeStation{Station}`
Worlds: `UnlockWorld{World}` `Travel{World=number|"Event"}`
Rebirth: `Rebirth` `BuyRebirthItem{Id}`
Quests/Achievements: `ClaimQuest{Category,Index|Chain}` `ClaimAchievement{Id}`
Rewards: `ClaimDaily` `ClaimPlaytime{Index}` `RedeemCode{Code}`
Shop: `BuyGamePass{Key}` `BuyProduct{Key}` `BuyGemItem{Id}` `BuyEventItem{Index}` `BuyCosmetic{Category,Id}` `EquipCosmetic{Category,Id}`
Misc: `SetSetting{Key,Value[,Rarity]}` `GetProfile{UserId}` `SetTutorialStep{Step}`

## Atrybuty
* Player: `DataLoaded`, `Location` ("World:N" / "Event"), `World`, `EquippedDrink`, `EquippedPets` ("Id:Tier,…"),
  `TrainingStation`, `ThrowStyle`, `LandingEffect`, `Trail`, `IncomePerSecond`
* ReplicatedStorage: `WorldsBuilt`, `WorldsReady`, `ActiveEvent`, `EventEndsAt`, `BossWorld`, `ForceEvent`
* ProximityPrompt (obsługa po stronie klienta): `Action` = `OpenMenu` (+`Menu`, `World`, `Egg`) / `Train` (+`Station`) / `Gate` (+`World`) / `Travel` (+`World`)
* Serwerowe prompty: tagi `SecretChest` (atrybut `SecretId`), `TeleportPad` (`TeleportTo`, `World`)
* Boss: `Workspace.Bosses.SecretBoss` z atrybutami `AnimalId, World, HP, MaxHP, EndsAt` (klient renderuje model)

## Dane gracza (DataStore, wersja `GameConfig.DataVersion`)
Cash, Gems, RebirthTokens, WorldTokens, EventTokens{event}, ThrowPower, BestDistance, Rebirths,
Drinks{Owned{id={Level}}, Equipped}, Animals{"Id:Tier"=count}, Favorites, Index{id={C,T,F}},
Pets{Inventory{uid={Id,Tier,Level,XP,Locked}}, Equipped[], NextId}, Worlds{Unlocked{"n"=true}, Current, Highest, HighestEver},
Upgrades, RebirthShop, StationLevels, WorldPerks, Quests{Daily,Weekly,Chains,Event}, Achievements, Stats{…},
Boosts{type=expiresAt}, Settings, Cosmetics, Daily, Playtime, Secrets, Codes, Collection, Showcase, Milestones,
Purchases (prywatne), Passes, LastOnline, Created, TutorialStep.

Zapis: `UpdateAsync` + session lock (JobId), retry z backoffem, autosave co 150 s (rozłożony),
zapis przy wyjściu i w `BindToClose`, migracje (`MIGRATIONS`) + uzupełnianie brakujących kluczy.
W Studio bez dostępu do API automatycznie używany jest magazyn w pamięci.

## Dodawanie treści
* Napój: `DrinkConfig` → `add { ... }` (model, statystyki, cena jako ułamek kosztu kolejnego świata).
* Zwierzę: `AnimalConfig` → `A(world, zone, id, name, rarity, mult, trait, model, opis)`.
* Event: skopiuj wpis w `EventConfig.Events` — lokacja, sklep, questy, jajko, zakładka Index powstają automatycznie.
* Świat ręcznie budowany: umieść model `Workspace.Worlds.World<N>` z atrybutem `Handcrafted = true`.

## Testy
* `tests/validate_content.luau` — spójność treści i formuł.
* `tests/balance_sim.luau` — symulacja tempa progresji (wynik w `docs/balance_sim_output.txt`).
* `tests/integration.luau` + `tests/mock/` — emulator Roblox: instancje walidują każdą nazwę i typ
  właściwości wg API (`tests/mock/api.luau`, generowany przez `gen_api.py` z definicji luau-lsp),
  wirtualny zegar i scheduler `task.*`, serwisy, DataStore z serializacją JSON, most Remote'ów
  kopiujący argumenty jak sieć. Uruchamia prawdziwe `MainServer` i `ClientMain`.
* `tests/gen_economy_doc.luau` — generuje `docs/ECONOMY.md`.
* `tests/preview/` — podgląd wizualny: `export.luau` (modele i światy → JSON), `export_ui.luau`
  (drzewo ScreenGui dla profili urządzeń → JSON), `viewer.js` (three.js), `ui.js` (layout GUI Robloxa
  w HTML), `render.mjs` (Playwright → PNG w `tests/preview/out/shots/`).

## Responsywny interfejs
`UIController` udostępnia `UI.Canvas()` (rozmiar ekranu w jednostkach UI po `UIScale`), `UI.IsTouch()`,
`UI.IsCompact()` (wysokość < 640 jednostek — telefony), `UI.ThumbstickTop()` / `UI.JumpTop()` (strefy
kontrolek dotykowych), `UI.OnLayout(fn)` i `UI.OnMenuChanged(fn)`. HUD przelicza układ szyn przycisków
przy każdej zmianie rozmiaru; okna nigdy nie wychodzą poza ekran, panele szczegółów mają przewijane
statystyki.
