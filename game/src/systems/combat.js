// Walka: bronie, strzelanie (gracz i NPC), ciosy, wybuchy
import * as THREE from 'three';
import { G, emit } from '../state.js';
import { clamp, dist, rr } from '../util.js';

export const WEAPONS = {
  fists: { name: 'Pięści', melee: true, dmg: 9, range: 1.35, rate: 0.42, icon: '✊' },
  bat: { name: 'Kij bejsbolowy', melee: true, dmg: 24, range: 1.8, rate: 0.7, icon: '🏏', price: 150 },
  pistol: { name: 'Pistolet', gun: true, dmg: 24, mag: 12, rate: 0.26, spread: 0.012, range: 140, icon: '🔫', price: 1500, ammoPrice: 120, ammoPack: 24, snd: 'pistol' },
  smg: { name: 'Pistolet maszynowy', gun: true, dmg: 15, mag: 30, rate: 0.085, spread: 0.032, range: 110, auto: true, icon: '🔫', price: 4800, ammoPrice: 250, ammoPack: 60, snd: 'smg', twoHand: true },
  shotgun: { name: 'Strzelba', gun: true, dmg: 12, pellets: 8, mag: 6, rate: 0.95, spread: 0.085, range: 45, icon: '🔫', price: 3200, ammoPrice: 180, ammoPack: 12, snd: 'shotgun', twoHand: true },
  camera: { name: 'Aparat', special: true, icon: '📷' },
};

