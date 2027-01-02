extends Node
## Peças, contas e a tela do Arsenal. godot --headless --path godot -- --teste=res://testes/arsenal.gd
var jogo: Node
var erros := 0

func _ready() -> void:
	# cada peça: um ganho e uma perda, desenho próprio e medidas para a mira e a boca
	var certo := true
	var modelos := true
	for arma: String in Dados.primarias:
		var nos := Materiais.modelo("arma_"+arma)
		var m: Dictionary = Dados.pecas[arma]
		for e in Acessorios.encaixes:
			for q in Acessorios.opcoes(e[0], arma):
				var f := Acessorios.efeitos(e[0], q, arma)
				var ganhos := 0
				for k in f:
					ganhos += int(Acessorios.bom(k, f[k]))
				if f.size() != 2 or ganhos != 1:
					certo = false
					print("  troca injusta: ", arma, " ", q, " ", f)
				var a := Acessorios.montar(arma, { e[0]:q })
				var b: Arma = Dados.armas[arma]
				var mudou := 0
				for k in ["coice", "spread", "mira", "pontaria", "zoom", "longe", "vel", "cad", "recarga", "pente", "barulho"]:
					mudou += int(not is_equal_approx(a.get(k), b.get(k)))
				if mudou != 2:
					certo = false
					print("  peça sem efeito: ", arma, " ", q)
				if not nos.has("%s_%s" % [e[0], q]) or (e[0] == "mira" and not m.miras.has(q)) or (e[0] == "cano" and not m.pontas.has(q)) or (e[0] == "boca" and not m.bocas.has(q)):
					modelos = false
					print("  sem modelo: ", arma, " ", e[0], " ", q)
		for n in nos:
			nos[n].free()
	_ok("cada peça tem um ganho e uma perda que mudam a arma", certo)
	_ok("cada peça tem modelo e medidas", modelos)
	var r := Acessorios.montar("rifle", { "cano":"pesado", "boca":"compensador" })
	_ok("efeitos multiplicam", is_equal_approx(r.coice, Dados.armas.rifle.coice*0.64) and is_equal_approx(r.vel, 0.9))
	_ok("arma de fábrica não muda", is_equal_approx(Dados.armas.rifle.vel, 1.0) and Dados.armas.rifle.pontaria == 1.0)
	var l := Acessorios.limpar({ "rifle":{ "mira":"holo", "boca":"choke", "cano":7, "xx":"yy" }, "smg":3, "bazuca":{} })
	_ok("build estranha é filtrada", l == { "rifle":{ "mira":"holo" }, "smg":{}, "shotgun":{}, "sniper":{} })
	var c := ConfigFile.new()
	c.set_value("ajustes", "builds", { "sniper":{ "mira":"longa" } })
	var d := ConfigFile.new()
	d.parse(c.encode_to_text())
	_ok("build volta igual do arquivo", Acessorios.limpar(d.get_value("ajustes", "builds")).sniper == { "mira":"longa" })
	# tela
	var menu: Menu = jogo.menu
	await _s(0.5)
	_cabe("menu")
	await _clica("arsenal")
	await _clica("encaixe_pente") # sem conta: dá para olhar a peça, não para usar
	await _clica("peca_estendido")
	_ok("peça bloqueada só mostra", menu._bancada.build == { "pente":"estendido" } and jogo.cfg.builds.rifle.is_empty() and jogo.p.arma(jogo.p.eu).pente == 30 and not menu._bancada._libera.visible)
	for e in Acessorios.pecas:
		for q in Acessorios.pecas[e]:
			jogo.rede.conta.pecas.append("%s/%s" % [e, q])
	menu.mostrar("arsenal")
	_ok("abre o Arsenal", menu.pagina == "arsenal" and menu._bancada.visible and get_viewport().disable_3d)
	await _clica("encaixe_pente")
	await _clica("peca_estendido")
	var p: Partida = jogo.p
	_ok("peça entra na arma e o pente enche", p.arma(p.eu).pente == 38 and p.eu.pentes[0] == 38)
	await _clica("encaixe_mira")
	await _clica("peca_luneta2")
	_ok("as peças somam e a escolhida fica marcada", jogo.cfg.builds.rifle == { "pente":"estendido", "mira":"luneta2" } and p.arma(p.eu).zoom < 0.6)
	await _clica("peca_padrao")
	_ok("de fábrica tira a peça", jogo.cfg.builds.rifle == { "pente":"estendido" })
	for arma in Dados.primarias: # todas as telas cabem, com todas as peças
		await _texto(Dados.armas[arma].nome)
		_ok("Arsenal troca para "+arma, jogo.cfg.primaria == arma and menu._bancada.arma == arma)
		for e in Acessorios.encaixes:
			await _clica("encaixe_"+e[0])
			await _clica("peca_"+Acessorios.opcoes(e[0], arma)[-1])
			_cabe("%s %s" % [arma, e[0]])
	await _clica("voltar_fabrica")
	_ok("tirar todas limpa só a arma aberta", jogo.cfg.builds.sniper.is_empty() and jogo.cfg.builds.rifle.size() == 5)
	await _texto("Rifle")
	await _texto("Pronto")
	_ok("Pronto volta ao menu e a cena volta", menu.pagina == "menu" and not get_viewport().disable_3d)
	await _texto("Contra bots")
	_cabe("bots")
	await _texto("2x2")
	await _s(1.2)
	await _texto("Jogar")
	await _s(0.3)
	p = jogo.p
	_ok("a build vai para a partida nova e os bots ficam de fábrica", p.eu.armas.size() == 3 and p.jogadores[1].armas.is_empty() and p.eu.primaria == "rifle" and p.eu.pentes[0] == p.arma(p.eu).pente and p.arma(p.eu).pente == 24)
	jogo._pausar()
	await _s(0.1)
	_ok("no meio da partida não dá para mexer na arma", not menu.find_child("arsenal", true, false))
	# regras
	for caso in [[{}, 1.0], [{ "punho":"inclinada" }, 1.2], [{ "mira":"luneta2" }, 0.8]]:
		var q := Partida.new("casa", "rifle", 0)
		q.eu.equipar({ "rifle":caso[0] })
		q.eu.ordem.mirar = true
		q.atualizar(1.0/60)
		_ok("mirar anda %.1f vez(es)" % caso[1], is_equal_approx(q.eu.mira, 13.0/60*caso[1]))
		q.soltar()
	print("%d erro(s)" % erros)
	get_tree().quit(1 if erros else 0)

