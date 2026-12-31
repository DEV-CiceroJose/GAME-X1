class_name Visual
extends Node3D
## A cena: monta o mapa, os efeitos, os soldados, a arma em primeira pessoa e a câmera.

const DET := 300
const FUROS := 220
const LASCAS := 1000
const FUMOS := 40
const RASTROS := 36
const ZERO := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0, -50, 0))
const COR_TIME := ["#e0a01c", "#c23122"]
const LENTE_MAO := 55.0

class Lote: ## muitas cópias da mesma malha num desenho só, reaproveitadas em roda
	var no := MultiMeshInstance3D.new()
	var m := MultiMesh.new()
	var dado: Array = []
	var i := 0
	func _init(malha: Mesh, mat: Material, n: int, sombra := false, extra := false) -> void:
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.use_custom_data = extra
		m.mesh = malha
		m.instance_count = n
		no.multimesh = m
		no.material_override = mat
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sombra else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		no.custom_aabb = AABB(Vector3(-40, -60, -40), Vector3(80, 80, 80))
		dado.resize(n)
		for k in n:
			m.set_instance_transform(k, ZERO)
			m.set_instance_color(k, Color.WHITE)
	func limpar() -> void:
		for k in dado.size():
			if dado[k] != null:
				apagar(k)
	func proximo() -> int:
		i = (i+1)%dado.size()
		return i
	func apagar(k: int) -> void:
		dado[k] = null
		m.set_instance_transform(k, ZERO)

var p: Partida
var fov := 80.0
var leve := false
var cam := Camera3D.new()
var _amb := WorldEnvironment.new()
var _sol := DirectionalLight3D.new()
var _luz := OmniLight3D.new()
var _mapa: Node3D
var _teto: Node3D
var _paineis := {}
var _onde := {} # id do painel -> [Lote, posição]
var _det: Lote
var _furos: Lote
var _lascas: Lote
var _fumo: Lote
var _fogo: Lote
var _rastros: Lote
var _bonecos: Array[Boneco] = []
var _objetos := {}
var _reserva := { "granada":[], "carga":[] } # prontas de antemão, para não travar na hora de usar
var _quebras := [] # enfeites de paredes caídas, feitos aos poucos
var _mao := Node3D.new()
var _clarao := MeshInstance3D.new()
var _luneta: Node3D
var _armas := {}
var _mao_id := ""
var _mao_de: Jogador
var erro := Vector3.ZERO ## online: diferença que falta sumir depois de uma correção do servidor
var _clarao_t := 0.0
var _bob := 0.0
var _sway := Vector2.ZERO
var mouse := Vector2.ZERO
var _chute := 0.0
var _troca := 0.0
var _corre := 0.0
var _dentro := 0.0
var _tremor := 0.0
var _fov := 80.0
var _t := 0.0

func _ready() -> void:
	cam.near = 0.04
	cam.far = 160
	cam.current = true
	add_child(cam)
	add_child(_amb)
	add_child(_sol)
	_luz.omni_range = 9
	_luz.light_color = Color("#ffc56b")
	_luz.light_energy = 0
	add_child(_luz)
	cam.add_child(_mao)
	var q := QuadMesh.new()
	q.size = Vector2(0.26, 0.26)
	_clarao.mesh = q
	_clarao.material_override = Materiais.pintura("clarao", ["MAO"])
	_clarao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_clarao.extra_cull_margin = 3
	_clarao.visible = false

func graficos(v: bool) -> void: ## leve: celular simples. Troca até no meio do treino
	leve = v
	Materiais.modo_leve(v)
	RenderingServer.directional_shadow_atlas_set_size(1024 if v else 2048, true)
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_DISABLED if v else Viewport.MSAA_2X
	vp.scaling_3d_scale = 0.75 if v else 1.0
	_sol.shadow_blur = 0.6 if v else 1.2
	if p:
		montar(p)

