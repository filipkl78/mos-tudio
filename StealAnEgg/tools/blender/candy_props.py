# candy_props.py - studded voxel prop pack for the CANDY arena of Steal an Egg (original designs).
#   python candy_props.py -- <out_dir> <atlas.png> [Candy_Assets]        (bpy module)  or
#   blender -b --factory-startup --python candy_props.py -- <out_dir> <atlas.png> [Candy_Assets]
# Look: pastel sweet land from the references - swirl lollipops (small to giant), cotton candy and swirl trees, candy
# canes, cupcakes, donuts, ice cream towers, gumdrops, wrapped sweets, sprinkles, rock candy, a tiered cake, a
# gingerbread house, striped and rainbow hot-air balloons, pink clouds, candy lane posts and a candy picket fence.
# Names are what dress_arena.lua asks for: keep them stable.
import sys, os, math
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import voxel_kit as vk
from voxel_kit import G, H, shade
from shapes import (cyl, taper, ball, vdisc, swirl, torus, tube, arc, stripes, path_stripes, sprinkle_surface,
                    ground_ring, mix, balloon, cloud, spiral_ball)

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, ATLAS = argv[0], argv[1]
PACK = argv[2] if len(argv) > 2 else "Candy_Assets"
vk.setup(ATLAS)

# ---------------- palette: candy pastels with a few strong accents ----------------
WHITE, CREAM = H("fdfbf8"), H("f4ecdc")
STICK = H("f7f3ee")
PINK_S = [H("ff5a9a"), H("ff8cc0"), WHITE]                      # lollipop swirls
BLUE_S = [H("4aa0ff"), H("8cc8ff"), WHITE]
MINT_S = [H("38c8a0"), H("90ecd0"), WHITE]
RAIN_S = [H("ff4f7a"), H("ffb43a"), H("ffe066"), H("5ed88a"), H("4aa8ff"), H("b07cff")]
C_PINK = [H("e47cb6"), H("f29ccb"), H("fab8db"), H("ffd6ec")]   # cotton candy (under / main / lit / top)
C_BLUE = [H("6aaeea"), H("8ac4f6"), H("aad8fc"), H("cce8ff")]
C_PURP = [H("9a72dc"), H("b08cec"), H("c6a8f6"), H("dcc8ff")]
C_MINT = [H("5cc6aa"), H("7ed8c0"), H("a2e8d6"), H("c6f6ea")]
SWIRL_T = [H("a070e6"), H("caa6f8"), WHITE]
CANE_R = H("e8344c")
FROST_P = [H("ee7cb2"), H("f89cc8"), H("fdbada"), H("ffd8ec")]
FROST_W = [H("e8e2ec"), H("f6f2f8"), WHITE, WHITE]
FROST_M = [H("6ad2b6"), H("8ee2ca"), H("b0eedd"), H("d0f8ee")]
FROST_C = [H("6a3c26"), H("7e4a30"), H("94593a"), H("a86a46")]
WRAP_T, WRAP_TD = H("5ccfc2"), H("3fb0a4")
WRAP_P, WRAP_PD = H("f784b8"), H("d8669c")
CHERRY, CHERRY_L = H("d81e3c"), H("ff5470")
DOUGH, DOUGH_D = H("e2b06e"), H("c08c4e")
WAFFLE, WAFFLE_D = H("e6ae66"), H("bf8442")
SCOOP_S = [H("e886ae"), H("f4a2c4"), H("fbbcd6"), H("ffd6e8")]
SCOOP_V = [H("e6d8bc"), H("f2e8d2"), H("faf4e6"), WHITE]
SCOOP_M = [H("70d0b2"), H("90e0c8"), H("b2eedc"), H("d2f8ee")]
SCOOP_C = [H("6e4028"), H("845034"), H("9a6242"), H("ae7452")]
SPRINK = [H("ff4f7a"), H("ffd23a"), H("4aa8ff"), WHITE, H("6ad86a"), H("b07cff"), H("ff9a3a")]
GUMS = [H("ff4f6a"), H("ff9a3a"), H("ffd84a"), H("5ed88a"), H("4aa8ff"), H("b07cff"), H("ff7ac0")]
ROCK_C = [[H("f2a6cc"), H("ffc6e2")], [H("9ccaf8"), H("c4e2ff")], [H("c6a6f4"), H("e0ccff")], [H("9ae6d2"), H("c6f6ea")]]
SPONGE, SPONGE_D = H("f28cbc"), H("e070a6")
GINGER, GINGER_D, GINGER_L = H("c47a40"), H("a86232"), H("d89052")
CHOC, CHOC_D = H("6e3e28"), H("552e1c")
ROOF_P, ROOF_PL = H("f492c4"), H("ffb6da")
ROOF_T, ROOF_TL = H("5cc8c0"), H("8ee2da")
WIN = H("ffe08a")
FLAME, FLAME2 = H("ffd040"), H("ff8a2a")
GOLD = H("ffd040")
CLOUD_P = [H("f0cfe2"), H("fae2ee"), WHITE, WHITE]


