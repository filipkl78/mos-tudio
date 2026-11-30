// Dźwięk proceduralny (WebAudio): silnik, syreny, strzały, deszcz, radio z generowaną muzyką
import { clamp, mulberry32 } from '../util.js';

export class AudioSys {
  constructor() { this.ctx = null; this.vol = { master: 0.8, sfx: 0.9, music: 0.55 }; this.ready = false; }
  init() {
    if (this.ctx) { if (this.ctx.state === 'suspended') this.ctx.resume(); return; }
    const AC = window.AudioContext || window.webkitAudioContext; if (!AC) return;
    const c = (this.ctx = new AC());
    this.master = c.createGain(); this.master.gain.value = this.vol.master; this.master.connect(c.destination);
    const comp = c.createDynamicsCompressor(); comp.threshold.value = -12; comp.ratio.value = 4; comp.connect(this.master);
    this.sfx = c.createGain(); this.sfx.gain.value = this.vol.sfx; this.sfx.connect(comp);
    this.music = c.createGain(); this.music.gain.value = this.vol.music; this.music.connect(comp);
    const len = c.sampleRate * 2; const nb = c.createBuffer(1, len, c.sampleRate); const d = nb.getChannelData(0); for (let i = 0; i < len; i++) d[i] = Math.random() * 2 - 1; this.noise = nb;
    // silnik
    this.eg = c.createGain(); this.eg.gain.value = 0; const ef = c.createBiquadFilter(); ef.type = 'lowpass'; ef.frequency.value = 900; ef.Q.value = 2; this.ef = ef;
    this.eo1 = c.createOscillator(); this.eo1.type = 'sawtooth'; this.eo2 = c.createOscillator(); this.eo2.type = 'square'; const g2 = c.createGain(); g2.gain.value = 0.35;
    this.eo1.connect(ef); this.eo2.connect(g2); g2.connect(ef); ef.connect(this.eg); this.eg.connect(this.sfx); this.eo1.start(); this.eo2.start();
    // syrena
    this.sg = c.createGain(); this.sg.gain.value = 0; this.so = c.createOscillator(); this.so.type = 'sawtooth'; const sf = c.createBiquadFilter(); sf.type = 'lowpass'; sf.frequency.value = 2200;
    this.lfo = c.createOscillator(); this.lfo.frequency.value = 0.35; const lg = c.createGain(); lg.gain.value = 380; this.lfo.connect(lg); lg.connect(this.so.frequency); this.so.frequency.value = 900;
    this.so.connect(sf); sf.connect(this.sg); this.sg.connect(this.sfx); this.so.start(); this.lfo.start();
    // deszcz
    this.rg = c.createGain(); this.rg.gain.value = 0; const rs = c.createBufferSource(); rs.buffer = this.noise; rs.loop = true; const rf = c.createBiquadFilter(); rf.type = 'bandpass'; rf.frequency.value = 3200; rf.Q.value = 0.4; rs.connect(rf); rf.connect(this.rg); this.rg.connect(this.sfx); rs.start();
    // klakson
    this.hg = c.createGain(); this.hg.gain.value = 0; for (const f of [392, 494]) { const o = c.createOscillator(); o.type = 'square'; o.frequency.value = f; o.connect(this.hg); o.start(); } const hf = c.createBiquadFilter(); hf.type = 'lowpass'; hf.frequency.value = 1800; this.hg.disconnect(); this.hg.connect(hf); hf.connect(this.sfx);
    this.radio = new Radio(this); this.ready = true;
  }
  setVolumes() { if (!this.ctx) return; this.master.gain.value = this.vol.master; this.sfx.gain.value = this.vol.sfx; this.music.gain.value = this.vol.music; }
  t() { return this.ctx.currentTime; }
  engine(active, rpm, throttle, snd = 1) {
    if (!this.ready) return; const t = this.t(); const base = 38 * snd + rpm * 120 * snd;
    this.eo1.frequency.setTargetAtTime(base, t, 0.05); this.eo2.frequency.setTargetAtTime(base * 0.5, t, 0.05); this.ef.frequency.setTargetAtTime(400 + rpm * 1400 + throttle * 600, t, 0.08);
    this.eg.gain.setTargetAtTime(active ? 0.06 + throttle * 0.08 + rpm * 0.04 : 0, t, 0.1);
  }
  siren(level, mode = 0) { if (!this.ready) return; const t = this.t(); this.sg.gain.setTargetAtTime(clamp(level, 0, 1) * 0.09, t, 0.15); this.lfo.frequency.setTargetAtTime(mode ? 3.2 : 0.4, t, 0.2); }
  rain(i) { if (!this.ready) return; this.rg.gain.setTargetAtTime(i * 0.22, this.t(), 0.5); }
  hornOn(on) { if (!this.ready) return; this.hg.gain.setTargetAtTime(on ? 0.12 : 0, this.t(), 0.02); }
  burst({ dur = 0.2, freq = 1200, q = 1, type = 'lowpass', vol = 0.5, decay = 0.15, delay = 0, pitchDrop = 0 } = {}) {
    if (!this.ready) return; const c = this.ctx; const t = this.t() + delay; const s = c.createBufferSource(); s.buffer = this.noise; s.playbackRate.value = 0.7 + Math.random() * 0.6;
    const f = c.createBiquadFilter(); f.type = type; f.frequency.setValueAtTime(freq, t); if (pitchDrop) f.frequency.exponentialRampToValueAtTime(Math.max(40, freq * pitchDrop), t + dur); f.Q.value = q;
    const g = c.createGain(); g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(0.001, t + decay + dur);
    s.connect(f); f.connect(g); g.connect(this.sfx); s.start(t, Math.random()); s.stop(t + dur + decay + 0.05);
  }
  tone(freq, dur, { type = 'sine', vol = 0.2, delay = 0, slide = 0 } = {}) {
    if (!this.ready) return; const c = this.ctx; const t = this.t() + delay; const o = c.createOscillator(); o.type = type; o.frequency.setValueAtTime(freq, t); if (slide) o.frequency.exponentialRampToValueAtTime(freq * slide, t + dur);
    const g = c.createGain(); g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(vol, t + 0.01); g.gain.exponentialRampToValueAtTime(0.0001, t + dur); o.connect(g); g.connect(this.sfx); o.start(t); o.stop(t + dur + 0.05);
  }
  falloff(d, r = 60) { return clamp(1 - d / r, 0, 1) ** 1.5; }
  shot(kind, d = 0) { const v = this.falloff(d, 160); if (v <= 0.01) return; if (kind === 'shotgun') this.burst({ dur: 0.08, freq: 900, vol: 1.0 * v, decay: 0.35, pitchDrop: 0.3 }); else if (kind === 'smg') this.burst({ dur: 0.04, freq: 2200, vol: 0.6 * v, decay: 0.08, pitchDrop: 0.4 }); else this.burst({ dur: 0.05, freq: 1800, vol: 0.85 * v, decay: 0.18, pitchDrop: 0.35 }); }
  explosion(d = 0) { const v = this.falloff(d, 300); this.burst({ dur: 0.6, freq: 500, vol: 1.2 * v, decay: 1.4, pitchDrop: 0.15 }); this.burst({ dur: 0.1, freq: 3000, vol: 0.6 * v, decay: 0.3 }); }
  thunder() { this.burst({ dur: 1.5, freq: 260, vol: 0.9, decay: 2.5, pitchDrop: 0.3 }); }
  punch(d = 0) { const v = this.falloff(d, 30); this.burst({ dur: 0.03, freq: 400, vol: 0.7 * v, decay: 0.08 }); }
  crash(i, d = 0) { const v = this.falloff(d, 80) * clamp(i / 20, 0.2, 1); this.burst({ dur: 0.12, freq: 1400, vol: 0.9 * v, decay: 0.4, pitchDrop: 0.3 }); this.burst({ dur: 0.2, freq: 5000, type: 'highpass', vol: 0.25 * v, decay: 0.4, delay: 0.03 }); }
  step() { this.burst({ dur: 0.02, freq: 700, vol: 0.05, decay: 0.04 }); }
  pickup() { this.tone(880, 0.12, { type: 'triangle', vol: 0.18 }); this.tone(1320, 0.18, { type: 'triangle', vol: 0.16, delay: 0.08 }); }
  money() { for (let i = 0; i < 3; i++) this.tone(1200 + i * 300, 0.08, { type: 'square', vol: 0.06, delay: i * 0.06 }); }
  beep() { this.tone(660, 0.09, { type: 'sine', vol: 0.12 }); }
  error() { this.tone(220, 0.25, { type: 'square', vol: 0.08 }); }
  passJingle() { const n = [523, 659, 784, 1047, 784, 1047]; n.forEach((f, i) => this.tone(f, i === n.length - 1 ? 0.6 : 0.14, { type: 'triangle', vol: 0.18, delay: i * 0.12 })); }
  failJingle() { [392, 349, 311, 262].forEach((f, i) => this.tone(f, 0.3, { type: 'sawtooth', vol: 0.07, delay: i * 0.2 })); }
  wanted() { this.tone(988, 0.08, { vol: 0.1 }); this.tone(740, 0.12, { vol: 0.1, delay: 0.1 }); }
  alarm(d) { const v = this.falloff(d, 70); if (v > 0) for (let i = 0; i < 4; i++) this.tone(i % 2 ? 700 : 950, 0.18, { type: 'square', vol: 0.06 * v, delay: i * 0.2 }); }
  scream(d) { const v = this.falloff(d, 40); if (v > 0) this.tone(700 + Math.random() * 400, 0.5, { type: 'sawtooth', vol: 0.03 * v, slide: 0.7 }); }
  camera() { this.burst({ dur: 0.02, freq: 6000, type: 'highpass', vol: 0.3, decay: 0.05 }); this.tone(1800, 0.05, { vol: 0.05, delay: 0.06 }); }
}

