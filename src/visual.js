import * as T from 'three';
import { ALTURA } from './mapas.js';
import { frente, quantoDeita } from './partida.js';
const COR = { time:['#f5b21f', '#e0402f'], roupa:['#5b4a1f', '#4a2320'] };
const rnd = (a, b) => a+Math.random()*(b-a);

// ---------- texturas desenhadas em canvas ----------
function textura(w, h, desenha, rep = true) { const c = document.createElement('canvas'); c.width = w; c.height = h; desenha(c.getContext('2d'), w, h); const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.anisotropy = 8; if (rep) t.wrapS = t.wrapT = T.RepeatWrapping; return t; }
const grao = (g, w, h, n, a) => { for (let i = 0; i < n; i++) { g.fillStyle = Math.random() < 0.5 ? `rgba(0,0,0,${a})` : `rgba(255,255,255,${a})`; g.fillRect(Math.random()*w, Math.random()*h, rnd(1, 4), rnd(1, 4)); } };
const TEX = { // uma repetição = 2 metros
  tijolo:() => textura(256, 256, (g, w, h) => { g.fillStyle = '#d8d0c6'; g.fillRect(0, 0, w, h); for (let l = 0; l < 16; l++) for (let c = -1; c < 5; c++) { const v = 215+Math.random()*40|0; g.fillStyle = `rgb(${v},${v},${v})`; g.fillRect(c*64+(l%2)*32+1.5, l*16+1.5, 61, 13); } grao(g, w, h, 700, 0.05); }),
  metal:() => textura(256, 256, (g, w, h) => { for (let x = 0; x < w; x += 32) { const q = g.createLinearGradient(x, 0, x+32, 0); q.addColorStop(0, '#c4c4c4'); q.addColorStop(0.3, '#fff'); q.addColorStop(0.7, '#eee'); q.addColorStop(1, '#a9a9a9'); g.fillStyle = q; g.fillRect(x, 0, 32, h); } grao(g, w, h, 300, 0.04); }),
  madeira:() => textura(256, 256, (g, w, h) => { for (let y = 0; y < 8; y++) { const v = 210+Math.random()*45|0; g.fillStyle = `rgb(${v},${v},${v})`; g.fillRect(0, y*32, w, 31); g.fillStyle = 'rgba(0,0,0,.35)'; g.fillRect(0, y*32+31, w, 1); g.fillRect(Math.random()*w, y*32, 1.5, 31); g.strokeStyle = 'rgba(0,0,0,.06)'; for (let i = 0; i < 4; i++) { g.beginPath(); const yy = y*32+rnd(4, 28); g.moveTo(0, yy); g.lineTo(w, yy+rnd(-2, 2)); g.stroke(); } } }),
  grama:() => textura(256, 256, (g, w, h) => { g.fillStyle = '#6fa05a'; g.fillRect(0, 0, w, h); for (let i = 0; i < 2600; i++) { g.fillStyle = ['#7aae62', '#64934f', '#83b66b'][i%3]; g.fillRect(Math.random()*w, Math.random()*h, 2, rnd(2, 6)); } }),
  asfalto:() => textura(256, 256, (g, w, h) => { g.fillStyle = '#7c7f80'; g.fillRect(0, 0, w, h); grao(g, w, h, 4000, 0.06); }),
  liso:() => textura(128, 128, (g, w, h) => { g.fillStyle = '#fff'; g.fillRect(0, 0, w, h); grao(g, w, h, 500, 0.025); }),
};
function caixaUV(l, h, p) { // textura com escala real, sem esticar
  const g = new T.BoxGeometry(l, h, p), u = g.attributes.uv, d = [[p, h], [p, h], [l, p], [l, p], [l, h], [l, h]];
  for (let f = 0; f < 6; f++) for (let i = 0; i < 4; i++) u.setXY(f*4+i, u.getX(f*4+i)*d[f][0]/2, u.getY(f*4+i)*d[f][1]/2); return g;
}
const mats = new Map(); const mat = (cor, tex, extra) => { const k = cor+tex+JSON.stringify(extra || 0); if (!mats.has(k)) mats.set(k, new T.MeshLambertMaterial({ color:cor, map:tex ? (TEX[tex].t ||= TEX[tex]()) : null, ...extra })); return mats.get(k); };
const bloco = (pai, l, h, p, x, y, z, cor, tex) => { const m = new T.Mesh(tex ? caixaUV(l, h, p) : new T.BoxGeometry(l, h, p), mat(cor, tex)); m.position.set(x, y, z); m.castShadow = m.receiveShadow = true; pai.add(m); return m; };

