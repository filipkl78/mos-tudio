// Fabuła: „Afera Wołczyńska”. Wszystkie postacie, firmy i wydarzenia są fikcyjne;
// podobieństwo do prawdziwych osób jest przypadkowe.
import { G, addNews } from '../state.js';
import { randomLook } from '../entities/human.js';
import { dist, pick, rr, ri, clamp } from '../util.js';

const SUIT = (shirt = '#f0f0f0', jacket = '#1e2230') => { const L = randomLook('civil'); L.fem = false; L.shirt = shirt; L.jacket = jacket; L.pants = '#1a1c24'; L.shoes = '#111'; L.hairStyle = 'short'; L.hat = null; L.width = 1.08; return L; };
const GOON = () => { const L = randomLook('civil'); L.fem = false; L.shirt = '#111'; L.jacket = '#15171c'; L.pants = '#15171c'; L.shoes = '#111'; L.hairStyle = pick(['bald', 'short']); L.width = 1.15; return L; };
function gang(m, faction, x, z, n, weapons = ['bat'], opts = {}) { const out = []; for (let i = 0; i < n; i++) { const p0 = m.near(x, z, opts.spread || 8); const p = m.ped('dres', p0.x, p0.z, { faction, weapon: pick(weapons), hostile: !!opts.hostile, health: opts.health || 110, accuracy: opts.accuracy || 0.28, home: { x: p0.x, z: p0.z }, look: opts.look ? opts.look() : undefined }); p.role = 'goon'; out.push(p); } return out; }
function hostile(list) { for (const p of list) { p.hostile = true; p.target = G.player; p.setState(p.weapon && p.weapon !== 'bat' ? 'shoot' : 'fight'); } }
// towarzysz: idzie za graczem i wsiada jako pasażer
function companion(m, p) {
  p.persist = true; p.noReact = true; const old = p.script; p._oldScript = old;
  p.script = (dt) => {
    const pl = G.player; const v = pl.vehicle;
    if (p.vehicle) { if (!v || p.vehicle !== v) { const veh = p.vehicle; const i = veh.passengers.indexOf(p); if (i >= 0) veh.passengers.splice(i, 1); p.vehicle = null; const dp = veh.doorPos(-1); p.pos.set(dp.x, 0, dp.z); p.mesh.visible = true; } return true; }
    const tx = v ? v.doorPos(-1) : pl.pos; const d = dist(p.pos.x, p.pos.z, tx.x, tx.z);
    let gx = tx.x, gz = tx.z; // omijanie budynków: trasa po chodnikach, gdy brak widoczności
    if (d > 4 && !G.world.lineOfSight(p.pos.x, p.pos.z, tx.x, tx.z, 1)) { if (!p._route || G.time - p._routeT > 2) { p._route = G.world.graph.route(p.pos.x, p.pos.z, tx.x, tx.z, false); p._ri = 0; p._routeT = G.time; } const R = p._route; if (R) { while (p._ri < R.length - 2 && dist(p.pos.x, p.pos.z, R[p._ri], R[p._ri + 1]) < 2) p._ri += 2; gx = R[p._ri]; gz = R[p._ri + 1]; } }
    if (v && (d < 2.6 || dist(p.pos.x, p.pos.z, v.pos.x, v.pos.z) < v.T.W / 2 + 1.8) && v.speed < 2.5 && !v.bike) { p.vehicle = v; v.passengers.push(p); p.mesh.visible = false; p.talk(pick(['No, jedziemy!', 'Dzięki, że podjechałeś.', 'Tylko ostrożnie!']), 2); return true; }
    if (d > 2.2 || v) { p.anim = d > 6 ? 'run' : 'walk'; p.moveTo(gx, gz, d > 6 ? (p.look.type === 'elder' ? 3.2 : 5.2) : 1.8, dt, v ? 0.3 : 2); } else { p.anim = 'idle'; p.speed = 0; }
    return true;
  };
  return () => { p.script = p._oldScript; if (p.vehicle) { const veh = p.vehicle; const i = veh.passengers.indexOf(p); if (i >= 0) veh.passengers.splice(i, 1); p.vehicle = null; const dp = veh.doorPos(-1); p.pos.set(dp.x, 0, dp.z); p.mesh.visible = true; } };
}
function withCompanion(m, p, pos, text, r = 8) { return m.goto(pos, text, { r, check: () => { const pl = G.player; const near = p.vehicle === pl.vehicle && pl.vehicle || dist(p.pos.x, p.pos.z, pl.pos.x, pl.pos.z) < 12; m._needComp = !near; return null; } }); }
// zdjęcia aparatem
function photoStep(m, targets, need, minD, maxD) {
  let n = 0; let last = G.lastPhotoT || 0;
  return { start() { G.hud.targets = targets; }, update() {
    const pl = G.player; const c = targets[0]; const d = dist(pl.pos.x, pl.pos.z, c.pos.x, c.pos.z);
    m.objective(`Zrób zdjęcia spotkania: ${n}/${need} (1–5: wybierz aparat, PPM celuj, LPM zdjęcie; dystans ${Math.round(d)} m, trzymaj się ${minD}–${maxD} m)`);
    if (d < minD - 3 && G.world.lineOfSight(pl.pos.x, pl.pos.z, c.pos.x, c.pos.z)) { this.failReason = 'Zauważyli cię! Podszedłeś za blisko.'; return 'fail'; }
    if (targets.some((t) => t.dead)) { this.failReason = 'Spotkanie zostało przerwane.'; return 'fail'; }
    if ((G.lastPhotoT || 0) > last) { last = G.lastPhotoT; const ok = d >= minD - 3 && d <= maxD && G.world.lineOfSight(pl.pos.x, pl.pos.z, c.pos.x, c.pos.z) && G.lastPhotoAim(c.pos.x, 1.4, c.pos.z) > 0.985; if (ok) { n++; G.hud.notify(`Zdjęcie ${n}/${need} – świetne ujęcie!`, 'good'); } else G.hud.notify(d > maxD ? 'Za daleko – nic nie widać.' : 'Nie trafiłeś w kadr – celuj w spotkanie.', 'warn'); }
    return n >= need ? 'done' : null; }, end() { G.hud.targets = []; } };
}

