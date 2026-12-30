// Regras da partida. Não sabe nada de tela: só avisa o que aconteceu por eventos.
import { ARMAS, PRIMARIAS, REGRAS as R, NOMES, DIFICULDADES } from './dados.js';
import { Mundo, raioCaixa, normal } from './mundo.js';
import { MAPAS } from './mapas.js';
import { Bot } from './bot.js';

export const RAIO = 0.3, DEITADO = 0.52;
export const quantoDeita = j => Math.max(0, Math.min(1, (1.15-j.alt)/(1.15-DEITADO))); // 0 em pé, 1 deitado
export const frente = (yaw, pitch) => { const c = Math.cos(pitch); return { x:-Math.sin(yaw)*c, y:Math.sin(pitch), z:-Math.cos(yaw)*c }; };
// sorteio com semente: servidor e cliente espalham as balas exatamente igual
export const semear = s => { s = Math.imul(s ^ 0x9e3779b9, 0x85ebca6b) >>> 0; return () => { s = (s+0x6d2b79f5) >>> 0; let t = Math.imul(s ^ (s >>> 15), 1 | s); t = (t+Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0)/4294967296; }; };
const sortear = l => l[Math.floor(Math.random()*l.length)];

export class Partida {
  constructor({ mapa = 'casa', porTime = 1, dificuldade = 'normal', primaria = 'rifle', avisar = () => {}, elenco = null }) {
    this.mundo = new Mundo(MAPAS[mapa]); this.mapaId = mapa; this.porTime = porTime; this.avisar = avisar;
    this.placar = [0, 0]; this.rodada = 0; this.tempoTotal = 0; this.jogadores = []; this.comeco = Math.random() < 0.5 ? 0 : 1;
    const nomes = [...NOMES].sort(() => Math.random()-0.5);
    for (let t = 0; t < 2; t++) for (let i = 0; i < porTime; i++) {
      const vindo = elenco && elenco[t*porTime+i], humano = elenco ? !!vindo?.humano : !t && !i, j = { id:this.jogadores.length, time:t, vaga:i, humano, piloto:!humano, nome:vindo?.nome || (humano ? 'Você' : nomes.pop()), primaria, ordem:{},
        stats:{ abates:0, mortes:0, dano:0, tiros:0, acertos:0, cabecas:0 } };
      this.jogadores.push(j); j.bot = new Bot(this, j, DIFICULDADES[t || elenco ? dificuldade : 'normal']);
    }
    this.eu = this.jogadores[0]; this.novaRodada();
  }
  novaRodada() {
    this.rodada++; this.fase = 'preparo'; this.relogio = R.preparo; this.granadas = []; this.cargas = [];
    this.atacante = (this.comeco+this.rodada) % 2; // os lados trocam a cada rodada
    this.mundo.reconstruir();
    const m = this.mundo.mapa, vagas = []; vagas[this.atacante] = sortear(m.ataque); vagas[1-this.atacante] = sortear(m.defesa);
    for (const j of this.jogadores) {
      const [x, z] = vagas[j.time][j.vaga]; if (j.piloto) j.primaria = sortear(PRIMARIAS);
      Object.assign(j, { x, z, y:0, vx:0, vy:0, vz:0, yaw:j.time === this.atacante ? Math.atan2(x, z) : Math.atan2(-x, -z)+Math.PI, pitch:0, coice:0, abre:0, vida:R.vida, vivo:true, chao:true, degrau:0, queda:0,
        alt:1.8, atras:0, inclina:0, correndo:false, slot:0, espera:0, recarga:0, granadas:R.granadas, cargas:R.cargas, mira:0, soltou:true, passo:0, algoz:null });
      this.encher(j); j.bot.reiniciar();
    }
    this.avisar('preparo', {});
  }
  get comando() { return this.eu.ordem; }
  encher(j) { j.pentes = [ARMAS[j.primaria].pente, ARMAS.pistola.pente, 0]; }
  armaId(j) { return j.slot === 0 ? j.primaria : j.slot === 1 ? 'pistola' : 'faca'; }
  arma(j) { return ARMAS[this.armaId(j)]; }
  escolher(j, id) { if (this.fase === 'preparo' && PRIMARIAS.includes(id)) { j.primaria = id; this.encher(j); this.avisar('troca', { j }); } }
  vivos(t) { return this.jogadores.filter(j => j.time === t && j.vivo); }
  olhos(j) { // posição da câmera, já com a inclinação e sem atravessar parede
    const s = j.inclina*0.45, y = j.y+j.alt-0.2-Math.abs(j.inclina)*0.08, dx = Math.cos(j.yaw)*Math.sign(s), dz = -Math.sin(j.yaw)*Math.sign(s);
    let d = Math.abs(s); if (d > 0.02) d = Math.max(0, Math.min(d, this.mundo.raio(j.x, y, j.z, dx, 0, dz, d+0.12).t-0.12));
    return { x:j.x+dx*d, y, z:j.z+dz*d };
  }

