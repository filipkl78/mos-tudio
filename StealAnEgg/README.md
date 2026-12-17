# Steal an Egg: areny-biomy

Pięć aren, po jednej na każdy wysłany zrzut. Idą jedna za drugą wzdłuż osi Z. Przez ścieżkę co 50 studów biegną białe
linie z numerami.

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
- `map/arenas/<Arena>.rbxm`: każda arena osobno, gdy chcesz tylko wybrane. Wszystkie stoją na swoich miejscach na
  wspólnej osi Z.

Wszystko zbudowano ze zwykłych części Plastic ze studsami na wierzchu (`TopSurface = Studs`). Propsy to modele z
klocków, więc nie trzeba wgrywać tekstur ani meshy.

Liczba części na arenę:

| Arena | Części |
|---|---|
| Meadow | ~8,9 tys. |
| Jungle | ~9,3 tys. |
| Farm | ~13,9 tys. |
| CandyLand | ~17,5 tys. |
| Pastel | ~17,9 tys. |
| **Razem** | **~68 tys.** |

Drzewa daleko od ścieżki mają prostszą wersję z klocków 2-studowych. Do gry lepiej wstawić tylko potrzebne areny albo
użyć wersji z MeshPartami opisanej niżej.

Żeby przesunąć areny w inne miejsce mapy, wpisz `TARGET` w `luau/move_arenas.lua` i uruchom go w pasku komend. Wtedy
`ArenaZones` i `ArenaLighting` dalej wiedzą, gdzie są areny.

## Wersja z teksturami i MeshPartami (przez MCP Roblox Studio)

Ten sam układ, ale z teksturami studów, mieszanymi klifami i propsami jako MeshParty (1 część na prop zamiast
kilkudziesięciu), więc ta wersja jest znacznie lżejsza. Wymaga Studio podłączonego przez MCP albo ręcznego wgrania
plików:

1. Wgraj PNG z `textures/` (Asset Manager > Bulk Import albo `upload_image` w MCP), wpisz ID do
   `luau/set_texture_ids.lua` i uruchom go.
2. Zaimportuj `props/Meadow_Assets.glb`, `props/Candy_Assets.glb` i `props/Jungle_Assets.glb` (File > Import 3D),
   potem uruchom `luau/prep_props.lua`.
3. Utwórz w ServerStorage ModuleScripty `ArenaKit`, `LayeredFloor` i `TerraceKit` (źródła są w `luau/`).
4. Uruchom `luau/build_arenas.lua`, potem `luau/dress_arenas.lua`, a na końcu opcjonalnie `luau/move_arenas.lua`.

## Jak wygenerować ponownie

- Tekstury: `tools/textures/biome_textures.py` + `tools/textures/specs/*.json`.
- Propsy: `tools/blender/meadow_props.py`, `candy_props.py` i `jungle_props.py` (headless Blender albo `bpy`).
- Propsy jako klocki: `tools/blender/export_voxels.py` zapisuje `props/*_boxes*.json`.
- Mapa: `lune run tools/preview/harness.luau . map map` uruchamia skrypty z `luau/` na atrapie API Roblox i zapisuje
  wszystkie pliki z `map/`.

Nie sprawdzono w prawdziwym Studio:

- czy otwarte pliki i oświetlenie wyglądają tak jak w teście,
- w którą stronę są obrócone napisy z odległością,
- jak całość działa na telefonie.
