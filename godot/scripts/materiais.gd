class_name Materiais
## Materiais do jogo. O nome dado pelo exportador diz tudo: textura|aspereza|metal|brilho*força|dupla|claro

static var leve := false
static var _shaders := {}
static var _mats := {}

static func shader(base: String, variantes: Array) -> Shader:
	var chave := base+"+".join(variantes)
	if not _shaders.has(chave):
		var s := Shader.new()
		var linhas := ""
		for v in variantes:
			linhas += "#define %s\n" % v
		s.code = (load("res://shaders/%s.gdshader" % base) as Shader).code.replace("//VARIANTES", linhas+"//")
		_shaders[chave] = s
	return _shaders[chave]

static func modo_leve(v: bool) -> void:
	leve = v
	_mats.clear()

static func de(nome: String, extras: Array = []) -> ShaderMaterial:
	var chave := nome+"+".join(extras)
	if _mats.has(chave):
		return _mats[chave]
	var p := nome.split("|")
	var v := extras.duplicate()
	if p[0]:
		v.append("TEX")
	if p[4]:
		v.append("DUPLA")
	if p[5]:
		v.append("CLARO")
	if leve:
		v.append("LEVE")
	var m := ShaderMaterial.new()
	m.shader = shader("mundo", v)
	m.set_shader_parameter("rug", float(p[1]))
	m.set_shader_parameter("metal", float(p[2]))
	if p[3]:
		var b := p[3].split("*")
		var c := Color(b[0]).srgb_to_linear()*minf(1, float(b[1]))
		m.set_shader_parameter("brilho", Vector3(c.r, c.g, c.b))
	if p[0]:
		m.set_shader_parameter("cor", load("res://texturas/%s_cor.png" % p[0]))
		if not leve:
			m.set_shader_parameter("relevo", load("res://texturas/%s_relevo.png" % p[0]))
			m.set_shader_parameter("aspereza", load("res://texturas/%s_aspereza.png" % p[0]))
	_mats[chave] = m
	return m

static func simples(textura := "", rug := 0.75, metal := 0.0, extras: Array = []) -> ShaderMaterial:
	return de("%s|%s|%s|||" % [textura, rug, metal], extras)

static func pintura(textura: String, variantes: Array) -> ShaderMaterial: ## fumaça, clarão, furo e retículo
	var m := ShaderMaterial.new()
	m.shader = shader("fumaca", variantes)
	m.set_shader_parameter("desenho", load("res://texturas/%s.png" % textura) if textura else null)
	return m

## copia as malhas de um modelo já com os materiais certos: { nome: MeshInstance3D }
static func modelo(nome: String, extras: Array = []) -> Dictionary:
	var cena: Node = (load("res://modelos/%s.glb" % nome) as PackedScene).instantiate()
	var r := {}
	for n in cena.find_children("*", "MeshInstance3D", true, false):
		var m := MeshInstance3D.new()
		m.name = n.name
		m.mesh = n.mesh
		for i in m.mesh.get_surface_count():
			m.set_surface_override_material(i, de(m.mesh.surface_get_material(i).resource_name, extras))
		r[String(n.name)] = m
	cena.free()
	return r

static func linear(c: String) -> Color:
	return Color(c).srgb_to_linear()
