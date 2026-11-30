// Pojazdy: modele (polskie klasyki – nazwy fikcyjne) i fizyka zręcznościowa
import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { textTexture } from '../world/textures.js';
import { clamp, lerp, angDiff, pick } from '../util.js';

// prof: punkty profilu bocznego jako ułamki [długość -0.5..0.5, wysokość 0..1]
const SEDAN = [[-0.5, 0.2], [0.5, 0.2], [0.5, 0.48], [0.47, 0.56], [0.2, 0.62], [0.06, 0.95], [-0.27, 0.97], [-0.4, 0.66], [-0.5, 0.6], [-0.5, 0.2]];
const SEDAN_G = [[0.19, 0.62], [0.05, 0.92], [-0.26, 0.94], [-0.38, 0.66]];
const HATCH = [[-0.5, 0.2], [0.5, 0.2], [0.5, 0.5], [0.46, 0.57], [0.22, 0.63], [0.05, 0.95], [-0.4, 0.96], [-0.5, 0.62], [-0.5, 0.2]];
const HATCH_G = [[0.21, 0.63], [0.04, 0.92], [-0.39, 0.93], [-0.48, 0.64]];
const MALUCH = [[-0.5, 0.18], [0.5, 0.18], [0.5, 0.48], [0.44, 0.58], [0.2, 0.62], [0.05, 0.96], [-0.3, 0.97], [-0.5, 0.6], [-0.5, 0.18]];
const MALUCH_G = [[0.19, 0.62], [0.04, 0.93], [-0.29, 0.94], [-0.47, 0.62]];
const KOMBI = [[-0.5, 0.2], [0.5, 0.2], [0.5, 0.48], [0.47, 0.56], [0.22, 0.62], [0.07, 0.95], [-0.47, 0.95], [-0.5, 0.6], [-0.5, 0.2]];
const KOMBI_G = [[0.21, 0.62], [0.06, 0.92], [-0.46, 0.92], [-0.49, 0.63]];
const VAN = [[-0.5, 0.12], [0.5, 0.12], [0.5, 0.45], [0.46, 0.55], [0.38, 0.95], [-0.5, 0.97], [-0.5, 0.12]];
const VAN_G = [[0.474, 0.56], [0.404, 0.9], [0.12, 0.9], [0.12, 0.56]];
const BUS = [[-0.5, 0.1], [0.5, 0.1], [0.5, 0.95], [0.47, 0.99], [-0.48, 0.99], [-0.5, 0.95], [-0.5, 0.1]];
const BUS_G = [[0.506, 0.5], [0.506, 0.92], [-0.506, 0.92], [-0.506, 0.52]];
const COUPE = [[-0.5, 0.2], [0.5, 0.2], [0.5, 0.45], [0.47, 0.53], [0.18, 0.6], [0.0, 0.94], [-0.25, 0.95], [-0.38, 0.64], [-0.5, 0.6], [-0.5, 0.2]];
const COUPE_G = [[0.17, 0.6], [-0.01, 0.91], [-0.24, 0.92], [-0.36, 0.64]];

