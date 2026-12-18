# fill_sizes.py - writes the prop sizes from props/*_stats.json into luau/prep_props.lua (between the SIZES markers),
# so prep_props.lua can set every imported MeshPart to its exact stud size whatever unit the 3D importer used.
#   python3 tools/fill_sizes.py
import json, os, re
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
PACKS = [("MeadowAssets", "props/meadow_assets_stats.json"), ("CandyAssets", "props/candy_assets_stats.json"),
         ("JungleAssets", "props/jungle_assets_stats.json"), ("LobbyAssets", "props/lobby_assets_stats.json")]
rows = []
for folder, path in PACKS:
    st = json.load(open(os.path.join(ROOT, path)))
    items = ", ".join(f'{k} = {{ {v["size"][0]:g}, {v["size"][1]:g}, {v["size"][2]:g} }}' for k, v in st.items())
    rows.append(f"\t{folder} = {{ {items} }},")
p = os.path.join(ROOT, "luau", "prep_props.lua")
s = open(p).read()
s = re.sub(r"local SIZES = \{\n.*?\n\}", "local SIZES = {\n--@@SIZES@@\n" + "\n".join(rows) + "\n}", s, flags=re.S)
open(p, "w").write(s)
print("sizes written for", [f for f, _ in PACKS])
