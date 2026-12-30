import { ARMAS } from './dados.js';
const giro = a => { a = (a+Math.PI)%(Math.PI*2); return (a < 0 ? a+Math.PI*2 : a)-Math.PI; };
const sorte = (a, b) => a+Math.random()*(b-a), um = l => l[Math.floor(Math.random()*l.length)], dist = (a, b) => Math.hypot(a.x-b.x, a.z-b.z);

export class Bot {
  constructor(partida, eu, nivel) { this.p = partida; this.eu = eu; this.n = nivel; }
  reiniciar() {
    Object.assign(this, { visto:new Map(), alvo:null, memoria:null, investiga:false, rastro:null, visitas:new Map(), rota:null, rotaT:0, relogio:0, semContato:0, perdeu:9, vazaT:0, errY:0, errP:0, errT:0, lado:1, ladoT:0, rajT:0, atirando:false,
      preso:0, foco:0, cabeca:false, granT:sorte(3, 9), alerta:0, plano:null, planoT:0, olharY:null, olharT:0, semiT:0, escutaT:sorte(2, 4), parado:0, entrada:null });
    if (this.eu.time === this.p.atacante) this.entrada = um([...this.p.mundo.entradas].sort((a, b) => dist(a, this.eu)-dist(b, this.eu)).slice(1)); // não vai sempre pela porta mais perto
    Object.assign(this.eu.ordem, { wx:0, wz:0, pular:false, correr:false, agachar:false, deitar:false, inclinar:0, atirar:false, mirar:false, recarregar:false, granada:false, carga:false, slot:0 });
  }
  lembrar(x, z, seg = this.n.memoria) { // guarda onde o inimigo deve estar e decide se vai atrás
    if (!this.memoria) this.investiga = this.eu.time === this.p.atacante || Math.random() < this.n.caca;
    this.memoria = { x, z, t:seg }; this.semContato = Math.min(this.semContato, 3);
  }
  ouvir(quem, raio) { const d = dist(quem, this.eu), e = 0.4+d*0.1; if (!this.alvo && d < raio*this.n.audicao) { this.lembrar(quem.x+sorte(-e, e), quem.z+sorte(-e, e)); if (raio > 20) this.vazaT = Math.max(this.vazaT, Math.random() < this.n.vaza*0.25 ? 0.6 : 0); } }
  ferido(quem) { if (quem === this.eu || this.alvo) return; this.lembrar(quem.x, quem.z); this.alerta = 1.5; this.plano = null; this.parado = 0; if (Math.random() < this.n.vaza) this.vazaT = 0.9; }

