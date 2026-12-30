// parede: [material, x0, z0, x1, z1, aberturas]   abertura: [posição ao longo da parede, tipo]
//   materiais: tijolo e metal não quebram; gesso quebra (tiro, faca, granada, carga)
//   aberturas: porta (livre), tabua (porta com tábuas), portao (largo com tábuas), janela (com tábuas), vao (janela livre)
// movel: [tipo, x, z, largura, profundidade, altura]
export const ALTURA = 3;
export const MAPAS = {
  casa: {
    nome:'Casa', desc:'Quartos apertados, muita parede fina', meiaX:18, meiaZ:19,
    tema:{ chao:'grama', ceu:'#bfe0ee', externo:'#c9694a', gesso:['#e9dfc8', '#dfe6d8', '#ecd9c6'], piso:'#b98a5c' },
    predio:[-9, -7, 9, 7],
    paredes: [
      ['tijolo', -9, 7, 9, 7, [[-6, 'janela'], [-2, 'tabua'], [5, 'janela']]],
      ['tijolo', -9, -7, 9, -7, [[-5.5, 'janela'], [1.5, 'tabua'], [7, 'janela']]],
      ['tijolo', -9, -7, -9, 1, [[-3.5, 'janela']]], ['gesso', -9, 1, -9, 5, []], ['tijolo', -9, 5, -9, 7, []],
      ['tijolo', 9, -7, 9, 7, [[2.5, 'tabua'], [-4, 'janela']]],
      ['gesso', -9, 0, 1, 0, [[-6, 'porta'], [-0.6, 'porta']]], ['gesso', 1, 0, 9, 0, [[6.5, 'porta']]],
      ['gesso', 1, 0, 1, 7, [[4.6, 'porta']]],
      ['gesso', -2.4, -7, -2.4, 0, [[-3.2, 'porta']]],
      ['gesso', 5, -7, 5, 0, [[-5, 'porta']]],
    ],
    moveis: [
      ['sofa', -7.6, 3.2, 1, 2.6, 0.85], ['mesa', -4.6, 3.4, 1.6, 1, 0.75], ['estante', -0.6, 1.9, 0.5, 1.6, 2],
      ['geladeira', 1.7, 0.7, 0.9, 0.9, 2], ['balcao', 5, 3.4, 2.6, 0.9, 1], ['balcao', 8.4, 6.1, 0.9, 1.4, 1],
      ['cama', -7.6, -5.4, 2.4, 1.8, 0.55], ['armario', -3, -0.9, 0.8, 1.4, 2.1], ['armario', -8.5, -1.6, 0.7, 1.4, 2.1],
      ['mesa', 2.2, -3.4, 1.4, 1.4, 0.75], ['estante', 4.6, -1.8, 0.5, 1.6, 2],
      ['balcao', 8.4, -2, 0.9, 1.8, 1], ['caixa', 5.7, -0.8, 0.9, 0.9, 0.9],
      ['carro', 6.5, 11.4, 4, 1.9, 1.4], ['caixa', -6.5, 11.5, 1.4, 1.4, 1.2], ['tronco', -11.8, 8.5, 0.7, 0.7, 5], ['tronco', 11.9, -6.5, 0.7, 0.7, 5],
      ['caixa', -4, -11.5, 1.6, 1.4, 1.2], ['mureta', 1, 14.6, 3, 0.4, 1.1], ['caixa', 14.6, -1, 1.4, 1.4, 1.2], ['caixa', -14.6, 5, 1.4, 1.4, 1.2], ['tronco', 13.5, 14, 0.7, 0.7, 5], ['caixa', 1.5, -14.6, 1.4, 1.4, 1.2], ['mureta', 5, -11, 3, 0.4, 1.1], ['mureta', -11.8, -1, 0.4, 3, 1.1], ['mureta', 11.8, 6, 0.4, 2.6, 1.1], ['tronco', -11.5, -10.5, 0.7, 0.7, 5],
    ],
    ataque: [[[-1, 17.6], [1.5, 17.6]], [[-1, -17.6], [2, -17.6]], [[16.8, 1.5], [16.8, 3.6]], [[-16.8, -1], [-16.8, 1.5]]],
    defesa: [[[-6, -2.8], [7, 1.6]], [[3.2, 5.6], [-0.8, -5]], [[-3, 5.8], [7.4, -5.4]]],
    postos: [[-6, -3], [-4, 1.4], [-1, -4.5], [3.4, 5.5], [7, 1.5], [6.6, -3], [3.6, -5.8], [-6.5, 5.6], [2.6, -1.2]],
  },
  deposito: {
    nome:'Depósito', desc:'Galpão aberto de um lado, salas do outro', meiaX:19, meiaZ:18,
    tema:{ chao:'asfalto', ceu:'#f2d6b3', externo:'#5f7f86', gesso:['#dfe3dc', '#d2dcdf', '#e6dfcf'], piso:'#a7a49a' },
    predio:[-10, -6.5, 10, 6.5],
    paredes: [
      ['metal', -10, 6.5, 10, 6.5, [[-5.5, 'portao'], [5.5, 'tabua']]],
      ['metal', -10, -6.5, 10, -6.5, [[-7, 'tabua'], [4.2, 'janela'], [8, 'janela']]],
      ['metal', -10, -6.5, -10, -1.5, []], ['gesso', -10, -1.5, -10, 2.5, []], ['metal', -10, 2.5, -10, 6.5, []],
      ['metal', 10, -6.5, 10, 6.5, [[-3.4, 'tabua'], [3.4, 'janela']]],
      ['gesso', 0.5, -6.5, 0.5, 6.5, [[-4.4, 'porta'], [0.2, 'vao'], [4, 'porta']]],
      ['gesso', 0.5, 0.8, 10, 0.8, [[3, 'porta'], [8.2, 'porta']]],
      ['gesso', 5.8, -6.5, 5.8, 0.8, [[-1.6, 'porta']]],
    ],
    moveis: [
      ['prateleira', -3.4, 1.6, 0.8, 4, 2.4], ['prateleira', -6.6, -2, 0.8, 4, 2.4], ['caixa', -2, -4.2, 1.5, 1.5, 1.3], ['caixa', -8.8, 4.2, 1.5, 1.5, 1.3],
      ['caixa', -3.2, -1.7, 1.1, 1.1, 1.1], ['caixa', -9, -5.2, 1, 1, 1], ['mesa', 3, -3.4, 1.8, 1, 0.75], ['armario', 5.3, -5.4, 0.6, 1.6, 2.1],
      ['mesa', 8, -5, 1.6, 0.9, 0.75], ['estante', 9.5, -0.4, 0.5, 1.6, 2], ['balcao', 5.6, 3.5, 2.4, 0.9, 1], ['armario', 1.1, 1.9, 0.6, 1.4, 2.1], ['sofa', 9.3, 5, 0.9, 2, 0.85],
      ['carro', -11, 10.4, 1.9, 4, 1.4], ['container', 9, 10.4, 5, 2, 2.4], ['caixa', 0.5, 10, 1.5, 1.5, 1.3], ['caixa', -3, -10, 1.6, 1.4, 1.2], ['container', -5, 14.4, 5, 2, 2.4], ['caixa', 3.5, 14, 1.4, 1.4, 1.2], ['caixa', -7, -13.6, 1.4, 1.4, 1.2], ['container', 15.4, -7, 2, 5, 2.4], ['caixa', -15.6, 0.5, 1.4, 1.4, 1.2], ['container', 6, -10.6, 5, 2, 2.4], ['mureta', 13, 1.4, 0.4, 3, 1.1], ['mureta', -12.6, -4, 0.4, 3, 1.1],
    ],
    ataque: [[[-4, 16.6], [-1.5, 16.6]], [[-6, -16.6], [-3, -16.6]], [[17.8, -3], [17.8, -5]], [[-17.8, 2], [-17.8, 4]]],
    defesa: [[[3, -5.4], [-4.6, -3]], [[7.6, 2.2], [-8, 1]], [[7.4, -2.8], [-1, 5]]],
    postos: [[-1, 0], [-8, 0.5], [-4.8, -4.6], [3, -1], [7.5, -3], [2.5, 5.4], [7.6, 2.2], [-1.5, 5.2]],
  },
};
