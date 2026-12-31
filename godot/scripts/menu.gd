class_name Menu
extends Control
## Menu, pausa, ajustes e lista de controles: um painel à esquerda com a borda quebrada, como na versão web.

signal jogar
signal continuar
signal recomecar
signal sair
signal revanche
signal pronto ## voltar para a sala depois da partida online
signal mudou(chave: String)

var cfg: Dictionary
var p: Partida
var rede: Rede
var recado := "" ## último aviso do servidor
var premio := {} ## XP da partida online que acabou
var pagina := ""
var volta := "menu"
var _coluna := VBoxContainer.new()
var _rolagem := ScrollContainer.new()
var _bancada := Bancada.new()
var _encaixe := "mira"
var _previa := "" ## peça bloqueada em exibição no Arsenal
var _codigo := ""
var _estava := false
const DENTES := [0.0, 18.0, 34.0, 4.0, 24.0, 42.0, 12.0, 0.0, 30.0, 10.0]

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_rolagem)
	_coluna.size_flags_horizontal = SIZE_EXPAND_FILL
	_coluna.size_flags_vertical = SIZE_EXPAND_FILL
	_coluna.add_theme_constant_override("separation", 10)
	_rolagem.add_child(_coluna)
	_bancada.visible = false
	_bancada.escolheu.connect(_encaixar)
	_bancada.liberar.connect(func(): rede.enviar({ "t":"liberar", "peca":"%s/%s" % [_encaixe, _previa] }))
	add_child(_bancada)
	resized.connect(_ajeitar)

func largura() -> float:
	return borda_segura().x+540

func borda_segura() -> Vector2: ## recuo por causa do furo da câmera e dos cantos do celular
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var s := DisplayServer.get_display_safe_area()
	var t := DisplayServer.screen_get_size()
	var e := size.x/maxf(1, t.x)
	return Vector2(s.position.x*e, (t.x-s.end.x)*e)

func _ajeitar() -> void:
	_rolagem.position = Vector2(borda_segura().x+42, 28)
	_rolagem.size = Vector2(456, size.y-56)
	var x := largura()+72
	_bancada.position = Vector2(x, 24)
	_bancada.size = Vector2(size.x-x-28-borda_segura().y, size.y-48)
	queue_redraw()

func _draw() -> void:
	if pagina == "arsenal":
		draw_rect(Rect2(Vector2.ZERO, size), Bancada.FUNDO)
	elif pagina != "menu":
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.08, 0.1, 0.45))
	var n := DENTES.size()
	var h := size.y/n
	for i in n:
		var x: float = largura()+DENTES[i]
		draw_rect(Rect2(x, i*h, 14, h+1), Estilo.BORDA)
		draw_rect(Rect2(0, i*h, x, h+1), Estilo.TINTA)

func mostrar(qual: String) -> void:
	if qual in ["menu", "pausa", "bots", "online", "sala"]:
		volta = qual
	if qual != "arsenal":
		_previa = ""
	if qual != pagina and pagina in ["online", "sala"]:
		recado = ""
	pagina = qual
	visible = qual != ""
	_bancada.visible = qual == "arsenal"
	get_viewport().disable_3d = _bancada.visible # o jogo atrás fica coberto: não precisa ser desenhado
	if not visible:
		return
	for c in _coluna.get_children():
		c.queue_free()
		_coluna.remove_child(c)
	call("_"+qual)
	_rolagem.scroll_vertical = 0
	_ajeitar()

func _menu() -> void:
	_coluna.add_child(Estilo.texto("Brecha", 84, Estilo.AMARELO, Estilo.titulo))
	_conta()
	_espaco(0, true)
	_coluna.add_child(Estilo.botao("Jogar online", func(): mostrar("online"), true))
	_coluna.add_child(Estilo.botao("Contra bots", func(): mostrar("bots")))
	_botao_arsenal(_coluna)
	_espaco(8)
	_rodape()

