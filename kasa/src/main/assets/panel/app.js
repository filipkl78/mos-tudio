/* Panel sklepu — łączy się z kasą na tablecie przez WebSocket. */
(() => {
  'use strict';

  // ------------------------------------------------------------------ narzędzia
  const $ = (id) => document.getElementById(id);
  const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const zl = (g) => (g / 100).toFixed(2).replace('.', ',') + ' zł';
  const zlInput = (g) => (g / 100).toFixed(2).replace('.', ',');
  const parseZl = (s) => {
    const t = String(s ?? '').trim();
    if (!t) return null;
    const v = Number(t.replace(/\s/g, '').replace(',', '.'));
    return Number.isFinite(v) ? Math.round(v * 100) : NaN;
  };
  const parseQty = (s) => {
    const v = Number(String(s ?? '').trim().replace(',', '.'));
    return Number.isFinite(v) ? v : NaN;
  };
  const qtyText = (v, kg) => (kg ? v.toFixed(3).replace('.', ',') + ' kg' : String(Math.round(v)) + ' szt.');
  const stockText = (v, kg) => (kg ? v.toFixed(3).replace('.', ',').replace(/,?0+$/, '') + ' kg' : String(Math.round(v)));
  const pad = (n) => String(n).padStart(2, '0');
  const dayStr = (d) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
  const timeOf = (t) => new Date(t).toLocaleTimeString('pl-PL', { hour: '2-digit', minute: '2-digit' });
  const dateTimeOf = (t) => new Date(t).toLocaleString('pl-PL', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' });
  const clock = (ms) => { const s = Math.max(0, Math.floor(ms / 1000)); return `${Math.floor(s / 60)}:${pad(s % 60)}`; };

  const S = {
    ws: null, token: sessionStorage.getItem('kasaToken'), me: null, employees: [], store: 'Panel sklepu',
    state: null, stateAt: 0, products: null, sales: null, staff: [], log: [], settings: null, report: null,
    view: 'live', lastRequestId: null, sound: false, audio: null, showCodes: false,
    modalWaiting: false,
  };
  const isManager = () => S.me && S.me.role === 'Manager';

  function send(obj) {
    if (S.ws && S.ws.readyState === 1) S.ws.send(JSON.stringify(obj));
    else toast('Brak połączenia z kasą', false);
  }

  function toast(message, ok) {
    const el = document.createElement('div');
    el.className = 'toast ' + (ok === false ? 'err' : ok === true ? 'ok' : '');
    el.textContent = message;
    $('toasts').appendChild(el);
    setTimeout(() => el.remove(), ok === false ? 5000 : 3000);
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
  function barcodeSvg(code) {
    const bits = eanBits(code);
    if (!bits) return '<div class="muted" style="padding:24px 0">kod bez paska (wpisz ręcznie)</div>';
    const q = 10, h = 60, w = bits.length + 2 * q;
    let rects = '';
    for (let i = 0; i < bits.length;) {
      if (bits[i] === '1') { let j = i; while (bits[j] === '1') j++; rects += `<rect x="${i + q}" y="0" width="${j - i}" height="${h}"/>`; i = j; } else i++;
    }
    return `<svg class="barcode" viewBox="0 0 ${w} ${h}" preserveAspectRatio="none" shape-rendering="crispEdges"><rect width="${w}" height="${h}" fill="#fff"/><g fill="#000">${rects}</g></svg>`;
  }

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
      case 'report': S.report = m; renderReport(); break;
      case 'sale': openReturnModal(m); break;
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
    $('stockCsv').href = `/export/magazyn.csv?t=${encodeURIComponent(S.token)}`;
    renderAll();
  }
  $('loginForm').addEventListener('submit', (e) => {
    e.preventDefault();
    send({ type: 'login', employeeId: $('loginEmployee').value, pin: $('loginPin').value.trim() });
  });
  $('logoutBtn').onclick = () => send({ type: 'logout' });

  // ------------------------------------------------------------------ zakładki
  document.querySelectorAll('#tabs button').forEach((b) => {
    b.onclick = () => showView(b.dataset.view);
  });
  function showView(v) {
    S.view = v;
    document.querySelectorAll('#tabs button').forEach((b) => b.classList.toggle('active', b.dataset.view === v));
    document.querySelectorAll('.view').forEach((el) => { el.hidden = el.id !== 'view-' + v; });
    if (v === 'reports' && !S.report) setRange('today');
  }

  function renderAll() {
    renderLive(); renderLiveSide(); renderSettings(); renderSales(); renderProducts(); renderStaff(); renderLog();
  }

  // ------------------------------------------------------------------ NA ŻYWO
  function statusText(s) {
    if (s.outOfOrder) return '🚧 Tryb awarii — kasa nieczynna';
    if (s.locked) return '⏸ Transakcja wstrzymana: ' + s.lockReason;
    switch (s.screen) {
      case 'Welcome': return '⏸ Kasa czeka na klienta';
      case 'Finished': return '✅ Zakończono — paragon na ekranie';
      case 'Shopping':
        if (s.tab === 'Deposit') return '♻️ Klient oddaje opakowania';
        if (s.tab === 'MyCard') return '💚 Klient w zakładce Moja karta';
        return '🔎 Klient skanuje produkty';
      case 'Payment': {
        const p = s.payment;
        return ({
          ChooseMethod: '💳 Wybór formy płatności', WaitingForCard: `💳 Czeka na kartę (${p.method})`,
          EnterBlik: '📱 Wpisywanie kodu BLIK', Processing: '⏳ Autoryzacja płatności…',
          Approved: '✅ Płatność zaakceptowana', Declined: '❌ Płatność odrzucona',
        })[p.state] || '💳 Płatność';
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
      s.demo ? '<span class="tag warn">🧪 DEMO</span>' : '',
      s.outOfOrder ? '<span class="tag red">🚧 AWARIA</span>' : '',
      s.locked ? '<span class="tag red">⏸ WSTRZYMANA</span>' : '',
      s.loyalty ? '<span class="tag green">💚 karta klienta</span>' : '',
      s.voice ? '' : '<span class="tag">🔇 bez głosu</span>',
    ].join(' ');
    $('count').textContent = s.count ? `(${s.count} szt.)` : '';

    // Prośba o obsługę
    const r = s.request;
    $('request').hidden = !r;
    $('reqBadge').hidden = !r;
    if (r) {
      $('requestLabel').textContent = r.label;
      if (r.id !== S.lastRequestId) { beep(); S.lastRequestId = r.id; }
    }

    // Przyciski
    const active = s.screen === 'Shopping' || s.screen === 'Payment';
    $('lockBtn').textContent = s.locked ? '▶ Odblokuj transakcję' : '⏸ Wstrzymaj transakcję';
    $('lockBtn').className = s.locked ? 'ok' : 'warn';
    $('lockBtn').disabled = !s.locked && !active;
    $('ageBtn').hidden = !s.needsAgeCheck;
    $('cancelBtn').disabled = !active;

    // Koszyk
    const ul = $('basket');
    const rows = s.lines.map((l) => `
      <li class="${l.id === s.lastLineId && l.id !== lastLineSeen ? 'new' : ''}">
        <span class="emoji">${esc(l.emoji)}</span>
        <span class="name"><b>${esc(l.name)}${l.age ? ' 🔞' : ''}</b><small>${esc(l.detail)}</small>
          ${l.discounts.map((d) => `<div class="disc">${esc(d)}</div>`).join('')}
          ${l.deposit ? `<small>${esc(l.deposit)}</small>` : ''}</span>
        <span class="price">${esc(l.total)}</span>
        ${s.screen === 'Shopping' ? `<button class="ghost small" data-remove="${l.id}" title="Usuń z koszyka">🗑</button>` : ''}
      </li>`);
    s.coupons.forEach((c) => rows.push(`<li class="adj"><span class="emoji">🎟️</span><span class="name"><b>Kupon: ${esc(c.label)}</b></span><span class="price">${esc(c.value)}</span></li>`));
    s.vouchers.forEach((v) => rows.push(`<li class="adj"><span class="emoji">🎫</span><span class="name"><b>${esc(v.label)}</b></span><span class="price">${esc(v.value)}</span></li>`));
    if (s.containers.count > 0) rows.push(`<li class="adj"><span class="emoji">♻️</span><span class="name"><b>Skanowane opakowania: ${s.containers.count}</b><small>jeszcze bez bonu</small></span><span class="price">${esc(s.containers.value)}</span></li>`);
    ul.innerHTML = rows.length ? rows.join('') : '<li class="empty" style="display:block">Koszyk jest pusty</li>';
    const fresh = ul.querySelector('li.new');
    if (fresh) { fresh.scrollIntoView({ block: 'nearest' }); setTimeout(() => fresh.classList.remove('new'), 1500); }
    lastLineSeen = s.lastLineId;

    const t = s.totals;
    $('totals').innerHTML = [
      t.discount ? `<div class="row"><span>Suma bez rabatów</span><span>${esc(t.regular)}</span></div><div class="row" style="color:var(--red)"><span>Rabaty i kupony</span><span>${esc(t.discount)}</span></div>` : '',
      t.deposits ? `<div class="row"><span>Kaucja</span><span>${esc(t.deposits)}</span></div>` : '',
      t.vouchers ? `<div class="row" style="color:var(--green)"><span>Bony kaucyjne</span><span>${esc(t.vouchers)}</span></div>` : '',
      `<div class="row pay"><span>Do zapłaty</span><span>${esc(t.toPay)}</span></div>`,
    ].join('');

    // Nierozpoznane kody
    $('unknownCard').hidden = !s.unknown.length;
    $('unknownRows').innerHTML = s.unknown.map((u) => `
      <tr><td><code>${esc(u.code)}</code></td><td class="muted">${timeOf(u.time)}</td>
      <td class="actions-cell"><button class="small primary mgr" data-add-code="${esc(u.code)}">➕ Dodaj produkt</button>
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
      $('kDemo').textContent = t.demoCount ? `+ ${t.demoCount} w trybie demo` : '';
      $('kAvg').textContent = t.avg;
      $('kDuration').textContent = `średni czas: ${t.avgDuration}`;
      $('kDiscounts').textContent = t.discounts;
      $('kDeposit').textContent = `kaucja pobrana: ${t.deposits}`;
      $('depositSummary').innerHTML = `Dziś oddano <b>${t.containers}</b> opakowań · wydano <b>${t.vouchersIssued}</b> bonów na <b>${esc(t.vouchersIssuedValue)}</b> · odliczono z bonów <b>${esc(t.vouchersUsed)}</b>.<br>Niewykorzystane bony: <b>${d.vouchers.openCount}</b> na <b>${esc(d.vouchers.openValue)}</b>.`;
      $('liveRecent').innerHTML = d.recent.slice(0, 8).map((r) => `<tr class="${r.demo ? 'demo' : ''}"><td>#${r.number}</td><td>${timeOf(r.time)}</td><td>${esc(r.method)}${r.demo ? ' <span class="tag warn">DEMO</span>' : ''}</td><td class="r"><b>${esc(r.total)}</b></td></tr>`).join('')
        || '<tr><td colspan="4" class="empty">Jeszcze nic nie sprzedano</td></tr>';
    }
    const p = S.products;
    if (p) {
      const low = p.items.filter((i) => i.stock <= i.minStock).sort((a, b) => a.stock - b.stock);
      $('lowCard').hidden = !low.length;
      $('lowBadge').hidden = !low.length;
      $('lowBadge').textContent = low.length;
      $('lowRows').innerHTML = low.map((i) => `<tr><td>${esc(i.emoji)} ${esc(i.name)}</td>
        <td class="r" style="color:var(--red)"><b>${stockText(i.stock, i.unit === 'Kilogram')}</b> / min. ${stockText(i.minStock, i.unit === 'Kilogram')}</td>
        <td class="actions-cell"><button class="small" data-delivery="${esc(i.code)}">🚚 Dostawa</button></td></tr>`).join('');
    }
  }

  // Licznik czasu transakcji odświeżany lokalnie
  setInterval(() => {
    const s = S.state;
    $('clock').textContent = new Date().toLocaleTimeString('pl-PL');
    if (!s) return;
    $('timer').textContent = s.elapsedMs == null ? '⏱ –' : '⏱ ' + clock(s.elapsedMs + (performance.now() - S.stateAt));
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
  $('basket').addEventListener('click', (e) => {
    const id = e.target.closest('[data-remove]')?.dataset.remove;
    if (id && confirm('Usunąć ten produkt z koszyka klienta?')) send({ type: 'removeLine', lineId: Number(id) });
  });

  // ------------------------------------------------------------------ ustawienia kasy
  function renderSettings() {
    const st = S.settings;
    if (!st) return;
    $('setDemo').checked = st.demoMode;
    $('setVoice').checked = st.voiceEnabled;
    $('setOut').checked = st.outOfOrder;
    if (document.activeElement !== $('outMsg')) $('outMsg').value = st.outOfOrderMessage;
    if (document.activeElement !== $('depositRate')) $('depositRate').value = zlInput(st.depositRate);
  }
  $('setDemo').onchange = (e) => send({ type: 'setSettings', demoMode: e.target.checked });
  $('setVoice').onchange = (e) => send({ type: 'setSettings', voiceEnabled: e.target.checked });
  $('setOut').onchange = (e) => send({ type: 'setSettings', outOfOrder: e.target.checked, outOfOrderMessage: $('outMsg').value.trim() });
  $('saveDeposit').onclick = () => {
    const g = parseZl($('depositRate').value);
    if (!g || g <= 0) { toast('Podaj kwotę, np. 0,50', false); return; }
    send({ type: 'setSettings', depositRate: g });
  };

  // ------------------------------------------------------------------ SPRZEDAŻ I ZWROTY
  function renderSales() {
    const d = S.sales;
    if (!d || !S.me) return;
    const t = encodeURIComponent(S.token || '');
    $('salesRows').innerHTML = d.recent.map((r) => `
      <tr class="${r.demo ? 'demo' : ''}">
        <td>#${r.number}</td><td>${dateTimeOf(r.time)}</td><td>${r.items}</td>
        <td>${esc(r.method)}${r.loyalty ? ' 💚' : ''}${r.demo ? ' <span class="tag warn">DEMO</span>' : ''}${r.returned ? ' <span class="tag red">zwrot</span>' : ''}</td>
        <td>${esc(r.duration)}</td><td class="r"><b>${esc(r.total)}</b></td>
        <td class="actions-cell"><a href="/paragon/${r.number}-${esc(r.key)}.pdf" target="_blank">🧾 PDF</a>
          <button class="small ghost" data-return="${r.number}">↩ Zwrot</button></td>
      </tr>`).join('') || '<tr><td colspan="7" class="empty">Jeszcze nic nie sprzedano</td></tr>';
    $('returnRows').innerHTML = d.returns.map((r) => `
      <tr><td>${r.id}</td><td>${dateTimeOf(r.time)}</td><td>#${r.saleNumber}</td><td>${esc(r.reason)}<br><small class="muted">${esc(r.method)}</small></td>
      <td>${esc(r.employee)}</td><td class="r"><b>${esc(r.total)}</b></td>
      <td class="actions-cell"><a href="/zwrot/${r.id}.pdf?t=${t}" target="_blank">PDF</a></td></tr>`).join('')
      || '<tr><td colspan="7" class="empty">Brak zwrotów</td></tr>';
    $('voucherInfo').innerHTML = `Niewykorzystane: <b>${d.vouchers.openCount}</b> na <b>${esc(d.vouchers.openValue)}</b>`;
    $('voucherRows').innerHTML = d.vouchers.recent.map((v) => `
      <tr><td>${v.number}<br><small class="muted"><code>${esc(v.code)}</code></small></td><td>${dateTimeOf(v.time)}</td>
      <td>${v.containers || '<span class="muted">reszta</span>'}</td><td class="r"><b>${esc(v.amount)}</b></td>
      <td>${v.usedInSale ? `<span class="tag">wykorzystany #${v.usedInSale}</span>` : '<span class="tag green">aktywny</span>'}</td></tr>`).join('')
      || '<tr><td colspan="5" class="empty">Brak bonów</td></tr>';
  }
  $('clearSalesBtn').onclick = () => {
    if (confirm('Usunąć całą historię sprzedaży, zwrotów i bonów? Tego nie da się cofnąć.')) send({ type: 'clearSales' });
  };
  $('salesRows').addEventListener('click', (e) => {
    const n = e.target.closest('[data-return]')?.dataset.return;
    if (n) send({ type: 'getSale', number: Number(n) });
  });

  function openReturnModal(sale) {
    const rows = sale.items.map((i) => `
      <tr><td>${esc(i.emoji)} ${esc(i.name)}<br><small class="muted">kupiono ${esc(i.amountText)}${i.returnedText ? ', zwrócono już ' + esc(i.returnedText) : ''} · zapłacono ${esc(i.paid)}</small></td>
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

  // ------------------------------------------------------------------ PRODUKTY I MAGAZYN
  function renderProducts() {
    const p = S.products;
    if (!p || !S.me) return;
    const q = $('productSearch').value.trim().toLowerCase();
    const items = p.items
      .filter((i) => !q || i.name.toLowerCase().includes(q) || i.code.includes(q))
      .sort((a, b) => a.name.localeCompare(b.name, 'pl'));
    $('productRows').innerHTML = items.map((i) => {
      const kg = i.unit === 'Kilogram';
      const flags = [
        i.age ? '<span class="tag red">18+</span>' : '',
        i.deposit ? `<span class="tag green">kaucja ${zl(i.deposit)}</span>` : '',
        i.promo ? '<span class="tag warn">drugi −50%</span>' : '',
        !i.hasBarcode ? '<span class="tag">bez kodu</span>' : '',
        i.isBag ? '<span class="tag">torba</span>' : '',
      ].join(' ');
      const low = i.stock <= i.minStock;
      return `<tr class="${low ? 'low' : ''}">
        <td>${esc(i.emoji)} <b>${esc(i.name)}</b> ${flags}</td>
        <td><code>${esc(i.code)}</code></td>
        <td class="r">${zl(i.price)}${kg ? '/kg' : ''}</td>
        <td class="r">${i.loyaltyPrice != null ? zl(i.loyaltyPrice) : '<span class="muted">–</span>'}</td>
        <td>${esc(i.vat)}</td>
        <td class="r" ${low ? 'style="color:var(--red)"' : ''}><b>${stockText(i.stock, kg)}</b> ${kg ? '' : 'szt.'}</td>
        <td class="r muted">${stockText(i.minStock, kg)}</td>
        <td class="actions-cell">
          <button class="small" data-delivery="${esc(i.code)}">🚚</button>
          <button class="small mgr" data-edit="${esc(i.code)}">✏️ Edytuj</button>
          <button class="small ghost mgr" data-delete="${esc(i.code)}">🗑</button>
        </td></tr>`;
    }).join('') || '<tr><td colspan="8" class="empty">Brak produktów</td></tr>';

    $('codesSection').hidden = !S.showCodes;
    if (S.showCodes) {
      const cards = p.items.filter((i) => i.hasBarcode && eanBits(i.code)).sort((a, b) => a.name.localeCompare(b.name, 'pl'))
        .map((i) => `<div class="code-card"><div class="n">${esc(i.emoji)} ${esc(i.name)}</div>${barcodeSvg(i.code)}<div class="c">${esc(i.code)}</div><div class="muted">${zl(i.price)}</div></div>`);
      const coupons = p.coupons.map((c) => `<div class="code-card" style="border-color:var(--teal)"><div class="n">${esc(c.emoji)} KUPON: ${esc(c.name)}</div>${barcodeSvg(c.code)}<div class="c">${esc(c.code)}</div><div class="muted">${esc(c.conditions)}</div></div>`);
      $('codes').innerHTML = coupons.concat(cards).join('');
    }
  }
  $('productSearch').addEventListener('input', renderProducts);
  $('codesBtn').onclick = () => { S.showCodes = !S.showCodes; renderProducts(); };
  $('addProductBtn').onclick = () => openProductModal(null);
  $('deliveryBtn').onclick = () => openDeliveryModal(null);

  document.addEventListener('click', (e) => {
    const t = e.target.closest('button, a');
    if (!t) return;
    if (t.dataset.edit) openProductModal(t.dataset.edit);
    else if (t.dataset.delivery) openDeliveryModal(t.dataset.delivery);
    else if (t.dataset.delete) {
      const p = S.products.items.find((i) => i.code === t.dataset.delete);
      if (p && confirm(`Usunąć produkt „${p.name}”?`)) send({ type: 'deleteProduct', code: p.code });
    } else if (t.dataset.addCode) openProductModal(null, t.dataset.addCode);
    else if (t.dataset.dismiss) send({ type: 'dismissUnknown', code: t.dataset.dismiss });
    else if (t.hasAttribute('data-close')) closeModal();
  });

  function openProductModal(code, newCode) {
    const p = code ? S.products.items.find((i) => i.code === code) : null;
    const v = p || {
      code: newCode || '', name: '', emoji: '📦', price: 0, loyaltyPrice: null, vat: 'A', unit: 'Piece', promo: null,
      age: false, hasBarcode: true, isBag: false, deposit: 0, stock: 0, minStock: 5,
    };
    modal(`<h2>${p ? '✏️ Edytuj produkt' : '➕ Nowy produkt'}</h2>
      <form class="form" id="productForm">
        <label>Kod kreskowy (EAN) albo kod PLU<input name="code" required value="${esc(v.code)}" placeholder="np. 5901234123457"></label>
        <label>Nazwa<input name="name" required value="${esc(v.name)}" placeholder="np. Mleko 2% 1 l"></label>
        <div class="grid3">
          <label>Ikona (emoji)<input name="emoji" value="${esc(v.emoji)}"></label>
          <label>Cena (zł)<input name="price" required inputmode="decimal" value="${p ? zlInput(v.price) : ''}" placeholder="np. 3,49"></label>
          <label>Cena z kartą (zł)<input name="loyaltyPrice" inputmode="decimal" value="${v.loyaltyPrice != null ? zlInput(v.loyaltyPrice) : ''}" placeholder="brak"></label>
        </div>
        <div class="grid3">
          <label>VAT<select name="vat"><option value="A">A 23%</option><option value="B">B 8%</option><option value="C">C 5%</option></select></label>
          <label>Sprzedaż<select name="unit"><option value="Piece">na sztuki</option><option value="Kilogram">na wagę (cena za kg)</option></select></label>
          <label>Promocja<select name="promo"><option value="">brak</option><option value="SecondHalfPrice">drugi 50% taniej</option></select></label>
        </div>
        <div class="grid3">
          <label>Kaucja za opakowanie<select name="deposit"><option value="0">brak</option><option value="50">0,50 zł (plastik, puszka)</option><option value="100">1,00 zł (szkło zwrotne)</option></select></label>
          <label>Stan magazynu<input name="stock" inputmode="decimal" value="${stockText(v.stock, v.unit === 'Kilogram')}"></label>
          <label>Ostrzegaj poniżej<input name="minStock" inputmode="decimal" value="${stockText(v.minStock, v.unit === 'Kilogram')}"></label>
        </div>
        <label class="check"><input type="checkbox" name="age" ${v.age ? 'checked' : ''}> Alkohol / produkt 18+ (kasa wezwie obsługę)</label>
        <label class="check"><input type="checkbox" name="noBarcode" ${v.hasBarcode ? '' : 'checked'}> Bez kodu kreskowego — klient wybiera go w zakładce „Bez kodu”</label>
        <label class="check"><input type="checkbox" name="isBag" ${v.isBag ? 'checked' : ''}> Torba — proponowana przed płatnością</label>
        <div class="actions"><button type="button" class="ghost" data-close>Anuluj</button><button class="primary">Zapisz</button></div>
      </form>`);
    const f = $('productForm');
    f.vat.value = v.vat; f.unit.value = v.unit; f.promo.value = v.promo || ''; f.deposit.value = String(v.deposit || 0);
    f.addEventListener('submit', (e) => {
      e.preventDefault();
      const price = parseZl(f.price.value);
      const loyalty = parseZl(f.loyaltyPrice.value);
      const stock = parseQty(f.stock.value || '0');
      const minStock = parseQty(f.minStock.value || '0');
      if (price == null || Number.isNaN(price) || price < 0) { toast('Podaj poprawną cenę, np. 3,49', false); return; }
      if (Number.isNaN(loyalty)) { toast('Nieprawidłowa cena z kartą', false); return; }
      if (Number.isNaN(stock) || Number.isNaN(minStock)) { toast('Nieprawidłowy stan magazynu', false); return; }
      const product = {
        code: f.code.value.trim(), name: f.name.value.trim(), emoji: f.emoji.value.trim() || '📦', price,
        loyaltyPrice: loyalty == null ? null : loyalty, vat: f.vat.value, unit: f.unit.value, promo: f.promo.value || null,
        age: f.age.checked, hasBarcode: !f.noBarcode.checked, isBag: f.isBag.checked, deposit: Number(f.deposit.value),
        stock, minStock,
      };
      S.modalWaiting = true;
      send({ type: 'saveProduct', product, originalCode: p ? p.code : '' });
    });
    (p ? f.name : (newCode ? f.name : f.code)).focus();
  }

  function openDeliveryModal(code) {
    const items = S.products.items.slice().sort((a, b) => a.name.localeCompare(b.name, 'pl'));
    modal(`<h2>🚚 Przyjęcie dostawy</h2>
      <form class="form" id="deliveryForm">
        <label>Produkt<select name="code">${items.map((i) => `<option value="${esc(i.code)}">${esc(i.emoji)} ${esc(i.name)} — stan ${stockText(i.stock, i.unit === 'Kilogram')} ${i.unit === 'Kilogram' ? 'kg' : 'szt.'}</option>`).join('')}</select></label>
        <div class="grid2">
          <label>Ilość (szt. albo kg)<input name="amount" required inputmode="decimal" placeholder="np. 24"></label>
          <label>Dokument / dostawca<input name="note" placeholder="np. FV 12/2026, Hurtownia ABC"></label>
        </div>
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
      send({ type: 'delivery', code: f.code.value, amount, note: f.note.value.trim() });
    });
  }

  // ------------------------------------------------------------------ RAPORTY
  function setRange(kind) {
    const now = new Date();
    let from = new Date(now), to = new Date(now);
    if (kind === 'yesterday') { from.setDate(now.getDate() - 1); to = new Date(from); }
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
    const t = encodeURIComponent(S.token || '');
    const q = `from=${r.from}&to=${r.to}&t=${t}`;
    $('reportBody').innerHTML = `
      <div class="toolbar"><h2 class="grow" style="margin:0">Raport: ${esc(s.label)}</h2>
        <span class="muted">Eksport do Excela:</span>
        <a href="/export/transakcje.csv?${q}">⬇ Transakcje</a>
        <a href="/export/pozycje.csv?${q}">⬇ Sprzedane produkty</a>
        <a href="/export/zwroty.csv?${q}">⬇ Zwroty</a>
        <a href="/export/magazyn.csv?t=${t}">⬇ Magazyn</a>
      </div>
      <div class="kpis">
        <div class="kpi main"><div class="k">Utarg</div><div class="v">${esc(s.revenue)}</div><small>netto po zwrotach: ${esc(s.net)}</small></div>
        <div class="kpi"><div class="k">Transakcje</div><div class="v">${s.count}</div><small>${s.demoCount ? `+ ${s.demoCount} demo` : 'bez trybu demo'}</small></div>
        <div class="kpi"><div class="k">Średni koszyk</div><div class="v">${esc(s.avg)}</div><small>średni czas: ${esc(s.avgDuration)}</small></div>
        <div class="kpi"><div class="k">Zwroty</div><div class="v">${esc(s.returns)}</div><small>${s.returnsCount} zwrotów</small></div>
        <div class="kpi"><div class="k">Rabaty i kupony</div><div class="v">${esc(s.discounts)}</div></div>
        <div class="kpi"><div class="k">Kaucja pobrana</div><div class="v">${esc(s.deposits)}</div></div>
        <div class="kpi"><div class="k">Oddane opakowania</div><div class="v">${s.containers}</div><small>${s.vouchersIssued} bonów na ${esc(s.vouchersIssuedValue)}</small></div>
        <div class="kpi"><div class="k">Odliczone z bonów</div><div class="v">${esc(s.vouchersUsed)}</div></div>
      </div>
      <div class="grid2" style="margin-top:18px">
        <section class="card"><h3>Formy płatności</h3>${table([{ t: 'Płatność' }, { t: 'Liczba', r: 1 }, { t: 'Kwota', r: 1 }],
          s.methods.map((m) => `<tr><td>${esc(m.method)}</td><td class="r">${m.count}</td><td class="r"><b>${esc(m.total)}</b></td></tr>`), 'Brak sprzedaży')}</section>
        <section class="card"><h3>VAT (PTU)</h3>${table([{ t: 'Stawka' }, { t: 'Sprzedaż brutto', r: 1 }, { t: 'w tym VAT', r: 1 }],
          s.vat.map((v) => `<tr><td>${esc(v.rate)}</td><td class="r">${esc(v.gross)}</td><td class="r"><b>${esc(v.tax)}</b></td></tr>`), 'Brak sprzedaży')}</section>
        <section class="card"><h3>Najlepiej sprzedające się</h3>${table([{ t: 'Produkt' }, { t: 'Ilość', r: 1 }, { t: 'Wartość', r: 1 }],
          s.top.map((p) => `<tr><td>${esc(p.emoji)} ${esc(p.name)}</td><td class="r">${esc(p.amount)}</td><td class="r"><b>${esc(p.revenue)}</b></td></tr>`), 'Brak sprzedaży')}</section>
        <section class="card"><h3>Dzień po dniu</h3>${table([{ t: 'Dzień' }, { t: 'Transakcje', r: 1 }, { t: 'Utarg', r: 1 }],
          s.days.map((d) => `<tr><td>${esc(d.day)}</td><td class="r">${d.count}</td><td class="r"><b>${esc(d.revenue)}</b></td></tr>`), 'Brak sprzedaży')}</section>
      </div>`;
  }

  // ------------------------------------------------------------------ PRACOWNICY
  function renderStaff() {
    if (!S.me) return;
    $('staffRows').innerHTML = S.staff.map((e) => `
      <tr><td><b>${esc(e.name)}</b>${S.me && e.id === S.me.id ? ' <span class="tag">to Ty</span>' : ''}</td><td>${esc(e.roleLabel)}</td>
      <td class="actions-cell"><button class="small mgr" data-employee="${esc(e.id)}">✏️ Edytuj / zmień PIN</button>
      <button class="small ghost mgr" data-delete-employee="${esc(e.id)}">🗑</button></td></tr>`).join('');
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
    modal(`<h2>${e ? '✏️ Edytuj pracownika' : '➕ Nowy pracownik'}</h2>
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
      .map((l) => `<tr><td class="muted" style="white-space:nowrap">${new Date(l.time).toLocaleString('pl-PL')}</td><td><b>${esc(l.who)}</b></td><td>${esc(l.action)}</td><td>${l.source === 'panel' ? '💻 panel' : '🖥️ kasa'}</td></tr>`)
      .join('') || '<tr><td colspan="4" class="empty">Brak wpisów</td></tr>';
  }
  $('logSearch').addEventListener('input', renderLog);

  // ------------------------------------------------------------------ okno modalne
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
  $('modal').addEventListener('mousedown', (e) => { if (e.target === $('modal')) closeModal(); });
  document.addEventListener('keydown', (e) => { if (e.key === 'Escape' && !$('modal').hidden) closeModal(); });

  $('soundBtn').onclick = () => {
    S.sound = !S.sound;
    $('soundBtn').textContent = S.sound ? '🔔 Dźwięk' : '🔕 Dźwięk';
    if (S.sound) beep();
  };

  connect();
})();
