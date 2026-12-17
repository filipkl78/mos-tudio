# meadow_props.py - studded voxel prop pack for the MEADOW arena of Steal an Egg (original designs).
#   python meadow_props.py -- <out_dir> <atlas.png> [Meadow_Assets]        (bpy module)  or
#   blender -b --factory-startup --python meadow_props.py -- <out_dir> <atlas.png> [Meadow_Assets]
# Look: bright noon meadow from the references - round and layered oaks, birches, pines, pink and lilac blossom trees,
# sunflowers, red spotted mushrooms, flowers, hay, pumpkins, a windmill, cottages, a well, rainbow hot-air balloons,
# voxel clouds, striped lane posts with an orb on top and a wooden lane fence.
# Names are what dress_arena.lua asks for: keep them stable.
import sys, os, math
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import voxel_kit as vk
from voxel_kit import G, H, shade, trunk
from shapes import cyl, taper, ball, vdisc, tube, stripes, sprinkle_surface, ground_ring, mix, balloon, cloud

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, ATLAS = argv[0], argv[1]
PACK = argv[2] if len(argv) > 2 else "Meadow_Assets"
vk.setup(ATLAS)

# ---------------- palette: bright and saturated, 4 tones per material (under / main / lit / top) ----------------
LEAF = [H("3e9a32"), H("4cb23a"), H("62c946"), H("86dc5a")]
LEAF_L = [H("6cbf3e"), H("82d04c"), H("9ce05e"), H("b6ec74")]
LEAF_D = [H("2f8a3a"), H("3aa046"), H("4cb454"), H("66c866")]
PINE = [H("2a7a3a"), H("358f45"), H("44a452"), H("5cbc62")]
PINK = [H("e070a8"), H("ee88bc"), H("f6a2cc"), H("ffc0de")]
LILAC = [H("9a74d8"), H("ae8ae8"), H("c3a6f4"), H("dac6ff")]
BARK = (H("8a5a32"), H("6a4224"))
BIRCH = (H("f2f0ea"), H("dedbd2"))
INK = H("2a2a2e")
STONE = [H("6c7179"), H("8d939c"), H("aab0b8"), H("c2c7ce")]
MOSS = H("6cbf3e")
GRASS = [H("4cb23a"), H("62c946"), H("86dc5a")]
STEM = H("3e9a32")
FLOWERS = [H("ff5a5a"), H("ffd84a"), H("ffffff"), H("ff96cd"), H("8aa0ff"), H("ff9a3c")]
RED = [H("b8282a"), H("dc3a34"), H("ee4c40"), H("ff6a5a")]
CREAM = H("f6eedc")
WHITE = H("fbfaf6")
SUNY, SUNY2, SUNB = H("ffcc2a"), H("ffb21e"), H("7a4a22")
HAY, HAYD = H("ecc85a"), H("c9a23c")
PUMP, PUMPD = H("f08c28"), H("cc6c1c")
WOOD, WOODD, WOODL = H("b07a44"), H("845628"), H("c99258")
IRON = H("5a5e66")
ROOF_R, ROOF_RD = H("d63a34"), H("b02a28")
ROOF_B, ROOF_BD = H("3c82e6"), H("2a66c4")
WALL, TRIM = H("f6f2e8"), H("d8cfc0")
GLASS = H("9ad2ff")
ORB = [H("a878e0"), H("c08cf0"), H("d8b0ff"), H("ecdcff")]
GOLD = H("ffd040")
RAINBOW = [H("f04848"), H("ff9a32"), H("ffd84a"), H("62cc58"), H("4a9af0"), H("a066e6")]
CLOUD = [H("d6e2ee"), H("eef4fa"), H("ffffff"), H("ffffff")]


# ---------------- trees ----------------
def oak(seed, s=1.0, leaf=LEAF, fruit=None):
    """Round layered oak: trunk + a wide flat blob + 2-3 overlapping blobs, darker underneath. fruit = apple colours."""
    g = G(1, seed)
    h = int(5 * s) + 2
    trunk(g, h, pal=BARK)
    r = 3.6 * s
    g.blob(1, 1, h + r * .45, r * 1.05, r * 1.05, r * .62, shade(leaf), .22)
    g.blob(1, 1, h + r * 1.0, r * .78, r * .78, r * .6, shade(leaf), .22)
    for _ in range(3):
        a = g.r.uniform(0, math.tau)
        g.blob(1 + math.cos(a) * r * .62, 1 + math.sin(a) * r * .62, h + r * .5, r * .62, r * .62, r * .5, shade(leaf), .28)
    if fruit:
        sprinkle_surface(g, fruit, 0.08, zmin=h + 1)
    return g


