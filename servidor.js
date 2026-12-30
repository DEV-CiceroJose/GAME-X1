// Servidor local mínimo: node servidor.js  (abre em http://localhost:5173)
import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
const raiz = path.dirname(fileURLToPath(import.meta.url)), porta = +process.env.PORT || 5173;
const tipos = { '.html':'text/html; charset=utf-8', '.js':'text/javascript; charset=utf-8', '.css':'text/css; charset=utf-8', '.woff2':'font/woff2' };
http.createServer((q, r) => {
  let alvo; try { alvo = path.join(raiz, decodeURIComponent(new URL(q.url, 'http://x').pathname)); } catch { r.writeHead(400).end(); return; }
  if (alvo.endsWith(path.sep)) alvo += 'index.html';
  if (!alvo.startsWith(raiz+path.sep) || !tipos[path.extname(alvo)]) { r.writeHead(404).end(); return; }
  fs.readFile(alvo, (e, d) => e ? r.writeHead(404).end() : r.writeHead(200, { 'Content-Type':tipos[path.extname(alvo)], 'Cache-Control':'no-cache' }).end(d));
}).listen(porta, '127.0.0.1', () => console.log('Jogo rodando em http://localhost:'+porta+'  (feche esta janela para parar)'));
