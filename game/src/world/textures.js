// Proceduralne tekstury generowane w canvas – bez zewnętrznych plików
import * as THREE from 'three';
import { mulberry32 } from '../util.js';

let maxAniso = 4;
export function setAniso(a) { maxAniso = a; }

function canvas(w, h) { const c = document.createElement('canvas'); c.width = w; c.height = h; return [c, c.getContext('2d')]; }
function tex(c, rep = true, srgb = true) {
  const t = new THREE.CanvasTexture(c);
  if (rep) { t.wrapS = t.wrapT = THREE.RepeatWrapping; }
  t.anisotropy = maxAniso; if (srgb) t.colorSpace = THREE.SRGBColorSpace;
  t.generateMipmaps = true; t.minFilter = THREE.LinearMipmapLinearFilter; t.needsUpdate = true;
  return t;
}
function noise(ctx, w, h, base, amp, seed = 1, alpha = 1) {
  const r = mulberry32(seed); const img = ctx.getImageData(0, 0, w, h); const d = img.data;
  for (let i = 0; i < d.length; i += 4) { const n = (r() - 0.5) * amp; d[i] = Math.max(0, Math.min(255, base[0] + n)); d[i + 1] = Math.max(0, Math.min(255, base[1] + n)); d[i + 2] = Math.max(0, Math.min(255, base[2] + n)); d[i + 3] = 255 * alpha; }
  ctx.putImageData(img, 0, 0);
}
function speckle(ctx, w, h, n, colors, size, seed) {
  const r = mulberry32(seed);
  for (let i = 0; i < n; i++) { ctx.fillStyle = colors[Math.floor(r() * colors.length)]; const s = size * (0.5 + r()); ctx.globalAlpha = 0.3 + r() * 0.5; ctx.fillRect(r() * w, r() * h, s, s); }
  ctx.globalAlpha = 1;
}

const cache = {};
export function getTex(name) { if (!cache[name]) cache[name] = GEN[name](); return cache[name]; }

