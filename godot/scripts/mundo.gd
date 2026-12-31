class_name Mundo
extends RefCounted
## Paredes, colisão, tiros que atravessam gesso, destruição e caminhos dos bots.
## Coordenadas em float (64 bits), e não Vector3 (32 bits), para dar a mesma conta do jogo web.

const ALTURA := 3.0
const ABERTURAS := { "porta":[1.4, 0.0, 2.2, 0], "tabua":[1.4, 0.0, 2.2, 1], "portao":[3.0, 0.0, 2.5, 1], "janela":[1.6, 0.9, 2.7, 1], "vao":[1.8, 0.9, 2.7, 0] }
const VIDA := { "gesso":40.0, "tabua":22.0 }

class Bloco: ## uma parede inteira, um móvel ou um painel que quebra
	var x0: float
	var x1: float
	var y0: float
	var y1: float
	var z0: float
	var z1: float
	var mx: float ## meio e metade do tamanho, vistos de cima
	var mz: float
	var hx: float
	var hz: float
	var tipo: String
	var indice := 0
	var paineis: Array[Bloco] = []
	var nl := 0 ## fileiras e colunas de painéis
	var nc := 0
	var em_x := false
	# só nos painéis
	var id := -1
	var g: Bloco = null
	var l := 0
	var k := 0
	var vivo := true
	var vida := 0.0
	func _init(a: float, b: float, c: float, d: float, e: float, f: float, t := "") -> void:
		x0 = a
		x1 = b
		y0 = c
		y1 = d
		z0 = e
		z1 = f
		mx = (a+b)/2
		mz = (e+f)/2
		hx = (b-a)/2
		hz = (f-e)/2
		tipo = t
	func cruza(a: float, b: float, c: float, d: float, e: float, f: float) -> bool:
		return d > x0 and a < x1 and f > z0 and c < z1 and e > y0 and b < y1

class Ponto: ## lugar no chão
	var x: float
	var z: float
	var id: int
	var t := 0.0
	func _init(a: float, b: float, i := -1) -> void:
		x = a
		z = b
		id = i

class Batida:
	var t: float
	var nx := 0.0
	var ny := 0.0
	var nz := 0.0
	var tipo := ""
	var painel: Bloco = null

var mapa: Dictionary
var grupos: Array[Bloco] = []
var paineis: Array[Bloco] = []
var tabuas: Array[Bloco] = []
var entradas: Array[Ponto] = [] ## do lado de fora de cada porta com tábuas
const CEL := 0.5
var W := 0
var D := 0
var bloqueio := PackedByteArray() ## por célula: 0 livre, 1 fechado, 2 tábuas (dá para quebrar)
var _inteiro := PackedByteArray()
var _grade := AStarGrid2D.new()
var _custo := 3.0
var _sujo := {} # parede -> área que mudou
const BALDE := 2.0 # o mapa dividido em quadrados: cada um sabe quais paredes e móveis encostam nele
var _baldes: Array = []
var _bw := 0
var _bd := 0
var _eixo := 0 # normal do último raio_caixa
var _sinal := 0.0
var _fim := 0.0 # distância em que o último raio sai da caixa

func _init(m: Dictionary) -> void:
	mapa = m
	reconstruir()

func reconstruir() -> void:
	grupos.clear()
	for q in paineis: # desfaz o laço painel <-> parede, senão a memória não é liberada
		q.g = null
	paineis.clear()
	var x: float = mapa.meiaX
	var z: float = mapa.meiaZ
	var p: Array = mapa.predio
	for i in mapa.paredes.size():
		_parede(mapa.paredes[i], i)
	for m in mapa.moveis:
		grupos.append(Bloco.new(m[1]-m[3]/2, m[1]+m[3]/2, 0, m[5], m[2]-m[4]/2, m[2]+m[4]/2, m[0]))
	grupos.append(Bloco.new(p[0]-0.4, p[2]+0.4, ALTURA, ALTURA+0.25, p[1]-0.4, p[3]+0.4, "teto"))
	for l in [[-x-2, -x, -z-2, z+2], [x, x+2, -z-2, z+2], [-x, x, -z-2, -z], [-x, x, z, z+2]]:
		grupos.append(Bloco.new(l[0], l[1], -1, 40, l[2], l[3], "limite"))
	_bw = ceili(x*2/BALDE)
	_bd = ceili(z*2/BALDE)
	_baldes.clear()
	for j in _bd:
		for i in _bw:
			var l: Array[Bloco] = []
			for g in grupos:
				if g.cruza(i*BALDE-x-0.6, -9, j*BALDE-z-0.6, (i+1)*BALDE-x+0.6, 99, (j+1)*BALDE-z+0.6):
					l.append(g)
			_baldes.append(l)
	tabuas = paineis.filter(func(q): return q.tipo == "tabua")
	W = roundi(x*2/CEL)
	D = roundi(z*2/CEL)
	bloqueio.resize(W*D)
	_grade.region = Rect2i(0, 0, W, D)
	_grade.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grade.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_grade.update()
	_recalcular(-x, -z, x, z)
	_inteiro = bloqueio.duplicate()