// szyby liczone z profilu nadwozia: [podstawa szyby przedniej, przód dachu, tył dachu, podstawa tylnej szyby]
function glassFrom(prof, idx, back = true) {
  const [a, b, c, d] = idx.map((i) => prof[i]); const drop = 0.04, off = 0.014;
  const onLine = (p, q, y) => { const t = (y - p[1]) / (q[1] - p[1] || 1e-6); return [p[0] + (q[0] - p[0]) * t, y]; };
  const f0 = [a[0] + off, a[1] + 0.01], f1 = onLine(a, b, b[1] - drop); f1[0] += off;
  const r1 = onLine(d, c, c[1] - drop); r1[0] -= back ? off : -0.02; const r0 = [d[0] - (back ? off : -0.02), d[1] + 0.01];
  return [f0, f1, r1, r0];
}
export const VTYPES = {
  maluch: { name: 'Maluszek 126', prof: MALUCH, glass: glassFrom(MALUCH, [4, 5, 6, 7]), L: 3.05, W: 1.38, H: 1.34, mass: 600, vmax: 31, acc: 4.0, grip: 7.5, steer: 0.62, wr: 0.27, value: 900, colors: ['#c8302a', '#f0d030', '#e8e8e0', '#3a6aa8', '#78a040', '#e07a20', '#5a3a2a'], snd: 0.7 },
  polonez: { name: 'Polonia Caro', prof: HATCH, glass: glassFrom(HATCH, [4, 5, 6, 7]), L: 4.32, W: 1.65, H: 1.38, mass: 1150, vmax: 43, acc: 5.2, grip: 7.8, steer: 0.55, wr: 0.31, value: 1800, colors: ['#8a1a1a', '#e8e8e0', '#2a4a7a', '#4a5a3a', '#b8b8b8', '#1a1a1a', '#6a4a2a'], snd: 0.85 },
  passat: { name: 'Passacik B5 TDI', prof: KOMBI, glass: glassFrom(KOMBI, [4, 5, 6, 7]), L: 4.7, W: 1.74, H: 1.46, mass: 1380, vmax: 53, acc: 6.6, grip: 8.6, steer: 0.52, wr: 0.32, value: 6500, colors: ['#1a1a1a', '#b8bcc0', '#2a3a5a', '#6a6e74', '#e8e8e8', '#3a2a2a', '#4a5a5a'], snd: 0.95 },
  golf: { name: 'Golfik III', prof: HATCH, glass: glassFrom(HATCH, [4, 5, 6, 7]), L: 4.02, W: 1.7, H: 1.42, mass: 1100, vmax: 50, acc: 6.4, grip: 8.8, steer: 0.56, wr: 0.31, value: 3500, colors: ['#c8c8c8', '#1a3a7a', '#8a0a0a', '#1a1a1a', '#2a5a2a', '#e8e8e0'], snd: 0.9 },
  tico: { name: 'Tikus', prof: HATCH, glass: glassFrom(HATCH, [4, 5, 6, 7]), L: 3.34, W: 1.4, H: 1.39, mass: 640, vmax: 36, acc: 4.6, grip: 7.6, steer: 0.6, wr: 0.27, value: 1100, colors: ['#e8e8e0', '#a0c0e0', '#c83a2a', '#e8d040', '#40a060'], snd: 0.75 },
  bmw: { name: 'Beemka E46', prof: COUPE, glass: glassFrom(COUPE, [4, 5, 6, 7]), L: 4.47, W: 1.74, H: 1.39, mass: 1400, vmax: 64, acc: 9.2, grip: 9.4, steer: 0.52, wr: 0.32, value: 14000, colors: ['#101010', '#e8e8e8', '#3a6ad8', '#9a9ea4', '#6a0a14'], snd: 1.05, sporty: true },
  zuk: { name: 'Żuczek A-07', prof: VAN, glass: VAN_G, L: 4.6, W: 1.92, H: 2.1, mass: 1700, vmax: 33, acc: 3.6, grip: 6.8, steer: 0.5, wr: 0.34, value: 1600, colors: ['#4a6a3a', '#c8c0a8', '#2a4a8a', '#a82a2a', '#e8e8e0'], snd: 0.7, van: true },
  lublin: { name: 'Lublinek Dostawczy', prof: VAN, glass: VAN_G, L: 5.0, W: 2.0, H: 2.3, mass: 2100, vmax: 38, acc: 4.2, grip: 7.0, steer: 0.48, wr: 0.36, value: 2800, colors: ['#e8e8e8', '#e8d030', '#3a5a8a', '#7a7a7a'], snd: 0.75, van: true },
  police: { name: 'Radiowóz', prof: KOMBI, glass: glassFrom(KOMBI, [4, 5, 6, 7]), L: 4.7, W: 1.76, H: 1.48, mass: 1450, vmax: 58, acc: 8.0, grip: 9.2, steer: 0.54, wr: 0.32, value: 0, colors: ['#f4f4f4'], snd: 1.0, police: true },
  atvan: { name: 'Furgon AT', prof: VAN, glass: VAN_G, L: 5.2, W: 2.0, H: 2.35, mass: 2600, vmax: 47, acc: 6.0, grip: 8.0, steer: 0.48, wr: 0.36, value: 0, colors: ['#1a1c20'], snd: 0.9, police: true, at: true, van: true },
  bus: { name: 'Autosanek PKS', prof: BUS, glass: BUS_G, L: 10.2, W: 2.5, H: 3.05, mass: 9000, vmax: 26, acc: 2.4, grip: 6.5, steer: 0.5, wr: 0.5, value: 4000, colors: ['#e8e0c8', '#d84a2a', '#3a6a9a'], snd: 0.55, bus: true },
  tractor: { name: 'Ursusik C-330', L: 3.3, W: 1.7, H: 2.3, mass: 1900, vmax: 11, acc: 2.2, grip: 8, steer: 0.62, wr: 0.36, value: 2200, colors: ['#c83228', '#3a7a3a'], snd: 0.5, tractor: true },
  komar: { name: 'Komarek', bike: true, L: 1.75, W: 0.6, H: 1.1, mass: 120, vmax: 15, acc: 3.5, grip: 8.5, steer: 0.75, wr: 0.3, value: 400, colors: ['#3a6aa8', '#c83228', '#e8d030', '#2a8a4a'], snd: 1.4 },
  wsk: { name: 'WSK-a 125', bike: true, L: 2.0, W: 0.7, H: 1.15, mass: 160, vmax: 27, acc: 5.2, grip: 8.8, steer: 0.7, wr: 0.33, value: 900, colors: ['#8a1a1a', '#1a3a7a', '#2a2a2a', '#4a7a3a'], snd: 1.25 },
};
export const CIVIL_TYPES = ['maluch', 'maluch', 'polonez', 'polonez', 'passat', 'passat', 'passat', 'golf', 'golf', 'tico', 'bmw', 'zuk', 'lublin', 'tractor', 'wsk', 'komar'];

