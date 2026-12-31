class_name Dados
## Números do jogo. O arquivo dados/jogo.json vem do jogo web (ferramentas/exportar.mjs).

static var armas := {} ## de fábrica
static var cruas := {} ## os mesmos números, como vieram do arquivo
static var primarias: Array = []
static var regras := {}
static var dificuldades := {}
static var nomes: Array = []
static var mapas := {}
static var pecas := {}

static func _static_init() -> void:
	var d: Dictionary = ler("res://dados/jogo.json")
	cruas = d.armas
	for id in d.armas:
		armas[id] = Arma.new(id, d.armas[id])
	primarias = d.primarias
	regras = d.regras
	dificuldades = d.dificuldades
	nomes = d.nomes
	mapas = d.mapas
	pecas = ler("res://dados/pecas.json")

static func ler(caminho: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(caminho))
