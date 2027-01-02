class_name Bancada
extends Control
## Lado direito do Arsenal: a arma girando, as barras de atributos e as peças do encaixe escolhido.

signal escolheu(encaixe: String, peca: String)
signal liberar
const FUNDO := Color("#31454b")
const PAREDE := Color("#93a3a2") # clara: as armas são quase pretas
const BOM := Color("#8fdc9f")
const RUIM := Color("#ff9486")
const BOM_CLARO := Color("#1c6a38") # as mesmas ideias em cima do cartão claro
const RUIM_CLARO := Color("#b02a1c")
## nome, valor (maior é melhor), como escrever
var _linhas := [
	["Dano", func(a: Arma): return a.dano*a.balas, func(a: Arma): return "%d" % (a.dano*a.balas)],
	["Cadência", func(a: Arma): return 1/a.cad, func(a: Arma): return "%d/min" % roundi(60/a.cad)],
	["Alcance", func(a: Arma): return a.longe, func(a: Arma): return "%d m" % roundi(a.longe)],
	["Controle", func(a: Arma): return 1/a.coice, func(_a: Arma): return ""],
	["Sem mirar", func(a: Arma): return 1/a.spread, func(_a: Arma): return ""],
	["Mirar", func(a: Arma): return a.pontaria, func(_a: Arma): return ""],
	["Recarga", func(a: Arma): return 1/a.recarga, func(a: Arma): return ("%.1f s" % a.recarga).replace(".", ",")],
	["Pente", func(a: Arma): return a.pente, func(a: Arma): return "%d" % a.pente],
	["Passo", func(a: Arma): return a.vel, func(_a: Arma): return ""],
	["Aproximação", func(a: Arma): return 1/a.zoom, func(a: Arma): return ("%.1fx" % (1/a.zoom)).replace(".", ",")] ]
var arma := "rifle"
var build := {}
var encaixe := "mira"
var livres: Array = [] ## peças da conta, "mira/holo"
var previa := "" ## peça bloqueada que está só sendo vista
var _tela := SubViewport.new()
var _quadro := SubViewportContainer.new()
var _pivo := Node3D.new()
var _cam := Camera3D.new()
var _modelo: ModeloArma
var _barras := Control.new()
var _titulo := Estilo.texto("", 24, Estilo.CREME, Estilo.titulo)
var _cartas := HBoxContainer.new()
var _fichas := Estilo.texto("", 22, Estilo.AMARELO, Estilo.forte)
var _libera := Estilo.botao("Liberar", func(): liberar.emit(), true, "cadeado")
var _puxando := false
var _solta := 0.0 # segundos desde que a pessoa largou a arma
var _giro := Vector2(0.5, 0.12)

func _ready() -> void:
	_quadro.stretch = true
	_quadro.set_anchors_preset(PRESET_TOP_WIDE)
	_quadro.gui_input.connect(_puxar)
	add_child(_quadro)
	_tela.own_world_3d = true
	_tela.msaa_3d = Viewport.MSAA_4X
	_tela.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_quadro.add_child(_tela)
	var amb := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = PAREDE
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#dfe8ee")
	e.ambient_light_energy = 0.9
	amb.environment = e
	_tela.add_child(amb)
	for l in [[Vector3(-40, 35, 0), 3.2, "#fff1da"], [Vector3(-15, -120, 0), 2.0, "#cfe3ff"], [Vector3(35, 170, 0), 0.8, "#ffffff"]]:
		var s := DirectionalLight3D.new()
		s.rotation_degrees = l[0]
		s.light_energy = l[1]
		s.light_color = Color(l[2])
		_tela.add_child(s)
	_pivo.position = Vector3(100, 2, 0) # longe da casa: o material escurece o que está dentro dela
	_tela.add_child(_pivo)
	_cam.fov = 26
	_cam.near = 0.05
	_tela.add_child(_cam)
	_barras.draw.connect(_desenhar_barras)
	_barras.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_barras)
	add_child(_titulo)
	_cartas.add_theme_constant_override("separation", 10)
	add_child(_cartas)
	_fichas.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_fichas)
	_libera.name = "liberar"
	_libera.custom_minimum_size.y = 60
	_libera.add_theme_font_size_override("font_size", 24)
	add_child(_libera)
	resized.connect(_ajeitar)

func _ajeitar() -> void:
	var y := size.y-190
	_cartas.position = Vector2(0, y)
	_cartas.size = Vector2(size.x, 190)
	_titulo.position = Vector2(0, y-38)
	_titulo.size = Vector2(200, 30)
	_fichas.position = Vector2(200, y-38)
	_fichas.size = Vector2(size.x-200, 30)
	_barras.position = Vector2(0, y-198)
	_barras.size = Vector2(size.x, 150)
	_quadro.position = Vector2.ZERO
	_quadro.size = Vector2(size.x, y-206)
	_libera.position = Vector2(size.x-302, 12) # canto livre: não cobre a arma
	_libera.size = Vector2(290, 60)
	if _modelo: # a maior arma também cabe, até em tela mais quadrada
		_cam.position = _pivo.position+Vector3(0, 0, maxf(1.15, (0.36-_modelo.boca)*1.35)*maxf(1, 1.9*_quadro.size.y/_quadro.size.x))