  pensar(dt) {
    const { eu, p, n } = this, o = eu.ordem, m = p.mundo; o.pular = false;
    if (p.fase !== 'jogo') { o.wx = o.wz = 0; o.atirar = false; return; }
    this.relogio += dt; this.alerta = Math.max(0, this.alerta-dt); this.vazaT = Math.max(0, this.vazaT-dt);
    const v = p.olhos(eu); let alvo = null, melhor = Infinity, suspeito = null, ponto = null;
    for (const e of p.jogadores) {
      if (e.time === eu.time) continue;
      const d = dist(e, eu), ang = Math.abs(giro(Math.atan2(eu.x-e.x, eu.z-e.z)-eu.yaw)), fresta = d < n.fresta || this.alerta > 0 || (this.memoria && dist(this.memoria, e) < 4) ? n.tabua : 0; let ve = 0, pt = null;
      if (e.vivo && (ang < 1.25 || d < 2.5 || this.alerta > 0)) for (const q of p.pontos(e)) { const k = m.visao(v, q, fresta); if (k > ve) { ve = k; pt = q; if (k === 1) break; } }
      const s = ve ? Math.min(n.reacao+1, (this.visto.get(e) || 0)+dt*ve) : Math.max(0, Math.min(this.visto.get(e) || 0, n.reacao+0.1)-dt); this.visto.set(e, s);
      if (!ve) continue;
      if (s > n.reacao && d < melhor) { melhor = d; alvo = e; ponto = pt; } else if (!suspeito) suspeito = e;
    }
    if (alvo !== this.alvo) {
      if (this.alvo && !alvo) { const a = this.alvo; this.perdeu = 0; if (a.vivo) { this.lembrar(a.x+a.vx*0.5, a.z+a.vz*0.5); this.investiga = eu.time === p.atacante || Math.random() < Math.max(0.3, n.caca); if (Math.random() < n.vaza) this.vazaT = 0.6; } else this.memoria = null; }
      if (alvo) { this.foco = 0; this.cabeca = Math.random() < n.cabeca; this.errT = 0; for (const c of p.vivos(eu.time)) if (c !== eu && c.piloto && !c.bot.alvo && c.bot.n.audicao >= 1) c.bot.lembrar(alvo.x, alvo.z, 5); } // avisa o parceiro
    }
    this.alvo = alvo;
    if (alvo) {
      this.semContato = 0; this.foco += dt; this.parado = 0; this.plano = this.entrada = null; if (this.memoria) this.memoria.t = n.memoria;
      const longeDemais = eu.primaria === 'shotgun' && melhor > 12;
      o.slot = eu.slot === 2 ? 0 : eu.slot; if (eu.slot === 0 && (!eu.pentes[0] || longeDemais)) o.slot = eu.pentes[1] ? 1 : 0; else if (eu.slot === 1 && (!eu.pentes[1] || (eu.primaria === 'shotgun' && melhor < 8 && eu.pentes[0]))) o.slot = 0;
      this.lutar(dt, alvo, melhor, ponto);
    } else {
      this.semContato += dt; this.perdeu += dt; o.mirar = o.agachar = o.correr = o.atirar = false; o.inclinar = 0; o.slot = 0; o.wx = o.wz = 0;
      if (this.memoria && (this.memoria.t -= dt) <= 0) this.memoria = null;
      if (suspeito) { this.virar(Math.atan2(eu.x-suspeito.x, eu.z-suspeito.z), 0, dt); return; } // viu algo: para e encara até ter certeza
      if (this.vazaT > 0 && this.vazar(dt, v)) return;
      if (eu.slot === 0 && eu.pentes[0] < ARMAS[eu.primaria].pente*0.5) o.recarregar = true;
      this.granT -= dt; if (this.jogarGranada(dt)) return;
      this.procurar(dt);
    }
    const quer = Math.hypot(o.wx, o.wz) > 0.3; this.preso = quer && Math.hypot(eu.vx, eu.vz) < 0.7 ? this.preso+dt : 0;
    if (this.preso > 0.5) { this.rota = null; this.lado *= -1; this.preso = 0; if (Math.random() < 0.5) { this.plano = this.entrada = null; o.pular = true; } }
  }
  vazar(dt, v) { // atira pela parede fina ou pelas tábuas em quem sabe que está ali
    const { eu, p } = this, M = this.memoria; if (!M || eu.slot !== 0 || !eu.pentes[0] || eu.recarga) return false;
    const y = Math.atan2(eu.x-M.x, eu.z-M.z), d = dist(M, eu); if (d < 1.5 || d > 16 || !p.mundo.visao(v, { x:M.x, y:1.1, z:M.z }, 1, 0.5)) return false;
    const pit = Math.atan2(-0.4, d); this.virar(y+Math.sin(this.relogio*9)*0.05, pit, dt); if (Math.abs(giro(y-eu.yaw)) < 0.12) eu.ordem.atirar = ARMAS[eu.primaria].auto || (eu.soltou && !eu.espera); return true;
  }
  jogarGranada(dt) {
    const { eu, p } = this, M = this.memoria; if (!M || !eu.granadas || this.granT > 0) return false;
    const d = dist(M, eu); if (d < 5.5 || d > 13) return false;
    const y = Math.atan2(eu.x-M.x, eu.z-M.z), v = p.olhos(eu); if (p.mundo.raio(v.x, v.y, v.z, -Math.sin(y), 0.1, -Math.cos(y), 6).t < 5) return false;
    this.virar(y, 0.1, dt); if (Math.abs(giro(y-eu.yaw)) < 0.12) { eu.ordem.granada = true; this.granT = 99; } return true;
  }
  virar(yaw, pitch, dt) {
    const e = this.eu, k = 1-Math.exp(-dt*this.n.giro*1.6), max = this.n.giro*dt, lim = v => Math.max(-max, Math.min(max, v*k));
    e.yaw += lim(giro(yaw-e.yaw)); e.pitch += lim(pitch-e.pitch);
  }
  lutar(dt, a, d, ponto) {
    const { eu, p, n } = this, o = eu.ordem, arma = p.arma(eu), v = p.olhos(eu);
    o.correr = false; this.errT -= dt;
    if (this.errT <= 0) { this.errT = sorte(0.2, 0.45); const f = n.erro*(0.55+0.6*Math.hypot(a.vx, a.vz)/5+(a.chao ? 0 : 0.35))*Math.max(0.5, 1.4-this.foco*0.5)*(1+3/(d+1)); this.errY = sorte(-1.5, 1.5)*f; this.errP = sorte(-0.8, 0.8)*f; }
    const peito = p.pontos(a)[1], c = !this.cabeca && p.mundo.visao(v, peito, n.tabua) ? peito : ponto;
    const yaw = Math.atan2(v.x-c.x, v.z-c.z), pitch = Math.atan2(c.y-v.y, Math.hypot(c.x-v.x, c.z-v.z)); this.virar(yaw+this.errY, pitch+this.errP-eu.coice*0.6, dt);
    o.mirar = eu.primaria === 'sniper' && eu.slot === 0 ? d > 4 : d > 6;
    this.rajT -= dt; if (this.rajT <= 0) { this.atirando = !this.atirando; this.rajT = this.atirando ? n.rajada*sorte(0.8, 1.4) : n.pausa*sorte(0.6, 1.3); }
    const mirado = Math.abs(giro(yaw-eu.yaw)) < Math.atan(0.6/d)+n.erro*0.8 && (!o.mirar || eu.mira > 0.7);
    if (eu.espera) this.semiT = sorte(0.02, 0.18)+n.reacao*0.15; else this.semiT -= dt;
    o.atirar = mirado && this.atirando && d < arma.longe*1.4 && (arma.auto || (eu.soltou && !eu.espera && this.semiT <= 0));
    this.ladoT -= dt; if (this.ladoT <= 0) { this.ladoT = sorte(0.4, 1.1); this.lado = um([-1, 1]); o.agachar = Math.random() < 0.2; o.inclinar = um([0, 0, -1, 1]); }
    const ferido = eu.vida < 35 && n.audicao >= 1, fx = (a.x-eu.x)/(d || 1), fz = (a.z-eu.z)/(d || 1), av = eu.recarga || ferido ? -0.9 : d > arma.alcance+2 ? 0.6 : d < arma.alcance-2 ? -0.6 : 0;
    o.wx = fx*av-fz*this.lado*0.9; o.wz = fz*av+fx*this.lado*0.9;
    if (!p.mundo.livre(eu.x+o.wx*0.4, eu.y+0.6, eu.z+o.wz*0.4, 0.3, 1)) { this.lado *= -1; this.ladoT = 0.5; }
  }

