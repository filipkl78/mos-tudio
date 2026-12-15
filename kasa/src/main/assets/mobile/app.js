// „Skanuj i kupuj”: strona na telefon klienta, podawana przez kasę (tablet) w sieci Wi-Fi sklepu.
(() => {
  'use strict';
  const $ = (id) => document.getElementById(id);
  const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const money = (g) => (g / 100).toFixed(2).replace('.', ',') + ' zł';
  const KEY = 'kasa-mobile-basket';

  let catalog = [];
  let byCode = new Map();
  let basket = load();

  function load() {
    try { return JSON.parse(localStorage.getItem(KEY)) || []; } catch (e) { return []; }
  }
  function save() { localStorage.setItem(KEY, JSON.stringify(basket)); }

  function toast(text, err = false) {
    const t = $('toast');
    t.textContent = text;
    t.className = err ? 'err' : '';
    t.hidden = false;
    clearTimeout(toast.timer);
    toast.timer = setTimeout(() => { t.hidden = true; }, 2600);
  }

  function beep() {
    try {
      const a = new (window.AudioContext || window.webkitAudioContext)();
      const o = a.createOscillator(); const g = a.createGain();
      o.frequency.value = 1400; o.connect(g); g.connect(a.destination);
      g.gain.setValueAtTime(0.15, a.currentTime); g.gain.exponentialRampToValueAtTime(0.001, a.currentTime + 0.15);
      o.start(); o.stop(a.currentTime + 0.15);
    } catch (e) { /* bez dźwięku */ }
    if (navigator.vibrate) navigator.vibrate(60);
  }

  // Kody UPC-A (12 cyfr) kasa trzyma jak EAN-13 z zerem na początku
  function find(code) {
    code = String(code).trim();
    return byCode.get(code) || (/^\d{12}$/.test(code) ? byCode.get('0' + code) : null) ||
      (/^0\d{12}$/.test(code) ? byCode.get(code.slice(1)) : null);
  }

  function add(p, qty = 1) {
    if (!p) return;
    if (p.weighed) { toast(`${p.name}: zważ przy kasie (zakładka „Bez kodu”)`, true); return; }
    const line = basket.find((l) => l.code === p.code);
    if (line) line.qty = Math.min(99, line.qty + qty); else basket.push({ code: p.code, qty });
    save(); render(); beep();
    toast(`Dodano: ${p.emoji} ${p.name}`);
  }

  function addCode(code) {
    const p = find(code);
    if (!p) { toast(`Nie znamy kodu ${code}`, true); return false; }
    add(p);
    return true;
  }

  function thumb(p) {
    return p.img ? `<img src="${esc(p.img)}" alt="" loading="lazy">` : `<span class="em">${esc(p.emoji)}</span>`;
  }

  function tags(p) {
    let t = '';
    (p.promos || []).forEach((x) => { t += `<span class="tag">${esc(x)}</span>`; });
    if (p.cardPrice) t += `<span class="tag">z kartą ${esc(p.cardPrice)}</span>`;
    if (p.age) t += '<span class="tag age">18+ — obsługa sprawdzi wiek</span>';
    return t;
  }

  function render() {
    basket = basket.filter((l) => byCode.has(l.code) || !catalog.length);
    const lines = basket.map((l) => ({ l, p: byCode.get(l.code) })).filter((x) => x.p);
    const count = lines.reduce((s, x) => s + x.l.qty, 0);
    const total = lines.reduce((s, x) => s + (x.p.price + x.p.deposit) * x.l.qty, 0);
    $('count').textContent = count;
    $('total').textContent = money(total);
    $('checkout').disabled = count === 0; $('listBtn').disabled = count === 0;
    $('lines').innerHTML = lines.length === 0
      ? '<p class="empty">Koszyk jest pusty. Zeskanuj pierwszy produkt.</p>'
      : lines.map(({ l, p }) => `
        <div class="item">
          ${thumb(p)}
          <div class="name">${esc(p.name)}<small>${esc(p.priceText)}${p.deposit ? ' + kaucja ' + money(p.deposit) : ''}</small>${tags(p)}</div>
          <div class="qty">
            <button data-minus="${esc(p.code)}" aria-label="mniej">−</button><span>${l.qty}</span><button data-plus="${esc(p.code)}" aria-label="więcej">+</button>
          </div>
        </div>`).join('');
  }

  $('lines').addEventListener('click', (e) => {
    const minus = e.target.dataset.minus; const plus = e.target.dataset.plus;
    const code = minus || plus;
    if (!code) return;
    const line = basket.find((l) => l.code === code);
    if (!line) return;
    line.qty += plus ? 1 : -1;
    if (line.qty > 99) line.qty = 99;
    basket = basket.filter((l) => l.qty > 0);
    save(); render();
  });

  // ---- Zdjęcie kodu: telefon zmniejsza zdjęcie, kasa je odczytuje (ML Kit / ZXing)
  async function shrink(file) {
    const max = 1600;
    let source;
    try { source = await createImageBitmap(file); } catch (e) {
      source = await new Promise((resolve, reject) => { const i = new Image(); i.onload = () => resolve(i); i.onerror = reject; i.src = URL.createObjectURL(file); });
    }
    const scale = Math.min(1, max / Math.max(source.width, source.height));
    const c = document.createElement('canvas');
    c.width = Math.round(source.width * scale); c.height = Math.round(source.height * scale);
    c.getContext('2d').drawImage(source, 0, 0, c.width, c.height);
    return new Promise((resolve) => c.toBlob(resolve, 'image/jpeg', 0.88));
  }

  $('photo').addEventListener('change', async (e) => {
    const file = e.target.files && e.target.files[0];
    e.target.value = '';
    if (!file) return;
    toast('Odczytuję kod…');
    try {
      const blob = await shrink(file);
      const r = await fetch('/api/zdjecie', { method: 'POST', headers: { 'Content-Type': 'image/jpeg' }, body: blob });
      const j = await r.json();
      if (!j.ok) { toast(j.message || 'Nie udało się odczytać kodu', true); return; }
      if (j.product) add(j.product.code && byCode.get(j.product.code) || j.product);
      else toast(`Odczytano ${j.code}, ale takiego produktu nie ma w sklepie`, true);
    } catch (err) {
      toast('Brak połączenia z kasą — czy telefon jest w Wi-Fi sklepu?', true);
    }
  });

  // ---- Skanowanie na żywo (tylko gdy przeglądarka pozwala: HTTPS i BarcodeDetector)
  let stream = null;
  if (window.isSecureContext && 'BarcodeDetector' in window && navigator.mediaDevices) {
    $('liveBtn').hidden = false;
    $('liveBtn').addEventListener('click', async () => {
      try {
        const detector = new window.BarcodeDetector({ formats: ['ean_13', 'ean_8', 'upc_a', 'upc_e', 'code_128'] });
        stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: 'environment' } });
        const v = $('video'); v.srcObject = stream; await v.play();
        $('live').hidden = false;
        let last = ''; let lastAt = 0;
        const loop = async () => {
          if (!stream) return;
          try {
            const found = await detector.detect(v);
            const code = found[0] && found[0].rawValue;
            if (code && (code !== last || Date.now() - lastAt > 2500)) { last = code; lastAt = Date.now(); addCode(code); }
          } catch (e) { /* następna klatka */ }
          setTimeout(loop, 250);
        };
        loop();
      } catch (e) { toast('Nie udało się włączyć kamery', true); }
    });
    $('liveStop').addEventListener('click', () => {
      if (stream) stream.getTracks().forEach((t) => t.stop());
      stream = null; $('live').hidden = true;
    });
  }

  // ---- Wpisywanie kodu i wyszukiwarka
  $('typeBtn').addEventListener('click', () => { $('typePanel').hidden = !$('typePanel').hidden; $('searchPanel').hidden = true; if (!$('typePanel').hidden) $('codeInput').focus(); });
  $('searchBtn').addEventListener('click', () => { $('searchPanel').hidden = !$('searchPanel').hidden; $('typePanel').hidden = true; if (!$('searchPanel').hidden) { $('searchInput').focus(); search(); } });
  $('typeForm').addEventListener('submit', (e) => {
    e.preventDefault();
    const code = $('codeInput').value.replace(/\s/g, '');
    if (code && addCode(code)) $('codeInput').value = '';
  });
  function search() {
    const q = $('searchInput').value.trim().toLowerCase();
    const list = catalog.filter((p) => !q || p.name.toLowerCase().includes(q) || (p.category || '').toLowerCase().includes(q)).slice(0, 60);
    $('results').innerHTML = list.map((p) => `
      <div class="item">
        ${thumb(p)}
        <div class="name">${esc(p.name)}<small>${esc(p.priceText)}${p.weighed ? ' · zważ przy kasie' : ''}</small>${tags(p)}</div>
        <button class="btn" data-add="${esc(p.code)}" ${p.weighed ? 'disabled' : ''}>+</button>
      </div>`).join('') || '<p class="empty">Nic nie znaleziono.</p>';
  }
  $('searchInput').addEventListener('input', search);
  $('results').addEventListener('click', (e) => { const c = e.target.dataset.add; if (c) add(byCode.get(c)); });

  // ---- Kod koszyka do zeskanowania na kasie (EAN-13 jak na bonach)
  const EAN = {
    L: ['0001101', '0011001', '0010011', '0111101', '0100011', '0110001', '0101111', '0111011', '0110111', '0001011'],
    G: ['0100111', '0110011', '0011011', '0100001', '0011101', '0111001', '0000101', '0010001', '0001001', '0010111'],
    R: ['1110010', '1100110', '1101100', '1000010', '1011100', '1001110', '1010000', '1000100', '1001000', '1110100'],
    P: ['LLLLLL', 'LLGLGG', 'LLGGLG', 'LLGGGL', 'LGLLGG', 'LGGLLG', 'LGGGLL', 'LGLGLG', 'LGLGGL', 'LGGLGL'],
  };
  function barcodeSvg(code) {
    const parity = EAN.P[+code[0]];
    let bits = '101';
    for (let i = 1; i <= 6; i++) bits += EAN[parity[i - 1]][+code[i]];
    bits += '01010';
    for (let i = 7; i <= 12; i++) bits += EAN.R[+code[i]];
    bits += '101';
    const q = 10, h = 60, w = bits.length + 2 * q;
    let rects = '';
    for (let i = 0; i < bits.length;) {
      if (bits[i] === '1') { let j = i; while (bits[j] === '1') j++; rects += `<rect x="${i + q}" y="0" width="${j - i}" height="${h}"/>`; i = j; } else i++;
    }
    return `<svg viewBox="0 0 ${w} ${h}" preserveAspectRatio="none" shape-rendering="crispEdges"><rect width="${w}" height="${h}" fill="#fff"/><g fill="#000">${rects}</g></svg>`;
  }

  $('checkout').addEventListener('click', async () => {
    $('checkout').disabled = true;
    try {
      const r = await fetch('/api/koszyk', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ lines: basket }) });
      const j = await r.json();
      if (!j.ok) { toast(j.message || 'Nie udało się zapisać koszyka', true); return; }
      $('payTitle').textContent = 'Pokaż ten kod przy kasie';
      $('barcode').innerHTML = barcodeSvg(j.code);
      $('payCode').textContent = j.code;
      $('paySummary').textContent = `${j.items} szt. · ok. ${j.total} przed promocjami`;
      $('shop').hidden = true; $('pay').hidden = false;
      window.scrollTo(0, 0);
    } catch (e) {
      toast('Brak połączenia z kasą — czy telefon jest w Wi-Fi sklepu?', true);
    } finally {
      $('checkout').disabled = basket.length === 0;
    }
  });
  $('listBtn').addEventListener('click', async () => {
    try {
      const r = await fetch('/api/lista', { method: 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ lines: basket.map((l) => ({ code: l.code, q: l.qty })) }) });
      const j = await r.json();
      if (!j.ok) { toast(j.message || 'Nie udało się zapisać listy', true); return; }
      $('payTitle').textContent = 'Twoja lista zakupów';
      $('barcode').innerHTML = barcodeSvg(j.code);
      $('payCode').textContent = j.code;
      $('paySummary').textContent = `${j.items} pozycji · zeskanuj ten kod na kasie, a kasa pokaże, czego jeszcze brakuje`;
      $('shop').hidden = true; $('pay').hidden = false;
      window.scrollTo(0, 0);
    } catch (e) { toast('Brak połączenia z kasą — czy telefon jest w Wi-Fi sklepu?', true); }
  });
  $('paid').addEventListener('click', () => { basket = []; save(); render(); $('pay').hidden = true; $('shop').hidden = false; });
  $('back').addEventListener('click', () => { $('pay').hidden = true; $('shop').hidden = false; });

  // ---- Start: katalog sklepu
  fetch('/api/katalog').then((r) => r.json()).then((j) => {
    if (!j.ok) { toast(j.message || 'Sklep jest niedostępny', true); return; }
    catalog = j.products || [];
    byCode = new Map(catalog.map((p) => [p.code, p]));
    $('store').textContent = j.store; $('logo').textContent = (j.store || 'S').split(' ').filter(Boolean).slice(0, 2).map((w) => w[0].toUpperCase()).join('');
    document.title = `Skanuj i kupuj · ${j.store}`;
    if (j.color) { document.documentElement.style.setProperty('--brand', j.color); document.querySelector('meta[name=theme-color]').content = j.color; }
    render();
  }).catch(() => toast('Brak połączenia z kasą — czy telefon jest w Wi-Fi sklepu?', true));
  render();
})();