func _conta() -> void: # nome, nível e quanto falta para o próximo
	var c := rede.conta
	if not c.has("id"):
		_coluna.add_child(Estilo.texto("Jogue online para ganhar níveis e liberar peças para as armas.", 22))
		return
	var l := HBoxContainer.new()
	var n := Estilo.texto(c.nome, 26, Estilo.CREME, Estilo.titulo)
	n.size_flags_horizontal = SIZE_EXPAND_FILL
	l.add_child(n)
	l.add_child(_curto("Nível %d" % c.nivel, 24, Estilo.AMARELO))
	_coluna.add_child(l)
	_nivel()
	if c.fichas and c.pecas.size() < Acessorios.total():
		_coluna.add_child(Estilo.texto(_fichas()+" no Arsenal", 21, Estilo.AMARELO))

func _fichas() -> String:
	var n: int = rede.conta.fichas
	return "Você tem 1 peça para liberar" if n == 1 else "Você tem %d peças para liberar" % n

func _nivel(frase := true) -> void:
	var c := rede.conta
	var b := ProgressBar.new()
	b.max_value = c.custo
	b.value = c.sobra
	b.show_percentage = false
	b.custom_minimum_size.y = 10
	var fundo := Estilo.caixa(Estilo.TINTA2)
	var cheio := Estilo.caixa(Estilo.AMARELO)
	for s in [fundo, cheio]:
		s.content_margin_top = 0
		s.content_margin_bottom = 0
	b.add_theme_stylebox_override("background", fundo)
	b.add_theme_stylebox_override("fill", cheio)
	_coluna.add_child(b)
	if frase:
		_coluna.add_child(Estilo.texto("%d de %d XP para o nível %d" % [c.sobra, c.custo, c.nivel+1], 20, Estilo.APAGADO))

func _curto(t: String, tam: int, cor := Estilo.CREME, fonte: Font = Estilo.forte) -> Label: # texto que não quebra linha
	var l := Estilo.texto(t, tam, cor, fonte)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l

func _campo(texto: String, dica: String, maximo: int, mudar: Callable, enviar: Callable) -> LineEdit:
	var e := LineEdit.new()
	e.text = texto
	e.placeholder_text = dica
	e.max_length = maximo
	e.custom_minimum_size.y = 52
	e.size_flags_horizontal = SIZE_EXPAND_FILL
	e.add_theme_font_override("font", Estilo.forte)
	e.add_theme_font_size_override("font_size", 25)
	e.add_theme_color_override("font_color", Estilo.CREME)
	e.add_theme_color_override("font_placeholder_color", Estilo.APAGADO)
	var s := Estilo.caixa(Estilo.TINTA2)
	s.set_border_width_all(2)
	s.border_color = Color(Estilo.BORDA, 0.5)
	e.add_theme_stylebox_override("normal", s)
	var f: StyleBoxFlat = s.duplicate()
	f.border_color = Estilo.AMARELO
	e.add_theme_stylebox_override("focus", f)
	e.text_changed.connect(mudar)
	e.text_submitted.connect(func(_t): enviar.call())
	return e

func _aviso_rede() -> void:
	if recado:
		_coluna.add_child(Estilo.texto(recado, 22, Color("#ff9486"), Estilo.forte))

# ---------- online ----------
func rede_mudou() -> void: ## conta, sala ou conexão mudou
	match pagina:
		"online", "criar":
			if rede.sala:
				mostrar("sala")
			elif rede.ligado != _estava or recado:
				mostrar(pagina)
		"sala":
			mostrar("sala" if rede.sala else "online")
		"arsenal":
			if _previa and "%s/%s" % [_encaixe, _previa] in rede.conta.pecas: # acabou de liberar: já entra na arma
				_encaixar(_encaixe, _previa)
			else:
				mostrar("arsenal")
		"menu":
			mostrar("menu")
	_estava = rede.ligado

