// Roblox GUI layout + rendering for trees exported by export_ui.luau.
//   ui.html?file=out/ui_pc_hud.json
import * as THREE from 'three';

const params = new URLSearchParams(location.search);
const arr = (x) => (Array.isArray(x) ? x : []);
const css = (n, a = 1) => `rgba(${(n >> 16) & 255},${(n >> 8) & 255},${n & 255},${a})`;
const comp = (node, cls) => arr(node.k).find((k) => k.c === cls);
const GUIOBJ = new Set(['Frame', 'TextLabel', 'TextButton', 'TextBox', 'ImageLabel', 'ImageButton', 'ScrollingFrame', 'ViewportFrame', 'CanvasGroup', 'VideoFrame']);
const isGui = (n) => GUIOBJ.has(n.c);

const FONTS = {
  FredokaOne: ['"Fredoka One"', 400], GothamBold: ['Montserrat', 700], GothamBlack: ['Montserrat', 800],
  GothamMedium: ['Montserrat', 500], Gotham: ['Montserrat', 500], GothamSemibold: ['Montserrat', 700],
  SourceSans: ['"DejaVu Sans"', 400], SourceSansBold: ['"DejaVu Sans"', 700], Legacy: ['"DejaVu Sans"', 400],
  Arial: ['"DejaVu Sans"', 400], ArialBold: ['"DejaVu Sans"', 700], Cartoon: ['"Fredoka One"', 400],
};
const fontOf = (n) => {
  const f = FONTS[n.f] || FONTS.SourceSans;
  return { family: `${f[0]}, "Noto Color Emoji", "DejaVu Sans", sans-serif`, weight: f[1] };
};

// ---------------------------------------------------------------------------------------
// Text measuring / TextScaled
// ---------------------------------------------------------------------------------------
const measure = document.getElementById('measure');
function escapeHtml(s) {
  return String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
}
// emoji -> Google emoji PNGs (Chromium cannot draw the OpenType-SVG emoji font headless)
let EMOJI = new Set();
const EMOJI_RE = /(\p{Regional_Indicator}{2})|([#*0-9]\uFE0F?\u20E3)|(\p{Extended_Pictographic}(?:\uFE0F|\p{Emoji_Modifier})?(?:\u200D\p{Extended_Pictographic}(?:\uFE0F|\p{Emoji_Modifier})?)*)/gu;
function emojiFile(seq) {
  const cps = [...seq].map((c) => c.codePointAt(0).toString(16).padStart(4, '0'));
  const full = cps.join('-');
  if (EMOJI.has(full)) return full;
  const noVs = cps.filter((c) => c !== 'fe0f').join('-');
  if (EMOJI.has(noVs)) return noVs;
  if (EMOJI.has(noVs + '-fe0f')) return noVs + '-fe0f';
  return null;
}
function emojify(html) {
  return html.replace(EMOJI_RE, (m) => {
    const f = emojiFile(m);
    return f ? `<img class="emo" src="/node_modules/emoji-datasource-google/img/google/64/${f}.png">` : m;
  });
}
function richToHtml(s) {
  // minimal RichText: b, i, u, s, br, font color/size, stroke (ignored)
  let out = escapeHtml(s);
  out = out.replace(/&lt;br\s*\/?&gt;/gi, '<br>')
    .replace(/&lt;(\/?)(b|i|u|s)&gt;/gi, '<$1$2>')
    .replace(/&lt;font([^&]*)&gt;/gi, (m, attrs) => {
      let style = '';
      const col = /color="([^"]+)"/.exec(attrs);
      if (col) {
        let c = col[1];
        const rgbm = /rgb\((\d+),\s*(\d+),\s*(\d+)\)/.exec(c);
        if (rgbm) c = `rgb(${rgbm[1]},${rgbm[2]},${rgbm[3]})`;
        style += `color:${c};`;
      }
      const size = /size="(\d+)"/.exec(attrs);
      if (size) style += `font-size:${size[1]}px;`;
      return `<span style="${style}">`;
    })
    .replace(/&lt;\/font&gt;/gi, '</span>')
    .replace(/&lt;\/?stroke[^&]*&gt;/gi, '')
    .replace(/&lt;\/?(uppercase|uc|smallcaps|sc|mark[^&]*)&gt;/gi, '');
  return out;
}
function fits(html, font, size, w, h, wrap) {
  measure.style.font = `${font.weight} ${size}px ${font.family}`;
  measure.style.lineHeight = '1.12';
  measure.style.width = wrap ? w + 'px' : 'auto';
  measure.style.whiteSpace = wrap ? 'normal' : 'nowrap';
  measure.style.overflowWrap = 'normal';
  measure.innerHTML = html;
  return measure.scrollWidth <= w + 0.5 && measure.scrollHeight <= h + 0.5;
}
function scaledSize(html, font, w, h, min, max) {
  let lo = Math.max(1, min), hi = Math.max(lo, Math.min(max, 100, Math.floor(h)));
  if (!fits(html, font, lo, w, h, true)) return lo;
  while (hi - lo > 0.5) {
    const mid = (lo + hi) / 2;
    if (fits(html, font, mid, w, h, true)) lo = mid; else hi = mid;
  }
  return Math.floor(lo);
}

