// Mieszkańcy (NPC): chodzenie chodnikami, cele (sklepy, kościół, dom), rozmowy, reakcje na zdarzenia
import * as THREE from 'three';
import { G, emit, addNews } from '../state.js';
import { Human, randomLook } from '../entities/human.js';
import { CHAT, NAMES_M, NAMES_F } from '../data/lines.js';
import { PointGrid, clamp, dist, dist2, angDiff, pick, rr, ri } from '../util.js';

let PID = 1;
export class Ped {
  constructor(look, x, z, role = 'civil') {
    this.id = PID++; this.look = look; this.human = new Human(look); this.mesh = this.human.root; G.scene.add(this.mesh);
    this.pos = new THREE.Vector3(x, 0, z); this.h = Math.random() * Math.PI * 2; this.vx = 0; this.vz = 0; this.vy = 0; this.y = 0;
    this.role = role; this.state = 'walk'; this.stateT = 0; this.health = role === 'police' ? 130 : role === 'gang' ? 120 : 100; this.maxHealth = this.health; this.armor = 0;
    this.name = look.fem ? pick(NAMES_F) : pick(NAMES_M); this.faction = null; this.weapon = null; this.cool = 0; this.accuracy = 0.35;
    this.edge = null; this.s = 0; this.dir = 1; this.side = Math.random() < 0.5 ? 1 : -1; this.walkSpeed = look.type === 'elder' ? 0.85 + Math.random() * 0.2 : 1.15 + Math.random() * 0.35;
    this.goal = null; this.talkCD = 5 + Math.random() * 20; this.partner = null; this.say = ''; this.sayT = 0; this.sayCol = '#fff';
    this.fear = 0; this.target = null; this.threat = null; this.vehicle = null; this.downT = 0; this.dead = false; this.deadT = 0; this.persist = false; this.radius = 0.3;
    this.brave = Math.random(); this.lastEvt = G.time; this.speed = 0; this.anim = 'idle'; this.hostile = false; this.callT = 0; this.crime = null; this.home = null; this.blip = null; this.wanderT = 0;
    this.mesh.position.copy(this.pos);
  }
  get alive() { return !this.dead; }
  talk(text, t = 3, col = '#fff') { this.say = text; this.sayT = t; this.sayCol = col; }
  setWeapon(w, ammo = 999) { this.weapon = w; this.ammo = ammo; this.human.setWeapon(w); }
  remove() { G.scene.remove(this.mesh); this.human.dispose(); this.removed = true; }
  damage(amount, attacker = null, kind = 'melee', dir = null) {
    if (this.dead) return; if (this.invuln) return;
    if (this.armor > 0) { const a = Math.min(this.armor, amount * 0.7); this.armor -= a; amount -= a; }
    this.health -= amount; this.lastAttacker = attacker; G.fx.blood(this.pos.x, 1.2, this.pos.z, kind === 'bullet' ? 8 : 3);
    if (dir) { this.vx += dir[0] * (kind === 'melee' ? 2.5 : 1); this.vz += dir[1] * (kind === 'melee' ? 2.5 : 1); }
    if (this.health <= 0) { this.die(attacker, kind); return; }
    if (this.role === 'civil') { if (attacker && this.brave > 0.75 && kind === 'melee' && !(attacker.isPlayer && G.player.weapon.gun)) { this.setState('fight'); this.target = attacker; this.talk(pick(CHAT.angry), 2, '#ffb0b0'); } else { this.flee(attacker ? attacker.pos : this.pos); this.talk(pick(CHAT.hit), 2); } }
    else if (attacker && (this.role === 'gang' || this.role === 'police' || this.role === 'goon')) { this.hostile = true; this.target = attacker; if (this.role !== 'police' && this.state !== 'shoot') this.setState(this.weapon && this.weapon !== 'bat' ? 'shoot' : 'fight'); }
    if (this.onDamage) this.onDamage(attacker, amount);
  }
  die(attacker, kind) {
    this.dead = true; this.health = 0; this.setState('dead'); this.deadT = 0; this.sayT = 0;
    if (this.vehicle) this.vehicle = null;
    G.peds_onDeath && G.peds_onDeath(this, attacker, kind);
  }
  setState(s) { if (this.state === s) return; this.state = s; this.stateT = 0; if (s !== 'talk' && this.partner) { const p = this.partner; this.partner = null; if (p.partner === this) { p.partner = null; if (p.state === 'talk') p.setState('walk'); } } }
  flee(from) { if (this.dead) return; this.threat = { x: from.x, z: from.z }; this.fear = 1; this.setState(this.look.type === 'elder' || Math.random() < 0.15 ? 'cower' : 'flee'); if (Math.random() < 0.5) { this.talk(pick(CHAT.flee), 2, '#ffd0d0'); G.audio.scream(dist(this.pos.x, this.pos.z, G.player.pos.x, G.player.pos.z)); } }
  knockdown(speed, culprit, dirx, dirz) {
    if (this.dead) return; const dmg = speed * speed * 0.42 + speed * 2.5;
    this.vx = dirx * speed * 0.7; this.vz = dirz * speed * 0.7; this.vy = Math.min(6, speed * 0.35);
    this.damage(dmg, culprit, 'vehicle'); if (!this.dead) { this.setState('down'); this.downT = 2 + Math.random() * 2; }
    G.audio.punch(dist(this.pos.x, this.pos.z, G.camera.position.x, G.camera.position.z));
  }
  // ---- ruch ----
  moveTo(tx, tz, speed, dt, stopDist = 0.3) {
    const dx = tx - this.pos.x, dz = tz - this.pos.z; const d = Math.hypot(dx, dz);
    if (d < stopDist) { this.speed = 0; return true; }
    const th = Math.atan2(dx, dz); this.h += angDiff(this.h, th) * Math.min(1, dt * 8);
    const sp = Math.min(speed, d / Math.max(dt, 0.001)); this.pos.x += Math.sin(this.h) * sp * dt; this.pos.z += Math.cos(this.h) * sp * dt; this.speed = sp; return false;
  }
  followWalk(dt, speed) {
    const gr = G.world.graph; if (!this.edge) { this.attachToGraph(); if (!this.edge) return; }
    const e = this.edge; const lat = this.lat ?? (e.drive ? e.w / 2 + 1.25 : 0);
    this.s += speed * dt;
    if (this.s >= e.len) {
      const node = this.dir > 0 ? e.b : e.a; const goal = this.goal ? [this.goal.door.x, this.goal.door.z] : null;
      const nx = gr.nextEdge(e, node, false, Math.random, goal); this.edge = nx.edge; this.dir = nx.dir; this.s = 0; this.lat = nx.edge.drive ? nx.edge.w / 2 + 1.25 : 0;
      if (this.edge.t === 'primary' && !gr.nodes[node].edges.some((id) => !gr.edges[id].drive) && Math.random() < 0.3) this.side = -this.side;
    }
    const p = gr.pointAt(this.edge, Math.min(this.edge.len, this.s + 1.2), this.dir, lat * this.side, this._pp || (this._pp = {}));
    this.moveTo(p.x, p.z, speed, dt, 0.05); this.speed = speed;
  }
  attachToGraph() { const ne = G.world.graph.nearest(this.pos.x, this.pos.z, 120, (e) => e.t !== 'motorway' && e.t !== 'track'); if (!ne) return; this.edge = ne.edge; this.dir = Math.random() < 0.5 ? 1 : -1; this.s = this.dir > 0 ? ne.s : ne.edge.len - ne.s; this.lat = ne.edge.drive ? ne.edge.w / 2 + 1.25 : 0; const side = ((this.pos.x - ne.x) * -ne.edge.pts[1] + 0); this.side = Math.random() < 0.5 ? 1 : -1; }
}