func _online() -> void:
	_estava = rede.ligado
	_coluna.add_child(Estilo.texto("Online", 56, Estilo.AMARELO, Estilo.titulo))
	if not rede.ligado:
		_aviso_rede()
		if rede.velho:
			if not recado:
				_coluna.add_child(Estilo.texto(rede.velho, 24))
		elif not rede.parado():
			_coluna.add_child(Estilo.texto("Conectando ao servidor. Se ninguém jogou há pouco, ele leva até 1 minuto para acordar. Contra bots você joga mesmo sem internet.", 24))
		_espaco(0, true)
		if not rede.velho:
			_coluna.add_child(Estilo.botao("Tentar de novo", func(): recado = ""; rede.tentar_ja(); mostrar.call_deferred("online")))
		_coluna.add_child(Estilo.botao("Voltar", func(): mostrar("menu"), true))
		return
	_coluna.add_child(_curto("Seu nome", 22, Estilo.APAGADO))
	var nome := [rede.conta.nome]
	var guarda := func(): # manda uma vez, quando a pessoa termina de escrever
		var t: String = nome[0].strip_edges()
		if t and t != rede.conta.nome:
			rede.nome(t)
	var e := _campo(nome[0], "Como quer ser chamado", 14, func(t): nome[0] = t, guarda)
	e.name = "nome"
	e.focus_exited.connect(guarda)
	_coluna.add_child(e)
	_espaco(4)
	_coluna.add_child(_curto("Partida rápida", 22, Estilo.APAGADO))
	var l := HBoxContainer.new()
	for t: int in [1, 2]:
		var b := Estilo.botao("%dx%d" % [t, t], func():
			guarda.call()
			_entrar({ "modo":"rapida", "porTime":t, "mapa":Dados.mapas.keys().pick_random() }), true)
		b.name = "rapida%d" % t
		l.add_child(b)
	_coluna.add_child(l)
	_espaco(4)
	_coluna.add_child(_curto("Jogar com amigos", 22, Estilo.APAGADO))
	_coluna.add_child(Estilo.botao("Criar sala", func(): guarda.call(); mostrar("criar")))
	var k := HBoxContainer.new()
	var entra := func():
		guarda.call()
		_entrar({ "modo":"codigo", "codigo":_codigo.strip_edges().to_upper() })
	var c := _campo(_codigo, "Código da sala", 4, func(t): _codigo = t, entra)
	c.name = "codigo"
	k.add_child(c)
	var b := Estilo.botao("Entrar", entra)
	b.size_flags_stretch_ratio = 0.6
	k.add_child(b)
	_coluna.add_child(k)
	_aviso_rede()
	_espaco(0, true)
	_coluna.add_child(Estilo.botao("Voltar", func(): mostrar("menu")))

func _entrar(m: Dictionary) -> void:
	recado = ""
	rede.entrar(m)

func _criar() -> void:
	_estava = rede.ligado
	_coluna.add_child(Estilo.texto("Criar sala", 56, Estilo.AMARELO, Estilo.titulo))
	_coluna.add_child(Estilo.texto("Você recebe um código para passar aos amigos. Bots ocupam as vagas que sobrarem.", 22))
	_escolha("Tamanho", ["1x1", "2x2"], [1, 2], "sala_tam")
	var ids: Array = Dados.mapas.keys()
	_escolha("Mapa", ids.map(func(i): return Dados.mapas[i].nome), ids, "mapa")
	var ns: Array = Dados.dificuldades.keys()
	_escolha("Bots", ns.map(func(i): return Dados.dificuldades[i].nome), ns, "dificuldade", 3)
	_aviso_rede()
	_espaco(0, true)
	_coluna.add_child(Estilo.botao("Criar", func(): _entrar({ "modo":"criar", "porTime":cfg.sala_tam, "mapa":cfg.mapa, "dificuldade":cfg.dificuldade }), true))
	_coluna.add_child(Estilo.botao("Voltar", func(): mostrar("online")))