func consertar() -> Array[Bloco]: ## paredes inteiras de novo; devolve só os painéis que tinham caído
	var l: Array[Bloco] = []
	for p in paineis:
		if not p.vivo:
			l.append(p)
		p.vivo = true
		p.vida = VIDA[p.tipo]
	for i in bloqueio.size():
		if bloqueio[i] != _inteiro[i]:
			_marcar(i, _inteiro[i])
	return l

## só os painéis da parede g entre dois pontos do comprimento e da altura (com folga de um), na ordem de sempre
func _perto(g: Bloco, a: float, b: float, y0: float, y1: float) -> Array[Bloco]:
	var ini := g.x0 if g.em_x else g.z0
	var passo := ((g.x1 if g.em_x else g.z1)-ini)/g.nc
	var alt := (g.y1-g.y0)/g.nl
	var k0 := clampi(floori((minf(a, b)-ini)/passo)-1, 0, g.nc-1)
	var k1 := clampi(floori((maxf(a, b)-ini)/passo)+1, 0, g.nc-1)
	var l0 := clampi(floori((minf(y0, y1)-g.y0)/alt)-1, 0, g.nl-1)
	var l1 := clampi(floori((maxf(y0, y1)-g.y0)/alt)+1, 0, g.nl-1)
	var r: Array[Bloco] = []
	for l in range(l0, l1+1):
		for k in range(k0, k1+1):
			var p := g.paineis[l*g.nc+k]
			if p.vivo:
				r.append(p)
	return r

func soltar() -> void: ## chame antes de jogar fora o mundo
	for q in paineis:
		q.g = null

func _parede(d: Array, indice: int) -> void:
	var mat: String = d[0]
	var em_x: bool = d[2] == d[4]
	var fixo: float = d[2] if em_x else d[1]
	var cur: float = d[1] if em_x else d[2]
	var fim: float = d[3] if em_x else d[4]
	var esp := 0.16 if mat == "gesso" else 0.26
	var abert: Array = d[5].duplicate()
	abert.sort_custom(func(a, b): return a[0] < b[0])
	for a in abert:
		if ABERTURAS[a[1]][3] and ABERTURAS[a[1]][1] == 0:
			var s := signf(fixo)*1.4
			entradas.append(Ponto.new(a[0], fixo+s) if em_x else Ponto.new(fixo+s, a[0]))
		var f: Array = ABERTURAS[a[1]]
		var e: float = a[0]-f[0]/2
		var h: float = a[0]+f[0]/2
		_por(cur, e, 0, ALTURA, mat, esp, em_x, fixo, indice)
		_por(e, h, 0, f[1], mat, esp, em_x, fixo, indice)
		_por(e, h, f[2], ALTURA, mat, esp, em_x, fixo, indice)
		if f[3]:
			_por(e, h, f[1], f[2], "tabua", 0.09, em_x, fixo, indice)
		cur = h
	_por(cur, fim, 0, ALTURA, mat, esp, em_x, fixo, indice)

func _por(a: float, b: float, y0: float, y1: float, tipo: String, e: float, em_x: bool, fixo: float, indice: int) -> void:
	if b-a < 0.02 or y1-y0 < 0.02:
		return
	var g := Bloco.new(a, b, y0, y1, fixo-e/2, fixo+e/2, tipo) if em_x else Bloco.new(fixo-e/2, fixo+e/2, y0, y1, a, b, tipo)
	g.indice = indice
	grupos.append(g)
	if not VIDA.has(tipo):
		return
	var comp := b-a
	var nc := maxi(1, floori(comp/0.7+0.5)) if tipo == "tabua" else maxi(1, floori(comp/0.5+0.5))
	g.nc = nc
	g.em_x = em_x
	g.nl = maxi(1, floori((y1-y0)/(0.3 if tipo == "tabua" else 0.5)+0.5))
	for l in g.nl:
		for k in nc:
			var u := a+comp*k/nc
			var v := u+comp/nc
			var h0 := y0+(y1-y0)*l/g.nl
			var h1 := y0+(y1-y0)*(l+1)/g.nl
			var p := Bloco.new(u, v, h0, h1, g.z0, g.z1, tipo) if em_x else Bloco.new(g.x0, g.x1, h0, h1, u, v, tipo)
			p.id = paineis.size()
			p.g = g
			p.l = l
			p.k = k
			p.vida = VIDA[tipo]
			g.paineis.append(p)
			paineis.append(p)