export class PedManager {
  constructor() {
    this.peds = []; G.peds = this.peds; this.grid = new PointGrid(8); this.inside = []; this.spawnT = 0; this.q = [];
    this.bubbles = []; const layer = document.getElementById('bubbles');
    for (let i = 0; i < 14; i++) { const d = document.createElement('div'); d.className = 'bubble'; layer.appendChild(d); this.bubbles.push(d); }
    G.peds_onDeath = (p, a, k) => this.onDeath(p, a, k);
    this.destinations = [];
  }
  setupDestinations() {
    const P = G.world.places; const d = this.destinations;
    const add = (k, w) => { if (P[k] && P[k].door) d.push({ key: k, place: P[k], w }); };
    add('biedronka', 5); add('dino', 4); add('zabka', 4); add('church', 2); add('post', 1); add('clinic', 1.5); add('fastfood', 2); add('rynek', 2); add('station', 1.5); add('school', 1); add('fuel', 1); add('townhall', 1); add('lidl', 2);
  }
  pickDest() { let tot = 0; for (const d of this.destinations) tot += d.w; let r = Math.random() * tot; for (const d of this.destinations) { r -= d.w; if (r <= 0) return d.place; } return null; }
  targetCount() { const h = G.sky.time; const night = h < 6 || h > 22 ? 0.35 : h < 7 || h > 20 ? 0.65 : 1; const rain = 1 - G.sky.cur.rain * 0.55; return Math.round((G.settings.pedDensity || 34) * night * rain); }
  spawnCivilian(near = null) {
    const pl = G.player.pos; const gr = G.world.graph;
    let x, z, e, s;
    for (let tries = 0; tries < 8; tries++) {
      const a = Math.random() * Math.PI * 2; const r = near ? 3 : rr(45, 120); const cx = (near ? near.x : pl.x) + Math.cos(a) * r, cz = (near ? near.z : pl.z) + Math.sin(a) * r;
      const ne = gr.nearest(cx, cz, 50, (q) => q.t !== 'motorway' && q.t !== 'track' && (q.drive ? G.world.builtUp[q.id] : true)); if (!ne) continue;
      const side = Math.random() < 0.5 ? 1 : -1; const lat = ne.edge.drive ? ne.edge.w / 2 + 1.25 : 0; const p = gr.pointAt(ne.edge, ne.s, 1, lat * side);
      if (!near && this.visible(p.x, p.z) && dist(p.x, p.z, pl.x, pl.z) < 70) continue; if (G.world.insideBuilding(p.x, p.z)) continue;
      x = p.x; z = p.z; e = ne; s = side; break;
    }
    if (x === undefined) return null;
    const h = G.sky.time; const r = Math.random();
    let type = 'civil'; if (h > 6 && h < 14 && r < 0.3) type = 'elder'; else if (r < 0.16) type = 'elder'; else if ((h > 20 || h < 4) && r < 0.4) type = 'dres'; else if (r < 0.22) type = 'dres'; else if (r < 0.26) type = 'worker';
    const ped = new Ped(randomLook(type), x, z, 'civil'); ped.edge = e.edge; ped.dir = Math.random() < 0.5 ? 1 : -1; ped.s = ped.dir > 0 ? e.s : e.edge.len - e.s; ped.side = s; ped.lat = e.edge.drive ? e.edge.w / 2 + 1.25 : 0;
    if (Math.random() < 0.55) ped.goal = this.pickDest();
    this.peds.push(ped); return ped;
  }
  visible(x, z) { const c = G.camera; const dx = x - c.position.x, dz = z - c.position.z; const f = c.getWorldDirection(this._v || (this._v = new THREE.Vector3())); const d = Math.hypot(dx, dz); return (dx * f.x + dz * f.z) / (d || 1) > 0.45; }
  add(ped) { this.peds.push(ped); return ped; }
  spawn(look, x, z, role = 'civil') { const p = new Ped(look, x, z, role); this.peds.push(p); return p; }
  onDeath(p, attacker, kind) {
    if (p.role === 'civil' || p.role === 'gang' || p.role === 'goon') { if (Math.random() < 0.7) G.economy.dropMoney(p.pos.x, p.pos.z, ri(5, p.role === 'civil' ? 60 : 150)); }
    if (p.weapon && p.weapon !== 'bat' && p.role !== 'police' && Math.random() < 0.6) G.economy.dropWeapon(p.pos.x + 0.5, p.pos.z, p.weapon, p.weapon === 'pistol' ? 12 : 30);
    if (attacker && attacker.isPlayer) {
      G.player.stats.kills++;
      if (p.role === 'police') { G.police.crime('copKill', p.pos.x, p.pos.z); G.economy.rep('policja', -15); }
      else { G.police.crime('murder', p.pos.x, p.pos.z, p); if (p.role === 'civil') G.economy.rep('mieszkancy', -6); if (p.faction) G.economy.rep(p.faction, -8); }
    }
    emit('death', p.pos.x, p.pos.z, { ped: p });
    if (p.onDeath) p.onDeath(attacker);
  }
  // Zgłoszenie przestępstwa przez świadków
  witnesses(x, z, crime) {
    const out = []; for (const p of this.peds) { if (p.dead || p.role !== 'civil' || p.vehicle) continue; const d = dist(p.pos.x, p.pos.z, x, z); if (d > 40) continue; if (!G.world.lineOfSight(p.pos.x, p.pos.z, x, z, 1.6)) continue; out.push(p); }
    return out;
  }
  update(dt) {
    const pl = G.player; const pp = pl.pos;
    // spawn / despawn
    this.spawnT -= dt; const tgt = this.targetCount(); let civ = 0; for (const p of this.peds) if (p.role === 'civil' && !p.persist) civ++;
    if (this.spawnT <= 0 && civ < tgt) { this.spawnT = 0.15; this.spawnCivilian(); }
    // wyjścia ze sklepów
    for (let i = this.inside.length - 1; i >= 0; i--) { const it = this.inside[i]; if (G.time > it.exitAt) { this.inside.splice(i, 1); if (dist(it.place.door.x, it.place.door.z, pp.x, pp.z) < 140 && civ < tgt + 6) { const p = new Ped(it.look, it.place.door.x, it.place.door.z, 'civil'); p.h = Math.atan2(it.place.door.nx, it.place.door.nz); p.goal = Math.random() < 0.4 ? this.pickDest() : null; p.attachToGraph(); this.peds.push(p); p.talk(pick(['No, zakupy zrobione.', 'Ale kolejka była…', 'Znowu wszystko droższe.', '']), 2); } } }
    this.grid.clear(); for (const p of this.peds) if (!p.dead) this.grid.insert(p, p.pos.x, p.pos.z);
    const night = G.sky.nightF;
    for (let i = this.peds.length - 1; i >= 0; i--) {
      const p = this.peds[i]; if (p.removed) { this.peds.splice(i, 1); continue; }
      const d2p = dist(p.pos.x, p.pos.z, pp.x, pp.z);
      if (!p.persist && (d2p > 190 || (p.dead && p.deadT > 40)) && !(p.dead && d2p < 40)) { p.remove(); this.peds.splice(i, 1); continue; }
      p.stateT += dt; p.sayT -= dt; p.cool -= dt; p.talkCD -= dt;
      if (p.vehicle) { // pasażer/kierowca – pozycja w pojeździe
        const sp = p.vehicle.seatPos(); p.pos.set(sp.x, 0, sp.z); p.h = p.vehicle.h; p.human.animate(dt, p.vehicle.bike ? 'moto' : 'drive', 0); p.mesh.position.set(sp.x, sp.y, sp.z); p.mesh.rotation.y = p.h; p.mesh.visible = d2p < 140; continue;
      }
      if (d2p > 150 && !p.persist) { p.mesh.visible = false; continue; } // poza zasięgiem – uśpiony
      p.mesh.visible = true;
      this.react(p);
      if (p.script && !p.dead && p.script(dt) === true) { /* obsłużone przez skrypt misji */ }
      else this.think(p, dt, night);
      // fizyka: odrzut / grawitacja
      if (Math.abs(p.vx) + Math.abs(p.vz) > 0.01) { p.pos.x += p.vx * dt; p.pos.z += p.vz * dt; const k = Math.exp(-(p.state === 'down' || p.dead ? 2.5 : 6) * dt); p.vx *= k; p.vz *= k; }
      if (p.y > 0 || p.vy > 0) { p.vy -= 18 * dt; p.y += p.vy * dt; if (p.y < 0) { p.y = 0; p.vy = 0; } }
      if (!p.dead) { G.world.collideCircle(p.pos, p.radius, 0.5); this.separate(p); }
      // kolizje z pojazdami
      this.vehicleHits(p);
      p.human.animate(dt, p.anim, p.speed, { aim: p.aiming, melee: p.weapon === 'bat' ? 'bat' : null, twoHand: p.weapon === 'smg' || p.weapon === 'shotgun' });
      p.mesh.position.set(p.pos.x, p.y, p.pos.z); p.mesh.rotation.y = p.h;
    }
    this.updateBubbles();
  }
  separate(p) {
    const near = this.grid.query(p.pos.x, p.pos.z, 1.2, this.q);
    for (const o of near) { if (o === p || o.dead || o.vehicle) continue; const dx = p.pos.x - o.pos.x, dz = p.pos.z - o.pos.z; const d2 = dx * dx + dz * dz; if (d2 < 0.36 && d2 > 1e-6) { const d = Math.sqrt(d2); const push = (0.6 - d) * 0.5; p.pos.x += (dx / d) * push; p.pos.z += (dz / d) * push; } }
    // gracz
    const pl = G.player; if (!pl.vehicle && !pl.dead) { const dx = p.pos.x - pl.pos.x, dz = p.pos.z - pl.pos.z; const d2 = dx * dx + dz * dz; if (d2 < 0.42 && d2 > 1e-6) { const d = Math.sqrt(d2); const push = 0.65 - d; p.pos.x += (dx / d) * push * 0.6; pl.pos.x -= (dx / d) * push * 0.4; p.pos.z += (dz / d) * push * 0.6; pl.pos.z -= (dz / d) * push * 0.4; } }
  }
  vehicleHits(p) {
    for (const v of G.vehicles) {
      if (v.removed) continue; const sp = v.speed; const dx = p.pos.x - v.pos.x, dz = p.pos.z - v.pos.z; if (dx * dx + dz * dz > 49) continue;
      const sh = Math.sin(v.h), ch = Math.cos(v.h); const lz = dx * sh + dz * ch, lx = dx * ch - dz * sh; const hw = v.T.W / 2 + p.radius, hl = v.T.L / 2 + p.radius;
      if (Math.abs(lx) < hw && Math.abs(lz) < hl) {
        if (p.dead) { const px = hw - Math.abs(lx), pz = hl - Math.abs(lz); if (px < pz) { const s = Math.sign(lx) * px; p.pos.x += s * ch; p.pos.z -= s * sh; } else { const s = Math.sign(lz) * pz; p.pos.x += s * sh; p.pos.z += s * ch; } continue; }
        if (sp > 3.5) { const vx = v.vx / sp, vz = v.vz / sp; const culprit = v.driver; p.knockdown(sp, culprit, vx, vz); v.vx *= 0.93; v.vz *= 0.93; v.damage(sp * 0.8, 'ped');
          if (culprit && culprit.isPlayer) { G.police.crime(p.dead ? 'roadkill' : 'hitPed', p.pos.x, p.pos.z, p); if (p.role === 'police') G.police.crime('copAssault', p.pos.x, p.pos.z); }
          emit('pedHit', p.pos.x, p.pos.z, { ped: p });
        } else { // odepchnij
          const px = hw - Math.abs(lx), pz = hl - Math.abs(lz); if (px < pz) { const s = Math.sign(lx) * px; p.pos.x += s * ch; p.pos.z -= s * sh; } else { const s = Math.sign(lz) * pz; p.pos.x += s * sh; p.pos.z += s * ch; }
          if (sp > 1 && p.role === 'civil' && p.sayT <= 0 && Math.random() < 0.05) p.talk(pick(CHAT.hornReply), 2);
        }
      }
    }
  }
  react(p) {
    if (p.dead || p.role === 'mission' && p.noReact) return;
    for (let i = G.events.length - 1; i >= 0; i--) {
      const e = G.events[i]; if (e.t <= p.lastEvt) break;
      const d = dist(e.x, e.z, p.pos.x, p.pos.z);
      if (p.role === 'civil') {
        if ((e.type === 'gunshot' && d < 55) || (e.type === 'explosion' && d < 90) || (e.type === 'death' && d < 18) || (e.type === 'aim' && e.target === p)) { if (p.state !== 'flee' && p.state !== 'cower' && p.state !== 'down') p.flee(e); else p.threat = { x: e.x, z: e.z }; }
        else if ((e.type === 'fight' || e.type === 'pedHit' || e.type === 'crash') && d < 22 && p.state === 'walk' && Math.random() < 0.6) { p.setState('watch'); p.threat = { x: e.x, z: e.z }; if (Math.random() < 0.4) p.talk(pick(['Co tu się dzieje?!', 'Widziałeś to?', 'O matko…', 'Trzeba dzwonić po pogotowie!']), 2.5); }
      } else if (p.role === 'gang' || p.role === 'goon') {
        if (e.type === 'gunshot' && d < 40 && e.shooter && e.shooter.isPlayer && p.faction && G.economy.repOf(p.faction) < 10) { p.hostile = true; p.target = G.player; p.setState(p.weapon && p.weapon !== 'bat' ? 'shoot' : 'fight'); }
      }
    }
    p.lastEvt = G.time;
  }
  think(p, dt, night) {
    const pl = G.player; const pp = pl.pos;
    if (p.dead) { p.anim = 'dead'; p.deadT += dt; p.speed = 0; return; }
    if (p.role === 'police') return G.police.thinkCop(p, dt);
    if ((p.role === 'gang' || p.role === 'goon') && this.thinkGang(p, dt)) return;
    switch (p.state) {
      case 'walk': {
        p.anim = 'walk'; const sp = p.walkSpeed * (G.sky.cur.rain > 0.5 ? 1.35 : 1); p.followWalk(dt, sp);
        if (p.goal && p.goal.door && dist2(p.pos.x, p.pos.z, p.goal.door.x, p.goal.door.z) < 22 * 22) p.setState('goto');
        // rozmowy
        if (p.talkCD <= 0) {
          p.talkCD = 6 + Math.random() * 10; const near = this.grid.query(p.pos.x, p.pos.z, 2.6, this.q);
          for (const o of near) if (o !== p && o.state === 'walk' && o.role === 'civil' && o.talkCD < 3 && !o.dead && Math.random() < 0.55) { this.startTalk(p, o); break; }
          // powitanie gracza
          if (p.state === 'walk' && !pl.vehicle && dist(p.pos.x, p.pos.z, pp.x, pp.z) < 3.5 && Math.random() < 0.5) { const rep = G.economy.repOf('mieszkancy'); p.talk(rep > 40 ? pick(CHAT.greetGood) : rep < -30 ? pick(CHAT.greetBad) : pick(CHAT.greet), 2.5); }
        }
        if (Math.random() < dt * 0.01) { p.setState('idle'); p.wanderT = 2 + Math.random() * 5; }
        break;
      }
      case 'idle': p.anim = 'idle'; p.speed = 0; if (p.stateT > (p.wanderT || 3)) p.setState('walk'); break;
      case 'goto': {
        p.anim = 'walk'; const d = p.goal.door; if (p.moveTo(d.x, d.z, p.walkSpeed, dt, 0.6) || p.stateT > 40) { // wejście do środka
          if (dist(d.x, d.z, pp.x, pp.z) < 200 && !p.persist) { this.inside.push({ place: p.goal, look: p.look, exitAt: G.time + 20 + Math.random() * 60 }); p.remove(); }
          else { p.goal = null; p.setState('walk'); }
        }
        break;
      }
      case 'talk': {
        p.anim = 'talk'; p.speed = 0; const o = p.partner; if (!o || o.dead || o.state !== 'talk') { p.setState('walk'); break; }
        p.h += angDiff(p.h, Math.atan2(o.pos.x - p.pos.x, o.pos.z - p.pos.z)) * Math.min(1, dt * 5);
        if (p.convo && p.convoLead) { p.convoT -= dt; if (p.convoT <= 0) { const line = p.convo[p.convoI]; if (line == null) { p.setState('walk'); o.setState('walk'); p.talkCD = o.talkCD = 25; break; } const sp = p.convoI % 2 === 0 ? p : o; sp.talk(line, 3.2); p.convoI++; p.convoT = 3.4; } }
        if (p.stateT > 30) p.setState('walk');
        break;
      }
      case 'watch': { p.anim = 'idle'; p.speed = 0; if (p.threat) p.h += angDiff(p.h, Math.atan2(p.threat.x - p.pos.x, p.threat.z - p.pos.z)) * Math.min(1, dt * 4); if (p.stateT > 5 + Math.random()) p.setState('walk'); break; }
      case 'flee': {
        p.anim = 'run'; const t = p.threat || pp; let ax = p.pos.x - t.x, az = p.pos.z - t.z; const l = Math.hypot(ax, az) || 1; ax /= l; az /= l;
        if (!p.fleeDir || p.stateT % 1.5 < dt) { const j = (Math.random() - 0.5) * 1.2; p.fleeDir = [ax * Math.cos(j) - az * Math.sin(j), ax * Math.sin(j) + az * Math.cos(j)]; }
        p.moveTo(p.pos.x + p.fleeDir[0] * 5, p.pos.z + p.fleeDir[1] * 5, p.look.type === 'elder' ? 2.6 : 5.2, dt, 0);
        if (p.stateT > 9 && dist(p.pos.x, p.pos.z, t.x, t.z) > 45) { p.fear = 0; p.edge = null; p.setState('walk'); }
        break;
      }
      case 'cower': p.anim = 'cower'; p.speed = 0; if (p.stateT > 7 + p.brave * 5) { if (dist(p.pos.x, p.pos.z, pp.x, pp.z) < 15) p.flee(pp); else { p.edge = null; p.setState('walk'); } } break;
      case 'hands': p.anim = 'hands'; p.speed = 0; p.h += angDiff(p.h, Math.atan2(pp.x - p.pos.x, pp.z - p.pos.z)) * Math.min(1, dt * 4); if (p.stateT > 4) p.flee(pp); break;
      case 'down': p.anim = 'dead'; p.speed = 0; p.downT -= dt; if (p.downT <= 0) { p.human.deadT = 0; p.human.body.rotation.x = 0; p.flee(pp); } break;
      case 'fight': this.fight(p, dt); break;
      case 'phone': p.anim = 'idle'; p.speed = 0; p.human.armR.rotation.x = -2.4; p.callT -= dt; if (p.callT <= 0) { G.police.report(p.crime, p); p.talk('Policja już jedzie!', 2); p.flee(pp); } break;
      default: p.setState('walk');
    }
  }
  startTalk(a, b) {
    a.setState('talk'); b.setState('talk'); a.partner = b; b.partner = a; a.convoLead = true; b.convoLead = false;
    const w = G.sky.cur; let pool = CHAT.generic; const r = Math.random();
    if (w.storm > 0.5 && r < 0.6) pool = CHAT.storm; else if (w.rain > 0.4 && r < 0.5) pool = CHAT.rain; else if (G.sky.nightF > 0.6 && r < 0.4) pool = CHAT.night; else if (G.news.length && G.time - G.news[0].t < 300 && r < 0.55) pool = CHAT.crime; else if (G.missions && G.missions.progress >= 4 && r < 0.3) pool = CHAT.corruption;
    a.convo = pick(pool).slice(); a.convo.push(null); a.convoI = 0; a.convoT = 0.3;
  }
  fight(p, dt) {
    const t = p.target; if (!t || (t.dead) || (t.isPlayer && (G.player.vehicle || G.player.dead))) { p.hostile = p.role !== 'civil' && p.hostile; p.setState(p.role === 'civil' ? 'walk' : 'idle'); return; }
    const d = dist(p.pos.x, p.pos.z, t.pos.x, t.pos.z);
    if (d > 1.15) { p.anim = 'run'; p.moveTo(t.pos.x, t.pos.z, 5.0, dt, 1.0); }
    else { p.anim = 'idle'; p.speed = 0; p.h += angDiff(p.h, Math.atan2(t.pos.x - p.pos.x, t.pos.z - p.pos.z)) * Math.min(1, dt * 8); if (p.cool <= 0) { p.cool = 0.9 + Math.random() * 0.5; p.human.punch(); const dmg = p.weapon === 'bat' ? 14 : 6 + Math.random() * 5; setTimeout(() => { if (!p.dead && dist(p.pos.x, p.pos.z, t.pos.x, t.pos.z) < 1.6) { t.damage(dmg, p, 'melee', [(t.pos.x - p.pos.x) / Math.max(d, 0.1), (t.pos.z - p.pos.z) / Math.max(d, 0.1)]); G.audio.punch(dist(p.pos.x, p.pos.z, G.camera.position.x, G.camera.position.z)); emit('fight', p.pos.x, p.pos.z); } }, 180); } }
    if (p.stateT > 30 && d > 25) p.setState(p.role === 'civil' ? 'walk' : 'idle');
  }
  // gangi i zbiry – zwraca true, jeśli obsłużone
  thinkGang(p, dt) {
    const pl = G.player; const d = dist(p.pos.x, p.pos.z, pl.pos.x, pl.pos.z);
    if (!p.hostile && p.faction && !pl.dead) { const rep = G.economy.repOf(p.faction); if (rep < -40 && d < 18 && G.world.lineOfSight(p.pos.x, p.pos.z, pl.pos.x, pl.pos.z)) { p.hostile = true; p.target = pl; p.talk(pick(CHAT.gang), 2.5, '#ffb0b0'); } }
    if (p.hostile && p.target) {
      if (p.target.dead || (p.target.isPlayer && pl.dead)) { p.hostile = false; p.setState('idle'); return true; }
      if (p.weapon && p.weapon !== 'bat') { this.shooter(p, dt); return true; }
      p.setState('fight'); this.fight(p, dt); return true;
    }
    if (p.state === 'walk' && p.home) { p.anim = 'walk'; if (p.moveTo(p.home.x, p.home.z, 1.3, dt, 1.5)) p.setState('idle'); return true; }
    if (p.state === 'idle' || p.state === 'hang') { p.anim = Math.floor(G.time / 4 + p.id) % 3 === 0 ? 'talk' : 'idle'; p.speed = 0; if (d < 6 && !pl.vehicle) p.h += angDiff(p.h, Math.atan2(pl.pos.x - p.pos.x, pl.pos.z - p.pos.z)) * Math.min(1, dt * 3); if (d < 4 && p.sayT < -6 && Math.random() < 0.02) { const rep = p.faction ? G.economy.repOf(p.faction) : 0; p.talk(rep > 20 ? pick(CHAT.gangFriendly) : pick(CHAT.gang), 2.5); } if (p.home && dist(p.pos.x, p.pos.z, p.home.x, p.home.z) > 4) p.setState('walk'); return true; }
    return false;
  }
  shooter(p, dt) {
    const t = p.target; const d = dist(p.pos.x, p.pos.z, t.pos.x, t.pos.z); const los = G.world.lineOfSight(p.pos.x, p.pos.z, t.pos.x, t.pos.z, 1.4);
    p.h += angDiff(p.h, Math.atan2(t.pos.x - p.pos.x, t.pos.z - p.pos.z)) * Math.min(1, dt * 6);
    if (d > 22 || !los) { p.anim = 'run'; p.aiming = false; p.moveTo(t.pos.x, t.pos.z, 4.6, dt, 3); }
    else if (d < 4 && p.role !== 'police') { p.anim = 'run'; p.aiming = true; const ax = p.pos.x - t.pos.x, az = p.pos.z - t.pos.z; const l = Math.hypot(ax, az) || 1; p.moveTo(p.pos.x + (ax / l) * 3 + az / l, p.pos.z + (az / l) * 3 - ax / l, 2.5, dt, 0); }
    else { p.anim = 'idle'; p.speed = 0; p.aiming = true; }
    if (p.aiming && los && d < 35 && p.cool <= 0) { const rate = p.weapon === 'smg' ? 0.14 : p.weapon === 'shotgun' ? 1.2 : 0.75; p.cool = rate * (p.burst > 0 ? 1 : 2.5 + Math.random() * 2); p.burst = (p.burst || 0) > 0 ? p.burst - 1 : (p.weapon === 'smg' ? 6 : 2); G.combat.npcShoot(p, t); }
  }
  updateBubbles() {
    const cam = G.camera; const W = innerWidth, H = innerHeight; const list = [];
    for (const p of this.peds) { if (p.sayT > 0 && p.say && !p.dead && p.mesh.visible) { const d = dist(p.pos.x, p.pos.z, cam.position.x, cam.position.z); if (d < 26) list.push([d, p]); } }
    list.sort((a, b) => a[0] - b[0]); const v = this._bv || (this._bv = new THREE.Vector3());
    for (let i = 0; i < this.bubbles.length; i++) {
      const el = this.bubbles[i]; const it = list[i]; if (!it) { if (el.style.display !== 'none') el.style.display = 'none'; continue; }
      const p = it[1]; v.set(p.pos.x, p.y + (p.vehicle ? 1.6 : 2.15) * p.look.scale, p.pos.z).project(cam);
      if (v.z > 1 || v.x < -1.1 || v.x > 1.1) { el.style.display = 'none'; continue; }
      el.style.display = 'block'; if (el._t !== p.say) { el.textContent = p.say; el._t = p.say; } el.style.color = p.sayCol;
      el.style.transform = `translate(-50%,-100%) translate(${((v.x + 1) / 2) * W}px, ${((1 - v.y) / 2) * H}px) scale(${clamp(1.25 - it[0] / 30, 0.55, 1.1)})`; el.style.opacity = clamp(p.sayT * 2, 0, 1);
    }
  }
}