func montar(partida: Partida) -> void:
	p = partida
	if _mapa:
		_mapa.queue_free()
	_mapa = Node3D.new()
	add_child(_mapa)
	_onde.clear()
	_bonecos.clear()
	_objetos.clear()
	var m: Dictionary = p.mundo.mapa
	var dia: bool = m.tema.chao == "grama"
	var pr: Array = m.predio
	RenderingServer.global_shader_parameter_set("casa", Vector4(pr[0], pr[1], pr[2], pr[3]))
	_clima(dia)
	# chão
	var pl := PlaneMesh.new()
	pl.size = Vector2(200, 200)
	pl.subdivide_width = 40
	pl.subdivide_depth = 40
	var arr := pl.get_mesh_arrays()
	var cores := PackedColorArray()
	for i in arr[Mesh.ARRAY_VERTEX].size():
		var v := randf_range(0.8, 1.12)
		cores.append(Color(v*randf_range(0.97, 1.06), v, v*randf_range(0.9, 1)))
	arr[Mesh.ARRAY_COLOR] = cores
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat_chao: ShaderMaterial = Materiais.simples(m.tema.chao, 0.95, 0, ["MUNDO"]).duplicate()
	mat_chao.set_shader_parameter("escala", 1.0/3)
	_malha(am, mat_chao, Vector3.ZERO)
	var b := BoxMesh.new()
	b.size = Vector3(pr[2]-pr[0], 0.04, pr[3]-pr[1])
	var piso := Lote.new(b, Materiais.simples("assoalho" if dia else "concreto", 0.75, 0, ["MUNDO"]), 1)
	piso.m.set_instance_transform(0, Transform3D(Basis(), Vector3((pr[0]+pr[2])/2, 0, (pr[1]+pr[3])/2)))
	piso.m.set_instance_color(0, Materiais.linear("#a87b50" if dia else "#a5a29a"))
	_mapa.add_child(piso.no)
	# paredes firmes, móveis, telhado e vizinhança
	var partes := Materiais.modelo("mapa_"+p.mapa_id)
	for n in partes:
		_mapa.add_child(partes[n])
	_teto = partes.teto
	partes.entorno.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plantas(m, dia)
	# painéis que quebram
	for tipo in ["gesso", "tabua"]:
		var l := p.mundo.paineis.filter(func(q): return q.tipo == tipo)
		var lote := Lote.new(BoxMesh.new(), Materiais.simples("reboco" if tipo == "gesso" else "tabua", 0.75, 0, ["MUNDO"]), l.size(), true)
		_mapa.add_child(lote.no)
		for i in l.size():
			_onde[l[i].id] = [lote, i]
	# efeitos
	var es := SphereMesh.new()
	es.radius = 0.62
	es.height = 1.24
	es.radial_segments = 6
	es.rings = 2
	_det = _lote(es, Materiais.simples("", 0.85), DET, not leve)
	var qf := QuadMesh.new()
	qf.size = Vector2(0.13, 0.13)
	_furos = _lote(qf, Materiais.pintura("furo", []), FUROS)
	var cone := CylinderMesh.new()
	cone.top_radius = 0
	cone.bottom_radius = 0.7071
	cone.height = 1
	cone.radial_segments = 4
	cone.rings = 0
	_lascas = _lote(cone, Materiais.simples("", 0.95), LASCAS)
	_fumo = _lote(QuadMesh.new(), Materiais.pintura("fumaca", ["PLACA"]), FUMOS, false, true)
	_fogo = _lote(QuadMesh.new(), Materiais.pintura("fumaca", ["PLACA", "FOGO"]), 16, false, true)
	var risco := BoxMesh.new()
	risco.size = Vector3(0.009, 0.009, 1)
	_rastros = _lote(risco, Materiais.pintura("", []), RASTROS)
	_por_paineis(p.mundo.paineis)
	_quebras.clear()
	_reserva = { "granada":[], "carga":[] }
	for i in 2:
		_guardar_objeto(_fazer_objeto(false), "granada")
		_guardar_objeto(_fazer_objeto(true), "carga")
	for j in p.jogadores:
		var boneco := Boneco.new(j, j.time == p.eu.time and j != p.eu)
		_mapa.add_child(boneco)
		_bonecos.append(boneco)
	_montar_armas()

func _lote(malha: Mesh, mat: Material, n: int, sombra := false, extra := false) -> Lote:
	var l := Lote.new(malha, mat, n, sombra, extra)
	_mapa.add_child(l.no)
	return l

func _malha(malha: Mesh, mat: Material, pos: Vector3, pai: Node3D = _mapa) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = malha
	i.material_override = mat
	i.position = pos
	pai.add_child(i)
	return i

func _clima(dia: bool) -> void:
	var ceu := PanoramaSkyMaterial.new()
	ceu.panorama = load("res://texturas/ceu_%s.png" % p.mapa_id)
	var sky := Sky.new()
	sky.sky_material = ceu
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_sky_contribution = 0.75
	e.ambient_light_color = Color("#cfd3c6") if dia else Color("#d3c4b0")
	e.ambient_light_energy = 0.95
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_white = 4
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_depth_begin = 34
	e.fog_depth_end = 98
	e.fog_light_color = Color("#bdd6e8") if dia else Color("#edc79e")
	e.fog_density = 1
	e.fog_sky_affect = 0
	_amb.environment = e
	var dir := Vector3(13, 24, 17) if dia else Vector3(17, 17, 15)
	_sol.look_at_from_position(dir, Vector3.ZERO)
	_sol.light_color = Color("#fff0d8") if dia else Color("#ffd9a8")
	_sol.light_energy = 0.95
	_sol.shadow_enabled = true
	_sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sol.directional_shadow_max_distance = 30 if leve else 44
	_sol.shadow_bias = 0.04
	_sol.shadow_normal_bias = 1.2

