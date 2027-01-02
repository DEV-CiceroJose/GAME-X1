class_name Menu
extends Control
## Menu, pausa e ajustes. À esquerda da borda quebrada, o que fazer; à direita, o que escolher.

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
var _lado := VBoxContainer.new()
var _rolagem_lado := ScrollContainer.new()
var toque := false ## mostra os ajustes e a lista de controles de toque
var _bancada := Bancada.new()
var _encaixe := "mira"
var _previa := "" ## peça bloqueada em exibição no Arsenal
var _codigo := ""
var _estava := false
const DENTES := [0.0, 18.0, 34.0, 4.0, 24.0, 42.0, 12.0, 0.0, 30.0, 10.0]

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for q in [[_rolagem, _coluna, 10], [_rolagem_lado, _lado, 18]]:
		q[0].horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		add_child(q[0])
		q[1].size_flags_horizontal = SIZE_EXPAND_FILL
		q[1].size_flags_vertical = SIZE_EXPAND_FILL
		q[1].add_theme_constant_override("separation", q[2])
		q[0].add_child(q[1])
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
	_rolagem_lado.position = Vector2(x, 28)
	_rolagem_lado.size = Vector2(minf(880, size.x-x-32-borda_segura().y), size.y-56)
	_bancada.position = Vector2(x, 24)
	_bancada.size = Vector2(size.x-x-28-borda_segura().y, size.y-48)
	queue_redraw()

func _draw() -> void:
	if pagina == "arsenal":
		draw_rect(Rect2(Vector2.ZERO, size), Bancada.FUNDO)
	elif pagina != "menu":
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.08, 0.1, 0.62 if _lado.get_child_count() else 0.45))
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
	for d in [_coluna, _lado]:
		for c in d.get_children():
			c.queue_free()
			d.remove_child(c)
	call("_"+qual)
	_rolagem.scroll_vertical = 0
	_rolagem_lado.visible = _lado.get_child_count() > 0
	_ajeitar()

func _menu() -> void:
	_coluna.add_child(Estilo.texto("Brecha", 92, Estilo.AMARELO, Estilo.titulo))
	_conta()
	_espaco(0, true)
	_coluna.add_child(Estilo.botao("Jogar online", func(): mostrar("online"), true, "jogar"))
	_coluna.add_child(Estilo.botao("Contra bots", func(): mostrar("bots"), false, "bot"))
	_botao_arsenal(_coluna)
	_espaco(6)
	_rodape()

func _titulo(t: String, voltar: Callable, tam := 52) -> void: # a volta fica sempre no mesmo canto
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 16)
	var b := Estilo.botao("", voltar, false, "voltar")
	b.name = "voltar"
	b.tooltip_text = "Voltar"
	b.custom_minimum_size = Vector2(64, 60)
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_child(b)
	l.add_child(_curto(t, tam, Estilo.AMARELO, Estilo.titulo))
	_coluna.add_child(l)

func _cartao(nome: String, marcado: bool, altura: float, acao: Callable, desenho := "", frase := "", figura := Vector2(44, 44)) -> Button: ## escolha grande: desenho em cima, nome e, se couber, uma frase
	var b := Estilo.botao("", acao)
	Estilo.pintar(b, false, marcado)
	b.name = nome
	b.custom_minimum_size = Vector2(0, altura)
	b.clip_contents = true
	var cor := Estilo.TINTA if marcado else Estilo.CREME
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	if desenho.begins_with("mapa_"): # a foto ocupa o cartão
		var f := Estilo.figura(desenho, Vector2(0, altura-58), Color.WHITE)
		f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		f.clip_contents = true
		f.size_flags_vertical = SIZE_EXPAND_FILL
		v.add_child(f)
	elif desenho:
		v.add_child(Estilo.figura(desenho, figura, cor))
	v.add_child(_meio(nome, 26, cor, Estilo.titulo))
	if frase:
		v.add_child(_meio(frase, 21, cor if marcado else Estilo.APAGADO, Estilo.media))
	b.add_child(v)
	return b

