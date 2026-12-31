class_name Partida
extends RefCounted
## Regras da partida, iguais às do jogo web. Não sabe nada de tela: só avisa o que aconteceu pelo sinal "aviso".
## Dois jeitos: partida em rodadas (com bots nas vagas) e treino com alvos.

signal aviso(tipo: String, d: Dictionary)

const RAIO := 0.3
const DEITADO := 0.52
const ALVOS := 3

class Sorteio: ## sorteio com semente: servidor e aparelho espalham as balas exatamente igual
	var s: int
	func _init(semente: int) -> void:
		s = ((semente ^ 0x9e3779b9) & 0xffffffff)*0x85ebca6b & 0xffffffff
	func n() -> float:
		s = (s+0x6d2b79f5) & 0xffffffff
		var t := (s ^ (s >> 15))*(1 | s) & 0xffffffff
		t = ((t+((t ^ (t >> 7))*(61 | t) & 0xffffffff)) & 0xffffffff) ^ t
		return float((t ^ (t >> 14)) & 0xffffffff)/4294967296.0

class Acaso: ## sorteio comum; os testes trocam por um com semente
	func n() -> float:
		return randf()

class Objeto: ## granada voando ou carga na parede
	var id: int
	var dono: Jogador
	var x: float
	var y: float
	var z: float
	var vx := 0.0
	var vy := 0.0
	var vz := 0.0
	var n := Vector3.ZERO ## só nas cargas
	var t: float
	var bipe := 0.0

var R: Dictionary = Dados.regras
var mundo: Mundo
var mapa_id: String
var jogadores: Array[Jogador] = []
var eu: Jogador
var fase := "jogo" ## preparo, jogo, fim (da rodada) ou final
var tempo := 0.0
var treino := true
var por_time := 1
var dificuldade := "normal"
var placar := [0, 0]
var rodadas := [] ## quem ganhou cada uma
var rodada := 0
var relogio := 0.0
var atacante := 0
var comeco := 0
var acaso = Acaso.new()
var olhar_cada := 3 ## os bots olham em volta a cada 3 passos (20 vezes por segundo); 1 dá o mesmo resultado da web
var granadas: Array[Objeto] = []
var cargas: Array[Objeto] = []
var _prox := 0

func _init(mapa := "casa", primaria := "rifle", quantos := 0) -> void: ## quantos por time; 0 é o treino
	mapa_id = mapa
	mundo = Mundo.new(Dados.mapas[mapa])
	treino = quantos == 0
	por_time = maxi(1, quantos)
	for i in 1+ALVOS if treino else quantos*2:
		var j := Jogador.new()
		j.id = i
		j.time = mini(i, 1) if treino else i/quantos
		j.vaga = maxi(0, i-1) if treino else i%quantos
		j.alvo = treino and i > 0
		j.piloto = not treino and i > 0
		j.nome = "Alvo %d" % i if j.alvo else "Você"
		j.primaria = primaria if i == 0 else "rifle"
		jogadores.append(j)
	eu = jogadores[0]
	comecar("normal")

func comecar(nivel: String) -> void: ## placar zerado
	dificuldade = nivel
	placar = [0, 0]
	rodadas = []
	rodada = 0
	comeco = 0 if acaso.n() < 0.5 else 1
	var nomes := Dados.nomes.duplicate()
	nomes.shuffle()
	for j in jogadores:
		j.tiros = 0
		j.acertos = 0
		j.abates = 0
		j.mortes = 0
		j.cabecas = 0
		j.dano_feito = 0
		if j.alvo:
			continue
		if j.piloto:
			j.nome = nomes.pop_back()
		j.bot = Bot.new(self, j, Dados.dificuldades[nivel if j.time else "normal"]) # o parceiro é sempre normal
	if treino:
		recomecar()
	else:
		nova_rodada()

func soltar() -> void: ## chame antes de jogar a partida fora: desfaz os laços que segurariam a memória
	for j in jogadores:
		j.bot = null
		j.algoz = null
	mundo.soltar()

func nova_rodada() -> void:
	rodada += 1
	fase = "preparo"
	relogio = R.preparo
	granadas.clear()
	cargas.clear()
	atacante = (comeco+rodada)%2 # os lados trocam a cada rodada
	var caidos := mundo.consertar()
	var vagas := [null, null]
	vagas[atacante] = _sortear(mundo.mapa.ataque)
	vagas[1-atacante] = _sortear(mundo.mapa.defesa)
	for j in jogadores:
		var v: Array = vagas[j.time][j.vaga]
		if j.piloto:
			j.primaria = _sortear(Dados.primarias)
		_nascer(j, v[0], v[1])
		if j.time != atacante:
			j.yaw = atan2(-v[0], -v[1])+PI
		j.bot.reiniciar()
	aviso.emit("preparo", { "caidos":caidos })

