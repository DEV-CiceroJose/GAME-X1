class_name Hud
extends Control
## Tudo o que aparece por cima do jogo, e os controles de toque do celular.

signal acao(nome: String)
signal olhar(d: Vector2)

const ALCANCE := 78.0

var p: Partida
var fov := 80.0
var mostra_fps := true
var ping := -1 ## só no online
var tocando := false ## controles de toque na tela
var tam := 1.0 ## tamanho dos botões de toque
var forca := 0.5 ## quanto o fundo deles cobre o cenário
var agachado := false
var deitado := false
# estado dos dedos
var andar := Vector2.ZERO
var correr := false
var pular := false
var atirar := false
var mirar := false
var inclinar := 0
var recuo := Vector2.ZERO
var _dedos := {}
var _alavanca := Vector2.ZERO
var _alavanca_on := false
# avisos
var _acerto := 0.0
var _acerto_cor := Color.WHITE
var _ferido := 0.0
var _feed := []
var _setas := [] # de onde veio cada tiro recebido
var _aviso := ["", "", 0.0]
var _dica := ""
var _pode_carga := false
var _quer_faca := false
var _quadros := 0
var _soma := 0.0
var _fps := 0
var aquecendo := false
var _batida := {} # botão tocado há pouco: acende para confirmar o toque

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func soltar() -> void:
	_dedos.clear()
	_batida.clear()
	andar = Vector2.ZERO
	correr = false
	pular = false
	atirar = false
	mirar = false
	inclinar = 0
	_alavanca_on = false

func acertou(d: Dictionary) -> void:
	_acerto = 0.4 if d.matou else 0.2
	_acerto_cor = Color("#ff5a45") if d.matou else Estilo.AMARELO if d.cabeca else Estilo.CREME

func feriu(d: Dictionary) -> void:
	_ferido = minf(1, _ferido+0.25+d.dano/90)
	if d.autor != d.e:
		_setas.append([d.autor, 1.1])

func avisar(titulo: String, texto := "", tempo := 2.0) -> void:
	_aviso = [titulo, texto, tempo]

func limpar() -> void:
	_feed.clear()
	_setas.clear()
	_ferido = 0
	_acerto = 0

func caiu(d: Dictionary) -> void:
	_feed.append([d.autor, d.arma, d.e, 4.0, d.cabeca])
	if _feed.size() > 4:
		_feed.pop_front()

func tique() -> void: ## a cada passo do jogo: o que dá para fazer com o que está na frente
	_dica = ""
	_pode_carga = false
	_quer_faca = false
	var j := p.eu
	if not j.vivo:
		var f := p.foco()
		_dica = "Assistindo "+f.nome if f != j else "Você caiu na própria explosão" if p.treino else ""
		return
	if p.fase != "jogo":
		return
	var e := p.olhos(j)
	var f := Partida.frente(j.yaw, j.pitch)
	var h := p.mundo.raio(e[0], e[1], e[2], f[0], f[1], f[2], 1.9)
	if h.painel:
		_quer_faca = h.tipo == "tabua" and j.slot != 2
		_pode_carga = h.tipo == "gesso" and j.cargas > 0
	if p.cargas.any(func(c): return Vector2(c.x-j.x, c.z-j.z).length() < p.R.cargaRaio+0.3):
		_dica = "Carga armada, afaste-se"
	elif _quer_faca:
		_dica = "Use a Faca nas tábuas" if tocando else "3 para usar a faca nas tábuas"
	elif _pode_carga:
		_dica = "Toque em Carga para abrir a parede" if tocando else "F para colocar a carga"

func _process(dt: float) -> void:
	_quadros += 1
	_soma += dt
	if _soma > 0.5:
		_fps = roundi(_quadros/_soma)
		_quadros = 0
		_soma = 0
	_acerto = maxf(0, _acerto-dt)
	_ferido = maxf(0, _ferido-dt*1.3)
	_aviso[2] -= dt
	for f in _feed:
		f[3] -= dt
	_feed = _feed.filter(func(f): return f[3] > 0)
	for f in _setas:
		f[1] -= dt
	_setas = _setas.filter(func(f): return f[1] > 0)
	for n in _batida.keys():
		_batida[n] -= dt
		if _batida[n] <= 0:
			_batida.erase(n)
	if is_visible_in_tree():
		queue_redraw()