func _meio(t: String, tam: int, cor: Color, fonte: Font) -> Label:
	var l := _curto(t, tam, cor, fonte)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = MOUSE_FILTER_IGNORE
	return l

func _grupo(titulo: String, colunas: int) -> GridContainer: # título e uma grade de cartões iguais
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 6)
	c.add_child(_curto(titulo, 24, Estilo.CREME, Estilo.forte))
	var g := GridContainer.new()
	g.columns = colunas
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	c.add_child(g)
	_lado.add_child(c)
	return g

func _escolher(titulo: String, chave: String, opcoes: Array, altura: float, figura := Vector2(44, 44)) -> void: # opções: [valor, nome, desenho, frase]
	var g := _grupo(titulo, opcoes.size())
	for o in opcoes:
		g.add_child(_cartao(o[1], cfg[chave] == o[0], altura, func():
			cfg[chave] = o[0]
			_previa = ""
			mudou.emit(chave)
			mostrar.call_deferred(pagina), o[2], o[3], figura))

func _mapas() -> void:
	_escolher("Mapa", "mapa", Dados.mapas.keys().map(func(i): return [i, Dados.mapas[i].nome, "mapa_"+i, ""]), 176)

func _dificuldades() -> void:
	_escolher("Bots", "dificuldade", Dados.dificuldades.keys().map(func(i): return [i, Dados.dificuldades[i].nome, "", ""]), 60)

func _conta() -> void: # nome, nível e quanto falta para o próximo
	var c := rede.conta
	if not c.has("id"):
		_coluna.add_child(Estilo.texto("Jogue online para ganhar níveis e liberar peças para as armas.", 24))
		return
	var l := HBoxContainer.new()
	var n := Estilo.texto(c.nome, 30, Estilo.CREME, Estilo.titulo)
	n.size_flags_horizontal = SIZE_EXPAND_FILL
	l.add_child(n)
	l.add_child(_curto("Nível %d" % c.nivel, 26, Estilo.AMARELO))
	_coluna.add_child(l)
	_nivel()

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
		_coluna.add_child(Estilo.texto("%d de %d XP para o nível %d" % [c.sobra, c.custo, c.nivel+1], 22, Estilo.APAGADO))

func _curto(t: String, tam: int, cor := Estilo.CREME, fonte: Font = Estilo.forte) -> Label: # texto que não quebra linha
	var l := Estilo.texto(t, tam, cor, fonte)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l

