// Główna pętla gry, inicjalizacja, menu, zapis/odczyt
import * as THREE from 'three';
import { G, addNews } from './state.js';
import { World } from './world/world.js';
import { Sky, WEATHERS } from './world/sky.js';
import { setAniso } from './world/textures.js';
import { RoadGraph } from './world/roadgraph.js';
import { Input } from './core/input.js';
import { AudioSys, STATIONS } from './core/audio.js';
import { FX } from './core/fx.js';
import { Player } from './entities/player.js';
import { VMATS } from './entities/vehicle.js';
import { PedManager } from './systems/peds.js';
import { Traffic } from './systems/traffic.js';
import { Police } from './systems/police.js';
import { Combat } from './systems/combat.js';
import { Economy } from './systems/economy.js';
import { Missions } from './systems/missions.js';
import { HUD } from './ui/hud.js';
import { CHAT } from './data/lines.js';
import { generateProcMap } from './data/procmap.js';
import MAP from './data/map.json';
import { clamp, dist, pick } from './util.js';

const SAVE_KEY = 'wolczyn_afera_save_v1', SET_KEY = 'wolczyn_afera_settings_v1';
const PRESETS = {
  niska: { pixelRatio: 0.7, shadows: 0, pedDensity: 16, trafficDensity: 9, treeDensity: 0.45, fogMul: 1.6 },
  srednia: { pixelRatio: 1, shadows: 1, pedDensity: 24, trafficDensity: 13, treeDensity: 0.75, fogMul: 1.2 },
  wysoka: { pixelRatio: 1.5, shadows: 1, pedDensity: 32, trafficDensity: 17, treeDensity: 1, fogMul: 1 },
  ultra: { pixelRatio: 2, shadows: 2, pedDensity: 42, trafficDensity: 23, treeDensity: 1.3, fogMul: 0.85 },
};
function loadSettings() { let s = {}; try { s = JSON.parse(localStorage.getItem(SET_KEY) || '{}'); } catch (e) {} return { quality: 'wysoka', mouseSens: 1, invertY: false, vol: 0.8, sfx: 0.9, music: 0.55, radioAuto: true, timeSpeed: 1, ...s }; }
function saveSettings(s) { try { localStorage.setItem(SET_KEY, JSON.stringify(s)); } catch (e) {} }
const tick = () => new Promise((r) => setTimeout(r, 0));

