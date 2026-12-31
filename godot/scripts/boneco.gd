class_name Boneco
extends Node3D
## Soldado visto de fora: pernas com joelho, pés que acompanham o passo, braços que seguram a arma certa.
## Só aparência: a área de acerto fica em partida.gd.

const OSSO := 0.42
const QUADRIL := 0.92
var j: Jogador
var _coxas: Array[Node3D] = []
var _canelas: Array[Node3D] = []
var _pes: Array[Node3D] = []
var _tronco := Node3D.new()
var _cabeca: Node3D
var _bracos := Node3D.new()
var _armas := {}
var _arma := ""
var _nome: Label3D
var _t := 0.0
var _passo := 0.0
var _queda := 0.0
var _antes := Vector3.ZERO
var _yaw := 0.0

func _init(jogador: Jogador, com_nome: bool) -> void:
	j = jogador
	_t = j.id*2.0
	var m := Materiais.modelo("soldado%d" % j.time)
	for i in 2:
		var coxa: Node3D = m["coxa%d" % i]
		var canela: Node3D = m["canela%d" % i]
		var pe: Node3D = m["pe%d" % i]
		add_child(coxa)
		coxa.add_child(canela)
		canela.position.y = -OSSO
		canela.add_child(pe)
		pe.position.y = -OSSO
		_coxas.append(coxa)
		_canelas.append(canela)
		_pes.append(pe)
	_tronco.rotation_order = EULER_ORDER_XYZ
	add_child(_tronco)
	_tronco.add_child(m.tronco)
	_cabeca = m.cabeca
	_cabeca.position.y = 0.6
	_tronco.add_child(_cabeca)
	_bracos.position.y = 0.5
	_tronco.add_child(_bracos)
	for id in Dados.armas:
		var b: Node3D = m["bracos_"+id]
		var v: Node3D = m.get("vazios_"+id)
		if v and j.builds.get(id, {}): # arma montada no Arsenal: braços vazios e a arma em peças
			b.free()
			b = v
			var arma := ModeloArma.new(id)
			arma.position = Vector3(0.1, 0.035, -0.33)
			arma.vestir(j.builds[id])
			arma.sombra()
			b.add_child(arma)
		elif v:
			v.free()
		b.visible = false
		_bracos.add_child(b)
		_armas[id] = b
	if com_nome:
		_nome = Label3D.new()
		_nome.text = j.nome
		_nome.font = Estilo.forte
		_nome.font_size = 56
		_nome.outline_size = 14
		_nome.pixel_size = 0.004
		_nome.modulate = Estilo.AMARELO if j.time == 0 else Estilo.VERMELHO
		_nome.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_nome.position.y = 2.15
		add_child(_nome)
	guardar()

func guardar() -> void: ## posição do passo anterior, para o movimento sair liso entre um passo e outro
	_antes = Vector3(j.x, j.y-(j.degrau if j.vivo else 0.0), j.z)
	_yaw = j.yaw

func atualizar(p: Partida, dt: float, alfa: float, esconder: bool) -> void:
	visible = not esconder and (j.vivo or not p.treino or j.volta > 0.4)
	if not visible:
		_queda = 0.0 if j.vivo else 1.0
		return
	var id := p.arma_id(j)
	if id != _arma:
		_arma = id
		for k in _armas:
			_armas[k].visible = k == id
	if _nome:
		_nome.visible = j.vivo
		_nome.text = j.nome
	var agora := Vector3(j.x, j.y-(j.degrau if j.vivo else 0.0), j.z)
	position = _antes.lerp(agora, alfa) if _antes.distance_to(agora) < 1.5 else agora
	rotation = Vector3(0, lerp_angle(_yaw, j.yaw, alfa), 0)
	var v := sqrt(j.vx*j.vx+j.vz*j.vz)
	var s := sin(j.yaw)
	var c := cos(j.yaw)
	var f := (-s*j.vx-c*j.vz)/v if v > 0.1 else 0.0
	var lado := (c*j.vx-s*j.vz)/v if v > 0.1 else 0.0
	_t += v*dt*(1.9 if j.correndo else 2.3)
	_passo += ((minf(1, v/4) if j.vivo and j.chao else 0.0)-_passo)*minf(1, dt*12)
	var de := clampf((1.15-j.alt)/(1.15-Partida.DEITADO), 0, 1)
	var ag := minf(1, (1.8-j.alt)/0.55)*(1-de)
	var altura := QUADRIL-ag*0.55
	var k := _passo
	var ar := j.vivo and not j.chao
	var S := (0.46 if j.correndo else 0.32)*k*(1-ag*0.4)
	var sobe := absf(sin(_t))*0.03*k*(1-de)
	for i in 2:
		var o := _t+i*PI
		var l := 1.0 if i else -1.0
		var vai := sin(o)*S*f
		if ag > 0:
			vai += (0.13 if i else -0.16)*ag
		if ar:
			vai += 0.2 if i else -0.12
		if k < 0.2:
			vai += 0.07*l*(1-ag)
		var pisa := 0.09+maxf(0, cos(o))*(0.24 if j.correndo else 0.12)*k+(0.2 if ar else 0.0)
		var h := altura+sobe-pisa
		var D := minf(OSSO*2-0.004, sqrt(h*h+vai*vai))
		var a := acos(D/(OSSO*2))
		var em := atan2(vai, h)+a
		_coxas[i].position = Vector3(l*0.1, (altura+sobe)*(1-de)+0.15*de, 0.72*de)
		_coxas[i].rotation = Vector3(em*(1-de)-PI/2*de, 0, (sin(o)*S*lado*1.1+l*0.04)*(1-de)+l*de*(0.14+sin(_t*1.5)*0.1))
		_coxas[i].scale = Vector3(1, 1-de+de*clampf((j.atras-0.65)/0.84, 0.15, 1), 1)
		_canelas[i].rotation.x = -2*a*(1-de)
		_pes[i].rotation.x = (a*2-em-(maxf(0, -sin(o))*0.35*k if k > 0.2 else 0.0))*(1-de)-de*1.1
	var D := PI/2*de
	var curva := (0.26 if j.correndo else 0.1+ag*0.16)*(1-de)
	_tronco.position = Vector3(0, (altura+sobe)*(1-de)+0.15*de, 0.72*de)
	_tronco.rotation = Vector3(-D-curva, sin(_t)*0.06*k, -j.inclina*0.42)
	_cabeca.rotation.x = j.pitch*0.7+D*0.95+curva
	_bracos.rotation.x = D+curva+(-0.45 if j.recarga > 0 else -0.5 if j.correndo else j.pitch+j.coice)
	_queda = 0.0 if j.vivo else minf(1, _queda+dt*2.6)
	if _queda > 0:
		rotation.x = PI/2*_queda*_queda*(1-de)
		position.y = j.y+0.16*_queda*(1-de)
		if de == 0:
			_bracos.rotation.x -= 0.7*_queda
			_cabeca.rotation.x += 0.35*_queda