// ---------- armas de blocos (cano para -Z) ----------
export function fazerArma(id) {
  const g = new T.Group(), b = (l, h, p, x, y, z, c) => bloco(g, l, h, p, x, y, z, c), P = '#2a2e31', C = '#53595d', M = '#9a6a3c'; let boca = -0.6;
  if (id === 'rifle') { b(.06,.1,.4,0,0,-.05,P); b(.05,.06,.26,0,.01,-.37,C); b(.022,.022,.2,0,.015,-.58,P); b(.045,.17,.07,0,-.12,-.1,C); b(.045,.12,.05,0,-.1,.1,P); b(.05,.09,.2,0,-.02,.24,C); b(.035,.05,.12,0,.08,-.04,P); boca = -.7; }
  if (id === 'smg') { b(.06,.1,.3,0,0,-.05,C); b(.03,.03,.14,0,.01,-.26,P); b(.04,.2,.05,0,-.14,-.08,P); b(.04,.11,.05,0,-.1,.07,P); b(.03,.05,.14,0,0,.16,P); b(.02,.03,.06,0,.065,-.1,P); boca = -.35; }
  if (id === 'shotgun') { b(.06,.09,.26,0,0,0,P); b(.035,.035,.5,0,.02,-.36,C); b(.05,.05,.2,0,-.03,-.32,M); b(.045,.11,.06,0,-.08,.12,M); b(.05,.09,.22,0,-.04,.24,M); boca = -.62; }
  if (id === 'sniper') { b(.055,.09,.42,0,0,-.05,'#5e6b46'); b(.026,.026,.5,0,.02,-.5,P); b(.05,.05,.24,0,.1,-.04,P); b(.06,.06,.04,0,.1,-.17,C); b(.045,.1,.07,0,-.09,-.05,P); b(.045,.11,.05,0,-.09,.12,P); b(.05,.11,.22,0,-.02,.26,'#5e6b46'); boca = -.76; }
  if (id === 'pistola') { b(.045,.065,.24,0,.02,-.06,P); b(.04,.13,.06,0,-.07,.03,C); boca = -.2; }
  if (id === 'faca') { b(.03,.04,.13,0,0,.04,P); b(.012,.045,.22,0,.005,-.13,'#cfd6d8'); boca = -.24; }
  g.userData.boca = boca; return g;
}

// ---------- personagem de blocos ----------
class Boneco {
  constructor(cena, j, eu) {
    this.g = new T.Group(); cena.add(this.g); this.j = j; const c = COR.time[j.time], r = COR.roupa[j.time], pele = ['#c98d63', '#8a5a3b', '#e6b58c', '#6d452d'][j.id%4];
    this.pernas = [-1, 1].map(s => { const p = new T.Group(); p.position.set(s*.16, .7, 0); bloco(p, .28, .7, .3, 0, -.35, 0, r); bloco(p, .29, .12, .36, 0, -.64, -.03, '#22282a'); this.g.add(p); return p; });
    this.tronco = new T.Group(); this.tronco.position.y = .7; this.g.add(this.tronco);
    bloco(this.tronco, .62, .68, .34, 0, .34, 0, c); bloco(this.tronco, .5, .4, .42, 0, .36, 0, '#2c3437');
    this.cabeca = new T.Group(); this.cabeca.position.y = .7; this.tronco.add(this.cabeca); bloco(this.cabeca, .4, .4, .4, 0, .2, 0, pele); bloco(this.cabeca, .45, .2, .46, 0, .34, 0, c); bloco(this.cabeca, .36, .1, .06, 0, .2, -.2, '#1c2224');
    this.bracos = new T.Group(); this.bracos.position.set(0, .54, 0); this.tronco.add(this.bracos);
    const b1 = bloco(this.bracos, .17, .17, .55, .3, -.06, -.24, c), b2 = bloco(this.bracos, .17, .17, .62, -.17, -.08, -.3, c); b1.rotation.y = .18; b2.rotation.y = -.55;
    this.mao = new T.Group(); this.mao.position.set(.18, .02, -.52); this.mao.scale.setScalar(1.25); this.bracos.add(this.mao); this.armaId = null; this.t = 0; this.queda = 0;
    if (j.time === eu.time && j !== eu) { const t = textura(256, 64, (q, w) => { q.font = '700 44px Barlow'; q.textAlign = 'center'; q.lineWidth = 7; q.strokeStyle = '#17262b'; q.strokeText(j.nome, w/2, 46); q.fillStyle = COR.time[j.time]; q.fillText(j.nome, w/2, 46); }, false); this.nome = new T.Sprite(new T.SpriteMaterial({ map:t, depthTest:false, transparent:true })); this.nome.scale.set(1.2, .3, 1); this.nome.position.y = 2.25; this.g.add(this.nome); }
  }
  atualizar(p, dt, esconder) {
    const j = this.j; this.g.visible = !esconder; const id = p.armaId(j);
    if (id !== this.armaId) { this.armaId = id; this.mao.clear(); this.mao.add(fazerArma(id)); }
    this.g.position.set(j.x, j.y-(j.vivo ? j.degrau : 0), j.z); this.g.rotation.y = j.yaw;
    const v = Math.hypot(j.vx, j.vz); this.t += v*dt*2.4; const a = j.vivo && j.chao ? Math.min(.75, v*.13) : 0, de = quantoDeita(j), ag = Math.min(1, (1.8-j.alt)/.55)*(1-de), D = Math.PI/2*de;
    this.pernas.forEach((q, i) => { q.rotation.x = Math.sin(this.t+i*Math.PI)*a+(j.vivo && !j.chao ? (i ? .5 : -.4) : 0)+ag*(i ? .9 : -.9)*.5; q.scale.y = (1-ag*.6)*(1-de+de*Math.max(.15, Math.min(1, (j.atras-.65)/.7))); q.position.set(q.position.x, (.7-ag*.42)*(1-de)+.17*de, .72*de); if (de > 0) { q.rotation.x = q.rotation.x*(1-de)-D; q.rotation.z = (i ? 1 : -1)*de*(.12+Math.sin(this.t*1.5)*.1); } else q.rotation.z = 0; });
    this.tronco.position.set(0, (.7-ag*.42)*(1-de)+.17*de, .72*de); this.tronco.rotation.x = -D; this.tronco.scale.y = 1-ag*.12; this.tronco.rotation.z = -j.inclina*.42; this.cabeca.rotation.x = j.pitch*.7+D*.95; this.bracos.rotation.x = D+(j.recarga ? -.6 : j.correndo ? -.5 : j.pitch+j.coice);
    this.queda = j.vivo ? 0 : Math.min(1, this.queda+dt*3.2); this.g.rotation.x = 0; if (this.queda) { this.g.rotation.order = 'YXZ'; this.g.rotation.x = Math.PI/2*this.queda**2*(1-de); this.g.position.y = j.y+.18*this.queda*(1-de); }
    if (this.nome) this.nome.visible = j.vivo;
  }
}

