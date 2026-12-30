import { Partida } from '../src/partida.js';
let mal = 0; const ok = (n, c) => { console.log(c ? 'ok    ' : 'FALHOU', n); if (!c) mal++; };
const p = new Partida({}), [e, b] = p.jogadores, roda = n => { for (let i = 0; i < n; i++) p.atualizar(1/60); };
b.piloto = false; b.primaria = 'rifle'; p.encher(b); p.relogio = 0; roda(1); const o = e.ordem; const zera = () => { Object.assign(e, { x:-5, z:12, y:0, vx:0, vz:0, yaw:0, pitch:0 }); Object.assign(b, { x:-5, z:16, y:0, yaw:0, vida:100, vivo:true }); };
zera(); o.deitar = true; roda(60); ok('fica com 0,52 m', Math.abs(e.alt-0.52) < 0.02);
o.wz = -1; const z = e.z; roda(60); ok('rasteja devagar', z-e.z > 0.8 && z-e.z < 2); o.wz = 0; roda(20); zera(); roda(30);
const atira = (y, pitch) => { b.vida = 100; const v = b.alt; b.pitch = pitch; b.yaw = 0; b.x = -5; b.coice = 0; b.vx = b.vz = 0; const antes = e.vida = 100; const esp = p.espalhamento; p.espalhamento = () => 0; p.disparar(b, p.arma(b)); p.espalhamento = esp; return antes-e.vida; };
ok('tiro na altura do peito passa por cima', atira(0, 0) === 0); ok('tiro nas pernas esticadas acerta', atira(0, -Math.atan2(1.4, 3)) > 0);
Object.assign(e, { x:-4, z:6.5+0.46-0.5-1, y:0 }); Object.assign(e, { x:-5, z:7.6, yaw:Math.PI }); roda(10); ok('corpo encolhe junto à parede', e.atras < 0.6);
o.deitar = false; zera(); roda(60); ok('levanta', e.alt > 1.75); o.deitar = true; p.eu.vivo = true; roda(60);
// buraco baixo: tira só os painéis de baixo de uma parede de gesso
Object.assign(e, { x:-4.3, z:1.2, y:0, yaw:0 }); for (const q of p.mundo.paineis) if (q.tipo === 'gesso' && q.l === 0 && q.z0 < 0 && q.z1 > 0 && q.x1 > -5.2 && q.x0 < -3.4) q.vivo = false;
o.wz = -1; roda(150); ok('rasteja por um buraco de meio metro', e.z < -0.5);
const c = { carga:0 }; o.wz = 0; o.deitar = false; roda(60); Object.assign(e, { x:-3.4, z:2, y:0, yaw:0, pitch:0 }); roda(60); e.cargas = 2; o.carga = true; roda(1); let n = 0; while (p.cargas.length && n < 600) { roda(1); n++; } ok(`carga demora 3,5 s (${(n/60).toFixed(1)})`, n > 205 && n < 215);
process.exit(mal ? 1 : 0);
