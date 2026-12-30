import { Partida } from '../src/partida.js';
const p = new Partida({ primaria:'shotgun' }), e = p.eu; p.jogadores[1].piloto = false; p.relogio = 0; p.atualizar(1/60);
e.ordem.atirar = true; p.atualizar(1/60); e.ordem.atirar = false; e.ordem.recarregar = true; for (let i = 0; i < 60; i++) p.atualizar(1/60);
if (!(e.recarga > 0)) { console.log('FALHOU: R logo após o tiro foi perdido'); process.exit(1); } console.log('Recarga certa.');