const matCache = new Map();
function paintMat(color) { let m = matCache.get(color); if (!m) { m = new THREE.MeshStandardMaterial({ color, metalness: 0.45, roughness: 0.38 }); matCache.set(color, m); } return m; }
const M = {
  glass: new THREE.MeshStandardMaterial({ color: 0x1c2630, metalness: 0.9, roughness: 0.08, transparent: true, opacity: 0.88 }),
  tire: new THREE.MeshStandardMaterial({ color: 0x161616, roughness: 0.9 }),
  rim: new THREE.MeshStandardMaterial({ color: 0xb0b4b8, metalness: 0.85, roughness: 0.3 }),
  dark: new THREE.MeshStandardMaterial({ color: 0x1a1a1a, roughness: 0.6 }),
  chrome: new THREE.MeshStandardMaterial({ color: 0xd0d0d0, metalness: 1, roughness: 0.15 }),
  head: new THREE.MeshStandardMaterial({ color: 0xfff8e0, emissive: 0xfff0c0, emissiveIntensity: 0.3 }),
  tail: new THREE.MeshStandardMaterial({ color: 0x8a0a0a, emissive: 0xff1010, emissiveIntensity: 0.25 }),
  blue: new THREE.MeshStandardMaterial({ color: 0x1030a0, emissive: 0x2050ff, emissiveIntensity: 0 }),
  red: new THREE.MeshStandardMaterial({ color: 0xa01010, emissive: 0xff2020, emissiveIntensity: 0 }),
  stripe: new THREE.MeshStandardMaterial({ color: 0x1a3a9a, metalness: 0.3, roughness: 0.4 }),
  burnt: new THREE.MeshStandardMaterial({ color: 0x1e1c1a, roughness: 1, metalness: 0.2 }),
  plate: new THREE.MeshStandardMaterial({ color: 0xf0f0f0, roughness: 0.5 }),
  seat: new THREE.MeshStandardMaterial({ color: 0x2a2a2e, roughness: 0.9 }),
};
let policeText = null, atText = null;
const wheelGeo = (() => { const t = new THREE.CylinderGeometry(1, 1, 1, 14); t.rotateZ(Math.PI / 2); return t; })();
const rimGeo = (() => { const t = new THREE.CylinderGeometry(0.62, 0.62, 1.04, 10); t.rotateZ(Math.PI / 2); return t; })();
const geoCache = new Map();
function profileGeo(prof, L, H, W, bevel) {
  const key = prof.length + ':' + prof[0][0] + prof[3][1] + ':' + L + H + W;
  if (geoCache.has(key)) return geoCache.get(key);
  const s = new THREE.Shape(); prof.forEach(([x, y], i) => (i ? s.lineTo(x * L, y * H) : s.moveTo(x * L, y * H)));
  const g = new THREE.ExtrudeGeometry(s, { depth: W - bevel * 2, bevelEnabled: bevel > 0, bevelThickness: bevel, bevelSize: bevel, bevelSegments: 2, steps: 1 });
  g.translate(0, 0, -(W - bevel * 2) / 2); g.rotateY(-Math.PI / 2); g.computeVertexNormals(); geoCache.set(key, g); return g;
}

