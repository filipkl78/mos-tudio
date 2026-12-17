# Steal an Egg: areny-biomy

Dwie areny, które idą jedna za drugą wzdłuż osi Z. Wyglądają jak na referencjach: ścieżka (lane) z białymi liniami co
50 studów, po jednej stronie schodkowy klif z płaskowyżem i tarasami, po drugiej otwarte pole z płotkiem i słupkami.

| Arena | Z | Wygląd |
|---|---|---|
| **Meadow** (Łąka) | 62–662 | zielona szachownica, klify z ziemi z trawą; dęby, brzozy, sosny, kwitnące drzewa, słoneczniki, muchomory, wiatraki, domki, studnie, tęczowe balony, chmury |
| **CandyLand** (Cukierkowa) | 662–1442 | różowa ścieżka z miętowymi i kremowymi plamami, czekoladowe klify z lukrem, miętowe pole; lizaki, drzewa z waty cukrowej, laski cukrowe, babeczki, donuty, lody, tort, domki z piernika, pasiaste balony |

## Gotowa mapa (bez wgrywania czegokolwiek)

- `map/StealAnEgg_Arenas.rbxl`: miejsce do otwarcia w Roblox Studio (File > Open from File). Zawiera areny, spawn na
  starcie ścieżki, oświetlenie Łąki i skrypt `ArenaLighting`, który przy grze zmienia światło między arenami.
- `map/StealAnEgg_Arenas.rbxm`: sam model `Arenas` do wstawienia do Twojej gry (prawy klik na Workspace > Insert from
  File).

Wszystko zbudowano ze zwykłych części Plastic ze studsami na wierzchu (`TopSurface = Studs`). Propsy to modele z
klocków, więc nie trzeba wgrywać tekstur ani meshy. Razem jest około **37 tys. części**: około 15 tys. na Łące i około
22 tys. na Cukierkowej. Drzewa daleko od ścieżki mają prostszą wersję z klocków 2-studowych.

Żeby przesunąć areny w inne miejsce mapy, wpisz `TARGET` w `luau/move_arenas.lua` i uruchom go w pasku komend. Wtedy
`ArenaZones` i `ArenaLighting` dalej wiedzą, gdzie są areny.

## Wersja z teksturami i MeshPartami (przez MCP Roblox Studio)

To ten sam wygląd co na zrzutach z gry ze skilla: tekstury studów, mieszane klify i nie powtarzające się podłogi. Propsy
są tam MeshPartami (1 część na prop zamiast kilkudziesięciu), więc ta wersja jest znacznie lżejsza. Wymaga Studio
podłączonego przez MCP albo ręcznego wgrania plików:

1. Wgraj PNG z `textures/` (Asset Manager > Bulk Import albo `upload_image` w MCP), wpisz ID do
   `luau/set_texture_ids.lua` i uruchom go.
2. Zaimportuj `props/Meadow_Assets.glb` i `props/Candy_Assets.glb` (File > Import 3D), potem uruchom
   `luau/prep_props.lua`.
3. Utwórz w ServerStorage ModuleScripty `ArenaKit`, `LayeredFloor` i `TerraceKit` (źródła są w `luau/`).
4. Uruchom `luau/build_arenas.lua`, potem `luau/dress_arenas.lua`, a na końcu opcjonalnie `luau/move_arenas.lua`.

## Jak to zrobiono / jak wygenerować ponownie

- Tekstury: `tools/textures/biome_textures.py` + `tools/textures/specs/*.json` (Python, numpy, Pillow).
- Propsy: `tools/blender/meadow_props.py` i `candy_props.py` (voxel_kit ze skilla, headless Blender albo `bpy`). Pliki
  GLB, podglądy i rozmiary są w `props/`.
- Propsy jako klocki: `tools/blender/export_voxels.py` zapisuje `props/*_boxes*.json`.
- Mapa: `lune run tools/preview/harness.luau . map map` uruchamia `build_arenas.lua` i `dress_arenas.lua` na atrapie API
  Roblox i zapisuje `.rbxl` i `.rbxm`. Bez argumentu `map` robi tylko test skryptów.

Nie sprawdzono w prawdziwym Studio:

- czy otwarty plik i oświetlenie wyglądają dokładnie tak jak w teście,
- w którą stronę są obrócone napisy z odległością na liniach,
- jak liczba części wpływa na wydajność na telefonie.
