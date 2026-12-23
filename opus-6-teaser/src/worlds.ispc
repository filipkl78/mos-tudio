// Every shot is the same unit sphere seen by the same locked camera.
// A "world" is a height field plus a material on that sphere.
#include "common.isph"

enum World { PLANET, SEM_LATTICE, SEM_POLLEN, SEM_EYE, SEM_FOLDS, CELLS, BUBBLES, NEBULA,
             CRYSTAL, BISMUTH, METAL, FERRO, BIO_VEINS, BIO_POLYPS, PHYLLO, CONTOUR, APOLLO, GOLD };

struct Params {
  int W, H;
  float focal, D, theta;      // focal length in frame heights, camera distance, upward pitch
  float jx, jy;               // sub-pixel offset
  float time;
  int world;
  unsigned int32 seed;
  float M[9];                 // world -> object rotation
  float a, b, c, d;           // per-shot controls
};

static inline vec3 rot(uniform const float M[9], vec3 v) {
  return V(M[0]*v.x + M[1]*v.y + M[2]*v.z, M[3]*v.x + M[4]*v.y + M[5]*v.z, M[6]*v.x + M[7]*v.y + M[8]*v.z);
}

// ---------------------------------------------------------------- height fields
struct Prism { float h; int id; float level; };

static Prism prisms(vec3 q, uniform float n, uniform float jit, uniform uint32 seed, uniform bool bismuth) {
  FibBasis b = fib_basis(q, n);
  uniform float inv = 1.0f / fib_spacing(n);
  Prism r; r.h = 0; r.id = -1; r.level = 0;
  for (uniform int a = -1; a <= 2; a++) for (uniform int c = -1; c <= 2; c++) {
    int i = b.f0 * (int)(b.c0 + a) + b.f1 * (int)(b.c1 + c);
    bool ok = i >= 0 && i < (int)n;
    vec3 s = fib_site(i, n, jit, seed);
    vec3 o = (q - s) * inv;
    uint32 h0 = hmix((uint32)i * 31u + seed * 977u); uint32 h1 = hmix(h0 + 5); uint32 h2 = hmix(h0 + 9);
    vec3 rnd = V(u01(h0) - 0.5f, u01(h1) - 0.5f, u01(h2) - 0.5f);
    vec3 t1 = norm(cross(s, rnd)); vec3 t2 = cross(s, t1);
    float x = dot(o, t1); float y = dot(o, t2);
    float ra = u01(hmix(h0 + 13)); float rb = u01(hmix(h0 + 17)); float rc = u01(hmix(h0 + 21));
    float h, lv = 0;
    if (bismuth) {
      float w = 0.50f + 0.45f * ra; float m = max(abs(x), abs(y)) / w;
      float K = 9;
      float st = floor((1 - m) * K);                 // hopper: terraces step down to the centre
      lv = st;
      h = select(m < 1, (0.45f + 0.55f * rb) * (1 - 0.10f * st) , 0.0f);
    } else {
      x *= 1 + 0.6f * (rc - 0.3f);
      float hex = max(abs(x), max(abs(0.5f*x + 0.866f*y), abs(0.5f*x - 0.866f*y)));
      float top = 0.35f + 0.65f * ra * ra + (rb - 0.5f) * 1.5f * x + (rc - 0.5f) * 1.5f * y;
      h = min(top, 2.3f * (0.62f + 0.35f * rb - hex));
      lv = select(top < 2.3f * (0.62f + 0.35f * rb - hex), 1.0f, 0.0f);
    }
    h = select(ok, h, 0.0f);
    bool g = h > r.h;
    r.id = select(g, i, r.id); r.level = select(g, lv, r.level); r.h = max(r.h, h);
  }
  return r;
}

static inline float metal_h(vec3 q, uniform float t, uniform float sc, uniform uint32 seed) {
  vec3 w = noise3(q * (1.7f * sc) + V(0, t * 0.75f, t * 0.50f), seed);
  vec3 w2 = noise3(q * (2.6f * sc) + w * 1.3f + V(t * 0.55f, 0, t * 0.30f), seed + 3);
  return 0.5f + 0.5f * gnoise(q * (2.3f * sc) + w2 * 1.35f, seed + 5);
}

