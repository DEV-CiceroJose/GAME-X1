extends Node
## Fotos do menu, das rodadas, dos soldados e do fim. -- --teste=res://testes/fotos_partida.gd --pasta=C:/...
var jogo: Node
var pasta := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pasta="):
			pasta = a.trim_prefix("--pasta=")
	jogo.set_meta("piloto", true)
	var hud: Hud = jogo.hud
	await _s(0.8)
	await _foto("menu1x1")
	jogo.cfg.jogo = 2
	jogo.cfg.mapa = "deposito"
	jogo._mudou("jogo")
	await _s(1.5)
	await _foto("menu2x2")
	jogo._jogar()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.tocando = "--toque" in OS.get_cmdline_user_args()
	var p: Partida = jogo.p
	await _s(0.8)
	await _foto("preparo")
	p.relogio = 0.01
	await _s(0.3)
	await _foto("valendo")
	# soldados em várias poses, parados no quintal
	jogo.cfg.mapa = "casa"
	await jogo._preparar()
	p = jogo.p
	jogo._jogar()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	p.fase = "preparo"
	p.relogio = 99
	var e := p.eu
	e.x = -1
	e.z = 16
	e.yaw = 0
	e.pitch = -0.06
	var poses := ["", "agachar", "deitar"]
	for i in 3:
		var j := p.jogadores[i+1]
		j.bot = null
		j.piloto = false
		var l := (i-1)*1.5
		j.x = e.x-sin(e.yaw)*3.2+cos(e.yaw)*l
		j.z = e.z-cos(e.yaw)*3.2-sin(e.yaw)*l
		j.yaw = e.yaw+PI+0.5
		j.primaria = ["rifle", "shotgun", "sniper"][i]
		if poses[i]:
			j.ordem.set(poses[i], true)
	hud.visible = false
	await _s(1)
	await _foto("poses")
	for i in 3: # andando de lado, correndo e caído
		var j := p.jogadores[i+1]
		j.ordem = Jogador.Ordem.new()
		j.alt = 1.8
	p.jogadores[3].vivo = false
	for k in 40:
		p.jogadores[1].vx = 3.0
		p.jogadores[2].vz = 5.0
		p.jogadores[2].correndo = true
		await get_tree().process_frame
	await _foto("andando")
	# morto, assistindo ao parceiro
	hud.visible = true
	jogo._jogar()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for i in 3:
		var j := p.jogadores[i+1]
		j.piloto = true
		j.bot = Bot.new(p, j, Dados.dificuldades.normal)
		j.bot.reiniciar()
	p.relogio = 0.01
	await _s(0.1)
	p.ferir(p.eu, 30, p.jogadores[2], false, "rifle")
	await _s(0.15)
	await _foto("ferido")
	p.ferir(p.eu, 500, p.jogadores[2], true, "rifle")
	await _s(0.3)
	await _foto("assistindo")
	await _s(1.5)
	for x in [2, 3]:
		p.ferir(p.jogadores[x], 500, p.jogadores[1], false, "smg")
	await _s(0.3)
	await _foto("fimrodada")
	jogo._pausar()
	await _s(0.2)
	await _foto("pausa")
	jogo._continuar()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	p.placar = [4, 2]
	p.fase = "fim"
	p.relogio = 0.01
	await _s(0.4)
	await _foto("final")
	get_tree().quit()

func _s(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _foto(nome: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pasta, nome])
