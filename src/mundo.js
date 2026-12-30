// Paredes, colisão, tiros que atravessam gesso, destruição e caminhos dos bots.
import { ALTURA } from './mapas.js';
const ABERTURAS = { porta:[1.4, 0, 2.2, 0], tabua:[1.4, 0, 2.2, 1], portao:[3, 0, 2.5, 1], janela:[1.6, 0.9, 2.7, 1], vao:[1.8, 0.9, 2.7, 0] };
const VIDA = { gesso:40, tabua:22 };
export const CEL = 0.5;

const N = [0, 0, 0]; // normal do último raioCaixa
export const normal = () => [N[0], N[1], N[2]];
export function raioCaixa(ox, oy, oz, dx, dy, dz, b) {
  let a = -Infinity, f = Infinity, e = 0, s = 1;
  for (let i = 0; i < 3; i++) {
    const O = i === 0 ? ox : i === 1 ? oy : oz, D = i === 0 ? dx : i === 1 ? dy : dz, A = i === 0 ? b.x0 : i === 1 ? b.y0 : b.z0, B = i === 0 ? b.x1 : i === 1 ? b.y1 : b.z1;
    if (Math.abs(D) < 1e-9) { if (O < A || O > B) return -1; continue; }
    let p = (A-O)/D, q = (B-O)/D, sn = -1; if (p > q) { const w = p; p = q; q = w; sn = 1; }
    if (p > a) { a = p; e = i; s = sn; } if (q < f) f = q; if (a > f) return -1;
  }
  if (f < 0) return -1;
  N[0] = N[1] = N[2] = 0; N[e] = s; return Math.max(0, a);
}
const cruza = (b, x0, y0, z0, x1, y1, z1) => x1 > b.x0 && x0 < b.x1 && z1 > b.z0 && z0 < b.z1 && y1 > b.y0 && y0 < b.y1;