func _campo(texto: String, dica: String, maximo: int, mudar: Callable, enviar: Callable) -> LineEdit:
	var e := LineEdit.new()
	e.text = texto
	e.placeholder_text = dica
	e.max_length = maximo
	e.custom_minimum_size.y = 64
	e.size_flags_horizontal = SIZE_EXPAND_FILL
	e.add_theme_font_override("font", Estilo.forte)
	e.add_theme_font_size_override("font_size", 27)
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
		_coluna.add_child(Estilo.texto(recado, 24, Color("#ff9486"), Estilo.forte))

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
	_titulo("Online", func(): mostrar("menu"))
	if not rede.ligado:
		_aviso_rede()
		if rede.velho:
			if not recado:
				_coluna.add_child(Estilo.texto(rede.velho, 24))
		elif not rede.parado():
			_coluna.add_child(Estilo.texto("Conectando ao servidor", 30, Estilo.CREME, Estilo.titulo))
			_coluna.add_child(Estilo.texto("Se ninguém jogou há pouco, ele leva até 1 minuto para acordar. Esta tela muda sozinha quando conectar.", 24))
		_espaco(0, true)
		if not rede.velho:
			_coluna.add_child(Estilo.botao("Tentar de novo", func(): recado = ""; rede.tentar_ja(); mostrar.call_deferred("online"), false, "refazer"))
		_coluna.add_child(Estilo.botao("Jogar contra bots", func(): mostrar("bots"), true, "bot"))
		return
	_espaco(6)
	_coluna.add_child(_curto("Seu nome", 24, Estilo.APAGADO))
	var nome := [rede.conta.nome]
	var guarda := func(): # manda uma vez, quando a pessoa termina de escrever
		var t: String = nome[0].strip_edges()
		if t and t != rede.conta.nome:
			rede.nome(t)
	var e := _campo(nome[0], "Como quer ser chamado", 14, func(t): nome[0] = t, guarda)
	e.name = "nome"
	e.focus_exited.connect(guarda)
	_coluna.add_child(e)
	_espaco(6)
	_nivel()
	_aviso_rede()
	_espaco(0, true)
	_botao_arsenal(_coluna)
	var g := _grupo("Partida rápida, contra quem estiver na fila", 2)
	for t: int in [1, 2]:
		var b := _cartao("%dx%d" % [t, t], false, 170, func():
			guarda.call()
			_entrar({ "modo":"rapida", "porTime":t, "mapa":Dados.mapas.keys().pick_random() }), "pessoa" if t == 1 else "time", "Um contra um" if t == 1 else "Duas duplas", Vector2(64, 64))
		for q in b.get_child(0).get_children(): # é a ação principal desta tela
			if q is Label:
				q.add_theme_color_override("font_color", Estilo.TINTA)
			else:
				q.modulate = Estilo.TINTA
		Estilo.pintar(b, true)
		b.name = "rapida%d" % t
		g.add_child(b)
	_espaco_lado(8)
	var a := _grupo("Jogar com amigos", 2)
	a.add_child(_cartao("Criar sala", false, 150, func(): guarda.call(); mostrar("criar"), "mais", "Você recebe um código"))
	var k := VBoxContainer.new()
	k.size_flags_horizontal = SIZE_EXPAND_FILL
	k.add_theme_constant_override("separation", 10)
	var entra := func():
		guarda.call()
		_entrar({ "modo":"codigo", "codigo":_codigo.strip_edges().to_upper() })
	var c := _campo(_codigo, "Código da sala", 4, func(t): _codigo = t, entra)
	c.name = "codigo"
	c.custom_minimum_size.y = 70
	c.alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_theme_font_size_override("font_size", 32)
	k.add_child(c)
	var b := Estilo.botao("Entrar", entra)
	b.custom_minimum_size.y = 70
	k.add_child(b)
	a.add_child(k)

func _entrar(m: Dictionary) -> void:
	recado = ""
	rede.entrar(m)

func _criar() -> void:
	_estava = rede.ligado
	_titulo("Criar sala", func(): mostrar("online"))
	_coluna.add_child(Estilo.texto("Você recebe um código para passar aos amigos. Bots ocupam as vagas que sobrarem.", 24))
	_aviso_rede()
	_espaco(0, true)
	_coluna.add_child(Estilo.botao("Criar", func(): _entrar({ "modo":"criar", "porTime":cfg.sala_tam, "mapa":cfg.mapa, "dificuldade":cfg.dificuldade }), true, "mais"))
	_escolher("Tamanho", "sala_tam", [[1, "1x1", "pessoa", "Um contra um"], [2, "2x2", "time", "Duas duplas"]], 128)
	_mapas()
	_dificuldades()

