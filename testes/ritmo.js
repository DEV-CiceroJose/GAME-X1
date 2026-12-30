// Como o tempo de cada rodada se divide. Uso: node testes/ritmo.js [mapa] [por time] [partidas]
import { Partida } from '../src/partida.js';
const [, , mapa = 'casa', porTime = 1, N = 25] = process.argv, dur = [], contato = [], luta = []; let tempo = 0, atq = 0;
for (let g = 0; g < +N; g++) {
  let p, ini = 0, prim = null; p = new Partida({ mapa, porTime:+porTime, dificuldade:'normal', avisar:(t, d) => {
    if (t === 'valendo') { ini = p.tempoTotal; prim = null; } if (t === 'dano' && prim === null) { prim = p.tempoTotal; contato.push(prim-ini); }
    if (t === 'fimRodada') { dur.push(p.tempoTotal-ini); if (prim !== null) luta.push(p.tempoTotal-prim); tempo += d.motivo === 'tempo'; atq += d.time === p.atacante; } } });
  p.eu.piloto = true; while (p.fase !== 'final') p.atualizar(1/60);
}
const q = (l, f) => l.sort((a, b) => a-b)[Math.floor((l.length-1)*f)].toFixed(0);
const f = l => `10% ${q(l, .1)}s, metade ${q(l, .5)}s, 90% ${q(l, .9)}s`;
console.log(`${mapa} ${porTime}x${porTime} (${dur.length} rodadas): duração ${f(dur)} | primeiro dano ${f(contato)} | do 1º dano ao fim ${f(luta)} | menos de 8s: ${(100*dur.filter(d => d < 8).length/dur.length).toFixed(0)}% | por tempo ${tempo} | ataque ${(100*atq/dur.length).toFixed(0)}%`);