func _plantas(m: Dictionary, dia: bool) -> void:
	var troncos: Array = m.moveis.filter(func(q): return q[0] == "tronco")
	if troncos:
		var por1 := 30 if leve else 60
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/folha.gdshader")
		mat.set_shader_parameter("desenho", load("res://texturas/folhas.png"))
		var l := _lote(QuadMesh.new(), mat, troncos.size()*4*por1, true)
		var i := 0
		for t in troncos:
			for c in [[0, 4.3, 0, 1.5], [1, 4.9, 0.4, 1.1], [-1.05, 4.5, -0.6, 1.05], [0.2, 5.6, -0.4, 1]]:
				for k in por1:
					var d: Vector3 = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()*c[3]*pow(randf_range(0.25, 1), 1.0/3)
					var b := Basis.from_euler(Vector3(randf_range(-0.9, 0.9), randf()*TAU, randf()*TAU)).scaled(Vector3.ONE*randf_range(0.7, 1.15)*(1.3 if leve else 1.0))
					l.m.set_instance_transform(i, Transform3D(b, Vector3(t[1]+c[0]+d.x, c[1]+d.y*0.72, t[2]+c[2]+d.z)))
					var v: float = 0.55+d.y/c[3]*0.18+randf_range(-0.06, 0.06)
					l.m.set_instance_color(i, Color(v*0.92, v*1.1, v*0.85))
					i += 1
	if not dia:
		return
	var st := SurfaceTool.new() # tufos baixos: não escondem ninguém deitado
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in 6:
		var a := i*1.05
		var o := Vector3(cos(a), 0, sin(a))*0.03*(i%3)
		var d := Vector3(cos(a+1), 0, sin(a+1))*0.007
		st.add_vertex(o-d)
		st.add_vertex(o+d)
		st.add_vertex(o+Vector3(cos(a)*0.035, (0.6+((i*37)%10)/25.0)*0.12, sin(a)*0.035))
	var g := _lote(st.commit(), Materiais.de("|1|0||dupla|"), 1000 if leve else 3500)
	var pr: Array = m.predio
	for i in g.dado.size():
		var x := 0.0
		var z := 0.0
		while x > pr[0]-0.25 and x < pr[2]+0.25 and z > pr[1]-0.25 and z < pr[3]+0.25:
			x = randf_range(-m.meiaX, m.meiaX)
			z = randf_range(-m.meiaZ, m.meiaZ)
		g.m.set_instance_transform(i, Transform3D(Basis(Vector3.UP, randf()*TAU).scaled(Vector3.ONE*randf_range(0.6, 1.25)), Vector3(x, 0, z)))
		var v := randf_range(0.035, 0.08)
		g.m.set_instance_color(i, Color(v*randf_range(0.8, 1.1), v*1.25, v*0.42))

# ---------- paredes ----------
func _cor_painel(q: Mundo.Bloco) -> Color:
	if q.tipo == "tabua":
		return Materiais.linear("#9a6d42")*(0.8+((q.id*37)%10)/28.0)
	var gesso: Array = p.mundo.mapa.tema.gesso
	return Materiais.linear("#8a9c90" if q.l < 2 and q.g.y0 == 0 else gesso[q.g.indice%gesso.size()])

func _por_paineis(l: Array[Mundo.Bloco]) -> void:
	for q in l:
		var o: Array = _onde[q.id]
		var tam := Vector3(q.x1-q.x0, q.y1-q.y0-(0.03 if q.tipo == "tabua" else 0.0), q.z1-q.z0)
		o[0].m.set_instance_transform(o[1], Transform3D(Basis.from_scale(tam), _meio(q)) if q.vivo else ZERO)
		o[0].m.set_instance_color(o[1], _cor_painel(q))

func _meio(q: Mundo.Bloco) -> Vector3:
	return Vector3((q.x0+q.x1)/2, (q.y0+q.y1)/2, (q.z0+q.z1)/2)

func recomecar(caidos: Array[Mundo.Bloco]) -> void:
	_por_paineis(caidos)
	_quebras.clear()
	for l in [_det, _furos, _lascas, _fumo, _fogo, _rastros]:
		l.limpar()

func quebrar(caidos: Array[Mundo.Bloco], dx: float, dz: float) -> void:
	var caiu := {}
	for q in caidos:
		caiu[q.id] = true
		var o: Array = _onde[q.id]
		o[0].m.set_instance_transform(o[1], ZERO)
		_quebras.append([q, dx, dz, caidos.size()])
	for l in [_furos, _lascas]:
		for k in l.dado.size():
			if l.dado[k] != null and caiu.has(l.dado[k]):
				l.apagar(k)

