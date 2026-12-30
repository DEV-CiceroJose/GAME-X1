// Materiais do jogo: cor, relevo e brilho são calculados aqui, sem baixar imagem nenhuma.
// No modo leve (celular) as texturas são menores e a conta de luz é mais simples.
import * as T from 'three';
import { tecido, pixelsCeu } from './texturas.js';
const TAU = Math.PI*2;
let leve = false;

// ---------- fila de trabalho em segundo plano; sem worker, calcula na hora ----------
const espera = new Map(); let pedidos = 0, equipe = null, vez = 0;
function recrutar() { try { equipe = Array.from({ length:(navigator.hardwareConcurrency || 2) > 3 ? 2 : 1 }, () => { const w = new Worker(new URL('./texturas.js', import.meta.url), { type:'module' }); w.onmessage = ({ data }) => { const e = espera.get(data.id); espera.delete(data.id); e?.pronto(data.r); }; w.onerror = () => { equipe = []; for (const [k, e] of espera) { espera.delete(k); e.pronto(e.fazer()); } }; return w; }); } catch { equipe = []; } }
function pedir(p, fazer, pronto) { if (!equipe) recrutar(); if (!equipe.length) { pronto(fazer()); return; } const id = ++pedidos; espera.set(id, { fazer, pronto }); equipe[vez++%equipe.length].postMessage({ ...p, id }); }

const texturas = new Map();
function dados(px, cor) { const t = new T.DataTexture(new Uint8Array(px), 1, 1); if (cor) t.colorSpace = T.SRGBColorSpace; t.wrapS = t.wrapT = T.RepeatWrapping; t.magFilter = T.LinearFilter; t.minFilter = T.LinearMipmapLinearFilter; t.generateMipmaps = true; t.anisotropy = leve ? 4 : 8; t.needsUpdate = true; return t; }
function media(nome) { const p = tecido(nome, 12, false).map, s = [0, 0, 0]; for (let i = 0; i < p.length; i += 4) for (let c = 0; c < 3; c++) s[c] += p[i+c]; return [...s.map(v => v/(p.length/4)), 255]; }
function tecer(nome) { // começa com uma cor lisa e troca pelo desenho quando fica pronto
  if (texturas.has(nome)) return texturas.get(nome);
  const n = leve ? 256 : 512, asp = !leve, r = { map:dados(media(nome), true), normalMap:dados([128, 128, 255, 255]), roughnessMap:asp ? dados([0, 220, 0, 255]) : null }; if (nome === 'tecido') for (const k in r) r[k]?.repeat.set(3, 3); texturas.set(nome, r);
  pedir({ nome, n, asp }, () => tecido(nome, n, asp), px => { if (texturas.get(nome) !== r) return; for (const k in r) if (r[k]) { r[k].dispose(); r[k].image = { data:px[k], width:n, height:n }; r[k].needsUpdate = true; } });
  return r;
}

// ---------- luz ambiente: dentro da casa é mais escuro e os cantos ganham sombra ----------
export const casa = { value:new T.Vector4(0, 0, 0, 0) }, sombrear = { value:1 };
const AMBIENTE = `#include <aomap_fragment>
{ vec3 wp = transpose(mat3(viewMatrix))*(-vViewPosition-viewMatrix[3].xyz), wn = inverseTransformDirection(normal, viewMatrix);
  float beira = min(min(wp.x-uCasa.x, uCasa.z-wp.x), min(wp.z-uCasa.y, uCasa.w-wp.z)), den = smoothstep(-.02, .12, beira)*(1.-smoothstep(3.02, 3.1, wp.y)), lado = 1.-abs(wn.y);
  float ao = mix(1., .55+.45*smoothstep(0., .55, wp.y), lado); ao *= mix(1., .84*(.72+.28*smoothstep(.1, 1.3, beira))*mix(1., .74+.26*smoothstep(0., .6, 3.-wp.y), lado), den); ao = mix(1., ao, uSombrear);
  reflectedLight.indirectDiffuse *= ao*mix(vec3(1.), vec3(1.05, 1., .93), den*uSombrear); reflectedLight.indirectSpecular *= ao; }`;