static float height(uniform const Params &P, vec3 q) {
  uniform float t = P.time;
  switch (P.world) {
  case SEM_LATTICE: {
    FV f = fibvor(q, P.a, 0.55f, P.seed);
    float wall = sstep(0.27f, 0.07f, f.edge);
    float rim = 0.12f * gauss(f.edge - 0.22f, 0.05f);
    float floorv = 0;
    if (any(wall < 0.7f)) {
      FV g = fibvor(q, P.a * 19, 0.35f, P.seed + 5);
      floorv = 0.16f * sstep(0.42f, 0.22f, g.edge) * sstep(0.68f, 0.45f, wall);
    }
    return 0.50f * fib_spacing(P.a) * (mix(floorv, 0.92f, wall) + rim);
  }
  case SEM_POLLEN: {
    FV f = fibvor(q, P.a, 0.35f, P.seed);
    float sp = xpow(sat(1 - f.d1 / 0.40f), 2.2f);
    float dome = 0.16f * sqrt(sat(1 - sq(f.d1 / 0.72f)));
    FV g = fibvor(q, P.a * 40, 0.5f, P.seed + 3);
    return fib_spacing(P.a) * (0.72f * sp + dome + 0.022f * sstep(0.02f, 0.4f, g.edge));
  }
  case SEM_EYE: {
    FV f = fibvor(q, P.a, 0.0f, P.seed);
    return fib_spacing(P.a) * 0.62f * (sqrt(sat(1 - sq(f.d1 / 0.72f))) - 0.0f);
  }
  case SEM_FOLDS: {
    vec3 w = noise3(q * 3.1f, P.seed) * 0.45f;
    float g = gnoise(q * 2.4f + w, P.seed + 2) + 0.5f * gnoise(q * 5.3f + w * 2, P.seed + 4);
    float r = 0.5f + 0.5f * cos(TAU * P.a * g);
    return P.b * (xpow(r, 0.55f) + 0.05f * gnoise(q * 130, P.seed + 6));
  }
  case BUBBLES: {
    FV f = fibvor(q, P.a, 0.75f, P.seed);
    float rid = h01((uint32)f.id * 13 + P.seed);
    return 0.62f * fib_spacing(P.a) * (0.80f + 0.20f * rid) * sqrt(sat(1 - sq(f.d1 / 0.86f)));
  }
  case CRYSTAL: { Prism pr = prisms(q, P.a, 0.75f, P.seed, false); return 0.62f * fib_spacing(P.a) * pr.h; }
  case BISMUTH: { Prism pr = prisms(q, P.a, 0.85f, P.seed, true); return 0.50f * fib_spacing(P.a) * pr.h; }
  case METAL: return P.b * metal_h(q, t, P.a, P.seed);
  case FERRO: {
    float a = sstep(-0.45f, 0.55f, gnoise(q * 2.1f + V(t * 1.2f, -t * 0.7f, 0), P.seed));
    FV f = fibvor(q, P.a, 0.12f, P.seed);
    float k = sat(1 - f.d1 / 0.70f);
    return fib_spacing(P.a) * (0.08f + 1.25f * a * k * k * (1.6f - 0.6f * k));
  }
  case BIO_VEINS: {
    vec3 w = noise3(q * 4, P.seed) * 0.25f;
    float r = ridged(q * P.a + w, 3, P.seed + 1);
    return 0.014f * r + 0.0022f * gnoise(q * 95, P.seed + 6);
  }
  case BIO_POLYPS: {
    FV f = fibvor(q, P.a, 0.55f, P.seed);
    float dome = sqrt(sat(1 - sq(f.d1 / 0.56f)));
    float mouth = 0.55f * gauss(f.d1, 0.13f);
    return fib_spacing(P.a) * 0.42f * (dome - mouth);
  }
  }
  return 0;
}
static uniform float hmaxf(uniform const Params &P) {
  uniform float s = fib_spacing(max(P.a, 1.0f));
  switch (P.world) {
    case SEM_LATTICE: return 0.53f * s; case SEM_POLLEN: return 0.92f * s; case SEM_EYE: return 0.63f * s;
    case SEM_FOLDS: return 1.05f * P.b; case BUBBLES: return 0.63f * s; case CRYSTAL: return 0.95f * s;
    case BISMUTH: return 0.51f * s; case METAL: return 1.05f * P.b; case FERRO: return 1.36f * s;
    case BIO_VEINS: return 0.018f; case BIO_POLYPS: return 0.43f * s;
  }
  return 0;
}
static uniform float baser(uniform const Params &P) {   // keeps the mean silhouette on the r = 1 horizon
  uniform float s = fib_spacing(max(P.a, 1.0f));
  switch (P.world) {
    case SEM_LATTICE: return 1 - 0.50f * s; case SEM_POLLEN: return 1 - 0.15f * s; case SEM_EYE: return 1 - 0.55f * s;
    case SEM_FOLDS: return 1 - 0.85f * P.b; case BUBBLES: return 1 - 0.50f * s; case CRYSTAL: return 1 - 0.40f * s;
    case BISMUTH: return 1 - 0.38f * s; case METAL: return 1 - 0.65f * P.b; case FERRO: return 1 - 0.28f * s;
    case BIO_VEINS: return 0.991f; case BIO_POLYPS: return 1 - 0.38f * s;
  }
  return 1;
}

// ---------------------------------------------------------------- environments
static vec3 studio(vec3 r, uniform float t) {            // black studio: slatted overhead bank, two strips, a low rim
  float up = max(r.y, 0.02f);
  float u = r.x / up;
  float v = r.z / up;
  // three long softboxes with real falloff, so curvature reads as gradient rather than as flat white
  float bank = gauss(v + 0.30f, 0.16f) * 3.4f + gauss(v + 1.05f, 0.26f) * 2.1f + gauss(v + 2.30f, 0.45f) * 1.5f + gauss(v - 0.75f, 0.25f) * 0.9f;
  bank *= xexp(-sq(sq((u + 0.15f) / 1.5f))) * stepf(0.0f, r.y);
  float strip = sstep(0.09f, 0.03f, abs(r.x - 0.66f)) * sstep(-0.4f, 0.1f, r.y);
  float strip2 = sstep(0.07f, 0.02f, abs(r.x + 0.84f)) * sstep(-0.6f, 0.0f, r.y);
  float rim = gauss(r.y - 0.10f, 0.07f) * sstep(0.2f, -0.6f, r.z);
  vec3 c = V(1.0f, 0.96f, 0.92f) * bank;
  c += V(0.42f, 0.66f, 1.0f) * (2.0f * strip) + V(1.0f, 0.55f, 0.30f) * (1.4f * strip2);
  c += V(0.75f, 0.86f, 1.0f) * (1.3f * rim);
  return c + V(0.008f, 0.010f, 0.014f) + V(0.030f, 0.040f, 0.060f) * sat(r.y);
}