func _em_volta(x: float, z: float) -> Array[Bloco]: # vale para raios de até 0,6
	var i := floori((x+mapa.meiaX)/BALDE)
	var j := floori((z+mapa.meiaZ)/BALDE)
	return grupos if i < 0 or j < 0 or i >= _bw or j >= _bd else _baldes[j*_bw+i]

## altura do obstáculo mais alto na coluna; -1 se está livre
func topo(x: float, y: float, z: float, r: float, alt: float) -> float:
	var h := -1.0
	var a := x-r
	var b := y+0.01
	var c := z-r
	var d := x+r
	var e := y+alt
	var f := z+r
	for g in _em_volta(x, z):
		if d > g.x0 and a < g.x1 and f > g.z0 and c < g.z1 and e > g.y0 and b < g.y1:
			if g.nl == 0:
				h = maxf(h, g.y1)
			else:
				for p in _perto(g, a if g.em_x else c, d if g.em_x else f, b, e):
					if p.y1 > h and p.cruza(a, b, c, d, e, f):
						h = p.y1
	return h

func livre(x: float, y: float, z: float, r: float, alt: float) -> bool:
	return topo(x, y, z, r, alt) < 0

func _piso(x: float, y: float, z: float, r: float) -> float:
	var piso := 0.0
	for g in _em_volta(x, z):
		if g.cruza(x-r, -1, z-r, x+r, y+0.01, z+r):
			if g.nl == 0:
				if g.y1 <= y+0.011 and g.y1 > piso:
					piso = g.y1
			else:
				for p in _perto(g, x-r if g.em_x else z-r, x+r if g.em_x else z+r, g.y0, y+0.01):
					if p.y1 <= y+0.011 and p.y1 > piso and p.cruza(x-r, -1, z-r, x+r, y+0.01, z+r):
						piso = p.y1
	return piso

func mover(a: Jogador, dt: float, r: float, alt: float) -> void:
	if a.vx != 0:
		var antes := a.x
		a.x += a.vx*dt
		if _bate(a, r, alt):
			a.x = antes
			a.vx = 0
	if a.vz != 0:
		var antes := a.z
		a.z += a.vz*dt
		if _bate(a, r, alt):
			a.z = antes
			a.vz = 0
	var piso := _piso(a.x, a.y, a.z, r)
	var dy := a.vy*dt
	if dy > 0:
		if livre(a.x, a.y+dy, a.z, r, alt):
			a.y += dy
		else:
			a.vy = 0
		a.chao = false
		return
	a.y += dy
	if a.y <= piso or (a.chao and a.y-piso < 0.4):
		if a.chao and a.y > piso:
			a.degrau += piso-a.y
		a.queda = 0.0 if a.chao else -a.vy
		a.y = piso
		a.vy = 0
		a.chao = true
	else:
		a.chao = false

func _bate(a: Jogador, r: float, alt: float) -> bool: # degrau baixo não barra: sobe
	var h := topo(a.x, a.y, a.z, r, alt)
	if h < 0:
		return false
	if h-a.y <= 0.58 and a.vy < 3 and livre(a.x, h, a.z, r, alt):
		a.degrau += h-a.y
		a.y = h
		a.chao = true
		a.vy = 0
		return false
	return true