export class Visual {
  constructor(tela, leve = false) {
    this.leve = leve; this.sombras = true; // leve: celular e tablet
    this.r = new T.WebGLRenderer({ canvas:tela, antialias:!leve || devicePixelRatio < 2, powerPreference:'high-performance' }); this.r.shadowMap.enabled = true; this.r.shadowMap.type = leve ? T.PCFShadowMap : T.PCFSoftShadowMap; this.r.autoClear = false;
    this.qualidade = Math.min(devicePixelRatio, leve ? 1.4 : 1.75); this.cam = new T.PerspectiveCamera(80, 1, .05, 160); this.cam.rotation.order = 'YXZ'; this.fov = 80; this.tremor = 0;
    // mundo da arma em primeira pessoa
    this.cenaMao = new T.Scene(); this.camMao = new T.PerspectiveCamera(55, 1, .01, 10); this.cenaMao.add(new T.HemisphereLight('#ffffff', '#8d8272', 2.2)); const l = new T.DirectionalLight('#fff', 1.8); l.position.set(1, 2, 1); this.cenaMao.add(l);
    this.mao = new T.Group(); this.cenaMao.add(this.mao); this.clarao = new T.Mesh(new T.PlaneGeometry(.22, .22), new T.MeshBasicMaterial({ map:textura(64, 64, (g, w) => { const q = g.createRadialGradient(32, 32, 0, 32, 32, 32); q.addColorStop(0, '#fff'); q.addColorStop(.3, '#ffd76a'); q.addColorStop(1, 'rgba(255,150,30,0)'); g.fillStyle = q; g.fillRect(0, 0, w, w); }, false), transparent:true, blending:T.AdditiveBlending, depthWrite:false })); this.cenaMao.add(this.clarao); this.claraoT = 0; this.bob = 0; this.swayX = this.swayY = 0; this.chute = 0; this.trocaT = 0;
    this.redimensionar(); addEventListener('resize', () => this.redimensionar()); addEventListener('orientationchange', () => setTimeout(() => this.redimensionar(), 350));
  }
  aliviar() { if (this.qualidade > 0.75) { this.qualidade *= 0.8; this.redimensionar(); } else if (this.leve && this.sombras) { this.sombras = false; this.sol.castShadow = false; } }
  redimensionar() { this.r.setPixelRatio(this.qualidade); this.r.setSize(innerWidth, innerHeight, false); this.cam.aspect = this.camMao.aspect = innerWidth/innerHeight; this.cam.updateProjectionMatrix(); this.camMao.updateProjectionMatrix(); }