func _sala() -> void:
	var s := rede.sala
	if not s:
		_online()
		return
	var P := int(s.porTime)
	var gente: Array = s.jogadores
	if s.publica:
		_coluna.add_child(Estilo.texto("Procurando partida", 46, Estilo.AMARELO, Estilo.titulo))
		_coluna.add_child(Estilo.texto("%d de %d jogadores em %s. Começa sozinha quando encher." % [gente.size(), P*2, Dados.mapas[s.mapa].nome], 22))
	else:
		var l := HBoxContainer.new()
		l.add_child(_curto(s.codigo, 72, Estilo.AMARELO, Estilo.titulo))
		var b := Estilo.botao("Copiar", func(): pass)
		b.pressed.connect(func():
			DisplayServer.clipboard_set(s.codigo)
			b.text = "Copiado")
		b.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_END
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		b.custom_minimum_size.x = 130
		l.add_child(b)
		_coluna.add_child(l)
		_coluna.add_child(Estilo.texto("Passe o código para os amigos. %dx%d em %s." % [P, P, Dados.mapas[s.mapa].nome], 22))
	var ts := HBoxContainer.new()
	ts.add_theme_constant_override("separation", 16)
	for t in 2:
		var c := VBoxContainer.new()
		c.size_flags_horizontal = SIZE_EXPAND_FILL
		c.add_theme_constant_override("separation", 4)
		c.add_child(_curto("Amarelo" if t == 0 else "Vermelho", 22, Estilo.AMARELO if t == 0 else Color("#ff8576")))
		var n := 0
		for i in gente.size():
			var g: Dictionary = gente[i]
			if int(g.time) != t:
				continue
			n += 1
			var x := _curto("%s  %d" % [g.nome, g.nivel], 23, Estilo.CREME if g.pronto else Estilo.APAGADO, Estilo.titulo if i == int(s.eu) else Estilo.media)
			x.clip_text = true
			c.add_child(x)
		while n < P:
			n += 1
			c.add_child(_curto("Bot" if s.bots else "Vaga livre", 23, Estilo.APAGADO, Estilo.media))
		ts.add_child(c)
	_coluna.add_child(ts)
	if not s.publica:
		var l := HBoxContainer.new()
		l.add_child(Estilo.botao("Trocar de time", func(): rede.enviar({ "t":"time" })))
		if s.dono:
			var b := Estilo.botao("Com bots" if s.bots else "Sem bots", func(): rede.enviar({ "t":"bots" }))
			b.name = "bots"
			Estilo.pintar(b, false, s.bots)
			l.add_child(b)
		_coluna.add_child(l)
	_armas()
	_botao_arsenal(_coluna)
	_aviso_rede()
	_espaco(0, true)
	if not s.publica:
		if s.dono:
			_coluna.add_child(Estilo.botao("Começar", func(): recado = ""; rede.enviar({ "t":"comecar" }), true))
		else:
			_coluna.add_child(Estilo.texto("Esperando %s começar." % gente[0].nome, 24, Estilo.CREME, Estilo.forte))
	_coluna.add_child(Estilo.botao("Cancelar" if s.publica else "Sair da sala", func():
		rede.sair()
		mostrar("online")))

func _bots() -> void:
	_coluna.add_child(Estilo.texto("Contra bots", 56, Estilo.AMARELO, Estilo.titulo))
	_coluna.add_child(Estilo.texto(["Treino com três alvos, sem tempo e sem tiros.", "Você contra um bot, até 4 rodadas.", "Você e um parceiro bot contra dois, até 4 rodadas."][cfg.jogo], 22))
	_escolha("Modo", ["1x1", "2x2", "Treino"], [1, 2, 0], "jogo", 3)
	var ids: Array = Dados.mapas.keys()
	_escolha("Mapa", ids.map(func(i): return Dados.mapas[i].nome), ids, "mapa")
	if cfg.jogo:
		var ns: Array = Dados.dificuldades.keys()
		_escolha("Bots", ns.map(func(i): return Dados.dificuldades[i].nome), ns, "dificuldade", 3)
	_armas()
	_espaco(0, true)
	var l := HBoxContainer.new() # lado a lado: numa linha a mais o rodapé sairia da tela
	var b := Estilo.botao("Jogar", func(): jogar.emit(), true)
	b.size_flags_stretch_ratio = 1.6
	l.add_child(b)
	_botao_arsenal(l)
	_coluna.add_child(l)
	_coluna.add_child(Estilo.botao("Voltar", func(): mostrar("menu")))

