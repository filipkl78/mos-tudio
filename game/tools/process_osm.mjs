// Przetwarza surowe dane Overpass (data/wolczyn_osm.json) na kompaktową mapę gry (src/data/map.json)
// Dane: © OpenStreetMap contributors, licencja ODbL
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const root = path.join(__dirname, '..');
const raw = JSON.parse(fs.readFileSync(path.join(root, 'data/wolczyn_osm.json'), 'utf8'));

const nodes = new Map(), ways = new Map(), rels = [];
for (const e of raw.elements) {
  if (e.type === 'node') nodes.set(e.id, e);
  else if (e.type === 'way') ways.set(e.id, e);
  else if (e.type === 'relation') rels.push(e);
}

// Początek układu: węzeł place=town "Wołczyn" lub środek bbox
let lat0 = 51.0186, lon0 = 18.0497;
for (const n of nodes.values()) if (n.tags && n.tags.place === 'town' && /Wołczyn/i.test(n.tags.name || '')) { lat0 = n.lat; lon0 = n.lon; }
const kx = Math.cos((lat0 * Math.PI) / 180) * 111320, kz = 110574;
const proj = (n) => [Math.round((n.lon - lon0) * kx * 10) / 10, Math.round(-(n.lat - lat0) * kz * 10) / 10];

function dist2(a, b, c, d) { return (a - c) ** 2 + (b - d) ** 2; }
function simplify(p, eps) {
  const n = p.length / 2; if (n < 3) return p;
  const keep = new Uint8Array(n); keep[0] = keep[n - 1] = 1; const st = [[0, n - 1]];
  while (st.length) {
    const [a, b] = st.pop(); let md = 0, mi = -1; const ax = p[a * 2], az = p[a * 2 + 1], bx = p[b * 2], bz = p[b * 2 + 1];
    const dx = bx - ax, dz = bz - az, l2 = dx * dx + dz * dz;
    for (let i = a + 1; i < b; i++) { let t = l2 ? ((p[i * 2] - ax) * dx + (p[i * 2 + 1] - az) * dz) / l2 : 0; t = Math.max(0, Math.min(1, t)); const d = dist2(p[i * 2], p[i * 2 + 1], ax + dx * t, az + dz * t); if (d > md) { md = d; mi = i; } }
    if (mi >= 0 && md > eps * eps) { keep[mi] = 1; st.push([a, mi], [mi, b]); }
  }
  const o = []; for (let i = 0; i < n; i++) if (keep[i]) o.push(p[i * 2], p[i * 2 + 1]); return o;
}
function wayPts(w) { const o = []; for (const id of w.nodes) { const n = nodes.get(id); if (!n) return null; const [x, z] = proj(n); o.push(x, z); } return o; }
function ringClose(p) { if (p.length >= 4 && p[0] === p[p.length - 2] && p[1] === p[p.length - 1]) return p.slice(0, -2); return p; }
function area(p) { let a = 0; const n = p.length / 2; for (let i = 0, j = n - 1; i < n; j = i++) a += (p[j * 2] + p[i * 2]) * (p[j * 2 + 1] - p[i * 2 + 1]); return a / 2; }
function centroid(p) { let sx = 0, sz = 0; const n = p.length / 2; for (let i = 0; i < n; i++) { sx += p[i * 2]; sz += p[i * 2 + 1]; } return [Math.round(sx / n * 10) / 10, Math.round(sz / n * 10) / 10]; }

// Łączenie odcinków zewnętrznych multipoligonu w pierścienie
function joinRings(memberWays) {
  const segs = memberWays.map((w) => w.nodes.slice()); const rings = [];
  while (segs.length) {
    let cur = segs.shift();
    let guard = 0;
    while (cur[0] !== cur[cur.length - 1] && guard++ < 500) {
      const last = cur[cur.length - 1]; let found = false;
      for (let i = 0; i < segs.length; i++) {
        const s = segs[i];
        if (s[0] === last) { cur = cur.concat(s.slice(1)); segs.splice(i, 1); found = true; break; }
        if (s[s.length - 1] === last) { cur = cur.concat(s.slice(0, -1).reverse()); segs.splice(i, 1); found = true; break; }
      }
      if (!found) break;
    }
    if (cur[0] === cur[cur.length - 1]) rings.push(cur);
  }
  return rings;
}

const out = { source: 'osm', attribution: '© OpenStreetMap contributors (ODbL)', origin: [lat0, lon0], verts: [], roads: [], buildings: [], areas: [], waterways: [], rails: [], pois: [], trees: [], walls: [] };
const vIndex = new Map();
function vid(nodeId) { if (vIndex.has(nodeId)) return vIndex.get(nodeId); const n = nodes.get(nodeId); const [x, z] = proj(n); const i = out.verts.length / 2; out.verts.push(x, z); vIndex.set(nodeId, i); return i; }

