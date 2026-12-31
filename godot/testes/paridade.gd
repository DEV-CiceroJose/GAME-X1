extends SceneTree
## Repete no Godot as sequências gravadas por paridade.mjs e aponta a primeira diferença de cada uma.
## godot --headless --path godot --script res://testes/paridade.gd -- arquivo.json

func _init() -> void:
	var casos: Array = Dados.ler(OS.get_cmdline_user_args()[0])
	var ruins := 0
	var maior := 0.0
	var ini := Time.get_ticks_usec()
	var passos := 0
	for c in casos:
		var p := Partida.new(c.mapa, c.primaria, 1)
		p.fase = "jogo"
		for i in 2:
			var j := p.jogadores[i]
			p._nascer(j, c.ini[i][0], c.ini[i][1])
			j.primaria = c.primaria
			p.encher(j)
			j.yaw = c.ini[i][2]
			j.vida = 1000
		var ok := true
		for q in c.passos.size():
			for i in 2:
				var j := p.jogadores[i]
				var o := j.ordem
				var l: Array = c.passos[q][i]
				o.wx = l[0]
				o.wz = l[1]
				o.pular = l[2]
				o.correr = l[3]
				o.agachar = l[4]
				o.deitar = l[5]
				o.atirar = l[6]
				o.mirar = l[7]
				o.inclinar = l[8]
				o.slot = int(l[9])
				o.recarregar = o.recarregar or bool(l[10])
				o.granada = l[11]
				o.carga = l[12]
				if o.granada:
					j.granadas = 1
				if o.carga:
					j.cargas = 2
				j.yaw = l[13]
				j.pitch = l[14]
				j.semente = int(l[15])
				p.mexer(j, 1.0/60)
				p.usar_arma(j, 1.0/60)
			p.mover_granadas(1.0/60)
			p.cuidar_cargas(1.0/60)
			passos += 1
			var e := []
			for j in p.jogadores:
				e.append_array([j.x, j.y, j.z, j.alt, j.mira, j.coice, j.vida, j.pentes[0], j.pentes[1]])
			e.append(p.mundo.paineis.reduce(func(a, b): return a+int(b.vivo), 0))
			e.append(p.granadas.size()+p.cargas.size())
			for i in e.size():
				var d := absf(e[i]-c.estados[q][i])
				maior = maxf(maior, d)
				if d > 1e-4 and ok:
					ok = false
					ruins += 1
					print("DIFERENTE em %s/%s, passo %d, campo %d: godot %s, web %s" % [c.mapa, c.primaria, q, i, e[i], c.estados[q][i]])
			if not ok:
				break
		p.mundo.soltar()
	print("%d de %d sequências iguais, maior diferença %s, %.2f ms por passo com 2 jogadores" % [casos.size()-ruins, casos.size(), maior, (Time.get_ticks_usec()-ini)/1000.0/passos])
	quit(1 if ruins else 0)
