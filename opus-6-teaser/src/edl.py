"""Edit decision list. 24 fps, 120 BPM: a beat is 12 frames, a sixteenth is 3."""
import os
FPS, TOTAL = 24, 360
def S(world, n, p=(0, 0, 0, 0), **k): return dict(world=world, n=n, p=p, **k)

SHOTS = [
    # bar 1 - establish the object
    S("PLANET", 12, (1.0, 0.10, 0, 0), ignite=True),
    S("SEM_LATTICE", 12, (1100, 0, 0, 0), seed=4, focus=(0.92, 1.0), ap=.034),
    S("CELLS", 12, (900, 0, 0, 0), seed=1, focus=(0.98, 0.90), ap=.030),
    S("METAL", 6, (1.25, .10, 0, 0), seed=1, ap=.026),
    S("SEM_POLLEN", 6, (700, 0, 0, 0), seed=1, ap=.030, focus=0.92),
    # bar 2
    S("NEBULA", 12, seed=5, focus=(0.98, 0.93)),
    S("CRYSTAL", 6, (1500, 0, 0, 0), seed=1, ap=.032, focus=0.95),
    S("PHYLLO", 6, (16000, 0, 0, 0), pole=0.66, ap=.022, focus=0.93, spin=0.05),
    S("BIO_POLYPS", 12, (1300, 0, 0, 0), seed=1, focus=(0.86, 0.96), ap=.036),
    S("SEM_FOLDS", 6, (8, .022, 0, 0), seed=1, ap=.030),
    S("GOLD", 6, seed=6, focus=0.96),
    # bar 3 - eighth-note cuts
    S("BUBBLES", 6, (420, 0, 0, 0), seed=1, ap=.032, focus=0.92),
    S("FERRO", 6, (1900, 0, 0, 0), seed=1, ap=.034, focus=0.95),
    S("APOLLO", 6, (0.05, .0, .4, 0), ap=.016, focus=0.92, tw=1.0),
    S("NEBULA", 6, seed=11, rot=(1.3, .6, .9), freq=5.0, focus=0.92),
    S("BISMUTH", 6, (900, 0, 0, 0), seed=1, ap=.030, focus=0.94),
    S("SEM_EYE", 6, (24000, 0, 0, 0), rot=(1.2, .3, .2), ap=.034, focus=0.92),
    S("BIO_VEINS", 6, (7, 0, 0, 0), seed=1, ap=.022, focus=0.93),
    S("PLANET", 3, (1.0, -0.30, 0, 0)),
    S("GOLD", 3, seed=16, rot=(2.0, .2, .4), freq=4.5, focus=0.92),
    # bar 4 - sixteenths, then triplets, then a held breath
    S("SEM_LATTICE", 3, (3600, 0, 0, 0), seed=9, ap=.030, focus=0.93),
    S("CELLS", 3, (2600, 0, 0, 0), seed=5, ap=.026, focus=0.93),
    S("CRYSTAL", 3, (4200, 0, 0, 0), seed=7, ap=.030, focus=0.93),
    S("CONTOUR", 3, (44, 0, 0, 0), seed=1, ap=.016, focus=0.92),
    S("METAL", 3, (2.1, .065, 1, 0), seed=8, ap=.026, focus=0.93),
    S("NEBULA", 3, seed=21, rot=(2.2, 1.0, .1), focus=0.93),
    S("BIO_POLYPS", 3, (3400, 0, 0, 0), seed=6, ap=.030, focus=0.93),
    S("GOLD", 3, seed=26, rot=(.9, 2.0, .3), focus=0.93),
    S("SEM_FOLDS", 2, (13, .014, 0, 0), seed=5, ap=.028, focus=0.93),
    S("BUBBLES", 2, (1300, 0, 0, 0), seed=3, ap=.030, focus=0.93),
    S("BISMUTH", 2, (2600, 0, 0, 0), seed=4, ap=.028, focus=0.93),
    S("PHYLLO", 2, (30000, 0, 0, 0), pole=0.60, ap=.018, focus=0.93, spin=0.05),
    S("FERRO", 2, (5200, 0, 0, 0), seed=6, ap=.030, focus=0.93),
    S("BIO_VEINS", 2, (12, 0, 0, 0), seed=7, ap=.022, focus=0.93),
    S("PLANET", 12, (1.0, 0.0, 0, 0), swell=True),
    # 8-11 s - typography; surfaces fall back into soft focus
    S("CELLS", 12, (620, 0, 0, 0), seed=9, text=True, ap=.040, focus=1.12),
    S("SEM_POLLEN", 12, (1300, 0, 0, 0), seed=6, text=True, ap=.040, focus=1.12),
    S("CRYSTAL", 12, (1000, 0, 0, 0), seed=12, text=True, ap=.040, focus=1.12),
    S("BIO_POLYPS", 12, (900, 0, 0, 0), seed=11, text=True, ap=.044, focus=1.12),
    S("GOLD", 12, seed=36, rot=(1.7, .5, .8), text=True, focus=1.06, coc=.030),
    S("NEBULA", 60, seed=5, rot=(.4, .3, .2), text=True, focus=1.0, coc=.022, dissolve=(256, 298)),
    # 13-15 s - lockup on black
    S("BLACK", 48),
]
WORDS = [("There is", 192), ("more", 216), ("to discover.", 240)]
WORDS_OUT = (260, 273)
TITLE, TITLE_IN, TITLE_OUT = "Claude Opus 6.0", 279, (305, 312)
LOCKUP_IN, FADE = 312, (344, 358)

if os.environ.get("TEASER_CUT") == "launch":
    # Alternative cut for an external soundtrack: (shot index above, start frame). Every start sits on a measured
    # hit of the music, which is delayed by AUDIO_OFFSET so that its last big hit lands on the lockup at 13.0 s.
    AUDIO_OFFSET = 0.066
    RECUT = [(0, 0), (1, 20), (2, 36), (3, 51), (4, 58), (5, 64), (6, 77), (7, 83), (8, 89), (9, 96), (10, 105), (11, 114),
             (12, 126), (13, 132), (14, 138), (15, 144), (16, 148), (17, 152), (34, 156),            # a dark breath, then the low end enters
             (25, 162), (20, 166), (21, 170), (22, 172), (24, 174), (26, 177), (19, 180), (23, 183), (30, 186), (29, 188), (32, 190),
             (35, 192), (36, 208), (37, 219), (38, 229), (39, 239), (40, 249), (41, 312)]
    SHOTS = [dict(SHOTS[i], n=(RECUT[k + 1][1] if k + 1 < len(RECUT) else TOTAL) - st) for k, (i, st) in enumerate(RECUT)]
    SHOTS[-2]["dissolve"] = (252, 294)                                                               # the music falls away at 10.4 s
    WORDS = [("There is", 192), ("more", 219), ("to discover.", 239)]
    WORDS_OUT, TITLE_IN = (261, 274), 277

f = 0
for s in SHOTS: s["start"] = f; f += s["n"]
assert f == TOTAL, f

def shot_at(fr):
    for s in SHOTS:
        if s["start"] <= fr < s["start"] + s["n"]: return s