# ---------------- trees ----------------
def lollipop(seed, h=6, r=3.4, pal=PINK_S, thick=1, turns=1.6):
    """Swirl lollipop: white stick, upright swirl disc (x-z plane)."""
    g = G(1, seed)
    for z in range(h):
        for y in range(thick):
            g.put(0, y, z, STICK, .02)
    vdisc(g, .5, h + r - .4, 0, thick - 1, r, swirl(pal, r, turns))
    return g


def giant_lollipop():
    """Landmark: tall striped stick and a 9-stud rainbow swirl disc, two voxels thick."""
    g = G(1, 101)
    cyl(g, .5, .5, 0, 17, 1.3, stripes(STICK, H("ffc6de"), 2.0, 2.5, .5, .5), .02)
    vdisc(g, .5, 26.5, -1, 1, 9.2, swirl([WHITE] + RAIN_S, 9.2, 2.2))
    ground_ring(g, 3.2, lambda x, y, z: CREAM, 0, .5)
    return g


def cotton_tree(seed, pal, s=1.0):
    """Cotton candy tree: thin stick, fluffy clustered canopy with light tops."""
    g = G(1, seed)
    h = int(5 * s) + 1
    for z in range(h + 2):
        g.put(0, 0, z, STICK if z % 3 else H("ffd6ea"), .02)
        g.put(1, 0, z, STICK, .02)
    r = 3.1 * s
    g.blob(1, .5, h + r * .7, r, r, r * .78, shade(pal), .3)
    for _ in range(3):
        a = g.r.uniform(0, math.tau)
        g.blob(1 + math.cos(a) * r * .65, .5 + math.sin(a) * r * .65, h + r * .55 + g.r.uniform(-.5, 1),
               r * .6, r * .6, r * .55, shade(pal), .35)
    return g


def swirl_tree(seed, s=1.0):
    """Round tree with a purple/lilac/white spiral canopy on a striped trunk (the swirly trees of the references)."""
    g = G(1, seed)
    h = int(4 * s) + 2
    cyl(g, .5, .5, 0, h + 1, 1.0, stripes(STICK, H("d8b8ff"), 1.5, 2.0, .5, .5), .02)
    spiral_ball(g, .5, .5, h + 3.6 * s, 3.8 * s, SWIRL_T, 3.0)
    return g


def candy_cane(seed, h=10, R=2.5, rr=1.2, s=1.0):
    """Red/white candy cane: straight stick plus a hook over the top (in the x-z plane)."""
    g = G(1, seed)
    h, R, rr = h * s, R * s, rr * s
    pts = [(.5, .5, .5), (.5, .5, h)] + arc(.5 + R, h, R, 180, 0, .5, 18)[1:] + [(.5 + 2 * R, .5, h - R * .55)]
    tube(g, pts, rr, path_stripes(CANE_R, WHITE, 1.6 * s))
    return g


