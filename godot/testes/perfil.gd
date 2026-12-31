extends SceneTree
## Onde o tempo das regras é gasto numa partida de bots. godot --headless --path godot --script res://testes/perfil.gd -- mapa por_time segundos

class MundoMedido extends Mundo:
	var g := {}
	func _soma(n: String, ini: int) -> void:
		var us := Time.get_ticks_usec()-ini
		if not g.has(n):
			g[n] = [0, 0, 0]
		g[n][0] += 1
		g[n][1] += us
		g[n][2] = maxi(g[n][2], us)
	func raio(a: float, b: float, c: float, d: float, e: float, f: float, m: float, l = null) -> Mundo.Batida:
		var i := Time.get_ticks_usec()
		var r := super(a, b, c, d, e, f, m, l)
		_soma("raio", i)
		return r
	func caminho(a: float, b: float, c: float, d: float, e := 3.0) -> Array[Mundo.Ponto]:
		var i := Time.get_ticks_usec()
		var r := super(a, b, c, d, e)
		_soma("caminho", i)
		return r
	func quebrar(l: Array[Mundo.Bloco]) -> Array[Mundo.Bloco]:
		var i := Time.get_ticks_usec()
		var r := super(l)
		_soma("quebrar", i)
		return r
	func _recalcular(a: float, b: float, c: float, d: float) -> void:
		var i := Time.get_ticks_usec()
		super(a, b, c, d)
		_soma("recalcular", i)
	func mover(a: Jogador, b: float, c: float, d: float) -> void:
		var i := Time.get_ticks_usec()
		super(a, b, c, d)
		_soma("mover", i)
	func consertar() -> Array[Mundo.Bloco]:
		var i := Time.get_ticks_usec()
		var r := super()
		_soma("consertar", i)
		return r
	func reta_livre(a: float, b: float, c: float, d: float) -> bool:
		var i := Time.get_ticks_usec()
		var r := super(a, b, c, d)
		_soma("reta_livre", i)
		return r

class PartidaMedida extends Partida:
	func disparar(j: Jogador, a: Arma) -> void:
		var i := Time.get_ticks_usec()
		super(j, a)
		mundo._soma("disparar_"+a.id, i)

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var p := PartidaMedida.new(a[0], "rifle", int(a[1]))
	p.mundo.soltar()
	var m := MundoMedido.new(Dados.mapas[a[0]])
	print("montar: ", m.g)
	m.g = {}
	p.mundo = m
	p.eu.piloto = true
	p.comecar("dificil")
	var passos := 0
	var total := 0
	var fim := Time.get_ticks_msec()+int(a[2])*1000
	while Time.get_ticks_msec() < fim:
		var antes: Dictionary = m.g.duplicate(true)
		var i := Time.get_ticks_usec()
		p.atualizar(1.0/60)
		var us := Time.get_ticks_usec()-i
		total += us
		passos += 1
		if us > 15000:
			var d := {}
			for k in m.g:
				var q: Array = antes.get(k, [0, 0, 0])
				if m.g[k][1]-q[1] > 500:
					d[k] = "%dx %.1f ms" % [m.g[k][0]-q[0], (m.g[k][1]-q[1])/1000.0]
			print("  passo lento %.1f ms %s %s" % [us/1000.0, p.fase, d])
		if p.fase == "final":
			p.comecar("dificil")
	print("%d passos, %.2f ms por passo" % [passos, total/1000.0/passos])
	for k in m.g:
		print("  %-11s %6.2f por passo, %.3f ms cada, pior %.1f, soma %.2f ms por passo" % [k, float(m.g[k][0])/passos, m.g[k][1]/1000.0/m.g[k][0], m.g[k][2]/1000.0, m.g[k][1]/1000.0/passos])
	p.soltar()
	quit()
