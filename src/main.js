import { Partida } from './partida.js';
import { Visual } from './visual.js';
import { Conexao, Replica } from './rede.js';
import { ARMAS, PRIMARIAS, DIFICULDADES, REGRAS } from './dados.js';
import { MAPAS } from './mapas.js';
import { toque, grosso, ligarToque, usarToque, soltarToque, pintarToque, telaCheia, emPe } from './toque.js';
import * as som from './som.js';
const $ = s => document.querySelector(s), tela = $('#tela');
let cfg = { porTime:1, mapa:'casa', dificuldade:'normal', primaria:'rifle', sens:1, fov:80, vol:0.6, nome:'' };
try { const c = JSON.parse(localStorage.getItem('brecha')); if (c) for (const k in cfg) if (typeof c[k] === typeof cfg[k]) cfg[k] = c[k]; } catch {}
if (!MAPAS[cfg.mapa]) cfg.mapa = 'casa'; if (!DIFICULDADES[cfg.dificuldade]) cfg.dificuldade = 'normal'; if (!PRIMARIAS.includes(cfg.primaria)) cfg.primaria = 'rifle'; if (![1, 2].includes(cfg.porTime)) cfg.porTime = 1;
const salvar = () => { try { localStorage.setItem('brecha', JSON.stringify(cfg)); } catch {} };

const vis = new Visual(tela, grosso); let p, modo = 'menu', travouAlguma = false; const teclas = {}, mouse = { x:0, y:0, atirar:false, mirar:false };
let agachado = false, deitado = false, slot = 0, ultimaConta = 0, avisoT = 0, acertoT = 0, feridoT = 0; const setas = [];