  atualizar(dt) {
    if (this.fase === 'final') return;
    this.tempoTotal += dt; this.relogio -= dt;
    for (const j of this.jogadores) if (j.fila) this.consumir(j, dt); else if (j.vivo) { if (j.piloto) j.bot.pensar(dt); this.mexer(j, dt); if (this.fase === 'jogo') this.usarArma(j, dt); }
    this.moverGranadas(dt); this.cuidarCargas(dt);
    if (this.fase === 'preparo' && this.relogio <= 0) { this.fase = 'jogo'; this.relogio = R.rodada; this.avisar('valendo', {}); }
    else if (this.fase === 'jogo') {
      const a = this.vivos(0).length, b = this.vivos(1).length;
      if (!a || !b) this.encerrar(a ? 0 : b ? 1 : 1-this.atacante, 'eliminacao');
      else if (this.relogio <= 0) this.encerrar(1-this.atacante, 'tempo');
    } else if (this.fase === 'fim' && this.relogio <= 0) {
      if (Math.max(...this.placar) >= R.vitorias) { this.fase = 'final'; this.avisar('final', { venceu:this.placar[0] > this.placar[1] }); } else this.novaRodada();
    }
  }
  // ---- jogador online: os comandos chegam numerados e cada um vale 1/60 s ----
  consumir(j, dt) {
    j.credito = Math.min(15, j.credito+1.02); j.semComando++; // o crédito impede correr mais rápido mandando comandos demais
    let n = 0; const max = j.fila.length > 3 ? 3 : 1;
    while (j.fila.length && j.credito >= 1 && n < max) { this.aplicar(j, j.fila.shift(), dt); j.credito--; j.semComando = 0; n++; }
    if (j.semComando > 15) this.aplicar(j, { s:j.ack, wx:0, wz:0, yaw:j.yaw, pitch:j.pitch, slot:j.slot, inclinar:0, agachar:j.ordem.agachar, deitar:j.ordem.deitar }, dt); // conexão caiu: fica parado
  }
  aplicar(j, c, dt) {
    const o = j.ordem; o.wx = c.wx; o.wz = c.wz; o.pular = !!c.pular; o.correr = !!c.correr; o.agachar = !!c.agachar; o.deitar = !!c.deitar; o.atirar = !!c.atirar; o.mirar = !!c.mirar; o.inclinar = c.inclinar; o.slot = c.slot;
    o.recarregar = !!(o.recarregar || c.recarregar); o.granada = !!c.granada; o.carga = !!c.carga;
    j.yaw = c.yaw; j.pitch = c.pitch; j.semente = c.s; j.tv = c.tv; j.ack = c.s;
    if (j.vivo) { this.mexer(j, dt); if (this.fase === 'jogo') this.usarArma(j, dt); }
  }
  // pontos que a versão do cliente troca (lá, só o servidor decide dano e destruição)
  criarGranada(g) { this.granadas.push(g); }
  criarCarga(c) { this.cargas.push(c); }
  furarParede(p, dano) { return this.mundo.danificar(p, dano); }
  facada(f, p, dano) { return this.mundo.estourar(f.x, f.y, f.z, p.tipo === 'tabua' ? 1.05 : 0.45, dano, p.tipo); }
  alvoVisto(e) { return e; }

  encerrar(time, motivo) { this.placar[time]++; this.fase = 'fim'; this.relogio = R.fim; this.avisar('fimRodada', { time, motivo }); }

