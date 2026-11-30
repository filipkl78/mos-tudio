// Policja: poziomy poszukiwania, pościgi, zatrzymania, śmigłowiec
import * as THREE from 'three';
import { G, emit, addNews } from '../state.js';
import { Ped } from './peds.js';
import { randomLook } from '../entities/human.js';
import { CHAT } from '../data/lines.js';
import { clamp, dist, angDiff, pick, rr } from '../util.js';

const CRIME = { assault: 1, theft: 1, carjack: 1, hitPed: 1, murder: 2, roadkill: 2, shooting: 2, copAssault: 2, copCar: 1, explosion: 2, copKill: 3, trespass: 1, aimCop: 1 };
const CRIME_NAME = { assault: 'pobicie', theft: 'kradzież auta', carjack: 'porwanie auta', hitPed: 'potrącenie pieszego', murder: 'zabójstwo', roadkill: 'śmiertelne potrącenie', shooting: 'strzelanina', copAssault: 'napaść na policjanta', copCar: 'uszkodzenie radiowozu', explosion: 'wybuch', copKill: 'zabójstwo policjanta', aimCop: 'grożenie bronią' };
const UNITS = [0, 1, 2, 3, 4, 6];

export class Police {
  constructor() {
    this.level = 0; this.heat = 0; this.lastSeen = null; this.seen = false; this.evadeT = 0; this.cops = []; this.cars = []; this.spawnT = 0; this.flashT = 0; this.patrols = 0; this.calls = [];
    this.heli = null; this.bustT = 0; this.searchR = 0; this.disabled = false;
  }
  get searching() { return this.level > 0 && !this.seen; }
  setLevel(l, reason) {
    l = clamp(Math.round(l), 0, 5); if (this.disabled && l > 0) return;
    if (l > this.level) { G.audio.wanted(); G.hud.flashWanted(); if (reason) G.hud.notify('Poszukiwany: ' + reason, 'wanted'); if (this.level === 0) addNews('Policja ściga sprawcę: ' + (reason || 'przestępstwo')); G.player.stats.maxWanted = Math.max(G.player.stats.maxWanted, l); }
    if (l === 0 && this.level > 0) { this.clear(); return; }
    this.level = l; this.heat = Math.max(this.heat, l * 100); this.evadeT = 0;
    if (!this.lastSeen) this.lastSeen = { x: G.player.pos.x, z: G.player.pos.z };
  }
  clear() { this.level = 0; this.heat = 0; this.evadeT = 0; this.lastSeen = null; for (const c of this.cars) { c.pursuit = false; c.siren = false; if (c.ai) c.ai.mode = 'cruise'; } for (const p of this.cops) { p.hostile = false; p.target = null; } G.hud.notify('Zgubiłeś pościg.', 'good'); }
  // czy jakiś policjant widzi miejsce
  copSees(x, z, range = 55) {
    for (const p of G.peds) { if (p.role !== 'police' || p.dead) continue; const d = dist(p.pos.x, p.pos.z, x, z); if (d < range && G.world.lineOfSight(p.pos.x, p.pos.z, x, z, 1.5)) return true; }
    if (this.heli && dist(this.heli.pos.x, this.heli.pos.z, x, z) < 110) return true;
    return false;
  }
  crime(kind, x, z, victim) {
    if (G.missions && G.missions.suppressCrimes) return;
    const lvl = CRIME[kind] || 1; const name = CRIME_NAME[kind] || 'przestępstwo';
    if (this.level > 0) { this.heat += lvl * 35; const nl = Math.min(5, Math.max(this.level, Math.floor(this.heat / 100))); if (nl > this.level) this.setLevel(nl, name); if (this.copSees(x, z, 70)) { this.lastSeen = { x: G.player.pos.x, z: G.player.pos.z }; this.evadeT = 0; } return; }
    if (this.copSees(x, z)) { this.setLevel(lvl, name); return; }
    // świadkowie dzwonią
    const wit = G.pedMgr.witnesses(x, z, kind); const callers = wit.filter((p) => p !== victim && !p.dead && Math.random() < 0.55 + G.economy.repOf('mieszkancy') * -0.003);
    if (!callers.length && ['shooting', 'murder', 'explosion', 'carjack', 'roadkill'].includes(kind) && Math.random() < 0.65) { // ktoś z okna dzwoni na policję
      const pp = G.player.pos; setTimeout(() => { if (this.level === 0 && !G.player.dead && dist(G.player.pos.x, G.player.pos.z, x, z) < 220) { this.setLevel(lvl, name + ' (zgłoszenie mieszkańca)'); this.lastSeen = { x, z }; this.seen = false; } }, 6000 + Math.random() * 5000); return; }
    if (callers.length) { const c = callers[0]; c.crime = { kind, x, z, lvl, name }; c.callT = 4 + Math.random() * 3; c.setState('phone'); c.talk(pick(CHAT.witness), 3, '#ffe0a0'); G.hud.notify('Świadek dzwoni na policję…', 'warn'); }
  }
  report(crime, caller) { if (!crime) return; if (this.level === 0) { this.setLevel(crime.lvl, crime.name + ' (zgłoszenie)'); this.lastSeen = { x: crime.x, z: crime.z }; this.seen = false; } }
  update(dt) {
    const pl = G.player; const pp = pl.pos;
    this.patrols = 0; for (const v of G.vehicles) if (v.patrol && !v.wrecked) this.patrols++;
    this.cops = G.peds.filter((p) => p.role === 'police' && !p.dead);
    this.cars = G.vehicles.filter((v) => v.T.police && !v.wrecked);
    if (pl.dead) { G.audio.siren(0); return; }
    // celowanie w ludzi przy policji
    if (this.level === 0) { this.heat = 0; this.updateSiren(); this.updatePatrolNotice(); this.updateHeli(dt); return; }
    // czy policja widzi gracza
    let seen = false; for (const p of this.cops) { if (p.vehicle && p.vehicle.wrecked) continue; const d = dist(p.pos.x, p.pos.z, pp.x, pp.z); if (d < 75 && G.world.lineOfSight(p.pos.x, p.pos.z, pp.x, pp.z, 1.5)) { seen = true; break; } }
    if (!seen && this.heli && dist(this.heli.pos.x, this.heli.pos.z, pp.x, pp.z) < 90) seen = true;
    this.seen = seen;
    if (seen) { this.lastSeen = { x: pp.x, z: pp.z }; this.evadeT = 0; }
    else {
      this.searchR = 70 + this.level * 35; const out = dist(pp.x, pp.z, this.lastSeen.x, this.lastSeen.z) > this.searchR;
      this.evadeT += dt * (out ? 1 : 0.35) * (pl.vehicle && pl.vehicle.respray ? 3 : 1);
      if (this.evadeT > 9 + this.level * 3.5) { this.setLevel(0); return; }
    }
    // spawn jednostek
    this.spawnT -= dt; const want = UNITS[this.level];
    const pursuing = this.cars.filter((c) => c.pursuit).length;
    if (this.spawnT <= 0 && pursuing < want) { this.spawnT = 3.5; this.spawnUnit(this.level >= 4 && Math.random() < 0.4 ? 'atvan' : 'police'); }
    for (const c of this.cars) if (!c.pursuit && c.driver && !c.driver.isPlayer && c.driver.role === 'police' && dist(c.pos.x, c.pos.z, pp.x, pp.z) < 200) { c.pursuit = true; c.siren = true; }
    for (const p of this.cops) if (!p.vehicle) { p.hostile = true; p.target = pl; }
    this.updateSiren(); this.updateHeli(dt);
    // zatrzymanie (BUSTED)
    let arrester = null; if (this.level <= 2) for (const p of this.cops) { if (p.vehicle) continue; const d = dist(p.pos.x, p.pos.z, pp.x, pp.z); if (d < 1.7 && (!pl.vehicle || pl.vehicle.speed < 1.2)) arrester = p; }
    if (arrester) { this.bustT += dt; if (this.bustT > (pl.vehicle ? 1.6 : 1.1)) { this.bustT = 0; pl.busted(); } } else this.bustT = Math.max(0, this.bustT - dt * 2);
  }
  updatePatrolNotice() {
    // patrol zauważa groźbę bronią itp. – obsługiwane przez crime()
  }
  updateSiren() {
    let best = Infinity; for (const c of this.cars) if (c.siren) best = Math.min(best, dist(c.pos.x, c.pos.z, G.camera.position.x, G.camera.position.z));
    G.audio.siren(best < 220 ? 1 - best / 220 : 0, this.level >= 3 ? 1 : 0);
  }
  spawnUnit(type) {
    const pl = G.player; const gr = G.world.graph; const pp = pl.pos;
    // na drodze, poza zasięgiem wzroku, 120–220 m od gracza
    for (let t = 0; t < 12; t++) {
      const a = Math.random() * Math.PI * 2, r = rr(110, 200); const ne = gr.nearest(pp.x + Math.cos(a) * r, pp.z + Math.sin(a) * r, 60, (e) => e.drive && e.t !== 'track'); if (!ne) continue;
      if (G.world.lineOfSight(ne.x, ne.z, pp.x, pp.z, 1.5) && dist(ne.x, ne.z, pp.x, pp.z) < 140) continue;
      const dir = Math.random() < 0.5 ? 1 : -1; const v = G.traffic.spawnVehicle(type, ne.x, ne.z, 0); G.traffic.placeOnRoad(v, ne.edge, dir > 0 ? ne.s : ne.edge.len - ne.s, dir);
      const d = G.traffic.addDriver(v, randomLook(type === 'atvan' ? 'at' : 'police')); d.role = 'police'; d.weapon = type === 'atvan' ? 'smg' : 'pistol'; d.human.setWeapon(null);
      const n = type === 'atvan' ? 3 : 1; for (let k = 0; k < n; k++) { const p = new Ped(randomLook(type === 'atvan' ? 'at' : 'police'), v.pos.x, v.pos.z, 'police'); p.vehicle = v; p.state = 'drive'; p.passenger = true; p.weapon = d.weapon; p.mesh.visible = false; v.passengers.push(p); G.peds.push(p); }
      v.pursuit = true; v.siren = true; v.locked = true; v.ai.mode = 'cruise'; v.persist = false; return v;
    }
    return null;
  }
  // Jazda w pościgu
  pursuitDrive(v, dt) {
    const pl = G.player; const pp = pl.pos; const ai = v.ai; const gr = G.world.graph; const d = dist(v.pos.x, v.pos.z, pp.x, pp.z);
    if (this.level === 0) { v.pursuit = false; v.siren = false; return; }
    const tgtPos = this.seen || d < 50 ? pp : this.lastSeen || pp;
    let tx, tz; const lv = pl.vehicle;
    const directChase = d < 45 && G.world.lineOfSight(v.pos.x, v.pos.z, pp.x, pp.z, 1);
    if (directChase) { const lead = lv ? 0.6 : 0.2; tx = pp.x + (lv ? lv.vx : 0) * lead; tz = pp.z + (lv ? lv.vz : 0) * lead; ai.path = null; }
    else {
      ai.pathT = (ai.pathT || 0) - dt;
      if (!ai.path || ai.pathT <= 0) { ai.pathT = 1.5; ai.path = gr.route(v.pos.x, v.pos.z, tgtPos.x, tgtPos.z, true); ai.pi = 0; }
      if (ai.path) { const P = ai.path; while (ai.pi < P.length - 2 && dist(v.pos.x, v.pos.z, P[ai.pi], P[ai.pi + 1]) < 9) ai.pi += 2; tx = P[ai.pi]; tz = P[ai.pi + 1]; } else { tx = tgtPos.x; tz = tgtPos.z; }
    }
    const th = Math.atan2(tx - v.pos.x, tz - v.pos.z); const diff = angDiff(v.h, th); const vf = v.fwdSpeed;
    v.steer = clamp(-diff * 2.6, -1, 1);
    let vt = v.T.vmax * 0.9; if (Math.abs(diff) > 0.6) vt = Math.min(vt, 12); if (Math.abs(diff) > 1.3) vt = 7;
    // gracz pieszo – zatrzymaj się i wysiądź
    if (!lv) vt = Math.min(vt, Math.sqrt(Math.max(0, 2 * 7 * (d - 9)))); // hamowanie przed pieszym
    if (lv && d < 10 && this.level <= 1 && lv.speed < 2) vt = 0;
    // przeszkody
    const obs = G.traffic.obstacleAhead(v); if (obs && obs.who !== pl && obs.who !== lv && obs.d < 9) vt = Math.min(vt, 3);
    if (Math.abs(diff) > 2.2 && d > 15 && vf < 5) { v.throttle = -0.7; v.steer = -v.steer; } else v.throttle = clamp((vt - vf) * 0.4, -1, 1);
    v.handbrake = Math.abs(diff) > 1.0 && vf > 12;
    // zablokowany? cofnij
    ai.stuck = (ai.stuck || 0) + (vf < 1 && v.throttle > 0.3 ? dt : -dt); ai.stuck = Math.max(0, ai.stuck); if (ai.stuck > 2.5) { ai.revT = 1.3; ai.stuck = 0; } if (ai.revT > 0) { ai.revT -= dt; v.throttle = -0.8; v.steer = -v.steer * 0.8; }
    // wysiadanie
    if (vf < 1.5 && d < 24 && (!lv || (lv.speed < 3 && d < 14))) this.dismount(v);
  }
  dismount(v) {
    const all = [v.driver, ...v.passengers].filter((p) => p && !p.isPlayer && p.role === 'police' && !p.dead);
    v.driver = null; v.passengers.length = 0; v.pursuit = false; v.siren = true; v.ai = null; v.handbrake = true; v.throttle = 0; v.copCar = true; v.persist = false;
    all.forEach((p, i) => { p.vehicle = null; const dp = v.doorPos(i % 2 ? -1 : 1); p.pos.set(dp.x, 0, dp.z); p.mesh.visible = true; p.homeCar = v; p.hostile = true; p.target = G.player; p.setState('chase'); p.talk(pick(CHAT.police), 2.5, '#a0c8ff'); if (!p.weapon) p.weapon = 'pistol'; p.human.setWeapon(p.weapon); });
  }
  // Policjant pieszo
  thinkCop(p, dt) {
    const pl = G.player; const pp = pl.pos; const d = dist(p.pos.x, p.pos.z, pp.x, pp.z);
    if (this.level === 0 || pl.dead) { p.aiming = false; if (p.homeCar && !p.homeCar.wrecked) { const dp = p.homeCar.doorPos(1); p.anim = 'walk'; if (p.moveTo(dp.x, dp.z, 1.5, dt, 1.2)) { const car = p.homeCar; if (!car.driver) { car.driver = p; p.vehicle = car; G.traffic.placeOnRoadNear(car); } else { p.vehicle = car; car.passengers.push(p); p.mesh.visible = false; } p.homeCar = null; car.siren = false; } } else { p.anim = 'walk'; p.followWalk(dt, 1.2); if (!p.persist && d > 120) p.remove(); } return; }
    // wsiadanie z powrotem gdy gracz odjeżdża
    if (pl.vehicle && pl.vehicle.speed > 8 && d > 30 && p.homeCar && !p.homeCar.wrecked) { const car = p.homeCar; const dc = dist(p.pos.x, p.pos.z, car.pos.x, car.pos.z); if (dc < 25) { p.anim = 'run'; const dp = car.doorPos(1); if (p.moveTo(dp.x, dp.z, 5.5, dt, 1.4)) { if (!car.driver) { car.driver = p; p.vehicle = car; } else { car.passengers.push(p); p.vehicle = car; p.mesh.visible = false; } p.homeCar = null; G.traffic.placeOnRoadNear(car); car.pursuit = true; car.siren = true; } return; } }
    const shoot = this.level >= 2 || (pl.weapon && pl.weapon.gun && pl.aiming && d < 25);
    if (shoot && p.weapon) { p.target = pl; G.pedMgr.shooter(p, dt); return; }
    // poziom 1: zatrzymanie
    p.aiming = d < 12 && !!p.weapon; if (p.aiming) p.human.setWeapon(p.weapon);
    if (d > 1.3) { p.anim = 'run'; p.moveTo(pp.x, pp.z, d > 6 ? 5.6 : 3.5, dt, 1.2); } else { p.anim = 'idle'; p.speed = 0; }
    if (p.sayT < -3 && d < 15) p.talk(pick(CHAT.police), 2, '#a0c8ff');
  }
  updateHeli(dt) {
    const want = this.level >= 4;
    if (want && !this.heli) this.heli = new Heli();
    if (this.heli) { if (!want) { this.heli.leaving = true; } if (this.heli.update(dt)) { this.heli.dispose(); this.heli = null; } }
  }
}