const NO_MUNDO = `#include <uv_vertex>
{ vec3 ip = (instanceMatrix*vec4(position, 1.)).xyz; vec2 q = (abs(normal.x) > .5 ? ip.zy : abs(normal.y) > .5 ? ip.xz : ip.xy)*.5;
#ifdef USE_MAP
 vMapUv = q;
#endif
#ifdef USE_NORMALMAP
 vNormalMapUv = q;
#endif
#ifdef USE_ROUGHNESSMAP
 vRoughnessMapUv = q;
#endif
}`;
const materiais = new Map();
// op: claro (soldado: não some no escuro), rug (aspereza sem textura), metal, brilho (cor própria), mundo (textura contínua entre os painéis) e o que mais o three aceitar
export function mat(cor = '#ffffff', tex = null, op = {}) {
  const chave = cor+tex+JSON.stringify(op); if (materiais.has(chave)) return materiais.get(chave);
  const { rug = 0.75, metal = 0, mundo = false, claro = false, ...resto } = op, t = tex ? tecer(tex) : {}, comum = { color:cor, map:t.map || null, normalMap:t.normalMap || null, ...resto };
  const m = leve ? new T.MeshLambertMaterial(comum) : new T.MeshStandardMaterial({ ...comum, roughnessMap:t.roughnessMap || null, roughness:t.roughnessMap ? 1 : rug, metalness:metal });
  m.onBeforeCompile = s => { s.uniforms.uCasa = casa; s.uniforms.uSombrear = sombrear; s.fragmentShader = 'uniform vec4 uCasa; uniform float uSombrear;\n'+s.fragmentShader.replace('#include <aomap_fragment>', claro ? AMBIENTE.replace('ao = mix(1., ao, uSombrear);', 'ao = mix(1., mix(1.25, ao, .3), uSombrear);') : AMBIENTE); if (mundo) s.vertexShader = s.vertexShader.replace('#include <uv_vertex>', NO_MUNDO); };
  m.customProgramCacheKey = () => mundo ? 'mundo' : claro ? 'claro' : 'comum'; m.userData = { cor, tex, op }; materiais.set(chave, m); return m;
}
export function modoLeve(v) { if (v === leve) return; leve = v; for (const t of texturas.values()) for (const k in t) t[k]?.dispose(); for (const m of materiais.values()) m.dispose(); texturas.clear(); materiais.clear(); ceus.clear(); }

// ---------- céu pintado uma vez: serve de fundo e de reflexo ----------
const ceus = new Map(), esfera = (d, w) => { const t = new T.DataTexture(d, w, w/2); t.colorSpace = T.SRGBColorSpace; t.mapping = T.EquirectangularReflectionMapping; t.magFilter = t.minFilter = T.LinearFilter; t.needsUpdate = true; return t; };
const rumo = s => { const v = s.clone().normalize(); return { x:v.x, y:v.y, z:v.z }; };
export const reflexo = (nome, sol) => esfera(pixelsCeu(nome, rumo(sol), 256), 256); // pequeno: só para a luz e os brilhos
export function ceu(nome, sol, pronto) {
  if (ceus.has(nome)) { pronto(ceus.get(nome)); return; }
  const w = leve ? 1024 : 2048, s = rumo(sol); pedir({ nome, sol:s, n:w }, () => ({ map:pixelsCeu(nome, s, w) }), r => { if (!ceus.has(nome)) ceus.set(nome, esfera(r.map, w)); pronto(ceus.get(nome)); });
}