func _sortear(l: Array) -> Variant:
	return l[int(acaso.n()*l.size())]

func vivos(t: int) -> Array[Jogador]:
	return jogadores.filter(func(j): return j.time == t and j.vivo)

func foco() -> Jogador: ## quem a câmera acompanha: quem caiu assiste ao parceiro
	if eu.vivo or treino or fase == "final":
		return eu
	var l := vivos(eu.time)
	return l[0] if l else eu

func encerrar(time: int, motivo: String) -> void:
	placar[time] += 1
	rodadas.append(time)
	fase = "fim"
	relogio = R.fim
	aviso.emit("fimRodada", { "time":time, "motivo":motivo })

func barulho(j: Jogador, raio: float) -> void:
	for e in jogadores:
		if e.time != j.time and e.vivo and e.bot:
			e.bot.ouvir(j, raio)

func recomecar() -> void:
	var caidos := mundo.consertar()
	granadas.clear()
	cargas.clear()
	tempo = 0
	var inicio: Array = mundo.mapa.ataque[0][0]
	for j in jogadores:
		if j.alvo:
			_por_alvo(j)
		else:
			_nascer(j, inicio[0], inicio[1])
	aviso.emit("recomecou", { "caidos":caidos })

func _nascer(j: Jogador, x: float, z: float) -> void:
	j.x = x
	j.y = 0
	j.z = z
	j.vx = 0
	j.vy = 0
	j.vz = 0
	j.yaw = atan2(x, z)
	j.pitch = 0
	j.coice = 0
	j.abre = 0
	j.vida = R.vida
	j.vivo = true
	j.chao = true
	j.degrau = 0
	j.queda = 0
	j.alt = 1.8
	j.atras = 0
	j.inclina = 0
	j.correndo = false
	j.slot = 0
	j.espera = 0
	j.recarga = 0
	j.mira = 0
	j.soltou = true
	j.passo = 0
	j.algoz = null
	j.granadas = int(R.granadas)
	j.cargas = int(R.cargas)
	j.ordem = Jogador.Ordem.new()
	encher(j)

func _por_alvo(j: Jogador) -> void: # posto livre, longe dos outros alvos e de quem joga
	var livres: Array = mundo.mapa.postos.filter(func(p): return jogadores.all(func(o): return o == j or not o.vivo or Vector2(o.x-p[0], o.z-p[1]).length() > 2.5) and mundo.livre(p[0], 0, p[1], RAIO, 1.75))
	var p: Array = (livres if livres else mundo.mapa.postos).pick_random()
	_nascer(j, p[0], p[1])
	j.yaw = randf()*TAU

func encher(j: Jogador) -> void:
	j.pentes = [arma_de(j, j.primaria).pente, Dados.armas.pistola.pente, 0]

func arma_id(j: Jogador) -> String:
	return j.primaria if j.slot == 0 else "pistola" if j.slot == 1 else "faca"

func arma(j: Jogador) -> Arma:
	return arma_de(j, arma_id(j))

func arma_de(j: Jogador, id: String) -> Arma: ## com as peças que a pessoa montou
	return j.armas.get(id, Dados.armas[id])

func escolher(j: Jogador, id: String) -> void:
	if not treino and fase != "preparo":
		return
	j.primaria = id
	j.recarga = 0
	encher(j)
	aviso.emit("troca", { "j":j })

static func frente(yaw: float, pitch: float) -> PackedFloat64Array:
	var c := cos(pitch)
	return [-sin(yaw)*c, sin(pitch), -cos(yaw)*c]

func olhos(j: Jogador) -> PackedFloat64Array: ## posição da câmera, já com a inclinação e sem atravessar parede
	var s := j.inclina*0.45
	var y := j.y+j.alt-0.2-absf(j.inclina)*0.08
	var dx := cos(j.yaw)*signf(s)
	var dz := -sin(j.yaw)*signf(s)
	var d := absf(s)
	if d > 0.02:
		d = maxf(0, minf(d, mundo.raio(j.x, y, j.z, dx, 0, dz, d+0.12).t-0.12))
	return [j.x+dx*d, y, j.z+dz*d]