func _sala() -> void:
	var s := rede.sala
	if not s:
		_online()
		return
	var P := int(s.porTime)
	var gente: Array = s.jogadores
	var sair_sala := func():
		rede.sair()
		mostrar("online")
	if s.publica:
		_titulo("Na fila", sair_sala)
		_coluna.add_child(Estilo.texto("%d de %d jogadores em %s. Começa sozinha quando encher." % [gente.size(), P*2, Dados.mapas[s.mapa].nome], 24))
	else:
		_titulo("Sala", sair_sala)
		var l := HBoxContainer.new()
		l.add_child(_curto(s.codigo, 84, Estilo.CREME, Estilo.titulo))
		var b := Estilo.botao("Copiar", func(): pass, false, "copiar")
		b.pressed.connect(func():
			DisplayServer.clipboard_set(s.codigo)
			b.icon = Estilo.icone("certo")
			b.text = "Copiado")
		b.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_END
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		b.custom_minimum_size.x = 160
		l.add_child(b)
		_coluna.add_child(l)
		_coluna.add_child(Estilo.texto("Passe o código para os amigos. %dx%d em %s." % [P, P, Dados.mapas[s.mapa].nome], 24))
	_aviso_rede()
	_espaco(0, true)
	_botao_arsenal(_coluna)
	if s.publica:
		_coluna.add_child(Estilo.botao("Cancelar", sair_sala))
	elif s.dono:
		_coluna.add_child(Estilo.botao("Começar", func(): recado = ""; rede.enviar({ "t":"comecar" }), true, "jogar"))
	else:
		_coluna.add_child(Estilo.texto("Esperando %s começar." % gente[0].nome, 26, Estilo.CREME, Estilo.forte))
	var ts := HBoxContainer.new()
	ts.add_theme_constant_override("separation", 18)
	for t in 2:
		var c := VBoxContainer.new()
		c.size_flags_horizontal = SIZE_EXPAND_FILL
		c.add_theme_constant_override("separation", 8)
		var cor := Estilo.AMARELO if t == 0 else Color("#ff8576")
		c.add_child(_curto("Amarelo" if t == 0 else "Vermelho", 26, cor, Estilo.titulo))
		var n := 0
		for i in gente.size():
			var g: Dictionary = gente[i]
			if int(g.time) == t:
				n += 1
				c.add_child(_vaga(g.nome, "Nível %d" % g.nivel if g.pronto else "Voltando", "pessoa", cor if g.pronto else Estilo.APAGADO, i == int(s.eu)))
		while n < P:
			n += 1
			c.add_child(_vaga("Bot" if s.bots else "Vaga livre", "", "bot" if s.bots else "mais", Estilo.APAGADO, false))
		ts.add_child(c)
	_lado.add_child(ts)
	if not s.publica:
		var l := HBoxContainer.new()
		l.add_theme_constant_override("separation", 18)
		l.add_child(Estilo.botao("Trocar de time", func(): rede.enviar({ "t":"time" }), false, "trocar"))
		if s.dono:
			var b := Estilo.botao("Com bots" if s.bots else "Sem bots", func(): rede.enviar({ "t":"bots" }), false, "bot")
			b.name = "bots"
			Estilo.pintar(b, false, s.bots)
			l.add_child(b)
		_lado.add_child(l)
	_armas()

func _vaga(nome: String, nivel: String, desenho: String, cor: Color, eu: bool) -> PanelContainer: # um lugar no time
	var p_ := PanelContainer.new()
	var f := Estilo.caixa(Color(Estilo.TINTA, 0.9))
	if eu:
		f.border_width_left = 6
		f.border_color = cor
	p_.add_theme_stylebox_override("panel", f)
	p_.custom_minimum_size.y = 64
	p_.size_flags_horizontal = SIZE_EXPAND_FILL
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 12)
	l.add_child(Estilo.figura(desenho, Vector2(34, 34), cor))
	var n := _curto(nome, 26, Estilo.CREME if nivel else Estilo.APAGADO, Estilo.titulo if eu else Estilo.forte)
	n.size_flags_horizontal = SIZE_EXPAND_FILL
	n.clip_text = true
	l.add_child(n)
	l.add_child(_curto(nivel, 22, Estilo.APAGADO, Estilo.media))
	p_.add_child(l)
	return p_

