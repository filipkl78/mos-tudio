"""Original score, synthesised from the same cut list as the picture. 120 BPM, 48 kHz stereo.
Every material has its own voice; the harmony sits on D minor until the title resolves it to D major."""
import sys
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt, fftconvolve
import edl

SR, DUR = 48000, edl.TOTAL / edl.FPS
N = int(SR * DUR)
R = np.random.default_rng(6)
hz = lambda m: 440 * 2 ** ((m - 69) / 12)
tt = lambda d: np.arange(int(d * SR)) / SR
sec = lambda fr: fr / edl.FPS

def filt(x, kind, fc, order=2): return sosfilt(butter(order, fc, kind, fs=SR, output="sos"), x, axis=0)
def sweep(x, kind, fc, order=2, bs=256):
    """Filter with a moving cutoff; fc is an array of the signal's length."""
    out = np.empty_like(x); z = None
    for a in range(0, len(x), bs):
        c = float(np.clip(fc[min(a, len(fc) - 1)], 25, SR * .45)); s = butter(order, c, kind, fs=SR, output="sos")
        if z is None: z = np.zeros((s.shape[0], 2) + x.shape[1:])
        out[a:a+bs], z = sosfilt(s, x[a:a+bs], axis=0, zi=z)
    return out
def pan(m, p): a = (np.clip(p, -1, 1) + 1) * np.pi / 4; return np.stack([m * np.cos(a), m * np.sin(a)], 1) * 1.2
def put(bus, x, t, g=1.0):
    a = int(round(t * SR)); b = min(a + len(x), len(bus))
    if a < 0: x = x[-a:]; a = 0
    if b > a: bus[a:b] += g * x[:b - a]
def ir(rt, lo, hi, pre=.012):
    t = tt(rt * 1.3); x = R.standard_normal((len(t), 2)) * np.exp(-6.9 * t / rt)[:, None]
    x = filt(filt(x, "low", hi), "high", lo); x *= np.minimum(t / .02, 1)[:, None]
    return np.vstack([np.zeros((int(pre * SR), 2)), x / np.sqrt((x ** 2).sum(0))])
def verb(x, h): return np.stack([fftconvolve(x[:, c], h[:, c])[:len(x)] for c in (0, 1)], 1)
def saw(f, t, ph=0, k=24):
    return sum(np.sin(2 * np.pi * f * n * t + ph * n) / n for n in range(1, k + 1) if f * n < 16000) * .6

HALL, PLATE = ir(4.2, 180, 5200, .02), ir(1.3, 300, 9000, .006)
BUS = {}
def bus(name):
    """Switch the current stem; each stem has its own dry signal and hall send."""
    global dry, wet
    dry, wet = BUS.setdefault(name, (np.zeros((N, 2)), np.zeros((N, 2))))
plate = np.zeros((N, 2)); bus("cuts")
T = np.arange(N) / SR

# ---------------------------------------------------------------- voices, one per material
def v_sem(f, tau):
    t = tt(.35); n = filt(R.standard_normal(len(t)), "high", 2400)
    c = n * np.exp(-t / .006) * .9 + np.sin(2*np.pi*1870*t) * np.exp(-t / .012) * .35 + np.sin(2*np.pi*3110*t) * np.exp(-t / .008) * .25
    gate = filt(R.standard_normal(len(t)), "band", [500, 1500]) * np.exp(-((t - .045) / .012) ** 2) * .5      # shutter closing
    return c + gate + np.sin(2*np.pi*(70 + 90*np.exp(-t/.015))*t) * np.exp(-t / .06) * .8
def v_cell(f, tau):
    t = tt(.5); o = np.zeros_like(t)
    for d, r, g in ((0, 1, 1), (.055, 1.5, .6), (.10, 1.2, .35)):
        u = np.maximum(t - d, 0); ph = 2*np.pi*(f*r*u + f*r*1.3*(u + .035*np.exp(-u/.035) - .035)); o += g * np.sin(ph) * np.exp(-u/tau*1.4) * np.minimum(u/.002, 1)
    return o * .75
