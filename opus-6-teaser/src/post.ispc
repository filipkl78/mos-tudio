// Lens and film: depth of field, bloom pyramid, chromatic aberration, halation, print curve, grain.
#include "common.isph"

export void down2(uniform const float src[], uniform int W, uniform int H, uniform float dst[]) {
  uniform const int w = W / 2; uniform const int h = H / 2;               // 4x4 binomial
  foreach (y = 0 ... h, x = 0 ... w) {
    float s = 0;
    for (uniform int j = -1; j <= 2; j++) {
      int yy = clamp(2 * y + j, 0, H - 1);
      uniform float wj = (j == 0 || j == 1) ? 0.375f : 0.125f;
      for (uniform int i = -1; i <= 2; i++) {
        uniform float wi = (i == 0 || i == 1) ? 0.375f : 0.125f;
        #pragma ignore warning(perf)
        s += wi * wj * src[yy * W + clamp(2 * x + i, 0, W - 1)];
      }
    }
    dst[y * w + x] = s;
  }
}
static inline float bil(uniform const float * uniform s, uniform int W, uniform int H, float x, float y) {
  x = clamp(x - 0.5f, 0.0f, (float)(W - 1)); y = clamp(y - 0.5f, 0.0f, (float)(H - 1));
  int x0 = (int)x; int y0 = (int)y;
  float fx = x - x0; float fy = y - y0;
  int x1 = min(x0 + 1, W - 1); int y1 = min(y0 + 1, H - 1);
  #pragma ignore warning(perf)
  return mix(mix(s[y0 * W + x0], s[y0 * W + x1], fx), mix(s[y1 * W + x0], s[y1 * W + x1], fx), fy);
}
export void up_add(uniform const float src[], uniform int w, uniform int h, uniform float dst[], uniform int W, uniform int H,
                   uniform float a, uniform float b) {  // dst = a*dst + b*tent(src)
  uniform const float sx = (uniform float)w / W; uniform const float sy = (uniform float)h / H;
  foreach (y = 0 ... H, x = 0 ... W) {
    float u = (x + 0.5f) * sx; float v = (y + 0.5f) * sy;
    float s = 0.25f * (bil(src, w, h, u - 0.5f, v - 0.5f) + bil(src, w, h, u + 0.5f, v - 0.5f)
                     + bil(src, w, h, u - 0.5f, v + 0.5f) + bil(src, w, h, u + 0.5f, v + 0.5f));
    dst[y * W + x] = a * dst[y * W + x] + b * s;
  }
}
// mips: 4 levels (full, /2, /4, /8) of planar RGB; coc in full-res pixels
export void dof(uniform const float * uniform const uniform mips[], uniform const float depth[], uniform int W, uniform int H,
                uniform float focus, uniform float aperture, uniform float out[]) {
  uniform const int N = W * H;
  foreach (y = 0 ... H, x = 0 ... W) {
    int k = y * W + x;
    float c0 = aperture * H * abs(1 / depth[k] - 1 / focus);
    vec3 s = 0; float ws = 0;
    if (c0 < 0.6f) { s = V(mips[0][k], mips[0][k + N], mips[0][k + 2 * N]); ws = 1; }
    else {
      uniform const int T = 80;
      float R = c0 * 1.08f + 0.4f;
      float lod = clamp(log(R * 0.200f) * 1.442695f + 0.6f, 0.0f, 3.0f);
      int L = (int)lod;
      float rot0 = h01((uint32)k * 7 + 3) * TAU;
      float sn, cs; sincos(rot0, &sn, &cs);
      for (uniform int i = 0; i < T; i++) {
        uniform float r = sqrt((i + 0.5f) / T); uniform float th = i * 2.39996323f;
        uniform float ux = r * cos(th); uniform float uy = r * sin(th);
        float dx = R * (ux * cs - uy * sn); float dy = R * (ux * sn + uy * cs);
        int xx = clamp((int)(x + dx + 0.5f), 0, W - 1); int yy = clamp((int)(y + dy + 0.5f), 0, H - 1);
        #pragma ignore warning(perf)
        float cs1 = aperture * H * abs(1 / depth[yy * W + xx] - 1 / focus);
        float d = r * R;
        float w = sat(cs1 - d + 1.0f) / (cs1 * cs1 + 1) * (0.9f + 0.35f * r * r);
        #pragma ignore warning(perf)
        foreach_unique (l in L) {
          uniform int w1 = W >> l; uniform int h1 = H >> l; uniform int n1 = w1 * h1;
          int kk = min(yy >> l, h1 - 1) * w1 + min(xx >> l, w1 - 1);
          uniform const float * uniform m = mips[l];
          s.x += w * m[kk]; s.y += w * m[kk + n1]; s.z += w * m[kk + 2 * n1];
        }
        ws += w;
      }
    }
    float iw = 1 / max(ws, 1e-9f);
    if (ws <= 1e-9f) { s = V(mips[0][k], mips[0][k + N], mips[0][k + 2 * N]); iw = 1; }
    out[k] = s.x * iw; out[k + N] = s.y * iw; out[k + 2 * N] = s.z * iw;
  }
}
static inline float rrt(float v) { return (v * (v + 0.0245786f) - 0.000090537f) / (v * (0.983729f * v + 0.4329510f) + 0.238081f); }
static inline vec3 film_print(vec3 c) {
  vec3 a = V(0.59719f*c.x + 0.35458f*c.y + 0.04823f*c.z, 0.07600f*c.x + 0.90834f*c.y + 0.01566f*c.z, 0.02840f*c.x + 0.13383f*c.y + 0.83777f*c.z);
  a = V(rrt(a.x), rrt(a.y), rrt(a.z));
  return V(1.60475f*a.x - 0.53108f*a.y - 0.07367f*a.z, -0.10208f*a.x + 1.10813f*a.y - 0.00605f*a.z, -0.00327f*a.x - 0.07276f*a.y + 1.07602f*a.z);
}
static inline float oetf(float x) { x = sat(x); return select(x < 0.0031308f, 12.92f * x, 1.055f * xpow(x, 1 / 2.4f) - 0.055f); }

