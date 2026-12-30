// Calcula os pixels das texturas e do céu. Roda em segundo plano (worker) para o menu abrir sem travar.
const TAU = Math.PI*2, lim = (v, a = 0, b = 1) => Math.max(a, Math.min(b, v)), suave = (a, b, v) => { const t = lim((v-a)/(b-a)); return t*t*(3-2*t); }, mix = (a, b, k) => a+(b-a)*k;

// ---------- ruído que se repete sem emenda ----------
const S = new Float32Array(65536); { let s = 7; for (let i = 0; i < S.length; i++) { s = (Math.imul(s, 1664525)+1013904223) >>> 0; S[i] = s/4294967296; } }
const acaso = (x, y) => S[((y & 255) << 8) | (x & 255)];
function ruido(x, y, p = 256, s = 0) {
  const xi = Math.floor(x), yi = Math.floor(y); let a = x-xi, b = y-yi; a = a*a*(3-2*a); b = b*b*(3-2*b); let x0 = xi%p, y0 = yi%p; if (x0 < 0) x0 += p; if (y0 < 0) y0 += p; let x1 = x0+1, y1 = y0+1; if (x1 >= p) x1 = 0; if (y1 >= p) y1 = 0;
  x0 = (x0+s) & 255; x1 = (x1+s) & 255; y0 = ((y0+s*3) & 255) << 8; y1 = ((y1+s*3) & 255) << 8; const c = S[y0|x0], d = S[y1|x0]; return (c+(S[y0|x1]-c)*a)*(1-b)+(d+(S[y1|x1]-d)*a)*b;
}
function camadas(u, v, f, n, s = 0) { let t = 0, q = 0, a = 1; for (let i = 0; i < n; i++) { t += ruido(u*f, v*f, f, s+i*17)*a; q += a; a *= 0.5; f *= 2; } return t/q; }