// ---------- desenhos com transparência ----------
const folhas = new Map(); const pintar = (nome, n, fn) => { if (!folhas.has(nome)) { const c = document.createElement('canvas'); c.width = c.height = n; fn(c.getContext('2d'), n); const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; folhas.set(nome, t); } return folhas.get(nome); };
const rnd = (a, b) => a+Math.random()*(b-a);
export const FOLHAGEM = () => pintar('folhas', 256, (g, n) => { for (let i = 0; i < 150; i++) { const a = rnd(0, TAU), d = Math.sqrt(Math.random())*n*0.43, v = rnd(0.55, 1); g.save(); g.translate(n/2+Math.cos(a)*d, n/2+Math.sin(a)*d); g.rotate(rnd(0, TAU)); g.fillStyle = `rgb(${95*v|0},${125*v|0},${52*v|0})`; g.beginPath(); g.ellipse(0, 0, rnd(9, 15), rnd(4, 6), 0, 0, TAU); g.fill(); g.restore(); } });
export const FUMACA = () => pintar('fumaca', 128, (g, n) => { for (let i = 0; i < 46; i++) { const a = rnd(0, TAU), d = Math.random()*n*0.26, x = n/2+Math.cos(a)*d, y = n/2+Math.sin(a)*d, r = rnd(n*0.09, n*0.22), q = g.createRadialGradient(x, y, 0, x, y, r); q.addColorStop(0, 'rgba(255,255,255,.17)'); q.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = q; g.fillRect(0, 0, n, n); } });
export const CLARAO = () => pintar('clarao', 128, (g, n) => { g.translate(n/2, n/2); for (let i = 0; i < 11; i++) { g.save(); g.rotate(rnd(0, TAU)); const l = rnd(n*0.25, n*0.48), q = g.createLinearGradient(0, 0, l, 0); q.addColorStop(0, 'rgba(255,240,190,.9)'); q.addColorStop(1, 'rgba(255,120,20,0)'); g.fillStyle = q; g.beginPath(); g.moveTo(0, -n*0.05); g.lineTo(l, 0); g.lineTo(0, n*0.05); g.fill(); g.restore(); } const q = g.createRadialGradient(0, 0, 0, 0, 0, n*0.3); q.addColorStop(0, '#fff'); q.addColorStop(0.35, 'rgba(255,214,120,.9)'); q.addColorStop(1, 'rgba(255,140,30,0)'); g.fillStyle = q; g.fillRect(-n/2, -n/2, n, n); });
export const FURO = () => pintar('furo', 64, (g, n) => { g.translate(n/2, n/2); g.fillStyle = 'rgba(225,215,200,.55)'; g.beginPath(); for (let i = 0; i < 14; i++) { const a = i/14*TAU, r = rnd(n*0.2, n*0.42); g.lineTo(Math.cos(a)*r, Math.sin(a)*r); } g.fill(); const q = g.createRadialGradient(0, 0, 0, 0, 0, n*0.2); q.addColorStop(0, '#080706'); q.addColorStop(0.6, 'rgba(18,15,12,.95)'); q.addColorStop(1, 'rgba(30,26,22,0)'); g.fillStyle = q; g.fillRect(-n/2, -n/2, n, n); });
export const RETICULO = () => pintar('reticulo', 1024, (g, n) => { const c = n/2; g.beginPath(); g.arc(c, c, c*0.985, 0, TAU); g.clip(); const q = g.createRadialGradient(c, c, c*0.72, c, c, c); q.addColorStop(0, 'rgba(0,0,0,0)'); q.addColorStop(1, 'rgba(0,0,0,.6)'); g.fillStyle = q; g.fillRect(0, 0, n, n); // sombra leve só na borda da lente
  const traco = (e, cor) => { g.fillStyle = cor; for (let i = 0; i < 4; i++) { g.save(); g.translate(c, c); g.rotate(i*TAU/4); g.fillRect(16, -1.5-e, c*0.5, 3+e*2); g.fillRect(c*0.52, -5-e, c*0.48, 10+e*2); for (let k = 1; k < 5; k++) g.fillRect(k*52+14, -9-e, 3+e, 18+e*2); g.restore(); } }; traco(1.2, 'rgba(255,255,255,.35)'); traco(0, '#07090a'); g.fillStyle = '#ff2f1e'; g.beginPath(); g.arc(c, c, 4.5, 0, TAU); g.fill(); });
