// three.js renderer for parts exported by export.luau.
//   viewer.html?mode=sheet&file=out/models.json&group=animals_w1
//   viewer.html?mode=world&file=out/world1.json&shot=hub&w=1600&h=900
import * as THREE from 'three';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';

let envTex = null;
function environment(renderer) {
  if (!envTex) envTex = new THREE.PMREMGenerator(renderer).fromScene(new RoomEnvironment(), 0.04).texture;
  return envTex;
}

const params = new URLSearchParams(location.search);
const arr = (x) => (Array.isArray(x) ? x : []);
const wrap = document.getElementById('wrap');

// ---------------------------------------------------------------------------------------
// Geometry (unit-sized, scaled per instance)
// ---------------------------------------------------------------------------------------
function wedgeGeometry() {
  // Roblox WedgePart: full bottom, vertical face at the back (+Z), slope rising from front-bottom to back-top
  const A = [-0.5, -0.5, -0.5], B = [0.5, -0.5, -0.5], C = [0.5, -0.5, 0.5], D = [-0.5, -0.5, 0.5];
  const E = [-0.5, 0.5, 0.5], F = [0.5, 0.5, 0.5];
  const tris = [
    [A, C, B], [A, D, C],            // bottom
    [D, F, C], [D, E, F],            // back (+Z)
    [A, B, F], [A, F, E],            // slope
    [A, E, D], [B, C, F],            // sides
  ];
  const pos = [];
  // listed clockwise when seen from outside -> emit as [a, c, b] (three.js front faces are CCW)
  for (const t of tris) for (const v of [t[0], t[2], t[1]]) pos.push(...v);
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.computeVertexNormals();
  const uv = new Float32Array((pos.length / 3) * 2);
  g.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
  return g;
}

const GEOMS = {
  0: new THREE.BoxGeometry(1, 1, 1),
  1: new THREE.SphereGeometry(0.5, 24, 16),
  2: new THREE.CylinderGeometry(0.5, 0.5, 1, 28).rotateZ(Math.PI / 2),
  3: wedgeGeometry(),
  4: wedgeGeometry(),
  5: new THREE.SphereGeometry(0.5, 24, 16),
};

// ---------------------------------------------------------------------------------------
// Materials: procedural textures sampled triplanar in world space (like Roblox's tiling)
// ---------------------------------------------------------------------------------------
function noiseTexture(kind) {
  const N = 128;
  const c = document.createElement('canvas');
  c.width = c.height = N;
  const g = c.getContext('2d');
  const img = g.createImageData(N, N);
  let seed = 1234;
  const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
    let v = 1;
    const r = rnd();
    switch (kind) {
      case 'Grass': case 'LeafyGrass': v = 0.86 + r * 0.2 + (((x * 7 + y * 3) % 11) < 2 ? -0.08 : 0); break;
      case 'Sand': case 'Salt': v = 0.9 + r * 0.14; break;
      case 'Snow': case 'Glacier': v = 0.95 + r * 0.06; break;
      case 'Ice': v = 0.93 + 0.07 * Math.sin((x + y) * 0.2) + r * 0.03; break;
      case 'Wood': case 'WoodPlanks': {
        const plank = (y % 32) < 2 ? 0.7 : 1;
        v = plank * (0.88 + 0.08 * Math.sin(x * 0.35 + Math.sin(y * 0.2) * 3) + r * 0.05); break;
      }
      case 'Brick': {
        const row = Math.floor(y / 16), off = (row % 2) * 16;
        const mortar = (y % 16) < 2 || ((x + off) % 32) < 2;
        v = mortar ? 0.75 : 0.92 + r * 0.1; break;
      }
      case 'Cobblestone': case 'Pebble': {
        const cx = Math.sin(x * 0.19) * Math.sin(y * 0.21);
        v = 0.82 + Math.abs(cx) * 0.2 + r * 0.06; break;
      }
      case 'Slate': case 'Rock': case 'Basalt': case 'Limestone': case 'Granite': case 'CrackedLava':
        v = 0.8 + 0.12 * Math.sin(x * 0.11 + y * 0.07) * Math.sin(y * 0.13) + r * 0.12; break;
      case 'Concrete': case 'Pavement': case 'Asphalt': case 'Ground': case 'Mud':
        v = 0.88 + r * 0.12; break;
      case 'Marble': v = 0.92 + 0.08 * Math.sin(x * 0.08 + Math.sin(y * 0.1) * 4); break;
      case 'DiamondPlate': v = ((x % 16 < 8) === (y % 16 < 8)) ? 1 : 0.88; break;
      case 'Fabric': v = 0.9 + ((x + y) % 4 < 2 ? 0.06 : 0) + r * 0.04; break;
      default: v = 1;
    }
    const k = Math.max(0, Math.min(255, v * 255));
    const i = (y * N + x) * 4;
    img.data[i] = img.data[i + 1] = img.data[i + 2] = k;
    img.data[i + 3] = 255;
  }
  g.putImageData(img, 0, 0);
  const tex = new THREE.CanvasTexture(c);
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