const ROAD = {
  motorway: [12, 'asphalt'], trunk: [10, 'asphalt'], primary: [8.5, 'asphalt'], secondary: [7.5, 'asphalt'], tertiary: [7, 'asphalt'],
  motorway_link: [6, 'asphalt'], trunk_link: [6, 'asphalt'], primary_link: [6, 'asphalt'], secondary_link: [6, 'asphalt'], tertiary_link: [6, 'asphalt'],
  residential: [6, 'asphalt'], unclassified: [5.5, 'asphalt'], living_street: [5, 'paved'], service: [4, 'asphalt'], track: [3.2, 'dirt'],
  pedestrian: [6, 'paved'], footway: [2, 'paved'], path: [1.6, 'dirt'], cycleway: [2.2, 'asphalt'], steps: [2, 'paved'], bridleway: [2, 'dirt'],
};
const POI_SHOP = { convenience: 'convenience', supermarket: 'supermarket', bakery: 'bakery', butcher: 'butcher', hairdresser: 'hairdresser', car_repair: 'car_repair', hardware: 'hardware', florist: 'florist', clothes: 'clothes', kiosk: 'kiosk', alcohol: 'alcohol', doityourself: 'hardware', chemist: 'chemist', mobile_phone: 'shop', beauty: 'shop', furniture: 'shop', car: 'car_dealer', tyres: 'car_repair', pet: 'shop', variety_store: 'shop', greengrocer: 'shop', funeral_directors: 'shop', optician: 'shop', electronics: 'shop', shoes: 'shop', gift: 'shop', books: 'shop', newsagent: 'kiosk', agrarian: 'shop', garden_centre: 'shop', farm: 'shop', general: 'shop', yes: 'shop' };
const POI_AMEN = { fuel: 'fuel', police: 'police', school: 'school', kindergarten: 'kindergarten', place_of_worship: 'church', townhall: 'townhall', pharmacy: 'pharmacy', post_office: 'post', bank: 'bank', atm: 'atm', restaurant: 'restaurant', fast_food: 'fast_food', cafe: 'cafe', pub: 'pub', bar: 'pub', doctors: 'clinic', clinic: 'clinic', hospital: 'clinic', dentist: 'clinic', fire_station: 'fire_station', library: 'library', bus_station: 'bus_station', parking: 'parking', community_centre: 'culture', arts_centre: 'culture', grave_yard: 'cemetery', marketplace: 'market', car_wash: 'car_wash', veterinary: 'clinic', social_facility: 'social', courthouse: 'townhall' };

function poiFromTags(t) {
  if (!t) return null;
  if (t.shop) return POI_SHOP[t.shop] || 'shop';
  if (t.amenity && POI_AMEN[t.amenity]) return POI_AMEN[t.amenity];
  if (t.railway === 'station' || t.railway === 'halt') return 'station';
  if (t.highway === 'bus_stop') return 'bus_stop';
  if (t.tourism === 'hotel' || t.tourism === 'guest_house') return 'hotel';
  if (t.leisure === 'stadium' || t.leisure === 'sports_centre' || t.leisure === 'pitch') return 'sport';
  if (t.historic) return 'historic';
  return null;
}
function addPoi(k, t, x, z, bi) {
  if (k === 'parking' || k === 'atm') { if (k === 'parking' && bi == null) return; }
  out.pois.push({ k, n: t.name || '', b: t.brand || t.operator || '', x, z, ...(bi != null ? { bi } : {}) });
}

function buildingHeight(t, a) {
  const lv = parseFloat(t['building:levels']); const h = parseFloat(t.height);
  const typ = t.building;
  let roofLv = parseFloat(t['roof:levels']) || 0;
  if (!isNaN(h) && h > 2) return [h, isNaN(lv) ? Math.max(1, Math.round(h / 3)) : lv];
  if (!isNaN(lv) && lv > 0) return [lv * 3 + 0.6 + roofLv * 2, lv];
  const def = { apartments: 4, residential: a > 400 ? 4 : 2, house: 2, detached: 2, semidetached_house: 2, terrace: 2, garage: 1, garages: 1, shed: 1, roof: 1, carport: 1, hut: 1, church: 3, chapel: 1, school: 3, retail: 1, supermarket: 1, commercial: 2, industrial: 2, warehouse: 2, farm_auxiliary: 2, barn: 2, cowshed: 1, stable: 1, greenhouse: 1, service: 1, kindergarten: 2, public: 2, civic: 2, office: 3, train_station: 2, hospital: 3, transportation: 1, office_building: 3 };
  let L = def[typ];
  if (L == null) L = a < 35 ? 1 : a < 220 ? 2 : a < 700 ? 2 : 3;
  let H = L * 3 + 0.4;
  if (typ === 'garage' || typ === 'garages' || typ === 'shed' || typ === 'carport') H = 2.6;
  if (typ === 'industrial' || typ === 'warehouse' || typ === 'barn' || typ === 'farm_auxiliary') H = 7;
  if (typ === 'retail' || typ === 'supermarket') H = 5.5;
  if (typ === 'church') H = 13;
  if (typ === 'greenhouse') H = 3;
  return [H, L];
}
function roofType(t, a, nPts) {
  const r = t['roof:shape'];
  if (r === 'gabled' || r === 'gambrel' || r === 'half-hipped') return 'gable';
  if (r === 'hipped' || r === 'pyramidal') return 'hip';
  if (r === 'flat') return 'flat';
  const typ = t.building;
  if (['apartments', 'industrial', 'warehouse', 'retail', 'supermarket', 'commercial', 'garage', 'garages', 'school', 'office', 'service'].includes(typ)) return 'flat';
  if (['house', 'detached', 'semidetached_house', 'farm_auxiliary', 'barn', 'church', 'chapel', 'residential', 'yes', 'terrace', 'farm', 'stable', 'cowshed', 'kindergarten'].includes(typ) && a < 900) return nPts <= 6 ? 'gable' : 'hip';
  return 'flat';
}