static inline vec3 fold_icosa(vec3 p) {
  uniform const vec3 nc = {-0.5f, -0.809016994f, 0.309016994f};
  for (uniform int i = 0; i < 10; i++) {
    p.x = abs(p.x); p.y = abs(p.y);
    float d = 2 * min(0.0f, dot(p, nc));
    p = p - V(nc.x, nc.y, nc.z) * d;
  }
  p.x = abs(p.x); p.y = abs(p.y);
  return p;
}

// ---------------------------------------------------------------- materials
struct Surf { vec3 p, n, d, q; float t, ndv, h, px; };

static vec3 sem(uniform const Params &P, Surf s, float ao) {
  float e = xpow(1 - s.ndv, 1.7f);
  float topo = 0.5f + 0.5f * dot(s.n, V(-0.53f, 0.66f, 0.53f));
  float back = xpow(sat(dot(s.n, V(0.35f, 0.75f, -0.56f))), 2.0f);
  float g = (0.055f + 0.95f * e + 0.42f * topo * topo * topo + 0.55f * back) * ao;
  g = g * g * 1.9f / (g + 0.30f);
  g *= 1 + 0.16f * gnoise(s.q * 300, P.seed + 40) + 0.10f * gnoise(s.q * 90, P.seed + 41);
  return V(g, g * 0.985f, g * 0.96f);
}

