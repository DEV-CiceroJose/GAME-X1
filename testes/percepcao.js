// O bot percebe um jogador parado, na frente dele, que conseguiria acertá-lo? Mede em até 1,5 s.
import { Partida } from '../src/partida.js';
import { MAPAS } from '../src/mapas.js';
const N = 250, giro = a => Math.atan2(Math.sin(a), Math.cos(a));
for (const dif of ['facil', 'normal', 'dificil']) {
  const r = {}; const soma = (k, v) => { (r[k] ||= [0, 0])[0] += v; r[k][1]++; };
  for (const mapa of Object.keys(MAPAS)) {
    const p = new Partida({ mapa, dificuldade:dif }), [e, b] = p.jogadores, m = p.mundo.mapa, [x0, z0, x1, z1] = m.predio;
    e.piloto = false;
    for (let q = 0, t = 0; q < N && t < 60000; t++) {
      const dentro = Math.random() < 0.7; // bot dentro (ou fora) da casa, jogador sempre fora
      const ponto = d => { for (;;) { const x = (Math.random()*2-1)*(m.meiaX-1), z = (Math.random()*2-1)*(m.meiaZ-1), i = x > x0 && x < x1 && z > z0 && z < z1; if (i === d && p.mundo.livre(x, 0, z, 0.35, 1.75)) return [x, z]; } };
      const [ex, ez] = ponto(false), [bx, bz] = ponto(dentro), linhas = [1.6, 1.0, 0.4].map(h => { const dx = bx-ex, dy = h-1.6, dz = bz-ez, d = Math.hypot(dx, dy, dz), moles = [], w = p.mundo.raio(ex, 1.6, ez, dx/d, dy/d, dz/d, d, moles); return w.t < d-0.05 ? 9 : moles.some(k => k.painel.tipo === 'gesso') ? 9 : moles.length; });
      const min = Math.min(...linhas); if (min > 2) continue; q++;
      for (const tiro of [false, true]) {
        p.novaRodada(); p.atacante = 0; p.fase = 'jogo'; p.relogio = 90; b.primaria = 'rifle'; p.encher(b);
        Object.assign(e, { x:ex, z:ez }); Object.assign(b, { x:bx, z:bz, yaw:Math.atan2(bx-ex, bz-ez) }); b.bot.reiniciar();
        let viu = 0, virou = 0; for (let i = 0; i < 90 && !viu; i++) { if (tiro && i % 20 === 5) p.barulho(e, 24); p.atualizar(1/60); e.vida = 100; e.vivo = true; viu = +!!b.bot.alvo; }
        virou = +(Math.abs(giro(Math.atan2(b.x-e.x, b.z-e.z)-b.yaw)) < 0.5);
        soma(`${min ? 'só tábuas no meio' : 'linha limpa'}, ${tiro ? 'atirando' : 'quieto'}: viu`, viu); if (min) soma(`só tábuas no meio, ${tiro ? 'atirando' : 'quieto'}: virado para o jogador`, virou);
      }
    }
  }
  console.log(dif); for (const k in r) console.log(`  ${k} ${(100*r[k][0]/r[k][1]).toFixed(0)}% de ${r[k][1]}`);
}
