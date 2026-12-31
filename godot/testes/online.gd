extends Node
## Um jogador da partida online de teste. Quem abre é online/testes/godot.mjs.
## papel: dono (cria a sala), amigo (entra pelo código e cai no meio) ou solo (sala com bots)
var jogo: Node
var erros := 0
var papel := ""
var codigo := ""
var bot: Bot
var de: Replica
var maior := 0.0
var correcoes := 0
var saltos := 0
var meus_tiros := 0
var tiros_servidor := 0
var tremeu := 0.0 ## maior pulo da câmera entre dois passos
var _cam := Vector3.INF
var _livre := 0.0 ## segundos de rodada valendo

func _ready() -> void:
	process_physics_priority = -1
	seed(Time.get_ticks_usec())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--papel="):
			papel = a.trim_prefix("--papel=")
		elif a.begins_with("--codigo="):
			codigo = a.trim_prefix("--codigo=")
		elif a.begins_with("--armas=") and OS.get_cmdline_user_args().has("--papel=dono"):
			_armas(a.trim_prefix("--armas="))
	jogo.set_meta("piloto", true)
	var rede: Rede = jogo.rede
	var menu: Menu = jogo.menu
	_ok("conecta e ganha uma conta", await _ate(func(): return rede.ligado) and rede.conta.has("id") and rede.conta.fichas == 3)
	menu.mostrar("menu")
	await _clica("Jogar online")
	_ok("tela online pronta", menu.pagina == "online" and menu.find_child("nome", true, false) != null)
	var e: LineEdit = menu.find_child("nome", true, false)
	e.text = papel
	e.text_changed.emit(papel)
	e.text_submitted.emit(papel)
	await _ate(func(): return rede.conta.nome == papel)
	_ok("nome vai para a conta", rede.conta.nome == papel)
	if papel != "amigo": # libera e monta uma arma pela tela
		menu.mostrar("menu")
		await _clica("Arsenal")
		await _clica("encaixe_pente")
		await _clica("peca_estendido")
		await _clica("liberar")
		_ok("libera a peça e ela entra na arma", await _ate(func(): return jogo.cfg.builds.rifle == { "pente":"estendido" }) and rede.conta.fichas == 2)
		await _clica("encaixe_punho")
		await _clica("peca_inclinada")
		await _clica("liberar")
		_ok("segunda peça", await _ate(func(): return jogo.cfg.builds.rifle.size() == 2))
		await _clica("Pronto")
		menu.mostrar("online")
		await _clica("Criar sala")
		if papel == "solo":
			await _clica("2x2")
			await _s(0.8)
		else:
			await _clica("1x1")
		await _clica("Criar")
		_ok("sala criada", await _ate(func(): return menu.pagina == "sala"))
		if papel == "dono":
			print("CODIGO "+rede.sala.codigo)
			_ok("amigo entra na sala", await _ate(func(): return rede.sala.jogadores.size() == 2, 25))
		await _clica("Começar")
	else:
		var c: LineEdit = menu.find_child("codigo", true, false)
		c.text_changed.emit("zzzz")
		await _clica("Entrar")
		_ok("código errado explica", await _ate(func(): return menu.recado != "") and menu.pagina == "online")
		c = menu.find_child("codigo", true, false)
		c.text_changed.emit(codigo.to_lower())
		await _clica("Entrar")
		_ok("entra pelo código", await _ate(func(): return menu.pagina == "sala"))
	_ok("a partida começa", await _ate(func(): return jogo.online != null and jogo.online.pronto and jogo.modo == "jogo", 15))
	var r: Replica = jogo.online
	if not r:
		_fim()
		return
	var dono := r.jogadores[0]
	_ok("builds de todos chegam", dono.builds.rifle == { "pente":"estendido", "punho":"inclinada" } and r.arma_de(dono, "rifle").pente == 38)
	if papel != "amigo":
		_ok("o servidor também enche o pente maior", await _ate(func(): return r.eu.pentes[0] == 38))
	r.aviso.connect(_aviso)
	await _ate(func(): return r.fase == "jogo")
	if papel == "amigo": # a internet cai no meio da rodada
		await _s(4)
		var id := r.eu.id
		print("DERRUBA")
		_ok("percebe a queda e continua na tela", await _ate(func(): return not jogo.rede.ligado) and jogo.modo == "jogo")
		_ok("volta sozinho para a partida", await _ate(func(): return jogo.online != null and jogo.online != r and jogo.online.pronto and jogo.modo == "jogo", 15))
		r = jogo.online
		if not r:
			_fim()
			return
		_ok("volta no próprio boneco", r.eu.id == id and r.seq > 60)
		r.aviso.connect(_aviso)
		await _s(1.5)
		_ok("anda logo depois de voltar", r._pendentes.size() > 0 or not r.eu.vivo)
	else: # menu aberto não para a partida
		await _s(2)
		var t := r.relogio
		jogo._pausar()
		await _s(0.6)
		_ok("menu aberto não para a partida", jogo.modo == "pausa" and (r.relogio < t-0.4 or r.fase != "jogo"))
		await _clica("Continuar")
	var fim := await _ate(func(): return r.fase == "final", 840.0 if OS.get_cmdline_user_args().has("--longo") else 75.0)
	await _s(0.8)
	_ok("chega ao fim e mostra a tela final", fim and jogo.modo == "final" and menu.pagina == "final")
	_ok("ganha XP se atirou, e só se atirou", (menu.premio.get("total", 0) > 0) == (r.eu.tiros > 0) and rede.conta.xp == menu.premio.get("total", 0))
	print("RESUMO final %s %s" % [r.placar, r.jogadores.map(func(j): return [j.nome, j.abates, j.mortes, j.dano_feito, j.tiros, j.acertos])])
	print("  maior correção %.3f m, %d correções, %d saltos, maior passo da câmera %.2f m, tiros %d (servidor %d)" % [maior, correcoes, saltos, tremeu, meus_tiros, r.eu.tiros])
	_ok("previsão bate com o servidor", maior < 0.35)
	_ok("câmera não pula", tremeu < 0.35)
	await _clica("Voltar para a sala")
	_ok("volta para a sala", menu.pagina == "sala")
	if papel == "solo": # recomeça e abandona
		var xp: int = rede.conta.xp
		await _s(0.4)
		await _clica("Começar")
		_ok("recomeça", await _ate(func(): return jogo.online != null and jogo.modo == "jogo", 15))
		jogo._pausar()
		await _clica("Sair da partida")
		await _clica("Sair mesmo? Você fica sem o XP")
		await _s(0.4)
		_ok("sai para o menu sem XP", menu.pagina == "menu" and not jogo.online and rede.sala.is_empty() and rede.conta.xp == xp)
		await _clica("Contra bots")
		await _clica("Jogar")
		await _ate(func(): return jogo.modo == "jogo")
		_ok("depois joga contra bots sem servidor", not jogo.p is Replica and jogo.p.fase == "preparo" and jogo.p.jogadores[1].bot != null)
	else:
		await _s(1)
	_fim()

