// Lado do navegador: conexão com o servidor e a "réplica" da partida.
// Você se move na hora (previsão) e o servidor confirma; os outros aparecem 100 ms atrás, suavizados.
import { Partida } from './partida.js';
import { empacotar, abrir, porMeuEstado, eventoDaRede } from './protocolo.js';
const PASSO = 1/60, ATRASO = 100, PREVISTOS = new Set(['tiro', 'recarga', 'recarregou', 'troca', 'passo', 'pulo', 'pouso', 'lancou', 'colocou']);
const mistura = (a, b, k) => a+(b-a)*k, angulo = (a, b, k) => a+Math.atan2(Math.sin(b-a), Math.cos(b-a))*k;

export class Replica extends Partida {
  constructor(ini, enviar, avisar) {
    super({ mapa:ini.mapa, porTime:ini.porTime, elenco:ini.elenco }); this.avisar = (t, d) => { if (!this.mudo) avisar(t, d); };
    this.rede = true; this.enviar = enviar; this.contar = avisar; this.eu = this.jogadores[ini.eu]; this.eu.piloto = false; this.entrada = { ...this.eu.ordem };
    this.seq = ini.seq || 0; this.pendentes = []; this.lote = []; this.fotos = []; this.acum = 0; this.desvio = null; this.pronto = false; this.erro = { x:0, y:0, z:0 }; this.antes = { x:0, y:0, z:0 }; this.objs = new Map(); this.maiorErro = 0;
    for (const id of ini.quebrados || []) this.mundo.paineis[id].vivo = false;
  }
  get comando() { return this.entrada; }
  // no cliente estas coisas só acontecem quando o servidor manda
  criarGranada() {} criarCarga() {} furarParede() { return []; } facada() { return []; } ferir() {} barulho() {}
  escolher(j, id) { super.escolher(j, id); if (this.fase === 'preparo') this.enviar({ t:'arma', id }); }
  relogioServidor() { return performance.now()+this.desvio; }