const TEXTURED = new Set(['Grass', 'LeafyGrass', 'Sand', 'Salt', 'Snow', 'Glacier', 'Ice', 'Wood', 'WoodPlanks', 'Brick',
  'Cobblestone', 'Pebble', 'Slate', 'Rock', 'Basalt', 'Limestone', 'Granite', 'CrackedLava', 'Concrete', 'Pavement',
  'Asphalt', 'Ground', 'Mud', 'Marble', 'DiamondPlate', 'Fabric']);

function triplanar(mat, tile) {
  mat.onBeforeCompile = (shader) => {
    shader.uniforms.uTile = { value: tile };
    shader.vertexShader = shader.vertexShader
      .replace('#include <common>', '#include <common>\nvarying vec3 vWPos;\nvarying vec3 vWNrm;')
      .replace('#include <begin_vertex>', `#include <begin_vertex>
        #ifdef USE_INSTANCING
          vec4 wp = modelMatrix * instanceMatrix * vec4(transformed, 1.0);
          vWNrm = normalize(mat3(modelMatrix * instanceMatrix) * objectNormal);
        #else
          vec4 wp = modelMatrix * vec4(transformed, 1.0);
          vWNrm = normalize(mat3(modelMatrix) * objectNormal);
        #endif
        vWPos = wp.xyz;`);
    shader.fragmentShader = shader.fragmentShader
      .replace('#include <common>', '#include <common>\nvarying vec3 vWPos;\nvarying vec3 vWNrm;\nuniform float uTile;')
      .replace('#include <map_fragment>', `
        vec3 tw = abs(normalize(vWNrm)); tw = tw / (tw.x + tw.y + tw.z);
        vec4 tX = texture2D(map, vWPos.zy / uTile);
        vec4 tY = texture2D(map, vWPos.xz / uTile);
        vec4 tZ = texture2D(map, vWPos.xy / uTile);
        diffuseColor *= tX * tw.x + tY * tw.y + tZ * tw.z;`);
  };
  mat.customProgramCacheKey = () => 'tri' + tile;
}

const matCache = new Map();
function materialFor(name, transparency, reflectance) {
  const tb = Math.round(transparency * 10) / 10;
  const key = name + '|' + tb + '|' + (reflectance > 0.05 ? 1 : 0);
  if (matCache.has(key)) return matCache.get(key);
  let m;
  const opacity = 1 - tb;
  if (name === 'Neon') {
    m = new THREE.MeshBasicMaterial({ color: 0xffffff });
    m.userData.neon = true;
  } else if (name === 'Glass') {
    m = new THREE.MeshPhysicalMaterial({ color: 0xffffff, roughness: 0.05, metalness: 0, clearcoat: 1, transparent: true, opacity: Math.max(0.15, opacity * 0.85) });
  } else if (name === 'ForceField') {
    m = new THREE.MeshBasicMaterial({ color: 0xffffff, transparent: true, opacity: 0.35, blending: THREE.AdditiveBlending, depthWrite: false });
  } else {
    let rough = 0.62, metal = 0;
    if (name === 'SmoothPlastic') rough = 0.45;
    if (name === 'Metal' || name === 'DiamondPlate' || name === 'CorrodedMetal') { rough = 0.35; metal = 0.65; }
    if (name === 'Foil') { rough = 0.22; metal = 0.85; }
    if (name === 'Ice' || name === 'Glacier') rough = 0.2;
    if (TEXTURED.has(name) && name !== 'Ice') rough = 0.92;
    if (reflectance > 0.05) { rough = Math.min(rough, 0.3); metal = Math.max(metal, 0.4); }
    m = new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: rough, metalness: metal });
    if (TEXTURED.has(name)) {
      m.map = noiseTexture(name);
      triplanar(m, name === 'Brick' ? 6 : name.includes('Wood') ? 8 : 10);
    }
  }
  if (tb > 0 && name !== 'Glass' && name !== 'ForceField') {
    m.transparent = true;
    m.opacity = opacity;
    m.depthWrite = tb < 0.5;
  }
  matCache.set(key, m);
  return m;
}