func _fim() -> void:
	print("%d erro(s)" % erros)
	get_tree().quit(1 if erros else 0)

func _aviso(t: String, d: Dictionary) -> void:
	var r: Replica = jogo.online if jogo.online else jogo.p
	if t == "tiro" and d.j == r.eu:
		meus_tiros += 1
	elif t == "preparo" and bot:
		bot.reiniciar()
	elif t == "fimRodada" and papel != "solo":
		print("RESUMO rodada%d %s, paredes abertas %d, vidas %s" % [r.rodada, r.placar, r.mundo.paineis.filter(func(q): return not q.vivo).map(func(q): return q.id).hash(), r.jogadores.map(func(j): return ceili(j.vida))])

func _physics_process(dt: float) -> void: # um bot faz os pedidos no lugar da pessoa
	var r: Replica = jogo.online
	if not r or not r.pronto or jogo.modo != "jogo":
		_cam = Vector3.INF
		return
	if de != r:
		de = r
		bot = Bot.new(r, r.eu, Dados.dificuldades["normal"])
		bot.reiniciar()
		r.corrigiu.connect(func(d: Vector3, salto: bool):
			if salto:
				saltos += 1
				_cam = Vector3.INF
			elif r.eu.vivo:
				correcoes += 1
				maior = maxf(maior, d.length()))
	if r.eu.vivo:
		var c: Vector3 = Vector3(r.eu.x, 0, r.eu.z)+jogo.vis.erro*Vector3(1, 0, 1)
		if _cam != Vector3.INF:
			tremeu = maxf(tremeu, c.distance_to(_cam))
		_cam = c
	var o := r.eu.ordem
	r.eu.ordem = r.entrada
	r.entrada.pular = false
	if r.eu.vivo and r.fase != "fim":
		bot.pensar(dt)
		# na virada do preparo o servidor libera o pulo um instante antes de a tela saber: aí a correção é esperada
		_livre = _livre+dt if r.fase == "jogo" else 0.0
		if _livre > 0.6:
			r.entrada.pular = randf() < 0.01
		else:
			r.entrada.pular = false
	r.eu.ordem = o

func _armas(arq: String) -> void:
	var certo := true
	for c in JSON.parse_string(FileAccess.get_file_as_string(arq)):
		var a := Acessorios.montar(c[0], c[1])
		for k in ["dano", "cad", "coice", "spread", "mira", "pontaria", "zoom", "perto", "longe", "vel", "recarga", "pente", "barulho", "abafada"]:
			var v = c[2][k]
			if (v is bool and v != a.get(k)) or (not v is bool and absf(v-a.get(k)) > 1e-12):
				certo = false
				print("  diferente: ", c[0], c[1], " ", k, " ", v, " ", a.get(k))
	_ok("servidor e jogo dão os mesmos números para as armas montadas", certo)

func _ok(nome: String, certo: bool) -> void:
	print(("ok      " if certo else "FALHOU  ")+nome)
	erros += int(not certo)

func _clica(texto: String) -> void:
	for b: Button in jogo.menu.find_children("*", "Button", true, false):
		if (b.text == texto or b.name == texto) and b.is_visible_in_tree():
			b.pressed.emit()
			await _s(0.1)
			return
	_ok("botão \"%s\" existe (página %s)" % [texto, jogo.menu.pagina], false)

func _ate(f: Callable, seg := 6.0) -> bool:
	var t := Time.get_ticks_msec()
	while not f.call() and Time.get_ticks_msec()-t < seg*1000:
		await get_tree().process_frame
	return f.call()

func _s(s: float) -> void:
	await get_tree().create_timer(s).timeout
