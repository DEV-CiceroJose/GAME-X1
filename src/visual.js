// A cena: monta o mapa, os efeitos e a câmera. Materiais ficam em materiais.js; armas, soldados e móveis, em modelos.js.
import * as T from 'three';
import { ALTURA } from './mapas.js';
import { frente } from './partida.js';
import { mat, ceu, reflexo, casa, sombrear, modoLeve, FUMACA, CLARAO, FURO } from './materiais.js';
import { COR, caixa, macia, perfil, por, fundir, uvReal, movel, folhagem, capim, fazerArma, fazerLuneta, fazerMao, fazerManga, Boneco } from './modelos.js';
const rnd = (a, b) => a+Math.random()*(b-a), DET = 420, FUROS = 260, LASCAS = 1400;
const bloco = (pai, l, h, p, x, y, z, cor, tex, op) => por(pai, caixa(l, h, p), mat(cor, tex, op), x, y, z);
function rotulo(j) { const c = document.createElement('canvas'); c.width = 256; c.height = 64; const q = c.getContext('2d'); q.font = '700 44px Barlow'; q.textAlign = 'center'; q.lineWidth = 7; q.strokeStyle = '#17262b'; q.strokeText(j.nome, 128, 46); q.fillStyle = '#ffc12e'; if (j.time) q.fillStyle = '#ff7d6e'; q.fillText(j.nome, 128, 46); const m = new T.CanvasTexture(c); m.colorSpace = T.SRGBColorSpace; return new T.Sprite(new T.SpriteMaterial({ map:m, depthTest:false, transparent:true, toneMapped:false })); }
function fazerObjeto(g) { // carga (tem parede) ou granada
  const m = new T.Group(); if (g.n) { por(m, macia(.3, .2, .06, .015), mat('#8d8a6a', 'tecido')); for (const s of [-.1, 0, .1]) por(m, macia(.075, .17, .03, .008), mat('#5a5f45', null, { rug:.7 }), s, 0, .035); por(m, macia(.1, .06, .03, .006), mat('#1d2022', null, { rug:.5 }), 0, 0, .06); m.userData.led = por(m, new T.SphereGeometry(.013, 10, 8), mat('#300000', null, { emissive:'#ff2a1a', emissiveIntensity:4 }), .025, .008, .078); m.lookAt(g.n[0], g.n[1], g.n[2]); } else { por(m, new T.SphereGeometry(.05, 16, 12), mat('#3c4a2b', null, { rug:.6 })).scale.y = 1.2; por(m, new T.CylinderGeometry(.018, .022, .04, 12), mat('#6d7072', null, { rug:.4, metal:.8 }), 0, .07, 0); por(m, macia(.014, .08, .02, .004), mat('#6d7072', null, { rug:.4, metal:.8 }), .026, .045, 0, 0, 0, .25); } return m;
}

export class Visual {
  constructor(tela, leve = false) {
    this.leve = leve; this.sombras = true; modoLeve(leve); // leve: celular, tablet e PC fraco
    this.r = new T.WebGLRenderer({ canvas:tela, antialias:!leve || devicePixelRatio < 2, powerPreference:'high-performance' }); this.r.shadowMap.enabled = true; this.r.shadowMap.type = leve ? T.PCFShadowMap : T.PCFSoftShadowMap; this.r.autoClear = false; this.r.shadowMap.autoUpdate = false; this.nq = 0; this.r.toneMapping = T.ACESFilmicToneMapping; this.exposicao = 1; this.pmrem = new T.PMREMGenerator(this.r); this.reflexos = new Map();
    this.qualidade = Math.min(devicePixelRatio, leve ? 1.4 : 1.75); this.cam = new T.PerspectiveCamera(80, 1, .05, 160); this.cam.rotation.order = 'YXZ'; this.fov = 80; this.tremor = 0;
    // mundo da arma em primeira pessoa
    this.cenaMao = new T.Scene(); this.camMao = new T.PerspectiveCamera(55, 1, .01, 10); this.hemiMao = new T.HemisphereLight('#dfe9f2', '#8d8272', 1); this.solMao = new T.DirectionalLight('#fff1dc', 2.4); this.solMao.position.set(1, 2, 1); this.cenaMao.add(this.hemiMao, this.solMao);
    this.mao = new T.Group(); this.cenaMao.add(this.mao); this.clarao = new T.Mesh(new T.PlaneGeometry(.26, .26), new T.MeshBasicMaterial({ map:CLARAO(), transparent:true, blending:T.AdditiveBlending, depthWrite:false, toneMapped:false })); this.cenaMao.add(this.clarao); this.claraoT = 0; this.bob = 0; this.swayX = this.swayY = 0; this.chute = 0; this.trocaT = 0; this.dentro = 0;
    this.redimensionar(); addEventListener('resize', () => this.redimensionar()); addEventListener('orientationchange', () => setTimeout(() => this.redimensionar(), 350));
  }
  aliviar() { if (this.qualidade > 0.75) { this.qualidade *= 0.8; this.redimensionar(); } else if (!this.leve) this.graficos(true); else if (this.sombras) { this.sombras = false; this.sol.castShadow = false; } }
  graficos(leve) { // troca entre o visual completo e o leve, até no meio da partida
    if (leve === this.leve) return; this.leve = leve; modoLeve(leve); this.sombras = true; this.r.shadowMap.type = leve ? T.PCFShadowMap : T.PCFSoftShadowMap; this.qualidade = Math.min(devicePixelRatio, leve ? 1 : 1.75); this.redimensionar(); if (this.p) this.montar(this.p);
  }
  redimensionar() { this.r.setPixelRatio(this.qualidade); this.r.setSize(innerWidth, innerHeight, false); this.cam.aspect = this.camMao.aspect = innerWidth/innerHeight; this.cam.updateProjectionMatrix(); this.camMao.updateProjectionMatrix(); }