# ---------- desenho ----------
static func bola(em: CanvasItem, c: Vector2, r: float, desenho: String, on := false, fundo := 0.5, alfa := 1.0, chama := false) -> void: ## botão redondo de toque; a lista de controles usa o mesmo desenho
	em.draw_circle(c, r, Color(Estilo.CREME if on else Estilo.TINTA, (0.92 if on else fundo)*alfa), true, -1, true)
	em.draw_arc(c, r, 0, TAU, 48, Color(Estilo.AMARELO if chama else Estilo.CREME, (1.0 if chama else 0.6)*alfa), 5 if chama else 2, true)
	var l := r*1.16
	em.draw_texture_rect(Estilo.icone(desenho), Rect2(c-Vector2.ONE*l/2, Vector2.ONE*l), false, Color(Estilo.TINTA if on else Estilo.AMARELO if chama else Estilo.CREME, alfa))

func _silhueta(id: String, r: Rect2, cor: Color, vira := false) -> void: # arma dentro do retângulo, sem esticar
	var e := minf(r.size.x/256, r.size.y/96)
	var t := Vector2(256, 96)*e
	var o := r.position+(r.size-t)/2
	draw_texture_rect(Estilo.icone("arma_"+id), Rect2(o, Vector2(-t.x if vira else t.x, t.y)), false, cor)

func _placa(r: Rect2, cor := Color(Estilo.TINTA, 0.72)) -> void:
	var s := Estilo.caixa(cor)
	s.set_corner_radius_all(6)
	draw_style_box(s, r)

func _escrever(t: String, pos: Vector2, tam: int, cor := Estilo.CREME, fonte: Font = Estilo.forte, lado := 0) -> void: # lado: -1 termina em pos, 0 centro, 1 começa em pos
	var w := fonte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var o := pos-Vector2(w if lado < 0 else w/2 if lado == 0 else 0.0, 0)
	draw_string_outline(fonte, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 6, Color(Estilo.TINTA, 0.75*cor.a))
	draw_string(fonte, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor)

