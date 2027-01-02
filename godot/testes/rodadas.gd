extends Node
## Percorre uma partida inteira pela tela: menu, preparo, rodada, morte, fim, revanche e saída. Roda sem janela:
## godot --headless --path godot -- --teste=res://testes/rodadas.gd
var jogo: Node
var p: Partida
var erros := 0

func _ready() -> void:
	var hud: Hud = jogo.hud
	await _s(0.5)
	await _clica("Contra bots")
	await _clica("2x2")
	await _s(1.2)
	_ok("menu troca para 2x2", jogo.p.por_time == 2 and jogo.p.jogadores.size() == 4)
	var velha: WeakRef = weakref(jogo.p)
	await _clica("Depósito")
	await _s(1.2)
	_ok("menu troca o mapa", jogo.p.mapa_id == "deposito")
	_ok("partida antiga sai da memória", velha.get_ref() == null)
	await _clica("Difícil")
	await _clica("Jogar")
	await _s(0.4)
	p = jogo.p
	var j := p.eu
	_ok("começa no preparo da rodada 1, no difícil", p.fase == "preparo" and p.rodada == 1 and p.dificuldade == "dificil")
	var onde := Vector2(j.x, j.z)
	_tecla(KEY_W, true)
	_tecla(KEY_G, true)
	await _s(0.4)
	_tecla(KEY_W, false)
	_tecla(KEY_G, false)
	_ok("no preparo ninguém anda", onde.distance_to(Vector2(j.x, j.z)) < 0.01)
	_tecla(KEY_3, true)
	await _s(0.1)
	_tecla(KEY_3, false)
	_ok("tecla 3 escolhe a terceira arma", j.primaria == Dados.primarias[2])
	hud.tocando = true
	await _s(0.1)
	var t := InputEventScreenTouch.new()
	t.position = hud._cartas()[1].get_center()
	t.pressed = true
	jogo._input(t)
	await _s(0.1)
	_ok("toque na carta escolhe a segunda arma", j.primaria == Dados.primarias[1])
	hud.tocando = false
	p.relogio = 0.05
	await _s(0.3)
	_ok("a rodada começa sem lançar a granada pedida antes", p.fase == "jogo" and p.granadas.is_empty())
	_tecla(KEY_3, true)
	await _s(0.1)
	_tecla(KEY_3, false)
	_ok("na rodada a tecla 3 pega a faca", j.primaria == Dados.primarias[1] and j.ordem.slot == 2)
	_tecla(KEY_ESCAPE, true)
	_tecla(KEY_ESCAPE, false)
	await _s(0.2)
	var r := p.relogio
	await _s(0.3)
	_ok("pausa para o relógio", jogo.modo == "pausa" and p.relogio == r)
	await _clica("Continuar")
	var ini := p.jogadores.filter(func(e): return e.time != j.time)
	p.ferir(j, 500, ini[0], false, "rifle")
	await _s(0.2)
	_ok("quem cai assiste ao parceiro", not j.vivo and p.foco() == p.jogadores[1])
	for e in ini:
		p.ferir(e, 500, p.jogadores[1], false, "rifle")
	await _s(0.2)
	_ok("parceiro vivo garante o ponto", p.fase == "fim" and p.placar[j.time] == 1)
	var lado := p.atacante
	p.relogio = 0.01
	await _s(0.3)
	_ok("nova rodada troca os lados e todos voltam", p.rodada == 2 and p.atacante != lado and p.vivos(0).size()+p.vivos(1).size() == 4)
	p.fase = "jogo"
	p.relogio = 0.01
	var antes: int = p.placar[1-p.atacante]
	await _s(0.2)
	_ok("tempo esgotado dá ponto para a defesa", p.placar[1-p.atacante] == antes+1)
	p.placar = [4, 1]
	p.fase = "fim"
	p.relogio = 0.01
	await _s(0.3)
	_ok("quatro rodadas acabam a partida", p.fase == "final" and jogo.modo == "final")
	await _clica("Revanche")
	await _s(0.3)
	_ok("revanche zera tudo", p.placar == [0, 0] and p.rodada == 1 and j.abates == 0 and jogo.modo == "jogo")
	jogo._pausar()
	await _s(0.1)
	await _clica("Sair da partida")
	_ok("sair pede confirmação", jogo.modo == "pausa")
	await _clica("Sair mesmo? A partida acaba")
	_ok("segundo toque sai", jogo.modo == "menu")
	print("%d erro(s)" % erros)
	get_tree().quit(1 if erros else 0)

func _ok(nome: String, certo: bool) -> void:
	print(("ok      " if certo else "FALHOU  ")+nome)
	erros += int(not certo)

func _clica(texto: String) -> void:
	for b: Button in jogo.menu.find_children("*", "Button", true, false):
		if (b.text == texto or b.name == texto) and b.is_visible_in_tree():
			b.pressed.emit()
			await _s(0.1)
			return
	_ok("botão \"%s\" existe" % texto, false)

func _tecla(k: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = on
	Input.parse_input_event(e)

func _s(s: float) -> void:
	await get_tree().create_timer(s).timeout
