// Niebo, cykl dnia i nocy, pogoda (deszcz, burza, mgła)
import * as THREE from 'three';
import { clamp, lerp, smooth } from '../util.js';

const skyVS = `varying vec3 vDir; void main(){ vDir = normalize((modelMatrix*vec4(position,0.0)).xyz); vec4 p = projectionMatrix*viewMatrix*modelMatrix*vec4(position,1.0); gl_Position = p.xyww; }`;
const skyFS = `
uniform vec3 top; uniform vec3 horizon; uniform vec3 sunDir; uniform vec3 sunCol; uniform float night; uniform float cloud; uniform float time; uniform vec3 cloudCol; uniform vec3 moonDir;
varying vec3 vDir;
float h(vec2 p){ return fract(sin(dot(p, vec2(127.1,311.7)))*43758.5453); }
float n(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x), mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x), f.y); }
float fbm(vec2 p){ float v=0.0, a=0.5; for(int i=0;i<5;i++){ v+=a*n(p); p*=2.03; a*=0.5; } return v; }
void main(){
  vec3 d = normalize(vDir); float y = max(d.y, 0.0);
  vec3 col = mix(horizon, top, pow(y, 0.55));
  if (d.y < 0.0) col = horizon * 0.85;
  float sd = max(dot(d, sunDir), 0.0);
  col += sunCol * (pow(sd, 900.0) * 18.0 + pow(sd, 14.0) * 0.35) * (1.0 - cloud * 0.8);
  // gwiazdy
  if (night > 0.01 && d.y > 0.0) { vec2 sp = d.xz / (d.y + 0.3) * 160.0; float s = step(0.9965, h(floor(sp))); col += vec3(s) * night * (1.0 - cloud) * 0.9; }
  // księżyc
  float md = max(dot(d, moonDir), 0.0); col += vec3(0.9,0.92,1.0) * smoothstep(0.9993, 0.9996, md) * night * (1.0 - cloud * 0.9);
  // chmury
  if (d.y > 0.0) { vec2 cp = d.xz / (d.y + 0.15) * 1.6 + vec2(time * 0.004, time * 0.0015); float c = fbm(cp); float cov = smoothstep(1.0 - cloud * 0.95 - 0.12, 1.0, c + cloud * 0.35); col = mix(col, cloudCol * (0.75 + 0.35 * c), cov * smoothstep(0.0, 0.15, d.y)); }
  gl_FragColor = vec4(col, 1.0);
  #include <colorspace_fragment>
}`;

// klatki kluczowe pory dnia: [godzina, niebo góra, horyzont, intensywność słońca, kolor słońca, ambient]
const KEYS = [
  [0, '#0a1226', '#1a2440', 0.0, '#8090c0', 0.42],
  [4.5, '#0c1430', '#222a44', 0.0, '#8090c0', 0.42],
  [5.6, '#2a3660', '#d88a5a', 0.35, '#ff9a5a', 0.3],
  [7, '#5a8ed0', '#e8c8a0', 1.6, '#ffd2a0', 0.5],
  [10, '#3d7ad8', '#b8d4ee', 2.6, '#fff4e4', 0.62],
  [15, '#3d7ad8', '#c0d8f0', 2.6, '#fff4e4', 0.62],
  [18.2, '#4a78c0', '#f0b880', 1.6, '#ffc890', 0.5],
  [19.6, '#2a3462', '#e07848', 0.4, '#ff8040', 0.32],
  [20.6, '#121a38', '#3a2e48', 0.0, '#8090c0', 0.44],
  [24, '#0a1226', '#1a2440', 0.0, '#8090c0', 0.42],
];
const C = (h) => new THREE.Color(h);
const KC = KEYS.map(([t, a, b, i, s, am]) => [t, C(a), C(b), i, C(s), am]);

export const WEATHERS = {
  clear: { name: 'Słonecznie', icon: '☀️', cloud: 0.12, rain: 0, fog: 0.00025, wet: 0, light: 1, storm: 0 },
  cloudy: { name: 'Pochmurno', icon: '⛅', cloud: 0.6, rain: 0, fog: 0.00045, wet: 0, light: 0.72, storm: 0 },
  overcast: { name: 'Zachmurzenie', icon: '☁️', cloud: 0.9, rain: 0, fog: 0.0007, wet: 0.1, light: 0.55, storm: 0 },
  rain: { name: 'Deszcz', icon: '🌧️', cloud: 0.95, rain: 0.7, fog: 0.0011, wet: 1, light: 0.45, storm: 0 },
  storm: { name: 'Burza', icon: '⛈️', cloud: 1, rain: 1, fog: 0.0014, wet: 1, light: 0.32, storm: 1 },
  fog: { name: 'Mgła', icon: '🌫️', cloud: 0.7, rain: 0, fog: 0.0042, wet: 0.3, light: 0.6, storm: 0 },
};
const NEXT = { clear: ['clear', 'clear', 'cloudy'], cloudy: ['clear', 'overcast', 'cloudy', 'rain'], overcast: ['cloudy', 'rain', 'fog'], rain: ['overcast', 'storm', 'cloudy'], storm: ['rain', 'overcast'], fog: ['cloudy', 'clear'] };