export const STORY = [
  { id: 'm1', title: 'Powrót do Wołczyna', auto: true, reward: 200, uses: ['heniek'], news: 'Kamil Wróbel wrócił z Holandii do Wołczyna.',
    *run(m) {
      yield m.say([['', 'Wołczyn, powiat kluczborski. Po pięciu latach pracy w Holandii wracasz do rodzinnego miasta.'], ['Wujek Heniek (telefon)', 'Kamil! Jesteś już? Przyjdź do warsztatu, mam do ciebie sprawę.'], ['Kamil', 'Już idę, wujku. Tylko nie mów, że znowu masz kłopoty.'], ['Wujek Heniek (telefon)', 'Pogadamy na miejscu. Zaznaczyłem ci warsztat na mapie.']]);
      G.hud.help('WASD – ruch • Shift – sprint • Spacja – skok • mysz – kamera • M – mapa • Esc – menu', 12);
      yield m.goto(m.door('carrepair', 4), 'Idź do warsztatu wujka Heńka – trasa na minimapie (szybciej: „pożycz” auto klawiszem F)', { r: 3.5 });
      yield m.say([['Wujek Heniek', 'No proszę, Kamil! Zmężniałeś. Chodź, uściskaj starego wujka.'], ['Wujek Heniek', 'Zanim pogadamy na poważnie – głodny jestem jak wilk. Weź mojego Poloneza i skocz do Żabki po hot-dogi.'], ['Kamil', 'Ten Polonez jeszcze jeździ?'], ['Wujek Heniek', 'Jeździ, jeździ. Lepiej niż niejeden Passat. Kluczyki w stacyjce.']]);
      const sp = m.roadNear(m.door('carrepair', 6).x, m.door('carrepair', 6).z, 30); const car = m.vehicle('polonez', sp.x, sp.z, sp.h || 0, { color: '#8a1a1a' }); car.ownedByPlayer = true; car.keep = true;
      yield m.enter(car, 'Wsiądź do Poloneza wujka (F)');
      G.hud.help('W/S – gaz/hamulec • A/D – skręt • Spacja – ręczny • H – klakson • R – radio • C – kamera • F – wysiądź', 12);
      yield m.goto(m.door('zabka', 4), 'Jedź do Żabki', { r: 5, inVehicle: true });
      yield m.goto(m.door('zabka', 1), 'Wysiądź i podejdź do drzwi Żabki', { r: 2.2, onFoot: true });
      G.player.money = Math.max(0, G.player.money - 12); G.hud.notify('Kupiono 2 hot-dogi (−12 zł)', 'info');
      yield m.say([['Ekspedientka', 'Dwa hot-dogi, proszę. Pan to chyba siostrzeniec pana Heńka?'], ['Kamil', 'Zgadza się. Kamil.'], ['Ekspedientka', 'Niech pan uważa na wujka. Ostatnio kręcą się koło niego jacyś dziwni ludzie…']]);
      yield m.goto(m.door('carrepair', 4), 'Wróć do warsztatu', { r: 4 });
      yield m.say([['Wujek Heniek', 'Są hot-dogi! Siadaj. Słuchaj, Kamil… Wiszę pieniądze Siwemu z Dworcowej. Dziesięć tysięcy.'], ['Kamil', 'Dziesięć tysięcy?! Na co?'], ['Wujek Heniek', 'Ktoś w urzędzie nagle podniósł mi trzykrotnie dzierżawę za plac. Bank kredytu nie dał, to poszedłem do Siwego.'], ['Kamil', 'Pomogę ci, wujku. Jakoś to ogarniemy.'], ['Wujek Heniek', 'Polonez jest twój. Wpadnij jutro… znaczy, jak będziesz gotowy. Ikona „D” na mapie.']]);
    } },
  { id: 'm2', title: 'Dług Heńka', giver: 'heniek', reward: 500, rep: { dworcowa: 15, osiedle: -10 }, uses: ['heniek', 'siwy'],
    *run(m) {
      yield m.say([['Wujek Heniek', 'Zanieś Siwemu tę kopertę. Dwa tysiące. Reszta… później.'], ['Wujek Heniek', 'Siwy przesiaduje na Rynku. Tylko mu nie podskakuj, dobra?']]);
      const siwy = m.giver('siwy');
      yield m.gotoPed(siwy, 'Zanieś kopertę Siwemu na Rynek', 3);
      yield m.say([['Siwy', 'Heniek przysłał siostrzeńca? Dwa koła… A gdzie reszta?'], ['Kamil', 'Wujek odda. Daj mu trochę czasu.'], ['Siwy', 'Czas to pieniądz, młody. Ale widzę, że masz charakter. Zobaczymy, ile jest wart.'], ['Siwy', 'O, patrz. Chłopaki z Osiedla. Znowu szukają guza na naszym terenie.']]);
      const goons = gang(m, 'osiedle', siwy.pos.x + 14, siwy.pos.z + 10, 3, ['bat', null], { hostile: true, health: 70 });
      m.mgr.suppressCrimes = true; G.hud.help('LPM – cios • Q / kółko myszy – zmiana broni • PPM – celowanie', 10);
      yield m.kill(goons, 'Pokonaj Chłopaków z Osiedla');
      m.mgr.suppressCrimes = false;
      yield m.say([['Siwy', 'Nieźle, nieźle! Dobra, Kamil. Dług Heńka zmniejszam o tysiąc. Jak będziesz chciał zarobić, wpadnij.'], ['Siwy', 'A jak potrzebujesz sprzętu, pogadaj z Waldkiem przy garażach na osiedlu. Powiedz, że ode mnie.']]);
      m.mgr.setFlag('dealer'); G.hud.notify('Nowe miejsce na mapie: Ziomek Waldek (czarny rynek)', 'info');
    } },
  { id: 'm3', title: 'Fura dla Siwego', giver: 'siwy', reward: 1500, rep: { dworcowa: 10, osiedle: -10 }, uses: ['siwy'], news: 'Spod Biedronki skradziono czarne BMW. Policja szuka sprawców.',
    *run(m) {
      yield m.say([['Siwy', 'Jest robota. Dżony z Osiedla jeździ czarną Beemką. Zostawia ją pod Biedronką, jak robi zakupy.'], ['Siwy', 'Zgarnij ją i odstaw do Zdzicha na szrot. Tylko bez rys, Zdzichu płaci za całe.']]);
      const b = m.door('biedronka', 8); const sp = m.near(b.x, b.z, 14); const car = m.vehicle('bmw', sp.x, sp.z, Math.random() * 6, { color: '#101010', locked: true }); car.mustSurvive = true;
      yield m.enter(car, 'Ukradnij czarną Beemkę spod Biedronki (przytrzymaj F przy drzwiach)');
      const g = gang(m, 'osiedle', car.pos.x + 20, car.pos.z + 15, 2, ['bat', 'pistol'], { hostile: true, health: 80 });
      G.hud.notify('Kumple Dżonego to widzieli!', 'warn');
      yield m.goto(m.door('chop', 0), 'Odstaw Beemkę na szrot u Zdzicha', { r: 5, vehicle: car, vehText: 'Wróć do Beemki', check: () => (car.health < 420 ? 'fail' : null), failReason: 'Beemka jest za bardzo rozbita – Zdzichu jej nie weźmie!' });
      if (G.police.level > 0) yield m.until(() => G.police.level === 0, 'Zgub policję – Zdzichu nie przyjmie auta z ogonem');
      yield m.say([['Zdzichu', 'Ładna sztuka. Siwy będzie zadowolony. A ty zmykaj, zanim Dżony się zorientuje.']]);
      G.player.exitVehicle(true); car.keep = false; car.persist = false; car.locked = true; setTimeout(() => G.traffic.remove(car), 1500);
    } },
  { id: 'm4', title: 'Porachunki', giver: 'siwy', reward: 2000, rep: { dworcowa: 10, osiedle: -15 }, uses: ['siwy'], news: 'Bójka na osiedlu w Wołczynie. Mieszkańcy skarżą się na hałas.',
    *run(m) {
      yield m.say([['Siwy', 'Dżony wie, kto mu zwinął furę. Trzeba go uprzedzić. Stoi z ekipą przy blokach.'], ['Siwy', 'Daj im nauczkę. Masz, przyda się.']]);
      if (!G.player.weapons.bat) G.player.giveWeapon('bat'); G.hud.notify('Otrzymano: Kij bejsbolowy', 'good');
      const os = m.door('osiedle', 10);
      const crew = gang(m, 'osiedle', os.x, os.z, 3, ['bat', 'bat', 'pistol'], { spread: 6, health: 90 });
      const dz = m.ped('dres', os.x + 2, os.z + 2, { name: 'Dżony', faction: 'osiedle', weapon: 'pistol', health: 140, home: { x: os.x + 2, z: os.z + 2 } }); dz.role = 'goon';
      const rp = m.roadNear(os.x, os.z, 40); const getaway = m.vehicle('golf', rp.x, rp.z, rp.h || 0, { color: '#1a3a7a' });
      yield m.goto(os, 'Jedź na osiedle i znajdź Dżonego', { r: 28 });
      m.mgr.suppressCrimes = true; hostile(crew); dz.talk('To ten od Beemki! Brać go!', 3, '#ffb0b0'); hostile([dz]);
      yield m.until(() => { G.hud.targets = crew.concat([dz]).filter((p) => !p.dead); return crew.filter((p) => !p.dead).length <= 1 || dz.dead || dz.health < 70; }, 'Pokonaj ekipę Dżonego');
      G.hud.targets = [dz];
      if (!dz.dead) { dz.hostile = false; dz.script = (dt) => { if (dz.vehicle) return true; const dp = getaway.doorPos(1); dz.anim = 'run'; if (dz.moveTo(dp.x, dp.z, 5.4, dt, 1.2)) { dz.vehicle = getaway; getaway.driver = dz; m.fleeing(getaway); dz.talk('Jeszcze się policzymy!', 2.5); } return true; }; dz.talk('Spadam stąd!', 2); }
      yield m.until(() => dz.dead || dz.vehicle, 'Nie pozwól uciec Dżonemu!'); G.hud.targets = [];
      let drop = { x: dz.pos.x, z: dz.pos.z };
      if (!dz.dead) { yield m.destroy(getaway, 'Dżony ucieka! Zatrzymaj jego Golfa', { maxDist: 320, driverKill: true, lostText: 'Dżony uciekł.' }); drop = { x: getaway.pos.x + 2, z: getaway.pos.z }; }
      m.mgr.suppressCrimes = false;
      yield m.collect([{ x: drop.x, z: drop.z, name: 'Telefon Dżonego' }], 'Zabierz telefon Dżonego');
      yield m.say([['Kamil (czyta SMS)', 'Od „P.”: „Zrób porządek z Heńkiem. Plac ma być pusty do końca miesiąca. Kasa jak zwykle.”'], ['Kamil', 'Ktoś napuszcza gangi na wujka… Kim jest „P.”?']]);
    },
    onComplete() { setTimeout(() => G.hud.phone('Nieznany numer', 'Słyszałam, że szukasz „P.”. Jestem dziennikarką. Spotkajmy się przy kościele. – Ola'), 6000); } },
  { id: 'm5', title: 'Dziennikarka', giver: 'ola', reward: 2500, rep: { mieszkancy: 6 }, uses: ['ola'],
    *run(m) {
      yield m.say([['Ola Nowak', 'Kamil? Ola Nowak, „Gazeta Spod Ratusza”. „P.” to radny Leszek Pawlak. Od miesięcy próbuję coś mu udowodnić.'], ['Ola Nowak', 'Dziś wieczorem spotyka się z deweloperem Brzozowskim z firmy BRZOZ-BUD. Na stacji paliw. Potrzebuję zdjęć.'], ['Ola Nowak', 'Weź mój aparat. Tylko nie podchodź za blisko, ich ochroniarz ma oczy dookoła głowy.']]);
      G.player.giveWeapon('camera'); G.hud.notify('Otrzymano: Aparat (wybierz klawiszem 6 lub kółkiem)', 'good');
      const f = G.world.places.fuel; const c = f && f.pump ? f.pump : m.door('fuel', 10); const mp = m.near(c.x, c.z, 4);
      const pawlak = m.ped('civil', mp.x, mp.z, { name: 'Radny Pawlak', look: SUIT('#f0f0f0', '#2a2e3a') }); const brz = m.ped('civil', mp.x + 1.4, mp.z + 0.6, { name: 'Brzozowski', look: SUIT('#202020', '#101010') });
      for (const p of [pawlak, brz]) { p.noReact = true; p.script = (dt) => { p.anim = 'talk'; p.speed = 0; const o = p === pawlak ? brz : pawlak; p.h = Math.atan2(o.pos.x - p.pos.x, o.pos.z - p.pos.z); return true; }; }
      const guards = gang(m, null, mp.x + 3, mp.z - 2, 2, ['pistol'], { spread: 3, look: GOON, health: 100, accuracy: 0.3 });
      const rp = m.roadNear(mp.x, mp.z, 25); const lim = m.vehicle('bmw', rp.x, rp.z, rp.h || 0, { color: '#101010', locked: true });
      yield m.goto(mp, 'Jedź na stację paliw i podejdź na odległość zdjęcia', { r: 45 });
      yield photoStep(m, [pawlak, brz], 3, 12, 45);
      yield m.say([['Kamil', 'Mam ich. Pawlak bierze kopertę… Ola będzie zachwycona.'], ['Ochroniarz', 'Ej, ty! Z aparatem! Stój!']]);
      m.mgr.suppressCrimes = true; hostile(guards);
      yield m.until(() => { G.hud.targets = guards.filter((g) => !g.dead); return guards.every((g) => g.dead) || dist(G.player.pos.x, G.player.pos.z, mp.x, mp.z) > 150; }, 'Uciekaj przed ochroniarzami (150 m) albo ich pokonaj'); G.hud.targets = [];
      m.mgr.suppressCrimes = false;
      for (const p of [pawlak, brz]) { p.script = null; p.persist = false; p.remove(); }
      yield m.goto(m.giverPos ? m.giverPos('ola') : m.door('church', 5), 'Zawieź zdjęcia Oli pod kościół', { r: 4 });
      yield m.say([['Ola Nowak', 'Świetne! Pawlak przyjmuje kopertę od Brzozowskiego… To jeszcze nie dowód, ale dobry początek.'], ['Ola Nowak', 'Odezwę się, jak będę coś miała. Uważaj na siebie, Kamil.']]);
    } },
  { id: 'm6', title: 'Teczka', giver: 'ola', reward: 3000, uses: ['ola'], news: 'Wypadek z udziałem samochodu firmy BRZOZ-BUD. Kierowca uciekł z miejsca zdarzenia.',
    *run(m) {
      yield m.say([['Ola Nowak', 'Mój informator z urzędu mówi, że kierowca Brzozowskiego wiezie dziś teczkę z dokumentami przetargowymi. Czarny Passat.'], ['Ola Nowak', 'Jeśli dojedzie do magazynu, dokumenty znikną. Zatrzymaj go!']]);
      const th = m.door('townhall', 4); const rp = m.roadNear(th.x, th.z, 40);
      const car = m.vehicle('passat', rp.x, rp.z, rp.h || 0, { color: '#101010', locked: true }); car.health = 800; const drv = m.driverFor(car, 'civil', { look: GOON(), name: 'Kurier' }); drv.role = 'goon';
      yield m.goto(th, 'Jedź pod Urząd Miejski', { r: 55 });
      m.fleeing(car); G.hud.notify('Kurier rusza! Nie zgub go!', 'warn'); m.mgr.suppressCrimes = true;
      yield m.destroy(car, 'Zatrzymaj czarnego Passata (zniszcz auto lub wyeliminuj kierowcę)', { maxDist: 330, driverKill: true, lostText: 'Kurier uciekł z teczką.' });
      m.mgr.suppressCrimes = false;
      yield m.collect([{ x: car.pos.x + 2.2, z: car.pos.z + 1, name: 'Teczka z dokumentami' }], 'Zabierz teczkę');
      yield m.goto(m.giverPos ? m.giverPos('ola') : m.door('church', 5), 'Zawieź teczkę Oli pod kościół', { r: 4 });
      yield m.say([['Ola Nowak', 'Kamil… to umowy przedwstępne. BRZOZ-BUD kupuje grunty gminy za grosze. Plac Heńka też jest na liście!'], ['Ola Nowak', 'Wszystko podpisane przez Pawlaka. Ale to kopie. Oryginały muszą być gdzieś schowane.']]);
    } },
  { id: 'm7', title: 'Wrobiony', auto: true, autoDelay: 25, reward: 1000, news: 'Policja ściga podejrzanego o napad na kuriera. Mieszkańcy proszeni o ostrożność.',
    *run(m) {
      yield m.say([['Aspirant Zieliński (telefon)', 'Kamil Wróbel? Aspirant Zieliński. Jest nakaz zatrzymania. Napad na kuriera, kradzież dokumentów.'], ['Kamil', 'To ustawka! Wiecie, kto stoi za kurierem!'], ['Aspirant Zieliński (telefon)', 'Radny Pawlak przesyła pozdrowienia. Radiowozy już jadą.']]);
      yield m.loseWanted(3, 'Zgub pościg policji!');
      yield m.say([['Ola Nowak (telefon)', 'Słyszałam skaner! Zieliński jest na liście płac Pawlaka. Musimy działać szybko.'], ['Ola Nowak (telefon)', 'Heniek mówi, że ma pomysł. Jedź do warsztatu.']]);
      m.mgr.setFlag('warsztat');
    } },
  { id: 'm8', title: 'Dowody', giver: 'heniek', reward: 4000, rep: { mieszkancy: 5 }, uses: ['heniek'],
    *run(m) {
      yield m.say([['Wujek Heniek', 'Znam stróża z magazynu BRZOZ-BUD. Oryginały umów trzymają w strefie przemysłowej.'], ['Wujek Heniek', 'A Pawlak, stary lis, chowa kopie zapasowe po mieście. Jedną w urzędzie, drugą… na cmentarzu, w grobowcu teściowej.'], ['Wujek Heniek', 'Masz cztery minuty, zanim zmienią warty. Leć!']]);
      const P = G.world.places; const ind = m.door('industrial', 12);
      const items = [{ ...m.near(m.door('townhall', 3).x, m.door('townhall', 3).z, 10), name: 'Kopia umowy (urząd)' }, { ...m.near((P.cemetery || P.church).x, (P.cemetery || P.church).z, 25), name: 'Kopia umowy (cmentarz)' }, { ...m.near(ind.x, ind.z, 12), name: 'Oryginały umów (magazyn)' }];
      const guards = gang(m, null, ind.x, ind.z, 3, ['pistol', 'pistol', 'shotgun'], { spread: 10, look: GOON, health: 100 }); for (const g of guards) { g.script = (dt) => { const pl = G.player; if (!g.hostile && dist(g.pos.x, g.pos.z, pl.pos.x, pl.pos.z) < 26) { hostile([g]); m.mgr.suppressCrimes = true; } return false; }; }
      m.timer(240);
      yield m.collect(items, 'Zbierz dowody');
      m.timeLimit = null; G.hud.timer(null); m.mgr.suppressCrimes = false;
      yield m.goto(m.door('carrepair', 4), 'Wróć do warsztatu z dowodami', { r: 4 });
      yield m.say([['Wujek Heniek', 'Masz wszystko? Kamil, ty jesteś lepszy niż ten cały Bond!'], ['Wujek Heniek', 'Ola wyśle to do prokuratury w Opolu. Ale Pawlak ma ludzi wszędzie. Trzeba, żeby miasto stanęło za nami.']]);
    } },
  { id: 'm9', title: 'Sojusz', giver: 'siwy', reward: 3000, rep: { dworcowa: 20, osiedle: 45 }, uses: ['siwy'], news: 'Niespodziewany rozejm między grupami z Dworcowej i z osiedla.',
    *run(m) {
      yield m.say([['Siwy', 'Słyszałem od Heńka. Pawlak napuszczał Osiedle na nas, a nas na Osiedle. Żebyśmy się żarli, a on robił interesy.'], ['Siwy', 'Czas pogadać z Bartasem z Osiedla. Zawieź mnie pod stadion, na neutralny grunt.']]);
      const siwy = m.giver('siwy'); const undo = companion(m, siwy); m.onCleanup = () => undo();
      const P = G.world.places; const st = P.sport || P.school || P.osiedle; const sp = m.near(st.x, st.z, 10);
      yield m.until(() => { const pl = G.player; const ok = (siwy.vehicle && siwy.vehicle === pl.vehicle) || dist(siwy.pos.x, siwy.pos.z, pl.pos.x, pl.pos.z) < 12; if (!ok) { m.objective('Poczekaj na Siwego / zabierz go do auta'); G.hud.setRouteTarget(siwy.pos.x, siwy.pos.z); m.mgr.goalMarker.visible = false; return false; } m.objective('Zawieź Siwego pod stadion'); m.mgr.setGoal(sp.x, sp.z, 8); return dist(pl.pos.x, pl.pos.z, sp.x, sp.z) < 10 && (!pl.vehicle || pl.vehicle.speed < 3); }, 'Zawieź Siwego pod stadion');
      m.mgr.clearGoal(); undo(); m.onCleanup = null;
      const bart = m.ped('dres', sp.x + 4, sp.z + 3, { name: 'Bartas', faction: 'osiedle', health: 200 }); bart.invuln = true; bart.noReact = true; bart.role = 'mission'; bart.script = (dt) => { bart.anim = 'talk'; bart.speed = 0; return true; };
      siwy.home = { x: sp.x + 1, z: sp.z + 1 };
      yield m.say([['Bartas', 'Czego chcesz, Siwy? Myślałem, że już się nie pokażesz.'], ['Siwy', 'Pawlak nas rozgrywał, Bartas. Obu. Chłopak ma dowody.'], ['Bartas', 'Pawlak? Ten śliski radny z urzędu?… Dobra. Słucham.'], ['Kamil', 'Uwaga! Czarne auta! To ludzie Brzozowskiego!']]);
      const rp = m.roadNear(sp.x, sp.z, 60); for (let i = 0; i < 2; i++) { const v = m.vehicle('passat', rp.x + i * 6, rp.z + i * 3, rp.h || 0, { color: '#101010', locked: true }); }
      const goons = gang(m, null, rp.x, rp.z, 6, ['pistol', 'pistol', 'smg', 'bat'], { spread: 10, look: GOON, hostile: true, health: 95, accuracy: 0.25 });
      m.mgr.suppressCrimes = true;
      yield m.kill(goons, 'Odeprzyj atak ludzi Brzozowskiego');
      m.mgr.suppressCrimes = false;
      yield m.say([['Bartas', 'Dobra, Kamil. Masz u nas szacunek. Osiedle jest z tobą.'], ['Siwy', 'Dworcowa też. A dług Heńka… zapomnij. Pawlak już po ptakach.']]);
      bart.persist = false; siwy.home = null; m.mgr.givers.siwy && (m.mgr.givers.siwy.home = m.mgr.giverPos('siwy'));
    } },
  { id: 'm10', title: 'Afera Wołczyńska', giver: 'ola', reward: 25000, rep: { mieszkancy: 40, policja: 40, dworcowa: 10, osiedle: 10 }, uses: ['ola'], news: 'AFERA WOŁCZYŃSKA: radny Pawlak i deweloper Brzozowski zatrzymani! Prokuratura bada przetargi.',
    *run(m) {
      yield m.say([['Ola Nowak', 'Kamil! Prokuratura dostała kopie, ale Pawlak i Brzozowski się zorientowali. Są w magazynie BRZOZ-BUD i palą oryginały!'], ['Ola Nowak', 'Komendant powiatowy z Kluczborka już jedzie, ale nie zdąży. Zatrzymaj ich!'], ['Ola Nowak', 'Weź tę kamizelkę. Od znajomego z OSP.']]);
      G.player.armor = Math.max(G.player.armor, 100);
      const ind = m.door('industrial', 12);
      yield m.goto(ind, 'Jedź do magazynu BRZOZ-BUD w strefie przemysłowej', { r: 40 });
      const goons = gang(m, null, ind.x, ind.z, 8, ['pistol', 'smg', 'shotgun', 'pistol'], { spread: 14, look: GOON, hostile: true, health: 110, accuracy: 0.27 });
      const rp = m.roadNear(ind.x, ind.z, 30); const bmw = m.vehicle('bmw', rp.x, rp.z, rp.h || 0, { color: '#101010', locked: true }); bmw.health = 1000;
      const brz = m.ped('civil', rp.x + 3, rp.z + 3, { name: 'Brzozowski', look: SUIT('#202020', '#101010') }); brz.noReact = true; brz.script = (dt) => { if (brz.vehicle) return true; brz.anim = 'idle'; brz.speed = 0; return true; };
      const pw = m.near(ind.x, ind.z, 6); const paw = m.ped('civil', pw.x, pw.z, { name: 'Radny Pawlak', look: SUIT('#f0f0f0', '#2a2e3a') }); paw.noReact = true; paw.health = 1000; paw.invuln = true; paw.script = (dt) => { paw.anim = 'idle'; paw.speed = 0; return true; };
      m.mgr.suppressCrimes = true;
      yield m.until(() => { G.hud.targets = goons.filter((g) => !g.dead); return goons.filter((g) => !g.dead).length <= 4; }, 'Rozpraw się z ochroną magazynu');
      brz.talk('Spadam stąd, Pawlak, radź sobie sam!', 3); brz.script = (dt) => { if (brz.vehicle) return true; const dp = bmw.doorPos(1); brz.anim = 'run'; if (brz.moveTo(dp.x, dp.z, 5, dt, 1.3)) { brz.vehicle = bmw; bmw.driver = brz; m.fleeing(bmw); } return true; };
      yield m.kill(goons, 'Rozpraw się z ochroną magazynu');
      if (!brz.vehicle && !brz.dead) yield m.until(() => brz.vehicle || brz.dead, 'Brzozowski biegnie do Beemki!');
      if (!brz.dead) yield m.destroy(bmw, 'Brzozowski ucieka! Zatrzymaj czarną Beemkę', { maxDist: 420, driverKill: true, lostText: 'Brzozowski uciekł.' });
      paw.script = (dt) => { const pl = G.player; const d = dist(paw.pos.x, paw.pos.z, pl.pos.x, pl.pos.z); if (d < 30) { paw.anim = 'run'; const ax = paw.pos.x - pl.pos.x, az = paw.pos.z - pl.pos.z; const l = Math.hypot(ax, az) || 1; paw.moveTo(paw.pos.x + (ax / l) * 4, paw.pos.z + (az / l) * 4, 3.6, dt, 0); } else { paw.anim = 'idle'; paw.speed = 0; } return true; };
      yield m.gotoPed(paw, 'Złap radnego Pawlaka!', 1.9);
      m.mgr.suppressCrimes = false;
      yield m.say([['Radny Pawlak', 'Nie wiesz, z kim zadzierasz, smarkaczu! Mam znajomości w województwie!'], ['Kamil', 'Wołczyn ma już dość pana znajomości, panie radny.'], ['Komendant powiatowy', 'Policja! Panie Pawlak, jest pan zatrzymany. Panie Wróbel – dziękujemy. Zeznania złoży pan jutro.'], ['Ola Nowak', 'Jutro cały powiat będzie o tym czytał. Dzięki tobie, Kamil.'], ['Wujek Heniek (telefon)', 'Kamil! Dzwonili z urzędu – dzierżawa wraca do starej stawki! Warsztat zostaje!']]);
      paw.invuln = false; paw.remove(); G.police.setLevel(0); G.economy.reps.policja = Math.max(G.economy.reps.policja, 30);
    } },
];

