// Playwright driver for the preview renderer.
//   node tests/preview/render.mjs sheets [groupId...]      model sheets from out/models.json
//   node tests/preview/render.mjs world <N> [shot...]      shots of out/world<N>.json
//   node tests/preview/render.mjs ui [name...]             UI screenshots from out/ui_*.json
// Screenshots are written to tests/preview/out/shots/.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');
const ROOT = path.dirname(fileURLToPath(import.meta.url));
const OUT = path.join(ROOT, 'out', 'shots');
fs.mkdirSync(OUT, { recursive: true });

const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.json': 'application/json',
  '.png': 'image/png', '.css': 'text/css', '.woff2': 'font/woff2', '.woff': 'font/woff', '.ttf': 'font/ttf' };

function serve() {
  return new Promise((resolve) => {
    const server = http.createServer((req, res) => {
      const url = decodeURIComponent(req.url.split('?')[0]);
      const file = path.join(ROOT, url === '/' ? 'viewer.html' : url);
      if (!file.startsWith(ROOT) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) {
        res.writeHead(404); res.end('not found'); return;
      }
      res.writeHead(200, { 'Content-Type': TYPES[path.extname(file)] || 'application/octet-stream' });
      fs.createReadStream(file).pipe(res);
    });
    server.listen(0, '127.0.0.1', () => resolve(server));
  });
}

async function shoot(browser, port, page, query, name, viewport) {
  await page.setViewportSize(viewport || { width: 1600, height: 900 });
  await page.goto(`http://127.0.0.1:${port}/${query}`);
  await page.waitForFunction(() => document.title === 'ready' || document.title === 'error', null, { timeout: 240000 });
  const err = await page.evaluate(() => window.__error);
  if (err) { console.error(`  ✘ ${name}: ${err}`); return false; }
  const size = await page.evaluate(() => window.__ready);
  if (size && (!viewport || size.width !== viewport.width || size.height !== viewport.height)) {
    await page.setViewportSize({ width: size.width, height: size.height });
  }
  const file = path.join(OUT, name + '.png');
  await page.screenshot({ path: file, fullPage: true });
  const report = await page.evaluate(() => window.__report);
  if (report) {
    fs.writeFileSync(path.join(OUT, name + '.report.json'), JSON.stringify(report, null, 1));
    const n = report.overflow.length;
    console.log(`  ✔ ${path.relative(process.cwd(), file)}  (${report.nodes} nodes, ${report.texts} texts, ${report.viewports} viewports${n ? `, ${n} text overflow warnings` : ''})`);
  } else {
    console.log(`  ✔ ${path.relative(process.cwd(), file)}`);
  }
  return true;
}

const [mode, ...rest] = process.argv.slice(2);
// index of the available emoji images for ui.js
try {
  const dir = path.join(ROOT, 'node_modules', 'emoji-datasource-google', 'img', 'google', '64');
  fs.writeFileSync(path.join(ROOT, 'out', 'emoji_index.json'), JSON.stringify(fs.readdirSync(dir).map((f) => f.replace(/\.png$/, ''))));
} catch (e) { /* emoji images optional */ }
const server = await serve();
const port = server.address().port;
const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const page = await browser.newPage();
page.on('console', (m) => { if (m.type() === 'error') console.error('  [page]', m.text()); });
page.on('pageerror', (e) => console.error('  [pageerror]', e.message));
try {
  if (mode === 'sheets') {
    const data = JSON.parse(fs.readFileSync(path.join(ROOT, 'out', 'models.json'), 'utf8'));
    const ids = rest.length ? rest : data.groups.map((g) => g.id);
    for (const id of ids) await shoot(browser, port, page, `viewer.html?mode=sheet&group=${id}`, 'sheet_' + id);
  } else if (mode === 'world') {
    const n = rest[0] || '1';
    const data = JSON.parse(fs.readFileSync(path.join(ROOT, 'out', `world${n}.json`), 'utf8'));
    const shots = rest.length > 1 ? rest.slice(1) : data.shots.map((s) => s.name);
    for (const s of shots) {
      await shoot(browser, port, page, `viewer.html?mode=world&file=out/world${n}.json&shot=${s}&w=1600&h=900`, `world${n}_${s}`, { width: 1600, height: 900 });
    }
  } else if (mode === 'ui') {
    const files = fs.readdirSync(path.join(ROOT, 'out')).filter((f) => f.startsWith('ui_') && f.endsWith('.json'));
    const names = rest.length ? rest : files.map((f) => f.slice(0, -5));
    for (const n of names) {
      const meta = JSON.parse(fs.readFileSync(path.join(ROOT, 'out', n + '.json'), 'utf8')).viewport;
      const bg = fs.existsSync(path.join(OUT, 'world1_player.png')) ? '&bg=out/shots/world1_player.png' : '';
      await shoot(browser, port, page, `ui.html?file=out/${n}.json${bg}`, n, { width: meta[0], height: meta[1] });
    }
  } else {
    console.log('usage: render.mjs sheets|world <N>|ui');
  }
} finally {
  await browser.close();
  server.close();
}