func atualizar(dt: float) -> void:
	if treino:
		_atualizar_treino(dt)
		return
	if fase == "final":
		return
	tempo += dt
	relogio -= dt
	for j in jogadores:
		if j.vivo:
			if j.piloto:
				j.bot.pensar(dt)
			mexer(j, dt)
			if fase == "jogo":
				usar_arma(j, dt)
	mover_granadas(dt)
	cuidar_cargas(dt)
	if fase == "preparo" and relogio <= 0:
		fase = "jogo"
		relogio = R.rodada
		aviso.emit("valendo", {})
	elif fase == "jogo":
		var a := vivos(0).size()
		var b := vivos(1).size()
		if not a or not b:
			encerrar(0 if a else 1 if b else 1-atacante, "eliminacao")
		elif relogio <= 0:
			encerrar(1-atacante, "tempo")
	elif fase == "fim" and relogio <= 0:
		if placar.max() >= R.vitorias:
			fase = "final"
			aviso.emit("final", {})
		else:
			nova_rodada()

func _atualizar_treino(dt: float) -> void:
	tempo += dt
	for j in jogadores:
		if j.vivo:
			if j.alvo:
				_pensar_alvo(j)
			mexer(j, dt)
			usar_arma(j, dt)
		elif j.volta > 0:
			j.volta -= dt
			if j.volta <= 0:
				if j.alvo:
					_por_alvo(j)
				else:
					var p: Array = mundo.mapa.ataque[0][0]
					_nascer(j, p[0], p[1])
				aviso.emit("voltou", { "j":j })
	mover_granadas(dt)
	cuidar_cargas(dt)
	if granadas.is_empty() and eu.granadas == 0:
		eu.granadas = int(R.granadas)
	if cargas.is_empty() and eu.cargas == 0:
		eu.cargas = int(R.cargas)

func _pensar_alvo(j: Jogador) -> void: # o primeiro alvo anda de um lado para o outro; os outros ficam parados
	if j.vaga:
		return
	var lado := 1.0 if fmod(tempo, 3.2) < 1.6 else -1.0
	j.ordem.wx = cos(j.yaw)*lado*0.6
	j.ordem.wz = -sin(j.yaw)*lado*0.6

func mexer(j: Jogador, dt: float) -> void:
	var o := j.ordem
	var a := arma(j)
	var preso := fase == "preparo"
	var wx := 0.0 if preso else o.wx
	var wz := 0.0 if preso else o.wz
	var m := sqrt(wx*wx+wz*wz)
	if m > 1:
		wx /= m
		wz /= m
	# agachar e deitar (só levanta se couber)
	var quer := DEITADO if o.deitar else 1.25 if o.agachar else 1.8
	var nova := j.alt+(quer-j.alt)*minf(1, dt*(8.0 if o.deitar or j.alt < 1.1 else 13.0))
	if nova < j.alt or mundo.livre(j.x, j.y, j.z, RAIO, nova-0.05):
		j.alt = nova
	var para_frente := m > 0.1 and (wx*-sin(j.yaw)+wz*-cos(j.yaw))/minf(1, m) > 0.45
	j.correndo = o.correr and para_frente and not o.agachar and j.alt > 1.4 and not o.mirar and not o.atirar and j.recarga == 0
	j.inclina += ((0.0 if j.correndo or j.alt < 1 else o.inclinar)-j.inclina)*minf(1, dt*12)
	j.mira += ((1.0 if o.mirar and j.recarga == 0 and a.zoom < 1 and not preso else 0.0)-j.mira)*minf(1, dt*13*a.pontaria)
	var v: float = (R.correr if j.correndo else R.andar)*a.vel*(1-0.4*j.mira)*(0.3 if j.alt < 0.9 else 0.55 if j.alt < 1.5 else 1.0)
	var k := 1-exp(-dt*(14.0 if j.chao else 3.0))
	j.vx += (wx*v-j.vx)*k
	j.vz += (wz*v-j.vz)*k
	if o.pular and j.chao and not preso and j.alt > 1.1:
		j.vy = R.pulo
		j.chao = false
		aviso.emit("pulo", { "j":j })
	j.vy -= R.gravidade*dt
	var no_ar := not j.chao
	mundo.mover(j, dt, RAIO, j.alt-0.05)
	if no_ar and j.chao and j.queda > 4:
		aviso.emit("pouso", { "j":j })
	if j.alt < 1: # deitado, o corpo encolhe em vez de atravessar a parede
		j.atras = minf(1.35, mundo.raio(j.x, j.y+0.25, j.z, sin(j.yaw), 0, cos(j.yaw), 1.35).t)
	else:
		j.atras = 0
	j.degrau *= exp(-dt*14)
	if j.chao:
		j.passo += sqrt(j.vx*j.vx+j.vz*j.vz)*dt
		if j.passo > 2.1:
			j.passo = 0
			aviso.emit("passo", { "j":j })
			if j.alt > 1.4:
				barulho(j, 9 if j.correndo else 4)
	j.coice *= exp(-dt*9)
	j.abre *= exp(-dt*7)

