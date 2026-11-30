// Interfejs w języku polskim: HUD, powiadomienia, napisy, sklep, menu pauzy, ustawienia
import { G } from '../state.js';
import { MapRenderer } from './map.js';
import { FACTIONS } from '../systems/economy.js';
import { WEAPONS } from '../systems/combat.js';
import { STATIONS } from '../core/audio.js';
import { WEATHERS } from '../world/sky.js';
import { clamp, formatMoney, formatTime, dist } from '../util.js';

const $ = (id) => document.getElementById(id);
export class HUD {
  constructor() {
    this.map = new MapRenderer(); this.route = null; this.routeT = 0; this.routeTarget = null; this.targets = []; this.notes = []; this.promptText = ''; this.promptT = 0;
    this.el = {}; for (const id of ['money', 'clock', 'weather', 'wanted', 'weapon', 'objective', 'timer', 'notify', 'prompt', 'help', 'subtitle', 'big', 'speedo', 'popup', 'crosshair', 'hitmarker', 'vignette', 'phone', 'street', 'health', 'armor', 'targetbar', 'cinema', 'mapview', 'shop', 'menu', 'radio', 'stamina']) this.el[id] = $(id);
    this.shopOpen = false; this.mapOpen = false; this.menuOpen = false; this.lastStreet = ''; this.bigT = 0; this.flashT = 0; this.moneyShown = 0; this.hurtT = 0;
    this.setupMap();
  }
  // ---------- elementy ----------
  notify(text, kind = 'info') { const d = document.createElement('div'); d.className = 'note ' + kind; d.textContent = text; this.el.notify.prepend(d); setTimeout(() => d.classList.add('out'), 4500); setTimeout(() => d.remove(), 5200); while (this.el.notify.children.length > 5) this.el.notify.lastChild.remove(); }
  prompt(t) { this.promptText = t; this.promptT = 0.15; }
  help(t, sec = 8) { const e = this.el.help; e.textContent = t; e.classList.add('show'); clearTimeout(this._helpT); this._helpT = setTimeout(() => e.classList.remove('show'), sec * 1000); }
  objective(t) { if (this._obj === t) return; this._obj = t; this.el.objective.textContent = t || ''; this.el.objective.style.display = t ? 'block' : 'none'; }
  timer(t) { const e = this.el.timer; if (t == null) { e.style.display = 'none'; return; } e.style.display = 'block'; const s = Math.max(0, Math.ceil(t)); e.textContent = `⏱ ${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`; e.classList.toggle('low', s <= 10); }
  subtitle(who, txt) { const e = this.el.subtitle; if (!txt) { e.style.display = 'none'; return; } e.style.display = 'block'; e.innerHTML = (who ? `<b>${who}:</b> ` : '') + txt + '<span class="skip">Spacja – dalej</span>'; }
  cinema(on) { this.el.cinema.classList.toggle('on', !!on); }
  bigMessage(title, sub = '', color = 'gold', sec = 4) { const e = this.el.big; if (!title) { e.style.display = 'none'; return; } e.className = 'big ' + color; e.innerHTML = `<div class="t">${title}</div><div class="s">${sub}</div>`; e.style.display = 'block'; this.bigT = sec; }
  missionTitle(t, sub) { this.bigMessage(t, sub, 'title', 3); }
  vehiclePopup(name) { this.popup(name); }
  radioPopup() { const r = G.audio.radio; if (!r) return; const st = STATIONS[r.station]; this.popup(`📻 ${st.name}${st.desc ? ' – ' + st.desc : ''}`); if (st.id !== 'off' && Math.random() < 0.6) setTimeout(() => this.radioNews(), 2500); }
  radioNews() { const n = G.news[0]; const w = WEATHERS[G.sky.target]; const txt = G.police.level > 0 ? 'Policja prowadzi pościg na terenie Wołczyna. Prosimy o ostrożność!' : n && G.time - n.t < 400 ? 'Wiadomości: ' + n.text : `Pogoda dla Wołczyna: ${w.name.toLowerCase()}, godzina ${formatTime(G.sky.time)}.`; this.notify('📻 ' + txt, 'radio'); }
  popup(t) { const e = this.el.popup; e.textContent = t; e.classList.remove('show'); void e.offsetWidth; e.classList.add('show'); }
  weaponPopup() { const w = G.player.weapon; this.popup(`${w.icon} ${w.name}`); }
  hitMarker(kill) { const e = this.el.hitmarker; e.className = kill ? 'kill' : 'hit'; void e.offsetWidth; e.classList.add('show'); }
  photoFlash() { const e = document.getElementById('flash'); e.classList.remove('go'); void e.offsetWidth; e.classList.add('go'); }
  hurt(n) { this.hurtT = Math.min(1, this.hurtT + n / 25); }
  moneyFlash(n) { const e = this.el.money; e.classList.remove('up', 'down'); void e.offsetWidth; e.classList.add(n >= 0 ? 'up' : 'down'); }
  flashWanted() { this.flashT = 2; }
  phone(from, text) { const e = this.el.phone; e.innerHTML = `<div class="ph-h">📱 ${from}</div><div class="ph-b">${text}</div>`; e.classList.add('show'); G.audio.tone(1320, 0.1, { vol: 0.1 }); G.audio.tone(1760, 0.1, { vol: 0.1, delay: 0.15 }); clearTimeout(this._phT); this._phT = setTimeout(() => e.classList.remove('show'), 9000); }
  setRouteTarget(x, z) { if (x == null) { this.routeTarget = null; this.route = null; return; } if (this.routeTarget && dist(this.routeTarget.x, this.routeTarget.z, x, z) < 5) return; this.routeTarget = { x, z }; this.routeT = 0; }
  credits() { this.bigMessage('KONIEC', 'Afera Wołczyńska rozwiązana. Wołczyn jest twój – graj dalej w otwartym świecie!', 'gold', 10); }
  // ---------- pętla ----------
  update(dt) {
    const pl = G.player; const e = this.el;
    // pieniądze (animowane)
    this.moneyShown += (pl.money - this.moneyShown) * Math.min(1, dt * 6); if (Math.abs(pl.money - this.moneyShown) < 1) this.moneyShown = pl.money; e.money.textContent = formatMoney(this.moneyShown);
    e.clock.textContent = formatTime(G.sky.time); const w = WEATHERS[G.sky.target]; e.weather.textContent = `${w.icon} ${w.name} • ${G.economy.day}. dzień`;
    // poszukiwanie
    const lv = G.police.level; let wh = ''; for (let i = 0; i < 5; i++) wh += `<span class="${i < lv ? 'on' : ''}${G.police.searching && i < lv ? ' blink' : ''}">🚨</span>`; if (this._wh !== wh) { e.wanted.innerHTML = wh; this._wh = wh; } e.wanted.style.display = lv > 0 || this.flashT > 0 ? 'flex' : 'none'; this.flashT -= dt;
    // broń
    const wd = pl.weapon; const ws = pl.weapons[pl.weaponKey]; e.weapon.innerHTML = pl.vehicle ? '' : `${wd.icon} ${wd.name}${wd.gun ? ` <b>${ws.mag}</b>/${ws.ammo}` : ''}`;
    // zdrowie i pancerz
    e.health.style.width = clamp(pl.health / pl.maxHealth, 0, 1) * 100 + '%'; e.health.classList.toggle('low', pl.health < 30); e.armor.style.width = clamp(pl.armor, 0, 100) + '%'; e.armor.parentElement.style.opacity = pl.armor > 0 ? 1 : 0.35;
    e.stamina.style.width = pl.stamina * 100 + '%'; e.stamina.parentElement.style.opacity = pl.stamina < 0.99 && !pl.vehicle ? 1 : 0;
    // prędkościomierz
    if (pl.vehicle) { const v = pl.vehicle; e.speedo.style.display = 'block'; e.speedo.innerHTML = `<div class="kmh">${v.kmh}</div><div class="u">km/h</div><div class="vn">${v.T.name}</div><div class="vh"><i style="width:${v.health / 10}%"></i></div>`; } else e.speedo.style.display = 'none';
    // celownik
    e.crosshair.style.display = !pl.vehicle && !pl.dead && (pl.aiming || (wd.gun && pl.cool > 0)) ? 'block' : 'none'; e.crosshair.classList.toggle('cam', pl.weaponKey === 'camera');
    // podpowiedź
    this.promptT -= dt; if (this.promptT <= 0) this.promptText = ''; e.prompt.textContent = this.promptText; e.prompt.style.display = this.promptText ? 'block' : 'none';
    // duży komunikat
    if (this.bigT > 0) { this.bigT -= dt; if (this.bigT <= 0) e.big.style.display = 'none'; }
    // obrażenia
    this.hurtT = Math.max(0, this.hurtT - dt * 0.8); const low = pl.health < 30 && !pl.dead ? 0.35 + Math.sin(G.time * 5) * 0.1 : 0; e.vignette.style.opacity = Math.max(this.hurtT, low);
    // ulica
    this._stT = (this._stT || 0) - dt; if (this._stT <= 0) { this._stT = 0.6; const s = G.world.streetAt(pl.pos.x, pl.pos.z); if (s && s !== this.lastStreet) { this.lastStreet = s; e.street.textContent = s; e.street.classList.remove('show'); void e.street.offsetWidth; e.street.classList.add('show'); } }
    // pasek zdrowia celu
    if (this.targetHealth != null) { e.targetbar.style.display = 'block'; e.targetbar.firstElementChild.style.width = clamp(this.targetHealth, 0, 1) * 100 + '%'; } else e.targetbar.style.display = 'none';
    // GPS
    const goal = G.missions.goal || this.routeTarget || this.map.waypoint; this.routeColor = G.missions.goal || this.routeTarget ? '#ffd84a' : '#c060ff';
    if (goal) { this.routeT -= dt; if (this.routeT <= 0) { this.routeT = 1.2; const pp = pl.pos; this.route = dist(pp.x, pp.z, goal.x, goal.z) > 25 ? G.world.graph.route(pp.x, pp.z, goal.x, goal.z, !!pl.vehicle || true) : null; } if (this.map.waypoint && dist(pl.pos.x, pl.pos.z, this.map.waypoint.x, this.map.waypoint.z) < 15) { this.map.waypoint = null; this.notify('Dotarłeś do celu.', 'good'); } } else this.route = null;
    this.map.drawMini(); if (this.mapOpen) this.map.drawBig();
  }
  // ---------- pełna mapa ----------
  setupMap() {
    const c = $('bigmap'); let drag = null;
    c.addEventListener('mousedown', (e) => { drag = { x: e.clientX, y: e.clientY, vx: this.map.view.x, vz: this.map.view.z, moved: false }; });
    addEventListener('mousemove', (e) => { if (!drag) return; const dx = e.clientX - drag.x, dy = e.clientY - drag.y; if (Math.abs(dx) + Math.abs(dy) > 4) drag.moved = true; this.map.view.x = drag.vx - dx / this.map.view.zoom; this.map.view.z = drag.vz - dy / this.map.view.zoom; });
    addEventListener('mouseup', (e) => { if (drag && !drag.moved && this.mapOpen) { const w = this.map.screenToWorld(e.clientX, e.clientY); if (this.map.waypoint && dist(this.map.waypoint.x, this.map.waypoint.z, w.x, w.z) < 30 / this.map.view.zoom) { this.map.waypoint = null; this.notify('Usunięto punkt na mapie.', 'info'); } else { this.map.waypoint = w; this.notify('Ustawiono punkt docelowy GPS.', 'info'); } this.routeT = 0; } drag = null; });
    c.addEventListener('wheel', (e) => { const z = this.map.view.zoom * (e.deltaY > 0 ? 0.85 : 1.18); this.map.view.zoom = clamp(z, 0.15, 6); e.preventDefault(); }, { passive: false });
    const legend = $('maplegend'); const items = [['#ffd84a', '●', 'Cel misji / misja fabularna'], ['#4cd1ff', '?', 'Zlecenie mieszkańca'], ['#c060ff', '●', 'Twój punkt GPS (klik)'], ['#2e8b3a', 'Ż', 'Żabka'], ['#d81e28', 'B', 'Biedronka'], ['#e3262f', 'D', 'Dino'], ['#f08020', 'P', 'Stacja paliw'], ['#2050c0', '★', 'Komisariat'], ['#3a8ad8', 'W', 'Warsztat'], ['#c86a20', '$', 'Szrot'], ['#40b060', '⌂', 'Na sprzedaż'], ['#e8e8e8', '+', 'Przychodnia'], ['#f4a21a', 'K', 'Kebab'], ['#a02020', 'G', 'Czarny rynek']];
    legend.innerHTML = '<h3>Legenda</h3>' + items.map(([c2, ch, t]) => `<div><span class="lg" style="background:${c2}">${ch}</span>${t}</div>`).join('') + '<p>Przeciągnij – przesuń • Kółko – przybliż • Klik – punkt GPS • M/Esc – zamknij</p>';
  }
  toggleMap(on = !this.mapOpen) { this.mapOpen = on; this.el.mapview.style.display = on ? 'block' : 'none'; if (on) { this.map.openBig(); G.input.exitLock(); } else if (!this.menuOpen && !this.shopOpen) G.input.requestLock(); G.paused = on || this.menuOpen || this.shopOpen; }
  // ---------- sklep ----------
  openShop(title, items, onBuy) {
    this.shopOpen = true; G.paused = true; G.input.exitLock(); const e = this.el.shop;
    const render = () => { e.innerHTML = `<div class="panel"><h2>${title}</h2><div class="cash">Masz: ${formatMoney(G.player.money)}</div><div class="items">${items.map((it, i) => `<button data-i="${i}" ${G.player.money < it.price ? 'class="poor"' : ''}><span class="k">${i + 1}</span><span class="n">${it.name}<small>${it.desc || ''}</small></span><span class="p">${it.price ? formatMoney(it.price) : ''}</span></button>`).join('')}</div><div class="foot">Kliknij lub naciśnij numer • Esc – wyjście</div></div>`; e.querySelectorAll('button').forEach((b) => b.addEventListener('click', () => { const it = items[+b.dataset.i]; if (onBuy(it)) render(); })); };
    render(); e.style.display = 'flex';
    this._shopKeys = (ev) => { if (ev.code === 'Escape' || ev.code === 'KeyE') { this.closeShop(); ev.preventDefault(); return; } const n = parseInt(ev.key); if (n >= 1 && n <= items.length) { if (onBuy(items[n - 1])) render(); } };
    setTimeout(() => addEventListener('keydown', this._shopKeys), 50);
  }
  closeShop() { this.shopOpen = false; this.el.shop.style.display = 'none'; removeEventListener('keydown', this._shopKeys); G.paused = this.menuOpen || this.mapOpen; if (!G.paused) G.input.requestLock(); G.input.keys.clear(); }
  // ---------- menu ----------
  statsHTML() {
    const s = G.player.stats; const r = G.economy.reps; const bar = (v) => `<span class="rep"><i style="left:50%;width:${Math.abs(v) / 2}%;${v < 0 ? 'transform:translateX(-100%);background:#d04040' : 'background:#40c060'}"></i></span> ${v > 0 ? '+' : ''}${Math.round(v)}`;
    const t = Math.floor(s.timePlayed / 60);
    return `<h2>Statystyki</h2><div class="stats"><div>Postęp fabuły</div><b>${G.missions.progress}/10 misji</b><div>Zlecenia poboczne</div><b>${s.jobs}</b><div>Pieniądze zarobione</div><b>${formatMoney(s.earned)}</b><div>Ukradzione auta</div><b>${s.carsStolen}</b><div>Przejechane</div><b>${(s.driven / 1000).toFixed(1)} km</b><div>Przebiegnięte</div><b>${(s.distance / 1000).toFixed(1)} km</b><div>Zatrzymania / śmierci</div><b>${s.busted} / ${s.wasted}</b><div>Najwyższy poziom poszukiwania</div><b>${s.maxWanted}</b><div>Złote szyszki</div><b>${G.economy.collected.size}/20</b><div>Nieruchomości</div><b>${G.economy.owned.size}</b><div>Czas gry</div><b>${Math.floor(t / 60)} h ${t % 60} min</b></div>
      <h2>Reputacja</h2><div class="stats">${Object.keys(FACTIONS).map((k) => `<div>${FACTIONS[k]}</div><b>${bar(r[k])}</b>`).join('')}</div><p class="hint">Wysoka reputacja u mieszkańców to rabaty w sklepach i życzliwość ludzi. Gangi z niską reputacją atakują na swoim terenie.</p>`;
  }
}