  montar(p) {
    if (this.cena) this.cena.traverse(o => { if (o.geometry) o.geometry.dispose(); if (o.isInstancedMesh) o.dispose(); });
    this.p = p; const m = p.mundo.mapa, c = this.cena = new T.Scene(), t = m.tema; c.background = new T.Color(t.ceu); c.fog = new T.Fog(t.ceu, 42, 105);
    c.add(new T.HemisphereLight('#ffffff', '#b8ab94', 2.3)); const sol = this.sol = new T.DirectionalLight('#fff1d2', 2.3); sol.position.set(13, 24, 17); sol.castShadow = this.sombras; sol.shadow.mapSize.setScalar(this.leve ? 1024 : 2048); Object.assign(sol.shadow.camera, { left:-28, right:28, top:28, bottom:-28, near:2, far:70 }); sol.shadow.bias = -.0006; sol.shadow.normalBias = .03; c.add(sol);
    const chao = new T.Mesh(new T.PlaneGeometry(160, 160), mat('#ffffff', t.chao).clone()); chao.material.map = chao.material.map.clone(); chao.material.map.repeat.set(80, 80); chao.rotation.x = -Math.PI/2; chao.receiveShadow = true; c.add(chao);
    const [x0, z0, x1, z1] = m.predio; const piso = bloco(c, x1-x0, .04, z1-z0, (x0+x1)/2, 0, (z0+z1)/2, t.piso, t.chao === 'grama' ? 'madeira' : 'liso'); piso.castShadow = false;
    this.fixos = new T.Group(); c.add(this.fixos); this.paredes = new T.Group(); c.add(this.paredes);
    for (const g of p.mundo.grupos) this.peca(g, t);
    // cerca e entorno
    const X = m.meiaX, Z = m.meiaZ; for (const [l, q, x, z] of [[X*2+.4, .2, 0, -Z-.1], [X*2+.4, .2, 0, Z+.1], [.2, Z*2, -X-.1, 0], [.2, Z*2, X+.1, 0]]) bloco(c, l, 2.3, q, x, 1.15, z, t.chao === 'grama' ? '#e8dcc2' : '#8f9a9b', t.chao === 'grama' ? 'madeira' : 'metal');
    for (let i = 0; i < 26; i++) { const a = i/26*Math.PI*2, d = rnd(36, 50), h = rnd(4, 11), l = rnd(6, 10); const b = bloco(c, l, h, l, Math.cos(a)*d, h/2, Math.sin(a)*d, ['#e2b48a', '#d98d6c', '#8fb7b5', '#ead9ae', '#b9c6a0'][i%5], 'tijolo'); b.castShadow = false; b.rotation.y = rnd(-.2, .2); }
    this.paineis = this.instancias(p.mundo, t);
    // efeitos reaproveitados
    this.det = { m:new T.InstancedMesh(new T.BoxGeometry(1, 1, 1), new T.MeshLambertMaterial(), 420), l:[], i:0 }; this.det.m.castShadow = true; this.det.m.frustumCulled = false; for (let i = 0; i < 420; i++) { this.det.l.push({ t:0 }); this.det.m.setMatrixAt(i, ZERO); this.det.m.setColorAt(i, new T.Color('#fff')); } c.add(this.det.m);
    this.furos = { m:new T.InstancedMesh(new T.CircleGeometry(.035, 8), new T.MeshBasicMaterial({ color:'#1d1c1a', polygonOffset:true, polygonOffsetFactor:-2 }), 260), l:Array(260).fill(null), i:0 }; this.furos.m.frustumCulled = false; for (let i = 0; i < 260; i++) this.furos.m.setMatrixAt(i, ZERO); c.add(this.furos.m);
    this.rastros = Array.from({ length:36 }, () => { const q = new T.Mesh(new T.BoxGeometry(.018, .018, 1), new T.MeshBasicMaterial({ color:'#ffe7a3', transparent:true, depthWrite:false })); q.visible = false; c.add(q); return { q, t:0 }; }); this.ri = 0;
    this.bolas = Array.from({ length:5 }, () => { const q = new T.Mesh(new T.IcosahedronGeometry(1, 2), new T.MeshBasicMaterial({ color:'#ffcf70', transparent:true, depthWrite:false })); q.visible = false; c.add(q); return { q, t:0, r:1 }; }); this.bi = 0;
    this.luz = new T.PointLight('#ffc56b', 0, 9, 1.6); c.add(this.luz);
    this.bonecos = p.jogadores.map(j => new Boneco(c, j, p.eu)); this.objetos = new Map(); this.maoId = null;
  }
  peca(g, t) {
    if (g.tipo === 'limite' || g.paineis) return; const l = g.x1-g.x0, h = g.y1-g.y0, q = g.z1-g.z0, x = (g.x0+g.x1)/2, y = (g.y0+g.y1)/2, z = (g.z0+g.z1)/2, f = this.fixos, B = (...a) => bloco(f, ...a);
    if (g.tipo === 'teto') { this.teto = bloco(this.cena, l, h, q, x, y, z, '#7b5a4c', 'madeira'); return; }
    if (g.tipo === 'tijolo' || g.tipo === 'metal') { bloco(this.paredes, l, h, q, x, y, z, t.externo, g.tipo); return; }
    switch (g.tipo) {
      case 'mesa': B(l, .07, q, x, h-.035, z, '#b9814a', 'madeira'); for (const a of [-1, 1]) for (const b of [-1, 1]) B(.08, h-.07, .08, x+a*(l/2-.07), (h-.07)/2, z+b*(q/2-.07), '#8b5d33'); break;
      case 'sofa': { const v = l < q; B(l, .42, q, x, .21, z, '#3d7f86'); v ? B(.25, h, q, x+Math.sign(x)*(l/2-.125), h/2, z, '#35707a') : B(l, h, .25, x, h/2, z, '#35707a'); for (const a of [-1, 1]) v ? B(l, .6, .2, x, .3, z+a*(q/2-.1), '#35707a') : B(.2, .6, q, x+a*(l/2-.1), .3, z, '#35707a'); break; }
      case 'cama': B(l, .3, q, x, .15, z, '#8b5d33', 'madeira'); B(l-.06, .25, q-.06, x, .42, z, '#f3ead8'); B(l*.6, .06, q-.02, x+l*.18, .53, z, '#d2604a'); B(.4, .1, q*.6, x-l*.38, .58, z, '#ffffff'); break;
      case 'geladeira': B(l, h, q, x, y, z, '#e9eef0', 'liso'); B(l+.02, .02, q+.02, x, h*.65, z, '#9aa5a9'); break;
      case 'balcao': B(l, h-.06, q, x, (h-.06)/2, z, '#4f7a74', 'liso'); B(l+.06, .06, q+.06, x, h-.03, z, '#efe6d2'); break;
      case 'estante': case 'prateleira': { B(l, h, q, x, y, z, g.tipo === 'estante' ? '#a06f40' : '#4e6a78', 'madeira'); const v = l < q; for (let n = 0; n < 4; n++) for (let k = 0; k < Math.max(l, q)*2.4; k++) { const o = -Math.max(l, q)/2+.25+k*.4, a = .2+Math.random()*.15, cor = ['#d2604a', '#e9b23a', '#3d7f86', '#efe6d2', '#b98a5c'][Math.random()*5|0]; v ? B(l+.05, a, .28, x, .2+n*h/4+a/2, z+o, cor) : B(.28, a, q+.05, x+o, .2+n*h/4+a/2, z, cor); } break; }
      case 'armario': B(l, h, q, x, y, z, '#94683d', 'madeira'); B(l+.02, .03, q+.02, x, h-.12, z, '#6f4b2a'); break;
      case 'carro': { const v = l < q, L = Math.max(l, q), W = Math.min(l, q), cg = new T.Group(); cg.position.set(x, 0, z); if (v) cg.rotation.y = Math.PI/2; f.add(cg); bloco(cg, L, .55, W, 0, .6, 0, '#3f7fb0'); bloco(cg, L*.52, .55, W*.86, -.1, 1.13, 0, '#23353d'); bloco(cg, L*.5, .06, W*.88, -.1, 1.42, 0, '#3f7fb0'); for (const a of [-1, 1]) for (const b of [-1, 1]) { const r = new T.Mesh(new T.CylinderGeometry(.34, .34, .24, 14), mat('#1f2426')); r.rotation.x = Math.PI/2; r.position.set(a*L*.31, .34, b*(W/2-.1)); r.castShadow = true; cg.add(r); } break; }
      case 'tronco': B(l*.7, 3, q*.7, x, 1.5, z, '#7b5638', 'madeira'); for (const [a, b, d, s] of [[0, 3.8, 0, 2.6], [.7, 4.8, .3, 1.9], [-.8, 4.4, -.5, 1.7]]) B(s, s*.75, s, x+a, b, z+d, a ? '#5f9550' : '#53874a'); break;
      case 'container': B(l, h, q, x, y, z, '#c7553c', 'metal'); break;
      case 'mureta': B(l, h, q, x, y, z, '#cfc3ab', 'liso'); break;
      default: B(l, h, q, x, y, z, '#c08a4e', 'madeira'); B(l+.04, .08, q+.04, x, .06, z, '#8b5d33'); B(l+.04, .08, q+.04, x, h-.06, z, '#8b5d33');
    }
  }
  instancias(mundo, t) {
    const o = new T.Object3D(), por = {}; this.ondeId = new Map();
    for (const tipo of ['gesso', 'tabua']) {
      const l = mundo.paineis.filter(p => p.tipo === tipo), m = new T.InstancedMesh(new T.BoxGeometry(1, 1, 1), new T.MeshLambertMaterial({ map:(TEX[tipo === 'gesso' ? 'liso' : 'madeira'].t ||= TEX[tipo === 'gesso' ? 'liso' : 'madeira']()) }), l.length); m.castShadow = m.receiveShadow = true; m.frustumCulled = false;
      l.forEach((p, i) => { this.ondeId.set(p.id, [m, i]); this.porPainel(o, p); m.setMatrixAt(i, o.matrix); m.setColorAt(i, this.corPainel(p, t)); }); this.cena.add(m); por[tipo] = m;
    }
    return por;
  }
  corPainel(p, t) { const c = new T.Color(p.tipo === 'tabua' ? '#b67c43' : p.l < 2 && p.g.y0 === 0 ? '#9db3a6' : t.gesso[p.g.indice%t.gesso.length]); return c.multiplyScalar(p.tipo === 'tabua' ? .82+((p.id*37)%10)/40 : .975+((p.id*37)%10)/250); }
  porPainel(o, p) { const f = p.tipo === 'tabua' ? .03 : 0; o.position.set((p.x0+p.x1)/2, (p.y0+p.y1)/2, (p.z0+p.z1)/2); o.scale.set(p.x1-p.x0, p.y1-p.y0-f, p.z1-p.z0); o.rotation.set(0, 0, 0); o.updateMatrix(); }
  novaRodada() { // paredes consertadas
    const o = new T.Object3D(); for (const p of this.p.mundo.paineis) { const [m, i] = this.ondeId.get(p.id); this.porPainel(o, p); m.setMatrixAt(i, o.matrix); m.instanceMatrix.needsUpdate = true; }
    for (let i = 0; i < 260; i++) { this.furos.m.setMatrixAt(i, ZERO); this.furos.l[i] = null; } this.furos.m.instanceMatrix.needsUpdate = true; this.det.l.forEach((d, i) => { d.t = 0; this.det.m.setMatrixAt(i, ZERO); }); this.det.m.instanceMatrix.needsUpdate = true;
  }
  quebrar(caidos, dx = 0, dz = 0) {
    for (const p of caidos) {
      const [m, i] = this.ondeId.get(p.id); m.setMatrixAt(i, ZERO); m.instanceMatrix.needsUpdate = true; const cor = this.corPainel(p, this.p.mundo.mapa.tema), x = (p.x0+p.x1)/2, y = (p.y0+p.y1)/2, z = (p.z0+p.z1)/2, a = Math.hypot(x-dx, z-dz) || 1;
      for (let k = 0; k < (caidos.length > 14 ? 3 : 5); k++) this.detrito(x+rnd(-.2, .2), y+rnd(-.2, .2), z+rnd(-.2, .2), (x-dx)/a*rnd(.5, 3.5)+rnd(-1, 1), rnd(0, 3), (z-dz)/a*rnd(.5, 3.5)+rnd(-1, 1), p.tipo === 'tabua' ? [.3, .04, .08] : [rnd(.06, .2), rnd(.05, .16), .06], cor, rnd(2, 4));
      this.furos.l.forEach((f, q) => { if (f === p.id) { this.furos.l[q] = null; this.furos.m.setMatrixAt(q, ZERO); } });
    }
  }
  detrito(x, y, z, vx, vy, vz, s, cor, t) { const D = this.det, i = D.i = (D.i+1)%420; D.l[i] = { x, y, z, vx, vy, vz, s, t, rx:rnd(0, 6), ry:rnd(0, 6), g:rnd(-8, 8) }; D.m.setColorAt(i, cor); D.m.instanceColor.needsUpdate = true; }
  furo(f, id = null) { const F = this.furos, i = F.i = (F.i+1)%260, o = new T.Object3D(); o.position.set(f.x+f.n[0]*.006, f.y+f.n[1]*.006, f.z+f.n[2]*.006); o.lookAt(f.x+f.n[0], f.y+f.n[1], f.z+f.n[2]); o.updateMatrix(); F.m.setMatrixAt(i, o.matrix); F.m.instanceMatrix.needsUpdate = true; F.l[i] = id; }
  tiro(e, foco) {
    const { j, arma, rastros } = e, meu = j === foco, faca = arma === 'faca', o = this.p.olhos(j), f = frente(j.yaw, j.pitch), d = { x:Math.cos(j.yaw), z:-Math.sin(j.yaw) }; const s = meu && j.mira > .6 ? .03 : .16, ini = new T.Vector3(o.x+f.x*.7+d.x*s, o.y+f.y*.7-(meu ? .1 : .16), o.z+f.z*.7+d.z*s);
    if (meu) { this.chute = Math.min(1.6, this.chute+(faca ? 1.4 : arma === 'shotgun' || arma === 'sniper' ? 1.3 : .55)); if (!faca) this.claraoT = .045; }
    if (!faca) { this.luz.position.copy(ini); this.luz.intensity = 22; }
    for (const r of rastros) {
      const fim = new T.Vector3(r.x, r.y, r.z), L = ini.distanceTo(fim);
      if (!faca && L > 1.2) { const q = this.rastros[this.ri = (this.ri+1)%36]; q.t = .07; q.q.visible = true; q.q.position.copy(ini).lerp(fim, .5); q.q.scale.z = L; q.q.lookAt(fim); }
      for (const h of r.furos) { if (h.painel.vivo) this.furo(h, h.painel.id); this.faisca(h, h.painel.tipo === 'tabua' ? '#b67c43' : '#e8dfcc', 2); }
      if (r.n && r.tipo !== 'limite' && r.tipo) { this.furo(r); this.faisca(r, r.tipo === 'metal' || r.tipo === 'container' ? '#ffd27a' : '#c9beab', 3); }
      if (r.alvo) for (let i = 0; i < 4; i++) this.detrito(r.x, r.y, r.z, rnd(-2, 2), rnd(0, 3), rnd(-2, 2), [.05, .05, .05], new T.Color(COR.time[1-j.time]), .6);
    }
  }
  faisca(h, cor, n) { for (let i = 0; i < n; i++) this.detrito(h.x, h.y, h.z, h.n[0]*2+rnd(-1, 1), h.n[1]*2+rnd(0, 2), h.n[2]*2+rnd(-1, 1), [.04, .04, .04], new T.Color(cor), .5); }
  explosao(e) { const b = this.bolas[this.bi = (this.bi+1)%5]; b.t = .35; b.r = e.raio*.55; b.q.position.set(e.x, e.y, e.z); b.q.visible = true; this.luz.position.set(e.x, e.y+.5, e.z); this.luz.intensity = 160; const d = this.cam.position.distanceTo(b.q.position); this.tremor = Math.max(this.tremor, Math.max(0, 1-d/14)); }

