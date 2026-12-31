extends Node
## Joga com teclado, mouse e toque simulados e confere se cada comando faz o que deve. Roda sem janela:
## godot --headless --path godot -- --teste=res://testes/controles.gd
var jogo: Node
var p: Partida
var erros := 0

func _ready() -> void:
	jogo.cfg.jogo = 0 # treino
	jogo.cfg.mapa = "casa"
	await jogo._preparar()
	jogo._jogar()
	p = jogo.p
	var j := p.eu
	var hud: Hud = jogo.hud
	await _s(0.2)
	var z := j.z
	_tecla(KEY_W, true)
	await _s(0.6)
	var anda := z-j.z
	_ok("W anda para a frente", anda > 1.5)
	_tecla(KEY_SHIFT, true)
	await _s(0.6)
	_ok("Shift corre", j.correndo)
	_tecla(KEY_SHIFT, false)
	_tecla(KEY_W, false)
	_tecla(KEY_SPACE, true)
	await _s(0.12)
	_ok("Espaço pula", j.y > 0.2)
	_tecla(KEY_SPACE, false)
	await _s(0.7)
	await _toca(KEY_C)
	await _s(0.4)
	_ok("C agacha", absf(j.alt-1.25) < 0.05)
	await _toca(KEY_Z)
	await _s(0.6)
	_ok("Z deita", j.alt < 0.6)
	await _toca(KEY_Z)
	await _s(0.8)
	_ok("Z levanta", j.alt > 1.7)
	_tecla(KEY_E, true)
	await _s(0.4)
	_ok("E inclina para a direita", j.inclina > 0.9)
	_tecla(KEY_E, false)
	var yaw := j.yaw
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(100, 0)
	m.screen_relative = Vector2(100, 0)
	Input.parse_input_event(m)
	await _s(0.1)
	_ok("mouse gira a mira", absf(yaw-j.yaw-0.22) < 0.01)
	_botao(MOUSE_BUTTON_RIGHT, true)
	await _s(0.4)
	_ok("botão direito mira", j.mira > 0.9)
	_botao(MOUSE_BUTTON_RIGHT, false)
	_botao(MOUSE_BUTTON_LEFT, true)
	await _s(0.5)
	_botao(MOUSE_BUTTON_LEFT, false)
	_ok("botão esquerdo atira em rajada", j.pentes[0] < 27)
	await _toca(KEY_R)
	await _s(2.3)
	_ok("R recarrega", j.pentes[0] == 30)
	await _toca(KEY_G)
	await _s(0.1)
	_ok("G lança granada", p.granadas.size() == 1)
	# carga na parede de gesso entre a sala e o quarto
	_leva(-4.0, 1.2, 0)
	await _s(0.1)
	_ok("aviso de carga aparece", hud._pode_carga)
	await _toca(KEY_F)
	await _s(0.1)
	_ok("F coloca a carga", p.cargas.size() == 1)
	_leva(-4.0, 6.0, 0)
	var antes := _vivos()
	await _s(3.7)
	_ok("carga abre a parede (%d painéis)" % (antes-_vivos()), antes-_vivos() > 8 and p.mundo.livre(-4, 0, 0, 0.3, 1.75))
	# alvo morre e volta
	var a: Jogador = p.jogadores[2]
	a.x = 5.0
	a.z = 12.0
	_leva(5.0, 16.0, 0)
	await _s(0.1)
	_botao(MOUSE_BUTTON_LEFT, true)
	await _s(1.2)
	_botao(MOUSE_BUTTON_LEFT, false)
	_ok("tiros derrubam o alvo", p.eu.abates >= 1)
	await _s(2.6)
	_ok("alvo volta", a.vivo)
	await _toca(KEY_T)
	_ok("T refaz as paredes", _vivos() == p.mundo.paineis.size())
	await _toca(KEY_ESCAPE)
	_ok("Esc pausa", jogo.modo == "pausa" and jogo.menu.visible)
	for t in ["ajustes", "controles", "pausa"]:
		jogo.menu.mostrar(t)
		await _s(0.05)
	jogo.menu.continuar.emit()
	# toque
	z = j.z
	_dedo(0, Vector2(200, 500), true)
	_ok("tocar na tela liga os botões", hud.tocando)
	_arrasta(0, Vector2(200, 380), Vector2(0, -120))
	await _s(0.6)
	_ok("alavanca anda e corre", z-j.z > 1.5 and j.correndo)
	_dedo(0, Vector2(200, 380), false)
	yaw = j.yaw
	_dedo(1, Vector2(700, 300), true)
	_arrasta(1, Vector2(760, 300), Vector2(60, 0))
	await _s(0.1)
	_ok("dedo do lado direito gira a mira", yaw-j.yaw > 0.08)
	_dedo(1, Vector2(760, 300), false)
	var bs := hud._botoes()
	var tiros: int = j.pentes[0]
	yaw = j.yaw
	_dedo(2, bs.atirar[0], true)
	await _s(0.4)
	_arrasta(2, bs.atirar[0]+Vector2(40, 0), Vector2(40, 0))
	await _s(0.1)
	_ok("Atirar dispara e o mesmo dedo mira", j.pentes[0] < tiros and yaw-j.yaw > 0.05)
	_dedo(2, bs.atirar[0], false)
	for b in [["mirar", func(): return j.mira > 0.8], ["agachar", func(): return j.alt < 1.35], ["deitar", func(): return j.alt < 0.7], ["arma2", func(): return j.slot == 1], ["granada", func(): return p.granadas.size() == 1], ["esq", func(): return hud.inclinar == -1], ["pausa", func(): return jogo.modo == "pausa"]]:
		_dedo(3, bs[b[0]][0], true)
		await _s(0.06)
		_dedo(3, bs[b[0]][0], false)
		await _s(0.5)
		_ok("botão "+b[0], b[1].call())
	jogo._notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	_ok("voltar do Android sai da pausa", jogo.modo == "jogo")
	jogo._notification(NOTIFICATION_APPLICATION_PAUSED)
	_ok("sair do aplicativo pausa", jogo.modo == "pausa")
	jogo.vis.graficos(not jogo.cfg.leve)
	await _s(0.1)
	jogo.vis.graficos(jogo.cfg.leve)
	print("%d erro(s)" % erros)
	get_tree().quit(1 if erros else 0)

func _ok(nome: String, certo: bool) -> void:
	print(("certo   " if certo else "ERRADO  ")+nome)
	erros += 0 if certo else 1

func _s(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _vivos() -> int:
	return p.mundo.paineis.filter(func(q): return q.vivo).size()

func _leva(x: float, z: float, yaw: float) -> void:
	p.eu.x = x
	p.eu.z = z
	p.eu.yaw = yaw
	p.eu.pitch = 0

func _tecla(k: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = on
	Input.parse_input_event(e)

func _toca(k: Key) -> void:
	_tecla(k, true)
	await _s(0.05)
	_tecla(k, false)

func _botao(b: MouseButton, on: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = on
	Input.parse_input_event(e)

func _dedo(i: int, pos: Vector2, on: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = pos
	e.pressed = on
	jogo._input(e)

func _arrasta(i: int, pos: Vector2, d: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = pos
	e.relative = d
	jogo._input(e)