func _enfeitar_quebras() -> void: # o buraco abre na hora; pedaços e bordas saem em poucos quadros, sem pesar em nenhum
	var ini := Time.get_ticks_usec()
	while _quebras and Time.get_ticks_usec()-ini < 1500:
		var b: Array = _quebras.pop_front()
		_enfeitar(b[0], b[1], b[2], b[3])

func _enfeitar(q: Mundo.Bloco, dx: float, dz: float, qtd: int) -> void:
		var gesso := Materiais.linear("#d6d0c4")
		var c := _meio(q)
		var cor := _cor_painel(q)
		var fora := Vector3(c.x-dx, 0, c.z-dz).normalized()
		var tab := q.tipo == "tabua"
		for k in 3 if qtd > 14 else 5:
			var tam := Vector3(randf_range(0.15, 0.4), 0.025, randf_range(0.03, 0.08)) if tab else Vector3(randf_range(0.02, 0.07), randf_range(0.02, 0.06), 0.03) if k%2 else Vector3(randf_range(0.08, 0.24), randf_range(0.07, 0.2), 0.05)
			_detrito(c+_acaso(0.2), fora*randf_range(0.5, 3.5)+Vector3(randf_range(-1, 1), randf_range(0, 3), randf_range(-1, 1)), tam, gesso if k%2 and not tab else cor, randf_range(2.5, 5))
		if qtd < 6 or randf() < 0.25:
			_fumaca(c, 0.5 if tab else 0.9, "#a58d70" if tab else "#d9d3c6", 0.9, 0.4, 0.5)
		for d in [[-1, 0], [0, -1], [0, 1], [1, 0]]:
			var l: int = q.l+d[0]
			var k: int = q.k+d[1]
			if l >= 0 and l < q.g.nl and k >= 0 and k < q.g.nc and q.g.paineis[l*q.g.nc+k].vivo:
				_lascar(q.g.paineis[l*q.g.nc+k], q)

func _lascar(q: Mundo.Bloco, foi: Mundo.Bloco) -> void: # borda quebrada do buraco: só enfeite, não segura bala nem corpo
	var vert := q.k == foi.k
	var tab := q.tipo == "tabua"
	if tab and vert:
		return
	var em_x := q.g.x1-q.g.x0 > q.g.z1-q.g.z0
	var a := _meio(q)
	var d := (_meio(foi)-a).normalized()
	var larg := q.x1-q.x0 if em_x else q.z1-q.z0
	var eixo := Vector3.UP if not vert else Vector3.RIGHT if em_x else Vector3.BACK
	var comp := larg if vert else q.y1-q.y0
	var meio := ((q.y1-q.y0) if vert else larg)/2
	var esp := (q.z1-q.z0 if em_x else q.x1-q.x0)*0.92
	var fora := eixo.cross(d)
	var giro := Basis(Vector3.UP, PI/4)
	for i in 3 if tab else 5:
		var n := 3 if tab else 5
		var w := comp/n*randf_range(0.7, 2.2)
		var h := randf_range(0.03, 0.16) if tab else 0.012+0.11*pow(randf(), 2)
		var s := ((i+0.5)/n-0.5)*(comp-w*0.4)
		var k := _lascas.proximo()
		_lascas.m.set_instance_transform(k, Transform3D(Basis(eixo*w, d*h, fora*esp)*giro, a+d*(meio+h/2-0.003)+eixo*s))
		_lascas.m.set_instance_color(k, _cor_painel(q) if tab else Materiais.linear("#d6d0c4"))
		_lascas.dado[k] = q.id

# ---------- efeitos ----------
func _acaso(r: float) -> Vector3:
	return Vector3(randf_range(-r, r), randf_range(-r, r), randf_range(-r, r))

func _detrito(pos: Vector3, vel: Vector3, tam: Vector3, cor: Color, t: float) -> void:
	var i := _det.proximo()
	_det.dado[i] = { "p":pos, "v":vel, "s":tam, "t":t, "r":Vector3(randf()*6, randf()*6, 0), "g":randf_range(-8, 8) }
	_det.m.set_instance_color(i, cor)

func _fumaca(pos: Vector3, tam: float, cor: String, vida: float, sobe := 0.3, forca := 0.45, fogo := false) -> void:
	var l := _fogo if fogo else _fumo
	var i := l.proximo()
	var c := Materiais.linear(cor)*(3.0 if fogo else 1.0)
	l.dado[i] = { "p":pos, "t":vida, "T":vida, "tam":tam, "sobe":sobe, "f":forca, "v":Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3)), "c":c }
	l.m.set_instance_custom_data(i, Color(randf()*TAU, 0, 0))

