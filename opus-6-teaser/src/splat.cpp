// Scatter particles as lens discs into a planar float RGB image.
#include <cmath>
#include <algorithm>
extern "C" void splat(const float* p, int n, float* rgb, int W, int H, float glint) {
  const size_t N = (size_t)W * H;
  float *R = rgb, *G = rgb + N, *B = rgb + 2 * N;
  for (int k = 0; k < n; k++, p += 6) {
    float r = p[2];
    if (r < 0) continue;
    float x = p[0], y = p[1], cr = p[3], cg = p[4], cb = p[5];
    if (r < 1.6f) {                                    // in focus: small Gaussian
      int xi = (int)std::floor(x), yi = (int)std::floor(y);
      if (xi < 2 || yi < 2 || xi >= W - 2 || yi >= H - 2) continue;
      float s = 1.0f / (r * r), wx[5], wy[5], sx = 0, sy = 0;
      for (int i = 0; i < 5; i++) {
        float a = xi - 2 + i + 0.5f - x, b = yi - 2 + i + 0.5f - y;
        wx[i] = std::exp(-a * a * s); wy[i] = std::exp(-b * b * s); sx += wx[i]; sy += wy[i];
      }
      float nrm = 1.0f / (sx * sy);
      for (int j = 0; j < 5; j++) {
        size_t o = (size_t)(yi - 2 + j) * W + xi - 2;
        for (int i = 0; i < 5; i++) { float w = wx[i] * wy[j] * nrm; R[o+i] += w * cr; G[o+i] += w * cg; B[o+i] += w * cb; }
      }
    } else {                                           // out of focus: aperture disc with a faint bright rim
      int x0 = std::max(0, (int)(x - r - 1)), x1 = std::min(W - 1, (int)(x + r + 1));
      int y0 = std::max(0, (int)(y - r - 1)), y1 = std::min(H - 1, (int)(y + r + 1));
      float a = 1.0f / (3.14159f * r * r * 1.12f), ir2 = 1.0f / (r * r);
      float edge = std::max(1.0f, 0.12f * r), ie = 1.0f / edge;
      for (int j = y0; j <= y1; j++) {
        float dy = j + 0.5f - y; size_t o = (size_t)j * W;
        #pragma GCC ivdep
        for (int i = x0; i <= x1; i++) {
          float dx = i + 0.5f - x, d2 = dx * dx + dy * dy;
          float w = std::min(1.0f, std::max(0.0f, (r + 0.5f - std::sqrt(d2)) * ie)) * a * (0.88f + 0.48f * d2 * ir2);
          R[o+i] += w * cr; G[o+i] += w * cg; B[o+i] += w * cb;
        }
      }
    }
    float e = cr + cg + cb;
    if (glint > 0 && e > glint && r < 3.0f) {          // four-point diffraction glint on the few brightest
      float L = std::min(44.0f, 9.0f * std::log2(e / glint + 1)) * (H / 2160.0f) + 2;
      int xi = (int)x, yi = (int)y, l = (int)L;
      for (int i = -l; i <= l; i++) {
        float t = 1 - std::abs(i) / L, w = 0.012f * t * t * t / (H / 2160.0f);
        int a = xi + i, b = yi + i;
        if (a >= 0 && a < W && yi >= 0 && yi < H) { size_t o = (size_t)yi * W + a; R[o] += w * cr; G[o] += w * cg; B[o] += w * cb; }
        if (b >= 0 && b < H && xi >= 0 && xi < W) { size_t o = (size_t)b * W + xi; R[o] += w * cr; G[o] += w * cg; B[o] += w * cb; }
      }
    }
  }
}