func espalhamento(j: Jogador) -> float:
	var a := arma(j)
	var vel: float = sqrt(j.vx*j.vx+j.vz*j.vz)/R.andar
	return (a.spread+(a.mira-a.spread)*j.mira)*(1+0.45*vel+(0.0 if j.chao else 1.0)-(0.35 if j.alt < 0.9 else 0.2 if j.alt < 1.5 else 0.0))+j.abre*(1-0.6*j.mira)+(0.0 if j.chao else 0.01)

func usar_arma(j: Jogador, dt: float) -> void:
	var o := j.ordem
	j.espera = maxf(0, j.espera-dt)
	if o.slot != j.slot and o.slot >= 0 and o.slot < 3:
		j.slot = o.slot
		j.recarga = 0
		j.espera = 0.25
		j.mira = 0
		j.soltou = false
		aviso.emit("troca", { "j":j })
	var a := arma(j)
	if j.recarga > 0:
		j.recarga -= dt
		if j.recarga <= 0:
			j.recarga = 0
			j.pentes[j.slot] = a.pente
			aviso.emit("recarregou", { "j":j })
	if not o.atirar:
		j.soltou = true
	if a.pente and j.recarga == 0 and j.pentes[j.slot] < a.pente and (o.recarregar or j.pentes[j.slot] == 0) and j.espera == 0:
		j.recarga = a.recarga
		aviso.emit("recarga", { "j":j })
	if j.espera == 0: # R apertado entre dois tiros fica guardado
		o.recarregar = false
	if o.granada and j.granadas > 0:
		j.granadas -= 1
		var f := frente(j.yaw, j.pitch+0.1)
		var e := olhos(j)
		var g := _objeto(j, e[0], e[1], e[2], 1.6)
		g.vx = f[0]*13+j.vx*0.4
		g.vy = f[1]*13+1
		g.vz = f[2]*13+j.vz*0.4
		criar_granada(g)
		aviso.emit("lancou", { "j":j })
	if o.carga and j.cargas > 0:
		var h := alvo_carga(j)
		if h:
			var e := olhos(j)
			var f := frente(j.yaw, j.pitch)
			j.cargas -= 1
			var c := _objeto(j, e[0]+f[0]*h.t, minf(1.5, maxf(0.9, e[1]+f[1]*h.t)), e[2]+f[2]*h.t, R.cargaTempo)
			c.n = Vector3(h.nx, 0, h.nz)
			criar_carga(c)
			aviso.emit("colocou", { "j":j })
	o.granada = false
	o.carga = false
	if not o.atirar or not (a.auto or j.soltou) or j.espera > 0 or j.recarga > 0 or (a.pente and not j.pentes[j.slot]):
		return
	j.soltou = false
	j.espera = a.cad
	disparar(j, a)

# ---------- pontos que a partida online troca (replica.gd): lá, só o servidor decide ----------
func pedido() -> Jogador.Ordem: ## onde a tela escreve o que a pessoa quer fazer
	return eu.ordem

func criar_granada(g: Objeto) -> void:
	granadas.append(g)

func criar_carga(c: Objeto) -> void:
	cargas.append(c)

func furar(q: Mundo.Bloco, dano: float) -> Array[Mundo.Bloco]:
	return mundo.danificar(q, dano)

func facada(f: Dictionary, tipo: String, dano: float) -> Array[Mundo.Bloco]:
	return mundo.estourar(f.x, f.y, f.z, 1.05 if tipo == "tabua" else 0.45, dano, tipo)

func _objeto(dono: Jogador, x: float, y: float, z: float, t: float) -> Objeto:
	var g := Objeto.new()
	_prox += 1
	g.id = _prox
	g.dono = dono
	g.x = x
	g.y = y
	g.z = z
	g.t = t
	return g

func alvo_carga(j: Jogador) -> Mundo.Batida: ## parede ao alcance da mão, ou null
	var e := olhos(j)
	var f := frente(j.yaw, j.pitch)
	var h := mundo.raio(e[0], e[1], e[2], f[0], f[1], f[2], 2.2)
	return h if h.painel and h.ny == 0 else null

