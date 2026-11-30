// Budowa świata gry z danych mapy (OSM lub proceduralnych)
import * as THREE from 'three';
import { getTex, textTexture } from './textures.js';
import { RoadGraph, DRIVABLE, ROAD_RANK } from './roadgraph.js';
import { SegGrid, PointGrid, polyArea, polyCentroid, pointInPoly, polyBounds, mulberry32, dist, dist2, closestOnSeg, hashStr, clamp } from '../util.js';

const TILE = 300;
const UP = new THREE.Vector3(0, 1, 0);

// Prosty akumulator geometrii
class GB {
  constructor() { this.p = []; this.n = []; this.uv = []; this.c = []; this.i = []; this.vc = 0; }
  v(x, y, z, nx, ny, nz, u, vv, r = 1, g = 1, b = 1) { this.p.push(x, y, z); this.n.push(nx, ny, nz); this.uv.push(u, vv); this.c.push(r, g, b); return this.vc++; }
  tri(a, b, c) { this.i.push(a, b, c); }
  quad(a, b, c, d) { this.i.push(a, b, c, a, c, d); }
  build() {
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(this.p, 3));
    g.setAttribute('normal', new THREE.Float32BufferAttribute(this.n, 3));
    g.setAttribute('uv', new THREE.Float32BufferAttribute(this.uv, 2));
    g.setAttribute('color', new THREE.Float32BufferAttribute(this.c, 3));
    g.setIndex(this.vc > 65535 ? new THREE.Uint32BufferAttribute(this.i, 1) : new THREE.Uint16BufferAttribute(this.i, 1));
    g.computeBoundingSphere(); g.computeBoundingBox();
    return g;
  }
}
class Chunker {
  constructor() { this.m = new Map(); }
  get(key, x, z) { const k = key + '|' + Math.floor(x / TILE) + '|' + Math.floor(z / TILE); let b = this.m.get(k); if (!b) { b = { key, gb: new GB() }; this.m.set(k, b); } return b.gb; }
  meshes(mats, opts = {}) { const out = []; for (const { key, gb } of this.m.values()) { if (!gb.vc) continue; const mesh = new THREE.Mesh(gb.build(), mats[key]); mesh.castShadow = opts.cast ?? true; mesh.receiveShadow = opts.receive ?? true; mesh.matrixAutoUpdate = false; mesh.updateMatrix(); out.push(mesh); } return out; }
}
const hex = (h) => { const c = new THREE.Color(h); return [c.r, c.g, c.b]; };
const PALETTE = {
  house: ['#f2ede2', '#efe4c8', '#e8d6b0', '#f4e9a8', '#f1d2b4', '#dcdcd6', '#d8e2c8', '#f5f5f0', '#e9c9a0', '#cfd8dc'].map(hex),
  block: ['#f0f0ea', '#e6e2d0', '#f2e6a8', '#cfe0ea', '#f0c8b0', '#dfe8d0', '#e8e8e8'].map(hex),
  old: ['#e8d8b8', '#f0e0c0', '#d8c8a8', '#e8c8a8', '#f2ecd8', '#d0d8c0', '#e8d0d8'].map(hex),
  ind: ['#c8c8c4', '#b8bcc0', '#d0ccc0', '#a8b0a8', '#c0b8b0'].map(hex),
  shop: ['#ffffff', '#f4f4f4', '#e8e8e8'].map(hex),
  brick: ['#ffffff', '#f0e8e8'].map(hex),
  garage: ['#c8c4bc', '#d8d4cc', '#a8acb0', '#b8b0a0'].map(hex),
  roofTile: ['#8e3b2b', '#a34a33', '#7a3326', '#5a4640', '#3d3c40', '#6b2e24', '#954d36'].map(hex),
  roofFlat: ['#8a8a88', '#9a9a96', '#7a7c7e', '#6e6e70'].map(hex),
  roofMetal: ['#7a8288', '#5e6e5e', '#8a4a3a', '#6a7078'].map(hex),
  field: ['#c9ad5c', '#d4b866', '#86a850', '#6f9a42', '#8a7050', '#9a7c5a', '#e0cc40', '#a8b860'].map(hex),
};

