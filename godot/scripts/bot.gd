class_name Bot
extends RefCounted
## Quem joga no lugar de uma pessoa. Mesma cabeça dos bots da versão web, com as mesmas dificuldades.

var p: Partida
var eu: Jogador
var n: Dictionary ## números da dificuldade
var visto := {}
var turno := 0 ## olha em volta uma vez a cada tantos passos
var _viu: Jogador
var _viu_d := INF
var _viu_ponto: PackedFloat64Array
var _suspeito: Jogador
var alvo: Jogador
var memoria: Mundo.Ponto ## onde o inimigo deve estar
var investiga := false
var rastro: Mundo.Ponto
var visitas := {}
var rota: Array[Mundo.Ponto] = []
var rota_para: Mundo.Ponto
var rota_t := 0.0
var passo := 0
var relogio := 0.0
var sem_contato := 0.0
var vaza_t := 0.0
var err_y := 0.0
var err_p := 0.0
var err_t := 0.0
var lado := 1.0
var lado_t := 0.0
var raj_t := 0.0
var atirando := false
var preso := 0.0
var foco := 0.0
var cabeca := false
var gran_t := 0.0
var alerta := 0.0
var plano: Mundo.Ponto
var plano_t := 0.0
var olhar_y := NAN
var olhar_t := 0.0
var semi_t := 0.0
var escuta_t := 0.0
var parado := 0.0
var entrada: Mundo.Ponto

func _init(partida: Partida, jogador: Jogador, nivel: Dictionary) -> void:
	p = partida
	eu = jogador
	n = nivel

static func giro(a: float) -> float:
	a = fmod(a+PI, TAU)
	return (a+TAU if a < 0 else a)-PI

static func _d(ax: float, az: float, bx: float, bz: float) -> float:
	return sqrt((ax-bx)*(ax-bx)+(az-bz)*(az-bz))

func _ate(o: Mundo.Ponto) -> float:
	return _d(o.x, o.z, eu.x, eu.z)

func _sorte(a: float, b: float) -> float:
	return a+p.acaso.n()*(b-a)

func _um(l: Array) -> Variant:
	return l[int(p.acaso.n()*l.size())]

func _ataca() -> bool:
	return eu.time == p.atacante

func reiniciar() -> void:
	visto.clear()
	turno = eu.id
	_viu = null
	_viu_d = INF
	_suspeito = null
	alvo = null
	memoria = null
	investiga = false
	rastro = null
	visitas.clear()
	rota.clear()
	rota_para = null
	rota_t = 0
	relogio = 0
	sem_contato = 0
	vaza_t = 0
	err_y = 0
	err_p = 0
	err_t = 0
	lado = 1
	lado_t = 0
	raj_t = 0
	atirando = false
	preso = 0
	foco = 0
	cabeca = false
	gran_t = _sorte(3, 9)
	alerta = 0
	plano = null
	plano_t = 0
	olhar_y = NAN
	olhar_t = 0
	semi_t = 0
	escuta_t = _sorte(2, 4)
	parado = 0
	entrada = null
	if _ataca(): # não vai sempre pela porta mais perto
		var l := p.mundo.entradas.duplicate()
		l.sort_custom(func(a, b): return _ate(a) < _ate(b))
		entrada = _um(l.slice(1))

func lembrar(x: float, z: float, seg: float) -> void: ## guarda onde o inimigo deve estar e decide se vai atrás
	if not memoria:
		investiga = _ataca() or p.acaso.n() < n.caca
	memoria = Mundo.Ponto.new(x, z)
	memoria.t = seg
	sem_contato = minf(sem_contato, 3)

func ouvir(quem: Jogador, raio: float) -> void:
	var d := _d(quem.x, quem.z, eu.x, eu.z)
	var e := 0.4+d*0.1
	if alvo or d >= raio*n.audicao:
		return
	var x := quem.x+_sorte(-e, e)
	lembrar(x, quem.z+_sorte(-e, e), n.memoria)
	if raio > 20:
		vaza_t = maxf(vaza_t, 0.6 if p.acaso.n() < n.vaza*0.25 else 0.0)

