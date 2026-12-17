# shapes.py - extra voxel shape helpers on top of voxel_kit.G for the Steal an Egg arena prop packs.
# All shapes write into a voxel_kit.G grid (z is up, 1 voxel = 1 stud at unit 1). Colours are (r, g, b) 0..255.
# A "col" argument is either a colour or a function; the call documents which arguments the function gets.
import math
from voxel_kit import G, H, shade


def mix(c1, c2, t):
    return tuple(a + (b - a) * t for a, b in zip(c1, c2))


def _c(col, *a):
    return col(*a) if callable(col) else col


def cyl(g, cx, cy, z0, z1, r, col, j=0.05):
    """Vertical cylinder, z0..z1 inclusive. col(x, y, z, edge) where edge = True on the outer ring."""
    for z in range(z0, z1 + 1):
        for x in range(int(math.floor(cx - r - 1)), int(math.ceil(cx + r + 1))):
            for y in range(int(math.floor(cy - r - 1)), int(math.ceil(cy + r + 1))):
                d = math.hypot(x + .5 - cx, y + .5 - cy)
                if d <= r:
                    g.put(x, y, z, _c(col, x, y, z, d > r - 1), j)


def taper(g, cx, cy, z0, z1, r0, r1, col, j=0.05):
    """Cylinder whose radius goes r0 (at z0) -> r1 (at z1): towers, cones, cups. col(x, y, z, t, edge), t = 0..1 up."""
    n = max(1, z1 - z0)
    for z in range(z0, z1 + 1):
        t = (z - z0) / n
        r = r0 + (r1 - r0) * t
        if r < 0.45:
            continue
        for x in range(int(math.floor(cx - r - 1)), int(math.ceil(cx + r + 1))):
            for y in range(int(math.floor(cy - r - 1)), int(math.ceil(cy + r + 1))):
                d = math.hypot(x + .5 - cx, y + .5 - cy)
                if d <= r:
                    g.put(x, y, z, _c(col, x, y, z, t, d > r - 1), j)


def ball(g, cx, cy, cz, rx, ry, rz, col, rough=0.0, j=0.05, zmin=None, zmax=None):
    """Ellipsoid (smooth when rough = 0). col(x, y, z, t) with t = -1 underside .. 1 top (like voxel_kit.shade).
    zmin / zmax cut it (a mushroom cap is a ball with zmin at its rim)."""
    for x in range(int(math.floor(cx - rx - 1)), int(math.ceil(cx + rx + 2))):
        for y in range(int(math.floor(cy - ry - 1)), int(math.ceil(cy + ry + 2))):
            for z in range(int(math.floor(cz - rz - 1)), int(math.ceil(cz + rz + 2))):
                if (zmin is not None and z < zmin) or (zmax is not None and z > zmax):
                    continue
                d = ((x + .5 - cx) / rx) ** 2 + ((y + .5 - cy) / ry) ** 2 + ((z + .5 - cz) / rz) ** 2
                if d <= 1 - rough * g.r.random():
                    g.put(x, y, z, _c(col, x, y, z, (z + .5 - cz) / rz), j)


def vdisc(g, cx, cz, y0, y1, r, col, j=0.03):
    """Upright disc in the x-z plane, thickness y0..y1 (lollipops, sunflower heads, signs). col(x, z, d, ang)."""
    for x in range(int(math.floor(cx - r - 1)), int(math.ceil(cx + r + 1))):
        for z in range(int(math.floor(cz - r - 1)), int(math.ceil(cz + r + 1))):
            dx, dz = x + .5 - cx, z + .5 - cz
            d = math.hypot(dx, dz)
            if d <= r:
                c = _c(col, x, z, d, math.atan2(dz, dx))
                for y in range(y0, y1 + 1):
                    g.put(x, y, z, c, j)


def swirl(pal, r, turns=1.6):
    """Colour function for vdisc: a spiral of len(pal) bands (lollipop swirl). Outer ring uses pal[0]."""
    def f(x, z, d, ang):
        if d > r - 0.9:
            return pal[0]
        t = (ang / math.tau + d / r * turns) % 1.0
        return pal[int(t * len(pal)) % len(pal)]
    return f


def torus(g, cx, cy, cz, R, r, col, j=0.04):
    """Flat ring (donuts, swim rings). col(x, y, z, up) with up = how far above the ring centre plane (-1..1)."""
    for x in range(int(math.floor(cx - R - r - 1)), int(math.ceil(cx + R + r + 1))):
        for y in range(int(math.floor(cy - R - r - 1)), int(math.ceil(cy + R + r + 1))):
            for z in range(int(math.floor(cz - r - 1)), int(math.ceil(cz + r + 1))):
                q = math.hypot(x + .5 - cx, y + .5 - cy) - R
                dz = z + .5 - cz
                if q * q + dz * dz <= r * r:
                    g.put(x, y, z, _c(col, x, y, z, dz / r), j)


