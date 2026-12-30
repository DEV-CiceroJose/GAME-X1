// Servidor do jogo: entrega os arquivos e cuida das partidas online.
//   node servidor.js                  só neste computador
//   HOST=0.0.0.0 node servidor.js     aberto para a rede (jogar-rede.bat faz isso)
import http from 'node:http'; import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
import { ligarSalas } from './salas.js';
const raiz = path.dirname(fileURLToPath(import.meta.url)), porta = process.env.PORT ? +process.env.PORT : 5173, host = process.env.HOST || '127.0.0.1';
const tipos = { '.html':'text/html; charset=utf-8', '.js':'text/javascript; charset=utf-8', '.css':'text/css; charset=utf-8', '.woff2':'font/woff2' };
const publico = /^(index\.html|estilo\.css|(src|vendor)[\\/][\w.-]+)$/; // só o que o jogo usa
export const servidor = http.createServer((q, r) => {
  let rel; try { rel = path.normalize(decodeURIComponent(new URL(q.url, 'http://x').pathname)).replace(/^[\\/]+/, '') || 'index.html'; } catch { r.writeHead(400).end(); return; }
  if (!publico.test(rel) || !tipos[path.extname(rel)]) { r.writeHead(404).end(); return; }
  fs.readFile(path.join(raiz, rel), (e, d) => e ? r.writeHead(404).end() : r.writeHead(200, { 'Content-Type':tipos[path.extname(rel)], 'Cache-Control':'no-cache' }).end(d));
});
export const parar = ligarSalas(servidor);
servidor.on('error', e => { console.log(e.code === 'EADDRINUSE' ? `O jogo já está aberto em http://localhost:${porta}` : e.message); process.exit(1); });
servidor.listen(porta, host, () => {
  console.log(`Jogo rodando em http://localhost:${servidor.address().port}  (feche esta janela para parar)`);
  if (host === '0.0.0.0') for (const l of Object.values(os.networkInterfaces())) for (const i of l) if (i.family === 'IPv4' && !i.internal) console.log(`Na mesma rede: http://${i.address}:${porta}`);
});