def v_dust(f, tau):
    t = tt(.6); o = filt(R.standard_normal(len(t)), "high", 5000) * np.exp(-t / (tau * .7)) * .10
    for _ in range(26):
        u = np.maximum(t - R.random()**1.6 * tau * 2.2, 0); g = f * R.choice([4, 5, 6, 8, 10, 12]) * (1 + R.normal() * .004)
        o += np.sin(2*np.pi*g*u) * np.exp(-u / .03) * np.minimum(u / .001, 1) * R.uniform(.05, .16)
    return o
def v_glass(f, tau):
    t = tt(1.1); return sum(a*np.sin(2*np.pi*2*f*r*t + r) * np.exp(-t/(tau*1.8/r**.6)) for r, a in ((1, .5), (2.76, .34), (5.40, .22), (8.93, .12))) * np.minimum(t/.0008, 1)
def v_metal(f, tau):
    t = tt(.9); e = np.exp(-t / (tau * 1.3)); m = np.sin(2*np.pi*f*1.414*t) * 5.5 * e
    return (np.sin(2*np.pi*f*.5*t + m) * e * .55 + np.sin(2*np.pi*f*.5*2.003*t + .5*m) * e * .25) * np.minimum(t/.002, 1)
def v_bio(f, tau):
    t = tt(.8); g = f * .25 * (1 + .9 * np.exp(-t / .07)); ph = 2*np.pi*np.cumsum(g)/SR
    return np.sin(ph + 1.2*np.sin(ph*2)) * np.exp(-t/(tau*1.6)) * (.75 + .25*np.sin(2*np.pi*15*t)) * np.minimum(t/.006, 1) * .85
def v_math(f, tau):
    t = tt(.45); o = np.zeros_like(t)
    for k, r in enumerate((1, 1.5, 2, 3, 4)):
        u = t - k * .0208; w = np.where(u > 0, np.exp(-np.maximum(u, 0) / .026), 0); o += np.tanh(3*np.sin(2*np.pi*f*r*np.maximum(u, 0))) * w * .26
    return filt(o, "low", 7000)
def v_gold(f, tau):
    t = tt(1.2); return sum(a*np.sin(2*np.pi*f*r*t) * np.exp(-t/(tau*2.2/r**.5)) for r, a in ((1, .5), (2, .3), (3.01, .18), (4.2, .12), (6.8, .06))) * np.minimum(t/.004, 1) + v_dust(f, tau)[:len(t)].sum()*0
def v_planet(f, tau):
    t = tt(2.2); return np.tanh(1.8*np.sin(2*np.pi*(41.2*t + 2.2*(1-np.exp(-t/.05))))) * np.exp(-t/.55) * .50 * np.minimum(t/.004, 1) + np.sin(2*np.pi*f*4*t) * np.exp(-t/.5) * .10
VOICE = dict(SEM_LATTICE=v_sem, SEM_POLLEN=v_sem, SEM_EYE=v_sem, SEM_FOLDS=v_sem, CELLS=v_cell, BUBBLES=v_cell, NEBULA=v_dust, GOLD=v_gold,
             CRYSTAL=v_glass, BISMUTH=v_glass, METAL=v_metal, FERRO=v_metal, BIO_VEINS=v_bio, BIO_POLYPS=v_bio,
             PHYLLO=v_math, CONTOUR=v_math, APOLLO=v_math, PLANET=v_planet)
SCALE = [62, 65, 67, 69, 72, 74, 69, 77]          # D minor pentatonic, climbing
for i, s in enumerate(edl.SHOTS):
    if s["world"] == "BLACK": continue
    t0, soft = sec(s["start"]), s.get("text", False)
    x = VOICE[s["world"]](hz(SCALE[i % len(SCALE)] + (12 if s["n"] <= 3 else 0)), .05 + .012 * s["n"])
    g = (.30 if s["n"] > 3 else .25) * (.42 if soft else 1) * (.75 + .35 * min(t0 / 7, 1))
    p = pan(x, .55 * np.sin(i * 2.4)); put(dry, p, t0, g); put(plate, p, t0, g * .5); put(wet, p, t0, g * (.35 if not soft else .45))

