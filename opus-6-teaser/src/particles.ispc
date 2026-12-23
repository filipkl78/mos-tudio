// Millions of points riding on the same sphere: violet plasma, gold dust, drifting motes.
#include "common.isph"
struct Part {
  int W, H;
  float focal, D, theta, jx, jy, time;
  int kind;                 // 0 violet plasma, 1 gold dust, 2 motes in the air above the horizon
  unsigned int32 seed;
  float M[9];
  float n, amp, freq, lift; // population, clustering strength and scale, height of the wisps
  float dissolve;           // 0 = intact
  float focus, coc;         // focus distance, aperture
  float gain;
};
// out: x, y, radius(px), r, g, b   (radius < 0 means culled)
export void gen_particles(uniform const Part &P, uniform int i0, uniform int cnt, uniform float out[]) {
  uniform const float st = sin(P.theta); uniform const float ct = cos(P.theta); uniform const float hs = P.H / 2160.0f;
  // isotropic Gaussian random potential: no lattice, so filaments never line up with a grid
  uniform const int NW = 40;
  uniform float kx[40], ky[40], kz[40], am[40], ph[40];
  uniform float norm2 = 0;
  for (uniform int w = 0; w < NW; w++) {
    uniform float r[5];
    for (uniform int j = 0; j < 5; j++) r[j] = extract(h01((uint32)(w * 5 + j) * 7919u + P.seed * 104729u), 0);
    uniform float z = 2 * r[0] - 1; uniform float rr = sqrt(1 - z * z); uniform float a = TAU * r[1];
    uniform float mag = P.freq * 1.6f * extract(xexp(log(9.0f) * r[2]), 0);
    kx[w] = mag * rr * cos(a); ky[w] = mag * rr * sin(a); kz[w] = mag * z;
    am[w] = extract(xpow(mag / P.freq, -1.75f), 0);
    norm2 += 0.5f * am[w] * am[w];
    ph[w] = TAU * r[3] + P.time * (r[4] - 0.5f) * 3.4f;
  }
  for (uniform int w = 0; w < NW; w++) am[w] *= 0.24f / sqrt(norm2);
  foreach (k = 0 ... cnt) {
    uniform float * varying o = out + k * 6;
    float rad = -1; float X = 0; float Y = 0; vec3 col = 0;
    uint32 h0 = hmix((uint32)(i0 + k) * 2654435769u + P.seed);
    uint32 h1 = hmix(h0 + 0x9e37u); uint32 h2 = hmix(h1 + 0x79b9u); uint32 h3 = hmix(h2 + 0x7f4au); uint32 h4 = hmix(h3 + 0x7c15u);
    float u0 = u01(h0); float u1 = u01(h1); float u2 = u01(h2); float u3 = u01(h3); float u4 = u01(h4);
    vec3 w; float gain = 1;
    bool live = true;
    if (P.kind == 2) {      // motes: a slab of air between lens and horizon
      float zz = 0.18f + 1.6f * u2;
      float sx = (u0 - 0.5f) * 2.1f + 0.02f * sin(P.time * 0.7f + u3 * 30);
      float sy = (u1 - 0.42f) * 1.3f + 0.012f * P.time * (0.4f + u3);
      vec3 F = V(0, st, -ct); vec3 U = V(0, ct, st);
      vec3 dir = F * P.focal + V(1, 0, 0) * sx + U * sy;
      w = V(0, 0, P.D) + norm(dir) * zz;
      live = len(w) > 1.004f;
      gain = 0.3f + 3 * u4 * u4 * u4;
      col = mix3(V(0.8f, 0.85f, 1.0f), V(1.0f, 0.8f, 0.6f), u3);
    } else {
      float z = 2 * u0 - 1; float s; float c; sincos(TAU * u1, &s, &c);
      float r = sqrt(max(0.0f, 1 - z * z));
      vec3 q = V(r * c, r * s, z);
      // world-space normal, M transposed
      vec3 n = V(P.M[0]*q.x + P.M[3]*q.y + P.M[6]*q.z, P.M[1]*q.x + P.M[4]*q.y + P.M[7]*q.z, P.M[2]*q.x + P.M[5]*q.y + P.M[8]*q.z);
      live = n.z > 0.18f && n.y > -0.25f;   // wide margin: grains can slide in from out of frame
      if (live) {
        // Zel'dovich-style advection: points slide along a potential and pile up into filaments
        vec3 tw = V(0, P.time * 0.10f, P.time * 0.07f);
        float p0 = 0; vec3 g = 0;
        for (uniform int w = 0; w < NW; w++) {
          float sn, cs; sincos(q.x * kx[w] + q.y * ky[w] + q.z * kz[w] + ph[w], &sn, &cs);
          p0 += am[w] * sn; float gc = am[w] * cs;
          g.x += gc * kx[w]; g.y += gc * ky[w]; g.z += gc * kz[w];
        }
        g = g * (1.0f / P.freq);
        g = g - q * dot(g, q);
        vec3 qq = norm(q + g * (P.amp / P.freq));
        float n1 = 0.5f + 0.5f * gnoise(qq * 2.3f + tw * 1.4f, P.seed + 9);
        float wn = gnoise(qq * 4.1f + tw * 2, P.seed + 14) + 0.5f * gnoise(qq * 9.3f - tw * 2, P.seed + 15);
        float wis = xpow(sat(0.42f + 0.75f * wn), 2.5f);
        float up = P.lift * wis * 0.085f * xpow(-log(max(u2, 1e-6f)), 1.6f) + 0.0035f * (u3 - 0.5f);   // exponential tail: no visible ceiling
        qq = norm(qq + noise3(qq * 13 + tw * 3, P.seed + 17) * (0.9f * up) + V(u2 - 0.5f, u3 - 0.5f, u4 - 0.5f) * 0.006f);
        vec3 pos = qq * (1 + up);
        float tau = 0;
        if (P.dissolve > 0) {
          float tr = 0.42f * (0.5f + 0.5f * gnoise(qq * 2.7f, P.seed + 21)) + 0.30f * u4;
          tau = max(0.0f, P.dissolve - tr);
          vec3 vel = noise3(qq * 3.3f + V(0, tau * 0.7f, 0), P.seed + 31) * 0.55f + noise3(qq * 9.0f, P.seed + 41) * 0.22f + qq * (0.16f + 0.35f * u3);
          pos = pos + vel * (tau * (0.35f + 1.2f * tau));
          gain *= xexp(-tau * (2.2f + 3.0f * u2)) * (1 + 1.5f * sat(tau * 6) * xexp(-tau * 7));
        }
        w = V(P.M[0]*pos.x + P.M[3]*pos.y + P.M[6]*pos.z, P.M[1]*pos.x + P.M[4]*pos.y + P.M[7]*pos.z, P.M[2]*pos.x + P.M[5]*pos.y + P.M[8]*pos.z);
        float tw2 = 0.5f + 0.5f * sin(P.time * (6 + 16 * u3) + u4 * 40);
        float spark = select(u3 > 0.9988f, 45 * tw2 * tw2, select(u3 > 0.985f, 7 * tw2, 1.0f));
        float lane = P.kind == 1 ? sstep(0.30f, 0.62f, n1 + 0.35f * p0) : 0.30f + 0.70f * sstep(0.25f, 0.75f, n1);
        gain *= (0.15f + 1.7f * u4 * u4) * spark * (0.05f + 0.95f * lane);
        // undo the column-density pile-up at the limb so the horizon stays a clean line
        gain *= 0.12f + 0.88f * sat(1.5f * dot(n, norm(V(0, 0, P.D) - n)));
        if (P.kind == 0) {
          col = mix3(V(0.03f, 0.22f, 1.0f), V(0.44f, 0.06f, 1.0f), sstep(0.38f, 0.74f, n1 + 0.25f * (u4 - 0.5f)));
          col = mix3(col, V(0.70f, 0.80f, 1.0f), sat(0.55f * wis + select(u3 > 0.985f, 0.65f, 0.0f)));
        } else {
          col = mix3(V(0.85f, 0.20f, 0.025f), V(1.0f, 0.56f, 0.15f), sat(n1 * 1.5f - 0.25f + 0.3f * (u4 - 0.5f)));
          col = mix3(col, V(1.0f, 0.88f, 0.66f), sat(0.40f * wis + select(u3 > 0.985f, 0.7f, 0.0f)));
        }
      }
    }
    if (live) {
      vec3 rel = w - V(0, 0, P.D);
      float zf = rel.y * st - rel.z * ct;
      float yu = rel.y * ct + rel.z * st;
      if (zf > 0.05f) {
        X = rel.x / zf * P.focal; Y = yu / zf * P.focal;
        float dist = len(rel);
        // hidden behind the body of the sphere?
        vec3 d = rel * (1 / dist);
        float b = d.z * P.D;
        float disc = b * b - P.D * P.D + 0.990f * 0.990f;
        bool occ = disc > 0 && dist > -b - sqrt(max(disc, 0.0f));
        X = X * P.H + 0.5f * P.W - P.jx; Y = 0.5f * P.H - Y * P.H - P.jy;
        float c = P.coc * P.H * abs(1 / dist - 1 / P.focus);
        rad = sqrt(c * c + sq(0.75f + 0.25f * hs));
        uniform float m = 60 * hs;
        if (occ || X < -m || Y < -m || X > P.W + m || Y > P.H + m) rad = -1;
        // far from focus: fewer, brighter discs - reads as real bokeh and stays cheap
        float keep = min(1.0f, 9 * hs / rad);
        float uk = h01(h4 + 77);
        if (uk > keep) rad = -1;
        gain *= P.gain * hs * hs / keep;
        col = col * gain;
      }
    }
    #pragma ignore warning(perf)
    { o[0] = X; o[1] = Y; o[2] = rad; o[3] = col.x; o[4] = col.y; o[5] = col.z; }
  }
}