func disparar(j: Jogador, a: Arma) -> void:
	if a.pente:
		j.pentes[j.slot] -= 1
	j.tiros += 1
	var sp := espalhamento(j)
	var o := olhos(j)
	var danos := {}
	var rastros := []
	var caidos: Array[Mundo.Bloco] = []
	var sorte = Sorteio.new(j.semente) if j.semente else acaso
	var cabeca := false
	for b in a.balas:
		var r: float = sqrt(sorte.n())*sp
		var an: float = sorte.n()*PI*2
		var d := frente(j.yaw+cos(an)*r, j.pitch+j.coice+sin(an)*r)
		var moles: Array[Mundo.Batida] = []
		var w := mundo.raio(o[0], o[1], o[2], d[0], d[1], d[2], a.corpo if a.corpo else 90.0, moles)
		var t := w.t
		var alvo: Jogador = null
		var cab := false
		for e in jogadores:
			if not e.vivo or e.time == j.time:
				continue
			for c in corpo(e, 0.3 if a.corpo else 0.0):
				var h := mundo.raio_caixa(o[0], o[1], o[2], d[0], d[1], d[2], c)
				if h >= 0 and h < t:
					t = h
					alvo = e
					cab = false
			var hc := mundo.raio_caixa(o[0], o[1], o[2], d[0], d[1], d[2], cabeca_de(e))
			if hc >= 0 and hc < t:
				t = hc
				alvo = e
				cab = true
		var forca := 1.0
		var furos := []
		for m in moles: # gesso e tábua não param a bala, só enfraquecem
			if m.t > t:
				break
			var f := { "x":o[0]+d[0]*m.t, "y":o[1]+d[1]*m.t, "z":o[2]+d[2]*m.t, "n":Vector3(m.nx, m.ny, m.nz), "painel":m.painel }
			furos.append(f)
			if a.corpo:
				caidos.append_array(facada(f, m.tipo, a.parede))
				t = m.t
				alvo = null
				break
			forca *= 0.8 if m.tipo == "tabua" else 0.6
			caidos.append_array(furar(m.painel, a.parede))
		if alvo:
			var q := minf(1, maxf(0, (t-a.perto)/(a.longe-a.perto)))
			danos[alvo] = danos.get(alvo, 0.0)+a.dano*forca*(1-(1-a.minimo)*q)*(a.cabeca if cab else 1.0)
			cabeca = cabeca or cab
		rastros.append({ "x":o[0]+d[0]*t, "y":o[1]+d[1]*t, "z":o[2]+d[2]*t, "n":Vector3.ZERO if alvo or t < w.t else Vector3(w.nx, w.ny, w.nz), "tipo":w.tipo, "alvo":alvo != null, "furos":furos })
	aviso.emit("tiro", { "j":j, "arma":arma_id(j), "abafada":a.abafada, "rastros":rastros })
	if caidos:
		mundo.acertar_caminhos()
		aviso.emit("quebrou", { "caidos":caidos, "x":o[0], "z":o[2] })
	j.coice += a.coice*(1-0.25*j.mira)*(0.6 if j.alt < 0.9 else 0.8 if j.alt < 1.5 else 1.0)
	j.abre = minf(0.05, j.abre+a.spread*0.12)
	if danos:
		j.acertos += 1
		if cabeca:
			j.cabecas += 1
	for e in danos:
		ferir(e, danos[e], j, cabeca, arma_id(j))
	barulho(j, a.barulho)

func pontos(e: Jogador) -> Array[PackedFloat64Array]: ## onde dá para enxergar alguém: cabeça, peito, ombros e pernas
	var s := sin(e.yaw)
	var c := cos(e.yaw)
	var l: Array[PackedFloat64Array] = [olhos(e)]
	if e.alt < 0.9:
		for a in [0.4, 1.1]:
			var q := minf(a, e.atras)
			l.append(PackedFloat64Array([e.x+s*q, e.y+0.25, e.z+c*q]))
	else:
		l.append(PackedFloat64Array([e.x, e.y+e.alt*0.58, e.z]))
		l.append(PackedFloat64Array([e.x+c*0.28, e.y+e.alt*0.68, e.z-s*0.28]))
		l.append(PackedFloat64Array([e.x-c*0.28, e.y+e.alt*0.68, e.z+s*0.28]))
		l.append(PackedFloat64Array([e.x, e.y+0.3, e.z]))
	return l