def birch(seed, s=1.0):
    """White trunk with black marks, light blocky canopy high up (like the reference birches)."""
    g = G(1, seed)
    h = int(8 * s) + 2
    for z in range(h):
        for x in range(2):
            for y in range(2):
                g.put(x, y, z, INK if g.r.random() < .14 else (BIRCH[0] if g.r.random() < .8 else BIRCH[1]), .02)
    r = 2.8 * s
    g.blob(1, 1, h + r * .5, r, r, r * .9, shade(LEAF_L), .3)
    g.blob(1 + g.r.choice([-1, 1]) * r * .5, 1, h + r * .1, r * .6, r * .6, r * .5, shade(LEAF_L), .3)
    return g


def pine(seed, s=1.0):
    """Pointed pine: stacked tiers that shrink upwards."""
    g = G(1, seed)
    trunk(g, int(3 * s) + 1, pal=BARK)
    z, r = int(2 * s) + 1, 3.6 * s
    while r > .8:
        for dz in range(3):
            rad = r - dz * .85
            if rad < .55:
                continue
            for x in range(-int(rad) - 1, int(rad) + 3):
                for y in range(-int(rad) - 1, int(rad) + 3):
                    dx, dy = x + .5 - 1, y + .5 - 1
                    d = max(abs(dx), abs(dy)) * .55 + math.hypot(dx, dy) * .5
                    if d <= rad + g.r.uniform(-.3, .3):
                        g.put(x, y, z + dz, PINE[min(3, dz + (0 if d > rad - 1 else 1))])
        z += 3
        r -= .62 * s
    top = max(zz for (x, y, zz) in g.v if x in (0, 1) and y in (0, 1))
    for k in range(1, 3):
        g.put(0, 0, top + k, PINE[3 if k == 2 else 2])
    return g


def blossom(seed, s=1.0, pal=PINK):
    """Round flowering tree (pink or lilac), the soft candy-coloured trees of the reference meadow."""
    g = G(1, seed)
    h = int(4 * s) + 2
    trunk(g, h, pal=BARK)
    r = 3.3 * s
    g.blob(1, 1, h + r * .6, r, r, r * .85, shade(pal), .24)
    for _ in range(2):
        a = g.r.uniform(0, math.tau)
        g.blob(1 + math.cos(a) * r * .55, 1 + math.sin(a) * r * .55, h + r * .4, r * .66, r * .66, r * .55, shade(pal), .3)
    sprinkle_surface(g, [WHITE, pal[3]], 0.06, zmin=h + 1)
    return g


# ---------------- ground cover ----------------
def bush(seed, s=1.0, leaf=LEAF, berries=None):
    g = G(1, seed)
    g.blob(0, 0, 1.3 * s, 2.4 * s, 2.0 * s, 1.6 * s, shade(leaf), .3)
    g.blob(1.2 * s, .8 * s, 1.1 * s, 1.5 * s, 1.4 * s, 1.2 * s, shade(leaf), .3)
    if berries:
        sprinkle_surface(g, berries, .1)
    return g


def rock(seed, s=1.0):
    g = G(1, seed)
    g.blob(0, 0, 1.0 * s, 2.6 * s, 2.1 * s, 1.7 * s, shade(STONE), .3)
    g.blob(2.0 * s, 1, .8 * s, 1.4 * s, 1.3 * s, 1.1 * s, shade(STONE), .3)
    for (x, y, z) in list(g.v.keys()):
        if (x, y, z + 1) not in g.v and z >= int(1.2 * s) and g.r.random() < .45:
            g.put(x, y, z, MOSS, .04)
    return g


def grass(seed):
    g = G(1, seed)
    for _ in range(10):
        x, y = g.r.randint(-2, 2), g.r.randint(-2, 2)
        for z in range(g.r.randint(1, 3)):
            g.put(x, y, z, GRASS[min(2, z)])
    return g


def flowers(seed, n=8):
    g = G(1, seed)
    for _ in range(n):
        x, y = g.r.randint(-3, 3), g.r.randint(-3, 3)
        h = g.r.randint(1, 2)
        for z in range(h):
            g.put(x, y, z, GRASS[0])
        g.put(x, y, h, g.r.choice(FLOWERS), .02)
    return g