// ---------------------------------------------------------------------------------------
// Layout
// ---------------------------------------------------------------------------------------
function sortChildren(node, list) {
  const so = list && list.so;
  const kids = arr(node.k).filter(isGui).map((k, i) => ({ k, i }));
  if (so === 'Name') kids.sort((a, b) => (a.k.n < b.k.n ? -1 : a.k.n > b.k.n ? 1 : a.i - b.i));
  else kids.sort((a, b) => (a.k.lo - b.k.lo) || (a.i - b.i));
  return kids.map((x) => x.k);
}

function applyConstraints(node, w, h) {
  const ar = comp(node, 'UIAspectRatioConstraint');
  if (ar && ar.ar > 0) {
    if (ar.at === 'ScaleWithParentSize') {
      if (ar.da === 'Height') w = h * ar.ar; else h = w / ar.ar;
    } else if (w / h > ar.ar) w = h * ar.ar; else h = w / ar.ar;
  }
  const sc = comp(node, 'UISizeConstraint');
  if (sc) {
    w = Math.min(Math.max(w, sc.min[0]), sc.max[0]);
    h = Math.min(Math.max(h, sc.min[1]), sc.max[1]);
  }
  return [w, h];
}

// returns {x, y, w, h} relative to the parent's content origin, plus nested children
function layout(node, pw, ph, placed) {
  let w, h;
  if (placed) { w = placed.w; h = placed.h; } else {
    w = pw * node.sz[0] + node.sz[1];
    h = ph * node.sz[2] + node.sz[3];
    [w, h] = applyConstraints(node, w, h);
  }
  let x, y;
  if (placed) { x = placed.x; y = placed.y; } else {
    x = pw * node.pos[0] + node.pos[1] - node.ap[0] * w;
    y = ph * node.pos[2] + node.pos[3] - node.ap[1] * h;
  }
  node.L = { x, y, w, h };
  layoutChildren(node);
  // automatic size grows the box to its content
  if (node.as && node.as !== 'None' && node.content) {
    const c = node.content;
    if (node.as === 'X' || node.as === 'XY') node.L.w = Math.max(node.L.w, c.maxX + c.padR);
    if (node.as === 'Y' || node.as === 'XY') node.L.h = Math.max(node.L.h, c.maxY + c.padB);
    if (!placed) {
      node.L.x = pw * node.pos[0] + node.pos[1] - node.ap[0] * node.L.w;
      node.L.y = ph * node.pos[2] + node.pos[3] - node.ap[1] * node.L.h;
    }
  }
  return node.L;
}

