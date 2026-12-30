// Todos os sons são gerados na hora, sem arquivos.
let ctx, mestre, ruido, vol = 0.6; const ouvido = { x:0, y:0, z:0, yaw:0 };
export function ligar() { if (ctx) { ctx.resume(); return; } try { ctx = new AudioContext(); } catch { return; }
  mestre = ctx.createGain(); mestre.gain.value = vol; const c = ctx.createDynamicsCompressor(); mestre.connect(c).connect(ctx.destination);
  ruido = ctx.createBuffer(1, ctx.sampleRate, ctx.sampleRate); const d = ruido.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random()*2-1; }
export const acordar = () => { if (ctx && ctx.state !== 'running') ctx.resume(); }; // o celular suspende o som ao trocar de aplicativo
export function volume(v) { vol = v; if (mestre) mestre.gain.value = v; }
export function ouvinte(x, y, z, yaw) { Object.assign(ouvido, { x, y, z, yaw }); }
function saida(pos, ganho, alcance = 30) {
  const g = ctx.createGain(); let v = ganho, p = 0;
  if (pos) { const dx = pos.x-ouvido.x, dz = pos.z-ouvido.z, d = Math.hypot(dx, dz); v *= Math.max(0, 1-d/alcance)**1.6; if (d > 0.5) p = (dx*Math.cos(ouvido.yaw)-dz*Math.sin(ouvido.yaw))/d*0.8; }
  g.gain.value = v; const s = ctx.createStereoPanner(); s.pan.value = p; g.connect(s).connect(mestre); return v > 0.004 ? g : null;
}
function chiado(o, dur, freq, q = 0.8, tipo = 'lowpass', fim = freq, g = 1, atraso = 0) {
  const t = ctx.currentTime+atraso, s = ctx.createBufferSource(), f = ctx.createBiquadFilter(), e = ctx.createGain(); s.buffer = ruido; s.loop = true;
  f.type = tipo; f.Q.value = q; f.frequency.setValueAtTime(freq, t); f.frequency.exponentialRampToValueAtTime(Math.max(40, fim), t+dur); e.gain.setValueAtTime(g, t); e.gain.exponentialRampToValueAtTime(0.001, t+dur);
  s.connect(f).connect(e).connect(o); s.start(t, Math.random()*0.8); s.stop(t+dur);
}
function tom(o, dur, a, b, tipo = 'sine', g = 1, atraso = 0) {
  const t = ctx.currentTime+atraso, s = ctx.createOscillator(), e = ctx.createGain(); s.type = tipo; s.frequency.setValueAtTime(a, t); s.frequency.exponentialRampToValueAtTime(Math.max(20, b), t+dur);
  e.gain.setValueAtTime(g, t); e.gain.exponentialRampToValueAtTime(0.001, t+dur); s.connect(e).connect(o); s.start(t); s.stop(t+dur);
}
const S = {
  rifle:o => { chiado(o, 0.16, 3200, 0.7, 'lowpass', 300, 0.9); tom(o, 0.1, 170, 50, 'triangle', 0.9); },
  smg:o => { chiado(o, 0.1, 4200, 0.7, 'lowpass', 600, 0.7); tom(o, 0.07, 220, 80, 'triangle', 0.6); },
  shotgun:o => { chiado(o, 0.34, 2400, 0.6, 'lowpass', 140, 1.3); tom(o, 0.2, 120, 35, 'triangle', 1.2); chiado(o, 0.05, 2500, 3, 'bandpass', 2500, 0.4, 0.35); chiado(o, 0.05, 1800, 3, 'bandpass', 1800, 0.4, 0.47); },
  sniper:o => { chiado(o, 0.5, 5000, 0.6, 'lowpass', 160, 1.2); tom(o, 0.2, 200, 40, 'triangle', 1.1); },
  pistola:o => { chiado(o, 0.12, 3600, 0.7, 'lowpass', 400, 0.8); tom(o, 0.08, 260, 70, 'triangle', 0.7); },
  faca:o => chiado(o, 0.13, 900, 1.5, 'bandpass', 2600, 0.5),
  explosao:o => { chiado(o, 0.9, 1600, 0.5, 'lowpass', 60, 2); tom(o, 0.5, 90, 24, 'sine', 2); },
  quebra:o => { for (let i = 0; i < 3; i++) chiado(o, 0.09, 900+Math.random()*1200, 1.4, 'bandpass', 500, 0.7, i*0.035); },
  passo:o => { chiado(o, 0.07, 420, 1, 'lowpass', 160, 0.6); }, pouso:o => chiado(o, 0.12, 380, 1, 'lowpass', 90, 1),
  bipe:o => tom(o, 0.06, 1500, 1500, 'square', 0.25), quica:o => tom(o, 0.05, 900, 500, 'triangle', 0.5),
  colocou:o => { chiado(o, 0.05, 1500, 3, 'bandpass', 1500, 0.8); tom(o, 0.07, 300, 200, 'square', 0.2, 0.06); },
  recarga:o => { chiado(o, 0.05, 1800, 4, 'bandpass', 1800, 0.8); chiado(o, 0.05, 1200, 4, 'bandpass', 1200, 0.8, 0.2); }, recarregou:o => chiado(o, 0.06, 2600, 4, 'bandpass', 2600, 1),
  troca:o => chiado(o, 0.06, 1500, 2, 'bandpass', 900, 0.4),
  acerto:o => tom(o, 0.05, 1100, 900, 'triangle', 0.5), cabeca:o => { tom(o, 0.09, 1900, 1500, 'triangle', 0.6); }, matou:o => { tom(o, 0.09, 700, 700, 'triangle', 0.6); tom(o, 0.16, 1050, 1050, 'triangle', 0.6, 0.08); },
  ferido:o => { chiado(o, 0.12, 500, 1, 'lowpass', 120, 1.2); }, conta:o => tom(o, 0.07, 620, 620, 'triangle', 0.4), valendo:o => tom(o, 0.3, 930, 930, 'triangle', 0.5),
  venceu:o => [523, 659, 784].forEach((f, i) => tom(o, 0.25, f, f, 'triangle', 0.5, i*0.1)), perdeu:o => [440, 370, 294].forEach((f, i) => tom(o, 0.28, f, f, 'triangle', 0.5, i*0.12)),
};
const ALC = { passo:13, pouso:13, explosao:70, bipe:16, recarga:12, troca:8, faca:12, quica:18, quebra:28 };
export function tocar(n, pos = null, g = 1) { if (!ctx || ctx.state !== 'running' || !S[n]) return; const o = saida(pos, g, ALC[n] || 45); if (o) S[n](o); }
