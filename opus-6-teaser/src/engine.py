"""ctypes bindings and per-frame pipeline for the teaser renderer."""
import ctypes as C, math, os
import numpy as np

LIB = os.environ.get("TEASER_LIB", os.path.join(os.path.dirname(__file__), "..", "build", "libteaser.so"))
lib = C.CDLL(LIB)
WORLDS = ("PLANET SEM_LATTICE SEM_POLLEN SEM_EYE SEM_FOLDS CELLS BUBBLES NEBULA CRYSTAL BISMUTH METAL FERRO "
          "BIO_VEINS BIO_POLYPS PHYLLO CONTOUR APOLLO GOLD").split()
WID = {n: i for i, n in enumerate(WORLDS)}

FOCAL, DIST, HORIZON = 1.8, 1.6, 0.03          # the locked-off camera: identical in every shot
SPIN = 0.17                                    # radians per second: the roll that runs under the montage
THETA = math.asin(1 / DIST) - math.atan(HORIZON / FOCAL)

f, i, u = C.c_float, C.c_int, C.c_uint32
class Params(C.Structure):
    _fields_ = [("W", i), ("H", i), ("focal", f), ("D", f), ("theta", f), ("jx", f), ("jy", f), ("time", f),
                ("world", i), ("seed", u), ("M", f * 9), ("a", f), ("b", f), ("c", f), ("d", f)]
class Part(C.Structure):
    _fields_ = [("W", i), ("H", i), ("focal", f), ("D", f), ("theta", f), ("jx", f), ("jy", f), ("time", f),
                ("kind", i), ("seed", u), ("M", f * 9), ("n", f), ("amp", f), ("freq", f), ("lift", f),
                ("dissolve", f), ("focus", f), ("coc", f), ("gain", f)]
class Grade(C.Structure):
    _fields_ = [("W", i), ("H", i)] + [(k, f) for k in "exposure bloom halation ca vignette grain fade lift sat mono pad".split()] + \
               [(k, i) for k in "gw gh gox goy flipx flipy".split()]

def ptr(a, t=C.c_float): return a.ctypes.data_as(C.POINTER(t))

def rx(a): c, s = math.cos(a), math.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def ry(a): c, s = math.cos(a), math.sin(a); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def rz(a): c, s = math.cos(a), math.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])

def orient(shot, t):
    """World -> object rotation. One continuous roll runs under the whole film, so motion matches across cuts."""
    e = shot.get("rot", (0.4, 0.3, 0.2))
    w = shot.get("spin", 0.085 if shot.get("text") else SPIN)
    return rz(e[2]) @ ry(e[1]) @ rx(e[0]) @ ry(-0.25 * w * t) @ rx(-w * t)

def smooth(a, b, x):
    t = min(max((x - a) / (b - a), 0), 1); return t * t * (3 - 2 * t)

