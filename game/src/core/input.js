// Klawiatura, mysz (pointer lock), gamepad i dotyk
import { setupTouch, touchPad } from './touch.js';
export class Input {
  constructor(canvas) {
    this.canvas = canvas; this.keys = new Set(); this.pressed = new Set(); this.mouse = { dx: 0, dy: 0, l: false, r: false, lp: false, wheel: 0 };
    this.locked = false; this.enabled = true; this.gp = null; this.gpPrev = {};
    addEventListener('keydown', (e) => { if (e.repeat) { if (this.blockDefault(e)) e.preventDefault(); return; } this.keys.add(e.code); this.pressed.add(e.code); if (this.blockDefault(e)) e.preventDefault(); });
    addEventListener('keyup', (e) => { this.keys.delete(e.code); });
    addEventListener('blur', () => { this.keys.clear(); this.mouse.l = this.mouse.r = false; });
    canvas.addEventListener('mousedown', (e) => { if (!this.locked && this.wantLock) { this.requestLock(); } if (e.button === 0) { this.mouse.l = true; this.mouse.lp = true; } if (e.button === 2) this.mouse.r = true; });
    addEventListener('mouseup', (e) => { if (e.button === 0) this.mouse.l = false; if (e.button === 2) this.mouse.r = false; });
    addEventListener('mousemove', (e) => { if (this.locked) { this.mouse.dx += e.movementX; this.mouse.dy += e.movementY; } });
    addEventListener('wheel', (e) => { this.mouse.wheel += Math.sign(e.deltaY); }, { passive: true });
    canvas.addEventListener('contextmenu', (e) => e.preventDefault());
    document.addEventListener('pointerlockchange', () => { const was = this.locked; this.locked = document.pointerLockElement === canvas; if (this.locked) this.everLocked = true; if (was && !this.locked && !this._selfExit && this.onUnlock) this.onUnlock(); this._selfExit = false; });
    // awaryjne sterowanie kamerą przeciąganiem (gdy blokada kursora jest niedostępna, np. w ramce)
    addEventListener('mousemove', (e) => { if (!this.locked && (e.buttons & 1 || e.buttons & 2) && e.target === canvas) { this.mouse.dx += e.movementX; this.mouse.dy += e.movementY; } });
    this.wantLock = false; setupTouch(this);
  }
  blockDefault(e) { return ['Space', 'Tab', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'F1', 'F5'].includes(e.code) || (e.ctrlKey && e.code === 'KeyS'); }
  requestLock() { try { const p = this.canvas.requestPointerLock({ unadjustedMovement: false }); if (p && p.catch) p.catch(() => {}); } catch (e) {} }
  exitLock() { if (document.pointerLockElement) { this._selfExit = true; document.exitPointerLock(); } }
  down(c) { return this.enabled && this.keys.has(c); }
  hit(c) { return this.enabled && this.pressed.has(c); }
  anyHit(...cs) { return cs.some((c) => this.hit(c)); }
  pollGamepad() {
    const pads = navigator.getGamepads ? navigator.getGamepads() : []; let gp = null; for (const p of pads) if (p && p.connected) { gp = p; break; }
    this.gp = null; if (!gp) { if (this.touch) this.gp = touchPad(this, this.inVehicle && this.inVehicle()); return; }
    const dz = (v) => (Math.abs(v) < 0.15 ? 0 : v); const b = (i) => !!(gp.buttons[i] && gp.buttons[i].pressed); const bv = (i) => (gp.buttons[i] ? gp.buttons[i].value : 0);
    const cur = { a: b(0), b: b(1), x: b(2), y: b(3), lb: b(4), rb: b(5), back: b(8), start: b(9), up: b(12), down: b(13), left: b(14), right: b(15), ls: b(10), rs: b(11) };
    const hitb = {}; for (const k in cur) hitb[k] = cur[k] && !this.gpPrev[k]; this.gpPrev = cur;
    this.gp = { lx: dz(gp.axes[0] || 0), ly: dz(gp.axes[1] || 0), rx: dz(gp.axes[2] || 0), ry: dz(gp.axes[3] || 0), lt: bv(6), rt: bv(7), ...cur, hit: hitb };
  }
  endFrame() { this.pressed.clear(); this.mouse.dx = 0; this.mouse.dy = 0; this.mouse.lp = false; this.mouse.wheel = 0; }
}