func _bots() -> void:
	_titulo("Contra bots", func(): mostrar("menu"))
	_coluna.add_child(Estilo.texto(["Três alvos parados, sem tempo e sem tiros contra você.", "Você contra um bot. Vence quem fizer 4 rodadas primeiro.", "Você e um parceiro bot contra dois. Vence quem fizer 4 rodadas primeiro."][cfg.jogo], 24))
	_espaco(0, true)
	_botao_arsenal(_coluna)
	_coluna.add_child(Estilo.botao("Jogar", func(): jogar.emit(), true, "jogar"))
	_escolher("Modo", "jogo", [[1, "1x1", "pessoa", ""], [2, "2x2", "time", ""], [0, "Treino", "alvo", ""]], 100)
	_mapas()
	if cfg.jogo:
		_dificuldades()
	_armas()

func _pausa() -> void:
	_coluna.add_child(Estilo.texto("Pausa", 68, Estilo.AMARELO, Estilo.titulo))
	if p.treino:
		_botao_arsenal(_coluna)
		_armas()
	else:
		_coluna.add_child(Estilo.texto("%d a %d na rodada %d. Quem fizer 4 primeiro vence." % [p.placar[p.eu.time], p.placar[1-p.eu.time], p.rodada], 26))
	if p is Replica:
		_coluna.add_child(Estilo.texto("A partida online continua rolando.", 26, Estilo.AMARELO, Estilo.forte))
	_espaco(0, true)
	_coluna.add_child(Estilo.botao("Continuar", func(): continuar.emit(), true, "jogar"))
	if p.treino:
		_coluna.add_child(Estilo.botao("Refazer paredes", func(): recomecar.emit(), false, "refazer"))
	_rodape()
	var certeza := [p.treino] # sair no meio da partida pede um segundo toque
	var b := Estilo.botao("Sair para o menu" if p.treino else "Sair da partida", func(): pass, false, "sair")
	b.pressed.connect(func():
		if certeza[0]:
			sair.emit()
		else:
			certeza[0] = true
			b.add_theme_stylebox_override("normal", Estilo.caixa(Estilo.VERMELHO.darkened(0.25)))
			b.add_theme_stylebox_override("hover", Estilo.caixa(Estilo.VERMELHO.darkened(0.15)))
			b.text = "Sair mesmo? Você fica sem o XP" if p is Replica else "Sair mesmo? A partida acaba")
	_coluna.add_child(b)

func _final() -> void:
	var m := p.eu.time
	var v: bool = p.placar[m] > p.placar[1-m]
	_coluna.add_child(Estilo.texto("Vitória" if v else "Derrota", 84, Estilo.AMARELO if v else Estilo.VERMELHO, Estilo.titulo))
	_coluna.add_child(Estilo.texto("%d a %d, %dx%d em %s" % [p.placar[m], p.placar[1-m], p.por_time, p.por_time, p.mundo.mapa.nome], 28, Estilo.CREME, Estilo.forte))
	if p is Replica:
		_espaco(8)
		_ganhos()
	_espaco(0, true)
	if p is Replica:
		_coluna.add_child(Estilo.botao("Voltar para a sala", func(): pronto.emit(), true, "time"))
	else:
		_coluna.add_child(Estilo.botao("Revanche", func(): revanche.emit(), true, "refazer"))
	_coluna.add_child(Estilo.botao("Voltar ao menu", func(): sair.emit(), false, "voltar"))
	for t in [m, 1-m]: # o seu time primeiro
		var cor := Estilo.AMARELO if t == 0 else Color("#ff8576")
		var g := GridContainer.new()
		g.columns = 5
		g.add_theme_constant_override("h_separation", 26)
		g.add_theme_constant_override("v_separation", 12)
		var por := func(x: String, tam: int, c: Color, fonte: Font, primeiro: bool) -> void:
			var l := _curto(x, tam, c, fonte)
			if primeiro:
				l.size_flags_horizontal = SIZE_EXPAND_FILL
				l.clip_text = true
			else:
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				l.custom_minimum_size.x = 84
			g.add_child(l)
		for x in ["Seu time" if t == m else "Adversários", "Abates", "Mortes", "Dano", "Precisão"]:
			por.call(x, 23, Estilo.APAGADO, Estilo.forte, g.get_child_count() == 0)
		for j in p.jogadores:
			if j.time != t:
				continue
			var fonte := Estilo.titulo if j == p.eu else Estilo.forte
			por.call(j.nome, 28, cor, fonte, true)
			for x in [str(j.abates), str(j.mortes), str(int(j.dano_feito)), "%d%%" % (roundi(100.0*j.acertos/j.tiros) if j.tiros else 0)]:
				por.call(x, 28, Estilo.CREME, fonte, false)
		var q := PanelContainer.new()
		var f := Estilo.caixa(Color(Estilo.TINTA, 0.92), 24)
		f.content_margin_top = 18
		f.content_margin_bottom = 20
		q.add_theme_stylebox_override("panel", f)
		q.add_child(g)
		_lado.add_child(q)