# ---------------- sweets ----------------
def cupcake(seed, s=1.0, wrap=(WRAP_T, WRAP_TD), frost=FROST_P):
    g = G(1, seed)
    zt = int(3 * s)
    taper(g, .5, .5, 0, zt, 2.5 * s, 3.1 * s,
          lambda x, y, z, t, e: wrap[int((math.atan2(y, x) + math.pi) / (math.tau / 12)) % 2], .03)
    tiers = [(3.6, 1), (3.0, 1), (2.3, 1), (1.5, 1), (.8, 1)]
    z = zt + 1
    for (r, n) in tiers:
        for _ in range(max(1, int(n * s))):
            cyl(g, .5, .5, z, z, r * s, lambda x, y, zz, e: frost[1] if e else frost[2], .04)
            z += 1
    sprinkle_surface(g, SPRINK, .14, zmin=zt + 1)
    ball(g, .5, .5, z + .6 * s, .9 * s + .2, .9 * s + .2, .9 * s + .2, lambda x, y, zz, t: CHERRY_L if t > .5 else CHERRY)
    g.put(0, 0, int(z + 1.6 * s) + 1, H("4a8a2a"))
    return g


def donut(seed, s=1.0, frost=FROST_P[1], sprinkles=True):
    """Donut lying flat: dough underneath, frosting on top, sprinkles."""
    g = G(1, seed)
    torus(g, .5, .5, 1.6 * s, 3.2 * s, 1.6 * s, lambda x, y, z, up: frost if up > .05 else (DOUGH if up > -.6 else DOUGH_D))
    if sprinkles:
        sprinkle_surface(g, SPRINK, .16, zmin=int(1.6 * s) + 1)
    return g


def donut_stand():
    """Landmark: a huge donut standing on its edge (ring in the x-z plane), pink frosting on the -y face."""
    g = G(1, 103)
    R, r, cz = 8.0, 3.6, 11.6
    for x in range(-13, 15):
        for z in range(0, 24):
            for y in range(-5, 6):
                q = math.hypot(x + .5 - .5, z + .5 - cz) - R
                dy = y + .5
                if q * q + dy * dy <= r * r:
                    c = FROST_P[0] if dy < -.3 else (DOUGH if dy < 1.8 else DOUGH_D)
                    g.put(x, y, z, c, .04)
    for (x, y, z) in list(g.v.keys()):                        # sprinkles on the frosted face
        if y < 0 and (x, y - 1, z) not in g.v and g.r.random() < .16:
            g.put(x, y, z, g.r.choice(SPRINK), .02)
    ground_ring(g, 5, lambda x, y, z: CREAM, 0, .6)
    return g


def ice_cream(seed, scoops=(SCOOP_S, SCOOP_V, SCOOP_M), s=1.0):
    """Waffle cone with stacked scoops, little drips, a cherry on top."""
    g = G(1, seed)
    hc = int(8 * s)
    rc = 3.0 * s
    taper(g, .5, .5, 0, hc, .7, rc,
          lambda x, y, z, t, e: WAFFLE_D if ((x + z) % 3 == 0 or (x - z) % 3 == 0 or (y + z) % 3 == 0) and e else WAFFLE, .03)
    z = hc + 2.6 * s
    for i, pal in enumerate(scoops):
        r = (3.5 - i * .35) * s
        ball(g, .5, .5, z, r, r, r * .8, shade(pal), .08)
        for _ in range(int(6 * s)):                            # drips under the scoop's rim
            a = g.r.uniform(0, math.tau)
            x, y = int(round(.5 + math.cos(a) * (r - .6) - .5)), int(round(.5 + math.sin(a) * (r - .6) - .5))
            for k in range(1, g.r.randint(2, 3)):
                zz = int(z - r * .55) - k
                if (x, y, zz) not in g.v:
                    g.put(x, y, zz, pal[1], .03)
        z += r * 1.35
    ball(g, .5, .5, z - .4 * s, 1.0 * s + .1, 1.0 * s + .1, 1.0 * s + .1, lambda x, y, zz, t: CHERRY_L if t > .4 else CHERRY)
    return g


