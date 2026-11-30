// Wspólny stan gry (wypełniany w game.js)
export const G = {
  scene: null, camera: null, renderer: null, world: null, sky: null, input: null, audio: null,
  player: null, vehicles: [], peds: [], fx: null, traffic: null, police: null, missions: null, economy: null, hud: null, combat: null,
  time: 0, paused: true, settings: null, events: [], news: [],
};
// Zdarzenia świata (strzały, wypadki) – NPC na nie reagują
export function emit(type, x, z, data = {}) { G.events.push({ type, x, z, t: G.time, ...data }); if (G.events.length > 40) G.events.shift(); }
export function addNews(text) { G.news.unshift({ text, t: G.time }); if (G.news.length > 12) G.news.pop(); }