func _furo(pos: Vector3, n: Vector3, id := -1) -> void:
	var i := _furos.proximo()
	var b := Basis.looking_at(-n, Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT)*Basis(Vector3.BACK, randf()*TAU)
	_furos.m.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE*randf_range(0.75, 1.25)), pos+n*0.006))
	_furos.dado[i] = id

func _faisca(pos: Vector3, n: Vector3, cor: String, qtd: int) -> void:
	for i in qtd:
		_detrito(pos, n*2+Vector3(randf_range(-1, 1), randf_range(0, 2), randf_range(-1, 1)), Vector3.ONE*0.022, Materiais.linear(cor), 0.5)

func tiro(d: Dictionary) -> void:
	var j: Jogador = d.j
	var meu := j == p.foco()
	var faca: bool = d.arma == "faca"
	var pesada: bool = d.arma == "shotgun" or d.arma == "sniper"
	var o := _v(p.olhos(j))
	var f := _v(Partida.frente(j.yaw, j.pitch))
	var lado := Vector3(cos(j.yaw), 0, -sin(j.yaw))
	var ini := o+f*0.7+lado*(0.03 if meu and j.mira > 0.6 else 0.16)-Vector3(0, 0.1 if meu else 0.16, 0)
	if meu:
		_chute = minf(1.6, _chute+(1.4 if faca else 1.3 if pesada else 0.55))
		if not faca and not d.abafada:
			_clarao_t = 0.045
	if not faca:
		_luz.position = ini
		_luz.light_energy = 0.12 if d.abafada else 0.9
		if not meu or not leve:
			_fumaca(ini+f*0.3, 0.3, "#b9b6b0", 0.45, 0.5, 0.14 if meu else 0.3)
		if not pesada:
			_detrito(o+f*0.35+lado*0.2-Vector3(0, 0.16, 0), lado*2+Vector3(randf_range(-0.4, 0.4), randf_range(1.4, 2.4), randf_range(-0.4, 0.4)), Vector3(0.008, 0.008, 0.02), Materiais.linear("#a87c30"), 1.6)
	for r in d.rastros:
		var fim := Vector3(r.x, r.y, r.z)
		var L := ini.distance_to(fim)
		var poucos: bool = d.rastros.size() < 3
		if not faca and L > 1.2:
			var i := _rastros.proximo()
			var dir := (fim-ini)/L
			_rastros.m.set_instance_transform(i, Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)*Basis.from_scale(Vector3(1, 1, L)), ini.lerp(fim, 0.5)))
			_rastros.dado[i] = 0.07
		for h in r.furos:
			var pos := Vector3(h.x, h.y, h.z)
			var tab: bool = h.painel.tipo == "tabua"
			if h.painel.vivo:
				_furo(pos, h.n, h.painel.id)
			_faisca(pos, h.n, "#8f6840" if tab else "#ddd6c8", 2)
			if poucos:
				_fumaca(pos+h.n*0.1, 0.3, "#a58d70" if tab else "#e0dbd0", 0.5, 0.2, 0.4)
		if r.n != Vector3.ZERO and r.tipo != "limite" and r.tipo != "":
			_furo(fim, r.n)
			_faisca(fim, r.n, "#ffd27a" if r.tipo in ["metal", "container"] else "#8a4a34" if r.tipo == "tijolo" else "#a89f8e", 3)
			if poucos:
				_fumaca(fim+r.n*0.1, 0.32, "#b08a78" if r.tipo == "tijolo" else "#bdb5a6", 0.5, 0.25, 0.4)
		if r.alvo:
			var c: String = COR_TIME[1-j.time]
			for i in 4:
				_detrito(fim, Vector3(randf_range(-2, 2), randf_range(0, 3), randf_range(-2, 2)), Vector3.ONE*0.03, Materiais.linear(c), 0.5)
			_fumaca(fim, 0.28, c, 0.3, 0.2, 0.5)

func explosao(d: Dictionary) -> void:
	var c := Vector3(d.x, d.y, d.z)
	var n := 3 if leve else 6
	var r: float = d.raio*0.4
	for i in n:
		_fumaca(c+_acaso(0.5)+Vector3(0, 0.25, 0), r*randf_range(1.1, 1.9), "#6b6257", randf_range(1.1, 1.9), 0.9, 0.6)
		_fumaca(c+_acaso(0.35), r*randf_range(1, 1.7), "#ff9a3c" if i%2 else "#ffd890", randf_range(0.18, 0.34), 0.6, 0.95, true)
	for i in 12:
		_detrito(c, Vector3(randf_range(-6, 6), randf_range(1, 6), randf_range(-6, 6)), Vector3(0.04, 0.03, 0.04), Materiais.linear("#3a342e"), randf_range(0.8, 1.6))
	_luz.position = c+Vector3(0, 0.5, 0)
	_luz.light_energy = 8
	_tremor = maxf(_tremor, maxf(0, 1-cam.position.distance_to(c)/14))

