class_name Rede
extends Node
## Conexão com o servidor online e a conta de convidado. Tenta sozinha ao abrir o jogo; sem internet, o resto funciona igual.

signal mudou ## conta, sala ou conexão
signal chegou(m: Dictionary) ## inicio, q, premio, erro...
signal caiu

const VERSAO := 1 ## a mesma de online/salas.js
const SERVIDOR := "wss://brecha-online.onrender.com/jogo" ## no Render grátis dorme sem uso e leva até 1 minuto para acordar
var url := SERVIDOR
var arquivo := "user://conta.cfg" ## "" não grava
var conta := { "nome":"", "nivel":1, "sobra":0, "custo":100, "fichas":0, "pecas":[], "xp":0 }
var sala := {} ## vazio fora de sala
var ligado := false ## conectado e com a conta aberta
var velho := "" ## recado de versão antiga: não adianta insistir
var ping := 0
var builds := {} ## o que mandar ao entrar
var _chave := ""
var _bilhete := {} ## para voltar à partida se a conexão cair
var _ws: WebSocketPeer = null
var _aberto := false
var _espera := 0.0
var _falhas := 0
var _t_ping := 0.0
var _parado := false
var _calado := 0.0 ## segundos sem ouvir o servidor

func _ready() -> void:
	var c := ConfigFile.new()
	if arquivo and c.load(arquivo) == OK:
		_chave = c.get_value("conta", "chave", "")
		var v = c.get_value("conta", "dados", {})
		if v is Dictionary:
			for k in conta:
				if typeof(v.get(k)) == typeof(conta[k]):
					conta[k] = v[k]
			if v.has("id"):
				conta.id = v.id

func _guardar() -> void:
	if not arquivo:
		return
	var c := ConfigFile.new()
	c.set_value("conta", "chave", _chave)
	c.set_value("conta", "dados", conta)
	c.save(arquivo)

func _process(dt: float) -> void:
	if not _ws:
		_espera -= dt
		if _espera <= 0 and not velho and not _parado:
			_ws = WebSocketPeer.new()
			_ws.inbound_buffer_size = 1 << 18
			_ws.max_queued_packets = 1024
			_aberto = false
			_t_ping = 0
			_calado = 0
			if _ws.connect_to_url(url) != OK:
				_cair()
		return
	_ws.poll()
	_calado += minf(dt, 0.5) # travada do aparelho não conta como internet caída
	if _calado > (8.0 if _aberto else 20.0): # dormindo, o servidor demora a atender
		_ws.close()
		_cair()
		return
	var e := _ws.get_ready_state()
	if e == WebSocketPeer.STATE_OPEN:
		if not _aberto:
			_aberto = true
			_ws.set_no_delay(true)
			_mandar({ "t":"ola", "v":VERSAO, "id":conta.get("id", ""), "chave":_chave, "nome":conta.nome, "builds":builds })
		while _ws and _ws.get_available_packet_count():
			_calado = 0
			var m = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
			if m is Dictionary:
				_ouvir(m)
		_t_ping -= dt
		if _t_ping <= 0 and _ws:
			_t_ping = 2
			_mandar({ "t":"ping", "n":Time.get_ticks_msec() })
	elif e == WebSocketPeer.STATE_CLOSED:
		_cair()

func _cair() -> void:
	_ws = null
	var estava := ligado
	if sala and not sala.jogando: # na sala de espera não há partida para voltar
		_bilhete = {}
	ligado = false
	sala = {}
	_falhas += 1
	_espera = 1.0 if _bilhete else minf(4 if _falhas < 20 else 15, 2.0*_falhas) # no meio da partida insiste rápido
	if estava:
		caiu.emit()
	mudou.emit()

func _mandar(m: Dictionary) -> void:
	if _ws and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(m, "", false, true))

func enviar(m: Dictionary) -> void:
	if ligado:
		_mandar(m)

func _ouvir(m: Dictionary) -> void:
	match m.t:
		"pong":
			ping = Time.get_ticks_msec()-int(m.n)
			return
		"conta":
			_receber_conta(m)
			if not ligado:
				ligado = true
				_falhas = 0
				if _bilhete:
					_mandar({ "t":"entrar", "modo":"voltar", "codigo":_bilhete.codigo, "token":_bilhete.token })
			mudou.emit()
			return
		"token":
			_bilhete = { "codigo":m.codigo, "token":m.token }
			return
		"sala":
			sala = m
			mudou.emit()
			return
		"premio":
			_receber_conta(m.conta)
		"velho":
			velho = m.msg
		"outro": # entrou em outro aparelho: não fica disputando a conta
			_parado = true
			_bilhete = {}
		"erro":
			if m.get("entrada", false):
				_bilhete = {}
	chegou.emit(m)

func _receber_conta(m: Dictionary) -> void:
	for k in ["id", "nome", "pecas"]:
		conta[k] = m[k]
	for k in ["nivel", "sobra", "custo", "fichas", "xp"]:
		conta[k] = int(m[k])
	if m.has("chave"):
		_chave = m.chave
	_guardar()

func tentar_ja() -> void: ## a pessoa pediu: não espera a próxima tentativa
	_parado = false
	if not _ws:
		_espera = 0

func entrar(m: Dictionary) -> void:
	enviar({ "t":"builds", "builds":builds })
	m.t = "entrar"
	enviar(m)

func sair() -> void:
	enviar({ "t":"sair" })
	sala = {}
	_bilhete = {}
	mudou.emit()

func voltando() -> bool: ## caiu no meio da partida e ainda está tentando
	return not _bilhete.is_empty() and _falhas < 20

func parado() -> bool:
	return _parado

func acabou() -> void: ## a partida terminou: não há mais para onde voltar
	_bilhete = {}

func nome(n: String) -> void:
	conta.nome = n
	_guardar()
	enviar({ "t":"nome", "nome":n })

func trocar_builds(b: Dictionary) -> void:
	builds = b
	enviar({ "t":"builds", "builds":b })
