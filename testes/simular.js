// Joga partidas inteiras sem tela (bots dos dois lados). Uso: node testes/simular.js [mapa] [jogadores por time] [partidas]
import { Partida } from '../src/partida.js';
import { MAPAS } from '../src/mapas.js';
import { Mundo } from '../src/mundo.js';
const [, , qMapa, qTime, qN] = process.argv, N = +qN || 6;
let falhas = 0; const falha = m => { falhas++; console.log('  FALHOU:', m); };
for (const mapa of qMapa ? [qMapa] : Object.keys(MAPAS)) {
  const w = new Mundo(MAPAS[mapa]), M = MAPAS[mapa], pts = [...M.ataque.flat(), ...M.defesa.flat(), ...M.postos];
  for (const [x, z] of pts) { if (!w.livre(x, 0, z, 0.3, 1.75)) falha(`${mapa}: ponto ${x},${z} dentro de algo`); const r = w.caminho({ x, z }, { x:pts[0][0], z:pts[0][1] }).at(-1); if (Math.hypot(r.x-pts[0][0], r.z-pts[0][1]) > 1) falha(`${mapa}: ponto ${x},${z} isolado`); }
  for (const porTime of qTime ? [+qTime] : [1, 2]) for (const dificuldade of ['facil', 'normal', 'dificil']) {
    let vit = 0, rod = 0, tempo = 0, porT = 0, dentro = 0, atq = 0, quebras = 0; const armas = {}, t0 = performance.now(); let passos = 0;
    for (let g = 0; g < N; g++) {
      let p; p = new Partida({ mapa, porTime, dificuldade, avisar:(t, d) => {
        if (t === 'fimRodada') { rod++; atq += d.time === p.atacante; if (d.motivo === 'tempo') porT++; } if (t === 'morte') armas[d.arma] = (armas[d.arma] || 0)+1; if (t === 'quebrou') quebras += d.caidos.length;
      } });
      p.eu.piloto = true;
      for (let q = 0; q < 60*60*20 && p.fase !== 'final'; q++) {
        p.atualizar(1/60); passos++;
        for (const j of p.jogadores) {
          if (![j.x, j.y, j.z, j.yaw, j.pitch, j.vida].every(Number.isFinite)) { falha('NaN'); q = 1e9; break; }
          if (Math.abs(j.x) > M.meiaX || Math.abs(j.z) > M.meiaZ || j.y < -0.01) { falha('fora do mapa'); q = 1e9; break; }
          if (j.vivo && !p.mundo.livre(j.x, j.y+0.02, j.z, 0.25, j.alt-0.1)) dentro++;
        }
      }
      if (p.fase !== 'final') falha('partida não terminou'); vit += p.placar[0] > p.placar[1]; tempo += p.tempoTotal;
    }
    if (dentro) falha('jogador dentro de peça: '+dentro);
    console.log(`${mapa} ${porTime}x${porTime} ${dificuldade}: amarelo vence ${vit}/${N}, ataque ${atq}/${rod}, ${(tempo/N/60).toFixed(1)} min/partida, ${(tempo/rod-8).toFixed(0)}s de ação/rodada, ${porT} por tempo, ${(quebras/rod).toFixed(0)} painéis/rodada, ${((performance.now()-t0)/passos).toFixed(2)}ms/passo`, JSON.stringify(armas));
  }
}
console.log(falhas ? falhas+' falha(s)' : 'Tudo certo.'); process.exit(falhas ? 1 : 0);
