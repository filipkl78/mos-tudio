# 🥤 THROW DRINKS FOR ANIMALS 🐾

Kompletna gra typu **Simulator** na Roblox: rzucasz napojami, żeby przyciągać zwierzęta,
zwierzęta zarabiają dla Ciebie pieniądze, a Ty trenujesz siłę rzutu, kupujesz lepsze napoje
i odblokowujesz kolejne światy — aż do Divine Realm, rebirthów i polowania na zwierzęta Infinity.

* **~18 400 linii Luau** w 92 modułach (serwer 6.5k, klient 6.8k, wspólne 5k) + 3.2k linii testów
* **10 światów**, **89 napojów**, **176 zwierząt**, **106 petów**, **19 jajek**, **97 zadań**,
  **17 osiągnięć** (wielopoziomowych), **6 eventów**, **20 sekretów**, **19 menu**
* Cała logika rozgrywki po stronie serwera, klient wysyła wyłącznie intencje
* Grafika w 100% proceduralna (modele z części) i dźwięki wbudowane w klienta Roblox — gra działa
  **bez wgrywania żadnych assetów**
* HUD i menu dopasowują się do PC, laptopa, tabletu i telefonu (przyciski omijają joystick i skok)

## 📸 Jak to wygląda

Zrzuty wygenerowane automatycznie z prawdziwego kodu gry (patrz „Podgląd wizualny” niżej).

| Lobby — widok gracza | Lobby z góry |
|---|---|
| ![Widok gracza](docs/screenshots/world1_player.jpg) | ![Lobby](docs/screenshots/world1_lobby.jpg) |
| **Fontanna z gigantycznym napojem świata** | **Laboratorium fuzji** |
| ![Fontanna](docs/screenshots/world1_fountain.jpg) | ![Fusion Lab](docs/screenshots/world1_fusionlab.jpg) |

**Światy 2–10** (każdy ma własny motyw, horyzont, wystrój i nazwy stref):

![Światy 2-10](docs/screenshots/worlds_2_to_10.jpg)

**Interfejs — PC i telefon:**

| HUD (1920×1080) | Menu napojów |
|---|---|
| ![HUD PC](docs/screenshots/ui_pc_hud.jpg) | ![Napoje](docs/screenshots/ui_pc_drinks.jpg) |
| **HUD na telefonie (844×390)** | **Zwierzęta na telefonie** |
| ![HUD telefon](docs/screenshots/ui_phone_hud.jpg) | ![Zwierzęta telefon](docs/screenshots/ui_phone_animals.jpg) |

**Modele** (zwierzęta świata 1 i 7, napoje świata 10, jajka):

![Zwierzęta świat 1](docs/screenshots/animals_world1.jpg)
![Zwierzęta świat 7](docs/screenshots/animals_world7.jpg)
![Napoje świat 10](docs/screenshots/drinks_world10.jpg)
![Jajka](docs/screenshots/eggs.jpg)

---

## 🚀 Uruchomienie

### Opcja A — gotowy plik miejsca (najprościej)
1. Otwórz **`build/ThrowDrinksForAnimals.rbxlx`** w Roblox Studio (File → Open from File).
2. Naciśnij **Play**. Serwer wygeneruje lobby natychmiast, a pozostałe 9 światów w ciągu kilku sekund.

