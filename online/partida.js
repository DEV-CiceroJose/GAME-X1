// As regras do jogo web (../src/partida.js, congelado) com as armas montadas no Arsenal.
import { Partida } from '../src/partida.js';
import { ARMAS } from '../src/dados.js';
import { montar } from './pecas.js';

export class PartidaOnline extends Partida {
  constructor(op) { // elenco[i].builds = { arma:{ encaixe:peça } }
    super(op);
    this.jogadores.forEach((j, i) => { j.armas = {}; for (const [id, b] of Object.entries(op.elenco?.[i]?.builds || {})) if (Object.keys(b).length) j.armas[id] = montar(id, b); this.encher(j); });
  }
  armaDe(j, id) { return j.armas?.[id] || ARMAS[id]; }
  arma(j) { return this.armaDe(j, this.armaId(j)); }
  encher(j) { j.pentes = [this.armaDe(j, j.primaria).pente, ARMAS.pistola.pente, 0]; }
  barulho(j, raio) { super.barulho(j, raio === 24 ? this.arma(j).barulho ?? 24 : raio); } // 24 é o tiro
  mexer(j, dt) { // a regra da web leva a mira ao olho sempre na mesma rapidez: parte de um valor que chega no ponto certo
    const a = this.arma(j), v = a.pontaria ?? 1;
    if (v !== 1) {
      const alvo = j.ordem.mirar && !j.recarga && a.zoom < 1 && this.fase !== 'preparo' ? 1 : 0, k = Math.min(1, dt*13), certo = j.mira+(alvo-j.mira)*Math.min(1, dt*13*v);
      if (k < 1) j.mira = (certo-alvo*k)/(1-k);
    }
    super.mexer(j, dt);
  }
}
