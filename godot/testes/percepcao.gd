extends SceneTree
## O bot percebe um jogador parado, na frente dele, que conseguiria acertá-lo? Mede em até 1,5 s, como testes/percepcao.js da web.
## godot --headless --path godot --script res://testes/percepcao.gd -- dificuldade quantos

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var N := int(a[1])
	var r := {}
	for mapa in Dados.mapas:
		var p := Partida.new(mapa, "rifle", 1)
		p.comecar(a[0])
		var e := p.jogadores[0]
		var b := p.jogadores[1]
		var m: Dictionary = p.mundo.mapa
		var pr: Array = m.predio
		var q := 0
		while q < N:
			var dentro := randf() < 0.7
			var ponto := func(d: bool) -> Array:
				while true:
					var x: float = randf_range(-1, 1)*(m.meiaX-1)
					var z: float = randf_range(-1, 1)*(m.meiaZ-1)
					if (x > pr[0] and x < pr[2] and z > pr[1] and z < pr[3]) == d and p.mundo.livre(x, 0, z, 0.35, 1.75):
						return [x, z]
				return []
			var ep: Array = ponto.call(false)
			var bp: Array = ponto.call(dentro)
			var menor := 9
			for h in [1.6, 1.0, 0.4]:
				var v := Vector3(bp[0]-ep[0], h-1.6, bp[1]-ep[1])
				var d := v.length()
				v /= d
				var moles: Array[Mundo.Batida] = []
				var t := p.mundo.raio(ep[0], 1.6, ep[1], v.x, v.y, v.z, d, moles).t
				if t >= d-0.05 and not moles.any(func(k): return k.tipo == "gesso"):
					menor = mini(menor, moles.size())
			if menor > 2:
				continue
			q += 1
			for tiro in [false, true]:
				p.nova_rodada()
				p.atacante = 0
				p.fase = "jogo"
				p.relogio = 90
				e.x = ep[0]
				e.z = ep[1]
				b.x = bp[0]
				b.z = bp[1]
				b.yaw = atan2(b.x-e.x, b.z-e.z)
				b.bot.reiniciar()
				var viu := 0
				for i in 90:
					if tiro and i%20 == 5:
						p.barulho(e, 24)
					p.atualizar(1.0/60)
					e.vida = 100
					e.vivo = true
					if b.bot.alvo:
						viu = 1
						break
				var k := "%s, %s" % ["só tábuas no meio" if menor else "linha limpa", "atirando" if tiro else "quieto"]
				if not r.has(k):
					r[k] = [0, 0]
				r[k][0] += viu
				r[k][1] += 1
		p.soltar()
	for k in r:
		print("%s  %s: viu %d%% de %d" % [a[0], k, 100*r[k][0]/r[k][1], r[k][1]])
	quit()