func _ganhos() -> void: # o que a partida rendeu
	if not premio:
		return
	_coluna.add_child(_curto("+%d XP" % premio.total, 46, Estilo.AMARELO, Estilo.titulo))
	_coluna.add_child(Estilo.texto(", ".join(premio.partes.map(func(q): return "%s %d" % [q[0], q[1]])), 24))
	_nivel(premio.subiu <= 0)
	if premio.subiu > 0:
		_coluna.add_child(Estilo.texto("Você chegou ao nível %d. " % rede.conta.nivel+_fichas()+"." if rede.conta.fichas else "Você chegou ao nível %d." % rede.conta.nivel, 25, Estilo.CREME, Estilo.forte))

func _rodape() -> void:
	var l := HBoxContainer.new()
	l.add_theme_constant_override("separation", 10)
	l.add_child(Estilo.botao("Ajustes", func(): mostrar("ajustes"), false, "ajustes"))
	l.add_child(Estilo.botao("Controles", func(): mostrar("controles"), false, "controles"))
	_coluna.add_child(l)

func _espaco_lado(h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	_lado.add_child(c)

func _espaco(h: float, estica := false) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	if estica:
		c.size_flags_vertical = SIZE_EXPAND_FILL
	_coluna.add_child(c)

func _armas() -> void:
	_escolher("Arma principal", "primaria", Dados.primarias.map(func(i): return [i, Dados.armas[i].nome, "arma_"+i, ""]), 96, Vector2(118, 44))

func _botao_arsenal(onde: Node) -> void: # mostra a arma que está montada e avisa quando há peça para liberar
	var b := Estilo.botao("Arsenal", func(): mostrar("arsenal"), false, "arma_"+cfg.primaria)
	b.name = "arsenal"
	b.add_theme_constant_override("icon_max_width", 104)
	var c := rede.conta
	if c.has("id") and c.fichas and c.pecas.size() < Acessorios.total():
		var n := _meio(str(int(c.fichas)), 24, Estilo.TINTA, Estilo.titulo)
		var f := Estilo.caixa(Estilo.AMARELO, 10)
		f.content_margin_top = 1
		f.content_margin_bottom = 1
		f.set_corner_radius_all(16)
		n.add_theme_stylebox_override("normal", f)
		n.set_anchors_preset(PRESET_CENTER_RIGHT)
		n.grow_horizontal = GROW_DIRECTION_BEGIN
		n.grow_vertical = GROW_DIRECTION_BOTH
		n.offset_right = -14
		n.offset_left = -14
		n.tooltip_text = _fichas()
		b.add_child(n)
	onde.add_child(b)

func _arsenal() -> void:
	_titulo("Arsenal", func(): mostrar(volta))
	var as_ := GridContainer.new()
	as_.columns = 4
	as_.add_theme_constant_override("h_separation", 8)
	for i in Dados.primarias:
		as_.add_child(_cartao(Dados.armas[i].nome, cfg.primaria == i, 84, func():
			cfg.primaria = i
			_previa = ""
			mudou.emit("primaria")
			mostrar.call_deferred("arsenal"), "arma_"+i, "", Vector2(90, 34)))
	_coluna.add_child(as_)
	var build: Dictionary = cfg.builds[cfg.primaria]
	for e in Acessorios.encaixes:
		var b := Estilo.botao("", func():
			_encaixe = e[0]
			_previa = ""
			mostrar.call_deferred("arsenal"))
		b.name = "encaixe_"+e[0]
		b.custom_minimum_size.y = 56
		var on: bool = e[0] == _encaixe
		Estilo.pintar(b, false, on)
		var l := HBoxContainer.new()
		l.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		l.offset_left = 14
		l.offset_right = -14
		l.mouse_filter = MOUSE_FILTER_IGNORE
		var n := Estilo.texto(e[1], 25, Estilo.TINTA if on else Estilo.CREME, Estilo.forte)
		var q := Estilo.texto(Acessorios.pecas[e[0]][build[e[0]]].nome if build.has(e[0]) else "De fábrica", 24, Estilo.TINTA if on else Estilo.AMARELO if build.has(e[0]) else Estilo.APAGADO)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		for t: Label in [n, q]:
			t.autowrap_mode = TextServer.AUTOWRAP_OFF
			t.mouse_filter = MOUSE_FILTER_IGNORE
			t.size_flags_horizontal = SIZE_EXPAND_FILL
			t.size_flags_vertical = SIZE_SHRINK_CENTER
			l.add_child(t)
		b.add_child(l)
		_coluna.add_child(b)
	_espaco(0, true)
	if build:
		var t := Estilo.botao("Tirar todas as peças", func():
			cfg.builds[cfg.primaria] = {}
			mudou.emit("builds")
			mostrar.call_deferred("arsenal"))
		t.name = "voltar_fabrica"
		_coluna.add_child(t)
	_coluna.add_child(Estilo.botao("Pronto", func(): mostrar(volta), true, "certo"))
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

func _ajustes() -> void:
	_titulo("Ajustes", func(): mostrar(volta))
	_coluna.add_child(Estilo.texto("Tudo é guardado na hora.", 24))
	if toque:
		var a := Control.new() # como os botões vão ficar
		a.size_flags_vertical = SIZE_EXPAND_FILL
		a.draw.connect(func():
			var c := Vector2(a.size.x*0.56, a.size.y*0.5)
			a.draw_rect(Rect2(Vector2.ZERO, a.size), Color("#6f8a84"))
			for b in [[Vector2(20, 0), 66.0, "atirar"], [Vector2(-138, 50), 52.0, "mirar"], [Vector2(-124, -62), 45.0, "recarregar"], [Vector2(82, 122), 48.0, "pular"], [Vector2(-26, 154), 46.0, "agachar"], [Vector2(-20, -138), 47.0, "granada"]]:
				Hud.bola(a, c+b[0]*cfg.toque_tam, b[1]*cfg.toque_tam, b[2], false, cfg.toque_fundo))
		a.clip_contents = true
		a.name = "amostra"
		_coluna.add_child(a)
	else:
		_espaco(0, true)
	_barra("Sensibilidade", "sens", 0.2, 3, 0.05, func(v): return ("%.2f" % v).replace(".", ","))
	_barra("Campo de visão", "fov", 60, 100, 1, func(v): return "%d°" % v)
	_barra("Volume", "vol", 0, 1, 0.05, func(v): return "%d%%" % roundi(v*100))
	if toque:
		_barra("Tamanho dos botões", "toque_tam", 0.8, 1.25, 0.05, func(v): return "%d%%" % roundi(v*100))
		_barra("Fundo dos botões", "toque_fundo", 0.1, 0.9, 0.05, func(v): return "%d%%" % roundi(v*100))
	var g := HBoxContainer.new()
	g.add_theme_constant_override("separation", 18)
	_lado.add_child(g)
	for o in [["Gráficos", "leve", [[false, "Completo"], [true, "Leve"]]], ["Quadros por segundo", "fps", [[true, "Mostrar"], [false, "Esconder"]]]]:
		var c := VBoxContainer.new()
		c.size_flags_horizontal = SIZE_EXPAND_FILL
		c.add_child(_curto(o[0], 24))
		var l := HBoxContainer.new()
		for x in o[2]:
			var b := Estilo.botao(x[1], func():
				cfg[o[1]] = x[0]
				mudou.emit(o[1])
				mostrar.call_deferred("ajustes"))
			Estilo.pintar(b, false, cfg[o[1]] == x[0])
			l.add_child(b)
		c.add_child(l)
		g.add_child(c)

func _barra(nome: String, chave: String, de: float, ate: float, passo: float, mostra: Callable) -> void:
	var l := HBoxContainer.new()
	var n := Estilo.texto(nome, 24, Estilo.CREME, Estilo.forte)
	n.size_flags_horizontal = SIZE_EXPAND_FILL
	var v := Estilo.texto(mostra.call(cfg[chave]), 24, Estilo.AMARELO, Estilo.forte)
	v.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.add_child(n)
	l.add_child(v)
	var cx := VBoxContainer.new()
	cx.add_theme_constant_override("separation", 0)
	cx.add_child(l)
	_lado.add_child(cx)
	var s := HSlider.new()
	s.min_value = de
	s.max_value = ate
	s.step = passo
	s.value = cfg[chave]
	s.custom_minimum_size.y = 48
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
		mudou.emit(chave)
		var a := _coluna.find_child("amostra", true, false)
		if a:
			a.queue_redraw())
	cx.add_child(s)