// ---------------------------------------------------------------------------------------
// Build a group of instanced meshes from part records
// ---------------------------------------------------------------------------------------
const tmpM = new THREE.Matrix4();
const tmpC = new THREE.Color();

function partMatrix(p, out) {
  let [kind, sx, sy, sz, x, y, z, a, b, c, d, e, f, g, h, i] = p;
  if (kind === 1) { const m = Math.min(sx, sy, sz); sx = sy = sz = m; }
  if (kind === 2) { const m = Math.min(sy, sz); sy = sz = m; }
  out.set(a * sx, b * sy, c * sz, x, d * sx, e * sy, f * sz, y, g * sx, h * sy, i * sz, z, 0, 0, 0, 1);
  return out;
}

function buildParts(parts, materials, opts = {}) {
  const group = new THREE.Group();
  const buckets = new Map();
  for (const p of parts) {
    const key = p[0] + '|' + p[17] + '|' + (Math.round(p[18] * 10) / 10) + '|' + (p[19] > 0.05 ? 1 : 0);
    let bk = buckets.get(key);
    if (!bk) { bk = []; buckets.set(key, bk); }
    bk.push(p);
  }
  for (const [, list] of buckets) {
    const p0 = list[0];
    const matName = materials[p0[17]];
    const mat = materialFor(matName, p0[18], p0[19]);
    const mesh = new THREE.InstancedMesh(GEOMS[p0[0]], mat, list.length);
    list.forEach((p, k) => {
      mesh.setMatrixAt(k, partMatrix(p, tmpM));
      tmpC.setHex(p[16], THREE.SRGBColorSpace);
      if (mat.userData.neon) tmpC.multiplyScalar(opts.neonBoost || 1.6);
      mesh.setColorAt(k, tmpC);
    });
    mesh.instanceMatrix.needsUpdate = true;
    if (mesh.instanceColor) mesh.instanceColor.needsUpdate = true;
    mesh.castShadow = !mat.transparent && !mat.userData.neon && opts.shadows !== false;
    mesh.receiveShadow = !mat.userData.neon;
    mesh.computeBoundingSphere();
    mesh.frustumCulled = false;
    group.add(mesh);
  }
  return group;
}

function bounds(parts) {
  const box = new THREE.Box3();
  const v = new THREE.Vector3();
  for (const p of parts) {
    const r = Math.hypot(p[1], p[2], p[3]) / 2;
    v.set(p[4], p[5], p[6]);
    box.expandByPoint(v.clone().addScalar(r));
    box.expandByPoint(v.clone().addScalar(-r));
  }
  return box;
}

function exactBounds(parts) {
  // tight bounds from the 8 corners of every part
  const box = new THREE.Box3();
  const v = new THREE.Vector3();
  for (const p of parts) {
    partMatrix(p, tmpM);
    for (const cx of [-0.5, 0.5]) for (const cy of [-0.5, 0.5]) for (const cz of [-0.5, 0.5]) {
      v.set(cx, cy, cz).applyMatrix4(tmpM);
      box.expandByPoint(v);
    }
  }
  return box;
}

