// Controles de toque: alavanca do lado esquerdo, mira do lado direito e botões. No PC fica desligado.
const $ = s => document.querySelector(s), raiz = document.body.classList, ALCANCE = 50;
export const grosso = matchMedia('(hover:none) and (pointer:coarse)').matches;
export const toque = { ativo:false, x:0, y:0, correr:false, pular:false, atirar:false, mirar:false, inclinar:0 };
let g; // ganchos dados pelo jogo: jogando(), olhar(dx, dy), acao(nome), pausar(), aoTocar()

export function usarToque(v) { if (toque.ativo === v) return; toque.ativo = v; raiz.toggle('toque', v); soltarToque(); }
export function soltarToque() {
  Object.assign(toque, { x:0, y:0, correr:false, pular:false, atirar:false, mirar:false, inclinar:0 }); dedos.clear(); alavanca = null;
  $('#alavanca').classList.remove('on', 'corre'); $('#alavanca i').style.transform = ''; for (const b of document.querySelectorAll('#toques .on')) b.classList.remove('on');
}
const dedos = new Map(); let alavanca = null; // cada dedo guarda o que está fazendo

function moverAlavanca(e) {
  let dx = e.clientX-alavanca.x, dy = e.clientY-alavanca.y; const d = Math.hypot(dx, dy), k = d > ALCANCE ? ALCANCE/d : 1; dx *= k; dy *= k;
  $('#alavanca i').style.transform = `translate(${dx}px,${dy}px)`; const f = Math.min(1, d/ALCANCE), q = f < 0.16 ? 0 : 1; toque.x = dx/ALCANCE*q; toque.y = -dy/ALCANCE*q;
  toque.correr = d > ALCANCE*1.2 && toque.y > 0.72; $('#alavanca').classList.toggle('corre', toque.correr);
}
function pegar(e) { e.preventDefault(); e.stopPropagation(); if (e.pointerType === 'touch') usarToque(true); g.aoTocar(); try { e.currentTarget.setPointerCapture(e.pointerId); } catch {} return g.jogando(); }

export function ligarToque(ganchos) {
  g = ganchos; const area = $('#olhar');
  addEventListener('pointerdown', e => { if (e.pointerType === 'touch') { usarToque(true); g.aoTocar(); } }, true);
  area.addEventListener('pointerdown', e => {
    if (!pegar(e)) return;
    if (e.clientX < innerWidth*0.42 && !alavanca) { alavanca = { id:e.pointerId, x:e.clientX, y:e.clientY }; dedos.set(e.pointerId, 'andar'); const a = $('#alavanca'); a.style.left = e.clientX+'px'; a.style.top = e.clientY+'px'; a.classList.add('on'); }
    else dedos.set(e.pointerId, { x:e.clientX, y:e.clientY });
  });
  const mover = e => { const d = dedos.get(e.pointerId); if (!d) return; if (d === 'andar') { moverAlavanca(e); return; } g.olhar(e.clientX-d.x, e.clientY-d.y); d.x = e.clientX; d.y = e.clientY; };
  const soltar = e => {
    const d = dedos.get(e.pointerId); if (!d) return; dedos.delete(e.pointerId);
    if (d === 'andar') { alavanca = null; Object.assign(toque, { x:0, y:0, correr:false }); const a = $('#alavanca'); a.classList.remove('on', 'corre'); a.style.left = a.style.top = ''; $('#alavanca i').style.transform = ''; }
    if (d.segura) { toque[d.segura] = false; d.b.classList.remove('on'); }
  };
  addEventListener('pointermove', mover); addEventListener('pointerup', soltar); addEventListener('pointercancel', soltar);
  for (const b of document.querySelectorAll('#toques button')) b.addEventListener('pointerdown', e => {
    if (!pegar(e)) return; const a = b.dataset.a;
    if (a === 'atirar' || a === 'pular') { toque[a] = true; b.classList.add('on'); dedos.set(e.pointerId, { x:e.clientX, y:e.clientY, segura:a, b }); } // dá para arrastar e mirar com o dedo no botão
    else if (a === 'mirar') { toque.mirar = !toque.mirar; }
    else if (a === 'esq' || a === 'dir') { const l = a === 'esq' ? -1 : 1; toque.inclinar = toque.inclinar === l ? 0 : l; }
    else g.acao(a);
  });
  usarToque(grosso);
}

// botões acesos e contadores seguem o estado do jogo
let ultimo = '';
export function pintarToque(e) {
  const chave = JSON.stringify([e, toque.mirar, toque.inclinar]); if (chave === ultimo) return; ultimo = chave; const B = a => $(`#toques [data-a=${a}]`), on = (a, v) => { B(a).classList.toggle('on', !!v); B(a).setAttribute('aria-pressed', !!v); };
  $('#toques').classList.toggle('preparo', e.preparo); on('mirar', toque.mirar); on('esq', toque.inclinar < 0); on('dir', toque.inclinar > 0); on('agachar', e.agachado); on('deitar', e.deitado); ['arma1', 'arma2', 'arma3'].forEach((a, i) => on(a, e.slot === i)); B('arma1').textContent = e.primaria;
  B('carga').innerHTML = `Carga<b>${e.cargas}</b>`; B('granada').innerHTML = `Granada<b>${e.granadas}</b>`; B('carga').classList.toggle('z', !e.cargas); B('granada').classList.toggle('z', !e.granadas); B('carga').classList.toggle('chama', e.podeCarga); B('mirar').classList.toggle('z', !e.zoom); B('recarregar').classList.toggle('z', !e.pente); B('arma3').classList.toggle('chama', e.querFaca);
}

// tela cheia deitada (o iPhone não deixa: lá aparece o aviso para virar o celular)
let cheia = false;
export async function telaCheia() {
  if (!toque.ativo || document.fullscreenElement) return; try { await document.documentElement.requestFullscreen({ navigationUI:'hide' }); cheia = true; } catch { return; } try { await screen.orientation.lock('landscape'); } catch {}
}
document.addEventListener('fullscreenchange', () => { if (!document.fullscreenElement && cheia) { cheia = false; g.pausar(); } });
export const emPe = () => toque.ativo && innerHeight > innerWidth;
