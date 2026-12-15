/* Panel sklepu — łączy się z kasą na tablecie przez WebSocket. */
(() => {
  'use strict';

  // ------------------------------------------------------------------ narzędzia
  const $ = (id) => document.getElementById(id);
  const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const zl = (g) => (g / 100).toFixed(2).replace('.', ',') + ' zł';
  const zlInput = (g) => (g / 100).toFixed(2).replace('.', ',');
  const parseZl = (s) => {
    const t = String(s ?? '').trim().replace(/zł/i, '');
    if (!t) return null;
    const v = Number(t.replace(/\s/g, '').replace(',', '.'));
    return Number.isFinite(v) ? Math.round(v * 100) : NaN;
  };
  const parseQty = (s) => {
    const v = Number(String(s ?? '').trim().replace(/\s/g, '').replace(',', '.'));
    return Number.isFinite(v) ? v : NaN;
  };
  const stockText = (v, kg) => (kg ? v.toFixed(3).replace('.', ',').replace(/,?0+$/, '') + ' kg' : String(Math.round(v)));
  const pad = (n) => String(n).padStart(2, '0');
  const dayStr = (d) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
  const timeOf = (t) => new Date(t).toLocaleTimeString('pl-PL', { hour: '2-digit', minute: '2-digit' });
  const dateOf = (t) => new Date(t).toLocaleDateString('pl-PL');
  const dateTimeOf = (t) => new Date(t).toLocaleString('pl-PL', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' });
  const clock = (ms) => { const s = Math.max(0, Math.floor(ms / 1000)); return `${Math.floor(s / 60)}:${pad(s % 60)}`; };
  const flags = { PL: 'PL', EN: 'EN', UK: 'UA' };
  const ic = (name, cls) => (window.icon ? window.icon(name, cls) : '');
  /** Piktogram produktu (jak na kasie): klucz, emoji z poprzednich wersji, słowa w nazwie, kategoria. */
  const PIC_WORDS = [['mleko','milk'],['ser','cheese'],['jaj','egg'],['masło','butter'],['jogurt','yogurt'],['makaron','pasta'],['ryż','rice'],
    ['mąka','flour'],['cukier','sugar'],['kawa','coffee'],['herbat','tea'],['czekolad','chocolate'],['woda','water'],['sok','juice'],['cola','soda'],
    ['napój','soda'],['piwo','beer'],['wino','wine'],['chips','chips'],['płatki','oats'],['pasta do zębów','toothpaste'],['szampon','shampoo'],
    ['papier','toiletPaper'],['płyn','dishSoap'],['torba','bag'],['banan','banana'],['jabłk','apple'],['pomidor','tomato'],['ziemniak','potato'],
    ['marchew','carrot'],['cebul','onion'],['ogór','cucumber'],['cytryn','lemon'],['bułk','bun'],['chleb','bread'],['rogal','croissant'],['bagiet','baguette']];
  const PIC_CATS = { 'nabiał': 'milk', 'pieczywo': 'bread', 'owoce i warzywa': 'apple', 'napoje': 'water', 'alkohol': 'wine', 'chemia': 'spray',
    'słodycze i przekąski': 'candy', 'produkty sypkie': 'flour', 'kawa i herbata': 'coffee', 'torby': 'bag' };
  function picKey(p) {
    const pics = (window.ICONS && window.ICONS.pic) || {};
    if (!p) return 'other';
    if (pics[p.emoji]) return p.emoji;
    const e = String(p.emoji || '').replace(/\uFE0F/g, '');
    for (const k in pics) if (pics[k].emoji && pics[k].emoji.replace(/\uFE0F/g, '') === e) return k;
    const n = String(p.name || '').toLowerCase();
    for (const [w, k] of PIC_WORDS) if (n.includes(w)) return k;
    return PIC_CATS[String(p.category || '').toLowerCase()] || 'other';
  }
  const picSvg = (p, cls = 'pic') => ic(picKey(p), cls);
  function applyIcons(root = document) {
    root.querySelectorAll('[data-icon]:not([data-iconed])').forEach((el) => {
      el.setAttribute('data-iconed', '1');
      el.insertAdjacentHTML('afterbegin', ic(el.dataset.icon));
    });
  }

  const S = {
    ws: null, token: sessionStorage.getItem('kasaToken'), me: null, employees: [], store: 'Panel sklepu',
    state: null, stateAt: 0, products: null, sales: null, staff: [], log: [], settings: null, report: null,
    promos: null, customers: null, orders: null,
    view: 'live', lastRequestId: null, sound: false, audio: null, showCodes: false, modalWaiting: false,
  };
  const isManager = () => S.me && S.me.role === 'Manager';
  const tokenQ = () => 't=' + encodeURIComponent(S.token || '');

  function send(obj) {
    if (S.ws && S.ws.readyState === 1) S.ws.send(JSON.stringify(obj));
    else toast('Brak połączenia z kasą', false);
  }

  function toast(message, ok) {
    const el = document.createElement('div');
    el.className = 'toast ' + (ok === false ? 'err' : ok === true ? 'ok' : '');
    el.textContent = message;
    $('toasts').appendChild(el);
    setTimeout(() => el.remove(), ok === false ? 6000 : 3000);
  }

  function beep() {
    if (!S.sound) return;
    try {
      S.audio = S.audio || new (window.AudioContext || window.webkitAudioContext)();
      const a = S.audio;
      [0, 0.25].forEach((t) => {
        const o = a.createOscillator(), g = a.createGain();
        o.frequency.value = 880; o.connect(g); g.connect(a.destination);
        g.gain.setValueAtTime(0.25, a.currentTime + t);
        g.gain.exponentialRampToValueAtTime(0.001, a.currentTime + t + 0.2);
        o.start(a.currentTime + t); o.stop(a.currentTime + t + 0.2);
      });
    } catch (e) { /* brak dźwięku */ }
  }

  function productThumb(p) {
    if (p && p.imageVersion > 0) return `<img class="thumb" loading="lazy" src="/img/${encodeURIComponent(p.code)}.jpg?v=${p.imageVersion}" alt="" onerror="this.remove()">`;
    return `<span class="emoji-thumb thumb-pic">${picSvg(p)}</span>`;
  }

  // ------------------------------------------------------------------ kody kreskowe EAN (SVG)
  const EAN = {
    L: ['0001101', '0011001', '0010011', '0111101', '0100011', '0110001', '0101111', '0111011', '0110111', '0001011'],
    G: ['0100111', '0110011', '0011011', '0100001', '0011101', '0111001', '0000101', '0010001', '0001001', '0010111'],
    R: ['1110010', '1100110', '1101100', '1000010', '1011100', '1001110', '1010000', '1000100', '1001000', '1110100'],
    P: ['LLLLLL', 'LLGLGG', 'LLGGLG', 'LLGGGL', 'LGLLGG', 'LGGLLG', 'LGGGLL', 'LGLGLG', 'LGLGGL', 'LGGLGL'],
  };
  function eanBits(code) {
    if (/^\d{12}$/.test(code)) code = '0' + code;
    if (/^\d{13}$/.test(code)) {
      const parity = EAN.P[+code[0]];
      let bits = '101';
      for (let i = 1; i <= 6; i++) bits += EAN[parity[i - 1]][+code[i]];
      bits += '01010';
      for (let i = 7; i <= 12; i++) bits += EAN.R[+code[i]];
      return bits + '101';
    }
    if (/^\d{8}$/.test(code)) {
      let bits = '101';
      for (let i = 0; i < 4; i++) bits += EAN.L[+code[i]];
      bits += '01010';
      for (let i = 4; i < 8; i++) bits += EAN.R[+code[i]];
      return bits + '101';
    }
    return null;
  }
  function barcodeSvg(code, cls = 'barcode') {
    const bits = eanBits(code);
    if (!bits) return `<div class="muted" style="padding:10px 0;font-family:monospace">${esc(code)}</div>`;
    const q = 10, h = 60, w = bits.length + 2 * q;
    let rects = '';
    for (let i = 0; i < bits.length;) {
      if (bits[i] === '1') { let j = i; while (bits[j] === '1') j++; rects += `<rect x="${i + q}" y="0" width="${j - i}" height="${h}"/>`; i = j; } else i++;
    }
    return `<svg class="${cls}" viewBox="0 0 ${w} ${h}" preserveAspectRatio="none" shape-rendering="crispEdges"><rect width="${w}" height="${h}" fill="#fff"/><g fill="#000">${rects}</g></svg>`;
  }

  // ------------------------------------------------------------------ wykresy (jedna seria, słupki pionowe)
  function niceMax(v) {
    if (v <= 4) return 4;
    const p = Math.pow(10, Math.floor(Math.log10(v)));
    const m = v / p;
    const n = m <= 1 ? 1 : m <= 2 ? 2 : m <= 2.5 ? 2.5 : m <= 5 ? 5 : 10;
    return n * p;
  }
  /** labels[i], values[i] (liczby), tip(i) -> tekst podpowiedzi, fmt(v) -> etykieta osi i szczytu, every -> co ile podpis osi X */
  function columnChart(el, { labels, values, tip, fmt, every = 1 }) {
    const W = Math.max(320, Math.round(el.clientWidth || 560)), H = 190, L = 46, R = 8, T = 22, B = 24;
    const n = values.length;
    const max = Math.max(...values, 0);
    const top = niceMax(max);
    const plotH = H - T - B, band = (W - L - R) / Math.max(n, 1), bw = Math.max(2, Math.min(24, band - 2));
    let svg = `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="${esc(el.dataset.label || 'wykres')}">`;
    [0, 0.5, 1].forEach((f) => {
      const y = T + plotH - f * plotH;
      svg += `<line x1="${L}" x2="${W - R}" y1="${y}" y2="${y}" stroke="var(--grid)" stroke-width="1"/>`;
      svg += `<text class="tick" x="${L - 6}" y="${y + 4}" text-anchor="end">${esc(fmt(top * f))}</text>`;
    });
    const peak = values.indexOf(max);
    values.forEach((v, i) => {
      const x = L + i * band + (band - bw) / 2, base = T + plotH;
      const h = top > 0 ? (v / top) * plotH : 0;
      svg += `<rect class="hit" x="${L + i * band}" y="${T}" width="${band}" height="${plotH}" tabindex="0" data-tip="${esc(tip(i))}"></rect>`;
      if (h > 0.5) {
        const r = Math.min(4, h, bw / 2), y = base - h;
        svg += `<path class="bar" fill="var(--chart)" d="M${x},${base} V${y + r} Q${x},${y} ${x + r},${y} H${x + bw - r} Q${x + bw},${y} ${x + bw},${y + r} V${base} Z"/>`;
      } else {
        svg += `<path class="bar" d=""/>`;
      }
      if (i % every === 0) svg += `<text class="tick" x="${x + bw / 2}" y="${H - 6}" text-anchor="middle">${esc(labels[i])}</text>`;
    });
    if (max > 0) {
      const x = L + peak * band + band / 2, y = T + plotH - (max / top) * plotH - 6;
      svg += `<text class="peak" x="${x}" y="${Math.max(12, y)}" text-anchor="middle">${esc(fmt(max))}</text>`;
    }
    el.innerHTML = svg + '</svg>';
  }
  // Podpowiedź do słupków (myszka i klawiatura)
  const tipEl = $('tooltip');
  function showTip(target, x, y) {
    const [value, label] = target.dataset.tip.split('|');
    tipEl.innerHTML = '';
    const b = document.createElement('b'); b.textContent = value;
    const s = document.createElement('span'); s.textContent = label || '';
    tipEl.append(b, s);
    tipEl.hidden = false;
    const w = tipEl.offsetWidth;
    tipEl.style.left = Math.min(window.innerWidth - w - 8, x + 12) + 'px';
    tipEl.style.top = (y - 52) + 'px';
  }
  document.addEventListener('pointermove', (e) => {
    const t = e.target.closest && e.target.closest('[data-tip]');
    if (t) showTip(t, e.clientX, e.clientY); else tipEl.hidden = true;
  });
  document.addEventListener('focusin', (e) => {
    const t = e.target.closest && e.target.closest('[data-tip]');
    if (t) { const r = t.getBoundingClientRect(); showTip(t, r.left + r.width / 2, r.top + 20); }
  });
  document.addEventListener('focusout', () => { tipEl.hidden = true; });

  // ------------------------------------------------------------------ połączenie
  function setConn(on) {
    $('dot').classList.toggle('on', on);
    $('conn').textContent = on ? 'Połączono z kasą' : 'Rozłączono';
    $('offline').style.display = on ? 'none' : 'block';
    if (!on) $('lat').textContent = '–';
  }

  function connect() {
    const ws = new WebSocket((location.protocol === 'https:' ? 'wss://' : 'ws://') + location.host + '/ws');
    S.ws = ws;
    ws.onopen = () => setConn(true);
    ws.onmessage = (ev) => { try { onMessage(JSON.parse(ev.data)); } catch (e) { console.error(e); } };
    ws.onclose = () => { setConn(false); setTimeout(connect, 1000); };
  }

  function onMessage(m) {
    switch (m.type) {
      case 'pong': $('lat').textContent = (performance.now() - m.t).toFixed(1) + ' ms'; break;
      case 'hello':
        S.employees = m.employees; S.store = m.store;
        document.querySelectorAll('.storeName').forEach((el) => { el.textContent = m.store; });
        if (S.token) send({ type: 'auth', token: S.token }); else showLogin();
        break;
      case 'authOk':
        S.token = m.token; S.me = m.employee; sessionStorage.setItem('kasaToken', m.token);
        showApp();
        break;
      case 'authFailed':
        S.me = null; S.token = null; sessionStorage.removeItem('kasaToken');
        showLogin();
        break;
      case 'loginError': $('loginError').textContent = m.message; $('loginPin').value = ''; $('loginPin').focus(); break;
      case 'state': S.state = m; S.stateAt = performance.now(); renderLive(); break;
      case 'products': S.products = m; renderProducts(); renderLiveSide(); break;
      case 'sales': S.sales = m; renderSales(); renderLiveSide(); break;
      case 'employees': S.staff = m.items; renderStaff(); break;
      case 'log': S.log = m.items; renderLog(); break;
      case 'settings': S.settings = m; renderSettings(); break;
      case 'promotions': S.promos = m; renderPromos(); break;
      case 'customers': S.customers = m; renderCustomers(); break;
      case 'orders': S.orders = m; renderOrders(); break;
      case 'extras': S.extras = m; renderExtras(); break;
      case 'office': S.office = m; renderOffice(); renderSchedule(); renderWarehouse(); renderCoupons(); break;
      case 'analytics': S.analytics = m; renderAnalytics(); break;
      case 'stockCard': showStockCard(m); break;
      case 'productCopied': closeModal(); openProductModal(m.code); break;
      case 'report': S.report = m; renderReport(); break;
      case 'sale': if (m.purpose === 'invoice') openInvoiceModal(m); else openReturnModal(m); break;
      case 'labelsCreated': closeModal(); showShortDateLabels(m.labels); break;
      case 'giftCardCreated': closeModal(); showGiftCard(m); break;
      case 'invoiceCreated': closeModal(); window.open(`/faktura/${m.id}.pdf?${tokenQ()}`, '_blank'); break;
      case 'result':
        toast(m.message, m.ok);
        if (S.modalWaiting) { S.modalWaiting = false; if (m.ok) closeModal(); }
        break;
    }
  }

  // ------------------------------------------------------------------ logowanie
  function showLogin() {
    $('app').hidden = true;
    $('login').hidden = false;
    $('loginEmployee').innerHTML = S.employees.map((e) => `<option value="${esc(e.id)}">${esc(e.name)} (${esc(e.role)})</option>`).join('');
    $('loginPin').value = '';
    $('loginPin').focus();
  }
  function showApp() {
    $('login').hidden = true;
    $('app').hidden = false;
    $('loginError').textContent = '';
    $('meName').textContent = `${S.me.name} (${S.me.roleLabel})`;
    document.body.classList.toggle('is-manager', isManager());
    $('stockCsv').href = `/export/magazyn.csv?${tokenQ()}`;
    $('customersCsv').href = `/export/klienci.csv?${tokenQ()}`;
    $('backupLink').href = `/backup/kopia.json?${tokenQ()}`;
    renderAll();
  }
  $('loginForm').addEventListener('submit', (e) => {
    e.preventDefault();
    send({ type: 'login', employeeId: $('loginEmployee').value, pin: $('loginPin').value.trim() });
  });
  $('logoutBtn').onclick = () => send({ type: 'logout' });

  // ------------------------------------------------------------------ zakładki
  document.querySelectorAll('#tabs button').forEach((b) => { b.onclick = () => showView(b.dataset.view); });
  function showView(v) {
    S.view = v;
    document.querySelectorAll('#tabs button').forEach((b) => b.classList.toggle('active', b.dataset.view === v));
    document.querySelectorAll('.view').forEach((el) => { el.hidden = el.id !== 'view-' + v; });
    if (v === 'reports') { if (!S.report) setRange('today'); else renderReport(); }
    if (v === 'live') renderLiveSide();
    if (v === 'analytics' && !S.analytics) requestAnalytics();
  }
  function renderAll() {
    renderLive(); renderLiveSide(); renderSettings(); renderSales(); renderProducts(); renderStaff(); renderLog();
    renderPromos(); renderCustomers(); renderOrders();
  }
  let resizeTimer = 0;
  window.addEventListener('resize', () => {
    clearTimeout(resizeTimer);
    resizeTimer = setTimeout(() => { renderLiveSide(); if (S.view === 'reports') renderReport(); }, 200);
  });

  // ------------------------------------------------------------------ NA ŻYWO
  function statusText(s) {
    if (s.outOfOrder) return 'Tryb awarii — kasa nieczynna';
    if (s.cashierMode && !s.cashier) return 'Kasa pracownika — zamknięta (nikt nie jest zalogowany)';
    if (s.cashierMode && s.screen === 'Shopping') return `Kasa pracownika · kasjer: ${s.cashier}` + (s.payment && s.payment.state === 'Approved' ? ' · płatność' : '');
    if (s.locked) return 'Transakcja wstrzymana: ' + s.lockReason;
    switch (s.screen) {
      case 'Welcome': return 'Kasa czeka na klienta';
      case 'Finished': return 'Zakończono — paragon na ekranie';
      case 'Inventory': return `Inwentaryzacja w toku (${s.inventory ? s.inventory.by : ''}, policzono ${s.inventory ? s.inventory.count : 0})`;
      case 'Teach': return 'Obsługa uczy kasę rozpoznawać owoce i warzywa';
      case 'Shopping':
        if (s.tab === 'Deposit') return 'Klient oddaje opakowania';
        if (s.tab === 'MyCard') return 'Klient w zakładce Moja karta';
        return 'Klient skanuje produkty';
      case 'Payment': {
        const p = s.payment;
        return ({
          ChooseMethod: 'Wybór formy płatności', WaitingForCard: `Czeka na kartę (${p.method})`,
          EnterBlik: 'Wpisywanie kodu BLIK', Processing: 'Autoryzacja płatności…',
          Approved: 'Płatność zaakceptowana', Declined: 'Płatność odrzucona',
          InsertCash: `Klient wrzuca gotówkę (wrzucono ${p.cashInserted || '0,00 zł'})`,
          CashChange: `Kasa wydaje resztę: ${p.cashChange || '0,00 zł'}`,
        })[p.state] || 'Płatność';
      }
    }
    return s.screen;
  }

  let lastLineSeen = -1;
  function renderLive() {
    const s = S.state;
    if (!s || !S.me) return;
    $('statusText').textContent = statusText(s);
    $('badges').innerHTML = [
      `<span class="tag" title="Język klienta">${flags[s.lang] || ''} ${esc(s.kiosk)}</span>`,
      s.demo ? '<span class="tag warn">DEMO</span>' : '',
      s.outOfOrder ? '<span class="tag red">AWARIA</span>' : '',
      s.locked ? '<span class="tag red">WSTRZYMANA</span>' : '',
      s.loyalty ? `<span class="tag green">karta · ${s.points ? s.points.available : 0} pkt</span>` : '',
      s.stillHere != null ? `<span class="tag warn">klient nieaktywny — anulowanie za ${s.stillHere} s</span>` : '',
      s.voice ? '' : '<span class="tag">bez głosu</span>',
      s.kids ? `<span class="tag ${s.kids.done ? 'green' : 'warn'}" title="${esc(s.kids.task)}">zadanie ${s.kids.done ? 'wykonane ' : s.kids.current + '/' + s.kids.target}</span>` : '',
    ].join(' ');
    $('count').textContent = s.count ? `(${s.count} szt.)` : '';

    const r = s.request;
    $('request').hidden = !r;
    $('reqBadge').hidden = !r;
    if (r) {
      $('requestLabel').textContent = r.label;
      if (r.id !== S.lastRequestId) { beep(); S.lastRequestId = r.id; }
    }

    const active = s.screen === 'Shopping' || s.screen === 'Payment';
    $('lockBtn').textContent = s.locked ? '▶ Odblokuj transakcję' : 'Wstrzymaj transakcję';
    $('lockBtn').className = s.locked ? 'ok' : 'warn';
    $('lockBtn').disabled = !s.locked && !active;
    $('ageBtn').hidden = !s.needsAgeCheck;
    $('cancelBtn').disabled = !active;

    const ul = $('basket');
    const products = S.products ? S.products.items : [];
    const rows = s.lines.map((l) => {
      const p = products.find((x) => x.code === l.code) || { emoji: l.emoji, code: l.code, imageVersion: l.image };
      return `
      <li class="${l.id === s.lastLineId && l.id !== lastLineSeen ? 'new' : ''}">
        ${productThumb(p)}
        <span class="name"><b>${esc(l.name)}${l.age ? ' (18+)' : ''}</b><small>${esc(l.detail)}${l.tag ? ' · ' + esc(l.tag) : ''}</small>
          ${l.discounts.map((d) => `<div class="disc">${esc(d)}</div>`).join('')}
          ${l.deposit ? `<small>${esc(l.deposit)}</small>` : ''}</span>
        <span class="price">${esc(l.total)}</span>
        ${s.screen === 'Shopping' ? `<button class="ghost small" data-remove="${l.id}" title="Usuń z koszyka">${ic('trash')}</button>` : ''}
      </li>`;
    });
    const adj = (icon, label, value) => `<li class="adj"><span class="emoji">${ic(icon)}</span><span class="name"><b>${esc(label)}</b></span><span class="price">${esc(value)}</span></li>`;
    s.bundles.forEach((b) => rows.push(adj('layers', /^zestaw/i.test(b.label) ? b.label : 'Zestaw: ' + b.label, b.value)));
    s.coupons.forEach((c) => rows.push(adj('ticketPercent', 'Kupon: ' + c.label, c.value)));
    s.rewards.forEach((c) => rows.push(adj('star', c.label, c.value)));
    s.vouchers.forEach((v) => rows.push(adj('ticket', v.label, v.value)));
    s.giftCards.forEach((v) => rows.push(adj('gift', v.label, v.value)));
    if (s.containers.count > 0) rows.push(adj('recycle', `Skanowane opakowania: ${s.containers.count} (jeszcze bez bonu)`, s.containers.value));
    ul.innerHTML = rows.length ? rows.join('') : '<li class="empty" style="display:block">Koszyk jest pusty</li>';
    const fresh = ul.querySelector('li.new');
    if (fresh) { fresh.scrollIntoView({ block: 'nearest' }); setTimeout(() => fresh.classList.remove('new'), 1500); }
    lastLineSeen = s.lastLineId;

    const t = s.totals;
    $('totals').innerHTML = [
      t.discount ? `<div class="row"><span>Suma bez rabatów</span><span>${esc(t.regular)}</span></div><div class="row" style="color:var(--red)"><span>Rabaty, kupony, nagrody</span><span>${esc(t.discount)}</span></div>` : '',
      t.deposits ? `<div class="row"><span>Kaucja</span><span>${esc(t.deposits)}</span></div>` : '',
      t.vouchers ? `<div class="row" style="color:var(--green)"><span>Bony i karty podarunkowe</span><span>${esc(t.vouchers)}</span></div>` : '',
      t.donation ? `<div class="row"><span>Darowizna (zaokrąglenie)</span><span>${esc(t.donation)}</span></div>` : '',
      s.nip ? `<div class="row"><span>NIP na paragonie</span><span>${esc(s.nip)}</span></div>` : '',
      `<div class="row pay"><span>Do zapłaty</span><span>${esc(t.toPay)}</span></div>`,
    ].join('');

    $('unknownCard').hidden = !s.unknown.length;
    $('unknownRows').innerHTML = s.unknown.map((u) => `
      <tr><td><code>${esc(u.code)}</code></td><td class="muted">${timeOf(u.time)}</td>
      <td class="actions-cell"><button class="small primary mgr" data-add-code="${esc(u.code)}">Dodaj produkt</button>
      <button class="small ghost" data-dismiss="${esc(u.code)}">Pomiń</button></td></tr>`).join('');
  }

  function renderLiveSide() {
    if (!S.me) return;
    const d = S.sales;
    if (d) {
      const t = d.today;
      $('kRevenue').textContent = t.revenue;
      $('kNet').textContent = t.returnsCount ? `po zwrotach: ${t.net}` : 'netto po zwrotach';
      $('kCount').textContent = t.count;
      $('kDemo').textContent = t.demoCount ? `+ ${t.demoCount} w trybie demo` : (t.loyaltyCount ? `${t.loyaltyCount} z kartą klienta` : '');
      $('kAvg').textContent = t.avg;
      $('kDuration').textContent = `średni czas: ${t.avgDuration}`;
      $('kRating').textContent = t.ratingCount ? `${t.ratingAvg} / 5` : '–';
      $('kRatingN').textContent = t.ratingCount ? `${t.ratingCount} ocen` : 'brak ocen';
      $('depositSummary').innerHTML = `Dziś oddano <b>${t.containers}</b> opakowań · wydano <b>${t.vouchersIssued}</b> bonów na <b>${esc(t.vouchersIssuedValue)}</b> · odliczono z bonów <b>${esc(t.vouchersUsed)}</b>.<br>
        Niewykorzystane bony: <b>${d.vouchers.openCount}</b> na <b>${esc(d.vouchers.openValue)}</b> · karty podarunkowe użyte dziś: <b>${esc(t.giftCardsUsed)}</b>.<br>
        Zbiórka dziś: <b>${esc(t.donations)}</b> (${t.donationsCount} osób).`;
      $('liveRecent').innerHTML = d.recent.slice(0, 8).map((r) => `<tr class="${r.demo ? 'demo' : ''}"><td>#${r.number}</td><td>${timeOf(r.time)}</td><td>${esc(r.method)}${r.demo ? ' <span class="tag warn">DEMO</span>' : ''}</td><td class="r"><b>${esc(r.total)}</b></td></tr>`).join('')
        || '<tr><td colspan="4" class="empty">Jeszcze nic nie sprzedano</td></tr>';
      if (S.view === 'live') {
        const el = $('liveHours');
        el.dataset.label = 'Liczba transakcji dziś w każdej godzinie';
        columnChart(el, {
          labels: t.hourCounts.map((_, h) => String(h)), values: t.hourCounts, every: 3,
          fmt: (v) => String(Math.round(v)),
          tip: (h) => `${t.hourCounts[h]} transakcji|godz. ${h}:00–${h}:59 · ${zl(t.hourRevenue[h])}`,
        });
      }
    }
    const p = S.products;
    if (p) {
      const low = p.items.filter((i) => i.stock <= i.minStock).sort((a, b) => a.stock - b.stock);
      $('lowCard').hidden = !low.length;
      $('lowBadge').hidden = !low.length;
      $('lowBadge').textContent = low.length;
      $('lowRows').innerHTML = low.map((i) => `<tr><td>${productThumb(i)}${esc(i.name)}</td>
        <td class="r" style="color:var(--red)"><b>${stockText(i.stock, i.unit === 'Kilogram')}</b> / min. ${stockText(i.minStock, i.unit === 'Kilogram')}</td>
        <td class="actions-cell"><button class="small" data-delivery="${esc(i.code)}">Dostawa</button></td></tr>`).join('');
    }
  }

  setInterval(() => {
    const s = S.state;
    $('clock').textContent = new Date().toLocaleTimeString('pl-PL');
    if (!s) return;
    $('timer').textContent = s.elapsedMs == null ? '–' : '' + clock(s.elapsedMs + (performance.now() - S.stateAt));
  }, 500);
  setInterval(() => { if (S.ws && S.ws.readyState === 1) S.ws.send(JSON.stringify({ type: 'ping', t: performance.now() })); }, 2000);

  $('approveBtn').onclick = () => S.state?.request && send({ type: 'approve', requestId: S.state.request.id });
  $('rejectBtn').onclick = () => S.state?.request && send({ type: 'reject', requestId: S.state.request.id });
  $('ageBtn').onclick = () => send({ type: 'verifyAge' });
  $('cancelBtn').onclick = () => confirm('Anulować całą transakcję klienta?') && send({ type: 'cancelTransaction' });
  $('lockBtn').onclick = () => {
    if (S.state?.locked) { send({ type: 'unlock' }); return; }
    const reason = prompt('Powód wstrzymania (klient zobaczy go na ekranie):', 'Kontrola zakupów');
    if (reason !== null) send({ type: 'lock', reason });
  };
  $('lowOrderBtn').onclick = () => { send({ type: 'createOrders' }); showView('orders'); };
  $('basket').addEventListener('click', (e) => {
    const id = e.target.closest('[data-remove]')?.dataset.remove;
    if (id && confirm('Usunąć ten produkt z koszyka klienta?')) send({ type: 'removeLine', lineId: Number(id) });
  });

  // ------------------------------------------------------------------ ustawienia
  function renderSettings() {
    const st = S.settings;
    if (!st) return;
    renderMoreSettings(st);
    renderOpts(st);
    $('setDemo').checked = st.demoMode;
    $('setVoice').checked = st.voiceEnabled;
    $('setOut').checked = st.outOfOrder;
    if (document.activeElement !== $('outMsg')) $('outMsg').value = st.outOfOrderMessage;
    const f = $('settingsForm');
    if (!f.contains(document.activeElement)) {
      f.kioskName.value = st.kioskName;
      f.depositRate.value = zlInput(st.depositRate);
      f.inactivitySeconds.value = st.inactivitySeconds;
      f.randomCheckEvery.value = st.randomCheckEvery;
      f.lockAfterUnknown.value = st.lockAfterUnknown;
      f.pointsPerZloty.value = st.pointsPerZloty;
      f.charityEnabled.checked = st.charityEnabled;
      f.charityPopup.checked = st.charityPopup;
      f.charityName.value = st.charityName;
    }
  }
  $('setDemo').onchange = (e) => send({ type: 'setSettings', demoMode: e.target.checked });
  $('setVoice').onchange = (e) => send({ type: 'setSettings', voiceEnabled: e.target.checked });
  $('setOut').onchange = (e) => send({ type: 'setSettings', outOfOrder: e.target.checked, outOfOrderMessage: $('outMsg').value.trim() });
  $('settingsForm').addEventListener('submit', (e) => {
    e.preventDefault();
    const f = e.target;
    const rate = parseZl(f.depositRate.value);
    const ints = ['inactivitySeconds', 'randomCheckEvery', 'lockAfterUnknown', 'pointsPerZloty'].map((k) => Number(f[k].value));
    if (!rate || rate <= 0 || ints.some((v) => !Number.isInteger(v) || v < 0)) { toast('Sprawdź liczby w ustawieniach', false); return; }
    send({
      type: 'setSettings', kioskName: f.kioskName.value.trim(), depositRate: rate,
      inactivitySeconds: ints[0], randomCheckEvery: ints[1], lockAfterUnknown: ints[2], pointsPerZloty: ints[3],
      charityEnabled: f.charityEnabled.checked, charityName: f.charityName.value.trim(), charityPopup: f.charityPopup.checked,
    });
  });
  $('restoreFile').addEventListener('change', async (e) => {
    const file = e.target.files[0];
    e.target.value = '';
    if (!file) return;
    if (!confirm(`Przywrócić dane z pliku „${file.name}”? Obecne dane kasy zostaną zastąpione.`)) return;
    try {
      const res = await fetch(`/restore?${tokenQ()}`, { method: 'POST', body: await file.text() });
      const r = await res.json();
      toast(r.message, r.ok);
    } catch (err) { toast('Nie udało się wysłać pliku', false); }
  });
  $('clearSalesBtn').onclick = () => {
    if (confirm('Usunąć całą historię sprzedaży, zwrotów, bonów, faktur i ocen? Tego nie da się cofnąć.')) send({ type: 'clearSales' });
  };

  // ------------------------------------------------------------------ SPRZEDAŻ, ZWROTY, FAKTURY
  function renderSales() {
    const d = S.sales;
    if (!d || !S.me) return;
    $('salesRows').innerHTML = d.recent.map((r) => `
      <tr class="${r.demo ? 'demo' : ''}">
        <td>#${r.number}</td><td>${dateTimeOf(r.time)}</td><td>${r.items}</td>
        <td>${esc(r.method)}${r.loyalty ? ' <span class="tag green">karta</span>' : ''}${r.demo ? ' <span class="tag warn">DEMO</span>' : ''}${r.returned ? ' <span class="tag red">zwrot</span>' : ''}${r.nip ? ' <span class="tag">NIP</span>' : ''}${r.donation ? ' ' : ''}</td>
        <td>${esc(r.duration)}</td><td class="r"><b>${esc(r.total)}</b></td>
        <td class="actions-cell"><a href="/paragon/${r.number}-${esc(r.key)}.pdf" target="_blank">PDF</a>
          <button class="small ghost" data-return="${r.number}">↩ Zwrot</button>
          ${r.invoice ? `<a href="/faktura/${r.invoice.id}.pdf?${tokenQ()}" target="_blank">${esc(r.invoice.number)}</a>`
            : (r.demo ? '' : `<button class="small ghost" data-invoice="${r.number}">Faktura</button>`)}</td>
      </tr>`).join('') || '<tr><td colspan="7" class="empty">Jeszcze nic nie sprzedano</td></tr>';
    $('returnRows').innerHTML = d.returns.map((r) => `
      <tr><td>${r.id}</td><td>${dateTimeOf(r.time)}</td><td>#${r.saleNumber}</td><td>${esc(r.reason)}<br><small class="muted">${esc(r.method)}</small></td>
      <td>${esc(r.employee)}</td><td class="r"><b>${esc(r.total)}</b></td>
      <td class="actions-cell"><a href="/zwrot/${r.id}.pdf?${tokenQ()}" target="_blank">PDF</a></td></tr>`).join('')
      || '<tr><td colspan="7" class="empty">Brak zwrotów</td></tr>';
    $('invoiceRows').innerHTML = d.invoices.map((i) => `
      <tr><td><b>${esc(i.number)}</b><br><small class="muted">${dateOf(i.time)}</small></td><td>#${i.saleNumber}</td>
      <td>${esc(i.company)}<br><small class="muted">NIP ${esc(i.nip)}</small></td><td>${esc(i.employee)}</td>
      <td class="actions-cell"><a href="/faktura/${i.id}.pdf?${tokenQ()}" target="_blank">PDF</a></td></tr>`).join('')
      || '<tr><td colspan="5" class="empty">Brak faktur</td></tr>';
    $('voucherInfo').innerHTML = `Niewykorzystane: <b>${d.vouchers.openCount}</b> na <b>${esc(d.vouchers.openValue)}</b>`;
    $('voucherRows').innerHTML = d.vouchers.recent.map((v) => `
      <tr><td>${v.number}<br><small class="muted"><code>${esc(v.code)}</code></small></td><td>${dateTimeOf(v.time)}</td>
      <td>${v.containers || '<span class="muted">reszta</span>'}</td><td class="r"><b>${esc(v.amount)}</b></td>
      <td>${v.usedInSale ? `<span class="tag">wykorzystany #${v.usedInSale}</span>` : '<span class="tag green">aktywny</span>'}</td></tr>`).join('')
      || '<tr><td colspan="5" class="empty">Brak bonów</td></tr>';
  }
  $('salesRows').addEventListener('click', (e) => {
    const n = e.target.closest('[data-return]')?.dataset.return;
    if (n) send({ type: 'getSale', number: Number(n), purpose: 'return' });
    const inv = e.target.closest('[data-invoice]')?.dataset.invoice;
    if (inv) send({ type: 'getSale', number: Number(inv), purpose: 'invoice' });
  });

  function openReturnModal(sale) {
    const rows = sale.items.map((i) => `
      <tr><td>${picSvg(i, '')} ${esc(i.name)}<br><small class="muted">kupiono ${esc(i.amountText)}${i.returnedText ? ', zwrócono już ' + esc(i.returnedText) : ''} · zapłacono ${esc(i.paid)}</small></td>
      <td class="r" style="width:130px">${i.left > 0.0005
        ? `<input data-index="${i.index}" data-weighed="${i.weighed}" data-max="${i.left}" value="0" style="width:110px" inputmode="decimal"> ${i.weighed ? 'kg' : 'szt.'}`
        : '<span class="muted">zwrócono</span>'}</td></tr>`).join('');
    modal(`<h2>↩ Zwrot / korekta — paragon #${sale.number}</h2>
      <p class="muted">${dateTimeOf(sale.time)} · ${esc(sale.method)} · ${esc(sale.total)}${sale.demo ? ' · <b>DEMO</b>' : ''}</p>
      <form class="form" id="returnForm">
        <table><tbody>${rows}</tbody></table>
        <div class="grid2" style="margin-top:14px">
          <label>Powód<select name="reason"><option>Zwrot klienta</option><option>Reklamacja</option><option>Korekta błędu kasy</option><option>Uszkodzony produkt</option></select></label>
          <label>Sposób zwrotu pieniędzy<select name="method"><option>Gotówka</option><option>Zwrot na kartę</option><option>BLIK</option><option>Bon</option></select></label>
        </div>
        <p class="muted">Kwota zwrotu liczona jest z tego, co klient faktycznie zapłacił (po rabatach, z kaucją). Zwrócony towar wraca na stan magazynu.</p>
        <div class="actions"><button type="button" class="ghost" data-close>Anuluj</button><button class="danger">Zatwierdź zwrot</button></div>
      </form>`);
    $('returnForm').addEventListener('submit', (e) => {
      e.preventDefault();
      const items = [];
      for (const inp of e.target.querySelectorAll('input[data-index]')) {
        const v = parseQty(inp.value);
        if (Number.isNaN(v) || v < 0) { toast('Nieprawidłowa ilość', false); return; }
        if (v > Number(inp.dataset.max) + 0.0005) { toast('Nie można zwrócić więcej, niż kupiono', false); return; }
        if (inp.dataset.weighed !== 'true' && v !== Math.round(v)) { toast('Sztuki muszą być liczbą całkowitą', false); return; }
        if (v > 0) items.push({ index: Number(inp.dataset.index), amount: v });
      }
      if (!items.length) { toast('Wpisz ilość przy co najmniej jednym produkcie', false); return; }
      const f = new FormData(e.target);
      S.modalWaiting = true;
      send({ type: 'return', saleNumber: sale.number, items, reason: f.get('reason'), method: f.get('method') });
    });
  }

  function nipValid(nip) {
    const d = nip.replace(/\D/g, '');
    if (d.length !== 10) return false;
    const w = [6, 5, 7, 2, 3, 4, 5, 6, 7];
    const sum = w.reduce((a, x, i) => a + x * Number(d[i]), 0) % 11;
    return sum !== 10 && sum === Number(d[9]);
  }
  function openInvoiceModal(sale) {
    modal(`<h2>Faktura do paragonu #${sale.number}</h2>
      <p class="muted">${dateTimeOf(sale.time)} · ${esc(sale.total)} · dokument demonstracyjny (sklep do zabawy)</p>
      <form class="form" id="invoiceForm">
        <label>NIP nabywcy<input name="nip" required inputmode="numeric" value="${esc(sale.nip)}" placeholder="10 cyfr"></label>
        <label>Nazwa firmy<input name="company" required placeholder="np. Firma Przykładowa sp. z o.o."></label>
        <label>Adres<input name="address" placeholder="ulica, kod, miasto"></label>
        <div class="actions"><button type="button" class="ghost" data-close>Anuluj</button><button class="primary">Wystaw fakturę</button></div>
      </form>`);
    const f = $('invoiceForm');
    (sale.nip ? f.company : f.nip).focus();
    f.addEventListener('submit', (e) => {
      e.preventDefault();
      if (!nipValid(f.nip.value)) { toast('Nieprawidłowy NIP — sprawdź cyfry', false); return; }
      S.modalWaiting = true;
      send({ type: 'invoice', saleNumber: sale.number, nip: f.nip.value.replace(/\D/g, ''), company: f.company.value.trim(), address: f.address.value.trim() });
    });
  }

  // ------------------------------------------------------------------ PRODUKTY I MAGAZYN
  function runningPromosFor(p) {
    if (!S.promos) return [];
    return S.promos.items.filter((x) => x.running && x.active && (x.productCodes.includes(p.code) || (x.category && x.category === p.category)));
  }
  function renderProducts() {
    const p = S.products;
    if (!p || !S.me) return;
    const sel = $('productCategory');
    const current = sel.value;
    sel.innerHTML = '<option value="">Wszystkie kategorie</option>' + p.categories.map((c) => `<option>${esc(c)}</option>`).join('');
    sel.value = p.categories.includes(current) ? current : '';
    const q = $('productSearch').value.trim().toLowerCase();
    const items = p.items
      .filter((i) => (!sel.value || i.category === sel.value) && (!q || i.name.toLowerCase().includes(q) || i.code.includes(q) || (i.category || '').toLowerCase().includes(q)))
      .sort((a, b) => a.name.localeCompare(b.name, 'pl'));
    $('productRows').innerHTML = items.map((i) => {
      const kg = i.unit === 'Kilogram';
      const tags = [
        i.age ? '<span class="tag red">18+</span>' : '',
        i.withdrawn ? '<span class="tag red">wycofany</span>' : '',
        i.limit ? `<span class="tag warn">max ${i.limit} szt.</span>` : '',
        i.addedAt && Date.now() - i.addedAt < 14 * 864e5 ? '<span class="tag green">nowość</span>' : '',
        i.purchasePrice != null && i.price > 0 ? `<span class="tag">marża ${Math.round((i.price - i.purchasePrice) * 100 / i.price)}%</span>` : '',
        i.deposit ? `<span class="tag green">kaucja ${zl(i.deposit)}</span>` : '',
        i.promo ? '<span class="tag warn">drugi −50%</span>' : '',
        ...runningPromosFor(i).map((x) => `<span class="tag warn">${esc(x.describe)}</span>`),
        !i.hasBarcode ? '<span class="tag">bez kodu</span>' : '',
        i.isBag ? '<span class="tag">torba</span>' : '',
      ].join(' ');
      const low = i.stock <= i.minStock;
      return `<tr class="${low ? 'low' : ''}">
        <td>${productThumb(i)}<b>${esc(i.name)}</b> ${tags}<span class="sub">${esc([i.category, i.supplier, i.location].filter(Boolean).join(' · '))}</span></td>
        <td><code>${esc(i.code)}</code></td>
        <td class="r">${zl(i.price)}${kg ? '/kg' : ''}</td>
        <td class="r">${i.loyaltyPrice != null ? zl(i.loyaltyPrice) : '<span class="muted">–</span>'}</td>
        <td>${esc(i.vat)}</td>
        <td class="r" ${low ? 'style="color:var(--red)"' : ''}><b>${stockText(i.stock, kg)}</b> ${kg ? '' : 'szt.'}</td>
        <td class="r muted">${stockText(i.minStock, kg)}</td>
        <td class="actions-cell">
          <button class="small" data-delivery="${esc(i.code)}" title="Przyjmij dostawę">${ic('truck')}</button>
          <button class="small" data-writeoff="${esc(i.code)}" title="Odpisz stratę">${ic('packageMinus')}</button>
          <button class="small" data-card="${esc(i.code)}" title="Karta magazynowa i historia cen">${ic('history')}</button>
          <button class="small mgr" data-edit="${esc(i.code)}">${ic('edit')}Edytuj</button>
          <button class="small ghost mgr" data-copy="${esc(i.code)}" title="Kopiuj produkt">${ic('copy')}</button>
          <button class="small ghost mgr" data-delete="${esc(i.code)}" title="Usuń">${ic('trash')}</button>
        </td></tr>`;
    }).join('') || '<tr><td colspan="8" class="empty">Brak produktów</td></tr>';

    $('codesSection').hidden = !S.showCodes;
    if (S.showCodes) $('codes').innerHTML = codesHtml();
  }
  function codesHtml() {
    const p = S.products;
    const cards = p.items.filter((i) => i.hasBarcode && eanBits(i.code)).sort((a, b) => a.name.localeCompare(b.name, 'pl'))
      .map((i) => `<div class="code-card"><div class="n">${picSvg(i, '')} ${esc(i.name)}</div>${barcodeSvg(i.code)}<div class="c">${esc(i.code)}</div><div class="muted">${zl(i.price)}</div></div>`);
    const coupons = p.coupons.map((c) => `<div class="code-card" style="border-color:var(--teal)"><div class="n">KUPON: ${esc(c.name)}</div>${barcodeSvg(c.code)}<div class="c">${esc(c.code)}</div><div class="muted">${esc(c.conditions)}</div></div>`);
    return coupons.concat(cards).join('');
  }
  $('productSearch').addEventListener('input', renderProducts);
  $('productCategory').addEventListener('change', renderProducts);
  $('codesBtn').onclick = () => { S.showCodes = !S.showCodes; renderProducts(); };
  $('printCodesBtn').onclick = () => printHtml(`<div class="codes">${codesHtml()}</div>`);
  $('addProductBtn').onclick = () => openProductModal(null);
  $('deliveryBtn').onclick = () => openDeliveryModal(null);
  $('shelfBtn').onclick = () => openShelfModal();
  $('shortDateBtn').onclick = () => openShortDateModal();
  $('importBtn').onclick = () => openImportModal();

  document.addEventListener('click', (e) => {
    const t = e.target.closest('button, a');
    if (!t) return;
    if (t.dataset.edit) openProductModal(t.dataset.edit);
    else if (t.dataset.delivery) openDeliveryModal(t.dataset.delivery);
    else if (t.dataset.writeoff) openWriteOffModal(t.dataset.writeoff);
    else if (t.dataset.card) send({ type: 'stockCard', code: t.dataset.card });
    else if (t.dataset.copy) {
      const nc = prompt('Kod nowego produktu (EAN albo PLU):', '');
      if (nc) send({ type: 'duplicateProduct', code: t.dataset.copy, newCode: nc.trim() });
    }
    else if (t.dataset.delete) {
      const p = S.products.items.find((i) => i.code === t.dataset.delete);
      if (p && confirm(`Usunąć produkt „${p.name}”?`)) send({ type: 'deleteProduct', code: p.code });
    } else if (t.dataset.addCode) openProductModal(null, t.dataset.addCode);
    else if (t.dataset.dismiss) send({ type: 'dismissUnknown', code: t.dataset.dismiss });
    else if (t.hasAttribute('data-close')) closeModal();
  });

  async function resizeImage(file) {
    const url = URL.createObjectURL(file);
    try {
      const img = await new Promise((ok, fail) => { const i = new Image(); i.onload = () => ok(i); i.onerror = fail; i.src = url; });
      const max = 360, scale = Math.min(1, max / Math.max(img.width, img.height));
      const c = document.createElement('canvas');
      c.width = Math.round(img.width * scale); c.height = Math.round(img.height * scale);
      c.getContext('2d').drawImage(img, 0, 0, c.width, c.height);
      return c.toDataURL('image/jpeg', 0.85);
    } finally { URL.revokeObjectURL(url); }
  }

  function openProductModal(code, newCode) {
    const p = code ? S.products.items.find((i) => i.code === code) : null;
    const v = p || {
      code: newCode || '', name: '', emoji: 'other', price: 0, loyaltyPrice: null, vat: 'A', unit: 'Piece', promo: null,
      age: false, hasBarcode: true, isBag: false, deposit: 0, stock: 0, minStock: 5, category: '', supplier: '', imageVersion: 0,
      allergens: [], location: '', purchasePrice: null, withdrawn: false, content: '',
    };
    const pics = (window.ICONS && window.ICONS.pic) || {};
    const curPic = picKey(v);
    const allergens = (S.settings && S.settings.allergens) || [];
    const imgSrc = p && p.imageVersion > 0 ? `/img/${encodeURIComponent(p.code)}.jpg?v=${p.imageVersion}` : '';
    modal(`<h2>${p ? 'Edytuj produkt' : 'Nowy produkt'}</h2>
      <form class="form" id="productForm">
        <div class="grid2">
          <label>Kod kreskowy (EAN) albo kod PLU<input name="code" required value="${esc(v.code)}" placeholder="np. 5901234123457"></label>
          <label>Nazwa<input name="name" required value="${esc(v.name)}" placeholder="np. Mleko 2% 1 l"></label>
        </div>
        <div class="grid3">
          <label>Cena zakupu (zł)<input name="purchasePrice" inputmode="decimal" value="${v.purchasePrice != null ? zlInput(v.purchasePrice) : ''}" placeholder="do marży"></label>
          <label>Cena (zł)<input name="price" required inputmode="decimal" value="${p ? zlInput(v.price) : ''}" placeholder="np. 3,49"></label>
          <label>Cena z kartą (zł)<input name="loyaltyPrice" inputmode="decimal" value="${v.loyaltyPrice != null ? zlInput(v.loyaltyPrice) : ''}" placeholder="brak"></label>
        </div>
        <div class="grid3">
          <label>VAT<select name="vat"><option value="A">A 23%</option><option value="B">B 8%</option><option value="C">C 5%</option><option value="Z">poza VAT</option></select></label>
          <label>Sprzedaż<select name="unit"><option value="Piece">na sztuki</option><option value="Kilogram">na wagę (cena za kg)</option></select></label>
          <label>Promocja na produkcie<select name="promo"><option value="">brak</option><option value="SecondHalfPrice">drugi 50% taniej</option></select></label>
        </div>
        <div class="grid3">
          <label>Kategoria<input name="category" list="catList" value="${esc(v.category)}" placeholder="np. Nabiał"></label>
          <label>Dostawca<input name="supplier" list="supList" value="${esc(v.supplier)}" placeholder="np. Hurtownia nabiału"></label>
          <label>Kaucja za opakowanie<select name="deposit"><option value="0">brak</option><option value="50">0,50 zł (plastik, puszka)</option><option value="100">1,00 zł (szkło zwrotne)</option></select></label>
        </div>
        <datalist id="catList">${S.products.categories.map((c) => `<option value="${esc(c)}">`).join('')}</datalist>
        <datalist id="supList">${S.products.suppliers.map((c) => `<option value="${esc(c)}">`).join('')}</datalist>
        <div class="grid3">
          <label>Stan magazynu<input name="stock" inputmode="decimal" value="${stockText(v.stock, v.unit === 'Kilogram').replace(' kg', '')}"></label>
          <label>Ostrzegaj poniżej<input name="minStock" inputmode="decimal" value="${stockText(v.minStock, v.unit === 'Kilogram').replace(' kg', '')}"></label>
          <label>Gdzie leży w sklepie<input name="location" value="${esc(v.location || '')}" placeholder="np. Alejka 3, regał B"></label>
        </div>
        <div class="grid2">
          <label>Zawartość opakowania<input name="content" value="${esc(v.content || '')}" placeholder="z nazwy, np. 500 g (do ceny za kg)"></label>
          <label class="check" style="align-self:end"><input type="checkbox" name="withdrawn" ${v.withdrawn ? 'checked' : ''}> Wycofany ze sprzedaży</label>
          <label>Limit na klienta<input name="limit" type="number" min="0" max="999" value="${v.limit || 0}" title="0 = bez limitu, np. 2 przy superofercie"></label>
        </div>
        <div class="label-like">Alergeny</div>
        <div class="chips">${allergens.map((a) => `<label><input type="checkbox" name="allergen" value="${a.key}" ${(v.allergens || []).includes(a.key) ? 'checked' : ''}>${esc(a.label)}</label>`).join('')}</div>
        <div class="label-like">Obrazek na kasie (gdy nie ma zdjęcia)</div>
        <div class="pic-grid">${Object.keys(pics).map((k) => `<label><input type="radio" name="pic" value="${k}" ${k === curPic ? 'checked' : ''}>${ic(k, 'pic')}${esc(pics[k].label)}</label>`).join('')}</div>
        <label class="check"><input type="checkbox" name="age" ${v.age ? 'checked' : ''}> Alkohol / produkt 18+ (kasa wezwie obsługę)</label>
        <label class="check"><input type="checkbox" name="noBarcode" ${v.hasBarcode ? '' : 'checked'}> Bez kodu kreskowego — klient wybiera go w zakładce „Bez kodu”</label>
        <label class="check"><input type="checkbox" name="isBag" ${v.isBag ? 'checked' : ''}> Torba — proponowana przed płatnością</label>
        ${p ? `<div class="toolbar" style="margin-top:8px">
          ${imgSrc ? `<img class="preview-img" src="${imgSrc}" alt="">` : ''}
          <label class="btn" style="cursor:pointer">${ic('camera')} ${imgSrc ? 'Zmień zdjęcie' : 'Dodaj zdjęcie'}<input type="file" id="photoInput" accept="image/*" hidden></label>
          ${imgSrc ? '<button type="button" class="ghost" id="photoRemove">Usuń zdjęcie</button>' : ''}
          <span class="muted">Zdjęcie pojawi się na kasie zamiast obrazka.</span></div>` : '<p class="muted">Zdjęcie dodasz po zapisaniu produktu (Edytuj).</p>'}
        <div class="actions"><button type="button" class="ghost" data-close>Anuluj</button><button class="primary">Zapisz</button></div>
      </form>`);
    const f = $('productForm');
    f.vat.value = v.vat; f.unit.value = v.unit; f.promo.value = v.promo || ''; f.deposit.value = String(v.deposit || 0);
    if (p) {
      $('photoInput').addEventListener('change', async (e) => {
        const file = e.target.files[0];
        if (!file) return;
        try {
          const data = await resizeImage(file);
          send({ type: 'setImage', code: p.code, data });
          closeModal();
        } catch (err) { toast('Nie udało się wczytać zdjęcia', false); }
      });
      $('photoRemove')?.addEventListener('click', () => { send({ type: 'setImage', code: p.code, data: '' }); closeModal(); });
    }
    f.addEventListener('submit', (e) => {
      e.preventDefault();
      const price = parseZl(f.price.value);
      const loyalty = parseZl(f.loyaltyPrice.value);
      const stock = parseQty(f.stock.value || '0');
      const minStock = parseQty(f.minStock.value || '0');
      if (price == null || Number.isNaN(price) || price < 0) { toast('Podaj poprawną cenę, np. 3,49', false); return; }
      if (Number.isNaN(loyalty)) { toast('Nieprawidłowa cena z kartą', false); return; }
      const purchase = parseZl(f.purchasePrice.value);
      if (Number.isNaN(purchase)) { toast('Nieprawidłowa cena zakupu', false); return; }
      if (Number.isNaN(stock) || Number.isNaN(minStock)) { toast('Nieprawidłowy stan magazynu', false); return; }
      const product = {
        code: f.code.value.trim(), name: f.name.value.trim(), emoji: (f.querySelector('input[name=pic]:checked') || {}).value || 'other', price,
        loyaltyPrice: loyalty == null ? null : loyalty, vat: f.vat.value, unit: f.unit.value, promo: f.promo.value || null,
        age: f.age.checked, hasBarcode: !f.noBarcode.checked, isBag: f.isBag.checked, deposit: Number(f.deposit.value),
        stock, minStock, category: f.category.value.trim(), supplier: f.supplier.value.trim(), imageVersion: v.imageVersion || 0,
        allergens: [...f.querySelectorAll('input[name=allergen]:checked')].map((x) => x.value), location: f.location.value.trim(),
        purchasePrice: purchase == null ? null : purchase, withdrawn: f.withdrawn.checked, content: f.content.value.trim(),
        limit: Math.max(0, Math.min(999, Number(f.limit.value) || 0)), addedAt: v.addedAt || 0,
      };
      S.modalWaiting = true;
      send({ type: 'saveProduct', product, originalCode: p ? p.code : '' });
    });
    (p || newCode ? f.name : f.code).focus();
  }

  function productOptions(filter = () => true) {
    return S.products.items.filter(filter).slice().sort((a, b) => a.name.localeCompare(b.name, 'pl'))
      .map((i) => `<option value="${esc(i.code)}">${esc(i.name)} — stan ${stockText(i.stock, i.unit === 'Kilogram')} ${i.unit === 'Kilogram' ? 'kg' : 'szt.'}</option>`).join('');
  }

  function openDeliveryModal(code) {
    modal(`<h2>Przyjęcie dostawy</h2>
      <form class="form" id="deliveryForm">
        <label>Produkt<select name="code">${productOptions()}</select></label>
        <div class="grid2">
          <label>Ilość (szt. albo kg)<input name="amount" required inputmode="decimal" placeholder="np. 24"></label>
          <label>Dokument / dostawca<input name="note" placeholder="np. WZ 12/2026, Hurtownia"></label>
        </div>
        <label>Data ważności (opcjonalnie)<input name="expiry" type="date"></label>
        <div class="actions"><button type="button" class="ghost" data-close>Anuluj</button><button class="primary">Przyjmij</button></div>
      </form>`);
    const f = $('deliveryForm');
    if (code) f.code.value = code;
    f.amount.focus();
    f.addEventListener('submit', (e) => {
      e.preventDefault();
      const amount = parseQty(f.amount.value);
      if (Number.isNaN(amount) || amount <= 0) { toast('Podaj ilość większą od zera', false); return; }
      S.modalWaiting = true;
      send({ type: 'delivery', code: f.code.value, amount, note: f.note.value.trim(), expiry: f.expiry.value });
    });
  }

  // Etykiety cenowe na półkę
  function shelfLabel(p) {
    const kg = p.unit === 'Kilogram';
    const [zlPart, grPart] = zlInput(p.price).split(',');
    const promos = runningPromosFor(p);
    return `<div class="shelf">
      <div class="nm">${esc(p.name)}</div>
      <div class="pr">${zlPart},${grPart} <span>zł${kg ? '/kg' : ''}</span></div>
      <div class="un">${kg ? 'cena za 1 kg' : 'cena za 1 szt.'}${p.deposit ? ` · + kaucja ${zl(p.deposit)}` : ''}</div>
      ${p.loyaltyPrice != null ? `<div class="card">z kartą ${zl(p.loyaltyPrice)}${kg ? '/kg' : ''}</div>` : ''}
      ${promos.map((x) => `<span class="promo">${esc(x.describe)}</span>`).join(' ')}
      ${p.hasBarcode && eanBits(p.code) ? barcodeSvg(p.code, '') : ''}
      <div class="cd">${esc(p.code)} · ${dateOf(Date.now())}</div>
    </div>`;
  }
  function openShelfModal() {
    const cats = S.products.categories;
    modal(`<h2>Etykiety cenowe na półki</h2>
      <form class="form" id="shelfForm">
        <div class="toolbar">
          <select id="shelfCat"><option value="">Wszystkie kategorie</option>${cats.map((c) => `<option>${esc(c)}</option>`).join('')}</select>
          <button type="button" class="small" id="shelfAll">Zaznacz wszystkie</button>
          <button type="button" class="small ghost" id="shelfNone">Odznacz</button>
        </div>
        <div class="pick-list" id="shelfList"></div>
        <p class="muted">Etykieta ma cenę, cenę z kartą, promocję, kaucję i kod kreskowy. Drukuj na A4 (3 w rzędzie).</p>
        <div class="actions"><button type="button" class="ghost" data-close>Anuluj</button><button class="primary">Drukuj zaznaczone</button></div>
      </form>`);
    const fill = () => {
      const cat = $('shelfCat').value;
      $('shelfList').innerHTML = S.products.items.filter((i) => !cat || i.category === cat).sort((a, b) => a.name.localeCompare(b.name, 'pl'))
        .map((i) => `<label><input type="checkbox" value="${esc(i.code)}" checked> ${picSvg(i, '')} ${esc(i.name)} — ${zl(i.price)}</label>`).join('');
    };
    fill();
    $('shelfCat').onchange = fill;
    $('shelfAll').onclick = () => $('shelfList').querySelectorAll('input').forEach((i) => { i.checked = true; });
    $('shelfNone').onclick = () => $('shelfList').querySelectorAll('input').forEach((i) => { i.checked = false; });
    $('shelfForm').addEventListener('submit', (e) => {
      e.preventDefault();
      const codes = [...$('shelfList').querySelectorAll('input:checked')].map((i) => i.value);
      if (!codes.length) { toast('Zaznacz produkty', false); return; }
      const html = codes.map((c) => S.products.items.find((p) => p.code === c)).filter(Boolean).map(shelfLabel).join('');
      closeModal();
      printHtml(`<div class="labels-grid">${html}</div>`);
    });
  }

  // Krótka data
  function openShortDateModal() {
    modal(`<h2>Krótka data — etykiety z obniżką</h2>
      <p class="muted">Naklej etykietę na produkt z krótkim terminem. Klient skanuje etykietę zamiast kodu produktu — kasa policzy obniżoną cenę. Każda etykieta działa raz.</p>
      <form class="form" id="shortForm">
        <label>Produkt<select name="code">${productOptions((i) => i.unit !== 'Kilogram')}</select></label>
        <div class="grid2">
          <label>Obniżka<select name="percent"><option value="20">−20%</option><option value="30" selected>−30%</option><option value="50">−50%</option><option value="70">−70%</option></select></label>
          <label>Ile etykiet<input name="count" inputmode="numeric" value="3"></label>
        </div>
        <div class="actions"><button type="button" class="ghost" data-close>Anuluj</button><button class="primary">Utwórz i drukuj</button></div>
      </form>`);
    $('shortForm').addEventListener('submit', (e) => {
      e.preventDefault();
      const f = e.target;
      const count = Number(f.count.value);
      if (!Number.isInteger(count) || count < 1 || count > 50) { toast('Od 1 do 50 etykiet', false); return; }
      send({ type: 'createLabels', code: f.code.value, percent: Number(f.percent.value), count });
    });
  }
  function stickerHtml(l) {
    return `<div class="sticker"><div class="big">KRÓTKA DATA −${l.percent}%</div><div><b>${esc(l.product)}</b></div>
      <div><span class="old">${esc(l.oldPrice)}</span> → <span class="new">${esc(l.newPrice)}</span></div>${barcodeSvg(l.code, '')}<div class="cd" style="font-family:monospace;font-size:10px">${esc(l.code)}</div></div>`;
  }
  function showShortDateLabels(labels) {
    modal(`<h2>Etykiety gotowe (${labels.length})</h2>
      <div class="labels-grid">${labels.map(stickerHtml).join('')}</div>
      <p class="muted">Wydrukuj i naklej — albo pokaż kod z ekranu kamerze kasy.</p>
      <div class="actions"><button type="button" class="ghost" data-close>Zamknij</button><button class="primary" id="printStickers">Drukuj</button></div>`);
    $('printStickers').onclick = () => printHtml(`<div class="labels-grid">${labels.map(stickerHtml).join('')}</div>`);
  }

  // Import z Excela (CSV)
  function parseCsv(text) {
    text = text.replace(/^﻿/, '');
    const first = text.split(/\r?\n/)[0] || '';
    const delim = [';', '\t', ','].map((d) => [d, first.split(d).length]).sort((a, b) => b[1] - a[1])[0][0];
    const rows = []; let row = [], cell = '', quoted = false;
    for (let i = 0; i < text.length; i++) {
      const ch = text[i];
      if (quoted) {
        if (ch === '"') { if (text[i + 1] === '"') { cell += '"'; i++; } else quoted = false; } else cell += ch;
      } else if (ch === '"') quoted = true;
      else if (ch === delim) { row.push(cell); cell = ''; }
      else if (ch === '\n' || ch === '\r') { if (ch === '\r' && text[i + 1] === '\n') i++; row.push(cell); rows.push(row); row = []; cell = ''; }
      else cell += ch;
    }
    if (cell || row.length) { row.push(cell); rows.push(row); }
    return rows.filter((r) => r.some((c) => c.trim()));
  }
  const norm = (s) => s.toLowerCase().trim().replace(/ą/g, 'a').replace(/ć/g, 'c').replace(/ę/g, 'e').replace(/ł/g, 'l')
    .replace(/ń/g, 'n').replace(/ó/g, 'o').replace(/ś/g, 's').replace(/[źż]/g, 'z');
  const COLS = {
    code: ['kod', 'ean', 'kod kreskowy', 'code'], name: ['produkt', 'nazwa', 'name'], price: ['cena', 'price'],
    loyaltyPrice: ['cena z karta', 'cena karta'], vat: ['vat', 'ptu'], unit: ['jednostka', 'jm', 'j.m.'],
    stock: ['stan', 'ilosc'], minStock: ['minimum', 'min', 'stan minimalny'], deposit: ['kaucja'],
    category: ['kategoria'], supplier: ['dostawca'], emoji: ['emoji', 'ikona'],
  };
  function rowsToProducts(rows) {
    const header = rows[0].map(norm);
    const idx = {};
    Object.entries(COLS).forEach(([k, names]) => { const i = header.findIndex((h) => names.includes(h)); if (i >= 0) idx[k] = i; });
    if (idx.code == null || idx.name == null || idx.price == null) throw new Error('Brakuje kolumn Kod, Produkt (lub Nazwa) i Cena');
    const out = [], errors = [];
    rows.slice(1).forEach((r, n) => {
      const get = (k) => (idx[k] != null ? (r[idx[k]] || '').trim() : null);
      const code = get('code');
      if (!code) return;
      const existing = S.products.items.find((p) => p.code === code);
      const base = existing ? { ...existing } : {
        code, name: '', emoji: 'other', price: 0, loyaltyPrice: null, vat: 'A', unit: 'Piece', promo: null, age: false,
        hasBarcode: true, isBag: false, deposit: 0, stock: 0, minStock: 0, category: '', supplier: '', imageVersion: 0,
      };
      const price = parseZl(get('price'));
      if (price == null || Number.isNaN(price)) { errors.push(`wiersz ${n + 2}: zła cena`); return; }
      base.name = get('name') || base.name; base.price = price;
      if (get('loyaltyPrice') != null) { const v = parseZl(get('loyaltyPrice')); base.loyaltyPrice = v == null || Number.isNaN(v) ? null : v; }
      if (get('vat')) { const v = get('vat').toUpperCase(); base.vat = v.startsWith('B') || v.includes('8') ? 'B' : v.startsWith('C') || v.startsWith('5') || v.includes(' 5') ? 'C' : 'A'; }
      if (get('unit')) base.unit = /kg/i.test(get('unit')) ? 'Kilogram' : 'Piece';
      if (get('stock')) { const v = parseQty(get('stock')); if (!Number.isNaN(v)) base.stock = v; }
      if (get('minStock')) { const v = parseQty(get('minStock')); if (!Number.isNaN(v)) base.minStock = v; }
      if (get('deposit')) { const v = parseZl(get('deposit')); if (v != null && !Number.isNaN(v)) base.deposit = v; }
      if (get('category') != null && get('category') !== '') base.category = get('category');
      if (get('supplier') != null && get('supplier') !== '') base.supplier = get('supplier');
      if (get('emoji')) base.emoji = get('emoji');
      out.push(base);
    });
    return { products: out, errors };
  }
  function openImportModal() {
    modal(`<h2>Import produktów z Excela</h2>
      <p class="muted">W Excelu albo Arkuszach Google zapisz tabelę jako <b>CSV</b>. Potrzebne kolumny: <b>Kod</b>, <b>Produkt</b>, <b>Cena</b>.
      Opcjonalnie: Cena z kartą, VAT, Jednostka, Stan, Minimum, Kaucja, Kategoria, Dostawca, Emoji.
      Najprościej: pobierz <a href="/export/magazyn.csv?${tokenQ()}">obecny magazyn</a>, popraw w Excelu i wczytaj z powrotem. Istniejące kody zostaną zaktualizowane, nowe — dodane.</p>
      <form class="form" id="importForm">
        <label>Plik CSV<input type="file" id="importFile" accept=".csv,text/csv,.txt"></label>
        <div id="importPreview"></div>
        <div class="actions"><button type="button" class="ghost" data-close>Anuluj</button><button class="primary" id="importGo" disabled>Importuj</button></div>
      </form>`);
    let parsed = null;
    $('importFile').addEventListener('change', async (e) => {
      const file = e.target.files[0];
      if (!file) return;
      try {
        parsed = rowsToProducts(parseCsv(await file.text()));
        const fresh = parsed.products.filter((p) => !S.products.items.some((x) => x.code === p.code)).length;
        $('importPreview').innerHTML = `<p><b>${parsed.products.length}</b> produktów: <b>${fresh}</b> nowych, <b>${parsed.products.length - fresh}</b> do aktualizacji${parsed.errors.length ? `, pominięto ${parsed.errors.length} (${esc(parsed.errors.slice(0, 3).join('; '))})` : ''}.</p>
          <div class="table-wrap" style="max-height:240px"><table><thead><tr><th>Kod</th><th>Produkt</th><th class="r">Cena</th><th class="r">Stan</th><th>Kategoria</th></tr></thead><tbody>
          ${parsed.products.slice(0, 50).map((p) => `<tr><td><code>${esc(p.code)}</code></td><td>${picSvg(p, '')} ${esc(p.name)}</td><td class="r">${zl(p.price)}</td><td class="r">${stockText(p.stock, p.unit === 'Kilogram')}</td><td>${esc(p.category)}</td></tr>`).join('')}
          </tbody></table></div>`;
        $('importGo').disabled = !parsed.products.length;
      } catch (err) {
        parsed = null;
        $('importPreview').innerHTML = `<p style="color:var(--red)"><b>${esc(err.message)}</b></p>`;
        $('importGo').disabled = true;
      }
    });
    $('importForm').addEventListener('submit', (e) => {
      e.preventDefault();
      if (!parsed) return;
      S.modalWaiting = true;
      send({ type: 'importProducts', products: parsed.products });
    });
  }

  // ------------------------------------------------------------------ ZAMÓWIENIA I INWENTARYZACJE
  function renderOrders() {
    const o = S.orders;
    if (!o || !S.me) return;
    $('orderList').innerHTML = o.items.map((ord) => {
      const editable = ord.status !== 'Received';
      const tag = { Draft: 'warn', Ordered: '', Received: 'green' }[ord.status];
      return `<section class="card order-card" data-order="${ord.id}">
        <div class="head"><h3>Zamówienie nr ${ord.id} — ${esc(ord.supplier)}</h3>
          <span class="tag ${tag}">${esc(ord.statusLabel)}</span>
          <span class="muted">utworzono ${dateTimeOf(ord.createdAt)} (${esc(ord.createdBy)})${ord.orderedAt ? ' · wysłano ' + dateTimeOf(ord.orderedAt) : ''}${ord.receivedAt ? ' · przyjęto ' + dateTimeOf(ord.receivedAt) : ''}</span></div>
        <table><thead><tr><th>Produkt</th><th class="r">Stan / min.</th><th class="r">Ilość</th></tr></thead><tbody>
        ${ord.lines.map((l) => `<tr><td>${picSvg(l, '')} ${esc(l.name)} <small class="muted"><code>${esc(l.code)}</code></small></td>
          <td class="r muted">${stockText(l.stock, l.weighed)} / ${stockText(l.minStock, l.weighed)}</td>
          <td class="r">${editable ? `<input class="qty" data-code="${esc(l.code)}" value="${stockText(l.quantity, l.weighed).replace(' kg', '').replace('.', ',')}" inputmode="decimal"> ${l.weighed ? 'kg' : 'szt.'}` : `<b>${stockText(l.quantity, l.weighed)}</b> ${l.weighed ? '' : 'szt.'}`}</td></tr>`).join('')}
        </tbody></table>
        ${editable ? `<input class="note" placeholder="Uwagi do zamówienia" value="${esc(ord.note)}" style="width:100%;margin-top:10px">` : (ord.note ? `<p class="muted">${esc(ord.note)}</p>` : '')}
        <div class="toolbar" style="margin:12px 0 0">
          ${editable ? '<button class="small" data-act="save">Zapisz zmiany</button>' : ''}
          ${ord.status === 'Draft' ? '<button class="small primary" data-act="sent">Oznacz jako wysłane</button>' : ''}
          ${editable ? '<button class="small ok" data-act="receive">Przyjmij dostawę</button>' : ''}
          <button class="small ghost" data-act="print">Drukuj</button>
          <a href="/export/zamowienie-${ord.id}.csv?${tokenQ()}">CSV</a>
          ${editable ? '<button class="small ghost" data-act="delete">Usuń</button>' : ''}
        </div></section>`;
    }).join('') || '<div class="card empty">Brak zamówień. Kliknij „Utwórz zamówienia z braków”.</div>';
    $('inventoryList').innerHTML = o.inventories.map((r) => {
      const diffs = r.lines.filter((l) => l.diff);
      return `<section class="card"><details><summary>Inwentaryzacja nr ${r.id} — ${dateTimeOf(r.time)} — ${esc(r.employee)} — ${r.count} produktów, różnice: ${diffs.length}</summary>
        <table style="margin-top:10px"><thead><tr><th>Produkt</th><th class="r">Było w systemie</th><th class="r">Policzono</th><th class="r">Różnica</th></tr></thead><tbody>
        ${r.lines.map((l) => `<tr><td>${esc(l.name)}</td><td class="r">${esc(l.before)}</td><td class="r"><b>${esc(l.counted)}</b></td><td class="r" style="color:${l.diff ? 'var(--red)' : 'var(--green)'}">${esc(l.diff || 'zgodne')}</td></tr>`).join('')}
        </tbody></table></details></section>`;
    }).join('') || '<div class="card empty">Brak inwentaryzacji.</div>';
  }
  $('createOrdersBtn').onclick = () => send({ type: 'createOrders' });
  $('orderList').addEventListener('click', (e) => {
    const btn = e.target.closest('[data-act]');
    if (!btn) return;
    const card = btn.closest('[data-order]');
    const id = Number(card.dataset.order);
    const ord = S.orders.items.find((x) => x.id === id);
    const act = btn.dataset.act;
    const collect = () => [...card.querySelectorAll('input.qty')].map((i) => ({ code: i.dataset.code, quantity: parseQty(i.value) }));
    if (act === 'save' || act === 'receive' || act === 'sent') {
      const lines = collect();
      if (lines.some((l) => Number.isNaN(l.quantity) || l.quantity < 0)) { toast('Sprawdź ilości', false); return; }
      send({ type: 'saveOrder', id, lines, note: card.querySelector('input.note')?.value || '' });
      if (act === 'sent') send({ type: 'orderSent', id });
      if (act === 'receive' && confirm(`Przyjąć całą dostawę z zamówienia nr ${id}? Stany magazynu zostaną zwiększone.`)) send({ type: 'receiveOrder', id });
    } else if (act === 'delete') {
      if (confirm(`Usunąć zamówienie nr ${id}?`)) send({ type: 'deleteOrder', id });
    } else if (act === 'print') {
      printHtml(`<h2>Zamówienie nr ${ord.id} — ${esc(ord.supplier)}</h2><p>${esc(S.store)} · ${dateOf(Date.now())} · status: ${esc(ord.statusLabel)}</p>
        <table border="1" cellpadding="6" style="border-collapse:collapse;width:100%"><tr><th>Kod</th><th>Produkt</th><th>Ilość</th></tr>
        ${ord.lines.map((l) => `<tr><td>${esc(l.code)}</td><td>${esc(l.name)}</td><td>${stockText(l.quantity, l.weighed)} ${l.weighed ? '' : 'szt.'}</td></tr>`).join('')}</table>
        ${ord.note ? `<p>Uwagi: ${esc(ord.note)}</p>` : ''}`);
    }
  });

  // ------------------------------------------------------------------ PROMOCJE I LOJALNOŚĆ
  let calMonth = new Date(); calMonth.setDate(1);
  function renderPromoCalendar() {
    const p = S.promos;
    if (!p) return;
    const y = calMonth.getFullYear(), m = calMonth.getMonth();
    const names = ['styczeń', 'luty', 'marzec', 'kwiecień', 'maj', 'czerwiec', 'lipiec', 'sierpień', 'wrzesień', 'październik', 'listopad', 'grudzień'];
    $('calTitle').textContent = `${names[m]} ${y}`;
    const pad = (n) => String(n).padStart(2, '0');
    const days = new Date(y, m + 1, 0).getDate();
    const lead = (new Date(y, m, 1).getDay() + 6) % 7;
    const today = new Date();
    let html = ['pn', 'wt', 'śr', 'cz', 'pt', 'sb', 'nd'].map((d) => `<div class="cal-head">${d}</div>`).join('');
    for (let i = 0; i < lead; i++) html += '<div class="cal-day empty"></div>';
    for (let d = 1; d <= days; d++) {
      const key = `${y}-${pad(m + 1)}-${pad(d)}`;
      const on = p.items.filter((x) => x.active && (!x.validFrom || x.validFrom <= key) && (!x.validTo || x.validTo >= key));
      const isToday = today.getFullYear() === y && today.getMonth() === m && today.getDate() === d;
      html += `<div class="cal-day ${isToday ? 'today' : ''}"><div class="cal-n">${d}</div>${on.slice(0, 3).map((x) => `<div class="cal-promo" title="${esc(x.name)} · ${esc(x.describe)}">${esc(x.name)}</div>`).join('')}${on.length > 3 ? `<div class="muted small">+${on.length - 3}</div>` : ''}</div>`;
    }
    $('promoCal').innerHTML = html;
  }
  $('calPrev').onclick = () => { calMonth.setMonth(calMonth.getMonth() - 1); renderPromoCalendar(); };
  $('calNext').onclick = () => { calMonth.setMonth(calMonth.getMonth() + 1); renderPromoCalendar(); };
  function renderPromos() {
    const p = S.promos;
    if (!p || !S.me) return;
    $('promoRows').innerHTML = p.items.map((x) => `
      <tr><td><b>${esc(x.name)}</b>${x.loyaltyOnly ? ' <span class="tag green">z kartą</span>' : ''}</td>
      <td>${esc(x.kindLabel)}<br><small class="muted">${esc(x.describe)}</small></td>
      <td>${esc(x.targets)}</td>
      <td>${esc(x.whenText) || '<span class="muted">zawsze</span>'}</td>
      <td>${!x.active ? '<span class="tag">wyłączona</span>' : x.running ? '<span class="tag green">trwa teraz</span>' : '<span class="tag warn">poza godzinami / datami</span>'}</td>
      <td class="actions-cell mgr">
        <button class="small" data-promo-toggle="${esc(x.id)}">${x.active ? 'Wyłącz' : 'Włącz'}</button>
        <button class="small" data-promo-edit="${esc(x.id)}">${ic('edit')}</button>
        <button class="small ghost" data-promo-delete="${esc(x.id)}">${ic('trash')}</button></td></tr>`).join('')
      || '<tr><td colspan="6" class="empty">Brak promocji</td></tr>';
    renderPromoCalendar();
    $('rewardRows').innerHTML = p.rewards.map((r) => `<tr><td>${ic('gift')} ${esc(r.name)}</td><td class="r"><b>${r.points} pkt</b></td></tr>`).join('');
    $('giftRows').innerHTML = p.giftCards.map((g) => `
      <tr><td>${g.number}<br><small class="muted"><code>${esc(g.code)}</code></small></td><td>${dateOf(g.createdAt)}<br><small class="muted">${esc(g.createdBy)}</small></td>
      <td class="r">${esc(g.initial)}</td><td class="r"><b>${esc(g.balance)}</b>${g.empty ? '<br><span class="tag">wykorzystana</span>' : ''}</td>
      <td class="actions-cell"><button class="small ghost" data-gift-print="${esc(g.code)}">${ic('printer')}</button></td></tr>`).join('')
      || '<tr><td colspan="5" class="empty">Brak kart</td></tr>';
    $('labelRows').innerHTML = p.labels.slice(0, 20).map((l) => `
      <tr><td>${picSvg(l, '')} ${esc(l.product)}</td><td>−${l.percent}%<br><small class="muted">${esc(l.newPrice)}</small></td><td><code>${esc(l.code)}</code></td>
      <td>${l.usedInSale ? `<span class="tag">sprzedana #${l.usedInSale}</span>` : '<span class="tag green">czeka</span>'}</td></tr>`).join('')
      || '<tr><td colspan="4" class="empty">Brak etykiet</td></tr>';
  }
  $('addPromoBtn').onclick = () => openPromoModal(null);
  $('view-promos').addEventListener('click', (e) => {
    const t = e.target.closest('button');
    if (!t) return;
    if (t.dataset.promoEdit) openPromoModal(t.dataset.promoEdit);
    if (t.dataset.promoDelete) {
      const p = S.promos.items.find((x) => x.id === t.dataset.promoDelete);
      if (p && confirm(`Usunąć promocję „${p.name}”?`)) send({ type: 'deletePromotion', id: p.id });
    }
    if (t.dataset.promoToggle) {
      const p = S.promos.items.find((x) => x.id === t.dataset.promoToggle);
      if (p) send({ type: 'togglePromotion', id: p.id, active: !p.active });
    }
    if (t.dataset.giftPrint) {
      const g = S.promos.giftCards.find((x) => x.code === t.dataset.giftPrint);
      if (g) printHtml(giftCardHtml(g.number, g.code, g.balance));
    }
  });
  function openPromoModal(id) {
    const p = id ? S.promos.items.find((x) => x.id === id) : null;
    const v = p || { id: '', name: '', kind: 'Percent', productCodes: [], category: '', percent: 20, buy: 3, pay: 2, bundleDiscount: 100, loyaltyOnly: false, validFrom: null, validTo: null, hourFrom: null, hourTo: null, active: true };
    const items = S.products.items.slice().sort((a, b) => a.name.localeCompare(b.name, 'pl'));
    modal(`<h2>${p ? 'Edytuj promocję' : 'Nowa promocja'}</h2>
      <form class="form" id="promoForm">
        <div class="grid2">
          <label>Nazwa (widzi ją klient)<input name="name" required value="${esc(v.name)}" placeholder="np. Happy hours: pieczywo −30%"></label>
          <label>Rodzaj<select name="kind"><option value="Percent">Rabat procentowy</option><option value="MultiBuy">Kup X, zapłać za Y (np. 3 za 2)</option><option value="SecondHalf">Drugi 50% taniej</option><option value="Bundle">Zestaw taniej (komplet produktów)</option></select></label>
        </div>
        <div class="grid3">
          <label data-k="Percent">Rabat %<input name="percent" inputmode="numeric" value="${v.percent}"></label>
          <label data-k="MultiBuy">Kup (X)<input name="buy" inputmode="numeric" value="${v.buy}"></label>
          <label data-k="MultiBuy">Zapłać za (Y)<input name="pay" inputmode="numeric" value="${v.pay}"></label>
          <label data-k="Bundle">Zestaw taniej o (zł)<input name="bundleDiscount" inputmode="decimal" value="${zlInput(v.bundleDiscount)}"></label>
        </div>
        <label data-k="target">Kategoria (zamiast wybierania produktów)<select name="category"><option value="">— wybiorę produkty —</option>${S.products.categories.map((c) => `<option ${c === v.category ? 'selected' : ''}>${esc(c)}</option>`).join('')}</select></label>
        <div><b>Produkty</b> <input id="promoFilter" placeholder="filtruj…" style="margin-left:8px"></div>
        <div class="pick-list" id="promoProducts">${items.map((i) => `<label data-name="${esc(i.name.toLowerCase())}"><input type="checkbox" value="${esc(i.code)}" ${v.productCodes.includes(i.code) ? 'checked' : ''}> ${picSvg(i, '')} ${esc(i.name)}</label>`).join('')}</div>
        <div class="grid2" style="margin-top:10px">
          <label>Od dnia (opcjonalnie)<input type="date" name="validFrom" value="${esc(v.validFrom || '')}"></label>
          <label>Do dnia (opcjonalnie)<input type="date" name="validTo" value="${esc(v.validTo || '')}"></label>
        </div>
        <div class="grid2">
          <label>Happy hours: od godziny (0–23)<input name="hourFrom" inputmode="numeric" value="${v.hourFrom ?? ''}" placeholder="np. 19"></label>
          <label>do godziny (1–24)<input name="hourTo" inputmode="numeric" value="${v.hourTo ?? ''}" placeholder="np. 21"></label>
        </div>
        <label class="check"><input type="checkbox" name="loyaltyOnly" ${v.loyaltyOnly ? 'checked' : ''}> Tylko z kartą stałego klienta</label>
        <label class="check"><input type="checkbox" name="active" ${v.active ? 'checked' : ''}> Promocja włączona</label>
        <div class="actions"><button type="button" class="ghost" data-close>Anuluj</button><button class="primary">Zapisz</button></div>
      </form>`);
    const f = $('promoForm');
    f.kind.value = v.kind;
    const sync = () => {
      f.querySelectorAll('[data-k]').forEach((el) => {
        const k = el.dataset.k;
        el.hidden = k === 'target' ? f.kind.value === 'Bundle' : k !== f.kind.value;
      });
    };
    sync();
    f.kind.onchange = sync;
    $('promoFilter').oninput = (e) => {
      const q = e.target.value.toLowerCase();
      $('promoProducts').querySelectorAll('label').forEach((l) => { l.hidden = q && !l.dataset.name.includes(q); });
    };
    f.addEventListener('submit', (e) => {
      e.preventDefault();
      const num = (x) => (x.value.trim() === '' ? null : Number(x.value));
      const promotion = {
        id: v.id, name: f.name.value.trim(), kind: f.kind.value,
        productCodes: [...$('promoProducts').querySelectorAll('input:checked')].map((i) => i.value),
        category: f.kind.value === 'Bundle' ? '' : f.category.value,
        percent: Number(f.percent.value) || 0, buy: Number(f.buy.value) || 0, pay: Number(f.pay.value) || 0,
        bundleDiscount: parseZl(f.bundleDiscount.value) || 0, loyaltyOnly: f.loyaltyOnly.checked,
        validFrom: f.validFrom.value || null, validTo: f.validTo.value || null,
        hourFrom: num(f.hourFrom), hourTo: num(f.hourTo), active: f.active.checked,
      };
      if (promotion.category && promotion.kind !== 'Bundle') promotion.productCodes = [];
      S.modalWaiting = true;
      send({ type: 'savePromotion', promotion });
    });
  }
  function giftCardHtml(number, code, amount) {
    return `<div class="giftcard"><div class="t">${esc(S.store).toUpperCase()} · KARTA PODARUNKOWA</div>
      <div class="a">${esc(amount)}</div><div class="bc">${barcodeSvg(code, '')}</div>
      <div class="c">nr ${number} · ${esc(code)}</div>
      <div class="n">Zeskanuj przy kasie samoobsługowej. Sklep do zabawy — karta nie jest prawdziwym środkiem płatniczym.</div></div>`;
  }
  function showGiftCard(m) {
    modal(`<h2>Karta podarunkowa nr ${m.number}</h2>${giftCardHtml(m.number, m.code, m.amount)}
      <p class="muted">Wydrukuj albo pokaż kod kamerze kasy. Saldo zmniejsza się przy każdych zakupach.</p>
      <div class="actions"><button type="button" class="ghost" data-close>Zamknij</button><button class="primary" id="printGift">Drukuj</button></div>`);
    $('printGift').onclick = () => printHtml(giftCardHtml(m.number, m.code, m.amount));
  }
  $('giftBtn').onclick = () => {
    modal(`<h2>Nowa karta podarunkowa</h2>
      <form class="form" id="giftForm">
        <label>Kwota (zł)<select name="amount"><option value="2000">20 zł</option><option value="5000" selected>50 zł</option><option value="10000">100 zł</option><option value="20000">200 zł</option></select></label>
        <div class="actions"><button type="button" class="ghost" data-close>Anuluj</button><button class="primary">Wydaj kartę</button></div>
      </form>`);
    $('giftForm').addEventListener('submit', (e) => { e.preventDefault(); send({ type: 'createGiftCard', amount: Number(e.target.amount.value) }); });
  };

  // ------------------------------------------------------------------ KLIENCI
  function renderCustomers() {
    const c = S.customers;
    if (!c || !S.me) return;
    $('cCount').textContent = c.count;
    $('cPoints').textContent = c.points + ' pkt';
    $('cSpent').textContent = c.spent;
    $('customerRows').innerHTML = c.items.map((x) => `
      <tr><td>${ic('loyalty')} ${esc(x.phone)}</td><td class="r"><b>${x.points}</b></td><td class="r">${x.visits}</td><td class="r">${esc(x.spent)}</td>
      <td>${dateOf(x.joinedAt)}</td><td>${dateTimeOf(x.lastVisit)}</td>
      <td class="actions-cell mgr"><button class="small" data-points="${esc(x.key)}">± punkty</button><button class="small" data-coupon="${esc(x.key)}">${ic('ticketPercent')}Kupon</button></td></tr>`).join('')
      || `<tr><td colspan="7" class="empty">Nikt jeszcze nie dodał karty. Na kasie: zakładka „Moja karta” — nowy klient dostaje ${c.welcomeBonus} pkt na start.</td></tr>`;
  }
  $('customerRows').addEventListener('click', (e) => {
    const ck = e.target.closest('[data-coupon]')?.dataset.coupon;
    if (ck) { openNamedCouponModal(ck); return; }
    const key = e.target.closest('[data-points]')?.dataset.points;
    if (!key) return;
    const v = prompt('Ile punktów dodać (np. 50) albo odjąć (np. -20)?', '50');
    if (v === null) return;
    const delta = parseInt(v, 10);
    if (!Number.isInteger(delta) || delta === 0) { toast('Podaj liczbę różną od zera', false); return; }
    send({ type: 'adjustPoints', key, delta });
  });

  // ------------------------------------------------------------------ RAPORTY
  function setRange(kind) {
    const now = new Date();
    let from = new Date(now), to = new Date(now);
    if (kind === 'yesterday') { from.setDate(now.getDate() - 1); to = new Date(from); }
    if (kind === 'week') { from.setDate(now.getDate() - 6); }
    if (kind === 'month') { from = new Date(now.getFullYear(), now.getMonth(), 1); }
    if (kind === 'lastMonth') { from = new Date(now.getFullYear(), now.getMonth() - 1, 1); to = new Date(now.getFullYear(), now.getMonth(), 0); }
    $('repFrom').value = dayStr(from);
    $('repTo').value = dayStr(to);
    requestReport();
  }
  function requestReport() {
    const from = $('repFrom').value, to = $('repTo').value || from;
    if (!from) { toast('Wybierz datę', false); return; }
    send({ type: 'report', from, to });
  }
  document.querySelectorAll('[data-range]').forEach((b) => { b.onclick = () => setRange(b.dataset.range); });
  $('repShow').onclick = requestReport;

  function table(head, rows, empty) {
    return `<table><thead><tr>${head.map((h) => `<th class="${h.r ? 'r' : ''}">${h.t}</th>`).join('')}</tr></thead><tbody>${rows.length ? rows.join('') : `<tr><td colspan="${head.length}" class="empty">${empty}</td></tr>`}</tbody></table>`;
  }
  function renderReport() {
    const r = S.report;
    if (!r) return;
    const s = r.summary;
    const q = `from=${r.from}&to=${r.to}&${tokenQ()}`;
    const faces = ['angry', 'frown', 'meh', 'smile', 'laugh'].map((f) => ic(f));
    const maxR = Math.max(1, ...s.ratingDist);
    $('reportBody').innerHTML = `
      <div class="toolbar"><h2 class="grow" style="margin:0">Raport: ${esc(s.label)}</h2>
        <span class="muted">Eksport do Excela:</span>
        <a href="/export/transakcje.csv?${q}">Transakcje</a>
        <a href="/export/pozycje.csv?${q}">Sprzedane produkty</a>
        <a href="/export/zwroty.csv?${q}">Zwroty</a>
        <a href="/export/magazyn.csv?${tokenQ()}">Magazyn</a>
        <a href="/export/klienci.csv?${tokenQ()}">Klienci</a>
      </div>
      <div class="kpis">
        <div class="kpi main"><div class="k">Utarg</div><div class="v">${esc(s.revenue)}</div><small>netto po zwrotach: ${esc(s.net)}</small></div>
        <div class="kpi"><div class="k">Transakcje</div><div class="v">${s.count}</div><small>${s.demoCount ? `+ ${s.demoCount} demo` : `${s.loyaltyCount} z kartą klienta`}</small></div>
        <div class="kpi"><div class="k">Średni koszyk</div><div class="v">${esc(s.avg)}</div><small>średni czas: ${esc(s.avgDuration)}</small></div>
        <div class="kpi"><div class="k">Zwroty</div><div class="v">${esc(s.returns)}</div><small>${s.returnsCount} zwrotów</small></div>
        <div class="kpi"><div class="k">Rabaty, kupony, nagrody</div><div class="v">${esc(s.discounts)}</div><small>punkty: +${s.pointsEarned} / −${s.pointsUsed}</small></div>
        <div class="kpi"><div class="k">Kaucja pobrana</div><div class="v">${esc(s.deposits)}</div><small>oddano ${s.containers} opakowań (${s.vouchersIssued} bonów)</small></div>
        <div class="kpi"><div class="k">Bony i karty podarunkowe</div><div class="v">${esc(s.vouchersUsed)}</div><small>karty podarunkowe: ${esc(s.giftCardsUsed)}</small></div>
        <div class="kpi"><div class="k">Zbiórka</div><div class="v">${esc(s.donations)}</div><small>${s.donationsCount} osób zaokrągliło</small></div>
      </div>
      <div class="grid2" style="margin-top:18px">
        <section class="card"><h3>Transakcje według godzin</h3><div class="chart" id="chHours" data-label="Liczba transakcji w każdej godzinie"></div></section>
        <section class="card"><h3>Utarg dzień po dniu</h3><div class="chart" id="chDays" data-label="Utarg w każdym dniu"></div></section>
        <section class="card"><h3>Ocena zakupów <span class="muted" style="font-weight:400">${s.ratingCount ? `średnio ${esc(s.ratingAvg)} / 5 · ${s.ratingCount} ocen` : 'brak ocen'}</span></h3>
          ${[5, 4, 3, 2, 1].map((st) => { const n = s.ratingDist[st - 1]; return `<div class="rating-row"><span class="face">${faces[st - 1]}</span><span class="bar" style="width:${(n / maxR) * 70}%"></span><span class="n">${n}</span></div>`; }).join('')}
        </section>
        <section class="card"><h3>Formy płatności</h3>${table([{ t: 'Płatność' }, { t: 'Liczba', r: 1 }, { t: 'Kwota', r: 1 }],
          s.methods.map((m) => `<tr><td>${esc(m.method)}</td><td class="r">${m.count}</td><td class="r"><b>${esc(m.total)}</b></td></tr>`), 'Brak sprzedaży')}</section>
        <section class="card"><h3>VAT (PTU)</h3>${table([{ t: 'Stawka' }, { t: 'Netto', r: 1 }, { t: 'VAT', r: 1 }, { t: 'Brutto', r: 1 }],
          s.vat.map((v) => `<tr><td>${esc(v.rate)}</td><td class="r">${esc(v.net)}</td><td class="r"><b>${esc(v.tax)}</b></td><td class="r">${esc(v.gross)}</td></tr>`), 'Brak sprzedaży')}</section>
        <section class="card"><h3>Najlepiej sprzedające się</h3>${table([{ t: 'Produkt' }, { t: 'Ilość', r: 1 }, { t: 'Wartość', r: 1 }],
          s.top.map((p) => `<tr><td>${picSvg(p, '')} ${esc(p.name)}</td><td class="r">${esc(p.amount)}</td><td class="r"><b>${esc(p.revenue)}</b></td></tr>`), 'Brak sprzedaży')}</section>
        <section class="card"><h3>Dzień po dniu (tabela)</h3>${table([{ t: 'Dzień' }, { t: 'Transakcje', r: 1 }, { t: 'Utarg', r: 1 }],
          s.days.map((d) => `<tr><td>${esc(d.day)}</td><td class="r">${d.count}</td><td class="r"><b>${esc(d.revenue)}</b></td></tr>`), 'Brak sprzedaży')}</section>
        <section class="card"><h3>Godziny (tabela)</h3>${table([{ t: 'Godzina' }, { t: 'Transakcje', r: 1 }, { t: 'Utarg', r: 1 }],
          s.hourCounts.map((c, h) => (c ? `<tr><td>${h}:00–${h}:59</td><td class="r">${c}</td><td class="r">${zl(s.hourRevenue[h])}</td></tr>` : '')).filter(Boolean), 'Brak sprzedaży')}</section>
      </div>`;
    columnChart($('chHours'), {
      labels: s.hourCounts.map((_, h) => String(h)), values: s.hourCounts, every: 3, fmt: (v) => String(Math.round(v)),
      tip: (h) => `${s.hourCounts[h]} transakcji|godz. ${h}:00–${h}:59 · ${zl(s.hourRevenue[h])}`,
    });
    const days = s.days.length ? s.days : [{ day: r.from, revenueValue: 0, count: 0, revenue: zl(0) }];
    columnChart($('chDays'), {
      labels: days.map((d) => d.day.slice(8) + '.' + d.day.slice(5, 7)), values: days.map((d) => d.revenueValue / 100),
      every: Math.max(1, Math.ceil(days.length / 10)), fmt: (v) => (v >= 1000 ? (v / 1000).toFixed(1).replace('.', ',') + ' tys.' : Math.round(v) + ' zł'),
      tip: (i) => `${days[i].revenue}|${days[i].day} · ${days[i].count} transakcji`,
    });
  }

  // ------------------------------------------------------------------ PRACOWNICY
  function renderStaff() {
    if (!S.me) return;
    $('staffRows').innerHTML = S.staff.map((e) => `
      <tr><td><b>${esc(e.name)}</b>${S.me && e.id === S.me.id ? ' <span class="tag">to Ty</span>' : ''}</td><td>${esc(e.roleLabel)}</td>
      <td class="actions-cell"><button class="small mgr" data-employee="${esc(e.id)}">Edytuj / zmień PIN</button>
      <button class="small ghost mgr" data-delete-employee="${esc(e.id)}">${ic('trash')}</button></td></tr>`).join('');
  }
  $('addEmployeeBtn').onclick = () => openEmployeeModal(null);
  $('staffRows').addEventListener('click', (e) => {
    const edit = e.target.closest('[data-employee]')?.dataset.employee;
    const del = e.target.closest('[data-delete-employee]')?.dataset.deleteEmployee;
    if (edit) openEmployeeModal(edit);
    if (del) {
      const emp = S.staff.find((x) => x.id === del);
      if (emp && confirm(`Usunąć pracownika „${emp.name}”?`)) send({ type: 'deleteEmployee', id: del });
    }
  });
  function openEmployeeModal(id) {
    const e = id ? S.staff.find((x) => x.id === id) : null;
    modal(`<h2>${e ? 'Edytuj pracownika' : 'Nowy pracownik'}</h2>
      <form class="form" id="employeeForm">
        <label>Imię<input name="name" required value="${esc(e ? e.name : '')}"></label>
        <div class="grid2">
          <label>Rola<select name="role"><option value="Cashier">Kasjer — zatwierdza prośby, dostawy, zwroty</option><option value="Manager">Kierownik — wszystko, także produkty i pracownicy</option></select></label>
          <label>PIN (4 cyfry)<input name="pin" inputmode="numeric" maxlength="4" ${e ? 'placeholder="zostaw puste = bez zmian"' : 'required'}></label>
        </div>
        <div class="actions"><button type="button" class="ghost" data-close>Anuluj</button><button class="primary">Zapisz</button></div>
      </form>`);
    const f = $('employeeForm');
    f.role.value = e ? e.role : 'Cashier';
    f.name.focus();
    f.addEventListener('submit', (ev) => {
      ev.preventDefault();
      const pin = f.pin.value.trim();
      if (pin && !/^\d{4}$/.test(pin)) { toast('PIN musi mieć 4 cyfry', false); return; }
      S.modalWaiting = true;
      send({ type: 'saveEmployee', id: e ? e.id : '', name: f.name.value.trim(), role: f.role.value, pin });
    });
  }

  // ------------------------------------------------------------------ DZIENNIK
  function renderLog() {
    if (!S.me) return;
    const q = $('logSearch').value.trim().toLowerCase();
    $('logRows').innerHTML = S.log
      .filter((l) => !q || l.who.toLowerCase().includes(q) || l.action.toLowerCase().includes(q))
      .map((l) => `<tr><td class="muted" style="white-space:nowrap">${new Date(l.time).toLocaleString('pl-PL')}</td><td><b>${esc(l.who)}</b></td><td>${esc(l.action)}</td><td>${l.source === 'panel' ? 'panel' : 'kasa'}</td></tr>`)
      .join('') || '<tr><td colspan="4" class="empty">Brak wpisów</td></tr>';
  }
  $('logSearch').addEventListener('input', renderLog);

  // ------------------------------------------------------------------ okno, druk, dźwięk
  function modal(html) {
    $('modalBox').innerHTML = html;
    $('modal').hidden = false;
    S.modalWaiting = false;
  }
  function closeModal() {
    $('modal').hidden = true;
    $('modalBox').innerHTML = '';
    S.modalWaiting = false;
  }
  function printHtml(html) {
    $('printArea').innerHTML = html;
    setTimeout(() => window.print(), 50);
  }
  $('modal').addEventListener('mousedown', (e) => { if (e.target === $('modal')) closeModal(); });
  document.addEventListener('keydown', (e) => { if (e.key === 'Escape' && !$('modal').hidden) closeModal(); });

  $('soundBtn').onclick = () => {
    S.sound = !S.sound;
    $('soundBtn').textContent = S.sound ? 'Dźwięk: wł.' : 'Dźwięk: wył.';
    if (S.sound) beep();
  };


  // ================================================================== NOWOŚCI: numerki, gotówka, dzieci, owoce,
  // powiadomienia, arkusz, wygląd sklepu i wszystkie kasy
  function fillForm(f, values) {
    if (f.contains(document.activeElement)) return;
    Object.entries(values).forEach(([k, v]) => {
      const el = f.elements[k];
      if (!el) return;
      if (el.type === 'checkbox') el.checked = !!v; else el.value = v ?? '';
    });
  }

  function renderMoreSettings(st) {
    fillForm($('brandForm'), { storeName: st.storeName, storeAddress: st.storeAddress, storeLogo: st.storeLogo });
    if (!$('brandForm').contains(document.activeElement)) {
      $('colorChoices').innerHTML = (st.colors || []).map((c) => `
        <label class="color" title="${esc(c.label)}"><input type="radio" name="storeColor" value="${esc(c.key)}" ${c.key === st.storeColor ? 'checked' : ''}>
        <span style="background:${esc(c.main)}"></span>${esc(c.label)}</label>`).join('');
    }
    updateBrandPreview();
    fillForm($('featuresForm'), {
      kioskMode: st.kioskMode, cashEnabled: st.cashEnabled, kidsMode: st.kidsMode, produceCamera: st.produceCamera, mobileEnabled: st.mobileEnabled,
      queueEnabled: st.queueEnabled, queuePrefix: st.queuePrefix, expressLimit: st.expressLimit,
    });
    $('mobileLink').innerHTML = st.mobileEnabled
      ? `Strona dla telefonów: <a href="/m" target="_blank">${esc(location.origin)}/m</a> — na kasie jest do niej kod QR.` : '';
    fillForm($('notifyForm'), {
      notifyService: st.notifyService, ntfyTopic: st.ntfyTopic,
      notifyHelp: st.notifyHelp, notifyLowStock: st.notifyLowStock, notifyDaily: st.notifyDaily,
    });
    const nf = $('notifyForm');
    if (!nf.contains(document.activeElement)) nf.telegramToken.value = '';
    nf.telegramToken.placeholder = st.telegramTokenSet ? `zapisany (${st.telegramTokenHint}) — wpisz nowy, aby zmienić` : '123456789:AA…';
    $('tgChat').textContent = st.telegramChatId ? `Czat: ${st.telegramChatId}` : 'Czat jeszcze nie połączony';
    showNotifyBoxes();
    fillForm($('sheetsForm'), { sheetsUrl: st.sheetsUrl, reportHour: st.reportHour });
    const brand = (st.colors || []).find((c) => c.key === st.storeColor);
    if (brand) {
      document.documentElement.style.setProperty('--teal', brand.main);
      document.documentElement.style.setProperty('--teal-dark', brand.dark);
    }
    if (st.storeName) { S.store = st.storeName; document.title = `Panel · ${st.storeName}`; }
  }

  function updateBrandPreview() {
    const f = $('brandForm');
    const st = S.settings || {};
    const key = (f.querySelector('input[name=storeColor]:checked') || {}).value || st.storeColor;
    const color = (st.colors || []).find((c) => c.key === key);
    const logo = st.logoVersion > 0 ? `<img src="/img/sklepLogo.jpg?v=${st.logoVersion}" alt="">` : esc((f.storeName.value || 'S').split(' ').filter(Boolean).slice(0, 2).map((w) => w[0].toUpperCase()).join(''));
    $('brandPreview').innerHTML = `<div class="preview-bar" style="background:${esc(color ? color.main : '#00796b')}">
      <span class="preview-logo">${logo}</span><b>${esc(f.storeName.value || 'Sklep')}</b><small>${esc(st.kioskName || '')}</small></div>`;
  }
  $('brandForm').addEventListener('input', updateBrandPreview);
  $('brandForm').addEventListener('change', updateBrandPreview);
  $('brandForm').addEventListener('submit', (e) => {
    e.preventDefault();
    const f = e.target;
    const color = (f.querySelector('input[name=storeColor]:checked') || {}).value;
    send({ type: 'setSettings', storeName: f.storeName.value.trim(), storeAddress: f.storeAddress.value.trim(),
      storeLogo: f.storeLogo.value.trim(), storeColor: color || (S.settings && S.settings.storeColor) });
  });
  $('logoFile').addEventListener('change', async (e) => {
    const file = e.target.files[0];
    e.target.value = '';
    if (!file) return;
    try { send({ type: 'setLogo', data: await resizeImage(file, 256) }); } catch (err) { toast('Nie udało się wczytać obrazka', false); }
  });
  $('logoRemoveBtn').onclick = () => send({ type: 'setLogo', data: '' });

  async function resizeImage(file, max) {
    const img = await new Promise((resolve, reject) => { const i = new Image(); i.onload = () => resolve(i); i.onerror = reject; i.src = URL.createObjectURL(file); });
    const scale = Math.min(1, max / Math.max(img.width, img.height));
    const c = document.createElement('canvas');
    c.width = Math.round(img.width * scale); c.height = Math.round(img.height * scale);
    const g = c.getContext('2d'); g.fillStyle = '#fff'; g.fillRect(0, 0, c.width, c.height); g.drawImage(img, 0, 0, c.width, c.height);
    return c.toDataURL('image/jpeg', 0.88);
  }

  $('featuresForm').addEventListener('submit', (e) => {
    e.preventDefault();
    const f = e.target;
    const express = Number(f.expressLimit.value || 0);
    if (!Number.isInteger(express) || express < 0) { toast('Kasa ekspresowa: wpisz liczbę produktów (0 = wyłączona)', false); return; }
    send({ type: 'setSettings', kioskMode: f.kioskMode.value, cashEnabled: f.cashEnabled.checked, kidsMode: f.kidsMode.checked, produceCamera: f.produceCamera.checked,
      mobileEnabled: f.mobileEnabled.checked, queueEnabled: f.queueEnabled.checked, queuePrefix: f.queuePrefix.value.trim().toUpperCase(),
      expressLimit: express });
  });

  function showNotifyBoxes() {
    const v = $('notifyForm').notifyService.value;
    $('tgBox').hidden = v !== 'telegram';
    $('ntfyBox').hidden = v !== 'ntfy';
  }
  $('notifyForm').notifyService.addEventListener('change', showNotifyBoxes);
  $('ntfyRandomBtn').onclick = () => {
    const abc = 'abcdefghjkmnpqrstuvwxyz23456789';
    let t = 'kasa-';
    const r = new Uint32Array(10); crypto.getRandomValues(r);
    r.forEach((x) => { t += abc[x % abc.length]; });
    $('notifyForm').ntfyTopic.value = t;
  };
  $('notifyForm').addEventListener('submit', (e) => {
    e.preventDefault();
    const f = e.target;
    const msg = { type: 'setSettings', notifyService: f.notifyService.value, ntfyTopic: f.ntfyTopic.value.trim(),
      notifyHelp: f.notifyHelp.checked, notifyLowStock: f.notifyLowStock.checked, notifyDaily: f.notifyDaily.checked };
    if (f.telegramToken.value.trim()) msg.telegramToken = f.telegramToken.value.trim();
    send(msg);
  });
  $('tgFindBtn').onclick = () => send({ type: 'findTelegramChat', token: $('notifyForm').telegramToken.value.trim() });
  $('testPhoneBtn').onclick = () => send({ type: 'testPhone' });

  const SHEETS_SCRIPT = `// Raport dnia z kasy samoobsługowej (sklep do zabawy) → arkusz „Raport kasy”.
// Ten sam dzień i ta sama kasa nadpisują swój wiersz (nie ma duplikatów).
function doPost(e) {
  var d = JSON.parse(e.postData.contents);
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var sh = ss.getSheetByName('Raport kasy') || ss.insertSheet('Raport kasy');
  if (sh.getLastRow() === 0) {
    sh.appendRow(['Data', 'Sklep', 'Kasa', 'Transakcje', 'Utarg (zł)', 'Średni koszyk', 'Gotówka', 'Karta', 'BLIK',
      'Zwroty', 'Kaucja', 'Rabaty', 'Zbiórka', 'Najlepszy produkt', 'Ocena', 'Wysłano']);
    sh.setFrozenRows(1);
    sh.getRange('A:A').setNumberFormat('@');
  }
  var row = [d.date, d.store, d.kiosk, d.transactions, d.revenue, d.average, d.cash, d.card, d.blik,
    d.returns, d.deposits, d.discounts, d.donations, d.topProduct, d.rating, new Date()];
  var rows = sh.getDataRange().getValues();
  for (var i = 1; i < rows.length; i++) {
    if (String(rows[i][0]) === d.date && String(rows[i][2]) === d.kiosk) {
      sh.getRange(i + 1, 1, 1, row.length).setValues([row]);
      return ContentService.createTextOutput('{"ok":true,"updated":true}').setMimeType(ContentService.MimeType.JSON);
    }
  }
  sh.appendRow(row);
  return ContentService.createTextOutput('{"ok":true}').setMimeType(ContentService.MimeType.JSON);
}
`;
  $('sheetsScript').textContent = SHEETS_SCRIPT;
  $('copyScriptBtn').onclick = async () => {
    try { await navigator.clipboard.writeText(SHEETS_SCRIPT); toast('Skopiowano skrypt — wklej go w Apps Script', true); }
    catch (e) { $('sheetsScript').hidden = false; toast('Zaznacz skrypt poniżej i skopiuj (Ctrl+C)', null); }
  };
  $('sheetsForm').addEventListener('submit', (e) => {
    e.preventDefault();
    const f = e.target;
    const hour = Number(f.reportHour.value);
    if (!Number.isInteger(hour) || hour < 0 || hour > 23) { toast('Godzina raportu: od 0 do 23', false); return; }
    send({ type: 'setSettings', sheetsUrl: f.sheetsUrl.value.trim(), reportHour: hour });
  });
  $('sendReportBtn').onclick = () => send({ type: 'sendReport', day: dayStr(new Date()), sheets: true, phone: !!(S.extras && S.extras.outbox.phoneReady) });

  // ---- numerki, kaseta, dzieci, owoce
  function renderExtras() {
    const x = S.extras;
    if (!x) return;
    const q = x.queue;
    $('queueCard').hidden = !q.enabled;
    $('queueLast').textContent = q.last ? `${q.last.label} → stanowisko ${q.last.counter}` : '—';
    $('queueInfo').textContent = `wydano dziś: ${q.issued}`;
    $('queueWaiting').innerHTML = q.waiting.length
      ? 'Czekają: ' + q.waiting.map((t) => `<span class="pill">${esc(t.label)} <small>${esc(t.time)}</small></span>`).join(' ')
      : 'Nikt nie czeka.';
    $('cashTotal').textContent = x.cash.total;
    $('cashPieces').innerHTML = x.cash.pieces.map((p) => `<span class="piece ${p.note ? 'note' : 'coin'}">${esc(p.label)} × ${p.count}</span>`).join('') || '<span class="muted">Kaseta jest pusta</span>';
    const k = x.kids;
    $('kidsCard').hidden = !k.enabled;
    $('kidsInfo').innerHTML = `<div>Portfel: <b>${esc(k.wallet)}</b> · zadania wykonane: <b>${k.done}</b> z ${k.tried}</div>
      <div>${esc(k.task || '—')}</div><div class="stickers">${k.stickers.map(esc).join(' ') || '<span class="muted">Album jest pusty</span>'}</div>`;
    if (document.activeElement !== $('kidsWalletInput')) $('kidsWalletInput').value = zlInput(k.walletValue);
    $('produceRows').innerHTML = x.produce.map((p) => `<tr>
      <td>${picSvg(p, '')} ${esc(p.name)}</td>
      <td>${p.taught > 0 ? `pokazany (${p.taught} wzorców)` : ''}${p.builtIn ? (p.taught ? ' + ' : '') + 'zna od razu' : ''}${!p.taught && !p.builtIn ? '<span class="muted">jeszcze nie — pokaż na kasie</span>' : ''}</td>
      <td class="r">${p.taught > 0 ? `<button class="small ghost mgr" data-forget="${esc(p.code)}">Usuń wzorce</button>` : ''}</td></tr>`).join('');
    $('outboxLast').textContent = x.outbox.last ? 'Ostatnia wysyłka: ' + x.outbox.last : '';
  }
  $('produceRows').addEventListener('click', (e) => {
    const code = e.target.dataset.forget;
    if (code && confirm('Usunąć zapamiętany wygląd tego produktu?')) send({ type: 'produceForget', code });
  });
  $('queueCallBtn').onclick = () => send({ type: 'queueCall', counter: Number($('queueCounter').value) });
  $('queueRecallBtn').onclick = () => send({ type: 'queueRecall' });
  $('queueClearBtn').onclick = () => { if (confirm('Wyczyścić kolejkę numerków?')) send({ type: 'queueClear' }); };
  $('cashCollectBtn').onclick = () => { if (confirm('Odebrać utarg? W kasecie zostanie pogotowie kasowe.')) send({ type: 'cashCollect' }); };
  $('cashRefillBtn').onclick = () => send({ type: 'cashRefill' });
  $('kidsWalletBtn').onclick = () => {
    const v = parseZl($('kidsWalletInput').value);
    if (v === null || Number.isNaN(v) || v < 0) { toast('Wpisz kwotę, np. 50', false); return; }
    send({ type: 'kidsWallet', amount: v });
  };
  $('kidsTaskBtn').onclick = () => send({ type: 'kidsNewTask' });
  $('kidsAlbumBtn').onclick = () => { if (confirm('Wyczyścić album naklejek?')) send({ type: 'kidsClearAlbum' }); };

  // ---- Wszystkie kasy w sieci: ta i inne (wykryte same albo dodane po adresie)
  const KIOSKS_KEY = 'kasaPeers';
  S.kiosks = new Map();
  function manualKiosks() { try { return JSON.parse(localStorage.getItem(KIOSKS_KEY)) || []; } catch (e) { return []; } }
  function normAddress(a) {
    a = String(a || '').trim().replace(/\/+$/, '');
    if (!a) return '';
    if (!/^https?:\/\//.test(a)) a = 'http://' + a;
    if (!/:\d+$/.test(a)) a += ':8080';
    return a;
  }
  function kioskList() {
    const list = [location.origin, ...manualKiosks(), ...(S.peers || [])].map(normAddress).filter(Boolean);
    return [...new Set(list)];
  }
  async function pollKiosk(address) {
    const k = S.kiosks.get(address) || { address };
    try {
      const ctrl = new AbortController();
      const t = setTimeout(() => ctrl.abort(), 2500);
      const r = await fetch(address + '/api/stan', { signal: ctrl.signal, cache: 'no-store' });
      clearTimeout(t);
      k.status = await r.json(); k.ok = true; k.at = Date.now();
    } catch (e) { k.ok = false; }
    S.kiosks.set(address, k);
  }
  function kioskNow(st) {
    if (st.outOfOrder) return 'nieczynna';
    if (st.locked) return 'wstrzymana';
    if (st.help) return 'woła obsługę';
    switch (st.screen) {
      case 'Shopping': return `zakupy: ${st.items} szt., ${st.toPay}`;
      case 'Payment': return `płatność: ${st.toPay}`;
      case 'Finished': return 'kończy';
      case 'Inventory': return 'inwentaryzacja';
      case 'Teach': return 'nauka owoców';
      default: return 'czeka';
    }
  }
  function renderKiosks() {
    const list = kioskList();
    let sum = 0; let count = 0; let online = 0;
    $('kiosksRows').innerHTML = list.map((a) => {
      const k = S.kiosks.get(a);
      const self = a === normAddress(location.origin);
      const manual = manualKiosks().map(normAddress).includes(a);
      if (!k || !k.status) return `<tr><td>${esc(a.replace(/^https?:\/\//, ''))}</td><td class="muted">${k && !k.ok ? 'brak połączenia' : 'łączę…'}</td><td></td>
        <td class="r">${manual ? `<button class="small ghost" data-unpeer="${esc(a)}">Usuń</button>` : ''}</td></tr>`;
      const st = k.status;
      if (k.ok) { online++; sum += st.todayRevenue; count += st.todayCount; }
      return `<tr class="${st.help || st.locked ? 'alert-row' : ''}">
        <td><b>${esc(st.kiosk)}</b>${self ? ' <span class="pill">ta kasa</span>' : ''}<br><small class="muted">${esc(a.replace(/^https?:\/\//, ''))}${st.kidsMode ? ' · ' : ''}${st.demo ? ' · ' : ''}</small></td>
        <td>${k.ok ? kioskNow(st) : 'brak połączenia'}</td>
        <td class="r">${esc(st.todayRevenueText)}<br><small class="muted">${st.todayCount} trans.</small></td>
        <td class="r">${self ? '' : `<a class="btn small" href="${esc(a)}/" target="_blank">Otwórz ↗</a>`}${manual ? ` <button class="small ghost" data-unpeer="${esc(a)}">Usuń</button>` : ''}</td></tr>`;
    }).join('');
    $('kiosksSum').textContent = list.length > 1 ? `razem dziś: ${zl(sum)} · ${count} trans. · online ${online}/${list.length}` : '';
  }
  async function pollKiosks() {
    if (!S.me) return;
    await Promise.all(kioskList().map(pollKiosk));
    renderKiosks();
  }
  async function loadPeers() {
    try {
      const r = await fetch('/api/kasy', { cache: 'no-store' });
      const j = await r.json();
      S.peers = (j.peers || []).map((p) => p.address);
    } catch (e) { /* bez wykrywania */ }
  }
  $('kioskAddForm').addEventListener('submit', (e) => {
    e.preventDefault();
    const a = normAddress($('kioskAddInput').value);
    if (!a) return;
    const list = manualKiosks();
    if (!list.includes(a)) list.push(a);
    localStorage.setItem(KIOSKS_KEY, JSON.stringify(list));
    $('kioskAddInput').value = '';
    pollKiosks();
  });
  $('kiosksRows').addEventListener('click', (e) => {
    const a = e.target.dataset.unpeer;
    if (!a) return;
    localStorage.setItem(KIOSKS_KEY, JSON.stringify(manualKiosks().filter((x) => normAddress(x) !== a)));
    S.kiosks.delete(a);
    renderKiosks();
  });
  loadPeers();
  setInterval(loadPeers, 15000);
  setInterval(pollKiosks, 3000);


  // ================================================================== NOWE: biuro, magazyn, analizy, kupony, ustawienia, druki
  new MutationObserver(() => applyIcons()).observe(document.body, { childList: true, subtree: true });
  applyIcons();

  // ---- tryb ciemny
  if (localStorage.getItem('kasaDark') === '1') document.body.classList.add('dark');
  $('darkBtn').onclick = () => {
    document.body.classList.toggle('dark');
    localStorage.setItem('kasaDark', document.body.classList.contains('dark') ? '1' : '0');
  };

  // ---- wylogowanie po bezczynności (serwer też pilnuje)
  let lastInput = Date.now();
  ['mousemove', 'keydown', 'click'].forEach((ev) => document.addEventListener(ev, () => { lastInput = Date.now(); }, { passive: true }));
  setInterval(() => {
    const o = optValue('panelTimeout');
    if (S.me && o > 0 && Date.now() - lastInput > o * 60000) { send({ type: 'logout' }); toast('Wylogowano po bezczynności', true); }
  }, 30000);
  function optValue(key) {
    const o = ((S.settings && S.settings.opts) || []).find((x) => x.key === key);
    return o ? o.value : null;
  }

  // ---- wyszukiwarka Ctrl+K
  function openPalette() {
    const box = document.createElement('div');
    box.className = 'palette';
    box.innerHTML = `<div class="palette-box"><input id="palIn" placeholder="Produkt, kod, nr paragonu, klient albo zakładka…" autocomplete="off"><div class="palette-list" id="palList"></div></div>`;
    document.body.appendChild(box);
    const input = box.querySelector('#palIn');
    let items = []; let sel = 0;
    const views = [...document.querySelectorAll('#tabs button[data-view]')].map((b) => ({ kind: 'zakładka', label: b.textContent.trim(), run: () => showView(b.dataset.view), icon: b.dataset.icon }));
    function search() {
      const q = input.value.trim().toLowerCase();
      items = [];
      views.forEach((v) => { if (!q || v.label.toLowerCase().includes(q)) items.push(v); });
      if (q && S.products) S.products.items.filter((p) => p.name.toLowerCase().includes(q) || p.code.startsWith(q)).slice(0, 8)
        .forEach((p) => items.push({ kind: 'produkt', label: `${p.name} — ${zl(p.price)} · stan ${stockText(p.stock, p.unit === 'Kilogram')}`, run: () => openProductModal(p.code), pic: p }));
      if (/^\d{1,7}$/.test(q)) items.push({ kind: 'paragon', label: `Paragon nr ${q}`, run: () => send({ type: 'getSale', number: Number(q), purpose: 'return' }), icon: 'receipt' });
      if (q && S.customers) S.customers.items.filter((c) => c.phone.includes(q)).slice(0, 4)
        .forEach((c) => items.push({ kind: 'klient', label: `Karta ${c.phone} — ${c.points} pkt`, run: () => showView('customers'), icon: 'loyalty' }));
      items = items.slice(0, 14);
      sel = Math.min(sel, Math.max(0, items.length - 1));
      box.querySelector('#palList').innerHTML = items.map((it, i) => `<div class="palette-item ${i === sel ? 'sel' : ''}" data-i="${i}">${it.pic ? picSvg(it.pic, '') : ic(it.icon || 'search')}<span>${esc(it.label)}</span><span class="k">${it.kind}</span></div>`).join('')
        || '<div class="empty">Nic nie znaleziono</div>';
    }
    const close = () => box.remove();
    const go = (i) => { const it = items[i]; close(); if (it) it.run(); };
    input.addEventListener('input', () => { sel = 0; search(); });
    input.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') close();
      else if (e.key === 'ArrowDown') { sel = Math.min(items.length - 1, sel + 1); search(); e.preventDefault(); }
      else if (e.key === 'ArrowUp') { sel = Math.max(0, sel - 1); search(); e.preventDefault(); }
      else if (e.key === 'Enter') go(sel);
    });
    box.addEventListener('click', (e) => { const it = e.target.closest('[data-i]'); if (it) go(Number(it.dataset.i)); else if (e.target === box) close(); });
    search(); input.focus();
  }
  $('searchBtn').onclick = openPalette;
  document.addEventListener('keydown', (e) => {
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k' && S.me) { e.preventDefault(); openPalette(); }
  });

  // ---- więcej ustawień: formularz budowany z opisu z kasy
  const DAY_NAMES = ['pn', 'wt', 'śr', 'cz', 'pt', 'sb', 'nd'];
  function renderOpts(st) {
    const box = $('optsBox');
    if (!st.opts || box.contains(document.activeElement)) return;
    const groups = {};
    st.opts.forEach((o) => { (groups[o.group] = groups[o.group] || []).push(o); });
    box.innerHTML = Object.entries(groups).map(([g, list]) => `<div class="opt-group"><h4>${esc(g)}</h4>${list.map((o) => {
      let input;
      if (o.kind === 'Bool') input = `<input type="checkbox" name="${o.key}" ${o.value ? 'checked' : ''}>`;
      else if (o.kind === 'Text') input = o.max > 120 ? `<textarea name="${o.key}" maxlength="${o.max}">${esc(o.value)}</textarea>` : `<input name="${o.key}" maxlength="${o.max}" value="${esc(o.value)}">`;
      else if (o.kind === 'Days') {
        const on = String(o.value || '').split(',').filter(Boolean);
        input = `<div class="days">${DAY_NAMES.map((d, i) => `<label><input type="checkbox" data-day="${o.key}" value="${i + 1}" ${on.includes(String(i + 1)) ? 'checked' : ''}>${d}</label>`).join('')}</div>`;
      } else input = `<input name="${o.key}" inputmode="numeric" value="${esc(o.value)}" style="text-align:right">`;
      return `<div class="opt-row"><span>${esc(o.label)}${o.hint ? `<small>${esc(o.hint)}</small>` : ''}</span>${input}</div>`;
    }).join('')}</div>`).join('');
  }
  $('optsForm').addEventListener('submit', (e) => {
    e.preventDefault();
    const opts = {};
    (S.settings.opts || []).forEach((o) => {
      if (o.kind === 'Days') opts[o.key] = [...document.querySelectorAll(`[data-day="${o.key}"]:checked`)].map((x) => x.value).join(',');
      else {
        const el = $('optsForm').elements[o.key];
        if (!el) return;
        opts[o.key] = o.kind === 'Bool' ? el.checked : el.value.trim();
      }
    });
    send({ type: 'setSettings', opts });
  });

  // ---- biuro
  function renderOffice() {
    const o = S.office;
    if (!o || !S.me) return;
    const g = o.goal;
    $('goalBox').innerHTML = g.goal > 0
      ? `<div class="kpi main"><div class="k">Dziś</div><div class="v">${esc(g.revenueText)}</div><small>cel ${esc(g.goalText)}</small></div>
         <div class="goal-bar"><div style="width:${Math.min(100, Math.round(g.revenue * 100 / g.goal))}%"></div></div>
         <p class="muted small">${g.revenue >= g.goal ? 'Cel osiągnięty.' : `Brakuje ${zl(g.goal - g.revenue)}.`}</p>`
      : `<div class="kpi main"><div class="k">Utarg dziś</div><div class="v">${esc(g.revenueText)}</div></div><p class="muted small">Cel dnia ustawisz w Ustawienia → Więcej ustawień → Powiadomienia.</p>`;
    const open = o.tasks.filter((t) => !t.done).length;
    $('taskBadge').hidden = open === 0; $('taskBadge').textContent = open;
    $('taskList').innerHTML = o.tasks.map((t) => `<div class="task ${t.done ? 'done' : ''}"><input type="checkbox" data-task="${t.id}" ${t.done ? 'checked' : ''}>
      <span class="grow" style="flex:1">${esc(t.text)}<br><small class="muted">${t.auto ? 'od kasy' : esc(t.createdBy)} · ${dateTimeOf(t.createdAt)}${t.done ? ` · zrobione: ${esc(t.doneBy)}` : ''}</small></span>
      <button class="small ghost" data-task-del="${t.id}" title="Usuń">${ic('trash')}</button></div>`).join('') || '<div class="empty">Brak zadań</div>';
    $('noteList').innerHTML = o.notes.map((n) => `<div class="note"><div class="meta">${esc(n.who)} · ${dateTimeOf(n.time)} <button class="small ghost" data-note-del="${n.id}">${ic('trash')}</button></div>${esc(n.text).replace(/\n/g, '<br>')}</div>`).join('') || '<div class="empty">Brak notatek</div>';
    const d = o.diagnostics;
    const kb = (b) => (b > 1048576 ? (b / 1048576).toFixed(1) + ' MB' : Math.max(1, Math.round(b / 1024)) + ' kB');
    $('diagBox').innerHTML = [
      ['Bateria', d.battery == null ? '—' : `${d.battery}%${d.charging ? ' (ładuje się)' : ''}`],
      ['Wolne miejsce', d.freeMb == null ? '—' : `${d.freeMb} MB z ${d.totalMb} MB`],
      ['Wersja kasy', `${esc(d.version)} · Android ${esc(d.android)}`], ['Urządzenie', esc(d.device)], ['Adres', esc(d.address)],
      ['Dane', `${d.products} produktów · ${d.sales} paragonów · ${d.customers} klientów`],
      ['Największe pliki', d.files.slice(0, 5).map((f) => `${esc(f.name)} (${kb(f.size)})`).join(', ')],
    ].map(([k, v]) => `<span class="muted">${k}</span><b>${v}</b>`).join('');
    $('crashList').innerHTML = d.crashes.length ? d.crashes.map((c) => `<details><summary>${dateTimeOf(c.time)}</summary><pre style="white-space:pre-wrap;font-size:12px">${esc(c.text)}</pre></details>`).join('') : '<p class="muted">Bez błędów.</p>';
    $('backupList').innerHTML = o.backups.map((b) => `<div class="toolbar" style="margin:0 0 6px"><span class="grow">${esc(b.name)} <span class="muted">${kb(b.size)}</span></span><a class="btn" href="/kopia/${encodeURIComponent(b.name)}?${tokenQ()}">${ic('download')}Pobierz</a></div>`).join('') || '<p class="muted">Jeszcze nie ma kopii — pierwsza powstanie dziś.</p>';
    $('shiftList').innerHTML = table(['Kasjer', 'Otwarcie', 'Zamknięcie', 'Powinno', 'Policzono', 'Różnica'], o.shifts.map((sh) =>
      `<tr><td>${esc(sh.cashier)}</td><td>${dateTimeOf(sh.openedAt)}</td><td>${sh.closedAt ? dateTimeOf(sh.closedAt) : '<span class="tag">otwarta</span>'}</td>
       <td class="r">${sh.closedAt ? esc(sh.expected) : '—'}</td><td class="r">${sh.closedAt ? esc(sh.counted) : '—'}</td>
       <td class="r" style="color:${sh.difference === 0 ? 'var(--green)' : 'var(--red)'}">${sh.closedAt ? esc(sh.differenceText) : ''}</td></tr>`), 'Brak zmian — kasjer otwiera zmianę PIN-em w kasie pracownika.')
      + (o.cashMoves.length ? table(['Czas', 'Rodzaj', 'Kwota', 'Powód', 'Kto'], o.cashMoves.map((m) => `<tr><td>${dateTimeOf(m.time)}</td><td>${m.in ? 'KP wpłata' : 'KW wypłata'}</td><td class="r">${esc(m.amount)}</td><td>${esc(m.reason)}</td><td>${esc(m.who)}</td></tr>`), '') : '');
  }
  function renderSchedule() {
    const o = S.office;
    if (!o || !o.schedule) return;
    const sel = $('schedEmployee');
    const keep = sel.value;
    sel.innerHTML = o.employees.map((n) => `<option>${esc(n)}</option>`).join('');
    if (keep) sel.value = keep;
    const days = {};
    o.schedule.forEach((x) => { (days[x.day] = days[x.day] || []).push(x); });
    $('schedList').innerHTML = Object.keys(days).sort().map((d) => `<div class="sched-day"><b>${esc(d)}</b> <span class="muted">${esc(weekdayOf(d))}</span>
      ${days[d].map((x) => `<div class="toolbar" style="margin:4px 0"><span class="grow">${esc(x.employee)} · ${esc(x.from)}–${esc(x.to)}${x.note ? ` <span class="muted">(${esc(x.note)})</span>` : ''}</span>
      <button class="small ghost mgr" data-sched-x="${x.id}" title="Usuń">${ic('trash')}</button></div>`).join('')}</div>`).join('')
      || '<div class="empty">Grafik jest pusty</div>';
    $('birthdayList').innerHTML = (o.birthdays || []).map((b) => `<div class="toolbar" style="margin:0 0 4px"><span class="grow">${esc(b.phone)} · ${esc(b.birthday.split('-').reverse().join('.'))}</span>
      <span class="tag ${b.inDays === 0 ? 'green' : ''}">${b.inDays === 0 ? 'dziś' : b.inDays === 1 ? 'jutro' : 'za ' + b.inDays + ' dni'}</span></div>`).join('')
      || '<p class="muted small">Nikt nie ma urodzin w tym tygodniu. Klient wpisuje datę na kasie w „Moja karta”.</p>';
    $('supplierList').innerHTML = table(['Dostawca', 'Produkty', 'Do zamówienia', 'Telefon', 'E-mail', ''], o.suppliers.map((x) =>
      `<tr><td>${esc(x.name)}${x.note ? `<br><small class="muted">${esc(x.note)}</small>` : ''}</td><td class="r">${x.products}</td>
       <td class="r">${x.low ? `<span class="tag warn">${x.low}</span>` : '—'}</td>
       <td>${x.phone ? `<a href="tel:${esc(x.phone)}">${esc(x.phone)}</a>` : '—'}</td><td>${x.email ? `<a href="mailto:${esc(x.email)}">${esc(x.email)}</a>` : '—'}</td>
       <td class="actions-cell mgr"><button class="small" data-sup-edit="${esc(x.name)}">Edytuj</button></td></tr>`), 'Brak dostawców');
  }
  function weekdayOf(d) {
    const t = new Date(d + 'T12:00:00');
    return isNaN(t) ? '' : ['niedziela', 'poniedziałek', 'wtorek', 'środa', 'czwartek', 'piątek', 'sobota'][t.getDay()];
  }
  $('schedForm').addEventListener('submit', (e) => {
    e.preventDefault();
    const f = e.target;
    send({ type: 'scheduleAdd', employee: f.employee.value, day: f.day.value, from: f.from.value.trim(), to: f.to.value.trim(), note: f.note.value });
    f.note.value = '';
  });
  $('schedList').addEventListener('click', (e) => { const b = e.target.closest('[data-sched-x]'); if (b && confirm('Usunąć zmianę z grafiku?')) send({ type: 'scheduleDelete', id: Number(b.dataset.schedX) }); });
  $('schedPrintBtn').onclick = () => printHtml(`<h1>Grafik pracy</h1>${$('schedList').innerHTML.replace(/<button[^>]*>[\s\S]*?<\/button>/g, '')}`);
  function supplierModal(name) {
    const x = (S.office.suppliers || []).find((s) => s.name === name) || { name: '', phone: '', email: '', note: '' };
    modal(`<h3>${name ? 'Dostawca' : 'Nowy dostawca'}</h3>
      <form class="form" id="supForm">
        <label>Nazwa<input name="name" value="${esc(x.name)}" ${name ? 'readonly' : ''} required></label>
        <label>Telefon<input name="phone" value="${esc(x.phone)}"></label>
        <label>E-mail<input name="email" type="email" value="${esc(x.email)}"></label>
        <label>Uwagi<textarea name="note" rows="2">${esc(x.note)}</textarea></label>
        <div class="actions"><button class="primary">Zapisz</button>${name ? '<button type="button" class="ghost" id="supDel">Usuń dane</button>' : ''}<button type="button" class="ghost" data-close>Anuluj</button></div>
      </form>`);
    $('supForm').addEventListener('submit', (e) => {
      e.preventDefault();
      const f = e.target;
      send({ type: 'supplierSave', name: f.name.value, phone: f.phone.value, email: f.email.value, note: f.note.value });
      closeModal();
    });
    if (name) $('supDel').onclick = () => { send({ type: 'supplierDelete', name }); closeModal(); };
  }
  $('supplierAddBtn').onclick = () => supplierModal('');
  $('supplierList').addEventListener('click', (e) => { const b = e.target.closest('[data-sup-edit]'); if (b) supplierModal(b.dataset.supEdit); });
  $('taskForm').addEventListener('submit', (e) => { e.preventDefault(); const t = e.target.text.value.trim(); if (t) { send({ type: 'taskAdd', text: t }); e.target.text.value = ''; } });
  $('noteForm').addEventListener('submit', (e) => { e.preventDefault(); const t = e.target.text.value.trim(); if (t) { send({ type: 'noteAdd', text: t }); e.target.text.value = ''; } });
  $('tasksAutoBtn').onclick = () => send({ type: 'tasksAuto' });
  $('taskList').addEventListener('click', (e) => {
    const cb = e.target.closest('[data-task]');
    if (cb) send({ type: 'taskDone', id: Number(cb.dataset.task), done: cb.checked });
    const del = e.target.closest('[data-task-del]');
    if (del) send({ type: 'taskDelete', id: Number(del.dataset.taskDel) });
  });
  $('noteList').addEventListener('click', (e) => { const d = e.target.closest('[data-note-del]'); if (d && confirm('Usunąć notatkę?')) send({ type: 'noteDelete', id: Number(d.dataset.noteDel) }); });
  $('msgForm').addEventListener('submit', (e) => { e.preventDefault(); send({ type: 'screenMessage', text: e.target.text.value, seconds: Number(e.target.seconds.value) }); });
  $('msgHideBtn').onclick = () => send({ type: 'screenMessage', text: '', seconds: 5 });
  $('cleanBtn').onclick = () => send({ type: 'cleanScreen' });
  $('crashClearBtn').onclick = () => send({ type: 'clearCrashLog' });
  $('backupNowBtn').onclick = () => send({ type: 'runBackup' });
  let previewTimer = 0;
  $('previewBtn').onclick = () => {
    if (previewTimer) { clearInterval(previewTimer); previewTimer = 0; $('previewInfo').textContent = 'Podgląd wyłączony'; return; }
    const tick = () => {
      if (S.view !== 'office') return;
      send({ type: 'previewOn' });
      $('previewImg').src = `/podglad/ekran.jpg?${tokenQ()}&r=${Date.now()}`;
      $('previewInfo').textContent = 'Odświeżanie co 3 s · ' + timeOf(Date.now());
    };
    tick(); previewTimer = setInterval(tick, 3000);
  };
  $('previewImg').onerror = () => { $('previewInfo').textContent = 'Kasa przygotowuje podgląd… (albo wyłączony w ustawieniach)'; };

  // ---- magazyn
  function renderWarehouse() {
    const o = S.office;
    if (!o || !S.me) return;
    const urgent = o.expiring.filter((e) => e.daysLeft <= 2).length;
    $('expBadge').hidden = urgent === 0; $('expBadge').textContent = urgent;
    $('expRows').innerHTML = o.expiring.map((e) => `<tr class="${e.daysLeft <= 0 ? 'low' : ''}"><td>${esc(e.name)}</td>
      <td>${esc(e.expiry)} ${e.daysLeft < 0 ? '<span class="tag red">po terminie</span>' : e.daysLeft === 0 ? '<span class="tag red">dziś</span>' : `<span class="tag warn">${e.daysLeft} dni</span>`}</td>
      <td class="r">${stockText(e.left, false)}</td><td class="actions-cell"><button class="small" data-writeoff="${esc(e.code)}">Odpisz</button></td></tr>`).join('')
      || '<tr><td colspan="4" class="empty">Nic nie kończy się w najbliższym tygodniu</td></tr>';
    $('schedRows').innerHTML = o.scheduled.map((x) => `<tr><td>${esc(x.name)}</td><td>${esc(x.day)}</td><td class="r">${esc(x.current)}</td><td class="r"><b>${esc(x.price)}</b></td>
      <td class="actions-cell mgr"><button class="small ghost" data-sched-del="${x.id}">${ic('trash')}</button></td></tr>`).join('') || '<tr><td colspan="5" class="empty">Brak zaplanowanych zmian</td></tr>';
    $('writeOffRows').innerHTML = o.writeOffs.map((w) => `<tr><td>${dateTimeOf(w.time)}</td><td>${esc(w.name)}</td><td class="r">${esc(w.amount)}</td><td>${esc(w.reason)}</td><td class="r">${esc(w.value)}</td><td>${esc(w.who)}</td></tr>`).join('')
      || '<tr><td colspan="6" class="empty">Brak odpisów</td></tr>';
  }
  $('schedRows').addEventListener('click', (e) => { const d = e.target.closest('[data-sched-del]'); if (d) send({ type: 'scheduleDelete', id: Number(d.dataset.schedDel) }); });
  const REASONS = ['Uszkodzony', 'Przeterminowany', 'Zepsuty', 'Kradzież', 'Do degustacji', 'Inny'];
  function openWriteOffModal(code) {
    modal(`<h2>Odpis straty</h2><form class="form" id="woForm">
      <label>Produkt<select name="code">${productOptions()}</select></label>
      <div class="grid2"><label>Ilość (szt. albo kg)<input name="amount" required inputmode="decimal"></label>
      <label>Powód<select name="reason">${REASONS.map((r) => `<option>${r}</option>`).join('')}</select></label></div>
      <p class="muted small">Towar zejdzie ze stanu, a strata (po cenie zakupu, gdy ją znamy) trafi do analiz.</p>
      <div class="actions"><button type="button" class="ghost" data-close>Anuluj</button><button class="primary">Odpisz</button></div></form>`);
    const f = $('woForm');
    if (code) f.code.value = code;
    f.addEventListener('submit', (e) => {
      e.preventDefault();
      const amount = parseQty(f.amount.value);
      if (Number.isNaN(amount) || amount <= 0) { toast('Podaj ilość', false); return; }
      S.modalWaiting = true;
      send({ type: 'writeOff', code: f.code.value, amount, reason: f.reason.value });
    });
  }
  $('writeOffBtn').onclick = () => openWriteOffModal();
  $('schedBtn').onclick = () => {
    const tomorrow = new Date(Date.now() + 86400000);
    modal(`<h2>Zaplanuj zmianę ceny</h2><form class="form" id="schForm">
      <label>Produkt<select name="code">${productOptions()}</select></label>
      <div class="grid2"><label>Nowa cena (zł)<input name="price" required inputmode="decimal"></label><label>Od dnia<input name="day" type="date" value="${dayStr(tomorrow)}"></label></div>
      <div class="actions"><button type="button" class="ghost" data-close>Anuluj</button><button class="primary">Zaplanuj</button></div></form>`);
    $('schForm').addEventListener('submit', (e) => {
      e.preventDefault();
      const f = e.target; const price = parseZl(f.price.value);
      if (!price || Number.isNaN(price)) { toast('Podaj cenę', false); return; }
      S.modalWaiting = true;
      send({ type: 'schedulePrice', code: f.code.value, price, day: f.day.value });
    });
  };
  $('bulkBtn').onclick = () => {
    modal(`<h2>Masowa zmiana cen</h2><form class="form" id="bulkForm">
      <label>Kategoria<select name="category"><option value="">Wszystkie produkty</option>${S.products.categories.map((c) => `<option>${esc(c)}</option>`).join('')}</select></label>
      <label>Zmiana w %<input name="percent" required inputmode="numeric" placeholder="np. 5 albo -10"></label>
      <label class="check"><input type="checkbox" name="nines" checked> Końcówka ,99 (jak w sklepie)</label>
      <div class="actions"><button type="button" class="ghost" data-close>Anuluj</button><button class="primary">Zmień ceny</button></div></form>`);
    $('bulkForm').addEventListener('submit', (e) => {
      e.preventDefault();
      const f = e.target; const pct = parseInt(f.percent.value, 10);
      if (!Number.isInteger(pct) || pct === 0) { toast('Podaj procent różny od zera', false); return; }
      if (!confirm(`Zmienić ceny ${f.category.value || 'wszystkich produktów'} o ${pct}%?`)) return;
      S.modalWaiting = true;
      send({ type: 'bulkPrice', category: f.category.value, percent: pct, nines: f.nines.checked });
    });
  };
  function showStockCard(m) {
    modal(`<h2>${esc(m.name)} — karta magazynowa</h2><p class="muted">Stan teraz: <b>${esc(m.stock)}</b></p>
      ${table(['Kiedy', 'Ruch', 'Ilość', 'Opis', 'Kto'], m.moves.slice(0, 60).map((x) => `<tr><td>${dateTimeOf(x.time)}</td><td>${esc(x.kind)}</td><td class="r">${esc(x.delta)}</td><td>${esc(x.note)}</td><td>${esc(x.who)}</td></tr>`), 'Brak ruchów')}
      <h2 style="margin-top:18px">Historia cen</h2>
      ${table(['Kiedy', 'Było', 'Jest', 'Kto', 'Skąd'], m.prices.map((x) => `<tr><td>${dateTimeOf(x.time)}</td><td class="r">${esc(x.old)}</td><td class="r"><b>${esc(x.new)}</b></td><td>${esc(x.who)}</td><td>${esc(x.source)}</td></tr>`), 'Cena się nie zmieniała')}
      <div class="actions"><button class="primary" data-close>Zamknij</button></div>`);
  }

  // ---- kupony, kody rabatowe, loteria
  function renderCoupons() {
    const o = S.office;
    if (!o || !S.me) return;
    const src = { promo: 'kod do wpisania', named: 'imienny', scratch: 'zdrapka' };
    $('couponRows').innerHTML = o.coupons.map((c) => `<tr><td><code>${esc(c.code)}</code></td><td>${esc(c.name)}${c.phone ? `<span class="sub">karta ${esc(c.phone)}</span>` : ''}${c.problem ? `<span class="sub" style="color:var(--red)">${esc(c.problem)}</span>` : ''}</td>
      <td>${src[c.source] || esc(c.source)}</td><td class="r">${c.uses}${c.maxUses > 0 ? ' / ' + c.maxUses : ''}</td><td>${esc(c.validTo || '—')}</td>
      <td class="actions-cell mgr"><button class="small" data-coupon-toggle="${esc(c.code)}" data-on="${c.active ? 0 : 1}">${c.active ? 'Wyłącz' : 'Włącz'}</button><button class="small ghost" data-coupon-del="${esc(c.code)}">${ic('trash')}</button></td></tr>`).join('')
      || '<tr><td colspan="6" class="empty">Brak kuponów</td></tr>';
    $('lotRows').innerHTML = o.lottery.map((d) => `<tr><td>${dateTimeOf(d.time)}</td><td>${esc(d.from)} – ${esc(d.to)}</td><td><b>${esc(d.ticket)}</b></td><td>nr ${d.sale}</td><td class="r">${d.tickets}</td></tr>`).join('')
      || '<tr><td colspan="5" class="empty">Jeszcze nie losowano</td></tr>';
  }
  $('couponRows').addEventListener('click', (e) => {
    const t = e.target.closest('[data-coupon-toggle]');
    if (t) send({ type: 'couponToggle', code: t.dataset.couponToggle, active: t.dataset.on === '1' });
    const d = e.target.closest('[data-coupon-del]');
    if (d && confirm('Usunąć kupon?')) send({ type: 'couponDelete', code: d.dataset.couponDel });
  });
  $('promoCodeBtn').onclick = () => {
    modal(`<h2>Nowy kod rabatowy</h2><form class="form" id="pcForm">
      <div class="grid2"><label>Kod (litery i cyfry)<input name="code" required maxlength="16" placeholder="np. LATO10" style="text-transform:uppercase"></label><label>Nazwa<input name="name" placeholder="np. Letni rabat"></label></div>
      <div class="grid3"><label>Rabat %<input name="percent" inputmode="numeric" placeholder="np. 10"></label><label>albo kwota (zł)<input name="amount" inputmode="decimal"></label><label>Od kwoty zakupów (zł)<input name="minBasket" inputmode="decimal"></label></div>
      <div class="grid2"><label>Ważny do<input name="validTo" type="date"></label><label>Ile razy (0 = bez limitu)<input name="maxUses" inputmode="numeric" value="0"></label></div>
      <div class="actions"><button type="button" class="ghost" data-close>Anuluj</button><button class="primary">Dodaj kod</button></div></form>`);
    $('pcForm').addEventListener('submit', (e) => {
      e.preventDefault(); const f = e.target;
      S.modalWaiting = true;
      send({ type: 'promoCodeAdd', code: f.code.value.trim(), name: f.name.value.trim(), percent: parseInt(f.percent.value || '0', 10) || 0,
        amount: parseZl(f.amount.value) || 0, minBasket: parseZl(f.minBasket.value) || 0, validTo: f.validTo.value, maxUses: parseInt(f.maxUses.value || '0', 10) || 0 });
    });
  };
  function openNamedCouponModal(key) {
    modal(`<h2>Kupon imienny</h2><p class="muted">Klient zobaczy go na kasie w „Moja karta” po zeskanowaniu karty.</p><form class="form" id="ncForm">
      <label>Nazwa<input name="name" placeholder="np. Dziękujemy za wierność"></label>
      <div class="grid3"><label>Rabat %<input name="percent" inputmode="numeric" placeholder="np. 10"></label><label>albo kwota (zł)<input name="amount" inputmode="decimal"></label><label>Ważny dni<input name="days" inputmode="numeric" value="30"></label></div>
      <div class="actions"><button type="button" class="ghost" data-close>Anuluj</button><button class="primary">Wydaj kupon</button></div></form>`);
    $('ncForm').addEventListener('submit', (e) => {
      e.preventDefault(); const f = e.target;
      S.modalWaiting = true;
      send({ type: 'namedCoupon', key, name: f.name.value.trim(), percent: parseInt(f.percent.value || '0', 10) || 0, amount: parseZl(f.amount.value) || 0, days: parseInt(f.days.value || '30', 10) });
    });
  }
  const todayStr = dayStr(new Date());
  $('lotFrom').value = dayStr(new Date(Date.now() - 6 * 86400000)); $('lotTo').value = todayStr;
  $('lotBtn').onclick = () => send({ type: 'lotteryDraw', from: $('lotFrom').value, to: $('lotTo').value });

  // ---- analizy
  $('anFrom').value = dayStr(new Date(new Date().getFullYear(), new Date().getMonth(), 1)); $('anTo').value = todayStr;
  function requestAnalytics() { send({ type: 'analytics', from: $('anFrom').value, to: $('anTo').value }); }
  $('anBtn').onclick = requestAnalytics;
  function renderAnalytics() {
    const a = S.analytics;
    if (!a) return;
    const w = a.week;
    const kpi = (k, now, before, change) => `<div class="kpi"><div class="k">${k}</div><div class="v">${esc(now)}</div><small>tydzień temu ${esc(before)} · <b style="color:${String(change).startsWith('-') ? 'var(--red)' : 'var(--green)'}">${esc(change)}</b></small></div>`;
    $('anWeek').innerHTML = kpi('Utarg', w.now.revenue, w.before.revenue, w.revenueChange) + kpi('Paragony', w.now.count, w.before.count, w.countChange)
      + kpi('Średni koszyk', w.now.avg, w.before.avg, w.avgChange) + kpi('Pozycji w koszyku', w.now.items, w.before.items, '');
    const max = Math.max(1, ...a.heatmap.flat());
    $('anHeat').innerHTML = `<div class="heat"><div class="h"></div>${Array.from({ length: 24 }, (_, h) => `<div class="h">${h % 3 === 0 ? h : ''}</div>`).join('')}
      ${a.heatmap.map((row, d) => `<div class="h">${DAY_NAMES[d]}</div>${row.map((v, h) => `<div title="${DAY_NAMES[d]} ${h}:00 — ${v}" style="background:${v ? `color-mix(in srgb, var(--teal) ${Math.round(15 + 85 * v / max)}%, transparent)` : 'var(--field)'}"></div>`).join('')}`).join('')}</div>`;
    columnChart($('anBasket'), { labels: a.basket.map((d) => d.day.slice(8)), values: a.basket.map((d) => d.avg), tip: (i) => `<b>${a.basket[i].day}</b><br>średni koszyk ${zl(a.basket[i].avg)} · ${a.basket[i].count} paragonów`, fmt: (v) => zl(v), every: 5 });
    $('anCats').innerHTML = table(['Dział', 'Utarg', 'Udział'], a.categories.map((c) => `<tr><td>${esc(c.category)}</td><td class="r">${esc(c.revenue)}</td><td class="r" style="width:40%"><div class="goal-bar" style="margin:0"><div style="width:${c.share}%"></div></div>${c.share}%</td></tr>`), 'Brak sprzedaży w tym okresie');
    $('anCashiers').innerHTML = table(['Kasjer', 'Paragony', 'Utarg', 'Śr. czas', 'Pozycji/min', 'Storna'], a.cashiers.map((c) => `<tr><td>${esc(c.name)}</td><td class="r">${c.receipts}</td><td class="r">${esc(c.revenue)}</td><td class="r">${esc(c.avgTime)}</td><td class="r">${esc(c.perMinute)}</td><td class="r">${c.voids}</td></tr>`), 'Brak danych');
    $('anMargin').innerHTML = table(['Produkt', 'Przychód', 'Koszt', 'Marża', '%'], a.margin.map((m) => `<tr><td>${esc(m.name)}</td><td class="r">${esc(m.revenue)}</td><td class="r">${esc(m.cost)}</td><td class="r"><b>${esc(m.margin)}</b></td><td class="r">${esc(m.percent)}</td></tr>`), 'Brak danych — wpisz ceny zakupu w produktach');
    $('anAbc').innerHTML = table(['Klasa', 'Produkt', 'Przychód', 'Udział'], a.abc.map((x) => `<tr><td><span class="tag ${x.klass === 'A' ? 'green' : x.klass === 'B' ? 'warn' : ''}">${x.klass}</span></td><td>${esc(x.name)}</td><td class="r">${esc(x.revenue)}</td><td class="r">${esc(x.share)}</td></tr>`), 'Brak sprzedaży');
    $('anForecast').innerHTML = table(['Produkt', 'Stan', 'Sprzedaż/dzień', 'Wystarczy na'], a.forecast.map((x) => `<tr class="${x.daysLeft <= 3 ? 'low' : ''}"><td>${esc(x.name)}</td><td class="r">${esc(x.stock)}</td><td class="r">${esc(x.perDay)}</td><td class="r"><b>${x.daysLeft >= 999 ? '—' : x.daysLeft + ' dni'}</b></td></tr>`), 'Za mało sprzedaży do prognozy');
    $('anSlow').innerHTML = table(['Produkt', 'Stan', 'Ostatnio sprzedany'], a.slow.map((x) => `<tr><td>${esc(x.name)}</td><td class="r">${esc(x.stock)}</td><td>${x.lastSale ? dateOf(x.lastSale) : 'nigdy'}</td></tr>`), 'Wszystko się sprzedaje');
    $('anLosses').innerHTML = table(['Powód', 'Odpisów', 'Wartość'], a.losses.map((x) => `<tr><td>${esc(x.reason)}</td><td class="r">${x.count}</td><td class="r">${esc(x.value)}</td></tr>`), 'Brak strat');
  }

  // ---- druki (otwierane w nowym oknie i drukowane z przeglądarki)
  function printSheet(title, body) {
    const w = window.open('', '_blank');
    if (!w) { toast('Przeglądarka zablokowała nowe okno', false); return; }
    w.document.write(`<!doctype html><html lang="pl"><head><meta charset="utf-8"><title>${esc(title)}</title><link rel="stylesheet" href="/style.css">
      <style>body{background:#fff;padding:24px;color:#111} svg.i{width:44px;height:44px;stroke-width:1.5} @media print{button{display:none}}</style></head>
      <body class="print-sheet"><button onclick="print()">Drukuj</button><h1>${esc(title)}</h1>${body}<script src="/icons.js"><\/script></body></html>`);
    w.document.close();
  }
  $('leafletBtn').onclick = () => {
    const prods = S.products ? S.products.items : [];
    const items = [];
    (S.promos ? S.promos.items : []).filter((x) => x.running).forEach((x) => {
      const p = prods.find((pp) => (x.productCodes || []).includes(pp.code)) || prods.find((pp) => x.category && pp.category === x.category);
      items.push({ p, title: x.name, price: x.describe, note: x.whenText || '' });
    });
    prods.filter((p) => p.loyaltyPrice != null).forEach((p) => items.push({ p, title: p.name, price: zl(p.loyaltyPrice), note: `z kartą · zwykła ${zl(p.price)}` }));
    printSheet(`${S.store} — gazetka`, `<p>Ceny i promocje z kasy na dziś (${dateOf(Date.now())}). Sklep do zabawy.</p><div class="leaflet">${items.map((it) =>
      `<div class="item">${it.p ? picSvg(it.p, '') : ''}<h3>${esc(it.title)}</h3><div class="price">${esc(it.price)}</div><p>${esc(it.note)}</p></div>`).join('')}</div>`);
  };
  $('moneyBtn').onclick = () => {
    const notes = [10, 20, 50, 100, 200].flatMap((n) => [n, n, n]);
    const coins = [1, 2, 5, 1, 2, 5, 1, 2, 5, 1, 2, 5];
    printSheet('Pieniądze na niby', `<p>Wytnij po liniach. To nie są prawdziwe pieniądze — tylko do zabawy w sklep.</p>
      <div class="money-grid">${notes.map((n) => `<div class="money-note">${n} zł<small>NA NIBY</small></div>`).join('')}</div>
      <div style="display:flex;flex-wrap:wrap;gap:12px;margin-top:16px">${coins.map((c) => `<div class="money-coin">${c} zł</div>`).join('')}${[50, 20, 10, 50, 20, 10].map((g) => `<div class="money-coin" style="width:66px;height:66px;font-size:16px">${g} gr</div>`).join('')}</div>`);
  };
  $('pictureListBtn').onclick = () => {
    const prods = (S.products ? S.products.items : []).filter((p) => !p.isBag && !p.withdrawn);
    const pick = prods.slice().sort(() => Math.random() - 0.5).slice(0, 6);
    printSheet('Moja lista zakupów', `<p>Znajdź w sklepie i zaznacz, co już masz w koszyku.</p><table class="list-sheet">${pick.map((p) =>
      `<tr><td>${picSvg(p, '')}</td><td>${esc(p.name)}</td><td><div class="box"></div></td></tr>`).join('')}</table>`);
  };
  $('diplomaBtn').onclick = () => {
    const name = prompt('Imię dziecka na dyplomie:', '') || '';
    const k = S.extras && S.extras.kids;
    printSheet('Dyplom', `<div class="diploma"><h1 style="font-size:44px;margin:0">DYPLOM</h1><p style="font-size:22px">małego kupującego</p>
      <p style="font-size:36px;font-weight:700">${esc(name || '……………………')}</p><p style="font-size:18px">za samodzielne zakupy w sklepie „${esc(S.store)}”${k ? ` · wykonane zadania: ${k.done}` : ''}</p>
      <p>${dateOf(Date.now())}</p></div>`);
  };

  connect();
})();
