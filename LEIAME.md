# Brecha

FPS 3D de rodadas curtas (1x1 ou 2x2 contra bots), inspirado em Operação Um. Um time ataca, o outro defende, e os lados trocam a cada rodada. Vence quem fizer 4 pontos. Se o tempo acabar, ponto da defesa.

**Jogar:** dois cliques em `jogar.bat` (precisa do Node.js) e abra http://localhost:5173.

- `src/dados.js`: dano, vida, tempo de rodada, dificuldade dos bots
- `src/mapas.js`: paredes, portas, móveis e pontos de início
- `src/partida.js`, `src/mundo.js`, `src/bot.js`: regras, destruição e bots (não dependem da tela)
- `src/visual.js`, `src/som.js`, `src/main.js`: gráficos, som, controles e HUD
- `npm test`: confere recarga, deitar e carga, e bots jogam partidas inteiras
- `node testes/percepcao.js` e `node testes/ritmo.js`: medem se os bots enxergam o jogador e quanto dura cada rodada
