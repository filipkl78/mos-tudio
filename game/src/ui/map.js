// Minimapa i pełna mapa (prerenderowana z danych świata)
import { G } from '../state.js';
import { clamp, dist } from '../util.js';

export const BLIP = {
  zabka: ['#2e8b3a', 'Ż', 'Żabka'], biedronka: ['#d81e28', 'B', 'Biedronka'], dino: ['#e3262f', 'D', 'Dino'], lidl: ['#1c4f9f', 'S', 'Sklep'], fuel: ['#f08020', 'P', 'Stacja paliw'], police: ['#2050c0', '★', 'Komisariat'],
  clinic: ['#e8e8e8', '+', 'Przychodnia'], fastfood: ['#f4a21a', 'K', 'Kebab'], carrepair: ['#3a8ad8', 'W', 'Warsztat (naprawa/lakier)'], chop: ['#c86a20', '$', 'Szrot (skup aut)'], dealer: ['#a02020', 'G', 'Czarny rynek'],
  station: ['#1c3f78', '🚉', 'Dworzec PKP'], church: ['#8a7a5a', '✝', 'Kościół'], sale: ['#40b060', '⌂', 'Na sprzedaż'], home: ['#ffffff', '⌂', 'Twój dom'], biz: ['#40c0a0', '€', 'Twój biznes'],
};