static vec3 shade(uniform const Params &P, Surf s) {
  uniform float t = P.time;
  uniform float hm = max(hmaxf(P), 1e-6f);
  float hn = sat(s.h / hm);
  vec3 q = s.q; vec3 n = s.n;
  vec3 v = s.d * -1.0f;
  switch (P.world) {
  case SEM_LATTICE: return sem(P, s, 0.05f + 0.95f * sstep(0.05f, 0.85f, hn));
  case SEM_POLLEN:  return sem(P, s, 0.25f + 0.75f * sstep(0.02f, 0.40f, hn));
  case SEM_EYE:     return sem(P, s, 0.01f + 0.99f * sstep(0.52f, 1.0f, hn));
  case SEM_FOLDS:   return sem(P, s, 0.04f + 0.96f * sstep(0.10f, 0.95f, hn));

  case BUBBLES: {
    FV f = fibvor(q, P.a, 0.75f, P.seed);
    float rid = h01((uint32)f.id + P.seed); float rid2 = h01((uint32)f.id * 7 + P.seed);
    float fr = xpow(1 - s.ndv, 2.2f);
    vec3 r = reflect3(s.d, n);
    vec3 cy = V(0.02f, 0.62f, 1.0f); vec3 mg = V(1.0f, 0.04f, 0.50f);
    float side = sat(0.5f + 0.9f * n.x + 0.5f * (rid - 0.5f) + 0.25f * gnoise(q * 2, P.seed + 9));
    vec3 rim = mix3(cy, mg, sstep(0.25f, 0.85f, side));
    // look through the membrane: refract, then integrate a round nucleus and granules along the inner ray
    vec3 od = rot(P.M, s.d);
    vec3 on = rot(P.M, n);
    vec3 bent = refract3(od, on, 1.0f / 1.22f);
    uniform float sp = fib_spacing(P.a);
    vec3 c0 = norm(q - f.o * sp);
    float hq = s.h / sp;
    vec3 rel = f.o + c0 * (hq - 0.16f) - V(rid - 0.5f, rid2 - 0.5f, rid * rid2 - 0.25f) * 0.30f;   // hit point relative to the nucleus
    float tc = max(-dot(rel, bent), 0.0f);
    vec3 cp = rel + bent * tc;
    float dd = len(cp);
    float rn = 0.24f + 0.09f * rid;
    float chrom = 0.65f + 0.55f * gnoise((cp + c0 * 3.0f) * 9 + rid * 40, P.seed + 11) + 0.35f * gnoise((cp + c0 * 3.0f) * 21 + rid * 40, P.seed + 12);
    float nuc = sqrt(sat(1 - sq(dd / rn))) * max(chrom, 0.15f);
    float nrim = gauss(dd - rn, 0.016f);
    float gran = xpow(sat(0.15f + gnoise((f.o + bent * 0.25f) * 11 + rid * 30, P.seed + 14)), 3.0f)
               + 0.7f * xpow(sat(0.10f + gnoise((f.o + bent * 0.45f) * 17 + rid * 50, P.seed + 15)), 3.0f);
    float ao = sstep(0.0f, 0.55f, hn);
    vec3 nc = mix3(mg, V(0.75f, 0.10f, 1.0f), rid2 * 0.6f);
    vec3 c = rim * (1.55f * fr + 0.030f) * (0.25f + 0.75f * ao);
    c += nc * (nuc * (0.60f + 0.9f * rid)) + V(1.0f, 0.45f, 0.95f) * (0.35f * nrim) + mg * (0.10f * xexp(-dd * 3));
    c += mix3(cy, mg, 0.18f) * (gran * 0.60f * ao);
    c += studio(r, t) * (0.035f + 0.25f * fr) * ao;
    c += cy * (0.30f * gauss(f.edge, 0.025f));
    return c;
  }
  case CRYSTAL: {
    Prism pr = prisms(q, P.a, 0.75f, P.seed, false);
    float r0 = h01((uint32)pr.id + P.seed * 3); float r1 = h01((uint32)pr.id * 5 + P.seed);
    vec3 r = reflect3(s.d, n);
    float fr = 0.10f + 0.90f * xpow(1 - s.ndv, 4.0f);
    float band = gnoise(q * 9, P.seed + 5);
    float d = 120 + 260 * r0 + 90 * band + 150 * pr.h + 14 * sin(pr.h * 34 + r1 * 9);
    vec3 fl = film(d, s.ndv, 1.55f);
    fl = mix3(fl, V(0.62f, 0.74f, 1.0f), 0.30f + 0.25f * r1);
    float facet = xpow(sat(dot(n, norm(V(-0.35f + 0.5f * sin(t * 0.8f), 0.85f, 0.30f)))), 5.0f);
    vec3 rr = refract3(s.d, n, 1.0f / 1.5f);
    float inner = xpow(sat(0.5f + 0.9f * gnoise((q + rot(P.M, rr) * 0.05f) * (3.5f / fib_spacing(P.a)), P.seed + 7)), 3.0f);
    float ao = sstep(0.02f, 0.62f, pr.h);
    vec3 c = studio(r, t) * fl * (0.55f + 0.9f * fr);
    c += fl * (0.95f * facet) + fl * fl * (0.32f * inner);
    c += fl * (0.55f * xpow(1 - s.ndv, 2.5f));
    return c * (0.10f + 0.90f * ao);
  }
  case BISMUTH: {
    Prism pr = prisms(q, P.a, 0.85f, P.seed, true);
    float r0 = h01((uint32)pr.id + P.seed * 3);
    vec3 r = reflect3(s.d, n);
    float d = 95 + 95 * r0 + 17 * pr.level + 26 * gnoise(q * 11, P.seed + 5);
    vec3 fl = film(d, s.ndv, 2.1f);
    fl = mix3(V(0.42f, 0.36f, 0.38f), fl, 0.66f) * (0.35f + 0.65f * sstep(8.0f, 0.0f, pr.level));
    float key = xpow(sat(dot(n, norm(V(-0.45f, 0.80f, 0.40f)))), 2.5f);
    float bk = xpow(sat(dot(n, norm(V(0.40f, 0.60f, -0.70f)))), 1.5f);
    float ao = sstep(0.05f, 0.75f, pr.h);
    float scr = 1 + 0.10f * gnoise(q * 240, P.seed + 6);
    vec3 c = fl * (0.42f * key + 0.95f * bk) + studio(r, t) * fl * 0.95f;
    c += fl * (0.40f * xpow(1 - s.ndv, 3.0f));
    return c * ((0.06f + 0.94f * ao) * scr);
  }
  case METAL: {
    vec3 r = reflect3(s.d, n);
    vec3 r2 = norm(r + rot(P.M, noise3(q * 160, P.seed + 8)) * 0.006f);
    float fr = 0.72f + 0.28f * xpow(1 - s.ndv, 5.0f);
    vec3 c = studio(r2, t) * V(0.93f, 0.95f, 1.0f) * fr;
    vec3 ir = film(330 + 260 * hn, s.ndv, 1.7f);
    c = c * mix3(V(1, 1, 1), ir * 1.5f, 0.10f + 0.12f * P.c);
    return c * (0.20f + 0.62f * sstep(0.10f, 0.75f, hn)) * (0.55f + 0.45f * sat(0.6f + 0.8f * n.x - 0.3f * n.z));
  }
  case FERRO: {
    vec3 r = reflect3(s.d, n);
    float fr = 0.12f + 0.88f * xpow(1 - s.ndv, 4.0f);
    vec3 c = studio(r, t) * (0.62f * fr + 0.20f);
    c += V(0.20f, 0.28f, 0.45f) * (0.5f * xpow(sat(dot(n, V(0.35f, 0.70f, -0.62f))), 3.0f));
    return c * (0.10f + 0.90f * sstep(0.0f, 0.30f, hn));
  }
  case BIO_VEINS: {
    vec3 w = noise3(q * 4, P.seed) * 0.25f;
    float r = ridged(q * P.a + w, 3, P.seed + 1);
    vec3 vq = q * (P.a * 0.8f) + noise3(q * 9, P.seed + 60) * 0.16f + w;
    float v1 = abs(gnoise(vq, P.seed + 61));
    float v2 = abs(gnoise(vq * 2.3f + 5.0f, P.seed + 62));
    float v3 = abs(gnoise(vq * 5.1f + 9.0f, P.seed + 63));
    float vein = xexp(-v1 * 34) + 0.55f * xexp(-v2 * 26) * xexp(-v1 * 2.5f) + 0.30f * xexp(-v3 * 18) * xexp(-v2 * 3.0f);
    float wide = 0.55f * xexp(-v1 * 7) + 0.30f * xexp(-v2 * 6);
    float wave = xpow(0.5f + 0.5f * sin(8 * q.x + 6 * q.y + 5 * gnoise(q * 2.5f, P.seed + 3) - t * 7.5f), 2.0f);
    FV f = fibvor(q, 26000, 0.95f, P.seed + 8);
    float rr = h01((uint32)f.id + P.seed); float gate = sstep(-0.10f, 0.45f, gnoise(q * 6, P.seed + 9));
    float dot1 = xexp(-sq(f.d1 / (0.10f + 0.15f * rr))) * xpow(rr, 5.0f) * 7 * gate;
    float halo = xexp(-f.d1 * 4) * xpow(rr, 4.0f) * gate;
    vec3 teal = V(0.0f, 0.75f, 0.70f); vec3 green = V(0.10f, 1.0f, 0.42f); vec3 blue = V(0.01f, 0.10f, 0.45f);
    vec3 vc = mix3(teal, green, sat(0.4f + gnoise(q * 3, P.seed + 10)));
    vec3 c = blue * (0.10f + 0.55f * wide * (0.4f + 0.6f * wave));
    c += vc * (vein * (0.22f + 1.25f * wave) + 0.16f * wide * wave);
    c += mix3(green, V(0.5f, 1.0f, 0.95f), rr) * (dot1 * (0.5f + 0.9f * wave) + 0.30f * halo);
    c += V(0.02f, 0.30f, 0.45f) * (0.55f * xpow(1 - s.ndv, 3.0f));
    float sp = xpow(sat(dot(reflect3(s.d, n), norm(V(-0.2f, 0.75f, -0.45f)))), 28.0f);
    return c + V(0.10f, 0.35f, 0.40f) * (0.45f * sp);
  }
  case BIO_POLYPS: {
    FV f = fibvor(q, P.a, 0.55f, P.seed);
    float rid = h01((uint32)f.id + P.seed);
    vec3 c0 = norm(q - f.o * fib_spacing(P.a));
    vec3 t1 = norm(cross(c0, V(0.31f, 0.57f, 0.76f))); vec3 t2 = cross(c0, t1);
    float ang = atan2(dot(f.o, t2), dot(f.o, t1)) + rid * 6 + 0.35f * sin(t * 2 + rid * 20) * f.d1;
    float K = 14; float k = ang * K / TAU; float fk = abs(fract(k) - 0.5f);
    float ten = sstep(0.42f, 0.10f, fk) * sstep(0.12f, 0.20f, f.d1) * sstep(0.56f, 0.44f, f.d1);
    float tip = xexp(-sq((f.d1 - 0.43f) / 0.035f) - sq(fk / 0.17f));
    float tip2 = xexp(-sq((f.d1 - 0.27f) / 0.025f) - sq((0.5f - fk) / 0.17f));
    float core = gauss(f.d1, 0.10f); float ring = gauss(f.d1 - 0.155f, 0.022f);
    float pulse = 0.45f + 0.75f * xpow(0.5f + 0.5f * sin(5 * q.x + 7 * q.y - t * 6 + rid * 2), 2.0f);
    vec3 green = V(0.12f, 1.0f, 0.38f); vec3 teal = V(0.0f, 0.55f, 0.75f); vec3 vio = V(0.22f, 0.08f, 0.85f);
    vec3 c = teal * (ten * 0.26f) + green * ((tip * 1.7f + tip2 * 1.0f) * pulse) + mix3(green, teal, 0.4f) * (ring * 0.75f * pulse)
           + vio * (0.55f * core + 0.10f * sstep(0.7f, 0.35f, f.d1));
    c += teal * (0.62f * xpow(1 - s.ndv, 2.6f)) ;
    c += V(0.03f, 0.20f, 0.36f) * (0.10f + 0.10f * hn);
    float sp = xpow(sat(dot(reflect3(s.d, n), norm(V(-0.2f, 0.75f, -0.45f)))), 40.0f);
    return (c + V(0.3f, 0.7f, 0.8f) * (0.35f * sp)) * (0.12f + 0.88f * sstep(0.0f, 0.45f, hn));
  }
  }
  return 0;
}

