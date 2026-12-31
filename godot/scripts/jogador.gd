class_name Jogador
extends RefCounted
## Tudo o que a partida sabe sobre uma pessoa (ou alvo).

class Ordem: ## o que a pessoa está pedindo neste instante
	var wx := 0.0
	var wz := 0.0
	var pular := false
	var correr := false
	var agachar := false
	var deitar := false
	var atirar := false
	var mirar := false
	var recarregar := false
	var granada := false
	var carga := false
	var inclinar := 0.0
	var slot := 0

var id: int
var time: int
var vaga: int
var nome: String
var alvo := false ## boneco do treino
var piloto := false ## quem decide é o bot
var bot: Bot
var primaria := "rifle"
var builds := {} ## peças de cada arma principal (acessorios.gd)
var armas := {} ## armas já montadas com essas peças
var ordem := Ordem.new()

var x := 0.0
var y := 0.0
var z := 0.0
var vx := 0.0
var vy := 0.0
var vz := 0.0
var yaw := 0.0
var pitch := 0.0
var coice := 0.0
var abre := 0.0
var vida := 100.0
var vivo := true
var chao := true
var degrau := 0.0
var queda := 0.0
var alt := 1.8
var atras := 0.0
var inclina := 0.0
var correndo := false
var slot := 0
var espera := 0.0
var recarga := 0.0
var granadas := 0
var cargas := 0
var mira := 0.0
var soltou := true
var passo := 0.0
var algoz: Jogador = null
var pentes := [0, 0, 0]
var semente := 0
var volta := 0.0 ## segundos para o alvo reaparecer
var tiros := 0
var acertos := 0
var abates := 0
var mortes := 0
var cabecas := 0
var dano_feito := 0.0

func equipar(b: Dictionary) -> void:
	builds = Acessorios.limpar(b)
	armas.clear()
	for id in builds:
		if builds[id]:
			armas[id] = Acessorios.montar(id, builds[id])