func ferido(quem: Jogador) -> void:
	if quem == eu or alvo:
		return
	lembrar(quem.x, quem.z, n.memoria)
	alerta = 1.5
	plano = null
	parado = 0
	if p.acaso.n() < n.vaza:
		vaza_t = 0.9

func pensar(dt: float) -> void:
	var o := eu.ordem
	o.pular = false
	if p.fase != "jogo":
		o.wx = 0
		o.wz = 0
		o.atirar = false
		return
	relogio += dt
	alerta = maxf(0, alerta-dt)
	vaza_t = maxf(0, vaza_t-dt)
	var v := p.olhos(eu)
	turno += 1
	if turno%p.olhar_cada == 0:
		_olhar(v, dt*p.olhar_cada)
	var novo := _viu if _viu and _viu.vivo else null
	var melhor := _viu_d
	var suspeito := _suspeito
	var ponto := _viu_ponto
	if novo != alvo:
		if alvo and not novo:
			if alvo.vivo:
				lembrar(alvo.x+alvo.vx*0.5, alvo.z+alvo.vz*0.5, n.memoria)
				investiga = _ataca() or p.acaso.n() < maxf(0.3, n.caca)
				if p.acaso.n() < n.vaza:
					vaza_t = 0.6
			else:
				memoria = null
		if novo:
			foco = 0
			cabeca = p.acaso.n() < n.cabeca
			err_t = 0
			for c in p.vivos(eu.time): # avisa o parceiro
				if c != eu and c.piloto and not c.bot.alvo and c.bot.n.audicao >= 1:
					c.bot.lembrar(novo.x, novo.z, 5)
	alvo = novo
	if alvo:
		sem_contato = 0
		foco += dt
		parado = 0
		plano = null
		entrada = null
		if memoria:
			memoria.t = n.memoria
		var doze := eu.primaria == "shotgun"
		o.slot = 0 if eu.slot == 2 else eu.slot
		if eu.slot == 0 and (not eu.pentes[0] or (doze and melhor > 12)):
			o.slot = 1 if eu.pentes[1] else 0
		elif eu.slot == 1 and (not eu.pentes[1] or (doze and melhor < 8 and eu.pentes[0])):
			o.slot = 0
		_lutar(dt, alvo, melhor, ponto)
	else:
		sem_contato += dt
		o.mirar = false
		o.agachar = false
		o.correr = false
		o.atirar = false
		o.inclinar = 0
		o.slot = 0
		o.wx = 0
		o.wz = 0
		if memoria:
			memoria.t -= dt
			if memoria.t <= 0:
				memoria = null
		if suspeito: # viu algo: para e encara até ter certeza
			_virar(atan2(eu.x-suspeito.x, eu.z-suspeito.z), 0, dt)
			return
		if vaza_t > 0 and _vazar(dt, v):
			return
		if eu.slot == 0 and eu.pentes[0] < p.arma(eu).pente*0.5:
			o.recarregar = true
		gran_t -= dt
		if _jogar_granada(dt):
			return
		_procurar(dt)
	var quer := sqrt(o.wx*o.wx+o.wz*o.wz) > 0.3
	preso = preso+dt if quer and sqrt(eu.vx*eu.vx+eu.vz*eu.vz) < 0.7 else 0.0
	if preso > 0.5:
		rota.clear()
		lado *= -1
		preso = 0
		if p.acaso.n() < 0.5:
			plano = null
			entrada = null
			o.pular = true

