// Punkt wejścia
import { startGame } from './game.js';
import { G } from './state.js';
window.__G = G;
window.addEventListener('error', (e) => { const el = document.getElementById('err'); if (el) { el.style.display = 'block'; el.textContent = 'Błąd: ' + (e.message || e) + (e.filename ? ' @' + e.filename.split('/').pop() + ':' + e.lineno : ''); } });
window.addEventListener('unhandledrejection', (e) => { const el = document.getElementById('err'); if (el) { el.style.display = 'block'; el.textContent = 'Błąd: ' + (e.reason && (e.reason.stack || e.reason.message) || e.reason); } });
startGame();
