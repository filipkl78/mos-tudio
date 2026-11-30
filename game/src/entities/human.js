// Model postaci (niskopoligonowy, animowany proceduralnie)
import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { clamp, lerp, damp, pick } from '../util.js';

export const humanMat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.8, metalness: 0 });
const tmpC = new THREE.Color();
function colored(geo, color) { const c = tmpC.set(color); const n = geo.attributes.position.count; const arr = new Float32Array(n * 3); for (let i = 0; i < n; i++) { arr[i * 3] = c.r; arr[i * 3 + 1] = c.g; arr[i * 3 + 2] = c.b; } geo.setAttribute('color', new THREE.BufferAttribute(arr, 3)); if (geo.index) geo = geo.toNonIndexed(); return geo; }
function part(geo, color, x = 0, y = 0, z = 0, sx = 1, sy = 1, sz = 1, rx = 0) { const g = geo.clone(); g.scale(sx, sy, sz); if (rx) g.rotateX(rx); g.translate(x, y, z); return colored(g.index ? g : g, color); }
const G = {
  cap: (r, l) => new THREE.CapsuleGeometry(r, l, 2, 7),
  box: new THREE.BoxGeometry(1, 1, 1),
  sph: new THREE.SphereGeometry(1, 10, 8),
  cyl: new THREE.CylinderGeometry(1, 1, 1, 9),
  torso: (() => { const g = new THREE.CylinderGeometry(0.2, 0.16, 0.56, 9, 1); g.scale(1, 1, 0.62); return g; })(),
};
function merge(list) { return mergeGeometries(list.map((g) => (g.index ? g.toNonIndexed() : g)), false); }

export const SKIN = ['#f1c8a8', '#e8b896', '#d9a27e', '#c68c66', '#f5d5bc', '#b57a55'];
export const HAIR = ['#2a1d14', '#3d2a1c', '#5a3e28', '#8a6a3a', '#c8a060', '#1a1a1a', '#9a9a9a', '#d8d8d8', '#6a2c1a'];
const SHIRT = ['#2b4a8a', '#8a2b2b', '#2b6a3a', '#d8d8d0', '#202020', '#c8a040', '#6a3a8a', '#e07030', '#3a8ac0', '#a0a0a8', '#f0e0c0', '#4a4a50', '#c03060', '#204040'];
const PANTS = ['#2a3a5a', '#1e2a44', '#303030', '#5a5040', '#6a6a70', '#3a4a30', '#1a1a1a', '#4a3a2a'];
const SHOES = ['#1a1a1a', '#f0f0f0', '#5a3a20', '#30303a', '#8a1a1a'];

// Typy: civil, elder, dres (gang), police, at (antyterrorysta), player, worker
export function randomLook(type = 'civil', rnd = Math.random) {
  const L = { type, skin: pick(SKIN, rnd), hair: pick(HAIR, rnd), shirt: pick(SHIRT, rnd), pants: pick(PANTS, rnd), shoes: pick(SHOES, rnd), hairStyle: pick(['short', 'short', 'long', 'bald', 'pony', 'short'], rnd), fem: rnd() < 0.5, scale: 0.92 + rnd() * 0.14, width: 0.9 + rnd() * 0.25, hat: null, stripes: false, jacket: rnd() < 0.3 ? pick(['#3a3a40', '#5a4030', '#2a3a2a', '#6a1a1a', '#202838'], rnd) : null };
  if (L.fem) { L.width *= 0.9; if (L.hairStyle === 'bald') L.hairStyle = 'long'; }
  else if (L.hairStyle === 'long' || L.hairStyle === 'pony') L.hairStyle = rnd() < 0.8 ? 'short' : L.hairStyle;
  if (type === 'elder') { L.hair = pick(['#b0b0b0', '#d8d8d8', '#909090', '#ececec'], rnd); L.scale *= 0.96; L.shirt = pick(['#6a5a4a', '#4a5a6a', '#8a7a6a', '#5a3a3a', '#7a8a6a', '#a09080'], rnd); L.pants = pick(['#4a4a4a', '#5a5040', '#3a3a44'], rnd); if (rnd() < 0.4) L.hat = L.fem ? 'beret' : 'flat'; }
  if (type === 'dres') { const c = pick(['#1a1a1a', '#202a5a', '#5a1a1a', '#2a2a2a', '#3a3a3a'], rnd); L.shirt = c; L.pants = c; L.stripes = true; L.shoes = '#f0f0f0'; L.fem = false; L.hairStyle = pick(['bald', 'short'], rnd); L.hat = rnd() < 0.5 ? 'cap' : null; L.width = 1.05 + rnd() * 0.15; L.jacket = null; }
  if (type === 'police') { L.shirt = '#26324a'; L.pants = '#1e2638'; L.shoes = '#111'; L.hat = 'police'; L.jacket = null; L.vest = '#c8ff20'; }
  if (type === 'at') { L.shirt = '#1a1a1a'; L.pants = '#1a1a1a'; L.shoes = '#111'; L.hat = 'helmet'; L.vest = '#2a2a2a'; L.fem = false; L.jacket = null; }
  if (type === 'worker') { L.shirt = pick(['#e07020', '#2050a0', '#d0d020'], rnd); L.pants = '#2a3a5a'; L.vest = '#f0a020'; }
  return L;
}