function layoutChildren(node) {
  const L = node.L;
  const pad = comp(node, 'UIPadding');
  let pl = 0, pt = 0, pr = 0, pb = 0;
  if (pad) {
    pt = pad.p[0][0] * L.h + pad.p[0][1]; pr = pad.p[1][0] * L.w + pad.p[1][1];
    pb = pad.p[2][0] * L.h + pad.p[2][1]; pl = pad.p[3][0] * L.w + pad.p[3][1];
  }
  // content rect (scrolling frames lay out inside their canvas)
  let cw = L.w - pl - pr, ch = L.h - pt - pb;
  if (node.c === 'ScrollingFrame') {
    const cs = node.cs || [0, 0, 0, 0];
    cw = Math.max(L.w * cs[0] + cs[1], L.w) - pl - pr;
    ch = Math.max(L.h * cs[2] + cs[3], L.h) - pt - pb;
  }
  const list = comp(node, 'UIListLayout');
  const grid = comp(node, 'UIGridLayout');
  const kids = sortChildren(node, list || grid);
  let maxX = 0, maxY = 0;
  if (grid) {
    const cellW = cw * grid.cell[0] + grid.cell[1], cellH = ch * grid.cell[2] + grid.cell[3];
    const gx = cw * grid.cpad[0] + grid.cpad[1], gy = ch * grid.cpad[2] + grid.cpad[3];
    const horiz = grid.fd !== 'Vertical';
    let per = horiz ? Math.max(1, Math.floor((cw + gx) / (cellW + gx))) : Math.max(1, Math.floor((ch + gy) / (cellH + gy)));
    if (grid.max > 0) per = Math.min(per, grid.max);
    const rows = Math.ceil(kids.length / per);
    const usedW = horiz ? Math.min(kids.length, per) * (cellW + gx) - gx : rows * (cellW + gx) - gx;
    let ox = 0;
    if (grid.ha === 'Center') ox = (cw - usedW) / 2; else if (grid.ha === 'Right') ox = cw - usedW;
    kids.forEach((k, i) => {
      const a = i % per, b = Math.floor(i / per);
      const cx = horiz ? a : b, cy = horiz ? b : a;
      const r = layout(k, cw, ch, { x: pl + ox + cx * (cellW + gx), y: pt + cy * (cellH + gy), w: cellW, h: cellH });
      maxX = Math.max(maxX, r.x + r.w); maxY = Math.max(maxY, r.y + r.h);
    });
  } else if (list) {
    const vert = list.fd !== 'Horizontal';
    const gap = (vert ? ch : cw) * list.pad[0] + list.pad[1];
    const sizes = kids.map((k) => {
      let w = cw * k.sz[0] + k.sz[1], h = ch * k.sz[2] + k.sz[3];
      [w, h] = applyConstraints(k, w, h);
      return { w, h };
    });
    // automatic sizes need the children laid out first
    kids.forEach((k, i) => {
      if (k.as && k.as !== 'None') {
        const r = layout(k, cw, ch, { x: 0, y: 0, w: sizes[i].w, h: sizes[i].h });
        sizes[i] = { w: r.w, h: r.h };
      }
    });
    const total = sizes.reduce((s, z) => s + (vert ? z.h : z.w), 0) + gap * Math.max(0, kids.length - 1);
    let cursor = 0;
    if (vert) {
      if (list.va === 'Center') cursor = (ch - total) / 2; else if (list.va === 'Bottom') cursor = ch - total;
    } else if (list.ha === 'Center') cursor = (cw - total) / 2; else if (list.ha === 'Right') cursor = cw - total;
    kids.forEach((k, i) => {
      const { w, h } = sizes[i];
      let x, y;
      if (vert) {
        y = cursor; cursor += h + gap;
        x = list.ha === 'Center' ? (cw - w) / 2 : list.ha === 'Right' ? cw - w : 0;
      } else {
        x = cursor; cursor += w + gap;
        y = list.va === 'Center' ? (ch - h) / 2 : list.va === 'Bottom' ? ch - h : 0;
      }
      const r = layout(k, cw, ch, { x: pl + x, y: pt + y, w, h });
      maxX = Math.max(maxX, r.x + r.w); maxY = Math.max(maxY, r.y + r.h);
    });
  } else {
    for (const k of kids) {
      const r = layout(k, cw, ch);
      r.x += pl; r.y += pt;
      maxX = Math.max(maxX, r.x + r.w); maxY = Math.max(maxY, r.y + r.h);
    }
  }
  node.content = { maxX, maxY, padR: pr, padB: pb };
  if (node.c === 'ScrollingFrame') {
    node.canvasH = Math.max(L.h, node.acs === 'Y' || node.acs === 'XY' ? maxY + pb : ch + pt + pb);
    node.canvasW = Math.max(L.w, node.acs === 'X' || node.acs === 'XY' ? maxX + pr : cw + pl + pr);
  }
}

