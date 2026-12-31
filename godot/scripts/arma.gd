class_name Arma
extends RefCounted
## Atributos de uma arma. As peças do Arsenal criam cópias com outros números (acessorios.gd).

var id: String
var nome: String
var desc: String
var auto: bool
var dano: float
var cabeca: float
var cad: float ## segundos entre tiros
var pente: int
var recarga: float
var spread: float
var mira: float ## espalhamento mirando
var coice: float
var perto: float
var longe: float
var minimo: float
var vel: float
var zoom: float
var balas: int
var corpo: float ## alcance da faca; 0 nas armas de fogo
var parede: float
var pontaria := 1.0 ## rapidez para levar a mira ao olho
var barulho: float ## até onde o tiro é ouvido
var abafada := false ## com silenciador
var alcance: float ## distância que os bots preferem

func _init(i: String, d: Dictionary) -> void:
	id = i
	nome = d.nome
	desc = d.desc
	auto = d.auto
	dano = d.dano
	cabeca = d.cabeca
	cad = d.cad
	pente = int(d.pente)
	recarga = d.recarga
	spread = d.spread
	mira = d.mira
	coice = d.coice
	perto = d.perto
	longe = d.longe
	minimo = d.min
	vel = d.vel
	zoom = d.zoom
	balas = int(d.balas)
	corpo = d.get("corpo", 0.0)
	barulho = 6.0 if corpo else 24.0
	parede = d.parede
	alcance = d.alcance