func abrir(a: String, b: Dictionary, e: String, minhas: Array, vendo: String, recado: String, pode: bool) -> void:
	livres = minhas
	previa = vendo
	_fichas.text = recado
	_libera.visible = pode
	if previa: # mostra a arma como ficaria
		b = b.duplicate()
		b[e] = previa
		_libera.text = "Liberar "+Acessorios.pecas[e][previa].nome
	if not _modelo or a != arma:
		_solta = 9
	arma = a
	build = b
	encaixe = e
	if _modelo and (_modelo.id != arma or _modelo.get_meta("leve") != Materiais.leve):
		_modelo.queue_free()
		_modelo = null
	if not _modelo:
		_modelo = ModeloArma.new(arma)
		_modelo.set_meta("leve", Materiais.leve)
		_pivo.add_child(_modelo)
	_modelo.vestir(build)
	_modelo.position = Vector3(0, 0.02, -(_modelo.boca+0.36)/2) # gira em volta do meio
	var nome := ""
	for x in Acessorios.encaixes:
		if x[0] == encaixe:
			nome = x[1]
	_titulo.text = nome
	for c in _cartas.get_children():
		_cartas.remove_child(c)
		c.queue_free()
	_cartas.add_child(_carta(""))
	for q in Acessorios.opcoes(encaixe, arma):
		_cartas.add_child(_carta(q))
	_barras.queue_redraw()
	_ajeitar()
	_ajeitar()

func _carta(peca: String) -> Button:
	var on: bool = build.get(encaixe, "") == peca
	var presa := peca != "" and not "%s/%s" % [encaixe, peca] in livres
	var b := Estilo.botao("", func(): escolheu.emit(encaixe, peca))
	Estilo.pintar(b, false, on)
	b.size_flags_vertical = SIZE_EXPAND_FILL
	b.name = "peca_"+(peca if peca else "padrao")
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 12)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	b.add_child(v)
	var cor := Estilo.TINTA if on else Estilo.CREME
	v.add_child(Estilo.texto(Acessorios.pecas[encaixe][peca].nome if peca else "De fábrica", 25, cor, Estilo.titulo))
	if peca:
		var f := Acessorios.efeitos(encaixe, peca, arma)
		for k in f:
			var bom := Acessorios.bom(k, f[k])
			v.add_child(Estilo.texto(Acessorios.frase(k, f[k]), 20, (BOM_CLARO if bom else RUIM_CLARO) if on else (BOM if bom else RUIM), Estilo.forte))
	else:
		v.add_child(Estilo.texto("Sem vantagem nem desvantagem", 21, cor))
	if presa:
		var l := HBoxContainer.new()
		l.mouse_filter = MOUSE_FILTER_IGNORE
		l.add_child(Estilo.figura("cadeado", Vector2(22, 22), Estilo.TINTA if on else Estilo.AMARELO))
		var t := Estilo.texto("Bloqueada", 21, Estilo.TINTA if on else Estilo.AMARELO, Estilo.forte)
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		t.mouse_filter = MOUSE_FILTER_IGNORE
		l.add_child(t)
		v.add_child(l)
		if not on:
			b.modulate.a = 0.72
	for l: Control in v.get_children():
		l.mouse_filter = MOUSE_FILTER_IGNORE
	return b

func _desenhar_barras() -> void:
	var nova := Acessorios.montar(arma, build)
	var velha: Arma = Dados.armas[arma]
	var larg := (_barras.size.x-36)/2
	for i in _linhas.size():
		var l: Array = _linhas[i]
		var o := Vector2((i/5)*(larg+36), (i%5)*30.0)
		var topo := 0.0
		for id in Dados.primarias:
			topo = maxf(topo, l[1].call(Dados.armas[id]))
		topo *= 1.3 # sobra lugar para as melhorias
		var v: float = l[1].call(nova)
		var w: float = l[1].call(velha)
		var x0 := o.x+112
		var tam := larg-112-104
		var pv := tam*sqrt(clampf(v/topo, 0, 1)) # raiz: as armas fracas num atributo não somem
		var pw := tam*sqrt(clampf(w/topo, 0, 1))
		_barras.draw_string(Estilo.forte, o+Vector2(0, 19), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Estilo.CREME)
		_barras.draw_rect(Rect2(x0, o.y+8, tam, 10), Color(Estilo.TINTA, 0.6))
		_barras.draw_rect(Rect2(x0, o.y+8, minf(pv, pw), 10), Estilo.CREME)
		var dif := roundi((v/w-1)*100)
		if dif:
			var cor := BOM if dif > 0 else RUIM
			_barras.draw_rect(Rect2(x0+minf(pv, pw), o.y+8, absf(pv-pw), 10), cor)
			var t: String = l[2].call(nova)
			_barras.draw_string(Estilo.forte, Vector2(x0+tam+8, o.y+19), t if t else "%+d%%" % dif, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, cor)
		else:
			_barras.draw_string(Estilo.media, Vector2(x0+tam+8, o.y+19), l[2].call(velha), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Estilo.APAGADO)

func _puxar(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_puxando = e.pressed
		_solta = 0
	elif e is InputEventMouseMotion and _puxando:
		_giro.x += e.relative.x*0.01
		_giro.y = clampf(_giro.y+e.relative.y*0.006, -0.9, 0.9)
		_solta = 0

func _process(dt: float) -> void:
	if not is_visible_in_tree() or not _modelo:
		return
	_solta += dt
	if not _puxando and _solta > 1.5: # volta a girar sozinha um pouco depois de largar
		_giro.x += dt*0.55
		_giro.y = lerpf(_giro.y, 0.12, minf(1, dt*2))
	_pivo.rotation = Vector3(0, _giro.x, 0)
	_pivo.basis = Basis(Vector3.RIGHT, _giro.y)*_pivo.basis