// ---------- zlecenia poboczne ----------
function houseDoors(cx, cz, rmin, rmax, n) { const out = []; const B = G.world.buildingInfo; const cands = []; B.forEach((b, i) => { if (!b || b.style !== 'house' && b.style !== 'old' && b.style !== 'block') return; const d = dist(b.cx, b.cz, cx, cz); if (d > rmin && d < rmax) cands.push(i); }); for (let k = 0; k < n && cands.length; k++) { const i = cands.splice(Math.floor(Math.random() * cands.length), 1)[0]; const b = B[i]; const pl = { x: b.cx, z: b.cz, bi: i }; G.world._door(pl); if (pl.door) out.push({ x: pl.door.x + pl.door.nx * 1.5, z: pl.door.z + pl.door.nz * 1.5 }); } return out; }
export const SIDE = [
  { id: 'pizza', title: 'Dowóz z kebabu', at: 'pizzeria', icon: '🍕', vehicleOk: true,
    *run(m) {
      yield m.say([['Ahmed', 'Kamil! Mój kierowca znowu chory. Rozwieziesz zamówienia? Płacę od kursu, a za szybkość napiwek!'], ['Ahmed', 'Weź jakieś auto albo skuter i jedź. Jedzenie ma być ciepłe!']]);
      const s = m.door('fastfood', 2); const doors = houseDoors(s.x, s.z, 150, 750, 3); let total = 0;
      for (let i = 0; i < doors.length; i++) {
        const d = doors[i]; const pl = G.player.pos; const tl = Math.round(dist(pl.x, pl.z, d.x, d.z) / 7 + 30); m.timer(tl);
        yield m.goto(d, `Dowieź zamówienie ${i + 1}/${doors.length} pod wskazany dom`, { r: 4 });
        const tip = Math.max(0, Math.round(m.timeLimit * 0.8)); const pay = 45 + tip; total += pay; m.timeLimit = null; G.hud.timer(null); G.hud.notify(`Klient: „Dziękuję!” +${pay} zł (napiwek ${tip} zł)`, 'good');
      }
      m.reward = total; G.economy.rep('mieszkancy', 3, true);
    } },
  { id: 'zakupy', title: 'Zakupy dla pani Krysi', at: 'krysia', icon: '🛒', rep: { mieszkancy: 6 },
    *run(m) {
      yield m.say([['Pani Krysia', 'Synku, zrobisz mi zakupy? Nogi już nie te, a do Biedronki kawał drogi.'], ['Pani Krysia', 'Chleb, masło, mleko i trochę kiełbasy. Oddam ci pieniądze, a i coś ekstra się znajdzie.']]);
      const shopKey = G.world.places.biedronka ? 'biedronka' : 'dino';
      yield m.goto(m.door(shopKey, 1), `Kup zakupy w sklepie (${G.world.places[shopKey].name})`, { r: 2.4, onFoot: true });
      if (G.player.money < 45) { G.hud.notify('Nie masz 45 zł na zakupy!', 'warn'); yield m.until(() => G.player.money >= 45, 'Zdobądź 45 zł na zakupy'); }
      G.player.money -= 45; G.hud.notify('Zakupy zrobione (−45 zł)', 'info');
      yield m.goto(m.mgr.giverPos('krysia'), 'Zanieś zakupy pani Krysi', { r: 2.5 });
      yield m.say([['Pani Krysia', 'Jaki dobry chłopak! Masz tu za zakupy i na lody. I pozdrów mamę!']]); m.reward = 45 + 60;
    } },
  { id: 'taxi', title: 'Podwózka pana Staśka', at: 'stasiek', icon: '🚕', vehicleOk: true, rep: { mieszkancy: 5 },
    *run(m) {
      yield m.say([['Pan Stasiek', 'Młody człowieku! Podwieziesz mnie do przychodni? Na dziesiątą mam zapisy, a autobus mi uciekł.']]);
      const gp = m.mgr.giverPos('stasiek'); const st = m.ped('elder', gp.x + 1, gp.z + 1, { name: 'Pan Stasiek' }); st.role = 'mission'; st.noReact = true; m.protect.push(st); const undo = companion(m, st); m.onCleanup = () => undo();
      if (!G.player.vehicle) yield m.until(() => !!G.player.vehicle, 'Zdobądź jakiś samochód');
      const cl = m.door('clinic', 3); m.timer(Math.round(dist(G.player.pos.x, G.player.pos.z, cl.x, cl.z) / 6 + 60));
      yield m.until(() => { const pl = G.player; const inCar = st.vehicle && st.vehicle === pl.vehicle; if (!inCar) { m.objective('Zabierz pana Staśka do auta (podjedź blisko i zatrzymaj się)'); G.hud.setRouteTarget(st.pos.x, st.pos.z); m.mgr.goalMarker.visible = false; return false; } m.objective('Zawieź pana Staśka do przychodni'); m.mgr.setGoal(cl.x, cl.z, 5); return dist(pl.pos.x, pl.pos.z, cl.x, cl.z) < 7 && pl.vehicle.speed < 3; });
      undo(); m.onCleanup = null; m.timeLimit = null; m.mgr.clearGoal();
      yield m.say([['Pan Stasiek', 'Zdążyłem! Dziękuję, synku. Niech ci Bóg wynagrodzi… i ja też, masz tu.']]); m.reward = 70;
      st.script = (dt) => { st.anim = 'walk'; st.moveTo(cl.x - (G.world.places.clinic.door?.nx || 0) * 2, cl.z - (G.world.places.clinic.door?.nz || 0) * 2, 1, dt, 0.5); return true; }; setTimeout(() => !st.removed && st.remove(), 8000);
    } },
  { id: 'kot', title: 'Kot pani Haliny', at: 'halina', icon: '🐈', rep: { mieszkancy: 5 },
    *run(m) {
      yield m.say([['Pani Halina', 'Mruczek mi uciekł! Rudy, gruby, na pewno siedzi gdzieś w ogródkach. Pomożesz go znaleźć?']]);
      const gp = m.mgr.giverPos('halina'); let spot = null; for (let i = 0; i < 30 && !spot; i++) { const a = Math.random() * 6.28, r = rr(60, 160); const x = gp.x + Math.cos(a) * r, z = gp.z + Math.sin(a) * r; if (!G.world.insideBuilding(x, z, 1.5)) { const ne = G.world.graph.nearest(x, z, 10); if (!ne || ne.d > ne.edge.w / 2 + 2) spot = { x, z }; } }
      spot = spot || m.near(gp.x, gp.z, 80);
      yield m.collect([{ x: spot.x, z: spot.z, name: 'Mruczek' }], 'Znajdź rudego kota w okolicy (miau!)');
      yield m.goto(gp, 'Odnieś Mruczka pani Halinie', { r: 2.5 });
      yield m.say([['Pani Halina', 'Mruczek! Ty łobuzie! Dziękuję, kochany, masz tu na słodycze.']]); m.reward = 60;
    } },
  { id: 'wyscig', title: 'Nocny wyścig Seby', at: 'stacja', icon: '🏁', hours: [20, 4], vehicleOk: true, vehicleOnly: true,
    *run(m) {
      yield m.say([['Seba', 'Ooo, nowy zawodnik! Trasa przez całe miasto, rekord to moje. Pokonasz czas – dostaniesz 800 zł.'], ['Seba', 'Trzy, dwa, jeden… JAZDA!']]);
      const gr = G.world.graph; const start = G.player.pos; const cps = []; let cur = { x: start.x, z: start.z };
      for (let i = 0; i < 7; i++) { let best = null; for (let k = 0; k < 30; k++) { const n = gr.nodes[Math.floor(Math.random() * gr.nodes.length)]; if (!n.driveDeg) continue; const d = dist(n.x, n.z, cur.x, cur.z); const dr = dist(n.x, n.z, G.world.places.rynek.x, G.world.places.rynek.z); if (d > 180 && d < 420 && dr < G.world.townRadius * 1.1) { best = n; break; } } if (!best) break; cps.push({ x: best.x, z: best.z }); cur = best; }
      cps.push({ x: start.x, z: start.z }); let total = 0; let p = start; for (const c of cps) { total += dist(p.x, p.z, c.x, c.z) * 1.3; p = c; }
      m.timer(Math.round(total / 17 + 15));
      for (let i = 0; i < cps.length; i++) { yield m.goto(cps[i], `Punkt kontrolny ${i + 1}/${cps.length}`, { r: 8, inVehicle: true }); G.audio.beep(); }
      const left = Math.round(m.timeLimit); m.timeLimit = null; G.hud.timer(null);
      yield m.say([['Seba', `No nie wierzę… ${left} sekund zapasu! Dobra, kasa twoja. Rewanż jutro!`]]); m.reward = 800 + left * 10; G.economy.rep('osiedle', 4, true);
    } },
  { id: 'traktor', title: 'Traktor sołtysa', at: 'soltys', icon: '🚜', rep: { mieszkancy: 8 },
    *run(m) {
      yield m.say([['Sołtys', 'Panie, jakieś gówniarze zwinęli mi Ursusa! Pewnie zostawili go gdzieś w polu za miastem. Odstaw go, to się odwdzięczę.']]);
      const gp = m.mgr.giverPos('soltys'); const f = G.world.fieldAreas.length ? pick(G.world.fieldAreas) : null; let pos = f ? { x: (f.bb.minX + f.bb.maxX) / 2, z: (f.bb.minZ + f.bb.maxZ) / 2 } : m.near(gp.x + 400, gp.z, 100);
      if (dist(pos.x, pos.z, gp.x, gp.z) > 1500) { const a = Math.atan2(pos.z - gp.z, pos.x - gp.x); pos = { x: gp.x + Math.cos(a) * 700, z: gp.z + Math.sin(a) * 700 }; }
      const ne = G.world.graph.nearest(pos.x, pos.z, 400, (e) => e.drive); if (ne) { pos = { x: ne.x + 8, z: ne.z + 8 }; }
      const tr = m.vehicle('tractor', pos.x, pos.z, Math.random() * 6, { color: '#c83228' }); tr.mustSurvive = true;
      yield m.enter(tr, 'Znajdź traktor sołtysa w polu');
      yield m.goto({ x: gp.x + 4, z: gp.z }, 'Odprowadź traktor do sołtysa', { r: 6, vehicle: tr, vehText: 'Wróć do traktora' });
      G.player.exitVehicle(true); tr.persist = false; tr.keep = false;
      yield m.say([['Sołtys', 'Mój Ursusik! Cały! Masz pan tu trochę grosza i worek ziemniaków… dobra, ziemniaki se zostawię.']]); m.reward = 350;
    } },
];