// ---------------------------------------------------------------------------------------
// Viewports (3D model icons) rendered with three.js
// ---------------------------------------------------------------------------------------
let vpRenderer = null;
const GEOMS = {
  0: new THREE.BoxGeometry(1, 1, 1), 1: new THREE.SphereGeometry(0.5, 20, 14),
  2: new THREE.CylinderGeometry(0.5, 0.5, 1, 22).rotateZ(Math.PI / 2), 5: new THREE.SphereGeometry(0.5, 20, 14),
};
(function wedge() {
  const A = [-0.5, -0.5, -0.5], B = [0.5, -0.5, -0.5], C = [0.5, -0.5, 0.5], D = [-0.5, -0.5, 0.5], E = [-0.5, 0.5, 0.5], F = [0.5, 0.5, 0.5];
  const tris = [[A, C, B], [A, D, C], [D, F, C], [D, E, F], [A, B, F], [A, F, E], [A, E, D], [B, C, F]];
  const pos = [];
  for (const t of tris) for (const v of [t[0], t[2], t[1]]) pos.push(...v);
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.computeVertexNormals();
  GEOMS[3] = g; GEOMS[4] = g;
})();
function renderViewport(n, w, h, materials) {
  if (!n.cam || !arr(n.parts).length || w < 2 || h < 2) return null;
  const W = Math.min(512, Math.round(w * 2)), H = Math.min(512, Math.round(h * 2));
  if (!vpRenderer) {
    vpRenderer = new THREE.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: true });
    vpRenderer.outputColorSpace = THREE.SRGBColorSpace;
  }
  vpRenderer.setSize(W, H, false);
  vpRenderer.setClearColor(0x000000, 0);
  const scene = new THREE.Scene();
  scene.add(new THREE.AmbientLight(new THREE.Color().setHex(n.amb, THREE.SRGBColorSpace), 1.6));
  const sun = new THREE.DirectionalLight(new THREE.Color().setHex(n.lc, THREE.SRGBColorSpace), 1.8);
  sun.position.set(-n.ld[0], -n.ld[1], -n.ld[2]);
  scene.add(sun);
  const m4 = new THREE.Matrix4();
  for (const p of n.parts) {
    let [kind, sx, sy, sz, x, y, z, a, b, c, d, e, f, g, hh, i] = p;
    if (kind === 1) { const mm = Math.min(sx, sy, sz); sx = sy = sz = mm; }
    if (kind === 2) { const mm = Math.min(sy, sz); sy = sz = mm; }
    const mat = materials[p[17]] === 'Neon'
      ? new THREE.MeshBasicMaterial({ color: new THREE.Color().setHex(p[16], THREE.SRGBColorSpace).multiplyScalar(1.3) })
      : new THREE.MeshStandardMaterial({ color: new THREE.Color().setHex(p[16], THREE.SRGBColorSpace), roughness: 0.55, metalness: materials[p[17]] === 'Foil' || materials[p[17]] === 'Metal' ? 0.5 : 0 });
    if (p[18] > 0) { mat.transparent = true; mat.opacity = 1 - p[18]; }
    const mesh = new THREE.Mesh(GEOMS[kind] || GEOMS[0], mat);
    mesh.matrixAutoUpdate = false;
    mesh.matrix.copy(m4.set(a * sx, b * sy, c * sz, x, d * sx, e * sy, f * sz, y, g * sx, hh * sy, i * sz, z, 0, 0, 0, 1));
    scene.add(mesh);
  }
  const cm = n.cam;
  const cam = new THREE.PerspectiveCamera(cm[12] || 70, W / H, 0.05, 2000);
  const camM = new THREE.Matrix4().set(cm[3], cm[4], cm[5], cm[0], cm[6], cm[7], cm[8], cm[1], cm[9], cm[10], cm[11], cm[2], 0, 0, 0, 1);
  cam.matrixAutoUpdate = false;
  cam.matrix.copy(camM);
  cam.matrixWorld.copy(camM);
  cam.matrixWorldInverse.copy(camM).invert();
  vpRenderer.render(scene, cam);
  return vpRenderer.domElement.toDataURL('image/png');
}