  atualizar(dt) {
    if (!this.pronto || this.fase === 'final') return;
    this.relogio = Math.max(0, this.relogio-dt); this.interpolar();
    this.acum = Math.min(this.acum+dt, 0.25);
    while (this.acum >= PASSO) { this.acum -= PASSO; this.tique(); }
  }
  tique() {
    const e = this.eu, o = this.entrada, bruto = empacotar(++this.seq, o, e.yaw, e.pitch, this.relogioServidor()-ATRASO), c = abrir(bruto), yaw = e.yaw, pitch = e.pitch;
    o.recarregar = o.granada = o.carga = false; this.antes = { x:e.x, y:e.y, z:e.z };
    this.aplicar(e, c, PASSO); e.yaw = yaw; e.pitch = pitch; e.degrau = Math.abs(e.degrau) < 1e-3 ? 0 : e.degrau;
    this.pendentes.push(c); if (this.pendentes.length > 120) this.pendentes.shift();
    this.lote.push(bruto); if (this.lote.length >= 2) { this.enviar({ t:'c', c:this.lote }); this.lote = []; }
  }
  receber(m) {
    const agora = performance.now(), d = m.ts-agora; this.desvio = this.desvio === null || d > this.desvio ? d : mistura(this.desvio, d, 0.02);
    const nova = m.ev.some(e => e.t === 'preparo');
    Object.assign(this, { fase:m.fase, relogio:m.relogio, placar:m.placar, atacante:m.atacante, rodada:m.rodada });
    if (nova) { this.mundo.reconstruir(); this.fotos = []; this.pendentes = []; this.objs.clear(); this.jogadores.forEach(j => { j.algoz = null; j.degrau = 0; }); this.eu.yaw = m.yaw; this.eu.pitch = 0; }
    this.fotos.push(m); while (this.fotos.length > 40) this.fotos.shift();
    for (const e of m.ev) if (e.ids) for (const id of e.ids) this.mundo.paineis[id].vivo = false;
    this.corrigir(m.eu, nova || !this.pronto); this.pronto = true; this.interpolar();
    for (const e of m.ev) {
      const x = eventoDaRede(e, this); if (e.t === 'morte') { x.e.algoz = x.autor; x.autor.vida = e.vidaAutor; }
      if (e.j === this.eu.id && PREVISTOS.has(e.t)) continue; // já mostrei na hora
      if (e.stats) this.jogadores.forEach((j, i) => { j.stats = e.stats[i]; });
      this.contar(e.t, x);
    }
  }
  corrigir(est, salto) {
    const e = this.eu, x = e.x, y = e.y, z = e.z, yaw = e.yaw, pitch = e.pitch, degrau = e.degrau;
    porMeuEstado(e, est); this.pendentes = this.pendentes.filter(c => c.s > est.ack);
    this.mudo = true; for (const c of this.pendentes) this.aplicar(e, c, PASSO); this.mudo = false; e.yaw = yaw; e.pitch = pitch; e.degrau = degrau;
    const dx = x-e.x, dy = y-e.y, dz = z-e.z, n = Math.hypot(dx, dy, dz); this.ultimoErro = salto ? 0 : n;
    if (salto || n > 2.5) { this.erro = { x:0, y:0, z:0 }; this.antes = { x:e.x, y:e.y, z:e.z }; }
    else if (n > 1e-4) { this.maiorErro = Math.max(this.maiorErro, n); this.erro.x += dx; this.erro.y += dy; this.erro.z += dz; this.antes.x -= dx; this.antes.y -= dy; this.antes.z -= dz; }
  }
  interpolar() {
    const F = this.fotos; if (!F.length) return; const t = this.relogioServidor()-ATRASO; let i = F.length-1; while (i > 0 && F[i].ts > t) i--;
    const a = F[i], b = F[Math.min(i+1, F.length-1)], k = b === a ? 0 : Math.max(0, Math.min(1, (t-a.ts)/(b.ts-a.ts)));
    this.jogadores.forEach((j, q) => {
      if (j === this.eu) return; const A = a.js[q], B = b.js[q], m = n => mistura(A[n], B[n], k); [j.x, j.y, j.z] = [m(0), m(1), m(2)]; j.yaw = angulo(A[3], B[3], k); j.pitch = m(4); j.alt = m(5); j.inclina = m(6); j.atras = m(7); j.mira = m(8); j.coice = m(9); j.vx = m(10); j.vz = m(11);
      const u = F[F.length-1].js[q], f = B[12]; j.vivo = !!(u[12] & 1); j.chao = !!(f & 2); j.correndo = !!(f & 4); j.recarga = f & 8 ? 0.5 : 0; j.vida = u[13]; j.slot = B[14]; j.primaria = B[15]; j.pentes[j.slot] = B[16];
    });
    for (const nome of ['granadas', 'cargas']) this[nome] = b[nome].map(g => {
      let o = this.objs.get(g[0]); if (!o) this.objs.set(g[0], o = { id:g[0] }); const v = a[nome].find(h => h[0] === g[0]) || g;
      o.x = mistura(v[1], g[1], k); o.y = mistura(v[2], g[2], k); o.z = mistura(v[3], g[3], k); if (g[4]) { o.n = g[4]; o.bipe = g[5]; } return o;
    });
  }
  // a tela pode ter 144 quadros/s e a física 60: desenha entre um passo e outro
  comPosicaoSuave(dt, desenhar) {
    const e = this.eu, g = { x:e.x, y:e.y, z:e.z }, k = Math.min(1, this.acum/PASSO), q = Math.exp(-dt*12);
    for (const n of ['x', 'y', 'z']) { this.erro[n] *= q; if (e.vivo) e[n] = mistura(this.antes[n], g[n], k)+this.erro[n]; }
    try { desenhar(); } finally { Object.assign(e, g); }
  }
}

export class Conexao {
  constructor(url, ouvir, aoCair) { this.ws = new WebSocket(url); this.ping = 0; this.aberta = new Promise((ok, falha) => { this.ws.onopen = ok; this.ws.onerror = () => falha(new Error('sem conexão')); });
    this.ws.onmessage = e => { const m = JSON.parse(e.data); if (m.t === 'pong') this.ping = Math.round(performance.now()-m.n); else ouvir(m); }; this.ws.onclose = () => { clearInterval(this.tm); aoCair(); };
    this.tm = setInterval(() => this.enviar({ t:'ping', n:performance.now() }), 2000); }
  enviar(m) { if (this.ws.readyState === 1) this.ws.send(JSON.stringify(m)); }
  fechar() { this.ws.onclose = null; clearInterval(this.tm); this.ws.close(); }
}