def tulips(seed):
    """Small bed of tulips: green stems, 1x1x2 heads in two colours."""
    g = G(1, seed)
    cols = g.r.sample(FLOWERS[:2] + FLOWERS[3:4] + [H("ff6fa0")], 2)
    for _ in range(9):
        x, y = g.r.randint(-2, 2), g.r.randint(-2, 2)
        h = g.r.randint(2, 3)
        for z in range(h):
            g.put(x, y, z, STEM)
        c = g.r.choice(cols)
        g.put(x, y, h, c, .02); g.put(x, y, h + 1, c, .02)
    for _ in range(5):
        g.put(g.r.randint(-2, 2), g.r.randint(-2, 2), 0, GRASS[1])
    return g


def sunflower(seed, h=7):
    """Tall sunflower: stem, two leaves, upright yellow head with a brown centre."""
    g = G(1, seed)
    for z in range(h):
        g.put(0, 0, z, STEM, .03)
    for (x, z) in ((1, 2), (2, 3), (-1, 4), (-2, 5)):
        g.put(x, 0, z, GRASS[1]); g.put(x, 1 if x > 0 else -1, z, GRASS[0])
    vdisc(g, .5, h + 1.5, 0, 0, 2.7, lambda x, z, d, a: SUNB if d < 1.25 else (SUNY if (int((a + 3.2) * 2.2) % 2) else SUNY2))
    vdisc(g, .5, h + 1.5, 1, 1, 2.0, lambda x, z, d, a: H("5c9a2e"))
    return g


def mushroom(seed, s=1.0):
    """Red cap with white spots on a white stem."""
    g = G(1, seed)
    hs = int(2 * s) + 1
    cyl(g, .5, .5, 0, hs, .8 * s + .45, WHITE, .03)
    r = 2.8 * s
    ball(g, .5, .5, hs + .5, r, r, 1.9 * s, lambda x, y, z, t: shade(RED)(x, y, z, t), zmin=hs)
    for x in range(-int(r) - 1, int(r) + 2):                          # cream underside ring
        for y in range(-int(r) - 1, int(r) + 2):
            if math.hypot(x, y) <= r - .4 and (x, y, hs) in g.v:
                g.put(x, y, hs, CREAM, .02)
    sprinkle_surface(g, [WHITE], .2, zmin=hs + 1)
    return g


def haybale():
    g = G(1, 5)
    g.box(-3, -1, 0, 2, 1, 2, [HAY, HAY, mix(HAY, HAYD, .35)])
    for x in (-2, 1):                                         # two straps
        for y in range(-1, 2):
            for z in range(0, 3):
                if y in (-1, 1) or z == 2:
                    g.put(x, y, z, HAYD, .02)
    return g


def pumpkin(seed, s=1.0):
    g = G(1, seed)
    ball(g, .5, .5, 1.6 * s, 2.3 * s, 2.3 * s, 1.6 * s,
         lambda x, y, z, t: PUMPD if int((math.atan2(y, x) + math.pi) / (math.tau / 8)) % 2 else PUMP)
    top = max(z for (x, y, z) in g.v)
    g.put(0, 0, top + 1, STEM); g.put(0, 0, top + 2, H("2f7a2a")); g.put(1, 0, top + 1, GRASS[1])
    return g


def barrel():
    g = G(1, 8)
    cyl(g, .5, .5, 0, 4, 1.9, lambda x, y, z, e: IRON if z in (1, 3) and e else (WOODD if (x + y) % 3 == 0 else WOOD), .04)
    for (x, y) in ((0, 0), (1, 0), (0, 1), (-1, 0), (0, -1)):
        g.put(x, y, 4, WOODL)
    return g


def fence():
    """Wooden lane fence: 4 posts, two rails, 13 studs long (along x)."""
    g = G(1, 9)
    for x in range(0, 13, 4):
        for z in range(4):
            g.put(x, 0, z, WOODD if z == 3 else WOOD)
    for x in range(13):
        for z in (1, 2):
            if x % 4:
                g.put(x, 0, z, WOODL if z == 2 else WOOD)
    return g


def lane_post():
    """Striped red/white post with a gold ring and a lilac orb on top (marks the lane edge every 50 studs)."""
    g = G(1, 10)
    g.box(-1, -1, 0, 1, 1, 1, [STONE[1], STONE[2]])
    cyl(g, .5, .5, 2, 12, 1.25, stripes(RED[1], WHITE, 1.5, 3.0, .5, .5), .02)
    cyl(g, .5, .5, 13, 13, 1.8, GOLD, .02)
    ball(g, .5, .5, 16.3, 2.8, 2.8, 2.8, shade(ORB))
    return g


