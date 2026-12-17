# jungle_props.py - studded voxel prop pack for the JUNGLE arena of Steal an Egg (original designs).
#   python jungle_props.py -- <out_dir> <atlas.png> [Jungle_Assets]        (bpy module)  or
#   blender -b --factory-startup --python jungle_props.py -- <out_dir> <atlas.png> [Jungle_Assets]
# Look (reference: the jungle canyon with a stream): tall jungle trees with layered flat canopies, ferns, dark bushes,
# red spotted mushrooms, beds of red flowers on brown earth, lily pads, mossy rocks, pink cherry trees and one giant
# jungle tree as the landmark. Names are what dress_arenas.lua asks for: keep them stable.
import sys, os, math
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import voxel_kit as vk
from voxel_kit import G, H, shade, trunk
from shapes import cyl, ball, vdisc, sprinkle_surface, ground_ring, balloon, cloud

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, ATLAS = argv[0], argv[1]
PACK = argv[2] if len(argv) > 2 else "Jungle_Assets"
vk.setup(ATLAS)

JLEAF = [H("1e7a32"), H("26903a"), H("34a446"), H("4cbc56")]      # deep jungle green (under / main / lit / top)
JLEAF2 = [H("2e8a2c"), H("3aa036"), H("4cb442"), H("66c852")]
FERN = [H("2f9a3a"), H("3fb04a"), H("5cc85c")]
BARK = (H("7a4a2a"), H("5c361e"))
PINK = [H("e070a8"), H("ee88bc"), H("f6a2cc"), H("ffc0de")]
STONE = [H("6c7179"), H("8d939c"), H("aab0b8"), H("c2c7ce")]
MOSS = H("4cb442")
RED = [H("b8282a"), H("dc3a34"), H("ee4c40"), H("ff6a5a")]
WHITE, CREAM = H("fbfaf6"), H("f6eedc")
EARTH, EARTHD = H("8a5a34"), H("6e4428")
FLOWER = [H("e83a3a"), H("ff5a4a"), H("ff8a3a"), H("ffd84a")]
PAD, PADD = H("3caa3c"), H("2a8a30")
LOTUS = H("ff96c8")
CLOUD = [H("d6e2ee"), H("eef4fa"), H("ffffff"), H("ffffff")]


def jungle_tree(seed, h=16, tiers=3, r=5.5, leaf=JLEAF, vines=True):
    """Tall trunk with layered flat canopies, wide at the bottom and narrower up top, a few hanging vines."""
    g = G(1, seed)
    trunk(g, h, pal=BARK)
    lows = []
    for i in range(tiers):
        z = h - (tiers - 1 - i) * 5 - 1                        # bottom tier first, bare trunk between the plates
        rr = r * (1.0 - 0.24 * i)
        g.blob(1, 1, z, rr, rr, 1.25, shade(leaf), .16)
        lows.append((z, rr))
    g.blob(1, 1, h + 1.5, r * .4, r * .4, 1.3, shade(leaf), .2)
    if vines:
        z0, rr = lows[0]
        zt = int(z0 - 1.5)                                     # just under the bottom tier
        for _ in range(int(rr * 1.6)):
            a = g.r.uniform(0, math.tau)
            x, y = int(round(1 + math.cos(a) * (rr - 1.5))), int(round(1 + math.sin(a) * (rr - 1.5)))
            for k in range(g.r.randint(1, 4)):
                g.put(x, y, zt - k, leaf[1], .04)
    return g


def giant_tree():
    """Landmark: a huge jungle tree, 3x3 trunk with root flares and four wide canopy tiers."""
    g = G(1, 99)
    h = 30
    for z in range(h):
        for x in range(3):
            for y in range(3):
                g.put(x, y, z, BARK[1] if z % 4 == 0 else BARK[0])
    for (x, y) in ((-1, 1), (3, 1), (1, -1), (1, 3), (-2, 1), (4, 1), (1, -2), (1, 4), (-1, 0), (3, 2)):
        for z in range(0, 3 if abs(x - 1) + abs(y - 1) <= 2 else 1):
            g.put(x, y, z, BARK[1])
    for i, (z, rr) in enumerate(((h - 13, 12.0), (h - 8, 10.0), (h - 3, 7.5), (h + 1, 4.5))):
        g.blob(1.5, 1.5, z, rr, rr, 2.0, shade(JLEAF), .16)
    for _ in range(26):                                        # vines under the big bottom tier
        a = g.r.uniform(0, math.tau)
        d = g.r.uniform(4, 11)
        x, y = int(round(1.5 + math.cos(a) * d)), int(round(1.5 + math.sin(a) * d))
        for k in range(g.r.randint(2, 7)):
            g.put(x, y, h - 15 - k, JLEAF[1], .04)
    ground_ring(g, 6, lambda x, y, z: g.r.choice(FERN), 0, .8)
    return g


