// Servidor online da versão Godot.  node online/servidor.js
//   BANCO: endereço do Postgres no Neon (segredo, só no painel da hospedagem). Sem ele, as contas ficam num arquivo
//   PORT (5180)  HOST (127.0.0.1)  CONTAS (online/dados/contas.json; "nenhum" não grava)
import http from 'node:http'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
import { ligarSalas } from './salas.js'; import { Contas } from './contas.js'; import { Arquivo, Neon } from './guarda.js';
const porta = process.env.PORT ? +process.env.PORT : 5180, host = process.env.HOST || '127.0.0.1', onde = process.env.CONTAS || path.join(path.dirname(fileURLToPath(import.meta.url)), 'dados', 'contas.json');
if (process.env.RENDER && !process.env.BANCO) { console.error('Falta a variável BANCO: o disco daqui se apaga e as contas sumiriam.'); process.exit(1); }
const guarda = process.env.BANCO ? new Neon(process.env.BANCO, process.env.BANCO_HTTP) : new Arquivo(onde === 'nenhum' ? null : onde); if (guarda.preparar) await guarda.preparar();
export const contas = new Contas(guarda);
export const servidor = http.createServer((q, r) => { r.writeHead(q.url === '/' ? 200 : 404, { 'Content-Type':'text/plain; charset=utf-8' }).end(q.url === '/' ? 'Brecha online' : ''); });
const desligar = ligarSalas(servidor, contas);
export const parar = () => { desligar(); servidor.close(); return contas.fechar(); };
for (const s of ['SIGINT', 'SIGTERM', 'SIGHUP']) process.on(s, async () => { desligar(); await contas.fechar(); process.exit(0); });
servidor.on('error', e => { console.log(e.code === 'EADDRINUSE' ? 'O servidor online já está aberto.' : e.message); process.exit(1); });
servidor.listen(porta, host, () => console.log(`Servidor online do Brecha na porta ${servidor.address().port} (feche esta janela para parar)`));
