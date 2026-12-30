// Partida rápida: termina, só recomeça quando os dois voltam para a sala.
import { REGRAS } from '../src/dados.js'; Object.assign(REGRAS, { vitorias:1, rodada:1, preparo:0.5, fim:0.5 });
process.env.PORT = '0'; const { servidor, parar } = await import('../servidor.js'); import { WebSocket } from 'ws';
if (!servidor.listening) await new Promise(r => servidor.once('listening', r));
let mal = 0; const ok = (n, c) => { console.log(c ? 'ok    ' : 'FALHOU', n); if (!c) mal++; }, espera = ms => new Promise(r => setTimeout(r, ms));
const js = []; for (let i = 0; i < 2; i++) { const w = new WebSocket(`ws://127.0.0.1:${servidor.address().port}/jogo`), j = { w, inicios:0, finais:0, env:m => w.send(JSON.stringify(m)) }; w.on('message', d => { const m = JSON.parse(d); if (m.t === 'inicio') j.inicios++; if (m.t === 'q' && m.ev.some(e => e.t === 'final')) j.finais++; }); await new Promise(r => w.on('open', r)); j.env({ t:'entrar', modo:'rapida', nome:'J'+i, porTime:1 }); js.push(j); }
await espera(3000); ok('partida rápida chega ao fim para os dois', js.every(j => j.finais === 1 && j.inicios === 1));
js[0].env({ t:'pronto' }); await espera(300); ok('com um só de volta, espera', js.every(j => j.inicios === 1));
js[1].env({ t:'pronto' }); await espera(300); ok('com os dois de volta, recomeça', js.every(j => j.inicios === 2));
js.forEach(j => j.w.close()); parar(); servidor.close(); process.exit(mal ? 1 : 0);