# ---------------- landmarks ----------------
def windmill():
    """White tapered tower on a stone base, brown band, red cone cap, four red and white lattice sails at the front."""
    g = G(1, 21)
    cyl(g, 0, 0, 0, 1, 6.2, lambda x, y, z, e: STONE[1] if g.r.random() < .6 else STONE[2])
    taper(g, 0, 0, 2, 22, 5.2, 3.6, lambda x, y, z, t, e: H("8a5a32") if z in (11, 12) else (TRIM if z % 5 == 0 else WALL), .03)
    for (x, y, z) in list(g.v.keys()):                       # door and windows on the -y face
        if y < 0 and (x, y - 1, z) not in g.v and -1 <= x <= 0:
            if 2 <= z <= 5:
                g.put(x, y, z, WOODD, .02)
            elif z in (9, 10, 16, 17):
                g.put(x, y, z, GLASS, 0)
    taper(g, 0, 0, 23, 30, 4.8, .5, lambda x, y, z, t, e: ROOF_RD if z % 2 else ROOF_R, .03)
    g.put(-1, -1, 31, WHITE); g.put(0, 0, 31, WHITE)
    # hub sticking out of the -y face at z 20, sails in the plane y = -7
    hub_y = min(y for (x, y, z) in g.v if z == 20 and -1 <= x <= 0) - 1
    for yy in range(hub_y - 1, hub_y + 1):
        for x in (-1, 0):
            for z in (19, 20):
                g.put(x, yy, z, WOODD, .02)
    py = hub_y - 2
    for k in range(4):
        a = math.radians(45 + 90 * k)
        ux, uz = math.cos(a), math.sin(a)
        for x in range(-13, 14):
            for z in range(7, 34):
                dx, dz = x + .5 - 0, z + .5 - 20
                along = dx * ux + dz * uz
                across = -dx * uz + dz * ux
                if 1.5 < along < 12.5 and abs(across) < 2.0:
                    if abs(across) < .55:
                        c = WOODD
                    elif abs(across) > 1.35 or int(along) % 3 == 0:
                        c = RED[1]
                    else:
                        c = WHITE
                    g.put(x, py, z, c, .02)
    ground_ring(g, 7.5, lambda x, y, z: GRASS[g.r.randint(0, 2)], 0, .9)
    return g


def cottage(roof=(ROOF_R, ROOF_RD), seed=31):
    """Small white cottage: timber corners, door and windows on the -y face, flower box, gable roof, chimney."""
    g = G(1, seed)
    W_, D_, Hw = 12, 10, 6
    g.box(0, 0, 0, W_ - 1, D_ - 1, 0, [STONE[1], STONE[2]])
    for z in range(1, Hw + 1):
        for x in range(W_):
            for y in range(D_):
                if x in (0, W_ - 1) or y in (0, D_ - 1):
                    corner = x in (0, W_ - 1) and y in (0, D_ - 1)
                    g.put(x, y, z, WOOD if corner or z == Hw else WALL, .03)
    for z in (1, 2, 3, 4):                                   # door
        for x in (5, 6):
            g.put(x, 0, z, WOODD if z < 4 else WOOD, .02)
    g.put(6, -1, 2, GOLD, 0)                                  # knob
    for wx in (2, 9):                                         # windows front/back + flower box
        for z in (3, 4):
            for x in (wx, wx + 1):
                g.put(x, 0, z, GLASS, 0); g.put(x, D_ - 1, z, GLASS, 0)
        for x in (wx - 1, wx, wx + 1, wx + 2):
            g.put(x, -1, 2, WOODD)
            g.put(x, -1, 3, g.r.choice(FLOWERS[:2] + FLOWERS[3:4]), .02)
    for y in (3, 6):                                          # side windows
        for z in (3, 4):
            g.put(0, y, z, GLASS, 0); g.put(W_ - 1, y, z, GLASS, 0)
    rc, rd = roof
    for k in range(7):                                        # gable roof along x with a 1-stud overhang
        z = Hw + 1 + k
        y0, y1 = -1 + k, D_ - k
        if y0 > y1:
            break
        for x in range(-1, W_ + 1):
            c = rd if k % 2 else rc
            g.put(x, y0, z, c, .03); g.put(x, y1, z, c, .03)
            if 0 <= x < W_:
                for y in range(y0 + 1, y1):
                    if x in (0, W_ - 1):
                        g.put(x, y, z, WALL, .03)
    for z in range(Hw + 2, Hw + 10):                          # chimney
        g.put(9, 6, z, STONE[1]); g.put(10, 6, z, STONE[0])
    g.put(9, 6, Hw + 10, STONE[2])
    return g