export class Human {
  constructor(look) {
    this.look = look; const L = look; const s = L.scale; const w = L.width;
    this.root = new THREE.Group(); this.body = new THREE.Group(); this.root.add(this.body);
    const top = L.jacket || L.shirt;
    // tułów + głowa
    const torso = [part(G.torso, top, 0, 1.24, 0, w, 1, w)];
    torso.push(part(G.box, L.pants, 0, 0.98, 0, 0.33 * w, 0.12, 0.2));
    if (L.vest) torso.push(part(G.torso, L.vest, 0, 1.27, 0, w * 1.06, 0.78, w * 1.08));
    if (L.stripes) { torso.push(part(G.box, '#f4f4f4', 0.2 * w, 1.25, 0, 0.012, 0.5, 0.05)); torso.push(part(G.box, '#f4f4f4', -0.2 * w, 1.25, 0, 0.012, 0.5, 0.05)); }
    torso.push(part(G.cyl, L.skin, 0, 1.56, 0, 0.055, 0.1, 0.055));
    torso.push(part(G.sph, L.skin, 0, 1.69, 0.005, 0.105, 0.125, 0.115));
    torso.push(part(G.box, '#1a1a1a', 0.04, 1.71, 0.105, 0.025, 0.018, 0.01)); torso.push(part(G.box, '#1a1a1a', -0.04, 1.71, 0.105, 0.025, 0.018, 0.01));
    torso.push(part(G.box, L.skin, 0, 1.675, 0.115, 0.022, 0.035, 0.03));
    if (L.hairStyle !== 'bald' && !(L.hat === 'helmet')) {
      torso.push(part(G.sph, L.hair, 0, 1.735, -0.012, 0.113, 0.1, 0.122));
      if (L.hairStyle === 'long') torso.push(part(G.box, L.hair, 0, 1.6, -0.07, 0.22, 0.26, 0.1));
      if (L.hairStyle === 'pony') torso.push(part(G.cap(0.04, 0.12), L.hair, 0, 1.6, -0.13));
    }
    if (L.hat === 'cap') { torso.push(part(G.sph, '#202020', 0, 1.76, 0, 0.118, 0.07, 0.125)); torso.push(part(G.box, '#202020', 0, 1.755, 0.12, 0.17, 0.015, 0.1)); }
    if (L.hat === 'police') { torso.push(part(G.cyl, '#1e2638', 0, 1.8, 0, 0.12, 0.08, 0.13)); torso.push(part(G.box, '#111', 0, 1.77, 0.12, 0.16, 0.012, 0.08)); torso.push(part(G.box, '#d8c040', 0, 1.81, 0.125, 0.04, 0.03, 0.005)); }
    if (L.hat === 'helmet') { torso.push(part(G.sph, '#202020', 0, 1.74, 0, 0.13, 0.12, 0.14)); torso.push(part(G.box, '#101010', 0, 1.7, 0.11, 0.18, 0.05, 0.03)); }
    if (L.hat === 'flat') { torso.push(part(G.cyl, '#5a5040', 0, 1.79, 0.01, 0.12, 0.05, 0.13)); torso.push(part(G.box, '#5a5040', 0, 1.78, 0.11, 0.15, 0.015, 0.07)); }
    if (L.hat === 'beret') torso.push(part(G.sph, '#7a2a3a', 0, 1.79, 0, 0.12, 0.04, 0.12));
    if (L.fem) torso.push(part(G.sph, top, 0, 1.3, 0.07, 0.15 * w, 0.06, 0.06));
    this.torso = new THREE.Mesh(merge(torso), humanMat); this.body.add(this.torso);
    // ręce (pivot w barku)
    const arm = (side) => {
      const g = new THREE.Group(); g.position.set(side * 0.235 * w, 1.47, 0);
      const parts = [part(G.cap(0.052, 0.26), top, 0, -0.17, 0), part(G.cap(0.045, 0.22), L.jacket ? top : L.skin, 0, -0.43, 0), part(G.sph, L.skin, 0, -0.6, 0.0, 0.05, 0.06, 0.04)];
      const m = new THREE.Mesh(merge(parts), humanMat); g.add(m); this.body.add(g); return g;
    };
    this.armL = arm(1); this.armR = arm(-1);
    // nogi (pivot w biodrze), łydki (pivot w kolanie)
    const leg = (side) => {
      const g = new THREE.Group(); g.position.set(side * 0.1 * w, 0.95, 0);
      const thigh = [part(G.cap(0.075, 0.32), L.pants, 0, -0.22, 0)]; if (L.stripes) thigh.push(part(G.box, '#f4f4f4', side * 0.075, -0.22, 0, 0.01, 0.42, 0.03));
      g.add(new THREE.Mesh(merge(thigh), humanMat));
      const knee = new THREE.Group(); knee.position.y = -0.46; g.add(knee);
      const shin = [part(G.cap(0.062, 0.32), L.pants, 0, -0.2, 0), part(G.box, L.shoes, 0, -0.45, 0.045, 0.1, 0.08, 0.24)]; if (L.stripes) shin.push(part(G.box, '#f4f4f4', side * 0.062, -0.2, 0, 0.01, 0.36, 0.03));
      knee.add(new THREE.Mesh(merge(shin), humanMat)); this.body.add(g); return [g, knee];
    };
    [this.legL, this.kneeL] = leg(1); [this.legR, this.kneeR] = leg(-1);
    this.root.scale.setScalar(s);
    this.root.traverse((o) => { if (o.isMesh) { o.castShadow = true; o.receiveShadow = false; } });
    this.phase = Math.random() * 6; this.state = 'idle'; this.deadT = 0; this.punchT = 0; this.weaponMesh = null; this.lean = 0; this.talkT = 0;
  }
  setWeapon(kind) {
    if (this.weaponMesh) { this.armR.remove(this.weaponMesh); this.weaponMesh = null; }
    if (!kind || kind === 'fists') return;
    const m = WEAPON_MESH[kind] ? WEAPON_MESH[kind]() : null; if (!m) return; m.position.set(0, -0.62, 0.04); this.armR.add(m); this.weaponMesh = m;
  }
  dispose() { this.root.traverse((o) => { if (o.isMesh && o.geometry && !o.userData.shared) o.geometry.dispose(); }); }
  // Animacja: state, speed (m/s), dt
  animate(dt, state, speed = 0, opts = {}) {
    const b = this.body; this.state = state;
    const k = 12;
    let tL = 0, tR = 0, kL = 0, kR = 0, aL = 0, aR = 0, aLz = 0.08, aRz = -0.08, bodyY = 0, bodyRx = 0, rootRx = 0, rootY = 0;
    if (state === 'walk' || state === 'run') {
      const run = state === 'run'; const f = run ? speed * 1.25 : speed * 1.9 + 1; this.phase += dt * f * (run ? 1.05 : 1.15);
      const amp = run ? 0.95 : 0.5; const p = this.phase;
      tL = Math.sin(p) * amp; tR = -Math.sin(p) * amp; kL = Math.max(0, -Math.cos(p)) * amp * 1.4 + 0.1; kR = Math.max(0, Math.cos(p)) * amp * 1.4 + 0.1;
      aL = -Math.sin(p) * amp * 0.8; aR = Math.sin(p) * amp * 0.8; bodyY = Math.abs(Math.cos(p)) * (run ? 0.06 : 0.025); bodyRx = run ? 0.18 : 0.03;
      if (run) { aLz = 0.15; aRz = -0.15; }
      if (this.look.type === 'elder') { bodyRx += 0.12; }
    } else if (state === 'idle' || state === 'talk') {
      this.phase += dt; const br = Math.sin(this.phase * 1.6) * 0.015; aL = br; aR = -br; bodyY = br * 0.3;
      if (state === 'talk') { this.talkT += dt; aR = -0.4 - Math.sin(this.talkT * 3.1) * 0.25; aRz = -0.25 + Math.sin(this.talkT * 2.3) * 0.1; aL = -0.1 + Math.sin(this.talkT * 1.7) * 0.15; }
      if (this.look.type === 'elder') bodyRx = 0.12;
    } else if (state === 'sit' || state === 'drive') {
      tL = tR = -1.45; kL = kR = 1.45; bodyY = -0.42; aL = aR = -0.9; aLz = 0.15; aRz = -0.15; if (state === 'drive') { aL = aR = -1.1; aLz = 0.35; aRz = -0.35; }
    } else if (state === 'moto') { tL = tR = -1.1; kL = kR = 1.4; bodyY = -0.25; aL = aR = -1.25; aLz = 0.3; aRz = -0.3; bodyRx = 0.35; }
    else if (state === 'cower') { tL = tR = -1.2; kL = kR = 2.0; bodyY = -0.42; bodyRx = 0.6; aL = aR = -2.5; aLz = 0.5; aRz = -0.5; }
    else if (state === 'hands') { aL = aR = -2.9; aLz = 0.35; aRz = -0.35; }
    else if (state === 'jump') { tL = -0.5; tR = 0.3; kL = 0.9; kR = 0.4; aL = aR = -0.6; aLz = 0.6; aRz = -0.6; }
    else if (state === 'dead') {
      this.deadT = Math.min(1, this.deadT + dt * 2.2); const d = this.deadT; rootRx = -Math.PI / 2 * d; rootY = 0.12 * d; tL = 0.1; tR = -0.2; aL = -2.6 * d; aR = -0.3; aLz = 0.7; aRz = -0.9;
    }
    if (state !== 'dead' && this.deadT > 0) this.deadT = 0;
    // celowanie / cios nadpisuje prawą rękę
    if (opts.aim) { aR = -Math.PI / 2 + (opts.aimPitch || 0); aRz = -0.05; if (opts.twoHand) { aL = -Math.PI / 2 + (opts.aimPitch || 0) + 0.1; aLz = -0.45; } }
    if (this.punchT > 0) { this.punchT -= dt; const p = Math.sin(clamp(1 - this.punchT / 0.35, 0, 1) * Math.PI); if (opts.melee === 'bat') { aR = -2.2 + p * 2.2; aRz = -0.6 + p * 0.3; aL = -1.2; } else { aR = -1.55 * p - 0.2; aRz = -0.1; } }
    const kk = 1 - Math.exp(-k * dt);
    this.legL.rotation.x += (tL - this.legL.rotation.x) * kk; this.legR.rotation.x += (tR - this.legR.rotation.x) * kk;
    this.kneeL.rotation.x += (kL - this.kneeL.rotation.x) * kk; this.kneeR.rotation.x += (kR - this.kneeR.rotation.x) * kk;
    this.armL.rotation.x += (aL - this.armL.rotation.x) * kk; this.armR.rotation.x += (aR - this.armR.rotation.x) * kk;
    this.armL.rotation.z += (aLz - this.armL.rotation.z) * kk; this.armR.rotation.z += (aRz - this.armR.rotation.z) * kk;
    b.position.y += (bodyY - b.position.y) * kk; b.rotation.x += (bodyRx - b.rotation.x) * kk;
    if (state === 'dead') { b.rotation.x = rootRx; b.position.y = rootY; b.position.z = -0.0; }
  }
  punch() { this.punchT = 0.35; }
}