export async function startGame() {
  const settings = loadSettings(); const q = new URLSearchParams(location.search).get('q'); if (q && PRESETS[q]) settings.quality = q; Object.assign(settings, PRESETS[settings.quality] || PRESETS.wysoka); G.settings = settings;
  const loadBar = document.getElementById('loadbar'), loadTxt = document.getElementById('loadtxt'); const prog = (t, p) => { loadTxt.textContent = t; loadBar.style.width = Math.round(p * 100) + '%'; };
  prog('Uruchamianie silnika…', 0.02); await tick();
  const canvas = document.getElementById('game');
  let renderer; try { renderer = new THREE.WebGLRenderer({ canvas, antialias: settings.quality !== 'niska', powerPreference: 'high-performance' }); } catch (e) { loadTxt.textContent = 'Twoja przeglądarka nie obsługuje WebGL. Spróbuj Chrome / Edge / Firefox.'; return; }
  renderer.setPixelRatio(Math.min(devicePixelRatio, settings.pixelRatio)); renderer.setSize(innerWidth, innerHeight);
  renderer.toneMapping = THREE.ACESFilmicToneMapping; renderer.toneMappingExposure = 0.95; renderer.shadowMap.enabled = settings.shadows > 0; renderer.shadowMap.type = settings.shadows >= 1 && settings.quality !== 'srednia' ? THREE.PCFSoftShadowMap : THREE.PCFShadowMap;
  setAniso(Math.min(8, renderer.capabilities.getMaxAnisotropy()));
  const scene = new THREE.Scene(); const camera = new THREE.PerspectiveCamera(62, innerWidth / innerHeight, 0.15, 3200);
  G.scene = scene; G.camera = camera; G.renderer = renderer;
  addEventListener('resize', () => { renderer.setSize(innerWidth, innerHeight); camera.aspect = innerWidth / innerHeight; camera.updateProjectionMatrix(); });
  // mapa
  prog('Wczytywanie mapy Wołczyna…', 0.05); await tick();
  const forceProc = new URLSearchParams(location.search).has('proc');
  const mapData = !forceProc && MAP && MAP.source === 'osm' ? JSON.parse(JSON.stringify(MAP)) : generateProcMap();
  const world = new World(mapData, scene, settings); G.world = world;
  prog('Budowanie sieci dróg…', 0.1); await tick(); world.graph = new RoadGraph(mapData);
  prog('Kształtowanie terenu i pól…', 0.2); await tick(); world.buildGround(); world.buildAreas();
  prog('Stawianie budynków…', 0.32); await tick(); world.buildBuildings();
  prog('Asfaltowanie ulic…', 0.5); await tick(); world.buildRoads(); world.buildRails(); world.buildWater();
  prog('Otwieranie sklepów…', 0.6); await tick(); world.resolvePlaces(); world.buildLandmarks();
  prog('Sadzenie drzew…', 0.7); await tick(); world.buildTrees();
  prog('Montowanie latarni…', 0.8); await tick(); world.buildLamps(); world.buildParking(); world.walls.finalize();
  prog('Niebo i pogoda…', 0.86); await tick();
  G.sky = new Sky(scene, renderer, settings); G.input = new Input(canvas); G.audio = new AudioSys(); G.fx = new FX(scene); G.combat = new Combat();
  G.audio.vol = { master: settings.vol, sfx: settings.sfx, music: settings.music };
  G.sky.onThunder = () => G.audio.thunder();
  // gracz i systemy
  prog('Budzenie mieszkańców…', 0.9); await tick();
  const st = world.places.station ? world.places.station.door : world.places.rynek; G.player = new Player(st.x + (st.nx || 0) * 2, st.z + (st.nz || 0) * 2);
  G.pedMgr = new PedManager(); G.pedMgr.setupDestinations(); G.traffic = new Traffic(); G.police = new Police(); G.economy = new Economy(); G.missions = new Missions(); G.hud = new HUD();
  G.economy.setup();
  // reflektory auta gracza
  const hl = []; for (let i = 0; i < 2; i++) { const s = new THREE.SpotLight(0xfff2d8, 0, 70, 0.55, 0.5, 1); s.castShadow = false; scene.add(s); scene.add(s.target); hl.push(s); }
  G.lastPhotoAim = (x, y, z) => { const d = camera.getWorldDirection(new THREE.Vector3()); const v = new THREE.Vector3(x - camera.position.x, y - camera.position.y, z - camera.position.z).normalize(); return d.dot(v); };
  G.save = (silent) => saveGame(silent); G.hasSave = () => { try { return !!localStorage.getItem(SAVE_KEY); } catch (e) { return false; } };
  setupMenus();
  prog('Gotowe!', 1); await tick();
  document.getElementById('loading').style.display = 'none';
  showTitle();
  // pierwsze ustawienie kamery
  G.player.camYaw = Math.atan2(-(st.nx || 0), -(st.nz || 1)); G.player.updateCamera(0.016);
  // ---------- pętla ----------
  let last = performance.now(); let fpsT = 0, frames = 0; const fpsEl = document.getElementById('fps');
  function loop(now) {
    requestAnimationFrame(loop); let dt = (now - last) / 1000; last = now; if (dt > 0.1) dt = 0.1; if (dt <= 0) return;
    frames++; fpsT += dt; if (fpsT > 1) { fpsEl.textContent = frames + ' FPS'; frames = 0; fpsT = 0; }
    const inp = G.input; inp.pollGamepad();
    handleGlobalKeys();
    if (!G.paused && G.started) {
      const sdt = dt; G.time += sdt; G.sky.daySpeed = (1 / 60) * (settings.timeSpeed || 1);
      G.sky.update(sdt, camera.position, G.player.pos);
      G.player.update(sdt);
      G.traffic.update(sdt);
      G.pedMgr.update(sdt);
      G.police.update(sdt);
      G.combat.update(sdt); G.economy.update(sdt); G.missions.update(sdt);
      interactions();
      G.fx.update(sdt);
      const night = G.sky.nightF; world.setNight(night); world.setWet(G.sky.cur.wet);
      VMATS.head.emissiveIntensity = 0.3 + night * 2.5; VMATS.tail.emissiveIntensity = 0.25 + night * 1.2;
      G.audio.rain(G.sky.cur.rain); if (G.audio.radio && G.audio.radio.on && !G.player.vehicle) G.audio.radio.stop();
      // reflektory
      const v = G.player.vehicle; const on = v && !v.wrecked && night > 0.25 && !v.T.bike;
      for (let i = 0; i < 2; i++) { const s = hl[i]; s.intensity = on ? 90 * night : 0; if (on) { const side = i ? -1 : 1; const sh = Math.sin(v.h), ch = Math.cos(v.h); const lx = side * v.T.W * 0.32, lz = v.T.L / 2; s.position.set(v.pos.x + lx * ch + lz * sh, 0.75, v.pos.z - lx * sh + lz * ch); s.target.position.set(s.position.x + sh * 20, 0, s.position.z + ch * 20); s.target.updateMatrixWorld(); } }
      if (G.world.fountain) G.world.fountain.rotation.y += sdt * 0.1;
      if (G.missions.goalMarker.visible) G.missions.goalMarker.material.opacity = 0.5 + Math.sin(G.time * 4) * 0.15;
      G.hud.update(sdt);
    } else if (G.started && G.hud.mapOpen) G.hud.update(0);
    renderer.render(scene, camera);
    inp.endFrame();
  }
  requestAnimationFrame(loop);
  // ---------- klawisze globalne ----------
  function handleGlobalKeys() {
    const inp = G.input; const gp = inp.gp;
    if (!G.started) return;
    if (inp.pressed.has('Escape') || (gp && gp.hit.start)) { if (G.hud.shopOpen) return; if (G.hud.mapOpen) { G.hud.toggleMap(false); return; } togglePause(); }
    if (G.hud.shopOpen || G.hud.menuOpen) return;
    if (inp.pressed.has('KeyM') || (gp && gp.hit.back && !G.player.vehicle)) G.hud.toggleMap();
    if (inp.pressed.has('KeyJ')) { const pos = G.player.pos; G.hud.notify(`Pozycja: ${pos.x.toFixed(0)}, ${pos.z.toFixed(0)} • ${G.world.streetAt(pos.x, pos.z) || 'poza drogą'}`, 'info'); }
    if (inp.pressed.has('F5')) saveGame();
  }
  G.input.inVehicle = () => !!(G.player && G.player.vehicle);
  G.input.onUnlock = () => { if (G.started && !G.paused && !G.hud.shopOpen && !G.hud.mapOpen && !G._noAutoPause) togglePause(true); };
  // ---------- interakcje ----------
  function interactions() {
    const pl = G.player; if (pl.dead || pl.enterTarget) return; const pp = pl.pos; let best = null, bd = Infinity;
    for (const o of G.interact) { if (o.hidden && o.hidden()) continue; if (o.vehicleOnly && !pl.vehicle) continue; if (!o.vehicleOnly && pl.vehicle) continue; const d = dist(o.x, o.z, pp.x, pp.z); if (d < o.r && d < bd) { bd = d; best = o; } }
    if (best && !G.missions.active) { G.hud.prompt(best.label()); if (G.input.hit('KeyE') || (G.input.gp && G.input.gp.hit.b)) best.act(); return; }
    if (best && G.missions.active && best.kind !== 'property') { G.hud.prompt(best.label()); if (G.input.hit('KeyE')) best.act(); return; }
    // rozmowa z mieszkańcem
    if (!pl.vehicle && !G.missions.active || (!pl.vehicle && G.missions.active)) {
      let np = null, nd = 2.3; for (const p of G.peds) { if (p.dead || p.vehicle || p.role === 'police' || p.role === 'mission' || p.hostile || p.state === 'flee') continue; const d = dist(p.pos.x, p.pos.z, pp.x, pp.z); if (d < nd) { nd = d; np = p; } }
      if (np && !G.hud.promptText) { G.hud.prompt(`[E] Porozmawiaj: ${np.name}`); if (G.input.hit('KeyE') || (G.input.gp && G.input.gp.hit.b)) talkTo(np); }
    }
  }
  function talkTo(p) {
    const rep = p.faction ? G.economy.repOf(p.faction) : G.economy.repOf('mieszkancy'); const w = G.sky.cur; let line;
    if (p.role === 'gang' || p.role === 'goon') line = rep > 20 ? pick(CHAT.gangFriendly) : pick(CHAT.gang);
    else if (rep < -30) line = pick(CHAT.greetBad);
    else if (rep > 40 && Math.random() < 0.5) line = pick(CHAT.greetGood);
    else if (G.news.length && Math.random() < 0.4) line = 'Słyszałeś? ' + G.news[0].text;
    else if (w.rain > 0.5 && Math.random() < 0.5) line = pick(CHAT.rain)[0];
    else line = pick(CHAT.greet) + ' ' + pick(CHAT.generic)[0];
    p.talk(line, 4); p.setState('idle'); p.wanderT = 4; p.h = Math.atan2(G.player.pos.x - p.pos.x, G.player.pos.z - p.pos.z);
    if (rep < -50 && p.role === 'civil' && Math.random() < 0.3) { p.flee(G.player.pos); }
  }
  // ---------- menu ----------
  function setupMenus() {
    const menu = document.getElementById('menu');
    menu.addEventListener('click', (e) => { const b = e.target.closest('[data-act]'); if (!b) return; G.audio.init(); menuAction(b.dataset.act, b); });
  }
  function showTitle() {
    const menu = document.getElementById('menu'); G.hud.menuOpen = true; menu.style.display = 'flex'; menu.className = 'title';
    menu.innerHTML = `<div class="logo"><div class="l1">WOŁCZYN</div><div class="l2">AFERA</div><div class="l3">Otwarty świat • Wołczyn, województwo opolskie</div></div>
      <div class="btns"><button data-act="new">Nowa gra</button>${G.hasSave() ? '<button data-act="continue">Kontynuuj</button>' : ''}<button data-act="settings">Ustawienia</button><button data-act="controls">Sterowanie</button><button data-act="about">O grze</button></div>
      <div class="foot">${G.world.map.source === 'osm' ? 'Mapa miasta: © OpenStreetMap contributors (ODbL)' : 'Układ miasta przybliżony (bez danych OSM)'} • Postacie i wydarzenia są fikcyjne</div>`;
  }
  function pauseMenu() {
    const menu = document.getElementById('menu'); menu.style.display = 'flex'; menu.className = 'pause';
    menu.innerHTML = `<div class="ptitle">PAUZA</div><div class="btns"><button data-act="resume">Wznów grę</button><button data-act="map">Mapa</button><button data-act="stats">Statystyki i reputacja</button><button data-act="save">Zapisz grę</button><button data-act="settings">Ustawienia</button><button data-act="controls">Sterowanie</button><button data-act="quit">Menu główne</button></div><div class="pinfo">${G.missions.active ? 'Misja: ' + G.missions.active.def.title : 'Następna misja: ' + (G.missions.story[G.missions.progress] ? G.missions.story[G.missions.progress].title : 'fabuła ukończona!')}</div>`;
  }
  function togglePause(force) {
    if (G.hud.menuOpen && !force) { closeMenu(); return; }
    G.hud.menuOpen = true; G.paused = true; G.input.exitLock(); pauseMenu(); G.audio.engine(false, 0, 0); G.audio.siren(0); G.audio.hornOn(false); if (G.audio.radio) G.audio.radio.setVolume(0.15);
  }
  function closeMenu() { const menu = document.getElementById('menu'); menu.style.display = 'none'; G.hud.menuOpen = false; G.paused = G.hud.mapOpen || G.hud.shopOpen; if (!G.paused) { G.input.wantLock = true; G.input.requestLock(); } if (G.audio.radio) G.audio.radio.setVolume(1); }
  function subPage(html, back) { const menu = document.getElementById('menu'); menu.innerHTML = `<div class="sub">${html}<div class="btns"><button data-act="${back}">Wróć</button></div></div>`; }
  function menuAction(act, el) {
    const back = G.started ? 'pause' : 'title';
    if (act === 'new') { if (G.hasSave() && !el.dataset.sure) { el.dataset.sure = 1; el.textContent = 'Na pewno? Nadpisze zapis – kliknij ponownie'; return; } newGame(); }
    else if (act === 'continue') { if (loadGame()) begin(); }
    else if (act === 'resume') closeMenu();
    else if (act === 'pause') pauseMenu();
    else if (act === 'title') showTitle();
    else if (act === 'map') { closeMenu(); G.hud.toggleMap(true); }
    else if (act === 'stats') subPage(G.hud.statsHTML(), back);
    else if (act === 'save') { saveGame(); pauseMenu(); }
    else if (act === 'quit') { saveGame(true); location.reload(); }
    else if (act === 'controls') subPage(CONTROLS, back);
    else if (act === 'about') subPage(ABOUT(), back);
    else if (act === 'settings') subPage(settingsHTML(), back), bindSettings();
  }
  function settingsHTML() {
    const s = settings; const opt = (k, v, t) => `<option value="${v}" ${String(s[k]) === String(v) ? 'selected' : ''}>${t}</option>`;
    return `<h2>Ustawienia</h2><div class="set">
      <label>Jakość grafiki <select data-k="quality">${opt('quality', 'niska', 'Niska')}${opt('quality', 'srednia', 'Średnia')}${opt('quality', 'wysoka', 'Wysoka')}${opt('quality', 'ultra', 'Ultra')}</select></label>
      <label>Czułość myszy <input type="range" min="0.3" max="2.5" step="0.1" data-k="mouseSens" value="${s.mouseSens}"></label>
      <label>Odwróć oś Y <input type="checkbox" data-k="invertY" ${s.invertY ? 'checked' : ''}></label>
      <label>Głośność ogólna <input type="range" min="0" max="1" step="0.05" data-k="vol" value="${s.vol}"></label>
      <label>Efekty <input type="range" min="0" max="1" step="0.05" data-k="sfx" value="${s.sfx}"></label>
      <label>Muzyka / radio <input type="range" min="0" max="1" step="0.05" data-k="music" value="${s.music}"></label>
      <label>Radio po wejściu do auta <input type="checkbox" data-k="radioAuto" ${s.radioAuto ? 'checked' : ''}></label>
      <label>Upływ czasu <select data-k="timeSpeed">${opt('timeSpeed', 0.5, 'Wolny (48 min/doba)')}${opt('timeSpeed', 1, 'Normalny (24 min/doba)')}${opt('timeSpeed', 2, 'Szybki (12 min/doba)')}${opt('timeSpeed', 0, 'Zatrzymany')}</select></label>
      ${G.started ? `<label>Godzina <input type="range" min="0" max="23.9" step="0.25" data-k="hour" value="${G.sky.time.toFixed(2)}"></label><label>Pogoda <select data-k="weather">${Object.keys(WEATHERS).map((w) => `<option value="${w}" ${G.sky.target === w ? 'selected' : ''}>${WEATHERS[w].name}</option>`).join('')}</select></label>` : ''}
      </div><p class="hint">Zmiana jakości grafiki wymaga ponownego uruchomienia (zapis gry zostanie zachowany).</p>`;
  }
  function bindSettings() {
    document.querySelectorAll('#menu [data-k]').forEach((inp) => inp.addEventListener('input', () => {
      const k = inp.dataset.k; let v = inp.type === 'checkbox' ? inp.checked : inp.type === 'range' ? parseFloat(inp.value) : inp.value;
      if (k === 'hour') { G.sky.time = v; return; } if (k === 'weather') { G.sky.setWeather(v, true); return; }
      if (k === 'timeSpeed') v = parseFloat(v);
      settings[k] = v; const keep = { quality: settings.quality, mouseSens: settings.mouseSens, invertY: settings.invertY, vol: settings.vol, sfx: settings.sfx, music: settings.music, radioAuto: settings.radioAuto, timeSpeed: settings.timeSpeed }; saveSettings(keep);
      G.audio.vol = { master: settings.vol, sfx: settings.sfx, music: settings.music }; G.audio.setVolumes();
      if (k === 'quality') { if (G.started) saveGame(true); setTimeout(() => location.reload(), 300); }
    }));
  }
  function newGame() { try { localStorage.removeItem(SAVE_KEY); } catch (e) {} G.sky.time = 9.5; G.sky.setWeather('clear', true); begin(); addNews('Wołczyn: spokojny dzień w mieście.'); }
  function begin() {
    G.audio.init(); G.started = true; closeMenu(); G.input.wantLock = true; G.input.requestLock();
    if (!G.missions.active && G.missions.progress === 0) G.hud.help('Kliknij w okno gry, aby sterować myszą. Esc – pauza i menu.', 8);
  }
  function saveGame(silent) {
    if (!G.started) return; const pl = G.player; if (G.missions.active && !silent) { G.hud.notify('Nie można zapisać w trakcie misji.', 'warn'); return; }
    const home = G.economy.ownedHome();
    const data = { v: 1, t: Date.now(), player: { x: pl.pos.x, z: pl.pos.z, h: pl.h, money: pl.money, health: pl.health, armor: pl.armor, weapons: pl.weapons, weaponKey: pl.weaponKey, stats: pl.stats }, time: G.sky.time, weather: G.sky.target, economy: G.economy.serialize(), missions: G.missions.serialize(), news: G.news.slice(0, 5) };
    if (pl.vehicle || pl.dead) { const s = G.world.places.carrepair || G.world.places.rynek; const d = s.door || s; data.player.x = d.x + (d.nx || 0) * 3; data.player.z = d.z + (d.nz || 0) * 3; }
    try { localStorage.setItem(SAVE_KEY, JSON.stringify(data, (k, v) => (v === Infinity ? 1e9 : v))); if (!silent) G.hud.notify('Gra zapisana.', 'good'); } catch (e) { G.hud.notify('Nie udało się zapisać gry.', 'warn'); }
  }
  function loadGame() {
    let d; try { d = JSON.parse(localStorage.getItem(SAVE_KEY)); } catch (e) { return false; } if (!d) return false; const pl = G.player;
    pl.pos.set(d.player.x, 0, d.player.z); pl.h = d.player.h || 0; pl.money = d.player.money; pl.health = d.player.health || 100; pl.armor = d.player.armor || 0; pl.weapons = d.player.weapons || pl.weapons; pl.weapons.fists = { ammo: Infinity, mag: Infinity }; pl.weaponKey = pl.weapons[d.player.weaponKey] ? d.player.weaponKey : 'fists'; pl.human.setWeapon(pl.weaponKey); Object.assign(pl.stats, d.player.stats || {});
    G.sky.time = d.time ?? 10; G.sky.setWeather(d.weather || 'clear', true); G.economy.load(d.economy); G.missions.load(d.missions); if (d.news) G.news.push(...d.news.map((n) => ({ ...n, t: -1000 })));
    pl.camYaw = pl.h + Math.PI; G.hud.notify('Wczytano zapis gry.', 'good'); return true;
  }
}