  mexer(j, dt) {
    const o = j.ordem, preso = this.fase === 'preparo', a = this.arma(j);
    let wx = preso ? 0 : o.wx, wz = preso ? 0 : o.wz; const m = Math.hypot(wx, wz); if (m > 1) { wx /= m; wz /= m; }
    // agachar e deitar (só levanta se couber)
    const quer = o.deitar ? DEITADO : o.agachar ? 1.25 : 1.8, nova = j.alt+(quer-j.alt)*Math.min(1, dt*(o.deitar || j.alt < 1.1 ? 8 : 13));
    if (nova < j.alt || this.mundo.livre(j.x, j.y, j.z, RAIO, nova-0.05)) j.alt = nova;
    const f = frente(j.yaw, 0), paraFrente = m > 0.1 && (wx*f.x+wz*f.z)/Math.min(1, m) > 0.45;
    j.correndo = !!o.correr && paraFrente && !o.agachar && j.alt > 1.4 && !o.mirar && !o.atirar && !j.recarga;
    j.inclina += ((j.correndo || j.alt < 1 ? 0 : o.inclinar)-j.inclina)*Math.min(1, dt*12);
    j.mira += ((o.mirar && !j.recarga && a.zoom < 1 && !preso ? 1 : 0)-j.mira)*Math.min(1, dt*13);
    const v = (j.correndo ? R.correr : R.andar)*a.vel*(1-0.4*j.mira)*(j.alt < 0.9 ? 0.3 : j.alt < 1.5 ? 0.55 : 1), k = 1-Math.exp(-dt*(j.chao ? 14 : 3));
    j.vx += (wx*v-j.vx)*k; j.vz += (wz*v-j.vz)*k;
    if (o.pular && j.chao && !preso && j.alt > 1.1) { j.vy = R.pulo; j.chao = false; this.avisar('pulo', { j }); }
    j.vy -= R.gravidade*dt; const noAr = !j.chao;
    this.mundo.mover(j, dt, RAIO, j.alt-0.05);
    if (noAr && j.chao && j.queda > 4) this.avisar('pouso', { j });
    if (j.alt < 1) { const s = Math.sin(j.yaw), c = Math.cos(j.yaw); j.atras = Math.min(1.35, this.mundo.raio(j.x, j.y+0.25, j.z, s, 0, c, 1.35).t); } else j.atras = 0; // corpo encolhe em vez de atravessar a parede
    j.degrau *= Math.exp(-dt*14);
    if (j.chao) { j.passo += Math.hypot(j.vx, j.vz)*dt; if (j.passo > 2.1) { j.passo = 0; this.avisar('passo', { j }); if (j.alt > 1.4) this.barulho(j, j.correndo ? 9 : 4); } }
    j.coice *= Math.exp(-dt*9); j.abre *= Math.exp(-dt*7);
  }
  barulho(j, raio) { for (const e of this.jogadores) if (e.time !== j.time && e.vivo) e.bot.ouvir(j, raio); }