func _v(a: PackedFloat64Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _animar_efeitos(dt: float) -> void:
	_enfeitar_quebras()
	for i in DET:
		var d = _det.dado[i]
		if d == null:
			continue
		d.t -= dt
		if d.t <= 0:
			_det.apagar(i)
			continue
		if d.p.y > 0.04 or d.v.y > 0:
			d.v.y -= 14*dt
			d.p += d.v*dt
			d.p.y = maxf(0.03, d.p.y)
			d.r += Vector3(d.g, d.g, 0)*dt
		elif d.get("parado") and d.t > 0.34: # já no chão: nada a refazer
			continue
		else:
			d.v.y = 0
			d.parado = true
		_det.m.set_instance_transform(i, Transform3D(Basis.from_euler(d.r)*Basis.from_scale(d.s*minf(1, d.t*3)), d.p))
	for l in [_fumo, _fogo]:
		for i in l.dado.size():
			var f = l.dado[i]
			if f == null:
				continue
			f.t -= dt
			if f.t <= 0:
				l.apagar(i)
				continue
			var k: float = 1-f.t/f.T
			f.p += (f.v+Vector3(0, f.sobe*(1-k*0.5), 0))*dt
			l.m.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE*f.tam*(0.45+0.85*sqrt(k))), f.p))
			l.m.set_instance_color(i, Color(f.c, f.f*minf(1, k*9)*(1-k)))
	for i in RASTROS:
		if _rastros.dado[i] == null:
			continue
		_rastros.dado[i] -= dt
		if _rastros.dado[i] <= 0:
			_rastros.apagar(i)
		else:
			_rastros.m.set_instance_color(i, Color(1, 0.8, 0.4, _rastros.dado[i]/0.07*0.8))
	_luz.light_energy *= exp(-dt*18)
	_tremor *= exp(-dt*5)

func _animar_objetos(dt: float) -> void:
	var vivos := {}
	for g in p.granadas+p.cargas:
		vivos[g] = true
		if not _objetos.has(g):
			_objetos[g] = _pegar_objeto(g)
		var n: Node3D = _objetos[g]
		n.position = Vector3(g.x, g.y, g.z)
		if g.n != Vector3.ZERO:
			n.get_node("led").visible = g.bipe > 0.06
		else:
			n.rotate_object_local(Vector3.RIGHT, dt*9)
	for g in _objetos.keys():
		if not vivos.has(g):
			_guardar_objeto(_objetos[g], "carga" if g.n != Vector3.ZERO else "granada")
			_objetos.erase(g)

func _pegar_objeto(g: Partida.Objeto) -> Node3D:
	var carga := g.n != Vector3.ZERO
	var l: Array = _reserva["carga" if carga else "granada"]
	var n: Node3D = l.pop_back() if l else _fazer_objeto(carga)
	n.visible = true
	n.basis = Basis.looking_at(-g.n) if carga else Basis()
	return n

func _guardar_objeto(n: Node3D, tipo: String) -> void:
	n.visible = false
	_reserva[tipo].append(n)

func _fazer_objeto(carga: bool) -> Node3D:
	var n := Node3D.new()
	_mapa.add_child(n)
	var peca := func(malha: Mesh, cor: String, pos := Vector3.ZERO, nome := "") -> void:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(cor)
		m.roughness = 0.6
		if nome:
			m.emission_enabled = true
			m.emission = Color("#ff2a1a")
			m.emission_energy_multiplier = 4
		var i := _malha(malha, m, pos, n)
		if nome:
			i.name = nome
	var caixa := func(x: float, y: float, z: float) -> BoxMesh:
		var b := BoxMesh.new()
		b.size = Vector3(x, y, z)
		return b
	var bola := func(r: float, h: float) -> SphereMesh:
		var s := SphereMesh.new()
		s.radius = r
		s.height = h
		s.radial_segments = 16
		s.rings = 8
		return s
	if carga:
		peca.call(caixa.call(0.3, 0.2, 0.06), "#8d8a6a")
		for s in [-0.1, 0.0, 0.1]:
			peca.call(caixa.call(0.075, 0.17, 0.03), "#5a5f45", Vector3(s, 0, 0.035))
		peca.call(caixa.call(0.1, 0.06, 0.03), "#1d2022", Vector3(0, 0, 0.06))
		peca.call(bola.call(0.013, 0.026), "#300000", Vector3(0.025, 0.008, 0.078), "led")
	else:
		peca.call(bola.call(0.05, 0.12), "#3c4a2b")
		peca.call(caixa.call(0.03, 0.04, 0.03), "#6d7072", Vector3(0, 0.07, 0))
	return n

