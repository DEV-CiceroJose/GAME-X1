class_name Replica
extends Partida
## Partida online vista deste aparelho. Você se move na hora (previsão) e o servidor confirma;
## os outros aparecem 100 ms atrás, suavizados. Dano, paredes e rodadas só mudam quando o servidor manda.

signal enviar(m: Dictionary)
signal corrigiu(d: Vector3, salto: bool) ## quanto a sua posição mudou com a resposta do servidor

const ATRASO := 100.0
const PREVISTOS := ["tiro", "recarga", "recarregou", "troca", "passo", "pulo", "pouso", "lancou", "colocou"]
const BITS := ["pular", "correr", "agachar", "deitar", "atirar", "mirar", "recarregar", "granada", "carga"]
const MEU := ["x", "y", "z", "vx", "vy", "vz", "chao", "alt", "inclina", "atras", "mira", "coice", "abre", "espera", "recarga", "soltou", "passo", "correndo", "primaria", "vida", "vivo"]
const MEU_INT := ["slot", "granadas", "cargas"]
const PRONTO_VELHO := 40 ## fotos guardadas

var entrada := Jogador.Ordem.new() ## o que a pessoa está pedindo; a ordem do jogador é a que está sendo simulada
var pronto := false
var seq := 0
var maior_erro := 0.0
var _pendentes := []
var _lote := []
var _fotos := []
var _desvio := NAN
var _visto := 0.0 ## hora do servidor que está na tela
var _objs := {}

func _init(ini: Dictionary) -> void:
	super(ini.mapa, "rifle", int(ini.porTime))
	dificuldade = ini.dificuldade
	for j in jogadores:
		var e: Dictionary = ini.elenco[j.id]
		j.nome = e.nome
		j.piloto = false
		j.bot = null
		if e.builds:
			j.equipar(e.builds)
	eu = jogadores[int(ini.eu)]
	seq = int(ini.seq)
	for id in ini.quebrados:
		mundo.paineis[int(id)].vivo = false

func pedido() -> Jogador.Ordem:
	return entrada

func hora() -> float: ## relógio do servidor, em ms
	return Time.get_ticks_usec()/1000.0+(_desvio if is_finite(_desvio) else 0.0)

# aqui estas coisas só acontecem quando o servidor manda
func criar_granada(_g: Objeto) -> void:
	pass
func criar_carga(_c: Objeto) -> void:
	pass
func furar(_q: Mundo.Bloco, _dano: float) -> Array[Mundo.Bloco]:
	return []
func facada(_f: Dictionary, _tipo: String, _dano: float) -> Array[Mundo.Bloco]:
	return []
func ferir(_e: Jogador, _dano: float, _autor: Jogador, _cabeca: bool, _id: String) -> void:
	pass
func barulho(_j: Jogador, _raio: float) -> void:
	pass

func escolher(j: Jogador, id: String) -> void:
	super(j, id)
	if fase == "preparo":
		enviar.emit({ "t":"arma", "id":id })

func atualizar(dt: float) -> void:
	if not pronto or fase == "final":
		return
	relogio = maxf(0, relogio-dt)
	var via := _visto # o comando vale para o que estava na tela quando a pessoa decidiu
	_interpolar()
	_tique(dt, via)

func _ar(v: float, k: float) -> float:
	return floorf(v*k+0.5)/k

func _tique(dt: float, via: float) -> void:
	var o := entrada
	seq += 1
	var bits := 0
	for i in BITS.size():
		if o.get(BITS[i]):
			bits |= 1 << i
	var c := [seq, bits, _ar(clampf(o.wx, -1, 1), 1e3), _ar(clampf(o.wz, -1, 1), 1e3), _ar(eu.yaw, 1e5), _ar(clampf(eu.pitch, -1.5, 1.5), 1e5), o.slot, signf(o.inclinar), roundf(maxf(0, via))]
	o.recarregar = false
	o.granada = false
	o.carga = false
	var yaw := eu.yaw
	var pitch := eu.pitch
	_aplicar(c, dt)
	eu.yaw = yaw
	eu.pitch = pitch
	_pendentes.append(c)
	if _pendentes.size() > 120:
		_pendentes.pop_front()
	_lote.append(c)
	if _lote.size() >= 2:
		enviar.emit({ "t":"c", "c":_lote })
		_lote = []

