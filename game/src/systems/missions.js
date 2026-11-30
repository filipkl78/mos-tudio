// Misje fabularne „Afera Wołczyńska” i zlecenia poboczne. Wszystkie postacie i wydarzenia są fikcyjne.
import * as THREE from 'three';
import { G, addNews } from '../state.js';
import { Ped } from './peds.js';
import { randomLook } from '../entities/human.js';
import { getTex } from '../world/textures.js';
import { clamp, dist, pick, rr, ri, formatMoney, formatTime } from '../util.js';
import { STORY, SIDE } from '../data/story.js';

export class Missions {
  constructor() {
    this.progress = 0; this.flags = new Set(); this.active = null; this.suppressCrimes = false; this.givers = {}; this.startPoints = []; this.sideDone = {}; this.cooldown = 0; this.phoneQueue = [];
    this.markerMat = new THREE.MeshBasicMaterial({ color: 0xffc830, map: getTex('marker'), transparent: true, opacity: 0.6, side: THREE.DoubleSide, depthWrite: false });
    this.goalMat = new THREE.MeshBasicMaterial({ color: 0xffd84a, map: getTex('marker'), transparent: true, opacity: 0.7, side: THREE.DoubleSide, depthWrite: false });
    this.markerGeo = new THREE.CylinderGeometry(1, 1, 1, 28, 1, true);
    this.arrow = new THREE.Mesh(new THREE.ConeGeometry(0.35, 0.7, 4), new THREE.MeshBasicMaterial({ color: 0xffd84a })); this.arrow.rotation.x = Math.PI; this.arrow.visible = false; G.scene.add(this.arrow);
    this.goalMarker = new THREE.Mesh(this.markerGeo, this.goalMat); this.goalMarker.visible = false; G.scene.add(this.goalMarker);
  }
  flag(f) { return this.flags.has(f); }
  setFlag(f) { this.flags.add(f); }
  get story() { return STORY; }
  // ---------- postacie fabularne ----------
  giverPos(key) {
    const P = G.world.places; const spot = (pl, off = 4) => { const d = pl.door || pl; return { x: d.x + (d.nx || 0) * off, z: d.z + (d.nz || 0) * off }; };
    if (key === 'heniek') return spot(P.carrepair || P.industrial, 3);
    if (key === 'siwy') { const r = P.rynek; const d = G.world.graph.nearest(r.x, r.z, 80); return d ? { x: r.x + 6, z: r.z + 6 } : { x: r.x, z: r.z }; }
    if (key === 'ola') return spot(P.church || P.rynek, 5);
    if (key === 'dworzec') return spot(P.station || P.rynek, 3);
    if (key === 'pizzeria') return spot(P.fastfood || P.rynek, 2.5);
    if (key === 'stacja') return spot(P.fuel || P.rynek, 6);
    if (key === 'krysia') return spot(P.osiedle || P.rynek, 6);
    if (key === 'stasiek') { const c = P.church || P.rynek; const d = c.door || c; return { x: d.x + (d.nx || 0) * 4 + (d.nz || 0) * 5, z: d.z + (d.nz || 0) * 4 - (d.nx || 0) * 5 }; }
    if (key === 'halina') return spot(P.post || P.townhall || P.rynek, 4);
    if (key === 'soltys') { if (!this._soltys) { const r = P.rynek; let best = null, bd = 0; G.world.buildingInfo.forEach((b) => { if (!b || b.style !== 'house') return; const d = dist(b.cx, b.cz, r.x, r.z); if (d > bd && d < G.world.townRadius * 1.15) { bd = d; best = b; } }); const pl = best ? { x: best.cx, z: best.cz, bi: G.world.buildingInfo.indexOf(best) } : { x: r.x + 300, z: r.z }; G.world._door(pl); this._soltys = pl; } return spot(this._soltys, 3); }
    return spot(P.rynek);
  }
  ensureGiver(key, look, name, faction = null, force = false) {
    const g = this.givers[key]; const pos = this.giverPos(key); const pp = G.player.pos; const d = dist(pos.x, pos.z, pp.x, pp.z);
    if (g && !g.removed && !g.dead) { if (d > 220 && !(this.active && this.active.uses && this.active.uses.includes(key))) { g.remove(); delete this.givers[key]; } return g; }
    if (d > 160 && !force) return null; if (G.world.insideBuilding(pos.x, pos.z)) { pos.x += 2; }
    const p = new Ped(look, pos.x, pos.z, 'mission'); p.name = name; p.persist = true; p.state = 'idle'; p.faction = faction; p.noReact = true; p.invuln = true; p.home = pos;
    p.script = (dt) => { p.anim = Math.floor(G.time / 5 + p.id) % 2 ? 'idle' : 'talk'; p.speed = 0; const pl = G.player; if (dist(p.pos.x, p.pos.z, pl.pos.x, pl.pos.z) < 8) p.h += ((Math.atan2(pl.pos.x - p.pos.x, pl.pos.z - p.pos.z) - p.h + Math.PI * 3) % (Math.PI * 2) - Math.PI) * Math.min(1, dt * 3); if (dist(p.pos.x, p.pos.z, p.home.x, p.home.z) > 2) p.moveTo(p.home.x, p.home.z, 1.4, dt, 0.5), (p.anim = 'walk'); return true; };
    G.peds.push(p); this.givers[key] = p; return p;
  }
  // ---------- uruchamianie ----------
  available() {
    const out = []; if (this.active) return out;
    const m = STORY[this.progress]; if (m && (!m.auto || m.giver)) out.push({ def: m, story: true });
    for (const s of SIDE) if (!s.req || this.flag(s.req)) if (!s.hours || this.inHours(s.hours)) out.push({ def: s, story: false });
    return out;
  }
  inHours([a, b]) { const h = G.sky.time; return a < b ? h >= a && h < b : h >= a || h < b; }
  start(def, story) {
    if (this.active) return; this.cooldown = 2;
    const run = new MissionRun(this, def, story); this.active = run; G.hud.missionTitle(def.title, story ? `Misja ${this.progress + 1}/${STORY.length}` : 'Zlecenie');
    run.begin();
  }
  complete(run) {
    const def = run.def; this.active = null; this.cleanupMarkers();
    if (run.story) { this.progress++; G.player.stats.missions++; if (def.onComplete) def.onComplete(this); } else { G.player.stats.jobs++; this.sideDone[def.id] = (this.sideDone[def.id] || 0) + 1; }
    const reward = run.reward ?? def.reward ?? 0; if (reward) G.economy.add(reward, null);
    if (def.rep) for (const k in def.rep) G.economy.rep(k, def.rep[k], true);
    G.audio.passJingle(); G.hud.bigMessage(run.story ? 'MISJA ZALICZONA' : 'ZLECENIE WYKONANE', `${def.title}${reward ? ' • +' + formatMoney(reward) : ''}`, 'gold', 4);
    if (def.news) addNews(def.news);
    this.suppressCrimes = false; G.save(true);
    const next = STORY[this.progress]; if (run.story && next && next.auto) setTimeout(() => { if (!this.active && STORY[this.progress] === next) this.start(next, true); }, (next.autoDelay || 8) * 1000);
    if (run.story && !next) setTimeout(() => G.hud.credits(), 4500);
  }
  fail(reason) {
    const run = this.active; if (!run) return; run.cleanup(); this.active = null; this.cleanupMarkers(); this.suppressCrimes = false; G.input.enabled = true; G.hud.cinema(false);
    G.audio.failJingle(); G.hud.bigMessage(run.story ? 'MISJA NIEUDANA' : 'ZLECENIE NIEUDANE', reason || '', 'red', 4); G.hud.objective(''); G.hud.timer(null);
    if (run.story && run.def.auto) { const d = run.def; setTimeout(() => { if (!this.active && !G.player.dead) G.hud.notify('Spróbuj ponownie: ' + d.title + ' (ikona na mapie)', 'info'); }, 5000); }
  }
  cleanupMarkers() { this.goalMarker.visible = false; this.arrow.visible = false; G.hud.objective(''); G.hud.timer(null); G.hud.route = null; G.hud.targets = []; }
  setGoal(x, z, r = 2.5) { this.goal = { x, z, r }; this.goalMarker.position.set(x, 0.9, z); this.goalMarker.scale.set(r, 1.8, r); this.goalMarker.visible = true; G.hud.setRouteTarget(x, z); }
  clearGoal() { this.goal = null; this.goalMarker.visible = false; G.hud.setRouteTarget(null); }
  update(dt) {
    this.cooldown -= dt;
    // postacie zlecające
    for (const g of [['heniek', 'worker', 'Wujek Heniek'], ['siwy', 'dres', 'Siwy', 'dworcowa'], ['ola', 'civil', 'Ola Nowak']]) { const [key, type, name, fac] = g; if (this.progress >= (key === 'siwy' ? 1 : key === 'ola' ? 4 : 0) || (this.active && this.active.uses && this.active.uses.includes(key))) this.ensureGiver(key, this.giverLook(key, type), name, fac); }
    if (this.active) { this.active.update(dt); }
    else if (!G.player.dead) {
      // pierwsza misja startuje automatycznie przy nowej grze
      const cur = STORY[this.progress]; if (cur && cur.auto && !cur.giver && this.progress === 0 && !this._autoStarted) { this._autoStarted = true; setTimeout(() => !this.active && this.start(cur, true), 1500); }
    }
    this.updateStartPoints(dt);
  }
  giverLook(key, type) {
    if (!this._looks) this._looks = {}; if (this._looks[key]) return this._looks[key];
    const L = randomLook(type, Math.random); if (key === 'heniek') { L.hair = '#8a8a8a'; L.shirt = '#2a4a8a'; L.vest = null; L.pants = '#2a3a5a'; L.hat = 'cap'; L.fem = false; L.hairStyle = 'short'; L.width = 1.15; }
    if (key === 'siwy') { L.hair = '#d8d8d8'; L.hairStyle = 'short'; L.hat = null; L.shirt = '#1a1a1a'; L.pants = '#1a1a1a'; }
    if (key === 'ola') { L.fem = true; L.hairStyle = 'long'; L.hair = '#6a2c1a'; L.shirt = '#c03060'; L.jacket = '#202838'; L.pants = '#1e2a44'; L.width = 0.9; }
    this._looks[key] = L; return L;
  }
  updateStartPoints(dt) {
    const pl = G.player; this.startPoints = [];
    for (const a of this.available()) {
      const def = a.def; const pos = def.at ? this.giverPos(def.at) : def.giver ? this.giverPos(def.giver) : null; if (!pos) continue;
      const sp = { x: pos.x, z: pos.z, def, story: a.story, icon: def.icon || (a.story ? def.title[0] : '?'), color: a.story ? '#ffc830' : '#4cd1ff' }; this.startPoints.push(sp);
      if (!sp.mesh) { }
    }
    // znaczniki startu (wielokrotnego użytku)
    if (!this.spMeshes) this.spMeshes = [];
    for (let i = 0; i < Math.max(this.spMeshes.length, this.startPoints.length); i++) {
      let m = this.spMeshes[i]; const sp = this.startPoints[i];
      if (!m && sp) { m = new THREE.Mesh(this.markerGeo, this.markerMat.clone()); m.scale.set(1.3, 2.2, 1.3); G.scene.add(m); this.spMeshes[i] = m; }
      if (!m) continue; m.visible = !!sp && !this.active; if (sp) { m.position.set(sp.x, 1.1, sp.z); m.material.color.set(sp.color); m.material.opacity = 0.45 + Math.sin(G.time * 3) * 0.12; }
    }
    if (this.active || this.cooldown > 0 || pl.dead) return;
    for (const sp of this.startPoints) {
      const d = dist(sp.x, sp.z, pl.pos.x, pl.pos.z);
      if (d < 2.4 && (!sp.def.vehicleOnly || pl.vehicle) && (!pl.vehicle || sp.def.vehicleOk)) { G.hud.prompt(`[E] ${sp.story ? 'Misja' : 'Zlecenie'}: ${sp.def.title}`); if (G.input.hit('KeyE') || (G.input.gp && G.input.gp.hit.b)) this.start(sp.def, sp.story); return; }
    }
  }
  serialize() { return { progress: this.progress, flags: [...this.flags], sideDone: this.sideDone }; }
  load(s) { if (!s) return; this.progress = s.progress || 0; this.flags = new Set(s.flags || []); this.sideDone = s.sideDone || {}; this._autoStarted = this.progress > 0; }
}