# ---------- preparo: mostra tudo uma vez atrás de uma tela lisa, para nada travar na primeira aparição ----------
## passo 0 a 5: três pontos de vista (de quem joga, de cima e da sala), cada um com e sem clarão alcançando tudo,
## porque a placa prepara um programa diferente para cada caso
const PASSOS := 6
func aquecer(ligado: bool, passo := 0) -> void:
	if ligado:
		cam.h_offset = 0
		if passo/2 == 1:
			cam.position = Vector3(14, 16, 14)
			cam.look_at(Vector3.ZERO)
		elif passo/2 == 2:
			cam.position = Vector3(-6, 1.6, 5)
			cam.look_at(Vector3(0, 1.2, 0))
		_luz.omni_range = 200.0 if passo%2 == 0 else 0.01
		var c := cam.global_transform
		var f := func(d: float) -> Vector3: return c*Vector3(0, 0, -d)
		_teto.visible = true
		_mao.visible = true
		_luneta.visible = true
		_luneta.position = Vector3(0, 0, -0.31)
		_mao.position = Vector3(0, 0, -0.4)
		for k in _armas:
			_armas[k].visible = true
			_armas[k].mostrar_tudo()
		_clarao.visible = true
		_luz.position = f.call(2.0) if passo%2 == 0 else Vector3(0, -500, 0)
		_luz.light_energy = 1
		for i in 3:
			_detrito(f.call(2.0), Vector3.ZERO, Vector3.ONE*0.05, Color.WHITE, 0.2)
			_fumaca(f.call(2.0), 0.3, "#ffffff", 0.2)
			_fumaca(f.call(2.0), 0.3, "#ffffff", 0.2, 0.3, 0.45, true)
			_furo(f.call(2.0), c.basis.z)
		_rastros.m.set_instance_transform(0, Transform3D(Basis(), f.call(2.0)))
		_rastros.dado[0] = 0.07
		_lascas.m.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE*0.1), f.call(2.0)))
		_lascas.dado[0] = -1
		for t in _reserva:
			for n in _reserva[t]:
				n.position = f.call(2.0)
				n.visible = true
	else:
		for t in _reserva:
			for n in _reserva[t]:
				n.visible = false
		for l in [_det, _furos, _lascas, _fumo, _fogo, _rastros]:
			l.limpar()
		_clarao.visible = false
		_luz.omni_range = 9
		_luz.light_energy = 0
		_mao_id = ""
		_mao.visible = false
		_luneta.visible = false

# ---------- câmera ----------
func menu(dt: float, margem: float) -> void: ## casa sem telhado girando atrás do menu
	_t += dt
	var a := _t*0.12+0.7
	cam.fov = fov
	cam.position = Vector3(cos(a)*17, 15, sin(a)*17)
	cam.look_at(Vector3.ZERO)
	cam.h_offset = -margem*12
	_teto.visible = false
	_amb.environment.tonemap_exposure = 0.75
	_mao.visible = false
	if _luneta:
		_luneta.visible = false
	RenderingServer.global_shader_parameter_set("sombrear", 0.55)
	_animar_efeitos(dt)
	for b in _bonecos:
		b.atualizar(p, 0, 1, b.j == p.eu and p.treino)

func quadro(dt: float, alfa: float, antes: Dictionary) -> void:
	var j := p.foco()
	_teto.visible = true
	cam.h_offset = 0
	RenderingServer.global_shader_parameter_set("sombrear", 1.0)
	_animar_efeitos(dt)
	_animar_objetos(dt)
	for b in _bonecos:
		b.atualizar(p, dt, alfa, b.j == j and j.vivo)
	var pr: Array = p.mundo.mapa.predio
	var em := 1.0 if j.x > pr[0] and j.x < pr[2] and j.z > pr[1] and j.z < pr[3] else 0.0
	_dentro += (em-_dentro)*minf(1, dt*2.5)
	_amb.environment.tonemap_exposure = 0.68+1.0*_dentro # o olho se acostuma com o escuro de dentro
	var a := p.arma(j)
	var mira: float = lerpf(antes.mira, j.mira, alfa)
	var tr := _tremor*0.06
	if j.vivo:
		var e := _v(p.olhos(j))-Vector3(0, j.degrau, 0)
		cam.position = (antes.olho.lerp(e, alfa) if antes.olho.distance_to(e) < 2 else e)+(erro if j == p.eu else Vector3.ZERO)
		erro *= exp(-dt*12)
		cam.rotation = Vector3(j.pitch+lerpf(antes.coice, j.coice, alfa)+randf_range(-tr, tr), j.yaw+randf_range(-tr, tr), -lerpf(antes.inclina, j.inclina, alfa)*0.2)
	else:
		cam.position = Vector3(j.x, j.y+0.7, j.z)
	var quer := fov*(1-(1-a.zoom)*mira)*(1.06 if j.correndo else 1.0) if j.vivo else fov
	_fov += (quer-_fov)*minf(1, dt*16)
	cam.fov = _fov
	RenderingServer.global_shader_parameter_set("fator_mao", tan(deg_to_rad(_fov)/2)/tan(deg_to_rad(LENTE_MAO)/2))
	_primeira_pessoa(dt, j, a, mira)