// ---------------------------------------------------------------------------------------
// Text on parts (SurfaceGui) and billboards
// ---------------------------------------------------------------------------------------
const hexCss = (n) => '#' + n.toString(16).padStart(6, '0');
const FACE = {
  Front: { n: [0, 0, -1], r: [-1, 0, 0], u: [0, 1, 0], w: 0, h: 1 },
  Back: { n: [0, 0, 1], r: [1, 0, 0], u: [0, 1, 0], w: 0, h: 1 },
  Right: { n: [1, 0, 0], r: [0, 0, -1], u: [0, 1, 0], w: 2, h: 1 },
  Left: { n: [-1, 0, 0], r: [0, 0, 1], u: [0, 1, 0], w: 2, h: 1 },
  Top: { n: [0, 1, 0], r: [1, 0, 0], u: [0, 0, -1], w: 0, h: 2 },
  Bottom: { n: [0, -1, 0], r: [1, 0, 0], u: [0, 0, 1], w: 0, h: 2 },
};

function fitText(ctx, text, W, H, font) {
  let size = H;
  const lines = String(text).split('\n');
  for (; size > 6; size -= 2) {
    ctx.font = `${size}px ${font}`;
    const widest = Math.max(...lines.map((l) => ctx.measureText(l).width));
    if (widest <= W && size * 1.1 * lines.length <= H) break;
  }
  return { size, lines };
}

function surfaceTexts(texts, parts, scene) {
  for (const t of texts) {
    const p = parts[t.part];
    if (!p) continue;
    const F = FACE[t.face];
    const size = [p[1], p[2], p[3]];
    const fw = size[F.w], fh = size[F.h];
    const ppm = Math.min(t.ppm || 20, 40);
    const W = Math.max(8, Math.min(2048, Math.round(fw * ppm))), H = Math.max(8, Math.min(2048, Math.round(fh * ppm)));
    const c = document.createElement('canvas');
    c.width = W; c.height = H;
    const ctx = c.getContext('2d');
    if (t.bg !== undefined && t.bg !== null) { ctx.fillStyle = hexCss(t.bg); ctx.fillRect(0, 0, W, H); }
    const font = '"Fredoka One", "DejaVu Sans", sans-serif';
    if (Array.isArray(t.lines)) {
      // stacked list (UIListLayout): each label takes h * height
      let y = 0;
      for (const line of t.lines) {
        const lh = Math.max(4, (line.h || 0.1) * H);
        if (line.bg !== undefined && line.bg !== null) { ctx.fillStyle = hexCss(line.bg); ctx.globalAlpha = 0.25; ctx.fillRect(0, y, W, lh); ctx.globalAlpha = 1; }
        const fsz = Math.floor(lh * 0.8);
        ctx.font = `${fsz}px ${font}`;
        ctx.textBaseline = 'middle';
        ctx.textAlign = line.left ? 'left' : 'center';
        ctx.lineWidth = Math.max(2, fsz * 0.1);
        ctx.strokeStyle = '#14141e';
        const tx = line.left ? W * 0.03 : W / 2;
        ctx.strokeText(line.text, tx, y + lh / 2);
        ctx.fillStyle = hexCss(line.color);
        ctx.fillText(line.text, tx, y + lh / 2);
        y += lh + 4;
      }
    } else {
    const { size: fs, lines } = fitText(ctx, t.text, W * 0.9, H, font);
    ctx.font = `${fs}px ${font}`;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    lines.forEach((line, k) => {
      const y = H / 2 + (k - (lines.length - 1) / 2) * fs * 1.1;
      if (t.stroke !== undefined && t.stroke !== null) {
        ctx.lineWidth = Math.max(2, fs * 0.12);
        ctx.strokeStyle = hexCss(t.stroke);
        ctx.strokeText(line, W / 2, y);
      }
      ctx.fillStyle = hexCss(t.color);
      ctx.fillText(line, W / 2, y);
    });
    }
    const tex = new THREE.CanvasTexture(c);
    tex.colorSpace = THREE.SRGBColorSpace;
    const mat = new THREE.MeshBasicMaterial({ map: tex, transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2 });
    const plane = new THREE.Mesh(new THREE.PlaneGeometry(fw, fh), mat);
    // orient: plane +X -> face right, +Y -> face up, +Z -> normal (in part space)
    const rot = new THREE.Matrix4().makeBasis(new THREE.Vector3(...F.r), new THREE.Vector3(...F.u), new THREE.Vector3(...F.n));
    const off = new THREE.Vector3(...F.n).multiplyScalar(size[F.n[0] !== 0 ? 0 : F.n[1] !== 0 ? 1 : 2] / 2 + 0.02);
    const local = new THREE.Matrix4().makeTranslation(off.x, off.y, off.z).multiply(rot);
    const pm = new THREE.Matrix4().set(p[7], p[8], p[9], p[4], p[10], p[11], p[12], p[5], p[13], p[14], p[15], p[6], 0, 0, 0, 1);
    plane.matrixAutoUpdate = false;
    plane.matrix.copy(pm.multiply(local));
    scene.add(plane);
  }
}