// Materials that live on the undisplaced sphere, evaluated analytically.
static vec3 flat_shade(uniform const Params &P, vec3 o, vec3 d, float t0, vec3 q, float ndv, float px) {
  uniform float t = P.time;
  switch (P.world) {
  case CELLS: {
    vec3 sum = 0;
    float b = dot(o, d); float oo = dot(o, o);
    uniform float sp = fib_spacing(P.a);
    for (uniform int k = 0; k < 4; k++) {             // four optical sections, like a confocal stack
      uniform float rs = 1 - 0.030f * k;
      float disc = b*b - oo + rs*rs;
      if (disc > 0) {
        float tt = -b - sqrt(disc);
        vec3 pw = (o + d * tt) * (1 / rs);
        float nd = max(-dot(pw, d), 0.0f);
        vec3 qk = rot(P.M, pw);
        vec3 w = noise3(qk * (1.1f / sp), P.seed + k) * (0.20f * sp) + noise3(qk * (3.7f / sp), P.seed + 20 + k) * (0.05f * sp);
        FV f = fibvor(norm(qk + w), P.a, 0.95f, P.seed + k * 101);
        float rid = h01((uint32)f.id * 3 + P.seed + k); float rid2 = h01((uint32)f.id * 11 + P.seed);
        uniform float blur = 1 + 1.9f * k; uniform float amp = 1.0f / (1 + 1.5f * k);
        float mem = gauss(f.edge, 0.020f * blur + px / sp);
        float memw = gauss(f.edge, 0.13f * blur);
        float bump = gnoise(qk * (4.0f / sp), P.seed + 30);
        float dn = len(f.o - V(rid - 0.5f, rid2 - 0.5f, 0.0f) * 0.22f) + 0.05f * bump;
        float rn = 0.20f + 0.09f * rid;
        float nuc = sstep(rn + 0.02f * blur, rn - 0.02f * blur, dn);
        float chrom = 0.55f + 0.75f * gnoise(qk * (15.0f / sp), P.seed + 33) + 0.5f * gnoise(qk * (31.0f / sp), P.seed + 34);
        float nucleolus = gauss(len(f.o - V(rid2 - 0.5f, rid - 0.5f, 0.1f) * 0.25f), 0.055f);
        vec3 fq = qk * (5.0f / sp) + noise3(qk * (1.6f / sp), P.seed + 50) * 2.6f;
        float fil = xpow(sat(1 - abs(gnoise(fq * V(1.0f, 0.35f, 1.0f) * 2.2f, P.seed + 51)) * 3.2f), 5.0f);
        float limb = 1 / max(nd, 0.30f);
        vec3 cy = V(0.0f, 0.72f, 1.0f); vec3 mg = V(1.0f, 0.02f, 0.48f);
        vec3 c = cy * ((mem * 1.15f + memw * 0.10f) * (0.45f + 0.75f * rid2));
        c += V(0.0f, 0.50f, 0.85f) * (fil * 0.32f * (1 - nuc) * sstep(0.02f, 0.2f, f.edge));
        c += mg * (nuc * max(chrom, 0.1f) * (0.45f + 0.95f * rid)) + V(1.0f, 0.35f, 0.85f) * (nucleolus * nuc * 0.9f);
        c += mg * (0.045f * xexp(-dn * 3.0f));
        sum += c * (amp * limb * 0.70f);
      }
    }
    return sum;
  }
  case NEBULA: {
    float n1 = 0.5f + 0.5f * fbm(q * 3.2f + noise3(q * 2 + V(0, t * 0.2f, 0), P.seed), 4, P.seed + 1);
    float g = xpow(n1, 3.0f);
    return mix3(V(0.05f, 0.03f, 0.55f), V(0.42f, 0.05f, 0.90f), sat(n1 * 1.4f - 0.2f)) * (0.10f * g + 0.10f * xpow(1 - ndv, 3.0f));
  }
  case GOLD: {
    vec3 w = noise3(q * 2.2f + V(0, t * 0.1f, 0), P.seed) * 0.8f;
    float n1 = 0.5f + 0.5f * fbm(q * 3.0f + w, 5, P.seed + 1);
    float lane = sstep(0.35f, 0.75f, n1);
    vec3 c = mix3(V(0.32f, 0.07f, 0.01f), V(1.0f, 0.52f, 0.14f), lane) * (0.02f + 0.26f * xpow(lane, 2.0f));
    return c * (0.7f + 0.8f * xpow(1 - ndv, 2.0f));
  }
  case PHYLLO: {
    uniform float sp = fib_spacing(P.a);
    FV f = fibvor(q, P.a, 0.0f, 0);
    float rad = acos(clamp(q.z, -1.0f, 1.0f));
    float wv = 0.5f + 0.5f * sin(26 * rad - t * 9);
    float arm = 0.5f + 0.5f * cos(TAU * 3 * ((float)((f.id % 34) * 13 % 34) / 34.0f) - 4 * rad + t * 2.5f);
    float r0 = 0.13f + 0.30f * (0.25f + 0.75f * wv) * (0.15f + 0.85f * arm);
    float aa = 0.75f * px / (sp * max(ndv, 0.12f)) + 0.012f;
    float m = sstep(r0 + aa, r0 - aa, f.d1);
    float ring = gauss(f.edge, 0.018f + 0.5f * aa) * 0.10f;
    float hot = sstep(0.75f, 1.0f, wv * arm);
    vec3 col = mix3(V(0.55f, 0.62f, 0.78f), V(1.0f, 0.93f, 0.82f), sat(wv * arm * 1.6f));
    col = mix3(col, V(1.0f, 0.36f, 0.16f), 0.75f * hot);
    float shade2 = 0.6f + 0.4f * sat(1 - f.d1 / max(r0, 0.02f));
    return col * (m * shade2 * (0.13f + 0.95f * arm * (0.25f + 0.75f * wv) + 0.10f * wv)) + V(0.20f, 0.30f, 0.55f) * ring
         + V(0.05f, 0.07f, 0.12f) * (1.2f * xpow(1 - ndv, 3.0f));
  }
  case CONTOUR: {
    uniform float e = 0.002f;
    vec3 w = V(0, t * 0.35f, t * 0.2f);
    float g0 = gnoise(q * 2.1f + w, P.seed) + 0.45f * gnoise(q * 4.7f - w, P.seed + 1);
    float gx = gnoise((q + V(e,0,0)) * 2.1f + w, P.seed) + 0.45f * gnoise((q + V(e,0,0)) * 4.7f - w, P.seed + 1) - g0;
    float gy = gnoise((q + V(0,e,0)) * 2.1f + w, P.seed) + 0.45f * gnoise((q + V(0,e,0)) * 4.7f - w, P.seed + 1) - g0;
    float gz = gnoise((q + V(0,0,e)) * 2.1f + w, P.seed) + 0.45f * gnoise((q + V(0,0,e)) * 4.7f - w, P.seed + 1) - g0;
    vec3 gr = V(gx, gy, gz) * (P.a / e);
    vec3 grt = gr - q * dot(gr, q);
    float gl = max(len(grt), 1e-3f);
    float x = g0 * P.a; float id = round(x);
    float dist = abs(x - id) / gl;                                     // distance to iso-line on the sphere
    float major = select(abs(id - 5 * round(id / 5)) < 0.5f, 1.0f, 0.0f);
    float wd = 0.00030f + 0.0007f * major + 0.42f * px / max(ndv, 0.2f);
    float line = gauss(dist, wd) * (0.40f + 0.75f * major);
    float dens = sat(0.05f * gl / P.a);
    float trav = xpow(0.5f + 0.5f * sin(id * 0.55f - t * 8), 4.0f);
    vec3 col = mix3(V(0.80f, 0.88f, 1.0f), V(1.0f, 0.55f, 0.28f), 0.85f * trav * major);
    // faint graticule for engraved, cartographic feel
    float la = q.y * 24; float lo = atan2(q.x, q.z) * 24 / PI;
    float gl2 = gauss(abs(fract(la) - 0.5f) - 0.5f, 0.012f + px * 24) + gauss(abs(fract(lo) - 0.5f) - 0.5f, 0.012f + px * 10);
    return col * (line * (0.55f + 1.2f * trav)) + V(0.10f, 0.16f, 0.30f) * (0.20f * gl2)
         + V(0.03f, 0.05f, 0.10f) * (0.10f + 2.0f * xpow(1 - ndv, 3.0f));
  }
  case APOLLO: {
    // Moebius boost, then icosahedral reflections + circle inversion: an exact packing of S2
    uniform float be = P.b + 0.55f * t * P.c;
    uniform float ch = (xexp(be) + xexp(-be)) * 0.5f; uniform float sh = (xexp(be) - xexp(-be)) * 0.5f;
    vec3 ax = V(0.0f, 0.86f, 0.51f);
    float pa = dot(q, ax);
    float k = 1 / (ch + sh * pa);
    vec3 z = (q + ax * ((ch - 1) * pa + sh)) * k;
    float sc = k;
    uniform const vec3 vtx = {0.525731112f, 0.0f, 0.850650808f};       // five-fold vertex of the fundamental cell
    uniform const float cr = 0.850650808f;                             // tangent circles, 31.72 degrees
    uniform const float L = 1 / cr; uniform const float r2 = L * L - 1;
    uniform const vec3 vt3 = {0.0f, 0.357221469f, 0.934025173f};       // three-fold vertex, inscribed circle of the gap
    uniform const float rho3 = 0.6523581f - 0.5535743589f;
    uniform const float cr3 = cos(rho3);
    uniform const float L3 = 1 / cr3;
    uniform const float r3 = L3 * L3 - 1;
    float aa = 0.6f * px / max(ndv, 0.15f);
    int it = 0; float ln = 0, ml = 0, orb = 1e9f;
    z = fold_icosa(norm(z));
    for (uniform int i = 0; i < 18; i++) {
      float c = dot(z, vtx), c3 = dot(z, vt3);
      float w0 = 0.0006f + 0.8f * aa;
      float vis = sat(0.045f / (sc * aa * 13));             // drop strokes once a generation shrinks below the pixel
      float a5 = acos(clamp(c, -1.0f, 1.0f)), a3 = acos(clamp(c3, -1.0f, 1.0f));
      ln = max(ln, gauss((a5 - 0.5535743589f) / sc, w0) * vis);
      ln = max(ln, gauss((a3 - rho3) / sc, w0) * vis * 0.8f);
      float mir = min(z.x, min(z.y, dot(z, V(-0.5f, -0.809016994f, 0.309016994f)))) / sc;
      ml = max(ml, gauss(mir, 0.0004f + 0.8f * aa) * vis * vis);
      orb = min(orb, a5);
      bool in5 = c > cr, in3 = c3 > cr3;
      if (in5 || in3) {
        vec3 ctr = select3(in5, V(vtx.x, vtx.y, vtx.z) * L, V(vt3.x, vt3.y, vt3.z) * L3);
        float rr2 = select(in5, r2 + 0.0f, r3 + 0.0f);
        vec3 w = z - ctr;
        float f = rr2 / max(dot(w, w), 1e-9f);
        z = ctr + w * f;
        sc *= f; it++;
        z = fold_icosa(norm(z));
      }
    }
    float ph = 0.5f + 0.5f * cos(it * 1.35f - t * 5 + orb * 5);
    float fade = sat(1.3f - 0.07f * it);
    vec3 pal = mix3(V(0.10f, 0.16f, 0.55f), V(1.0f, 0.72f, 0.38f), ph);
    float fill = sstep(0.0f, 0.6f, orb) * 0.35f + 0.10f;
    return pal * (fill * 0.36f * fade) * (0.25f + 0.75f * ph) + V(1.0f, 0.95f, 0.88f) * (ln * 0.95f * fade) + V(0.55f, 0.66f, 1.0f) * (ml * 0.30f * fade);
  }
  case PLANET: {
    float cl = fbm(q * V(3.0f, 7.0f, 3.0f) + noise3(q * 3, P.seed) * 0.9f, 5, P.seed + 2);
    float lit = xpow(1 - ndv, 5.0f);
    float tex = 0.55f + 1.3f * sat(cl + 0.15f);
    return V(0.10f, 0.16f, 0.30f) * (lit * 0.55f * tex) + V(0.004f, 0.006f, 0.012f) * tex;
  }
  }
  return 0;
}

