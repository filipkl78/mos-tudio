// Efekty cząsteczkowe: dym, ogień, iskry, eksplozje, smugi pocisków
import * as THREE from 'three';
import { getTex } from '../world/textures.js';

const VS = `attribute float size; attribute vec4 rgba; varying vec4 vC; void main(){ vC = rgba; vec4 mv = modelViewMatrix * vec4(position,1.0); gl_PointSize = size * (600.0 / -mv.z); gl_Position = projectionMatrix * mv; }`;
const FS = `uniform sampler2D map; varying vec4 vC; void main(){ vec4 t = texture2D(map, gl_PointCoord); gl_FragColor = vec4(vC.rgb, vC.a * t.a); if (gl_FragColor.a < 0.01) discard; }`;

class Pool {
  constructor(scene, n, additive, tex) {
    this.n = n; this.pos = new Float32Array(n * 3); this.size = new Float32Array(n); this.rgba = new Float32Array(n * 4);
    this.p = []; for (let i = 0; i < n; i++) this.p.push({ life: 0 });
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(this.pos, 3)); g.setAttribute('size', new THREE.BufferAttribute(this.size, 1)); g.setAttribute('rgba', new THREE.BufferAttribute(this.rgba, 4));
    const m = new THREE.ShaderMaterial({ uniforms: { map: { value: tex } }, vertexShader: VS, fragmentShader: FS, transparent: true, depthWrite: false, blending: additive ? THREE.AdditiveBlending : THREE.NormalBlending });
    this.pts = new THREE.Points(g, m); this.pts.frustumCulled = false; this.pts.renderOrder = 5; scene.add(this.pts); this.cursor = 0;
  }
  spawn(o) { const p = this.p[this.cursor]; this.cursor = (this.cursor + 1) % this.n; Object.assign(p, { x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0, g: 0, drag: 0, s0: 1, s1: 1, r: 1, gg: 1, b: 1, a0: 1, a1: 0 }, o); p.max = p.life; return p; }
  update(dt) {
    for (let i = 0; i < this.n; i++) {
      const p = this.p[i]; if (p.life <= 0) { this.size[i] = 0; continue; }
      p.life -= dt; const k = 1 - Math.max(0, p.life) / p.max; p.vy -= p.g * dt; const d = Math.exp(-p.drag * dt); p.vx *= d; p.vy *= d; p.vz *= d; p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt; if (p.y < 0.02 && p.g > 0) { p.y = 0.02; p.vy *= -0.3; p.vx *= 0.6; p.vz *= 0.6; }
      this.pos[i * 3] = p.x; this.pos[i * 3 + 1] = p.y; this.pos[i * 3 + 2] = p.z; this.size[i] = p.s0 + (p.s1 - p.s0) * k;
      this.rgba[i * 4] = p.r; this.rgba[i * 4 + 1] = p.gg; this.rgba[i * 4 + 2] = p.b; this.rgba[i * 4 + 3] = (p.a0 + (p.a1 - p.a0) * k) * (p.life > 0 ? 1 : 0);
    }
    const g = this.pts.geometry; g.attributes.position.needsUpdate = true; g.attributes.size.needsUpdate = true; g.attributes.rgba.needsUpdate = true;
  }
}

