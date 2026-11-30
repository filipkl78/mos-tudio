// Budowanie gry: bundle JS (esbuild) + wersja jednoplikowa HTML (działa po dwukliku)
import * as esbuild from 'esbuild';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const dist = path.join(root, 'dist'); fs.mkdirSync(dist, { recursive: true });
const mapPath = path.join(root, 'src/data/map.json'); if (!fs.existsSync(mapPath)) fs.writeFileSync(mapPath, '{"source":"none"}');
const minify = !process.argv.includes('--dev');
await esbuild.build({ entryPoints: [path.join(root, 'src/main.js')], bundle: true, format: 'iife', minify, sourcemap: !minify, target: ['es2020'], outfile: path.join(dist, 'game.js'), legalComments: 'none', logLevel: 'info' });
fs.copyFileSync(path.join(root, 'index.html'), path.join(dist, 'index.html'));
fs.copyFileSync(path.join(root, 'style.css'), path.join(dist, 'style.css'));
const html = fs.readFileSync(path.join(root, 'index.html'), 'utf8'); const css = fs.readFileSync(path.join(root, 'style.css'), 'utf8'); const js = fs.readFileSync(path.join(dist, 'game.js'), 'utf8');
const single = html.replace('<link rel="stylesheet" href="style.css">', () => `<style>\n${css}\n</style>`).replace('<script src="game.js"></script>', () => `<script>\n${js.replace(/<\/script/gi, '<\\/script')}\n</script>`);
fs.writeFileSync(path.join(dist, 'wolczyn-afera.html'), single);
console.log('dist/wolczyn-afera.html', (single.length / 1024 / 1024).toFixed(2), 'MB');
// wariant do publikacji jako Artifact (bez własnego szkieletu dokumentu)
const art = single.replace(/<!doctype html>\s*/i, '').replace(/<html[^>]*>\s*/i, '').replace(/<\/?head>\s*/gi, '').replace(/<\/?body>\s*/gi, '').replace(/<\/html>\s*/i, '').replace(/<meta charset="utf-8">\s*/i, '').replace(/<meta name="viewport"[^>]*>\s*/i, '');
if (process.argv.includes('--artifact')) { fs.writeFileSync(path.join(dist, 'artifact.html'), art); console.log('dist/artifact.html'); }