export class MapRenderer {
  constructor() {
    const b = G.world.map.bounds; this.minX = b[0] - 300; this.minZ = b[1] - 300; this.maxX = b[2] + 300; this.maxZ = b[3] + 300;
    const w = this.maxX - this.minX, h = this.maxZ - this.minZ; this.S = clamp(Math.sqrt(9e6 / (w * h)), 0.35, 1.0);
    const c = document.createElement('canvas'); c.width = Math.ceil(w * this.S); c.height = Math.ceil(h * this.S); this.canvas = c; this.render();
    this.mm = document.getElementById('minimap'); this.mmx = this.mm.getContext('2d'); this.big = document.getElementById('bigmap'); this.bgx = this.big.getContext('2d');
    this.view = { x: 0, z: 0, zoom: 1 }; this.waypoint = null;
  }
  tx(x) { return (x - this.minX) * this.S; } tz(z) { return (z - this.minZ) * this.S; }
  render() {
    const x = this.canvas.getContext('2d'); const W = G.world; const S = this.S;
    x.fillStyle = '#3e4a36'; x.fillRect(0, 0, this.canvas.width, this.canvas.height);
    const col = { farmland: '#5d6a3e', meadow: '#4f6440', grass: '#4d6a42', park: '#3f6a3a', forest: '#2e4a2c', water: '#3a6a8a', cemetery: '#4a6040', industrial: '#5a5650', commercial: '#5e5a58', residential: '#4a5244', parking: '#5a5a5e', paved: '#6a6660', pitch: '#3e7a3a', orchard: '#4a6a3e', allotments: '#566a42', railway: '#545048', farmyard: '#5e5848', scrub: '#465e3c', school: '#4e5e48', garages: '#585858' };
    for (const a of W.map.areas) { const c = col[a.k]; if (!c) continue; x.fillStyle = c; this.poly(x, a.p); x.fill(); }
    x.strokeStyle = '#3a6a8a'; for (const w of W.map.waterways) { x.lineWidth = Math.max(1, w.w * S); this.line(x, w.p); x.stroke(); }
    x.fillStyle = '#8a8a86'; for (const b of W.buildingInfo) { if (!b) continue; this.poly(x, b.p); x.fill(); }
    // drogi
    const order = ['track', 'path', 'footway', 'cycleway', 'service', 'living_street', 'residential', 'unclassified', 'tertiary', 'secondary', 'primary', 'trunk'];
    const rc = { primary: '#f0c040', trunk: '#f0a040', secondary: '#f0dc80', tertiary: '#ffffff', residential: '#e8e8e8', unclassified: '#e0e0e0', living_street: '#d8d8d8', service: '#c8c8c8', track: '#a89070', footway: '#b0a898', path: '#a09878', cycleway: '#b0b0c8', pedestrian: '#c8c0b0' };
    for (const t of order) for (const e of W.graph.edges) { if (e.t !== t) continue; x.strokeStyle = rc[t] || '#ccc'; x.lineWidth = Math.max(t === 'footway' || t === 'path' ? 0.7 : 1.2, e.w * S * (e.drive ? 1.05 : 0.8)); x.lineCap = 'round'; x.lineJoin = 'round'; this.line(x, e.pts); x.stroke(); }
    x.strokeStyle = '#2a2a2a'; x.lineWidth = 2; x.setLineDash([4, 3]); for (const r of W.map.rails) { this.line(x, r.p); x.stroke(); } x.setLineDash([]);
  }
  poly(x, p) { x.beginPath(); for (let i = 0; i < p.length; i += 2) { const px = this.tx(p[i]), pz = this.tz(p[i + 1]); i ? x.lineTo(px, pz) : x.moveTo(px, pz); } x.closePath(); }
  line(x, p) { x.beginPath(); for (let i = 0; i < p.length; i += 2) { const px = this.tx(p[i]), pz = this.tz(p[i + 1]); i ? x.lineTo(px, pz) : x.moveTo(px, pz); } }
  blips() {
    const out = []; const P = G.world.places;
    for (const k of ['zabka', 'biedronka', 'dino', 'fuel', 'police', 'clinic', 'fastfood', 'carrepair', 'station', 'church', 'lidl']) if (P[k]) out.push({ x: P[k].x, z: P[k].z, b: BLIP[k], k });
    if (P.chop) out.push({ x: P.chop.x, z: P.chop.z, b: BLIP.chop });
    if (P.dealer && G.missions.flag('dealer')) out.push({ x: P.dealer.x, z: P.dealer.z, b: BLIP.dealer });
    for (const p of G.economy.properties || []) { if (p.req && !G.missions.flag(p.req)) continue; const own = G.economy.owned.has(p.id); out.push({ x: p.x, z: p.z, b: own ? (p.home ? BLIP.home : BLIP.biz) : BLIP.sale, small: !own }); }
    for (const sp of G.missions.startPoints) out.push({ x: sp.x, z: sp.z, b: [sp.color, sp.icon, sp.def.title], big: sp.story });
    return out;
  }
  // ---------- minimapa ----------
  drawMini() {
    const c = this.mm; const x = this.mmx; const W = c.width, H = c.height; const pl = G.player; const pp = pl.pos;
    const sp = pl.vehicle ? pl.vehicle.speed : 0; const zoom = clamp(1.25 - sp / 60, 0.55, 1.25) * (W / 200); // px na metr / S
    const scale = zoom * 0.9; const rot = G.player.camYaw; // obrót tak, by kierunek kamery był w górę
    x.save(); x.clearRect(0, 0, W, H); x.beginPath(); x.arc(W / 2, H / 2, W / 2 - 2, 0, Math.PI * 2); x.clip();
    x.fillStyle = '#3e4a36'; x.fillRect(0, 0, W, H);
    x.translate(W / 2, H / 2); x.rotate(rot); x.scale(scale / this.S, scale / this.S); x.translate(-this.tx(pp.x), -this.tz(pp.z));
    x.drawImage(this.canvas, 0, 0);
    // obszar poszukiwań
    const pol = G.police; if (pol.level > 0 && pol.lastSeen && !pol.seen) { x.fillStyle = 'rgba(80,120,255,0.18)'; x.strokeStyle = 'rgba(120,160,255,0.6)'; x.lineWidth = 2 / scale * this.S; x.beginPath(); x.arc(this.tx(pol.lastSeen.x), this.tz(pol.lastSeen.z), pol.searchR * this.S, 0, Math.PI * 2); x.fill(); x.stroke(); }
    // trasa GPS
    const route = G.hud.route; if (route && route.length > 2) { x.strokeStyle = G.hud.routeColor || '#ffd84a'; x.lineWidth = 5 / scale * this.S; x.lineCap = 'round'; x.lineJoin = 'round'; x.beginPath(); for (let i = 0; i < route.length; i += 2) { const px = this.tx(route[i]), pz = this.tz(route[i + 1]); i ? x.lineTo(px, pz) : x.moveTo(px, pz); } x.stroke(); }
    x.restore();
    // blipy (bez obrotu ikon)
    const toScreen = (wx, wz) => { const dx = (wx - pp.x) * scale, dz = (wz - pp.z) * scale; const cs = Math.cos(rot), sn = Math.sin(rot); return [W / 2 + dx * cs - dz * sn, H / 2 + dx * sn + dz * cs]; };
    const R = W / 2 - 10; const clampR = (p, edge) => { const dx = p[0] - W / 2, dy = p[1] - H / 2; const d = Math.hypot(dx, dy); if (d > R) { if (!edge) return null; return [W / 2 + (dx / d) * R, H / 2 + (dy / d) * R]; } return p; };
    for (const b of this.blips()) { let p = toScreen(b.x, b.z); p = clampR(p, b.big); if (!p) continue; this.icon(x, p[0], p[1], b.b, b.big ? 9 : b.small ? 5.5 : 7); }
    if (G.economy.showCollectibles) for (const cc of G.economy.collectibles) { if (G.economy.collected.has(cc.id)) continue; const p = clampR(toScreen(cc.x, cc.z)); if (p) { x.fillStyle = '#ffc830'; x.beginPath(); x.arc(p[0], p[1], 2.5, 0, 7); x.fill(); } }
    // pojazdy policji, cele misji
    const t = performance.now() / 200;
    for (const v of G.vehicles) { if (v.T.police && (v.pursuit || v.siren || pol.level > 0) && !v.wrecked) { const p = clampR(toScreen(v.pos.x, v.pos.z)); if (p) { x.fillStyle = Math.floor(t) % 2 ? '#ff3030' : '#3060ff'; x.beginPath(); x.arc(p[0], p[1], 4, 0, 7); x.fill(); } } if (v === pl.lastVehicle && v !== pl.vehicle) { const p = clampR(toScreen(v.pos.x, v.pos.z)); if (p) { x.fillStyle = '#a0c0ff'; x.fillRect(p[0] - 4, p[1] - 2.5, 8, 5); } } }
    for (const p of G.peds) if (p.role === 'police' && !p.dead && !p.vehicle && pol.level > 0) { const q = clampR(toScreen(p.pos.x, p.pos.z)); if (q) { x.fillStyle = '#4080ff'; x.beginPath(); x.arc(q[0], q[1], 2.5, 0, 7); x.fill(); } }
    for (const tg of G.hud.targets || []) { if (!tg) continue; const tp = tg.pos || tg; let q = toScreen(tp.x, tp.z); q = clampR(q, true); const enemy = tg.hostile || tg.blip === 'enemy' || tg.role === 'goon'; x.fillStyle = enemy ? '#ff3a3a' : '#ffd84a'; x.strokeStyle = '#000'; x.lineWidth = 1; x.beginPath(); x.arc(q[0], q[1], 4.5, 0, 7); x.fill(); x.stroke(); }
    for (const p of G.peds) if (p.hostile && !p.dead && p.target === pl && p.role !== 'police') { const q = clampR(toScreen(p.pos.x, p.pos.z)); if (q) { x.fillStyle = '#ff5050'; x.beginPath(); x.arc(q[0], q[1], 3, 0, 7); x.fill(); } }
    const goal = G.missions.goal || this.waypoint; if (goal) { let q = clampR(toScreen(goal.x, goal.z), true); x.fillStyle = G.missions.goal ? '#ffd84a' : '#c060ff'; x.strokeStyle = '#000'; x.beginPath(); x.arc(q[0], q[1], 6, 0, 7); x.fill(); x.stroke(); }
    // gracz
    x.save(); x.translate(W / 2, H / 2); x.rotate(rot - pl.h + Math.PI); x.fillStyle = '#fff'; x.strokeStyle = '#000'; x.lineWidth = 1.5; x.beginPath(); x.moveTo(0, -8); x.lineTo(6, 6); x.lineTo(0, 3); x.lineTo(-6, 6); x.closePath(); x.fill(); x.stroke(); x.restore();
    // północ
    const n = toScreen(pp.x, pp.z - 1000); const nd = clampR(n, true); const el = document.getElementById('mm-n'); el.style.left = (nd[0] / W) * 100 + '%'; el.style.top = (nd[1] / H) * 100 + '%';
  }
  icon(x, px, py, b, r) { const [col, ch] = b; x.fillStyle = col; x.strokeStyle = 'rgba(0,0,0,0.8)'; x.lineWidth = 1.5; x.beginPath(); x.arc(px, py, r, 0, 7); x.fill(); x.stroke(); x.fillStyle = col === '#ffffff' || col === '#e8e8e8' || col === '#ffc830' ? '#c01010' : '#fff'; if (col === '#ffc830') x.fillStyle = '#000'; x.font = `bold ${Math.round(r * 1.3)}px Arial`; x.textAlign = 'center'; x.textBaseline = 'middle'; x.fillText(ch, px, py + 0.5); }
  // ---------- pełna mapa ----------
  openBig() { const pp = G.player.pos; this.view.x = pp.x; this.view.z = pp.z; this.view.zoom = 1.2; }
  drawBig() {
    const c = this.big; const dpr = Math.min(devicePixelRatio, 2); const W = (c.width = innerWidth * dpr), H = (c.height = innerHeight * dpr); const x = this.bgx; x.setTransform(1, 0, 0, 1, 0, 0);
    x.fillStyle = '#1e2420'; x.fillRect(0, 0, W, H); const v = this.view; const s = v.zoom * dpr;
    const sx = (wx) => W / 2 + (wx - v.x) * s, sz = (wz) => H / 2 + (wz - v.z) * s;
    x.imageSmoothingEnabled = true; x.drawImage(this.canvas, sx(this.minX), sz(this.minZ), this.canvas.width / this.S * s, this.canvas.height / this.S * s);
    // nazwy ulic
    if (v.zoom > 0.9) { x.font = `${Math.round(11 * dpr)}px Arial`; x.fillStyle = 'rgba(255,255,255,0.85)'; x.strokeStyle = 'rgba(0,0,0,0.7)'; x.lineWidth = 3; x.textAlign = 'center'; const done = new Set();
      for (const e of G.world.graph.edges) { if (!e.name || !e.drive || e.len < 60) continue; const key = e.name + Math.round(e.pts[0] / 300) + Math.round(e.pts[1] / 300); if (done.has(key)) continue; done.add(key); const m = G.world.graph.pointAt(e, e.len / 2); const px = sx(m.x), pz = sz(m.z); if (px < 0 || pz < 0 || px > W || pz > H) continue; let a = Math.atan2(m.dz, m.dx); if (a > Math.PI / 2) a -= Math.PI; if (a < -Math.PI / 2) a += Math.PI; x.save(); x.translate(px, pz); x.rotate(a); x.strokeText(e.name, 0, -4); x.fillText(e.name, 0, -4); x.restore(); } }
    const route = G.hud.route; if (route) { x.strokeStyle = G.hud.routeColor || '#ffd84a'; x.lineWidth = 4 * dpr; x.beginPath(); for (let i = 0; i < route.length; i += 2) { const px = sx(route[i]), pz = sz(route[i + 1]); i ? x.lineTo(px, pz) : x.moveTo(px, pz); } x.stroke(); }
    for (const b of this.blips()) this.icon(x, sx(b.x), sz(b.z), b.b, (b.big ? 11 : 8) * dpr);
    if (G.economy.showCollectibles) for (const cc of G.economy.collectibles) if (!G.economy.collected.has(cc.id)) { x.fillStyle = '#ffc830'; x.beginPath(); x.arc(sx(cc.x), sz(cc.z), 4 * dpr, 0, 7); x.fill(); }
    const goal = G.missions.goal; if (goal) { x.fillStyle = '#ffd84a'; x.beginPath(); x.arc(sx(goal.x), sz(goal.z), 8 * dpr, 0, 7); x.fill(); }
    if (this.waypoint) { x.fillStyle = '#c060ff'; x.strokeStyle = '#fff'; x.lineWidth = 2; x.beginPath(); x.arc(sx(this.waypoint.x), sz(this.waypoint.z), 8 * dpr, 0, 7); x.fill(); x.stroke(); }
    const pp = G.player.pos; x.save(); x.translate(sx(pp.x), sz(pp.z)); x.rotate(-G.player.h + Math.PI); x.fillStyle = '#fff'; x.strokeStyle = '#000'; x.lineWidth = 2; x.beginPath(); x.moveTo(0, -12 * dpr); x.lineTo(8 * dpr, 9 * dpr); x.lineTo(0, 4 * dpr); x.lineTo(-8 * dpr, 9 * dpr); x.closePath(); x.fill(); x.stroke(); x.restore();
    // skala
    x.fillStyle = '#fff'; x.font = `${Math.round(12 * dpr)}px Arial`; x.textAlign = 'left'; const m100 = 100 * s; x.fillRect(20 * dpr, H - 30 * dpr, m100, 3 * dpr); x.fillText('100 m', 20 * dpr, H - 38 * dpr);
    x.fillText(G.world.map.source === 'osm' ? 'Dane mapy: © OpenStreetMap contributors (ODbL)' : 'Układ miasta przybliżony', 20 * dpr, H - 10 * dpr);
  }
  screenToWorld(px, py) { const dpr = Math.min(devicePixelRatio, 2); const s = this.view.zoom; return { x: this.view.x + (px - innerWidth / 2) / s, z: this.view.z + (py - innerHeight / 2) / s }; }
}