func _pausa() -> void:
	_coluna.add_child(Estilo.texto("Pausa", 64, Estilo.AMARELO, Estilo.titulo))
	if p.treino:
		_armas()
		_botao_arsenal(_coluna)
	else:
		_coluna.add_child(Estilo.texto("%d a %d na rodada %d. Quem fizer 4 primeiro vence." % [p.placar[p.eu.time], p.placar[1-p.eu.time], p.rodada], 24))
	if p is Replica:
		_coluna.add_child(Estilo.texto("A partida online continua rolando.", 24, Estilo.AMARELO, Estilo.forte))
	_espaco(0, true)
	_coluna.add_child(Estilo.botao("Continuar", func(): continuar.emit(), true))
	if p.treino:
		_coluna.add_child(Estilo.botao("Refazer paredes e recomeçar", func(): recomecar.emit()))
	_rodape()
	var certeza := [p.treino] # sair no meio da partida pede um segundo toque
	var b := Estilo.botao("Sair para o menu" if p.treino else "Sair da partida", func(): pass)
	b.pressed.connect(func():
		if certeza[0]:
			sair.emit()
		else:
			certeza[0] = true
			b.text = "Sair mesmo? Você fica sem o XP" if p is Replica else "Sair mesmo? A partida acaba")
	_coluna.add_child(b)

func _final() -> void:
	var m := p.eu.time
	var v: bool = p.placar[m] > p.placar[1-m]
	_coluna.add_child(Estilo.texto("Vitória" if v else "Derrota", 60 if p is Replica else 72, Estilo.AMARELO if v else Estilo.VERMELHO, Estilo.titulo))
	_coluna.add_child(Estilo.texto("%d a %d, %dx%d em %s" % [p.placar[m], p.placar[1-m], p.por_time, p.por_time, p.mundo.mapa.nome], 26, Estilo.CREME, Estilo.forte))
	_espaco(10)
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 10)
	var por := func(t: String, cor: Color, fonte: Font, primeiro: bool) -> void:
		var l := Estilo.texto(t, 22, cor, fonte)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		if primeiro:
			l.size_flags_horizontal = SIZE_EXPAND_FILL
			l.clip_text = true
		else:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		g.add_child(l)
	for t in ["Jogador", "Abates", "Mortes", "Dano", "Precisão"]:
		por.call(t, Estilo.APAGADO, Estilo.forte, t == "Jogador")
	for j in p.jogadores:
		var fonte := Estilo.titulo if j == p.eu else Estilo.media
		por.call(j.nome, Estilo.AMARELO if j.time == 0 else Color("#ff8576"), fonte, true)
		for t in [str(j.abates), str(j.mortes), str(int(j.dano_feito)), "%d%%" % (roundi(100.0*j.acertos/j.tiros) if j.tiros else 0)]:
			por.call(t, Estilo.CREME, fonte, false)
	_coluna.add_child(g)
	if p is Replica:
		_ganhos()
	_espaco(0, true)
	if p is Replica:
		_coluna.add_child(Estilo.botao("Voltar para a sala", func(): pronto.emit(), true))
	else:
		_coluna.add_child(Estilo.botao("Revanche", func(): revanche.emit(), true))
	_coluna.add_child(Estilo.botao("Voltar ao menu", func(): sair.emit()))

func _ganhos() -> void: # o que a partida rendeu
	if not premio:
		return
	_coluna.add_child(_curto("+%d XP" % premio.total, 38, Estilo.AMARELO, Estilo.titulo))
	_coluna.add_child(Estilo.texto(", ".join(premio.partes.map(func(q): return "%s %d" % [q[0], q[1]])), 21))
	_nivel(premio.subiu <= 0)
	if premio.subiu > 0:
		_coluna.add_child(Estilo.texto("Você chegou ao nível %d. " % rede.conta.nivel+_fichas()+"." if rede.conta.fichas else "Você chegou ao nível %d." % rede.conta.nivel, 23, Estilo.CREME, Estilo.forte))

func _rodape() -> void:
	var l := HBoxContainer.new()
	l.add_child(Estilo.botao("Ajustes", func(): mostrar("ajustes")))
	l.add_child(Estilo.botao("Controles", func(): mostrar("controles")))
	_coluna.add_child(l)