class Frame:
    def __init__(s, W, H):
        s.W, s.H, s.N = W, H, W * H
        s.rgb = np.zeros((3, H, W), np.float32); s.depth = np.zeros((H, W), np.float32)
        s.tmp = np.zeros_like(s.rgb); s.pbuf = np.zeros((1 << 20, 6), np.float32)
        s.out = np.zeros((H, W, 3), np.uint16)

    def cam(s, P, t, M, j=(0, 0)):
        P.W, P.H, P.focal, P.D, P.theta, P.time, P.jx, P.jy = s.W, s.H, FOCAL, DIST, THETA, t, j[0], j[1]
        P.M[:] = [float(v) for v in M.ravel()]

    def world(s, shot, times):
        s.rgb[:] = 0; s.depth[:] = 0
        J = [(0, 0)] if len(times) == 1 else [(-.25, -.125), (.25, .125), (-.125, .25), (.125, -.25)]
        for k, t in enumerate(times):
            P = Params(); s.cam(P, t, orient(shot, t), J[k % 4])
            P.world, P.seed = WID[shot["world"]], shot.get("seed", 1)
            P.a, P.b, P.c, P.d = shot.get("p", (0, 0, 0, 0))
            lib.render_world(C.byref(P), f(1 / len(times)), ptr(s.rgb), ptr(s.depth))

    def mips(s):
        ms = [s.rgb]; w, h = s.W, s.H
        for _ in range(3):
            d = np.zeros((3, h // 2, w // 2), np.float32)
            for c in range(3): lib.down2(ptr(ms[-1][c]), w, h, ptr(d[c]))
            ms.append(d); w //= 2; h //= 2
        return ms

    def dof(s, focus, ap):
        ms = s.mips(); arr = (C.POINTER(C.c_float) * 4)(*[ptr(m) for m in ms])
        lib.dof(arr, ptr(s.depth), s.W, s.H, f(focus), f(ap), ptr(s.tmp))
        s.rgb, s.tmp = s.tmp, s.rgb

    def particles(s, kind, t, M, n, focus, coc, gain, seed=5, amp=0.5, freq=3.0, lift=0.1, dissolve=0.0, glint=0.0):
        P = Part(); s.cam(P, t, M)
        P.kind, P.seed, P.n, P.amp, P.freq, P.lift = kind, seed, n, amp, freq, lift
        P.dissolve, P.focus, P.coc, P.gain = dissolve, focus, coc, gain
        n = int(n)
        for a in range(0, n, 1 << 20):
            c = min(1 << 20, n - a)
            lib.gen_particles(C.byref(P), a, c, ptr(s.pbuf))
            lib.splat(ptr(s.pbuf), c, ptr(s.rgb), s.W, s.H, f(glint))

    def bloom(s):
        """Energy-conserving bloom from a seven-level pyramid, returned at half resolution, plus a halation plate."""
        lv, w, h = [], s.W, s.H; cur = s.rgb
        for _ in range(8):
            if w % 2 or h % 2 or min(w, h) < 8:
                break
            d = np.zeros((3, h // 2, w // 2), np.float32)
            for c in range(3): lib.down2(ptr(cur[c]), w, h, ptr(d[c]))
            lv.append(d); cur = d; w //= 2; h //= 2
        wt = [0.55, 0.75, 0.95, 1.0, 0.9, 0.7, 0.5, 0.4][:len(lv)]
        acc = lv[-1] * wt[-1]
        for k in range(len(lv) - 2, -1, -1):
            d = lv[k].copy()
            for c in range(3):
                lib.up_add(ptr(acc[c]), acc.shape[2], acc.shape[1], ptr(d[c]), d.shape[2], d.shape[1], f(wt[k]), f(1.0))
            acc = d
        acc /= sum(wt)
        # halation: red-orange scatter from the film base around strong highlights
        k = min(2, len(lv) - 1)
        lum = np.maximum(lv[k].max(0) - 0.55, 0) ; lum = np.minimum(lum, 4)
        hs = max(1.0, 9 * s.H / 2160 / (1 << (k + 1)) * 2)
        from scipy.ndimage import gaussian_filter
        hal = gaussian_filter(lum, hs).astype(np.float32)
        halo = np.zeros(acc.shape[1:], np.float32)
        lib.up_add(ptr(np.ascontiguousarray(hal)), hal.shape[1], hal.shape[0], ptr(halo), halo.shape[1], halo.shape[0], f(0), f(1))
        return acc, halo

    def finish(s, g, grain, frame):
        blo, halo = s.bloom()
        G = Grade(); G.W, G.H = s.W, s.H
        d = dict(exposure=1.0, bloom=0.16, halation=0.10, ca=0.0016, vignette=0.42, grain=0.030, fade=1.0, lift=0.012, sat=1.0, mono=0.0)
        d.update(g)
        for k, v in d.items(): setattr(G, k, v)
        r = np.random.default_rng(9000 + frame)
        G.gh, G.gw = grain.shape[1:]
        G.gox, G.goy, G.flipx, G.flipy = int(r.integers(G.gw)), int(r.integers(G.gh)), int(r.integers(2)), int(r.integers(2))
        lib.finish(C.byref(G), ptr(s.rgb), ptr(np.ascontiguousarray(blo)), ptr(halo), blo.shape[2], blo.shape[1],
                   ptr(grain), s.out.ctypes.data_as(C.POINTER(C.c_uint16)))
        return s.out

def grain_plate(path, H):
    """Clumped, partly colour-correlated Gaussian grain, scaled to the output height."""
    if not os.path.exists(path):
        from scipy.ndimage import gaussian_filter
        r = np.random.default_rng(35); k = H / 2160
        h, w = int(2304 * k) // 2 * 2, int(3968 * k) // 2 * 2
        def layer(sg):
            a = gaussian_filter(r.standard_normal((h, w)).astype(np.float32), max(sg * k, 0.35), mode="wrap"); return a / a.std()
        base = 0.72 * layer(1.15) + 0.52 * layer(2.3) + 0.30 * layer(4.2)
        g = np.stack([0.80 * base + 0.60 * (0.8 * layer(1.3) + 0.5 * layer(2.6)) for _ in range(3)])
        g /= g.std(); np.save(path + ".tmp.npy", g.astype(np.float32)); os.replace(path + ".tmp.npy", path)
    return np.load(path, mmap_mode="r")