export class FX {
  constructor(scene) {
    this.scene = scene; this.smoke = new Pool(scene, 900, false, getTex('smoke')); this.fire = new Pool(scene, 900, true, getTex('glow'));
    const N = 120; this.trPos = new Float32Array(N * 6); this.trLife = new Float32Array(N); this.trN = N; this.trC = 0;
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(this.trPos, 3));
    this.tracers = new THREE.LineSegments(g, new THREE.LineBasicMaterial({ color: 0xfff0a0, transparent: true, opacity: 0.8, blending: THREE.AdditiveBlending, depthWrite: false })); this.tracers.frustumCulled = false; scene.add(this.tracers);
    this.flashLight = new THREE.PointLight(0xffa040, 0, 40, 2); scene.add(this.flashLight); this.flashT = 0;
    this.muzzle = new THREE.PointLight(0xffd080, 0, 8, 2); scene.add(this.muzzle); this.muzzleT = 0;
  }
  puff(x, y, z, { n = 1, color = [0.5, 0.5, 0.5], size = 1.2, grow = 3, life = 2, rise = 1.2, spread = 0.4, alpha = 0.5 } = {}) {
    for (let i = 0; i < n; i++) this.smoke.spawn({ x: x + (Math.random() - 0.5) * spread, y, z: z + (Math.random() - 0.5) * spread, vx: (Math.random() - 0.5) * 0.6, vy: rise * (0.6 + Math.random() * 0.8), vz: (Math.random() - 0.5) * 0.6, drag: 0.6, s0: size, s1: size * grow, r: color[0], gg: color[1], b: color[2], a0: alpha, a1: 0, life: life * (0.7 + Math.random() * 0.6) });
  }
  flame(x, y, z, s = 1) { this.fire.spawn({ x: x + (Math.random() - 0.5) * 0.6 * s, y, z: z + (Math.random() - 0.5) * 0.6 * s, vy: 1.5 + Math.random() * 2, vx: (Math.random() - 0.5), vz: (Math.random() - 0.5), drag: 1, s0: 1.4 * s, s1: 0.2, r: 1, gg: 0.45 + Math.random() * 0.25, b: 0.1, a0: 0.9, a1: 0, life: 0.5 + Math.random() * 0.4 }); }
  sparks(x, y, z, n = 8, col = [1, 0.8, 0.3]) { for (let i = 0; i < n; i++) this.fire.spawn({ x, y, z, vx: (Math.random() - 0.5) * 8, vy: Math.random() * 5, vz: (Math.random() - 0.5) * 8, g: 12, drag: 1, s0: 0.15, s1: 0.05, r: col[0], gg: col[1], b: col[2], a0: 1, a1: 0, life: 0.3 + Math.random() * 0.3 }); }
  dust(x, y, z, n = 4) { this.puff(x, y, z, { n, color: [0.55, 0.5, 0.42], size: 0.6, grow: 3, life: 1.2, rise: 0.4, alpha: 0.35 }); }
  blood(x, y, z, n = 6) { for (let i = 0; i < n; i++) this.smoke.spawn({ x, y, z, vx: (Math.random() - 0.5) * 2, vy: Math.random() * 2, vz: (Math.random() - 0.5) * 2, g: 9, drag: 1, s0: 0.12, s1: 0.05, r: 0.45, gg: 0.02, b: 0.02, a0: 0.9, a1: 0.6, life: 0.6 }); }
  explosion(x, y, z) {
    for (let i = 0; i < 40; i++) this.fire.spawn({ x, y: y + 0.5, z, vx: (Math.random() - 0.5) * 14, vy: Math.random() * 10, vz: (Math.random() - 0.5) * 14, drag: 3, s0: 4, s1: 1, r: 1, gg: 0.5 + Math.random() * 0.3, b: 0.15, a0: 1, a1: 0, life: 0.6 + Math.random() * 0.5 });
    this.puff(x, y + 1, z, { n: 30, color: [0.12, 0.12, 0.12], size: 3, grow: 4, life: 5, rise: 3, spread: 3, alpha: 0.7 });
    this.sparks(x, y + 1, z, 40);
    this.flashLight.position.set(x, y + 2, z); this.flashLight.intensity = 60; this.flashT = 0.5;
  }
  tracer(ax, ay, az, bx, by, bz) { const i = this.trC; this.trC = (this.trC + 1) % this.trN; const o = i * 6; this.trPos.set([ax, ay, az, bx, by, bz], o); this.trLife[i] = 0.06; }
  muzzleFlash(x, y, z) { this.muzzle.position.set(x, y, z); this.muzzle.intensity = 8; this.muzzleT = 0.05; this.fire.spawn({ x, y, z, s0: 0.6, s1: 0.1, r: 1, gg: 0.85, b: 0.5, a0: 1, a1: 0, life: 0.05 }); }
  update(dt) {
    this.smoke.update(dt); this.fire.update(dt);
    for (let i = 0; i < this.trN; i++) { if (this.trLife[i] > 0) { this.trLife[i] -= dt; if (this.trLife[i] <= 0) this.trPos.fill(0, i * 6, i * 6 + 6); } }
    this.tracers.geometry.attributes.position.needsUpdate = true;
    if (this.flashT > 0) { this.flashT -= dt; this.flashLight.intensity = Math.max(0, this.flashT / 0.5) * 60; }
    if (this.muzzleT > 0) { this.muzzleT -= dt; if (this.muzzleT <= 0) this.muzzle.intensity = 0; }
  }
}
