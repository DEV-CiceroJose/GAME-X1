import { Partida } from './partida.js';
import { Visual } from './visual.js';
import { ARMAS, PRIMARIAS, DIFICULDADES, REGRAS } from './dados.js';
import { MAPAS } from './mapas.js';
import * as som from './som.js';
const $ = s => document.querySelector(s), tela = $('#tela');
let cfg = { porTime:1, mapa:'casa', dificuldade:'normal', primaria:'rifle', sens:1, fov:80, vol:0.6 };
try { const c = JSON.parse(localStorage.getItem('brecha')); if (c) for (const k in cfg) if (typeof c[k] === typeof cfg[k]) cfg[k] = c[k]; } catch {}
if (!MAPAS[cfg.mapa]) cfg.mapa = 'casa'; if (!DIFICULDADES[cfg.dificuldade]) cfg.dificuldade = 'normal'; if (!PRIMARIAS.includes(cfg.primaria)) cfg.primaria = 'rifle'; if (![1, 2].includes(cfg.porTime)) cfg.porTime = 1;
const salvar = () => { try { localStorage.setItem('brecha', JSON.stringify(cfg)); } catch {} };

const vis = new Visual(tela); let p, modo = 'menu', travouAlguma = false; const teclas = {}, mouse = { x:0, y:0, atirar:false, mirar:false };
let agachado = false, deitado = false, slot = 0, ultimaConta = 0, avisoT = 0, acertoT = 0, feridoT = 0; const setas = [];

// ---------- eventos da partida ----------
const nome = j => `<span class="t${j.time}">${j.nome}</span>`, arma = a => ARMAS[a]?.nome || { granada:'Granada', carga:'Carga' }[a];
const foco = () => p.eu.vivo ? p.eu : (modo === 'jogo' && p.vivos(0)[0]) || p.eu;
function aviso(t, s = '', d = 2) { $('#aviso').innerHTML = `<b>${t}</b>${s}`; avisoT = d; }
function avisar(t, d) {
  if (!p || modo !== 'jogo') return; const eu = p.eu, meu = d.j && d.j === foco(), pos = d.j && !meu ? d.j : null;
  switch (t) {
    case 'preparo': vis.novaRodada(); agachado = deitado = false; slot = 0; eu.ordem.slot = 0; $('#feed').innerHTML = ''; setas.length = 0; anunciar(); placar(); break;
    case 'valendo': som.tocar('valendo'); aviso(eu.time === p.atacante ? 'Invada!' : 'Defenda!', '', 1.2); break;
    case 'tiro': vis.tiro(d, foco()); som.tocar(d.arma, pos, meu ? 0.55 : 0.9); break;
    case 'quebrou': vis.quebrar(d.caidos, d.x, d.z); som.tocar('quebra', { x:(d.caidos[0].x0+d.caidos[0].x1)/2, z:(d.caidos[0].z0+d.caidos[0].z1)/2 }, 0.8); break;
    case 'explosao': vis.explosao(d); som.tocar('explosao', d); break;
    case 'dano':
      if (d.autor === eu && d.e !== eu) { acertoT = d.matou ? 0.4 : 0.2; $('#acerto').style.color = d.matou ? '#ff5a45' : d.cabeca ? '#ffc12e' : '#fff4dd'; som.tocar(d.matou ? 'matou' : d.cabeca ? 'cabeca' : 'acerto'); }
      if (d.e === eu) { feridoT = Math.min(1, feridoT+0.25+d.dano/90); som.tocar('ferido'); if (d.autor !== eu) setas.push({ de:d.autor, t:1.1 }); } break;
    case 'morte': { const l = document.createElement('div'); l.innerHTML = `${nome(d.autor)}<em>${arma(d.arma)}${d.cabeca ? ' na cabeça' : ''}</em>${nome(d.e)}`; $('#feed').append(l); if (d.e === eu) aviso('Eliminado', d.autor === eu ? 'pela própria explosão' : `por ${d.autor.nome}, com ${d.autor.vida} de vida`, 2.5); placar(); break; }
    case 'fimRodada': { const g = d.time === 0; aviso(g ? 'Rodada sua' : 'Rodada deles', d.motivo === 'tempo' ? 'O tempo acabou: ponto da defesa' : '', 2.8); som.tocar(g ? 'venceu' : 'perdeu'); placar(); break; }
    case 'final': terminar(d.venceu); break;
    case 'passo': som.tocar('passo', pos, d.j.correndo ? 1 : 0.35); break;
    case 'bipe': som.tocar('bipe', d.c); break; case 'quica': som.tocar('quica', d.g); break;
    default: som.tocar(t, pos, meu ? 0.6 : 1);
  }
}
function anunciar() { const a = p.eu.time === p.atacante; aviso(a ? 'Ataque' : 'Defesa', a ? 'Elimine todos antes do tempo acabar' : 'Resista até o tempo acabar', 3.5); }
function placar() { [0, 1].forEach(t => { $(t ? '#ladoB' : '#ladoA').innerHTML = `<span class="t${t}">${p.jogadores.filter(j => j.time === t).map(j => `<i class="${j.vivo ? '' : 'm'}"></i>`).join('')}</span><b class="t${t}">${p.placar[t]}</b>`; }); }

