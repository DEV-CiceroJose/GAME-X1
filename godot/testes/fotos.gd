extends Node
## Tira fotos de várias situações e mede o tempo de cada quadro. Uso: -- --teste=res://testes/fotos.gd --pasta=C:/...
var jogo: Node
var pasta := ""
var so := []
const FOTOS := [ # nome, x, z, yaw, pitch, arma, slot, mirar, ação
	["rua", -1.0, 17.6, 0.0, 0.0, "rifle", 0, false, ""], ["sala", -3.0, 5.8, 0.6, -0.05, "rifle", 0, false, ""], ["mira_rifle", -3.0, 5.8, 0.6, 0.0, "rifle", 0, true, ""],
	["mira_smg", -3.0, 5.8, 0.6, 0.0, "smg", 0, true, ""], ["mira_shotgun", -3.0, 5.8, 0.6, 0.0, "shotgun", 0, true, ""], ["mira_sniper", -1.0, 17.6, 0.0, -0.03, "sniper", 0, true, ""],
	["mira_pistola", -3.0, 5.8, 0.6, 0.0, "rifle", 1, true, ""], ["faca", -2.0, 9.0, 0.0, 0.0, "rifle", 2, false, ""], ["tiros_gesso", -5.0, 3.0, 0.0, 0.0, "smg", 0, false, "atirar"],
	["carga", -5.0, 1.6, 0.0, 0.0, "rifle", 0, false, "carga"], ["buraco", -5.0, 5.0, 0.0, -0.05, "rifle", 0, false, "explodir"], ["toque", -3.0, 5.8, 0.6, -0.05, "rifle", 0, false, "toque"] ]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pasta="):
			pasta = a.trim_prefix("--pasta=")
		if a.begins_with("--so="):
			so = a.trim_prefix("--so=").split(",", false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	jogo.set_meta("piloto", true)
	await _espera(0.8)
	await _foto("menu")
	jogo.cfg.jogo = 0 # treino
	jogo.cfg.mapa = "casa"
	await jogo._preparar()
	jogo._jogar()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var p: Partida = jogo.p
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for f in FOTOS:
		if so and not f[0] in so:
			continue
		var j := p.eu
		p.escolher(j, f[5])
		p.cargas.clear()
		var o := j.ordem
		j.x = f[1]
		j.z = f[2]
		j.yaw = f[3]
		j.pitch = f[4]
		o.slot = f[6]
		o.mirar = f[7]
		o.atirar = f[8] == "atirar"
		jogo.hud.mirar = false
		jogo.hud.tocando = f[8] == "toque"
		await _espera(0.35)
		if f[8] in ["carga", "explodir"]:
			o.carga = true
			await _espera(0.2)
			if f[8] == "explodir":
				p.explodir(-5, 1.2, 0.1, p.jogadores[1], 0.1, 0, 1.35, "carga")
				await _espera(0.15)
		var q := 0
		var gpu := 0.0
		var cpu := 0.0
		var pior := 0.0
		var ini := Time.get_ticks_usec()
		var ult := ini
		while Time.get_ticks_usec()-ini < 500000:
			await RenderingServer.frame_post_draw
			var t := Time.get_ticks_usec()
			pior = maxf(pior, (t-ult)/1000.0)
			ult = t
			q += 1
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid())
		print("%-13s %4d fps | gpu %.1f ms, cpu %.1f ms, pior quadro %.0f ms | %d desenhos, %dk triângulos" % [f[0], roundi(q/0.5), gpu/q, cpu/q, pior, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)/1000)])
		await _foto(f[0])
		o.atirar = false
	print("placa: ", RenderingServer.get_video_adapter_name(), " | ", RenderingServer.get_current_rendering_method(), " | leve: ", jogo.cfg.leve, " | ", get_viewport().size)
	get_tree().quit()

func _espera(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _foto(nome: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [pasta, nome])