def fern(seed):
    """Fan of fronds: 1-stud lines leaning out from the centre."""
    g = G(1, seed)
    for k in range(7):
        a = k / 7 * math.tau + g.r.uniform(-.3, .3)
        for s, z in ((1, 1), (2, 1), (3, 0)):                  # arching frond: up, out, down
            x, y = int(round(math.cos(a) * s)), int(round(math.sin(a) * s))
            g.put(x, y, z, FERN[min(2, s - 1)], .04)
    g.put(0, 0, 0, FERN[0]); g.put(0, 0, 1, FERN[1])
    return g


def bush(seed, s=1.0, leaf=JLEAF):
    g = G(1, seed)
    g.blob(0, 0, 1.3 * s, 2.5 * s, 2.1 * s, 1.6 * s, shade(leaf), .3)
    g.blob(1.3 * s, .8 * s, 1.1 * s, 1.5 * s, 1.4 * s, 1.2 * s, shade(leaf), .3)
    return g


def flower_bed(seed):
    """Patch of brown earth with red and orange flowers on short stems."""
    g = G(1, seed)
    for x in range(-3, 4):
        for y in range(-3, 4):
            if abs(x) + abs(y) <= 5 - g.r.random() * 1.5:
                g.put(x, y, 0, EARTH if (x + y) % 3 else EARTHD, .04)
    for _ in range(9):
        x, y = g.r.randint(-2, 2), g.r.randint(-2, 2)
        g.put(x, y, 1, FERN[0])
        g.put(x, y, 2, g.r.choice(FLOWER), .02)
    return g


def lily_pad(seed):
    g = G(1, seed)
    for x in range(-2, 3):
        for y in range(-2, 3):
            if math.hypot(x, y) <= 2.2 and not (x == 1 and y == 0):
                g.put(x, y, 0, PAD if (x + y) % 2 else PADD, .04)
    if g.r.random() < .6:
        g.put(-1, 0, 1, LOTUS, .02)
    return g


def mushroom(seed, s=1.0):
    g = G(1, seed)
    hs = int(2 * s) + 1
    cyl(g, .5, .5, 0, hs, .8 * s + .45, WHITE, .03)
    r = 2.8 * s
    ball(g, .5, .5, hs + .5, r, r, 1.9 * s, lambda x, y, z, t: shade(RED)(x, y, z, t), zmin=hs)
    sprinkle_surface(g, [WHITE], .2, zmin=hs + 1)
    return g


def moss_rock(seed, s=1.0):
    g = G(1, seed)
    g.blob(0, 0, 1.0 * s, 2.6 * s, 2.1 * s, 1.7 * s, shade(STONE), .3)
    g.blob(2.0 * s, 1, .8 * s, 1.4 * s, 1.3 * s, 1.1 * s, shade(STONE), .3)
    for (x, y, z) in list(g.v.keys()):
        if (x, y, z + 1) not in g.v and g.r.random() < .7:
            g.put(x, y, z, MOSS, .04)
    return g


def cherry(seed, s=1.0):
    g = G(1, seed)
    h = int(4 * s) + 2
    trunk(g, h, pal=BARK)
    r = 3.3 * s
    g.blob(1, 1, h + r * .6, r, r, r * .85, shade(PINK), .24)
    for _ in range(2):
        a = g.r.uniform(0, math.tau)
        g.blob(1 + math.cos(a) * r * .55, 1 + math.sin(a) * r * .55, h + r * .4, r * .66, r * .66, r * .55, shade(PINK), .3)
    sprinkle_surface(g, [WHITE, PINK[3]], 0.06, zmin=h + 1)
    return g


SPECS = {
    "JungleTree": jungle_tree(11, 18, 3, 5.8), "JungleTree_Tall": jungle_tree(12, 26, 3, 6.8),
    "JungleTree_Small": jungle_tree(13, 11, 2, 4.4, JLEAF2), "JungleTree_Wide": jungle_tree(14, 15, 2, 7.4, JLEAF2),
    "Fern": fern(21), "Fern_B": fern(22), "JungleBush": bush(23, 1.0), "JungleBush_Big": bush(24, 1.6, JLEAF2),
    "FlowerBed": flower_bed(31), "LilyPad": lily_pad(32), "LilyPad_B": lily_pad(33),
    "Mushroom": mushroom(41, 1.0), "Mushroom_Big": mushroom(42, 1.8),
    "MossRock": moss_rock(51, 1.0), "MossRock_Big": moss_rock(52, 1.7),
    "Cherry": cherry(61, 1.1), "Cherry_Big": cherry(62, 1.5),
    "GiantTree": giant_tree(),
    "Cloud": cloud(71, CLOUD, 1.0), "Cloud_Big": cloud(72, CLOUD, 1.5),
}
vk.finish(SPECS, OUT, PACK, cols=6)