def gumdrops(seed):
    g = G(1, seed)
    for _ in range(4):
        x, y = g.r.randint(-3, 3), g.r.randint(-3, 3)
        c = g.r.choice(GUMS)
        ball(g, x + .5, y + .5, 0, 1.4, 1.4, 1.9, lambda xx, yy, zz, t: mix(c, WHITE, .35) if t > .7 else c, 0, .04, zmin=0)
    return g


def sweets(seed):
    """Three wrapped sweets lying around: striped body, pinched wrapper ends."""
    g = G(1, seed)
    for k in range(3):
        ox, oy = g.r.randint(-4, 3), g.r.randint(-4, 3)
        c1, c2 = g.r.sample(GUMS, 2)
        for x in range(0, 3):
            for z in range(0, 2):
                for y in range(0, 2):
                    g.put(ox + x, oy + y, z, c1 if (x + z) % 2 else WHITE, .03)
        for (dx, dz) in ((-1, 0), (-1, 1), (3, 0), (3, 1), (-2, 0), (4, 1)):
            g.put(ox + dx, oy, dz, c2, .03)
    return g


def sprinkles(seed):
    g = G(1, seed)
    for _ in range(14):
        x, y = g.r.randint(-4, 4), g.r.randint(-4, 4)
        c = g.r.choice(SPRINK)
        g.put(x, y, 0, c, .02)
        if g.r.random() < .5:
            g.put(x + (1 if g.r.random() < .5 else 0), y + (0 if g.r.random() < .5 else 1), 0, c, .02)
    return g


def rock_candy(seed, s=1.0):
    """Cluster of pastel rock-candy crystals (stand-in for rocks)."""
    g = G(1, seed)
    for i in range(6):
        a = i / 6 * math.tau + g.r.uniform(-.3, .3)
        d = 0 if i == 0 else g.r.uniform(1.4, 2.6) * s
        x, y = int(round(math.cos(a) * d)), int(round(math.sin(a) * d))
        hh = int(g.r.randint(4, 8) * s) if i == 0 else int(g.r.randint(2, 5) * s)
        w = 2 if i == 0 or g.r.random() < .4 else 1
        c0, c1 = g.r.choice(ROCK_C)
        for z in range(hh):
            for dx in range(w):
                for dy in range(w):
                    g.put(x + dx, y + dy, z, c1 if z == hh - 1 else c0, .04)
    return g


# ---------------- landmarks ----------------
def cake():
    """Three-tier cake: pink sponge, white icing with drips, strawberries, striped candles with flames."""
    g = G(1, 111)
    tiers = [(8.2, 0, 4, SPONGE), (6.2, 5, 8, H("6cd6ba")), (4.2, 9, 11, SPONGE)]
    for (r, z0, z1, col) in tiers:
        cyl(g, .5, .5, z0, z1, r, lambda x, y, z, e: (WHITE if z == z1 else (col if (z - z0) % 2 == 0 else mix(col, WHITE, .25))), .03)
        for x in range(-int(r) - 1, int(r) + 2):               # icing drips down the side
            for y in range(-int(r) - 1, int(r) + 2):
                d = math.hypot(x, y)
                if r - 1.2 <= d <= r and (x, y, z1) in g.v and g.r.random() < .45:
                    for k in range(1, g.r.randint(1, 3) + 1):
                        if (x, y, z1 - k) in g.v:
                            g.put(x, y, z1 - k, WHITE, .02)
        for i in range(int(r * 1.6)):                           # strawberries on the rim
            a = i / int(r * 1.6) * math.tau
            x, y = int(round(math.cos(a) * (r - 1.2))), int(round(math.sin(a) * (r - 1.2)))
            g.put(x, y, z1 + 1, CHERRY, .03)
    for (x, y) in ((-1, -1), (2, -1), (-1, 2), (2, 2), (0, 0)):  # candles
        for z in range(12, 15):
            g.put(x, y, z, H("7ec8ff") if z % 2 else WHITE, .02)
        g.put(x, y, 15, FLAME, 0); g.put(x, y, 16, FLAME2, 0)
    return g