def tube(g, pts, rr, col, step=0.25, j=0.04):
    """Thick line through 3D points (candy cane hooks, ropes, branches). col(x, y, z, s), s = distance along the path."""
    s = 0.0
    done = {}
    for (a, b) in zip(pts, pts[1:]):
        L = math.dist(a, b)
        n = max(1, int(L / step))
        for i in range(n + 1):
            t = i / n
            p = tuple(a[k] + (b[k] - a[k]) * t for k in range(3))
            sp = s + L * t
            for x in range(int(math.floor(p[0] - rr - 1)), int(math.ceil(p[0] + rr + 1))):
                for y in range(int(math.floor(p[1] - rr - 1)), int(math.ceil(p[1] + rr + 1))):
                    for z in range(int(math.floor(p[2] - rr - 1)), int(math.ceil(p[2] + rr + 1))):
                        if (x, y, z) in done:
                            continue
                        if math.dist((x + .5, y + .5, z + .5), p) <= rr:
                            done[(x, y, z)] = sp
        s += L
    for (x, y, z), sp in done.items():
        g.put(x, y, z, _c(col, x, y, z, sp), j)


def arc(cx, cz, R, a0, a1, y=0.5, n=24):
    """Points on an arc in the x-z plane (for tube): angles in degrees, 0 = +x, 90 = up."""
    return [(cx + R * math.cos(math.radians(a0 + (a1 - a0) * i / n)), y,
             cz + R * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def stripes(c1, c2, band=2.0, twist=0.0, cx=0.5, cy=0.5):
    """Colour function (x, y, z, ...) for barber-pole stripes along z; twist > 0 makes them diagonal."""
    def f(x, y, z, *rest):
        ang = math.atan2(y + .5 - cy, x + .5 - cx) / math.tau
        return c1 if int(math.floor((z + ang * twist) / band)) % 2 == 0 else c2
    return f


def path_stripes(c1, c2, band=1.6):
    """Colour function for tube(): stripes along the path length (candy canes)."""
    def f(x, y, z, s):
        return c1 if int(s / band) % 2 == 0 else c2
    return f


def sprinkle_surface(g, cols, chance=0.12, zmin=None, seed_off=0):
    """Recolour some exposed top voxels (sprinkles on frosting, apples on a canopy, dots on a mushroom cap)."""
    keys = sorted(g.v.keys())
    for (x, y, z) in keys:
        if zmin is not None and z < zmin:
            continue
        if (x, y, z + 1) not in g.v or (x + 1, y, z) not in g.v or (x - 1, y, z) not in g.v \
                or (x, y + 1, z) not in g.v or (x, y - 1, z) not in g.v:
            if g.r.random() < chance:
                g.put(x, y, z, g.r.choice(cols), 0.02)


def ground_ring(g, r, col, z=0, rough=0.6):
    """Ragged flat patch at height z (grass skirt under a landmark so it sits into the ground)."""
    for x in range(-int(r) - 1, int(r) + 2):
        for y in range(-int(r) - 1, int(r) + 2):
            if math.hypot(x + .5, y + .5) <= r - rough * g.r.random():
                if (x, y, z) not in g.v:
                    g.put(x, y, z, _c(col, x, y, z), 0.04)


WOOD_, WOODL_, WOODD_, WHITE_ = H("b07a44"), H("c99258"), H("845628"), H("fbfaf6")


def balloon(seed, gores, R=7.0, Hh=17.0, crown=WHITE_):
    """Hot-air balloon: coloured gores, a crown, skirt, ropes and a wicker basket. Origin at the basket bottom."""
    g = G(1, seed)
    g.box(-2, -2, 0, 1, 1, 2, [WOOD_, WOODL_])
    for x in range(-2, 2):
        for y in range(-2, 2):
            if x in (-2, 1) or y in (-2, 1):
                g.put(x, y, 3, WOODD_)
    zc = 3 + 5 + Hh * .52
    n = len(gores)

    def gore(x, y):
        return gores[int((math.atan2(y + .5, x + .5) + math.pi) / math.tau * n * 2) % n]
    zb = int(3 + 5 + Hh * .12)
    ball(g, 0, 0, zc, R, R, Hh * .5, lambda x, y, z, t: crown if t > .82 else gore(x, y), zmin=zb)
    taper(g, 0, 0, 7, zb, 2.2, R * .62, lambda x, y, z, t, e: gore(x, y), .03)
    for (x, y) in ((-2, -2), (1, -2), (-2, 1), (1, 1)):       # ropes
        for z in range(4, 7):
            g.put(x, y, z, WOODD_, .02)
    return g


def cloud(seed, pal, size=1.0, unit=2):
    """Flat voxel cloud from 4-6 overlapping blobs; unit 2 keeps big clouds cheap. pal = 4 tones (shade)."""
    g = G(unit, seed)
    n = g.r.randint(4, 6)
    for i in range(n):
        x = (i - n / 2) * 2.6 * size + g.r.uniform(-1, 1)
        y = g.r.uniform(-1.5, 1.5) * size
        r = g.r.uniform(2.2, 3.4) * size
        ball(g, x, y, r * .7, r * 1.2, r, r * .7, shade(pal), .15, .02, zmin=0)
    return g


def spiral_ball(g, cx, cy, cz, r, pal, turns=2.0, rough=0.0):
    """Ball with spiral stripes (gumballs, swirl-tree canopies, post tops)."""
    n = len(pal)

    def f(x, y, z, t):
        a = math.atan2(y + .5 - cy, x + .5 - cx) / math.tau
        return pal[int((a * turns + (z + .5 - cz) / r * 1.2) * n) % n]
    ball(g, cx, cy, cz, r, r, r, f, rough)
