// Sobe um servidor de verdade e conecta jogadores falsos com atraso de internet.
process.env.PORT = '0'; const { servidor, parar } = await import('../servidor.js');
import { Replica, Conexao } from '../src/rede.js';
let mal = 0; const ok = (n, c) => { console.log(c ? 'ok    ' : 'FALHOU', n); if (!c) mal++; }, espera = ms => new Promise(r => setTimeout(r, ms)), ate = async (f, ms = 8000) => { const t = performance.now(); while (!f() && performance.now()-t < ms) await espera(10); return f(); };
if (!servidor.listening) await new Promise(r => servidor.once('listening', r)); const url = `ws://127.0.0.1:${servidor.address().port}/jogo`;
class Falso {
  constructor(nome, atraso = 0) { this.nome = nome; this.ev = []; this.erros = []; this.atraso = atraso; this.caiu = false; this.fila = Promise.resolve(); }
  atrasar(f) { const q = performance.now()+this.atraso+Math.random()*this.atraso*0.3; this.prox = Math.max(this.prox || 0, q); setTimeout(f, Math.max(0, this.prox-performance.now())); } // jitter, mas em ordem
  async abrir() { this.c = new Conexao(url, m => this.atrasar(() => this.ouvir(m)), () => { this.caiu = true; }); await this.c.aberta; this.env = m => { const s = JSON.stringify(m); const q = performance.now()+this.atraso; this.pe = Math.max(this.pe || 0, q); setTimeout(() => this.c.enviar(JSON.parse(s)), Math.max(0, this.pe-performance.now())); }; return this; }
  ouvir(m) {
    if (m.t === 'sala') this.sala = m; if (m.t === 'erro') this.erros.push(m.msg); if (m.t === 'token') this.token = m;
    if (m.t === 'inicio') { this.p = new Replica(m, this.env, (t, d) => this.ev.push([t, d])); this.antes = performance.now(); clearInterval(this.tm); this.tm = setInterval(() => { const n = performance.now(); this.controlar?.(this.p); this.p.atualizar((n-this.antes)/1000); this.antes = n; }, 7); }
    if (m.t === 'q') this.p?.receber(m);
  }
  fim() { clearInterval(this.tm); this.c.fechar(); }
}
const visto = (f, t, q = () => true) => f.ev.filter(([a, d]) => a === t && q(d)).length;