def ginger_house():
    """Gingerbread house: biscuit walls with white icing trim, chocolate door, glowing windows, pink icing roof with
    drips and gumdrops on the ridge, candy cane posts by the door."""
    g = G(1, 121)
    W_, D_, Hw = 12, 10, 7
    for z in range(0, Hw + 1):
        for x in range(W_):
            for y in range(D_):
                if x in (0, W_ - 1) or y in (0, D_ - 1) or z == 0:
                    corner = x in (0, W_ - 1) and y in (0, D_ - 1)
                    c = WHITE if corner or z == Hw else (GINGER if (x + y + z) % 4 else GINGER_D)
                    g.put(x, y, z, c, .03)
    for z in range(1, 5):                                     # door
        for x in (5, 6):
            g.put(x, 0, z, CHOC if z < 4 else CHOC_D, .02)
    for x in (4, 7):
        for z in range(1, 6):
            g.put(x, 0, z, ROOF_PL, .02)
    for wx in (2, 9):                                         # windows with icing frames
        for z in (3, 4):
            for x in (wx, wx + 1):
                g.put(x, 0, z, WIN, 0); g.put(x, D_ - 1, z, WIN, 0)
        for x in (wx - 1, wx + 2):
            for z in (2, 3, 4, 5):
                g.put(x, 0, z, WHITE, .02)
    for y in (3, 6):
        for z in (3, 4):
            g.put(0, y, z, WIN, 0); g.put(W_ - 1, y, z, WIN, 0)
    for k in range(7):                                        # roof with an icing drip edge
        z = Hw + 1 + k
        y0, y1 = -1 + k, D_ - k
        if y0 > y1:
            break
        for x in range(-1, W_ + 1):
            c = ROOF_P if k % 2 == 0 else ROOF_PL
            g.put(x, y0, z, c, .03); g.put(x, y1, z, c, .03)
            if k == 0:
                if g.r.random() < .6:
                    g.put(x, y0, z - 1, WHITE, .02)
                if g.r.random() < .6:
                    g.put(x, y1, z - 1, WHITE, .02)
            if 0 <= x < W_:
                for y in range(y0 + 1, y1):
                    if x in (0, W_ - 1):
                        g.put(x, y, z, GINGER_L, .03)
    ridge = max(z for (x, y, z) in g.v)
    for x in range(0, W_, 2):
        g.put(x, 4, ridge + 1, g.r.choice(GUMS), .02)
        g.put(x, 5, ridge + 1, g.r.choice(GUMS), .02)
    for x in (3, 8):                                          # candy cane posts by the door
        for z in range(0, 6):
            g.put(x, -2, z, CANE_R if z % 2 else WHITE, .02)
    return g


def lane_post():
    """Candy lane post: twisted red/white pole, gold ring, pink/white swirl ball on top."""
    g = G(1, 131)
    g.box(-1, -1, 0, 1, 1, 1, [H("f7c6dc"), H("fbd8e8")])
    cyl(g, .5, .5, 2, 12, 1.25, stripes(CANE_R, WHITE, 1.5, 3.0, .5, .5), .02)
    cyl(g, .5, .5, 13, 13, 1.8, GOLD, .02)
    spiral_ball(g, .5, .5, 16.3, 2.9, [H("ff6aa8"), WHITE, H("ffb0d4")], 2.0)
    return g


