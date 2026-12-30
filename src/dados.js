// Números de balanceamento: mexa aqui para ajustar o jogo.
// cad = segundos entre tiros | mira = espalhamento mirando | perto/longe/min = queda de dano por distância
export const ARMAS = {
  rifle:   { nome:'Rifle',    desc:'Equilibrado',         auto:true,  dano:20, cabeca:2.2, cad:0.10,  pente:30, recarga:2.0, spread:0.030, mira:0.003, coice:0.012, perto:16, longe:34, min:0.7,  vel:1.0,  zoom:0.72, balas:1, alcance:9,  parede:18 },
  smg:     { nome:'SMG',      desc:'Rápida, de perto',    auto:true,  dano:15, cabeca:2.0, cad:0.068, pente:32, recarga:1.6, spread:0.034, mira:0.010, coice:0.008, perto:8,  longe:22, min:0.5,  vel:1.07, zoom:0.82, balas:1, alcance:6,  parede:13 },
  shotgun: { nome:'Escopeta', desc:'Abre buraco na parede',auto:false,dano:12, cabeca:1.3, cad:0.75,  pente:6,  recarga:2.2, spread:0.062, mira:0.045, coice:0.05,  perto:5,  longe:14, min:0.2,  vel:1.04, zoom:0.85, balas:9, alcance:3.5,parede:45 },
  sniper:  { nome:'Sniper',   desc:'Cabeça = eliminação', auto:false, dano:75, cabeca:2.0, cad:1.1,   pente:5,  recarga:2.5, spread:0.08,  mira:0,     coice:0.06,  perto:99, longe:100,min:1,    vel:0.95, zoom:0.35, balas:1, alcance:13, parede:60 },
  pistola: { nome:'Pistola',  desc:'Reserva',             auto:false, dano:26, cabeca:2.0, cad:0.16,  pente:12, recarga:1.2, spread:0.020, mira:0.005, coice:0.018, perto:12, longe:28, min:0.6,  vel:1.07, zoom:0.82, balas:1, alcance:8,  parede:15 },
  faca:    { nome:'Faca',     desc:'Quebra tábuas',       auto:true,  dano:60, cabeca:1.0, cad:0.5,   pente:0,  recarga:0,   spread:0,     mira:0,     coice:0,     perto:9,  longe:10, min:1,    vel:1.15, zoom:1,    balas:1, corpo:2.2, alcance:1.4, parede:25 },
};
export const PRIMARIAS = ['rifle', 'smg', 'shotgun', 'sniper'];
// reacao = segundos até notar | tabua = visão pelas frestas, fresta = até quantos metros | caca = chance do defensor ir atrás | vaza = atirar pela parede | memoria = quanto tempo lembra
export const DIFICULDADES = {
  facil:   { nome:'Fácil',   reacao:0.48, erro:0.085, giro:5,  rajada:0.30, pausa:0.65, cabeca:0.03, tabua:0.3, fresta:3, audicao:0.8, caca:0.2, vaza:0.1, memoria:5 },
  normal:  { nome:'Normal',  reacao:0.32, erro:0.052, giro:8,  rajada:0.45, pausa:0.38, cabeca:0.12, tabua:0.5, fresta:4, audicao:1, caca:0.45, vaza:0.45, memoria:8 },
  dificil: { nome:'Difícil', reacao:0.21, erro:0.034, giro:12, rajada:0.70, pausa:0.20, cabeca:0.28, tabua:0.8, fresta:6, audicao:1.25, caca:0.75, vaza:0.85, memoria:12 },
};
export const REGRAS = { vitorias:4, preparo:5, rodada:90, fim:3, vida:100, andar:4.5, correr:6.7, pulo:7.4, gravidade:22,
  granadas:1, granadaDano:100, granadaRaio:4.5, granadaFuro:1.1, cargas:2, cargaTempo:3.5, cargaDano:90, cargaRaio:3, cargaFuro:1.35 };
export const NOMES = ['Bica', 'Tonho', 'Jurema', 'Pixote', 'Zeca', 'Duda', 'Carcará'];