// ---------------------------------------------------------------------------------------
// Rendering
// ---------------------------------------------------------------------------------------
function gradientCss(gr, baseColor, baseAlpha) {
  const stops = arr(gr.col).map(([t, c]) => {
    const r = (((c >> 16) & 255) * ((baseColor >> 16) & 255)) / 255;
    const g = (((c >> 8) & 255) * ((baseColor >> 8) & 255)) / 255;
    const b = ((c & 255) * (baseColor & 255)) / 255;
    let a = baseAlpha;
    const tr = arr(gr.tra);
    if (tr.length) {
      // sample transparency at t
      let v = tr[0][1];
      for (let i = 0; i < tr.length - 1; i++) if (t >= tr[i][0] && t <= tr[i + 1][0]) {
        const u = (t - tr[i][0]) / Math.max(1e-6, tr[i + 1][0] - tr[i][0]);
        v = tr[i][1] + (tr[i + 1][1] - tr[i][1]) * u;
      }
      a *= 1 - v;
    }
    return `rgba(${Math.round(r)},${Math.round(g)},${Math.round(b)},${a}) ${(t * 100).toFixed(1)}%`;
  });
  return `linear-gradient(${(gr.rot || 0) + 90}deg, ${stops.join(', ')})`;
}

function outline(color, alpha, th) {
  const c = css(color, alpha);
  const s = [];
  const steps = th > 1.5 ? 16 : 8;
  for (let i = 0; i < steps; i++) {
    const a = (i / steps) * Math.PI * 2;
    s.push(`${(Math.cos(a) * th).toFixed(2)}px ${(Math.sin(a) * th).toFixed(2)}px 0 ${c}`);
  }
  return s.join(',');
}

const stats = { nodes: 0, texts: 0, viewports: 0, overflow: [] };