# ---------------------------------------------------------------- drone and pad
bus("drone")
def curve(*pts): return np.interp(T, [p[0] for p in pts], [p[1] for p in pts])
dr = np.zeros((N, 2))
for m, g in ((26, .9), (38, .55), (45, .28), (50, .16)):
    for d, p in ((-.06, -.7), (.05, .7), (.0, 0)): dr += pan(saw(hz(m + d), T, R.random()*6) * g * .33, p)
dr = sweep(dr, "low", np.exp(curve((0, np.log(90)), (4, np.log(260)), (7.4, np.log(1500)), (7.5, np.log(120)), (8, np.log(240)), (11, np.log(420)), (13, np.log(160)), (15, np.log(80)))))
dr *= curve((0, 0), (.15, .5), (6, .85), (7.48, 1.05), (7.53, .10), (7.95, .15), (8.02, .6), (10.7, .5), (11.4, .22), (12.8, .18), (13, .12), (14.4, .06), (15, 0))[:, None]
put(dry, dr, 0, .22); put(wet, dr, 0, .05)

bus("pad")
def chord(notes, a, b, att, rel, g, cut):
    t = tt(b - a + rel); o = np.zeros((len(t), 2))
    for k, m in enumerate(notes):
        for d in (-.07, .06):
            vib = .05 * np.sin(2*np.pi*(.23 + .05*k)*t + k)
            o += pan(saw(hz(m), t + np.cumsum(np.full(len(t), 0.0)) + (d*.0578)*t + vib*.0004, k*1.3, 10), .8*np.sin(k*2.1 + d*20)) / len(notes)
    o = filt(o, "low", cut); e = np.minimum(t / att, 1) ** 1.5 * np.clip((b - a + rel - t) / rel, 0, 1) ** 1.5
    put(dry, o * e[:, None], a, g * .5); put(wet, o * e[:, None], a, g)
chord([50, 57, 60, 64], 0.0, 3.9, 1.6, .6, .30, 900)
chord([46, 53, 60, 62, 69], 4.0, 7.45, 1.2, .06, .42, 1700)
chord([50, 57, 64, 65], 8.0, 8.9, .25, .9, .34, 1100)
chord([48, 55, 62, 64], 9.0, 9.9, .25, .9, .36, 1300)
chord([46, 53, 62, 69], 10.0, 11.2, .25, 1.1, .38, 1500)
chord([38, 50, 57, 66, 73], 11.45, 12.7, .55, 1.0, .46, 1500)       # title: the third turns major
chord([38, 50, 57, 62, 66, 76], 13.0, 13.7, .10, 1.2, .30, 1300)

# ---------------------------------------------------------------- pulse: FM plucks on sixteenths with a dotted-eighth ping-pong
bus("pulse")
seq = [62, 69, 74, 65, 72, 69, 77, 74, 62, 67, 74, 69, 76, 72, 81, 74]; pulse = np.zeros((N, 2))
for k in range(60):
    t0 = k * .125; bar = k // 16
    if bar == 0 and k % 2 or (bar == 1 and k % 4 == 3): continue
    t = tt(.3); f = hz(seq[(k * (1 if bar < 2 else 3)) % 16] - (12 if bar < 2 else 0)); br = 1 + 3.2 * t0 / 7.5
    x = np.sin(2*np.pi*f*t + br*np.exp(-t/.03)*np.sin(2*np.pi*f*2.0*t)) * np.exp(-t/(.05 + .03*(k % 4 == 0))) * np.minimum(t/.001, 1)
    put(pulse, pan(x, .4 if k % 2 else -.4), t0, (.10 + .10 * t0 / 7.5) * (1.25 if k % 4 == 0 else .8))