func _olhar(v: PackedFloat64Array, dt: float) -> void:
	var m := p.mundo
	_viu = null
	_viu_d = INF
	_suspeito = null
	for e in p.jogadores:
		if e.time == eu.time:
			continue
		var d := _d(e.x, e.z, eu.x, eu.z)
		var ang := absf(giro(atan2(eu.x-e.x, eu.z-e.z)-eu.yaw))
		var fresta: float = n.tabua if d < n.fresta or alerta > 0 or (memoria and _d(memoria.x, memoria.z, e.x, e.z) < 4) else 0.0
		var ve := 0.0
		var pt: PackedFloat64Array
		if e.vivo and (ang < 1.25 or d < 2.5 or alerta > 0):
			for q in p.pontos(e):
				var k := m.visao(v, q, fresta)
				if k > ve:
					ve = k
					pt = q
					if k == 1:
						break
		var s: float = visto.get(e.id, 0.0)
		s = minf(n.reacao+1, s+dt*ve) if ve > 0 else maxf(0, minf(s, n.reacao+0.1)-dt)
		visto[e.id] = s
		if ve == 0:
			continue
		if s > n.reacao and d < _viu_d:
			_viu_d = d
			_viu = e
			_viu_ponto = pt
		elif not _suspeito:
			_suspeito = e

func _vazar(dt: float, v: PackedFloat64Array) -> bool: # atira pela parede fina ou pelas tábuas em quem sabe que está ali
	var M := memoria
	if not M or eu.slot != 0 or not eu.pentes[0] or eu.recarga > 0:
		return false
	var y := atan2(eu.x-M.x, eu.z-M.z)
	var d := _ate(M)
	if d < 1.5 or d > 16 or p.mundo.visao(v, [M.x, 1.1, M.z], 1, 0.5) == 0:
		return false
	_virar(y+sin(relogio*9)*0.05, atan2(-0.4, d), dt)
	if absf(giro(y-eu.yaw)) < 0.12:
		eu.ordem.atirar = p.arma(eu).auto or (eu.soltou and eu.espera == 0)
	return true

func _jogar_granada(dt: float) -> bool:
	var M := memoria
	if not M or not eu.granadas or gran_t > 0:
		return false
	var d := _ate(M)
	if d < 5.5 or d > 13:
		return false
	var y := atan2(eu.x-M.x, eu.z-M.z)
	var v := p.olhos(eu)
	if p.mundo.raio(v[0], v[1], v[2], -sin(y), 0.1, -cos(y), 6).t < 5:
		return false
	_virar(y, 0.1, dt)
	if absf(giro(y-eu.yaw)) < 0.12:
		eu.ordem.granada = true
		gran_t = 99
	return true

func _virar(yaw: float, pitch: float, dt: float) -> void:
	var k: float = 1-exp(-dt*n.giro*1.6)
	var maximo: float = n.giro*dt
	eu.yaw += maxf(-maximo, minf(maximo, giro(yaw-eu.yaw)*k))
	eu.pitch += maxf(-maximo, minf(maximo, (pitch-eu.pitch)*k))

func _lutar(dt: float, a: Jogador, d: float, ponto: PackedFloat64Array) -> void:
	var o := eu.ordem
	var arma := p.arma(eu)
	var v := p.olhos(eu)
	o.correr = false
	err_t -= dt
	if err_t <= 0:
		err_t = _sorte(0.2, 0.45)
		var f: float = n.erro*(0.55+0.6*sqrt(a.vx*a.vx+a.vz*a.vz)/5+(0.0 if a.chao else 0.35))*maxf(0.5, 1.4-foco*0.5)*(1+3/(d+1))
		err_y = _sorte(-1.5, 1.5)*f
		err_p = _sorte(-0.8, 0.8)*f
	var peito: PackedFloat64Array = p.pontos(a)[1]
	var c := peito if not cabeca and p.mundo.visao(v, peito, n.tabua) > 0 else ponto
	var yaw := atan2(v[0]-c[0], v[2]-c[2])
	var pitch := atan2(c[1]-v[1], sqrt((c[0]-v[0])*(c[0]-v[0])+(c[2]-v[2])*(c[2]-v[2])))
	_virar(yaw+err_y, pitch+err_p-eu.coice*0.6, dt)
	o.mirar = d > 4 if eu.primaria == "sniper" and eu.slot == 0 else d > 6
	raj_t -= dt
	if raj_t <= 0:
		atirando = not atirando
		raj_t = n.rajada*_sorte(0.8, 1.4) if atirando else n.pausa*_sorte(0.6, 1.3)
	var mirado: bool = absf(giro(yaw-eu.yaw)) < atan(0.6/d)+n.erro*0.8 and (not o.mirar or eu.mira > 0.7)
	if eu.espera > 0:
		semi_t = _sorte(0.02, 0.18)+n.reacao*0.15
	else:
		semi_t -= dt
	o.atirar = mirado and atirando and d < arma.longe*1.4 and (arma.auto or (eu.soltou and eu.espera == 0 and semi_t <= 0))
	lado_t -= dt
	if lado_t <= 0:
		lado_t = _sorte(0.4, 1.1)
		lado = _um([-1.0, 1.0])
		o.agachar = p.acaso.n() < 0.2
		o.inclinar = _um([0.0, 0.0, -1.0, 1.0])
	var fraco: bool = eu.vida < 35 and n.audicao >= 1
	var fx := (a.x-eu.x)/(d if d else 1.0)
	var fz := (a.z-eu.z)/(d if d else 1.0)
	var av := -0.9 if eu.recarga > 0 or fraco else 0.6 if d > arma.alcance+2 else -0.6 if d < arma.alcance-2 else 0.0
	o.wx = fx*av-fz*lado*0.9
	o.wz = fz*av+fx*lado*0.9
	if not p.mundo.livre(eu.x+o.wx*0.4, eu.y+0.6, eu.z+o.wz*0.4, 0.3, 1):
		lado *= -1
		lado_t = 0.5