// ---------- eventos da partida ----------
let rodadas = []; // quem ganhou cada rodada, para a tela final
const limpo = s => String(s).replace(/[&<>"']/g, c => `&#${c.charCodeAt(0)};`), nome = j => `<span class="t${j.time}">${limpo(j.nome)}</span>`, arma = a => ARMAS[a]?.nome || { granada:'Granada', carga:'Carga' }[a];
const foco = () => p.eu.vivo ? p.eu : ((modo === 'jogo' || p.rede && modo === 'pausa') && p.vivos(p.eu.time)[0]) || p.eu;
function aviso(t, s = '', d = 2) { $('#aviso').innerHTML = `<b>${t}</b>${s}`; avisoT = d; }
function avisar(t, d) {
  if (!p || (modo !== 'jogo' && !(p.rede && modo === 'pausa'))) return; const eu = p.eu, meu = d.j && d.j === foco(), pos = d.j && !meu ? d.j : null;
  switch (t) {
    case 'preparo': vis.novaRodada(); agachado = deitado = false; slot = 0; toque.mirar = false; toque.inclinar = 0; p.comando.slot = 0; cartas(); $('#feed').innerHTML = ''; setas.length = 0; anunciar(); placar(); break;
    case 'valendo': som.tocar('valendo'); aviso(eu.time === p.atacante ? 'Invada!' : 'Defenda!', '', 1.2); break;
    case 'tiro': vis.tiro(d, foco()); som.tocar(d.arma, pos, meu ? 0.55 : 0.9); break;
    case 'quebrou': vis.quebrar(d.caidos, d.x, d.z); som.tocar('quebra', { x:(d.caidos[0].x0+d.caidos[0].x1)/2, z:(d.caidos[0].z0+d.caidos[0].z1)/2 }, 0.8); break;
    case 'explosao': vis.explosao(d); som.tocar('explosao', d); break;
    case 'dano':
      if (d.autor === eu && d.e !== eu) { acertoT = d.matou ? 0.4 : 0.2; $('#acerto').style.color = d.matou ? '#ff5a45' : d.cabeca ? '#ffc12e' : '#fff4dd'; som.tocar(d.matou ? 'matou' : d.cabeca ? 'cabeca' : 'acerto'); }
      if (d.e === eu) { feridoT = Math.min(1, feridoT+0.25+d.dano/90); som.tocar('ferido'); if (d.autor !== eu) setas.push({ de:d.autor, t:1.1 }); } break;
    case 'morte': { const l = document.createElement('div'); l.innerHTML = `${nome(d.autor)}<em>${arma(d.arma)}${d.cabeca ? ' na cabeça' : ''}</em>${nome(d.e)}`; $('#feed').append(l); if (d.e === eu) aviso('Eliminado', d.autor === eu ? 'pela própria explosão' : `por ${limpo(d.autor.nome)}, com ${d.autor.vida} de vida`, 2.5); placar(); break; }
    case 'fimRodada': { const g = d.time === p.eu.time, n = `${p.placar[p.eu.time]} a ${p.placar[1-p.eu.time]}`; rodadas.push(d.time); aviso(g ? 'Rodada sua' : 'Rodada deles', d.motivo === 'tempo' ? `O tempo acabou, ponto da defesa. ${n}` : n, 2.8); som.tocar(g ? 'venceu' : 'perdeu'); placar(); break; }
    case 'final': terminar(p.placar[p.eu.time] > p.placar[1-p.eu.time]); break;
    case 'passo': som.tocar('passo', pos, d.j.correndo ? 1 : 0.35); break;
    case 'bipe': som.tocar('bipe', d.c); break; case 'quica': som.tocar('quica', d.g); break;
    default: som.tocar(t, pos, meu ? 0.6 : 1);
  }
}
function anunciar() { const a = p.eu.time === p.atacante; aviso(a ? 'Ataque' : 'Defesa', a ? 'Elimine todos antes do tempo acabar' : 'Resista até o tempo acabar', 3.5); }
function placar() { [0, 1].forEach(t => { $(t !== p.eu.time ? '#ladoB' : '#ladoA').innerHTML = `<span class="vivos t${t}">${p.porTime > 1 ? p.jogadores.filter(j => j.time === t).map(j => `<i class="${j.vivo ? '' : 'm'}"></i>`).join('') : ''}</span><div class="t${t}"><b>${p.placar[t]}</b><span class="pontos">${Array.from({ length:REGRAS.vitorias }, (_, i) => `<i class="${i < p.placar[t] ? '' : 'm'}"></i>`).join('')}</span></div>`; }); }

// ---------- telas ----------
const criar = () => { p = null; const q = new Partida({ ...cfg, avisar }); p = q; vis.montar(p); };
function comecar() { som.ligar(); telaCheia(); criar(); entrarNaTela(); }
function entrarNaTela() { modo = 'jogo'; rodadas = []; fecharExtra(); $('#hud').classList.remove('parado'); slot = 0; agachado = deitado = false; $('#menu').hidden = $('#final').hidden = $('#pausa').hidden = true; $('#hud').hidden = false; $('#feed').innerHTML = ''; feridoT = 0; anunciar(); placar(); cartas(); travar(); }
function irMenu() { if (con) { con.fechar(); con = null; sala = null; } modo = 'menu'; criar(); mostrarOnline(); fecharExtra(); $('#menu').hidden = false; $('#final').hidden = $('#pausa').hidden = $('#hud').hidden = true; medir(); }
function medir() { const w = $('#menu').offsetWidth; vis.margem = w < innerWidth*0.95 ? w : 0; } // largura que o menu tapa
addEventListener('resize', medir);
function pausar() { if (modo !== 'jogo') return; modo = 'pausa'; $('#pausa').hidden = false; $('#hud').classList.add('parado'); $('#sair').textContent = 'Sair da partida'; certeza = false; $('#pausa .sub').textContent = p.rede ? 'A partida online continua rolando.' : ''; soltarTudo(); if (document.pointerLockElement) document.exitPointerLock(); $('#voltar').focus(); }
let certeza = false; // sair no meio da partida pede um segundo toque
function sair() { if (!certeza) { certeza = true; $('#sair').textContent = 'Sair mesmo? Você perde a partida'; return; } irMenu(); }
function voltar() { modo = 'jogo'; $('#hud').classList.remove('parado'); $('#pausa').hidden = true; telaCheia(); travar(); }
function terminar(v) {
  modo = 'final'; fecharExtra(); $('#pausa').hidden = true; $('#revanche').textContent = p.rede ? 'Voltar para a sala' : 'Revanche'; soltarTudo(); if (document.pointerLockElement) document.exitPointerLock(); $('#hud').hidden = true; $('#final').hidden = false; $('#final h1').textContent = v ? 'Vitória' : 'Derrota'; $('#final').classList.toggle('perdeu', !v); const m = p.eu.time;
  $('#resultado').innerHTML = `<b class="t${m}">${p.placar[m]}</b> a <b class="t${1-m}">${p.placar[1-m]}</b> <span>${p.porTime}x${p.porTime} em ${MAPAS[p.mapaId].nome}</span>`;
  const todas = rodadas.length === p.placar[0]+p.placar[1]; $('#rodadas').hidden = !todas; $('#rodadas').innerHTML = rodadas.map((t, i) => `<i class="t${t}" title="Rodada ${i+1}"></i>`).join('');
  $('#final table').innerHTML = '<tr><th>Jogador</th><th>Abates</th><th>Mortes</th><th>Dano</th><th>Precisão</th></tr>'+p.jogadores.map(j => `<tr class="${j === p.eu ? 'eu' : ''}"><td class="t${j.time}">${limpo(j.nome)}</td><td>${j.stats.abates}</td><td>${j.stats.mortes}</td><td>${j.stats.dano}</td><td>${j.stats.tiros ? Math.round(j.stats.acertos/j.stats.tiros*100) : 0}%</td></tr>`).join('');
}
async function travar() { document.activeElement?.blur(); if (toque.ativo) return; try { await tela.requestPointerLock(); } catch { if (travouAlguma && modo === 'jogo') pausar(); } } // sem trava (ex.: navegador embutido) o mouse ainda mira
document.addEventListener('pointerlockchange', () => { if (document.pointerLockElement) travouAlguma = true; else if (!toque.ativo) pausar(); });

const opcoes = { porTime:[[1, '1x1', ' '], [2, '2x2', ' ']], mapa:Object.entries(MAPAS).map(([k, m]) => [k, m.nome, m.desc]), dificuldade:Object.entries(DIFICULDADES).map(([k, d]) => [k, d.nome, '']) };
for (const g of document.querySelectorAll('.grupo')) { const k = g.dataset.op, div = g.querySelector('div'); for (const [v, n, d] of opcoes[k]) { const b = document.createElement('button'); b.innerHTML = n+(d ? `<small>${d}</small>` : ''); const marca = () => { for (const x of div.children) { const s = x === b; x.classList.toggle('sel', s); x.setAttribute('aria-pressed', s); } }; b.onclick = () => { cfg[k] = v; salvar(); marca(); if (k !== 'dificuldade') criar(); }; div.append(b); if (cfg[k] === v) marca(); } }
const PADRAO = { sens:1, fov:80, vol:0.6 }, MOSTRA = { sens:v => v.toFixed(2).replace('.', ','), fov:v => v+'°', vol:v => Math.round(v*100)+'%' }, pintar = [];
for (const [id, fn] of [['sens', () => {}], ['fov', v => { vis.fov = v; }], ['vol', v => som.volume(v)]]) { const e = $('#'+id); const pinta = () => { e.value = cfg[id]; e.nextElementSibling.textContent = MOSTRA[id](cfg[id]); fn(cfg[id]); }; pinta(); pintar.push(pinta); e.oninput = () => { cfg[id] = +e.value; pinta(); salvar(); }; }
$('#padrao').onclick = () => { Object.assign(cfg, PADRAO); for (const f of pintar) f(); salvar(); };
let voltaFoco = null; const ATRAS = ['#menu', '#pausa'];
function abrirExtra(aba) { if ($('#extra').hidden) { voltaFoco = document.activeElement; $('#extra').hidden = false; for (const a of ATRAS) $(a).inert = true; $('#fechar').focus({ focusVisible:false }); } for (const b of document.querySelectorAll('[data-aba]')) { const s = b.dataset.aba === aba; b.classList.toggle('sel', s); b.setAttribute('aria-pressed', s); } for (const f of document.querySelectorAll('[data-folha]')) f.hidden = f.dataset.folha !== aba; }
function fecharExtra() { if ($('#extra').hidden) return; $('#extra').hidden = true; for (const a of ATRAS) $(a).inert = false; voltaFoco?.focus({ focusVisible:false }); }
for (const b of document.querySelectorAll('[data-abre]')) b.onclick = () => abrirExtra(b.dataset.abre); for (const b of document.querySelectorAll('[data-aba]')) b.onclick = () => abrirExtra(b.dataset.aba); $('#fechar').onclick = fecharExtra;
addEventListener('keydown', e => { if (e.code === 'Escape' && !$('#extra').hidden) { e.preventDefault(); e.stopImmediatePropagation(); fecharExtra(); } });
$('#jogar').onclick = comecar; $('#revanche').onclick = () => { if (p.rede) voltarSala(); else comecar(); }; $('#voltar').onclick = voltar; $('#sair').onclick = sair; $('#menuBt').onclick = irMenu;
const FORCA = [['Dano', a => a.dano*a.balas/108], ['Cadência', a => 0.068/a.cad], ['Alcance', a => a.longe/100]]; // barras das cartas: só para comparar as armas entre si
function cartas() { $('#cartas').innerHTML = `<p>Escolha a arma com <kbd>1</kbd> a <kbd>${PRIMARIAS.length}</kbd></p>`+PRIMARIAS.map((a, i) => `<div data-i="${i}" class="${p.eu.primaria === a ? 'sel' : ''}"><kbd>${i+1}</kbd>${ARMAS[a].nome}<small>${ARMAS[a].desc}</small><ul>${FORCA.map(([n, f]) => `<li>${n}<i style="--v:${Math.sqrt(Math.min(1, f(ARMAS[a]))).toFixed(2)}"></i></li>`).join('')}</ul></div>`).join(''); }

// ---------- controles ----------
function escolher(i) { cfg.primaria = PRIMARIAS[i]; salvar(); p.escolher(p.eu, cfg.primaria); cartas(); }
function acao(a) { // vale para tecla e para botão na tela
  const o = p.comando; if (a === 'pausa') { pausar(); return; }
  if (a === 'agachar') { agachado = deitado || !agachado; deitado = false; } if (a === 'deitar') { deitado = !deitado; agachado = false; } if (a === 'recarregar') o.recarregar = true;
  if (p.fase === 'jogo') { if (a === 'granada') o.granada = true; if (a === 'carga') o.carga = true; } if (a.startsWith('arma')) { slot = a[4]-1; toque.mirar = false; }
}
function girar(dx, dy, k) { const j = p.eu; if (!j.vivo || j.piloto) return; const s = k*cfg.sens*(1-(1-p.arma(j).zoom)*j.mira); j.yaw -= dx*s; j.pitch = Math.max(-1.5, Math.min(1.5, j.pitch-dy*s)); mouse.x += dx*k/0.0022; mouse.y += dy*k/0.0022; }
function grude() { // no toque a mira fica mais lenta em cima de um inimigo à vista; ela nunca se move sozinha
  const j = p.eu, o = p.olhos(j), y = Math.cos(j.pitch), fx = -Math.sin(j.yaw)*y, fy = Math.sin(j.pitch), fz = -Math.cos(j.yaw)*y;
  for (const e of p.jogadores) { if (e.time === j.time || !e.vivo) continue; const h = e.y+e.alt*0.62, dx = e.x-o.x, dy = h-o.y, dz = e.z-o.z, d = Math.hypot(dx, dy, dz) || 1; if ((dx*fx+dy*fy+dz*fz)/d > Math.cos(Math.atan(0.65/d)+0.02) && p.mundo.ve(o.x, o.y, o.z, e.x, h, e.z)) return 0.55; } return 1;
}
ligarToque({ jogando:() => modo === 'jogo' && !emPe(), acao, pausar:() => pausar(), aoTocar:() => som.acordar(), olhar:(dx, dy) => { if (modo === 'jogo') girar(dx, dy, 0.0058*grude()); } });
$('#cartas').addEventListener('pointerdown', e => { const c = e.target.closest('[data-i]'); if (c && modo === 'jogo' && p.fase === 'preparo') { e.preventDefault(); escolher(+c.dataset.i); } });
document.addEventListener('visibilitychange', () => { if (document.hidden && toque.ativo) pausar(); });
function soltarTudo() { for (const k in teclas) teclas[k] = false; mouse.atirar = mouse.mirar = false; soltarToque(); }
addEventListener('keydown', e => {
  if (modo !== 'jogo') return; if (['Tab', 'Space', 'KeyF', 'KeyG', 'KeyR', 'KeyC', 'KeyE', 'KeyQ', 'KeyS', 'KeyD'].includes(e.code)) e.preventDefault();
  if (e.code === 'Escape') { pausar(); return; } if (e.repeat) return; if (toque.ativo) usarToque(false); teclas[e.code] = true;
  const a = { KeyC:'agachar', KeyZ:'deitar', KeyR:'recarregar', KeyG:'granada', KeyF:'carga' }[e.code]; if (a) acao(a);
  const n = +e.code.replace('Digit', ''); if (n >= 1 && n <= 4) { if (p.fase === 'preparo') escolher(n-1); else if (n < 4) slot = n-1; }
});
addEventListener('keyup', e => { teclas[e.code] = false; }); addEventListener('blur', () => { soltarTudo(); if (modo === 'jogo' && travouAlguma) pausar(); });
addEventListener('mousemove', e => {
  if (modo !== 'jogo' || toque.ativo) return; girar(Math.max(-300, Math.min(300, e.movementX)), Math.max(-300, Math.min(300, e.movementY)), 0.0022);
});
tela.addEventListener('mousedown', e => { if (modo !== 'jogo' || toque.ativo) return; if (travouAlguma && !document.pointerLockElement) { travar(); return; } if (e.button === 0) mouse.atirar = true; if (e.button === 2) mouse.mirar = true; });
addEventListener('mouseup', e => { if (e.button === 0) mouse.atirar = false; if (e.button === 2) mouse.mirar = false; }); addEventListener('contextmenu', e => e.preventDefault());
addEventListener('wheel', e => { if (modo === 'jogo' && p.fase !== 'preparo') slot = (slot+(e.deltaY > 0 ? 1 : 2))%3; }, { passive:true });
function comandos() {
  const j = p.eu, o = p.comando; if (j.piloto) return; const T = k => teclas[k] ? 1 : 0, f = T('KeyW')-T('KeyS')+toque.y, l = T('KeyD')-T('KeyA')+toque.x, s = Math.sin(j.yaw), c = Math.cos(j.yaw);
  o.wx = -s*f+c*l; o.wz = -c*f-s*l; o.pular = !!T('Space') || toque.pular; o.correr = !!(T('ShiftLeft') || T('ShiftRight')) || toque.correr && !agachado && !deitado && !toque.mirar; if (o.pular || o.correr && f > 0) agachado = deitado = false; o.agachar = agachado; o.deitar = deitado; o.inclinar = T('KeyE')-T('KeyQ') || toque.inclinar; o.atirar = mouse.atirar || toque.atirar; o.mirar = mouse.mirar || toque.mirar; o.slot = slot;
}

// ---------- HUD ----------
const cache = {}; const por = (id, v, prop = 'textContent') => { if (cache[id+prop] !== v) { cache[id+prop] = v; $(id)[prop] = v; } };
function hud(dt) {
  por('#ping', p.rede && con ? con.ping+' ms' : ''); const j = foco(), a = p.arma(j), s = Math.max(0, Math.ceil(p.relogio)); por('#relogio b', p.fase === 'fim' ? '–' : `${Math.floor(s/60)}:${String(s%60).padStart(2, '0')}`); por('#relogio span', p.fase === 'preparo' ? 'Preparo' : p.eu.time === p.atacante ? 'Ataque' : 'Defesa'); $('#relogio').classList.toggle('pouco', p.fase === 'jogo' && s <= 15);
  if (p.fase === 'preparo' && s <= 3 && s !== ultimaConta) som.tocar('conta'); ultimaConta = s;
  por('#vida b', String(j.vida)); $('#vida i').style.width = j.vida+'%'; $('#vida').classList.toggle('baixa', j.vida <= 35);
  const T = toque.ativo; por('#municao span', j.recarga ? 'Recarregando' : T ? a.nome : ''); const cheio = !a.pente ? 0 : j.recarga ? 1-j.recarga/a.recarga : j.pentes[j.slot]/a.pente; $('#municao i').style.width = cheio*100+'%'; $('#municao').classList.toggle('recarga', !!j.recarga); $('#municao').classList.toggle('pouca', !!a.pente && !j.recarga && j.pentes[j.slot] <= a.pente*0.25);
  por('#armas', [ARMAS[j.primaria].nome, 'Pistola', 'Faca'].map((n, i) => `<div class="${i === j.slot ? 'sel' : ''}"><kbd>${i+1}</kbd>${n}</div>`).join(''), 'innerHTML');
  const par = p.jogadores.find(q => q.time === p.eu.time && q !== p.eu); $('#parceiro').hidden = !par; if (par) { por('#parceiro', `${par.nome} ${par.vivo ? par.vida : 'caiu'}`); $('#parceiro').classList.toggle('z', !par.vivo); } por('#municao b', a.pente ? String(j.pentes[j.slot]) : ''); por('#municao small', a.pente ? ' / '+a.pente : '');
  por('#itens', `<div class="${j.cargas ? '' : 'z'}"><kbd>F</kbd>Carga ${j.cargas}</div><div class="${j.granadas ? '' : 'z'}"><kbd>G</kbd>Granada ${j.granadas}</div>`, 'innerHTML');
  $('#cartas').hidden = p.fase !== 'preparo'; $('#cartas').style.display = p.fase === 'preparo' ? '' : 'none';
  let dica = '', podeCarga = false, querFaca = false; if (!p.eu.vivo && j !== p.eu) dica = `Assistindo ${j.nome}`; else if (p.eu.vivo && p.fase === 'jogo') { const e = p.olhos(j), y = Math.cos(j.pitch), h = p.mundo.raio(e.x, e.y, e.z, -Math.sin(j.yaw)*y, Math.sin(j.pitch), -Math.cos(j.yaw)*y, 1.9); querFaca = h.painel?.tipo === 'tabua' && j.slot !== 2; podeCarga = h.painel?.tipo === 'gesso' && j.cargas > 0; const perto = p.cargas.some(c => (!c.dono || c.dono === j || c.dono.time !== j.time) && Math.hypot(c.x-j.x, c.z-j.z) < REGRAS.cargaRaio+0.3); dica = perto ? 'Carga armada, afaste-se' : querFaca ? T ? 'Use a Faca nas tábuas' : '3 para usar a faca nas tábuas' : podeCarga ? T ? 'Toque em Carga para abrir a parede' : 'F para colocar a carga' : ''; } por('#dica', dica);
  if (toque.ativo) pintarToque({ preparo:p.fase === 'preparo', agachado, deitado, slot, primaria:ARMAS[j.primaria].nome, cargas:j.cargas, granadas:j.granadas, zoom:a.zoom < 1, pente:a.pente, podeCarga, querFaca });
  const mm = $('#mirinha'), r = 3+p.espalhamento(j)*innerHeight/2/Math.tan(vis.cam.fov*Math.PI/360); mm.style.opacity = !j.vivo || j.correndo || a.pente && j.mira > 0.35 ? 0 : 1; // mirando, quem manda é a mira da arma
  const I = mm.children; I[0].style.transform = `translate(-1px,${-r-8}px)`; I[1].style.transform = `translate(-1px,${r}px)`; I[2].style.transform = `translate(${-r-5}px,-4px) rotate(90deg)`; I[3].style.transform = `translate(${r+3}px,-4px) rotate(90deg)`;
  acertoT = Math.max(0, acertoT-dt); $('#acerto').style.opacity = Math.min(1, acertoT*8); feridoT = Math.max(0, feridoT-dt*1.3); $('#ferido').style.opacity = feridoT*0.8+(p.eu.vivo && p.eu.vida <= 35 ? 0.25 : 0); avisoT -= dt; $('#aviso').style.opacity = avisoT > 0 ? 1 : 0;
  while (setas.length && setas[0].t <= 0) setas.shift(); $('#setas').innerHTML = setas.map(q => { q.t -= dt; const g = j.yaw-Math.atan2(j.x-q.de.x, j.z-q.de.z); return `<i style="transform:rotate(${g}rad) translateY(-130px);opacity:${Math.min(1, q.t*1.5)}"></i>`; }).join('');
}

// ---------- online ----------
let criando = false, desde = 0, con = null, sala = null, tentando = null, ticket = null;
const recado = t => { $('#recado').textContent = t; };
function mostrarOnline() {
  if (!online) criando = false; const tela = sala ? 'sala' : criando ? 'criar' : online ? 'online' : 'bots'; $('#menu').dataset.tela = tela; for (const e of document.querySelectorAll('[data-em]')) e.hidden = !e.dataset.em.split(' ').includes(tela);
  document.querySelectorAll('[data-op=porTime] small').forEach((s, i) => { s.textContent = (tela === 'bots' ? ['Você contra um bot', 'Você e um parceiro bot'] : ['Um contra um', 'Dois contra dois'])[i]; });
  for (const b of document.querySelectorAll('#jeito button')) { const s = (b.dataset.v === 'online') === online; b.classList.toggle('sel', s); b.setAttribute('aria-pressed', s); }
  if (!sala) { desde = 0; return; }
  const d = sala.dono, P = sala.porTime, eu = sala.jogadores[sala.eu], cheia = sala.jogadores.length === P*2; if (!sala.publica || cheia) desde = 0; else desde ||= Date.now(); esperar();
  $('#salaTitulo').textContent = sala.publica ? cheia ? 'Sala cheia' : 'Procurando partida' : sala.codigo; $('#salaTitulo').classList.toggle('codigo', !sala.publica); $('#salaInfo').textContent = `${P}x${P} em ${MAPAS[sala.mapa].nome}`+(sala.publica ? (cheia ? '. Começa quando todos voltarem para a sala.' : '. Começa sozinha quando encher.') : '. Passe o código ou o link aos amigos.');
  $('#times').innerHTML = [0, 1].map(t => { const l = sala.jogadores.filter(j => j.time === t); return `<div><h2 class="t${t}">${t ? 'Vermelho' : 'Amarelo'}</h2>${Array.from({ length:Math.max(P, l.length) }, (_, i) => `<p class="${l[i] ? '' : 'vaga'}">${l[i] ? limpo(l[i].nome)+(l[i] === eu ? ' (você)' : l[i].pronto ? '' : '<small>Vendo o resultado</small>') : sala.bots ? 'Bot' : 'Vaga'}</p>`).join('')}</div>`; }).join('');
  $('#copiar').hidden = sala.publica && cheia; $('#copiar').textContent = toque.ativo && navigator.share ? 'Chamar amigos' : 'Copiar link da sala'; $('#trocar').hidden = sala.publica; $('#ligaBots').hidden = $('#comecar').hidden = sala.publica || !d; $('#ligaBots').textContent = sala.bots ? 'Bots nas vagas: sim' : 'Bots nas vagas: não';
  const n = [0, 1].map(t => sala.jogadores.filter(j => j.time === t).length), falta = n.some(q => q > P) ? 'Um time tem gente demais. Alguém precisa trocar de lado.' : !sala.bots && !cheia ? 'Faltam jogadores ou bots para começar.' : ''; $('#comecar').disabled = !!falta;
  if (!sala.publica && !d) recado('Esperando quem criou a sala começar.'); else if (!$('#recado').dataset.erro) recado(sala.publica ? '' : falta);
}
function esperar() { if (!desde) { $('#espera').textContent = ''; return; } const s = Math.floor((Date.now()-desde)/1000); $('#espera').textContent = `Esperando há ${Math.floor(s/60)}:${String(s%60).padStart(2, '0')}`+(s >= 20 ? '. Ninguém por enquanto: mande o link para alguém ou jogue contra bots.' : ''); }
setInterval(esperar, 1000);
async function conectar(m) {
  if (tentando) return; recado('Conectando...'); som.ligar(); if (m.modo !== 'voltar') telaCheia(); const c = new Conexao(`${location.protocol === 'https:' ? 'wss' : 'ws'}://${location.host}/jogo`, ouvir, () => caiu(c)); tentando = c;
  try { await c.aberta; con?.fechar(); con = c; recado(''); c.enviar({ t:'entrar', nome:cfg.nome, porTime:cfg.porTime, mapa:cfg.mapa, dificuldade:cfg.dificuldade, ...m }); } catch { recado('Não consegui falar com o servidor.'); } finally { tentando = null; }
}
function caiu(c) {
  if (c !== con) return; con = null; const jogando = p.rede && rolando(); sala = null;
  if (jogando && ticket) { aviso('Conexão caiu', 'Tentando voltar', 9); let n = 0; const t = setInterval(async () => { if (con || !p.rede || ++n > 8) { clearInterval(t); if (!con && p.rede) { irMenu(); recado('A conexão caiu e não deu para voltar.'); } return; } await conectar({ modo:'voltar', ...ticket }); }, 1500); }
  else { mostrarOnline(); recado('A conexão com o servidor caiu.'); }
}
function ouvir(m) {
  if (m.t === 'token') ticket = { codigo:m.codigo, token:m.token };
  else if (m.t === 'erro') { if (p.rede && rolando()) { irMenu(); } recado(m.msg); $('#recado').dataset.erro = '1'; setTimeout(() => { delete $('#recado').dataset.erro; }, 4000); if (!sala) { con?.fechar(); con = null; } }
  else if (m.t === 'sala') { sala = m; criando = false; mostrarOnline(); }
  else if (m.t === 'inicio') { p = null; p = new Replica(m, x => con?.enviar(x), avisar); if (PRIMARIAS.includes(cfg.primaria)) { p.fase = 'preparo'; p.escolher(p.eu, cfg.primaria); } vis.montar(p); entrarNaTela(); }
  else if (m.t === 'q' && p.rede) { const r = p.rodada; p.receber(m); if (r !== p.rodada || m.ev.length) placar(); }
}
function voltarSala() { con?.enviar({ t:'pronto' }); modo = 'menu'; p = null; const s = sala; const q = new Partida({ ...cfg, mapa:s?.mapa || cfg.mapa, avisar }); p = q; vis.montar(p); fecharExtra(); $('#menu').hidden = false; $('#final').hidden = $('#pausa').hidden = $('#hud').hidden = true; mostrarOnline(); medir(); }
$('#nome').value = cfg.nome; $('#nome').oninput = e => { cfg.nome = e.target.value; salvar(); };
for (const b of document.querySelectorAll('#jeito button')) b.onclick = () => { if (sala) return; online = b.dataset.v === 'online'; criando = false; recado(''); mostrarOnline(); };
$('#irCriar').onclick = () => { criando = true; recado(''); mostrarOnline(); $('#criarSala').focus({ focusVisible:false }); }; $('#desistir').onclick = () => { criando = false; recado(''); mostrarOnline(); }; $('#codigo').oninput = e => $('#entrar').classList.toggle('pronto', e.target.value.trim().length === 4);
$('#rapida').onclick = () => conectar({ modo:'rapida' }); $('#criarSala').onclick = () => conectar({ modo:'criar' }); $('#entrar').onsubmit = e => { e.preventDefault(); conectar({ modo:'codigo', codigo:$('#codigo').value.trim() }); };
$('#copiar').onclick = async () => { const l = `${location.origin}/?sala=${sala.codigo}`; if (toque.ativo && navigator.share) { try { await navigator.share({ title:'Brecha', text:`Entra na minha sala: ${sala.codigo}`, url:l }); return; } catch (e) { if (e.name === 'AbortError') return; } } try { await navigator.clipboard.writeText(l); recado('Link copiado.'); } catch { recado(l); } };
$('#trocar').onclick = () => con.enviar({ t:'time' }); $('#ligaBots').onclick = () => con.enviar({ t:'bots' }); $('#comecar').onclick = () => { telaCheia(); con.enviar({ t:'comecar' }); }; $('#deixar').onclick = () => { con?.enviar({ t:'sair' }); con?.fechar(); con = null; sala = null; recado(''); mostrarOnline(); };
const convite = new URLSearchParams(location.search).get('sala'); let online = !!convite; if (convite) { $('#codigo').value = convite.slice(0, 4).toUpperCase(); $('#entrar').classList.add('pronto'); recado('Você foi chamado para uma sala. Escolha seu nome e aperte Entrar.'); }

// ---------- laço ----------
let antes = performance.now(), lento = 0, quadros = 0;
const rolando = () => modo === 'jogo' || (p.rede && modo === 'pausa');
function passo(dt) { if (rolando() && (p.rede || !emPe())) { const n = Math.max(1, Math.ceil(dt*61)); for (let i = 0; i < n && rolando(); i++) { comandos(); p.atualizar(dt/n); } } }
function desenhar(dt) { if (p.rede && rolando()) p.comPosicaoSuave(dt, () => quadro(dt)); else quadro(dt); }
function quadro(dt) { const f = foco(); som.ouvinte(f.x, f.y, f.z, f.yaw); vis.quadro(modo === 'pausa' && !p.rede ? 0 : dt, f, modo === 'menu' ? 'menu' : 'jogo', mouse); if (rolando()) hud(dt); }
function laco(agora) {
  requestAnimationFrame(laco); const real = (agora-antes)/1000, dt = Math.min(0.05, Math.max(0, real)); antes = agora; passo(dt); desenhar(dt);
  if (modo === 'jogo' && real < 0.2) { lento = lento*0.98+real*0.02; if (++quadros > 180 && lento > 1/42) { quadros = 0; vis.aliviar(); } } // aparelho lento: baixa a resolução e depois tira as sombras
}
irMenu(); document.fonts?.ready.then(() => { if (modo === 'menu') criar(); }); requestAnimationFrame(laco);
// pinça no touchpad ou na tela ampliava a página e cortava menu e HUD: bloqueia, e desfaz se já estiver ampliada
addEventListener('wheel', e => { if (e.ctrlKey) e.preventDefault(); }, { passive:false }); addEventListener('gesturestart', e => e.preventDefault());
export function encaixar(v) { const b = document.body.style; if (v.scale > 1.01) { b.transformOrigin = '0 0'; b.transform = `translate(${v.offsetLeft}px,${v.offsetTop}px) scale(${1/v.scale})`; } else b.transform = ''; }
if (window.visualViewport) { for (const e of ['resize', 'scroll']) visualViewport.addEventListener(e, () => encaixar(visualViewport)); encaixar(visualViewport); }
window.brecha = { encaixar, get p() { return p; }, get modo() { return modo; }, vis, cfg, toque, comecar, irMenu, passo, desenhar }; // para testes