def well():
    g = G(1, 41)
    cyl(g, .5, .5, 0, 2, 3.2, lambda x, y, z, e: (STONE[1] if (x + y + z) % 2 else STONE[2]) if e else (H("3a8ad8") if z == 1 else STONE[0]))
    for (x, y, z) in list(g.v.keys()):                        # hollow top ring
        if z == 2 and math.hypot(x, y) < 2.2:
            g.drop(x, y, z)
    for x in (-3, 3):                                         # posts up to the ridge
        for z in range(3, 11):
            g.put(x, 0, z, WOOD)
    for x in range(-2, 3):                                    # winch, rope, bucket
        g.put(x, 0, 8, WOODD)
    g.put(0, 0, 7, H("d8c8a0")); g.put(0, 0, 6, H("d8c8a0"))
    g.put(0, 0, 5, IRON); g.put(0, 0, 4, IRON)
    for k in range(3):                                        # little gable roof
        z = 9 + k
        for x in range(-4, 5):
            c = ROOF_R if k % 2 == 0 else ROOF_RD
            g.put(x, -2 + k, z, c); g.put(x, 2 - k, z, c)
    return g



def lane_post_lite():
    """Light lane post for the Part-built map: 2x2 pole in 2-stud bands, gold ring, chunky orb (about 12 boxes)."""
    g = G(1, 12)
    g.box(-1, -1, 0, 2, 2, 1, H("aab0b8"), 0)
    for z in range(2, 14):
        g.box(0, 0, z, 1, 1, z, RED[1] if (z // 2) % 2 == 0 else H("fbfaf6"), 0)
    g.box(-1, -1, 14, 2, 2, 14, H("ffd040"), 0)
    g.box(0, 0, 15, 1, 1, 15, ORB[1], 0)
    g.box(-1, -1, 16, 2, 2, 17, ORB[1], 0)
    g.box(0, 0, 18, 1, 1, 18, ORB[3], 0)
    return g

SPECS = {
    "Oak": oak(11, 1.1), "Oak_Big": oak(12, 1.6, fruit=[H("f04040"), H("ff6a40"), H("ffd84a")]), "Oak_Small": oak(13, .8, LEAF_L),
    "Oak_Deep": oak(14, 1.25, LEAF_D),
    "Birch": birch(15, 1.0), "Birch_Tall": birch(16, 1.3),
    "Pine": pine(17, 1.0), "Pine_Big": pine(18, 1.35),
    "Blossom": blossom(19, 1.1, PINK), "Blossom_Lilac": blossom(20, 1.0, LILAC),
    "Bush": bush(21, 1.0), "Bush_Big": bush(22, 1.5, LEAF, [H("e83a3a"), H("ff6a6a")]), "Bush_Light": bush(23, 1.2, LEAF_L),
    "Rock": rock(31, 1.0), "Rock_Big": rock(32, 1.7),
    "Grass": grass(41), "Flowers": flowers(42), "Tulips": tulips(43), "Sunflower": sunflower(44, 7),
    "Sunflower_Tall": sunflower(45, 10), "Mushroom": mushroom(46, 1.0), "Mushroom_Big": mushroom(47, 1.8),
    "HayBale": haybale(), "Pumpkin": pumpkin(48), "Barrel": barrel(),
    "Fence": fence(), "LanePost": lane_post(), "LanePost_Lite": lane_post_lite(),
    "Windmill": windmill(), "Cottage_Red": cottage((ROOF_R, ROOF_RD), 31), "Cottage_Blue": cottage((ROOF_B, ROOF_BD), 32),
    "Well": well(),
    "Balloon_Rainbow": balloon(61, RAINBOW), "Balloon_Red": balloon(62, [H("e83a3a"), WHITE, H("e83a3a"), H("ffd84a")], 6.0, 15.0),
    "Cloud": cloud(71, CLOUD, 1.0), "Cloud_Big": cloud(72, CLOUD, 1.5),
}
vk.finish(SPECS, OUT, PACK, cols=6)