for k, (w, t0, n) in enumerate(((0, 8.25, 57), (0, 8.75, 64), (0, 9.25, 60), (0, 9.75, 67), (0, 10.25, 62), (0, 10.625, 69), (0, 10.875, 74))):
    t = tt(.4); f = hz(n); put(pulse, pan(np.sin(2*np.pi*f*t + .8*np.exp(-t/.04)*np.sin(4*np.pi*f*t)) * np.exp(-t/.09) * np.minimum(t/.002, 1), .5*(-1)**k), t0, .075)
echo = pulse.copy()
for k in range(1, 6):
    d = int(.375 * SR * k); e = np.zeros_like(pulse); e[d:] = pulse[:-d][:, ::-1] if k % 2 else pulse[:-d]; echo += filt(e, "low", 5200 / k ** .5) * .46 ** k
echo[int(7.5*SR):int(8*SR)] *= .45
put(dry, echo, 0, .85); put(wet, echo, 0, .35)

# ---------------------------------------------------------------- body: low thumps and hat-like grit
bus("body")
def thump(g, f0=50, d=.15):
    t = tt(.7); return .62 * np.tanh(2.0 * np.sin(2*np.pi*(f0*t + 2.1*(1-np.exp(-t/.022))))) * np.exp(-t/d) * np.minimum(t/.0015, 1) * g
hits = [(0, .5), (1, .55), (1.5, .4)] + [(b * .5, .62 + .02 * b) for b in range(4, 12)] + [(6 + k * .25, .72) for k in range(4)] + [(7 + k * .125, .55 + .06 * k) for k in range(4)]
duck = np.ones(N)
for t0, g in hits:
    put(dry, pan(thump(g), 0), t0, .62); a = int(t0 * SR); L = min(int(.22 * SR), N - a); duck[a:a+L] = np.minimum(duck[a:a+L], .55 + .45 * np.linspace(0, 1, L) ** .6)
for k in range(16, 60):
    if R.random() < .25 + .6 * (k / 60): t = tt(.06); put(dry, pan(filt(R.standard_normal(len(t)), "high", 7000) * np.exp(-t / .009), R.uniform(-.8, .8)), k * .125 + (.0625 if R.random() < .3 else 0), .05 + .05 * k / 60)

# ---------------------------------------------------------------- granular cloud, riser, silence, impact
bus("cloud")
src = np.zeros(SR * 2); u = tt(2)
for m in (62, 69, 74, 76, 81, 84, 86): src += np.sin(2*np.pi*hz(m)*u + 1.4*np.sin(2*np.pi*hz(m)*3*u + R.random()*6)) / 7
cloud = np.zeros((N, 2)); t0 = 0.4
def grain(t0, g, lo=.02, hi=.09, sp=(.5, 1, 1, 2, 2, 4)):
    L = int(R.uniform(lo, hi) * SR); r = R.choice(sp); a = R.integers(0, len(src) - int(L * r) - 2)
    x = np.interp(np.arange(L) * r + a, np.arange(len(src)), src) * np.hanning(L); put(cloud, pan(x, R.uniform(-1, 1)), t0, g * R.uniform(.4, 1))
while t0 < 7.45: grain(t0, .05 + .14 * (t0 / 7.5) ** 2); t0 += R.exponential(1 / (6 + 120 * (t0 / 7.5) ** 2.2))
t0 = 10.55
while t0 < 12.6:                                                     # the sphere comes apart
    q = (t0 - 10.55) / 2.05; grain(t0, .17 * (1 - q) ** 1.4 * min(1, (t0 - 10.5) / .25), .015, .06, (2, 4, 4, 6)); t0 += R.exponential(1 / (10 + 190 * np.exp(-((q - .22) / .28) ** 2)))