### Opcja B — Rojo (do dalszego rozwoju)
1. Zainstaluj [Rojo 7](https://rojo.space) i plugin Rojo w Studio.
2. W katalogu `ThrowDrinksForAnimals/` uruchom `rojo serve`, w Studio kliknij **Connect**.
3. Plik miejsca zbudujesz poleceniem `rojo build default.project.json -o build/ThrowDrinksForAnimals.rbxlx`.

### Zapis danych w Studio
Bez dostępu do API gra automatycznie używa magazynu w pamięci (postęp nie jest zapisywany
między sesjami — w Output zobaczysz ostrzeżenie). Żeby testować prawdziwy DataStore:
**opublikuj grę → Game Settings → Security → Enable Studio Access to API Services**.

### Publikacja
1. **File → Publish to Roblox**.
2. Game Settings → Avatar: zalecany **R15** (animacje działają też dla R6).
3. **Monetyzacja**: utwórz Game Passy i Developer Products w Creator Dashboard i wklej ich ID w
   `src/ReplicatedStorage/Shared/Config/MonetizationConfig.luau`.
   Dopóki ID = 0: w Studio zakup jest **symulowany** (do testów), na serwerze live przedmiot jest ukryty.
4. Dodaj swój UserId do `GameConfig.Admins`, jeśli chcesz komend testowych poza Studio.

---

## 🎮 Sterowanie

| Akcja | PC | Telefon / tablet | Kontroler |
|---|---|---|---|
| Ładowanie i rzut | przytrzymaj LPM na padzie lub **F** | przytrzymaj przycisk **THROW** | **R2** |
| Trening (na stanowisku) | LPM / **F** / przycisk TRAIN | przycisk **TRAIN** | **R2** |
| Interakcja (sklep, brama, stanowisko) | **E** | dotknij promptu | **X** |
| Zamknij menu | **Esc** | ✕ | **B** |
| Nawigacja po HUD | mysz | dotyk | **Select**, potem D-pad |
| Skróty menu | B napoje, G zwierzęta, P pety, U ulepszenia, Q zadania, M światy, J index | — | — |

Zwolnij miernik w **żółtej strefie PERFECT** (+30% dystansu). Seria szybkich rzutów buduje **COMBO**.

---

## 🧩 Systemy (wszystkie działające i połączone)

**Rzucanie** — miernik siły liczony **przez serwer z jego własnego zegara** (klient nie może sfałszować
PERFECT), animacje zależne od kategorii napoju (overhand, sidearm, lob, spin, slam), napój lecący po
paraboli z obrotem, śladem i cząsteczkami, fala uderzeniowa + kałuża + kosmetyczny efekt lądowania,
licznik dystansu, rekord, **Perfect / Critical / Lucky / Combo**, kamera podążająca za rzutem, rzuty
innych graczy widoczne dla wszystkich, **Auto Throw**.

**Napoje** — 10 kategorii rzadkości, w każdym świecie sklep z 6 napojami, napoje sekretne (jaskinie),
eventowe, za zadania, osiągnięcia, rebirth i kody. Każdy ma własny model 3D (13 typów: butelka,
puszka, karton, kubek, bubble tea, kufel, szklanka, kokos, kielich, mikstura, kolba, kula…), ikonę 3D,
statystyki (Power, Distance, Attraction Radius, Luck, Rarity Bonus, Value), cenę, efekty cząsteczkowe,
dźwięki i poziomy ulepszeń 0–10.

**Zwierzęta** — 176 gatunków na 8 planach budowy (czworonogi, dwunogi, ptaki, ryby/wieloryby, węże,
smoki, owady, „bloby”) z dziesiątkami cech wyglądu (rogi, poroże, skrzydła, aureole, korony, grzywy,
pancerze, płomienne ogony…), animacje bezczynności, chodu, picia i radości, efekty zależne od rzadkości.
Każdy gatunek ma **unikalną cechę** (bonus do cash/luck/treningu/dystansu/gemów/kryt./wartości rzutu),
więc nawet podstawowe zwierzęta mają sens. Przyciągnięte zwierzęta podbiegają do napoju, piją,
cieszą się i lecą do gracza. **Kinematiki** dla Legendary+ (krótkie, bez zasłaniania gry).

**Kolekcja** — limit miejsca (rozbudowywany), **Auto Sell** wg rzadkości, „zamień najgorsze” gdy pełno,
ulubione, sprzedaż, sortowanie i wyszukiwarka, **gablota** (3 zwierzęta w profilu), **Index / Bestiary**
z procentem ukończenia, sylwetkami nieodkrytych, szansami w strefach i **nagrodami za kolekcję**.

**Fuzja** — 5 identycznych → Silver ×6 → Golden ×40 → Rainbow ×250 → Cosmic ×1500, zmiana wyglądu
i efektów, animacja, „Fuse All”.

**Ekonomia** — Cash, Gems, Rebirth Tokens, World Tokens, waluta każdego eventu; dochód/s z panelem,
AFK (offline) earnings, boosty czasowe, perki za World Tokens. Pełna tabela: [`docs/ECONOMY.md`](docs/ECONOMY.md).

**Trening** — 4 stanowiska w każdym świecie (Pull-up Bar, Dumbbells, Weight Machine, Power Machine,
Cosmic/Divine Training Device), wymagania mocy, animacje postaci, ulepszanie stanowisk, Training
Multiplier/Speed, **Auto Train** (wykonywany przez serwer).

**10 światów** — Green Paradise (lobby), Tropical Island, Wild Jungle, Frozen Kingdom, Candy Land,
Desert Empire, Volcano World, Cyber City, Galaxy World, Divine Realm. Każdy ma własny hub, pole rzutu
z 6 strefami (~1600 studów), unikalną scenerię (≈70 rodzajów dekoracji), kolorystykę, oświetlenie,
atmosferę, muzykę, ambient, zwierzęta, napoje, stanowiska, sklep, jajko, zadania, sekretną jaskinię
i ukrytą skrzynię. **Bramy** pokazują nazwę świata, podgląd 3D, wymagania z paskami postępu i koszt;
otwierają się z animacją.

**Rebirth** — reset wybranych postępów za stałe mnożniki i tokeny; zwierzęta, pety i rzadkie przedmioty
zostają. Rebirth Shop (12 przedmiotów), 11 kamieni milowych, ranking rebirthów.

**Pety** — 19 jajek (światowe, gemowe, eventowe), boosty Cash/Training/Luck/Range/Gems, podążanie za
graczem, Equip/Unequip/Equip Best/Auto Equip, poziomy (XP + gemy), fuzja 3→Golden→Rainbow, blokada,
usuwanie i **bezpieczny handel** między graczami (odliczanie, ponowna walidacja, zapis obu profili).

**Zadania** — Daily (3/dzień), Weekly (3/tydzień), World (5 na świat), łańcuchy Throw / Collection /
Training / Rebirth i **ukryte** Secret; nagrody: cash, gemy, boosty, ekskluzywne napoje i zwierzęta, tytuły.

**Eventy** — Halloween, Christmas, Easter, Summer (wg kalendarza) oraz rotacyjne Space / Rainbow.
Każdy ma osobną lokację, walutę, sklep, napoje, 6 ekskluzywnych zwierząt, jajko z 4 petami i zadania.
Nowy event = nowy wpis w `EventConfig` (reszta generuje się sama).

**Sekrety i bossy** — w każdym świecie ukryte przejście do podziemnej jaskini z sekretnym napojem
i skrzynią + ukryta „Mystery Chest”; zwierzęta Secret/Cosmic/Infinity; **Secret Boss Events** co
15–25 min (rzuty trafiają w bossa, nagrody wg obrażeń, rzadkie dropy).

**Dodatki** — osiągnięcia z nagrodami, login streak (7 dni), prezenty za czas gry, kody, tytuły nad
głową, trails, style rzutu, efekty lądowania, ogłoszenia serwerowe i globalne (MessagingService),
**6 globalnych leaderboardów** w lobby (OrderedDataStore), samouczek dla nowych graczy, profil gracza.

---

## 🛡️ Bezpieczeństwo i dane

* Wszystkie operacje (rzuty, zakupy, zdobywanie zwierząt, zarobki, ulepszenia, rebirth, fuzja, światy,
  handel, nagrody) są **liczone i walidowane na serwerze**.
* Router akcji: rate limiting per akcja, walidacja typów, `pcall`, system „strike” z kickiem.
* Kontrola odległości (pad, stanowiska, skrzynie), kosztów, posiadania przedmiotów, cooldownów.
* DataStore: `UpdateAsync` + **session lock**, retry z backoffem, kontrola budżetu, autozapis co 150 s
  (rozłożony), zapis przy wyjściu i w `BindToClose`, wersjonowanie + migracje, czyszczenie NaN/inf.
* Developer Products: idempotentny `ProcessReceipt` (każdy zakup przyznany dokładnie raz, zapis od razu).
* Replikacja danych do klienta w paczkach (tylko zmienione klucze, max 5×/s).

## ⚙️ Optymalizacja
StreamingEnabled (pola i bramy „Persistent”), zakotwiczone części bez kolizji i cieni w dekoracjach,
zwierzęta/pety/efekty renderowane **po stronie klienta** (zero kosztu serwera), LOD i limity
(max 14 przyciąganych zwierząt naraz, pety innych graczy do 160 studów), jedna pętla dla wielu
zadań serwera, tryb Low Graphics, dławienie odświeżania menu.

---

## 🛠️ Komendy testowe (Studio lub admin)
`/tdfa cash 1e9` · `/tdfa gems 1000` · `/tdfa power 1e6` · `/tdfa tokens 50` · `/tdfa world 5`
· `/tdfa rebirths 10` · `/tdfa boss` · `/tdfa event Halloween` · `/tdfa animal Phoenix 2`

## 🧪 Testy
Wymagany [Lune](https://github.com/lune-org/lune) 0.8+ (uruchamiaj w katalogu `ThrowDrinksForAnimals/`):

| Polecenie | Co sprawdza |
|---|---|
| `lune run tests/validate_content.luau` | spójność wszystkich configów (odwołania, modele, szanse, nagrody, formuły) |
| `lune run tests/balance_sim.luau 40` | symulacja gracza przez 10 światów i rebirthy (tempo progresji) |
| `lune run tests/integration.luau` | **pełny test end-to-end**: emulator Roblox (walidacja każdej właściwości i typu wg API Roblox), uruchamia prawdziwy serwer i klienta, gra przez wszystkie systemy, klika każdy przycisk UI, zapisuje i wczytuje dane (132 sprawdzenia) |
| `lune run tests/gen_economy_doc.luau` | generuje `docs/ECONOMY.md` z aktualnych configów |

Analiza statyczna: `rojo sourcemap default.project.json -o sourcemap.json` i
`luau-lsp analyze --sourcemap=sourcemap.json --definitions=globalTypes.d.luau src`.

### 📸 Podgląd wizualny (`tests/preview/`)
Renderuje modele, światy i interfejs bez Roblox Studio — z prawdziwego kodu gry uruchomionego w emulatorze:

```bash
cd tests/preview && npm install && cd ../..          # three.js, czcionki, emoji (jednorazowo)
lune run tests/preview/export.luau models            # wszystkie zwierzęta, napoje, pety, jajka, tiery, pozy
lune run tests/preview/export.luau world 1           # cały świat 1 (hub, pole, wystrój, zwierzęta)
lune run tests/preview/export_ui.luau phone          # HUD + 19 menu; profile: pc laptop phone phone_small tablet
node tests/preview/render.mjs sheets                 # arkusze modeli  -> tests/preview/out/shots/
node tests/preview/render.mjs world 1                # ujęcia kamery świata
node tests/preview/render.mjs ui                     # zrzuty UI (+ raport przepełnionych tekstów)
```
Renderer UI odtwarza layout Robloxa (UDim2, AnchorPoint, UIListLayout/UIGridLayout, UIPadding, UIScale,
TextScaled, UIStroke, UIGradient, ViewportFrame) oraz rysuje przyciski Roblox, joystick i skok, żeby
sprawdzić kolizje na telefonach.

## 📁 Struktura
Szczegóły architektury, lista Remote'ów, akcji, atrybutów i schemat danych: [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

```
src/ReplicatedStorage/Shared   Config/ (17 configów) · Util/ (Formulas, Format, Signal) · Visual/ (ModelFactory, Animator, Fx) · Net · Content
src/ServerScriptService/Server MainServer · Services/ (28 serwisów) · World/ (WorldBuilder, Decor)
src/ServerStorage/ServerData   CodesConfig (kody — niewidoczne dla klienta)
src/StarterPlayer/.../Client   ClientMain · Controllers/ (10) · UI/ (Lib, Theme, HUD, Notifications, MenuKit, Menus/19)
tests/                         walidacja, symulacja balansu, emulator Roblox + test integracyjny, preview/ (podgląd wizualny)
```

## ➕ Rozbudowa
* **Napój**: `DrinkConfig` → `add { ... }` (cena jako ułamek kosztu następnego świata).
* **Zwierzę**: `AnimalConfig` → `A(świat, strefa, id, nazwa, rzadkość, mnożnik, cecha, model, opis)`.
* **Event**: skopiuj wpis w `EventConfig.Events`.
* **Własna mapa świata**: wstaw model `Workspace.Worlds.World<N>` z atrybutem `Handcrafted = true` —
  generator go nie nadpisze.
* **Muzyka**: wklej ID utworów (np. z Creator Store) w `AudioConfig.MusicTracks`; domyślnie każdy świat
  ma własną proceduralną melodię.
* Po zmianach w ekonomii uruchom `balance_sim` i `gen_economy_doc`.

## ⚠️ Uwagi
* Gra była testowana analizą statyczną (luau-lsp z definicjami API Roblox) oraz emulatorem
  uruchamiającym prawdziwy kod serwera i klienta. Przed publikacją warto zagrać w Studio i na
  telefonie — emulator nie ocenia wyglądu modeli, czytelności UI ani realnej wydajności.
* Modele i ikony są proceduralne (z części) — można je zastąpić własnymi meshami bez zmian w logice.
* ID Game Passów / Developer Products trzeba utworzyć samodzielnie (patrz „Publikacja”).
