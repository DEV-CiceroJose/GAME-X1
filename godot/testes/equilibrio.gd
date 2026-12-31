extends SceneTree
## Duelos curtos, frente a frente, de bots iguais com a mesma arma: um com a build, outro de fábrica. Perto de 50% é justo.
## Bots não controlam o recuo como gente: serve para achar exagero, não para afinar números.
## godot --headless --path godot --script res://testes/equilibrio.gd -- arma segundos

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var arma := a[0]
	var casos := [{}]
	for n in 3: # a primeira, a do meio e a última peça de cada encaixe
		var b := {}
		for e in Acessorios.encaixes:
			var o := Acessorios.opcoes(e[0], arma)
			b[e[0]] = o[mini(n, o.size()-1)]
		casos.append(b)
	var p := Partida.new("casa", arma, 1)
	p.eu.piloto = true
	for b in casos:
		var fim := Time.get_ticks_msec()+int(a[1])*1000/casos.size()
		var v := [0, 0]
		p.comecar("normal") # o parceiro é sempre normal: assim os dois lados são iguais
		var n := 0
		var primeiro := 0
		while Time.get_ticks_msec() < fim:
			n += 1 # a build troca de dono a cada rodada: se um dos lugares levar vantagem, ela se cancela
			var dono := n%2
			p.jogadores[dono].equipar({ arma:b })
			p.jogadores[1-dono].equipar({})
			p.nova_rodada()
			for j in p.jogadores:
				j.primaria = arma
				p.encher(j)
			_frente_a_frente(p)
			p.fase = "jogo"
			p.relogio = 15
			while p.fase == "jogo" and p.relogio > 0.1:
				p.atualizar(1.0/60)
			var ve := [p.jogadores[0].vivo, p.jogadores[1].vivo]
			if ve[0] != ve[1]: # tempo esgotado não conta
				v[0 if ve[dono] else 1] += 1
				primeiro += int(ve[0])
		var t: int = v[0]+v[1]
		print("%-8s %3d%% de %4d rodadas (margem %d; primeiro lugar vence %d%%)  %s" % [arma, roundi(100.0*v[0]/maxi(1, t)), t, roundi(98.0/sqrt(maxi(1, t))), roundi(100.0*primeiro/maxi(1, t)), b.values() if b else "de fábrica"])
	p.soltar()
	quit()

func _frente_a_frente(p: Partida) -> void: ## dois lugares sorteados, de 4 a 22 metros, com linha livre entre eles
	var m: Dictionary = p.mundo.mapa
	while true:
		var a := Vector2(randf_range(-m.meiaX, m.meiaX), randf_range(-m.meiaZ, m.meiaZ))
		var b := a+Vector2.from_angle(randf()*TAU)*randf_range(4, 22)
		if absf(b.x) > m.meiaX-0.5 or absf(b.y) > m.meiaZ-0.5 or not p.mundo.livre(a.x, 0.02, a.y, 0.4, 1.7) or not p.mundo.livre(b.x, 0.02, b.y, 0.4, 1.7) or not p.mundo.reta_livre(a.x, a.y, b.x, b.y):
			continue
		for i in 2:
			var j := p.jogadores[i]
			var de := a if i == 0 else b
			var para := b if i == 0 else a
			j.x = de.x
			j.z = de.y
			j.yaw = atan2(de.x-para.x, de.y-para.y)+randf_range(-0.6, 0.6)
		return