// ---------- telas ----------
const criar = () => { p = null; const q = new Partida({ ...cfg, avisar }); p = q; vis.montar(p); };
function comecar() { som.ligar(); criar(); modo = 'jogo'; slot = 0; agachado = deitado = false; $('#menu').hidden = $('#final').hidden = $('#pausa').hidden = true; $('#hud').hidden = false; $('#feed').innerHTML = ''; feridoT = 0; anunciar(); placar(); cartas(); travar(); }
function irMenu() { modo = 'menu'; criar(); $('#menu').hidden = false; $('#final').hidden = $('#pausa').hidden = $('#hud').hidden = true; }
function pausar() { if (modo !== 'jogo') return; modo = 'pausa'; $('#pausa').hidden = false; soltarTudo(); if (document.pointerLockElement) document.exitPointerLock(); $('#voltar').focus(); }
function voltar() { modo = 'jogo'; $('#pausa').hidden = true; travar(); }
function terminar(v) {
  modo = 'final'; soltarTudo(); if (document.pointerLockElement) document.exitPointerLock(); $('#hud').hidden = true; $('#final').hidden = false; $('#final h1').textContent = v ? 'Vitória' : 'Derrota'; $('#final .sub').textContent = `${p.placar[0]} a ${p.placar[1]} em ${MAPAS[p.mapaId].nome}`;
  $('#final table').innerHTML = '<tr><th>Jogador</th><th>Abates</th><th>Mortes</th><th>Dano</th><th>Precisão</th></tr>'+p.jogadores.map(j => `<tr><td class="t${j.time}">${j.nome}</td><td>${j.stats.abates}</td><td>${j.stats.mortes}</td><td>${j.stats.dano}</td><td>${j.stats.tiros ? Math.round(j.stats.acertos/j.stats.tiros*100) : 0}%</td></tr>`).join('');
}
async function travar() { document.activeElement?.blur(); try { await tela.requestPointerLock(); } catch { if (travouAlguma && modo === 'jogo') pausar(); } } // sem trava (ex.: navegador embutido) o mouse ainda mira
document.addEventListener('pointerlockchange', () => { if (document.pointerLockElement) travouAlguma = true; else pausar(); });

const opcoes = { porTime:[[1, '1x1', 'Você contra um bot'], [2, '2x2', 'Você e um parceiro']], mapa:Object.entries(MAPAS).map(([k, m]) => [k, m.nome, m.desc]), dificuldade:Object.entries(DIFICULDADES).map(([k, d]) => [k, d.nome, '']) };
for (const g of document.querySelectorAll('.grupo')) { const k = g.dataset.op, div = g.querySelector('div'); for (const [v, n, d] of opcoes[k]) { const b = document.createElement('button'); b.innerHTML = n+(d ? `<small>${d}</small>` : ''); const marca = () => { for (const x of div.children) { const s = x === b; x.classList.toggle('sel', s); x.setAttribute('aria-pressed', s); } }; b.onclick = () => { cfg[k] = v; salvar(); marca(); if (k !== 'dificuldade') criar(); }; div.append(b); if (cfg[k] === v) marca(); } }
for (const [id, fn] of [['sens', () => {}], ['fov', v => { vis.fov = v; }], ['vol', v => som.volume(v)]]) { const e = $('#'+id); e.value = cfg[id]; fn(cfg[id]); e.oninput = () => { cfg[id] = +e.value; fn(cfg[id]); salvar(); }; }
$('#jogar').onclick = $('#revanche').onclick = comecar; $('#voltar').onclick = voltar; $('#sair').onclick = $('#menuBt').onclick = irMenu;
function cartas() { $('#cartas').innerHTML = PRIMARIAS.map((a, i) => `<div class="${p.eu.primaria === a ? 'sel' : ''}">${i+1} ${ARMAS[a].nome}<small>${ARMAS[a].desc}</small></div>`).join(''); }