put(dry, cloud, 0, .7); put(wet, cloud, 0, .6)
bus("riser")
nz = R.standard_normal((N, 2)); ri = curve((0, 0), (4.0, 0), (7.46, 1), (7.5, 0), (15, 0)) ** 2.4
put(dry, sweep(nz, "band", None, bs=256) if False else filt(sweep(nz, "low", np.exp(curve((0, 5.5), (4, 5.7), (7.5, 9.2), (15, 9.2)))), "high", 260) * ri[:, None], 0, .13)
rp = 2*np.pi*np.cumsum(np.exp(curve((0, np.log(110)), (5, np.log(110)), (7.5, np.log(880)), (15, np.log(880)))))/SR
put(dry, pan(np.sin(rp + .7*np.sin(rp*2)) * ri, 0), 0, .055); put(wet, pan(np.sin(rp*1.004) * ri, 0), 0, .06)
ds = filt(filt(R.standard_normal((N, 2)), "high", 3500), "low", 11000) * (curve((0, 0), (10.6, 0), (11.05, 1), (12.6, 0), (15, 0)) ** 1.7)[:, None]
put(dry, ds, 0, .030); put(wet, ds, 0, .05)

bus("impact")
def boom(g): t = tt(3.0); return pan((.55*np.sin(2*np.pi*(36.7*t + 1.8*(1-np.exp(-t/.04)))) + .60*np.sin(2*np.pi*(73.4*t + 2.4*(1-np.exp(-t/.03)))) + .16*np.sin(2*np.pi*146.8*t)) * np.exp(-t/.7) * np.minimum(t/.003, 1) + filt(R.standard_normal(len(t)), "low", 260) * np.exp(-t/.25) * .7, 0) * g
im = boom(1); put(dry, im, 8.0, .50); put(wet, im, 8.0, .20)
tail = verb(np.vstack([boom(1), np.zeros((SR, 2))]), PLATE)[:int(.5*SR)][::-1] * (np.linspace(0, 1, int(.5*SR)) ** 2.5)[:, None]
air = filt(R.standard_normal((int(.5*SR), 2)), "band", [700, 5000]) * (np.linspace(0, 1, int(.5*SR)) ** 4)[:, None]
put(dry, tail, 7.5, .5); put(dry, air, 7.5, .10)                     # breath drawn in before the words
put(dry, boom(1), 11.55, .30)

# ---------------------------------------------------------------- felt keys for the words, and the closing signature
bus("keys")
def felt(m, g=1, d=1.1, br=.5):
    t = tt(3.0); f = hz(m); o = sum(np.sin(2*np.pi*f*n*np.sqrt(1 + 2e-4*n*n)*t) * np.exp(-t*(1/d + .9*n)) / n**(2.1 - br) for n in range(1, 9))
    return o * np.minimum(t/.004, 1) + filt(R.standard_normal(len(t)), "low", 900) * np.exp(-t/.012) * .05
for t0, ns in ((8.0, (57, 64, 69)), (9.0, (60, 67, 72)), (10.0, (62, 69, 76))):
    for k, m in enumerate(ns): x = pan(felt(m), -.3 + .3*k); put(dry, x, t0 + .012*k, .17); put(wet, x, t0 + .012*k, .20)
for k, m in enumerate((50, 57, 66, 73, 78)): x = pan(felt(m, d=1.6), -.4 + .2*k); put(dry, x, 11.625 + .03*k, .10); put(wet, x, 11.625 + .03*k, .20)
bus("sign")
def mallet(m, d=.9): t = tt(2.2); f = hz(m); return (np.sin(2*np.pi*f*t)*np.exp(-t/d) + .30*np.sin(2*np.pi*f*3.0*t)*np.exp(-t/(d*.22)) + .14*np.sin(2*np.pi*f*6.2*t)*np.exp(-t/(d*.08)) + .22*np.sin(2*np.pi*f*2.001*t)*np.exp(-t/(d*.6))) * np.minimum(t/.0015, 1)
for t0, m, g, p in ((13.0, 74, .8, -.25), (13.0, 62, .6, 0), (13.0, 50, .55, 0), (13.25, 81, .85, .25), (13.5, 78, 1.0, 0), (13.5, 66, .45, 0), (13.5, 86, .22, .4)):
    x = pan(mallet(m), p); put(dry, x, t0, .19*g); put(wet, x, t0, .22*g)