func _procurar(dt: float) -> void:
	var ataca := _ataca()
	var M := memoria
	plano_t -= dt
	if M and not investiga: # segura o ângulo; se está levando tiro sem ver de onde, troca de lugar
		if alerta > 0:
			if not plano:
				_escolher_posto(true)
			_seguir(dt, plano)
		if eu.slot != 2 and eu.ordem.slot != 2:
			_virar(atan2(eu.x-M.x, eu.z-M.z), 0, dt)
		return
	if M: # vai conferir onde ouviu ou viu o inimigo pela última vez
		if _ate(M) < 1.4:
			rastro = Mundo.Ponto.new(M.x, M.z)
			memoria = null
			plano = null
			parado = 0.7
			olhar_t = 0
			return
		_andar(dt, M)
		return
	if parado > 0: # para e escuta
		parado -= dt
		_observar(dt)
		return
	if entrada:
		if _ate(entrada) < 1.1:
			entrada = null
			parado = _sorte(1, 3)
			return
		_andar(dt, entrada, 40)
		return
	if not plano:
		_escolher_posto(false)
	if _ate(plano) < 0.8:
		visitas[plano.id] = relogio
		if ataca:
			plano = null
			parado = _sorte(0.8, 1.8)
		elif plano_t <= 0:
			plano = null
		else:
			_observar(dt)
		return
	if ataca and _dentro():
		escuta_t -= dt
		if escuta_t <= 0:
			escuta_t = _sorte(1.5, 3.5)
			parado = _sorte(0.7, 1.8)
	_andar(dt, plano)

func _escolher_posto(fuga: bool) -> void: # varre a casa cômodo por cômodo, começando perto de onde o inimigo sumiu
	var ataca := _ataca()
	var ini := p.vivos(1-eu.time)
	if not fuga and sem_contato > (25 if ataca else 99) and ini:
		var e: Jogador = _um(ini)
		var x := e.x+_sorte(-2.5, 2.5)
		plano = Mundo.Ponto.new(x, e.z+_sorte(-2.5, 2.5))
		sem_contato = 15
		return
	var melhor := INF
	var postos: Array = p.mundo.mapa.postos
	for id in postos.size():
		var x: float = postos[id][0]
		var z: float = postos[id][1]
		var d := _d(x, z, eu.x, eu.z)
		var idade: float = relogio-visitas[id] if visitas.has(id) else 60.0
		var s := _sorte(0, 5)-idade*0.5+(d*0.8 if ataca or fuga else d*0.4)
		if rastro:
			s += _d(x, z, rastro.x, rastro.z)*1.2
		if d < 1.5:
			s += 30
		for c in p.vivos(eu.time): # não empilha com o parceiro
			if c != eu and _d(c.x, c.z, x, z) < 3:
				s += 8
		if s < melhor:
			melhor = s
			plano = Mundo.Ponto.new(x, z, id)
	rastro = null
	plano_t = _sorte(7, 14)
	olhar_t = 0

