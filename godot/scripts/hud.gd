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

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

func soltar() -> void:
	_dedos.clear()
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
	var com: String = Dados.armas[d.arma].nome if Dados.armas.has(d.arma) else str(d.arma).capitalize()
	_feed.append([d.autor, com+(" na cabeça" if d.cabeca else ""), d.e, 4.0])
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
	if is_visible_in_tree():
		queue_redraw()

# ---------- desenho ----------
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
		for tam in [19, 20, 22, 24, 25, 26]:
			_escrever(t, size/2, tam)
		for tam in [22, 34, 40, 44, 54]:
			_escrever(t if tam == 54 else "0123456789:–", size/2, tam, Estilo.CREME, Estilo.titulo)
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
	# vida e munição
	var esq := recuo.x+36
	var dir := size.x-recuo.y-36
	var base := size.y-40
	if tocando:
		esq = c.x-250
		dir = c.x+70
	draw_rect(Rect2(esq, base, 190, 10), Color(Estilo.TINTA, 0.7))
	draw_rect(Rect2(esq, base, 1.9*j.vida, 10), Estilo.VERMELHO if j.vida <= 35 else Estilo.CREME)
	_escrever(str(int(j.vida)), Vector2(esq, base-10), 40, Estilo.VERMELHO if j.vida <= 35 else Estilo.CREME, Estilo.titulo, 1)
	if a.pente:
		var pouca: bool = j.pentes[j.slot] <= a.pente*0.25
		if j.recarga > 0:
			_escrever("Recarregando", Vector2(dir, base-10), 26, Estilo.AMARELO, Estilo.forte, -1)
			draw_rect(Rect2(dir-190, base, 190, 10), Color(Estilo.TINTA, 0.7))
			draw_rect(Rect2(dir-190, base, 190*(1-j.recarga/a.recarga), 10), Estilo.AMARELO)
		else:
			_escrever(" / %d" % a.pente, Vector2(dir, base-10), 24, Estilo.APAGADO, Estilo.forte, -1)
			_escrever(str(j.pentes[j.slot]), Vector2(dir-52, base-10), 44, Estilo.VERMELHO if pouca else Estilo.CREME, Estilo.titulo, -1)
	if not tocando and p.fase != "preparo":
		var nomes := [Dados.armas[j.primaria].nome, "Pistola", "Faca"]
		for i in 3:
			_escrever("%d  %s" % [i+1, nomes[i]], Vector2(dir, base-140+i*30), 22, Estilo.AMARELO if i == j.slot else Estilo.APAGADO, Estilo.forte, -1)
		_escrever("F  Carga %d" % j.cargas, Vector2(dir, base-215), 22, Estilo.CREME if j.cargas else Color(Estilo.APAGADO, 0.5), Estilo.forte, -1)
		_escrever("G  Granada %d" % j.granadas, Vector2(dir, base-185), 22, Estilo.CREME if j.granadas else Color(Estilo.APAGADO, 0.5), Estilo.forte, -1)
	var y := 78.0 if p.treino else 122.0
	for f in _feed:
		var partes := [[f[0].nome, _cor(f[0])], [f[1], Estilo.APAGADO], [f[2].nome, _cor(f[2])]]
		var larg := 24.0
		for q in partes:
			larg += Estilo.forte.get_string_size(q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var x := c.x-larg/2
		for q in partes:
			_escrever(q[0], Vector2(x, y), 22, Color(q[1], minf(1, f[3])), Estilo.forte, 1)
			x += 12+Estilo.forte.get_string_size(q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		y += 28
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
		_escrever(_dica, Vector2(c.x, c.y+130), 25)
	if tocando:
		_desenhar_toque(j, a)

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
		l.append(Rect2(size.x/2-458+i*232, size.y-312, 220, 178))
	return l

func _desenhar_cartas() -> void:
	var rs := _cartas()
	_escrever("Toque para escolher a arma" if tocando else "Escolha a arma com 1 a 4", Vector2(size.x/2, rs[0].position.y-14), 22)
	for i in rs.size():
		var a := p.arma_de(p.eu, Dados.primarias[i])
		var on := p.eu.primaria == a.id
		var o := rs[i].position
		var cor := Estilo.TINTA if on else Estilo.CREME
		draw_rect(rs[i], Estilo.CREME if on else Color(Estilo.TINTA, 0.88))
		draw_string(Estilo.titulo, o+Vector2(16, 36), a.nome if tocando else "%d  %s" % [i+1, a.nome], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, cor)
		draw_string(Estilo.media, o+Vector2(16, 62), a.desc, HORIZONTAL_ALIGNMENT_LEFT, 196, 19, cor)
		for k in 3:
			var v: float = [a.dano*a.balas/108, 0.068/a.cad, a.longe/100][k]
			var y := o.y+92+k*28
			draw_string(Estilo.forte, Vector2(o.x+16, y+6), FORCA[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, cor)
			draw_rect(Rect2(o.x+96, y-4, 108, 8), Color(cor, 0.2))
			draw_rect(Rect2(o.x+96, y-4, 108*sqrt(minf(1, v)), 8), cor if on else Estilo.AMARELO)

# ---------- toque ----------
func _botoes() -> Dictionary: # nome -> [centro, raio, texto]
	var W := size.x-recuo.y
	var H := size.y
	var E := recuo.x
	return {
		"atirar":[Vector2(W-128, H-218), 64.0, "Atirar"], "mirar":[Vector2(W-282, H-160), 50.0, "Mira"], "pular":[Vector2(W-66, H-92), 46.0, "Pular"],
		"agachar":[Vector2(W-172, H-62), 44.0, "Agachar"], "deitar":[Vector2(W-272, H-56), 42.0, "Deitar"], "recarregar":[Vector2(W-268, H-272), 44.0, "Recarga"],
		"carga":[Vector2(W-60, H-342), 46.0, "Carga"], "granada":[Vector2(W-168, H-346), 46.0, "Granada"],
		"esq":[Vector2(E+64, H-430), 40.0, "Inclina"], "dir":[Vector2(E+160, H-430), 40.0, "Inclina"],
		"arma1":[Vector2(W-300, 50), 44.0, Dados.armas[p.eu.primaria].nome], "arma2":[Vector2(W-196, 50), 44.0, "Pistola"], "arma3":[Vector2(W-92, 50), 44.0, "Faca"],
		"pausa":[Vector2(E+50, 48), 34.0, ""] }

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
		var on: bool = aceso.get(n, false)
		var alfa := 0.35 if apagado.get(n, false) else 1.0
		draw_circle(b[0], b[1], Color(Estilo.CREME if on else Estilo.TINTA, (0.85 if on else 0.5)*alfa), true, -1, true)
		draw_arc(b[0], b[1], 0, TAU, 40, Color(Estilo.AMARELO if chama.get(n, false) else Estilo.CREME, (1.0 if chama.get(n, false) else 0.55)*alfa), 4 if chama.get(n, false) else 2, true)
		var cor := Color(Estilo.TINTA if on else Estilo.CREME, alfa)
		if n == "pausa":
			for s in [-7, 7]:
				draw_line(b[0]+Vector2(s, -11), b[0]+Vector2(s, 11), cor, 6)
			continue
		var t: String = b[2]
		var tam := 24 if n == "atirar" else 19
		var w := Estilo.forte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		var sobe := 0.0
		if n in ["carga", "granada", "esq", "dir"]:
			var k := str(j.cargas) if n == "carga" else str(j.granadas) if n == "granada" else ""
			sobe = -5
			if k:
				draw_string(Estilo.titulo, b[0]+Vector2(-5, 26), k, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, cor)
			else:
				var s := -1.0 if n == "esq" else 1.0
				draw_colored_polygon([b[0]+Vector2(11*s, 17), b[0]+Vector2(-7*s, 9), b[0]+Vector2(-7*s, 25)], cor)
		draw_string(Estilo.forte, b[0]+Vector2(-w/2, 7+sobe), t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor)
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
		var d: float = e.position.distance_to(bs[n][0])-bs[n][1]
		if d < perto:
			perto = d
			melhor = n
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
