// Gracz: chodzenie, bieganie, skok, walka, wsiadanie do pojazdów, kamera TPP
import * as THREE from 'three';
import { G, emit } from '../state.js';
import { Human } from './human.js';
import { WEAPONS } from '../systems/combat.js';
import { CHAT } from '../data/lines.js';
import { clamp, dist, angDiff, lerp, damp, pick } from '../util.js';

export const PLAYER_LOOK = { type: 'player', skin: '#e8b896', hair: '#3d2a1c', shirt: '#3a4a5a', pants: '#2a3a5a', shoes: '#f0f0f0', hairStyle: 'short', fem: false, scale: 1, width: 1.02, hat: null, stripes: false, jacket: '#2e3640' };

export class Player {
  constructor(x, z) {
    this.isPlayer = true; this.human = new Human(PLAYER_LOOK); this.mesh = this.human.root; G.scene.add(this.mesh);
    this.pos = new THREE.Vector3(x, 0, z); this.h = 0; this.y = 0; this.vy = 0; this.vx = 0; this.vz = 0; this.speed = 0; this.onGround = true;
    this.health = 100; this.maxHealth = 100; this.armor = 0; this.money = 350; this.dead = false; this.stamina = 1; this.lastHurt = -99;
    this.weapons = { fists: { ammo: Infinity, mag: Infinity } }; this.order = ['fists', 'bat', 'pistol', 'smg', 'shotgun', 'camera']; this.weaponKey = 'fists'; this.cool = 0; this.recoil = 0;
    this.vehicle = null; this.lastVehicle = null; this.aiming = false; this.moving = false; this.enterT = 0; this.enterTarget = null;
    this.stats = { kills: 0, distance: 0, driven: 0, carsStolen: 0, maxWanted: 0, busted: 0, wasted: 0, missions: 0, jobs: 0, earned: 0, timePlayed: 0 };
    this.camYaw = Math.PI; this.camPitch = 0.25; this.camDist = 4.2; this.camMode = 0; this.lookT = 0; this.camPos = new THREE.Vector3(x, 3, z + 5); this.radius = 0.32; this.difficulty = 1;
    this.energyT = 0; this.respawnAt = null;
  }
  get weapon() { return WEAPONS[this.weaponKey]; }
  get alive() { return !this.dead; }
  get ammoInfo() { const w = this.weapons[this.weaponKey]; return w; }
  giveWeapon(k, ammo = 0) { if (!this.weapons[k]) this.weapons[k] = { ammo: 0, mag: 0 }; const w = this.weapons[k]; const def = WEAPONS[k]; if (def.gun) { w.ammo += ammo; if (w.mag === 0) this.reload(k); } this.weaponKey = k; this.human.setWeapon(k); }
  reload(k = this.weaponKey) { const w = this.weapons[k]; const def = WEAPONS[k]; if (!def.gun) return; const need = def.mag - w.mag; const take = Math.min(need, w.ammo); w.mag += take; w.ammo -= take; if (take > 0 && k === this.weaponKey) { this.cool = 1.1; G.audio.tone(300, 0.05, { type: 'square', vol: 0.05 }); G.audio.tone(500, 0.05, { type: 'square', vol: 0.05, delay: 0.6 }); } }
  cycleWeapon(dir) { const keys = this.order.filter((k) => this.weapons[k]); let i = keys.indexOf(this.weaponKey); i = (i + dir + keys.length) % keys.length; this.weaponKey = keys[i]; this.human.setWeapon(this.vehicle ? null : this.weaponKey); G.hud.weaponPopup(); }
  heal(n) { this.health = Math.min(this.maxHealth, this.health + n); }
  damage(amount, attacker, kind = 'melee') {
    if (this.dead || this.godMode) return; if (this.armor > 0 && kind !== 'fall') { const a = Math.min(this.armor, amount * 0.75); this.armor -= a; amount -= a; }
    this.health -= amount; this.lastHurt = G.time; G.hud.hurt(amount); if (kind === 'bullet') G.camShake = Math.max(G.camShake || 0, 0.15);
    if (this.health <= 0) { this.health = 0; this.die(); }
  }
  die() { this.dead = true; this.deadT = 0; if (this.vehicle) this.exitVehicle(true); G.hud.bigMessage('NIE ŻYJESZ', 'Szpital w Kluczborku odesłał cię do domu. Rachunek: 300 zł', 'red'); this.stats.wasted++; G.audio.failJingle(); if (G.missions.active) G.missions.fail('Zginąłeś.'); this.respawnAt = { place: 'clinic', fee: 300, t: 5 }; }
  busted() { if (this.dead) return; this.dead = true; this.deadT = 0; this.wasBusted = true; if (this.vehicle) this.exitVehicle(true); G.hud.bigMessage('ZATRZYMANY', 'Mandat i konfiskata broni. Do zobaczenia na komisariacie.', 'blue'); this.stats.busted++; G.audio.failJingle(); if (G.missions.active) G.missions.fail('Zostałeś zatrzymany.'); this.respawnAt = { place: 'police', fee: Math.max(200, Math.round(this.money * 0.08)), t: 5, busted: true }; }
  respawn() {
    const r = this.respawnAt; this.respawnAt = null; const pl = G.world.places[r.place] || G.world.places.rynek; const d = pl.door || pl;
    this.money = Math.max(0, this.money - r.fee); if (r.busted) { for (const k of ['pistol', 'smg', 'shotgun']) delete this.weapons[k]; this.weaponKey = 'fists'; this.human.setWeapon(null); }
    this.pos.set(d.x + (d.nx || 0) * 1.5, 0, d.z + (d.nz || 0) * 1.5); this.y = 0; this.health = this.maxHealth; this.armor = 0; this.dead = false; this.wasBusted = false; this.human.deadT = 0; this.human.body.rotation.x = 0; this.human.body.position.y = 0;
    G.police.setLevel(0); G.police.level = 0; G.sky.time = (G.sky.time + 5) % 24; G.hud.bigMessage(null);
    this.camYaw = Math.atan2(-(d.nx || 0), -(d.nz || 1)) + Math.PI;
  }
  // ---------------- Pojazdy ----------------
  tryEnterVehicle() {
    let best = null, bd = 9; for (const v of G.vehicles) { if (v.wrecked && v.health <= 0 && v.burnT > 0) continue; for (const side of [1, -1]) { const dp = v.doorPos(side); const d = (dp.x - this.pos.x) ** 2 + (dp.z - this.pos.z) ** 2; if (d < bd) { bd = d; best = { v, side }; } } const dc = (v.pos.x - this.pos.x) ** 2 + (v.pos.z - this.pos.z) ** 2; if (dc < bd * 0.8 && dc < (v.T.L / 2 + 1) ** 2) { bd = dc; best = { v, side: 1 }; } }
    if (!best) return false; const v = best.v; if (v.wrecked) { G.hud.notify('Ten wrak już nie pojedzie.', 'warn'); return true; }
    this.enterTarget = best; this.enterT = 0; return true;
  }
  updateEntering(dt) {
    const { v, side } = this.enterTarget; const dp = v.doorPos(side); const d = dist(this.pos.x, this.pos.z, dp.x, dp.z);
    if (v.removed || v.speed > 6) { this.enterTarget = null; return; }
    if (d > 0.6 && this.enterT < 3) { const th = Math.atan2(dp.x - this.pos.x, dp.z - this.pos.z); this.h += angDiff(this.h, th) * Math.min(1, dt * 10); const sp = Math.min(4.5, d * 5); this.pos.x += Math.sin(th) * sp * dt; this.pos.z += Math.cos(th) * sp * dt; this.enterT += dt; this.human.animate(dt, 'run', sp); return; }
    this.enterT += dt; this.h += angDiff(this.h, v.h + Math.PI / 2 * -side) * Math.min(1, dt * 8);
    // właściciel w środku → wyciągnięcie (porwanie)
    if (v.driver && !v.driver.isPlayer) {
      const drv = v.driver; if (drv.role === 'police' && G.police.level === 0) G.police.setLevel(2, 'atak na radiowóz');
      v.driver = null; drv.vehicle = null; const op = v.doorPos(1); drv.pos.set(op.x + Math.cos(v.h) * 0.8, 0, op.z - Math.sin(v.h) * 0.8); drv.mesh.visible = true; drv.vx = Math.cos(v.h) * 3; drv.vz = -Math.sin(v.h) * 3;
      if (drv.role === 'civil') { if (drv.brave > 0.82) { drv.setState('fight'); drv.target = this; drv.talk(pick(CHAT.angry), 2); } else { drv.flee(this.pos); drv.talk(pick(CHAT.carjack), 2.5); } }
      for (const p of v.passengers) { if (p.isPlayer) continue; p.vehicle = null; const op2 = v.doorPos(-1); p.pos.set(op2.x, 0, op2.z); p.mesh.visible = true; if (p.role === 'civil') p.flee(this.pos); else { p.hostile = true; p.target = this; p.setState('chase'); } } v.passengers.length = 0;
      G.police.crime('carjack', v.pos.x, v.pos.z, drv); G.economy.rep('mieszkancy', -2); this.stats.carsStolen++; emit('fight', v.pos.x, v.pos.z);
    } else if (v.locked && !v.ownedByPlayer && !v.missionUnlocked) {
      if (this.enterT < 1.6) { this.human.animate(dt, 'idle', 0); this.human.armR.rotation.x = -1.2 + Math.sin(this.enterT * 20) * 0.2; if (!this._breakNote) { this._breakNote = true; G.hud.notify('Włamujesz się do auta…', 'warn'); } return; }
      this._breakNote = false; v.locked = false; if (Math.random() < 0.45) { v.alarm = 10; G.audio.alarm(0); G.hud.notify('Alarm samochodowy!', 'warn'); G.police.crime('theft', v.pos.x, v.pos.z); }
      else if (Math.random() < 0.4) G.police.crime('theft', v.pos.x, v.pos.z); this.stats.carsStolen++; G.economy.rep('mieszkancy', -1);
    }
    else if (!v.ownedByPlayer && !v.everStolen) { if (v.parked || v.copCar) this.stats.carsStolen++; if (v.T.police) G.police.crime('theft', v.pos.x, v.pos.z); }
    v.everStolen = true; this.enterTarget = null; this.enterVehicle(v);
  }
  enterVehicle(v) {
    this.vehicle = v; v.driver = this; v.parked = false; v.ai = null; v.pursuit = false; v.persist = true; v.patrol = false; if (v.spot) { v.spot.v = null; v.spot.taken = true; v.spot = null; }
    if (this.lastVehicle && this.lastVehicle !== v && !this.lastVehicle.ownedByPlayer && !this.lastVehicle.missionCar) this.lastVehicle.persist = false;
    this.lastVehicle = v; this.human.setWeapon(null); this.aiming = false;
    G.hud.vehiclePopup(v.T.name); if (G.audio.radio && G.settings.radioAuto && !v.T.police && !v.T.bike) { if (!G.audio.radio.on && G.audio.radio.station === 0) G.audio.radio.setStation(1 + Math.floor(Math.random() * 3)); else if (G.audio.radio.station) G.audio.radio.setStation(G.audio.radio.station); G.hud.radioPopup(); }
    this.camYaw = v.h + Math.PI; if (v.T.police) G.hud.notify('Radiowóz! [G] – syrena', 'info');
  }
  exitVehicle(force = false) {
    const v = this.vehicle; if (!v) return; if (!force && v.speed > 12) { // wyskok w biegu
      this.damage(15, null, 'fall'); G.hud.notify('Wyskoczyłeś w biegu!', 'warn');
    }
    v.driver = null; v.throttle = 0; v.steer = 0; v.handbrake = true; this.vehicle = null; v.siren = false;
    const dp = v.doorPos(1); let ok = !G.world.insideBuilding(dp.x, dp.z); let p = dp; if (!ok) { p = v.doorPos(-1); }
    this.pos.set(p.x, 0, p.z); this.h = v.h; this.y = 0; this.vx = v.vx * 0.5; this.vz = v.vz * 0.5;
    this.human.setWeapon(this.weaponKey); G.audio.engine(false, 0, 0); G.audio.hornOn(false);
    if (G.audio.radio && G.audio.radio.on) G.audio.radio.stop(); this.camYaw = v.h + Math.PI;
  }
  // ---------------- Aktualizacja ----------------
  update(dt) {
    const inp = G.input; const gp = inp.gp; this.stats.timePlayed += dt;
    if (this.dead) { this.deadT += dt; this.human.animate(dt, this.wasBusted ? 'hands' : 'dead', 0); this.mesh.position.set(this.pos.x, this.y, this.pos.z); if (this.deadT > 5 && this.respawnAt) this.respawn(); this.updateCamera(dt); return; }
    if (G.time - this.lastHurt > 8 && this.health < this.maxHealth * 0.5) this.health = Math.min(this.maxHealth * 0.5, this.health + dt * 1.2);
    this.cool -= dt; this.recoil = Math.max(0, this.recoil - dt * 3);
    // mysz / pad – kamera
    const sens = (G.settings.mouseSens || 1) * 0.0022; this.camYaw -= inp.mouse.dx * sens; this.camPitch = clamp(this.camPitch + inp.mouse.dy * sens * (G.settings.invertY ? -1 : 1), -0.55, 1.2);
    if (gp) { this.camYaw -= gp.rx * dt * 2.6; this.camPitch = clamp(this.camPitch + gp.ry * dt * 1.8, -0.55, 1.2); }
    if (Math.abs(inp.mouse.dx) + Math.abs(inp.mouse.dy) > 0 || (gp && Math.abs(gp.rx) + Math.abs(gp.ry) > 0)) this.lookT = 0; else this.lookT += dt;
    if (this.vehicle) this.updateDriving(dt); else if (this.enterTarget) this.updateEntering(dt); else this.updateOnFoot(dt);
    this.updateCamera(dt);
  }
  updateOnFoot(dt) {
    const inp = G.input; const gp = inp.gp;
    let mx = (inp.down('KeyD') || inp.down('ArrowRight') ? 1 : 0) - (inp.down('KeyA') || inp.down('ArrowLeft') ? 1 : 0); let mz = (inp.down('KeyW') || inp.down('ArrowUp') ? 1 : 0) - (inp.down('KeyS') || inp.down('ArrowDown') ? 1 : 0);
    if (gp) { if (Math.abs(gp.lx) > 0.1) mx = gp.lx; if (Math.abs(gp.ly) > 0.1) mz = -gp.ly; }
    const w = this.weapon; this.aiming = (inp.mouse.r || (gp && gp.lt > 0.4)) && !!(w.gun || w.special);
    const walk = inp.down('AltLeft') || inp.down('ControlLeft'); let sprint = (inp.down('ShiftLeft') || inp.down('ShiftRight') || (gp && gp.a)) && !this.aiming;
    const len = Math.hypot(mx, mz); this.moving = len > 0.1;
    if (sprint && this.moving) { this.stamina -= dt * (this.energyT > 0 ? 0.05 : 0.12); if (this.stamina <= 0) { this.stamina = 0; sprint = false; } } else this.stamina = Math.min(1, this.stamina + dt * 0.2);
    this.energyT -= dt;
    const maxSp = this.aiming ? 2.2 : walk ? 1.6 : sprint ? 7.4 : 4.6;
    let tvx = 0, tvz = 0;
    if (this.moving) {
      const fx = Math.sin(this.camYaw + Math.PI), fz = Math.cos(this.camYaw + Math.PI); const rx = -fz, rz = fx; // kierunek patrzenia kamery
      const dx = (fx * mz + rx * mx) / Math.max(1, len), dz = (fz * mz + rz * mx) / Math.max(1, len);
      tvx = dx * maxSp * Math.min(1, len); tvz = dz * maxSp * Math.min(1, len);
      if (!this.aiming) this.h += angDiff(this.h, Math.atan2(dx, dz)) * Math.min(1, dt * 12);
    }
    if (this.aiming || (this.cool > 0 && w.gun)) this.h += angDiff(this.h, this.camYaw + Math.PI) * Math.min(1, dt * 18);
    const acc = this.onGround ? 14 : 2; this.vx = damp(this.vx, tvx, acc, dt); this.vz = damp(this.vz, tvz, acc, dt);
    this.pos.x += this.vx * dt; this.pos.z += this.vz * dt; this.speed = Math.hypot(this.vx, this.vz); this.stats.distance += this.speed * dt;
    // skok
    if ((inp.hit('Space') || (gp && gp.hit.x)) && this.onGround) { this.vy = 5.2; this.onGround = false; }
    this.vy -= 16 * dt; this.y += this.vy * dt; if (this.y <= 0) { if (!this.onGround && this.vy < -12) this.damage((-this.vy - 12) * 6, null, 'fall'); this.y = 0; this.vy = 0; this.onGround = true; }
    // kolizje
    G.world.collideCircle(this.pos, this.radius, this.y + 0.5);
    for (const v of G.vehicles) { const dx = this.pos.x - v.pos.x, dz = this.pos.z - v.pos.z; if (dx * dx + dz * dz > 49) continue; const sh = Math.sin(v.h), ch = Math.cos(v.h); const lz = dx * sh + dz * ch, lx = dx * ch - dz * sh; const hw = v.T.W / 2 + this.radius, hl = v.T.L / 2 + this.radius;
      if (Math.abs(lx) < hw && Math.abs(lz) < hl && this.y < v.T.H) {
        if (this.y > v.T.H - 0.6 && this.vy <= 0) { this.y = v.T.H; this.vy = 0; this.onGround = true; continue; } // na dachu
        const sp = v.speed; if (sp > 4 && v.driver && !v.driver.isPlayer) { this.damage(sp * 3.5, v.driver, 'vehicle'); this.vx = v.vx * 0.8; this.vz = v.vz * 0.8; this.vy = 4; this.onGround = false; G.audio.punch(0); }
        const px = hw - Math.abs(lx), pz = hl - Math.abs(lz); if (px < pz) { const s = Math.sign(lx) * px; this.pos.x += s * ch; this.pos.z -= s * sh; } else { const s = Math.sign(lz) * pz; this.pos.x += s * sh; this.pos.z += s * ch; } } }
    if (this.y > 0 && this.onGround) { let on = false; for (const v of G.vehicles) { const dx = this.pos.x - v.pos.x, dz = this.pos.z - v.pos.z; const sh = Math.sin(v.h), ch = Math.cos(v.h); if (Math.abs(dx * ch - dz * sh) < v.T.W / 2 && Math.abs(dx * sh + dz * ch) < v.T.L / 2) { on = true; this.y = v.T.H; } } if (!on) this.onGround = false; }
    // atak
    const fire = inp.mouse.l || (gp && gp.rt > 0.4); const firePressed = inp.mouse.lp || (gp && gp.rt > 0.4 && !this._rtPrev); this._rtPrev = gp && gp.rt > 0.4;
    if (w.melee && firePressed && this.cool <= 0) { this.cool = w.rate; this.human.punch(); setTimeout(() => { if (!this.dead) G.combat.melee(this, w); }, 160); }
    if (w.gun && this.cool <= 0 && (w.auto ? fire : firePressed)) {
      const st = this.weapons[this.weaponKey]; if (st.mag > 0) { st.mag--; this.cool = w.rate; this.recoil = Math.min(1.5, this.recoil + (w.auto ? 0.25 : 0.6)); G.combat.playerShoot(w); this.camPitch -= 0.012 * (w.pellets ? 3 : 1); if (!this.aiming) this.h = this.camYaw + Math.PI; }
      else if (st.ammo > 0) this.reload(); else { G.audio.tone(180, 0.05, { type: 'square', vol: 0.06 }); this.cool = 0.4; }
    }
    if (w.special && firePressed && this.cool <= 0) { this.cool = 0.6; G.lastPhotoT = G.time; G.audio.camera(); G.hud.photoFlash(); }
    if (inp.hit('KeyR') && w.gun) this.reload();
    if (inp.mouse.wheel) this.cycleWeapon(inp.mouse.wheel > 0 ? 1 : -1);
    if (inp.hit('KeyQ') || (gp && gp.hit.lb)) this.cycleWeapon(-1); if (gp && gp.hit.rb) this.cycleWeapon(1);
    for (let i = 1; i <= 6; i++) if (inp.hit('Digit' + i)) { const k = this.order[i - 1]; if (this.weapons[k]) { this.weaponKey = k; this.human.setWeapon(k); G.hud.weaponPopup(); } }
    // celowanie w ludzi – reakcja
    if (this.aiming && Math.random() < 0.1) { const cam = G.camera; const d = cam.getWorldDirection(new THREE.Vector3()); for (const p of G.peds) { if (p.dead || p.vehicle) continue; const dx = p.pos.x - this.pos.x, dz = p.pos.z - this.pos.z; const dd = Math.hypot(dx, dz); if (dd > 25) continue; if ((dx * d.x + dz * d.z) / dd > 0.96) { if (p.role === 'civil') { if (p.state !== 'flee') { p.setState(Math.random() < 0.5 ? 'hands' : 'cower'); p.talk(pick(['Nie strzelaj!', 'Błagam!', 'Spokojnie, spokojnie!']), 2); } } else if (p.role === 'police' && G.police.level === 0) G.police.crime('aimCop', p.pos.x, p.pos.z); } } }
    // wsiadanie
    if (inp.hit('KeyF') || (gp && gp.hit.y)) this.tryEnterVehicle();
    // animacja
    const st = !this.onGround ? 'jump' : this.speed > 5.5 ? 'run' : this.speed > 0.4 ? 'walk' : 'idle';
    this.human.animate(dt, st, this.speed, { aim: this.aiming || (w.gun && this.cool > 0 && this.cool > w.rate - 0.2), aimPitch: -this.camPitch * 0.8 + 0.25, melee: this.weaponKey === 'bat' ? 'bat' : null, twoHand: w.twoHand });
    if (this.speed > 0.5 && this.onGround) { this._stepT = (this._stepT || 0) - dt * this.speed; if (this._stepT <= 0) { this._stepT = 1.6; } }
    this.mesh.position.set(this.pos.x, this.y, this.pos.z); this.mesh.rotation.y = this.h; this.mesh.visible = true;
  }
  updateDriving(dt) {
    const inp = G.input; const gp = inp.gp; const v = this.vehicle;
    let thr = (inp.down('KeyW') || inp.down('ArrowUp') ? 1 : 0) - (inp.down('KeyS') || inp.down('ArrowDown') ? 1 : 0); let st = (inp.down('KeyD') || inp.down('ArrowRight') ? 1 : 0) - (inp.down('KeyA') || inp.down('ArrowLeft') ? 1 : 0);
    if (gp) { if (gp.rt > 0.05 || gp.lt > 0.05) thr = gp.rt - gp.lt; if (Math.abs(gp.lx) > 0.1) st = gp.lx; }
    v.throttle = thr; v.steer = st; v.handbrake = inp.down('Space') || (gp && gp.a); this.stats.driven += v.speed * dt;
    const horn = inp.down('KeyH') || (gp && gp.ls); G.audio.hornOn(horn); if (horn && Math.random() < dt * 2) emit('horn', v.pos.x, v.pos.z);
    if ((inp.hit('KeyG') || (gp && gp.hit.down)) && v.T.police) { v.siren = !v.siren; }
    if (inp.hit('KeyR') || (gp && gp.hit.right)) { const r = G.audio.radio; if (r) { r.setStation((r.station + 1) % 4); G.hud.radioPopup(); } }
    if (inp.hit('KeyC') || (gp && gp.hit.back)) this.camMode = (this.camMode + 1) % 3;
    if (inp.hit('KeyF') || (gp && gp.hit.y)) { this.exitVehicle(); return; }
    const rpm = clamp(Math.abs(v.fwdSpeed) / v.T.vmax, 0, 1); const gear = (rpm * 4.5) % 1; G.audio.engine(!v.wrecked, (gear * 0.6 + rpm * 0.6), Math.abs(thr), v.T.snd || 1);
    if (v.T.police && v.siren && !G.police.level) { /* syrena gracza */ }
    this.pos.set(v.pos.x, 0, v.pos.z); this.h = v.h; const sp = v.seatPos();
    this.human.animate(dt, v.bike ? 'moto' : 'drive', 0); this.mesh.position.set(sp.x, sp.y, sp.z); this.mesh.rotation.y = v.h;
    this.mesh.visible = !!(v.bike || v.T.tractor) || this.camMode !== 2;
    if (v.bike && v.lastImpact > 9) { this.exitVehicle(true); this.damage(v.lastImpact * 2, null, 'fall'); this.vy = 4; this.onGround = false; G.hud.notify('Spadłeś z motocykla!', 'warn'); }
    if (v.health <= 0 && v.burnT > 3.5) { this.exitVehicle(true); G.hud.notify('Uciekaj, pojazd zaraz wybuchnie!', 'wanted'); }
  }
  updateCamera(dt) {
    const cam = G.camera; const shake = G.camShake || 0; G.camShake = Math.max(0, shake - dt * 2);
    let pivot, distc, pitch = this.camPitch, yaw = this.camYaw, fov = 62;
    if (this.vehicle) {
      const v = this.vehicle; const T = v.T;
      if (this.lookT > 1.4) { const back = v.fwdSpeed < -2 ? v.h : v.h + Math.PI; this.camYaw += angDiff(this.camYaw, back) * Math.min(1, dt * 2.5); this.camPitch += (0.16 - this.camPitch) * Math.min(1, dt * 2); }
      yaw = this.camYaw; pitch = this.camPitch;
      distc = this.camMode === 0 ? T.L * 0.9 + 3.2 : this.camMode === 1 ? T.L * 1.4 + 6 : 0.01; pivot = new THREE.Vector3(v.pos.x, T.H * 0.75 + 0.6, v.pos.z);
      fov = 62 + clamp(v.speed - 15, 0, 30) * 0.45;
      if (this.camMode === 2) { const sp = v.seatPos(); pivot.set(sp.x, sp.y + 1.25 * (v.bike ? 1.1 : 1) + (T.bus ? 0.5 : 0), sp.z); pivot.x += Math.sin(v.h) * 0.25; pivot.z += Math.cos(v.h) * 0.25; yaw = this.lookT > 1.4 ? v.h + Math.PI : yaw; }
    } else {
      const aim = this.aiming; this.camDist = damp(this.camDist, aim ? 1.9 : this.dead ? 6 : 4.2, 10, dt);
      distc = this.camDist; const sh = aim ? 0.55 : 0.0; pivot = new THREE.Vector3(this.pos.x, this.y + (aim ? 1.6 : 1.55), this.pos.z);
      const rx = -Math.cos(yaw), rz = Math.sin(yaw); pivot.x -= rx * sh; pivot.z -= rz * sh; fov = aim ? 50 : 62;
    }
    const cp = Math.cos(pitch); const dir = new THREE.Vector3(Math.sin(yaw) * cp, Math.sin(pitch), Math.cos(yaw) * cp);
    let want = pivot.clone().addScaledVector(dir, distc);
    // kolizja kamery ze ścianami
    if (distc > 0.1) { const t = G.world.walls.raycast3(pivot.x, pivot.y, pivot.z, want.x, want.y, want.z); if (t < 1) want = pivot.clone().addScaledVector(dir, Math.max(0.4, distc * t - 0.3)); if (want.y < 0.3) want.y = 0.3; }
    const k = this.vehicle && this.camMode !== 2 ? 1 - Math.exp(-12 * dt) : 1; this.camPos.lerp(want, k); if (this.camPos.distanceTo(want) > 15) this.camPos.copy(want);
    cam.position.copy(this.camPos); if (shake > 0) { cam.position.x += (Math.random() - 0.5) * shake * 0.3; cam.position.y += (Math.random() - 0.5) * shake * 0.3; }
    if (this.vehicle && this.camMode === 2) cam.lookAt(pivot.clone().addScaledVector(dir, -10)); else cam.lookAt(pivot);
    if (Math.abs(cam.fov - fov) > 0.1) { cam.fov = damp(cam.fov, fov, 6, dt); cam.updateProjectionMatrix(); }
  }
}
