class_name Som
extends Node3D
## Sons do jogo, com volume e lado de acordo com a distância.

const ALCANCE := { "passo":13.0, "pouso":13.0, "explosao":70.0, "bipe":16.0, "recarga":12.0, "recarregou":12.0, "troca":8.0, "faca":12.0, "quica":18.0, "quebra":28.0 }
const VOZES := 20
var volume := 0.6
var ouvido := Vector3.ZERO
var _sons := {}
var _picos := {}
var _aqui: Array[AudioStreamPlayer] = []
var _longe: Array[AudioStreamPlayer3D] = []
var _i := 0

func _ready() -> void:
	_picos = Dados.ler("res://dados/sons.json")
	for n in _picos:
		_sons[n] = load("res://sons/%s.wav" % n)
	for i in VOZES:
		var a := AudioStreamPlayer.new()
		var b := AudioStreamPlayer3D.new()
		b.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		b.attenuation_filter_cutoff_hz = 20500
		b.panning_strength = 0.8
		add_child(a)
		add_child(b)
		_aqui.append(a)
		_longe.append(b)

## pos = null para sons de quem joga
func tocar(nome: String, pos = null, ganho := 1.0) -> void:
	if not _sons.has(nome):
		return
	var v: float = ganho*volume*_picos[nome]
	if pos != null:
		v *= pow(maxf(0, 1-ouvido.distance_to(pos)/ALCANCE.get(nome, 45.0)), 1.6)
	if v < 0.003:
		return
	_i = (_i+1)%VOZES
	var p = _aqui[_i] if pos == null else _longe[_i]
	p.stream = _sons[nome]
	p.volume_db = linear_to_db(minf(v, 1.0))
	if pos != null:
		p.position = pos
	p.play()
