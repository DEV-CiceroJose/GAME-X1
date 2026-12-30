// O que viaja entre navegador e servidor. Usado pelos dois lados.
const BITS = ['pular', 'correr', 'agachar', 'deitar', 'atirar', 'mirar', 'recarregar', 'granada', 'carga'];
const ar = (v, k) => Math.round(v*k)/k, num = (v, a, b) => typeof v === 'number' && Number.isFinite(v) ? Math.max(a, Math.min(b, v)) : 0;
export const empacotar = (s, o, yaw, pitch, tv) => [s, BITS.reduce((n, b, i) => n | (o[b] ? 1 << i : 0), 0), ar(o.wx, 1e3), ar(o.wz, 1e3), ar(yaw, 1e5), ar(pitch, 1e5), o.slot, o.inclinar, Math.round(tv)];
export function abrir(a) { // nunca confia no que chegou
  if (!Array.isArray(a) || a.length !== 9 || !Number.isInteger(a[0]) || a[0] < 1 || a[0] > 1e9) return null;
  const c = { s:a[0], wx:num(a[2], -1, 1), wz:num(a[3], -1, 1), yaw:num(a[4], -1e5, 1e5), pitch:num(a[5], -1.5, 1.5), slot:[0, 1, 2].includes(a[6]) ? a[6] : 0, inclinar:Math.sign(num(a[7], -1, 1)), tv:num(a[8], 0, 1e12) };
  const b = num(a[1], 0, 1023) | 0; BITS.forEach((n, i) => { c[n] = !!(b & 1 << i); }); return c;
}
// estado completo do próprio jogador, para o cliente corrigir a previsão
const MEU = ['x', 'y', 'z', 'vx', 'vy', 'vz', 'chao', 'alt', 'inclina', 'atras', 'mira', 'coice', 'abre', 'slot', 'espera', 'recarga', 'soltou', 'passo', 'granadas', 'cargas', 'correndo', 'primaria', 'vida', 'vivo'];
export const meuEstado = j => ({ ...Object.fromEntries(MEU.map(k => [k, j[k]])), pentes:j.pentes, rec:!!j.ordem.recarregar, ack:j.ack });
export function porMeuEstado(j, e) { for (const k of MEU) j[k] = e[k]; j.pentes = [...e.pentes]; j.ordem.recarregar = e.rec; }
// o que os outros precisam ver
export const estadoVisto = j => [ar(j.x, 1e3), ar(j.y, 1e3), ar(j.z, 1e3), ar(j.yaw, 1e3), ar(j.pitch, 1e3), ar(j.alt, 1e2), ar(j.inclina, 1e2), ar(j.atras, 1e2), ar(j.mira, 1e2), ar(j.coice, 1e3), ar(j.vx, 10), ar(j.vz, 10), (j.vivo ? 1 : 0) | (j.chao ? 2 : 0) | (j.correndo ? 4 : 0) | (j.recarga ? 8 : 0), j.vida, j.slot, j.primaria, j.pentes[j.slot]];

const p3 = o => [ar(o.x, 1e3), ar(o.y, 1e3), ar(o.z, 1e3)];
export function eventoParaRede(t, d) {
  const e = { t }; for (const k of ['j', 'e', 'autor']) if (d[k]) e[k] = d[k].id;
  for (const k of ['time', 'motivo', 'dano', 'cabeca', 'matou', 'arma', 'raio']) if (d[k] !== undefined) e[k] = d[k];
  if (t === 'tiro') e.r = d.rastros.map(r => [...p3(r), r.n, r.tipo, r.alvo ? 1 : 0, r.furos.map(f => [...p3(f), f.n, f.painel.id])]);
  if (t === 'quebrou') { e.ids = d.caidos.map(p => p.id); e.x = ar(d.x, 100); e.z = ar(d.z, 100); }
  if (t === 'explosao') [e.x, e.y, e.z] = p3(d); if (d.c || d.g) e.pos = p3(d.c || d.g); return e;
}
export function eventoDaRede(e, p) {
  const d = { ...e }; for (const k of ['j', 'e', 'autor']) if (k in e) d[k] = p.jogadores[e[k]];
  if (e.r) d.rastros = e.r.map(([x, y, z, n, tipo, alvo, f]) => ({ x, y, z, n, tipo, alvo:!!alvo, furos:f.map(([x, y, z, n, id]) => ({ x, y, z, n, painel:p.mundo.paineis[id] })) }));
  if (e.ids) d.caidos = e.ids.map(i => p.mundo.paineis[i]).filter(Boolean); if (e.pos) d.c = d.g = { x:e.pos[0], y:e.pos[1], z:e.pos[2] }; return d;
}