export class Mundo {
  constructor(mapa) { this.mapa = mapa; this.reconstruir(); }
  reconstruir() {
    this.grupos = []; this.paineis = []; this.entradas = [];
    const m = this.mapa, X = m.meiaX, Z = m.meiaZ, [px0, pz0, px1, pz1] = m.predio;
    m.paredes.forEach((p, i) => this.parede(p, i));
    for (const [tipo, x, z, l, p, h] of m.moveis) this.grupos.push({ tipo, x0:x-l/2, x1:x+l/2, y0:0, y1:h, z0:z-p/2, z1:z+p/2 });
    this.grupos.push({ tipo:'teto', x0:px0-0.4, x1:px1+0.4, y0:ALTURA, y1:ALTURA+0.25, z0:pz0-0.4, z1:pz1+0.4 });
    const lim = (x0, x1, z0, z1) => this.grupos.push({ tipo:'limite', x0, x1, y0:-1, y1:40, z0, z1 });
    lim(-X-2, -X, -Z-2, Z+2); lim(X, X+2, -Z-2, Z+2); lim(-X, X, -Z-2, -Z); lim(-X, X, Z, Z+2);
    this.W = Math.round(X*2/CEL); this.D = Math.round(Z*2/CEL); this.bloqueio = new Uint8Array(this.W*this.D);
    this.recalcular(-X, -Z, X, Z);
  }
  parede([mat, xa, za, xb, zb, abert], indice) {
    const emX = za === zb, ini = emX ? xa : za, fim = emX ? xb : zb, fixo = emX ? za : xa;
    const por = (a, b, y0, y1, tipo, e) => { if (b-a < 0.02 || y1-y0 < 0.02) return; this.pedaco(emX ? { x0:a, x1:b, z0:fixo-e/2, z1:fixo+e/2 } : { x0:fixo-e/2, x1:fixo+e/2, z0:a, z1:b }, y0, y1, tipo, emX, indice); };
    let cur = ini; const esp = mat === 'gesso' ? 0.16 : 0.26;
    for (const [pos, tipo] of [...abert].sort((a, b) => a[0]-b[0])) {
      const [l, y0, y1, tab] = ABERTURAS[tipo];
      por(cur, pos-l/2, 0, ALTURA, mat, esp); por(pos-l/2, pos+l/2, 0, y0, mat, esp); por(pos-l/2, pos+l/2, y1, ALTURA, mat, esp);
      if (tab && !y0) { const s = Math.sign(fixo)*1.4; this.entradas.push(emX ? { x:pos, z:fixo+s } : { x:fixo+s, z:pos }); }
      if (tab) por(pos-l/2, pos+l/2, y0, y1, 'tabua', 0.09);
      cur = pos+l/2;
    }
    por(cur, fim, 0, ALTURA, mat, esp);
  }
  pedaco(c, y0, y1, tipo, emX, indice) {
    const g = { ...c, y0, y1, tipo, indice }; this.grupos.push(g);
    if (!VIDA[tipo]) return;
    const L = emX ? c.x1-c.x0 : c.z1-c.z0, nc = Math.max(1, Math.round(L/0.5)), nl = Math.max(1, Math.round((y1-y0)/(tipo === 'tabua' ? 0.3 : 0.5)));
    const colunas = tipo === 'tabua' ? Math.max(1, Math.round(L/0.7)) : nc; g.paineis = []; g.nc = colunas; g.nl = nl;
    for (let l = 0; l < nl; l++) for (let k = 0; k < colunas; k++) {
      const a = (emX ? c.x0 : c.z0)+L*k/colunas, b = a+L/colunas, p = { id:this.paineis.length, tipo, g, l, k, vivo:true, vida:VIDA[tipo], y0:y0+(y1-y0)*l/nl, y1:y0+(y1-y0)*(l+1)/nl };
      Object.assign(p, emX ? { x0:a, x1:b, z0:c.z0, z1:c.z1 } : { x0:c.x0, x1:c.x1, z0:a, z1:b });
      g.paineis.push(p); this.paineis.push(p);
    }
  }
  cada(x0, y0, z0, x1, y1, z1, fn) {
    for (const g of this.grupos) if (cruza(g, x0, y0, z0, x1, y1, z1)) {
      if (!g.paineis) fn(g); else for (const p of g.paineis) if (p.vivo && cruza(p, x0, y0, z0, x1, y1, z1)) fn(p);
    }
  }
  topo(x, y, z, r, alt) { let h = -1; this.cada(x-r, y+0.01, z-r, x+r, y+alt, z+r, b => { if (b.y1 > h) h = b.y1; }); return h; }
  livre(x, y, z, r, alt) { return this.topo(x, y, z, r, alt) < 0; }

  mover(a, dt, r, alt) {
    for (const [e, v] of [['x', 'vx'], ['z', 'vz']]) {
      if (!a[v]) continue;
      const antes = a[e]; a[e] += a[v]*dt;
      const h = this.topo(a.x, a.y, a.z, r, alt); if (h < 0) continue;
      if (h-a.y <= 0.58 && a.vy < 3 && this.livre(a.x, h, a.z, r, alt)) { a.degrau += h-a.y; a.y = h; a.chao = true; a.vy = 0; continue; }
      a[e] = antes; a[v] = 0;
    }
    let piso = 0; this.cada(a.x-r, -1, a.z-r, a.x+r, a.y+0.01, a.z+r, b => { if (b.y1 <= a.y+0.011 && b.y1 > piso) piso = b.y1; });
    const dy = a.vy*dt;
    if (dy > 0) { if (this.livre(a.x, a.y+dy, a.z, r, alt)) a.y += dy; else a.vy = 0; a.chao = false; return; }
    a.y += dy;
    if (a.y <= piso || (a.chao && a.y-piso < 0.4)) { if (a.chao && a.y > piso) a.degrau += piso-a.y; a.queda = a.chao ? 0 : -a.vy; a.y = piso; a.vy = 0; a.chao = true; }
    else a.chao = false;
  }