function render(node, parentEl, materials, path) {
  if (!isGui(node)) return;
  const L = node.L;
  stats.nodes++;
  const el = document.createElement('div');
  el.className = 'g';
  el.style.left = L.x + 'px';
  el.style.top = L.y + 'px';
  el.style.width = Math.max(0, L.w) + 'px';
  el.style.height = Math.max(0, L.h) + 'px';
  el.style.zIndex = String(node.z || 1);
  el.dataset.name = node.n;
  if (node.rot) el.style.transform = `rotate(${node.rot}deg)`;
  const corner = comp(node, 'UICorner');
  if (corner) {
    const r = Math.min(Math.min(L.w, L.h) / 2, corner.r[0] * Math.min(L.w, L.h) + corner.r[1]);
    el.style.borderRadius = r + 'px';
  }
  const grad = comp(node, 'UIGradient');
  const bgAlpha = 1 - node.bgt;
  if (bgAlpha > 0.001) {
    if (grad) el.style.background = gradientCss(grad, node.bg, bgAlpha);
    else el.style.background = css(node.bg, bgAlpha);
  }
  if (node.bs > 0 && bgAlpha > 0.001) el.style.border = `${node.bs}px solid ${css(node.bc, bgAlpha)}`;
  const stroke = arr(node.k).find((k) => k.c === 'UIStroke');
  const isText = node.c === 'TextLabel' || node.c === 'TextButton' || node.c === 'TextBox';
  if (stroke && !(isText && stroke.mode === 'Contextual')) {
    el.style.boxShadow = `0 0 0 ${stroke.th}px ${css(stroke.color, 1 - stroke.tr)}`;
  }
  if (node.clip || node.c === 'ScrollingFrame') el.style.overflow = 'hidden';
  const scale = comp(node, 'UIScale');
  if (scale && scale.s !== 1) {
    el.style.transform = (el.style.transform || '') + ` scale(${scale.s})`;
    el.style.transformOrigin = `${node.ap[0] * 100}% ${node.ap[1] * 100}%`;
  }
  // text
  if (isText && node.t) {
    stats.texts++;
    const font = fontOf(node);
    const tsc = comp(node, 'UITextSizeConstraint');
    const html = emojify(node.rich ? richToHtml(node.t) : escapeHtml(node.t));
    let size = node.ts || 14;
    if (node.tsc) size = scaledSize(html, font, L.w, L.h, tsc ? tsc.min : 1, tsc ? tsc.max : 100);
    else if (!fits(html, font, size, L.w, L.h, node.tw)) {
      if (L.w > 4 && L.h > 4) stats.overflow.push(`${path}/${node.n}: "${node.t.slice(0, 40)}" (${size}px in ${Math.round(L.w)}x${Math.round(L.h)})`);
    }
    if (node.tsc && size <= (tsc ? tsc.min : 1) && !fits(html, font, size, L.w, L.h, true) && L.w > 4) {
      stats.overflow.push(`${path}/${node.n}: "${node.t.slice(0, 40)}" (scaled to min ${size}px in ${Math.round(L.w)}x${Math.round(L.h)})`);
    }
    const t = document.createElement('div');
    t.className = 'txt';
    t.style.justifyContent = node.tx === 'Left' ? 'flex-start' : node.tx === 'Right' ? 'flex-end' : 'center';
    t.style.alignItems = node.ty === 'Top' ? 'flex-start' : node.ty === 'Bottom' ? 'flex-end' : 'center';
    const span = document.createElement('span');
    span.innerHTML = html;
    span.style.font = `${font.weight} ${size}px ${font.family}`;
    span.style.lineHeight = String(1.12 * (node.lh || 1));
    span.style.textAlign = node.tx === 'Left' ? 'left' : node.tx === 'Right' ? 'right' : 'center';
    span.style.whiteSpace = node.tsc || node.tw ? 'normal' : 'nowrap';
    let color = node.tc;
    if (grad && bgAlpha <= 0.001 && arr(grad.col).length) color = arr(grad.col)[0][1];
    span.style.color = css(color, (1 - node.tt) * (node.ph ? 0.6 : 1));
    const shadows = [];
    if (stroke && stroke.mode === 'Contextual') shadows.push(outline(stroke.color, 1 - stroke.tr, stroke.th));
    else if (node.st < 1) shadows.push(outline(node.sc, 1 - node.st, 1));
    if (shadows.length) span.style.textShadow = shadows.join(',');
    t.appendChild(span);
    el.appendChild(t);
  }
  if (node.c === 'ViewportFrame') {
    const url = renderViewport(node, L.w, L.h, materials);
    if (url) {
      stats.viewports++;
      const img = document.createElement('img');
      img.src = url;
      img.style.position = 'absolute';
      img.style.inset = '0';
      img.style.width = '100%';
      img.style.height = '100%';
      if (node.ic === 0) img.style.filter = 'brightness(0)';
      img.style.opacity = String(1 - node.it);
      el.appendChild(img);
    }
  }
  if ((node.c === 'ImageLabel' || node.c === 'ImageButton') && node.img) {
    el.style.backgroundImage = 'repeating-linear-gradient(45deg, rgba(255,255,255,0.15) 0 6px, rgba(0,0,0,0.15) 6px 12px)';
  }
  parentEl.appendChild(el);
  let inner = el;
  if (node.c === 'ScrollingFrame') {
    inner = document.createElement('div');
    inner.className = 'g';
    inner.style.left = '0'; inner.style.top = '0';
    inner.style.width = node.canvasW + 'px'; inner.style.height = node.canvasH + 'px';
    el.appendChild(inner);
    if (node.canvasH > L.h + 1 && node.sbt > 0) {
      const bar = document.createElement('div');
      bar.className = 'g';
      const bh = Math.max(20, (L.h * L.h) / node.canvasH);
      bar.style.cssText += `right:0;top:0;width:${node.sbt}px;height:${bh}px;background:${css(node.sbc, 0.75)};border-radius:${node.sbt / 2}px;z-index:99999`;
      el.appendChild(bar);
    }
  }
  for (const k of arr(node.k)) render(k, inner, materials, path + '/' + node.n);
}