## distância até a caixa, ou -1. Guarda a normal em _eixo e _sinal
func raio_caixa(ox: float, oy: float, oz: float, dx: float, dy: float, dz: float, b: Bloco) -> float:
	var a := -INF
	var f := INF
	var e := 0
	var s := 1.0
	if absf(dx) < 1e-9:
		if ox < b.x0 or ox > b.x1:
			return -1
	else:
		var p := (b.x0-ox)/dx
		var q := (b.x1-ox)/dx
		if p > q:
			a = q
			f = p
		else:
			a = p
			f = q
			s = -1
	if absf(dy) < 1e-9:
		if oy < b.y0 or oy > b.y1:
			return -1
	else:
		var p := (b.y0-oy)/dy
		var q := (b.y1-oy)/dy
		var n := -1.0
		if p > q:
			var w := p
			p = q
			q = w
			n = 1
		if p > a:
			a = p
			e = 1
			s = n
		if q < f:
			f = q
		if a > f:
			return -1
	if absf(dz) < 1e-9:
		if oz < b.z0 or oz > b.z1:
			return -1
	else:
		var p := (b.z0-oz)/dz
		var q := (b.z1-oz)/dz
		var n := -1.0
		if p > q:
			var w := p
			p = q
			q = w
			n = 1
		if p > a:
			a = p
			e = 2
			s = n
		if q < f:
			f = q
		if a > f:
			return -1
	if f < 0:
		return -1
	_eixo = e
	_sinal = s
	_fim = f
	return maxf(0, a)

func _normal(r: Batida) -> void:
	r.nx = _sinal if _eixo == 0 else 0.0
	r.ny = _sinal if _eixo == 1 else 0.0
	r.nz = _sinal if _eixo == 2 else 0.0

## primeira coisa sólida; com "moles", os painéis atravessados vão para essa lista em vez de parar o raio
func raio(ox: float, oy: float, oz: float, dx: float, dy: float, dz: float, maximo: float, moles = null) -> Batida:
	var r := Batida.new()
	r.t = maximo
	if dy < 0 and -oy/dy < r.t:
		r.t = -oy/dy
		r.ny = 1
		r.tipo = "chao"
	var ex := ox+dx*r.t # caixa em volta do raio: descarta quase tudo sem fazer a conta cara
	var ez := oz+dz*r.t
	var x0 := minf(ox, ex)-0.01
	var x1 := maxf(ox, ex)+0.01
	var z0 := minf(oz, ez)-0.01
	var z1 := maxf(oz, ez)+0.01
	var ax := absf(dx)
	var az := absf(dz)
	for g in grupos:
		if g.x1 < x0 or g.x0 > x1 or g.z1 < z0 or g.z0 > z1 or absf((g.mx-ox)*dz-(g.mz-oz)*dx) > g.hx*az+g.hz*ax+1e-6:
			continue
		var t := raio_caixa(ox, oy, oz, dx, dy, dz, g)
		if t < 0 or t >= r.t:
			continue
		if g.nl == 0:
			r.t = t
			_normal(r)
			r.tipo = g.tipo
			r.painel = null
			continue
		var s := minf(_fim, r.t)
		var o := ox if g.em_x else oz
		var d := dx if g.em_x else dz
		for p in _perto(g, o+d*t, o+d*s, oy+dy*t, oy+dy*s):
			var q := raio_caixa(ox, oy, oz, dx, dy, dz, p)
			if q < 0 or q >= r.t:
				continue
			var b := r
			if moles != null:
				b = Batida.new()
				moles.append(b)
			b.t = q
			b.tipo = p.tipo
			b.painel = p
			_normal(b)
	if moles != null:
		for i in range(moles.size()-1, -1, -1):
			if moles[i].t >= r.t:
				moles.remove_at(i)
		moles.sort_custom(func(a, b): return a.t < b.t)
	return r

func ve(ax: float, ay: float, az: float, bx: float, by: float, bz: float) -> bool:
	var dx := bx-ax
	var dy := by-ay
	var dz := bz-az
	var d := maxf(1e-6, sqrt(dx*dx+dy*dy+dz*dz))
	return raio(ax, ay, az, dx/d, dy/d, dz/d, d).t >= d-0.03

