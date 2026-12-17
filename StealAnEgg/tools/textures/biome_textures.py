# biome_textures.py - every studded texture a new zone needs, from one palette spec (no Blender, needs numpy + PIL).
#   python3 biome_textures.py <spec.json> <out_dir> [--shade]
# Makes (key = spec "key"):
#   <key>_low.png     cliff / wall body tile: 32 x 32 studs (1024 px), blended mottled noise + pebbles. StudsPerTile 32.
#   <key>_rim.png     same with a ragged lip of the floor colour along the top edge (wall tops, rims). StudsPerTile 32,
#                     OffsetStudsV 0 so the lip stays at the top.
#   <key>_base.png    floor base: 8 x 8 studs (256 px), faint 4-stud checker. StudsPerTile 8. Floors STAY checkered.
#   <key>_<patch>.png floor patch tiles: 8 x 8 studs, no checker (world-space noise patch parts use these).
#   <key>_specks.png  sparse RGBA speck overlay: 64 x 64 studs (1024 px), StudsPerTile 64, random offset per cell.
#   shade_overlay.png (with --shade) the 56-stud blocky shade overlay ZoneKit lays over cliffs (ZIndex 2). Make once.
#   <key>_<name>_base.png extra checker floor tiles from spec "bases" (e.g. mint ground on the candy plateaus).
# Rules (from the user): cliffs/dirt/sand/rock are blended noise, never checker, stripes or bands; keep the blend LIGHT
# (narrow light palette, only a little dark); everything is studded; floors keep the checker.
import sys, os, json, random
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
STUD = os.path.join(HERE, "..", "..", "assets", "roblox_square_studs.png")
ov = np.asarray(Image.open(STUD).convert("L").resize((256, 256)), float) / 255.0
MUL = np.clip(1 + (ov / np.median(ov) - 1) * 1.7, .5, 1.3)          # stud relief, 8 studs per 256 px
MUL32 = np.tile(MUL, (4, 4))                                          # 32 studs at 32 px/stud
NS = 32


def pnoise(rng, per):
    g = rng.random((per + 1, per + 1)); g[-1, :] = g[0, :]; g[:, -1] = g[:, 0]

    def f(u, v):
        u = u % per; v = v % per; i = np.floor(u).astype(int); j = np.floor(v).astype(int); fu = u - i; fv = v - j
        fu = fu * fu * (3 - 2 * fu); fv = fv * fv * (3 - 2 * fv)
        a = g[j, i] * (1 - fu) + g[j, i + 1] * fu; b = g[j + 1, i] * (1 - fu) + g[j + 1, i + 1] * fu
        return a * (1 - fv) + b * fv
    return f


def field(seed):
    """Tileable domain-warped 3-octave noise on the 32x32 stud grid, normalised 0..1 (organic, no grid artefacts)."""
    rng = np.random.default_rng(seed)
    n1, n2, n3, wx, wy = pnoise(rng, 4), pnoise(rng, 8), pnoise(rng, 16), pnoise(rng, 4), pnoise(rng, 4)
    y, x = np.mgrid[0:NS, 0:NS].astype(float); u = x / NS; v = y / NS
    dx = (wx(u * 4, v * 4) - .5) * 1.6; dy = (wy(u * 4 + 1.7, v * 4 + 3.1) - .5) * 1.6
    val = .55 * n1(u * 4 + dx, v * 4 + dy) + .3 * n2(u * 8 + dx * 2, v * 8 + dy * 2) + .15 * n3(u * 16, v * 16)
    return (val - val.min()) / (val.max() - val.min())


def tile(path, pal, seed, lip=None, extras=()):
    """Blended cliff tile. pal = 4-5 tones dark->light; lip = (colour, colour) for a rim; extras = [(colour, count, size)]."""
    r = random.Random(seed); v = field(seed); n = len(pal)
    cells = [[None] * NS for _ in range(NS)]
    for y in range(NS):
        for x in range(NS):
            t = v[y, x] + r.uniform(-.09, .09)                         # per-stud jitter breaks smooth bands
            cells[y][x] = tuple(pal[max(0, min(n - 1, int(t * n)))])
    for (col, count, size) in extras:                                  # pebbles / clumps, irregular
        for _ in range(count):
            cx, cy = r.randrange(NS), r.randrange(NS)
            for _k in range(r.randint(1, size)):
                cells[(cy + r.randint(-1, 1)) % NS][(cx + r.randint(-1, 1)) % NS] = tuple(col)
    if lip:
        g1, g2 = lip; h = [3] * NS; cur = 3
        for x in range(NS):
            cur = max(2, min(6, cur + r.choice([-1, 0, 0, 1]))); h[x] = cur
        for x in range(NS):
            for y in range(h[x]):
                cells[y][x] = tuple(g1) if r.random() < .55 else tuple(g2)
            if r.random() < .25:
                cells[h[x]][x] = tuple(g2)                             # stray drip
    img = np.zeros((NS * 32, NS * 32, 3))
    for y in range(NS):
        for x in range(NS):
            img[y * 32:(y + 1) * 32, x * 32:(x + 1) * 32] = np.array(cells[y][x], float) * (1 + r.uniform(-.035, .035))
    Image.fromarray(np.clip(img * MUL32[..., None], 0, 255).astype(np.uint8)).save(path)