function placeBoards(boards, camera, W, H, layer) {
  const v = new THREE.Vector3();
  for (const b of boards) {
    v.set(...b.pos);
    const dist = v.distanceTo(camera.position);
    if (dist > (b.maxDist || 1e9)) continue;
    v.project(camera);
    if (v.z > 1 || v.z < -1 || Math.abs(v.x) > 1.1 || Math.abs(v.y) > 1.1) continue;
    let bw = b.px[0], bh = b.px[1];
    if (b.studs[0] > 0) {
      const ppu = H / (2 * Math.tan((camera.fov * Math.PI) / 360) * dist);
      bw += b.studs[0] * ppu; bh += b.studs[1] * ppu;
    }
    const el = document.createElement('div');
    el.className = 'board';
    el.style.left = ((v.x + 1) / 2) * W + 'px';
    el.style.top = ((1 - v.y) / 2) * H + 'px';
    el.style.width = bw + 'px';
    el.style.height = bh + 'px';
    for (const line of b.lines) {
      const d = document.createElement('div');
      const lh = Math.max(6, bh * (line.h || 0.33));
      d.style.height = lh + 'px';
      d.style.fontSize = Math.min(lh * 0.82, (bw / Math.max(4, line.text.length)) * 1.7) + 'px';
      d.style.color = hexCss(line.color);
      d.textContent = line.text;
      el.appendChild(d);
    }
    layer.appendChild(el);
  }
}

// ---------------------------------------------------------------------------------------
// Lighting helpers
// ---------------------------------------------------------------------------------------
function sunDirection(clock) {
  const a = ((clock - 6) / 12) * Math.PI; // 0 sunrise, pi/2 noon
  const day = clock >= 6 && clock <= 18;
  const el = day ? Math.max(0.25, Math.sin(a)) : 0.55;
  const az = day ? Math.cos(a) : 0.4;
  return new THREE.Vector3(az * 0.8 + 0.25, el, 0.45).normalize();
}

function skyTexture(top, bottom) {
  const c = document.createElement('canvas');
  c.width = 2; c.height = 256;
  const g = c.getContext('2d');
  const grad = g.createLinearGradient(0, 0, 0, 256);
  grad.addColorStop(0, top);
  grad.addColorStop(0.55, bottom);
  grad.addColorStop(1, bottom);
  g.fillStyle = grad;
  g.fillRect(0, 0, 2, 256);
  const t = new THREE.CanvasTexture(c);
  t.colorSpace = THREE.SRGBColorSpace;
  return t;
}

// ---------------------------------------------------------------------------------------
// Modes
// ---------------------------------------------------------------------------------------
async function load(file) {
  const r = await fetch('/' + file);
  return r.json();
}