put(dry, pan(thump(1, 36.7, .5), 0), 13.0, .42)

# ---------------------------------------------------------------- mix and master
from scipy.ndimage import maximum_filter1d, uniform_filter1d
#          fader  hall send (dB); every stem is first normalised to its own active level
MIX = dict(cuts=(-15, -22), drone=(-25, -36), pad=(-25, -25), pulse=(-18, -27), body=(-12.5, -60), cloud=(-25, -27),
           riser=(-24, -31), impact=(-15.5, -27), keys=(-20, -23), sign=(-19, -23))
def level(x):
    e = np.sqrt(np.maximum(uniform_filter1d((x ** 2).mean(1), SR // 10), 0)); e = e[e > e.max() * .1]; return np.sqrt((e ** 2).mean()) if len(e) else 1
gate = np.ones(N); a = int(7.5 * SR); gate[a:a + int(.5 * SR)] = np.linspace(1, .30, int(.5 * SR))
stems = {}
for k, (d, w) in BUS.items():
    n = level(d) if np.abs(d).max() > 0 else level(w)
    pump = 1 if k in ("body", "impact", "keys", "sign") else duck[:, None]
    x = d / n * 10 ** (MIX[k][0] / 20) * pump
    if np.abs(w).max() > 0:
        v = filt(verb(w, HALL), "high", 200); x = x + v / level(v) * 10 ** (MIX[k][1] / 20) * (gate * duck ** .5)[:, None]
    stems[k] = x
v = verb(plate, PLATE); stems["cuts"] = stems["cuts"] + v / level(v) * 10 ** (-25 / 20)
if "-v" in sys.argv:
    secs = ((0, 2), (2, 4), (4, 6), (6, 7.5), (7.5, 8), (8, 10.6), (10.6, 11.5), (11.5, 13), (13, 14.2), (14.2, 15))
    print("RMS dB  " + "".join(f"{a:>5g}-{b:<4g}" for a, b in secs))
    for k, x in list(stems.items()) + [("MIX", sum(stems.values()))]:
        print(f"{k:8s}" + "".join(f"{20*np.log10(np.sqrt((x[int(a*SR):int(b*SR)]**2).mean())+1e-6):8.1f}  " for a, b in secs))
mix = filt(sum(stems.values()), "high", 26)
mix = mix + .55 * filt(mix, "high", 3000, 1) + .35 * filt(mix, "high", 9000, 1)          # air
mid, side = mix.mean(1), (mix[:, 0] - mix[:, 1]) / 2; side = filt(side, "high", 130)      # mono low end
side *= 1.3; mix = np.stack([mid + side, mid - side], 1)
mix = np.tanh(mix * .8) / .8 * 10 ** (float(next((a[2:] for a in sys.argv if a.startswith("g=")), -5.8)) / 20)
mix *= np.clip((DUR - T) / .75, 0, 1)[:, None] ** 1.3 * np.minimum(T / .004, 1)[:, None]
from scipy.signal import resample_poly
pk = np.abs(resample_poly(mix, 4, 1, axis=0)).max(1)[:4 * N].reshape(N, 4).max(1)   # true-peak detector
ceil = 10 ** (-1.6 / 20)
gr = np.minimum(1, ceil / np.maximum(maximum_filter1d(pk, 481), 1e-9)); gr = np.minimum(uniform_filter1d(gr, 481), 1); mix = np.clip(mix * gr[:, None], -ceil, ceil)
wavfile.write(sys.argv[1], SR, (mix * 8388607).astype(np.int32) * 256)
print("peak %.2f dBFS, deepest limiting %.1f dB" % (20*np.log10(np.abs(mix).max()), 20*np.log10(gr.min())))