const CONTROLS = `<h2>Sterowanie</h2><div class="ctrl">
<div><b>Pieszo</b></div><div></div>
<div>W A S D / strzałki</div><div>Ruch</div><div>Mysz</div><div>Kamera</div><div>Shift</div><div>Sprint</div><div>Alt / Ctrl</div><div>Wolny chód</div><div>Spacja</div><div>Skok</div>
<div>LPM</div><div>Cios / strzał / zdjęcie</div><div>PPM</div><div>Celowanie</div><div>Q, kółko, 1–6</div><div>Zmiana broni</div><div>R</div><div>Przeładowanie</div>
<div>F</div><div>Wsiądź / wysiądź (kradzież auta)</div><div>E</div><div>Interakcja, rozmowa, sklep, misja</div>
<div><b>W pojeździe</b></div><div></div>
<div>W / S</div><div>Gaz / hamulec, wsteczny</div><div>A / D</div><div>Skręt</div><div>Spacja</div><div>Hamulec ręczny (drift)</div><div>H</div><div>Klakson</div><div>R</div><div>Zmiana stacji radiowej</div><div>C</div><div>Widok kamery</div><div>G</div><div>Syrena (radiowóz)</div>
<div><b>Ogólne</b></div><div></div>
<div>M</div><div>Mapa (klik = punkt GPS)</div><div>Esc</div><div>Pauza / menu</div><div>F5</div><div>Szybki zapis</div><div>Pad</div><div>Obsługiwany (Xbox / PlayStation)</div></div>`;
const ABOUT = () => `<h2>O grze</h2><div class="about"><p><b>WOŁCZYN: AFERA</b> to sandbox 3D z otwartym światem, który dzieje się w Wołczynie (województwo opolskie). Działa w przeglądarce (WebGL, Three.js). Grafika, dźwięki i muzyka są generowane proceduralnie w kodzie.</p>
<p>${G.world.map.source === 'osm' ? 'Ulice, budynki, tereny i punkty w mieście pochodzą z <b>OpenStreetMap</b> i są w prawdziwej skali (dane © OpenStreetMap contributors, licencja ODbL).' : 'Układ miasta jest przybliżony: rynek, DK42 (Namysłowska – Kluczborska), Dworcowa, Byczyńska, osiedle i strefa przemysłowa.'}</p>
<p>Fabuła, postacie, firmy i gangi są <b>fikcyjne</b>. Wszelkie podobieństwo do prawdziwych osób jest przypadkowe. Nazwy pojazdów są fikcyjne, choć inspirowane polskimi klasykami.</p>
<p>Zawartość: 10 misji fabularnych, 6 rodzajów zleceń mieszkańców, 14 pojazdów, policja z 5 poziomami poszukiwania i śmigłowcem, cykl dnia i nocy, pogoda, ekonomia, nieruchomości, biznesy, reputacja, 3 stacje radiowe, 20 złotych szyszek do znalezienia.</p></div>`;
