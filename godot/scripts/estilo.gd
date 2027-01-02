class_name Estilo
## Cores e letras do jogo, as mesmas da versão web.

const TINTA := Color("#17262b")
const TINTA2 := Color("#2b3d43")
const CREME := Color("#fff4dd")
const AMARELO := Color("#ffc12e")
const VERMELHO := Color("#f2503f")
const APAGADO := Color("#b9c4c0")
const BORDA := Color("#e8dabd")

static var media: Font = load("res://fontes/barlow-500.woff2")
static var forte: Font = load("res://fontes/barlow-700.woff2")
static var titulo: Font = load("res://fontes/barlow-800.woff2")

static var _icones := {}
static func icone(nome: String) -> Texture2D: ## branco; a cor vem na hora de desenhar
	if not _icones.has(nome):
		_icones[nome] = load("res://icones/%s.png" % nome)
	return _icones[nome]

static func caixa(cor: Color, margem := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.set_corner_radius_all(4)
	s.content_margin_left = margem
	s.content_margin_right = margem
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

static func botao(texto: String, acao: Callable, forte_ := false, desenho := "") -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size.y = 80 if forte_ else 60
	if desenho:
		b.icon = icone(desenho)
		b.add_theme_constant_override("icon_max_width", 38 if forte_ else 30)
		b.add_theme_constant_override("h_separation", 14)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_override("font", titulo if forte_ else forte)
	b.add_theme_font_size_override("font_size", 36 if forte_ else 25)
	pintar(b, forte_)
	b.pressed.connect(acao)
	return b

static func pintar(b: Button, forte_ := false, marcado := false) -> void:
	var fundo := AMARELO if forte_ else CREME if marcado else TINTA2
	var letra := TINTA if forte_ or marcado else CREME
	b.add_theme_stylebox_override("normal", caixa(fundo))
	b.add_theme_stylebox_override("hover", caixa(fundo.lightened(0.08)))
	b.add_theme_stylebox_override("pressed", caixa(fundo.darkened(0.12)))
	var foco := caixa(Color.TRANSPARENT)
	foco.set_border_width_all(3)
	foco.border_color = AMARELO if not forte_ else CREME
	b.add_theme_stylebox_override("focus", foco)
	for n in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(n, letra)
		b.add_theme_color_override(n.replace("font", "icon").replace("icon_color", "icon_normal_color"), letra)

static func figura(nome: String, tam: Vector2, cor := CREME) -> TextureRect:
	var t := TextureRect.new()
	t.texture = icone(nome)
	t.custom_minimum_size = tam
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.modulate = cor
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

static func texto(t: String, tam: int, cor := CREME, fonte: Font = media) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", fonte)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
