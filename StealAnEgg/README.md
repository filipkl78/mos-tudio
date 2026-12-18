# Steal an Egg: spawn i areny-biomy

Spawn jest na środku mapy. Ma 6 działek i 2 sklepy, a z jego czterech boków wychodzą areny zrobione według wysłanych
zrzutów. Pastel ciągnie się dalej za Candy Land, a na spawnie stoi portal prosto do niej. Przez każdą ścieżkę co 50
studów biegną białe linie z odległością od spawnu.

| Arena | Zrzut | Kierunek ze spawnu | Wygląd |
|---|---|---|---|
| **Meadow** | 1–2 | północ (+Z) | kanion z klifami po obu stronach, zielona szachownica; brzozy, dęby, słoneczniki i muchomory; góry w tle |
| **Farm** | 4 | wschód (+X) | z jednej strony klif z tarasami, z drugiej pole za płotkiem; wiatraki, domki, studnie, balony |
| **CandyLand** | 5 | południe (−Z) | czekoladowe klify z lukrem, miętowe pole, różowa ścieżka, słodycze |
| **Pastel** | 6 | południe, dalej za Candy Land, plus portal | turkusowe pole, liliowa ścieżka, szaroniebieskie klify z liliowym lukrem |
| **Jungle** | 3 | zachód (−X) | kanion z gliniastymi klifami i strumieniem z liliami; piętrowe drzewa dżungli, ośnieżone szczyty |

## Spawn (kwadrat 600×600 wokół środka mapy)

- **Środek:** wielkie złote jajko na schodkowym placu i 4 pady `SpawnLocation` (Neutral, bez ForceField).
- **Aleje:** dwie kamienne aleje na krzyż. Prowadzą do czterech wyjść na ścieżki aren, a nad każdym wyjściem stoi
  brama z nazwą areny. Narożniki między arenami zamykają klify.
- **6 działek** (`Plots/Plot1`–`Plot6`), w ćwiartkach między alejami. Każda ma 100×90 studów, swój kolor i wejście od
  najbliższej alei. Atrybuty działki to `PlotId`, `Owner` i `Locked`. Każda działka ma:
  - `Floor` i `Border` z wejściem,
  - świecącą bramkę `Gate` (bez kolizji, do włączenia skryptem),
  - `LockButton`, `CollectPad` i niewidoczny `PlotSpawn`,
  - tabliczkę `Sign` z napisem „PLOT n” (TextLabel `Label`),
  - 10 postumentów `Slots/Slot1`–`Slot10` z Attachmentem `EggPoint` na jajko.
- **2 sklepy:** `EggShop` („EGG SHOP”) i `GearShop` („GEAR SHOP”). Każdy ma ladę, półki z towarem, markizę i szyld.
  W niewidocznej części `ShopPrompt` jest `ProximityPrompt` („Open shop”), a atrybut `Shop` niesie nazwę sklepu.
- **Portal do Pastel:** `Portals/Portal_Pastel` ma `PortalPad` z atrybutem `Target`. Skrypt `PortalScript` przenosi
  gracza na znacznik `ArenaStart` areny, twarzą wzdłuż ścieżki. Każda arena ma taki znacznik, więc łatwo dodać kolejne
  portale.
- **Wystrój:** latarnie, ławki, drzewa, kwiaty i balony.

Działki, sklepy, wyjścia i portale zmieniasz w `CONFIG` w `luau/build_spawn.lua`. Kierunki aren ustawiasz w polu
`spoke` (0 północ, 90 wschód, 180 południe, −90 zachód) w `luau/build_arenas.lua`.

## Gotowa mapa (bez wgrywania czegokolwiek)

- `map/StealAnEgg_Arenas.rbxl`: cała mapa (spawn i wszystkie areny). Otwierasz ją w Roblox Studio przez File > Open
  from File.
- `map/StealAnEgg_Arenas.rbxm`: cały model `Arenas` do wstawienia do Twojej gry (prawy klik na Workspace > Insert from
  File).
- `map/arenas/<Nazwa>.rbxm`: spawn i każda arena osobno. Każdy plik stoi na swoim miejscu względem środka spawnu.

Wszystko zbudowano ze zwykłych części Plastic ze studsami na wierzchu. Propsy to modele z klocków, więc nie trzeba
wgrywać tekstur ani meshy.

Liczba części:

| Część mapy | Części |
|---|---|
| Spawn | ~2,7 tys. |
| Meadow | ~4,4 tys. |
| Jungle | ~4,7 tys. |
| Farm | ~6,4 tys. |
| CandyLand | ~7,0 tys. |
| Pastel | ~7,3 tys. |
| **Razem** | **~32,5 tys.** |

Plik z mapą jest odchudzony:

- drzewa, balony i duże słodycze dalej niż 90 studów od środka ścieżki są z klocków 2-studowych,
- tarasy mają siatkę 8 studów,
- słupki są lżejsze,
- propsów jest mniej.

Te ustawienia to `density`, `postName` i `mountainCell` w `luau/dress_arenas.lua` oraz `dripWidth` i `terraceCell` w
`luau/build_arenas.lua`. Mapa z plików ustawia je w `tools/preview/harness.luau`.

Żeby przenieść całość w inne miejsce, wpisz `TARGET` (środek spawnu) w `luau/move_arenas.lua` i uruchom go w pasku
komend. `ArenaZones` i `ArenaLighting` dalej wiedzą, gdzie co jest.

## Wersja z teksturami i MeshPartami (przez MCP Roblox Studio)

Ten sam układ, ale z teksturami studów, mieszanymi klifami i propsami jako MeshParty (1 część na prop), więc jest dużo
lżejsza. Wymaga Studio podłączonego przez MCP albo ręcznego wgrania plików:

1. Wgraj PNG z `textures/` (Asset Manager > Bulk Import albo `upload_image` w MCP), wpisz ID do
   `luau/set_texture_ids.lua` i uruchom go.
2. Zaimportuj `props/Meadow_Assets.glb`, `props/Candy_Assets.glb`, `props/Jungle_Assets.glb` i `props/Lobby_Assets.glb`
   (File > Import 3D), potem uruchom `luau/prep_props.lua`.
3. Utwórz w ServerStorage ModuleScripty `ArenaKit`, `LayeredFloor` i `TerraceKit` (źródła są w `luau/`).
4. Uruchom po kolei `luau/build_arenas.lua`, `luau/build_spawn.lua` i `luau/dress_arenas.lua`. Ten ostatni na końcu
   obraca areny w ich kierunki. Na koniec, jeśli chcesz, uruchom `luau/move_arenas.lua`.

## Jak wygenerować ponownie

- Tekstury: `tools/textures/biome_textures.py` + `tools/textures/specs/*.json`.
- Propsy: `tools/blender/meadow_props.py`, `candy_props.py`, `jungle_props.py` i `lobby_props.py` (headless Blender
  albo `bpy`).
- Propsy jako klocki: `tools/blender/export_voxels.py` zapisuje `props/*_boxes*.json`.
- Mapa: `lune run tools/preview/harness.luau . map map` uruchamia skrypty z `luau/` na atrapie API Roblox i zapisuje
  wszystkie pliki z `map/`.

Nie sprawdzono w prawdziwym Studio:

- czy otwarte pliki, oświetlenie i portal działają jak w teście,
- w którą stronę są obrócone napisy z odległością,
- jak całość działa na telefonie.
