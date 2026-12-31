// Leva o jogo web para o Godot: números, mapas, texturas e modelos 3D. Rode com: node ferramentas/exportar.mjs
import { register } from 'node:module';
import { mkdirSync, writeFileSync, copyFileSync, readdirSync, existsSync } from 'node:fs';
import { deflateSync, crc32 } from 'node:zlib';
import { fileURLToPath } from 'node:url';
const raiz = new URL('../', import.meta.url), G = new URL('godot/', raiz);
register('data:text/javascript,'+encodeURIComponent(`export const resolve = (s, c, n) => s === 'three' ? { url:${JSON.stringify(new URL('vendor/three.module.min.js', raiz).href)}, shortCircuit:true } : n(s, c);`));
// desenhos feitos em canvas não são usados aqui (o Godot tem os seus), então o canvas é de mentira
const nada = new Proxy(function () {}, { get:(_, k) => k === Symbol.toPrimitive ? () => 0 : nada, apply:() => nada, set:() => true }); globalThis.document = { createElement:() => ({ getContext:() => nada, width:0, height:0 }) };
{ let s = 12345; Math.random = () => { s = (Math.imul(s, 1664525)+1013904223) >>> 0; return s/4294967296; }; } // sempre o mesmo resultado

const T = await import('three'), D = await import('../src/dados.js'), { MAPAS } = await import('../src/mapas.js'), { Mundo } = await import('../src/mundo.js'), X = await import('../src/texturas.js'), M = await import('../src/modelos.js'), { mat } = await import('../src/materiais.js'), { Visual } = await import('../src/visual.js');
const gravar = (nome, dado) => { const u = new URL(nome, G); mkdirSync(new URL('./', u), { recursive:true }); writeFileSync(u, dado); };

// ---------- números ----------
gravar('dados/jogo.json', JSON.stringify({ armas:D.ARMAS, primarias:D.PRIMARIAS, dificuldades:D.DIFICULDADES, regras:D.REGRAS, nomes:D.NOMES, mapas:MAPAS }, null, 1));

// ---------- texturas ----------
function png(px, w, h, canais) {
  const linhas = Buffer.alloc(h*(w*canais+1)); for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) for (let c = 0; c < canais; c++) linhas[y*(w*canais+1)+1+x*canais+c] = px[(y*w+x)*4+c];
  const bloco = (t, d) => { const b = Buffer.concat([Buffer.from(t), d]), r = Buffer.alloc(8+d.length+4); r.writeUInt32BE(d.length); b.copy(r, 4); r.writeUInt32BE(crc32(b), 8+d.length); return r; };
  const i = Buffer.alloc(13); i.writeUInt32BE(w); i.writeUInt32BE(h, 4); i[8] = 8; i[9] = canais === 4 ? 6 : 2;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), bloco('IHDR', i), bloco('IDAT', deflateSync(linhas, { level:9 })), bloco('IEND', Buffer.alloc(0))]);
}
for (const n of X.NOMES) { const t = X.tecido(n, 512, true); gravar(`texturas/${n}_cor.png`, png(t.map, 512, 512, 3)); gravar(`texturas/${n}_relevo.png`, png(t.normalMap, 512, 512, 3)); gravar(`texturas/${n}_aspereza.png`, png(t.roughnessMap, 512, 512, 3)); }
const SOL = { casa:[13, 24, 17], deposito:[17, 17, 15] };
for (const [m, ceu] of [['casa', 'dia'], ['deposito', 'tarde']]) { const v = new T.Vector3(...SOL[m]).normalize(), p = X.pixelsCeu(ceu, { x:v.x, y:v.y, z:v.z }, 2048), q = new Uint8Array(p.length); for (let y = 0; y < 1024; y++) q.set(p.subarray((1023-y)*8192, (1024-y)*8192), y*8192); gravar(`texturas/ceu_${m}.png`, png(q, 2048, 1024, 3)); }
{ // folhagem com transparência
  const n = 256, p = new Uint8Array(n*n*4); for (let i = 0; i < n*n; i++) p.set([80, 105, 45, 0], i*4);
  for (let k = 0; k < 170; k++) { const a = Math.random()*6.28, d = Math.sqrt(Math.random())*n*0.43, cx = n/2+Math.cos(a)*d, cy = n/2+Math.sin(a)*d, r = Math.random()*6.28, A = 9+Math.random()*6, B = 4+Math.random()*2, v = 0.55+Math.random()*0.45; for (let y = Math.max(0, cy-16|0); y < Math.min(n, cy+16); y++) for (let x = Math.max(0, cx-16|0); x < Math.min(n, cx+16); x++) { const u = (x-cx)*Math.cos(r)+(y-cy)*Math.sin(r), w = -(x-cx)*Math.sin(r)+(y-cy)*Math.cos(r); if ((u/A)**2+(w/B)**2 < 1) { const q = v*(Math.abs(w) < 0.6 ? 1.15 : 1); p.set([95*q, 125*q, 52*q, 255], (y*n+x)*4); } } }
  gravar('texturas/folhas.png', png(p, n, n, 4));
}

