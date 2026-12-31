// Contas de convidado, nível e peças liberadas. Onde ficam guardadas: guarda.js.
import { createHash, randomBytes, randomUUID, timingSafeEqual } from 'node:crypto';
import { TODAS } from './pecas.js';

// ---- progresso: mexa aqui para acelerar ou frear ----
const FICHAS_INICIAIS = 3;                       // cada nível novo dá mais uma; uma ficha libera uma peça à escolha
const custo = n => 100+20*(n-1);                 // XP para sair do nível n
const PONTOS = { jogou:60, venceu:60, abate:10 };
const CONTRA_BOTS = { facil:0.4, normal:0.6, dificil:0.8 }; // contra gente vale 1

export function nivelDe(xp) { let n = 1; while (xp >= custo(n)) xp -= custo(n++); return { nivel:n, sobra:xp, custo:custo(n) }; }
export function premio({ venceu, abates, contraBots, dificuldade }) {
  const k = contraBots ? CONTRA_BOTS[dificuldade] : 1, p = [['Partida completa', PONTOS.jogou], ...(venceu ? [['Vitória', PONTOS.venceu]] : []), ...(abates ? [[abates === 1 ? '1 abate' : `${abates} abates`, abates*PONTOS.abate]] : [])].map(([n, v]) => [n, Math.round(v*k)]);
  return { partes:p, total:p.reduce((a, b) => a+b[1], 0) };
}
export const limparNome = n => String(n ?? '').replace(/[^\p{L}\p{N} _.-]/gu, '').trim().slice(0, 14) || 'Jogador';
const resumo = c => createHash('sha256').update(c).digest();

export class Contas {
  constructor(guarda) { this.guarda = guarda; this.mapa = new Map(); this.sujas = new Set(); this.lendo = new Map(); this.fila = Promise.resolve(); this.relogio = setInterval(() => this.gravar(), 3000); this.relogio.unref(); }
  gravar() { return this.fila = this.fila.then(async () => { const l = [...this.sujas]; if (!l.length) return; this.sujas.clear(); try { await this.guarda.gravar(l); } catch (e) { l.forEach(c => this.sujas.add(c)); console.error('não gravei as contas, tento de novo:', e.message); } }); } // uma gravação por vez
  async fechar() { clearInterval(this.relogio); await this.gravar(); await this.guarda.fechar?.(); }
  criar(nome) { const chave = randomBytes(24).toString('hex'), c = { id:randomUUID(), chave:resumo(chave).toString('hex'), nome:limparNome(nome), xp:0, pecas:[], partidas:0, vitorias:0, desde:Date.now() }; this.mapa.set(c.id, c); this.sujas.add(c); return [c, chave]; }
  async abrir(id, chave) { // null: conta desconhecida ou chave errada. Banco fora do ar dá erro, para ninguém perder a conta achando que ela não existe
    if (typeof id !== 'string' || typeof chave !== 'string' || !id || id.length > 64) return null;
    if (!this.mapa.has(id)) { if (!this.lendo.has(id)) this.lendo.set(id, this.guarda.ler(id).then(c => { if (c && !this.mapa.has(id)) this.mapa.set(id, c); }).finally(() => this.lendo.delete(id))); await this.lendo.get(id); }
    const c = this.mapa.get(id); return c && timingSafeEqual(resumo(chave), Buffer.from(c.chave, 'hex')) ? c : null;
  }
  renomear(c, nome) { const n = limparNome(nome); if (n !== c.nome) { c.nome = n; this.sujas.add(c); } }
  fichas(c) { return Math.max(0, FICHAS_INICIAIS+nivelDe(c.xp).nivel-1-c.pecas.length); }
  liberar(c, peca) {
    if (!TODAS.includes(peca)) return 'Essa peça não existe.'; if (c.pecas.includes(peca)) return null; if (!this.fichas(c)) return 'Você não tem fichas. Suba de nível para ganhar mais.';
    c.pecas.push(peca); this.sujas.add(c); return null;
  }
  premiar(c, p, venceu) { c.xp += p.total; c.partidas++; if (venceu) c.vitorias++; this.sujas.add(c); }
  ver(c) { return { id:c.id, nome:c.nome, xp:c.xp, ...nivelDe(c.xp), fichas:this.fichas(c), pecas:c.pecas, partidas:c.partidas, vitorias:c.vitorias }; }
}
