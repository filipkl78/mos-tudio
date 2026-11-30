// Ruch uliczny: kierowcy AI, autobus PKS, zaparkowane auta, kolizje pojazdów
import * as THREE from 'three';
import { G, emit } from '../state.js';
import { Vehicle, VTYPES, CIVIL_TYPES } from '../entities/vehicle.js';
import { Ped } from './peds.js';
import { randomLook } from '../entities/human.js';
import { SPEED, ROAD_RANK } from '../world/roadgraph.js';
import { clamp, dist, dist2, angDiff, pick, rr, PointGrid } from '../util.js';

export class Traffic {
  constructor() {
    this.vehicles = []; G.vehicles = this.vehicles; this.spawnT = 0; this.parked = new Map(); this.grid = new PointGrid(12); this.q = []; this.busSpawned = false;
  }
  add(v) { G.scene.add(v.mesh); this.vehicles.push(v); return v; }
  remove(v) { G.scene.remove(v.mesh); v.removed = true; if (v.driver && !v.driver.isPlayer) { v.driver.remove(); } for (const p of v.passengers) if (!p.isPlayer) p.remove(); const i = this.vehicles.indexOf(v); if (i >= 0) this.vehicles.splice(i, 1); if (v.spot) v.spot.v = null; }
  spawnVehicle(type, x, z, h, color) { const v = new Vehicle(type, color, x, z, h); this.add(v); return v; }
  addDriver(v, look) { const p = new Ped(look || randomLook(v.T.police ? 'police' : Math.random() < 0.15 ? 'elder' : Math.random() < 0.25 ? 'dres' : 'civil'), v.pos.x, v.pos.z, v.T.police ? 'police' : 'civil'); p.vehicle = v; p.state = 'drive'; v.driver = p; G.peds.push(p); return p; }
  targetCount() { const h = G.sky.time; const f = h < 5 || h > 23 ? 0.3 : h < 6.5 || h > 21 ? 0.6 : (h > 7 && h < 9) || (h > 15 && h < 17.5) ? 1.25 : 1; return Math.round((G.settings.trafficDensity || 18) * f); }
  // AI na grafie
  placeOnRoad(v, edge, s, dir) { v.ai = { edge, s, dir, next: null, lane: edge.ow ? 0 : edge.w / 4, stopT: 0, honkT: 0, mood: rr(0.85, 1.12), mode: 'cruise', revT: 0, stuckT: 0 }; const p = G.world.graph.pointAt(edge, s, dir, v.ai.lane); v.pos.set(p.x, 0, p.z); v.h = p.h; const sp = Math.min(SPEED[edge.t] || 10, 10); v.vx = Math.sin(v.h) * sp * 0.5; v.vz = Math.cos(v.h) * sp * 0.5; }
  placeOnRoadNear(v) {
    const gr = G.world.graph; const ne = gr.nearest(v.pos.x, v.pos.z, 80, (e) => e.drive); if (!ne) return;
    const e = ne.edge; const p = gr.pointAt(e, ne.s, 1); const dir = e.ow ? 1 : Math.sin(v.h) * p.dx + Math.cos(v.h) * p.dz >= 0 ? 1 : -1;
    v.ai = { edge: e, s: dir > 0 ? ne.s : e.len - ne.s, dir, next: null, lane: e.ow ? 0 : e.w / 4, stopT: 0, honkT: 0, mood: 1, mode: 'cruise', revT: 0, stuckT: 0 }; v.parked = false; v.handbrake = false;
  }
  spawnTraffic() {
    const pl = G.player.pos; const gr = G.world.graph;
    for (let tries = 0; tries < 10; tries++) {
      const a = Math.random() * Math.PI * 2, r = rr(110, 260); const x = pl.x + Math.cos(a) * r, z = pl.z + Math.sin(a) * r;
      const ne = gr.nearest(x, z, 60, (e) => e.drive && e.t !== 'track' && e.t !== 'service' && e.len > 25); if (!ne) continue;
      const vis = G.peds && this.visibleFar(ne.x, ne.z); if (vis && r < 180) continue;
      const near = this.grid.query(ne.x, ne.z, 18, this.q); if (near.length) continue;
      const roll = Math.random(); let type = pick(CIVIL_TYPES);
      if ((ne.edge.t === 'primary' || ne.edge.t === 'secondary') && roll < 0.06) type = 'bus';
      if (roll > 0.94 && G.police.patrols < 2) type = 'police';
      if (type === 'tractor' && G.world.builtUp[ne.edge.id] && Math.random() < 0.7) type = 'polonez';
      const dir = ne.edge.ow ? 1 : Math.random() < 0.5 ? 1 : -1; const s = dir > 0 ? ne.s : ne.edge.len - ne.s;
      const v = this.spawnVehicle(type, ne.x, ne.z, 0); this.placeOnRoad(v, ne.edge, s, dir); this.addDriver(v);
      if (type === 'police') { v.patrol = true; v.locked = true; }
      if (type === 'bus') { v.busRoute = true; v.locked = true; }
      if (Math.random() < 0.25 && !VTYPES[type].bike) { const p = new Ped(randomLook(), v.pos.x, v.pos.z); p.vehicle = v; p.state = 'drive'; p.passenger = true; p.mesh.visible = false; v.passengers.push(p); G.peds.push(p); }
      return v;
    }
    return null;
  }
  visibleFar(x, z) { const c = G.camera; const dx = x - c.position.x, dz = z - c.position.z; const f = c.getWorldDirection(this._v || (this._v = new THREE.Vector3())); const d = Math.hypot(dx, dz) || 1; return (dx * f.x + dz * f.z) / d > 0.5; }
  updateParked() {
    const pl = G.player.pos; const spots = G.world.parkSpots;
    if (!this._pi) this._pi = 0; const N = Math.min(60, spots.length);
    for (let k = 0; k < N; k++) {
      this._pi = (this._pi + 1) % spots.length; const s = spots[this._pi]; const d = dist(s.x, s.z, pl.x, pl.z);
      if (d < 150 && !s.v && !s.taken && !s.cool) { if (this.visibleFar(s.x, s.z) && d < 90 && d > 20) continue; const type = pick(['maluch', 'polonez', 'passat', 'passat', 'golf', 'golf', 'tico', 'bmw', 'zuk', 'lublin', 'wsk', 'komar', 'polonez']); const v = this.spawnVehicle(type, s.x, s.z, s.h); v.parked = true; v.spot = s; s.v = v; v.locked = Math.random() < 0.45; }
      else if (s.v && d > 210 && !s.v.persist) { const v = s.v; if (!v.driver && v.parked) this.remove(v); }
    }
  }
  update(dt) {
    const pl = G.player; const pp = pl.pos;
    this.grid.clear(); for (const v of this.vehicles) this.grid.insert(v, v.pos.x, v.pos.z);
    // spawn/despawn ruchu
    let n = 0; for (const v of this.vehicles) if (v.ai && !v.persist && !v.pursuit) n++;
    this.spawnT -= dt; if (this.spawnT <= 0 && n < this.targetCount()) { this.spawnT = 0.35; this.spawnTraffic(); }
    this.updateParked();
    const wet = G.sky.cur.wet;
    for (let i = this.vehicles.length - 1; i >= 0; i--) {
      const v = this.vehicles[i]; const d = dist(v.pos.x, v.pos.z, pp.x, pp.z);
      if (!v.persist && v !== pl.vehicle && v !== pl.lastVehicle && ((v.ai && d > 330) || (v.wrecked && d > 160) || (!v.ai && !v.parked && d > 260 && !v.driver))) { this.remove(v); continue; }
      v.world_wet = wet;
      if (v.driver === pl) { /* sterowanie gracza */ }
      else if (v.ai && v.driver && !v.driver.dead && !v.wrecked) this.drive(v, dt);
      else { v.throttle = 0; v.steer = 0; v.handbrake = !v.driver; if (v.driver && v.driver.dead) { v.brake = 1; } }
      // uśpione zaparkowane auta – bez fizyki
      if (v.parked && !v.driver && v.speed < 0.05 && !v.hitRecently) { v.sync(); continue; }
      const surf = v === pl.vehicle ? (this._surfT = (this._surfT || 0) + dt) > 0.15 ? ((this._surfT = 0), (this._surf = G.world.surfaceAt(v.pos.x, v.pos.z))) : this._surf || 'road' : 'road';
      v.update(dt, G.world, v === pl.vehicle ? surf : v.ai ? 'road' : 'grass');
      if (v.lastImpact > 6) { G.audio.crash(v.lastImpact, dist(v.pos.x, v.pos.z, G.camera.position.x, G.camera.position.z)); emit('crash', v.pos.x, v.pos.z, { v }); G.fx.sparks(v.pos.x, 0.6, v.pos.z, 6); }
      this.effects(v, dt);
      if (v.explode && !v.wrecked) this.explodeVehicle(v);
      v.sync();
    }
    this.collisions();
  }
  effects(v, dt) {
    if (v.wrecked) { if (Math.random() < dt * 3) G.fx.puff(v.pos.x, 1.2, v.pos.z, { color: [0.15, 0.15, 0.15], size: 1.2, grow: 4, life: 3, rise: 1.5, alpha: 0.4 }); return; }
    if (v.health < 450) { v.smokeT -= dt; if (v.smokeT <= 0) { v.smokeT = v.health < 200 ? 0.05 : 0.15; const fx = v.pos.x + Math.sin(v.h) * v.T.L * 0.38, fz = v.pos.z + Math.cos(v.h) * v.T.L * 0.38; const c = v.health < 200 ? 0.2 : 0.6; G.fx.puff(fx, v.T.H * 0.7, fz, { color: [c, c, c], size: 0.6, grow: 4, life: 1.8, rise: 1.4, alpha: 0.45 }); if (v.health < 120) G.fx.flame(fx, v.T.H * 0.6, fz, 0.8); } }
    if (v.health <= 0) for (let k = 0; k < 2; k++) G.fx.flame(v.pos.x + (Math.random() - 0.5) * v.T.W, v.T.H * 0.5, v.pos.z + (Math.random() - 0.5) * v.T.L * 0.6, 1.4);
  }
  explodeVehicle(v) {
    v.setWrecked(); v.explode = false; const x = v.pos.x, z = v.pos.z; G.fx.explosion(x, 0.8, z); G.audio.explosion(dist(x, z, G.camera.position.x, G.camera.position.z)); emit('explosion', x, z);
    G.combat.blast(x, z, 8, 160, v.lastDamager || null);
    if (v.lastDamager && v.lastDamager.isPlayer) G.police.crime('explosion', x, z);
    if (v.driver && !v.driver.isPlayer) { const p = v.driver; v.driver = null; p.vehicle = null; p.die(v.lastDamager, 'explosion'); p.pos.set(x + 1.5, 0, z); }
    for (const p of v.passengers) if (!p.isPlayer) { p.vehicle = null; p.die(null, 'explosion'); p.pos.set(x - 1.5, 0, z); p.mesh.visible = true; } v.passengers.length = 0;
    v.vy = 0; if (v.onExplode) v.onExplode();
  }
  // Kierowca AI
  drive(v, dt) {
    const ai = v.ai; const gr = G.world.graph; const T = v.T;
    if (ai.mode === 'flee') return this.fleeDrive(v, dt);
    if (v.pursuit) return G.police.pursuitDrive(v, dt);
    let e = ai.edge; const vf = v.fwdSpeed;
    ai.s += Math.max(0, vf) * dt;
    // korekta s przez rzut pozycji na krawędź co jakiś czas
    if (Math.random() < 0.05) { const ne = gr.nearest(v.pos.x, v.pos.z, 12, (q) => q === e); if (ne) ai.s = ai.dir > 0 ? ne.s : e.len - ne.s; else { const n2 = gr.nearest(v.pos.x, v.pos.z, 40, (q) => q.drive); if (n2) { ai.edge = e = n2.edge; ai.dir = e.ow ? 1 : (Math.sin(v.h) * (e.pts[2] - e.pts[0]) + Math.cos(v.h) * (e.pts[3] - e.pts[1]) >= 0 ? 1 : -1); ai.s = ai.dir > 0 ? n2.s : e.len - n2.s; ai.next = null; ai.lane = e.ow ? 0 : e.w / 4; } } }
    const node = ai.dir > 0 ? e.b : e.a;
    if (!ai.next) { const bias = v.busRoute ? this.busBias(v) : null; ai.next = gr.nextEdge(e, node, true, Math.random, bias); }
    if (ai.s >= e.len - 0.3) { ai.edge = e = ai.next.edge; ai.dir = ai.next.dir; ai.s = 0; ai.next = null; ai.lane = e.ow ? 0 : e.w / 4; return; }
    // punkt docelowy z wyprzedzeniem
    const la = clamp(Math.abs(vf) * 0.9, 5, 16); const tgt = this.ahead(ai, la, this._tp || (this._tp = {}));
    const th = Math.atan2(tgt.x - v.pos.x, tgt.z - v.pos.z); const diff = angDiff(v.h, th);
    v.steer = clamp(-diff * 2.2, -1, 1);
    // prędkość docelowa
    let vt = (SPEED[e.t] || 11) * ai.mood * (G.sky.cur.wet > 0.5 ? 0.85 : 1) * (G.sky.cur.fog > 0.002 ? 0.75 : 1); if (T.bus) vt = Math.min(vt, 13); if (T.tractor) vt = Math.min(vt, 8); if (T.bike && T.vmax < 20) vt = Math.min(vt, 12);
    const far = this.ahead(ai, 22, this._tp2 || (this._tp2 = {})); const turn = Math.abs(angDiff(v.h, Math.atan2(far.x - v.pos.x, far.z - v.pos.z)));
    vt = Math.min(vt, clamp(18 - turn * 16, 4.5, 40));
    // skrzyżowania: podporządkowana zwalnia
    const distToNode = e.len - ai.s; const nd = gr.nodes[node];
    if (nd.driveDeg >= 3 && distToNode < 14) { const myRank = ROAD_RANK[e.t] || 1; let maxR = 0; for (const id of nd.edges) { const o = gr.edges[id]; if (o.drive) maxR = Math.max(maxR, ROAD_RANK[o.t] || 1); } if (myRank < maxR) vt = Math.min(vt, 4.5 + distToNode * 0.3); }
    // przystanek autobusowy
    if (v.busRoute) this.busStops(v, dt, (x) => (vt = Math.min(vt, x)));
    // przeszkody przed maską
    const obs = this.obstacleAhead(v); ai.blocker = obs ? obs.who : null;
    if (obs) { const stopAt = obs.d - (T.L / 2 + 2.2); vt = Math.min(vt, Math.max(0, stopAt * 0.9)); if (stopAt < 1) vt = 0; }
    if (ai.waitT > 0) { ai.waitT -= dt; vt = 0; }
    // trąbienie i omijanie
    if (vt < 0.5 && vf < 0.5 && obs) {
      ai.stopT += dt;
      if (obs.who === G.player && ai.stopT > 2.5 && ai.honkT <= 0) { ai.honkT = 3; v.horn = 0.5; if (v.driver && Math.random() < 0.6) v.driver.talk(pick(['Zjeżdżaj z drogi!', 'Ruszysz się?!', 'No jedź że!', 'Halo!']), 2); if (Math.random() < 0.5) this.honk(v); }
      if (ai.stopT > 7 && obs.who !== G.player) { ai.revT = 1.6; ai.stopT = 0; }
    } else ai.stopT = Math.max(0, ai.stopT - dt);
    ai.honkT -= dt; if (v.horn > 0) v.horn -= dt;
    if (ai.revT > 0) { ai.revT -= dt; v.throttle = -0.6; v.steer = -v.steer; v.handbrake = false; return; }
    const err = vt - vf; v.throttle = clamp(err * 0.45, -1, 1); v.handbrake = false;
    if (vt === 0 && vf < 0.6) { v.throttle = 0; v.handbrake = true; }
  }
  honk(v) { const d = dist(v.pos.x, v.pos.z, G.camera.position.x, G.camera.position.z); if (d < 50) { G.audio.tone(415, 0.35, { type: 'square', vol: 0.05 * (1 - d / 50) }); G.audio.tone(330, 0.35, { type: 'square', vol: 0.05 * (1 - d / 50) }); } }
  ahead(ai, la, out) {
    const gr = G.world.graph; const e = ai.edge; let s = ai.s + la;
    if (s <= e.len || !ai.next) return gr.pointAt(e, Math.min(s, e.len), ai.dir, ai.lane, out);
    const n = ai.next; return gr.pointAt(n.edge, Math.min(s - e.len, n.edge.len), n.dir, n.edge.ow ? 0 : n.edge.w / 4, out);
  }
  obstacleAhead(v) {
    const sh = Math.sin(v.h), ch = Math.cos(v.h); const range = 6 + Math.max(0, v.fwdSpeed) * 1.6; let best = null;
    const test = (x, z, r, who) => { const dx = x - v.pos.x, dz = z - v.pos.z; const f = dx * sh + dz * ch; if (f < 0 || f > range + v.T.L / 2) return; const l = dx * -ch + dz * sh; const lim = v.T.W / 2 + r + 0.35 + (f > 10 ? -0.2 : 0); const lb = l - v.steer * f * 0.15; if (Math.abs(lb) < lim) { if (!best || f < best.d) best = { d: f, who }; } };
    const near = this.grid.query(v.pos.x, v.pos.z, range + 6, this.q);
    for (const o of near) if (o !== v) test(o.pos.x, o.pos.z, o.T.W / 2, o);
    const pl = G.player; if (!pl.vehicle && !pl.dead) test(pl.pos.x, pl.pos.z, 0.4, pl);
    for (const p of G.peds) { if (p.vehicle || p.dead) continue; const dx = p.pos.x - v.pos.x, dz = p.pos.z - v.pos.z; if (dx * dx + dz * dz > (range + 6) ** 2) continue; test(p.pos.x, p.pos.z, 0.35, p); }
    return best;
  }
  busBias(v) { if (!v.busTarget || dist(v.pos.x, v.pos.z, v.busTarget.x, v.busTarget.z) < 15) { const stops = G.world.busStops; if (stops.length) v.busTarget = pick(stops); } return v.busTarget ? [v.busTarget.rx, v.busTarget.rz] : null; }
  busStops(v, dt, limit) {
    const stops = G.world.busStops; for (const s of stops) { const d = dist(v.pos.x, v.pos.z, s.rx, s.rz); if (d < 25 && s !== v.lastStop) { limit(Math.max(0, d - 3) * 0.6); if (d < 4) { v.lastStop = s; v.ai.waitT = 6; v.busTarget = null; } } }
  }
  fleeDrive(v, dt) { // ucieczka (np. po strzałach) – jazda szybko po drogach
    const ai = v.ai; ai.mood = 1.5; ai.mode = 'cruise'; ai.fleeT = (ai.fleeT || 12) - dt; if (ai.fleeT > 0) ai.mode = 'flee';
    const saved = ai.mode; ai.mode = 'cruise'; this.drive(v, dt); ai.mode = saved; v.throttle = Math.max(v.throttle, 0.6); if (ai.fleeT <= 0) { ai.mode = 'cruise'; ai.mood = 1; }
  }
  // Kolizje pojazd–pojazd
  collisions() {
    const vs = this.vehicles; const A = [], B = [];
    for (let i = 0; i < vs.length; i++) {
      const a = vs[i]; const near = this.grid.query(a.pos.x, a.pos.z, 12, this.q);
      for (const b of near) {
        if (b.id <= a.id) continue; if (dist2(a.pos.x, a.pos.z, b.pos.x, b.pos.z) > 144) continue;
        a.circles(A); b.circles(B);
        for (const ca of A) for (const cb of B) {
          const dx = cb[0] - ca[0], dz = cb[1] - ca[1]; const rr2 = ca[2] + cb[2]; const d2 = dx * dx + dz * dz; if (d2 >= rr2 * rr2 || d2 < 1e-6) continue;
          const d = Math.sqrt(d2); const nx = dx / d, nz = dz / d; const pen = rr2 - d; const ma = a.parked && !a.driver ? a.T.mass * 1.6 : a.T.mass, mb = b.parked && !b.driver ? b.T.mass * 1.6 : b.T.mass; const tot = ma + mb;
          a.pos.x -= nx * pen * (mb / tot); a.pos.z -= nz * pen * (mb / tot); b.pos.x += nx * pen * (ma / tot); b.pos.z += nz * pen * (ma / tot);
          const rv = (b.vx - a.vx) * nx + (b.vz - a.vz) * nz;
          if (rv < 0) {
            const j = (-(1.3) * rv) / (1 / ma + 1 / mb); a.vx -= (j / ma) * nx; a.vz -= (j / ma) * nz; b.vx += (j / mb) * nx; b.vz += (j / mb) * nz;
            a.yawRate += (ca[3] * -rv * 0.04) * (mb / tot); b.yawRate -= (cb[3] * -rv * 0.04) * (ma / tot);
            const imp = -rv; if (imp > 3) { a.damage(imp * imp * 1.4 * (mb / tot) * 2, 'crash'); b.damage(imp * imp * 1.4 * (ma / tot) * 2, 'crash'); a.hitRecently = b.hitRecently = true; if (a.driver === G.player) b.lastDamager = G.player; if (b.driver === G.player) a.lastDamager = G.player;
              if (imp > 5) { G.audio.crash(imp, dist(a.pos.x, a.pos.z, G.camera.position.x, G.camera.position.z)); G.fx.sparks((ca[0] + cb[0]) / 2, 0.6, (ca[1] + cb[1]) / 2, 8); emit('crash', a.pos.x, a.pos.z); }
              const pv = a.driver === G.player ? b : b.driver === G.player ? a : null; if (pv) { if (pv.T.police) G.police.crime('copCar', pv.pos.x, pv.pos.z); else if (pv.driver && pv.driver.alive && imp > 7) { this.angerDriver(pv); } if (pv.alarm <= 0 && pv.parked && Math.random() < 0.5) { pv.alarm = 8; G.audio.alarm(dist(pv.pos.x, pv.pos.z, G.camera.position.x, G.camera.position.z)); } }
            }
          }
        }
      }
      if (a.alarm > 0) a.alarm -= 1 / 60;
    }
  }
  angerDriver(v) { const d = v.driver; if (!d || d.isPlayer) return; d.talk(pick(CHAT_ANGRY), 2.5, '#ffb0b0'); if (v.ai && Math.random() < 0.5) { v.ai.mode = 'flee'; v.ai.fleeT = 8; } }
}
const CHAT_ANGRY = ['Ty baranie!', 'Gdzie leziesz?!', 'Moje auto!', 'Zapłacisz mi za to!', 'Policja!'];