async function sheet() {
  const data = await load(params.get('file') || 'out/models.json');
  const grp = data.groups.find((g) => g.id === params.get('group')) || data.groups[0];
  const items = grp.items;
  const cols = Number(params.get('cols') || (items.length > 30 ? 8 : 6));
  const cw = Number(params.get('cell') || 260), ch = cw + 40, top = 40;
  const rows = Math.ceil(items.length / cols);
  const W = cols * cw, H = top + rows * ch;
  const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
  renderer.setPixelRatio(1);
  renderer.setSize(W, H);
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.05;
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  renderer.setScissorTest(true);
  wrap.appendChild(renderer.domElement);
  const title = document.createElement('div');
  title.className = 'title';
  title.textContent = grp.title + ` (${items.length})`;
  wrap.appendChild(title);
  renderer.setClearColor(0x12151f);
  renderer.setScissor(0, H - top, W, top);
  renderer.setViewport(0, H - top, W, top);
  renderer.clear();
  const view = new THREE.Vector3(...(params.get('view') || '0.62,0.42,-1').split(',').map(Number)).normalize();
  items.forEach((item, idx) => {
    const col = idx % cols, row = Math.floor(idx / cols);
    const x = col * cw, yTop = top + row * ch;
    const scene = new THREE.Scene();
    scene.background = new THREE.Color((col + row) % 2 ? 0x2a3142 : 0x262c3b);
    scene.environment = environment(renderer);
    scene.environmentIntensity = 0.35;
    const model = buildParts(arr(item.parts), data.materials);
    scene.add(model);
    const box = exactBounds(item.parts);
    const centre = box.getCenter(new THREE.Vector3());
    const size = box.getSize(new THREE.Vector3());
    const radius = Math.max(size.length() / 2, 0.3);
    // ground disc at the lowest point
    const ground = new THREE.Mesh(new THREE.CircleGeometry(radius * 1.4, 40).rotateX(-Math.PI / 2),
      new THREE.MeshStandardMaterial({ color: 0x8a93a8, roughness: 0.9 }));
    ground.position.set(centre.x, box.min.y - 0.01, centre.z);
    ground.receiveShadow = true;
    scene.add(ground);
    scene.add(new THREE.HemisphereLight(0xdfe8ff, 0x4a4438, 1.2));
    const sun = new THREE.DirectionalLight(0xffffff, 2.2);
    sun.position.copy(centre).add(new THREE.Vector3(0.5, 1, -0.35).multiplyScalar(radius * 4));
    sun.target.position.copy(centre);
    sun.castShadow = true;
    sun.shadow.mapSize.set(1024, 1024);
    const sc = sun.shadow.camera;
    sc.left = sc.bottom = -radius * 1.6; sc.right = sc.top = radius * 1.6; sc.near = 0.1; sc.far = radius * 10;
    sun.shadow.bias = -0.0005;
    scene.add(sun, sun.target);
    for (const l of arr(item.lights)) {
      const pl = new THREE.PointLight(new THREE.Color().setHex(l[3], THREE.SRGBColorSpace), l[5] * 2, l[4] * 1.5, 1.5);
      pl.position.set(l[0], l[1], l[2]);
      scene.add(pl);
    }
    const cam = new THREE.PerspectiveCamera(30, cw / cw, 0.05, 1000);
    const dist = radius / Math.sin((30 * Math.PI) / 360) * 1.02;
    cam.position.copy(centre).addScaledVector(view, dist);
    cam.lookAt(centre);
    const vy = H - (yTop + cw);
    renderer.setScissor(x, vy, cw, cw);
    renderer.setViewport(x, vy, cw, cw);
    renderer.render(scene, cam);
    // label area
    renderer.setScissor(x, H - (yTop + ch), cw, ch - cw);
    renderer.setViewport(x, H - (yTop + ch), cw, ch - cw);
    renderer.setClearColor(0x171b26);
    renderer.clear();
    const label = document.createElement('div');
    label.className = 'label';
    label.style.left = x + 'px';
    label.style.top = yTop + cw + 3 + 'px';
    label.style.width = cw + 'px';
    label.innerHTML = `<span style="color:${item.color || '#fff'}">${item.name}</span><small>${item.sub || ''} · ${item.parts.length} parts · ${size.x.toFixed(1)}×${size.y.toFixed(1)}×${size.z.toFixed(1)}</small>`;
    wrap.appendChild(label);
  });
  wrap.style.width = W + 'px';
  wrap.style.height = H + 'px';
  document.title = 'ready';
  window.__ready = { width: W, height: H };
}