func corpo(e: Jogador, g := 0.0) -> Array[Mundo.Bloco]:
	var l: Array[Mundo.Bloco] = []
	if e.alt < 0.9:
		var a := 0.35
		while a <= maxf(0.36, e.atras):
			var cx := e.x+sin(e.yaw)*a
			var cz := e.z+cos(e.yaw)*a
			l.append(Mundo.Bloco.new(cx-0.28-g, cx+0.28+g, e.y, e.y+0.42+g, cz-0.28-g, cz+0.28+g))
			a += 0.45
	else:
		l.append(Mundo.Bloco.new(e.x-0.36-g, e.x+0.36+g, e.y, e.y+e.alt-0.4+g, e.z-0.36-g, e.z+0.36+g))
	return l

func cabeca_de(e: Jogador) -> Mundo.Bloco:
	var h := e.y+e.alt
	var s := e.inclina*0.4
	var x := e.x+cos(e.yaw)*s
	var z := e.z-sin(e.yaw)*s
	return Mundo.Bloco.new(x-0.23, x+0.23, h-0.4, h+0.08, z-0.23, z+0.23)

func ferir(e: Jogador, dano: float, autor: Jogador, cabeca: bool, id: String) -> void:
	if not e.vivo or fase != "jogo":
		return
	dano = minf(e.vida, floorf(dano+0.5))
	if dano <= 0:
		return
	e.vida -= dano
	if autor != e:
		autor.dano_feito += dano
	if e.bot:
		e.bot.ferido(autor)
	aviso.emit("dano", { "e":e, "autor":autor, "dano":dano, "cabeca":cabeca, "matou":e.vida <= 0 })
	if e.vida <= 0:
		e.vivo = false
		e.volta = 2.5
		e.mortes += 1
		if autor != e:
			autor.abates += 1
		e.algoz = autor
		aviso.emit("morte", { "e":e, "autor":autor, "cabeca":cabeca, "arma":id })

func explodir(x: float, y: float, z: float, dono: Jogador, raio: float, dano: float, furo: float, id: String) -> void:
	var caidos := mundo.estourar(x, y, z, furo)
	aviso.emit("explosao", { "x":x, "y":y, "z":z, "raio":raio })
	if caidos:
		mundo.acertar_caminhos()
		aviso.emit("quebrou", { "caidos":caidos, "x":x, "z":z })
	for e in jogadores:
		if not e.vivo or (e.time == dono.time and e != dono):
			continue
		var dx := e.x-x
		var dy := e.y+e.alt*0.5-y
		var dz := e.z-z
		var d := sqrt(dx*dx+dy*dy+dz*dz)
		if d < raio and mundo.ve(x, y+0.05, z, e.x, e.y+e.alt*0.55, e.z):
			ferir(e, dano*(1-0.75*d/raio)*(0.5 if e == dono else 1.0), dono, false, id)

func mover_granadas(dt: float) -> void:
	for g in granadas:
		g.t -= dt
		g.vy -= 18*dt
		var antes := g.x
		g.x += g.vx*dt
		if _quica(g, g.vx):
			g.x = antes
			g.vx *= -0.42
		antes = g.z
		g.z += g.vz*dt
		if _quica(g, g.vz):
			g.z = antes
			g.vz *= -0.42
		antes = g.y
		g.y += g.vy*dt
		if _quica(g, g.vy):
			g.y = antes
			g.vy *= -0.42
			g.vx *= 0.7
			g.vz *= 0.7
		if g.t <= 0:
			explodir(g.x, g.y+0.1, g.z, g.dono, R.granadaRaio, R.granadaDano, R.granadaFuro, "granada")
	granadas = granadas.filter(func(g): return g.t > 0)

func _quica(g: Objeto, v: float) -> bool:
	if g.y >= 0.1 and mundo.topo(g.x, g.y-0.11, g.z, 0.09, 0.2) < 0:
		return false
	if absf(v) > 2.5:
		aviso.emit("quica", { "g":g })
	return true

func cuidar_cargas(dt: float) -> void:
	for c in cargas:
		c.t -= dt
		c.bipe -= dt
		if c.bipe <= 0 and c.t > 0:
			c.bipe = 0.12+c.t*0.2
			aviso.emit("bipe", { "c":c })
		if c.t <= 0:
			explodir(c.x, c.y, c.z, c.dono, R.cargaRaio, R.cargaDano, R.cargaFuro, "carga")
	cargas = cargas.filter(func(c): return c.t > 0)