export function buildVehicleMesh(type, color) {
  const T = VTYPES[type]; const root = new THREE.Group(); const body = new THREE.Group(); root.add(body);
  const paint = paintMat(color); const wheels = []; const parts = { root, body, wheels, lights: {}, paint };
  if (T.bike) return buildBike(T, color, parts);
  if (T.tractor) return buildTractor(T, color, parts);
  const { L, W, H, wr } = T;
  const shell = new THREE.Mesh(profileGeo(T.prof, L, H, W, 0.06), paint); shell.castShadow = true; shell.receiveShadow = true; body.add(shell); parts.shell = shell;
  const gs = new THREE.Shape(); T.glass.forEach(([x, y], i) => (i ? gs.lineTo(x * L, y * H) : gs.moveTo(x * L, y * H)));
  const gg = new THREE.ExtrudeGeometry(gs, { depth: W + 0.02, bevelEnabled: false }); gg.translate(0, 0, -(W + 0.02) / 2); gg.rotateY(-Math.PI / 2);
  const glass = new THREE.Mesh(gg, M.glass); body.add(glass);
  // zderzaki, grill, światła, tablice
  const bump = new THREE.BoxGeometry(W + 0.04, 0.16, 0.12);
  const fb = new THREE.Mesh(bump, T.bus ? paint : M.dark); fb.position.set(0, 0.22 * H + 0.12, L / 2 + 0.02); body.add(fb);
  const rb = fb.clone(); rb.position.z = -L / 2 - 0.02; body.add(rb);
  const hl = new THREE.BoxGeometry(0.28, 0.12, 0.05); const yF = T.bus ? 0.3 * H : 0.44 * H;
  for (const s of [-1, 1]) { const m = new THREE.Mesh(hl, M.head); m.position.set(s * (W / 2 - 0.25), yF, L / 2 + 0.005); body.add(m); const t = new THREE.Mesh(hl, M.tail); t.position.set(s * (W / 2 - 0.22), T.van ? 0.4 * H : 0.5 * H, -L / 2 - 0.005); body.add(t); }
  const grill = new THREE.Mesh(new THREE.BoxGeometry(W * 0.4, 0.1, 0.03), M.dark); grill.position.set(0, yF, L / 2 + 0.01); body.add(grill);
  const plate = new THREE.BoxGeometry(0.52, 0.12, 0.02); const pf = new THREE.Mesh(plate, M.plate); pf.position.set(0, 0.22 * H + 0.12, L / 2 + 0.09); body.add(pf); const pr = pf.clone(); pr.position.z = -L / 2 - 0.09; body.add(pr);
  // lusterka
  if (!T.bus) for (const s of [-1, 1]) { const mm = new THREE.Mesh(new THREE.BoxGeometry(0.16, 0.1, 0.08), paint); mm.position.set(s * (W / 2 + 0.06), 0.66 * H, (T.glass[0][0]) * L - 0.05); body.add(mm); }
  // wnętrze (siedzenia widoczne przez szyby)
  if (!T.bus) { const seat = new THREE.Mesh(new THREE.BoxGeometry(W * 0.8, 0.5, 0.5), M.seat); seat.position.set(0, 0.55 * H, -0.1 * L); body.add(seat); }
  // koła
  const axF = L / 2 - (T.bus ? 2.2 : Math.max(0.62, L * 0.17)), axR = -L / 2 + (T.bus ? 2.4 : Math.max(0.6, L * 0.17));
  for (const [z, front] of [[axF, true], [axR, false]]) for (const s of [-1, 1]) {
    const wg = new THREE.Group(); wg.position.set(s * (W / 2 - 0.16), wr, z); const spin = new THREE.Group(); wg.add(spin);
    const tire = new THREE.Mesh(wheelGeo, M.tire); tire.scale.set(0.22, wr, wr); spin.add(tire); const rim = new THREE.Mesh(rimGeo, M.rim); rim.scale.set(0.22, wr, wr); spin.add(rim); tire.castShadow = true;
    root.add(wg); wheels.push({ g: wg, spin, front });
  }
  parts.axF = axF; parts.axR = axR;
  if (T.police) {
    if (!T.at) {
      const stripe = new THREE.Mesh(new THREE.BoxGeometry(W + 0.025, 0.12, L * 0.92), M.stripe); stripe.position.set(0, 0.42 * H, -0.02 * L); body.add(stripe);
      if (!policeText) policeText = new THREE.MeshBasicMaterial({ map: textTexture('POLICJA', { bg: '#f4f4f4', fg: '#1a3a9a', w: 512, h: 96 }), toneMapped: true });
      for (const s of [-1, 1]) { const pl = new THREE.Mesh(new THREE.PlaneGeometry(1.5, 0.28), policeText); pl.position.set(s * (W / 2 + 0.015), 0.53 * H, -0.12 * L); pl.rotation.y = s * Math.PI / 2; body.add(pl); }
      const hood = new THREE.Mesh(new THREE.PlaneGeometry(1.0, 0.2), policeText); hood.rotation.x = -Math.PI / 2 + 0.1; hood.position.set(0, 0.625 * H, 0.36 * L); hood.rotation.z = Math.PI; body.add(hood);
    } else {
      if (!atText) atText = new THREE.MeshBasicMaterial({ map: textTexture('POLICJA • SPKP', { bg: '#1a1c20', fg: '#e8e8e8', w: 512, h: 96 }) });
      for (const s of [-1, 1]) { const pl = new THREE.Mesh(new THREE.PlaneGeometry(2.2, 0.34), atText); pl.position.set(s * (W / 2 + 0.015), 0.45 * H, -0.1 * L); pl.rotation.y = s * Math.PI / 2; body.add(pl); }
    }
    const bar = new THREE.Group(); bar.position.set(0, H * 0.97 + 0.06, T.at ? 0.3 * L : -0.08 * L);
    const base = new THREE.Mesh(new THREE.BoxGeometry(1.1, 0.08, 0.26), M.dark); bar.add(base);
    const bl = new THREE.Mesh(new THREE.BoxGeometry(0.48, 0.1, 0.24), M.blue.clone()); bl.position.set(-0.28, 0.08, 0); bar.add(bl);
    const br = new THREE.Mesh(new THREE.BoxGeometry(0.48, 0.1, 0.24), M.blue.clone()); br.position.set(0.28, 0.08, 0); bar.add(br);
    body.add(bar); parts.lights.bar = [bl, br];
  }
  if (T.bus) {
    const doorM = new THREE.Mesh(new THREE.BoxGeometry(0.03, 2.0, 1.0), M.glass); doorM.position.set(-(W / 2 + 0.01), 1.3, L / 2 - 1.1); body.add(doorM);
    const sign = new THREE.Mesh(new THREE.PlaneGeometry(1.6, 0.3), new THREE.MeshBasicMaterial({ map: textTexture('WOŁCZYN - KLUCZBORK', { bg: '#101010', fg: '#ffa020', w: 512, h: 96, font: 'monospace' }) })); sign.position.set(0, H * 0.9, L / 2 + 0.01); body.add(sign);
    const stripe = new THREE.Mesh(new THREE.BoxGeometry(W + 0.02, 0.3, L * 0.98), paintMat('#c83a20')); stripe.position.set(0, 0.32 * H, 0); body.add(stripe);
  }
  root.traverse((o) => { if (o.isMesh) o.castShadow = true; });
  return parts;
}
function buildBike(T, color, parts) {
  const { root, body, wheels } = parts; const paint = parts.paint;
  const frame = new THREE.Mesh(new THREE.BoxGeometry(0.22, 0.32, T.L * 0.55), paint); frame.position.set(0, 0.6, 0); body.add(frame);
  const tank = new THREE.Mesh(new THREE.BoxGeometry(0.3, 0.2, 0.45), paint); tank.position.set(0, 0.82, 0.18); body.add(tank);
  const seat = new THREE.Mesh(new THREE.BoxGeometry(0.26, 0.1, 0.6), M.seat); seat.position.set(0, 0.86, -0.28); body.add(seat);
  const fork = new THREE.Mesh(new THREE.BoxGeometry(0.06, 0.7, 0.06), M.chrome); fork.position.set(0, 0.62, T.L / 2 - 0.3); fork.rotation.x = -0.35; body.add(fork);
  const bar = new THREE.Mesh(new THREE.BoxGeometry(0.7, 0.04, 0.04), M.chrome); bar.position.set(0, 1.0, T.L / 2 - 0.42); body.add(bar);
  const lamp = new THREE.Mesh(new THREE.SphereGeometry(0.08, 8, 6), M.head); lamp.position.set(0, 0.9, T.L / 2 - 0.22); body.add(lamp);
  const exh = new THREE.Mesh(new THREE.CylinderGeometry(0.04, 0.04, 0.7, 6), M.chrome); exh.rotation.x = Math.PI / 2; exh.position.set(-0.16, 0.35, -0.25); body.add(exh);
  for (const [z, front] of [[T.L / 2 - 0.32, true], [-T.L / 2 + 0.32, false]]) { const wg = new THREE.Group(); wg.position.set(0, T.wr, z); const spin = new THREE.Group(); wg.add(spin); const tire = new THREE.Mesh(wheelGeo, M.tire); tire.scale.set(0.1, T.wr, T.wr); spin.add(tire); const rim = new THREE.Mesh(rimGeo, M.rim); rim.scale.set(0.1, T.wr * 0.8, T.wr * 0.8); spin.add(rim); body.add(wg); wheels.push({ g: wg, spin, front }); }
  parts.axF = T.L / 2 - 0.32; parts.axR = -T.L / 2 + 0.32;
  root.traverse((o) => { if (o.isMesh) o.castShadow = true; }); return parts;
}
function buildTractor(T, color, parts) {
  const { root, body, wheels } = parts; const paint = parts.paint;
  const hood = new THREE.Mesh(new THREE.BoxGeometry(0.75, 0.75, 1.6), paint); hood.position.set(0, 1.05, 0.7); body.add(hood);
  const cab = new THREE.Mesh(new THREE.BoxGeometry(1.2, 0.15, 1.1), paint); cab.position.set(0, 2.25, -0.55); body.add(cab);
  for (const [x, z] of [[-0.55, -0.05], [0.55, -0.05], [-0.55, -1.05], [0.55, -1.05]]) { const p = new THREE.Mesh(new THREE.BoxGeometry(0.06, 1.3, 0.06), M.dark); p.position.set(x, 1.6, z); body.add(p); }
  const seat = new THREE.Mesh(new THREE.BoxGeometry(0.5, 0.15, 0.5), M.seat); seat.position.set(0, 1.25, -0.6); body.add(seat);
  const stack = new THREE.Mesh(new THREE.CylinderGeometry(0.05, 0.05, 0.8, 6), M.dark); stack.position.set(0.25, 1.8, 1.1); body.add(stack);
  const fend = new THREE.Mesh(new THREE.BoxGeometry(1.75, 0.08, 0.95), paint); fend.position.set(0, 1.42, -0.6); body.add(fend);
  for (const [z, r, front, xw] of [[1.15, 0.36, true, 0.65], [-0.6, 0.72, false, 0.78]]) for (const s of [-1, 1]) { const wg = new THREE.Group(); wg.position.set(s * xw, r, z); const spin = new THREE.Group(); wg.add(spin); const tire = new THREE.Mesh(wheelGeo, M.tire); tire.scale.set(front ? 0.2 : 0.38, r, r); spin.add(tire); const rim = new THREE.Mesh(rimGeo, paintMat('#e8c020')); rim.scale.set(front ? 0.21 : 0.39, r * 0.6, r * 0.6); spin.add(rim); root.add(wg); wheels.push({ g: wg, spin, front, r }); }
  parts.axF = 1.15; parts.axR = -0.6; root.traverse((o) => { if (o.isMesh) o.castShadow = true; }); return parts;
}