func _dentro() -> bool:
	var r: Array = p.mundo.mapa.predio
	return eu.x > r[0]-1 and eu.x < r[2]+1 and eu.z > r[1]-1 and eu.z < r[3]+1

func _observar(dt: float) -> void:
	olhar_t -= dt
	if is_nan(olhar_y) or olhar_t <= 0:
		olhar_t = _sorte(0.8, 2.2)
		olhar_y = _lado_aberto()
	_virar(olhar_y, 0, dt*0.5)

func _andar(dt: float, destino: Mundo.Ponto, tabua := 3.0) -> void:
	var o := eu.ordem
	var pt := _seguir(dt, destino, tabua)
	var M := memoria
	if not pt:
		return
	o.correr = not _dentro() and not M and _ate(destino) > 5
	var olha := M if M and _ate(M) > 1 and _ate(M) < 9 else pt
	if eu.slot != 2 and o.slot != 2:
		_virar(atan2(eu.x-olha.x, eu.z-olha.z), 0, dt*0.8)
	if not o.correr:
		o.wx *= 0.75
		o.wz *= 0.75

func _lado_aberto() -> float:
	var v := p.olhos(eu)
	var my := 0.0
	var mt := 0.0
	for i in 6:
		var y := _sorte(0, TAU)
		var t := p.mundo.raio(v[0], v[1], v[2], -sin(y), 0, -cos(y), 12).t*_sorte(0.6, 1)
		if t > mt:
			mt = t
			my = y
	return my

func _seguir(dt: float, destino: Mundo.Ponto, tabua := 3.0) -> Mundo.Ponto:
	var o := eu.ordem
	var m := p.mundo
	rota_t -= dt
	if not rota or rota_t <= 0 or rota_para != destino:
		rota = m.caminho(eu.x, eu.z, destino.x, destino.z, tabua)
		rota_para = destino
		passo = mini(1, rota.size()-1)
		rota_t = 1
	var r := rota
	while passo < r.size()-1 and _ate(r[passo]) < 0.35:
		passo += 1
	for q in range(mini(r.size()-1, passo+8), passo, -1): # corta caminho em linha reta
		if m.reta_livre(eu.x, eu.z, r[q].x, r[q].z):
			passo = q
			break
	var pt := r[passo]
	var d := _ate(pt)
	for q in range(passo, mini(r.size(), passo+4)):
		if _ate(r[q]) >= 1.5 or m.bloqueio[m.celula(r[q].x, r[q].z)] != 2:
			continue
		var v := p.olhos(eu) # tábuas no caminho: faca na que ainda está de pé
		var achou := false
		var tx := 0.0
		var ty := 0.0
		var tz := 0.0
		var mt := 1.2
		for w in m.tabuas:
			if not w.vivo or w.y1 < 0.57 or w.y0 > 2.1:
				continue
			var cx := (w.x0+w.x1)/2
			var cy := (w.y0+w.y1)/2
			var cz := (w.z0+w.z1)/2
			var k := _d(cx, cz, r[q].x, r[q].z)+absf(cy-1.1)*0.2
			if k < mt:
				mt = k
				achou = true
				tx = cx
				ty = cy
				tz = cz
		if not achou:
			break
		var y := atan2(v[0]-tx, v[2]-tz)
		var h := _d(tx, tz, v[0], v[2])
		o.slot = 2
		_virar(y, atan2(ty-v[1], h), dt*1.5)
		o.atirar = eu.slot == 2 and absf(giro(y-eu.yaw)) < 0.2
		if h > 0.9:
			o.wx = -sin(y)*0.5
			o.wz = -cos(y)*0.5
		preso = 0
		return null
	if d < 0.2:
		o.wx = 0
		o.wz = 0
		return null
	o.wx = (pt.x-eu.x)/d
	o.wz = (pt.z-eu.z)/d
	return r[mini(r.size()-1, passo+2)]
