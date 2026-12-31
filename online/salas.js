// Salas da versão Godot. Quem manda na partida é o servidor: entrada, times, comandos, envio do estado e prêmio no fim.
import { randomInt, randomUUID } from 'node:crypto';
import { WebSocketServer } from 'ws';
import { MAPAS } from '../src/mapas.js';
import { DIFICULDADES, PRIMARIAS } from '../src/dados.js';
import { abrir, meuEstado, estadoVisto, eventoParaRede } from '../src/protocolo.js';
import { PartidaOnline } from './partida.js';
import { limparBuilds } from './pecas.js';
import { premio } from './contas.js';

export const VERSAO = 1; // suba quando a conversa entre jogo e servidor mudar: jogo antigo recebe o aviso para atualizar
const PASSO = 1000/60, LETRAS = 'ABCDEFGHJKLMNPQRSTUVWXYZ', MAX_SALAS = 100, VOLTA_MAX = 300, CONTAS_POR_HORA = 20; // VOLTA_MAX: ms de compensação de atraso
const mandar = (ws, m) => { if (ws?.readyState === 1 && ws.bufferedAmount < 1e6) ws.send(JSON.stringify(m)); };
const objeto = v => v && typeof v === 'object' && !Array.isArray(v) ? v : {};

export function ligarSalas(http, contas) {
  const salas = new Map(), novas = new Map(); // novas: contas criadas por endereço nesta hora

  class Sala {
    constructor(op, publica) {
      do this.codigo = Array.from({ length:4 }, () => LETRAS[randomInt(LETRAS.length)]).join(''); while (salas.has(this.codigo));
      this.porTime = op.porTime === 2 ? 2 : 1; this.mapa = Object.hasOwn(MAPAS, op.mapa) ? op.mapa : 'casa'; this.dificuldade = Object.hasOwn(DIFICULDADES, op.dificuldade) ? op.dificuldade : 'normal';
      this.publica = publica; this.bots = !publica; this.gente = []; this.partida = null; salas.set(this.codigo, this);
    }
    get cheia() { return this.gente.length >= this.porTime*2; }
    entrar(ws) {
      const n = t => this.gente.filter(g => g.time === t).length, g = { ws, conta:ws.conta, builds:ws.builds, time:n(0) <= n(1) ? 0 : 1, token:randomUUID(), j:null, pronto:true };
      this.gente.push(g); mandar(ws, { t:'token', codigo:this.codigo, token:g.token }); this.contar(); this.tentar(); return g;
    }
    tentar() { if (this.publica && !this.partida && this.cheia && this.gente.every(g => g.pronto)) this.comecar(); } // partida rápida começa sozinha
    contar() {
      this.gente.forEach((g, i) => mandar(g.ws, { t:'sala', codigo:this.codigo, publica:this.publica, porTime:this.porTime, mapa:this.mapa, dificuldade:this.dificuldade, bots:this.bots, jogando:!!this.partida, eu:i, dono:i === 0,
        jogadores:this.gente.map(h => ({ nome:h.conta.nome, nivel:contas.ver(h.conta).nivel, time:h.time, pronto:h.pronto })) }));
    }
    sair(g, deVez) {
      g.ws = null; if (g.j) { g.j.fila = null; g.j.piloto = true; } // um bot segura o lugar
      if (!this.partida || deVez) { g.j = null; this.gente = this.gente.filter(h => h !== g); }
      if (!this.gente.some(h => h.ws)) { salas.delete(this.codigo); this.partida = null; } else this.contar();
    }
    voltar(ws, token) {
      const g = this.gente.find(h => h.token === token && h.conta === ws.conta); if (!g || !this.partida || !g.j) return null;
      if (g.ws && g.ws !== ws) { const v = g.ws; g.ws = null; v.close(); } g.ws = ws; this.ligar(g); this.contar(); this.iniciarPara(g); return g;
    }
    ligar(g) { g.j.piloto = false; Object.assign(g.j, { fila:[], credito:0, semComando:0, ack:g.j.ack || 0 }); Object.assign(g.j.ordem, { wx:0, wz:0, atirar:false, mirar:false, recarregar:false, granada:false, carga:false }); }
    comecar() {
      if (this.partida) return 'A partida já começou.'; const P = this.porTime, n = [0, 1].map(t => this.gente.filter(g => g.time === t));
      if (n.some(l => l.length > P)) return 'Um dos times tem gente demais.'; if (!this.bots && n.some(l => l.length < P)) return 'Faltam jogadores. Chame mais gente ou ligue os bots.';
      if (!this.gente.every(g => g.pronto)) return 'Espere todos voltarem para a sala.';
      const vagas = Array(P*2).fill(null); n.forEach((l, t) => l.forEach((g, i) => { vagas[t*P+i] = g; }));
      for (const g of this.gente) g.builds = limparBuilds(g.builds, new Set(g.conta.pecas));
      this.ev = []; this.hist = []; this.tiques = 0; this.antes = performance.now(); this.acum = 0;
      const p = this.partida = new PartidaOnline({ mapa:this.mapa, porTime:P, dificuldade:this.dificuldade, elenco:vagas.map(g => g && { nome:g.conta.nome, humano:true, builds:g.builds }), avisar:(t, d) => this.anotar(t, d) });
      p.alvoVisto = (e, atirador) => this.alvoVisto(e, atirador);
      vagas.forEach((g, i) => { if (g) { g.j = p.jogadores[i]; this.ligar(g); } });
      this.humanos = [0, 1].map(t => n[t].length > 0); this.contar(); for (const g of this.gente) this.iniciarPara(g); return null;
    }
    alvoVisto(e, atirador) { // compensa a internet: confere o tiro contra o que o atirador via na tela
      if (!atirador.fila || !atirador.tv) return e; const agora = this.tiques*PASSO, t = Math.max(agora-VOLTA_MAX, Math.min(agora, atirador.tv)), H = this.hist; let i = H.length-1; while (i > 0 && H[i].ts > t) i--; const a = H[i]; if (!a) return e;
      const b = H[Math.min(i+1, H.length-1)], k = b === a ? 0 : Math.max(0, Math.min(1, (t-a.ts)/(b.ts-a.ts))), A = a.js[e.id], B = b.js[e.id], r = { yaw:B.yaw }; for (const c of ['x', 'y', 'z', 'alt', 'inclina', 'atras']) r[c] = A[c]+(B[c]-A[c])*k; return r;
    }
    iniciarPara(g) {
      const p = this.partida; mandar(g.ws, { t:'inicio', mapa:this.mapa, porTime:this.porTime, dificuldade:this.dificuldade, eu:g.j.id, seq:g.j.ack, elenco:p.jogadores.map(j => ({ nome:j.nome, humano:j.humano, builds:this.gente.find(h => h.j === j)?.builds || {} })), quebrados:p.mundo.paineis.filter(q => !q.vivo).map(q => q.id) });
    }
    anotar(t, d) {
      if (!this.partida && t !== 'preparo') return; const e = eventoParaRede(t, d);
      if (t === 'tiro') e.abafada = !!this.partida.arma(d.j).abafada; if (t === 'morte') e.vidaAutor = d.autor.vida; if (t === 'final') e.stats = this.partida.jogadores.map(j => j.stats); if (t === 'preparo') this.hist = []; this.ev.push(e);
    }
    rodar(agora) {
      this.acum = Math.min(this.acum+agora-this.antes, 250); this.antes = agora; const p = this.partida;
      while (this.acum >= PASSO && p.fase !== 'final') {
        this.acum -= PASSO; p.atualizar(1/60); this.tiques++;
        this.hist.push({ ts:this.tiques*PASSO, js:p.jogadores.map(({ x, y, z, alt, inclina, atras, yaw }) => ({ x, y, z, alt, inclina, atras, yaw })) }); if (this.hist.length > 30) this.hist.shift();
        if (this.tiques%2 === 0 || p.fase === 'final') this.fotografar();
      }
      if (p.fase === 'final') this.acabar(p);
    }
    acabar(p) {
      const venceu = p.placar[0] > p.placar[1] ? 0 : 1; this.partida = null;
      for (const g of this.gente) if (g.ws && g.j?.stats.tiros) { // só quem ficou até o fim e jogou de verdade
        const v = g.time === venceu, q = premio({ venceu:v, abates:g.j.stats.abates, contraBots:!this.humanos[1-g.time], dificuldade:this.dificuldade }), antes = contas.ver(g.conta).nivel;
        contas.premiar(g.conta, q, v); const c = contas.ver(g.conta); mandar(g.ws, { t:'premio', ...q, subiu:c.nivel-antes, conta:c });
      }
      this.gente = this.gente.filter(g => { g.j = null; g.pronto = false; return g.ws; }); if (this.gente.length) this.contar(); else salas.delete(this.codigo);
    }
    fotografar() {
      const p = this.partida, r = v => Math.round(v*1e3)/1e3, comum = { t:'q', ts:this.tiques*PASSO, fase:p.fase, relogio:r(p.relogio), placar:p.placar, atacante:p.atacante, rodada:p.rodada, js:p.jogadores.map(estadoVisto),
        granadas:p.granadas.map(g => [g.id, r(g.x), r(g.y), r(g.z)]), cargas:p.cargas.map(c => [c.id, r(c.x), r(c.y), r(c.z), c.n, r(c.bipe)]), ev:this.ev }; this.ev = [];
      for (const g of this.gente) if (g.ws && g.j) mandar(g.ws, { ...comum, eu:meuEstado(g.j), yaw:g.j.yaw });
    }
  }

  async function ola(ws, m) {
    const erro = msg => mandar(ws, { t:'erro', msg }); if (ws.conta || ws.abrindo) return;
    if (m.v !== VERSAO) { mandar(ws, { t:'velho', msg:'Esta versão do jogo é antiga. Atualize para jogar online.' }); return; }
    ws.abrindo = true; let c, chave = null; try { c = await contas.abrir(m.id, m.chave); } catch (e) { console.error('não li a conta:', e.message); erro('As contas estão fora do ar. Tentando de novo.'); ws.close(); return; } finally { ws.abrindo = false; }
    if (ws.readyState !== 1) return;
    if (!c) { // primeira vez, ou conta que este servidor não conhece
      const n = novas.get(ws.ip) || 0; if (n >= CONTAS_POR_HORA) return erro('Muitas contas novas daqui. Tente mais tarde.'); novas.set(ws.ip, n+1); [c, chave] = contas.criar(m.nome);
    } else if (m.nome) contas.renomear(c, m.nome);
    for (const o of wss.clients) if (o !== ws && o.conta === c) { mandar(o, { t:'outro', msg:'Sua conta entrou em outro lugar.' }); o.close(); } // uma conta, um lugar
    ws.conta = c; ws.builds = objeto(m.builds); mandar(ws, { t:'conta', ...contas.ver(c), ...(chave ? { chave } : {}) });
  }
  function entrar(ws, m) {
    const erro = msg => mandar(ws, { t:'erro', msg, entrada:true }), cod = String(m.codigo ?? '').toUpperCase(); let sala = salas.get(cod);
    if (m.modo === 'voltar') { const v = sala?.voltar(ws, String(m.token)); if (!v) return erro('Essa partida já acabou.'); ws.sala = sala; ws.eu = v; return; }
    if (m.modo === 'codigo') { if (!sala) return erro('Não achei essa sala. Confira o código.'); if (sala.partida) return erro('Essa partida já começou.'); if (sala.cheia) return erro('A sala está cheia.'); }
    else {
      sala = m.modo === 'rapida' ? [...salas.values()].find(q => q.publica && !q.partida && !q.cheia && q.porTime === (m.porTime === 2 ? 2 : 1)) : null;
      if (!sala) { if (salas.size >= MAX_SALAS) return erro('O servidor está lotado. Tente daqui a pouco.'); sala = new Sala(m, m.modo === 'rapida'); }
    }
    ws.sala = sala; ws.eu = sala.entrar(ws);
  }
  function tratar(ws, m) {
    if (m.t === 'ping') { mandar(ws, { t:'pong', n:Number(m.n) || 0 }); return; }
    if (m.t === 'ola') { ola(ws, m).catch(e => console.error('erro ao abrir a conta:', e)); return; } if (!ws.conta) return;
    const g = ws.eu, s = ws.sala;
    if (m.t === 'c') { if (!g?.j?.fila || !Array.isArray(m.c)) return; const F = g.j.fila; for (const a of m.c.slice(0, 20)) { const c = abrir(a), ult = F.at(-1)?.s ?? g.j.ack; if (c && c.s > ult) F.push(c); } if (F.length > 40) F.splice(0, F.length-40); return; }
    if (m.t === 'nome') { contas.renomear(ws.conta, m.nome); mandar(ws, { t:'conta', ...contas.ver(ws.conta) }); s?.contar(); return; }
    if (m.t === 'liberar') { const e = contas.liberar(ws.conta, String(m.peca)); if (e) mandar(ws, { t:'erro', msg:e }); mandar(ws, { t:'conta', ...contas.ver(ws.conta) }); return; }
    if (m.t === 'builds') { ws.builds = objeto(m.builds); if (g && !s.partida) g.builds = ws.builds; return; } // na partida em curso vale a build do começo
    if (m.t === 'entrar') { if (!s) entrar(ws, m); return; }
    if (!s || !g) return;
    if (m.t === 'arma') { if (g.j && PRIMARIAS.includes(m.id)) s.partida?.escolher(g.j, m.id); return; }
    if (m.t === 'sair') { ws.sala = ws.eu = null; s.sair(g, true); return; }
    if (s.partida) return;
    if (m.t === 'pronto') { g.pronto = true; g.builds = ws.builds; s.contar(); s.tentar(); return; }
    if (s.publica) return;
    if (m.t === 'time') { g.time = 1-g.time; s.contar(); } else if (g === s.gente[0]) { if (m.t === 'bots') { s.bots = !s.bots; s.contar(); } if (m.t === 'comecar') { const e = s.comecar(); if (e) mandar(ws, { t:'erro', msg:e }); } }
  }

  const wss = new WebSocketServer({ server:http, path:'/jogo', maxPayload:4096, perMessageDeflate:false });
  wss.on('connection', (ws, q) => {
    ws.vivo = true; ws.cota = 200; ws._socket?.setNoDelay?.(true); ws.ip = String(q.headers['x-forwarded-for'] || q.socket.remoteAddress).split(',')[0].trim();
    ws.on('pong', () => { ws.vivo = true; }); ws.on('error', () => {});
    ws.on('message', d => { if (--ws.cota < 0) { ws.close(1008); return; } let m; try { m = JSON.parse(d); } catch { return; } if (m && typeof m === 'object') try { tratar(ws, m); } catch (e) { console.error('mensagem com erro:', e); } });
    ws.on('close', () => { if (ws.sala && ws.eu?.ws === ws) ws.sala.sair(ws.eu, false); });
  });
  const a = setInterval(() => { const t = performance.now(); for (const s of [...salas.values()]) if (s.partida) try { s.rodar(t); } catch (e) { console.error('sala', s.codigo, e); s.partida = null; salas.delete(s.codigo); s.gente.forEach(g => g.ws?.close()); } }, 8);
  const b = setInterval(() => { for (const ws of wss.clients) ws.cota = 200; }, 1000);
  const c = setInterval(() => { for (const ws of wss.clients) { if (!ws.vivo) { ws.terminate(); continue; } ws.vivo = false; ws.ping(); } }, 15000);
  const d = setInterval(() => novas.clear(), 3600000);
  return () => { [a, b, c, d].forEach(clearInterval); for (const ws of wss.clients) ws.terminate(); wss.close(); };
}