const wm = (c, m = 0.6) => new THREE.MeshStandardMaterial({ color: c, metalness: m, roughness: 0.4 });
const WMAT = { dark: wm(0x1a1a1c), wood: wm(0x8a6038, 0), steel: wm(0x8a8a90, 0.9) };
export const WEAPON_MESH = {
  bat: () => { const g = new THREE.Group(); const m = new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.018, 0.85, 8), WMAT.wood); m.rotation.x = Math.PI / 2; m.position.z = 0.4; g.add(m); g.rotation.x = -0.4; return g; },
  pistol: () => { const g = new THREE.Group(); const s = new THREE.Mesh(new THREE.BoxGeometry(0.035, 0.05, 0.2), WMAT.dark); s.position.set(0, 0.02, 0.08); g.add(s); const h = new THREE.Mesh(new THREE.BoxGeometry(0.03, 0.11, 0.045), WMAT.dark); h.position.set(0, -0.03, 0); h.rotation.x = 0.25; g.add(h); g.rotation.x = Math.PI / 2; return g; },
  smg: () => { const g = new THREE.Group(); const s = new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.08, 0.38), WMAT.dark); s.position.set(0, 0.02, 0.12); g.add(s); const mg = new THREE.Mesh(new THREE.BoxGeometry(0.03, 0.16, 0.04), WMAT.dark); mg.position.set(0, -0.08, 0.1); g.add(mg); g.rotation.x = Math.PI / 2; return g; },
  shotgun: () => { const g = new THREE.Group(); const s = new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.07, 0.8), WMAT.dark); s.position.set(0, 0.02, 0.22); g.add(s); const st = new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.1, 0.25), WMAT.wood); st.position.set(0, -0.01, -0.12); g.add(st); g.rotation.x = Math.PI / 2; return g; },
  camera: () => { const g = new THREE.Group(); const s = new THREE.Mesh(new THREE.BoxGeometry(0.14, 0.09, 0.07), WMAT.dark); g.add(s); const l = new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.03, 0.06, 10), WMAT.steel); l.rotation.x = Math.PI / 2; l.position.z = 0.06; g.add(l); return g; },
};
