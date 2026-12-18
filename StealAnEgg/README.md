# Steal an Egg: areny-biomy

Duży spawn z dwoma sklepami i 8 działkami, a za nim pięć aren, po jednej na każdy wysłany zrzut. Areny idą jedna za
drugą wzdłuż osi Z. Przez ścieżkę co 50 studów biegną białe linie z numerami.

## Spawn (Z od -420 do 62)

Spawn to otoczony klifami plac przed pierwszą areną. Aleja prowadzi z niego prosto na ścieżkę, pod bramą „ARENAS”.

- **Spawn:** na środku stoi wielkie złote jajko na schodkowym placu, a wokół niego 4 pady `SpawnLocation` (Neutral, bez
  ForceField).
- **2 sklepy:** `EggShop` („EGG SHOP”) i `GearShop` („GEAR SHOP”). Każdy ma ladę, półki z towarem, pasiastą markizę i
  szyld. W niewidocznej części `ShopPrompt` jest `ProximityPrompt` („Open shop”), a atrybut `Shop` niesie nazwę sklepu.
- **8 działek** (`Plots/Plot1`–`Plot8`), po 4 z każdej strony alei, każda 140×100 studów w swoim kolorze. Atrybuty
  działki to `PlotId`, `Owner` i `Locked`. Każda działka ma:
  - `Floor` i `Border` z wejściem od strony alei,
  - świecącą bramkę `Gate` (bez kolizji, do włączenia skryptem),
  - `LockButton`, `CollectPad` i niewidoczny `PlotSpawn`,
  - tabliczkę `Sign` z napisem „PLOT n” (TextLabel `Label`),
  - 10 postumentów `Slots/Slot1`–`Slot10` z Attachmentem `EggPoint` na wierzchu, w miejscu na jajko.
- **Wystrój:** latarnie, ławki, donice, drzewa, kwiaty i balony.

Nazwy sklepów, liczbę i rozmiar działek, kolory i miejsca na jajka zmieniasz w `CONFIG` w `luau/build_spawn.lua`.

| Arena | Zrzut | Z | Wygląd |
|---|---|---|---|
| **Meadow** | 1–2 | 62–582 | kanion z klifami po obu stronach, zielona szachownica; brzozy, dęby, słoneczniki i muchomory na ścieżce i na płaskich płaskowyżach; terakotowe i ośnieżone góry w tle |
| **Jungle** | 3 | 582–1122 | kanion z gliniastymi klifami i strumieniem z liliami wodnymi; piętrowe drzewa dżungli, paprocie, grządki czerwonych kwiatów, muchomory, różowe wiśnie, olbrzymie drzewo, ośnieżone szczyty |
| **Farm** | 4 | 1122–1702 | z jednej strony klif z tarasami, z drugiej pole za płotkiem; wiatraki, domki, studnie, tęczowe balony, chmury |
| **CandyLand** | 5 | 1702–2322 | czekoladowe klify z lukrem, miętowe pole, różowa ścieżka; lizaki, wata cukrowa, laski cukrowe, babeczki, donuty, lody, tort, domki z piernika |
| **Pastel** | 6 | 2322–2982 | turkusowe pole, liliowa ścieżka, szaroniebieskie klify z liliowym lukrem, lawendowe drzewka, turkusowa mgiełka |

## Gotowa mapa (bez wgrywania czegokolwiek)

- `map/StealAnEgg_Arenas.rbxl`: miejsce z wszystkimi arenami. Otwierasz je w Roblox Studio przez File > Open from
  File. Na starcie jest spawn, oświetlenie Łąki i skrypt `ArenaLighting`, który przy grze zmienia światło między
  arenami.
- `map/StealAnEgg_Arenas.rbxm`: cały model `Arenas` do wstawienia do Twojej gry (prawy klik na Workspace > Insert from
  File).
- `map/arenas/<Arena>.rbxm`: każda arena osobno (i `Spawn.rbxm`), gdy chcesz tylko wybrane. Wszystkie stoją na swoich
  miejscach na wspólnej osi Z.

Wszystko zbudowano ze zwykłych części Plastic ze studsami na wierzchu (`TopSurface = Studs`). Propsy to modele z
klocków, więc nie trzeba wgrywać tekstur ani meshy.

Liczba części na arenę (po odchudzeniu, wcześniej było ~68 tys. razem):

| Arena | Części |
|---|---|
| Meadow | ~4,3 tys. |
| Jungle | ~4,6 tys. |
| Farm | ~6,1 tys. |
| CandyLand | ~7,2 tys. |
| Pastel | ~7,3 tys. |
| Spawn | ~4,7 tys. |
| **Razem** | **~34 tys.** |

Jak to odchudzono:

- drzewa, balony i duże słodycze dalej niż 90 studów od środka ścieżki mają wersję z klocków 2-studowych,
- tarasy mają siatkę 8 studów,
- słupki są lżejsze (11 klocków zamiast 56–85),
- poszarpane krawędzie są szersze, a góry w grubszej siatce,
- drobne plamy na ścieżce wypadły,
- propsów, płotków i chmur jest mniej.

Te ustawienia są w `density`, `postName` i `mountainCell` w `luau/dress_arenas.lua`, a także w `dripWidth` i
`terraceCell` w `luau/build_arenas.lua`. Mapa z plików ustawia je w `tools/preview/harness.luau`.

Żeby przesunąć areny w inne miejsce mapy, wpisz `TARGET` w `luau/move_arenas.lua` i uruchom go w pasku komend. Wtedy
`ArenaZones` i `ArenaLighting` dalej wiedzą, gdzie są areny.

## Wersja z teksturami i MeshPartami (przez MCP Roblox Studio)

Ten sam układ, ale z teksturami studów, mieszanymi klifami i propsami jako MeshParty (1 część na prop zamiast
kilkudziesięciu), więc ta wersja jest znacznie lżejsza. Wymaga Studio podłączonego przez MCP albo ręcznego wgrania
plików:

1. Wgraj PNG z `textures/` (Asset Manager > Bulk Import albo `upload_image` w MCP), wpisz ID do
   `luau/set_texture_ids.lua` i uruchom go.
2. Zaimportuj `props/Meadow_Assets.glb`, `props/Candy_Assets.glb`, `props/Jungle_Assets.glb` i `props/Lobby_Assets.glb`
   (File > Import 3D),
   potem uruchom `luau/prep_props.lua`.
3. Utwórz w ServerStorage ModuleScripty `ArenaKit`, `LayeredFloor` i `TerraceKit` (źródła są w `luau/`).
4. Uruchom `luau/build_arenas.lua`, potem `luau/build_spawn.lua` i `luau/dress_arenas.lua`, a na końcu opcjonalnie
   `luau/move_arenas.lua`.

## Jak wygenerować ponownie

- Tekstury: `tools/textures/biome_textures.py` + `tools/textures/specs/*.json`.
- Propsy: `tools/blender/meadow_props.py`, `candy_props.py`, `jungle_props.py` i `lobby_props.py` (headless Blender
  albo `bpy`).
- Propsy jako klocki: `tools/blender/export_voxels.py` zapisuje `props/*_boxes*.json`.
- Mapa: `lune run tools/preview/harness.luau . map map` uruchamia skrypty z `luau/` na atrapie API Roblox i zapisuje
  wszystkie pliki z `map/`.

Nie sprawdzono w prawdziwym Studio:

- czy otwarte pliki i oświetlenie wyglądają tak jak w teście,
- w którą stronę są obrócone napisy z odległością,
- jak całość działa na telefonie.