// ---------------------------------------------------------------------------------------
async function main() {
  const r = await fetch('/' + params.get('file'));
  const data = await r.json();
  try { EMOJI = new Set(await (await fetch('/out/emoji_index.json')).json()); } catch (e) { EMOJI = new Set(); }
  // load every font subset the UI text needs before measuring (emoji fonts are split by unicode range)
  const allText = new Set();
  (function collect(n) {
    if (n.t) for (const ch of n.t) allText.add(ch);
    for (const k of arr(n.k)) collect(k);
  })({ k: data.guis });
  const sample = [...allText].join('') + 'Aa';
  await Promise.all([
    document.fonts.load('20px "Fredoka One"', sample),
    document.fonts.load('500 20px Montserrat', sample),
    document.fonts.load('700 20px Montserrat', sample),
    document.fonts.load('20px "Noto Color Emoji"', sample),
  ]);
  await document.fonts.ready;
  const [W, H] = data.viewport;
  const screen = document.getElementById('screen');
  screen.style.width = W + 'px';
  screen.style.height = H + 'px';
  // backdrop: a world screenshot if available, otherwise a sky gradient
  const bg = document.createElement('div');
  bg.style.cssText = `position:absolute;inset:0;background:linear-gradient(#8fc8ff 0%, #cfe9ff 52%, #7cc463 52.2%, #5ea84a 100%)`;
  const shot = params.get('bg');
  if (shot) { bg.style.background = `url(/${shot}) center/cover`; }
  screen.appendChild(bg);
  const [il, it, ir, ib] = data.insets || [0, 0, 0, 0];
  const guis = arr(data.guis).slice().sort((a, b) => (a.order || 0) - (b.order || 0));
  for (const g of guis) {
    const inset = g.insets === 'None' ? [0, 0, 0, 0] : g.insets === 'DeviceSafeInsets' ? [il, 0, ir, ib] : [il, it, ir, ib];
    const rw = W - inset[0] - inset[2], rh = H - inset[1] - inset[3];
    const root = document.createElement('div');
    root.className = 'g';
    root.style.left = inset[0] + 'px';
    root.style.top = inset[1] + 'px';
    root.style.width = rw + 'px';
    root.style.height = rh + 'px';
    root.style.zIndex = String(10 + (g.order || 0));
    const sc = comp(g, 'UIScale');
    if (sc && sc.s !== 1) { root.style.transform = `scale(${sc.s})`; root.style.transformOrigin = '0 0'; }
    screen.appendChild(root);
    const kids = arr(g.k).filter(isGui);
    for (const k of kids) layout(k, rw, rh);
    for (const k of kids) render(k, root, data.materials || [], g.n);
  }
  // Roblox core UI (top bar buttons) and touch controls, to check overlaps
  const core = (x, y, w, h, r) => {
    const d = document.createElement('div');
    d.className = 'core';
    d.style.cssText += `left:${x}px;top:${y}px;width:${w}px;height:${h}px;border-radius:${r}px;z-index:100000`;
    screen.appendChild(d);
  };
  core(12 + il, 8, 44, 44, 22); // roblox menu
  core(62 + il, 8, 44, 44, 22); // chat
  core(W - 56 - ir, 8, 44, 44, 22); // player list / more
  if (data.touch) {
    core(il + 40, H - 210, 170, 170, 85); // thumbstick
    core(W - ir - 140, H - 150, 100, 100, 50); // jump
  }
  const report = { file: params.get('file'), nodes: stats.nodes, texts: stats.texts, viewports: stats.viewports, overflow: stats.overflow.slice(0, 60) };
  window.__report = report;
  document.title = 'ready';
  window.__ready = { width: W, height: H };
}
main().catch((e) => { document.title = 'error'; window.__error = String((e && e.stack) || e); });
