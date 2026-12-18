# lobby_props.py - studded voxel props for the Steal an Egg SPAWN hub (original designs).
#   python lobby_props.py -- <out_dir> <atlas.png> [Lobby_Assets]        (bpy module)  or
#   blender -b --factory-startup --python lobby_props.py -- <out_dir> <atlas.png> [Lobby_Assets]
# Eggs for the egg shop and the plot slots, a giant golden egg statue for the spawn plaza, a bat and a bear trap for
# the gear shop, crates, benches, lamp posts and flower planters. Names are what build_spawn.lua asks for.
import sys, os, math
sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import voxel_kit as vk
from voxel_kit import G, H, shade
from shapes import cyl, ball, torus, sprinkle_surface, mix

argv = sys.argv[sys.argv.index("--") + 1:]
OUT, ATLAS = argv[0], argv[1]
PACK = argv[2] if len(argv) > 2 else "Lobby_Assets"
vk.setup(ATLAS)

WHITE = H("fbfaf6")
GOLD = [H("d89a1c"), H("f0b428"), H("ffcc3a"), H("ffe27a")]
STONE = [H("6c7179"), H("8d939c"), H("aab0b8"), H("c2c7ce")]
WOOD, WOODD, WOODL = H("b07a44"), H("845628"), H("c99258")
IRON, IRONL = H("3c3f47"), H("5a5e66")
LANTERN = H("ffe282")                                            # the map file makes this colour Neon
GRASS = [H("4cb23a"), H("62c946"), H("86dc5a")]
FLOWERS = [H("ff5a5a"), H("ffd84a"), H("ffffff"), H("ff96cd"), H("8aa0ff")]
EGGS = {
    "Egg_Red": ([H("c8302c"), H("e8463e"), H("f66052"), H("ff8070")], [WHITE]),
    "Egg_Blue": ([H("2f6fd0"), H("4a8cf0"), H("6aa6ff"), H("9cc4ff")], [WHITE, H("ffd84a")]),
    "Egg_Green": ([H("2f9a3a"), H("44b44a"), H("62cc5e"), H("90e080")], [H("ffd84a"), WHITE]),
    "Egg_Purple": ([H("7a4ad0"), H("9462e6"), H("ae80f4"), H("ccaaff")], [H("ff96cd"), WHITE]),
    "Egg_Gold": (GOLD, [WHITE, H("ff6a5a")]),
}


def egg_shape(g, R, Hh, pal, spots, cx=0.5, cy=0.5, z0=0, spot_chance=.14):
    """Egg: circles whose radius follows a squashed ellipse, wider low and narrower on top; shaded by height."""
    for z in range(int(2 * Hh)):
        t = (z + .5 - Hh) / Hh                                  # -1 bottom .. 1 top
        r = R * math.sqrt(max(0.0, 1 - t * t)) * (1 - 0.16 * t)
        if r < .45:
            continue
        for x in range(int(math.floor(cx - r - 1)), int(math.ceil(cx + r + 1))):
            for y in range(int(math.floor(cy - r - 1)), int(math.ceil(cy + r + 1))):
                if math.hypot(x + .5 - cx, y + .5 - cy) <= r:
                    g.put(x, y, z0 + z, shade(pal)(x, y, z, t), .03)
    sprinkle_surface(g, spots, spot_chance, zmin=z0 + 1)


def egg(name, s=1.0):
    pal, spots = EGGS[name]
    g = G(1, sum(map(ord, name)))
    egg_shape(g, 2.4 * s, 3.2 * s, pal, spots)
    return g


def giant_egg():
    """Spawn statue: a golden spotted egg on a round stone pedestal with a gold trim."""
    g = G(1, 401)
    cyl(g, .5, .5, 0, 2, 11.5, lambda x, y, z, e: STONE[1] if (x + y + z) % 2 else STONE[2])
    cyl(g, .5, .5, 3, 3, 10.5, lambda x, y, z, e: GOLD[2] if e else STONE[2])
    cyl(g, .5, .5, 4, 5, 9.0, lambda x, y, z, e: STONE[1] if (x + y) % 2 else STONE[2])
    egg_shape(g, 8.5, 12.0, GOLD, [WHITE, H("ff6a5a"), H("6aa6ff")], z0=6, spot_chance=.10)
    return g


def bat():
    """Wooden bat standing upright: dark grip, knob, a thick barrel."""
    g = G(1, 402)
    g.put(0, 0, 0, IRON)
    for z in range(1, 4):
        g.put(0, 0, z, IRONL)
    for z in range(4, 11):
        for x in (0, 1):
            for y in (0, 1):
                g.put(x, y, z, WOODL if z > 8 else WOOD, .04)
    return g


def bear_trap():
    """Steel jaw ring with teeth and a round plate in the middle."""
    g = G(1, 403)
    torus(g, .5, .5, .5, 3.0, .7, lambda x, y, z, up: IRONL if up > 0 else IRON)
    for (x, y, z) in list(g.v.keys()):
        if z == 0 and (x + y) % 2 == 0 and math.hypot(x + .5 - .5, y + .5 - .5) > 2.4:
            g.put(x, y, 1, STONE[3], .02)
    cyl(g, .5, .5, 0, 0, 1.3, H("aab0b8"))
    return g


def crate(seed=404):
    g = G(1, seed)
    for x in range(4):
        for y in range(4):
            for z in range(4):
                edge = (x in (0, 3)) + (y in (0, 3)) + (z in (0, 3)) >= 2
                g.put(x, y, z, WOODD if edge else WOOD, .04)
    return g


def bench():
    """Park bench: slatted seat, backrest on the +y side, iron legs."""
    g = G(1, 405)
    for x in range(9):
        for y in range(3):
            g.put(x, y, 2, WOOD if y % 2 == 0 else WOODL, .04)
        g.put(x, 3, 3, WOOD); g.put(x, 3, 4, WOODL); g.put(x, 3, 5, WOOD)
    for x in (0, 8):
        for y in (0, 3):
            for z in range(0, 2 if y == 0 else 2):
                g.put(x, y, z, IRON)
    return g


def lamp_post():
    """Iron lamp post with a glowing lantern (its yellow becomes Neon in the map file)."""
    g = G(1, 406)
    g.box(-1, -1, 0, 1, 1, 0, IRON, 0)
    for z in range(1, 11):
        g.put(0, 0, z, IRON, 0)
    g.box(-1, -1, 11, 1, 1, 11, IRONL, 0)
    g.box(-1, -1, 12, 1, 1, 13, LANTERN, 0)
    g.box(-1, -1, 14, 1, 1, 14, IRON, 0)
    g.put(0, 0, 15, IRON, 0)
    return g


def planter(seed=407):
    """Stone planter box with grass and flowers."""
    g = G(1, seed)
    g.box(0, 0, 0, 7, 2, 1, [STONE[1], STONE[2]])
    for x in range(1, 7):
        g.put(x, 1, 2, g.r.choice(GRASS))
        if g.r.random() < .7:
            g.put(x, 1, 3, g.r.choice(FLOWERS), .02)
    return g


SPECS = {name: egg(name) for name in EGGS}
SPECS.update({
    "Egg_Big": egg("Egg_Gold", 1.6),
    "GiantEgg": giant_egg(), "Bat": bat(), "BearTrap": bear_trap(), "Crate": crate(),
    "Bench": bench(), "LampPost": lamp_post(), "Planter": planter(),
})
vk.finish(SPECS, OUT, PACK, cols=6)
