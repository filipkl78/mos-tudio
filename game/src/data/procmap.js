// Zapasowy, proceduralny układ Wołczyna (używany, gdy brak danych OSM).
// Odwzorowuje przybliżony układ: rynek w centrum, DK42 (Namysłowska–Kluczborska) przez miasto,
// ul. Dworcowa na północ do stacji PKP, Byczyńska na NE, osiedle bloków, strefa przemysłowa przy torach.
import { mulberry32, polyArea, pointInPoly, dist2, closestOnSeg } from '../util.js';

export function generateProcMap() {
  const R = mulberry32(46250);
  const out = { source: 'proc', attribution: 'Układ przybliżony', origin: [51.0186, 18.0497], verts: [], roads: [], buildings: [], areas: [], waterways: [], rails: [], pois: [], trees: [], walls: [] };
  const vmap = new Map();
  const V = (x, z) => { x = Math.round(x * 10) / 10; z = Math.round(z * 10) / 10; const k = x + ',' + z; if (vmap.has(k)) return vmap.get(k); const i = out.verts.length / 2; out.verts.push(x, z); vmap.set(k, i); return i; };
  const roadPolys = []; // do sprawdzania kolizji budynków z drogami
  function road(t, n, w, pts, s = 'asphalt') {
    // zagęszczanie punktów co ~20 m (pozwala na skrzyżowania)
    const ids = [];
    for (let i = 0; i < pts.length; i++) {
      ids.push(V(pts[i][0], pts[i][1]));
    }
    out.roads.push({ t, n, ref: '', w, ow: 0, s, i: ids });
    for (let i = 0; i < pts.length - 1; i++) roadPolys.push([pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], w]);
  }
  // Pomocnik: linia z podziałem na punkty, które muszą trafiać w skrzyżowania – używamy wspólnej siatki punktów
  // Główne osie (metry; x=wschód, z=południe). Rynek: kwadrat 80x80 wokół (0,0)
  const RY = 40;
  // Ulice dookoła rynku
  road('tertiary', 'Rynek', 7, [[-RY, -RY], [RY, -RY], [RY, RY], [-RY, RY], [-RY, -RY]], 'paved');
  // DK42 – zachód (Namysłowska) i wschód (Kluczborska), przechodzi przez południową pierzeję rynku
  road('primary', 'ul. Namysłowska', 8.5, [[-RY, RY], [-160, 70], [-340, 110], [-560, 150], [-800, 175], [-1100, 210], [-1500, 260], [-2100, 330]]);
  road('primary', 'ul. Kluczborska', 8.5, [[RY, RY], [180, 80], [380, 120], [620, 150], [900, 170], [1250, 160], [1650, 140], [2200, 110]]);
  // Dworcowa na północ do dworca
  road('secondary', 'ul. Dworcowa', 7.5, [[0, -RY], [-10, -160], [-25, -320], [-30, -480], [-40, -620]]);
  road('tertiary', 'ul. Kolejowa', 6, [[-40, -620], [-300, -640], [-620, -660], [-900, -690]]);
  road('tertiary', 'ul. Kolejowa', 6, [[-40, -620], [220, -610], [480, -590], [760, -560]]);
  // Byczyńska NE
  road('secondary', 'ul. Byczyńska', 7.5, [[RY, -RY], [160, -150], [320, -300], [470, -470], [520, -560], [600, -760], [700, -1100], [820, -1600], [900, -2100]]);
  // Opolska na południe
  road('secondary', 'ul. Opolska', 7.5, [[0, RY], [10, 180], [30, 380], [40, 600], [60, 900], [90, 1300], [120, 1800], [140, 2200]]);
  // Droga do Skałąg/Krzywiczyn (zachód-północ)
  road('tertiary', 'ul. Wojska Polskiego', 7, [[-RY, -RY], [-170, -110], [-330, -200], [-520, -320], [-780, -480], [-1100, -700], [-1500, -1000], [-1900, -1300]]);
  // Uliczki śródmieścia (siatka)
  road('residential', 'ul. Kościelna', 6, [[-RY, 0], [-130, 0], [-240, 10], [-340, 20]]);
  road('residential', 'ul. Sienkiewicza', 6, [[RY, 0], [130, 0], [250, -10], [380, -20], [520, -30]]);
  road('residential', 'ul. Mickiewicza', 6, [[-130, 0], [-135, -120], [-140, -250], [-150, -380]]);
  road('residential', 'ul. Słowackiego', 6, [[130, 0], [140, -120]]);
  road('residential', 'ul. Kościuszki', 6, [[-240, 10], [-230, 120], [-220, 260], [-210, 420]]);
  road('residential', 'ul. Ogrodowa', 6, [[-210, 420], [10, 430], [30, 380]]);
  road('residential', 'ul. Polna', 6, [[30, 380], [230, 370], [420, 360], [600, 340]]);
  road('residential', 'ul. Reymonta', 6, [[250, -10], [260, 120], [270, 240], [280, 360]]);
  road('residential', 'ul. Szkolna', 6, [[380, -20], [380, 120]]);
  road('residential', 'ul. Leśna', 6, [[520, -30], [540, -200], [520, -400], [470, -470]]);
  road('residential', 'ul. Krótka', 5.5, [[-135, -120], [-10, -130]]);
  road('residential', 'ul. Zielona', 6, [[-140, -250], [-330, -260], [-520, -320]]);
  road('residential', 'ul. Fabryczna', 6, [[-25, -320], [160, -330], [320, -300]]);
  road('residential', 'ul. Brzozowa', 6, [[-150, -380], [-30, -480]]);
  road('residential', 'ul. Klonowa', 5.5, [[-340, 20], [-350, -100], [-330, -200]]);
  road('residential', 'ul. Akacjowa', 5.5, [[-340, 110], [-340, 20]]);
  road('residential', 'ul. Lipowa', 5.5, [[-560, 150], [-560, 320], [-400, 330], [-220, 260]]);
  road('residential', 'ul. Wiejska', 5.5, [[620, 150], [640, 340], [600, 340]]);
  road('residential', 'ul. Kwiatowa', 5.5, [[900, 170], [880, 360], [640, 340]]);
  road('residential', 'ul. Parkowa', 5.5, [[-160, 70], [-130, 0]]);
  road('residential', 'ul. Łąkowa', 5.5, [[180, 80], [130, 0]]);
  road('residential', 'Osiedle Młodych', 5.5, [[380, 120], [520, 110], [530, -30]]);
  road('service', '', 4, [[260, 120], [380, 120]]);
  road('track', '', 3.2, [[600, 340], [900, 700], [1100, 1200]], 'dirt');
  road('track', '', 3.2, [[-560, 320], [-800, 700], [-1100, 1100]], 'dirt');
  road('track', '', 3.2, [[-900, -690], [-1300, -200], [-1500, 260]], 'dirt');
  road('track', '', 3.2, [[760, -560], [1200, -300], [1650, 140]], 'dirt');
  road('track', '', 3.2, [[40, 600], [-400, 900], [-900, 1300]], 'dirt');
  // kolej (linia Kluczbork–Oleśnica) – na północ od centrum
  out.rails.push({ p: [-2200, -540, -1500, -580, -900, -660, -400, -690, -40, -680, 400, -660, 900, -620, 1500, -560, 2200, -480] });
  // potok
  out.waterways.push({ w: 3, n: 'Wołczyński Strumień', p: [-2200, 700, -1500, 620, -900, 560, -500, 520, -250, 560, 200, 640, 700, 720, 1300, 820, 2200, 900] });
  // przejazdy przez strumień – drogi przecinają (mosty niewidoczne – płaski teren)

  // ---------- Obszary ----------
  const rect = (x0, z0, x1, z1) => [x0, z0, x1, z0, x1, z1, x0, z1];
  out.areas.push({ k: 'paved', n: 'Rynek', p: rect(-RY + 4, -RY + 4, RY - 4, RY - 4) });
  out.areas.push({ k: 'park', n: 'Park Miejski', p: rect(-330, 140, -240, 250) });
  out.areas.push({ k: 'cemetery', n: 'Cmentarz', p: rect(560, -380, 700, -230) });
  out.areas.push({ k: 'pitch', n: 'Stadion', p: rect(300, 200, 410, 330) });
  out.areas.push({ k: 'industrial', n: 'Strefa przemysłowa', p: rect(-20, -600, 420, -380) });
  out.areas.push({ k: 'forest', n: 'Las Wołczyński', p: [-1900, -1900, -700, -1700, -600, -1100, -1300, -1000, -2000, -1300] });
  out.areas.push({ k: 'forest', n: 'Las', p: [1100, -1900, 2100, -1800, 2100, -900, 1300, -1000] });
  out.areas.push({ k: 'forest', n: 'Las', p: [-2100, 1200, -1200, 1300, -1100, 2100, -2100, 2100] });
  out.areas.push({ k: 'water', n: 'Staw', p: [-700, 420, -600, 400, -560, 470, -640, 520, -720, 490] });
  // pola dookoła
  for (let gx = -2100; gx < 2100; gx += 300) for (let gz = -2100; gz < 2100; gz += 260) {
    const cx = gx + 150, cz = gz + 130; if (Math.abs(cx) < 1000 && cz > -800 && cz < 620) continue;
    out.areas.push({ k: R() < 0.82 ? 'farmland' : 'meadow', p: rect(gx + 8, gz + 8, gx + 292 + (R() - 0.5) * 20, gz + 252) });
  }

  // ---------- Budynki ----------
  function nearRoad(x, z, m) {
    const tmp = [0, 0, 0];
    for (const [ax, az, bx, bz, w] of roadPolys) { closestOnSeg(x, z, ax, az, bx, bz, tmp); if (dist2(x, z, tmp[0], tmp[1]) < (w / 2 + m) ** 2) return true; }
    return false;
  }
  const placed = [];
  function overlaps(cx, cz, r) { for (const [x, z, rr] of placed) if (dist2(cx, cz, x, z) < (r + rr) ** 2) return true; return false; }
  function obb(cx, cz, hw, hd, ang) {
    const c = Math.cos(ang), s = Math.sin(ang); const p = [];
    for (const [a, b] of [[-hw, -hd], [hw, -hd], [hw, hd], [-hw, hd]]) p.push(Math.round((cx + a * c - b * s) * 10) / 10, Math.round((cz + a * s + b * c) * 10) / 10);
    return p;
  }
  function addB(cx, cz, hw, hd, ang, h, t, roof, name = '', lv = 1, force = false) {
    const r = Math.hypot(hw, hd);
    if (!force) { if (overlaps(cx, cz, r * 0.9)) return -1; const p = obb(cx, cz, hw, hd, ang); for (let i = 0; i < 8; i += 2) if (nearRoad(p[i], p[i + 1], 0.8)) return -1; if (nearRoad(cx, cz, 1)) return -1; }
    placed.push([cx, cz, r * 0.9]);
    out.buildings.push({ p: obb(cx, cz, hw, hd, ang), h, lv, t, n: name, roof }); return out.buildings.length - 1;
  }
  // Pierzeje rynku – kamienice
  for (let side = 0; side < 4; side++) {
    for (let k = -3; k <= 3; k++) {
      const off = k * 11.5; const d = RY + 4 + 8;
      let cx, cz, ang; if (side === 0) { cx = off; cz = -d; ang = 0; } else if (side === 1) { cx = d; cz = off; ang = Math.PI / 2; } else if (side === 2) { cx = off; cz = d; ang = 0; } else { cx = -d; cz = off; ang = Math.PI / 2; }
      if (Math.abs(off) < 6 && side !== 1) continue; // wyloty ulic
      const lv = 2 + (R() < 0.5 ? 1 : 0);
      addB(cx, cz, 5.4, 6.5, ang, lv * 3.3 + 0.5, 'apartments', R() < 0.6 ? 'hip' : 'flat', '', lv, true);
    }
  }
  // Ratusz-dom kultury w rynku? (Wołczyn – budynek w centrum rynku)
  const townhall = addB(0, 19, 12, 9, 0, 11, 'townhall', 'hip', 'Urząd Miejski', 2, true);
  // Kościół – przy ul. Kościelnej
  const church = addB(-95, -30, 9, 20, 0.05, 15, 'church', 'gable', 'Kościół parafialny', 3, true);
  // Osiedle bloków (wschód, przy Sienkiewicza/Reymonta)
  const blocks = [];
  for (let i = 0; i < 4; i++) for (let j = 0; j < 2; j++) { const b = addB([300, 352, 415, 470][i], 38 + j * 57, 22, 6.5, j ? 0 : 0.02, 4 * 2.8 + 1, 'apartments', 'flat', 'Blok ' + (i * 2 + j + 1), 4, true); if (b >= 0) blocks.push(b); }
  for (let i = 0; i < 3; i++) { const b = addB(450 + i * 30, 220 + (i % 2) * 40, 7, 22, Math.PI * 0.0, 5 * 2.8 + 1, 'apartments', 'flat', 'Blok ' + (9 + i), 5, true); if (b >= 0) blocks.push(b); }
  // Szkoła
  const school = addB(330, -90, 32, 11, 0, 10, 'school', 'flat', 'Szkoła Podstawowa', 3, true);
  // Sklepy
  const biedronka = addB(-290, 132, 22, 15, 0.12, 5.5, 'retail', 'flat', 'Biedronka', 1, true);
  const dino = addB(560, 95, 18, 13, 0.05, 5.5, 'retail', 'flat', 'Dino', 1, true);
  const zabka = addB(85, -62, 7, 6, 0, 4.5, 'retail', 'flat', 'Żabka', 1, true);
  const police = addB(-70, 78, 13, 8, 0.03, 8, 'public', 'hip', 'Komisariat Policji', 2, true);
  const station = addB(-40, -645, 18, 7, -0.03, 8, 'train_station', 'hip', 'Dworzec PKP Wołczyn', 2, true);
  const fuel = addB(400, 92, 8, 6, 0.1, 4, 'retail', 'flat', 'Stacja paliw', 1, true);
  const clinic = addB(-60, -175, 14, 9, 0, 7, 'public', 'flat', 'Przychodnia', 2, true);
  const garage = addB(240, -360, 14, 10, 0.05, 6, 'industrial', 'flat', 'Warsztat', 1, true);
  const fire = addB(-200, -60, 12, 9, 0, 8, 'public', 'flat', 'OSP Wołczyn', 2, true);
  const post = addB(100, 110, 8, 7, 0.1, 7, 'public', 'hip', 'Poczta Polska', 2, true);
  const kebab = addB(60, 64, 5, 5, 0, 4, 'retail', 'flat', 'Kebab', 1, true);
  // Zakład przemysłowy
  for (let i = 0; i < 5; i++) addB(40 + i * 75, -470 - (i % 2) * 55, 28, 18, 0, 8 + (i % 3), 'industrial', 'flat', i === 0 ? 'Zakład Mięsny' : '', 1);
  // Domy jednorodzinne wzdłuż ulic
  for (const rd of out.roads) {
    if (!['residential', 'tertiary', 'secondary', 'primary'].includes(rd.t) || rd.n === 'Rynek') continue;
    const pts = rd.i.map((i) => [out.verts[i * 2], out.verts[i * 2 + 1]]);
    for (let s = 0; s < pts.length - 1; s++) {
      const [ax, az] = pts[s], [bx, bz] = pts[s + 1]; const len = Math.hypot(bx - ax, bz - az); const dx = (bx - ax) / len, dz = (bz - az) / len; const ang = Math.atan2(dz, dx);
      const far = Math.max(Math.abs(ax), Math.abs(az)) > 1300 && Math.max(Math.abs(bx), Math.abs(bz)) > 1300; if (far && R() < 0.85) continue;
      for (let t = 12; t < len - 8; t += 17 + R() * 8) {
        for (const side of [-1, 1]) {
          if (R() < 0.12) continue;
          const px = ax + dx * t, pz = az + dz * t; const nx = -dz * side, nz = dx * side;
          const hw = 4.5 + R() * 2.5, hd = 4 + R() * 2; const off = rd.w / 2 + 5 + hd + R() * 4;
          const cx = px + nx * off, cz = pz + nz * off; const isFarm = Math.hypot(cx, cz) > 900; if (Math.abs(cx) < RY + 20 && Math.abs(cz) < RY + 20) continue;
          const b = addB(cx, cz, hw, hd, ang, 6 + R() * 2.5, 'house', R() < 0.75 ? 'gable' : 'hip', '', 2);
          if (b >= 0 && R() < 0.5) { const gx = cx + nx * (hd + 6) + dx * (hw + 2), gz = cz + nz * (hd + 6) + dz * (hw + 2); addB(gx, gz, 3, 3.2, ang, 2.6, 'garage', 'flat', '', 1); }
          if (b >= 0 && isFarm && R() < 0.6) { const gx = cx + nx * (hd + 14), gz = cz + nz * (hd + 14); addB(gx, gz, 10, 6, ang, 7, 'barn', 'gable', '', 1); }
          if (b >= 0) for (let k = 0; k < 2; k++) out.trees.push(Math.round((cx + nx * (hd + 4) + (R() - 0.5) * 12) * 10) / 10, Math.round((cz + nz * (hd + 4) + (R() - 0.5) * 12) * 10) / 10);
        }
      }
    }
  }
  // Garaże blaszaki przy osiedlu
  for (let i = 0; i < 10; i++) addB(440 + i * 6.2, -5, 3, 3, 0, 2.5, 'garage', 'flat', '', 1);
  // Parking przy Biedronce i osiedlu
  out.areas.push({ k: 'parking', p: rect(-262, 112, -238, 150) });
  out.areas.push({ k: 'parking', p: rect(545, 58, 590, 78) });
  out.areas.push({ k: 'parking', p: rect(280, 140, 470, 156) });

  const C = (bi) => { const p = out.buildings[bi].p; let x = 0, z = 0; for (let i = 0; i < 8; i += 2) { x += p[i]; z += p[i + 1]; } return [x / 4, z / 4]; };
  const P = (k, n, b, bi) => { if (bi < 0) return; const [x, z] = C(bi); out.pois.push({ k, n, b, x, z, bi }); };
  P('convenience', 'Żabka', 'Żabka', zabka); P('supermarket', 'Biedronka', 'Biedronka', biedronka); P('supermarket', 'Dino', 'Dino', dino);
  P('police', 'Komisariat Policji w Wołczynie', '', police); P('station', 'Wołczyn', 'PKP', station); P('fuel', 'Stacja paliw', '', fuel);
  P('church', 'Kościół parafialny', '', church); P('school', 'Szkoła Podstawowa', '', school); P('townhall', 'Urząd Miejski w Wołczynie', '', townhall);
  P('clinic', 'Przychodnia', '', clinic); P('car_repair', 'Warsztat', '', garage); P('fire_station', 'OSP Wołczyn', '', fire); P('post', 'Poczta Polska', '', post); P('fast_food', 'Kebab', '', kebab);
  out.pois.push({ k: 'market', n: 'Rynek', b: '', x: 0, z: -15 });
  out.pois.push({ k: 'cemetery', n: 'Cmentarz', b: '', x: 630, z: -300 });
  out.pois.push({ k: 'sport', n: 'Stadion', b: '', x: 355, z: 265 });
  // drzewa w parku, na cmentarzu i wzdłuż dróg
  for (let i = 0; i < 160; i++) out.trees.push(Math.round(-330 + R() * 90), Math.round(140 + R() * 110));
  for (let i = 0; i < 80; i++) out.trees.push(Math.round(560 + R() * 140), Math.round(-380 + R() * 150));
  let minX = -2200, minZ = -2200, maxX = 2200, maxZ = 2200; out.bounds = [minX, minZ, maxX, maxZ];
  return out;
}