  quadro(dt, foco, modo, mouse) {
    const p = this.p, t = performance.now()/1000, cam = this.cam; this.teto.visible = modo !== 'menu';
    p.jogadores.forEach((j, i) => this.bonecos[i].atualizar(p, dt, modo !== 'menu' && j === foco && j.vivo));
    // granadas e cargas
    const vivos = new Set([...p.granadas, ...p.cargas]); for (const [k, m] of this.objetos) if (!vivos.has(k)) { this.cena.remove(m); this.objetos.delete(k); }
    for (const g of vivos) { let m = this.objetos.get(g); if (!m) { m = new T.Group(); if (g.n) { bloco(m, .34, .24, .08, 0, 0, 0, '#c9a04a'); m.userData.led = bloco(m, .05, .05, .04, 0, .02, .05, '#ff3b28'); m.lookAt(g.n[0], g.n[1], g.n[2]); } else { bloco(m, .13, .17, .13, 0, 0, 0, '#41542f'); bloco(m, .05, .07, .05, 0, .11, 0, '#c9cfd0'); } this.cena.add(m); this.objetos.set(g, m); } m.position.set(g.x, g.y, g.z); if (g.n) m.userData.led.visible = g.bipe > .06; else m.rotation.x += dt*9; }
    // detritos
    const D = this.det, o = this._o ||= new T.Object3D(); let mexeu = false;
    D.l.forEach((d, i) => { if (d.t <= 0) return; mexeu = true; d.t -= dt; if (d.t <= 0) { D.m.setMatrixAt(i, ZERO); return; } if (d.y > .04 || d.vy > 0) { d.vy -= 14*dt; d.x += d.vx*dt; d.y = Math.max(.03, d.y+d.vy*dt); d.z += d.vz*dt; d.rx += d.g*dt; d.ry += d.g*dt; } else d.vy = 0; const e = Math.min(1, d.t*3); o.position.set(d.x, d.y, d.z); o.rotation.set(d.rx, d.ry, 0); o.scale.set(d.s[0]*e, d.s[1]*e, d.s[2]*e); o.updateMatrix(); D.m.setMatrixAt(i, o.matrix); }); if (mexeu) D.m.instanceMatrix.needsUpdate = true;
    for (const r of this.rastros) if (r.t > 0) { r.t -= dt; r.q.material.opacity = Math.max(0, r.t/.07)*.8; if (r.t <= 0) r.q.visible = false; }
    for (const b of this.bolas) if (b.t > 0) { b.t -= dt; const k = 1-b.t/.35; b.q.scale.setScalar(b.r*(.35+.65*Math.sqrt(k))); b.q.material.opacity = (1-k)*.85; if (b.t <= 0) b.q.visible = false; }
    this.luz.intensity *= Math.exp(-dt*18); this.tremor *= Math.exp(-dt*5);

    let fov = this.fov, mostraMao = false;
    if (modo === 'menu') { const a = t*.12+.7; cam.position.set(Math.cos(a)*17, 15, Math.sin(a)*17); cam.lookAt(0, 0, 0); if (this.margem) cam.setViewOffset(innerWidth, innerHeight, -this.margem/2, 0, innerWidth, innerHeight); else cam.clearViewOffset(); }
    else {
      if (cam.view?.enabled) cam.clearViewOffset(); const tr = this.tremor*.06;
      if (foco.vivo) { const e = p.olhos(foco), a = p.arma(foco); cam.position.set(e.x, e.y-foco.degrau, e.z); cam.rotation.set(foco.pitch+foco.coice+rnd(-tr, tr), foco.yaw+rnd(-tr, tr), -foco.inclina*.2); fov = this.fov*(1-(1-a.zoom)*foco.mira)*(foco.correndo ? 1.06 : 1); mostraMao = !(foco.primaria === 'sniper' && foco.slot === 0 && foco.mira > .7); }
      else { const al = foco.algoz, y = foco.y+.6; cam.position.lerp(this._v ||= new T.Vector3(), 0); cam.position.set(foco.x, y+.5, foco.z); if (al && al !== foco) { const w = Math.atan2(foco.x-al.x, foco.z-al.z), q = cam.rotation; let d = w-q.y; d = Math.atan2(Math.sin(d), Math.cos(d)); q.set(q.x*(1-Math.min(1, dt*5)), q.y+d*Math.min(1, dt*5), 0); } }
    }
    if (Math.abs(this.cam.fov-fov) > .05) { this.cam.fov += (fov-this.cam.fov)*Math.min(1, dt*16); this.cam.updateProjectionMatrix(); }
    this.r.clear(); this.r.render(this.cena, cam);
    if (mostraMao) { this.primeiraPessoa(dt, foco, mouse); this.r.clearDepth(); this.r.render(this.cenaMao, this.camMao); }
  }
  primeiraPessoa(dt, j, mouse) {
    const id = this.p.armaId(j), g = this.mao;
    if (id !== this.maoId || this.maoDono !== j) { this.maoId = id; this.maoDono = j; g.clear(); this.armaMao = fazerArma(id); g.add(this.armaMao); const c = COR.time[j.time], a = bloco(g, .09, .09, .4, .03, -.13, .28, c); a.rotation.x = .25; bloco(g, .07, .07, .08, 0, -.09, .09, '#22282a'); if (id !== 'faca' && id !== 'pistola') { const b = bloco(g, .085, .085, .46, -.12, -.12, -.06, c); b.rotation.y = -.45; b.rotation.x = .2; bloco(g, .07, .06, .09, -.01, -.05, -.28, '#22282a'); } this.trocaT = 1; }
    const v = Math.hypot(j.vx, j.vz), m = j.mira; this.bob += v*dt*1.75; this.trocaT = Math.max(0, this.trocaT-dt*4.5); this.chute *= Math.exp(-dt*14);
    this.swayX += (mouse.x*.0006-this.swayX)*Math.min(1, dt*10); this.swayY += (mouse.y*.0006-this.swayY)*Math.min(1, dt*10); mouse.x *= .5; mouse.y *= .5;
    const b = Math.min(1, v/6)*(1-m*.85), a = this.p.arma(j), rec = j.recarga ? Math.sin(Math.min(1, (1-j.recarga/a.recarga))*Math.PI) : 0, cor = this.corre = (this.corre || 0)+((j.correndo ? 1 : 0)-(this.corre || 0))*Math.min(1, dt*10), golpe = id === 'faca' ? this.chute : 0;
    const miraY = { rifle:-.108, smg:-.085, shotgun:-.06, sniper:-.12, pistola:-.062 }[id] ?? -.12;
    g.scale.setScalar(.8); g.position.set(.17*(1-m)-this.swayX*3+Math.cos(this.bob)*.012*b-golpe*.12, -.165*(1-m)+miraY*.8*m+Math.abs(Math.sin(this.bob))*.014*b-.18*rec-.3*this.trocaT-cor*.04+this.swayY*2, -.46-.02*m+(golpe ? -golpe*.16 : this.chute*.06));
    g.rotation.set((golpe ? -.2*golpe : this.chute*.07)-rec*.6-this.trocaT*.6-cor*.25, this.swayX*4+cor*.65+golpe*.5, rec*.5+cor*.15);
    this.claraoT -= dt; this.clarao.visible = this.claraoT > 0; if (this.clarao.visible) { g.updateMatrixWorld(); this.clarao.position.set(0, .015, this.armaMao.userData.boca).applyMatrix4(this.armaMao.matrixWorld); this.clarao.rotation.z = Math.random()*6; this.clarao.scale.setScalar(rnd(.8, 1.3)*(1-m*.45)); }
  }
}
const ZERO = new T.Matrix4().makeScale(0, 0, 0);
