class_name ModeloArma
extends Node3D
## Arma em 3D com as peças do Arsenal. Com time, traz também os braços em primeira pessoa.

var id: String
var mira := 0.0 ## altura da linha de visão
var boca := 0.0 ## onde sai o clarão
var _nos: Dictionary
var _dados: Dictionary
var _time: int

func _init(arma: String, extras: Array = [], time := -1) -> void:
	id = arma
	_time = time
	_dados = Dados.pecas[id]
	_nos = Materiais.modelo("arma_"+id, extras)
	for n in _nos.keys():
		if n.right(1).is_valid_int() and (n.begins_with("maos") or n.begins_with("esq") or n.begins_with("alto")) and n != n.rstrip("0123456789")+str(time):
			_nos[n].free()
			_nos.erase(n)
			continue
		_nos[n].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_nos[n])
	vestir({})

func margem(v: float) -> void: ## a lente da mão desenha fora do lugar de verdade: sem folga o Godot esconderia a arma
	for n in _nos:
		_nos[n].extra_cull_margin = v

func sombra() -> void:
	for n in _nos:
		_nos[n].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func mostrar_tudo() -> void:
	for n in _nos:
		_nos[n].visible = true

func vestir(build: Dictionary) -> void:
	for n in _nos:
		_nos[n].visible = n in ["base", "maos%d" % _time]
	if not _dados.has("miras"):
		mira = _dados.mira
		boca = _dados.boca
		return
	for e in Acessorios.encaixes:
		_ligar("%s_%s" % [e[0], build.get(e[0], "padrao")])
	mira = _dados.miras[build.get("mira", "padrao")]
	var ponta: float = _dados.pontas[build.get("cano", "padrao")]
	var b: String = build.get("boca", "padrao")
	if _nos.has("boca_"+b):
		_nos["boca_"+b].position = Vector3(0, _dados.y, ponta)
	boca = ponta-_dados.bocas[b]
	_ligar(("alto%d" if build.get("punho", "") == "vertical" else "esq%d") % _time)

func _ligar(n: String) -> void:
	if _nos.has(n):
		_nos[n].visible = true