## 1 = vê direto; "tabua" = só pelas frestas; 0 = não vê. Com "gesso", aceita até 2 paredes finas (para atirar através)
func visao(a: PackedFloat64Array, b: PackedFloat64Array, tabua: float, gesso := 0.0) -> float:
	var dx := b[0]-a[0]
	var dy := b[1]-a[1]
	var dz := b[2]-a[2]
	var d := maxf(1e-6, sqrt(dx*dx+dy*dy+dz*dz))
	dx /= d
	dy /= d
	dz /= d
	var ox := a[0]
	var oy := a[1]
	var oz := a[2]
	var x0 := minf(ox, b[0])-0.01
	var x1 := maxf(ox, b[0])+0.01
	var z0 := minf(oz, b[2])-0.01
	var z1 := maxf(oz, b[2])+0.01
	var ax := absf(dx)
	var az := absf(dz)
	var perto := d-0.03
	var fim := d
	var ts := PackedFloat64Array() # painéis atravessados
	var gs := PackedByteArray()
	if dy < 0 and -oy/dy < perto:
		return 0
	for g in grupos:
		if g.x1 < x0 or g.x0 > x1 or g.z1 < z0 or g.z0 > z1 or absf((g.mx-ox)*dz-(g.mz-oz)*dx) > g.hx*az+g.hz*ax+1e-6:
			continue
		var t := raio_caixa(ox, oy, oz, dx, dy, dz, g)
		if t < 0 or t >= fim:
			continue
		if g.nl == 0:
			if t < perto:
				return 0
			fim = t
			continue
		var s := minf(_fim, fim)
		var o := ox if g.em_x else oz
		var r := dx if g.em_x else dz
		var mole := g.tipo == "gesso"
		for p in _perto(g, o+r*t, o+r*s, oy+dy*t, oy+dy*s):
			var q := raio_caixa(ox, oy, oz, dx, dy, dz, p)
			if q < 0 or q >= fim:
				continue
			if mole and gesso == 0 and q < perto: # parede fina inteira no meio: não precisa procurar mais
				return 0
			ts.append(q)
			gs.append(int(mole))
	var n := 0
	var ng := 0
	for i in ts.size():
		if ts[i] < fim:
			n += 1
			ng += gs[i]
	if ng:
		return gesso if n < 3 else 0.0
	return 1.0 if n == 0 else tabua if n < 3 else 0.0

## devolvem os painéis que caíram
func danificar(p: Bloco, dano: float) -> Array[Bloco]:
	if p.vivo:
		p.vida -= dano
		if p.vida <= 0:
			return quebrar([p])
	return []

func estourar(x: float, y: float, z: float, r: float, dano := 999.0, so := "") -> Array[Bloco]:
	var l: Array[Bloco] = []
	for p in paineis:
		if not p.vivo or (so != "" and p.tipo != so):
			continue
		var dx := (p.x0+p.x1)/2-x
		var dy := (p.y0+p.y1)/2-y
		var dz := (p.z0+p.z1)/2-z
		if sqrt(dx*dx+dy*dy+dz*dz) < r:
			p.vida -= dano
			if p.vida <= 0:
				l.append(p)
	return quebrar(l)

func quebrar(lista: Array[Bloco]) -> Array[Bloco]:
	var caidos: Array[Bloco] = lista.duplicate()
	var mexidos := {}
	for p in lista:
		p.vivo = false
		mexidos[p.g] = true
	for g: Bloco in mexidos: # pedaços soltos no ar também caem
		var nc: int = g.paineis.size()/g.nl
		var pn := g.paineis
		var ok := PackedByteArray()
		ok.resize(pn.size())
		var fila := PackedInt32Array()
		for i in pn.size():
			if pn[i].vivo and (i < nc or i >= pn.size()-nc):
				ok[i] = 1
				fila.append(i)
		while fila:
			var i := fila[-1]
			fila.resize(fila.size()-1)
			var k := i%nc
			if i >= nc and not ok[i-nc] and pn[i-nc].vivo:
				ok[i-nc] = 1
				fila.append(i-nc)
			if i+nc < pn.size() and not ok[i+nc] and pn[i+nc].vivo:
				ok[i+nc] = 1
				fila.append(i+nc)
			if k > 0 and not ok[i-1] and pn[i-1].vivo:
				ok[i-1] = 1
				fila.append(i-1)
			if k < nc-1 and not ok[i+1] and pn[i+1].vivo:
				ok[i+1] = 1
				fila.append(i+1)
		for i in pn.size():
			if pn[i].vivo and not ok[i]:
				pn[i].vivo = false
				caidos.append(pn[i])
	for p in caidos:
		var r: Rect2 = Rect2(p.x0-1, p.z0-1, p.x1-p.x0+2, p.z1-p.z0+2)
		_sujo[p.g] = _sujo[p.g].merge(r) if _sujo.has(p.g) else r
	return caidos

# ---------- caminhos ----------
func acertar_caminhos() -> void: ## chame depois de quebrar: refaz só o pedaço do mapa em volta dos buracos, uma vez por tiro
	for g in _sujo:
		var r: Rect2 = _sujo[g]
		_recalcular(r.position.x, r.position.y, r.end.x, r.end.y)
	_sujo.clear()

func _marcar(i: int, v: int) -> void:
	bloqueio[i] = v
	var c := Vector2i(i%W, i/W)
	_grade.set_point_solid(c, v == 1)
	_grade.set_point_weight_scale(c, 1+_custo if v == 2 else 1.0)

