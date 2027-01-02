# Brecha no Godot

Versão nova do jogo, feita no Godot 4.8 para virar APK. A versão web (pasta de cima) continua no ar e não recebe novidades.

Para jogar no PC: `jogar-godot.bat`, na pasta de cima. Para testar o online neste PC: `testar-online.bat` abre o servidor e dois jogos, cada um com uma conta só de teste (a da internet fica intacta).

| Pasta | O que tem |
|---|---|
| `scripts/partida.gd`, `bot.gd`, `mundo.gd`, `jogador.gd`, `arma.gd` | Regras, bots e caminhos. Dão exatamente o mesmo resultado do jogo web |
| `scripts/visual.gd`, `boneco.gd`, `materiais.gd`, `shaders/` | Cena, efeitos, câmera e arma em primeira pessoa |
| `scripts/hud.gd`, `menu.gd`, `estilo.gd`, `som.gd` | Tela, toque, menus e sons |
| `scripts/acessorios.gd`, `modelo_arma.gd`, `bancada.gd` | Arsenal: contas das peças, arma montada em 3D e a tela |
| `scripts/rede.gd`, `replica.gd` | Online: conexão e conta de convidado; partida vista daqui, com previsão do próprio movimento |
| `../online/` | Servidor do online (Node): `servidor`, `salas`, `partida` (regras de `../src` com as armas montadas), `contas` (XP, níveis e fichas), `guarda` (arquivo neste PC ou banco MongoDB, pela variável secreta `BANCO`), `pecas`. Mudou a conversa entre jogo e servidor? Suba `VERSAO` nos dois lados |
| `scripts/principal.gd` | Junta tudo e recebe os comandos |
| `icones/` | Ícones, silhuetas e fotos dos mapas. Saem de `ferramentas/svg` e dos modelos com `ferramentas/icones.gd`; licenças em `icones/LICENCAS.md` |
| `dados/acessorios.json` | Peças e seus efeitos em %. Este é escrito à mão; os desenhos ficam em `ferramentas/armas.mjs` |
| `dados/` (o resto), `texturas/`, `modelos/`, `sons/` | Gerados por `node ferramentas/exportar.mjs`. Não edite à mão |
| `testes/` | Regras: `paridade` e `bots` (iguais às do web), `simular` (partidas inteiras), `percepcao` (o bot enxerga?), `equilibrio` (uma build ganha demais?). Telas: `controles`, `rodadas`, `arsenal`, `fotos`, `fotos_arsenal`, `fotos_partida`, `fotos_online`. Peso: `perfil`, `custo`, `travadas`. Online: `node online/testes/regras.mjs` (contas, salas, trapaça) e `node online/testes/godot.mjs` (dois jogos com atraso, queda e volta; com `BRECHA_SERVIDOR=wss://...`, partidas inteiras no servidor da internet). O começo de cada arquivo diz como rodar |

Etapas: 1 treino na Casa (pronta), 2 bots e rodadas (pronta), 3 Arsenal com acessórios (pronta), 4 online e contas (no Render, serviço `brecha-online`, com as contas no MongoDB), 5 APK (`gerar-apk.sh`, na pasta de cima, gera `saida/brecha.apk`; falta aprovar no celular).