const GEN = {
  asphalt() {
    const [c, x] = canvas(512, 512); noise(x, 512, 512, [62, 63, 66], 26, 3);
    speckle(x, 512, 512, 2500, ['#2a2a2c', '#8a8a88', '#55565a'], 2, 5);
    // łaty i pęknięcia
    const r = mulberry32(9);
    for (let i = 0; i < 6; i++) { x.fillStyle = `rgba(30,30,32,${0.15 + r() * 0.15})`; x.beginPath(); x.ellipse(r() * 512, r() * 512, 30 + r() * 60, 20 + r() * 40, r() * 3, 0, 7); x.fill(); }
    x.strokeStyle = 'rgba(25,25,25,0.35)'; x.lineWidth = 1.2;
    for (let i = 0; i < 10; i++) { x.beginPath(); let px = r() * 512, py = r() * 512; x.moveTo(px, py); for (let k = 0; k < 6; k++) { px += (r() - 0.5) * 40; py += (r() - 0.5) * 40; x.lineTo(px, py); } x.stroke(); }
    return tex(c);
  },
  paving() { // kostka brukowa
    const [c, x] = canvas(256, 256); x.fillStyle = '#8b8a86'; x.fillRect(0, 0, 256, 256); const r = mulberry32(11);
    for (let row = 0; row < 16; row++) for (let col = 0; col < 8; col++) {
      const off = row % 2 ? 16 : 0; const g = 135 + (r() - 0.5) * 30; x.fillStyle = `rgb(${g},${g - 2},${g - 6})`;
      x.fillRect(col * 32 + off - 32 + 1, row * 16 + 1, 30, 14); x.fillRect(col * 32 + off + 1 + 224, row * 16 + 1, 30, 14);
    }
    for (let row = 0; row < 16; row++) for (let col = 0; col < 9; col++) { const off = row % 2 ? 16 : 0; const g = 135 + (r() - 0.5) * 30; x.fillStyle = `rgb(${g},${g - 2},${g - 6})`; x.fillRect(col * 32 + off - 32 + 1, row * 16 + 1, 30, 14); }
    speckle(x, 256, 256, 600, ['#666', '#999', '#777'], 1.5, 12);
    return tex(c);
  },
  cobble() { // bruk na rynku
    const [c, x] = canvas(256, 256); x.fillStyle = '#5a5550'; x.fillRect(0, 0, 256, 256); const r = mulberry32(21);
    for (let i = 0; i < 520; i++) { const g = 100 + r() * 60; x.fillStyle = `rgb(${g + 8},${g},${g - 8})`; x.beginPath(); x.ellipse(r() * 256, r() * 256, 6 + r() * 4, 5 + r() * 3, r() * 3, 0, 7); x.fill(); }
    return tex(c);
  },
  dirt() { const [c, x] = canvas(256, 256); noise(x, 256, 256, [112, 94, 70], 40, 31); speckle(x, 256, 256, 700, ['#5e4c36', '#8c7a5c', '#6b6350'], 3, 32); return tex(c); },
  grass() {
    const [c, x] = canvas(512, 512); noise(x, 512, 512, [78, 108, 48], 30, 41);
    const r = mulberry32(42);
    for (let i = 0; i < 40; i++) { x.fillStyle = `rgba(${60 + r() * 50},${90 + r() * 40},${30 + r() * 20},0.25)`; x.beginPath(); x.ellipse(r() * 512, r() * 512, 20 + r() * 70, 20 + r() * 70, 0, 0, 7); x.fill(); }
    speckle(x, 512, 512, 4000, ['#4d6b2a', '#6f8f3a', '#3d5a24', '#8a9a48'], 2, 43);
    return tex(c);
  },
  field() { // jasne bruzdy – barwione kolorem wierzchołków (pszenica, zboże, zaorane, rzepak)
    const [c, x] = canvas(256, 256); const r = mulberry32(51); noise(x, 256, 256, [215, 215, 215], 26, 52);
    for (let i = 0; i < 256; i += 8) { const v = 150 + (r() - 0.5) * 30; x.fillStyle = `rgba(${v},${v},${v},0.55)`; x.fillRect(0, i, 256, 3); }
    for (let i = 0; i < 2500; i++) { const v = 170 + (r() - 0.5) * 120; x.fillStyle = `rgba(${v},${v},${v},0.35)`; x.fillRect(r() * 256, r() * 256, 2, 2); }
    return tex(c);
  },
  forestFloor() { const [c, x] = canvas(256, 256); noise(x, 256, 256, [58, 66, 38], 30, 61); speckle(x, 256, 256, 900, ['#4a3b25', '#2f3d1d', '#6b5a33'], 3, 62); return tex(c); },
  water() { const [c, x] = canvas(256, 256); noise(x, 256, 256, [52, 78, 88], 14, 71); return tex(c); },
  railbed() { const [c, x] = canvas(128, 256); noise(x, 128, 256, [96, 88, 80], 50, 81); x.fillStyle = '#4a3828'; for (let i = 0; i < 256; i += 21) x.fillRect(4, i, 120, 8); x.fillStyle = '#8a8a90'; x.fillRect(30, 0, 6, 256); x.fillRect(92, 0, 6, 256); return tex(c); },
  // Elewacje: 4x4 przęsła okien na teksturę (powtarzane co 12 m / 4 piętra)
  facade_house() { return facade({ bg: '#e8e2d6', win: [0.3, 0.25, 0.62, 0.55], frame: '#f8f8f6', sill: true, shutters: false, seed: 101 }); },
  facade_block() { return facade({ bg: '#e4e4e0', win: [0.18, 0.22, 0.8, 0.52], frame: '#ffffff', balcony: true, panel: true, seed: 102 }); },
  facade_old() { return facade({ bg: '#e0d2b8', win: [0.32, 0.18, 0.62, 0.62], frame: '#f2efe8', sill: true, cornice: true, arch: true, seed: 103 }); },
  facade_ind() { return facade({ bg: '#c8c8c4', win: [0.1, 0.12, 0.9, 0.3], frame: '#9aa0a4', ribs: true, sparse: true, seed: 104 }); },
  facade_shop() { return facade({ bg: '#e4e2dc', win: [0.06, 0.12, 0.94, 0.86], frame: '#d8dce0', glass: true, shopGlass: true, seed: 105 }); },
  facade_brick() { return facade({ bg: '#9a4a36', win: [0.36, 0.12, 0.64, 0.7], frame: '#d8d0c4', brick: true, arch: true, seed: 106 }); },
  facade_garage() { return facade({ bg: '#b8b4ac', win: [0.15, 0.0, 0.85, 0.72], frame: '#7a7e80', gate: true, seed: 107 }); },
  roof_tiles() {
    const [c, x] = canvas(256, 256); x.fillStyle = '#ffffff'; x.fillRect(0, 0, 256, 256); const r = mulberry32(111);
    for (let row = 0; row < 16; row++) for (let col = 0; col < 16; col++) { const g = 200 + r() * 55; x.fillStyle = `rgb(${g},${g},${g})`; const off = row % 2 ? 8 : 0; x.beginPath(); x.roundRect(col * 16 + off - 8, row * 16, 15, 15, [0, 0, 7, 7]); x.fill(); x.fillStyle = 'rgba(0,0,0,0.25)'; x.fillRect(col * 16 + off - 8, row * 16 + 13, 15, 2); }
    return tex(c);
  },
  roof_flat() { const [c, x] = canvas(256, 256); noise(x, 256, 256, [200, 200, 200], 40, 121); x.strokeStyle = 'rgba(0,0,0,0.12)'; for (let i = 0; i < 256; i += 32) { x.beginPath(); x.moveTo(0, i); x.lineTo(256, i); x.stroke(); } return tex(c); },
  roof_metal() { const [c, x] = canvas(128, 128); x.fillStyle = '#fff'; x.fillRect(0, 0, 128, 128); for (let i = 0; i < 128; i += 8) { x.fillStyle = 'rgba(0,0,0,0.18)'; x.fillRect(i, 0, 3, 128); x.fillStyle = 'rgba(255,255,255,0.6)'; x.fillRect(i + 4, 0, 1, 128); } return tex(c); },
  lightPool() { // plama światła pod latarnią
    const [c, x] = canvas(128, 128); const g = x.createRadialGradient(64, 64, 0, 64, 64, 64); g.addColorStop(0, 'rgba(255,220,160,0.9)'); g.addColorStop(0.4, 'rgba(255,200,130,0.35)'); g.addColorStop(1, 'rgba(255,180,100,0)'); x.fillStyle = g; x.fillRect(0, 0, 128, 128); return tex(c, false);
  },
  glow() { const [c, x] = canvas(64, 64); const g = x.createRadialGradient(32, 32, 0, 32, 32, 32); g.addColorStop(0, 'rgba(255,255,255,1)'); g.addColorStop(0.25, 'rgba(255,255,255,0.6)'); g.addColorStop(1, 'rgba(255,255,255,0)'); x.fillStyle = g; x.fillRect(0, 0, 64, 64); return tex(c, false); },
  smoke() { const [c, x] = canvas(64, 64); const r = mulberry32(131); for (let i = 0; i < 18; i++) { const g = x.createRadialGradient(32 + (r() - 0.5) * 20, 32 + (r() - 0.5) * 20, 0, 32, 32, 22); g.addColorStop(0, 'rgba(255,255,255,0.35)'); g.addColorStop(1, 'rgba(255,255,255,0)'); x.fillStyle = g; x.fillRect(0, 0, 64, 64); } return tex(c, false); },
  marker() { const [c, x] = canvas(64, 128); const g = x.createLinearGradient(0, 0, 0, 128); g.addColorStop(0, 'rgba(255,255,255,0)'); g.addColorStop(1, 'rgba(255,255,255,0.85)'); x.fillStyle = g; x.fillRect(0, 0, 64, 128); return tex(c, false); },
};

