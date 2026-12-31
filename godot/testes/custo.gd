extends Node
## Liga e desliga cada recurso para ver quanto pesa na placa de vídeo. -- --teste=res://testes/custo.gd
var jogo: Node

func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	jogo.set_meta("piloto", true)
	jogo.cfg.jogo = 0 # treino
	jogo.cfg.mapa = "casa"
	await jogo._preparar()
	jogo._jogar()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var vp := get_viewport()
	var v: Visual = jogo.vis
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	await get_tree().create_timer(1).timeout
	var o := { "tudo":func(): pass, "sem sombra":func(): v._sol.shadow_enabled = false, "sem telhado":func(): v._teto.visible = false, "sem plantas":func(): _some(v, 900), "metade da tela":func(): vp.scaling_3d_scale = 0.5, "leve":func(): jogo.cfg.leve = true; v.graficos(true) }
	for n in o:
		o[n].call()
		await get_tree().create_timer(0.4 if n != "leve" else 1.0).timeout
		var linha := "%-15s" % n
		for l in [["rua", -1.0, 17.6, 0.0], ["sala", -3.0, 5.8, 0.6]]:
			jogo.p.eu.x = l[1]
			jogo.p.eu.z = l[2]
			jogo.p.eu.yaw = l[3]
			await get_tree().create_timer(0.25).timeout
			var g := 0.0
			var q := 0
			var ini := Time.get_ticks_usec()
			while Time.get_ticks_usec()-ini < 500000:
				await RenderingServer.frame_post_draw
				g += RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid())
				q += 1
			linha += "  %s: %.1f ms (%d fps)" % [l[0], g/q, q*2]
		print(linha)
	print(RenderingServer.get_current_rendering_method())
	get_tree().quit()

func _troca(_v: Visual, a: String, b: String) -> void:
	for k in Materiais._shaders:
		Materiais._shaders[k].code = Materiais._shaders[k].code.replace(a, b)

func _some(v: Visual, n: int) -> void:
	for c in v._mapa.get_children():
		if c is MultiMeshInstance3D and c.multimesh.instance_count > n:
			c.visible = false