// ---------- modelos (.glb). O nome do material diz como o Godot deve pintar: textura|aspereza|metal|brilho ----------
function glb(nome, nos) {
  const bins = [], j = { asset:{ version:'2.0' }, scene:0, scenes:[{ nodes:[] }], nodes:[], meshes:[], materials:[], accessors:[], bufferViews:[], buffers:[] }, mats = new Map(); let pos = 0;
  const acesso = (a, n, tipo) => { const b = Buffer.from(a.buffer, a.byteOffset, a.byteLength); j.bufferViews.push({ buffer:0, byteOffset:pos, byteLength:b.length, target:34962 }); bins.push(b); pos += b.length; const q = { bufferView:j.bufferViews.length-1, componentType:5126, count:a.length/n, type:tipo }; if (n === 3) { q.min = [Infinity, Infinity, Infinity]; q.max = [-Infinity, -Infinity, -Infinity]; for (let i = 0; i < a.length; i++) { const v = a[i]; if (v < q.min[i%3]) q.min[i%3] = v; if (v > q.max[i%3]) q.max[i%3] = v; } } j.accessors.push(q); return j.accessors.length-1; };
  for (const [no, obj] of nos) {
    const prims = []; obj.updateMatrixWorld(true); obj.traverse(o => {
      if (!o.isMesh) return; const { tex, op } = o.material.userData, chave = [tex || '', op.rug ?? 0.75, op.metal ?? 0, op.emissive ? op.emissive+'*'+(op.emissiveIntensity ?? 1) : '', op.side === T.DoubleSide ? 'dupla' : '', op.claro ? 'claro' : ''].join('|');
      if (!mats.has(chave)) { mats.set(chave, j.materials.length); j.materials.push({ name:chave }); }
      const g = (o.geometry.index ? o.geometry.toNonIndexed() : o.geometry.clone()).applyMatrix4(o.matrixWorld), n = g.attributes.position.count, cor = g.attributes.color ? g.attributes.color.array : new Float32Array(n*3).map((_, i) => [o.material.color.r, o.material.color.g, o.material.color.b][i%3]);
      prims.push({ attributes:{ POSITION:acesso(new Float32Array(g.attributes.position.array), 3, 'VEC3'), NORMAL:acesso(new Float32Array(g.attributes.normal.array), 3, 'VEC3'), TEXCOORD_0:acesso(new Float32Array(g.attributes.uv.array), 2, 'VEC2'), COLOR_0:acesso(new Float32Array(cor), 3, 'VEC3') }, material:mats.get(chave) });
    });
    j.meshes.push({ name:no, primitives:prims }); j.nodes.push({ name:no, mesh:j.meshes.length-1 }); j.scenes[0].nodes.push(j.nodes.length-1);
  }
  j.buffers.push({ byteLength:pos }); let t = Buffer.from(JSON.stringify(j)); t = Buffer.concat([t, Buffer.alloc((4-t.length%4)%4, 32)]); const b = Buffer.concat(bins), c = Buffer.alloc(12), h1 = Buffer.alloc(8), h2 = Buffer.alloc(8);
  c.write('glTF'); c.writeUInt32LE(2, 4); c.writeUInt32LE(28+t.length+b.length, 8); h1.writeUInt32LE(t.length); h1.write('JSON', 4); h2.writeUInt32LE(b.length); h2.write('BIN\0', 4); gravar(`modelos/${nome}.glb`, Buffer.concat([c, h1, t, h2, b]));
}
const { pecasDaArma, espelhar } = await import('./armas.mjs'), pecas = {}, W = (a, b, d) => new T.Vector3(a, b, d);
for (const id of Object.keys(D.ARMAS)) { // cada arma: corpo, peças do Arsenal e braços em primeira pessoa na cor de cada time (como primeiraPessoa em visual.js)
  const q = pecasDaArma(id), a = q ? q.base : M.fazerArma(id), u = q || a.userData, nos = [['base', a]];
  if (q) { for (const n in q.pecas) if (q.pecas[n].children.length) nos.push([n, q.pecas[n]]); pecas[id] = { miras:q.miras, pontas:q.pontas, bocas:q.bocas, y:q.y }; } else pecas[id] = { boca:u.boca, mira:u.mira };
  for (const time of [0, 1]) {
    const c = M.COR.time[time], [x, y, z] = u.dir, br = new T.Group(); M.fazerMao(br, u.dir, false, .034); M.fazerManga(br, W(x+.018, y-.012, z+.045), W(x+.1, y-.17, z+.42), c);
    if (!u.esq && id === 'pistola') { M.fazerMao(br, [x-.006, y-.012, z-.012], true, .03); M.fazerManga(br, W(x-.03, y-.06, z+.03), W(x-.2, y-.2, z+.4), c); } nos.push([`maos${time}`, M.fundir(br)]);
    if (u.esq) { const [p, k, r] = u.esq, b = new T.Group(); M.fazerMao(b, u.esq, true, .046); M.fazerManga(b, W(p-.02, k-.05, r+.035), W(p-.2, k-.24, r+.34), c); nos.push([`esq${time}`, M.fundir(b)]); }
    if (u.alto) { const [p, k, r] = u.alto, b = new T.Group(); M.fazerMao(b, [-p, k, r], false, .03); M.fazerManga(b, W(-p+.018, k-.012, r+.045), W(-p+.2, k-.17, r+.36), c); nos.push([`alto${time}`, espelhar(M.fundir(b))]); } // mão fechada na empunhadura vertical
  }
  glb(`arma_${id}`, nos);
}
gravar('dados/pecas.json', JSON.stringify(pecas, null, 1));
glb('luneta', [['luneta', M.fazerLuneta().userData.corpo]]);
for (const time of [0, 1]) { // soldado em peças soltas, cada uma na própria origem: boneco.gd monta e mexe
  const novo = () => new M.Boneco(new T.Scene(), { id:time, time }, null, null), b = novo(), so = (...l) => { const g = new T.Group(); g.add(...l); return g; }, nos = [];
  b.pernas.forEach(({ coxa, canela, pe }, i) => { const c = coxa.children[0], k = canela.children[0]; nos.push([`pe${i}`, so(...pe.children)], [`coxa${i}`, so(c)], [`canela${i}`, so(k)]); });
  nos.push(['tronco', so(b.tronco.children[0])], ['cabeca', so(...b.cabeca.children)]);
  for (const id of Object.keys(D.ARMAS)) { const q = novo(); q.empunhar(id); if (D.PRIMARIAS.includes(id)) nos.push([`vazios_${id}`, so(...q.partes.children.map(c => c.clone()))]); nos.push([`bracos_${id}`, M.fundir(so(q.partes, q.mao), true)]); } // vazios: só os braços, para a arma montada em peças
  glb(`soldado${time}`, nos);
}
for (const [id, m] of Object.entries(MAPAS)) {
  const c = new T.Scene(), dia = m.tema.chao === 'grama', v = { fixos:new T.Group(), teto:new T.Group(), dia, leve:false }, w = new Mundo(m); for (const g of w.grupos) Visual.prototype.peca.call(v, g, m.tema); Visual.prototype.muro.call(v, m, dia); Visual.prototype.entorno.call(v, c, dia);
  glb(`mapa_${id}`, [['fixos', M.fundir(v.fixos)], ['teto', M.fundir(v.teto)], ['entorno', c.children[0]]]);
}
for (const p of [500, 700, 800]) { mkdirSync(new URL('fontes/', G), { recursive:true }); copyFileSync(new URL(`vendor/barlow-condensed-latin-${p}-normal.woff2`, raiz), new URL(`fontes/barlow-${p}.woff2`, G)); }
// ---------- desenhos dos efeitos ----------
function pintar(nome, n, fn) { const p = new Uint8Array(n*n*4); for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) { const c = fn((x+0.5)/n*2-1, (y+0.5)/n*2-1); for (let k = 0; k < 4; k++) p[(y*n+x)*4+k] = Math.max(0, Math.min(255, c[k]*255)); } gravar('texturas/'+nome+'.png', png(p, n, n, 4)); }
const suave = (a, b, x) => { const t = Math.max(0, Math.min(1, (x-a)/(b-a))); return t*t*(3-2*t); };
{ const b = Array.from({ length:46 }, () => { const a = Math.random()*6.28, d = Math.random()*0.52; return [Math.cos(a)*d, Math.sin(a)*d, 0.18+Math.random()*0.26]; }); pintar('fumaca', 128, (x, y) => { let v = 1; for (const [p, q, r] of b) v *= 1-0.17*Math.max(0, 1-Math.hypot(x-p, y-q)/r); return [1, 1, 1, 1-v]; }); }
{ const b = Array.from({ length:11 }, () => [Math.random()*6.28, 0.5+Math.random()*0.46]); pintar('clarao', 128, (x, y) => { let v = 0; const d = Math.hypot(x, y); for (const [a, l] of b) { const u = x*Math.cos(a)+y*Math.sin(a), w = Math.abs(-x*Math.sin(a)+y*Math.cos(a)); if (u > 0 && u < l && w < 0.1*(1-u/l)) v = Math.max(v, 0.9*(1-u/l)); } const n = Math.max(0, 1-d/0.6), t = Math.max(v, n); return [1, 0.55+0.45*t, 0.2+0.8*suave(0.5, 1, n), Math.min(1, v+n*1.1)]; }); }
{ const r = Array.from({ length:14 }, () => 0.4+Math.random()*0.44); pintar('furo', 64, (x, y) => { const d = Math.hypot(x, y), a = (Math.atan2(y, x)/6.28318+1)%1*14, i = Math.floor(a), R = r[i%14]+(r[(i+1)%14]-r[i%14])*(a-i), e = 1-suave(0.24, 0.4, d), f = d < R ? 0.55 : 0, al = e+f*(1-e); return al ? [(0.05*e+0.88*f*(1-e))/al, (0.045*e+0.84*f*(1-e))/al, (0.04*e+0.78*f*(1-e))/al, al] : [0.8, 0.75, 0.7, 0]; }); }
pintar('reticulo', 1024, (x, y) => { // mesma mira em cruz da sniper do jogo web
  const d = Math.hypot(x, y); if (d > 0.985) return [0, 0, 0, 0]; if (d < 0.0088) return [1, 0.18, 0.12, 1]; const u = Math.max(Math.abs(x), Math.abs(y))*512, w = Math.min(Math.abs(x), Math.abs(y))*512, em = e => (u > 16 && u < 272 && w < 1.5+e) || (u > 266 && w < 5+e) || [66, 118, 170, 222].some(k => u > k-e && u < k+3+e && w < 9+e);
  if (em(0)) return [0.03, 0.035, 0.04, 1]; if (em(1.2)) return [1, 1, 1, 0.35]; return [0, 0, 0, d > 0.72 ? 0.6*(d-0.72)/0.28 : 0];
});

