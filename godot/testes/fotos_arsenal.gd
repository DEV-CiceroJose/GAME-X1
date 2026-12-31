extends Node
## Fotos do Arsenal e das peças em primeira pessoa. -- --teste=res://testes/fotos_arsenal.gd --pasta=C:/...
var jogo: Node
var pasta := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pasta="):
			pasta = a.trim_prefix("--pasta=")
	jogo.set_meta("piloto", true)
	var cfg: Dictionary = jogo.cfg
	cfg.jogo = 0
	cfg.mapa = "casa"
	await jogo._preparar()
	await _s(0.5)
	await _foto("menu")
	var menu: Menu = jogo.menu
	var casos := { "rifle":[{}, { "mira":"holo", "cano":"longo", "boca":"compensador", "pente":"estendido", "punho":"vertical" }, { "mira":"luneta2", "cano":"pesado", "boca":"silenciador", "pente":"rapido", "punho":"inclinada" }, { "mira":"ferro", "cano":"curto", "boca":"quebra", "punho":"batente" }],
		"smg":[{ "mira":"holo", "cano":"longo", "boca":"compensador", "pente":"estendido", "punho":"vertical" }, { "mira":"luneta2", "cano":"pesado", "boca":"silenciador", "pente":"rapido", "punho":"inclinada" }, { "mira":"ferro", "cano":"curto", "boca":"quebra", "punho":"batente" }],
		"shotgun":[{ "mira":"holo", "cano":"longo", "boca":"choke", "pente":"estendido", "punho":"vertical" }, { "mira":"luneta2", "cano":"pesado", "boca":"silenciador", "pente":"rapido", "punho":"inclinada" }, { "cano":"curto", "boca":"silenciador", "punho":"batente" }],
		"sniper":[{ "mira":"curta", "cano":"curto", "boca":"silenciador", "pente":"rapido", "punho":"inclinada" }, { "mira":"longa", "cano":"pesado", "boca":"freio", "pente":"estendido", "punho":"bipe" }] }
	var ei := 0
	for a in casos:
		for i in casos[a].size():
			cfg.primaria = a
			cfg.builds[a] = casos[a][i]
			jogo._mudou("builds")
			menu._encaixe = Acessorios.encaixes[ei%5][0]
			ei += 1
			menu.mostrar("arsenal")
			menu._bancada._giro = Vector2(PI/2-0.25, 0.1)
			menu._bancada._solta = 0
			await _s(0.15)
			await _foto("ars_%s%d" % [a, i])
	if "--so-telas" in OS.get_cmdline_user_args():
		get_tree().quit()
		return
	var p: Partida = jogo.p
	jogo._jogar()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for a in casos:
		for i in casos[a].size():
			cfg.primaria = a
			cfg.builds[a] = casos[a][i]
			jogo._mudou("builds")
			p.escolher(p.eu, a)
			p.eu.x = -3
			p.eu.z = 5.8
			p.eu.yaw = 0.6
			for m in [false, true]:
				p.eu.ordem.mirar = m
				await _s(0.6)
				await _foto("mao_%s%d%s" % [a, i, "_mira" if m else ""])
	get_tree().quit()

func _s(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _foto(nome: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pasta, nome])