  // primeira coisa sólida; com "moles", também lista os painéis atravessados
  raio(ox, oy, oz, dx, dy, dz, max, moles = null) {
    const r = { t:max, n:null, tipo:null, painel:null };
    if (dy < 0 && -oy/dy < r.t) { r.t = -oy/dy; r.n = [0, 1, 0]; r.tipo = 'chao'; }
    for (const g of this.grupos) {
      const t = raioCaixa(ox, oy, oz, dx, dy, dz, g); if (t < 0 || t >= r.t) continue;
      if (!g.paineis) { r.t = t; r.n = normal(); r.tipo = g.tipo; r.painel = null; continue; }
      for (const p of g.paineis) {
        if (!p.vivo) continue; const q = raioCaixa(ox, oy, oz, dx, dy, dz, p); if (q < 0 || q >= r.t) continue;
        if (moles) moles.push({ t:q, n:normal(), painel:p }); else { r.t = q; r.n = normal(); r.tipo = p.tipo; r.painel = p; }
      }
    }
    if (moles) { for (let i = moles.length-1; i >= 0; i--) if (moles[i].t >= r.t) moles.splice(i, 1); moles.sort((a, b) => a.t-b.t); }
    return r;
  }
  ve(ax, ay, az, bx, by, bz) { const dx = bx-ax, dy = by-ay, dz = bz-az, d = Math.hypot(dx, dy, dz) || 1e-6; return this.raio(ax, ay, az, dx/d, dy/d, dz/d, d).t >= d-0.03; }

  // 1 = vê direto; "tabua" = só pelas frestas das tábuas; 0 = não vê. Com "gesso", aceita até 2 paredes finas (para atirar através)
  visao(a, b, tabua, gesso = 0) {
    const dx = b.x-a.x, dy = b.y-a.y, dz = b.z-a.z, d = Math.hypot(dx, dy, dz) || 1e-6, moles = [];
    if (this.raio(a.x, a.y, a.z, dx/d, dy/d, dz/d, d, moles).t < d-0.03) return 0;
    let g = 0, t = 0; for (const m of moles) m.painel.tipo === 'gesso' ? g++ : t++;
    return g ? (gesso && g+t < 3 ? gesso : 0) : t ? (t < 3 ? tabua : 0) : 1;
  }
  // devolve os painéis que caíram
  danificar(p, dano) { if (!p.vivo) return []; p.vida -= dano; return p.vida <= 0 ? this.quebrar([p]) : []; }
  estourar(x, y, z, raio, dano = 999, so = null) {
    const l = []; for (const p of this.paineis) {
      if (!p.vivo || (so && p.tipo !== so)) continue;
      if (Math.hypot((p.x0+p.x1)/2-x, (p.y0+p.y1)/2-y, (p.z0+p.z1)/2-z) < raio && (p.vida -= dano) <= 0) l.push(p);
    }
    return this.quebrar(l);
  }
  quebrar(lista) {
    const caidos = [...lista]; for (const p of lista) p.vivo = false;
    for (const g of new Set(lista.map(p => p.g))) { // pedaços soltos no ar também caem
      const ok = new Set(), fila = g.paineis.filter(p => p.vivo && (p.l === 0 || p.l === g.nl-1)); fila.forEach(p => ok.add(p));
      while (fila.length) { const p = fila.pop(); for (const q of g.paineis) if (q.vivo && !ok.has(q) && Math.abs(q.l-p.l)+Math.abs(q.k-p.k) === 1) { ok.add(q); fila.push(q); } }
      for (const p of g.paineis) if (p.vivo && !ok.has(p)) { p.vivo = false; caidos.push(p); }
    }
    for (const g of new Set(caidos.map(p => p.g))) this.recalcular(g.x0-1, g.z0-1, g.x1+1, g.z1+1);
    return caidos;
  }