def base(path, col, seed, jitter=.04, checker=True):
    """8x8-stud floor tile: one colour, per-stud jitter, optional faint 4-stud checker (floors only)."""
    r = random.Random(seed)
    img = np.zeros((256, 256, 3))
    for y in range(8):
        for x in range(8):
            k = ((1.035 if ((x // 4) + (y // 4)) % 2 == 0 else .965) if checker else 1) * r.uniform(1 - jitter, 1 + jitter)
            img[y * 32:(y + 1) * 32, x * 32:(x + 1) * 32] = np.array(col, float) * k
    Image.fromarray(np.clip(img * MUL[..., None], 0, 255).astype(np.uint8)).save(path)


M16 = np.asarray(Image.fromarray((MUL / MUL.max() * 255).astype(np.uint8)).resize((128, 128), Image.BILINEAR), float) / 255 * MUL.max()


def specks(path, cols, count, seed, clump=3):
    """Sparse RGBA speck overlay, 64 studs at 16 px/stud; transparent elsewhere."""
    r = random.Random(seed)
    rgb = np.zeros((1024, 1024, 3)); a = np.zeros((1024, 1024))
    sh = np.tile(M16, (8, 8))
    for _ in range(count):
        cx, cy = r.randrange(64), r.randrange(64); col = r.choice(cols)
        for _k in range(r.randint(1, clump)):
            x, y = (cx + r.randint(-1, 1)) % 64, (cy + r.randint(-1, 1)) % 64
            c = np.array(col, float) * r.uniform(.9, 1.1)
            rgb[y * 16:(y + 1) * 16, x * 16:(x + 1) * 16] = c
            a[y * 16:(y + 1) * 16, x * 16:(x + 1) * 16] = 255
    out = np.dstack([np.clip(rgb * sh[..., None], 0, 255), a]).astype(np.uint8)
    Image.fromarray(out).save(path)


def shade_overlay(path, seed=58):
    """56-stud blocky shade overlay (4-stud cells), very low alpha dark and light patches. Cliffs only, never floors."""
    rng = random.Random(seed); C = 14; f = pnoise(np.random.default_rng(seed), 7)
    o = np.zeros((C, C, 4), np.uint8)
    for y in range(C):
        for x in range(C):
            t = f(np.array(x / 2), np.array(y / 2)) + rng.uniform(-.12, .12)
            if t < .38: o[y, x] = (30, 20, 10, int(70 * (.38 - t) / .38) + 18)
            elif t > .62: o[y, x] = (255, 250, 230, int(50 * (t - .62) / .38) + 10)
    Image.fromarray(o).resize((C * 64, C * 64), Image.NEAREST).save(path)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    spec = json.load(open(args[0])); out = args[1]
    os.makedirs(out, exist_ok=True)
    k, seed = spec["key"], spec.get("seed", 1)
    cl = spec["cliff"]
    ex = [tuple(e) for e in cl.get("extras", [])]
    tile(os.path.join(out, f"{k}_low.png"), cl["palette"], seed, extras=ex)
    tile(os.path.join(out, f"{k}_rim.png"), cl["palette"], seed + 1, tuple(cl["lip"]),
         [tuple(e) for e in cl.get("rim_extras", ex[:1])])
    fl = spec["floor"]
    base(os.path.join(out, f"{k}_base.png"), fl["base"], seed + 2, fl.get("jitter", .04), True)
    for i, (name, col) in enumerate(spec.get("bases", {}).items()):
        base(os.path.join(out, f"{k}_{name}_base.png"), col, seed + 20 + i, fl.get("jitter", .04), True)
    for i, (name, col) in enumerate(spec.get("patches", {}).items()):
        base(os.path.join(out, f"{k}_{name}.png"), col, seed + 3 + i, .06, False)
    sp = spec["specks"]
    specks(os.path.join(out, f"{k}_specks.png"), sp["colors"], sp.get("count", 70), seed + 9, sp.get("clump", 3))
    if "--shade" in sys.argv:
        shade_overlay(os.path.join(out, "shade_overlay.png"))
    print("ok", sorted(f for f in os.listdir(out) if f.startswith(k) or f == "shade_overlay.png"))


if __name__ == "__main__":
    main()