struct Grade {
  int W, H;
  float exposure, bloom, halation, ca, vignette, grain, fade, lift, sat, mono, pad;
  int gw, gh, gox, goy, flipx, flipy;
};
export void finish(uniform const Grade &P, uniform const float img[], uniform const float bloomI[], uniform const float haloI[],
                   uniform int hw, uniform int hh, uniform const float grain[], uniform unsigned int16 out[]) {
  uniform const int N = P.W * P.H; uniform const int hn = hw * hh; uniform const int gn = P.gw * P.gh;
  uniform const float iH = 1.0f / P.H;
  foreach (y = 0 ... P.H, x = 0 ... P.W) {
    float cx = x + 0.5f - 0.5f * P.W; float cy = y + 0.5f - 0.5f * P.H;
    float r2 = (cx * cx + cy * cy) * iH * iH;
    vec3 c = 0;
    // lateral chromatic aberration, integrated over a few wavelengths per channel
    for (uniform int i = 0; i < 4; i++) {
      uniform float o = (i - 1.5f) * 0.38f;
      float kr = 1 + P.ca * (1.0f + o) * (0.10f + r2); float kg = 1 + P.ca * o * (0.10f + r2); float kb = 1 + P.ca * (-1.0f + o) * (0.10f + r2);
      c.x += 0.25f * bil(img, P.W, P.H, cx * kr + 0.5f * P.W, cy * kr + 0.5f * P.H);
      c.y += 0.25f * bil(img + N, P.W, P.H, cx * kg + 0.5f * P.W, cy * kg + 0.5f * P.H);
      c.z += 0.25f * bil(img + 2 * N, P.W, P.H, cx * kb + 0.5f * P.W, cy * kb + 0.5f * P.H);
    }
    float u = (x + 0.5f) * hw / P.W; float v = (y + 0.5f) * hh / P.H;
    vec3 b = V(bil(bloomI, hw, hh, u, v), bil(bloomI + hn, hw, hh, u, v), bil(bloomI + 2 * hn, hw, hh, u, v));
    float ha = bil(haloI, hw, hh, u, v);
    c = mix3(c, b, P.bloom) + V(1.0f, 0.26f, 0.06f) * (P.halation * ha);
    float vg = 1 / sq(1 + P.vignette * r2);
    c = c * (P.exposure * vg);
    float l = dot(c, V(0.2126f, 0.7152f, 0.0722f));
    c = V(l, l, l) + (c - V(l, l, l)) * P.sat;
    c = V(max(c.x, 0.0f), max(c.y, 0.0f), max(c.z, 0.0f));
    c = film_print(c * 1.15f);
    float L = sat(dot(c, V(0.2126f, 0.7152f, 0.0722f)));
    vec3 e = V(oetf(c.x), oetf(c.y), oetf(c.z));
    e = e * (1 - P.lift) + V(0.92f, 0.96f, 1.10f) * P.lift;
    // grain lives in the emulsion: strongest in the lower mids, still present in the blacks
    int gx = (P.flipx ? P.gw - 1 - (x + P.gox) % P.gw : (x + P.gox) % P.gw);
    int gy = (P.flipy ? P.gh - 1 - (y + P.goy) % P.gh : (y + P.goy) % P.gh);
    int gk = gy * P.gw + gx;
    float le = oetf(L);
    float amp = P.grain * (0.22f + 2.6f * le * xexp(-2.4f * le));
    #pragma ignore warning(perf)
    vec3 g = V(grain[gk], grain[gk + gn], grain[gk + 2 * gn]);
    float gm = (g.x + g.y + g.z) * 0.42f;                // silver-halide: black-and-white stock has one grain layer
    g = mix3(g, V(gm, gm, gm), P.mono);
    e = (e + g * amp) * P.fade;
    #pragma ignore warning(perf)
    {
      out[3 * (y * P.W + x) + 0] = (unsigned int16)(int)(sat(e.x) * 65535.0f);
      out[3 * (y * P.W + x) + 1] = (unsigned int16)(int)(sat(e.y) * 65535.0f);
      out[3 * (y * P.W + x) + 2] = (unsigned int16)(int)(sat(e.z) * 65535.0f);
    }
  }
}