export class World {
  constructor(map, scene, settings) {
    this.map = map; this.scene = scene; this.settings = settings;
    this.group = new THREE.Group(); scene.add(this.group);
    this.walls = new SegGrid(16); this.circles = new PointGrid(16);
    this.buildingGrid = new PointGrid(40);
    this.places = {}; this.signs = []; this.doors = []; this.parkSpots = []; this.busStops = []; this.lamps = []; this.townSigns = [];
    this.nightMats = []; this.lampMats = [];
    this.rnd = mulberry32(777);
  }
  build(progress = () => {}) {
    const m = this.map;
    progress('Sieć dróg…', 0.05); this.graph = new RoadGraph(m);
    progress('Teren…', 0.15); this.buildGround(); this.buildAreas();
    progress('Budynki…', 0.3); this.buildBuildings();
    progress('Drogi…', 0.5); this.buildRoads(); this.buildRails(); this.buildWater();
    progress('Miejsca…', 0.6); this.resolvePlaces(); this.buildLandmarks();
    progress('Drzewa…', 0.75); this.buildTrees();
    progress('Latarnie…', 0.85); this.buildLamps(); this.buildParking();
    this.walls.finalize();
    progress('Gotowe', 1);
  }
  // ---------------- Teren ----------------
  buildGround() {
    const g = new THREE.PlaneGeometry(14000, 14000, 1, 1); g.rotateX(-Math.PI / 2);
    const uv = g.attributes.uv; for (let i = 0; i < uv.count; i++) uv.setXY(i, uv.getX(i) * 700, uv.getY(i) * 700);
    const t = getTex('grass');
    const mat = new THREE.MeshStandardMaterial({ map: t, color: 0xb8c8a0, roughness: 1, metalness: 0 });
    const mesh = new THREE.Mesh(g, mat); mesh.receiveShadow = true; mesh.position.y = -0.01; this.group.add(mesh); this.groundMat = mat;
  }
  buildAreas() {
    const mats = {
      field: new THREE.MeshStandardMaterial({ map: getTex('field'), vertexColors: true, roughness: 1 }),
      grass: new THREE.MeshStandardMaterial({ map: getTex('grass'), vertexColors: true, roughness: 1 }),
      forest: new THREE.MeshStandardMaterial({ map: getTex('forestFloor'), vertexColors: true, roughness: 1 }),
      dirt: new THREE.MeshStandardMaterial({ map: getTex('dirt'), vertexColors: true, roughness: 1 }),
      paved: new THREE.MeshStandardMaterial({ map: getTex('paving'), vertexColors: true, roughness: 0.9 }),
      cobble: new THREE.MeshStandardMaterial({ map: getTex('cobble'), vertexColors: true, roughness: 0.85 }),
      asphalt: new THREE.MeshStandardMaterial({ map: getTex('asphalt'), vertexColors: true, roughness: 0.85 }),
      water: new THREE.MeshStandardMaterial({ map: getTex('water'), color: 0x8fb4c0, roughness: 0.08, metalness: 0.3, vertexColors: true }),
    };
    for (const k in mats) { mats[k].polygonOffset = true; mats[k].polygonOffsetFactor = -1; mats[k].polygonOffsetUnits = -1; }
    this.areaMats = mats; this.waterMat = mats.water;
    const K = {
      farmland: ['field', 0.004, 34, null], meadow: ['grass', 0.006, 14, '#b4c890'], grass: ['grass', 0.007, 12, '#a8d088'], park: ['grass', 0.009, 12, '#98c878'], forest: ['forest', 0.005, 10, '#ffffff'],
      scrub: ['grass', 0.006, 12, '#90a870'], wetland: ['grass', 0.006, 12, '#80a080'], cemetery: ['grass', 0.009, 12, '#88b070'], orchard: ['grass', 0.007, 12, '#a0c080'], allotments: ['grass', 0.008, 12, '#b0c890'],
      industrial: ['dirt', 0.007, 10, '#b0aca4'], commercial: ['paved', 0.008, 8, '#d0d0d0'], railway: ['dirt', 0.006, 10, '#a09890'], construction: ['dirt', 0.007, 10, '#c8b090'], garages: ['asphalt', 0.012, 8, '#d0d0d0'],
      brownfield: ['dirt', 0.006, 10, '#b8a888'], farmyard: ['dirt', 0.008, 10, '#c8b8a0'], parking: ['asphalt', 0.016, 8, '#e0e0e0'], paved: ['paved', 0.018, 6, '#ffffff'], pitch: ['grass', 0.012, 10, '#70c058'], playground: ['dirt', 0.012, 8, '#d8c8a0'],
      school: ['grass', 0.008, 10, '#a8c890'], water: ['water', 0.014, 20, '#ffffff'], sand: ['dirt', 0.007, 8, '#e8d8a8'],
    };
    const builders = {}; this.waterAreas = []; this.forestAreas = []; this.parkAreas = []; this.parkingAreas = []; this.fieldAreas = [];
    for (const a of this.map.areas) {
      const def = K[a.k]; if (!def) continue; let [mk, y, sc, col] = def;
      if (a.k === 'paved' && /rynek/i.test(a.n || '')) mk = 'cobble';
      const gb = builders[mk] || (builders[mk] = new GB());
      const p = a.p; const n = p.length / 2; if (n < 3) continue;
      const contour = []; for (let i = 0; i < n; i++) contour.push(new THREE.Vector2(p[i * 2], p[i * 2 + 1]));
      let tris; try { tris = THREE.ShapeUtils.triangulateShape(contour, []); } catch (e) { continue; }
      let c = col ? hex(col) : PALETTE.field[Math.floor(this.rnd() * PALETTE.field.length)];
      const ang = this.rnd() * Math.PI; const ca = Math.cos(ang), sa = Math.sin(ang);
      const base = gb.vc;
      const v = 0.92 + this.rnd() * 0.12;
      for (let i = 0; i < n; i++) { const x = p[i * 2], z = p[i * 2 + 1]; const u = (x * ca - z * sa) / sc, vv = (x * sa + z * ca) / sc; gb.v(x, y, z, 0, 1, 0, u, vv, c[0] * v, c[1] * v, c[2] * v); }
      for (const t of tris) {
        // orientacja w górę
        const [i0, i1, i2] = t; const ax = p[i0 * 2], az = p[i0 * 2 + 1], bx = p[i1 * 2], bz = p[i1 * 2 + 1], cx = p[i2 * 2], cz = p[i2 * 2 + 1];
        const ny = (bz - az) * (cx - ax) - (bx - ax) * (cz - az);
        if (ny >= 0) gb.tri(base + i0, base + i1, base + i2); else gb.tri(base + i0, base + i2, base + i1);
      }
      const bb = polyBounds(p);
      if (a.k === 'water') this.waterAreas.push({ p, bb });
      if (a.k === 'forest') this.forestAreas.push({ p, bb, area: Math.abs(polyArea(p)) });
      if (a.k === 'park' || a.k === 'cemetery' || a.k === 'orchard') this.parkAreas.push({ p, bb, k: a.k, area: Math.abs(polyArea(p)) });
      if (a.k === 'parking') this.parkingAreas.push({ p, bb, area: Math.abs(polyArea(p)) });
      if (a.k === 'farmland') this.fieldAreas.push({ p, bb });
      if (a.k === 'paved' && /rynek/i.test(a.n || '')) this.rynekArea = { p, bb };
    }
    for (const k in builders) { const mesh = new THREE.Mesh(builders[k].build(), mats[k]); mesh.receiveShadow = true; mesh.renderOrder = -2; this.group.add(mesh); }
  }
  // ---------------- Budynki ----------------
  buildBuildings() {
    const mats = {};
    const F = { house: 'facade_house', block: 'facade_block', old: 'facade_old', ind: 'facade_ind', shop: 'facade_shop', brick: 'facade_brick', garage: 'facade_garage' };
    for (const k in F) { const t = getTex(F[k]); mats[k] = new THREE.MeshStandardMaterial({ map: t.map, emissiveMap: t.emissive, emissive: 0xffffff, emissiveIntensity: 0, vertexColors: true, roughness: 0.88 }); this.nightMats.push(mats[k]); }
    mats.roofTile = new THREE.MeshStandardMaterial({ map: getTex('roof_tiles'), vertexColors: true, roughness: 0.8 });
    mats.roofFlat = new THREE.MeshStandardMaterial({ map: getTex('roof_flat'), vertexColors: true, roughness: 0.95 });
    mats.roofMetal = new THREE.MeshStandardMaterial({ map: getTex('roof_metal'), vertexColors: true, roughness: 0.5, metalness: 0.4 });
    this.buildingMats = mats;
    const ch = new Chunker(); const R = this.rnd;
    const rynek = this._rynekGuess();
    this.buildingInfo = [];
    this.map.buildings.forEach((b, bi) => {
      let p = b.p; const n = p.length / 2; if (n < 3) return;
      if (polyArea(p) < 0) { const q = []; for (let i = n - 1; i >= 0; i--) q.push(p[i * 2], p[i * 2 + 1]); p = q; }
      const area = Math.abs(polyArea(p)); const [cx, cz] = polyCentroid(p);
      const t = b.t || 'yes'; let H = b.h || 6; const lv = b.lv || 1;
      let style = 'house';
      if (t === 'apartments' || (t === 'residential' && area > 350)) style = lv >= 4 || area > 500 ? 'block' : 'old';
      else if (['industrial', 'warehouse', 'barn', 'farm_auxiliary', 'cowshed', 'stable', 'manufacture', 'hangar', 'greenhouse', 'storage_tank', 'silo'].includes(t)) style = 'ind';
      else if (['retail', 'commercial', 'supermarket', 'kiosk'].includes(t)) style = 'shop';
      else if (['church', 'chapel', 'cathedral'].includes(t)) style = 'brick';
      else if (['garage', 'garages', 'shed', 'carport', 'roof', 'hut', 'service', 'transformer_tower'].includes(t)) style = 'garage';
      else if (['school', 'public', 'civic', 'townhall', 'office', 'train_station', 'kindergarten', 'hospital', 'government', 'college', 'transportation', 'hotel'].includes(t)) style = 'old';
      else if (t === 'yes' && area > 900) style = 'ind';
      else if (t === 'yes' && area < 30) style = 'garage';
      if (style === 'house' && rynek && dist(cx, cz, rynek[0], rynek[1]) < 140 && area > 90) style = 'old';
      if (style === 'garage') H = Math.min(H, 3);
      const pal = PALETTE[style]; const tint = pal[Math.floor(R() * pal.length)];
      const wallGB = ch.get(style, cx, cz);
      // dach
      let roof = b.roof || 'flat'; if (style === 'block' || style === 'shop' || style === 'garage') roof = 'flat';
      const obb = this._obb(p); const rect = obb.area > 0 && area / obb.area > 0.82 && n <= 8;
      if ((roof === 'gable' || roof === 'hip') && (!rect || obb.W > 14)) roof = rect ? 'hip' : 'flat';
      if (roof !== 'flat' && obb.W > 16) roof = 'flat';
      let eave = H; let roofH = 0;
      if (roof !== 'flat') { roofH = clamp(obb.W * (style === 'ind' ? 0.35 : 0.55), 1.6, 6); eave = Math.max(2.6, H - roofH * 0.6); if (H < 4) eave = H; }
      // ściany
      let cum = 0;
      for (let i = 0; i < n; i++) {
        const j = (i + 1) % n; const ax = p[i * 2], az = p[i * 2 + 1], bx = p[j * 2], bz = p[j * 2 + 1];
        const L = dist(ax, az, bx, bz); if (L < 0.05) continue; const dx = (bx - ax) / L, dz = (bz - az) / L; const nx = -dz, nz = dx;
        const u0 = cum / 12, u1 = (cum + L) / 12; cum += L;
        const vt = eave / 12;
        const sh = 0.82 + 0.18 * Math.abs(nx * 0.6 + nz * 0.8); // lekkie AO kierunkowe w kolorze
        const r = tint[0] * sh, g = tint[1] * sh, bb = tint[2] * sh;
        const a0 = wallGB.v(ax, 0, az, nx, 0, nz, u0, 0, r * 0.85, g * 0.85, bb * 0.85), b0 = wallGB.v(bx, 0, bz, nx, 0, nz, u1, 0, r * 0.85, g * 0.85, bb * 0.85);
        const b1 = wallGB.v(bx, eave, bz, nx, 0, nz, u1, vt, r, g, bb), a1 = wallGB.v(ax, eave, az, nx, 0, nz, u0, vt, r, g, bb);
        wallGB.quad(a0, b0, b1, a1);
        this.walls.add(ax, az, bx, bz, H, bi);
      }
      // dachy
      const rc = roof === 'flat' ? (style === 'ind' && R() < 0.5 ? PALETTE.roofMetal : PALETTE.roofFlat) : PALETTE.roofTile; const rcol = rc[Math.floor(R() * rc.length)];
      if (roof === 'flat') {
        const rgb = ch.get(style === 'ind' && rc === PALETTE.roofMetal ? 'roofMetal' : 'roofFlat', cx, cz);
        const contour = []; for (let i = 0; i < n; i++) contour.push(new THREE.Vector2(p[i * 2], p[i * 2 + 1]));
        let tris = []; try { tris = THREE.ShapeUtils.triangulateShape(contour, []); } catch (e) {}
        const base = rgb.vc; for (let i = 0; i < n; i++) rgb.v(p[i * 2], eave, p[i * 2 + 1], 0, 1, 0, p[i * 2] / 8, p[i * 2 + 1] / 8, rcol[0], rcol[1], rcol[2]);
        for (const t3 of tris) { const [i0, i1, i2] = t3; const ny = (p[i1 * 2 + 1] - p[i0 * 2 + 1]) * (p[i2 * 2] - p[i0 * 2]) - (p[i1 * 2] - p[i0 * 2]) * (p[i2 * 2 + 1] - p[i0 * 2 + 1]); if (ny >= 0) rgb.tri(base + i0, base + i1, base + i2); else rgb.tri(base + i0, base + i2, base + i1); }
        // attyka
        if (style === 'block' || style === 'shop' || style === 'old' || area > 200) {
          for (let i = 0; i < n; i++) { const j = (i + 1) % n; const ax = p[i * 2], az = p[i * 2 + 1], bx = p[j * 2], bz = p[j * 2 + 1]; const L = dist(ax, az, bx, bz); if (L < 0.05) continue; const nx = -(bz - az) / L, nz = (bx - ax) / L; const a0 = wallGB.v(ax, eave, az, nx, 0, nz, 0, 0.02, tint[0] * 0.8, tint[1] * 0.8, tint[2] * 0.8), b0 = wallGB.v(bx, eave, bz, nx, 0, nz, 0.01, 0.02, tint[0] * 0.8, tint[1] * 0.8, tint[2] * 0.8), b1 = wallGB.v(bx, eave + 0.5, bz, nx, 0, nz, 0.01, 0.03, tint[0] * 0.7, tint[1] * 0.7, tint[2] * 0.7), a1 = wallGB.v(ax, eave + 0.5, az, nx, 0, nz, 0, 0.03, tint[0] * 0.7, tint[1] * 0.7, tint[2] * 0.7); wallGB.quad(a0, b0, b1, a1); }
        }
      } else {
        this._pitchedRoof(ch.get(style === 'ind' ? 'roofMetal' : 'roofTile', cx, cz), wallGB, obb, eave, roofH, roof, rcol, tint);
      }
      this.buildingInfo[bi] = { cx, cz, area, H, style, p, obb, roofTop: eave + roofH };
      this.buildingGrid.insert(bi, cx, cz);
      if (style === 'brick' && /church|chapel/.test(t) && area > 150) this._churchTower(obb, H, ch);
    });
    for (const mesh of ch.meshes(mats)) this.group.add(mesh);
  }
  _rynekGuess() {
    for (const a of this.map.areas) if (/rynek/i.test(a.n || '')) return polyCentroid(a.p);
    const pts = []; for (const r of this.map.roads) if (/^rynek/i.test(r.n || '')) for (const v of r.i) pts.push(this.map.verts[v * 2], this.map.verts[v * 2 + 1]);
    if (pts.length) { let x = 0, z = 0; for (let i = 0; i < pts.length; i += 2) { x += pts[i]; z += pts[i + 1]; } return [x / (pts.length / 2), z / (pts.length / 2)]; }
    for (const p of this.map.pois) if (p.k === 'market' || p.k === 'townhall') return [p.x, p.z];
    return [0, 0];
  }
  _obb(p) {
    const n = p.length / 2; let best = null;
    for (let i = 0; i < n; i++) {
      const j = (i + 1) % n; const ex = p[j * 2] - p[i * 2], ez = p[j * 2 + 1] - p[i * 2 + 1]; const L = Math.hypot(ex, ez); if (L < 0.5) continue;
      const ux = ex / L, uz = ez / L; let mnU = Infinity, mxU = -Infinity, mnV = Infinity, mxV = -Infinity;
      for (let k = 0; k < n; k++) { const x = p[k * 2], z = p[k * 2 + 1]; const u = x * ux + z * uz, v = -x * uz + z * ux; mnU = Math.min(mnU, u); mxU = Math.max(mxU, u); mnV = Math.min(mnV, v); mxV = Math.max(mxV, v); }
      const ar = (mxU - mnU) * (mxV - mnV); if (!best || ar < best.area) best = { area: ar, ux, uz, mnU, mxU, mnV, mxV };
    }
    if (!best) return { area: 0, W: 0 };
    let { ux, uz, mnU, mxU, mnV, mxV } = best; let Lu = mxU - mnU, Lv = mxV - mnV;
    let cu = (mnU + mxU) / 2, cv = (mnV + mxV) / 2; const cx = cu * ux - cv * uz, cz = cu * uz + cv * ux;
    // oś długa = u
    let ax = ux, az = uz, L = Lu / 2, W = Lv / 2; if (Lv > Lu) { ax = -uz; az = ux; L = Lv / 2; W = Lu / 2; }
    return { area: best.area, cx, cz, ux: ax, uz: az, L, W: W * 2, hw: W };
  }
  _pitchedRoof(gb, wallGB, o, eave, rh, type, col, tint) {
    const { cx, cz, ux, uz, L, hw } = o; const vx = -uz, vz = ux; const ov = 0.45;
    const Lo = L + 0.3, Wo = hw + ov; const ye = eave - 0.25; const yr = eave + rh;
    const P = (a, b, y) => [cx + ux * a + vx * b, y, cz + uz * a + vz * b];
    const rl = type === 'hip' ? Math.max(0.3, Lo - Wo) : Lo;
    const c = [P(Lo, Wo, ye), P(-Lo, Wo, ye), P(-Lo, -Wo, ye), P(Lo, -Wo, ye)]; const r1 = P(rl, 0, yr), r2 = P(-rl, 0, yr);
    const face = (pts) => {
      const [a, b, cc] = pts; const e1 = [b[0] - a[0], b[1] - a[1], b[2] - a[2]], e2 = [cc[0] - a[0], cc[1] - a[1], cc[2] - a[2]];
      let nx = e1[1] * e2[2] - e1[2] * e2[1], ny = e1[2] * e2[0] - e1[0] * e2[2], nz = e1[0] * e2[1] - e1[1] * e2[0]; let l = Math.hypot(nx, ny, nz) || 1; nx /= l; ny /= l; nz /= l;
      let flip = ny < 0; if (flip) { nx = -nx; ny = -ny; nz = -nz; }
      const sh = 0.75 + 0.25 * Math.max(0, nx * 0.4 + ny * 0.8 + nz * 0.3);
      const idx = pts.map((q) => gb.v(q[0], q[1], q[2], nx, ny, nz, (q[0] * ux + q[2] * uz) / 4, (q[1] * 1.6 + (q[0] * vx + q[2] * vz)) / 4, col[0] * sh, col[1] * sh, col[2] * sh));
      if (idx.length === 3) { if (flip) gb.tri(idx[0], idx[2], idx[1]); else gb.tri(idx[0], idx[1], idx[2]); }
      else { if (flip) gb.quad(idx[0], idx[3], idx[2], idx[1]); else gb.quad(idx[0], idx[1], idx[2], idx[3]); }
    };
    face([c[0], c[1], r2, r1]); face([c[2], c[3], r1, r2]);
    if (type === 'hip') { face([c[3], c[0], r1]); face([c[1], c[2], r2]); }
    else {
      // szczyty ścian (trójkąty w materiale elewacji)
      for (const s of [1, -1]) {
        const a = P(s * L, hw, eave), b = P(s * L, -hw, eave), t = P(s * L, 0, yr - 0.15);
        const nx = ux * s, nz = uz * s; const i0 = wallGB.v(a[0], a[1], a[2], nx, 0, nz, 0.1, eave / 12, tint[0], tint[1], tint[2]), i1 = wallGB.v(b[0], b[1], b[2], nx, 0, nz, 0.1 + hw / 6, eave / 12, tint[0], tint[1], tint[2]), i2 = wallGB.v(t[0], t[1], t[2], nx, 0, nz, 0.1 + hw / 12, yr / 12, tint[0], tint[1], tint[2]);
        wallGB.tri(i0, i1, i2); wallGB.tri(i0, i2, i1);
      }
    }
  }
  _churchTower(o, H, ch) {
    const { cx, cz, ux, uz, L } = o; const tx = cx + ux * (L - 3), tz = cz + uz * (L - 3); const s = 3.2, th = H + 14;
    const gb = ch.get('brick', tx, tz); const col = [1, 1, 1];
    const corners = []; const vx = -uz, vz = ux; for (const [a, b] of [[s, s], [s, -s], [-s, -s], [-s, s]]) corners.push([tx + ux * a + vx * b, tz + uz * a + vz * b]);
    for (let i = 0; i < 4; i++) { const [ax, az] = corners[i], [bx, bz] = corners[(i + 1) % 4]; const Lx = dist(ax, az, bx, bz); const nx = -(bz - az) / Lx, nz = (bx - ax) / Lx; const a0 = gb.v(ax, 0, az, nx, 0, nz, 0, 0, ...col), b0 = gb.v(bx, 0, bz, nx, 0, nz, 0.5, 0, ...col), b1 = gb.v(bx, th, bz, nx, 0, nz, 0.5, th / 12, ...col), a1 = gb.v(ax, th, az, nx, 0, nz, 0, th / 12, ...col); gb.quad(a0, b0, b1, a1); this.walls.add(ax, az, bx, bz, th, -2); }
    // hełm
    const rg = ch.get('roofMetal', tx, tz); const top = [tx, th + 9, tz]; const cc = [0.35, 0.42, 0.38];
    for (let i = 0; i < 4; i++) { const [ax, az] = corners[i], [bx, bz] = corners[(i + 1) % 4]; const mx = (ax + bx) / 2 - tx, mz = (az + bz) / 2 - tz; const l = Math.hypot(mx, mz); const a = rg.v(ax, th, az, mx / l, 0.5, mz / l, 0, 0, ...cc), b = rg.v(bx, th, bz, mx / l, 0.5, mz / l, 1, 0, ...cc), t = rg.v(...top, mx / l, 0.5, mz / l, 0.5, 2, ...cc); rg.tri(a, b, t); rg.tri(a, t, b); }
    this.churchTower = { x: tx, z: tz, h: th + 9 };
  }
  // ---------------- Drogi ----------------
  buildRoads() {
    const mats = {
      asphalt: new THREE.MeshStandardMaterial({ map: getTex('asphalt'), roughness: 0.9, metalness: 0 }),
      paved: new THREE.MeshStandardMaterial({ map: getTex('paving'), roughness: 0.9 }),
      cobble: new THREE.MeshStandardMaterial({ map: getTex('cobble'), roughness: 0.85 }),
      dirt: new THREE.MeshStandardMaterial({ map: getTex('dirt'), roughness: 1 }),
      side: new THREE.MeshStandardMaterial({ map: getTex('paving'), color: 0xd8d4cc, roughness: 0.9 }),
      line: new THREE.MeshStandardMaterial({ color: 0xf2f2ee, roughness: 0.6 }),
    };
    for (const k in mats) { mats[k].polygonOffset = true; mats[k].polygonOffsetFactor = -2; mats[k].polygonOffsetUnits = -2; }
    this.roadMats = mats;
    const gbs = {}; const G = (k) => gbs[k] || (gbs[k] = new GB());
    const graph = this.graph; const built = new Uint8Array(graph.edges.length); this.builtUp = built;
    const tmpArr = [];
    // ocena zabudowy wzdłuż krawędzi
    for (const e of graph.edges) {
      let cnt = 0; const n = e.pts.length / 2; const step = Math.max(1, Math.floor(n / 4));
      for (let i = 0; i < n; i += step) { this.buildingGrid.query(e.pts[i * 2], e.pts[i * 2 + 1], 45, tmpArr); cnt += tmpArr.length; }
      if (e.len > 0) { const mid = graph.pointAt(e, e.len / 2); this.buildingGrid.query(mid.x, mid.z, 45, tmpArr); cnt += tmpArr.length; }
      built[e.id] = cnt >= 3 ? 1 : 0;
    }
    for (const e of graph.edges) {
      const rank = ROAD_RANK[e.t] || (e.drive ? 1 : 0);
      let mk = e.s === 'dirt' ? 'dirt' : e.s === 'paved' ? 'paved' : 'asphalt'; if (/^rynek/i.test(e.name) && e.s !== 'asphalt') mk = 'cobble';
      if (!e.drive && e.s !== 'dirt' && e.t !== 'cycleway') mk = 'paved';
      const y = e.drive ? 0.045 + rank * 0.003 : 0.03;
      this._ribbon(G(mk), e.pts, e.w, y, 0, mk === 'asphalt' ? 7 : 3, 1);
      // chodniki
      if (e.drive && built[e.id] && e.t !== 'track' && e.t !== 'service' && e.w >= 5) {
        const off = e.w / 2 + 1.25; this._ribbon(G('side'), e.pts, 2.3, 0.028, off, 3, 1); this._ribbon(G('side'), e.pts, 2.3, 0.028, -off, 3, 1);
      }
      // oznakowanie poziome
      if (e.drive && mk === 'asphalt' && ['primary', 'secondary', 'tertiary', 'trunk', 'primary_link', 'secondary_link'].includes(e.t) && e.w >= 6) this._markings(G('line'), e, y + 0.004);
    }
    // węzły – łatki skrzyżowań
    for (const n of graph.nodes) {
      if (n.edges.length < 2) continue; let maxW = 0, rank = -1, mk = 'asphalt', drive = false;
      for (const eid of n.edges) { const e = graph.edges[eid]; if (!e.drive && n.driveDeg > 0) continue; if (e.w > maxW) maxW = e.w; const r = ROAD_RANK[e.t] || 0; if (r > rank) { rank = r; mk = e.s === 'dirt' ? 'dirt' : e.s === 'paved' ? 'paved' : 'asphalt'; if (!e.drive && e.s !== 'dirt') mk = 'paved'; } drive = drive || e.drive; }
      const y = drive ? 0.045 + Math.max(0, rank) * 0.003 + 0.001 : 0.031; const gb = G(mk); const r = maxW / 2 * 1.02; const seg = 14;
      const c = gb.v(n.x, y, n.z, 0, 1, 0, n.x / 7, n.z / 7);
      const ids = []; for (let i = 0; i < seg; i++) { const a = (i / seg) * Math.PI * 2; const x = n.x + Math.cos(a) * r, z = n.z + Math.sin(a) * r; ids.push(gb.v(x, y, z, 0, 1, 0, x / 7, z / 7)); }
      for (let i = 0; i < seg; i++) gb.tri(c, ids[(i + 1) % seg], ids[i]);
    }
    for (const k in gbs) { const mesh = new THREE.Mesh(gbs[k].build(), mats[k]); mesh.receiveShadow = true; mesh.renderOrder = -1; this.group.add(mesh); }
  }
  _ribbon(gb, pts, w, y, offset, vScale, uRep) {
    const n = pts.length / 2; if (n < 2) return; const hw = w / 2; let cum = 0; let prevL = -1, prevR = -1;
    for (let i = 0; i < n; i++) {
      const x = pts[i * 2], z = pts[i * 2 + 1];
      let dx0 = 0, dz0 = 0, dx1 = 0, dz1 = 0;
      if (i > 0) { const l = dist(pts[i * 2 - 2], pts[i * 2 - 1], x, z) || 1; dx0 = (x - pts[i * 2 - 2]) / l; dz0 = (z - pts[i * 2 - 1]) / l; cum += l; }
      if (i < n - 1) { const l = dist(x, z, pts[i * 2 + 2], pts[i * 2 + 3]) || 1; dx1 = (pts[i * 2 + 2] - x) / l; dz1 = (pts[i * 2 + 3] - z) / l; }
      if (i === 0) { dx0 = dx1; dz0 = dz1; } if (i === n - 1) { dx1 = dx0; dz1 = dz0; }
      let tx = dx0 + dx1, tz = dz0 + dz1; let tl = Math.hypot(tx, tz); if (tl < 1e-4) { tx = dx1; tz = dz1; tl = 1; } tx /= tl; tz /= tl;
      const rx = -tz, rz = tx; const cosHalf = Math.max(0.35, rx * -dz1 + rz * dx1);
      const m = 1 / cosHalf;
      const lo = offset - hw, ro = offset + hw;
      const L = gb.v(x + rx * lo * m, y, z + rz * lo * m, 0, 1, 0, 0, cum / vScale), Rr = gb.v(x + rx * ro * m, y, z + rz * ro * m, 0, 1, 0, uRep * w / vScale, cum / vScale);
      if (prevL >= 0) gb.quad(prevL, prevR, Rr, L);
      prevL = L; prevR = Rr;
    }
  }
  _markings(gb, e, y) {
    const graph = this.graph; const na = graph.nodes[e.a], nb = graph.nodes[e.b];
    const skipA = na.edges.length >= 3 ? 8 : 0, skipB = nb.edges.length >= 3 ? 8 : 0;
    const dash = 3, gap = 5, lw = 0.13; const p = {};
    for (let s = skipA + 1; s < e.len - skipB - dash; s += dash + gap) {
      const a = graph.pointAt(e, s, 1, 0, {}), b = graph.pointAt(e, s + dash, 1, 0, {});
      const rx = -a.dz * lw, rz = a.dx * lw;
      const i0 = gb.v(a.x - rx, y, a.z - rz, 0, 1, 0, 0, 0), i1 = gb.v(a.x + rx, y, a.z + rz, 0, 1, 0, 0, 0), i2 = gb.v(b.x + rx, y, b.z + rz, 0, 1, 0, 0, 0), i3 = gb.v(b.x - rx, y, b.z - rz, 0, 1, 0, 0, 0);
      gb.quad(i0, i1, i2, i3);
    }
    // przejścia dla pieszych (zebry) przy skrzyżowaniach w zabudowie
    if (this.builtUp[e.id] && e.len > 24) for (const [node, s0] of [[na, 4.5], [nb, e.len - 7.5]]) {
      if (node.driveDeg < 3) continue;
      for (let off = -e.w / 2 + 0.6; off < e.w / 2 - 0.6; off += 1.0) {
        const a0 = graph.pointAt(e, s0, 1, off, {}), a1 = graph.pointAt(e, s0, 1, off + 0.5, {}), b1 = graph.pointAt(e, s0 + 3, 1, off + 0.5, {}), b0 = graph.pointAt(e, s0 + 3, 1, off, {});
        const i0 = gb.v(a0.x, y, a0.z, 0, 1, 0, 0, 0), i1 = gb.v(a1.x, y, a1.z, 0, 1, 0, 0, 0), i2 = gb.v(b1.x, y, b1.z, 0, 1, 0, 0, 0), i3 = gb.v(b0.x, y, b0.z, 0, 1, 0, 0, 0);
        gb.quad(i0, i1, i2, i3);
      }
    }
    // linie krawędziowe (drogi główne)
    if (e.t === 'primary' || e.t === 'trunk' || e.t === 'secondary') {
      const pts = e.pts; this._ribbon(gb, pts, 0.14, y, e.w / 2 - 0.35, 10, 0); this._ribbon(gb, pts, 0.14, y, -(e.w / 2 - 0.35), 10, 0);
    }
  }
  buildRails() {
    if (!this.map.rails.length) return; const gb = new GB(); const rails = new GB();
    for (const r of this.map.rails) {
      this._ribbon(gb, r.p, 3.2, 0.07, 0, 2.6, 0.8);
      this._ribbon(rails, r.p, 0.09, 0.2, 0.72, 10, 0); this._ribbon(rails, r.p, 0.09, 0.2, -0.72, 10, 0);
    }
    const m = new THREE.Mesh(gb.build(), new THREE.MeshStandardMaterial({ map: getTex('railbed'), roughness: 1, polygonOffset: true, polygonOffsetFactor: -3, polygonOffsetUnits: -3 })); m.receiveShadow = true; this.group.add(m);
    const m2 = new THREE.Mesh(rails.build(), new THREE.MeshStandardMaterial({ color: 0x9a9ca0, metalness: 0.8, roughness: 0.35 })); this.group.add(m2);
    this.railLines = this.map.rails.map((r) => r.p);
  }
  buildWater() {
    const gb = new GB(); this.waterLines = [];
    for (const w of this.map.waterways) { this._ribbon(gb, w.p, Math.max(1.4, w.w), 0.013, 0, 8, 1); this.waterLines.push({ p: w.p, w: w.w }); }
    if (gb.vc) { const m = new THREE.Mesh(gb.build(), this.waterMat); m.receiveShadow = true; m.renderOrder = -2; this.group.add(m); }
  }
  // ---------------- Miejsca ważne dla rozgrywki ----------------
  resolvePlaces() {
    const P = this.places; const pois = this.map.pois; const rynek = this._rynekGuess(); this.rynek = rynek;
    P.rynek = { x: rynek[0], z: rynek[1], name: 'Rynek', kind: 'market' };
    const used = new Set();
    const brandFind = (re, kinds) => pois.filter((p) => (kinds ? kinds.includes(p.k) : true) && (re ? re.test(p.n + ' ' + p.b) : true));
    const take = (key, list, label) => {
      if (!list.length) return null; list.sort((a, b) => dist(a.x, a.z, rynek[0], rynek[1]) - dist(b.x, b.z, rynek[0], rynek[1]));
      const p = list.find((q) => !used.has(q)) || list[0]; used.add(p);
      P[key] = { x: p.x, z: p.z, name: label || p.n || key, brand: p.b, bi: p.bi, kind: p.k }; return P[key];
    };
    take('zabka', brandFind(/żabka|zabka/i), 'Żabka');
    take('biedronka', brandFind(/biedronka/i), 'Biedronka');
    take('dino', brandFind(/dino/i), 'Dino');
    take('fuel', brandFind(null, ['fuel']), 'Stacja paliw');
    take('police', brandFind(null, ['police']), 'Komisariat Policji');
    take('church', brandFind(null, ['church']), 'Kościół');
    take('school', brandFind(null, ['school']), 'Szkoła');
    take('station', brandFind(null, ['station']), 'Dworzec PKP');
    take('clinic', brandFind(null, ['clinic', 'pharmacy']), 'Przychodnia');
    take('townhall', brandFind(null, ['townhall']), 'Urząd Miejski');
    take('post', brandFind(null, ['post']), 'Poczta');
    take('cemetery', brandFind(null, ['cemetery']), 'Cmentarz');
    take('carrepair', brandFind(null, ['car_repair']), 'Warsztat');
    take('fastfood', brandFind(null, ['fast_food', 'restaurant', 'pub', 'cafe']), 'Kebab');
    take('sport', brandFind(null, ['sport']), 'Stadion');
    take('firestation', brandFind(null, ['fire_station']), 'OSP');
    take('lidl', brandFind(/lidl|netto|stokrotka|lewiatan|delikatesy|polo|groszek|top market|abc|carrefour/i, ['supermarket', 'convenience']), null);
    // brakujące – przypisz do istniejących budynków przy głównej drodze
    const need = [['zabka', 'Żabka', [60, 260], 'shop'], ['biedronka', 'Biedronka', [500, 3500], 'shop'], ['dino', 'Dino', [400, 2500], 'shop'], ['fuel', 'Stacja paliw', [40, 500], 'shop'], ['police', 'Komisariat Policji', [100, 900], 'old'], ['church', 'Kościół', [200, 2000], 'brick'], ['school', 'Szkoła', [500, 5000], 'old'], ['clinic', 'Przychodnia', [100, 1500], 'old'], ['carrepair', 'Warsztat', [80, 1500], 'ind'], ['fastfood', 'Kebab', [40, 300], 'shop'], ['station', 'Dworzec PKP', [80, 1500], 'old'], ['townhall', 'Urząd Miejski', [150, 2500], 'old'], ['post', 'Poczta', [60, 900], 'old']];
    const taken = new Set(Object.values(P).map((q) => q.bi).filter((v) => v != null));
    for (const [key, label, [amin, amax]] of need) {
      if (P[key]) continue; let best = -1, bs = Infinity;
      this.buildingInfo.forEach((b, bi) => {
        if (!b || taken.has(bi) || b.area < amin || b.area > amax) return;
        const ne = this.graph.nearest(b.cx, b.cz, 60, (e) => e.drive && (ROAD_RANK[e.t] || 0) >= 3); if (!ne) return;
        const d = dist(b.cx, b.cz, rynek[0], rynek[1]); const s = d * (key === 'biedronka' || key === 'dino' ? 0.6 : 1) + ne.d * 6 + (key === 'station' && this.railLines ? this._distToRail(b.cx, b.cz) * 4 : 0);
        if (s < bs) { bs = s; best = bi; }
      });
      if (best >= 0) { taken.add(best); const b = this.buildingInfo[best]; P[key] = { x: b.cx, z: b.cz, name: label, bi: best, kind: key, synthetic: true }; }
    }
    // drzwi (wejście od strony drogi)
    for (const key in P) { const pl = P[key]; this._door(pl); }
    // osiedle (skupisko bloków), strefa przemysłowa
    let bx = 0, bz = 0, bn = 0, ix = 0, iz = 0, inn = 0, best = null;
    this.buildingInfo.forEach((b) => { if (!b) return; if (b.style === 'block') { bx += b.cx; bz += b.cz; bn++; } if (b.style === 'ind' && b.area > 600) { ix += b.cx * b.area; iz += b.cz * b.area; inn += b.area; } });
    if (bn) { const c = [bx / bn, bz / bn]; let bb = null, bd = Infinity; this.buildingInfo.forEach((b, i) => { if (b && b.style === 'block') { const d = dist(b.cx, b.cz, c[0], c[1]); if (d < bd) { bd = d; bb = b; } } }); P.osiedle = { x: bb.cx, z: bb.cz, name: 'Osiedle', kind: 'osiedle' }; this._door(P.osiedle, 30); }
    else P.osiedle = { x: rynek[0] + 250, z: rynek[1] + 40, name: 'Osiedle' };
    if (inn) { let c = [ix / inn, iz / inn]; let bb = null, bd = Infinity; this.buildingInfo.forEach((b) => { if (b && b.style === 'ind' && b.area > 400) { const d = dist(b.cx, b.cz, c[0], c[1]); if (d < bd) { bd = d; bb = b; } } }); P.industrial = { x: bb.cx, z: bb.cz, name: 'Strefa przemysłowa', kind: 'industrial' }; this._door(P.industrial, 40); }
    else P.industrial = { x: rynek[0] - 300, z: rynek[1] - 300, name: 'Strefa przemysłowa' };
    // obszar zabudowany – promień miasta
    const ds = this.buildingInfo.filter(Boolean).map((b) => dist(b.cx, b.cz, rynek[0], rynek[1])).sort((a, b) => a - b);
    this.townRadius = clamp(ds[Math.floor(ds.length * 0.7)] || 900, 500, 1500);
    // nazwy ulic z mapy
    this.streetNames = [...new Set(this.graph.edges.map((e) => e.name).filter(Boolean))];
  }
  _distToRail(x, z) { let b = Infinity; const t = [0, 0, 0]; for (const p of this.railLines || []) for (let i = 0; i < p.length - 2; i += 2) { closestOnSeg(x, z, p[i], p[i + 1], p[i + 2], p[i + 3], t); b = Math.min(b, dist(x, z, t[0], t[1])); } return b; }
  _door(pl, maxR = 120) {
    const ne = this.graph.nearest(pl.x, pl.z, maxR, (e) => e.drive) || this.graph.nearest(pl.x, pl.z, 300);
    if (pl.bi != null && this.buildingInfo[pl.bi]) {
      const b = this.buildingInfo[pl.bi]; const p = b.p; const n = p.length / 2; let best = null, bd = Infinity; const tx = ne ? ne.x : pl.x, tz = ne ? ne.z : pl.z;
      for (let i = 0; i < n; i++) { const j = (i + 1) % n; const ax = p[i * 2], az = p[i * 2 + 1], bx2 = p[j * 2], bz2 = p[j * 2 + 1]; const L = dist(ax, az, bx2, bz2); if (L < 2.5) continue; const mx = (ax + bx2) / 2, mz = (az + bz2) / 2; const d = dist(mx, mz, tx, tz) - L * 0.15; if (d < bd) { bd = d; best = { mx, mz, nx: -(bz2 - az) / L, nz: (bx2 - ax) / L, L, ax, az, bx: bx2, bz: bz2 }; } }
      if (best) { pl.door = { x: best.mx + best.nx * 1.6, z: best.mz + best.nz * 1.6, nx: best.nx, nz: best.nz }; pl.wall = best; pl.h = b.H; return; }
    }
    if (ne) { const dx = pl.x - ne.x, dz = pl.z - ne.z; const l = Math.hypot(dx, dz) || 1; pl.door = { x: pl.x - (dx / l) * 2, z: pl.z - (dz / l) * 2, nx: -dx / l, nz: -dz / l }; }
    else pl.door = { x: pl.x, z: pl.z + 3, nx: 0, nz: 1 };
  }
  buildLandmarks() {
    const P = this.places; const R = this.rnd;
    const SIGN = {
      zabka: ['Żabka', '#2e8b3a', '#ffffff'], biedronka: ['Biedronka', '#d81e28', '#ffe14a'], dino: ['Dino', '#e3262f', '#ffffff'], police: ['POLICJA', '#1d3f8f', '#ffffff'],
      fuel: ['STACJA PALIW', '#d8202a', '#ffffff'], clinic: ['PRZYCHODNIA', '#ffffff', '#1a7a3a'], post: ['POCZTA', '#e30613', '#ffd200'], fastfood: ['KEBAB • PIZZA', '#f4a21a', '#3a1a08'],
      carrepair: ['WARSZTAT U HEŃKA', '#2a2a2a', '#ffcc00'], townhall: ['URZĄD MIEJSKI', '#f4f0e0', '#202020'], school: ['SZKOŁA PODSTAWOWA', '#f4f0e0', '#202020'], station: ['WOŁCZYN', '#1c3f78', '#ffffff'], lidl: [null, '#1c4f9f', '#ffffff'], firestation: ['OSP', '#c81818', '#ffffff'],
    };
    const signMeshes = [];
    for (const key in SIGN) {
      const pl = P[key]; if (!pl || !pl.wall) continue; let [txt, bg, fg] = SIGN[key]; if (!txt) txt = pl.name || 'SKLEP';
      const w = pl.wall; const L = Math.min(w.L * 0.8, txt.length * 0.75 + 2); const h = 1.1;
      const t = textTexture(txt, { bg, fg, w: 512, h: 128 }); const mat = new THREE.MeshBasicMaterial({ map: t, toneMapped: false });
      const mesh = new THREE.Mesh(new THREE.PlaneGeometry(L, h), mat); const y = Math.min((pl.h || 5) - 0.8, 4.2);
      mesh.position.set(w.mx + w.nx * 0.08, Math.max(2.8, y), w.mz + w.nz * 0.08); mesh.rotation.y = Math.atan2(w.nx, w.nz); this.group.add(mesh); signMeshes.push(mesh); this.signs.push({ key, mesh });
    }
    // Rynek: fontanna, ławki, drzewa
    const [rx, rz] = this.rynek;
    if (this.rynekArea || this.map.roads.some((r) => /^rynek/i.test(r.n))) {
      const stone = new THREE.MeshStandardMaterial({ color: 0xb8b0a0, roughness: 0.9 });
      const f = new THREE.Group();
      const basin = new THREE.Mesh(new THREE.CylinderGeometry(3.2, 3.4, 0.7, 24), stone); basin.position.y = 0.35; f.add(basin);
      const water = new THREE.Mesh(new THREE.CylinderGeometry(2.9, 2.9, 0.1, 24), new THREE.MeshStandardMaterial({ color: 0x4a7a90, roughness: 0.05, metalness: 0.4 })); water.position.y = 0.62; f.add(water);
      const col = new THREE.Mesh(new THREE.CylinderGeometry(0.35, 0.5, 2.4, 10), stone); col.position.y = 1.4; f.add(col);
      const bowl = new THREE.Mesh(new THREE.CylinderGeometry(1.1, 0.4, 0.4, 16), stone); bowl.position.y = 2.6; f.add(bowl);
      f.position.set(rx, 0, rz); f.traverse((o) => { o.castShadow = o.receiveShadow = true; }); this.group.add(f); this.circles.insert([rx, rz, 3.4], rx, rz); this.fountain = f;
    }
    // Stacja paliw: wiata i dystrybutory
    if (P.fuel) {
      const d = P.fuel.door; const ne = this.graph.nearest(d.x, d.z, 60, (e) => e.drive);
      let cx = d.x + d.nx * 9, cz = d.z + d.nz * 9; if (ne && dist(cx, cz, ne.x, ne.z) < ne.edge.w / 2 + 6) { cx = (d.x + ne.x) / 2; cz = (d.z + ne.z) / 2; }
      const g = new THREE.Group(); const roofM = new THREE.MeshStandardMaterial({ color: 0xf4f4f4, roughness: 0.5 }); const red = new THREE.MeshStandardMaterial({ color: 0xd8202a, roughness: 0.5 });
      const roof = new THREE.Mesh(new THREE.BoxGeometry(14, 0.8, 9), roofM); roof.position.y = 5.2; g.add(roof);
      const band = new THREE.Mesh(new THREE.BoxGeometry(14.1, 0.35, 9.1), red); band.position.y = 5.0; g.add(band);
      const poleM = new THREE.MeshStandardMaterial({ color: 0xdddddd, metalness: 0.5, roughness: 0.4 });
      for (const [a, b] of [[-5, -3], [5, -3], [-5, 3], [5, 3]]) { const pl = new THREE.Mesh(new THREE.BoxGeometry(0.4, 5, 0.4), poleM); pl.position.set(a, 2.5, b); g.add(pl); }
      const pumpM = new THREE.MeshStandardMaterial({ color: 0x2a2a30, roughness: 0.5 });
      const ang = Math.atan2(d.nx, d.nz);
      g.position.set(cx, 0, cz); g.rotation.y = ang; g.traverse((o) => { o.castShadow = true; o.receiveShadow = true; });
      for (const [a, b] of [[-2.5, 0], [2.5, 0]]) { const pump = new THREE.Mesh(new THREE.BoxGeometry(1, 1.8, 0.6), pumpM); pump.position.set(a, 0.9, b); pump.castShadow = true; g.add(pump); const top = new THREE.Mesh(new THREE.BoxGeometry(1.05, 0.3, 0.65), red); top.position.set(a, 1.85, b); g.add(top); }
      this.group.add(g); g.updateMatrixWorld();
      for (const [a, b] of [[-5, -3], [5, -3], [-5, 3], [5, 3], [-2.5, 0], [2.5, 0]]) { const v = new THREE.Vector3(a, 0, b).applyMatrix4(g.matrixWorld); this.circles.insert([v.x, v.z, a === -2.5 || a === 2.5 ? 0.7 : 0.35], v.x, v.z); }
      P.fuel.pump = { x: cx, z: cz };
    }
    // Wiaty przystankowe
    const shelterM = new THREE.MeshStandardMaterial({ color: 0x6a8aa0, roughness: 0.3, metalness: 0.3, transparent: true, opacity: 0.55 }); const frameM = new THREE.MeshStandardMaterial({ color: 0x3a3a3a, metalness: 0.6, roughness: 0.4 });
    const stopPois = this.map.pois.filter((p) => p.k === 'bus_stop');
    let stops = stopPois.map((p) => ({ x: p.x, z: p.z, n: p.n }));
    if (!stops.length) { // wygeneruj przystanki przy drogach głównych
      for (const e of this.graph.edges) { if (!['primary', 'secondary', 'tertiary'].includes(e.t) || e.len < 120) continue; const pt = this.graph.pointAt(e, e.len / 2); if (stops.every((s) => dist(s.x, s.z, pt.x, pt.z) > 350)) stops.push({ x: pt.x, z: pt.z, n: (e.name || 'Przystanek').replace(/^ul\. /, '') }); }
    }
    for (const s of stops.slice(0, 40)) {
      const ne = this.graph.nearest(s.x, s.z, 40, (e) => e.drive); if (!ne) continue; const pt = this.graph.pointAt(ne.edge, ne.s, 1, 0);
      const side = ((s.x - ne.x) * -pt.dz + (s.z - ne.z) * pt.dx) >= 0 ? 1 : -1; const off = ne.edge.w / 2 + 2.6;
      const x = ne.x + -pt.dz * off * side, z = ne.z + pt.dx * off * side; if (this.insideBuilding(x, z)) continue;
      const g = new THREE.Group(); const back = new THREE.Mesh(new THREE.BoxGeometry(3.6, 2.2, 0.06), shelterM); back.position.set(0, 1.3, -0.7); g.add(back);
      const roof = new THREE.Mesh(new THREE.BoxGeometry(3.8, 0.1, 1.7), frameM); roof.position.set(0, 2.45, 0); g.add(roof);
      for (const a of [-1.8, 1.8]) { const p = new THREE.Mesh(new THREE.BoxGeometry(0.08, 2.45, 0.08), frameM); p.position.set(a, 1.22, -0.7); g.add(p); }
      const bench = new THREE.Mesh(new THREE.BoxGeometry(2.6, 0.08, 0.45), new THREE.MeshStandardMaterial({ color: 0x8a6a40 })); bench.position.set(0, 0.5, -0.4); g.add(bench);
      const sign = new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.03, 2.6), frameM); sign.position.set(2.3, 1.3, 0.3); g.add(sign);
      const plate = new THREE.Mesh(new THREE.BoxGeometry(0.5, 0.5, 0.04), new THREE.MeshStandardMaterial({ color: 0xffd400 })); plate.position.set(2.3, 2.5, 0.3); g.add(plate);
      g.position.set(x, 0, z); g.rotation.y = Math.atan2(-(-pt.dz * side), -(pt.dx * side)); g.traverse((o) => { o.castShadow = true; });
      this.group.add(g); this.circles.insert([x, z, 1.2], x, z);
      this.busStops.push({ x, z, rx: ne.x + -pt.dz * (ne.edge.w / 4) * side, rz: ne.z + pt.dx * (ne.edge.w / 4) * side, edge: ne.edge, s: ne.s, name: s.n || 'Przystanek' });
    }
    // Tablice miejscowości „Wołczyn” na wjazdach
    const tR = this.townRadius + 40; const signT = textTexture('Wołczyn', { bg: '#ffffff', fg: '#111111', border: '#111111', w: 512, h: 160, font: 'Arial' });
    const signMat = new THREE.MeshStandardMaterial({ map: signT, roughness: 0.6 }); const poleM2 = new THREE.MeshStandardMaterial({ color: 0x888888, metalness: 0.6 });
    for (const e of this.graph.edges) {
      if (!['primary', 'secondary', 'tertiary', 'trunk'].includes(e.t)) continue;
      for (let s = 0; s < e.len - 5; s += 5) {
        const a = this.graph.pointAt(e, s), b = this.graph.pointAt(e, s + 5); const da = dist(a.x, a.z, rx, rz), db = dist(b.x, b.z, rx, rz);
        if ((da - tR) * (db - tR) <= 0) {
          if (this.townSigns.some((t) => dist(t.x, t.z, a.x, a.z) < 150)) continue;
          const out = db > da ? 1 : -1; const side = 1; const off = e.w / 2 + 1.5; const x = a.x + -a.dz * off * side * out, z = a.z + a.dx * off * side * out;
          const g = new THREE.Group(); const board = new THREE.Mesh(new THREE.BoxGeometry(2.2, 0.7, 0.05), signMat); board.position.y = 2.1; g.add(board);
          const pole = new THREE.Mesh(new THREE.CylinderGeometry(0.04, 0.04, 2.1), poleM2); pole.position.y = 1.05; g.add(pole);
          g.position.set(x, 0, z); g.rotation.y = Math.atan2(a.dx * -out, a.dz * -out); this.group.add(g); this.townSigns.push({ x, z }); this.circles.insert([x, z, 0.2], x, z);
        }
      }
    }
    // Tablica przy dworcu (peron)
  }
  // ---------------- Drzewa ----------------
  buildTrees() {
    const R = mulberry32(4242); const pts = []; const q = this.settings.treeDensity ?? 1;
    const okSpot = (x, z, clear = 2.2) => { const ne = this.graph.nearest(x, z, 14); if (ne && ne.d < ne.edge.w / 2 + clear) return false; if (this.insideBuilding(x, z, 2.5)) return false; return true; };
    const T = this.map.trees; for (let i = 0; i < T.length; i += 2) if (okSpot(T[i], T[i + 1], 1.2)) pts.push([T[i], T[i + 1], R() < 0.2 ? 1 : 0, 0.8 + R() * 0.6]);
    let forestBudget = Math.floor(16000 * q);
    for (const f of this.forestAreas) {
      const sp = 8.5 / Math.sqrt(q); const { minX, minZ, maxX, maxZ } = f.bb; const cnt = ((maxX - minX) * (maxZ - minZ)) / (sp * sp); if (cnt > forestBudget * 2) continue;
      for (let x = minX; x < maxX; x += sp) for (let z = minZ; z < maxZ; z += sp) {
        if (forestBudget <= 0) break; const px = x + (R() - 0.5) * sp * 0.9, pz = z + (R() - 0.5) * sp * 0.9; if (!pointInPoly(px, pz, f.p)) continue; if (!okSpot(px, pz, 2.5)) continue;
        pts.push([px, pz, R() < 0.55 ? 1 : 0, 0.9 + R() * 0.7]); forestBudget--;
      }
    }
    for (const a of this.parkAreas) {
      const sp = a.k === 'orchard' ? 7 : a.k === 'cemetery' ? 14 : 13; const { minX, minZ, maxX, maxZ } = a.bb; if ((maxX - minX) * (maxZ - minZ) > 400000) continue;
      for (let x = minX; x < maxX; x += sp) for (let z = minZ; z < maxZ; z += sp) { const px = x + (a.k === 'orchard' ? 0 : (R() - 0.5) * sp * 0.8), pz = z + (a.k === 'orchard' ? 0 : (R() - 0.5) * sp * 0.8); if (!pointInPoly(px, pz, a.p) || !okSpot(px, pz, 2)) continue; pts.push([px, pz, a.k === 'cemetery' && R() < 0.4 ? 1 : 0, a.k === 'orchard' ? 0.55 : 0.8 + R() * 0.6]); }
    }
    // ogrody przy domach + szpalery wzdłuż dróg
    this.buildingInfo.forEach((b) => { if (!b || b.style !== 'house') return; if (R() > 0.55 * q) return; for (let k = 0; k < 2; k++) { const a = R() * Math.PI * 2, d = Math.sqrt(b.area) * 0.7 + 4 + R() * 6; const x = b.cx + Math.cos(a) * d, z = b.cz + Math.sin(a) * d; if (okSpot(x, z, 2.5)) pts.push([x, z, R() < 0.3 ? 1 : 0, 0.6 + R() * 0.6]); } });
    for (const e of this.graph.edges) { if (!e.drive || this.builtUp[e.id] || !['primary', 'secondary', 'tertiary'].includes(e.t)) continue; for (let s = 10; s < e.len; s += 14 + R() * 20) { if (R() < 0.45) continue; const side = R() < 0.5 ? 1 : -1; const pt = this.graph.pointAt(e, s, 1, (e.w / 2 + 3.5) * side); if (okSpot(pt.x, pt.z, 2)) pts.push([pt.x, pt.z, 0, 0.9 + R() * 0.6]); } }
    this.treeCount = pts.length;
    // geometrie
    const trunkG = new THREE.CylinderGeometry(0.16, 0.26, 3, 6); trunkG.translate(0, 1.5, 0);
    const crownG = new THREE.IcosahedronGeometry(2.4, 1); crownG.translate(0, 4.6, 0); this._jitter(crownG, 0.35, 5);
    const coneG = new THREE.ConeGeometry(1.9, 7.5, 7); coneG.translate(0, 5.4, 0); const cone2 = new THREE.ConeGeometry(1.4, 4.5, 7); cone2.translate(0, 8.2, 0);
    const trunkM = new THREE.MeshStandardMaterial({ color: 0x5a4434, roughness: 1 });
    const leafM = new THREE.MeshStandardMaterial({ color: 0x5f8a3c, roughness: 0.9, flatShading: true });
    const pineM = new THREE.MeshStandardMaterial({ color: 0x3c5c34, roughness: 0.95, flatShading: true });
    this.leafMat = leafM; this.pineMat = pineM;
    const tiles = new Map(); for (const p of pts) { const k = Math.floor(p[0] / 400) + ',' + Math.floor(p[1] / 400); let a = tiles.get(k); if (!a) tiles.set(k, (a = [])); a.push(p); }
    const m4 = new THREE.Matrix4(), q4 = new THREE.Quaternion(), s3 = new THREE.Vector3(), p3 = new THREE.Vector3(), col = new THREE.Color();
    for (const list of tiles.values()) {
      const dec = list.filter((p) => p[2] === 0), con = list.filter((p) => p[2] === 1);
      const mk = (geo, mat, arr, colorize) => { if (!arr.length) return; const im = new THREE.InstancedMesh(geo, mat, arr.length); arr.forEach((p, i) => { q4.setFromAxisAngle(UP, R() * 6.28); s3.set(p[3], p[3] * (0.85 + R() * 0.3), p[3]); p3.set(p[0], 0, p[1]); m4.compose(p3, q4, s3); im.setMatrixAt(i, m4); if (colorize) { col.setHSL(0.22 + R() * 0.08, 0.35 + R() * 0.2, 0.75 + R() * 0.3); im.setColorAt(i, col); } }); im.castShadow = true; im.receiveShadow = true; im.computeBoundingSphere(); this.group.add(im); };
      mk(trunkG, trunkM, list, false); mk(crownG, leafM, dec, true); mk(coneG, pineM, con, true); mk(cone2, pineM, con, true);
    }
    for (const p of pts) this.circles.insert([p[0], p[1], 0.35 * p[3]], p[0], p[1]);
  }
  _jitter(g, amt, seed) { const r = mulberry32(seed); const pa = g.attributes.position; const map = new Map(); for (let i = 0; i < pa.count; i++) { const k = pa.getX(i).toFixed(2) + pa.getY(i).toFixed(2) + pa.getZ(i).toFixed(2); let d = map.get(k); if (!d) map.set(k, (d = [(r() - 0.5) * amt, (r() - 0.5) * amt, (r() - 0.5) * amt])); pa.setXYZ(i, pa.getX(i) + d[0], pa.getY(i) + d[1], pa.getZ(i) + d[2]); } g.computeVertexNormals(); }
  // ---------------- Latarnie ----------------
  buildLamps() {
    const pts = []; const R = this.rnd;
    for (const e of this.graph.edges) {
      if (!e.drive || !this.builtUp[e.id] || e.t === 'track' || e.t === 'service') continue;
      const na = this.graph.nodes[e.a], nb = this.graph.nodes[e.b]; const sp = e.t === 'residential' ? 38 : 32;
      for (let s = 10; s < e.len - 6; s += sp) {
        const side = (Math.floor(s / sp) % 2 ? 1 : -1) * (e.t === 'primary' ? 1 : 1); const pt = this.graph.pointAt(e, s, 1, (e.w / 2 + 2.55) * side);
        if (this.insideBuilding(pt.x, pt.z, 1)) continue; if (pts.some((p) => dist2(p[0], p[1], pt.x, pt.z) < 225)) continue;
        pts.push([pt.x, pt.z, Math.atan2(pt.dx, pt.dz) + (side > 0 ? Math.PI / 2 : -Math.PI / 2)]);
      }
    }
    if (!pts.length) return; this.lamps = pts;
    const poleG = new THREE.CylinderGeometry(0.07, 0.11, 7, 6); poleG.translate(0, 3.5, 0);
    const armG = new THREE.BoxGeometry(0.08, 0.08, 1.6); armG.translate(0, 7, 0.75);
    const headG = new THREE.BoxGeometry(0.35, 0.14, 0.7); headG.translate(0, 6.95, 1.5);
    const poleM = new THREE.MeshStandardMaterial({ color: 0x6a6e70, metalness: 0.6, roughness: 0.5 });
    const headM = new THREE.MeshStandardMaterial({ color: 0x333333, emissive: 0xffd8a0, emissiveIntensity: 0 }); this.lampMats.push(headM);
    const mk = (g, m, cast) => { const im = new THREE.InstancedMesh(g, m, pts.length); const m4 = new THREE.Matrix4(); const q = new THREE.Quaternion(); const one = new THREE.Vector3(1, 1, 1); pts.forEach((p, i) => { q.setFromAxisAngle(UP, p[2]); m4.compose(new THREE.Vector3(p[0], 0, p[1]), q, one); im.setMatrixAt(i, m4); }); im.castShadow = cast; im.computeBoundingSphere(); this.group.add(im); return im; };
    mk(poleG, poleM, true); mk(armG, poleM, true); mk(headG, headM, false);
    // plamy światła na ziemi i poświata
    const poolG = new THREE.PlaneGeometry(13, 13); poolG.rotateX(-Math.PI / 2);
    const poolM = new THREE.MeshBasicMaterial({ map: getTex('lightPool'), transparent: true, opacity: 0, depthWrite: false, blending: THREE.AdditiveBlending, polygonOffset: true, polygonOffsetFactor: -4 });
    const pools = new THREE.InstancedMesh(poolG, poolM, pts.length); const m4 = new THREE.Matrix4(); const glowPos = [];
    pts.forEach((p, i) => { const hx = p[0] + Math.sin(p[2]) * 1.5, hz = p[1] + Math.cos(p[2]) * 1.5; m4.makeTranslation(hx, 0.08, hz); pools.setMatrixAt(i, m4); glowPos.push(hx, 6.85, hz); });
    pools.computeBoundingSphere(); pools.renderOrder = 1; this.group.add(pools); this.poolMat = poolM;
    const gg = new THREE.BufferGeometry(); gg.setAttribute('position', new THREE.Float32BufferAttribute(glowPos, 3));
    const glowM = new THREE.PointsMaterial({ map: getTex('glow'), size: 2.6, color: 0xffd8a0, transparent: true, opacity: 0, depthWrite: false, blending: THREE.AdditiveBlending, sizeAttenuation: true });
    const glow = new THREE.Points(gg, glowM); this.group.add(glow); this.glowMat = glowM;
    for (const p of pts) this.circles.insert([p[0], p[1], 0.18], p[0], p[1]);
  }
  // Miejsca parkingowe dla zaparkowanych aut
  buildParking() {
    const R = mulberry32(99); const spots = this.parkSpots;
    for (const a of this.parkingAreas) {
      if (a.area < 150 || a.area > 20000) continue; const { minX, minZ, maxX, maxZ } = a.bb; const ang = this._obb(a.p); const ux = ang.ux || 1, uz = ang.uz || 0;
      for (let x = minX + 2; x < maxX - 2; x += 3) for (let z = minZ + 3; z < maxZ - 3; z += 6) { if (R() > 0.35) continue; if (!pointInPoly(x, z, a.p)) continue; if (this.insideBuilding(x, z, 2.5)) continue; if (spots.some((s) => dist2(s.x, s.z, x, z) < 16)) continue; spots.push({ x, z, h: R() < 0.5 ? 0 : Math.PI, lot: true }); }
    }
    for (const e of this.graph.edges) {
      if (!e.drive || !this.builtUp[e.id] || !['residential', 'tertiary', 'unclassified', 'living_street'].includes(e.t)) continue;
      for (let s = 12; s < e.len - 12; s += 9) {
        if (R() > 0.11) continue; const side = R() < 0.5 ? 1 : -1; const off = (e.w / 2 + 4.1) * side; const pt = this.graph.pointAt(e, s, 1, off);
        if (this.insideBuilding(pt.x, pt.z, 2.6) || this._nearCircle(pt.x, pt.z, 2.4)) continue; if (spots.some((sp) => dist2(sp.x, sp.z, pt.x, pt.z) < 36)) continue;
        spots.push({ x: pt.x, z: pt.z, h: pt.h + (side > 0 ? 0 : Math.PI) });
      }
    }
  }
  _nearCircle(x, z, r) { const a = this.circles.query(x, z, r + 1, this._ca || (this._ca = [])); for (const c of a) if (dist2(c[0], c[1], x, z) < (r + c[2]) ** 2) return true; return false; }
  // ---------------- Zapytania ----------------
  insideBuilding(x, z, margin = 0) {
    const arr = this.buildingGrid.query(x, z, 60, this._bq || (this._bq = []));
    for (const bi of arr) { const b = this.buildingInfo[bi]; if (!b) continue; const r = Math.sqrt(b.area) + margin + 10; if (dist2(x, z, b.cx, b.cz) > r * r) continue; if (pointInPoly(x, z, b.p)) return bi + 1; if (margin > 0) { const seg = this.walls.query(x, z, margin, this._sq || (this._sq = [])); const t = [0, 0, 0]; for (const id of seg) { const s = this.walls.segs[id]; closestOnSeg(x, z, s.ax, s.az, s.bx, s.bz, t); if (dist2(x, z, t[0], t[1]) < margin * margin) return true; } } }
    return false;
  }
  // Rozwiązuje kolizję koła z murami i przeszkodami. Zwraca info o uderzeniu
  collideCircle(pos, r, y = 0.5, res = { hit: false, nx: 0, nz: 0, depth: 0 }) {
    res.hit = false; res.depth = 0; res.nx = 0; res.nz = 0;
    const segs = this.walls.query(pos.x, pos.z, r + 0.5, this._cq || (this._cq = [])); const t = this._ct || (this._ct = [0, 0, 0]);
    for (let it = 0; it < 2; it++) {
      for (const id of segs) {
        const s = this.walls.segs[id]; if (s.h < y) continue; closestOnSeg(pos.x, pos.z, s.ax, s.az, s.bx, s.bz, t);
        const dx = pos.x - t[0], dz = pos.z - t[1]; const d2 = dx * dx + dz * dz;
        if (d2 < r * r) { const d = Math.sqrt(d2) || 1e-4; let nx = dx / d, nz = dz / d; if (d2 < 1e-8) { nx = -(s.bz - s.az); nz = s.bx - s.ax; const l = Math.hypot(nx, nz); nx /= l; nz /= l; } const pen = r - d; pos.x += nx * pen; pos.z += nz * pen; res.hit = true; if (pen > res.depth) { res.depth = pen; res.nx = nx; res.nz = nz; } }
      }
    }
    if (y < 3) {
      const cs = this.circles.query(pos.x, pos.z, r + 3.5, this._cc || (this._cc = []));
      for (const c of cs) { const dx = pos.x - c[0], dz = pos.z - c[1]; const rr = r + c[2]; const d2 = dx * dx + dz * dz; if (d2 < rr * rr) { const d = Math.sqrt(d2) || 1e-4; const pen = rr - d; const nx = dx / d, nz = dz / d; pos.x += nx * pen; pos.z += nz * pen; res.hit = true; if (pen > res.depth) { res.depth = pen; res.nx = nx; res.nz = nz; } } }
    }
    return res;
  }
  lineOfSight(ax, az, bx, bz, y = 1.5) { return this.walls.raycast(ax, az, bx, bz, y) >= 0.999; }
  surfaceAt(x, z) {
    const ne = this.graph.nearest(x, z, 12); if (ne && ne.d < ne.edge.w / 2 + 0.3) return ne.edge.s === 'dirt' ? 'dirt' : 'road';
    for (const w of this.waterAreas) { const b = w.bb; if (x > b.minX && x < b.maxX && z > b.minZ && z < b.maxZ && pointInPoly(x, z, w.p)) return 'water'; }
    return 'grass';
  }
  streetAt(x, z) { const ne = this.graph.nearest(x, z, 60, (e) => !!e.name); return ne && ne.d < 40 ? ne.edge.name : ''; }
  setNight(f) { // 0 dzień – 1 noc
    for (const m of this.nightMats) m.emissiveIntensity = f * 0.9;
    for (const m of this.lampMats) m.emissiveIntensity = f * 2.2;
    if (this.poolMat) this.poolMat.opacity = f * 0.55; if (this.glowMat) this.glowMat.opacity = f * 0.9;
  }
  setWet(w) { for (const k of ['asphalt', 'paved', 'cobble']) if (this.roadMats && this.roadMats[k]) { this.roadMats[k].roughness = 0.9 - w * 0.55; this.roadMats[k].metalness = w * 0.15; } }
}
