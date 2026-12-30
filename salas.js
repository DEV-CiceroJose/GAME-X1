// Salas online: quem manda na partida é o servidor. Aqui ficam entrada, times, comandos e envio do estado.
import { randomInt, randomUUID } from 'node:crypto';
import { WebSocketServer } from 'ws';
import { Partida } from './src/partida.js';
import { MAPAS } from './src/mapas.js';
import { DIFICULDADES, PRIMARIAS } from './src/dados.js';
import { abrir, meuEstado, estadoVisto, eventoParaRede } from './src/protocolo.js';
const PASSO = 1000/60, LETRAS = 'ABCDEFGHJKLMNPQRSTUVWXYZ', MAX_SALAS = 100, VOLTA_MAX = 300; // ms de compensação de atraso
const salas = new Map();
const limpar = n => String(n ?? '').replace(/[^\p{L}\p{N} _.-]/gu, '').trim().slice(0, 14) || 'Jogador';
const mandar = (c, m) => { if (c.ws?.readyState === 1 && c.ws.bufferedAmount < 1e6) c.ws.send(typeof m === 'string' ? m : JSON.stringify(m)); };

class Sala {
  constructor(op, publica) {
    do this.codigo = Array.from({ length:4 }, () => LETRAS[randomInt(LETRAS.length)]).join(''); while (salas.has(this.codigo));
    this.porTime = op.porTime === 2 ? 2 : 1; this.mapa = Object.hasOwn(MAPAS, op.mapa) ? op.mapa : 'casa'; this.dificuldade = Object.hasOwn(DIFICULDADES, op.dificuldade) ? op.dificuldade : 'normal';
    this.publica = publica; this.bots = !publica; this.gente = []; this.partida = null; salas.set(this.codigo, this);
  }
  get cheia() { return this.gente.length >= this.porTime*2; }
  entrar(ws, nome) {
    const n = t => this.gente.filter(g => g.time === t).length, g = { ws, nome:limpar(nome), time:n(0) <= n(1) ? 0 : 1, token:randomUUID(), j:null, pronto:true }; this.gente.push(g); mandar(g, { t:'token', codigo:this.codigo, token:g.token }); this.contar();
    this.tentar(); return g;
  }
  tentar() { if (this.publica && !this.partida && this.cheia && this.gente.every(g => g.pronto)) this.comecar(); } // partida rápida começa sozinha
  contar() { this.gente.forEach((g, i) => mandar(g, { t:'sala', codigo:this.codigo, publica:this.publica, porTime:this.porTime, mapa:this.mapa, bots:this.bots, jogando:!!this.partida, eu:i, dono:i === 0, jogadores:this.gente.map(h => ({ nome:h.nome, time:h.time, on:!!h.ws, pronto:h.pronto })) })); }
  sair(g, deVez) {
    g.ws = null;
    if (this.partida && !deVez) { if (g.j) { g.j.fila = null; g.j.piloto = true; } } // caiu: um bot segura o lugar até voltar
    else { if (g.j) { g.j.fila = null; g.j.piloto = true; g.j = null; } this.gente = this.gente.filter(h => h !== g); }
    if (!this.gente.some(h => h.ws)) { salas.delete(this.codigo); this.partida = null; return; } this.contar();
  }
  voltar(ws, token) { const g = this.gente.find(h => h.token === token); if (!g || !this.partida || !g.j) return null; if (g.ws) { const v = g.ws; g.ws = null; v.dono = null; v.close(); } g.ws = ws; this.ligar(g); this.contar(); this.iniciarPara(g); return g; }
  ligar(g) { g.j.piloto = false; Object.assign(g.j, { fila:[], credito:0, semComando:0, ack:g.j.ack || 0 }); Object.assign(g.j.ordem, { wx:0, wz:0, atirar:false, mirar:false, recarregar:false, granada:false, carga:false }); }
  comecar() {
    if (this.partida) return 'A partida já começou.'; const P = this.porTime, n = [0, 1].map(t => this.gente.filter(g => g.time === t));
    if (n[0].length > P || n[1].length > P) return 'Um dos times tem gente demais.'; if (!this.bots && (n[0].length < P || n[1].length < P)) return 'Faltam jogadores. Chame mais gente ou ligue os bots.';
    const vagas = Array(P*2).fill(null); n.forEach((l, t) => l.forEach((g, i) => { vagas[t*P+i] = g; }));
    this.ev = []; this.hist = []; this.tiques = 0; this.antes = performance.now(); this.acum = 0;
    const sala = this, p = this.partida = new Partida({ mapa:this.mapa, porTime:P, dificuldade:this.dificuldade, elenco:vagas.map(g => g && { nome:g.nome, humano:true }), avisar:(t, d) => sala.anotar(t, d) });
    p.alvoVisto = (e, atirador) => { // compensa a internet: confere o tiro contra o que o atirador via na tela
      if (!atirador.fila || !atirador.tv) return e; const agora = sala.tiques*PASSO, t = Math.max(agora-VOLTA_MAX, Math.min(agora, atirador.tv)), H = sala.hist; let i = H.length-1; while (i > 0 && H[i].ts > t) i--; const a = H[i]; if (!a) return e;
      const b = H[Math.min(i+1, H.length-1)], k = b === a ? 0 : Math.max(0, Math.min(1, (t-a.ts)/(b.ts-a.ts))), A = a.js[e.id], B = b.js[e.id], r = { yaw:B.yaw }; for (const c of ['x', 'y', 'z', 'alt', 'inclina', 'atras']) r[c] = A[c]+(B[c]-A[c])*k; return r;
    };
    vagas.forEach((g, i) => { if (g) { g.j = p.jogadores[i]; this.ligar(g); } }); this.contar(); for (const g of this.gente) this.iniciarPara(g); return null;
  }
  iniciarPara(g) { const p = this.partida; mandar(g, { t:'inicio', mapa:this.mapa, porTime:this.porTime, eu:g.j.id, seq:g.j.ack, elenco:p.jogadores.map(j => ({ nome:j.nome, humano:j.humano })), quebrados:p.mundo.paineis.filter(q => !q.vivo).map(q => q.id) }); g.novo = true; }
  anotar(t, d) {
    if (!this.partida && t !== 'preparo') return; const e = eventoParaRede(t, d);
    if (t === 'morte') e.vidaAutor = d.autor.vida; if (t === 'final') e.stats = this.partida.jogadores.map(j => j.stats); if (t === 'preparo') this.hist = []; this.ev.push(e);
  }
  rodar(agora) {
    this.acum = Math.min(this.acum+agora-this.antes, 250); this.antes = agora; const p = this.partida;
    while (this.acum >= PASSO && p.fase !== 'final') {
      this.acum -= PASSO; p.atualizar(1/60); this.tiques++;
      this.hist.push({ ts:this.tiques*PASSO, js:p.jogadores.map(({ x, y, z, alt, inclina, atras, yaw }) => ({ x, y, z, alt, inclina, atras, yaw })) }); if (this.hist.length > 30) this.hist.shift();
      if (this.tiques%2 === 0 || p.fase === 'final') this.fotografar();
    }
    if (p.fase === 'final') { this.partida = null; this.gente = this.gente.filter(g => { g.j = null; g.pronto = false; return g.ws; }); if (this.gente.length) this.contar(); else salas.delete(this.codigo); }
  }
  fotografar() {
    const p = this.partida, r = v => Math.round(v*1e3)/1e3, comum = { t:'q', ts:this.tiques*PASSO, fase:p.fase, relogio:r(p.relogio), placar:p.placar, atacante:p.atacante, rodada:p.rodada, js:p.jogadores.map(estadoVisto),
      granadas:p.granadas.map(g => [g.id, r(g.x), r(g.y), r(g.z)]), cargas:p.cargas.map(c => [c.id, r(c.x), r(c.y), r(c.z), c.n, r(c.bipe)]), ev:this.ev }; this.ev = [];
    for (const g of this.gente) if (g.ws && g.j) { const m = { ...comum, eu:meuEstado(g.j), yaw:g.j.yaw }; if (g.novo) { g.novo = false; if (!m.ev.some(e => e.t === 'preparo')) m.yaw = g.j.yaw; } mandar(g, m); }
  }
}

