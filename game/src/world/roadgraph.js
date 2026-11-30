// Graf drogowy: węzły, krawędzie, wyszukiwanie najbliższej drogi, A*
import { closestOnSeg, dist, dist2, MinHeap } from '../util.js';

export const DRIVABLE = new Set(['motorway', 'trunk', 'primary', 'secondary', 'tertiary', 'motorway_link', 'trunk_link', 'primary_link', 'secondary_link', 'tertiary_link', 'residential', 'unclassified', 'living_street', 'service', 'track']);
export const SPEED = { motorway: 33, trunk: 26, primary: 18, secondary: 15, tertiary: 13.5, residential: 11, unclassified: 12, living_street: 6, service: 6, track: 8 };
export const ROAD_RANK = { primary: 6, trunk: 6, secondary: 5, tertiary: 4, unclassified: 3, residential: 3, living_street: 2, service: 1, track: 1 };

export class RoadGraph {
  constructor(map) {
    this.map = map;
    this.nodes = []; this.edges = []; this.vToNode = new Map();
    this.cell = 25; this.grid = new Map();
    this._snapTJunctions();
    this._build();
  }
  // Łączy końce dróg leżące na innych drogach (skrzyżowania typu T)
  _snapTJunctions() {
    const { verts, roads } = this.map; const cell = 30; const g = new Map();
    const key = (x, z) => Math.floor(x / cell) * 100003 + Math.floor(z / cell);
    roads.forEach((r, ri) => { for (let k = 0; k < r.i.length - 1; k++) { const a = r.i[k], b = r.i[k + 1]; const ax = verts[a * 2], az = verts[a * 2 + 1], bx = verts[b * 2], bz = verts[b * 2 + 1]; const x0 = Math.floor(Math.min(ax, bx) / cell), x1 = Math.floor(Math.max(ax, bx) / cell), z0 = Math.floor(Math.min(az, bz) / cell), z1 = Math.floor(Math.max(az, bz) / cell); for (let x = x0; x <= x1; x++) for (let z = z0; z <= z1; z++) { const kk = x * 100003 + z; let arr = g.get(kk); if (!arr) g.set(kk, (arr = [])); arr.push([ri, k]); } } });
    const use = new Map(); for (const r of roads) for (const v of r.i) use.set(v, (use.get(v) || 0) + 1);
    const inserts = new Map(); const tmp = [0, 0, 0];
    roads.forEach((r, ri) => {
      for (const end of [0, r.i.length - 1]) {
        const v = r.i[end]; if (use.get(v) > 1) continue; const x = verts[v * 2], z = verts[v * 2 + 1];
        let best = 3.5 * 3.5, bestR = -1, bestK = -1, bx = 0, bz = 0;
        const arr = g.get(key(x, z)); if (!arr) continue;
        for (const [rj, k] of arr) { if (rj === ri) continue; const rr = roads[rj]; const a = rr.i[k], b = rr.i[k + 1]; closestOnSeg(x, z, verts[a * 2], verts[a * 2 + 1], verts[b * 2], verts[b * 2 + 1], tmp); const d = dist2(x, z, tmp[0], tmp[1]); if (d < best) { best = d; bestR = rj; bestK = k; bx = tmp[0]; bz = tmp[1]; } }
        if (bestR >= 0) { const list = inserts.get(bestR) || []; list.push({ k: bestK, x: bx, z: bz, v }); inserts.set(bestR, list); }
      }
    });
    for (const [rj, list] of inserts) {
      const r = roads[rj]; list.sort((a, b) => b.k - a.k || 0);
      for (const ins of list) {
        // wstaw istniejący wierzchołek v (przesuwamy go na drogę)
        verts[ins.v * 2] = ins.x; verts[ins.v * 2 + 1] = ins.z;
        r.i.splice(ins.k + 1, 0, ins.v);
      }
    }
  }
  _build() {
    const { verts, roads } = this.map; const use = new Map();
    for (const r of roads) for (let k = 0; k < r.i.length; k++) { const v = r.i[k]; use.set(v, (use.get(v) || 0) + (k === 0 || k === r.i.length - 1 ? 2 : 1)); }
    const nodeOf = (v) => { let n = this.vToNode.get(v); if (n === undefined) { n = this.nodes.length; this.nodes.push({ id: n, v, x: verts[v * 2], z: verts[v * 2 + 1], edges: [] }); this.vToNode.set(v, n); } return n; };
    roads.forEach((r, ri) => {
      const drive = DRIVABLE.has(r.t);
      let start = 0;
      for (let k = 1; k < r.i.length; k++) {
        if (k === r.i.length - 1 || use.get(r.i[k]) > 1) {
          const ids = r.i.slice(start, k + 1); if (ids.length >= 2) {
            const pts = new Float32Array(ids.length * 2); for (let j = 0; j < ids.length; j++) { pts[j * 2] = verts[ids[j] * 2]; pts[j * 2 + 1] = verts[ids[j] * 2 + 1]; }
            const cum = new Float32Array(ids.length); for (let j = 1; j < ids.length; j++) cum[j] = cum[j - 1] + dist(pts[j * 2 - 2], pts[j * 2 - 1], pts[j * 2], pts[j * 2 + 1]);
            if (cum[ids.length - 1] > 0.5) {
              const a = nodeOf(ids[0]), b = nodeOf(ids[ids.length - 1]);
              const e = { id: this.edges.length, a, b, pts, cum, len: cum[ids.length - 1], w: r.w, t: r.t, name: r.n || '', ow: r.ow, drive, s: r.s, road: ri };
              this.edges.push(e); this.nodes[a].edges.push(e.id); if (b !== a) this.nodes[b].edges.push(e.id);
              for (let j = 0; j < ids.length - 1; j++) this._gridAdd(e.id, j, pts[j * 2], pts[j * 2 + 1], pts[j * 2 + 2], pts[j * 2 + 3]);
            }
          }
          start = k;
        }
      }
    });
    // stopnie dla ruchu kołowego
    for (const n of this.nodes) { n.driveDeg = n.edges.filter((e) => this.edges[e].drive).length; }
  }
  _gridAdd(eid, seg, ax, az, bx, bz) {
    const c = this.cell; const x0 = Math.floor(Math.min(ax, bx) / c), x1 = Math.floor(Math.max(ax, bx) / c), z0 = Math.floor(Math.min(az, bz) / c), z1 = Math.floor(Math.max(az, bz) / c);
    for (let x = x0; x <= x1; x++) for (let z = z0; z <= z1; z++) { const k = x * 100003 + z; let a = this.grid.get(k); if (!a) this.grid.set(k, (a = [])); a.push(eid, seg); }
  }
  // Najbliższa krawędź: zwraca {edge, s, x, z, d}
  nearest(x, z, maxR = 80, filter = null) {
    const c = this.cell; const tmp = [0, 0, 0]; let best = null, bd = maxR * maxR;
    const rings = Math.ceil(maxR / c);
    const cx = Math.floor(x / c), cz = Math.floor(z / c);
    for (let r = 0; r <= rings; r++) {
      for (let gx = cx - r; gx <= cx + r; gx++) for (let gz = cz - r; gz <= cz + r; gz++) {
        if (Math.max(Math.abs(gx - cx), Math.abs(gz - cz)) !== r) continue;
        const a = this.grid.get(gx * 100003 + gz); if (!a) continue;
        for (let i = 0; i < a.length; i += 2) {
          const e = this.edges[a[i]]; if (filter && !filter(e)) continue; const j = a[i + 1]; const p = e.pts;
          closestOnSeg(x, z, p[j * 2], p[j * 2 + 1], p[j * 2 + 2], p[j * 2 + 3], tmp); const d = dist2(x, z, tmp[0], tmp[1]);
          if (d < bd) { bd = d; best = { edge: e, s: e.cum[j] + (e.cum[j + 1] - e.cum[j]) * tmp[2], x: tmp[0], z: tmp[1], d: Math.sqrt(d), seg: j }; }
        }
      }
      if (best && best.d < (r) * c) break;
    }
    return best;
  }
  // Punkt na krawędzi w odległości s od początku (dir=1) lub końca (dir=-1), z przesunięciem bocznym (w prawo wzgl. kierunku jazdy)
  pointAt(e, s, dir = 1, lateral = 0, out = {}) {
    const L = e.len; let ss = dir > 0 ? s : L - s; ss = ss < 0 ? 0 : ss > L ? L : ss;
    const cum = e.cum, p = e.pts; let j = 0; let lo = 0, hi = cum.length - 1;
    while (hi - lo > 1) { const m = (lo + hi) >> 1; if (cum[m] <= ss) lo = m; else hi = m; } j = lo;
    const segL = cum[j + 1] - cum[j] || 1; const t = (ss - cum[j]) / segL;
    const ax = p[j * 2], az = p[j * 2 + 1], bx = p[j * 2 + 2], bz = p[j * 2 + 3];
    let dx = (bx - ax) / segL, dz = (bz - az) / segL; if (dir < 0) { dx = -dx; dz = -dz; }
    // prawo względem kierunku: (-dz, dx) w układzie x=wschód,z=południe → obrót: right = (-dz, dx)?
    // forward (dx,dz); right = (-dz, dx) daje obrót o +90° (zgodnie z ruchem wskazówek przy z w dół na mapie)
    const rx = -dz, rz = dx;
    out.x = ax + (bx - ax) * t + rx * lateral; out.z = az + (bz - az) * t + rz * lateral; out.dx = dx; out.dz = dz; out.h = Math.atan2(dx, dz);
    return out;
  }
  other(e, n) { return e.a === n ? e.b : e.a; }
  // Wybór następnej krawędzi na węźle (losowo, bez zawracania jeśli się da)
  nextEdge(curEdge, node, drive = true, rnd = Math.random, bias = null) {
    const n = this.nodes[node]; const opts = [];
    for (const eid of n.edges) {
      const e = this.edges[eid]; if (drive && !e.drive) continue; if (!drive && e.t === 'motorway') continue;
      if (eid === curEdge.id && n.edges.length > 1) continue;
      if (drive && e.ow && e.a !== node) continue;
      opts.push(e);
    }
    if (!opts.length) return { edge: curEdge, dir: curEdge.a === node ? 1 : -1 };
    let e;
    if (bias) { // preferencja kierunku do celu
      let bestS = -Infinity; for (const o of opts) { const on = this.nodes[this.other(o, node)]; const s = -dist(on.x, on.z, bias[0], bias[1]) + rnd() * 60; if (s > bestS) { bestS = s; e = o; } }
    } else {
      // preferuj ważniejsze drogi
      let tot = 0; const w = opts.map((o) => { const v = drive ? (ROAD_RANK[o.t] || 1) + 1 : 1; tot += v; return v; }); let r = rnd() * tot; e = opts[opts.length - 1]; for (let i = 0; i < opts.length; i++) { r -= w[i]; if (r <= 0) { e = opts[i]; break; } }
    }
    return { edge: e, dir: e.a === node ? 1 : -1 };
  }
  nearestNode(x, z, drive = true) {
    const ne = this.nearest(x, z, 400, drive ? (e) => e.drive : null); if (!ne) return -1;
    const e = ne.edge; return ne.s < e.len / 2 ? e.a : e.b;
  }
  // A* – zwraca listę [{edge, dir}] od węzła do węzła
  astar(from, to, drive = true, maxIter = 20000) {
    if (from < 0 || to < 0) return null; if (from === to) return [];
    const N = this.nodes; const g = new Map(); const prev = new Map(); const h = new MinHeap(); const tx = N[to].x, tz = N[to].z;
    g.set(from, 0); h.push(from, 0); let it = 0;
    while (h.size && it++ < maxIter) {
      const u = h.pop(); if (u === to) break; const gu = g.get(u);
      for (const eid of N[u].edges) {
        const e = this.edges[eid]; if (drive && !e.drive) continue; if (drive && e.ow && e.a !== u) continue;
        const v = this.other(e, u); let cost = e.len; if (drive) cost /= (SPEED[e.t] || 10) / 10; if (drive && e.t === 'track') cost *= 1.6;
        const ng = gu + cost; if (!g.has(v) || ng < g.get(v)) { g.set(v, ng); prev.set(v, [u, e]); h.push(v, ng + dist(N[v].x, N[v].z, tx, tz)); }
      }
    }
    if (!prev.has(to)) return null;
    const path = []; let cur = to; while (cur !== from) { const [u, e] = prev.get(cur); path.push({ edge: e, dir: e.a === u ? 1 : -1 }); cur = u; }
    return path.reverse();
  }
  // Trasa GPS jako lista punktów
  route(x1, z1, x2, z2, drive = true) {
    const s = this.nearest(x1, z1, 300, drive ? (e) => e.drive : null), t = this.nearest(x2, z2, 300, drive ? (e) => e.drive : null);
    if (!s || !t) return null;
    if (s.edge === t.edge) return [s.x, s.z, t.x, t.z];
    let best = null, bestLen = Infinity;
    for (const sn of [s.edge.a, s.edge.b]) for (const tn of [t.edge.a, t.edge.b]) {
      const p = this.astar(sn, tn, drive, 8000); if (!p) continue; let L = 0; for (const st of p) L += st.edge.len;
      L += sn === s.edge.a ? s.s : s.edge.len - s.s; L += tn === t.edge.a ? t.s : t.edge.len - t.s;
      if (L < bestLen) { bestLen = L; best = { p, sn, tn }; }
    }
    if (!best) return null;
    const pts = [s.x, s.z]; const N = this.nodes;
    const pushEdge = (e, dir) => { const n = e.pts.length / 2; if (dir > 0) for (let i = 1; i < n; i++) pts.push(e.pts[i * 2], e.pts[i * 2 + 1]); else for (let i = n - 2; i >= 0; i--) pts.push(e.pts[i * 2], e.pts[i * 2 + 1]); };
    pts.push(N[best.sn].x, N[best.sn].z);
    for (const st of best.p) pushEdge(st.edge, st.dir);
    pts.push(t.x, t.z); return pts;
  }
}