const usedWay = new Set();
// Relacje (budynki/obszary multipoligonowe)
for (const r of rels) {
  const t = r.tags || {}; if (t.type !== 'multipolygon') continue;
  const outer = r.members.filter((m) => m.type === 'way' && (m.role === 'outer' || m.role === '')).map((m) => ways.get(m.ref)).filter(Boolean);
  if (!outer.length) continue;
  const rings = joinRings(outer);
  for (const ring of rings) {
    let p = []; let ok = true; for (const id of ring) { const n = nodes.get(id); if (!n) { ok = false; break; } p.push(...proj(n)); }
    if (!ok) continue; p = ringClose(p);
    if (p.length < 6) continue;
    if (t.building) {
      p = simplify(p.concat(p.slice(0, 2)), 0.25).slice(0, -2);
      const a = Math.abs(area(p)); const [h, lv] = buildingHeight(t, a);
      const bi = out.buildings.length; out.buildings.push({ p, h: Math.round(h * 10) / 10, lv, t: t.building, n: t.name || '', roof: roofType(t, a, p.length / 2) });
      const k = poiFromTags(t); if (k) { const [cx, cz] = centroid(p); addPoi(k, t, cx, cz, bi); }
    } else {
      const k = areaKind(t); if (k) out.areas.push({ k, p: simplify(p.concat(p.slice(0, 2)), 1).slice(0, -2), n: t.name || '' });
    }
  }
  for (const m of outer) usedWay.add(m.id);
}

function areaKind(t) {
  if (t.landuse) {
    const m = { forest: 'forest', farmland: 'farmland', meadow: 'meadow', grass: 'grass', residential: 'residential', industrial: 'industrial', commercial: 'commercial', retail: 'commercial', cemetery: 'cemetery', farmyard: 'farmyard', orchard: 'orchard', allotments: 'allotments', recreation_ground: 'park', village_green: 'grass', railway: 'railway', construction: 'construction', garages: 'garages', reservoir: 'water', basin: 'water', brownfield: 'brownfield', greenfield: 'grass', plant_nursery: 'orchard', religious: 'grass', flowerbed: 'grass', quarry: 'brownfield' };
    return m[t.landuse] || null;
  }
  if (t.natural) { const m = { wood: 'forest', water: 'water', scrub: 'scrub', grassland: 'meadow', wetland: 'wetland', heath: 'meadow', sand: 'sand' }; return m[t.natural] || null; }
  if (t.leisure) { const m = { park: 'park', pitch: 'pitch', stadium: 'pitch', playground: 'playground', garden: 'park', sports_centre: 'pitch', track: 'pitch', swimming_pool: 'water' }; return m[t.leisure] || null; }
  if (t.amenity) { const m = { parking: 'parking', grave_yard: 'cemetery', school: 'school', kindergarten: 'school', place_of_worship: 'grass', marketplace: 'paved', fuel: 'paved' }; return m[t.amenity] || null; }
  if (t.highway === 'pedestrian' && t.area === 'yes') return 'paved';
  if (t.place === 'square') return 'paved';
  if (t.waterway === 'riverbank') return 'water';
  return null;
}