function facade(o) {
  const S = 512, B = S / 4; const [c, x] = canvas(S, S); const [ce, xe] = canvas(S, S); const r = mulberry32(o.seed);
  x.fillStyle = o.bg; x.fillRect(0, 0, S, S); xe.fillStyle = '#000'; xe.fillRect(0, 0, S, S);
  // tekstura tynku
  const img = x.getImageData(0, 0, S, S); const d = img.data; for (let i = 0; i < d.length; i += 4) { const n = (r() - 0.5) * 14; d[i] += n; d[i + 1] += n; d[i + 2] += n; } x.putImageData(img, 0, 0);
  if (o.brick) { for (let yy = 0; yy < S; yy += 8) for (let xx = 0; xx < S; xx += 22) { const off = (yy / 8) % 2 ? 11 : 0; const v = (r() - 0.5) * 40; x.fillStyle = `rgb(${150 + v},${70 + v * 0.5},${52 + v * 0.4})`; x.fillRect(xx + off, yy, 20, 6); } }
  if (o.panel) { x.strokeStyle = 'rgba(0,0,0,0.12)'; x.lineWidth = 2; for (let i = 0; i <= 4; i++) { x.beginPath(); x.moveTo(0, i * B); x.lineTo(S, i * B); x.stroke(); x.beginPath(); x.moveTo(i * B, 0); x.lineTo(i * B, S); x.stroke(); } }
  if (o.ribs) { for (let xx = 0; xx < S; xx += 12) { x.fillStyle = 'rgba(0,0,0,0.08)'; x.fillRect(xx, 0, 5, S); } }
  for (let fy = 0; fy < 4; fy++) for (let fx = 0; fx < 4; fx++) {
    const X = fx * B, Y = (3 - fy) * B; // fy=0 to parter (dół tekstury)
    if (o.sparse && (fx + fy) % 2) continue;
    const [u0, v0, u1, v1] = o.win; const wx = X + u0 * B, wy = Y + B - v1 * B, ww = (u1 - u0) * B, wh = (v1 - v0) * B;
    if (o.gate) { x.fillStyle = '#8a8e90'; x.fillRect(wx, wy, ww, wh); x.fillStyle = 'rgba(0,0,0,0.15)'; for (let k = 0; k < wh; k += 7) x.fillRect(wx, wy + k, ww, 2); continue; }
    if (o.cornice && fx === 0) { x.fillStyle = 'rgba(255,255,255,0.35)'; x.fillRect(0, Y + 2, S, 6); }
    // rama
    x.fillStyle = o.frame; x.fillRect(wx - 3, wy - 3, ww + 6, wh + 6);
    if (o.arch) { x.beginPath(); x.arc(wx + ww / 2, wy, ww / 2 + 3, Math.PI, 0); x.fill(); }
    // szyba z odbiciem nieba
    const gr = x.createLinearGradient(wx, wy, wx + ww, wy + wh); const tint = o.glass ? [60, 80, 96] : [70, 88, 104];
    if (o.shopGlass) { tint[0] = 120; tint[1] = 150; tint[2] = 170; }
    gr.addColorStop(0, `rgb(${tint[0] + 60},${tint[1] + 60},${tint[2] + 60})`); gr.addColorStop(0.5, `rgb(${tint[0]},${tint[1]},${tint[2]})`); gr.addColorStop(1, `rgb(${tint[0] - 30},${tint[1] - 30},${tint[2] - 30})`);
    x.fillStyle = gr; x.fillRect(wx, wy, ww, wh);
    if (o.arch) { x.beginPath(); x.arc(wx + ww / 2, wy, ww / 2, Math.PI, 0); x.fill(); }
    // firanki
    if (!o.glass && r() < 0.7) { x.fillStyle = 'rgba(240,240,235,0.55)'; x.fillRect(wx + 2, wy + 2, ww - 4, wh * (0.3 + r() * 0.4)); }
    if (o.shopGlass) { for (let k = 0; k < 3; k++) { x.fillStyle = `rgba(${150 + r() * 80},${120 + r() * 60},${80 + r() * 60},0.55)`; x.fillRect(wx + 6, wy + wh * (0.25 + k * 0.25), ww - 12, wh * 0.12); } x.fillStyle = 'rgba(255,255,255,0.25)'; x.beginPath(); x.moveTo(wx + ww * 0.1, wy); x.lineTo(wx + ww * 0.3, wy); x.lineTo(wx + ww * 0.05, wy + wh); x.lineTo(wx, wy + wh * 0.8); x.fill(); }
    // szprosy
    x.fillStyle = o.frame; x.fillRect(wx + ww / 2 - 2, wy, 4, wh); if (!o.glass) x.fillRect(wx, wy + wh * 0.3, ww, 3);
    if (o.sill) { x.fillStyle = 'rgba(80,80,80,0.6)'; x.fillRect(wx - 6, wy + wh + 3, ww + 12, 5); }
    if (o.balcony && fx % 2 === 0 && fy > 0) { x.fillStyle = 'rgba(150,150,145,0.95)'; x.fillRect(X + 4, Y + B - 34, B - 8, 30); x.fillStyle = 'rgba(0,0,0,0.25)'; x.fillRect(X + 4, Y + B - 34, B - 8, 3); for (let k = 8; k < B - 8; k += 10) x.fillRect(X + k, Y + B - 31, 2, 27); }
    // nocne oświetlenie okien
    const lit = r() < (o.glass ? 0.85 : 0.42);
    if (lit) { const w = 0.6 + r() * 0.4; const cc = r() < 0.75 ? [255, 214, 150] : [190, 210, 255]; xe.fillStyle = `rgb(${cc[0] * w},${cc[1] * w},${cc[2] * w})`; xe.fillRect(wx, wy, ww, wh); if (o.arch) { xe.beginPath(); xe.arc(wx + ww / 2, wy, ww / 2, Math.PI, 0); xe.fill(); } }
  }
  // brud u podstawy
  const g = x.createLinearGradient(0, S - 40, 0, S); g.addColorStop(0, 'rgba(60,50,40,0)'); g.addColorStop(1, 'rgba(60,50,40,0.25)');
  for (let fy = 0; fy < 4; fy++) { x.fillStyle = g; }
  const t = tex(c); const te = tex(ce); return { map: t, emissive: te };
}

// Tekstura z napisem (szyldy, tablice)
export function textTexture(text, opt = {}) {
  const w = opt.w || 512, h = opt.h || 128; const [c, x] = canvas(w, h);
  x.fillStyle = opt.bg || '#ffffff'; x.fillRect(0, 0, w, h);
  if (opt.border) { x.strokeStyle = opt.border; x.lineWidth = h * 0.08; x.strokeRect(0, 0, w, h); }
  x.fillStyle = opt.fg || '#000'; x.font = `${opt.weight || 'bold'} ${opt.size || Math.floor(h * 0.6)}px ${opt.font || 'Arial, sans-serif'}`; x.textAlign = 'center'; x.textBaseline = 'middle';
  let fs = opt.size || Math.floor(h * 0.6); while (x.measureText(text).width > w * 0.92 && fs > 10) { fs -= 2; x.font = `${opt.weight || 'bold'} ${fs}px ${opt.font || 'Arial, sans-serif'}`; }
  x.fillText(text, w / 2, h / 2 + (opt.dy || 0));
  if (opt.sub) { x.font = `${Math.floor(h * 0.2)}px Arial`; x.fillText(opt.sub, w / 2, h * 0.85); }
  const t = tex(c, false); return t;
}