function tratar(ws, m) {
  const g = ws.eu, s = ws.sala;
  if (m.t === 'ping') { mandar({ ws }, { t:'pong', n:Number(m.n) || 0 }); return; }
  if (m.t === 'entrar') {
    if (s) return; const erro = msg => mandar({ ws }, { t:'erro', msg });
    const cod = String(m.codigo ?? '').toUpperCase(); let sala = salas.get(cod);
    if (m.modo === 'voltar') { const v = sala?.voltar(ws, String(m.token)); if (!v) return erro('Essa partida já acabou.'); ws.sala = sala; ws.eu = v; return; }
    if (m.modo === 'codigo') { if (!sala) return erro('Não achei essa sala. Confira o código.'); if (sala.partida) return erro('Essa partida já começou.'); if (sala.cheia) return erro('A sala está cheia.'); }
    else { sala = m.modo === 'rapida' ? [...salas.values()].find(q => q.publica && !q.partida && !q.cheia && q.porTime === (m.porTime === 2 ? 2 : 1)) : null; if (!sala) { if (salas.size >= MAX_SALAS) return erro('O servidor está lotado. Tente daqui a pouco.'); sala = new Sala(m, m.modo === 'rapida'); } }
    ws.sala = sala; ws.eu = sala.entrar(ws, m.nome); return;
  }
  if (!s || !g) return;
  if (m.t === 'c') { if (g.j?.fila && Array.isArray(m.c)) for (const a of m.c.slice(0, 20)) { const c = abrir(a), ult = g.j.fila.at(-1)?.s ?? g.j.ack; if (c && c.s > ult) g.j.fila.push(c); } if (g.j?.fila?.length > 40) g.j.fila.splice(0, g.j.fila.length-40); return; }
  if (m.t === 'arma') { if (g.j && PRIMARIAS.includes(m.id)) s.partida?.escolher(g.j, m.id); return; }
  if (m.t === 'sair') { ws.sala = ws.eu = null; s.sair(g, true); return; }
  if (s.partida) return;
  if (m.t === 'pronto') { g.pronto = true; s.contar(); s.tentar(); return; }
  if (m.t === 'time' && !s.publica) { g.time = 1-g.time; s.contar(); } else if (g === s.gente[0]) { if (m.t === 'bots' && !s.publica) { s.bots = !s.bots; s.contar(); } if (m.t === 'comecar' && !s.publica) { const e = s.comecar(); if (e) mandar(g, { t:'erro', msg:e }); } }
}