// Light that grazes the limb: alt = height of the ray above the r = 1 horizon.
static vec3 limb(uniform const Params &P, float alt, float sx, float sy) {
  uniform float t = P.time;
  float up = max(alt, 0.0f);
  switch (P.world) {
  case PLANET: {
    float hot = xexp(-sq((sx - P.b) / (0.16f + 0.26f * P.a))) + 0.28f * xexp(-sq((sx - P.b) / 0.75f));
    float w = alt / 0.0155f;
    vec3 band = spectrum(1.02f - w) * select(alt > -0.001f, 1.0f, 0.0f);
    vec3 haze = V(0.10f, 0.22f, 0.75f) * (0.035f * xexp(-up / 0.035f)) + V(0.20f, 0.10f, 0.60f) * (0.022f * xexp(-up / 0.10f));
    float core = gauss(alt - 0.0008f, 0.0010f);
    float inner = select(alt < 0, xexp(alt / 0.0025f), 0.0f);
    return (band * (1.5f + 0.6f * hot) + haze * select(alt > 0, 1.0f, xexp(alt / 0.006f)) + V(1.0f, 0.93f, 0.86f) * (core * (0.35f + 0.8f * hot * hot))
            + V(1.0f, 0.35f, 0.12f) * (0.45f * inner)) * (hot * P.a);
  }
  case SEM_LATTICE: case SEM_POLLEN: case SEM_EYE: case SEM_FOLDS: {
    float g = 0.022f + 0.050f * xexp(-up / 0.16f); return V(g, g, g * 0.98f);
  }
  case CELLS: case BUBBLES: return V(0.02f, 0.10f, 0.30f) * (0.20f * xexp(-up / 0.05f)) + V(0.25f, 0.01f, 0.16f) * (0.10f * xexp(-up / 0.16f));
  case NEBULA: return V(0.16f, 0.05f, 0.70f) * (0.16f * xexp(-up / 0.035f)) + V(0.05f, 0.03f, 0.35f) * (0.09f * xexp(-up / 0.18f));
  case CRYSTAL: case BISMUTH: return V(0.10f, 0.08f, 0.22f) * (0.13f * xexp(-up / 0.10f));
  case METAL: case FERRO: return V(0.10f, 0.13f, 0.18f) * (0.12f * xexp(-up / 0.14f));
  case BIO_VEINS: case BIO_POLYPS: return V(0.01f, 0.16f, 0.22f) * (0.22f * xexp(-up / 0.07f)) + V(0.0f, 0.03f, 0.08f) * 0.15f;
  case GOLD: return V(0.60f, 0.25f, 0.06f) * (0.15f * xexp(-up / 0.05f)) + V(0.20f, 0.07f, 0.02f) * (0.12f * xexp(-up / 0.22f));
  case PHYLLO: case CONTOUR: case APOLLO: return V(0.10f, 0.13f, 0.24f) * (0.13f * xexp(-up / 0.06f));
  }
  return 0;
}

