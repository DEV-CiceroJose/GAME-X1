class_name Acessorios
## Peças das armas. Cada uma melhora uma coisa e piora outra; os números ficam em dados/acessorios.json.
## Build = { encaixe: peça }; encaixe que falta usa a peça de fábrica.

## atributo: [nome, mais é melhor?, palavra quando sobe, palavra quando desce]
const ATRIBUTOS := {
	"coice":["Recuo", false, "maior", "menor"], "solto":["Abertura sem mirar", false, "maior", "menor"], "firme":["Abertura mirando", false, "maior", "menor"],
	"pontaria":["Mira", true, "mais rápida", "mais lenta"], "zoom":["Aproximação", true, "maior", "menor"], "alcance":["Alcance", true, "maior", "menor"],
	"andar":["Passo", true, "mais rápido", "mais lento"], "cadencia":["Cadência", true, "maior", "menor"], "recarga":["Recarga", false, "mais lenta", "mais rápida"],
	"pente":["Pente", true, "maior", "menor"], "barulho":["Barulho", false, "maior", "menor"] }

static var encaixes: Array = []
static var pecas := {}

static func _static_init() -> void:
	var d: Dictionary = Dados.ler("res://dados/acessorios.json")
	encaixes = d.encaixes
	pecas = d.pecas

static func opcoes(encaixe: String, arma: String) -> Array: ## peças que cabem na arma, sem a de fábrica
	return pecas[encaixe].keys().filter(func(q): return arma in pecas[encaixe][q].armas)

static func efeitos(encaixe: String, peca: String, arma: String) -> Dictionary:
	var q: Dictionary = pecas[encaixe][peca]
	return q.get(arma, q.efeitos)

static func limpar(builds: Dictionary) -> Dictionary: ## só o que existe e cabe; protege de arquivo antigo ou mexido
	var r := {}
	for arma in Dados.primarias:
		var b = builds.get(arma)
		r[arma] = {}
		if b is Dictionary:
			for e in encaixes:
				var q = b.get(e[0])
				if q is String and q in opcoes(e[0], arma):
					r[arma][e[0]] = q
	return r

static func total() -> int:
	var n := 0
	for e in pecas:
		n += pecas[e].size()
	return n

static func so_liberadas(builds: Dictionary, liberadas: Array) -> Dictionary: ## liberadas: ["mira/holo", ...]
	var r := {}
	for arma in builds:
		r[arma] = {}
		for e in builds[arma]:
			if "%s/%s" % [e, builds[arma][e]] in liberadas:
				r[arma][e] = builds[arma][e]
	return r

static func montar(arma: String, build: Dictionary) -> Arma:
	var a := Arma.new(arma, Dados.cruas[arma])
	for e in build:
		var f := efeitos(e, build[e], arma)
		a.abafada = a.abafada or pecas[e][build[e]].get("abafa", false)
		for k in f:
			var m: float = 1+f[k]/100.0
			match k:
				"coice": a.coice *= m
				"solto": a.spread *= m
				"firme": a.mira *= m
				"pontaria": a.pontaria *= m
				"zoom": a.zoom /= m
				"alcance":
					a.perto *= m
					a.longe *= m
				"andar": a.vel *= m
				"cadencia": a.cad /= m
				"recarga": a.recarga *= m
				"pente": a.pente = maxi(1, roundi(a.pente*m))
				"barulho": a.barulho *= m
	return a

static func frase(atributo: String, v: float) -> String:
	var t: Array = ATRIBUTOS[atributo]
	return "%s %d%% %s" % [t[0], absi(roundi(v)), t[2] if v > 0 else t[3]]

static func bom(atributo: String, v: float) -> bool:
	return (v > 0) == ATRIBUTOS[atributo][1]