func guardar() -> void:
	for b in _bonecos:
		b.guardar()

# ---------- arma em primeira pessoa ----------
func _montar_armas() -> void: # tudo pronto antes, para a primeira troca não travar
	for n in _mao.get_children():
		_mao.remove_child(n)
		if n != _clarao:
			n.queue_free()
	if _luneta:
		_luneta.queue_free()
	_armas.clear()
	for id in Dados.armas:
		var m := ModeloArma.new(id, ["MAO"], p.eu.time)
		m.margem(3)
		m.visible = false
		_mao.add_child(m)
		_armas[id] = m
	_mao.add_child(_clarao)
	_luneta = Node3D.new()
	cam.add_child(_luneta)
	var c: MeshInstance3D = Materiais.modelo("luneta", ["MAO"]).luneta
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.extra_cull_margin = 3
	_luneta.add_child(c)
	var q := QuadMesh.new()
	q.size = Vector2(0.204, 0.204)
	var ret := _malha(q, Materiais.pintura("reticulo", ["LENTE"]), Vector3.ZERO, _luneta)
	ret.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ret.extra_cull_margin = 3
	ret.material_override.render_priority = 10
	_luneta.visible = false
	_mao_id = ""

func _primeira_pessoa(dt: float, j: Jogador, a: Arma, m: float) -> void:
	var id := p.arma_id(j)
	if id != _mao_id or j != _mao_de:
		_mao_id = id
		_mao_de = j
		for k in _armas:
			_armas[k].visible = k == id
		_armas[id].vestir(j.builds.get(id, {}))
		_troca = 1
	var u: ModeloArma = _armas[id]
	var v := sqrt(j.vx*j.vx+j.vz*j.vz)
	_bob += v*dt*1.75
	_troca = maxf(0, _troca-dt*4.5)
	_chute *= exp(-dt*14)
	_sway += (mouse*0.0006-_sway)*minf(1, dt*10)
	mouse *= pow(0.5, dt*60)
	var b := minf(1, v/6)*(1-m*0.85)
	var rec := sin(minf(1, 1-j.recarga/a.recarga)*PI) if j.recarga > 0 else 0.0
	_corre += ((1.0 if j.correndo else 0.0)-_corre)*minf(1, dt*10)
	var golpe := _chute if id == "faca" else 0.0
	var E := 0.9 # a alça de mira para bem no centro da tela
	_mao.scale = Vector3.ONE
	_mao.position = Vector3(0.125*(1-m)-_sway.x*3+cos(_bob)*0.012*b-golpe*0.12, -0.15*(1-m)-u.mira*E*m+absf(sin(_bob))*0.014*b-0.18*rec-0.3*_troca-_corre*0.04+_sway.y*2, -0.4-0.02*m+(-golpe*0.16 if golpe else _chute*0.05))
	_mao.rotation = Vector3((-0.2*golpe if golpe else _chute*0.07)-rec*0.6-_troca*0.6-_corre*0.25, _sway.x*4+_corre*0.65+golpe*0.5, rec*0.5+_corre*0.15)
	_mao.scale = Vector3.ONE*E
	var olho := clampf((m-0.55)/0.4, 0, 1) if id == "sniper" else 0.0
	_mao.visible = j.vivo and olho == 0
	_luneta.visible = j.vivo and olho > 0
	if _luneta.visible:
		var s := 1-olho
		_luneta.position = Vector3(s*0.05, -s*0.14, -0.31)
		_luneta.rotation.z = -_chute*0.01
		_luneta.get_child(0).position = Vector3(clampf(-_sway.x*0.5, -0.006, 0.006), clampf(_sway.y*0.5, -0.006, 0.006), _chute*0.02)
	_clarao_t -= dt
	_clarao.visible = _clarao_t > 0
	if _clarao.visible:
		_clarao.position = Vector3(0, 0.018, u.boca-0.03)
		_clarao.rotation.z = randf()*6
		_clarao.scale = Vector3.ONE*randf_range(0.8, 1.3)*(1-m*0.45)

func trocou_pecas() -> void:
	_mao_id = ""
