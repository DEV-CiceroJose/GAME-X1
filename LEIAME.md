# Brecha

FPS 3D de rodadas curtas (1x1 ou 2x2, contra bots ou online), inspirado em Operação Um. Um time ataca, o outro defende, e os lados trocam a cada rodada. Vence quem fizer 4 pontos. Se o tempo acabar, ponto da defesa.

## Jogar

Precisa do [Node.js](https://nodejs.org) 20 ou mais novo.

- **Só neste computador:** dois cliques em `jogar.bat`.
- **Com amigos na mesma rede:** dois cliques em `jogar-rede.bat`. A janela mostra o endereço que os outros abrem no navegador. Se o Windows perguntar, permita o acesso em redes privadas.
- **Pela internet:** o servidor precisa ficar hospedado em algum lugar que aceite Node.js e WebSocket. Comando `npm start`, com a variável `HOST=0.0.0.0` (a porta vem de `PORT`).

No menu, em **Online**: *Partida rápida* junta quem estiver procurando. *Criar sala* gera um código de 4 letras para os amigos, e bots podem ocupar as vagas. Quem cair tem o lugar guardado por um bot e volta sozinho.

**No celular ou tablet:** abra o mesmo endereço no navegador, com a tela deitada. Os botões aparecem sozinhos, e dá para jogar na mesma sala de quem está no PC. No iPhone, *Compartilhar > Adicionar à Tela de Início* deixa em tela cheia.

## Código

- `src/dados.js`: dano, vida, tempo de rodada, dificuldade dos bots
- `src/mapas.js`: paredes, portas, móveis e pontos de início
- `src/partida.js`, `src/mundo.js`, `src/bot.js`: regras, destruição e bots (rodam no navegador e no servidor)
- `src/visual.js`: cena, luz, efeitos e câmera. `src/modelos.js`: armas, mãos, soldados e móveis
- `src/materiais.js`, `src/texturas.js`: tijolo, madeira, grama e céu, calculados em segundo plano (nenhuma imagem é baixada). Celular e PC fraco usam uma versão mais leve
- `src/som.js`, `src/main.js`: som, controles, menu e HUD
- `src/toque.js`: alavanca, mira e botões do celular
- `salas.js`: salas e partidas online. O servidor decide movimento, dano e destruição
- `src/rede.js`, `src/protocolo.js`: previsão do próprio movimento, suavização dos outros e formato das mensagens

Limite conhecido: o servidor manda a posição de todos, então um navegador adulterado poderia mostrar inimigos atrás da parede.

## Testes

- `npm test`: recarga, deitar e carga, online com atraso simulado, e bots jogando partidas inteiras
- `node testes/percepcao.js` e `node testes/ritmo.js`: medem se os bots enxergam o jogador e quanto dura cada rodada