func _aplicar(c: Array, dt: float) -> void: # igual ao aplicar() do servidor
	var o := eu.ordem
	for i in BITS.size():
		var on: bool = (c[1] >> i) & 1
		o.set(BITS[i], on or (BITS[i] == "recarregar" and o.recarregar))
	o.wx = c[2]
	o.wz = c[3]
	eu.yaw = c[4]
	eu.pitch = c[5]
	o.slot = c[6]
	o.inclinar = c[7]
	eu.semente = c[0]
	if eu.vivo:
		mexer(eu, dt)
		if fase == "jogo":
			usar_arma(eu, dt)

func receber(m: Dictionary) -> void:
	var d: float = m.ts-Time.get_ticks_usec()/1000.0
	_desvio = d if is_nan(_desvio) or d > _desvio else lerpf(_desvio, d, 0.02)
	var nova: bool = m.ev.any(func(e): return e.t == "preparo")
	var caidos: Array[Mundo.Bloco] = []
	fase = m.fase
	relogio = m.relogio
	placar = [int(m.placar[0]), int(m.placar[1])]
	atacante = int(m.atacante)
	rodada = int(m.rodada)
	if nova:
		caidos = mundo.consertar()
		_fotos.clear()
		_pendentes.clear()
		_objs.clear()
		for j in jogadores:
			j.algoz = null
			j.degrau = 0
	if nova or not pronto:
		eu.yaw = m.yaw
		eu.pitch = 0
	_fotos.append(m)
	if _fotos.size() > PRONTO_VELHO:
		_fotos.pop_front()
	for e in m.ev:
		for id in e.get("ids", []):
			mundo.paineis[int(id)].vivo = false
	for j in jogadores: # vida e queda valem na hora; só a posição espera a suavização
		if j != eu:
			j.vivo = int(m.js[j.id][12]) & 1
			j.vida = m.js[j.id][13]
	_corrigir(m.eu, nova or not pronto)
	if nova or not pronto: # no resto do tempo quem move os outros é o passo do jogo, sem tranco
		_interpolar()
	pronto = true
	for e in m.ev:
		var x := _evento(e)
		if e.t == "preparo":
			x.caidos = caidos
		elif e.t == "morte":
			x.e.algoz = x.autor
			x.autor.vida = e.vidaAutor
		elif e.t == "final":
			for j in jogadores:
				var s: Dictionary = e.stats[j.id]
				j.abates = int(s.abates)
				j.mortes = int(s.mortes)
				j.dano_feito = s.dano
				j.tiros = int(s.tiros)
				j.acertos = int(s.acertos)
				j.cabecas = int(s.cabecas)
		if x.get("j") == eu and e.t in PREVISTOS: # já mostrei na hora
			continue
		aviso.emit(e.t, x)

func _evento(e: Dictionary) -> Dictionary:
	var d := e.duplicate()
	for k in ["j", "e", "autor"]:
		if e.has(k):
			d[k] = jogadores[int(e[k])]
	if e.has("r"):
		d.rastros = e.r.map(func(r): return { "x":r[0], "y":r[1], "z":r[2], "n":_vetor(r[3]), "tipo":r[4] if r[4] else "", "alvo":r[5] == 1,
			"furos":r[6].map(func(f): return { "x":f[0], "y":f[1], "z":f[2], "n":_vetor(f[3]), "painel":mundo.paineis[int(f[4])] }) })
	if e.has("ids"):
		var l: Array[Mundo.Bloco] = []
		for id in e.ids:
			l.append(mundo.paineis[int(id)])
		d.caidos = l
	if e.has("pos"):
		d.c = { "x":e.pos[0], "y":e.pos[1], "z":e.pos[2] }
		d.g = d.c
	if e.has("time"):
		d.time = int(e.time)
	return d