export class Sky {
  constructor(scene, renderer, settings) {
    this.scene = scene; this.settings = settings; this.time = 9.5; this.daySpeed = 1 / 60; // godzina gry na sekundę (1 doba = 24 min)
    this.weather = 'clear'; this.target = 'clear'; this.blend = 1; this.wTimer = 240; this.cur = { ...WEATHERS.clear };
    this.uniforms = { top: { value: new THREE.Color() }, horizon: { value: new THREE.Color() }, sunDir: { value: new THREE.Vector3() }, sunCol: { value: new THREE.Color() }, night: { value: 0 }, cloud: { value: 0.1 }, time: { value: 0 }, cloudCol: { value: new THREE.Color(1, 1, 1) }, moonDir: { value: new THREE.Vector3() } };
    const geo = new THREE.SphereGeometry(4000, 32, 16);
    this.mesh = new THREE.Mesh(geo, new THREE.ShaderMaterial({ uniforms: this.uniforms, vertexShader: skyVS, fragmentShader: skyFS, side: THREE.BackSide, depthWrite: false }));
    this.mesh.frustumCulled = false; this.mesh.renderOrder = -10; scene.add(this.mesh);
    this.sun = new THREE.DirectionalLight(0xffffff, 2); this.sun.castShadow = settings.shadows > 0;
    const sz = settings.shadows >= 2 ? 4096 : settings.shadows >= 1 ? 2048 : 1024; this.sun.shadow.mapSize.set(sz, sz);
    const sc = this.sun.shadow.camera; const R = 90; sc.left = -R; sc.right = R; sc.top = R; sc.bottom = -R; sc.near = 1; sc.far = 500; this.sun.shadow.bias = -0.0004; this.sun.shadow.normalBias = 0.04;
    scene.add(this.sun); scene.add(this.sun.target);
    this.hemi = new THREE.HemisphereLight(0xbcd4ff, 0x5a5040, 0.6); scene.add(this.hemi);
    scene.fog = new THREE.FogExp2(0xc0d0e0, 0.0003);
    // deszcz
    const N = 7000; const pos = new Float32Array(N * 6); this.rainN = N; this.rainBase = new Float32Array(N * 3);
    for (let i = 0; i < N; i++) { const x = (Math.random() - 0.5) * 80, y = Math.random() * 40, z = (Math.random() - 0.5) * 80; this.rainBase[i * 3] = x; this.rainBase[i * 3 + 1] = y; this.rainBase[i * 3 + 2] = z; }
    const rg = new THREE.BufferGeometry(); rg.setAttribute('position', new THREE.BufferAttribute(pos, 3));
    this.rain = new THREE.LineSegments(rg, new THREE.LineBasicMaterial({ color: 0xaabbcc, transparent: true, opacity: 0.35, depthWrite: false })); this.rain.frustumCulled = false; this.rain.visible = false; scene.add(this.rain);
    this.flash = 0; this.nextBolt = 8; this.onThunder = null; this.t = 0;
    this.nightF = 0; this.sunI = 1;
  }
  get weatherDef() { return WEATHERS[this.target]; }
  setWeather(w, instant = false) { if (!WEATHERS[w]) return; this.weather = instant ? w : this.target; this.target = w; this.blend = instant ? 1 : 0; this.wTimer = 180 + Math.random() * 360; }
  update(dt, camPos, playerPos) {
    this.t += dt; this.time = (this.time + dt * this.daySpeed) % 24;
    // pogoda
    this.wTimer -= dt; if (this.wTimer <= 0) { const opts = NEXT[this.target]; this.setWeather(opts[Math.floor(Math.random() * opts.length)]); }
    this.blend = Math.min(1, this.blend + dt / 25);
    const A = WEATHERS[this.weather], B = WEATHERS[this.target]; const b = smooth(this.blend);
    for (const k of ['cloud', 'rain', 'fog', 'wet', 'light', 'storm']) this.cur[k] = lerp(A[k], B[k], b);
    if (this.blend >= 1) this.weather = this.target;
    // klatki dnia
    const h = this.time; let i = 0; while (i < KC.length - 2 && KC[i + 1][0] <= h) i++;
    const k0 = KC[i], k1 = KC[i + 1]; const f = smooth(clamp((h - k0[0]) / (k1[0] - k0[0]), 0, 1));
    const top = k0[1].clone().lerp(k1[1], f), hor = k0[2].clone().lerp(k1[2], f), sunCol = k0[4].clone().lerp(k1[4], f);
    let sunI = lerp(k0[3], k1[3], f), amb = lerp(k0[5], k1[5], f);
    const grey = new THREE.Color(0.55, 0.58, 0.62).multiplyScalar(0.25 + sunI * 0.28);
    top.lerp(grey, this.cur.cloud * 0.85); hor.lerp(grey.clone().multiplyScalar(1.15), this.cur.cloud * 0.8);
    const night = clamp(1 - sunI / 0.6, 0, 1); this.nightF = night;
    // pozycja słońca
    const ang = ((h - 6) / 12) * Math.PI; const sunDir = new THREE.Vector3(Math.cos(ang) * 0.8, Math.sin(ang), -0.45).normalize();
    const moonDir = new THREE.Vector3(-Math.cos(ang) * 0.8, -Math.sin(ang), 0.35).normalize();
    const lightDir = sunDir.y > 0.05 ? sunDir : moonDir.y > 0 ? moonDir : new THREE.Vector3(0.3, 1, 0.2).normalize();
    this.sunDir = sunDir;
    // błyskawice
    if (this.cur.storm > 0.5) { this.nextBolt -= dt; if (this.nextBolt <= 0) { this.flash = 1; this.nextBolt = 6 + Math.random() * 14; setTimeout(() => this.onThunder && this.onThunder(), 400 + Math.random() * 1800); } }
    this.flash = Math.max(0, this.flash - dt * 3.5); const fl = this.flash > 0.5 || (this.flash > 0.2 && this.flash < 0.3) ? this.flash : 0;
    const U = this.uniforms; U.top.value.copy(top).lerp(new THREE.Color(0.8, 0.85, 1), fl * 0.6); U.horizon.value.copy(hor).lerp(new THREE.Color(0.8, 0.85, 1), fl * 0.5); U.sunDir.value.copy(sunDir); U.sunCol.value.copy(sunCol); U.night.value = night; U.cloud.value = this.cur.cloud; U.time.value = this.t; U.moonDir.value.copy(moonDir);
    U.cloudCol.value.setRGB(1, 1, 1).multiplyScalar(0.25 + (1 - night) * 0.75 * this.cur.light + 0.1).lerp(new THREE.Color(0.9, 0.6, 0.5), (1 - night) * clamp(1 - sunI / 1.4, 0, 1) * 0.5);
    this.mesh.position.copy(camPos);
    const L = this.cur.light; this.sunI = sunI * L;
    this.sun.intensity = (sunDir.y > 0.05 ? Math.max(0.12, sunI) * L : 0.45 * (0.6 + L * 0.4)) + fl * 2.5;
    this.sun.color.copy(sunDir.y > 0.05 ? sunCol : new THREE.Color(0.55, 0.62, 0.9));
    this.sun.position.copy(playerPos).addScaledVector(lightDir, 220); this.sun.target.position.copy(playerPos); this.sun.target.updateMatrixWorld();
    // przyciąganie do siatki texeli (stabilne cienie)
    this.hemi.intensity = amb * (0.7 + L * 0.5) + fl * 0.8; this.hemi.color.copy(top).lerp(new THREE.Color(1, 1, 1), 0.45 - night * 0.15); if (night > 0.5) this.hemi.color.lerp(new THREE.Color(0.55, 0.62, 0.9), night * 0.6); this.hemi.groundColor.setRGB(0.35, 0.32, 0.26).multiplyScalar(0.4 + (1 - night) * 0.6);
    this.scene.fog.color.copy(hor).lerp(top, 0.25); this.scene.fog.density = this.cur.fog * (1 + night * 0.4) * (this.settings.fogMul || 1);
    // deszcz
    const rainI = this.cur.rain; this.rain.visible = rainI > 0.02;
    if (this.rain.visible) {
      const pa = this.rain.geometry.attributes.position; const arr = pa.array; const n = Math.floor(this.rainN * rainI); const fall = 26 * dt; const sx = 1.5, sz = 0.5;
      for (let j = 0; j < this.rainN; j++) {
        let y = this.rainBase[j * 3 + 1] - fall; if (y < 0) y += 40; this.rainBase[j * 3 + 1] = y;
        const o = j * 6; if (j >= n) { arr[o] = arr[o + 3] = 0; arr[o + 1] = arr[o + 4] = -100; arr[o + 2] = arr[o + 5] = 0; continue; }
        const x = camPos.x + ((this.rainBase[j * 3] - camPos.x * 0.0) % 80), z = camPos.z + this.rainBase[j * 3 + 2]; const yy = camPos.y - 15 + y;
        arr[o] = camPos.x + this.rainBase[j * 3]; arr[o + 1] = yy; arr[o + 2] = z; arr[o + 3] = arr[o] - sx * 0.04; arr[o + 4] = yy - 0.7; arr[o + 5] = z - sz * 0.04;
      }
      pa.needsUpdate = true; this.rain.material.opacity = 0.2 + rainI * 0.25;
    }
  }
}