// ---------- controles ----------
function soltarTudo() { for (const k in teclas) teclas[k] = false; mouse.atirar = mouse.mirar = false; }
addEventListener('keydown', e => {
  if (modo !== 'jogo') return; if (['Tab', 'Space', 'KeyF', 'KeyG', 'KeyR', 'KeyC', 'KeyE', 'KeyQ', 'KeyS', 'KeyD'].includes(e.code)) e.preventDefault();
  if (e.code === 'Escape') { pausar(); return; } if (e.repeat) return; teclas[e.code] = true; const o = p.eu.ordem;
  if (e.code === 'KeyC') { agachado = deitado || !agachado; deitado = false; } if (e.code === 'KeyZ') { deitado = !deitado; agachado = false; } if (e.code === 'KeyR') o.recarregar = true; if (p.fase === 'jogo') { if (e.code === 'KeyG') o.granada = true; if (e.code === 'KeyF') o.carga = true; }
  const n = +e.code.replace('Digit', ''); if (n >= 1 && n <= 4) { if (p.fase === 'preparo') { cfg.primaria = PRIMARIAS[n-1]; salvar(); p.escolher(p.eu, cfg.primaria); cartas(); } else if (n < 4) slot = n-1; }
});
addEventListener('keyup', e => { teclas[e.code] = false; }); addEventListener('blur', () => { soltarTudo(); if (modo === 'jogo' && travouAlguma) pausar(); });
addEventListener('mousemove', e => {
  if (modo !== 'jogo' || !p.eu.vivo || p.eu.piloto) return; const a = p.arma(p.eu), s = 0.0022*cfg.sens*(1-(1-a.zoom)*p.eu.mira), dx = Math.max(-300, Math.min(300, e.movementX)), dy = Math.max(-300, Math.min(300, e.movementY));
  p.eu.yaw -= dx*s; p.eu.pitch = Math.max(-1.5, Math.min(1.5, p.eu.pitch-dy*s)); mouse.x += dx; mouse.y += dy;
});
tela.addEventListener('mousedown', e => { if (modo !== 'jogo') return; if (travouAlguma && !document.pointerLockElement) { travar(); return; } if (e.button === 0) mouse.atirar = true; if (e.button === 2) mouse.mirar = true; });
addEventListener('mouseup', e => { if (e.button === 0) mouse.atirar = false; if (e.button === 2) mouse.mirar = false; }); addEventListener('contextmenu', e => e.preventDefault());
addEventListener('wheel', e => { if (modo === 'jogo' && p.fase !== 'preparo') slot = (slot+(e.deltaY > 0 ? 1 : 2))%3; }, { passive:true });
function comandos() {
  const j = p.eu, o = j.ordem; if (j.piloto) return; const T = k => teclas[k] ? 1 : 0, f = T('KeyW')-T('KeyS'), l = T('KeyD')-T('KeyA'), s = Math.sin(j.yaw), c = Math.cos(j.yaw);
  o.wx = -s*f+c*l; o.wz = -c*f-s*l; o.pular = !!T('Space'); o.correr = !!(T('ShiftLeft') || T('ShiftRight')); if (o.pular || o.correr && f > 0) agachado = deitado = false; o.agachar = agachado; o.deitar = deitado; o.inclinar = T('KeyE')-T('KeyQ'); o.atirar = mouse.atirar; o.mirar = mouse.mirar; o.slot = slot;
}