  montar(p) {
    if (this.cena) this.cena.traverse(o => { if (o.geometry) o.geometry.dispose(); if (o.isInstancedMesh) o.dispose(); });
    this.p = p; const m = p.mundo.mapa, c = this.cena = new T.Scene(), t = m.tema, dia = t.chao === 'grama', dir = dia ? new T.Vector3(13, 24, 17) : new T.Vector3(17, 17, 15), clima = dia ? 'dia' : 'tarde'; this.dia = dia;
    c.background = new T.Color(dia ? '#bdd6e8' : '#edc79e'); c.fog = new T.Fog(c.background, 34, 98); ceu(clima, dir, f => { c.background = f; }); if (!this.leve) { let e = this.reflexos.get(clima); if (!e) { const f = reflexo(clima, dir); this.reflexos.set(clima, e = this.pmrem.fromEquirectangular(f).texture); f.dispose(); } c.environment = this.cenaMao.environment = e; c.environmentIntensity = .85; } else this.cenaMao.environment = null;
    this.hemi = new T.HemisphereLight(dia ? '#dbe9f5' : '#ecdcc8', dia ? '#8f8a70' : '#93887a', this.leve ? 2.5 : .75); c.add(this.hemi); const sol = this.sol = new T.DirectionalLight(dia ? '#fff0d8' : '#ffd9a8', this.leve ? 3 : 3.6); sol.position.copy(dir); sol.castShadow = this.sombras; sol.shadow.mapSize.setScalar(this.leve ? 1024 : 2048); Object.assign(sol.shadow.camera, { left:-28, right:28, top:28, bottom:-28, near:2, far:70 }); sol.shadow.bias = -.0005; sol.shadow.normalBias = .035; c.add(sol);
    casa.value.set(...m.predio); const pg = new T.PlaneGeometry(200, 200, 40, 40).rotateX(-Math.PI/2); uvReal(pg, 3); const tom = new Float32Array(pg.attributes.position.count*3); for (let i = 0; i < tom.length; i += 3) { const v = rnd(.8, 1.12); tom[i] = v*rnd(.97, 1.06); tom[i+1] = v; tom[i+2] = v*rnd(.9, 1); } pg.setAttribute('color', new T.BufferAttribute(tom, 3)); const chao = new T.Mesh(pg, mat('#ffffff', t.chao, { vertexColors:true })); chao.receiveShadow = true; c.add(chao);
    const [x0, z0, x1, z1] = m.predio; bloco(c, x1-x0, .04, z1-z0, (x0+x1)/2, 0, (z0+z1)/2, dia ? '#a87b50' : '#a5a29a', dia ? 'assoalho' : 'concreto').castShadow = false;
    this.fixos = new T.Group(); this.teto = new T.Group(); const arvores = []; for (const g of p.mundo.grupos) { this.peca(g, t); if (g.tipo === 'tronco') arvores.push([(g.x0+g.x1)/2, (g.z0+g.z1)/2]); }
    this.muro(m, dia); fundir(this.fixos); fundir(this.teto); c.add(this.fixos, this.teto); this.entorno(c, dia);
    if (arvores.length) folhagem(c, arvores, this.leve); this.mato = dia ? capim(c, m, this.leve ? 1200 : 4500) : null;
    this.paineis = this.instancias(p.mundo, t);
    // efeitos reaproveitados
    this.det = { m:new T.InstancedMesh(new T.IcosahedronGeometry(.62, 0), mat('#ffffff', null, { rug:.85 }), DET), l:[], i:0 }; this.det.m.castShadow = true; this.det.m.frustumCulled = false; for (let i = 0; i < DET; i++) { this.det.l.push({ t:0 }); this.det.m.setMatrixAt(i, ZERO); this.det.m.setColorAt(i, new T.Color('#fff')); } c.add(this.det.m);
    this.furos = { m:new T.InstancedMesh(new T.PlaneGeometry(.13, .13), new T.MeshLambertMaterial({ map:FURO(), transparent:true, depthWrite:false, polygonOffset:true, polygonOffsetFactor:-2 }), FUROS), l:Array(FUROS).fill(null), i:0 }; this.furos.m.frustumCulled = false; for (let i = 0; i < FUROS; i++) this.furos.m.setMatrixAt(i, ZERO); c.add(this.furos.m);
    this.lascas = { m:new T.InstancedMesh(new T.ConeGeometry(.7071, 1, 4).rotateY(Math.PI/4), mat('#ffffff', null, { rug:.95 }), LASCAS), l:Array(LASCAS).fill(null), i:0 }; this.lascas.m.frustumCulled = false; this.lascas.m.receiveShadow = true; for (let i = 0; i < LASCAS; i++) { this.lascas.m.setMatrixAt(i, ZERO); this.lascas.m.setColorAt(i, BRANCO); } c.add(this.lascas.m);
    this.fumos = Array.from({ length:this.leve ? 18 : 44 }, () => { const q = new T.Sprite(new T.SpriteMaterial({ map:FUMACA(), transparent:true, depthWrite:false })); q.visible = false; c.add(q); return { q, t:0 }; }); this.fi = 0;
    this.rastros = Array.from({ length:36 }, () => { const q = new T.Mesh(new T.BoxGeometry(.009, .009, 1), new T.MeshBasicMaterial({ color:'#ffe7a3', transparent:true, depthWrite:false })); q.visible = false; c.add(q); return { q, t:0 }; }); this.ri = 0;
    this.luz = new T.PointLight('#ffc56b', 0, 9, 1.6); c.add(this.luz);
    this.bonecos = p.jogadores.map(j => new Boneco(c, j, p.eu, j.time === p.eu.time && j !== p.eu ? rotulo(j) : null)); this.objetos = new Map(); this.maoId = null; const ensaio = [fazerObjeto({ n:[0, 0, 1] }), fazerObjeto({})]; c.add(...ensaio); this.r.compile(c, this.cam); this.r.compile(this.cenaMao, this.camMao); c.remove(...ensaio); // prepara tudo antes, para nada travar no meio da rodada
  }
  peca(g, t) {
    if (g.tipo === 'limite' || g.paineis) return; const l = g.x1-g.x0, h = g.y1-g.y0, q = g.z1-g.z0, x = (g.x0+g.x1)/2, y = (g.y0+g.y1)/2, z = (g.z0+g.z1)/2;
    if (g.tipo === 'tijolo' || g.tipo === 'metal') { const m = por(this.fixos, new T.BoxGeometry(l, h, q), mat(g.tipo === 'tijolo' ? '#ffffff' : t.externo, g.tipo === 'tijolo' ? 'tijolo' : 'chapa'), x, y, z); const pos = m.geometry.attributes.position; for (let i = 0; i < pos.count; i++) pos.setXYZ(i, pos.getX(i)+x, pos.getY(i)+y, pos.getZ(i)+z); uvReal(m.geometry); m.position.set(0, 0, 0); return; } // a textura continua de um pedaço para o outro
    if (g.tipo !== 'teto') { movel(this.fixos, g); return; }
    const T0 = this.teto; bloco(T0, l-.3, .06, q-.3, x, g.y0+.03, z, '#cfccc4', 'reboco'); bloco(T0, l, h-.06, q, x, y+.03, z, this.dia ? '#6b4b33' : '#59636a', this.dia ? 'tabua' : null);
    if (this.dia) { const alt = 2.4, m = q/2+.35, c = Math.hypot(m, alt), a = Math.atan2(alt, m); for (const s of [-1, 1]) por(T0, caixa(l+.5, .1, c+.06), mat('#ffffff', 'telha'), x, g.y1+alt/2, z+s*m/2, s*a); por(T0, macia(l+.5, .14, .26, .06), mat('#8a4a34'), x, g.y1+alt+.03, z); for (const s of [-1, 1]) por(T0, perfil([[-m+.35, 0], [m-.35, 0], [0, alt-.12]], .16, 0), mat('#ffffff', 'tijolo'), x+s*(l/2-.5), g.y1, z); bloco(T0, .7, 1.5, .7, x-4, g.y1+2.1, z-2.6, '#ffffff', 'tijolo'); }
    else { for (const s of [-1, 1]) { bloco(T0, l+.1, .55, .12, x, g.y1+.2, z+s*q/2, '#4d585e', 'chapa'); bloco(T0, .12, .55, q, x+s*l/2, g.y1+.2, z, '#4d585e', 'chapa'); } for (const s of [-5, 3]) { bloco(T0, 1.6, .8, 1.2, x+s, g.y1+.4, z-1, '#9aa1a3', null, { rug:.5, metal:.5 }); } }
  }
  muro(m, dia) {
    const X = m.meiaX, Z = m.meiaZ, f = this.fixos; for (const [L, vira, x, z] of [[X*2+.4, 0, 0, -Z-.1], [X*2+.4, 0, 0, Z+.1], [Z*2+.4, 1, -X-.1, 0], [Z*2+.4, 1, X+.1, 0]]) {
      const g = new T.Group(); g.position.set(x, 0, z); g.rotation.y = vira*Math.PI/2; f.add(g);
      if (dia) { bloco(g, L, 2.1, .06, 0, 1.12, 0, '#9c7850', 'madeira'); bloco(g, L, .06, .16, 0, 2.2, 0, '#7d5c3a', 'tabua'); } else { bloco(g, L, .5, .22, 0, .25, 0, '#a5a095', 'concreto'); bloco(g, L, 1.8, .06, 0, 1.4, 0, '#7f8a8c', 'chapa'); }
      const n = Math.round(L/2.6); for (let i = 0; i <= n; i++) bloco(g, .13, 2.35, .16, -L/2+L*i/n, 1.17, 0, dia ? '#75573a' : '#50585b', dia ? 'tabua' : null, dia ? {} : { rug:.5, metal:.6 });
    }
  }
  entorno(c, dia) { // vizinhança ao longe
    const f = new T.Group(), n = this.leve ? 16 : 24; for (let i = 0; i < n; i++) { const a = i/n*Math.PI*2, d = rnd(38, 60), h = 3.2*Math.round(rnd(1, dia ? 3.4 : 5)), l = 3.2*Math.round(rnd(2, 4)), q = 3.2*Math.round(rnd(2, 4)), g = new T.Group(); g.position.set(Math.cos(a)*d, 0, Math.sin(a)*d); g.rotation.y = Math.PI/2*Math.round(rnd(0, 3))+rnd(-.15, .15); f.add(g); const b = new T.BoxGeometry(l, h, q).translate(l/2, h/2, q/2); uvReal(b, 3.2); por(g, b, mat(['#c9b79b', '#b59a83', '#a9aca6', '#c8c0ae', '#9b8f82'][i%5], 'fachada'), -l/2, 0, -q/2); if (dia && h < 7) { const m = q/2+.4, e = 1.7, r = Math.hypot(m, e), w = Math.atan2(e, m); for (const s of [-1, 1]) por(g, caixa(l+.6, .12, r), mat('#ffffff', 'telha'), 0, h+e/2, s*m/2, s*w); por(g, perfil([[-m+.4, 0], [m-.4, 0], [0, e-.1]], l-.2, 0), mat('#b5aa98', 'reboco')).position.y = h; } else bloco(g, l+.3, .5, q+.3, 0, h+.1, 0, '#8d877c', 'concreto'); }
    fundir(f); f.children.forEach(m => { m.castShadow = m.receiveShadow = false; }); c.add(f);
  }
  instancias(mundo, t) {
    const o = new T.Object3D(), por = {}; this.ondeId = new Map();
    for (const tipo of ['gesso', 'tabua']) {
      const l = mundo.paineis.filter(p => p.tipo === tipo), m = new T.InstancedMesh(new T.BoxGeometry(1, 1, 1), mat('#ffffff', tipo === 'gesso' ? 'reboco' : 'tabua', { mundo:true }), l.length); m.castShadow = m.receiveShadow = true; m.frustumCulled = false;
      l.forEach((p, i) => { this.ondeId.set(p.id, [m, i]); this.porPainel(o, p); m.setMatrixAt(i, p.vivo ? o.matrix : ZERO); m.setColorAt(i, this.corPainel(p, t)); }); this.cena.add(m); por[tipo] = m;
    }
    return por;
  }
  corPainel(p, t) { const c = new T.Color(p.tipo === 'tabua' ? '#9a6d42' : p.l < 2 && p.g.y0 === 0 ? '#8a9c90' : t.gesso[p.g.indice%t.gesso.length]); return c.multiplyScalar(p.tipo === 'tabua' ? .8+((p.id*37)%10)/28 : 1); }
  porPainel(o, p) { const f = p.tipo === 'tabua' ? .03 : 0; o.position.set((p.x0+p.x1)/2, (p.y0+p.y1)/2, (p.z0+p.z1)/2); o.scale.set(p.x1-p.x0, p.y1-p.y0-f, p.z1-p.z0); o.rotation.set(0, 0, 0); o.updateMatrix(); }
  novaRodada() { // paredes consertadas
    const o = new T.Object3D(); for (const p of this.p.mundo.paineis) { const [m, i] = this.ondeId.get(p.id); this.porPainel(o, p); m.setMatrixAt(i, o.matrix); m.instanceMatrix.needsUpdate = true; }
    for (let i = 0; i < FUROS; i++) { this.furos.m.setMatrixAt(i, ZERO); this.furos.l[i] = null; } this.furos.m.instanceMatrix.needsUpdate = true; this.det.l.forEach((d, i) => { d.t = 0; this.det.m.setMatrixAt(i, ZERO); }); this.det.m.instanceMatrix.needsUpdate = true; for (let i = 0; i < LASCAS; i++) { this.lascas.m.setMatrixAt(i, ZERO); this.lascas.l[i] = null; } this.lascas.m.instanceMatrix.needsUpdate = true; for (const f of this.fumos) { f.t = 0; f.q.visible = false; }
  }
  quebrar(caidos, dx = 0, dz = 0) {
    for (const p of caidos) {
      const [m, i] = this.ondeId.get(p.id); m.setMatrixAt(i, ZERO); m.instanceMatrix.needsUpdate = true; const cor = this.corPainel(p, this.p.mundo.mapa.tema), x = (p.x0+p.x1)/2, y = (p.y0+p.y1)/2, z = (p.z0+p.z1)/2, a = Math.hypot(x-dx, z-dz) || 1;
      for (let k = 0; k < (caidos.length > 14 ? 3 : 5); k++) this.detrito(x+rnd(-.2, .2), y+rnd(-.2, .2), z+rnd(-.2, .2), (x-dx)/a*rnd(.5, 3.5)+rnd(-1, 1), rnd(0, 3), (z-dz)/a*rnd(.5, 3.5)+rnd(-1, 1), p.tipo === 'tabua' ? [rnd(.15, .4), .025, rnd(.03, .08)] : k%2 ? [rnd(.02, .07), rnd(.02, .06), .03] : [rnd(.08, .24), rnd(.07, .2), .05], k%2 && p.tipo !== 'tabua' ? GESSO : cor, rnd(2.5, 5)); if (caidos.length < 6 || Math.random() < .25) this.fumo(x, y, z, p.tipo === 'tabua' ? .5 : .9, p.tipo === 'tabua' ? '#a58d70' : '#d9d3c6', .9, .4, .5);
      this.furos.l.forEach((f, q) => { if (f === p.id) { this.furos.l[q] = null; this.furos.m.setMatrixAt(q, ZERO); } });
    }
    const caiu = new Set(caidos.map(p => p.id)); this.lascas.l.forEach((d, i) => { if (caiu.has(d)) { this.lascas.l[i] = null; this.lascas.m.setMatrixAt(i, ZERO); } }); for (const p of caidos) for (const q of p.g.paineis) if (q.vivo && Math.abs(q.l-p.l)+Math.abs(q.k-p.k) === 1) this.lascar(q, p); this.lascas.m.instanceMatrix.needsUpdate = true; this.lascas.m.instanceColor.needsUpdate = true;
  }
  lascar(q, p) { // borda quebrada do buraco: só enfeite, não segura bala nem corpo
    const v = q.k === p.k, tab = q.tipo === 'tabua'; if (tab && v) return; const emX = q.x1-q.x0 > q.z1-q.z0, C = i => [(i.x0+i.x1)/2, (i.y0+i.y1)/2, (i.z0+i.z1)/2], a = C(q), b = C(p), d = new T.Vector3(b[0]-a[0], b[1]-a[1], b[2]-a[2]).normalize(), meio = v ? (q.y1-q.y0)/2 : (emX ? q.x1-q.x0 : q.z1-q.z0)/2, eixo = v ? (emX ? new T.Vector3(1, 0, 0) : new T.Vector3(0, 0, 1)) : new T.Vector3(0, 1, 0), comp = v ? (emX ? q.x1-q.x0 : q.z1-q.z0) : q.y1-q.y0, esp = (emX ? q.z1-q.z0 : q.x1-q.x0)*.92, n = tab ? 3 : 5, fora = new T.Vector3().crossVectors(eixo, d), M = new T.Matrix4(), cor = tab ? this.corPainel(q, this.p.mundo.mapa.tema) : GESSO, L = this.lascas;
    for (let i = 0; i < n; i++) { const w = comp/n*rnd(.7, 2.2), h = tab ? rnd(.03, .16) : .012+.11*Math.random()**2, s = ((i+.5)/n-.5)*(comp-w*.4), k = L.i = (L.i+1)%LASCAS; M.makeBasis(eixo.clone().multiplyScalar(w), d.clone().multiplyScalar(h), fora.clone().multiplyScalar(esp)); M.setPosition(a[0]+d.x*(meio+h/2-.003)+eixo.x*s, a[1]+d.y*(meio+h/2-.003)+eixo.y*s, a[2]+d.z*(meio+h/2-.003)+eixo.z*s); L.m.setMatrixAt(k, M); L.m.setColorAt(k, cor); L.l[k] = q.id; }
  }
  fumo(x, y, z, tam, cor, vida, sobe = .3, forca = .45, fogo = false) { const f = this.fumos[this.fi = (this.fi+1)%this.fumos.length], m = f.q.material; Object.assign(f, { t:vida, T:vida, tam, sobe, forca, vx:rnd(-.3, .3), vz:rnd(-.3, .3) }); f.q.position.set(x, y, z); m.color.set(cor); if (fogo) m.color.multiplyScalar(3); m.blending = fogo ? T.AdditiveBlending : T.NormalBlending; m.rotation = rnd(0, 6.3); m.opacity = 0; f.q.scale.setScalar(tam*.4); f.q.visible = true; }
  detrito(x, y, z, vx, vy, vz, s, cor, t) { const D = this.det, i = D.i = (D.i+1)%DET; D.l[i] = { x, y, z, vx, vy, vz, s, t, rx:rnd(0, 6), ry:rnd(0, 6), g:rnd(-8, 8) }; D.m.setColorAt(i, cor); D.m.instanceColor.needsUpdate = true; }
  furo(f, id = null) { const F = this.furos, i = F.i = (F.i+1)%FUROS, o = new T.Object3D(); o.position.set(f.x+f.n[0]*.006, f.y+f.n[1]*.006, f.z+f.n[2]*.006); o.lookAt(f.x+f.n[0], f.y+f.n[1], f.z+f.n[2]); o.rotateZ(rnd(0, 6.3)); o.scale.setScalar(rnd(.75, 1.25)); o.updateMatrix(); F.m.setMatrixAt(i, o.matrix); F.m.instanceMatrix.needsUpdate = true; F.l[i] = id; }
  tiro(e, foco) {
    const { j, arma, rastros } = e, meu = j === foco, faca = arma === 'faca', o = this.p.olhos(j), f = frente(j.yaw, j.pitch), d = { x:Math.cos(j.yaw), z:-Math.sin(j.yaw) }; const s = meu && j.mira > .6 ? .03 : .16, ini = new T.Vector3(o.x+f.x*.7+d.x*s, o.y+f.y*.7-(meu ? .1 : .16), o.z+f.z*.7+d.z*s);
    if (meu) { this.chute = Math.min(1.6, this.chute+(faca ? 1.4 : arma === 'shotgun' || arma === 'sniper' ? 1.3 : .55)); if (!faca) this.claraoT = .045; }
    if (!faca) { this.luz.position.copy(ini); this.luz.intensity = 22; if (!meu || !this.leve) this.fumo(ini.x+f.x*.3, ini.y+f.y*.3, ini.z+f.z*.3, .3, '#b9b6b0', .45, .5, meu ? .14 : .3); if (arma !== 'shotgun' && arma !== 'sniper') this.detrito(o.x+f.x*.35+d.x*.2, o.y-.16, o.z+f.z*.35+d.z*.2, d.x*2+rnd(-.4, .4), rnd(1.4, 2.4), d.z*2+rnd(-.4, .4), [.012, .012, .03], LATAO, 1.6); }
    for (const r of rastros) {
      const fim = new T.Vector3(r.x, r.y, r.z), L = ini.distanceTo(fim);
      if (!faca && L > 1.2) { const q = this.rastros[this.ri = (this.ri+1)%36]; q.t = .07; q.q.visible = true; q.q.position.copy(ini).lerp(fim, .5); q.q.scale.z = L; q.q.lookAt(fim); }
      for (const h of r.furos) { if (h.painel.vivo) this.furo(h, h.painel.id); this.faisca(h, h.painel.tipo === 'tabua' ? '#8f6840' : '#ddd6c8', 2); if (rastros.length < 3) this.fumo(h.x+h.n[0]*.1, h.y, h.z+h.n[2]*.1, .3, h.painel.tipo === 'tabua' ? '#a58d70' : '#e0dbd0', .5, .2, .4); }
      if (r.n && r.tipo !== 'limite' && r.tipo) { this.furo(r); this.faisca(r, r.tipo === 'metal' || r.tipo === 'container' ? '#ffd27a' : r.tipo === 'tijolo' ? '#8a4a34' : '#a89f8e', 3); if (rastros.length < 3) this.fumo(r.x+r.n[0]*.1, r.y+r.n[1]*.1, r.z+r.n[2]*.1, .32, r.tipo === 'tijolo' ? '#b08a78' : '#bdb5a6', .5, .25, .4); }
      if (r.alvo) { for (let i = 0; i < 4; i++) this.detrito(r.x, r.y, r.z, rnd(-2, 2), rnd(0, 3), rnd(-2, 2), [.03, .03, .03], new T.Color(COR.time[1-j.time]), .5); this.fumo(r.x, r.y, r.z, .28, COR.time[1-j.time], .3, .2, .5); }
    }
  }
  faisca(h, cor, n) { for (let i = 0; i < n; i++) this.detrito(h.x, h.y, h.z, h.n[0]*2+rnd(-1, 1), h.n[1]*2+rnd(0, 2), h.n[2]*2+rnd(-1, 1), [.022, .022, .022], new T.Color(cor), .5); }
  explosao(e) {
    const n = this.leve ? 3 : 6, R = e.raio*.4; for (let i = 0; i < n; i++) this.fumo(e.x+rnd(-.5, .5), e.y+rnd(0, .5), e.z+rnd(-.5, .5), R*rnd(1.1, 1.9), '#6b6257', rnd(1.1, 1.9), .9, .6); for (let i = 0; i < n; i++) this.fumo(e.x+rnd(-.4, .4), e.y+rnd(-.1, .5), e.z+rnd(-.4, .4), R*rnd(1, 1.7), i%2 ? '#ff9a3c' : '#ffd890', rnd(.18, .34), .6, .95, true);
    for (let i = 0; i < 12; i++) this.detrito(e.x, e.y, e.z, rnd(-6, 6), rnd(1, 6), rnd(-6, 6), [.04, .03, .04], new T.Color('#3a342e'), rnd(.8, 1.6)); this.luz.position.set(e.x, e.y+.5, e.z); this.luz.intensity = 80; const d = this.cam.position.distanceTo(this.luz.position); this.tremor = Math.max(this.tremor, Math.max(0, 1-d/14));
  }