// ---------- przebieg jednej misji (generator kroków) ----------
class MissionRun {
  constructor(mgr, def, story) { this.mgr = mgr; this.def = def; this.story = story; this.spawned = []; this.vehicles = []; this.protect = []; this.timeLimit = null; this.step = null; this.gen = null; this.uses = def.uses || []; this.t = 0; this.reward = def.reward; }
  begin() { this.gen = this.def.run(this); this.next(); }
  next(val) {
    if (this.mgr.active !== this) return; let r; try { r = this.gen.next(val); } catch (e) { console.error(e); this.mgr.fail('Błąd misji'); return; }
    if (r.done) { this.cleanup(true); this.mgr.complete(this); return; }
    this.step = r.value; if (this.step && this.step.start) this.step.start();
  }
  update(dt) {
    this.t += dt;
    if (this.timeLimit != null) { this.timeLimit -= dt; G.hud.timer(this.timeLimit); if (this.timeLimit <= 0) { this.mgr.fail('Skończył się czas.'); return; } }
    for (const p of this.protect) if (p.dead) { this.mgr.fail(`${p.name} nie żyje.`); return; }
    for (const v of this.vehicles) if (v.mustSurvive && v.wrecked) { this.mgr.fail('Pojazd został zniszczony.'); return; }
    if (!this.step) return; const res = this.step.update ? this.step.update(dt) : 'done';
    if (res === 'fail') { this.mgr.fail(this.step.failReason || 'Nie udało się.'); return; }
    if (res) { if (this.step.end) this.step.end(); const v = this.step.result; this.step = null; this.next(v); }
  }
  cleanup(success = false) {
    if (this.step && this.step.end) this.step.end(); G.input.enabled = true; G.hud.cinema(false); this.mgr.clearGoal(); G.hud.targets = [];
    for (const p of this.spawned) if (!p.keep && !p.removed) { if (dist(p.pos.x, p.pos.z, G.player.pos.x, G.player.pos.z) > 25 || success) { p.persist = false; p.script = null; if (p.role === 'mission') p.remove(); } else { p.persist = false; p.script = null; } }
    for (const v of this.vehicles) if (!v.keep) { v.persist = false; v.missionCar = false; if (v.blip) v.blip = null; }
    if (this.onCleanup) this.onCleanup(success);
  }
  // ---------- pomocnicze ----------
  get P() { return G.world.places; }
  giverPos(k) { return this.mgr.giverPos(k); }
  place(k) { const p = this.P[k] || this.P.rynek; return p; }
  door(k, off = 2) { const p = this.place(k); const d = p.door || p; return { x: d.x + (d.nx || 0) * off, z: d.z + (d.nz || 0) * off }; }
  near(x, z, r = 15, onRoad = false) {
    for (let i = 0; i < 40; i++) { const a = Math.random() * Math.PI * 2, d = (onRoad ? 0 : 3) + Math.random() * r; const px = x + Math.cos(a) * d, pz = z + Math.sin(a) * d;
      if (onRoad) { const ne = G.world.graph.nearest(px, pz, r + 30, (e) => e.drive && e.t !== 'track'); if (ne) { const pt = G.world.graph.pointAt(ne.edge, ne.s, 1, ne.edge.ow ? 0 : ne.edge.w / 4); return { x: pt.x, z: pt.z, h: pt.h, ne }; } continue; }
      if (!G.world.insideBuilding(px, pz, 1.2)) return { x: px, z: pz }; }
    return { x, z };
  }
  roadNear(x, z, r = 40) { return this.near(x, z, r, true); }
  giver(key) { const g = this.mgr.givers[key]; if (g && !g.removed && !g.dead) return g; const D = { heniek: ['worker', 'Wujek Heniek', null], siwy: ['dres', 'Siwy', 'dworcowa'], ola: ['civil', 'Ola Nowak', null] }[key] || ['civil', key, null]; return this.mgr.ensureGiver(key, this.mgr.giverLook(key, D[0]), D[1], D[2], true); }
  ped(type, x, z, opts = {}) {
    const look = opts.look || randomLook(type); const p = new Ped(look, x, z, opts.role || (type === 'dres' ? 'goon' : 'mission')); p.persist = true; p.name = opts.name || p.name; if (opts.weapon) p.setWeapon(opts.weapon); if (opts.faction) p.faction = opts.faction; if (opts.health) { p.health = p.maxHealth = opts.health; } p.accuracy = opts.accuracy ?? 0.3; if (opts.hostile) { p.hostile = true; p.target = G.player; p.setState('fight'); } else p.setState('idle'); p.home = opts.home || null; if (opts.blip) p.blip = opts.blip;
    G.peds.push(p); this.spawned.push(p); return p;
  }
  vehicle(type, x, z, h, opts = {}) { const v = G.traffic.spawnVehicle(type, x, z, h, opts.color); v.persist = true; v.missionCar = true; v.locked = opts.locked ?? false; v.missionUnlocked = !v.locked; if (opts.blip) v.blip = opts.blip; this.vehicles.push(v); return v; }
  driverFor(v, type = 'dres', opts = {}) { const d = this.ped(type, v.pos.x, v.pos.z, opts); d.vehicle = v; v.driver = d; d.state = 'drive'; return d; }
  timer(sec) { this.timeLimit = sec; }
  objective(t) { G.hud.objective(t); }
  // ---------- kroki ----------
  say(lines) { // dialog: [[kto, tekst], ...]
    let i = -1, t = 0; const run = this;
    return { start() { G.hud.cinema(true); G.input.enabled = false; t = 0; i = -1; this.adv(); }, adv() { i++; if (i < lines.length) { const [who, txt] = lines[i]; G.hud.subtitle(who, txt); t = clamp(1.6 + txt.length * 0.055, 2.4, 7); } },
      update(dt) { t -= dt; const skip = G.input.pressed.has('Space') || G.input.pressed.has('Enter') || G.input.mouse.lp; if (skip && this._age > 0.25) t = 0; this._age = (this._age || 0) + dt; if (t <= 0) { this.adv(); this._age = 0; } return i >= lines.length ? 'done' : null; },
      end() { G.hud.subtitle(null); G.hud.cinema(false); G.input.enabled = true; } };
  }
  goto(pos, text, opts = {}) {
    const run = this; const r = opts.r || 3;
    return { start() { run.objective(text); run.mgr.setGoal(pos.x, pos.z, r); }, update() { const pl = G.player; if (opts.vehicle && pl.vehicle !== opts.vehicle) { run.objective(opts.vehText || 'Wróć do pojazdu'); return null; } else run.objective(text); if (opts.onFoot && pl.vehicle) { run.objective('Wysiądź z pojazdu (F)'); return null; } if (opts.inVehicle && !pl.vehicle) { run.objective('Wsiądź do jakiegoś pojazdu'); return null; } if (opts.check) { const c = opts.check(); if (c === 'fail') { this.failReason = opts.failReason; return 'fail'; } } return dist(pl.pos.x, pl.pos.z, pos.x, pos.z) < r + (pl.vehicle ? 1.5 : 0) && (!pl.vehicle || pl.vehicle.speed < (opts.stop ? 4 : 99)) ? 'done' : null; }, end() { run.mgr.clearGoal(); } };
  }
  gotoPed(p, text, r = 2.5) { const run = this; return { start() { run.objective(text); G.hud.targets = [p]; }, update() { const pl = G.player; if (p.dead) { this.failReason = `${p.name} nie żyje.`; return 'fail'; } G.hud.setRouteTarget(p.pos.x, p.pos.z); return dist(pl.pos.x, pl.pos.z, p.pos.x, p.pos.z) < r && !pl.vehicle ? 'done' : null; }, end() { G.hud.targets = []; G.hud.setRouteTarget(null); } }; }
  enter(v, text) { const run = this; return { start() { run.objective(text); v.blip = 'mission'; G.hud.targets = [v]; }, update() { if (v.wrecked) { this.failReason = 'Pojazd zniszczony.'; return 'fail'; } G.hud.setRouteTarget(v.pos.x, v.pos.z); return G.player.vehicle === v ? 'done' : null; }, end() { v.blip = null; G.hud.targets = []; G.hud.setRouteTarget(null); } }; }
  kill(peds, text) { const run = this; return { start() { run.objective(text); G.hud.targets = peds.slice(); }, update() { const alive = peds.filter((p) => !p.dead && !p.removed); G.hud.targets = alive; run.objective(`${text} (${peds.length - alive.length}/${peds.length})`); return alive.length === 0 ? 'done' : null; }, end() { G.hud.targets = []; } }; }
  destroy(v, text, opts = {}) { const run = this; return { start() { run.objective(text); v.blip = 'enemy'; G.hud.targets = [v]; }, update() { const pl = G.player; if (opts.maxDist && dist(pl.pos.x, pl.pos.z, v.pos.x, v.pos.z) > opts.maxDist) { this.failReason = opts.lostText || 'Cel uciekł.'; return 'fail'; } G.hud.targetHealth = v.health / 1000; return v.wrecked || v.health <= 0 || (v.driver && v.driver.dead && opts.driverKill) ? 'done' : null; }, end() { v.blip = null; G.hud.targets = []; G.hud.targetHealth = null; } }; }
  loseWanted(level, text) { const run = this; return { start() { if (level) G.police.setLevel(Math.max(level, G.police.level), 'wrobienie'); run.objective(text || 'Zgub policję'); }, update() { return G.police.level === 0 ? 'done' : null; } }; }
  wait(sec, text) { const run = this; let t = sec; return { start() { if (text) run.objective(text); }, update(dt) { t -= dt; return t <= 0 ? 'done' : null; } }; }
  until(fn, text) { const run = this; return { start() { if (text) run.objective(text); }, update(dt) { const r = fn(dt); if (r === 'fail') { this.failReason = run._failReason; return 'fail'; } return r ? 'done' : null; } }; }
  collect(items, text) { // items: [{x,z,name}]
    const run = this; let picks; return { start() { picks = items.map((it) => { const pk = G.economy.dropItem(it.x, it.z, 'evidence'); pk.blip = true; pk.name = it.name; pk.onPick = () => { pk.got = true; G.audio.pickup(); G.hud.notify(`Znaleziono: ${it.name}`, 'good'); if (it.onPick) it.onPick(); }; return pk; }); G.hud.targets = picks; },
      update() { const left = picks.filter((p) => !p.got); G.hud.targets = left; run.objective(`${text} (${picks.length - left.length}/${picks.length})`); if (left.length) G.hud.setRouteTarget(left[0].x, left[0].z); return left.length === 0 ? 'done' : null; }, end() { G.hud.targets = []; G.hud.setRouteTarget(null); for (const p of picks) if (!p.got) { G.scene.remove(p.mesh); const i = G.economy.pickups.indexOf(p); if (i >= 0) G.economy.pickups.splice(i, 1); } } };
  }
  // ucieczka/pościg: pojazd celu jedzie przed siebie
  fleeing(v) { if (!v.ai) G.traffic.placeOnRoadNear(v); if (v.ai) { v.ai.mode = 'flee'; v.ai.fleeT = 9999; v.ai.mood = 1.6; } }
}