const _v = new THREE.Vector3(), _d = new THREE.Vector3();
export class Combat {
  constructor() { this.shotCrimeT = 0; }
  update(dt) { this.shotCrimeT -= dt; }
  // Promień – znajdź najbliższe trafienie
  raycast(o, d, range, ignore = null) {
    let best = { t: range, type: 'none' };
    // ziemia
    if (d.y < -1e-4) { const t = -o.y / d.y; if (t > 0 && t < best.t) best = { t, type: 'ground' }; }
    // ściany
    const ex = o.x + d.x * best.t, ey = o.y + d.y * best.t, ez = o.z + d.z * best.t; const tw = G.world.walls.raycast3(o.x, o.y, o.z, ex, ey, ez); if (tw < 1) best = { t: tw * best.t, type: 'wall' };
    // piesi (pionowe walce)
    for (const p of G.peds) {
      if (p === ignore || p.removed || (p.vehicle && !p.vehicle.bike)) continue; const px = p.pos.x - o.x, pz = p.pos.z - o.z; const tc = px * d.x + pz * d.z; const dh = Math.hypot(d.x, d.z) || 1e-6;
      const t = tc / (dh * dh); if (t < 0 || t > best.t) continue; const cx = o.x + d.x * t - p.pos.x, cz = o.z + d.z * t - p.pos.z; const r2 = cx * cx + cz * cz; const rad = p.dead ? 0.5 : 0.33; if (r2 > rad * rad) continue;
      const y = o.y + d.y * t - p.y; const top = p.dead ? 0.4 : (p.human.state === 'cower' ? 1.1 : 1.8) * p.look.scale; if (y < 0 || y > top) continue;
      best = { t, type: 'ped', ped: p, head: !p.dead && y > 1.52 * p.look.scale };
    }
    // gracz (dla NPC)
    const pl = G.player; if (ignore !== pl && !pl.dead && !pl.vehicle) { const px = pl.pos.x - o.x, pz = pl.pos.z - o.z; const dh2 = d.x * d.x + d.z * d.z; const t = (px * d.x + pz * d.z) / dh2; if (t > 0 && t < best.t) { const cx = o.x + d.x * t - pl.pos.x, cz = o.z + d.z * t - pl.pos.z; const y = o.y + d.y * t - pl.y; if (cx * cx + cz * cz < 0.14 && y > 0 && y < 1.85) best = { t, type: 'player', head: y > 1.55 }; } }
    // pojazdy (OBB)
    for (const v of G.vehicles) {
      if (v.removed || (ignore && ignore.vehicle === v)) continue; const dx = v.pos.x - o.x, dz = v.pos.z - o.z; if (dx * dx + dz * dz > (best.t + 8) ** 2) continue;
      const sh = Math.sin(v.h), ch = Math.cos(v.h); const lox = -dx * ch + dz * sh, loz = -dx * sh - dz * ch; const ldx = d.x * ch - d.z * sh, ldz = d.x * sh + d.z * ch; // lokalnie
      const T = v.T; const hx = T.W / 2, hz = T.L / 2; let t0 = 0, t1 = best.t; const slab = (oo, dd, lo, hi) => { if (Math.abs(dd) < 1e-8) return oo >= lo && oo <= hi; let a = (lo - oo) / dd, b = (hi - oo) / dd; if (a > b) [a, b] = [b, a]; t0 = Math.max(t0, a); t1 = Math.min(t1, b); return t0 <= t1; };
      if (!slab(lox, ldx, -hx, hx)) continue; if (!slab(loz, ldz, -hz, hz)) continue; if (!slab(o.y, d.y, 0.15, T.H)) continue;
      if (t0 < best.t) best = { t: t0, type: 'vehicle', v };
    }
    best.x = o.x + d.x * best.t; best.y = o.y + d.y * best.t; best.z = o.z + d.z * best.t; return best;
  }
  applyHit(hit, w, shooter, dmgMul = 1) {
    const isP = shooter && shooter.isPlayer;
    if (hit.type === 'ped') { const p = hit.ped; const dmg = w.dmg * (hit.head ? 2.6 : 1) * dmgMul; const was = p.dead; p.damage(dmg, shooter, 'bullet', null); if (isP && !was) { G.hud.hitMarker(p.dead); if (p.role === 'police') G.police.crime(p.dead ? 'copKill' : 'copAssault', p.pos.x, p.pos.z); else if (!p.dead) G.police.crime('assault', p.pos.x, p.pos.z, p); } }
    else if (hit.type === 'player') { G.player.damage(w.dmg * (hit.head ? 1.6 : 1) * dmgMul * 0.55, shooter, 'bullet'); }
    else if (hit.type === 'vehicle') { const v = hit.v; v.damage(w.dmg * 2.2 * dmgMul, 'bullet'); if (isP) { v.lastDamager = shooter; if (v.T.police) G.police.crime('copCar', v.pos.x, v.pos.z); if (v.driver && !v.driver.isPlayer && v.ai) { v.ai.mode = 'flee'; v.ai.fleeT = 10; } } if (v.driver === G.player && shooter !== G.player) G.player.damage(w.dmg * 0.12, shooter, 'bullet'); G.fx.sparks(hit.x, hit.y, hit.z, 5); if (v.parked && v.alarm <= 0 && Math.random() < 0.3) { v.alarm = 8; G.audio.alarm(dist(v.pos.x, v.pos.z, G.camera.position.x, G.camera.position.z)); } }
    else if (hit.type === 'wall' || hit.type === 'ground') { G.fx.sparks(hit.x, hit.y + 0.05, hit.z, 4, [1, 0.9, 0.6]); G.fx.dust(hit.x, hit.y + 0.05, hit.z, 1); }
  }
  // strzał gracza: kierunek od kamery przez środek ekranu
  playerShoot(w) {
    const pl = G.player; const cam = G.camera; cam.getWorldDirection(_d);
    const o = cam.position.clone(); const toP = _v.set(pl.pos.x - o.x, 1.4 - o.y, pl.pos.z - o.z); const t0 = Math.max(0, toP.dot(_d) - 0.2); o.addScaledVector(_d, t0);
    const muzzle = new THREE.Vector3(pl.pos.x + Math.sin(pl.h) * 0.55 - Math.cos(pl.h) * 0.22, 1.42, pl.pos.z + Math.cos(pl.h) * 0.55 + Math.sin(pl.h) * 0.22);
    const n = w.pellets || 1; const spread = w.spread * (pl.aiming ? 1 : 2.2) * (pl.moving ? 1.6 : 1) * (pl.recoil + 1);
    for (let i = 0; i < n; i++) {
      const d = _d.clone(); d.x += (Math.random() - 0.5) * spread * 2; d.y += (Math.random() - 0.5) * spread * 2; d.z += (Math.random() - 0.5) * spread * 2; d.normalize();
      const hit = this.raycast(o, d, w.range, pl); this.applyHit(hit, w, pl);
      G.fx.tracer(muzzle.x, muzzle.y, muzzle.z, hit.x, hit.y, hit.z);
    }
    G.fx.muzzleFlash(muzzle.x, muzzle.y, muzzle.z); G.audio.shot(w.snd, 0);
    emit('gunshot', pl.pos.x, pl.pos.z, { shooter: pl });
    if (this.shotCrimeT <= 0) { this.shotCrimeT = 4; if (!G.missions.suppressCrimes) G.police.crime('shooting', pl.pos.x, pl.pos.z); }
  }
  npcShoot(p, target) {
    const w = WEAPONS[p.weapon] || WEAPONS.pistol; const tp = target.vehicle ? target.vehicle.pos : target.pos; const d = dist(p.pos.x, p.pos.z, tp.x, tp.z);
    const muzzle = new THREE.Vector3(p.pos.x + Math.sin(p.h) * 0.5, 1.4, p.pos.z + Math.cos(p.h) * 0.5);
    const moving = target.vehicle ? target.vehicle.speed : target.speed || 0;
    let acc = (p.accuracy || 0.35) * clamp(1.3 - d / 40, 0.15, 1) * (moving > 5 ? 0.55 : 1) * (G.sky.nightF > 0.5 ? 0.8 : 1) * (G.player.difficulty || 1);
    const n = w.pellets || 1;
    for (let i = 0; i < n; i++) {
      const aimY = target.vehicle ? 0.9 : 1.2; const err = Math.random() < acc ? 0.15 : 1.4 + d * 0.06;
      const tx = tp.x + (Math.random() - 0.5) * err, ty = aimY + (Math.random() - 0.5) * err * 0.6, tz = tp.z + (Math.random() - 0.5) * err;
      const dir = new THREE.Vector3(tx - muzzle.x, ty - muzzle.y, tz - muzzle.z).normalize();
      const hit = this.raycast(muzzle, dir, w.range || 80, p); this.applyHit(hit, w, p, target.isPlayer ? 1 : 1);
      G.fx.tracer(muzzle.x, muzzle.y, muzzle.z, hit.x, hit.y, hit.z);
    }
    G.fx.muzzleFlash(muzzle.x, muzzle.y, muzzle.z); G.audio.shot(w.snd || 'pistol', dist(p.pos.x, p.pos.z, G.camera.position.x, G.camera.position.z)); emit('gunshot', p.pos.x, p.pos.z, { shooter: p });
  }
  // cios w zwarciu
  melee(attacker, w) {
    const ax = attacker.pos.x, az = attacker.pos.z; const fx = Math.sin(attacker.h), fz = Math.cos(attacker.h); let hitAny = false;
    for (const p of G.peds) {
      if (p === attacker || p.dead || p.vehicle) continue; const dx = p.pos.x - ax, dz = p.pos.z - az; const d = Math.hypot(dx, dz); if (d > w.range + 0.3) continue; if ((dx * fx + dz * fz) / (d || 1) < 0.45) continue;
      p.damage(w.dmg * rr(0.85, 1.15), attacker, 'melee', [dx / (d || 1), dz / (d || 1)]); hitAny = true;
      if (attacker.isPlayer) { G.hud.hitMarker(p.dead); emit('fight', p.pos.x, p.pos.z); if (p.role === 'police') G.police.crime('copAssault', p.pos.x, p.pos.z); else if (p.role === 'civil' || p.role === 'gang') G.police.crime(p.dead ? 'murder' : 'assault', p.pos.x, p.pos.z, p); if (p.faction) G.economy.rep(p.faction, -3); }
      break;
    }
    if (hitAny) G.audio.punch(0);
    return hitAny;
  }
  blast(x, z, r, dmg, culprit) {
    for (const p of G.peds) { if (p.dead || p.vehicle) continue; const d = dist(p.pos.x, p.pos.z, x, z); if (d > r) continue; const f = 1 - d / r; p.vx = ((p.pos.x - x) / (d || 1)) * 10 * f; p.vz = ((p.pos.z - z) / (d || 1)) * 10 * f; p.vy = 6 * f; p.damage(dmg * f, culprit, 'explosion'); }
    for (const v of G.vehicles) { const d = dist(v.pos.x, v.pos.z, x, z); if (d > r * 1.3 || d < 0.1) continue; const f = 1 - d / (r * 1.3); v.damage(dmg * 4 * f, 'explosion'); v.vx += ((v.pos.x - x) / d) * 8 * f; v.vz += ((v.pos.z - z) / d) * 8 * f; if (culprit) v.lastDamager = culprit; }
    const pl = G.player; const d = dist(pl.pos.x, pl.pos.z, x, z); if (d < r && !pl.dead) pl.damage(dmg * (1 - d / r) * (pl.vehicle ? 0.5 : 1), culprit, 'explosion');
    G.camShake = Math.max(G.camShake || 0, clamp(1.5 - d / 40, 0, 1.2));
  }
}