// ---------- HUD ----------
const cache = {}; const por = (id, v, prop = 'textContent') => { if (cache[id+prop] !== v) { cache[id+prop] = v; $(id)[prop] = v; } };
function hud(dt) {
  const j = foco(), a = p.arma(j), s = Math.max(0, Math.ceil(p.relogio)); por('#relogio b', p.fase === 'fim' ? '–' : `${Math.floor(s/60)}:${String(s%60).padStart(2, '0')}`); por('#relogio span', p.fase === 'preparo' ? 'Preparo' : p.eu.time === p.atacante ? 'Ataque' : 'Defesa'); $('#relogio').classList.toggle('pouco', p.fase === 'jogo' && s <= 15);
  if (p.fase === 'preparo' && s <= 3 && s !== ultimaConta) som.tocar('conta'); ultimaConta = s;
  por('#vida b', String(j.vida)); $('#vida i').style.width = j.vida+'%'; $('#vida').classList.toggle('baixa', j.vida <= 35);
  por('#municao span', j.recarga ? 'Recarregando' : a.nome); por('#municao b', a.pente ? String(j.pentes[j.slot]) : ''); por('#municao small', a.pente ? ' / '+a.pente : '');
  por('#itens', `<div class="${j.cargas ? '' : 'z'}"><span>F</span> Carga ${j.cargas}</div><div class="${j.granadas ? '' : 'z'}"><span>G</span> Granada ${j.granadas}</div>`, 'innerHTML');
  $('#cartas').hidden = p.fase !== 'preparo'; $('#cartas').style.display = p.fase === 'preparo' ? '' : 'none';
  let dica = ''; if (!p.eu.vivo && j !== p.eu) dica = `Assistindo ${j.nome}`; else if (p.eu.vivo && p.fase === 'jogo') { const e = p.olhos(j), y = Math.cos(j.pitch), h = p.mundo.raio(e.x, e.y, e.z, -Math.sin(j.yaw)*y, Math.sin(j.pitch), -Math.cos(j.yaw)*y, 1.9); if (h.painel) dica = h.painel.tipo === 'tabua' && j.slot !== 2 ? '3 para usar a faca nas tábuas' : h.painel.tipo === 'gesso' && j.cargas ? 'F para colocar a carga' : ''; } por('#dica', dica);
  const lun = p.armaId(j) === 'sniper' && j.mira > 0.7 && j.vivo; $('#luneta').style.opacity = lun ? 1 : 0; const mm = $('#mirinha'), r = 3+p.espalhamento(j)*innerHeight/2/Math.tan(vis.cam.fov*Math.PI/360); mm.style.opacity = !j.vivo || lun || j.correndo ? 0 : j.mira > 0.6 && a.pente ? 0.55 : 1;
  const I = mm.children; I[0].style.transform = `translate(-1px,${-r-8}px)`; I[1].style.transform = `translate(-1px,${r}px)`; I[2].style.transform = `translate(${-r-5}px,-4px) rotate(90deg)`; I[3].style.transform = `translate(${r+3}px,-4px) rotate(90deg)`;
  acertoT = Math.max(0, acertoT-dt); $('#acerto').style.opacity = Math.min(1, acertoT*8); feridoT = Math.max(0, feridoT-dt*1.3); $('#ferido').style.opacity = feridoT*0.8+(p.eu.vivo && p.eu.vida <= 35 ? 0.25 : 0); avisoT -= dt; $('#aviso').style.opacity = avisoT > 0 ? 1 : 0;
  while (setas.length && setas[0].t <= 0) setas.shift(); $('#setas').innerHTML = setas.map(q => { q.t -= dt; const g = j.yaw-Math.atan2(j.x-q.de.x, j.z-q.de.z); return `<i style="transform:rotate(${g}rad) translateY(-130px);opacity:${Math.min(1, q.t*1.5)}"></i>`; }).join('');
}

// ---------- laço ----------
let antes = performance.now(), lento = 0, quadros = 0;
function passo(dt) { if (modo === 'jogo') { const n = Math.max(1, Math.ceil(dt*61)); for (let i = 0; i < n && modo === 'jogo'; i++) { comandos(); p.atualizar(dt/n); } } }
function desenhar(dt) { const f = foco(); som.ouvinte(f.x, f.y, f.z, f.yaw); vis.quadro(modo === 'pausa' ? 0 : dt, f, modo === 'menu' ? 'menu' : 'jogo', mouse); if (modo === 'jogo') hud(dt); }
function laco(agora) {
  requestAnimationFrame(laco); const real = (agora-antes)/1000, dt = Math.min(0.05, Math.max(0, real)); antes = agora; passo(dt); desenhar(dt);
  if (modo === 'jogo' && real < 0.2) { lento = lento*0.98+real*0.02; if (++quadros > 180 && lento > 1/42 && vis.qualidade > 0.7) { vis.qualidade *= 0.8; vis.redimensionar(); quadros = 0; } } // PC lento: baixa a resolução sozinho
}
irMenu(); document.fonts?.ready.then(() => { if (modo === 'menu') criar(); }); requestAnimationFrame(laco);
window.brecha = { get p() { return p; }, get modo() { return modo; }, vis, cfg, comecar, irMenu, passo, desenhar }; // para testes