  // ---- caminhos: 0 livre, 1 fechado, 2 tábuas (dá para quebrar) ----
  recalcular(x0, z0, x1, z1) {
    const X = this.mapa.meiaX, Z = this.mapa.meiaZ, r = 0.33;
    for (let j = Math.max(0, Math.floor((z0+Z)/CEL)); j < Math.min(this.D, (z1+Z)/CEL); j++) for (let i = Math.max(0, Math.floor((x0+X)/CEL)); i < Math.min(this.W, (x1+X)/CEL); i++) {
      const x = (i+0.5)*CEL-X, z = (j+0.5)*CEL-Z; let v = 0;
      let degrau = 0; this.cada(x-r, 0.01, z-r, x+r, 0.5, z+r, b => { if (b.y1 <= 0.58) degrau = Math.max(degrau, b.y1); }); // quem sobe num resto de parede precisa de mais altura livre
      this.cada(x-r, 0.57, z-r, x+r, 1.76+degrau, z+r, b => { v = Math.max(v, b.tipo === 'tabua' && b.g.y0 === 0 ? 2 : 3); });
      this.bloqueio[j*this.W+i] = v === 3 ? 1 : v;
    }
  }
  celula(x, z) {
    const X = this.mapa.meiaX, Z = this.mapa.meiaZ, ci = Math.min(this.W-1, Math.max(0, Math.floor((x+X)/CEL))), cj = Math.min(this.D-1, Math.max(0, Math.floor((z+Z)/CEL)));
    let melhor = cj*this.W+ci, nota = Infinity;
    for (let j = Math.max(0, cj-3); j <= Math.min(this.D-1, cj+3); j++) for (let i = Math.max(0, ci-3); i <= Math.min(this.W-1, ci+3); i++) {
      if (this.bloqueio[j*this.W+i] === 1) continue; const s = Math.hypot((i+0.5)*CEL-X-x, (j+0.5)*CEL-Z-z); if (s < nota) { nota = s; melhor = j*this.W+i; }
    }
    return melhor;
  }
  ponto(k) { return { x:(k%this.W+0.5)*CEL-this.mapa.meiaX, z:(Math.floor(k/this.W)+0.5)*CEL-this.mapa.meiaZ, tabua:this.bloqueio[k] === 2 }; }
  retaLivre(ax, az, bx, bz) {
    const n = Math.ceil(Math.hypot(bx-ax, bz-az)/0.2), X = this.mapa.meiaX, Z = this.mapa.meiaZ;
    for (let q = 1; q <= n; q++) if (this.bloqueio[Math.floor((az+(bz-az)*q/n+Z)/CEL)*this.W+Math.floor((ax+(bx-ax)*q/n+X)/CEL)]) return false;
    return true;
  }
  caminho(de, para, custoTabua = 3) {
    const { W, D, bloqueio } = this, ini = this.celula(de.x, de.z), fim = this.celula(para.x, para.z);
    const g = new Float32Array(W*D).fill(Infinity), f = new Float32Array(W*D), pai = new Int32Array(W*D).fill(-1), feito = new Uint8Array(W*D);
    const est = k => Math.hypot(k%W-fim%W, Math.floor(k/W)-Math.floor(fim/W)), ab = [ini]; g[ini] = 0; f[ini] = est(ini);
    let perto = ini, pd = est(ini);
    while (ab.length) {
      let m = 0; for (let q = 1; q < ab.length; q++) if (f[ab[q]] < f[ab[m]]) m = q;
      const k = ab[m]; ab[m] = ab[ab.length-1]; ab.pop(); if (feito[k]) continue; feito[k] = 1;
      const e = est(k); if (e < pd) { pd = e; perto = k; } if (k === fim) break;
      const i = k%W, j = Math.floor(k/W);
      for (let dj = -1; dj <= 1; dj++) for (let di = -1; di <= 1; di++) {
        const a = i+di, b = j+dj; if ((!di && !dj) || a < 0 || b < 0 || a >= W || b >= D) continue;
        const n = b*W+a; if (feito[n] || bloqueio[n] === 1 || (di && dj && (bloqueio[j*W+a] || bloqueio[b*W+i] || bloqueio[n]))) continue;
        const c = g[k]+Math.hypot(di, dj)+(bloqueio[n] === 2 ? custoTabua : 0); if (c < g[n]) { g[n] = c; pai[n] = k; f[n] = c+est(n); ab.push(n); }
      }
    }
    const r = []; for (let k = feito[fim] ? fim : perto; k !== -1; k = pai[k]) r.push(this.ponto(k)); return r.reverse();
  }
}
