// Sterowanie dotykowe (telefony / tablety): wirtualny joystick, obrót kamery, przyciski akcji
export function setupTouch(input) {
  if (!('ontouchstart' in window) && !(navigator.maxTouchPoints > 0)) return;
  const root = document.createElement('div'); root.id = 'touch';
  root.innerHTML = `<div id="joy"><i></i></div>
    <div id="tbtns"><button data-k="KeyF">🚗</button><button data-k="KeyE">E</button><button data-k="Space">⤒</button><button data-m="l">👊</button><button data-m="r">🎯</button><button data-k="KeyM">🗺</button><button data-k="KeyQ">⇄</button><button data-k="Escape">⏸</button></div>`;
  document.body.appendChild(root); document.body.classList.add('touchmode');
  const joy = root.querySelector('#joy'), knob = joy.querySelector('i');
  const st = { lx: 0, ly: 0, id: null, cx: 0, cy: 0, cam: null, held: new Set() };
  joy.addEventListener('touchstart', (e) => { const t = e.changedTouches[0]; st.id = t.identifier; const r = joy.getBoundingClientRect(); st.cx = r.left + r.width / 2; st.cy = r.top + r.height / 2; move(t); e.preventDefault(); }, { passive: false });
  const move = (t) => { const dx = t.clientX - st.cx, dy = t.clientY - st.cy; const d = Math.min(55, Math.hypot(dx, dy)); const a = Math.atan2(dy, dx); st.lx = (Math.cos(a) * d) / 55; st.ly = (Math.sin(a) * d) / 55; knob.style.transform = `translate(${Math.cos(a) * d}px, ${Math.sin(a) * d}px)`; };
  addEventListener('touchmove', (e) => { for (const t of e.changedTouches) { if (t.identifier === st.id) move(t); else if (st.cam && t.identifier === st.cam.id) { input.mouse.dx += (t.clientX - st.cam.x) * 1.6; input.mouse.dy += (t.clientY - st.cam.y) * 1.6; st.cam.x = t.clientX; st.cam.y = t.clientY; } } }, { passive: true });
  const end = (e) => { for (const t of e.changedTouches) { if (t.identifier === st.id) { st.id = null; st.lx = st.ly = 0; knob.style.transform = ''; } if (st.cam && t.identifier === st.cam.id) st.cam = null; } };
  addEventListener('touchend', end); addEventListener('touchcancel', end);
  document.getElementById('game').addEventListener('touchstart', (e) => { const t = e.changedTouches[0]; if (t.clientX > innerWidth * 0.35) st.cam = { id: t.identifier, x: t.clientX, y: t.clientY }; }, { passive: true });
  root.querySelectorAll('#tbtns button').forEach((b) => {
    const down = (e) => { e.preventDefault(); if (b.dataset.k) { input.keys.add(b.dataset.k); input.pressed.add(b.dataset.k); } if (b.dataset.m === 'l') { input.mouse.l = true; input.mouse.lp = true; } if (b.dataset.m === 'r') input.mouse.r = !input.mouse.r; b.classList.add('on'); };
    const up = (e) => { e.preventDefault(); if (b.dataset.k) input.keys.delete(b.dataset.k); if (b.dataset.m === 'l') input.mouse.l = false; if (b.dataset.m !== 'r') b.classList.remove('on'); else b.classList.toggle('on', input.mouse.r); };
    b.addEventListener('touchstart', down, { passive: false }); b.addEventListener('touchend', up, { passive: false });
  });
  input.touch = st;
}
// Wirtualny pad z joysticka dotykowego
export function touchPad(input, inVehicle) {
  const st = input.touch; if (!st || (Math.abs(st.lx) < 0.08 && Math.abs(st.ly) < 0.08)) return null;
  return { lx: st.lx, ly: inVehicle ? 0 : st.ly, rx: 0, ry: 0, lt: inVehicle ? Math.max(0, st.ly) : 0, rt: inVehicle ? Math.max(0, -st.ly) : 0, a: !inVehicle && Math.hypot(st.lx, st.ly) > 0.95, x: false, y: false, b: false, lb: false, rb: false, back: false, start: false, up: false, down: false, left: false, right: false, ls: false, rs: false, hit: {} };
}
