// Narzędzia matematyczne, geometria 2D, siatka przestrzenna, RNG
export const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
export const lerp = (a, b, t) => a + (b - a) * t;
export const smooth = (t) => t * t * (3 - 2 * t);
export const dist2 = (ax, az, bx, bz) => { const dx = ax - bx, dz = az - bz; return dx * dx + dz * dz; };
export const dist = (ax, az, bx, bz) => Math.sqrt(dist2(ax, az, bx, bz));
export const angDiff = (a, b) => { let d = b - a; while (d > Math.PI) d -= 2 * Math.PI; while (d < -Math.PI) d += 2 * Math.PI; return d; };
export const approach = (v, t, s) => (v < t ? Math.min(t, v + s) : Math.max(t, v - s));
export const damp = (a, b, k, dt) => lerp(a, b, 1 - Math.exp(-k * dt));

// Deterministyczny generator liczb losowych
export function mulberry32(seed) {
  let a = seed >>> 0;
  return function () {
    a |= 0; a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
export const rand = Math.random;
export const rr = (a, b) => a + Math.random() * (b - a);
export const ri = (a, b) => Math.floor(a + Math.random() * (b - a + 1));
export const pick = (arr, r = Math.random) => arr[Math.floor(r() * arr.length)];
export function hashStr(s) { let h = 2166136261; for (let i = 0; i < s.length; i++) { h ^= s.charCodeAt(i); h = Math.imul(h, 16777619); } return h >>> 0; }

// ---------- Wielokąty ----------
// poly: tablica [x,z,x,z,...] (płaska)
export function polyArea(p) {
  let a = 0; const n = p.length / 2;
  for (let i = 0, j = n - 1; i < n; j = i++) a += (p[j * 2] + p[i * 2]) * (p[j * 2 + 1] - p[i * 2 + 1]);
  return a / 2;
}
export function polyCentroid(p) {
  let cx = 0, cz = 0, a = 0; const n = p.length / 2;
  for (let i = 0, j = n - 1; i < n; j = i++) {
    const x0 = p[j * 2], z0 = p[j * 2 + 1], x1 = p[i * 2], z1 = p[i * 2 + 1];
    const f = x0 * z1 - x1 * z0; a += f; cx += (x0 + x1) * f; cz += (z0 + z1) * f;
  }
  if (Math.abs(a) < 1e-6) { let sx = 0, sz = 0; for (let i = 0; i < n; i++) { sx += p[i * 2]; sz += p[i * 2 + 1]; } return [sx / n, sz / n]; }
  return [cx / (3 * a), cz / (3 * a)];
}
export function pointInPoly(x, z, p) {
  let inside = false; const n = p.length / 2;
  for (let i = 0, j = n - 1; i < n; j = i++) {
    const xi = p[i * 2], zi = p[i * 2 + 1], xj = p[j * 2], zj = p[j * 2 + 1];
    if ((zi > z) !== (zj > z) && x < ((xj - xi) * (z - zi)) / (zj - zi) + xi) inside = !inside;
  }
  return inside;
}
export function polyBounds(p) {
  let minX = Infinity, minZ = Infinity, maxX = -Infinity, maxZ = -Infinity;
  for (let i = 0; i < p.length; i += 2) { const x = p[i], z = p[i + 1]; if (x < minX) minX = x; if (x > maxX) maxX = x; if (z < minZ) minZ = z; if (z > maxZ) maxZ = z; }
  return { minX, minZ, maxX, maxZ };
}
// Najbliższy punkt na odcinku
export function closestOnSeg(px, pz, ax, az, bx, bz, out) {
  const dx = bx - ax, dz = bz - az; const l2 = dx * dx + dz * dz;
  let t = l2 > 0 ? ((px - ax) * dx + (pz - az) * dz) / l2 : 0; t = t < 0 ? 0 : t > 1 ? 1 : t;
  out[0] = ax + dx * t; out[1] = az + dz * t; out[2] = t; return out;
}
// Przecięcie odcinków (zwraca t na pierwszym lub -1)
export function segIntersect(ax, az, bx, bz, cx, cz, dx, dz) {
  const rX = bx - ax, rZ = bz - az, sX = dx - cx, sZ = dz - cz;
  const den = rX * sZ - rZ * sX; if (Math.abs(den) < 1e-9) return -1;
  const t = ((cx - ax) * sZ - (cz - az) * sX) / den; const u = ((cx - ax) * rZ - (cz - az) * rX) / den;
  if (t >= 0 && t <= 1 && u >= 0 && u <= 1) return t; return -1;
}
// Douglas-Peucker (płaskie tablice)
export function simplifyLine(p, eps) {
  const n = p.length / 2; if (n < 3) return p.slice();
  const keep = new Uint8Array(n); keep[0] = keep[n - 1] = 1; const st = [[0, n - 1]]; const tmp = [0, 0, 0];
  while (st.length) {
    const [a, b] = st.pop(); let md = 0, mi = -1;
    for (let i = a + 1; i < b; i++) { closestOnSeg(p[i * 2], p[i * 2 + 1], p[a * 2], p[a * 2 + 1], p[b * 2], p[b * 2 + 1], tmp); const d = dist2(p[i * 2], p[i * 2 + 1], tmp[0], tmp[1]); if (d > md) { md = d; mi = i; } }
    if (mi >= 0 && md > eps * eps) { keep[mi] = 1; st.push([a, mi], [mi, b]); }
  }
  const out = []; for (let i = 0; i < n; i++) if (keep[i]) out.push(p[i * 2], p[i * 2 + 1]); return out;
}

// ---------- Siatka przestrzenna dla odcinków kolizji i obiektów ----------
export class SegGrid {
  constructor(cell = 16) { this.cell = cell; this.map = new Map(); this.segs = []; this._stamp = 0; this._marks = null; }
  key(cx, cz) { return cx * 73856093 ^ cz * 19349663; }
  add(ax, az, bx, bz, h = 10, owner = -1) {
    const id = this.segs.length; this.segs.push({ ax, az, bx, bz, h, owner });
    const c = this.cell; const x0 = Math.floor(Math.min(ax, bx) / c), x1 = Math.floor(Math.max(ax, bx) / c), z0 = Math.floor(Math.min(az, bz) / c), z1 = Math.floor(Math.max(az, bz) / c);
    for (let x = x0; x <= x1; x++) for (let z = z0; z <= z1; z++) { const k = this.key(x, z); let a = this.map.get(k); if (!a) { a = []; this.map.set(k, a); } a.push(id); }
    return id;
  }
  finalize() { this._marks = new Uint32Array(this.segs.length + 256); }
  _ensure() { if (!this._marks || this._marks.length < this.segs.length) { this._marks = new Uint32Array(this.segs.length + 4096); this._stamp = 0; } }
  // Zwraca tablicę indeksów odcinków w promieniu (bez duplikatów)
  query(x, z, r, out) {
    this._ensure(); out.length = 0; const c = this.cell; this._stamp++; if (this._stamp > 4e9) { this._stamp = 1; this._marks.fill(0); }
    const st = this._stamp; const m = this._marks;
    const x0 = Math.floor((x - r) / c), x1 = Math.floor((x + r) / c), z0 = Math.floor((z - r) / c), z1 = Math.floor((z + r) / c);
    for (let gx = x0; gx <= x1; gx++) for (let gz = z0; gz <= z1; gz++) { const a = this.map.get(this.key(gx, gz)); if (!a) continue; for (let i = 0; i < a.length; i++) { const id = a[i]; if (m[id] !== st) { m[id] = st; out.push(id); } } }
    return out;
  }
  // Promień 3D: zwraca t (0..1) pierwszego trafienia w ścianę lub 1
  raycast3(ax, ay, az, bx, by, bz) {
    this._ensure(); const len = dist(ax, az, bx, bz); if (len < 0.01) return 1; const c = this.cell; this._stamp++; const st = this._stamp; const m = this._marks;
    let best = 1; const steps = Math.ceil(len / (c * 0.5));
    for (let s = 0; s <= steps; s++) {
      const t = s / steps; const px = ax + (bx - ax) * t, pz = az + (bz - az) * t; const gx = Math.floor(px / c), gz = Math.floor(pz / c);
      for (let ox = -1; ox <= 1; ox++) for (let oz = -1; oz <= 1; oz++) {
        const a = this.map.get(this.key(gx + ox, gz + oz)); if (!a) continue;
        for (let i = 0; i < a.length; i++) { const id = a[i]; if (m[id] === st) continue; m[id] = st; const sg = this.segs[id]; const tt = segIntersect(ax, az, bx, bz, sg.ax, sg.az, sg.bx, sg.bz); if (tt >= 0 && tt < best) { const y = ay + (by - ay) * tt; if (y <= sg.h && y >= -0.1) best = tt; } }
      }
      if (best < t) break;
    }
    return best;
  }
  // Promień przecina mury? (2D, z wysokością y)
  raycast(ax, az, bx, bz, y = 1) {
    this._ensure(); const len = dist(ax, az, bx, bz); if (len < 0.01) return 1; const c = this.cell; this._stamp++; const st = this._stamp; const m = this._marks;
    let best = 1; const steps = Math.ceil(len / (c * 0.5));
    for (let s = 0; s <= steps; s++) {
      const t = s / steps; const px = ax + (bx - ax) * t, pz = az + (bz - az) * t; const gx = Math.floor(px / c), gz = Math.floor(pz / c);
      for (let ox = -1; ox <= 1; ox++) for (let oz = -1; oz <= 1; oz++) {
        const a = this.map.get(this.key(gx + ox, gz + oz)); if (!a) continue;
        for (let i = 0; i < a.length; i++) { const id = a[i]; if (m[id] === st) continue; m[id] = st; const sg = this.segs[id]; if (sg.h < y) continue; const tt = segIntersect(ax, az, bx, bz, sg.ax, sg.az, sg.bx, sg.bz); if (tt >= 0 && tt < best) best = tt; }
      }
      if (best < t) break;
    }
    return best;
  }
}

// Ogólna siatka punktowa dla dynamicznych obiektów
export class PointGrid {
  constructor(cell = 20) { this.cell = cell; this.map = new Map(); }
  clear() { this.map.clear(); }
  key(cx, cz) { return (cx + 5000) * 10007 + (cz + 5000); }
  insert(obj, x, z) { const k = this.key(Math.floor(x / this.cell), Math.floor(z / this.cell)); let a = this.map.get(k); if (!a) { a = []; this.map.set(k, a); } a.push(obj); }
  query(x, z, r, out) {
    out.length = 0; const c = this.cell; const x0 = Math.floor((x - r) / c), x1 = Math.floor((x + r) / c), z0 = Math.floor((z - r) / c), z1 = Math.floor((z + r) / c);
    for (let gx = x0; gx <= x1; gx++) for (let gz = z0; gz <= z1; gz++) { const a = this.map.get(this.key(gx, gz)); if (a) for (let i = 0; i < a.length; i++) out.push(a[i]); }
    return out;
  }
}

// Kopiec binarny dla A*
export class MinHeap {
  constructor() { this.k = []; this.v = []; }
  get size() { return this.k.length; }
  push(val, key) { const k = this.k, v = this.v; k.push(key); v.push(val); let i = k.length - 1; while (i > 0) { const p = (i - 1) >> 1; if (k[p] <= k[i]) break; [k[p], k[i]] = [k[i], k[p]]; [v[p], v[i]] = [v[i], v[p]]; i = p; } }
  pop() {
    const k = this.k, v = this.v; const top = v[0]; const lk = k.pop(), lv = v.pop();
    if (k.length) { k[0] = lk; v[0] = lv; let i = 0; const n = k.length; for (;;) { const l = 2 * i + 1, r = l + 1; let m = i; if (l < n && k[l] < k[m]) m = l; if (r < n && k[r] < k[m]) m = r; if (m === i) break; [k[m], k[i]] = [k[i], k[m]]; [v[m], v[i]] = [v[i], v[m]]; i = m; } }
    return top;
  }
}

export function formatMoney(v) { return Math.round(v).toString().replace(/\B(?=(\d{3})+(?!\d))/g, ' ') + ' zł'; }
export function formatTime(h) { const hh = Math.floor(h) % 24, mm = Math.floor((h % 1) * 60); return String(hh).padStart(2, '0') + ':' + String(mm).padStart(2, '0'); }