class Heli {
  constructor() {
    const g = new THREE.Group(); const body = new THREE.MeshStandardMaterial({ color: 0x1a2a4a, metalness: 0.5, roughness: 0.4 }); const white = new THREE.MeshStandardMaterial({ color: 0xeeeeee, metalness: 0.3, roughness: 0.4 });
    const cab = new THREE.Mesh(new THREE.SphereGeometry(1.4, 12, 10), body); cab.scale.set(1, 0.9, 1.6); g.add(cab);
    const tail = new THREE.Mesh(new THREE.CylinderGeometry(0.18, 0.35, 5, 8), white); tail.rotation.x = Math.PI / 2; tail.position.set(0, 0.2, -3.6); g.add(tail);
    const glass = new THREE.Mesh(new THREE.SphereGeometry(1.0, 10, 8), new THREE.MeshStandardMaterial({ color: 0x223040, metalness: 0.9, roughness: 0.1 })); glass.scale.set(1.1, 0.8, 1); glass.position.set(0, 0.25, 1.2); g.add(glass);
    for (const s of [-1, 1]) { const sk = new THREE.Mesh(new THREE.BoxGeometry(0.08, 0.08, 3), white); sk.position.set(s * 0.9, -1.3, 0); g.add(sk); }
    this.rotor = new THREE.Mesh(new THREE.BoxGeometry(9, 0.05, 0.3), new THREE.MeshStandardMaterial({ color: 0x222222 })); this.rotor.position.y = 1.4; g.add(this.rotor);
    this.rotor2 = this.rotor.clone(); this.rotor2.rotation.y = Math.PI / 2; g.add(this.rotor2);
    this.spot = new THREE.SpotLight(0xffffff, 0, 120, 0.22, 0.5, 1.2); this.spot.position.set(0, -1, 1); g.add(this.spot); g.add(this.spot.target);
    const pp = G.player.pos; this.pos = new THREE.Vector3(pp.x + 200, 60, pp.z + 200); g.position.copy(this.pos); G.scene.add(g); this.g = g; this.vel = new THREE.Vector3(); this.leaving = false; this.t = 0;
    g.traverse((o) => { if (o.isMesh) o.castShadow = true; }); G.hud.notify('Nadlatuje śmigłowiec policyjny!', 'wanted');
  }
  update(dt) {
    this.t += dt; const pp = G.player.pos; const tgt = this.leaving ? new THREE.Vector3(pp.x + 600, 120, pp.z + 600) : new THREE.Vector3(pp.x + Math.cos(this.t * 0.25) * 30, 42, pp.z + Math.sin(this.t * 0.25) * 30);
    const d = tgt.clone().sub(this.pos); const desired = d.clampLength(0, 24); this.vel.lerp(desired, 1 - Math.exp(-0.8 * dt)); this.pos.addScaledVector(this.vel, dt);
    this.g.position.copy(this.pos); this.g.rotation.y = Math.atan2(this.vel.x, this.vel.z); this.g.rotation.x = clamp(this.vel.length() * 0.012, 0, 0.25);
    this.rotor.rotation.y += dt * 40; this.rotor2.rotation.y += dt * 40;
    this.spot.intensity = G.sky.nightF * 400; this.spot.target.position.copy(this.g.worldToLocal(new THREE.Vector3(pp.x, 0, pp.z)));
    const cd = dist(this.pos.x, this.pos.z, G.camera.position.x, G.camera.position.z); if (G.audio.ready && Math.random() < dt * 10) G.audio.burst({ dur: 0.04, freq: 220, vol: 0.25 * clamp(1 - cd / 250, 0, 1), decay: 0.05 });
    return this.leaving && this.pos.distanceTo(pp) > 400;
  }
  dispose() { G.scene.remove(this.g); }
}
