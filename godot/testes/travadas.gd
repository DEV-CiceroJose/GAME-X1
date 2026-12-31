extends Node
## Joga sozinho e anota cada quadro lento junto com o que aconteceu nele. -- --teste=res://testes/travadas.gd
## Com --partida, em vez do roteiro no treino, assiste a um 2x2 difícil de bots no mapa pedido (--partida=casa).
var jogo: Node
var p: Partida
var eventos := {}
var custo := {}
var fase := ""
var lentos := []
var tempos := PackedFloat32Array()
var ult := 0
var pre := 0 ## quando o desenho começou
var marca := { "fis":0, "pro":0 }
var gasto := { "fis":0.0, "pro":0.0 }

class Antes extends Node: # roda antes de todos, para cronometrar
	var dono: Node
	func _physics_process(_d: float) -> void:
		dono.marca.fis = Time.get_ticks_usec()
	func _process(_d: float) -> void:
		dono.marca.pro = Time.get_ticks_usec()

func _physics_process(_d: float) -> void:
	gasto.fis += (Time.get_ticks_usec()-marca.fis)/1000.0

func _process(_d: float) -> void:
	gasto.pro += (Time.get_ticks_usec()-marca.pro)/1000.0

func _ready() -> void:
	process_priority = 1000
	process_physics_priority = 1000
	var a := Antes.new()
	a.dono = self
	a.process_priority = -1000
	a.process_physics_priority = -1000
	add_child(a)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	jogo.set_meta("piloto", true)
	RenderingServer.frame_pre_draw.connect(func(): pre = Time.get_ticks_usec())
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	RenderingServer.frame_post_draw.connect(_quadro)
	await _s(0.7)
	for m in ["leve", "completo"]: # sem opção, usa o que estiver nos ajustes
		if "--graficos="+m in OS.get_cmdline_user_args():
			jogo.vis.graficos(m == "leve")
			await jogo._aquecer()
			await _s(0.2)
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--partida="):
			await _partida(x.trim_prefix("--partida="))
			return
	fase = "entrar"
	jogo.cfg.jogo = 0 # treino
	jogo.cfg.mapa = "casa"
	await jogo._preparar()
	p = jogo.p
	p.aviso.connect(func(t, _d): eventos[t] = eventos.get(t, 0)+1)
	jogo._jogar()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var o := p.eu.ordem
	await _s(1)
	for volta in 2:
		for arma in ["rifle", "smg", "shotgun", "sniper"]:
			fase = "%s %d" % [arma, volta+1]
			p.escolher(p.eu, arma)
			_leva(-5, 4, randf_range(-0.4, 0.4))
			o = p.eu.ordem
			o.atirar = true
			for i in 6:
				await _s(0.25)
				o.mirar = i%2 == 1
				p.eu.yaw += 0.25
				if arma in ["shotgun", "sniper"]:
					o.atirar = not o.atirar
			o.atirar = false
			o.mirar = false
			await _s(0.4)
		for s in [1, 2, 0]:
			fase = "trocar %d" % s
			o.slot = s
			await _s(0.3)
			o.atirar = true
			await _s(0.4)
			o.atirar = false
		fase = "granada %d" % (volta+1)
		_leva(4, 5, 0.6)
		o.granada = true
		await _s(2.2)
		fase = "carga %d" % (volta+1)
		_leva(-3.6, 1.2, 0)
		await _s(0.1)
		o.carga = true
		await _s(4)
		fase = "matar %d" % (volta+1)
		p.eu.z = 5
		p.eu.vida = 100
		p.ferir(p.jogadores[1], 200, p.eu, true, "rifle")
		await _s(3)
		fase = "refazer %d" % (volta+1)
		p.recomecar()
		o = p.eu.ordem
		await _s(0.5)
	for e in [0.66, 0.58, 0.75]:
		fase = "resolução %s" % e
		get_viewport().scaling_3d_scale = e
		await _s(0.4)
	_relatorio()

func _partida(mapa: String) -> void:
	jogo.cfg.jogo = 2
	jogo.cfg.mapa = mapa
	jogo.cfg.dificuldade = "dificil"
	await jogo._preparar()
	p = jogo.p
	p.aviso.connect(func(t, _d): eventos[t] = eventos.get(t, 0)+1)
	p.aviso.disconnect(jogo._aviso) # mede à parte o que cada acontecimento custa para mostrar e tocar
	p.aviso.connect(func(t, d):
		var i := Time.get_ticks_usec()
		jogo._aviso(t, d)
		custo[t] = custo.get(t, 0.0)+(Time.get_ticks_usec()-i)/1000.0)
	p.eu.piloto = true
	jogo._jogar()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for i in 80: # uns 40 segundos
		fase = "%s %d" % [p.fase, p.rodada]
		if p.fase == "preparo":
			p.relogio = minf(p.relogio, 1)
		elif p.fase == "final":
			jogo._jogar()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		await _s(0.5)
	_relatorio()

func _relatorio() -> void:
	tempos.sort()
	print("%d quadros, mediana %.1f ms, 99%% %.1f ms, pior %.1f ms, acima de 16 ms: %d" % [tempos.size(), tempos[tempos.size()/2], tempos[tempos.size()*99/100], tempos[-1], lentos.size()])
	for l in lentos.slice(0, 25):
		print(l)
	get_tree().quit()

func _quadro() -> void:
	var t := Time.get_ticks_usec()
	var ms := (t-ult)/1000.0
	if fase and ult:
		tempos.append(ms)
		if ms > 16:
			lentos.append("%6.1f ms  %-11s regras %.1f, cena %.1f, desenho e resto %.1f, (espera antes %.1f, desenho %.1f, placa %.1f) aos %.1f s, eventos %s %s" % [ms, fase, gasto.fis, gasto.pro, ms-gasto.fis-gasto.pro, (pre-ult)/1000.0-gasto.fis-gasto.pro, (t-pre)/1000.0, RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), t/1e6, eventos, custo])
	gasto = { "fis":0.0, "pro":0.0 }
	eventos.clear()
	custo.clear()
	ult = t

func _leva(x: float, z: float, yaw: float) -> void:
	p.eu.x = x
	p.eu.z = z
	p.eu.yaw = yaw
	p.eu.pitch = 0

func _s(t: float) -> void:
	await get_tree().create_timer(t).timeout