  procurar(dt) {
    const { eu, p, n } = this, ataca = eu.time === p.atacante, M = this.memoria; this.planoT -= dt;
    if (M && !this.investiga) { // segura o ângulo; se está levando tiro sem ver de onde, troca de lugar
      if (this.alerta > 0) { if (!this.plano) this.escolherPosto(true); this.seguir(dt, this.plano); }
      if (eu.slot !== 2 && eu.ordem.slot !== 2) this.virar(Math.atan2(eu.x-M.x, eu.z-M.z), 0, dt); return;
    }
    if (M) { // vai conferir onde ouviu ou viu o inimigo pela última vez
      if (dist(M, eu) < 1.4) { this.rastro = { x:M.x, z:M.z }; this.memoria = null; this.plano = null; this.parado = 0.7; this.olharT = 0; return; }
      this.andar(dt, M); return;
    }
    if (this.parado > 0) { this.parado -= dt; this.observar(dt); return; } // para e escuta
    if (this.entrada) { if (dist(this.entrada, eu) < 1.1) { this.entrada = null; this.parado = sorte(1, 3); return; } this.andar(dt, this.entrada, 40); return; }
    if (!this.plano) this.escolherPosto(false);
    if (dist(this.plano, eu) < 0.8) {
      this.visitas.set(this.plano.id, this.relogio);
      if (ataca) { this.plano = null; this.parado = sorte(0.8, 1.8); } else if (this.planoT <= 0) this.plano = null; else this.observar(dt);
      return;
    }
    if (ataca && this.dentro()) { this.escutaT -= dt; if (this.escutaT <= 0) { this.escutaT = sorte(1.5, 3.5); this.parado = sorte(0.7, 1.8); } }
    this.andar(dt, this.plano);
  }
  escolherPosto(fuga) { // varre a casa cômodo por cômodo, começando perto de onde o inimigo sumiu
    const { eu, p } = this, ataca = eu.time === p.atacante, ini = p.vivos(1-eu.time);
    if (!fuga && this.semContato > (ataca ? 25 : 99) && ini.length) { const e = um(ini); this.plano = { id:-1, x:e.x+sorte(-2.5, 2.5), z:e.z+sorte(-2.5, 2.5) }; this.semContato = 15; return; }
    let melhor = Infinity; p.mundo.mapa.postos.forEach(([x, z], id) => {
      const d = dist({ x, z }, eu), idade = this.visitas.has(id) ? this.relogio-this.visitas.get(id) : 60;
      let s = sorte(0, 5)-idade*0.5+(ataca || fuga ? d*0.8 : d*0.4); if (this.rastro) s += dist({ x, z }, this.rastro)*1.2; if (d < 1.5) s += 30;
      for (const c of p.vivos(eu.time)) if (c !== eu && dist(c, { x, z }) < 3) s += 8; // não empilha com o parceiro
      if (s < melhor) { melhor = s; this.plano = { id, x, z }; }
    });
    this.rastro = null; this.planoT = sorte(7, 14); this.olharT = 0;
  }
  dentro() { const [x0, z0, x1, z1] = this.p.mundo.mapa.predio, e = this.eu; return e.x > x0-1 && e.x < x1+1 && e.z > z0-1 && e.z < z1+1; }
  observar(dt) { this.olharT -= dt; if (this.olharY === null || this.olharT <= 0) { this.olharT = sorte(0.8, 2.2); this.olharY = this.ladoAberto(); } this.virar(this.olharY, 0, dt*0.5); }
  andar(dt, destino, tabua) {
    const { eu, p } = this, o = eu.ordem, pt = this.seguir(dt, destino, tabua), M = this.memoria; if (!pt) return;
    o.correr = !this.dentro() && !M && dist(destino, eu) > 5;
    const olhar = M && dist(M, eu) > 1 && dist(M, eu) < 9 ? M : pt; if (eu.slot !== 2 && o.slot !== 2) this.virar(Math.atan2(eu.x-olhar.x, eu.z-olhar.z), 0, dt*0.8);
    if (!o.correr) { o.wx *= 0.75; o.wz *= 0.75; }
  }
  ladoAberto() { const v = this.p.olhos(this.eu); let my = 0, mt = 0; for (let i = 0; i < 6; i++) { const y = sorte(0, Math.PI*2), t = this.p.mundo.raio(v.x, v.y, v.z, -Math.sin(y), 0, -Math.cos(y), 12).t*sorte(0.6, 1); if (t > mt) { mt = t; my = y; } } return my; }
  seguir(dt, destino, tabua = 3) {
    const { eu, p } = this, o = eu.ordem, m = p.mundo; this.rotaT -= dt;
    if (!this.rota || this.rotaT <= 0 || this.rotaPara !== destino) { this.rota = m.caminho(eu, destino, tabua); this.rotaPara = destino; this.passo = Math.min(1, this.rota.length-1); this.rotaT = 1; }
    const r = this.rota;
    while (this.passo < r.length-1 && dist(r[this.passo], eu) < 0.35) this.passo++;
    for (let q = Math.min(r.length-1, this.passo+8); q > this.passo; q--) if (m.retaLivre(eu.x, eu.z, r[q].x, r[q].z)) { this.passo = q; break; } // corta caminho em linha reta
    const pt = r[this.passo], d = dist(pt, eu);
    for (let q = this.passo; q < Math.min(r.length, this.passo+4); q++) if (m.bloqueio[m.celula(r[q].x, r[q].z)] === 2 && dist(r[q], eu) < 1.5) { // tábuas no caminho: faca nelas
      const v = p.olhos(eu); let t = null, mt = 1.2; // mira na tábua que ainda está de pé
      for (const w of m.paineis) { if (!w.vivo || w.tipo !== 'tabua' || w.y1 < 0.57 || w.y0 > 2.1) continue; const c = { x:(w.x0+w.x1)/2, y:(w.y0+w.y1)/2, z:(w.z0+w.z1)/2 }, k = dist(c, r[q])+Math.abs(c.y-1.1)*0.2; if (k < mt) { mt = k; t = c; } }
      if (!t) break;
      const y = Math.atan2(v.x-t.x, v.z-t.z), h = dist(t, v); o.slot = 2; this.virar(y, Math.atan2(t.y-v.y, h), dt*1.5); o.atirar = eu.slot === 2 && Math.abs(giro(y-eu.yaw)) < 0.2;
      if (h > 0.9) { o.wx = -Math.sin(y)*0.5; o.wz = -Math.cos(y)*0.5; } this.preso = 0; return null;
    }
    if (d < 0.2) { o.wx = o.wz = 0; return null; }
    o.wx = (pt.x-eu.x)/d; o.wz = (pt.z-eu.z)/d; return r[Math.min(r.length-1, this.passo+2)];
  }
}
