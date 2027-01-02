extends Node
## Fotos das telas do online e do Arsenal com peças bloqueadas, sem precisar de servidor; confere se tudo cabe.
## -- --teste=res://testes/fotos_online.gd --pasta=C:/...
var jogo: Node
var pasta := ""
var erros := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pasta="):
			pasta = a.trim_prefix("--pasta=")
	jogo.set_meta("piloto", true)
	var m: Menu = jogo.menu
	var r: Rede = jogo.rede
	await _s(0.8)
	await _foto("1_menu_novo", "menu")
	r.conta = { "id":"x", "nome":"Jogador Nome14", "nivel":12, "sobra":130, "custo":320, "fichas":3, "pecas":["pente/estendido"], "xp":900 }
	await _foto("2_menu", "menu")
	await _foto("3_bots", "bots")
	await _foto("4_sem_conexao", "online")
	r.ligado = true
	m.recado = "Não achei essa sala. Confira o código."
	m._codigo = "ABCD"
	await _foto("5_online", "online")
	await _foto("6_criar", "criar")
	var g := func(n: String, t: int) -> Dictionary: return { "nome":n, "nivel":7.0, "time":float(t), "pronto":t == 0 }
	r.sala = { "codigo":"WMQG", "publica":false, "porTime":2.0, "mapa":"deposito", "dificuldade":"normal", "bots":true, "jogando":false, "eu":0.0, "dono":true, "jogadores":[g.call("Jogador Nome14", 0), g.call("Marina_Silva14", 1), g.call("Beto", 0)] }
	m.recado = "Espere todos voltarem para a sala."
	await _foto("7_sala", "sala")
	r.sala.publica = true
	r.sala.bots = false
	m.recado = ""
	await _foto("8_rapida", "sala")
	jogo.cfg.builds.rifle = { "pente":"estendido" }
	m._encaixe = "mira"
	m._previa = "holo"
	await _foto("9_arsenal", "arsenal")
	jogo.cfg.jogo = 2 # final online: mesma tela com o que a partida rendeu
	await jogo._preparar()
	var e := []
	for i in 4:
		e.append({ "nome":["Jogador Nome14", "Beto", "Marina_Silva14", "Duda"][i], "builds":{ "rifle":{ "mira":"holo", "cano":"longo", "boca":"silenciador", "pente":"estendido", "punho":"vertical" }, "smg":{}, "shotgun":{}, "sniper":{ "mira":"longa", "punho":"bipe" } } })
	var q := Replica.new({ "mapa":"casa", "porTime":2, "dificuldade":"normal", "elenco":e, "eu":0, "seq":0, "quebrados":[] })
	var velha: Partida = jogo.p
	jogo.p = q
	await jogo._montar(velha)
	q.placar = [4, 2]
	for j in q.jogadores:
		j.tiros = 130
		j.acertos = 40
		j.abates = 12
		j.mortes = 10
		j.dano_feito = 1240
	m.premio = { "total":180.0, "partes":[["Partida completa", 60.0], ["Vitória", 60.0], ["12 abates", 120.0]], "subiu":1.0 }
	await _foto("a_final", "final")
	q.fase = "jogo"
	q.relogio = 80
	jogo.modo = "pausa"
	await _foto("b_pausa", "pausa")
	for t in [false, true]:
		m.toque = t
		await _foto("d_ajustes"+("_toque" if t else ""), "ajustes")
		await _foto("e_controles"+("_toque" if t else ""), "controles")
	# os outros com as peças na mão
	m.mostrar("")
	jogo.hud.visible = true
	jogo.hud.ping = 64
	jogo.modo = "jogo"
	q.fase = "jogo"
	var eu := q.eu
	eu.x = -1
	eu.z = 16
	eu.yaw = 0
	eu.pitch = -0.05
	for i in 3:
		var j := q.jogadores[i+1]
		j.x = -1+(i-1)*1.3
		j.z = 13.6
		j.yaw = PI/2
		j.primaria = ["rifle", "smg", "sniper"][i]
	await _foto("c_pecas", "")
	print("%d erro(s)" % erros)
	get_tree().quit(1 if erros else 0)

func _foto(nome: String, pagina: String) -> void:
	var m: Menu = jogo.menu
	if pagina:
		m.mostrar(pagina)
	await _s(0.45)
	if pagina:
		for q in [[m._coluna, m._rolagem], [m._lado, m._rolagem_lado]]:
			var cheio: Vector2 = q[0].get_combined_minimum_size()
			if cheio.y > q[1].size.y+0.5 or cheio.x > q[1].size.x+0.5:
				erros += 1
				print("FALHOU  não cabe: %s (%s de %s)" % [nome, cheio, q[1].size])
	if pasta:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(pasta+"/"+nome+".png")

func _s(s: float) -> void:
	await get_tree().create_timer(s).timeout
