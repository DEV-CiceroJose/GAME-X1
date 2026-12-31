// Peças das armas no servidor: a mesma tabela e as mesmas contas do Godot (godot/scripts/acessorios.gd).
import { readFileSync } from 'node:fs';
import { ARMAS, PRIMARIAS } from '../src/dados.js';
const { encaixes, pecas } = JSON.parse(readFileSync(new URL('../godot/dados/acessorios.json', import.meta.url), 'utf8'));
const tem = Object.hasOwn;

// uma peça liberada vale para todas as armas que a aceitam. Nome completo: "mira/holo"
export const TODAS = encaixes.flatMap(([e]) => Object.keys(pecas[e]).map(q => `${e}/${q}`));

export function limparBuilds(builds, liberadas) { // só fica o que existe, cabe na arma e já é da pessoa
  const r = {};
  for (const arma of PRIMARIAS) {
    const b = builds && typeof builds === 'object' && tem(builds, arma) ? builds[arma] : null; r[arma] = {};
    if (!b || typeof b !== 'object') continue;
    for (const [e] of encaixes) { const q = tem(b, e) ? b[e] : null; if (typeof q === 'string' && tem(pecas[e], q) && pecas[e][q].armas.includes(arma) && liberadas.has(`${e}/${q}`)) r[arma][e] = q; }
  }
  return r;
}

export function montar(id, build) {
  const a = { pontaria:1, barulho:24, abafada:false, ...ARMAS[id] };
  for (const [e, q] of Object.entries(build)) {
    const p = pecas[e][q], f = p[id] || p.efeitos; if (p.abafa) a.abafada = true;
    for (const [k, v] of Object.entries(f)) {
      const m = 1+v/100;
      if (k === 'coice') a.coice *= m; else if (k === 'solto') a.spread *= m; else if (k === 'firme') a.mira *= m; else if (k === 'pontaria') a.pontaria *= m;
      else if (k === 'zoom') a.zoom /= m; else if (k === 'alcance') { a.perto *= m; a.longe *= m; } else if (k === 'andar') a.vel *= m; else if (k === 'cadencia') a.cad /= m;
      else if (k === 'recarga') a.recarga *= m; else if (k === 'pente') a.pente = Math.max(1, Math.round(a.pente*m)); else if (k === 'barulho') a.barulho *= m;
    }
  }
  return a;
}