let VID = 1;
export class Vehicle {
  constructor(type, color, x, z, h) {
    this.id = VID++; this.type = type; this.T = VTYPES[type]; const T = this.T;
    this.color = color || pick(T.colors);
    this.parts = buildVehicleMesh(type, this.color); this.mesh = this.parts.root;
    this.pos = new THREE.Vector3(x, 0, z); this.h = h; this.vx = 0; this.vz = 0; this.yawRate = 0;
    this.steer = 0; this.throttle = 0; this.brake = 0; this.handbrake = false; this.steerVis = 0;
    this.health = 1000; this.burnT = 0; this.wrecked = false; this.driver = null; this.passengers = [];
    this.siren = false; this.sirenT = 0; this.locked = Math.random() < 0.25; this.alarm = 0; this.lightsOn = false;
    this.radius = T.W / 2; this.mesh.position.copy(this.pos); this.mesh.rotation.y = h;
    this.pitch = 0; this.roll = 0; this.lastHit = 0; this.smokeT = 0; this.horn = 0; this.persist = false; this.ownedByPlayer = false;
    this.wheelSpin = 0; this.airT = 0; this.bike = !!T.bike; this.lean = 0;
  }
  get speed() { return Math.hypot(this.vx, this.vz); }
  get fwdSpeed() { return this.vx * Math.sin(this.h) + this.vz * Math.cos(this.h); }
  get kmh() { return Math.round(this.speed * 3.6); }
  // punkty kolizyjne (koła wzdłuż osi auta)
  circles(out = []) {
    const T = this.T; const r = T.bike ? 0.4 : T.W / 2 * 0.98; const n = T.bus ? 4 : T.bike ? 2 : 3; const span = T.L / 2 - r; const sh = Math.sin(this.h), chh = Math.cos(this.h);
    out.length = 0; for (let i = 0; i < n; i++) { const t = n === 1 ? 0 : -span + (2 * span * i) / (n - 1); out.push([this.pos.x + sh * t, this.pos.z + chh * t, r, t]); } return out;
  }
  // fizyka – sterowanie: throttle -1..1, steer -1..1 (prawo +), handbrake
  update(dt, world, surface = 'road') {
    const T = this.T;
    if (this.wrecked) { this.throttle = 0; this.vx *= Math.exp(-3 * dt); this.vz *= Math.exp(-3 * dt); this.yawRate *= Math.exp(-3 * dt); }
    const sh = Math.sin(this.h), chh = Math.cos(this.h);
    let vf = this.vx * sh + this.vz * chh; let vs = this.vx * -chh + this.vz * sh; // vs: prędkość w prawo
    const grip0 = surface === 'road' ? 1 : surface === 'dirt' ? 0.85 : surface === 'water' ? 0.4 : 0.72;
    const wet = this.world_wet || 0; const grip = T.grip * grip0 * (1 - wet * 0.22);
    const vmax = T.vmax * (surface === 'grass' ? 0.6 : surface === 'water' ? 0.3 : surface === 'dirt' ? 0.85 : 1) * (this.health < 300 ? 0.7 : 1);
    // silnik i hamulce
    const thr = this.throttle; let acc = 0;
    if (thr > 0) { if (vf < -0.5) acc = 12 * thr; else acc = T.acc * thr * clamp(1.15 - Math.max(0, vf) / vmax, 0, 1.1); }
    else if (thr < 0) { if (vf > 0.5) acc = 12 * thr; else acc = T.acc * 0.55 * thr * clamp(1 + vf / (vmax * 0.35), 0, 1); }
    vf += acc * dt;
    const drag = 0.004 * vf * Math.abs(vf) + 0.25 * Math.sign(vf) * (thr === 0 ? 1.2 : 0.3);
    vf -= drag * dt * (Math.abs(vf) > 0.05 ? 1 : 0); if (thr === 0 && Math.abs(vf) < 0.3) vf *= Math.exp(-6 * dt);
    if (this.handbrake) vf *= Math.exp(-1.6 * dt);
    // sterowanie
    const steerTarget = this.steer * T.steer * clamp(1.25 - Math.abs(vf) / 70, 0.32, 1);
    this.steerVis += (steerTarget - this.steerVis) * (1 - Math.exp(-10 * dt));
    const wb = Math.max(1.2, (this.parts.axF - this.parts.axR) || T.L * 0.6);
    let targetYaw = -(vf / wb) * Math.tan(this.steerVis);
    const gripYaw = this.handbrake ? 3.5 : 9;
    this.yawRate += (targetYaw - this.yawRate) * (1 - Math.exp(-gripYaw * dt * grip0));
    if (this.handbrake && Math.abs(vf) > 5) this.yawRate += -this.steer * 1.4 * dt * Math.sign(vf);
    this.h += this.yawRate * dt;
    // przyczepność boczna
    const lat = this.handbrake ? grip * 0.18 : grip;
    vs *= Math.exp(-lat * dt);
    const sh2 = Math.sin(this.h), ch2 = Math.cos(this.h);
    const nvx = sh2 * vf + -ch2 * vs, nvz = ch2 * vf + sh2 * vs;
    const ax = (nvx - this.vx) / dt, az = (nvz - this.vz) / dt;
    this.vx = nvx; this.vz = nvz;
    // ruch z podkrokami i kolizje ze światem
    const sp = this.speed; const steps = Math.max(1, Math.ceil((sp * dt) / 0.5)); let impact = 0; const res = this._res || (this._res = { hit: false });
    for (let s = 0; s < steps; s++) {
      this.pos.x += (this.vx * dt) / steps; this.pos.z += (this.vz * dt) / steps;
      const cs = this.circles(this._cs || (this._cs = []));
      for (const c of cs) {
        const p = { x: c[0], z: c[1] }; world.collideCircle(p, c[2], 0.6, res);
        if (res.hit) {
          const dx = p.x - c[0], dz = p.z - c[1]; this.pos.x += dx; this.pos.z += dz;
          const vn = this.vx * res.nx + this.vz * res.nz;
          if (vn < 0) { impact = Math.max(impact, -vn); this.vx -= vn * res.nx * 1.25; this.vz -= vn * res.nz * 1.25; this.vx *= 0.92; this.vz *= 0.92; const torque = c[3] * (vn) * 0.06; this.yawRate += torque; }
        }
      }
    }
    if (impact > 4) this.damage(impact * impact * 1.6, 'crash', impact);
    this.lastImpact = impact;
    // wizualne: przechył, kołysanie
    const longA = ax * sh2 + az * ch2, latA = ax * -ch2 + az * sh2;
    this.pitch += (clamp(-longA * 0.006, -0.06, 0.06) - this.pitch) * (1 - Math.exp(-6 * dt));
    this.roll += (clamp(latA * 0.006, -0.07, 0.07) - this.roll) * (1 - Math.exp(-6 * dt));
    if (this.bike) { const tl = clamp(-this.yawRate * Math.abs(vf) * 0.05, -0.7, 0.7); this.lean += (tl - this.lean) * (1 - Math.exp(-6 * dt)); }
    this.wheelSpin += (vf / T.wr) * dt;
    // spalanie
    if (this.health <= 0 && !this.wrecked) { this.burnT += dt; if (this.burnT > 5) this.explode = true; }
  }
  damage(amount, kind, impact) { if (this.wrecked) return; this.health -= amount; this.lastDamage = kind; if (this.health < 0) this.health = 0; }
  sync(night) {
    const m = this.mesh; m.position.set(this.pos.x, 0, this.pos.z); m.rotation.y = this.h;
    const b = this.parts.body; b.rotation.x = this.pitch; b.rotation.z = this.bike ? this.lean : this.roll; if (!this.bike) b.position.y = 0;
    for (const w of this.parts.wheels) { w.spin.rotation.x = this.wheelSpin; if (w.front) w.g.rotation.y = -this.steerVis * (this.bike ? 0.6 : 1); }
    // światła
    const L = this.parts.lights; if (L.bar) { this.sirenT += 0.016; const on = this.siren ? Math.floor(this.sirenT * 8) % 2 : -1; L.bar[0].material.emissiveIntensity = on === 0 ? 4 : on === -1 ? 0 : 0.1; L.bar[1].material.emissiveIntensity = on === 1 ? 4 : on === -1 ? 0 : 0.1; }
  }
  setWrecked() {
    this.wrecked = true; this.health = 0; this.siren = false;
    this.mesh.traverse((o) => { if (o.isMesh && o.material !== M.tire) o.material = M.burnt; });
  }
  doorPos(side = 1) { // side: 1 = lewe drzwi (kierowca)
    const T = this.T; const off = T.W / 2 + 0.6; const sh = Math.sin(this.h), chh = Math.cos(this.h);
    const lx = side * off, lz = T.bike ? 0 : T.L * 0.08; return { x: this.pos.x + lx * chh + lz * sh, z: this.pos.z - lx * sh + lz * chh };
  }
  seatPos() { const T = this.T; const sh = Math.sin(this.h), chh = Math.cos(this.h); const lx = T.bike || T.tractor ? 0 : T.W * 0.2, lz = T.bike ? -0.25 : T.tractor ? -0.6 : T.bus ? T.L / 2 - 1.2 : -0.05 * T.L; return { x: this.pos.x + lx * chh + lz * sh, y: T.bike ? 0.32 : T.tractor ? 0.85 : T.bus ? 0.9 : T.van ? 0.35 : 0.08, z: this.pos.z - lx * sh + lz * chh }; }
  dispose() { /* geometrie współdzielone – bez zwalniania */ }
}
export const VMATS = M;