func _espaco(h: float, estica := false) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	if estica:
		c.size_flags_vertical = SIZE_EXPAND_FILL
	_coluna.add_child(c)

func _armas() -> void:
	var ids: Array = Dados.primarias
	_escolha("Arma principal", ids.map(func(i): return Dados.armas[i].nome), ids, "primaria", 4)

func _botao_arsenal(onde: Node) -> void:
	var b := Estilo.botao("Arsenal", func(): mostrar("arsenal"))
	b.name = "arsenal"
	b.custom_minimum_size.y = 48
	onde.add_child(b)

func _arsenal() -> void:
	_coluna.add_child(Estilo.texto("Arsenal", 52, Estilo.AMARELO, Estilo.titulo))
	_coluna.add_child(Estilo.texto("Cada peça melhora uma coisa e piora outra.", 22))
	_armas()
	var build: Dictionary = cfg.builds[cfg.primaria]
	_espaco(2)
	for e in Acessorios.encaixes:
		var b := Estilo.botao("", func():
			_encaixe = e[0]
			_previa = ""
			mostrar.call_deferred("arsenal"))
		b.name = "encaixe_"+e[0]
		b.custom_minimum_size.y = 50
		var on: bool = e[0] == _encaixe
		Estilo.pintar(b, false, on)
		var l := HBoxContainer.new()
		l.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		l.offset_left = 14
		l.offset_right = -14
		l.mouse_filter = MOUSE_FILTER_IGNORE
		var n := Estilo.texto(e[1], 23, Estilo.TINTA if on else Estilo.CREME, Estilo.forte)
		var q := Estilo.texto(Acessorios.pecas[e[0]][build[e[0]]].nome if build.has(e[0]) else "De fábrica", 22, Estilo.TINTA if on else Estilo.AMARELO if build.has(e[0]) else Estilo.APAGADO)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		for t: Label in [n, q]:
			t.autowrap_mode = TextServer.AUTOWRAP_OFF
			t.mouse_filter = MOUSE_FILTER_IGNORE
			t.size_flags_horizontal = SIZE_EXPAND_FILL
			t.size_flags_vertical = SIZE_SHRINK_CENTER
			l.add_child(t)
		b.add_child(l)
		_coluna.add_child(b)
	if build:
		var t := Estilo.botao("Tirar todas as peças", func():
			cfg.builds[cfg.primaria] = {}
			mudou.emit("builds")
			mostrar.call_deferred("arsenal"))
		t.name = "voltar_fabrica"
		_coluna.add_child(t)
	_espaco(0, true)
	_coluna.add_child(Estilo.botao("Pronto", func(): mostrar(volta), true))
	var livres: Array = rede.conta.pecas
	var tem: bool = rede.conta.fichas > 0
	var frase := ""
	if livres.size() < Acessorios.total():
		frase = "Conecte para liberar peças" if not rede.ligado else _fichas() if tem else "Suba de nível jogando online para liberar mais"
	_bancada.abrir(cfg.primaria, build, _encaixe, livres, _previa, frase, _previa != "" and tem and rede.ligado)

func _encaixar(encaixe: String, peca: String) -> void:
	if peca and not "%s/%s" % [encaixe, peca] in rede.conta.pecas:
		_previa = peca # só olhar
		mostrar.call_deferred("arsenal")
		return
	_previa = ""
	var b: Dictionary = cfg.builds[cfg.primaria]
	if peca:
		b[encaixe] = peca
	else:
		b.erase(encaixe)
	mudou.emit("builds")
	mostrar.call_deferred("arsenal")

