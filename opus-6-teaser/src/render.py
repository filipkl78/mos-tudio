"""Render frames: python3 render.py --width 3840 --spp 4 --frames 0-359 --out DIR [--jobs 4]"""
import argparse, math, os, time
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter
import engine as E, edl

A = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
ease = lambda x: 1 - (1 - np.clip(x, 0, 1)) ** 3

# ---------------------------------------------------------------- print-curve inverse, so brand colour lands exactly
def film_print(c):
    m1 = np.array([[.59719, .35458, .04823], [.07600, .90834, .01566], [.02840, .13383, .83777]])
    m2 = np.array([[1.60475, -.53108, -.07367], [-.10208, 1.10813, -.00605], [-.00327, -.07276, 1.07602]])
    a = m1 @ c; a = (a * (a + .0245786) - .000090537) / (a * (.983729 * a + .4329510) + .238081); return m2 @ a
def scene_for(rgb8):
    s = np.array(rgb8) / 255; tgt = np.where(s <= .04045, s / 12.92, ((s + .055) / 1.055) ** 2.4)
    x = tgt.copy()
    for _ in range(400): x = np.maximum(x + .5 * (tgt - film_print(x * 1.15)), 1e-5)
    return x.astype(np.float32)
TERRACOTTA, IVORY = scene_for((217, 119, 87)), scene_for((250, 249, 246))

# ---------------------------------------------------------------- type
def font(px, wght=330, opsz=72):
    ft = ImageFont.truetype(os.path.join(A, "Newsreader.ttf"), px)
    names = [a["name"] for a in ft.get_variation_axes()]
    ft.set_variation_by_axes([opsz if b"ptical" in n else wght for n in names]); return ft
def text_line(W, H, parts, size, yc, tracking=0.0):
    """One mask per part, all laid out on a single optically centred line."""
    k = 2; ft = font(int(size * H * k)); full = "".join(parts)
    tr = tracking * size * H * k
    adv = [ft.getlength(full[:i + 1]) + tr * (i + 1) for i in range(len(full))]
    total = adv[-1] - tr; x0 = (W * k - total) / 2; masks, i = [], 0
    base = yc * H * k
    for p in parts:
        im = Image.new("L", (W * k, H * k)); d = ImageDraw.Draw(im)
        for ch in p:
            x = x0 + (adv[i - 1] if i else 0); d.text((x, base), ch, font=ft, fill=255, anchor="ls"); i += 1
        masks.append(np.asarray(im.resize((W, H), Image.BOX), np.float32) / 255)
    return masks
