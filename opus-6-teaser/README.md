# Claude Opus 6.0: concept teaser

A 15-second film, 3840 × 2160, 24 fps. **Unofficial concept work, not an Anthropic release.** "Claude" and the starburst are Anthropic's marks.

Everything is procedural: no stock footage, no generated clips, no samples. Every shot is one unit sphere seen by one locked camera, so the horizon matches at each cut by construction.

| Time | Frames | What happens |
| --- | --- | --- |
| 0–8 s | 0–191 | 35 shots. Cuts tighten from a beat to an eighth, a sixteenth, then a triplet, and stop on a held breath at 7.5 s |
| 8–11 s | 192–263 | "There is" (8 s), "more" (9 s), "to discover." (10 s) |
| 11–13 s | 264–311 | The particles come apart; "Claude Opus 6.0" |
| 13–15 s | 312–359 | Starburst lockup, fade to black |

The grid is 120 BPM: one beat is 12 frames. `src/edl.py` holds the cut list, and both picture and score read it, so changing a cut moves the sound with it.

## Two cuts

- Default: the 120 BPM grid above, scored by `src/score.py`.
- `TEASER_CUT=launch`: the same shots re-timed to the hits of an external soundtrack. The track isn't in this repository; delay it by `AUDIO_OFFSET` (0.066 s) and pass it to `encode.sh` in place of `score.wav`.

## Files

- `src/worlds.ispc`: the sphere, its height fields and materials
- `src/particles.ispc`, `src/splat.cpp`: violet plasma, gold dust, the dissolve
- `src/post.ispc`: depth of field, bloom, chromatic aberration, halation, print curve, grain
- `src/render.py`: per-frame pipeline, typography, lockup
- `src/score.py`: the score and sound design
- `assets/`: Newsreader (OFL) and the logo paths

## Rebuild

Needs [ISPC](https://github.com/ispc/ispc/releases) 1.25+, g++, ffmpeg, and Python with numpy, scipy, pillow and fonttools.

```sh
ISPC=/path/to/ispc src/build.sh
python3 src/render.py --width 1280 --spp 1 --out /tmp/preview      # quick look
python3 src/render.py --width 3840 --spp 4 --out /tmp/frames       # full quality, about 18 GB of raw frames
python3 src/score.py /tmp/score.wav
src/encode.sh /tmp/frames /tmp/score.wav out
```