async function world() {
  const data = await load(params.get('file') || 'out/world1.json');
  const W = Number(params.get('w') || 1600), H = Number(params.get('h') || 900);
  const shot = data.shots.find((s) => s.name === params.get('shot')) || data.shots[0];
  const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
  renderer.setPixelRatio(1);
  renderer.setSize(W, H);
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 0.92;
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  wrap.appendChild(renderer.domElement);
  wrap.style.width = W + 'px';
  wrap.style.height = H + 'px';
  const L = data.lighting;
  const scene = new THREE.Scene();
  scene.environment = environment(renderer);
  scene.environmentIntensity = 0.18;
  const skyCol = new THREE.Color(L.sky);
  const horizon = new THREE.Color(L.fog).lerp(new THREE.Color(L.atmosphere), 0.4);
  scene.background = skyTexture('#' + skyCol.getHexString(), '#' + horizon.getHexString());
  scene.fog = new THREE.Fog(horizon, Math.min(400, L.fogEnd * 0.2), L.fogEnd * (1.1 - Math.min(0.5, L.density)));
  const model = buildParts(data.parts, data.materials, { neonBoost: 2.6 });
  scene.add(model);
  surfaceTexts(arr(data.texts), data.parts, scene);
  const hemi = new THREE.HemisphereLight(new THREE.Color(L.outdoor), new THREE.Color(L.ambient).multiplyScalar(0.6), 0.75);
  scene.add(hemi);
  const day = L.clock >= 6 && L.clock <= 18;
  const sun = new THREE.DirectionalLight(day ? 0xfff4e0 : 0x9fb4ff, day ? 0.55 + 0.35 * L.brightness : 0.6);
  const target = new THREE.Vector3(...shot.target);
  const camPos = new THREE.Vector3(...shot.pos);
  const span = Math.min(700, camPos.distanceTo(target) * 1.6 + 60);
  const focus = camPos.clone().lerp(target, 0.6);
  sun.position.copy(focus).addScaledVector(sunDirection(L.clock), 900);
  sun.target.position.copy(focus);
  sun.castShadow = true;
  sun.shadow.mapSize.set(4096, 4096);
  const sc = sun.shadow.camera;
  sc.left = sc.bottom = -span; sc.right = sc.top = span; sc.near = 10; sc.far = 2400;
  sun.shadow.bias = -0.0004;
  sun.shadow.normalBias = 0.3;
  scene.add(sun, sun.target);
  // a few point lights closest to the focus point
  const lights = arr(data.lights).slice().sort((a, b) =>
    focus.distanceTo(new THREE.Vector3(a[0], a[1], a[2])) - focus.distanceTo(new THREE.Vector3(b[0], b[1], b[2]))).slice(0, 8);
  for (const l of lights) {
    const pl = new THREE.PointLight(new THREE.Color().setHex(l[3], THREE.SRGBColorSpace), l[5] * 1.1, l[4] * 1.2, 1.5);
    pl.position.set(l[0], l[1], l[2]);
    scene.add(pl);
  }
  const cam = new THREE.PerspectiveCamera(shot.fov || 70, W / H, 0.5, 6000);
  cam.position.copy(camPos);
  cam.lookAt(target);
  cam.updateMatrixWorld();
  const composer = new EffectComposer(renderer);
  composer.addPass(new RenderPass(scene, cam));
  composer.addPass(new UnrealBloomPass(new THREE.Vector2(W, H), 0.45, 0.4, 1.9));
  composer.addPass(new OutputPass());
  composer.render();
  const layer = document.createElement('div');
  layer.style.position = 'absolute';
  layer.style.left = layer.style.top = '0';
  layer.style.width = W + 'px';
  layer.style.height = H + 'px';
  wrap.appendChild(layer);
  placeBoards(arr(data.boards), cam, W, H, layer);
  const tag = document.createElement('div');
  tag.className = 'label';
  tag.style.left = '8px'; tag.style.top = '6px'; tag.style.textAlign = 'left';
  tag.textContent = `World ${data.id}: ${data.name} — ${shot.name} (${data.parts.length} parts)`;
  wrap.appendChild(tag);
  document.title = 'ready';
  window.__ready = { width: W, height: H };
}

const mode = params.get('mode') || 'sheet';
(mode === 'world' ? world() : sheet()).catch((e) => {
  document.title = 'error';
  window.__error = String(e && e.stack || e);
});