  quadro(dt, foco, modo, mouse) {
    const p = this.p, t = performance.now()/1000, cam = this.cam; this.teto.visible = modo !== 'menu'; const [cx, cz, dx, dz] = p.mundo.mapa.predio, em = modo !== 'menu' && foco.x > cx && foco.x < dx && foco.z > cz && foco.z < dz ? 1 : 0; this.dentro += (em-this.dentro)*Math.min(1, dt*2.5);
    p.jogadores.forEach((j, i) => this.bonecos[i].atualizar(p, dt, modo !== 'menu' && j === foco && j.vivo));
    // granadas e cargas
    const vivos = new Set([...p.granadas, ...p.cargas]); for (const [k, m] of this.objetos) if (!vivos.has(k)) { this.cena.remove(m); this.objetos.delete(k); }
    for (const g of vivos) { let m = this.objetos.get(g); if (!m) { m = fazerObjeto(g); this.cena.add(m); this.objetos.set(g, m); } m.position.set(g.x, g.y, g.z); if (g.n) m.userData.led.visible = g.bipe > .06; else m.rotation.x += dt*9; }
    // detritos
    const D = this.det, o = this._o ||= new T.Object3D(); let mexeu = false;
    D.l.forEach((d, i) => { if (d.t <= 0) return; mexeu = true; d.t -= dt; if (d.t <= 0) { D.m.setMatrixAt(i, ZERO); return; } if (d.y > .04 || d.vy > 0) { d.vy -= 14*dt; d.x += d.vx*dt; d.y = Math.max(.03, d.y+d.vy*dt); d.z += d.vz*dt; d.rx += d.g*dt; d.ry += d.g*dt; } else d.vy = 0; const e = Math.min(1, d.t*3); o.position.set(d.x, d.y, d.z); o.rotation.set(d.rx, d.ry, 0); o.scale.set(d.s[0]*e, d.s[1]*e, d.s[2]*e); o.updateMatrix(); D.m.setMatrixAt(i, o.matrix); }); if (mexeu) D.m.instanceMatrix.needsUpdate = true;
    for (const r of this.rastros) if (r.t > 0) { r.t -= dt; r.q.material.opacity = Math.max(0, r.t/.07)*.8; if (r.t <= 0) r.q.visible = false; }
    for (const f of this.fumos) if (f.t > 0) { f.t -= dt; const k = 1-f.t/f.T; f.q.position.x += f.vx*dt; f.q.position.y += f.sobe*dt*(1-k*.5); f.q.position.z += f.vz*dt; f.q.scale.setScalar(f.tam*(.45+.85*Math.sqrt(k))); f.q.material.opacity = f.forca*Math.min(1, k*9)*(1-k); if (f.t <= 0) f.q.visible = false; }
    this.luz.intensity *= Math.exp(-dt*18); this.tremor *= Math.exp(-dt*5);

    let fov = this.fov, mostraMao = false;
    if (modo === 'menu') { const a = t*.12+.7; cam.position.set(Math.cos(a)*17, 15, Math.sin(a)*17); cam.lookAt(0, 0, 0); if (this.margem) cam.setViewOffset(innerWidth, innerHeight, -this.margem/2, 0, innerWidth, innerHeight); else cam.clearViewOffset(); }
    else {
      if (cam.view?.enabled) cam.clearViewOffset(); const tr = this.tremor*.06;
      if (foco.vivo) { const e = p.olhos(foco), a = p.arma(foco); cam.position.set(e.x, e.y-foco.degrau, e.z); cam.rotation.set(foco.pitch+foco.coice+rnd(-tr, tr), foco.yaw+rnd(-tr, tr), -foco.inclina*.2); fov = this.fov*(1-(1-a.zoom)*foco.mira)*(foco.correndo ? 1.06 : 1); mostraMao = true; }
      else { const al = foco.algoz, y = foco.y+.6; cam.position.lerp(this._v ||= new T.Vector3(), 0); cam.position.set(foco.x, y+.5, foco.z); if (al && al !== foco) { const w = Math.atan2(foco.x-al.x, foco.z-al.z), q = cam.rotation; let d = w-q.y; d = Math.atan2(Math.sin(d), Math.cos(d)); q.set(q.x*(1-Math.min(1, dt*5)), q.y+d*Math.min(1, dt*5), 0); } }
    }
    if (Math.abs(this.cam.fov-fov) > .05) { this.cam.fov += (fov-this.cam.fov)*Math.min(1, dt*16); this.cam.updateProjectionMatrix(); }
    this.r.toneMappingExposure = (this.dia ? 1 : 1.02)*(1+.55*this.dentro); // o olho se acostuma com o escuro de dentro
    if (this.nq++%2 === 0) this.r.shadowMap.needsUpdate = true; // sombra a cada dois quadros
    sombrear.value = modo === 'menu' ? .55 : 1; this.r.clear(); this.r.render(this.cena, cam);
    if (mostraMao) { this.primeiraPessoa(dt, foco, mouse); sombrear.value = 0; const luz = 1-.62*this.dentro, tiro = this.claraoT > 0 ? 2.5 : 0; this.hemiMao.intensity = (this.leve ? 2.2 : .6)*luz; this.solMao.intensity = (this.leve ? 2.4 : 2.6)*luz**2+tiro; this.cenaMao.environmentIntensity = .85*luz; this.r.clearDepth(); this.r.render(this.cenaMao, this.camMao); }
  }
  primeiraPessoa(dt, j, mouse) {
    const id = this.p.armaId(j), g = this.mao;
    if (id !== this.maoId || this.maoDono !== j || this.maoLeve !== this.leve) {
      this.maoId = id; this.maoDono = j; this.maoLeve = this.leve; g.traverse(o => o.geometry?.dispose()); g.clear(); this.armaMao = fazerArma(id); const u = this.armaMao.userData, c = COR.time[j.time], [a, b, d] = u.dir, W = (x, y, z) => new T.Vector3(x, y, z), br = new T.Group(); g.add(this.armaMao, br);
      fazerMao(br, u.dir, false, .034); fazerManga(br, W(a+.018, b-.012, d+.045), W(a+.1, b-.17, d+.42), c); if (u.esq) { const [x, y, z] = u.esq; fazerMao(br, u.esq, true, .046); fazerManga(br, W(x-.02, y-.05, z+.035), W(x-.2, y-.24, z+.34), c); } else if (id === 'pistola') { fazerMao(br, [a-.006, b-.012, d-.012], true, .03); fazerManga(br, W(a-.03, b-.06, d+.03), W(a-.2, b-.2, d+.4), c); }
      fundir(br); this.trocaT = 1; if (this.lun) { this.cenaMao.remove(this.lun); this.lun.traverse(o => o.geometry?.dispose()); this.lun = null; } if (id === 'sniper') this.cenaMao.add(this.lun = fazerLuneta());
    }
    const v = Math.hypot(j.vx, j.vz), m = j.mira; this.bob += v*dt*1.75; this.trocaT = Math.max(0, this.trocaT-dt*4.5); this.chute *= Math.exp(-dt*14);
    this.swayX += (mouse.x*.0006-this.swayX)*Math.min(1, dt*10); this.swayY += (mouse.y*.0006-this.swayY)*Math.min(1, dt*10); mouse.x *= .5; mouse.y *= .5;
    const b = Math.min(1, v/6)*(1-m*.85), a = this.p.arma(j), rec = j.recarga ? Math.sin(Math.min(1, (1-j.recarga/a.recarga))*Math.PI) : 0, cor = this.corre = (this.corre || 0)+((j.correndo ? 1 : 0)-(this.corre || 0))*Math.min(1, dt*10), golpe = id === 'faca' ? this.chute : 0;
    const miraY = -this.armaMao.userData.mira, E = .9; // a alça de mira para bem no centro da tela
    g.scale.setScalar(E); g.position.set(.125*(1-m)-this.swayX*3+Math.cos(this.bob)*.012*b-golpe*.12, -.15*(1-m)+miraY*E*m+Math.abs(Math.sin(this.bob))*.014*b-.18*rec-.3*this.trocaT-cor*.04+this.swayY*2, -.4-.02*m+(golpe ? -golpe*.16 : this.chute*.05));
    g.rotation.set((golpe ? -.2*golpe : this.chute*.07)-rec*.6-this.trocaT*.6-cor*.25, this.swayX*4+cor*.65+golpe*.5, rec*.5+cor*.15);
    const olho = this.lun ? Math.max(0, Math.min(1, (m-.55)/.4)) : 0; g.visible = !olho; if (this.lun) { this.lun.visible = olho > 0; const s = 1-olho, c = this.lun.userData.corpo.position; this.lun.position.set(s*.05, -s*.14, -.31); c.set(Math.max(-.006, Math.min(.006, -this.swayX*.5)), Math.max(-.006, Math.min(.006, this.swayY*.5)), this.chute*.02); this.lun.rotation.z = -this.chute*.01; }
    this.claraoT -= dt; this.clarao.visible = this.claraoT > 0 && !olho; if (this.clarao.visible) { g.updateMatrixWorld(); this.clarao.position.set(0, .018, this.armaMao.userData.boca-.03).applyMatrix4(this.armaMao.matrixWorld); this.clarao.rotation.z = Math.random()*6; this.clarao.scale.setScalar(rnd(.8, 1.3)*(1-m*.45)); }
  }
}
const ZERO = new T.Matrix4().makeScale(0, 0, 0), BRANCO = new T.Color('#ffffff'), GESSO = new T.Color('#d6d0c4'), LATAO = new T.Color('#c79a45');