// ---------- sons: toca cada um num sintetizador de mentira e grava em .wav ----------
{
  const HZ = 44100, fontes = [], P = v => { const e = []; return { set value(x) { v = x; e.length = 0; }, setValueAtTime(x, t) { e.push([t, x, 0]); }, exponentialRampToValueAtTime(x, t) { e.push([t, x, 1]); }, em(t) { let a = null; for (const q of e) { if (q[0] > t) return q[2] && a ? a[1]*(q[1]/a[1])**((t-a[0])/(q[0]-a[0])) : a ? a[1] : v; a = q; } return a ? a[1] : v; } }; };
  const no = o => ({ ...o, connect(d) { this.para = d; return d; } }), fonte = o => no({ ...o, start(t, off = 0) { this.ini = t; this.off = off; fontes.push(this); }, stop(t) { this.fim = t; } });
  globalThis.AudioContext = class { sampleRate = HZ; currentTime = 0; state = 'running'; destination = no({}); resume() {} createGain() { return no({ k:'g', gain:P(1) }); } createStereoPanner() { return no({ k:'fim', pan:P(0) }); } createDynamicsCompressor() { return no({}); } createBiquadFilter() { return no({ k:'f', type:'lowpass', Q:P(1), frequency:P(350) }); } createOscillator() { return fonte({ k:'o', type:'sine', frequency:P(440) }); } createBufferSource() { return fonte({ k:'b' }); } createBuffer(_, n) { const d = new Float32Array(n); return { getChannelData:() => d }; } };
  const som = await import('../src/som.js'); som.ligar(); const picos = {};
  for (const nome of ['rifle', 'smg', 'shotgun', 'sniper', 'pistola', 'faca', 'explosao', 'quebra', 'passo', 'pouso', 'bipe', 'quica', 'colocou', 'recarga', 'recarregou', 'troca', 'acerto', 'cabeca', 'matou', 'ferido', 'conta', 'valendo', 'venceu', 'perdeu']) {
    fontes.length = 0; som.tocar(nome); const n = Math.ceil(Math.max(...fontes.map(f => f.fim))*HZ)+200, out = new Float32Array(n);
    for (const f of fontes) {
      const dado = f.buffer?.getChannelData(0), cad = []; for (let q = f.para; q && q.k !== 'fim'; q = q.para) cad.push(q.k === 'f' ? { q, x1:0, x2:0, y1:0, y2:0 } : { q }); let fase = 0;
      for (let i = Math.floor(f.ini*HZ), c = 0; i < f.fim*HZ && i < n; i++, c++) {
        const t = i/HZ; let v; if (dado) v = dado[(c+Math.floor(f.off*HZ))%dado.length]; else { fase = (fase+f.frequency.em(t)/HZ)%1; v = f.type === 'sine' ? Math.sin(fase*Math.PI*2) : f.type === 'square' ? (fase < 0.5 ? 1 : -1) : 1-4*Math.abs(((fase+0.25)%1)-0.5); }
        for (const e of cad) { if (e.q.k === 'g') { v *= e.q.gain.em(t); continue; } if (c%16 === 0) { const w = 2*Math.PI*Math.min(e.q.frequency.em(t), HZ*0.45)/HZ, Q = e.q.Q.em(t), lp = e.q.type === 'lowpass', al = Math.sin(w)/(2*(lp ? 10**(Q/20) : Q)), co = Math.cos(w), a0 = 1+al; e.b = lp ? [(1-co)/2/a0, (1-co)/a0, (1-co)/2/a0] : [al/a0, 0, -al/a0]; e.a = [-2*co/a0, (1-al)/a0]; } const y = e.b[0]*v+e.b[1]*e.x1+e.b[2]*e.x2-e.a[0]*e.y1-e.a[1]*e.y2; e.x2 = e.x1; e.x1 = v; e.y2 = e.y1; e.y1 = y; v = y; }
        out[i] += v;
      }
    }
    const pico = out.reduce((m, v) => Math.max(m, Math.abs(v)), 1e-6), b = Buffer.alloc(44+n*2); picos[nome] = +pico.toFixed(3); b.write('RIFF'); b.writeUInt32LE(36+n*2, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22); b.writeUInt32LE(HZ, 24); b.writeUInt32LE(HZ*2, 28); b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(n*2, 40); for (let i = 0; i < n; i++) b.writeInt16LE(Math.round(out[i]/pico*31000), 44+i*2); gravar('sons/'+nome+'.wav', b);
  }
  gravar('dados/sons.json', JSON.stringify(picos));
}

// ---------- como o Godot deve guardar as texturas (só na primeira vez; depois ele mesmo cuida do arquivo) ----------
for (const f of readdirSync(new URL('texturas/', G))) if (f.endsWith('.png') && !existsSync(new URL('texturas/'+f+'.import', G))) { const liso = /^(ceu|reticulo|fumaca|clarao)/.test(f); gravar('texturas/'+f+'.import', '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://texturas/'+f+'"\n\n[params]\n\ncompress/mode='+(liso ? 0 : 2)+'\ncompress/normal_map='+(f.includes('_relevo') ? 1 : 2)+'\nmipmaps/generate=true\ndetect_3d/compress_to=0\n'); }
console.log('exportado para', fileURLToPath(G));