func _vetor(n) -> Vector3:
	return Vector3(n[0], n[1], n[2]) if n else Vector3.ZERO

func _corrigir(est: Dictionary, salto: bool) -> void:
	var e := eu
	var antes := Vector3(e.x, e.y, e.z)
	var yaw := e.yaw
	var pitch := e.pitch
	var degrau := e.degrau
	for k in MEU:
		e.set(k, est[k])
	for k in MEU_INT:
		e.set(k, int(est[k]))
	e.pentes = est.pentes.map(func(n): return int(n))
	e.ordem.recarregar = est.rec
	var ack := int(est.ack)
	_pendentes = _pendentes.filter(func(c): return c[0] > ack)
	set_block_signals(true) # refaz calado o que o servidor ainda não viu
	for c in _pendentes:
		_aplicar(c, 1.0/60)
	set_block_signals(false)
	e.yaw = yaw
	e.pitch = pitch
	e.degrau = degrau
	var d := antes-Vector3(e.x, e.y, e.z)
	salto = salto or d.length() > 2.5
	if not salto:
		maior_erro = maxf(maior_erro, d.length())
	if salto or d.length() > 1e-4:
		corrigiu.emit(d, salto)

func _interpolar() -> void:
	if _fotos.is_empty():
		return
	var t := hora()-ATRASO
	_visto = t
	var i := _fotos.size()-1
	while i > 0 and _fotos[i].ts > t:
		i -= 1
	var a: Dictionary = _fotos[i]
	var b: Dictionary = _fotos[mini(i+1, _fotos.size()-1)]
	var k := 0.0 if b.ts == a.ts else clampf((t-a.ts)/(b.ts-a.ts), 0, 1)
	for j in jogadores:
		if j == eu:
			continue
		var A: Array = a.js[j.id]
		var B: Array = b.js[j.id]
		var U: Array = _fotos[-1].js[j.id]
		var f := int(B[12])
		j.x = lerpf(A[0], B[0], k)
		j.y = lerpf(A[1], B[1], k)
		j.z = lerpf(A[2], B[2], k)
		j.yaw = lerp_angle(A[3], B[3], k)
		j.pitch = lerpf(A[4], B[4], k)
		j.alt = lerpf(A[5], B[5], k)
		j.inclina = lerpf(A[6], B[6], k)
		j.atras = lerpf(A[7], B[7], k)
		j.mira = lerpf(A[8], B[8], k)
		j.coice = lerpf(A[9], B[9], k)
		j.vx = lerpf(A[10], B[10], k)
		j.vz = lerpf(A[11], B[11], k)
		j.vivo = int(U[12]) & 1
		j.chao = f & 2
		j.correndo = f & 4
		j.recarga = 0.5 if f & 8 else 0.0
		j.vida = U[13]
		j.slot = int(B[14])
		j.primaria = B[15]
		j.pentes[j.slot] = int(B[16])
	granadas.assign(b.granadas.map(func(g): return _objeto_visto(g, a.granadas, k)))
	cargas.assign(b.cargas.map(func(g): return _objeto_visto(g, a.cargas, k)))

func _objeto_visto(g: Array, antes: Array, k: float) -> Objeto:
	var id := int(g[0])
	if not _objs.has(id):
		_objs[id] = Objeto.new()
		_objs[id].id = id
	var o: Objeto = _objs[id]
	var v := g
	for h in antes:
		if h[0] == g[0]:
			v = h
	o.x = lerpf(v[1], g[1], k)
	o.y = lerpf(v[2], g[2], k)
	o.z = lerpf(v[3], g[3], k)
	if g.size() > 4:
		o.n = _vetor(g[4])
		o.bipe = g[5]
	return o