def candy_fence():
    """White picket fence with pink tips and a pink rail, 13 studs long (along x)."""
    g = G(1, 132)
    for x in range(13):
        if x % 2 == 0:
            for z in range(4):
                g.put(x, 0, z, WHITE, .02)
            g.put(x, 0, 4, ROOF_P, .02)
        else:
            g.put(x, 0, 2, ROOF_P, .02)
    return g



def lane_post_lite():
    """Light lane post for the Part-built map: 2x2 pole in 2-stud bands, gold ring, chunky orb (about 12 boxes)."""
    g = G(1, 12)
    g.box(-1, -1, 0, 2, 2, 1, H("aab0b8"), 0)
    for z in range(2, 14):
        g.box(0, 0, z, 1, 1, z, CANE_R if (z // 2) % 2 == 0 else H("fbfaf6"), 0)
    g.box(-1, -1, 14, 2, 2, 14, H("ffd040"), 0)
    g.box(0, 0, 15, 1, 1, 15, H("ff6aa8"), 0)
    g.box(-1, -1, 16, 2, 2, 17, H("ff6aa8"), 0)
    g.box(0, 0, 18, 1, 1, 18, WHITE, 0)
    return g

SPECS = {
    # trees
    "Lollipop": lollipop(11, 6, 3.4, PINK_S), "Lollipop_Blue": lollipop(12, 7, 3.6, BLUE_S),
    "Lollipop_Mint": lollipop(13, 5, 3.0, MINT_S), "Lollipop_Rainbow": lollipop(14, 9, 4.6, RAIN_S, 2, 2.0),
    "CottonTree_Pink": cotton_tree(21, C_PINK, 1.1), "CottonTree_Blue": cotton_tree(22, C_BLUE, 1.0),
    "CottonTree_Purple": cotton_tree(23, C_PURP, 1.25), "CottonTree_Mint": cotton_tree(24, C_MINT, .9),
    "SwirlTree": swirl_tree(25, 1.0), "SwirlTree_Big": swirl_tree(26, 1.4),
    "CandyCane": candy_cane(31, 10, 2.5, 1.2), "CandyCane_Big": candy_cane(32, 10, 2.5, 1.2, 1.9),
    # sweets / ground cover
    "Cupcake": cupcake(41, 1.0), "Cupcake_Pink": cupcake(42, 1.0, (WRAP_P, WRAP_PD), FROST_W),
    "Cupcake_Big": cupcake(43, 1.8, (WRAP_T, WRAP_TD), FROST_M),
    "Donut": donut(51, 1.0), "Donut_Choco": donut(52, 1.0, FROST_C[1]), "Donut_Big": donut(53, 1.8, FROST_P[2]),
    "IceCream": ice_cream(61, (SCOOP_S,), 1.0), "IceCream_Double": ice_cream(62, (SCOOP_C, SCOOP_M), 1.0),
    "Gumdrops": gumdrops(71), "Sweets": sweets(72), "Sprinkles": sprinkles(73),
    "RockCandy": rock_candy(74, 1.0), "RockCandy_Big": rock_candy(75, 1.7),
    # landmarks
    "Lollipop_Giant": giant_lollipop(), "IceCream_Tower": ice_cream(63, (SCOOP_S, SCOOP_V, SCOOP_M, SCOOP_C), 2.0),
    "Cake": cake(), "GingerHouse": ginger_house(), "Donut_Stand": donut_stand(),
    "LanePost": lane_post(), "LanePost_Lite": lane_post_lite(), "Fence": candy_fence(),
    # sky
    "Balloon_Stripe": balloon(141, [H("ff6aa8"), WHITE, H("ff6aa8"), WHITE], 6.5, 16.0, H("ff6aa8")),
    "Balloon_Rainbow": balloon(142, RAIN_S, 7.0, 17.0),
    "Cloud": cloud(151, CLOUD_P, 1.0), "Cloud_Big": cloud(152, CLOUD_P, 1.5),
}
vk.finish(SPECS, OUT, PACK, cols=6)