static inline float field(uniform const Params &P, uniform float base, vec3 p) {
  float r = len(p); return r - base - height(P, rot(P.M, p * (1 / r)));
}

// Adds weight * radiance into rgb (planar, W*H*3) and weight * distance into depth.
export void render_world(uniform const Params &P, uniform float weight, uniform float rgb[], uniform float depth[]) {
  uniform const float st = sin(P.theta); uniform const float ct = cos(P.theta);
  uniform const vec3 F = {0, st, -ct}; uniform const vec3 U = {0, ct, st};
  uniform const float hm = hmaxf(P); uniform const float base = baser(P); uniform const float rout = base + hm;
  uniform const float invH = 1.0f / P.H; uniform const float pxs = 1.0f / (P.focal * P.H);
  uniform const int N = P.W * P.H;
  uniform float * uniform R = rgb, * uniform G = rgb + N, * uniform B = rgb + 2 * N;
  foreach_tiled (y = 0 ... P.H, x = 0 ... P.W) {
    float sx = (x + 0.5f + P.jx - 0.5f * P.W) * invH; float sy = (0.5f * P.H - (y + 0.5f + P.jy)) * invH;
    vec3 o = V(0, 0, P.D);
    vec3 d = norm(V(F.x, F.y, F.z) * P.focal + V(1, 0, 0) * sx + V(U.x, U.y, U.z) * sy);
    float b = dot(o, d); float oo = P.D * P.D;
    float alt = sqrt(max(oo - b * b, 0.0f)) - 1;
    vec3 col = limb(P, alt, sx, sy);
    float dep = 1.35f;
    if (hm > 0) {
      float disc = b * b - oo + rout * rout;
      if (disc > 0) {
        float s1 = sqrt(disc); float t = -b - s1; float tprev = t;
        float di = b * b - oo + base * base;
        float tend = select(di > 0, -b - sqrt(max(di, 0.0f)), -b + s1);
        bool hit = false; float fprev = 1;
        for (uniform int i = 0; i < 110; i++) {
          vec3 p = o + d * t;
          float f = field(P, base, p);
          if (f < 0.00015f) { hit = true; break; }
          tprev = t;
          t += max(f * 0.42f, 0.0005f);
          if (t > tend) { hit = di > 0; t = min(t, tend); break; }
        }
        if (hit) {
          for (uniform int i = 0; i < 5; i++) {
            float m = 0.5f * (t + tprev);
            if (field(P, base, o + d * m) < 0.00015f) t = m; else tprev = m;
          }
          Surf s; s.t = t; s.d = d; s.p = o + d * t; s.px = t * pxs;
          float r = len(s.p); vec3 u = s.p * (1 / r);
          s.q = rot(P.M, u);
          float e = max(0.00035f, 0.8f * s.px);
          vec3 t1 = norm(cross(u, V(0, 0, 1))); vec3 t2 = cross(u, t1);
          float h0 = height(P, s.q);
          float hx = height(P, rot(P.M, norm(u + t1 * e))) - height(P, rot(P.M, norm(u - t1 * e)));
          float hy = height(P, rot(P.M, norm(u + t2 * e))) - height(P, rot(P.M, norm(u - t2 * e)));
          s.n = norm(u - t1 * (hx / (2 * e)) - t2 * (hy / (2 * e)));
          s.h = h0;
          float nv = -dot(s.n, d);
          if (nv < 0.02f) { s.n = norm(s.n + d * (nv - 0.02f)); nv = 0.02f; }
          s.ndv = min(nv, 1.0f);
          col = shade(P, s) + limb(P, 0.0f, sx, sy) * 0.6f;
          dep = t;
        }
      }
    } else {
      float disc = b * b - oo + 1;
      if (disc > 0) {
        float t = -b - sqrt(disc);
        vec3 p = o + d * t;
        float nd = max(-dot(p, d), 0.0f);
        vec3 g = flat_shade(P, o, d, t, rot(P.M, p), nd, t * pxs);
        // analytic limb antialiasing over about one pixel
        float cov = sat(-alt / (1.25f * pxs));
        vec3 veil = col;
        if (P.world != PLANET) veil = limb(P, 0.0f, sx, sy) * 0.6f;
        col = mix3(col, g + veil, cov);
        dep = t;
      }
    }
    uniform int o0 = 0;
    int k = y * P.W + x;
    #pragma ignore warning(perf)
    { R[k] += weight * max(col.x, 0.0f); G[k] += weight * max(col.y, 0.0f); B[k] += weight * max(col.z, 0.0f); depth[k] += weight * dep; }
  }
}
