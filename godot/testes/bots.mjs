// Joga partidas só de bots no jogo web, com sorteio de semente fixa, e grava; bots.gd joga as mesmas no Godot e compara.
// node godot/testes/bots.mjs saida.json
import { writeFileSync } from 'node:fs';
import { Partida } from '../../src/partida.js';
const casos = [], NIVEIS = ['facil', 'normal', 'dificil'];
for (let n = 0; n < 12; n++) {
  const c = { mapa:['casa', 'deposito'][n%2], porTime:1+(n>>1)%2, nivel:NIVEIS[n%3], semente:n*7919+11, estados:[] }; let q = 0;
  const p = new Partida({ mapa:c.mapa, porTime:c.porTime, dificuldade:c.nivel }); p.eu.piloto = true; p.comeco = 0; p.rodada = 0;
  let s = c.semente; Math.random = () => { s = (Math.imul(s, 1664525)+1013904223) >>> 0; return s/4294967296; };
  p.novaRodada(); for (; q < 60*45; q++) { p.atualizar(1/60); if (q%15 === 0) c.estados.push([s, ...p.jogadores.flatMap(j => [j.x, j.z, j.yaw, j.vida]), p.mundo.paineis.reduce((a, b) => a+b.vivo, 0), p.placar[0], p.placar[1]]); }
  casos.push(c);
}
writeFileSync(process.argv[2], JSON.stringify(casos)); console.log(casos.length, 'partidas gravadas');