func _recalcular(x0: float, z0: float, x1: float, z1: float) -> void:
	const R := 0.33
	var X: float = mapa.meiaX
	var Z: float = mapa.meiaZ
	var i0 := maxi(0, floori((x0+X)/CEL))
	var i1 := mini(W, ceili((x1+X)/CEL))
	var j0 := maxi(0, floori((z0+Z)/CEL))
	var j1 := mini(D, ceili((z1+Z)/CEL))
	var larg := i1-i0
	var blocos: Array[Bloco] = []
	for g in grupos:
		if not g.cruza(i0*CEL-X-R, 0.01, j0*CEL-Z-R, i1*CEL-X+R, 2.4, j1*CEL-Z+R):
			continue
		if g.nl == 0:
			blocos.append(g)
		else:
			for p in g.paineis:
				if p.vivo and p.y0 < 2.4:
					blocos.append(p)
	var degrau := PackedFloat64Array()
	degrau.resize(larg*(j1-j0))
	var v := PackedByteArray()
	v.resize(degrau.size())
	for vez in 2: # primeiro os restos baixos em que dá para subir; quem sobe precisa de mais altura livre
		for b in blocos:
			if (vez == 0 and (b.y1 > 0.58 or b.y1 <= 0.01)) or (vez == 1 and b.y1 <= 0.57):
				continue
			var valor := 2 if b.tipo == "tabua" and b.g.y0 == 0 else 3
			for j in range(maxi(j0, floori((b.z0-R+Z)/CEL-0.5)+1), mini(j1, ceili((b.z1+R+Z)/CEL-0.5))):
				for i in range(maxi(i0, floori((b.x0-R+X)/CEL-0.5)+1), mini(i1, ceili((b.x1+R+X)/CEL-0.5))):
					var c := (j-j0)*larg+i-i0
					if vez == 0:
						degrau[c] = maxf(degrau[c], b.y1)
					elif b.y0 < 1.76+degrau[c] and valor > v[c]:
						v[c] = valor
	for j in range(j0, j1):
		for i in range(i0, i1):
			var q := v[(j-j0)*larg+i-i0]
			q = 1 if q == 3 else q
			if bloqueio[j*W+i] != q:
				_marcar(j*W+i, q)

func celula(x: float, z: float) -> int: ## célula aberta mais perto
	var X: float = mapa.meiaX
	var Z: float = mapa.meiaZ
	var ci := clampi(floori((x+X)/CEL), 0, W-1)
	var cj := clampi(floori((z+Z)/CEL), 0, D-1)
	var melhor := cj*W+ci
	return melhor if bloqueio[melhor] != 1 else _aberta(x, z, ci, cj)

func _aberta(x: float, z: float, ci: int, cj: int) -> int:
	var X: float = mapa.meiaX
	var Z: float = mapa.meiaZ
	var melhor := cj*W+ci
	var nota := INF
	for j in range(maxi(0, cj-3), mini(D-1, cj+3)+1):
		for i in range(maxi(0, ci-3), mini(W-1, ci+3)+1):
			if bloqueio[j*W+i] == 1:
				continue
			var dx := (i+0.5)*CEL-X-x
			var dz := (j+0.5)*CEL-Z-z
			var s := sqrt(dx*dx+dz*dz)
			if s < nota:
				nota = s
				melhor = j*W+i
	return melhor

func _centro(i: int, j: int) -> Ponto:
	return Ponto.new((i+0.5)*CEL-mapa.meiaX, (j+0.5)*CEL-mapa.meiaZ)

func reta_livre(ax: float, az: float, bx: float, bz: float) -> bool:
	var n := ceili(sqrt((bx-ax)*(bx-ax)+(bz-az)*(bz-az))/0.2)
	var X: float = mapa.meiaX
	var Z: float = mapa.meiaZ
	for q in range(1, n+1):
		if bloqueio[floori((az+(bz-az)*q/n+Z)/CEL)*W+floori((ax+(bx-ax)*q/n+X)/CEL)]:
			return false
	return true

func caminho(ax: float, az: float, bx: float, bz: float, custo := 3.0) -> Array[Ponto]:
	if custo != _custo:
		_custo = custo
		for i in bloqueio.size():
			if bloqueio[i] == 2:
				_marcar(i, 2)
	var a := celula(ax, az)
	var b := celula(bx, bz)
	var r: Array[Ponto] = []
	for c in _grade.get_id_path(Vector2i(a%W, a/W), Vector2i(b%W, b/W), true):
		r.append(_centro(c.x, c.y))
	return r
