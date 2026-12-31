extends SceneTree
## Joga as partidas gravadas por bots.mjs e aponta onde a primeira diferença aparece.
## godot --headless --path godot --script res://testes/bots.gd -- arquivo.json [parte de quantas, ex.: 0/4]

class Semente:
	var s: int
	func n() -> float:
		s = (s*1664525+1013904223) & 0xffffffff
		return s/4294967296.0

class MundoWeb extends Mundo: ## caminho calculado passo a passo como na web, para empatar nos mesmos lugares
	func celula(x: float, z: float) -> int:
		return _aberta(x, z, clampi(floori((x+mapa.meiaX)/CEL), 0, W-1), clampi(floori((z+mapa.meiaZ)/CEL), 0, D-1))
	func caminho(ax: float, az: float, bx: float, bz: float, custo := 3.0) -> Array[Mundo.Ponto]:
		var ini := celula(ax, az)
		var fim := celula(bx, bz)
		var g := PackedFloat32Array()
		g.resize(W*D)
		g.fill(INF)
		var f := PackedFloat32Array()
		f.resize(W*D)
		var pai := PackedInt32Array()
		pai.resize(W*D)
		pai.fill(-1)
		var feito := PackedByteArray()
		feito.resize(W*D)
		var est := func(k: int) -> float: return sqrt(float((k%W-fim%W)**2+(k/W-fim/W)**2))
		var ab := [ini]
		g[ini] = 0
		f[ini] = est.call(ini)
		var perto := ini
		var pd: float = est.call(ini)
		while ab:
			var m := 0
			for q in range(1, ab.size()):
				if f[ab[q]] < f[ab[m]]:
					m = q
			var k: int = ab[m]
			ab[m] = ab[-1]
			ab.pop_back()
			if feito[k]:
				continue
			feito[k] = 1
			var e: float = est.call(k)
			if e < pd:
				pd = e
				perto = k
			if k == fim:
				break
			var i := k%W
			var j := k/W
			for dj in range(-1, 2):
				for di in range(-1, 2):
					var a := i+di
					var b := j+dj
					if (not di and not dj) or a < 0 or b < 0 or a >= W or b >= D:
						continue
					var n := b*W+a
					if feito[n] or bloqueio[n] == 1 or (di and dj and (bloqueio[j*W+a] or bloqueio[b*W+i] or bloqueio[n])):
						continue
					var c := g[k]+sqrt(float(di*di+dj*dj))+(custo if bloqueio[n] == 2 else 0.0)
					if c < g[n]:
						g[n] = c
						pai[n] = k
						f[n] = c+est.call(n)
						ab.append(n)
		var r: Array[Mundo.Ponto] = []
		var k := fim if feito[fim] else perto
		while k != -1:
			r.append(_centro(k%W, k/W))
			k = pai[k]
		r.reverse()
		return r

func _init() -> void:
	var casos: Array = Dados.ler(OS.get_cmdline_user_args()[0])
	var ruins := 0
	if OS.get_cmdline_user_args().size() > 1:
		var f := OS.get_cmdline_user_args()[1].split("/")
		casos = range(casos.size()).filter(func(i): return i%int(f[1]) == int(f[0])).map(func(i): return casos[i])
	for c in casos:
		var p := Partida.new(c.mapa, "rifle", int(c.porTime))
		p.comecar(c.nivel)
		p.mundo.soltar()
		p.mundo = MundoWeb.new(Dados.mapas[c.mapa])
		p.eu.piloto = true
		p.olhar_cada = 1
		p.comeco = 0
		p.rodada = 0
		p.placar = [0, 0]
		p.acaso = Semente.new()
		p.acaso.s = int(c.semente)
		p.nova_rodada()
		var ok := true
		for q in 60*45:
			p.atualizar(1.0/60)
			if q%15:
				continue
			var e := [p.acaso.s]
			for j in p.jogadores:
				e.append_array([j.x, j.z, j.yaw, j.vida])
			e.append(p.mundo.paineis.reduce(func(a, b): return a+int(b.vivo), 0))
			e.append_array(p.placar)
			for i in e.size():
				if absf(e[i]-c.estados[q/15][i]) > 1e-3 and ok:
					ok = false
					print("DIFERENTE %s %dx%d %s aos %.2f s, campo %d: godot %s, web %s" % [c.mapa, c.porTime, c.porTime, c.nivel, q/60.0, i, e[i], c.estados[q/15][i]])
			if not ok:
				ruins += 1
				break
		p.soltar()
	print("%d de %d partidas de bots iguais às da web" % [casos.size()-ruins, casos.size()])
	quit(1 if ruins else 0)