  espalhamento(j) {
    const a = this.arma(j), vel = Math.hypot(j.vx, j.vz)/R.andar;
    return (a.spread+(a.mira-a.spread)*j.mira)*(1+0.45*vel+(j.chao ? 0 : 1)-(j.alt < 0.9 ? 0.35 : j.alt < 1.5 ? 0.2 : 0))+j.abre*(1-0.6*j.mira)+(j.chao ? 0 : 0.01);
  }
  usarArma(j, dt) {
    const o = j.ordem; j.espera = Math.max(0, j.espera-dt);
    if (o.slot !== j.slot && o.slot >= 0 && o.slot < 3) { j.slot = o.slot; j.recarga = 0; j.espera = 0.25; j.mira = 0; j.soltou = false; this.avisar('troca', { j }); }
    const a = this.arma(j);
    if (j.recarga > 0) { j.recarga -= dt; if (j.recarga <= 0) { j.recarga = 0; j.pentes[j.slot] = a.pente; this.avisar('recarregou', { j }); } }
    if (!o.atirar) j.soltou = true;
    if (a.pente && !j.recarga && j.pentes[j.slot] < a.pente && (o.recarregar || j.pentes[j.slot] === 0) && !j.espera) { j.recarga = a.recarga; this.avisar('recarga', { j }); }
    if (!j.espera) o.recarregar = false; // R apertado entre dois tiros fica guardado
    if (o.granada && j.granadas > 0) {
      j.granadas--; const f = frente(j.yaw, j.pitch+0.1), e = this.olhos(j), s = 13;
      this.criarGranada({ id:this.proxId = (this.proxId || 0)+1, dono:j, x:e.x, y:e.y, z:e.z, vx:f.x*s+j.vx*0.4, vy:f.y*s+1, vz:f.z*s+j.vz*0.4, t:1.6 }); this.avisar('lancou', { j });
    }
    if (o.carga && j.cargas > 0) {
      const c = this.alvoCarga(j); if (c) { j.cargas--; this.criarCarga({ id:this.proxId = (this.proxId || 0)+1, ...c, dono:j, t:R.cargaTempo, bipe:0 }); this.avisar('colocou', { j }); }
    }
    o.granada = o.carga = false;
    if (!o.atirar || !(a.auto || j.soltou) || j.espera || j.recarga || (a.pente && !j.pentes[j.slot])) return;
    j.soltou = false; j.espera = a.cad; this.disparar(j, a);
  }
  alvoCarga(j) {
    const e = this.olhos(j), f = frente(j.yaw, j.pitch), h = this.mundo.raio(e.x, e.y, e.z, f.x, f.y, f.z, 2.2);
    return h.painel && !h.n[1] ? { x:e.x+f.x*h.t, y:Math.min(1.5, Math.max(0.9, e.y+f.y*h.t)), z:e.z+f.z*h.t, n:h.n } : null;
  }
  disparar(j, a) {
    if (a.pente) j.pentes[j.slot]--; j.stats.tiros++;
    const sp = this.espalhamento(j), o = this.olhos(j), danos = new Map(), rastros = [], caidos = [], sorte = j.semente ? semear(j.semente) : Math.random; let cabeca = false;
    for (let b = 0; b < a.balas; b++) {
      const r = Math.sqrt(sorte())*sp, an = sorte()*Math.PI*2, d = frente(j.yaw+Math.cos(an)*r, j.pitch+j.coice+Math.sin(an)*r);
      const moles = [], w = this.mundo.raio(o.x, o.y, o.z, d.x, d.y, d.z, a.corpo || 90, moles); let t = w.t, alvo = null, cab = false;
      for (const e of this.jogadores) if (e.vivo && e.time !== j.time) {
        const c = this.caixas(this.alvoVisto(e, j), a.corpo ? 0.3 : 0), hc = raioCaixa(o.x, o.y, o.z, d.x, d.y, d.z, c.cabeca), hs = c.corpo.map(k => raioCaixa(o.x, o.y, o.z, d.x, d.y, d.z, k));
        for (const hb of hs) if (hb >= 0 && hb < t) { t = hb; alvo = e; cab = false; } if (hc >= 0 && hc < t) { t = hc; alvo = e; cab = true; }
      }
      let forca = 1; const furos = [];
      for (const m of moles) { // gesso e tábua não param a bala, só enfraquecem
        if (m.t > t) break;
        furos.push({ x:o.x+d.x*m.t, y:o.y+d.y*m.t, z:o.z+d.z*m.t, n:m.n, painel:m.painel });
        if (a.corpo) { const f = furos[0]; caidos.push(...this.facada(f, m.painel, a.parede)); t = m.t; alvo = null; break; }
        forca *= m.painel.tipo === 'tabua' ? 0.8 : 0.6; caidos.push(...this.furarParede(m.painel, a.parede));
      }
      if (alvo) { const q = Math.min(1, Math.max(0, (t-a.perto)/(a.longe-a.perto))); danos.set(alvo, (danos.get(alvo) || 0)+a.dano*forca*(1-(1-a.min)*q)*(cab ? a.cabeca : 1)); cabeca = cabeca || cab; }
      rastros.push({ x:o.x+d.x*t, y:o.y+d.y*t, z:o.z+d.z*t, n:alvo || t < w.t ? null : w.n, tipo:w.tipo, alvo:!!alvo, furos });
    }
    this.avisar('tiro', { j, arma:this.armaId(j), rastros }); if (caidos.length) this.avisar('quebrou', { caidos, x:o.x, z:o.z });
    j.coice += a.coice*(1-0.25*j.mira)*(j.alt < 0.9 ? 0.6 : j.alt < 1.5 ? 0.8 : 1); j.abre = Math.min(0.05, j.abre+a.spread*0.12);
    if (danos.size) { j.stats.acertos++; if (cabeca) j.stats.cabecas++; }
    for (const [e, d] of danos) this.ferir(e, d, j, cabeca, this.armaId(j));
    this.barulho(j, a.corpo ? 6 : 24);
  }
  caixas(e, g = 0) {
    const h = e.y+e.alt, s = e.inclina*0.4, x = e.x+Math.cos(e.yaw)*s, z = e.z-Math.sin(e.yaw)*s;
    const corpo = [], q = (cx, cz, r, y1) => corpo.push({ x0:cx-r-g, x1:cx+r+g, y0:e.y, y1:y1+g, z0:cz-r-g, z1:cz+r+g });
    if (e.alt < 0.9) for (let a = 0.35; a <= Math.max(0.36, e.atras); a += 0.45) q(e.x+Math.sin(e.yaw)*a, e.z+Math.cos(e.yaw)*a, 0.28, e.y+0.42); else q(e.x, e.z, 0.36, h-0.4);
    return { corpo, cabeca:{ x0:x-0.23, x1:x+0.23, y0:h-0.4, y1:h+0.08, z0:z-0.23, z1:z+0.23 } };
  }
  pontos(e) { // onde dá para enxergar alguém: cabeça, peito, ombros e pernas
    const s = Math.sin(e.yaw), c = Math.cos(e.yaw), l = [this.olhos(e)];
    if (e.alt < 0.9) for (const a of [0.4, 1.1]) { const q = Math.min(a, e.atras); l.push({ x:e.x+s*q, y:e.y+0.25, z:e.z+c*q }); }
    else l.push({ x:e.x, y:e.y+e.alt*0.58, z:e.z }, { x:e.x+c*0.28, y:e.y+e.alt*0.68, z:e.z-s*0.28 }, { x:e.x-c*0.28, y:e.y+e.alt*0.68, z:e.z+s*0.28 }, { x:e.x, y:e.y+0.3, z:e.z });
    return l;
  }
  ferir(e, dano, autor, cabeca, arma) {
    if (!e.vivo || this.fase !== 'jogo') return;
    dano = Math.min(e.vida, Math.round(dano)); if (dano <= 0) return; e.vida -= dano; if (autor !== e) autor.stats.dano += dano;
    e.bot.ferido(autor); this.avisar('dano', { e, autor, dano, cabeca, matou:e.vida <= 0 });
    if (e.vida <= 0) { e.vivo = false; e.stats.mortes++; if (autor !== e) autor.stats.abates++; e.algoz = autor; this.avisar('morte', { e, autor, cabeca, arma }); }
  }
  explodir(x, y, z, dono, raio, dano, furo, arma) {
    const caidos = this.mundo.estourar(x, y, z, furo); this.avisar('explosao', { x, y, z, raio }); if (caidos.length) this.avisar('quebrou', { caidos, x, z });
    for (const e of this.jogadores) {
      if (!e.vivo || (e.time === dono.time && e !== dono)) continue; const d = Math.hypot(e.x-x, e.y+e.alt*0.5-y, e.z-z);
      if (d < raio && this.mundo.ve(x, y+0.05, z, e.x, e.y+e.alt*0.55, e.z)) this.ferir(e, dano*(1-0.75*d/raio)*(e === dono ? 0.5 : 1), dono, false, arma);
    }
  }
  moverGranadas(dt) {
    for (const g of this.granadas) {
      g.t -= dt; g.vy -= 18*dt;
      for (const [p, v] of [['x', 'vx'], ['z', 'vz'], ['y', 'vy']]) {
        const antes = g[p]; g[p] += g[v]*dt;
        if (g.y < 0.1 || this.mundo.topo(g.x, g.y-0.11, g.z, 0.09, 0.2) >= 0) { g[p] = antes; if (Math.abs(g[v]) > 2.5) this.avisar('quica', { g }); g[v] *= -0.42; if (p === 'y') { g.vx *= 0.7; g.vz *= 0.7; } }
      }
      if (g.t <= 0) this.explodir(g.x, g.y+0.1, g.z, g.dono, R.granadaRaio, R.granadaDano, R.granadaFuro, 'granada');
    }
    this.granadas = this.granadas.filter(g => g.t > 0);
  }
  cuidarCargas(dt) {
    for (const c of this.cargas) { c.t -= dt; c.bipe -= dt; if (c.bipe <= 0 && c.t > 0) { c.bipe = 0.12+c.t*0.2; this.avisar('bipe', { c }); } if (c.t <= 0) this.explodir(c.x, c.y, c.z, c.dono, R.cargaRaio, R.cargaDano, R.cargaFuro, 'carga'); }
    this.cargas = this.cargas.filter(c => c.t > 0);
  }
}
