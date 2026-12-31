// Dois jogos de verdade (sem janela) numa partida com atraso de internet, queda no meio e volta; um terceiro joga com bots.
//   node online/testes/godot.mjs [atraso de ida em ms] [variação em ms]
import net from 'node:net'; import tls from 'node:tls'; import { spawn } from 'node:child_process'; import { mkdtempSync, rmSync, writeFileSync } from 'node:fs'; import os from 'node:os'; import path from 'node:path';
import { REGRAS, PRIMARIAS } from '../../src/dados.js'; Object.assign(REGRAS, { vitorias:2, rodada:14, preparo:2.5, fim:1.5 });
const [ida, varia] = process.env.BRECHA_SERVIDOR ? [0, 0] : [+(process.argv[2] ?? 60), +(process.argv[3] ?? 25)], // na internet o atraso já é de verdade
  pasta = mkdtempSync(path.join(os.tmpdir(), 'brecha-')), fora = process.env.BRECHA_SERVIDOR ? new URL(process.env.BRECHA_SERVIDOR) : null; process.env.PORT = '0'; process.env.CONTAS = 'nenhum';
const { servidor, parar } = await import('../servidor.js'), { montar } = await import('../pecas.js'), P = JSON.parse((await import('node:fs')).readFileSync(new URL('../../godot/dados/acessorios.json', import.meta.url), 'utf8'));
if (!servidor.listening) await new Promise(r => servidor.once('listening', r));
// contas das armas: servidor e jogo têm de dar o mesmo número
const casos = []; for (const a of PRIMARIAS) { const e = Object.keys(P.pecas), v = e.map(x => ['', ...Object.keys(P.pecas[x]).filter(q => P.pecas[x][q].armas.includes(a))]); for (let i = 0; i < 120; i++) { const b = {}; e.forEach((x, k) => { const q = v[k][Math.floor(Math.random()*v[k].length)]; if (q) b[x] = q; }); casos.push([a, b, montar(a, b)]); } } const tab = path.join(pasta, 'armas.json').replaceAll('\\', '/'); writeFileSync(tab, JSON.stringify(casos));
function ponte() { // internet de mentira: atrasa nos dois sentidos, sem trocar a ordem
  const pares = new Set(), s = net.createServer(c => { const d = fora ? tls.connect(443, fora.host, { servername:fora.host }) : net.connect(servidor.address().port, '127.0.0.1'), par = [c, d]; pares.add(par); for (const [de, para] of [[c, d], [d, c]]) { let livre = 0; const fila = [], solta = () => { while (fila.length && fila[0][0] <= performance.now()+0.5) { const b = fila.shift()[1]; if (para.writable) para.write(b); } if (fila.length) setTimeout(solta, fila[0][0]-performance.now()); }; de.setNoDelay(true); de.on('data', b => { if (fora && de === c && b.subarray(0, 4).toString() === 'GET ') b = Buffer.from(b.toString('latin1').replace(/^Host:.*$/mi, `Host: ${fora.host}`), 'latin1'); livre = Math.max(livre, performance.now()+ida+Math.random()*varia); fila.push([livre, b]); if (fila.length === 1) setTimeout(solta, livre-performance.now()); }); de.on('error', () => {}); de.on('close', () => { pares.delete(par); para.destroy(); }); } });
  return new Promise(r => s.listen(0, '127.0.0.1', () => r({ porta:s.address().port, derrubar:() => { for (const p of pares) p.forEach(x => x.destroy()); } })));
}
const G = process.env.GODOT || path.join(os.homedir(), 'Ferramentas/godot-4.8/Godot_v4.8-stable_win64_console.exe'), projeto = path.resolve(import.meta.dirname, '../../godot'); let mal = 0; const resumos = {};
async function jogo(papel, extra = [], ouvir = () => {}) {
  const p = await ponte(), f = spawn(G, ['--headless', '--path', projeto, '--', '--teste=res://testes/online.gd', `--papel=${papel}`, `--servidor=${fora && papel === 'solo' ? fora.href : `ws://127.0.0.1:${p.porta}/jogo`}`, ...(fora ? ['--longo'] : []), `--armas=${tab}`, ...extra]); let resto = '';
  const linha = l => { if (/^(CODIGO|DERRUBA|RESUMO)/.test(l)) { if (l.startsWith('DERRUBA')) p.derrubar(); if (l.startsWith('RESUMO')) { const [, k, v] = l.match(/^RESUMO (\S+) (.*)/); (resumos[k] ??= {})[papel] = v; } ouvir(l); } else if (/FALHOU|ERROR|WARNING|   at:/.test(l)) { mal++; console.log(papel, l); } else if (/^ok|^  /.test(l)) console.log(papel, l); };
  for (const o of [f.stdout, f.stderr]) o.on('data', d => { resto += d; const l = resto.split(/\r?\n/); resto = l.pop(); l.forEach(linha); });
  const t = setTimeout(() => { console.log(papel, 'FALHOU: passou do tempo'); mal++; f.kill(); }, fora ? 900000 : 110000); return new Promise(r => f.on('close', c => { clearTimeout(t); if (c) mal++; r(); }));
}
let amigo; const dono = jogo('dono', [], l => { if (l.startsWith('CODIGO')) amigo = jogo('amigo', [`--codigo=${l.split(' ')[1]}`]); }), solo = jogo('solo'); await Promise.all([dono, solo]); await amigo;
for (const [k, v] of Object.entries(resumos)) if (v.dono && v.amigo) { const bom = v.dono === v.amigo; console.log(bom ? 'ok    ' : 'FALHOU', `${k} igual nos dois`, bom ? v.dono.slice(0, 90) : '\n  '+v.dono+'\n  '+v.amigo); if (!bom) mal++; }
if (!resumos.final?.amigo) { console.log('FALHOU sem resumo final'); mal++; }
parar(); rmSync(pasta, { recursive:true }); console.log(fora ? `${mal} falha(s) em ${fora.host}` : `${mal} falha(s) com ${ida*2} a ${(ida+varia)*2} ms de ping`); process.exit(mal ? 1 : 0);
