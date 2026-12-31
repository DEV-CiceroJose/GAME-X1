extends SceneTree
## Partidas inteiras só de bots: confere se terminam, se ninguém atravessa parede e quanto cada passo pesa.
## godot --headless --path godot --script res://testes/simular.gd -- mapa por_time dificuldade partidas [segundos]

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var N := int(a[3])
	var vit := 0
	var falhas := 0
	var passos := 0
	var gasto := 0
	var lista := PackedInt32Array()
	var c := { "rod":0, "atq":0, "tempo":0, "quebras":0, "armas":{} }
	var total := 0.0
	var p := Partida.new(a[0], "rifle", int(a[1]))
	var m: Dictionary = p.mundo.mapa
	p.eu.piloto = true
	p.aviso.connect(func(t, d):
		if t == "fimRodada":
			c.rod += 1
			c.atq += int(d.time == p.atacante)
			c.tempo += int(d.motivo == "tempo")
		elif t == "morte":
			c.armas[d.arma] = c.armas.get(d.arma, 0)+1
		elif t == "quebrou":
			c.quebras += d.caidos.size())
	var limite := Time.get_ticks_msec()+(int(a[4])*1000 if a.size() > 4 else 600000) # para medir o peso sem jogar tudo
	for g in N:
		p.comecar(a[2])
		p.tempo = 0
		for q in 60*60*20:
			if p.fase == "final" or Time.get_ticks_msec() > limite:
				break
			var ini := Time.get_ticks_usec()
			p.atualizar(1.0/60)
			var us := Time.get_ticks_usec()-ini
			gasto += us
			lista.append(us)
			passos += 1
			for j in p.jogadores:
				if not is_finite(j.x+j.y+j.z+j.yaw+j.pitch+j.vida) or absf(j.x) > m.meiaX or absf(j.z) > m.meiaZ or j.y < -0.01 or (j.vivo and not p.mundo.livre(j.x, j.y+0.02, j.z, 0.25, j.alt-0.1)):
					falhas += 1
		if p.fase != "final" and Time.get_ticks_msec() <= limite:
			falhas += 1
			print("  FALHOU: não terminou")
		vit += int(p.placar[0] > p.placar[1])
		total += p.tempo
	lista.sort()
	print("%s %sx%s %s: amarelo vence %d/%d, ataque %d/%d, %.1f min por partida, %.0f s de ação por rodada, %d por tempo, %d painéis por rodada, %.2f ms por passo (99%%: %.1f, pior: %.1f), %d falha(s) %s" % [a[0], a[1], a[1], a[2], vit, N, c.atq, c.rod, total/N/60, total/maxi(1, c.rod)-8, c.tempo, c.quebras/maxi(1, c.rod), gasto/1000.0/passos, lista[lista.size()*99/100]/1000.0, lista[-1]/1000.0, falhas, c.armas])
	p.soltar()
	quit(1 if falhas else 0)
