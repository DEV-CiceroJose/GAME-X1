// Joga sequências iguais no jogo web e grava o que aconteceu; paridade.gd repete no Godot e compara.
// node godot/testes/paridade.mjs saida.json
import { writeFileSync } from 'node:fs';
import { Partida } from '../../src/partida.js';
import { PRIMARIAS } from '../../src/dados.js';
const casos = [];
for (const mapa of ['casa', 'deposito']) for (let n = 0; n < 8; n++) {
  let s = n*7919+(mapa === 'casa' ? 1 : 5000); const R = () => { s = (Math.imul(s, 1664525)+1013904223) >>> 0; return s/4294967296; };
  const p = new Partida({ mapa, elenco:[{ humano:true, nome:'a' }, { humano:true, nome:'b' }], primaria:PRIMARIAS[n%4] }); p.fase = 'jogo';
  const A = p.jogadores, m = p.mundo.mapa.postos; A.forEach((j, i) => { [j.x, j.z] = m[(n+i*3)%m.length]; j.yaw = R()*6; j.vida = 1000; });
  const ini = A.map(j => [j.x, j.z, j.yaw]), passos = [], estados = [], c = A.map(j => ({ yaw:j.yaw, pitch:0, slot:0, wx:0, wz:0, inclinar:0 }));
  for (let q = 1; q <= 900; q++) {
    const linha = A.map((j, i) => { const o = c[i], e = A[1-i]; if (q%20 === 1+i) { const a = R()*6.28; o.wx = +Math.cos(a).toFixed(3)*(R() < 0.8); o.wz = +Math.sin(a).toFixed(3); o.correr = R() < 0.4; o.pular = R() < 0.25; o.agachar = R() < 0.2; o.deitar = R() < 0.12; o.mirar = R() < 0.4; o.inclinar = Math.floor(R()*3)-1; o.atirar = R() < 0.6; o.slot = R() < 0.7 ? 0 : Math.floor(R()*3); o.yaw = +(R() < 0.6 ? Math.atan2(j.x-e.x, j.z-e.z)+(R()-0.5)*0.1 : R()*6.28).toFixed(4); o.pitch = +((R()-0.55)*0.3).toFixed(4); if (R() < 0.12) { j.granadas = 1; o.granada = true; } if (R() < 0.3) { j.cargas = 2; o.carga = true; } o.recarregar = R() < 0.1; } else { o.granada = o.carga = o.recarregar = false; if (o.slot !== 0 && q%3 === 0) o.atirar = !o.atirar; } return { ...o, s:q*2+i }; });
    passos.push(linha.map(o => [o.wx || 0, o.wz || 0, +!!o.pular, +!!o.correr, +!!o.agachar, +!!o.deitar, +!!o.atirar, +!!o.mirar, o.inclinar || 0, o.slot, +!!o.recarregar, +!!o.granada, +!!o.carga, o.yaw, o.pitch, o.s]));
    A.forEach((j, i) => p.aplicar(j, linha[i], 1/60)); p.moverGranadas(1/60); p.cuidarCargas(1/60);
    estados.push([...A.flatMap(j => [j.x, j.y, j.z, j.alt, j.mira, j.coice, j.vida, j.pentes[0], j.pentes[1]]), p.mundo.paineis.reduce((a, b) => a+b.vivo, 0), p.granadas.length+p.cargas.length]);
  }
  casos.push({ mapa, primaria:PRIMARIAS[n%4], ini, passos, estados });
}
writeFileSync(process.argv[2], JSON.stringify(casos)); console.log(casos.length, 'sequências,', casos.map(c => `${c.primaria}: vida ${c.estados.at(-1)[6]}/${c.estados.at(-1)[15]}, painéis ${c.estados[0][18]}->${c.estados.at(-1)[18]}`).join('; '));