// sala por código, times e recusas
const a = await new Falso('<b>Ana</b>', 40).abrir(), b = await new Falso('Beto', 60).abrir(), x = await new Falso('Xis').abrir();
a.env({ t:'entrar', modo:'criar', nome:a.nome, porTime:1, mapa:'casa' }); await ate(() => a.sala); ok('sala com código de 4 letras', /^[A-Z]{4}$/.test(a.sala.codigo)); ok('nome sem HTML', a.sala.jogadores[0].nome === 'bAnab');
x.env({ t:'entrar', modo:'codigo', codigo:'....', nome:'x' }); await ate(() => x.erros.length); ok('código errado é recusado', x.erros.length === 1);
b.env({ t:'entrar', modo:'codigo', codigo:a.sala.codigo.toLowerCase(), nome:'Beto' }); await ate(() => a.sala.jogadores.length === 2); ok('segundo entra no outro time', a.sala.jogadores[1].time === 1);
x.env({ t:'entrar', modo:'codigo', codigo:a.sala.codigo, nome:'x' }); await ate(() => x.erros.length > 1); ok('sala cheia é recusada', x.erros.length === 2);
b.env({ t:'comecar' }); await espera(200); ok('só o dono começa', !b.p); a.env({ t:'comecar' }); await ate(() => a.p?.pronto && b.p?.pronto); ok('os dois entram na partida', a.p.eu.id === 0 && b.p.eu.id === 1);
a.p.escolher(a.p.eu, 'sniper'); await ate(() => a.p.fase === 'jogo' && b.p.fase === 'jogo'); ok('arma escolhida chega aos outros', b.p.jogadores[0].primaria === 'sniper');
// movimento previsto x servidor
let i0 = 0; const anda = d => p => { const o = p.comando; o.wx = Math.sin(performance.now()/300+d); o.wz = Math.cos(performance.now()/410+d); o.pular = Math.random() < 0.02; o.correr = true; }; a.p.maiorErro = b.p.maiorErro = 0; const zero = { ...a.p.eu };
a.controlar = anda(0); b.controlar = anda(2); await espera(4000); ok('anda de verdade', Math.hypot(a.p.eu.vx, a.p.eu.vz) > 1); ok(`previsão bate com o servidor (maior correção ${Math.max(a.p.maiorErro, b.p.maiorErro).toFixed(3)} m)`, Math.max(a.p.maiorErro, b.p.maiorErro) < 0.35);
const parado = p => Object.assign(p.comando, { wx:0, wz:0, pular:false, correr:false, atirar:false }); a.controlar = b.controlar = parado; await espera(1300);
const d = Math.hypot(a.p.eu.x-b.p.jogadores[0].x, a.p.eu.z-b.p.jogadores[0].z); ok(`os dois veem a mesma posição (diferença ${d.toFixed(3)} m)`, d < 0.02);
// tiro, recarga e queda de conexão
const n0 = a.p.eu.pentes[0]; b.ev = []; a.controlar = p => { parado(p); p.comando.atirar = true; }; await espera(300); a.controlar = parado; await espera(500);
ok('tiro gasta bala e aparece para o outro', a.p.eu.pentes[0] === n0-1 && visto(b, 'tiro', q => q.j.id === 0) === 1); ok('tiro próprio não aparece duas vezes', visto(a, 'tiro', q => q.j.id === 0) === 1);
// tentativa de trapaça: comandos demais e lixo
const antes = { x:b.p.jogadores[0].x, z:b.p.jogadores[0].z }; let s = a.p.seq+1000; clearInterval(a.tm); for (let k = 0; k < 30; k++) { a.c.enviar({ t:'c', c:Array.from({ length:20 }, () => [s++, 2, 1, 0, -Math.PI/2, 0, 0, 0, 0]) }); await espera(30); } a.c.enviar({ t:'c', c:[[s++, 'x', NaN, {}, null, 9e99, 7, 5, -1], null, 5] }); a.c.ws.send('{{{'); await espera(300);
const dist = Math.hypot(b.p.jogadores[0].x-antes.x, b.p.jogadores[0].z-antes.z); ok(`mandar 10x mais comandos não acelera (${dist.toFixed(1)} m em 1,2 s)`, dist < 6.7*1.2*1.3+1);
const tk = a.token; a.c.ws.close(); a.fim(); await espera(300); const a2 = await new Falso('Ana', 30).abrir(); a2.env({ t:'entrar', modo:'voltar', codigo:tk.codigo, token:tk.token }); ok('quem caiu consegue voltar', !!await ate(() => a2.p?.pronto)); await espera(300); ok('volta no próprio boneco', a2.p.eu.id === 0 && a2.p.seq > 0);
a2.fim(); b.fim(); x.fim();
// 2x2 rápida: quatro jogadores guiados por bots até o fim
const q4 = []; for (let i = 0; i < 4; i++) { const f = await new Falso('J'+i, 20+i*20).abrir(); f.env({ t:'entrar', modo:'rapida', nome:'J'+i, porTime:2, mapa:'deposito' }); q4.push(f); await espera(60); }
await ate(() => q4.every(f => f.p?.pronto)); ok('partida rápida 2x2 começa sozinha com 4', q4.every(f => f.p?.pronto));
for (const f of q4) f.controlar = p => { const e = p.eu; if (!e.vivo) { parado(p); return; } const g = { ...e.ordem }; e.bot.pensar(1/140); Object.assign(p.comando, e.ordem); Object.assign(e.ordem, g); };
await ate(() => visto(q4[0], 'fimRodada') >= 1 && visto(q4[0], 'preparo') >= 1 && q4[0].p.rodada > 1, 55000); const v = q4.map(f => f.p.placar.join('-')); await espera(500); v.splice(0, 4, ...q4.map(f => f.p.placar.join('-'))); ok(`rodada termina, a próxima começa, placar igual para todos (${v[0]})`, q4.every(f => f.p.rodada > 1) && new Set(v).size === 1); ok('teve dano entre jogadores', visto(q4[0], 'dano') > 0);
const mortos = f => f.p.mundo.paineis.filter(w => !w.vivo).map(w => w.id).join(); await espera(400); ok('paredes quebradas iguais para todos', q4.every(f => mortos(f) === mortos(q4[0])));
console.log('      maior correção em combate:', Math.max(...q4.map(f => f.p.maiorErro)).toFixed(2), 'm'); q4.forEach(f => f.fim());
parar(); servidor.close(); console.log(mal ? mal+' falha(s)' : 'Online certo.'); process.exit(mal ? 1 : 0);