def svg_mask(path, box, w_px, pad=0):
    """Rasterise a path with Chromium's sibling: Pillow has no SVG, so flatten it via fontTools and fill non-zero."""
    from fontTools.svgLib.path import parse_path
    from fontTools.pens.recordingPen import RecordingPen
    pen = RecordingPen(); parse_path(open(path).read(), pen)
    k = 3; s = w_px * k / box[0]; W = int(math.ceil(w_px * k)) + 2 * pad * k; H = int(math.ceil(box[1] * s)) + 2 * pad * k
    polys, cur, p0 = [], [], None
    T = lambda p: (p[0] * s + pad * k, p[1] * s + pad * k)
    for op, a in pen.value:
        if op == "moveTo": cur = [T(a[0])]
        elif op == "lineTo": cur.append(T(a[0]))
        elif op == "curveTo":
            q = [cur[-1]] + [T(p) for p in a]
            for t in np.linspace(0, 1, 24)[1:]:
                u = 1 - t; cur.append(tuple(u**3*q[0][j] + 3*u*u*t*q[1][j] + 3*u*t*t*q[2][j] + t**3*q[3][j] for j in (0, 1)))
        elif op == "qCurveTo":
            q = [cur[-1]] + [T(p) for p in a]
            for t in np.linspace(0, 1, 24)[1:]:
                u = 1 - t; cur.append(tuple(u*u*q[0][j] + 2*u*t*q[1][j] + t*t*q[2][j] for j in (0, 1)))
        elif op in ("closePath", "endPath"):
            if len(cur) > 2: polys.append(cur)
            cur = []
    acc = np.zeros((H, W), np.int16)
    for p in polys:
        area = sum(p[i-1][0]*p[i][1] - p[i][0]*p[i-1][1] for i in range(len(p)))
        im = Image.new("1", (W, H)); ImageDraw.Draw(im).polygon(p, fill=1)
        acc += np.asarray(im).astype(np.int16) * (1 if area > 0 else -1)
    im = Image.fromarray(((acc != 0) * 255).astype(np.uint8)); return im.resize((W // k, H // k), Image.BOX)

class Type:
    def __init__(s, W, H):
        s.W, s.H = W, H
        s.words = text_line(W, H, ["There is ", "more ", "to discover."], .104, .742, -.006)
        s.halo = gaussian_filter(sum(s.words), .030 * H); s.halo = s.halo / s.halo.max()
        s.title = text_line(W, H, [edl.TITLE], .146, .546, -.012)[0]
        xs = np.where(s.title.max(0) > 0)[0]; s.tx = (xs[0], xs[-1])
        s.wx = [(np.where(m.max(0) > 0)[0][0], np.where(m.max(0) > 0)[0][-1]) for m in s.words]
        # lockup: starburst + wordmark, optically centred
        h = .118 * H; ww = h * 97 / 24 * .84; gap = .30 * h
        s.burst = svg_mask(os.path.join(A, "starburst.path"), (24, 24), h * 1.0, pad=int(.35 * h))
        s.wordm = np.asarray(svg_mask(os.path.join(A, "wordmark.path"), (97, 24), ww), np.float32) / 255
        cols = np.where(s.wordm.max(0) > 0)[0]; vis = cols[-1] - cols[0]
        x0 = (W - (h + gap + vis)) / 2
        s.bc = (x0 + h / 2, H / 2); s.h = h; s.wpos = (int(x0 + h + gap - cols[0]), int(H / 2 - s.wordm.shape[0] / 2))

    def wipe(s, m, x0, x1, a):
        """Soft left-to-right develop: each column ramps in turn while the blur resolves."""
        x = (np.arange(s.W, dtype=np.float32) - x0) / max(x1 - x0, 1)
        r = np.clip(a * 1.75 - x * .75, 0, 1); r = r * r * (3 - 2 * r)
        sg = float(1 - ease(a)) * .0075 * s.H
        y = np.where(m.max(1) > 0)[0]; p = int(.05 * s.H); y0, y1 = max(y[0] - p, 0), min(y[-1] + p, s.H)
        out = np.zeros_like(m); q = m[y0:y1]
        out[y0:y1] = (gaussian_filter(q, sg) if sg > .3 else q) * r
        return out

def over(rgb, mask, col):
    for c in range(3): rgb[c] = rgb[c] * (1 - mask) + col[c] * mask

def lerp(v, x): return v[0] + (v[1] - v[0]) * x if isinstance(v, tuple) else v

def frame(F, T, grain, fr, spp):
    if edl.shot_at(fr)["world"] == "SEM_POLLEN": spp = min(spp, 3)     # by far the heaviest height field
    s = dict(edl.shot_at(fr)); k = fr - s["start"]; x = k / max(s["n"] - 1, 1); t = fr / edl.FPS
    if "pole" in s: s["rot"] = (s["pole"] + s.get("spin", .085) * s["start"] / edl.FPS, 0, 0)
    g = {}; punch = math.exp(-k / 1.1)
    w = s["world"]
    if w == "BLACK":
        F.rgb[:] = 0; F.depth[:] = 1.3; g["ca"] = .0007
    else:
        if s.get("ignite"): s["p"] = (.06 + 1.0 * E.smooth(-1, 10, k), -.45 + .55 * E.smooth(0, 11, k), 0, 0)
        if s.get("swell"): e = s["n"] - 1; s["p"] = (.55 + .75 * E.smooth(0, e, k), .25 - .25 * E.smooth(0, e, k), 0, 0)
        F.world(s, [t + (j + .5) / spp * .5 / edl.FPS for j in range(spp)])
        if w not in ("PLANET", "NEBULA", "GOLD"): F.dof(lerp(s.get("focus", .95), x), s.get("ap", .03))
        M = E.orient(s, t); fo = lerp(s.get("focus", .95), x)
        if w in ("NEBULA", "GOLD"):
            d = 0
            if "dissolve" in s:
                a, b = s["dissolve"]; d = max(0, (fr - a) / (b - a)) * 1.75
                F.rgb *= 1 - E.smooth(a, a + 14, fr)
            kind = int(w == "GOLD")
            F.particles(kind, t, M, 40e6 if kind == 0 else 30e6, fo, s.get("coc", .017), 6.6 if kind == 0 else 6.0,
                        seed=s["seed"], amp=.40 if kind == 0 else .34, freq=s.get("freq", 3.0), lift=.12 if kind == 0 else .16, dissolve=d, glint=2.0)
        F.particles(2, t, M, 1400, .95, .030, 1.1 if w != "PLANET" else .5, seed=77, glint=0)      # dust between lens and object
        g["ca"] = .0015 + .0045 * punch * (1 if s["n"] < 12 else .7)
        g["exposure"] = 1 + .10 * punch
        if w.startswith("SEM"): g.update(sat=.06, mono=1.0, grain=.040, exposure=.86 * g["exposure"])
        if w == "PLANET": g.update(sat=1.05, bloom=.24)
        if s.get("text"):
            g["exposure"] *= .50 if w not in ("NEBULA", "GOLD") else .62
            if w.startswith("SEM"): g["exposure"] *= .8
    # typography is light in the scene: it blooms, halates and picks up grain like everything else
    if 192 <= fr < edl.WORDS_OUT[1]:
        out = 1 - E.smooth(*edl.WORDS_OUT, fr); ex = 1 / g.get("exposure", 1); vis = 0
        ms = []
        for m, (_, st), (x0, x1) in zip(T.words, edl.WORDS, T.wx):
            a = (fr - st + 1) / 11
            if a > 0: ms.append(T.wipe(m, x0, x1, min(a, 1))); vis += min(a, 1) / 3
        F.rgb *= 1 - .50 * T.halo * vis * out
        m = np.clip(sum(ms), 0, 1) * out
        if out < 1: m = gaussian_filter(m, (1 - out) * .006 * F.H)
        over(F.rgb, m, IVORY * ex)
    if fr >= 192: g["halation"] = .022
    if edl.TITLE_IN <= fr < edl.TITLE_OUT[1]:
        a = (fr - edl.TITLE_IN + 1) / 18; out = 1 - E.smooth(*edl.TITLE_OUT, fr)
        m = T.wipe(T.title, *T.tx, min(a, 1)) * out; ex = 1 / g.get("exposure", 1)
        over(F.rgb, m, IVORY * ex); g["ca"] = .0012 + .004 * math.exp(-a * 3); g["bloom"] = .09
    if fr >= edl.LOCKUP_IN:
        q = fr - edl.LOCKUP_IN; a = float(ease((q + 1) / 15))
        b = T.burst.rotate((1 - a) * 38, Image.BICUBIC); bm = np.asarray(b, np.float32) / 255
        n = bm.shape[0]; yy, xx = np.mgrid[0:n, 0:n] - (n - 1) / 2
        r = np.hypot(xx, yy) / (T.h / 2); th = (np.arctan2(yy, xx) / math.tau + .75) % 1
        reach = 1.25 * ease((q + 1) / 12 - .10 * (1 + np.sin(5 * math.tau * th)))   # rays grow outward, slightly out of step
        bm = bm * np.clip((reach - r) / .10 + .5, 0, 1)
        X, Y = int(round(T.bc[0] - n / 2)), int(round(T.bc[1] - n / 2))
        glow = 1 + 1.3 * math.exp(-q / 4)
        for c in range(3): F.rgb[c, Y:Y+n, X:X+n] += bm * TERRACOTTA[c] * glow
        a2 = min(max((q - 4) / 14, 0), 1)
        if a2 > 0:
            wm = np.zeros((F.H, F.W), np.float32); wx, wy = T.wpos; h, wd = T.wordm.shape; wm[wy:wy+h, wx:wx+wd] = T.wordm
            over(F.rgb, T.wipe(wm, wx, wx + wd, a2), IVORY)
        g["fade"] = 1 - E.smooth(*edl.FADE, fr); g["bloom"] = .08; g["lift"] = .006
    return F.finish(g, grain, fr)

def work(a):
    frames, W, spp, out = a; H = W * 9 // 16
    F, T, G = E.Frame(W, H), Type(W, H), E.grain_plate(os.path.join(out, f"grain{H}.npy"), H)
    for fr in frames:
        p = os.path.join(out, f"{fr:04d}.raw")
        if os.path.exists(p): continue
        t0 = time.time(); o = frame(F, T, G, fr, spp)
        o.tofile(p + ".part"); os.replace(p + ".part", p)
        print(f"{fr} {edl.shot_at(fr)['world']} {time.time()-t0:.1f}s", flush=True)

if __name__ == "__main__":
    ap = argparse.ArgumentParser(); ap.add_argument("--width", type=int, default=3840); ap.add_argument("--spp", type=int, default=4)
    ap.add_argument("--frames", default="0-359"); ap.add_argument("--out", required=True); ap.add_argument("--jobs", type=int, default=4)
    a = ap.parse_args(); os.makedirs(a.out, exist_ok=True); fr = []
    for part in a.frames.split(","):
        x, *y = part.split("-"); fr += range(int(x), int(y[0] if y else x) + 1)
    H = a.width * 9 // 16; E.grain_plate(os.path.join(a.out, f"grain{H}.npy"), H)
    from multiprocessing import Process
    P = [Process(target=work, args=((fr[j::a.jobs], a.width, a.spp, a.out),)) for j in range(a.jobs)]
    [p.start() for p in P]; [p.join() for p in P]
    raise SystemExit(max(p.exitcode for p in P))
