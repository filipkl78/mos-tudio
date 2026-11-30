// Ekonomia: pieniądze, reputacja, sklepy, mieszkania i biznesy, warsztat, szrot, czarny rynek, znajdźki
import * as THREE from 'three';
import { G, addNews } from '../state.js';
import { WEAPONS } from './combat.js';
import { VTYPES } from '../entities/vehicle.js';
import { clamp, dist, pick, ri, formatMoney, mulberry32 } from '../util.js';
import { getTex, textTexture } from '../world/textures.js';

export const FACTIONS = { mieszkancy: 'Mieszkańcy Wołczyna', dworcowa: 'Ekipa z Dworcowej', osiedle: 'Chłopaki z Osiedla', policja: 'Policja' };

export class Economy {
  constructor() {
    this.reps = { mieszkancy: 0, dworcowa: 0, osiedle: 0, policja: 10 }; this.owned = new Set(); this.interact = []; G.interact = this.interact; this.pickups = []; this.day = 1; this.lastHour = G.sky.time; this.sold = {};
    this.collected = new Set(); this.markers = [];
    this.moneyGeo = new THREE.BoxGeometry(0.35, 0.05, 0.18); this.moneyMat = new THREE.MeshStandardMaterial({ color: 0x4caf50, emissive: 0x1a5a1a, emissiveIntensity: 0.6 });
  }
  get money() { return G.player.money; }
  add(n, reason) { G.player.money += n; if (n > 0) { G.player.stats.earned += n; G.hud.moneyFlash(n); G.audio.money(); } if (reason) G.hud.notify(`${n >= 0 ? '+' : ''}${formatMoney(n)} – ${reason}`, n >= 0 ? 'good' : 'warn'); }
  spend(n) { if (G.player.money < n) { G.hud.notify('Za mało pieniędzy!', 'warn'); G.audio.error(); return false; } G.player.money -= n; G.hud.moneyFlash(-n); return true; }
  repOf(f) { return this.reps[f] || 0; }
  rep(f, d, silent = false) { const o = this.reps[f] || 0; this.reps[f] = clamp(o + d, -100, 100); if (!silent && Math.abs(d) >= 5) G.hud.notify(`Reputacja: ${FACTIONS[f]} ${d > 0 ? '+' : ''}${d}`, d > 0 ? 'good' : 'warn'); }
  priceMul() { const r = this.reps.mieszkancy; return r > 50 ? 0.9 : r < -50 ? 1.25 : r < -20 ? 1.1 : 1; }
  // ---------- punkty interakcji ----------
  addPoint(o) { this.interact.push(o); return o; }
  removePoint(o) { const i = this.interact.indexOf(o); if (i >= 0) this.interact.splice(i, 1); if (o.marker) G.scene.remove(o.marker); }
  marker(x, z, color = 0xffd040, r = 1.2, h = 1.6) {
    const m = new THREE.Mesh(new THREE.CylinderGeometry(r, r, h, 24, 1, true), new THREE.MeshBasicMaterial({ color, map: getTex('marker'), transparent: true, opacity: 0.55, side: THREE.DoubleSide, depthWrite: false })); m.position.set(x, h / 2, z); m.renderOrder = 3; G.scene.add(m); return m;
  }
  setup() {
    const P = G.world.places; const S = (k) => P[k] && P[k].door;
    const shop = (key, title, items) => { const d = S(key); if (!d) return; this.addPoint({ x: d.x, z: d.z, r: 2.2, kind: 'shop', blip: key, label: () => `[E] ${title}`, act: () => G.hud.openShop(title, items.map((it) => ({ ...it, price: Math.round(it.price * this.priceMul() * 100) / 100 })), (it) => this.buy(it)) }); };
    shop('zabka', 'Żabka – sklep', [
      { name: 'Hot-dog', price: 6, desc: '+20 zdrowia', fx: () => G.player.heal(20) }, { name: 'Kanapka z szynką', price: 9, desc: '+30 zdrowia', fx: () => G.player.heal(30) },
      { name: 'Napój energetyczny', price: 6, desc: 'Sprint bez zmęczenia przez 90 s', fx: () => { G.player.energyT = 90; G.player.stamina = 1; } }, { name: 'Kawa z automatu', price: 7, desc: '+10 zdrowia', fx: () => G.player.heal(10) },
      { name: 'Zdrapka', price: 5, desc: 'Może wygrasz?', fx: () => this.lottery() }, { name: 'Zakupy dla sąsiada', price: 35, desc: 'Potrzebne do zleceń mieszkańców', fx: () => { G.player.groceries = (G.player.groceries || 0) + 1; } },
    ]);
    const market = [{ name: 'Pączek', price: 2.49, desc: '+8 zdrowia', fx: () => G.player.heal(8) }, { name: 'Zakupy spożywcze', price: 45, desc: 'Potrzebne do zleceń mieszkańców', fx: () => { G.player.groceries = (G.player.groceries || 0) + 1; } }, { name: 'Kiełbasa śląska', price: 12, desc: '+35 zdrowia', fx: () => G.player.heal(35) }, { name: 'Zestaw pierwszej pomocy', price: 60, desc: '+60 zdrowia', fx: () => G.player.heal(60) }, { name: 'Woda mineralna', price: 1.99, desc: '+5 zdrowia', fx: () => G.player.heal(5) }];
    shop('biedronka', 'Biedronka – supermarket', market); shop('dino', 'Dino – market', market.map((m) => ({ ...m, price: m.price * 1.05 }))); if (P.lidl) shop('lidl', (P.lidl.name || 'Market'), market);
    shop('fuel', 'Stacja paliw – sklep', [{ name: 'Hot-dog ze stacji', price: 8, desc: '+20 zdrowia', fx: () => G.player.heal(20) }, { name: 'Kawa duża', price: 9, desc: '+12 zdrowia', fx: () => G.player.heal(12) }, { name: 'Mapa okolic', price: 25, desc: 'Pokazuje złote szyszki na mapie', fx: () => { this.showCollectibles = true; G.hud.notify('Złote szyszki zaznaczone na mapie!', 'good'); } }, { name: 'Zdrapka', price: 5, desc: 'Może wygrasz?', fx: () => this.lottery() }]);
    shop('fastfood', P.fastfood && P.fastfood.name && P.fastfood.name !== 'Kebab' ? P.fastfood.name : 'Kebab „U Ahmeda”', [{ name: 'Kebab w bułce', price: 18, desc: '+45 zdrowia', fx: () => G.player.heal(45) }, { name: 'Kebab XXL', price: 28, desc: '+80 zdrowia', fx: () => G.player.heal(80) }, { name: 'Pizza Wołczyńska', price: 34, desc: 'Pełne zdrowie', fx: () => G.player.heal(100) }]);
    shop('clinic', 'Przychodnia', [{ name: 'Wizyta prywatna', price: 120, desc: 'Pełne zdrowie', fx: () => G.player.heal(100) }, { name: 'Opatrunek', price: 30, desc: '+30 zdrowia', fx: () => G.player.heal(30) }]);
    // Warsztat (naprawa, lakierowanie)
    const wd = S('carrepair'); if (wd) this.addPoint({ x: wd.x + wd.nx * 4, z: wd.z + wd.nz * 4, r: 4.5, kind: 'garage', blip: 'carrepair', vehicleOnly: true, label: () => `[E] Warsztat u Heńka – naprawa ${formatMoney(this.repairCost())} / lakier 400 zł`, act: () => this.garageMenu(), marker: this.marker(wd.x + wd.nx * 4, wd.z + wd.nz * 4, 0x40a0ff, 3, 0.6) });
    // Szrot (skup aut)
    const ind = P.industrial; if (ind) { const ix = ind.door ? ind.door.x : ind.x, iz = ind.door ? ind.door.z : ind.z; this.addPoint({ x: ix, z: iz, r: 5, kind: 'chop', blip: 'chop', vehicleOnly: true, label: () => `[E] Szrot u Zdzicha – sprzedaj auto (${formatMoney(this.carValue(G.player.vehicle))})`, act: () => this.sellCar(), marker: this.marker(ix, iz, 0xff8040, 3.5, 0.6) }); P.chop = { x: ix, z: iz, name: 'Szrot u Zdzicha', door: { x: ix, z: iz, nx: 0, nz: 1 } }; }
    // Czarny rynek – garaże przy osiedlu
    const os = P.osiedle; if (os) { const pos = this.freeSpotNear(os.door ? os.door.x : os.x, os.door ? os.door.z : os.z, 30) || { x: os.x + 20, z: os.z }; P.dealer = { x: pos.x, z: pos.z, name: 'Ziomek Waldek', door: { x: pos.x, z: pos.z, nx: 0, nz: 1 } };
      this.addPoint({ x: pos.x, z: pos.z, r: 2.2, kind: 'dealer', blip: 'dealer', hidden: () => !G.missions.flag('dealer'), label: () => '[E] Ziomek Waldek – „towar z Niemiec”', act: () => this.dealerMenu() }); }
    this.setupProperties(); this.setupCollectibles();
  }
  freeSpotNear(x, z, r) { for (let i = 0; i < 40; i++) { const a = Math.random() * 6.28, d = 6 + Math.random() * r; const px = x + Math.cos(a) * d, pz = z + Math.sin(a) * d; if (!G.world.insideBuilding(px, pz, 1.5)) { const ne = G.world.graph.nearest(px, pz, 8); if (!ne || ne.d > ne.edge.w / 2 + 1) return { x: px, z: pz }; } } return null; }
  buy(it) { if (!this.spend(it.price)) return false; it.fx(); G.audio.pickup(); G.hud.notify(`Kupiono: ${it.name} (${formatMoney(it.price)})`, 'good'); return true; }
  lottery() { const r = Math.random(); let win = 0; if (r < 0.004) win = 5000; else if (r < 0.03) win = 200; else if (r < 0.12) win = 20; else if (r < 0.28) win = 5; if (win) { this.add(win, 'Wygrana na zdrapce!'); if (win >= 200) addNews(`Szczęściarz z Wołczyna wygrał ${win} zł na zdrapce!`); } else G.hud.notify('Zdrapka: niestety, nic. Spróbuj jeszcze raz!', 'info'); }
  repairCost() { const v = G.player.vehicle; if (!v) return 0; return Math.round((1000 - v.health) * 0.6 + 40); }
  garageMenu() {
    const v = G.player.vehicle; if (!v) return;
    G.hud.openShop('Warsztat u Heńka', [{ name: 'Naprawa pojazdu', price: this.repairCost(), desc: 'Przywraca pełną sprawność', fx: () => { v.health = 1000; v.burnT = 0; } }, { name: 'Lakierowanie + nowe tablice', price: 400, desc: 'Policja traci trop (jeśli cię nie widzi)', fx: () => this.respray(v) }], (it) => this.buy(it));
  }
  respray(v) { const cols = v.T.colors.filter((c) => c !== v.color); const c = pick(cols.length ? cols : ['#808080']); v.color = c; const nm = new THREE.MeshStandardMaterial({ color: c, metalness: 0.45, roughness: 0.38 }); const old = v.parts.paint; v.mesh.traverse((o) => { if (o.isMesh && o.material === old) o.material = nm; }); v.parts.paint = nm; v.respray = true; v.health = Math.max(v.health, 900);
    if (G.police.level > 0) { if (!G.police.seen) { G.police.setLevel(0); G.hud.notify('Nowy lakier – policja zgubiła trop!', 'good'); } else G.hud.notify('Policja widziała, jak wjeżdżasz…', 'warn'); } }
  carValue(v) { if (!v) return 0; const base = v.T.value || 0; return Math.round(base * clamp(v.health / 1000, 0.15, 1) * (this.reps.dworcowa > 30 ? 1.2 : 1)); }
  sellCar() {
    const v = G.player.vehicle; if (!v) return; if (v.T.police) { G.hud.notify('Zdzichu: „Radiowozu nie biorę, oszalałeś?!”', 'warn'); return; } if (v.ownedByPlayer || v.missionCar) { G.hud.notify('Zdzichu: „Tego nie kupię.”', 'warn'); return; }
    const key = v.type + '_' + this.day; if (this.sold[key]) { G.hud.notify('Zdzichu: „Taki model już dziś brałem. Przyjedź jutro.”', 'warn'); return; }
    const val = this.carValue(v); if (val <= 0) return; this.sold[key] = true; G.player.exitVehicle(true); G.traffic.remove(v); this.add(val, `Sprzedano ${v.T.name} na szrot`); this.rep('dworcowa', 2, true);
  }
  dealerMenu() {
    const mul = this.reps.osiedle > 40 ? 0.8 : this.reps.osiedle < -30 ? 1.4 : 1; const items = [];
    for (const k of ['bat', 'pistol', 'shotgun', 'smg']) { const w = WEAPONS[k]; items.push({ name: w.name, price: Math.round(w.price * mul), desc: w.gun ? `z amunicją (${w.ammoPack})` : 'Klasyka gatunku', fx: () => G.player.giveWeapon(k, w.ammoPack || 0) }); if (w.gun) items.push({ name: `Amunicja: ${w.name}`, price: Math.round(w.ammoPrice * mul), desc: `+${w.ammoPack} naboi`, fx: () => { if (!G.player.weapons[k]) { G.hud.notify('Najpierw kup broń!', 'warn'); G.player.money += Math.round(w.ammoPrice * mul); return; } G.player.weapons[k].ammo += w.ammoPack; } }); }
    items.push({ name: 'Kamizelka kuloodporna', price: Math.round(900 * mul), desc: 'Pełny pancerz', fx: () => { G.player.armor = 100; } });
    G.hud.openShop('Ziomek Waldek – czarny rynek', items, (it) => this.buy(it));
  }
  // ---------- nieruchomości ----------
  setupProperties() {
    const W = G.world; const P = W.places; const B = W.buildingInfo; const R = mulberry32(2024);
    const findB = (cond, near, maxD = 600) => { let best = -1, bd = Infinity; B.forEach((b, i) => { if (!b || !cond(b)) return; if (Object.values(P).some((p) => p.bi === i)) return; const d = dist(b.cx, b.cz, near.x, near.z); if (d < bd && d < maxD) { bd = d; best = i; } }); return best; };
    const ry = P.rynek; const os = P.osiedle || ry;
    const defs = [
      { id: 'kawalerka', name: 'Kawalerka na osiedlu', price: 18000, home: true, bi: findB((b) => b.style === 'block', os) },
      { id: 'kamienica', name: 'Mieszkanie w kamienicy przy Rynku', price: 42000, home: true, bi: findB((b) => b.style === 'old' && b.area > 80, ry, 250) },
      { id: 'dom', name: 'Dom z ogrodem', price: 95000, home: true, bi: findB((b) => b.style === 'house' && b.area > 90 && b.area < 220 && dist(b.cx, b.cz, ry.x, ry.z) > 350, { x: ry.x + 500, z: ry.z + 200 }, 2000) },
      { id: 'myjnia', name: 'Myjnia samochodowa (biznes)', price: 35000, income: 260, bi: findB((b) => (b.style === 'garage' || b.style === 'ind') && b.area > 40 && b.area < 300, P.fuel || ry, 1500) },
      { id: 'kebab', name: 'Kebab przy Rynku (biznes)', price: 60000, income: 480, bi: P.fastfood ? P.fastfood.bi : -1, fixed: P.fastfood },
      { id: 'warsztat', name: 'Warsztat u Heńka (udziały)', price: 25000, income: 320, bi: P.carrepair ? P.carrepair.bi : -1, fixed: P.carrepair, req: 'warsztat' },
    ];
    this.properties = [];
    for (const d of defs) {
      let pl; if (d.fixed) pl = d.fixed; else { if (d.bi < 0) continue; const b = B[d.bi]; pl = { x: b.cx, z: b.cz, bi: d.bi }; W._door(pl); }
      if (!pl.door) continue; const door = pl.door; const pos = d.fixed ? { x: door.x + door.nx * 1.5 + door.nz * 3, z: door.z + door.nz * 1.5 - door.nx * 3 } : { x: door.x, z: door.z };
      const prop = { ...d, x: pos.x, z: pos.z, door };
      const sign = this.forSaleSign(pos.x + door.nx * 0.5, pos.z + door.nz * 0.5, Math.atan2(door.nx, door.nz)); prop.sign = sign;
      prop.point = this.addPoint({ x: pos.x, z: pos.z, r: 2, kind: 'property', blip: () => (this.owned.has(d.id) ? (d.home ? 'home' : 'biz') : 'sale'), hidden: () => d.req && !G.missions.flag(d.req), label: () => this.owned.has(d.id) ? (d.home ? '[E] Odpocznij i zapisz grę' : `[E] ${d.name} – twoja własność (+${d.income} zł/dzień)`) : `[E] Kup: ${d.name} – ${formatMoney(d.price)}`, act: () => this.propertyAct(prop) });
      this.properties.push(prop);
    }
  }
  forSaleSign(x, z, rot) {
    const g = new THREE.Group(); const post = new THREE.Mesh(new THREE.CylinderGeometry(0.04, 0.04, 1.6), new THREE.MeshStandardMaterial({ color: 0x8a6a40 })); post.position.y = 0.8; g.add(post);
    const board = new THREE.Mesh(new THREE.BoxGeometry(1.1, 0.6, 0.04), new THREE.MeshStandardMaterial({ map: textTexture('NA SPRZEDAŻ', { bg: '#ffffff', fg: '#c81818', w: 256, h: 128, sub: 'tel. 77 123 45 67' }) })); board.position.y = 1.5; g.add(board);
    g.position.set(x, 0, z); g.rotation.y = rot; G.scene.add(g); return g;
  }
  propertyAct(p) {
    if (this.owned.has(p.id)) { if (p.home) { G.hud.openShop(p.name, [{ name: 'Zapisz grę', price: 0, desc: 'Zapis stanu gry', fx: () => G.save() }, { name: 'Prześpij się do rana', price: 0, desc: 'Zapis + pełne zdrowie, 8:00', fx: () => { G.sky.time = 8; G.player.heal(100); G.save(); G.hud.notify('Wyspałeś się. Dzień dobry, Wołczyn!', 'good'); } }], (it) => { it.fx(); return true; }); } else G.hud.notify(`${p.name}: przychód ${formatMoney(p.income)} dziennie.`, 'info'); return; }
    if (!this.spend(p.price)) return; this.owned.add(p.id); G.audio.passJingle(); G.hud.bigMessage('NIERUCHOMOŚĆ KUPIONA', p.name, 'gold', 3.5); if (p.sign) { G.scene.remove(p.sign); p.sign = null; } this.rep('mieszkancy', 3, true); addNews(`Nowy właściciel: ${p.name}.`); G.save(true);
  }
  ownedHome() { for (const p of this.properties || []) if (p.home && this.owned.has(p.id)) return p; return null; }
  // ---------- znajdźki ----------
  setupCollectibles() {
    const R = mulberry32(1337); const W = G.world; const pts = []; const ry = W.places.rynek;
    for (let tries = 0; tries < 600 && pts.length < 20; tries++) {
      const a = R() * Math.PI * 2, r = 80 + R() * W.townRadius * 1.25; const x = ry.x + Math.cos(a) * r, z = ry.z + Math.sin(a) * r;
      if (W.insideBuilding(x, z, 1)) continue; const ne = W.graph.nearest(x, z, 60); if (!ne || ne.d < ne.edge.w / 2 + 1) continue; if (pts.some((p) => dist(p.x, p.z, x, z) < 120)) continue; pts.push({ x, z, id: pts.length });
    }
    const geo = new THREE.ConeGeometry(0.22, 0.5, 8); const mat = new THREE.MeshStandardMaterial({ color: 0xffc830, emissive: 0xa06a00, emissiveIntensity: 0.6, metalness: 0.8, roughness: 0.3 });
    this.collectibles = pts.map((p) => { const m = new THREE.Mesh(geo, mat); m.position.set(p.x, 0.8, p.z); G.scene.add(m); return { ...p, mesh: m }; });
  }
  dropMoney(x, z, amount) { const m = new THREE.Mesh(this.moneyGeo, this.moneyMat); m.position.set(x, 0.3, z); G.scene.add(m); this.pickups.push({ kind: 'money', x, z, amount, mesh: m, t: 0 }); }
  dropWeapon(x, z, w, ammo) { const m = new THREE.Mesh(new THREE.BoxGeometry(0.4, 0.15, 0.15), new THREE.MeshStandardMaterial({ color: 0x303030, emissive: 0x5050ff, emissiveIntensity: 0.4 })); m.position.set(x, 0.3, z); G.scene.add(m); this.pickups.push({ kind: 'weapon', w, ammo, x, z, mesh: m, t: 0 }); }
  dropItem(x, z, kind, data = {}) { const col = kind === 'health' ? 0xff3030 : kind === 'armor' ? 0x3060ff : 0xffd040; const m = new THREE.Mesh(new THREE.BoxGeometry(0.4, 0.4, 0.4), new THREE.MeshStandardMaterial({ color: col, emissive: col, emissiveIntensity: 0.5 })); m.position.set(x, 0.5, z); G.scene.add(m); const p = { kind, x, z, mesh: m, t: 0, ...data }; this.pickups.push(p); return p; }
  update(dt) {
    const pl = G.player; const pp = pl.pos;
    // dzienny przychód
    const h = G.sky.time; if (h < this.lastHour - 12) { this.day++; let inc = 0; for (const p of this.properties || []) if (p.income && this.owned.has(p.id)) inc += p.income; if (inc) this.add(inc, 'Przychód z biznesów'); this.sold = {}; }
    this.lastHour = h;
    for (let i = this.pickups.length - 1; i >= 0; i--) {
      const p = this.pickups[i]; p.t += dt; p.mesh.rotation.y += dt * 2.5; p.mesh.position.y = (p.kind === 'money' ? 0.25 : 0.5) + Math.sin(p.t * 3) * 0.08;
      if (p.t > (p.kind === 'money' || p.kind === 'weapon' ? 90 : 1e9)) { G.scene.remove(p.mesh); this.pickups.splice(i, 1); continue; }
      if (!pl.dead && dist(p.x, p.z, pp.x, pp.z) < (pl.vehicle ? 2.5 : 1.3)) {
        if (p.kind === 'money') this.add(p.amount, null); else if (p.kind === 'weapon') { pl.giveWeapon(p.w, p.ammo); G.hud.notify(`Podniesiono: ${WEAPONS[p.w].name}`, 'good'); G.audio.pickup(); } else if (p.kind === 'health') { pl.heal(50); G.audio.pickup(); } else if (p.kind === 'armor') { pl.armor = 100; G.audio.pickup(); } else if (p.onPick) { p.onPick(); }
        G.scene.remove(p.mesh); this.pickups.splice(i, 1);
      }
    }
    for (const c of this.collectibles || []) { if (this.collected.has(c.id)) continue; c.mesh.rotation.y += dt * 1.5; if (dist(c.x, c.z, pp.x, pp.z) < 1.5) { this.collected.add(c.id); G.scene.remove(c.mesh); this.add(250, `Złota szyszka ${this.collected.size}/20`); G.audio.pickup(); if (this.collected.size === 20) { this.add(10000, 'Wszystkie złote szyszki!'); G.hud.bigMessage('KOLEKCJONER', 'Zebrałeś wszystkie złote szyszki Wołczyna!', 'gold'); } } }
  }
  serialize() { return { reps: this.reps, owned: [...this.owned], day: this.day, collected: [...this.collected], showCollectibles: !!this.showCollectibles }; }
  load(s) { if (!s) return; Object.assign(this.reps, s.reps || {}); this.owned = new Set(s.owned || []); this.day = s.day || 1; this.collected = new Set(s.collected || []); this.showCollectibles = s.showCollectibles; for (const c of this.collectibles || []) if (this.collected.has(c.id)) G.scene.remove(c.mesh); for (const p of this.properties || []) if (this.owned.has(p.id) && p.sign) { G.scene.remove(p.sign); p.sign = null; } }
}