func _draw() -> void:
	if not p:
		return
	if aquecendo: # desenha todas as letras uma vez em cada tamanho; a primeira vez de uma letra custa caro
		var t := " /%,.0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyzáàâãçéêíóôõú"
		for n in [18, 20, 22, 24, 26]:
			_escrever(t, size/2, n)
		for n in [22, 24, 28, 34, 40, 44, 54]:
			_escrever(t if n in [28, 54] else "0123456789:–", size/2, n, Estilo.CREME, Estilo.titulo)
	var j := p.foco()
	var a := p.arma(j)
	var c := size/2
	if _ferido > 0 or j.vida <= 35:
		var v := _ferido*0.55+(0.18 if j.vida <= 35 else 0.0)
		for i in 5:
			draw_rect(Rect2(Vector2.ONE*i*14, size-Vector2.ONE*i*28), Color(Estilo.VERMELHO, v*(1-i/5.0)), false, 14)
	if j.vivo and j == p.eu and p.fase != "preparo" and not j.correndo and not (a.pente and j.mira > 0.35): # mirando, quem manda é a mira da arma
		var r := 3+p.espalhamento(j)*size.y/2/tan(deg_to_rad(fov)/2)
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c+d*(r-1), c+d*(r+10), Color(0, 0, 0, 0.55), 4)
			draw_line(c+d*r, c+d*(r+9), Estilo.CREME, 2)
	if _acerto > 0:
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c+d*8, c+d*18, Color(_acerto_cor, minf(1, _acerto*8)), 3)
	for s in _setas:
		var g: float = j.yaw-atan2(j.x-s[0].x, j.z-s[0].z)
		var pts := PackedVector2Array()
		for q in [Vector2(0, -104), Vector2(20, -80), Vector2(0, -88), Vector2(-20, -80)]:
			pts.append(c+q.rotated(g))
		draw_colored_polygon(pts, Color(Estilo.VERMELHO, minf(1, s[1]*1.5)))
	_desenhar_vida(j, a)
	_desenhar_feed()
	if mostra_fps or ping > 150:
		_escrever("%d fps" % _fps+("   %d ms" % ping if ping >= 0 else ""), Vector2(recuo.x+(100 if tocando else 36), 40), 20, Estilo.APAGADO, Estilo.forte, 1)
	if not p.treino:
		_desenhar_placar(c.x)
	if _aviso[2] > 0:
		var al := minf(1, _aviso[2]*4)
		_escrever(_aviso[0], Vector2(c.x, c.y-118), 54, Color(Estilo.CREME, al), Estilo.titulo)
		_escrever(_aviso[1], Vector2(c.x, c.y-84), 24, Color(Estilo.CREME, al))
	if p.fase == "preparo":
		_desenhar_cartas()
	if _dica:
		var w := Estilo.forte.get_string_size(_dica, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		_placa(Rect2(c.x-w/2-18, c.y+104, w+36, 42))
		_escrever(_dica, Vector2(c.x, c.y+133), 24)
	if tocando:
		_desenhar_toque(j, a)

func _desenhar_vida(j: Jogador, a: Arma) -> void: # vida e munição, sempre sobre uma placa: dá para ler em cima de qualquer cenário
	var y := size.y-76
	var esq := recuo.x+28
	var dir := size.x-recuo.y-28
	if tocando:
		dir = minf(size.x/2+238, size.x-recuo.y-340*tam) # botões grandes em tela estreita empurram a placa
		esq = dir-476
	var mal := j.vida <= 35
	_placa(Rect2(esq, y, 226, 58))
	_escrever(str(int(j.vida)), Vector2(esq+18, y+43), 40, Estilo.VERMELHO if mal else Estilo.CREME, Estilo.titulo, 1)
	draw_rect(Rect2(esq+98, y+24, 110, 10), Color(Estilo.CREME, 0.2))
	draw_rect(Rect2(esq+98, y+24, 1.1*j.vida, 10), Estilo.VERMELHO if mal else Estilo.CREME)
	_placa(Rect2(dir-226, y, 226, 58))
	_silhueta(a.id, Rect2(dir-214, y+10, 92, 38), Estilo.APAGADO)
	if a.pente:
		if j.recarga > 0:
			_escrever(("%.1f" % j.recarga).replace(".", ","), Vector2(dir-18, y+41), 34, Estilo.AMARELO, Estilo.titulo, -1)
			draw_rect(Rect2(dir-226, y+52, 226*(1-j.recarga/a.recarga), 6), Estilo.AMARELO)
		else:
			var pouca: bool = j.pentes[j.slot] <= a.pente*0.25
			_escrever("/%d" % a.pente, Vector2(dir-16, y+42), 24, Estilo.APAGADO, Estilo.forte, -1)
			_escrever(str(j.pentes[j.slot]), Vector2(dir-56, y+43), 40, Estilo.VERMELHO if pouca else Estilo.CREME, Estilo.titulo, -1)
	if tocando or p.fase == "preparo" or _assistindo():
		return
	var armas := [j.primaria, "pistola", "faca"]
	for i in 3: # no teclado, a tecla vem junto
		var on := i == j.slot
		var r := Rect2(dir-150, y-168+i*54, 150, 46)
		_placa(r, Color(Estilo.CREME, 0.92) if on else Color(Estilo.TINTA, 0.6))
		_tecla(str(i+1), r.position+Vector2(20, 23), on)
		_silhueta(armas[i], Rect2(r.position+Vector2(42, 6), Vector2(98, 34)), Estilo.TINTA if on else Estilo.CREME)
	for i in 2:
		var n := j.cargas if i == 0 else j.granadas
		var r := Rect2(dir-150+i*78, y-228, 72, 52)
		var cor := Color(Estilo.AMARELO if i == 0 and _pode_carga else Estilo.CREME, 1.0 if n else 0.35)
		_placa(r, Color(Estilo.TINTA, 0.6))
		_tecla("F" if i == 0 else "G", r.position+Vector2(14, 15), false)
		draw_texture_rect(Estilo.icone("carga" if i == 0 else "granada"), Rect2(r.position+Vector2(20, 12), Vector2(30, 30)), false, cor)
		draw_string(Estilo.titulo, r.position+Vector2(54, 42), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, cor)

func _tecla(t: String, o: Vector2, escura: bool) -> void:
	var w := Estilo.forte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_string(Estilo.forte, o+Vector2(-w/2, 7), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Estilo.TINTA if escura else Estilo.AMARELO)

func _desenhar_feed() -> void: # no canto, para não tapar a mira
	var x := size.x-recuo.y-(14 if tocando else 28)
	var y := 96.0 if tocando else 24.0
	for f in _feed:
		var al := minf(1, f[3])
		var arma := "arma_"+str(f[1]) if Dados.armas.has(f[1]) else str(f[1])
		var wi := 78.0 if arma.begins_with("arma_") else 28.0
		var w0 := Estilo.forte.get_string_size(f[0].nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var w1 := Estilo.forte.get_string_size(f[2].nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var w := w0+w1+wi+48+(32.0 if f[4] else 0.0)
		var o := x-w
		_placa(Rect2(o, y, w, 36), Color(Estilo.TINTA, 0.72*al))
		draw_string(Estilo.forte, Vector2(o+12, y+26), f[0].nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(_cor(f[0]), al))
		o += w0+24
		if arma.begins_with("arma_"):
			_silhueta(f[1], Rect2(o, y+4, wi, 28), Color(Estilo.CREME, al), true)
		else:
			draw_texture_rect(Estilo.icone("caveira" if not arma in ["granada", "carga"] else arma), Rect2(o, y+4, 28, 28), false, Color(Estilo.CREME, al))
		o += wi+12
		if f[4]:
			draw_texture_rect(Estilo.icone("cabeca"), Rect2(o-6, y+5, 26, 26), false, Color(Estilo.VERMELHO, al))
			o += 32
		draw_string(Estilo.forte, Vector2(o, y+26), f[2].nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(_cor(f[2]), al))
		y += 42

func _cor(j: Jogador) -> Color:
	return Estilo.AMARELO if j.time == 0 else Color("#ff8576")

func _desenhar_placar(x: float) -> void:
	var s := maxi(0, ceili(p.relogio))
	var pouco := p.fase == "jogo" and s <= 15
	draw_rect(Rect2(x-62, 10, 124, 70), Color(Estilo.TINTA, 0.75))
	_escrever("–" if p.fase == "fim" else "%d:%02d" % [s/60, s%60], Vector2(x, 46), 34, Estilo.VERMELHO if pouco else Estilo.CREME, Estilo.titulo)
	_escrever("Preparo" if p.fase == "preparo" else "Ataque" if p.eu.time == p.atacante else "Defesa", Vector2(x, 71), 20, Estilo.APAGADO)
	for t in 2:
		var l := -1.0 if t == p.eu.time else 1.0
		var cor := Estilo.AMARELO if t == 0 else Estilo.VERMELHO
		_escrever(str(p.placar[t]), Vector2(x+l*92, 50), 44, cor, Estilo.titulo)
		for i in int(p.R.vitorias): # uma barrinha por rodada ganha
			draw_rect(Rect2(x+l*(78+i*17)-(13.0 if l < 0 else 0.0), 62, 13, 6), cor if i < p.placar[t] else Color(Estilo.TINTA, 0.7))
		if p.por_time > 1:
			var n := 0
			for j in p.jogadores:
				if j.time == t:
					draw_circle(Vector2(x+l*(128+n*24), 36), 8, cor if j.vivo else Color(Estilo.TINTA, 0.7), true, -1, true)
					n += 1

const FORCA := ["Dano", "Cadência", "Alcance"] # barras só para comparar as armas entre si
func _cartas() -> Array[Rect2]:
	var l: Array[Rect2] = []
	for i in Dados.primarias.size():
		l.append(Rect2(size.x/2-490+i*248, size.y-318, 236, 222))
	return l

func _desenhar_cartas() -> void:
	var rs := _cartas()
	_escrever("Toque para escolher a arma" if tocando else "Escolha a arma com 1 a 4", Vector2(size.x/2, rs[0].position.y-14), 22)
	for i in rs.size():
		var a := p.arma_de(p.eu, Dados.primarias[i])
		var on := p.eu.primaria == a.id
		var o := rs[i].position
		var cor := Estilo.TINTA if on else Estilo.CREME
		_placa(rs[i], Estilo.CREME if on else Color(Estilo.TINTA, 0.9))
		draw_string(Estilo.titulo, o+Vector2(16, 36), a.nome if tocando else "%d  %s" % [i+1, a.nome], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, cor)
		_silhueta(a.id, Rect2(o+Vector2(16, 46), Vector2(204, 62)), cor)
		draw_string(Estilo.media, o+Vector2(16, 132), a.desc, HORIZONTAL_ALIGNMENT_LEFT, 208, 20, cor)
		for k in 3:
			var v: float = [a.dano*a.balas/108, 0.068/a.cad, a.longe/100][k]
			var y := o.y+156+k*24
			draw_string(Estilo.forte, Vector2(o.x+16, y+6), FORCA[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, cor)
			draw_rect(Rect2(o.x+96, y-4, 124, 8), Color(cor, 0.2))
			draw_rect(Rect2(o.x+96, y-4, 124*sqrt(minf(1, v)), 8), cor if on else Estilo.AMARELO)

# ---------- toque ----------
const ARMA := Vector2(68, 33) # metade do slot de arma
func _botoes() -> Dictionary: # nome -> [centro, raio, desenho]
	var W := size.x-recuo.y
	var H := size.y
	var E := recuo.x
	var k := tam
	var d := func(x: float, y: float) -> Vector2: return Vector2(W-x*k, H-y*k) # presos ao canto: crescem para dentro da tela
	return {
		"atirar":[d.call(128, 218), 66.0*k, "atirar"], "mirar":[d.call(286, 168), 52.0*k, "mirar"], "pular":[d.call(66, 96), 48.0*k, "pular"],
		"agachar":[d.call(174, 64), 46.0*k, "agachar"], "deitar":[d.call(282, 58), 46.0*k, "deitar"], "recarregar":[d.call(272, 280), 45.0*k, "recarregar"],
		"carga":[d.call(60, 352), 47.0*k, "carga"], "granada":[d.call(168, 356), 47.0*k, "granada"],
		"esq":[Vector2(E+66*k, H-432*k), 44.0*k, "esq"], "dir":[Vector2(E+168*k, H-432*k), 44.0*k, "dir"],
		"arma1":[Vector2(W-370, 46), 33.0, p.eu.primaria], "arma2":[Vector2(W-226, 46), 33.0, "pistola"], "arma3":[Vector2(W-82, 46), 33.0, "faca"],
		"pausa":[Vector2(E+52, 48), 36.0, ""] }

func _distancia(n: String, b: Array, pos: Vector2) -> float: # até a borda do botão
	if n.begins_with("arma"):
		var d: Vector2 = (pos-b[0]).abs()-ARMA
		return maxf(d.x, d.y)
	return pos.distance_to(b[0])-b[1]

func _assistindo() -> bool: ## no preparo e depois de cair, o toque só serve para pausar (e escolher a arma)
	return p.fase == "preparo" or (not p.treino and not p.eu.vivo)

func _desenhar_toque(j: Jogador, a: Arma) -> void:
	var aceso := { "atirar":atirar, "mirar":mirar, "pular":pular, "agachar":agachado, "deitar":deitado, "esq":inclinar < 0, "dir":inclinar > 0, "arma1":j.slot == 0, "arma2":j.slot == 1, "arma3":j.slot == 2 }
	var apagado := { "carga":not j.cargas, "granada":not j.granadas, "mirar":a.zoom >= 1, "recarregar":not a.pente }
	var chama := { "carga":_pode_carga, "arma3":_quer_faca }
	var bs := _botoes()
	for n in bs:
		if _assistindo() and n != "pausa":
			continue
		var b: Array = bs[n]
		var on: bool = aceso.get(n, false) or _batida.has(n)
		var alfa := 0.35 if apagado.get(n, false) else 1.0
		if n == "pausa":
			draw_circle(b[0], b[1], Color(Estilo.TINTA, maxf(forca, 0.5)), true, -1, true)
			for s in [-8, 8]:
				draw_line(b[0]+Vector2(s, -12), b[0]+Vector2(s, 12), Estilo.CREME, 7)
		elif n.begins_with("arma"):
			_placa(Rect2(b[0]-ARMA, ARMA*2), Color(Estilo.CREME, 0.92) if on else Color(Estilo.TINTA, maxf(forca, 0.5)))
			_silhueta(b[2], Rect2(b[0]-Vector2(56, 22), Vector2(112, 44)), Estilo.TINTA if on else Estilo.CREME)
			if chama.get(n, false):
				draw_rect(Rect2(b[0]-ARMA, ARMA*2), Estilo.AMARELO, false, 4)
		else:
			bola(self, b[0], b[1], b[2], on, forca, alfa, chama.get(n, false))
			if n in ["carga", "granada"]: # quantas restam
				var o: Vector2 = b[0]+Vector2(0.72, 0.72)*b[1]
				var q := str(j.cargas if n == "carga" else j.granadas)
				draw_circle(o, 15, Color(Estilo.AMARELO if alfa == 1 else Estilo.APAGADO, 1), true, -1, true)
				draw_string(Estilo.titulo, o+Vector2(-Estilo.titulo.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x/2, 8), q, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Estilo.TINTA)
	if _assistindo():
		return
	var base := _alavanca if _alavanca_on else Vector2(recuo.x+170, size.y-190)
	draw_circle(base, ALCANCE+18, Color(Estilo.TINTA, 0.35), true, -1, true)
	draw_arc(base, ALCANCE+18, 0, TAU, 48, Color(Estilo.AMARELO if correr else Estilo.CREME, 0.5), 2, true)
	draw_circle(base+Vector2(andar.x, -andar.y)*ALCANCE, 34, Color(Estilo.AMARELO if correr else Estilo.CREME, 0.8 if _alavanca_on else 0.4), true, -1, true)

func toque(e: InputEvent) -> void:
	if e is InputEventScreenDrag:
		var d = _dedos.get(e.index)
		if d == null:
			return
		if d == "andar":
			_mover_alavanca(e.position)
		else:
			olhar.emit(e.relative)
		return
	if not e.pressed:
		var d = _dedos.get(e.index)
		_dedos.erase(e.index)
		if d == "andar":
			_alavanca_on = false
			andar = Vector2.ZERO
			correr = false
		elif d == "atirar":
			atirar = false
		elif d == "pular":
			pular = false
		return
	if p.fase == "preparo":
		var rs := _cartas()
		for i in rs.size():
			if rs[i].grow(5).has_point(e.position):
				acao.emit("primaria%d" % i)
				return
	var bs := _botoes()
	var melhor := ""
	var perto := 12.0 # folga em volta do botão
	for n in bs:
		if _assistindo() and n != "pausa":
			continue
		var d := _distancia(n, bs[n], e.position)
		if d < perto:
			perto = d
			melhor = n
	if melhor:
		_batida[melhor] = 0.12
	match melhor:
		"":
			if e.position.x < size.x*0.42 and not _alavanca_on:
				_dedos[e.index] = "andar"
				_alavanca_on = true
				_alavanca = e.position
			else:
				_dedos[e.index] = "olhar"
		"atirar": # dá para arrastar e mirar com o dedo no botão
			atirar = true
			_dedos[e.index] = "atirar"
		"pular":
			pular = true
			_dedos[e.index] = "pular"
		"mirar":
			mirar = not mirar
			_dedos[e.index] = "olhar"
		"esq":
			inclinar = 0 if inclinar == -1 else -1
		"dir":
			inclinar = 0 if inclinar == 1 else 1
		_:
			if melhor.begins_with("arma"):
				mirar = false
			acao.emit(melhor)

func _mover_alavanca(pos: Vector2) -> void:
	var d := pos-_alavanca
	var f := d.length()
	var v := d.limit_length(ALCANCE)/ALCANCE
	andar = Vector2(v.x, -v.y) if f > ALCANCE*0.16 else Vector2.ZERO
	correr = f > ALCANCE*1.2 and andar.y > 0.72