func _escolha(titulo: String, nomes: Array, valores: Array, chave: String, colunas := 2) -> void:
	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 3)
	caixa.add_child(Estilo.texto(titulo, 22, Estilo.APAGADO, Estilo.forte))
	var g := GridContainer.new()
	g.columns = colunas
	var bs: Array[Button] = []
	for i in valores.size():
		var b := Estilo.botao(nomes[i], func():
			cfg[chave] = valores[i]
			for k in bs.size():
				Estilo.pintar(bs[k], false, k == i)
			mudou.emit(chave)
			_previa = ""
			if chave == "primaria": # a bancada mostra a arma escolhida
				mostrar.call_deferred(pagina))
		Estilo.pintar(b, false, cfg[chave] == valores[i])
		b.custom_minimum_size = Vector2(0, 48)
		b.clip_text = true
		bs.append(b)
		g.add_child(b)
	caixa.add_child(g)
	_coluna.add_child(caixa)

func _ajustes() -> void:
	_coluna.add_child(Estilo.texto("Ajustes", 52, Estilo.AMARELO, Estilo.titulo))
	_barra("Sensibilidade", "sens", 0.2, 3, 0.05, func(v): return ("%.2f" % v).replace(".", ","))
	_barra("Campo de visão", "fov", 60, 100, 1, func(v): return "%d°" % v)
	_barra("Volume", "vol", 0, 1, 0.05, func(v): return "%d%%" % roundi(v*100))
	_escolha("Gráficos", ["Completo", "Leve"], [false, true], "leve")
	_escolha("Mostrar quadros por segundo", ["Sim", "Não"], [true, false], "fps")
	_espaco(0, true)
	_coluna.add_child(Estilo.botao("Voltar", func(): mostrar(volta), true))

func _barra(nome: String, chave: String, de: float, ate: float, passo: float, mostra: Callable) -> void:
	var l := HBoxContainer.new()
	var n := Estilo.texto(nome, 23, Estilo.APAGADO, Estilo.forte)
	n.size_flags_horizontal = SIZE_EXPAND_FILL
	var v := Estilo.texto(mostra.call(cfg[chave]), 23, Estilo.CREME, Estilo.forte)
	v.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.add_child(n)
	l.add_child(v)
	_coluna.add_child(l)
	var s := HSlider.new()
	s.min_value = de
	s.max_value = ate
	s.step = passo
	s.value = cfg[chave]
	s.custom_minimum_size.y = 40
	var trilho := Estilo.caixa(Estilo.TINTA2)
	trilho.content_margin_top = 5
	trilho.content_margin_bottom = 5
	s.add_theme_stylebox_override("slider", trilho)
	var cheio := trilho.duplicate()
	cheio.bg_color = Estilo.AMARELO
	s.add_theme_stylebox_override("grabber_area", cheio)
	s.add_theme_stylebox_override("grabber_area_highlight", cheio)
	s.value_changed.connect(func(x):
		cfg[chave] = x
		v.text = mostra.call(x)
		mudou.emit(chave))
	_coluna.add_child(s)

func _controles() -> void:
	_coluna.add_child(Estilo.texto("Controles", 52, Estilo.AMARELO, Estilo.titulo))
	if OS.has_feature("mobile"):
		for t in ["Arraste do lado esquerdo para andar. Mais longe corre.", "Arraste do lado direito para mirar.", "Segure Atirar e arraste para atirar mirando.", "Toque em Mira uma vez para mirar e outra para soltar.", "Carga abre a parede em frente. Faca quebra as tábuas."]:
			_coluna.add_child(Estilo.texto(t, 23))
	else:
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 24)
		for t in [["W A S D", "Andar"], ["Shift", "Correr"], ["Espaço", "Pular"], ["C e Z", "Agachar e deitar"], ["Q e E", "Inclinar"], ["Mouse", "Mirar e atirar"], ["R", "Recarregar"], ["1, 2, 3", "Arma, pistola e faca"], ["F", "Carga na parede"], ["G", "Granada"], ["T", "Refazer paredes (treino)"], ["Esc", "Pausa"]]:
			var a := Estilo.texto(t[0], 23, Estilo.AMARELO, Estilo.forte)
			a.custom_minimum_size.x = 120
			var b := Estilo.texto(t[1], 23)
			b.custom_minimum_size.x = 280
			g.add_child(a)
			g.add_child(b)
		_coluna.add_child(g)
	_espaco(0, true)
	_coluna.add_child(Estilo.botao("Voltar", func(): mostrar(volta), true))