// ---------- receitas: (u, v) -> [r, g, b, altura, aspereza], de 0 a 1. Uma repetição = 2 metros ----------
const RECEITAS = {
  tijolo(u, v) {
    const l = Math.floor(v*24), cx = u*8+(l%2)*0.5, c = Math.floor(cx)%8, fx = cx-Math.floor(cx), fy = v*24-l, q = camadas(u, v, 32, 3), borda = Math.min(Math.min(fx, 1-fx)*3, Math.min(fy, 1-fy))+(q-0.5)*0.1, k = suave(0.05, 0.13, borda), t = acaso(c+l*9, 40), s = acaso(c+l*9, 90), sujo = 0.8+0.4*camadas(u, v, 3, 3, 5), g = 0.8+0.4*q;
    const T3 = [mix(0.40, 0.60, t), mix(0.17, 0.27, t)+s*0.03, mix(0.12, 0.18, s)], M = [0.55, 0.52, 0.47];
    return [...[0, 1, 2].map(i => mix(M[i]*0.85, T3[i], k)*g*sujo), k*(0.65+s*0.2)+q*0.25, mix(0.95, 0.82, k)];
  },
  reboco(u, v) { const q = camadas(u, v, 40, 3), m = camadas(u, v, 3, 4, 9), c = 0.86+m*0.16+(q-0.5)*0.06; return [c, c*0.99, c*0.97, q*0.5+m*0.4, 0.88]; },
  concreto(u, v) { const q = camadas(u, v, 48, 3), m = camadas(u, v, 4, 4, 3), furo = suave(0.86, 0.93, ruido(u*90, v*90, 90, 8)), c = (0.66+m*0.34+(q-0.5)*0.14)*(1-furo*0.22); return [c, c*0.99, c*0.96, q*0.4+m*0.3-furo*0.4+0.3, 0.92]; },
  assoalho(u, v) {
    const l = Math.floor(v*14), fy = v*14-l, desl = acaso(l, 11), xx = u+desl, c = Math.floor(xx*1.0), fx = xx-c, t = acaso(l, c%1+20), veio = camadas(u, v*1, 4, 2, l%7)*0.5+ruido(u*6+l*3, v*170, 510, 4)*0.5, onda = Math.sin((v*170+ruido(u*5, v*9, 45, 6)*9)*1.1)*0.5+0.5, vao = suave(0, 0.05, Math.min(fy, 1-fy))*suave(0, 0.004, Math.min(fx, 1-fx)), c0 = mix(0.62, 1, t)*(0.72+0.28*veio+0.1*onda)*mix(0.25, 1, vao);
    return [c0, c0*0.96, c0*0.9, vao*0.7+veio*0.18, 0.5+veio*0.25];
  },
  madeira(u, v) {
    const l = Math.floor(v*10), fy = v*10-l, t = acaso(l, 33), veio = ruido(u*5+l*7, v*150, 450, 4)*0.6+camadas(u, v, 6, 3, 2)*0.4, onda = Math.sin((v*120+ruido(u*4, v*10, 40, 6)*11))*0.5+0.5, vao = suave(0.01, 0.06, Math.min(fy, 1-fy)), c = mix(0.68, 1, t)*(0.66+0.34*veio+0.1*onda)*mix(0.3, 1, vao);
    return [c, c*0.97, c*0.92, vao*0.6+veio*0.3, 0.75+veio*0.15];
  },
  tabua(u, v) { const veio = ruido(u*4, v*120, 480, 4)*0.55+camadas(u, v, 8, 3, 2)*0.45, onda = Math.sin(v*90+ruido(u*4, v*8, 32, 6)*13)*0.5+0.5, no = suave(0.86, 0.93, ruido(u*7, v*9, 63, 12)), c = (0.6+0.4*veio+0.12*onda)*(1-no*0.5); return [c, c*0.97, c*0.92, veio*0.5+onda*0.2, 0.85]; },
  chapa(u, v) { // telha trapezoidal pintada, com ferrugem
    const x = (u*10)%1, onda = suave(0.1, 0.25, x)*(1-suave(0.55, 0.7, x)), m = camadas(u, v, 5, 4, 7), escorre = camadas(u*1, v*0.25, 24, 3, 3), f = suave(0.6, 0.86, m*0.6+escorre*0.45)*0.8, q = camadas(u, v, 50, 2), c = 0.82+0.2*m+(q-0.5)*0.06;
    return [mix(c, 0.5*q+0.5, f), mix(c, 0.36*q+0.3, f), mix(c, 0.24*q+0.2, f), onda*0.95-f*0.03*q, mix(0.48, 0.95, f)];
  },
  grama(u, v) { const q = ruido(u*90, v*90, 90, 3), w = ruido(u*160, v*60, 480, 8), m = camadas(u, v, 5, 4, 6), terra = suave(0.64, 0.8, m)*0.8, c = 0.45+0.5*q*w+0.35*w; return [mix(0.25*c+0.02, 0.30*c+0.03, terra), mix(0.32*c+0.02, 0.28*c+0.03, terra), mix(0.13*c+0.01, 0.17*c+0.02, terra), q*0.6+w*0.4, 0.96]; },
  asfalto(u, v) { const q = ruido(u*170, v*170, 170, 2), w = ruido(u*85, v*85, 85, 5), m = camadas(u, v, 4, 4, 2), r = Math.abs(camadas(u, v, 5, 4, 12)-0.5), rach = (1-suave(0.002, 0.009, r))*suave(0.5, 0.62, m), c = (0.2+0.13*q+0.1*w+0.12*m)*(1-rach*0.4); return [c, c, c*1.02, q*0.6+w*0.3-rach*0.8+0.2, 0.93-0.15*m]; },
  tecido(u, v) { const a = Math.sin(u*TAU*110)*0.5+0.5, b = Math.sin(v*TAU*110)*0.5+0.5, m = camadas(u, v, 8, 3, 4), c = 0.78+0.14*(a*b)+0.14*(m-0.5); return [c, c, c, a*b*0.35+m*0.6, 0.95]; },
  casca(u, v) { const r = camadas(u, v*0.33, 18, 4, 3), f = Math.abs(r-0.5)*2, c = 0.3+0.75*f; return [0.42*c, 0.33*c, 0.24*c, f, 0.97]; },
  telha(u, v) { const l = Math.floor(v*7), x = (u*9+(l%2)*0.5), c = Math.floor(x), fx = x-c, fy = v*7-l, t = acaso(c%9+l*11, 60), o = Math.sin(fx*Math.PI), q = camadas(u, v, 30, 3), k = (0.55+0.45*o)*(0.65+0.35*(1-fy))*(0.75+0.5*q); return [mix(0.5, 0.66, t)*k, mix(0.24, 0.32, t)*k, 0.17*k, o*0.6+(1-fy)*0.4, 0.88]; },
  fachada(u, v) { // uma janela por repetição
    const x = Math.abs(u-0.5), y = v-0.52, j = x < 0.2 && Math.abs(y) < 0.24, m = x < 0.24 && Math.abs(y) < 0.28, q = camadas(u, v, 40, 3), s = camadas(u, v, 3, 4, 4);
    if (j) { const cx = x < 0.012 || Math.abs(y-0.06) < 0.01, r = 0.16+0.22*suave(-0.2, 0.25, y+u*0.2); return cx ? [0.7, 0.7, 0.68, 0.8, 0.6] : [r*0.75, r*0.9, r, 0.35, 0.08]; }
    const c = (m ? 0.92 : 0.74+0.22*s)+(q-0.5)*0.1; return [c, c, c*0.98, (m ? 0.95 : 0.7)+q*0.06, 0.9];
  },
};
const RELEVO = { tijolo:5, reboco:1.3, concreto:2.2, assoalho:2.5, madeira:3, tabua:3, chapa:13, grama:4, asfalto:3, tecido:1.6, casca:9, telha:9, fachada:4 };
export const NOMES = Object.keys(RECEITAS);
export function tecido(nome, n, comAspereza) {
  const f = RECEITAS[nome], cor = new Uint8Array(n*n*4), rel = new Uint8Array(n*n*4), asp = comAspereza ? new Uint8Array(n*n*4) : null, alt = new Float32Array(n*n);
  for (let y = 0, i = 0; y < n; y++) for (let x = 0; x < n; x++, i++) { const p = f((x+0.5)/n, (y+0.5)/n), k = i*4; for (let c = 0; c < 3; c++) cor[k+c] = lim(p[c])*255; cor[k+3] = 255; alt[i] = p[3]; if (asp) { asp[k+1] = lim(p[4])*255; asp[k+3] = 255; } }
  const forca = RELEVO[nome]*n/512; for (let y = 0, i = 0; y < n; y++) for (let x = 0; x < n; x++, i++) { const dx = (alt[y*n+(x+1)%n]-alt[y*n+(x+n-1)%n])*forca, dy = (alt[((y+1)%n)*n+x]-alt[((y+n-1)%n)*n+x])*forca, q = 1/Math.hypot(dx, dy, 1), k = i*4; rel[k] = (-dx*q*0.5+0.5)*255; rel[k+1] = (-dy*q*0.5+0.5)*255; rel[k+2] = (q*0.5+0.5)*255; rel[k+3] = 255; }
  return { map:cor, normalMap:rel, roughnessMap:asp };
}
export function pixelsCeu(nome, sol, w) { // sol: direção { x, y, z } já com tamanho 1
  const tarde = nome === 'tarde', h = w/2, d = new Uint8Array(w*h*4), topo = tarde ? [0.30, 0.43, 0.62] : [0.20, 0.42, 0.72], base = tarde ? [0.93, 0.78, 0.62] : [0.74, 0.84, 0.91], chao = tarde ? [0.42, 0.38, 0.34] : [0.42, 0.41, 0.37], s = sol;
  for (let y = 0, i = 0; y < h; y++) { const el = ((y+0.5)/h-0.5)*Math.PI, dy = Math.sin(el), c = Math.cos(el); for (let x = 0; x < w; x++, i += 4) {
    const az = ((x+0.5)/w-0.5)*TAU, dx = Math.cos(az)*c, dz = Math.sin(az)*c, luz = Math.max(0, dx*s.x+dy*s.y+dz*s.z), k = Math.pow(lim(1-Math.max(0, dy)), 3.2); let r, g, b;
    if (dy <= 0) { const q = suave(0.15, 0.6, -dy); r = mix(base[0], chao[0], q); g = mix(base[1], chao[1], q); b = mix(base[2], chao[2], q); } else {
      r = mix(topo[0], base[0], k); g = mix(topo[1], base[1], k); b = mix(topo[2], base[2], k);
      const q = 1.7/(dy+0.16), nx = dx*q+40, ny = dz*q+40; let n = 0, a = 0.5, f = 1; for (let o = 0; o < 5; o++) { n += ruido(nx*f, ny*f, 256, o*13)*a; a *= 0.5; f *= 2.03; }
      const nuvem = suave(0.47, 0.68, n)*suave(0.0, 0.16, dy)*0.9, claro = 1-suave(0.55, 0.85, n)*0.24, B = tarde ? [1, 0.87, 0.76] : [1, 1, 1]; r = mix(r, B[0]*claro, nuvem); g = mix(g, B[1]*claro, nuvem); b = mix(b, B[2]*(claro+0.02), nuvem);
      const halo = Math.pow(luz, 18)*0.22+Math.pow(luz, 220)*0.5+(luz > 0.9994 ? 1 : 0); r += halo; g += halo*0.92; b += halo*(tarde ? 0.6 : 0.8);
    }
    d[i] = lim(r)*255; d[i+1] = lim(g)*255; d[i+2] = lim(b)*255; d[i+3] = 255;
  } }
  return d;
}
if (typeof WorkerGlobalScope !== 'undefined' && self instanceof WorkerGlobalScope) self.onmessage = ({ data:p }) => { const r = p.sol ? { map:pixelsCeu(p.nome, p.sol, p.n) } : tecido(p.nome, p.n, p.asp); self.postMessage({ id:p.id, r }, Object.values(r).filter(Boolean).map(v => v.buffer)); };