// ---------------- Radio ----------------
export const STATIONS = [
  { id: 'off', name: 'Radio wyłączone' },
  { id: 'disco', name: 'Radio Wołczyn FM', desc: 'Disco hity Opolszczyzny', bpm: 128 },
  { id: 'rock', name: 'Opolska Fala Rock', desc: 'Gitary z prowincji', bpm: 140 },
  { id: 'chill', name: 'Radio Stobrawa', desc: 'Spokojne brzmienia znad rzeki', bpm: 84 },
];
const SCALE_MAJ = [0, 2, 4, 5, 7, 9, 11], SCALE_MIN = [0, 2, 3, 5, 7, 8, 10];
const mtof = (m) => 440 * Math.pow(2, (m - 69) / 12);
class Radio {
  constructor(a) { this.a = a; this.station = 0; this.on = false; this.next = 0; this.step = 0; this.timer = null; this.out = null; this.song = 0; }
  setStation(i) {
    this.station = i; this.step = 0; this.song = Math.floor(Math.random() * 1000); this.compose();
    if (this.out) { const o = this.out; const t = this.a.t(); o.gain.setTargetAtTime(0, t, 0.05); setTimeout(() => o.disconnect(), 400); }
    const c = this.a.ctx; this.out = c.createGain(); this.out.gain.value = 0.5; const f = c.createBiquadFilter(); f.type = 'highpass'; f.frequency.value = 60; this.out.connect(f); f.connect(this.a.music);
    if (STATIONS[i].id === 'off') this.stop(); else this.start();
  }
  compose() {
    const st = STATIONS[this.station]; const r = mulberry32(this.song * 31 + this.station); this.r = r;
    const key = 57 + Math.floor(r() * 7); this.key = key; const minor = st.id === 'rock' ? r() < 0.7 : st.id === 'chill' ? r() < 0.5 : false; this.scale = minor ? SCALE_MIN : SCALE_MAJ;
    const progs = minor ? [[0, 5, 2, 6], [0, 3, 4, 0], [0, 6, 5, 4]] : [[0, 4, 5, 3], [0, 5, 3, 4], [0, 3, 0, 4], [5, 3, 0, 4]]; this.prog = progs[Math.floor(r() * progs.length)];
    // motyw melodyczny 2 takty (16 kroków ósemkowych)
    const mel = []; let deg = 4 + Math.floor(r() * 3);
    for (let i = 0; i < 16; i++) { if (r() < 0.28) { mel.push(null); continue; } deg += Math.floor(r() * 5) - 2; deg = clamp(deg, 0, 11); mel.push(deg); }
    this.mel = mel; this.mel2 = mel.map((d, i) => (d == null ? null : i > 10 ? clamp(d + (r() < 0.5 ? 1 : -1), 0, 11) : d));
  }
  start() { this.stop(); this.next = this.a.t() + 0.1; this.timer = setInterval(() => this.tick(), 50); this.on = true; }
  stop() { if (this.timer) clearInterval(this.timer); this.timer = null; this.on = false; }
  setVolume(v) { if (this.out) this.out.gain.setTargetAtTime(v * 0.5, this.a.t(), 0.2); }
  note(m, t, dur, type, vol, opt = {}) {
    const c = this.a.ctx; const o = c.createOscillator(); o.type = type; o.frequency.value = mtof(m); if (opt.detune) o.detune.value = opt.detune;
    const g = c.createGain(); g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(vol, t + (opt.att || 0.008)); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    let node = o; if (opt.lp) { const f = c.createBiquadFilter(); f.type = 'lowpass'; f.frequency.value = opt.lp; o.connect(f); node = f; }
    if (opt.dist) { const ws = c.createWaveShaper(); const k = 40, n = 256, cv = new Float32Array(n); for (let i = 0; i < n; i++) { const x = (i * 2) / n - 1; cv[i] = ((3 + k) * x * 20 * (Math.PI / 180)) / (Math.PI + k * Math.abs(x)); } ws.curve = cv; node.connect(ws); node = ws; }
    node.connect(g); g.connect(this.out); o.start(t); o.stop(t + dur + 0.05);
  }
  drum(kind, t, vol) {
    const c = this.a.ctx;
    if (kind === 'kick') { const o = c.createOscillator(); o.frequency.setValueAtTime(150, t); o.frequency.exponentialRampToValueAtTime(45, t + 0.12); const g = c.createGain(); g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(0.001, t + 0.25); o.connect(g); g.connect(this.out); o.start(t); o.stop(t + 0.3); return; }
    const s = c.createBufferSource(); s.buffer = this.a.noise; const f = c.createBiquadFilter(); f.type = kind === 'hat' ? 'highpass' : 'bandpass'; f.frequency.value = kind === 'hat' ? 7000 : 1800; const g = c.createGain(); const d = kind === 'hat' ? 0.04 : 0.15; g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(0.001, t + d); s.connect(f); f.connect(g); g.connect(this.out); s.start(t, Math.random()); s.stop(t + d + 0.02);
  }
  deg2m(deg, oct = 0) { const sc = this.scale; const o = Math.floor(deg / 7); return this.key + sc[((deg % 7) + 7) % 7] + 12 * (o + oct); }
  tick() {
    const st = STATIONS[this.station]; if (!st.bpm) return; const spb = 60 / st.bpm / 2; // ósemki
    while (this.next < this.a.t() + 0.25) {
      const t = this.next; const s = this.step; const bar = Math.floor(s / 8) % 4; const chord = this.prog[bar]; const beat = s % 8;
      if (st.id === 'disco') {
        if (beat % 2 === 0) this.drum('kick', t, 0.7); if (beat % 2 === 1) this.drum('hat', t, 0.18); if (beat === 2 || beat === 6) this.drum('snare', t, 0.25);
        if (beat % 2 === 1) this.note(this.deg2m(chord, -2), t, spb * 0.9, 'square', 0.09, { lp: 900 }); else this.note(this.deg2m(chord, -3), t, spb * 0.9, 'square', 0.07, { lp: 600 });
        if (beat % 2 === 1) for (const dd of [0, 2, 4]) this.note(this.deg2m(chord + dd, 0), t, spb * 0.8, 'sawtooth', 0.025, { lp: 2200 });
        const mel = Math.floor(s / 16) % 2 ? this.mel2 : this.mel; const md = mel[s % 16]; if (md != null && Math.floor(s / 32) % 4 !== 0) this.note(this.deg2m(md + chord % 2, 1), t, spb * 1.6, 'square', 0.05, { lp: 3500, detune: 6 });
      } else if (st.id === 'rock') {
        if (beat === 0 || beat === 3 || beat === 5) this.drum('kick', t, 0.8); if (beat === 2 || beat === 6) this.drum('snare', t, 0.45); this.drum('hat', t, 0.1);
        const root = this.deg2m(chord, -1); this.note(root, t, spb * 0.95, 'sawtooth', 0.07, { dist: true, lp: 3000 }); this.note(root + 7, t, spb * 0.95, 'sawtooth', 0.05, { dist: true, lp: 3000 });
        this.note(this.deg2m(chord, -2), t, spb * 0.9, 'triangle', 0.12);
        const md = this.mel[s % 16]; if (md != null && Math.floor(s / 64) % 2 === 1) this.note(this.deg2m(md, 1), t, spb * 1.8, 'sawtooth', 0.04, { lp: 2500, dist: true });
      } else if (st.id === 'chill') {
        if (beat === 0) this.drum('kick', t, 0.35); if (beat === 4) this.drum('snare', t, 0.12); if (beat % 2) this.drum('hat', t, 0.05);
        if (beat === 0) for (const dd of [0, 2, 4, 6]) this.note(this.deg2m(chord + dd, -1), t, spb * 7.5, 'triangle', 0.035, { att: 0.3 });
        const md = this.mel[s % 16]; if (md != null && s % 2 === 0) this.note(this.deg2m(md, 0), t, spb * 3, 'sine', 0.06, { att: 0.02 });
        if (beat === 0) this.note(this.deg2m(chord, -2), t, spb * 7, 'sine', 0.12);
      }
      this.next += spb; this.step++;
      if (this.step % 256 === 0) { this.song++; this.compose(); }
    }
  }
}