for (const w of ways.values()) {
  const t = w.tags || {}; if (usedWay.has(w.id) && !t.highway) continue;
  if (t.highway && ROAD[t.highway] && !(t.area === 'yes')) {
    if (w.nodes.some((id) => !nodes.has(id))) continue;
    const [wd, surf0] = ROAD[t.highway];
    let surf = surf0; const s = t.surface;
    if (s) { if (/unpaved|dirt|ground|gravel|grass|compacted|fine_gravel|sand|earth|mud/.test(s)) surf = 'dirt'; else if (/paving|sett|cobblestone|concrete:plates|unhewn/.test(s)) surf = 'paved'; else if (/asphalt|concrete/.test(s)) surf = 'asphalt'; }
    let width = parseFloat(t.width) || wd; if (t.lanes) width = Math.max(width, parseInt(t.lanes) * 3.2);
    const idx = w.nodes.map(vid);
    out.roads.push({ t: t.highway, n: t.name || t.ref || '', ref: t.ref || '', w: Math.round(width * 10) / 10, ow: t.oneway === 'yes' ? 1 : 0, s: surf, i: idx, ...(t.bridge ? { br: 1 } : {}), ...(t.service ? { sv: t.service } : {}) });
    continue;
  }
  const p0 = wayPts(w); if (!p0) continue;
  if (t.building) {
    let p = ringClose(p0); if (p.length < 6) continue;
    p = simplify(p.concat(p.slice(0, 2)), 0.25).slice(0, -2); if (p.length < 6) continue;
    const a = Math.abs(area(p)); if (a < 6) continue;
    const [h, lv] = buildingHeight(t, a);
    const bi = out.buildings.length;
    out.buildings.push({ p, h: Math.round(h * 10) / 10, lv, t: t.building, n: t.name || '', roof: roofType(t, a, p.length / 2) });
    const k = poiFromTags(t); if (k) { const [cx, cz] = centroid(p); addPoi(k, t, cx, cz, bi); }
    continue;
  }
  if (t.railway && ['rail', 'disused', 'abandoned', 'narrow_gauge'].includes(t.railway)) { if (t.railway === 'rail') out.rails.push({ p: simplify(p0, 0.5) }); continue; }
  if (t.railway === 'platform') { const p = ringClose(p0); if (p.length >= 6) out.areas.push({ k: 'paved', p }); continue; }
  if (t.waterway && ['river', 'stream', 'canal', 'ditch', 'drain'].includes(t.waterway)) { out.waterways.push({ w: t.waterway === 'river' ? 10 : t.waterway === 'canal' ? 5 : t.waterway === 'stream' ? 3 : 1.6, p: simplify(p0, 0.7), n: t.name || '' }); continue; }
  if (t.barrier === 'wall') { out.walls.push({ p: simplify(p0, 0.3) }); continue; }
  const k = areaKind(t);
  if (k && w.nodes[0] === w.nodes[w.nodes.length - 1]) {
    const p = ringClose(p0); if (p.length < 6) continue;
    out.areas.push({ k, p: simplify(p.concat(p.slice(0, 2)), k === 'forest' || k === 'farmland' ? 1.2 : 0.4).slice(0, -2), n: t.name || '' });
    const pk = poiFromTags(t); if (pk && pk !== 'parking' && pk !== 'sport') { const [cx, cz] = centroid(p); addPoi(pk, t, cx, cz); }
    if (t.leisure === 'stadium' || t.leisure === 'sports_centre') { const [cx, cz] = centroid(p); addPoi('sport', t, cx, cz); }
    if (t.amenity === 'parking') { const [cx, cz] = centroid(p); out.pois.push({ k: 'parking', n: t.name || '', b: '', x: cx, z: cz, ar: out.areas.length - 1 }); }
  }
}
for (const n of nodes.values()) {
  const t = n.tags; if (!t) continue;
  if (t.natural === 'tree') { const [x, z] = proj(n); out.trees.push(x, z); continue; }
  const k = poiFromTags(t); if (!k) continue;
  const [x, z] = proj(n); addPoi(k, t, x, z);
}
let minX = Infinity, minZ = Infinity, maxX = -Infinity, maxZ = -Infinity;
for (let i = 0; i < out.verts.length; i += 2) { minX = Math.min(minX, out.verts[i]); maxX = Math.max(maxX, out.verts[i]); minZ = Math.min(minZ, out.verts[i + 1]); maxZ = Math.max(maxZ, out.verts[i + 1]); }
out.bounds = [minX, minZ, maxX, maxZ];
fs.mkdirSync(path.join(root, 'src/data'), { recursive: true });
fs.writeFileSync(path.join(root, 'src/data/map.json'), JSON.stringify(out));
const stats = { roads: out.roads.length, buildings: out.buildings.length, areas: out.areas.length, pois: out.pois.length, water: out.waterways.length, rails: out.rails.length, trees: out.trees.length / 2, bounds: out.bounds };
console.log(stats);
const named = {}; for (const p of out.pois) { (named[p.k] ||= []).push((p.n || '?') + (p.b ? ' [' + p.b + ']' : '')); }
for (const k in named) console.log(k, named[k].slice(0, 12).join(' | '));
const streets = [...new Set(out.roads.map((r) => r.n).filter(Boolean))]; console.log('Ulice:', streets.length, streets.join(', '));
