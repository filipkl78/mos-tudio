# export_voxels.py - runs a prop pack script (meadow_props.py / candy_props.py) WITHOUT Blender and writes every prop as
# greedy-merged coloured boxes, so the props can be built from plain Parts with studded tops (no mesh upload needed).
#   python3 export_voxels.py <pack_script.py> <out.json> [merge]
# merge (default 40): colours closer than this (RGB distance) are folded into the more common one before merging, so
# the baked 4-tone shading of leaves, frosting and stone becomes 1-2 tones (Roblox lights the parts itself) and the
# props need far fewer Parts; stripes, swirls and accents stay.
# The per-voxel brightness jitter is switched off (same shapes, same random choices) so equal colours merge into big
# boxes. Box coordinates are voxels in the voxel model's own space: x, y across, z up; origin = bottom centre.
import sys, os, json, types, importlib

HERE = os.path.dirname(os.path.abspath(__file__))
script, out = os.path.abspath(sys.argv[1]), sys.argv[2]
MERGE = float(sys.argv[3]) if len(sys.argv) > 3 else 40.0
ROUGH = float(sys.argv[4]) if len(sys.argv) > 4 else 0.35   # scales blob roughness: smoother blobs need fewer boxes
# props whose names start with one of these are rebuilt from 2-stud voxels (chunkier canopies, a quarter of the boxes)
COARSE = tuple(x for x in (sys.argv[5] if len(sys.argv) > 5 else "").split(",") if x)
sys.modules["bpy"] = types.ModuleType("bpy")                       # voxel_kit imports these at the top only
sys.modules["mathutils"] = types.ModuleType("mathutils")
sys.path.insert(0, HERE)
import voxel_kit as vk

_put = vk.G.put
vk.G.put = lambda s, x, y, z, c, j=0.05: _put(s, x, y, z, c, 0.0)   # same RNG draws, no colour jitter
vk.setup = lambda atlas: None
_blob = vk.G.blob
vk.G.blob = lambda s, cx, cy, cz, rx, ry, rz, colfn, rough=0.25: _blob(s, cx, cy, cz, rx, ry, rz, colfn, rough * ROUGH)
SPECS = {}


def finish(specs, out_dir, pack_name, **kw):
    SPECS.update(specs)
vk.finish = finish
sys.argv = [script, "--", "/nonexistent", "/nonexistent"]
src = open(script).read()
exec(compile(src, script, "exec"), {"__name__": "__main__", "__file__": script})


def fold(vox):
    """Fold near colours into the most common one within MERGE (greedy, most common first)."""
    cnt = {}
    for v in vox.values():
        c = tuple(int(round(x)) for x in v)
        cnt[c] = cnt.get(c, 0) + 1
    reps, remap = [], {}
    for c, _ in sorted(cnt.items(), key=lambda kv: -kv[1]):
        for r in reps:
            if sum((a - b) ** 2 for a, b in zip(c, r)) ** .5 < MERGE:
                remap[c] = r
                break
        else:
            reps.append(c)
            remap[c] = c
    return {k: remap[tuple(int(round(x)) for x in v)] for k, v in vox.items()}


def greedy(vox):
    """Merge voxels of equal colour into boxes; tries the three axis orders and keeps the one with the fewest boxes."""
    key = fold(vox) if MERGE > 0 else {k: tuple(int(round(c)) for c in v) for k, v in vox.items()}
    best = None
    for perm in ((0, 1, 2), (1, 0, 2), (2, 0, 1)):
        inv = [perm.index(i) for i in range(3)]
        k2 = {tuple(k[i] for i in perm): v for k, v in key.items()}
        bx = greedy_xyz(k2)
        bx = [tuple([(b[inv[0]], b[inv[1]], b[inv[2]])[i] for i in range(3)]) + tuple([(b[3 + inv[0]], b[3 + inv[1]], b[3 + inv[2]])[i] for i in range(3)]) + (b[6],) for b in bx]
        if best is None or len(bx) < len(best):
            best = bx
    return best


def greedy_xyz(key):
    """Runs along the 1st axis, rows along the 2nd, slabs along the 3rd."""
    used = set()
    boxes = []
    for (x, y, z) in sorted(key, key=lambda k: (k[2], k[1], k[0])):
        if (x, y, z) in used:
            continue
        c = key[(x, y, z)]
        ok = lambda a, b, cc: all(key.get((i, b, cc)) == c and (i, b, cc) not in used for i in range(x, a + 1))
        x1 = x
        while key.get((x1 + 1, y, z)) == c and (x1 + 1, y, z) not in used:
            x1 += 1
        y1 = y
        while ok(x1, y1 + 1, z):
            y1 += 1
        z1 = z
        while all(ok(x1, yy, z1 + 1) for yy in range(y, y1 + 1)):
            z1 += 1
        for i in range(x, x1 + 1):
            for j in range(y, y1 + 1):
                for k in range(z, z1 + 1):
                    used.add((i, j, k))
        boxes.append((x, y, z, x1 + 1, y1 + 1, z1 + 1, c))
    return boxes


def coarsen(vox):
    """2x2x2 blocks -> one 2-stud voxel: filled when 3+ of its 8 voxels are, coloured by its most common colour."""
    blocks = {}
    for (x, y, z), c in vox.items():
        blocks.setdefault((x // 2, y // 2, z // 2), []).append(tuple(int(round(v)) for v in c))
    out = {}
    for k, cs in blocks.items():
        if len(cs) >= 3:
            out[k] = max(set(cs), key=cs.count)
    return out


res = {}
for name, g in SPECS.items():
    vox = g.v
    if COARSE and name.startswith(COARSE):
        vox = coarsen(fold(vox) if MERGE > 0 else vox)
        g = type("G2", (), {"v": vox, "u": g.u * 2})()
    xs = [k[0] for k in vox]; ys = [k[1] for k in vox]; zs = [k[2] for k in vox]
    ox = (min(xs) + max(xs) + 1) / 2; oy = (min(ys) + max(ys) + 1) / 2; oz = min(zs)
    bx = greedy(vox)
    u = g.u
    res[name] = {
        "unit": u,                                                      # 2 = coarse (far LOD) version
        "size": [(max(xs) - min(xs) + 1) * u, (max(ys) - min(ys) + 1) * u, (max(zs) - min(zs) + 1) * u],
        "boxes": [[(b[0] - ox) * u, (b[1] - oy) * u, (b[2] - oz) * u, (b[3] - ox) * u, (b[4] - oy) * u, (b[5] - oz) * u, list(b[6])] for b in bx],
    }
json.dump(res, open(out, "w"))
tot = sum(len(v["boxes"]) for v in res.values())
print(f"{len(res)} props, {tot} boxes:", ", ".join(f"{k} {len(v['boxes'])}" for k, v in res.items()))