func _controles() -> void:
	_titulo("Controles", func(): mostrar(volta))
	if toque:
		_coluna.add_child(Estilo.texto("Arraste do lado esquerdo para andar. Empurre mais longe para correr.", 24))
		_coluna.add_child(Estilo.texto("Arraste do lado direito para olhar em volta.", 24))
		_coluna.add_child(Estilo.texto("O tamanho dos botões muda em Ajustes.", 24, Estilo.APAGADO))
	else:
		_coluna.add_child(Estilo.texto("Mouse para mirar e atirar. Em tela de toque, os botões aparecem sozinhos.", 24))
	_espaco(0, true)
	_coluna.add_child(Estilo.texto("Ícones: Lorc, Delapouite e Skoll, de game-icons.net (CC BY 3.0, adaptados), e Phosphor Icons (MIT).", 20, Estilo.APAGADO))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 30)
	g.add_theme_constant_override("v_separation", 14 if toque else 10)
	for t in [["atirar", "Botão esquerdo", "Atirar", "Segure e arraste para mirar"], ["mirar", "Botão direito", "Mirar", "Um toque liga, outro desliga"], ["recarregar", "R", "Recarregar", ""], ["pular", "Espaço", "Pular", ""],
			["agachar", "C", "Agachar", ""], ["deitar", "Z", "Deitar", ""], ["esq", "Q", "Inclinar à esquerda", ""], ["dir", "E", "Inclinar à direita", ""],
			["carga", "F", "Carga", "Abre a parede em frente"], ["granada", "G", "Granada", ""], ["faca", "1, 2, 3", "Trocar de arma", "A faca quebra tábuas"], ["correr", "Shift", "Correr", "Só para a frente"]]:
		var l := HBoxContainer.new()
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		l.add_theme_constant_override("separation", 16)
		var d := Control.new()
		d.custom_minimum_size = Vector2.ONE*(76 if toque else 64)
		d.draw.connect(func(): Hud.bola(d, d.size/2, d.size.y/2-2, t[0], false, 0.9))
		l.add_child(d)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 0)
		v.add_child(_curto(t[2], 26, Estilo.CREME, Estilo.titulo))
		var x: String = t[3] if toque else t[1]
		if x:
			v.add_child(_curto(x, 22, Estilo.APAGADO if toque else Estilo.AMARELO))
		l.add_child(v)
		g.add_child(l)
	_lado.add_child(g)