export function ligarSalas(http) {
  const wss = new WebSocketServer({ server:http, path:'/jogo', maxPayload:4096, perMessageDeflate:false });
  wss.on('connection', ws => {
    ws.vivo = true; ws.cota = 200; ws._socket?.setNoDelay?.(true);
    ws.on('pong', () => { ws.vivo = true; }); ws.on('error', () => {});
    ws.on('message', d => { if (--ws.cota < 0) { ws.close(1008); return; } let m; try { m = JSON.parse(d); } catch { return; } if (m && typeof m === 'object') try { tratar(ws, m); } catch (e) { console.error('mensagem com erro:', e.message); } });
    ws.on('close', () => { if (ws.sala && ws.eu?.ws === ws) ws.sala.sair(ws.eu, false); });
  });
  const a = setInterval(() => { const t = performance.now(); for (const s of [...salas.values()]) if (s.partida) try { s.rodar(t); } catch (e) { console.error('sala', s.codigo, e); s.partida = null; salas.delete(s.codigo); s.gente.forEach(g => g.ws?.close()); } }, 8);
  const b = setInterval(() => { for (const ws of wss.clients) ws.cota = 200; }, 1000);
  const c = setInterval(() => { for (const ws of wss.clients) { if (!ws.vivo) { ws.terminate(); continue; } ws.vivo = false; ws.ping(); } }, 15000);
  return () => { [a, b, c].forEach(clearInterval); for (const ws of wss.clients) ws.terminate(); wss.close(); };
}
