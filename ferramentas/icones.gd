extends Node
## Refaz os ícones do jogo: desenhos de ferramentas/svg, silhuetas tiradas dos modelos das armas e fotos dos mapas.
## godot --path godot --resolution 1280x720 -- --teste=CAMINHO/ferramentas/icones.gd   e depois --import
var jogo: Node

func _ready() -> void:
	jogo.set_meta("piloto", true)
	var raiz := ProjectSettings.globalize_path("res://").path_join("..")
	var saida := ProjectSettings.globalize_path("res://icones/")
	for f in DirAccess.get_files_at(raiz+"/ferramentas/svg"):
		var t := FileAccess.get_file_as_string(raiz+"/ferramentas/svg/"+f).replace("currentColor", "#fff").replace('<path d="M0 0h512v512H0z"/>', "")
		var i := Image.new()
		i.load_svg_from_string(t, 128.0/(512 if 'viewBox="0 0 512 512"' in t else 256))
		i.convert(Image.FORMAT_RGBA8)
		_branco(i)
		i.save_png(saida+f.get_basename()+".png")
	# mapas vistos de cima, como no fundo do menu
	jogo.menu.visible = false
	for m in Dados.mapas:
		jogo.cfg.mapa = m
		await jogo._preparar()
		jogo.menu.visible = false
		jogo.vis.menu(9, 0)
		jogo.set_process(false)
		for k in 20:
			await get_tree().process_frame
		jogo.menu.visible = false
		jogo.menu.set_process(false)
		for k in 3:
			jogo.menu.visible = false
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var i := get_viewport().get_texture().get_image()
		i.convert(Image.FORMAT_RGB8)
		i = i.get_region(Rect2i(i.get_width()/2-440, i.get_height()/2-190, 880, 440))
		i.resize(440, 220, Image.INTERPOLATE_LANCZOS)
		i.save_png(saida+"mapa_%s.png" % m)
		jogo.set_process(true)
	# armas de lado, todas na mesma escala
	var v := SubViewport.new()
	v.size = Vector2i(1536, 768)
	v.own_world_3d = true
	v.transparent_bg = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = 0.9
	v.add_child(c)
	c.position = Vector3(100-3, 2, 0)
	c.rotation.y = -PI/2
	for a in Dados.armas:
		var o := ModeloArma.new(a)
		v.add_child(o)
		o.position = Vector3(100, 2, 0)
		for k in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var i := v.get_texture().get_image()
		i.convert(Image.FORMAT_RGBA8)
		_branco(i)
		i = i.get_region(i.get_used_rect())
		print(a, " ", i.get_size())
		var e := minf(246.0/i.get_width(), 92.0/i.get_height())
		i.resize(maxi(1, roundi(i.get_width()*e)), maxi(1, roundi(i.get_height()*e)), Image.INTERPOLATE_LANCZOS)
		var q := Image.create(256, 96, false, Image.FORMAT_RGBA8)
		q.fill(Color(1, 1, 1, 0))
		q.blit_rect(i, Rect2i(Vector2i.ZERO, i.get_size()), (q.get_size()-i.get_size())/2)
		q.save_png(saida+"arma_%s.png" % a)
		o.free()
	get_tree().quit()

func _branco(i: Image) -> void: # só a forma: a cor vem na hora de desenhar
	for y in i.get_height():
		for x in i.get_width():
			i.set_pixel(x, y, Color(1, 1, 1, i.get_pixel(x, y).a))