func _cabe(onde: String) -> void:
	var menu: Menu = jogo.menu
	var cheio := menu._coluna.get_combined_minimum_size().y
	var bom := cheio <= menu._rolagem.size.y+0.5
	if menu._bancada.visible:
		var b := menu._bancada
		bom = bom and b._quadro.size.y > 150
		for carta: Control in b._cartas.get_children():
			var v: Control = carta.get_child(0)
			bom = bom and v.get_combined_minimum_size().y <= carta.size.y-20 and carta.get_global_rect().end.x <= menu.size.x and carta.get_global_rect().end.y <= menu.size.y
	if not bom:
		_ok("cabe na tela: %s (coluna %d de %d)" % [onde, cheio, menu._rolagem.size.y], false)

func _ok(nome: String, certo: bool) -> void:
	print(("ok      " if certo else "FALHOU  ")+nome)
	erros += int(not certo)

func _clica(nome: String) -> void:
	await _aperta(jogo.menu.find_child(nome, true, false), nome)

func _texto(texto: String) -> void:
	for b: Button in jogo.menu.find_children("*", "Button", true, false):
		if b.text == texto or b.name == texto:
			await _aperta(b, texto)
			return
	_ok("botão \"%s\" existe" % texto, false)

func _aperta(b: Button, nome: String) -> void:
	if not b or not b.is_visible_in_tree():
		_ok("botão \"%s\" existe" % nome, false)
		return
	b.pressed.emit()
	await _s(0.08)

func _s(s: float) -> void:
	await get_tree().create_timer(s).timeout
