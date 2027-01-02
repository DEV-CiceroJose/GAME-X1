extends Node
## Junta tudo: comandos, partida, cena, sons e telas.

var arquivo := "user://ajustes.cfg"
var cfg := { "sens":1.0, "fov":80.0, "vol":0.6, "leve":OS.has_feature("mobile"), "fps":true, "toque_tam":1.0, "toque_fundo":0.5, "primaria":"rifle", "jogo":1, "sala_tam":1, "mapa":"casa", "dificuldade":"normal", "builds":{} } # jogo: quantos por time; 0 é o treino
var p: Partida
var online: Replica = null ## a partida online em curso
var rede := Rede.new()
var teste := false ## teste automático: não mexe nos arquivos de quem joga
var vis := Visual.new()
var som := Som.new()
var hud := Hud.new()
var menu := Menu.new()
var tampa := ColorRect.new()
var modo := "menu" # menu, jogo, pausa, final ou preparo
var slot := 0
var antes := {}
var _lento := 0.0 # tempo e quadros da medição em curso
var _qtd := 0
var _volta := "menu" # tela para onde ir depois do preparo
var _conta := 0
var _ruins := 0 # medições lentas seguidas

func _ready() -> void:
	rede.url = OS.get_environment("BRECHA_SERVIDOR") if OS.get_environment("BRECHA_SERVIDOR") else Rede.SERVIDOR
	var tem_servidor := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--teste="):
			teste = true
		elif a.begins_with("--conta="): # outra pessoa no mesmo PC, para testar o online
			var n := a.trim_prefix("--conta=").validate_filename()
			arquivo = "user://ajustes%s.cfg" % n
			rede.arquivo = "user://conta%s.cfg" % n
			get_window().title = "Brecha (jogador %s)" % n
		elif a.begins_with("--servidor="):
			rede.url = a.trim_prefix("--servidor=")
			tem_servidor = true
	if teste:
		rede.arquivo = ""
	var c := ConfigFile.new()
	if not teste and c.load(arquivo) == OK: # teste começa sempre do padrão
		for k in cfg:
			var v = c.get_value("ajustes", k, cfg[k])
			if typeof(v) == typeof(cfg[k]):
				cfg[k] = v
	if not cfg.primaria in Dados.primarias:
		cfg.primaria = "rifle"
	if not Dados.mapas.has(cfg.mapa):
		cfg.mapa = "casa"
	if not Dados.dificuldades.has(cfg.dificuldade):
		cfg.dificuldade = "normal"
	cfg.jogo = clampi(cfg.jogo, 0, 2)
	cfg.sala_tam = clampi(cfg.sala_tam, 1, 2)
	cfg.builds = Acessorios.limpar({} if teste else cfg.builds) # testes usam as armas de fábrica
	add_child(rede)
	if teste and not tem_servidor: # só depois de entrar na cena: antes disso o Godot religa
		rede.set_process(false)
	cfg.builds = Acessorios.so_liberadas(cfg.builds, rede.conta.pecas)
	rede.builds = cfg.builds
	rede.mudou.connect(_rede_mudou)
	rede.chegou.connect(_chegou)
	add_child(vis)
	add_child(som)
	var tela := CanvasLayer.new()
	add_child(tela)
	tela.add_child(hud)
	tampa.color = Estilo.TINTA
	tampa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tela.add_child(tampa)
	tela.add_child(menu)
	menu.cfg = cfg
	menu.rede = rede
	menu.pronto.connect(_voltar_sala)
	menu.jogar.connect(_jogar)
	menu.continuar.connect(_continuar)
	menu.recomecar.connect(func(): p.recomecar(); _continuar())
	menu.sair.connect(_ir_menu)
	menu.revanche.connect(_jogar)
	menu.mudou.connect(_mudou)
	hud.acao.connect(_acao)
	hud.olhar.connect(func(d): _girar(d, 0.0034*_grude()))
	hud.tocando = OS.has_feature("mobile")
	menu.toque = hud.tocando
	menu.visible = false
	vis.fov = cfg.fov
	som.volume = cfg.vol
	hud.mostra_fps = cfg.fps
	hud.tam = clampf(cfg.toque_tam, 0.8, 1.25)
	hud.forca = clampf(cfg.toque_fundo, 0.1, 0.9)
	vis.graficos(cfg.leve)
	await _preparar()
	_ir_menu()
	for a in OS.get_cmdline_user_args(): # testes automáticos: -- --teste=res://testes/fotos.gd
		if a.begins_with("--teste="):
			var t: Node = load(a.trim_prefix("--teste=")).new()
			t.set("jogo", self)
			add_child(t)

func _preparar() -> void: ## monta o mapa e os times escolhidos no menu, se ainda não forem esses
	if p and not p is Replica and p.mapa_id == cfg.mapa and (0 if p.treino else p.por_time) == cfg.jogo:
		return
	var velha := p
	p = Partida.new(cfg.mapa, cfg.primaria, cfg.jogo)
	p.eu.equipar(cfg.builds)
	p.encher(p.eu)
	await _montar(velha)

func _montar(velha: Partida) -> void: # põe a partida p na tela
	p.aviso.connect(_aviso)
	hud.p = p
	menu.p = p
	vis.montar(p)
	var furos: Array[Mundo.Bloco] = p.mundo.paineis.filter(func(q): return not q.vivo) # quem volta no meio da rodada encontra as paredes já abertas
	if furos:
		vis.quebrar(furos, 0, 0)
	if velha:
		velha.soltar()
	_guardar()
	await _aquecer()

func _aquecer() -> void: # poucos quadros atrás da tampa: a placa de vídeo prepara tudo antes do jogo
	if modo != "preparo":
		_volta = modo
	modo = "preparo"
	tampa.visible = true
	hud.visible = true
	hud.aquecendo = true
	vis.quadro(0, 1, antes)
	await get_tree().process_frame # na abertura, este quadro ainda não foi desenhado
	for i in Visual.PASSOS:
		vis.aquecer(true, i)
		await get_tree().process_frame
	vis.aquecer(false)
	hud.aquecendo = false
	hud.visible = false
	tampa.visible = false
	modo = _volta

func _salvar() -> void:
	if teste: # teste não mexe nos ajustes de quem joga
		return
	var c := ConfigFile.new()
	for k in cfg:
		c.set_value("ajustes", k, cfg[k])
	c.save(arquivo)

func _mudou(k: String) -> void:
	match k:
		"fov":
			vis.fov = cfg.fov
		"vol":
			som.volume = cfg.vol
		"fps":
			hud.mostra_fps = cfg.fps
		"toque_tam":
			hud.tam = cfg.toque_tam
		"toque_fundo":
			hud.forca = cfg.toque_fundo
		"leve":
			vis.graficos(cfg.leve)
			_aquecer()
		"primaria":
			p.escolher(p.eu, cfg.primaria)
			slot = 0
		"builds":
			rede.trocar_builds(cfg.builds)
			p.eu.equipar(cfg.builds)
			p.encher(p.eu)
			vis.trocou_pecas()
		"jogo", "mapa":
			_preparar()
			if k == "jogo": # a lista de dificuldades some no treino
				menu.mostrar.call_deferred(menu.pagina)
	_salvar()

# ---------- telas ----------
func _ir_menu() -> void:
	if rede.sala or online:
		online = null
		rede.sair()
	modo = "menu"
	hud.visible = false
	menu.mostrar("menu")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _jogar() -> void:
	if modo == "preparo":
		return
	await _preparar() # depois de uma partida online, volta a que estava montada para os bots
	modo = "jogo"
	p.eu.primaria = cfg.primaria
	hud.limpar()
	p.comecar(cfg.dificuldade)
	_continuar()

func _continuar() -> void:
	modo = "jogo"
	menu.mostrar("")
	hud.recuo = menu.borda_segura()
	hud.visible = true
	if not hud.tocando:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ---------- online ----------
func _rede_mudou() -> void:
	var b := Acessorios.so_liberadas(cfg.builds, rede.conta.pecas)
	if b != cfg.builds: # a conta não tem alguma das peças montadas
		cfg.builds = b
		rede.trocar_builds(b)
		if not online:
			p.eu.equipar(b)
			p.encher(p.eu)
			vis.trocou_pecas()
		_salvar()
	if online and not rede.ligado:
		online.pronto = false # para tudo: comandos de antes da queda atrapalhariam a volta
		if rede.voltando():
			hud.avisar("Sem conexão", "Tentando voltar para a partida", 3)
		else:
			_largar("A conexão caiu e não voltou a tempo.")
	menu.rede_mudou()

func _chegou(m: Dictionary) -> void:
	match m.t:
		"inicio":
			_comecar_online(m)
		"q":
			if online:
				online.receber(m)
		"premio":
			menu.premio = m
			if menu.pagina == "final":
				menu.mostrar("final")
		"erro", "velho", "outro":
			menu.recado = m.msg
			if online and (m.t != "erro" or m.get("entrada", false)):
				_largar(m.msg)
			else:
				menu.rede_mudou()

func _largar(motivo: String) -> void: # a partida online acabou sem final
	_ir_menu()
	menu.recado = motivo
	menu.mostrar("online")

func _comecar_online(m: Dictionary) -> void:
	var velha := p
	var r := Replica.new(m)
	online = r
	p = r
	r.enviar.connect(rede.enviar)
	r.corrigiu.connect(_corrigiu)
	rede.enviar({ "t":"arma", "id":cfg.primaria })
	menu.premio = {}
	menu.recado = ""
	hud.limpar()
	hud.soltar()
	menu.mostrar("")
	await _montar(velha)
	if online == r and r.fase != "final":
		_continuar()

func _corrigiu(d: Vector3, salto: bool) -> void:
	if salto:
		vis.erro = Vector3.ZERO
		_guardar()
	else: # a câmera desliza até o lugar certo em vez de pular
		vis.erro += d
		if p.foco() == p.eu:
			antes.olho -= d

func _voltar_sala() -> void:
	modo = "menu"
	hud.visible = false
	rede.enviar({ "t":"pronto" })
	menu.mostrar("sala" if rede.sala else "online")

func _pausar() -> void:
	if modo != "jogo":
		return
	modo = "pausa"
	hud.soltar()
	menu.toque = hud.tocando
	menu.mostrar("pausa")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _notification(q: int) -> void:
	if q == NOTIFICATION_WM_GO_BACK_REQUEST: # botão voltar do Android
		if modo == "jogo":
			_pausar()
		elif menu.pagina in ["ajustes", "controles", "arsenal"]:
			menu.mostrar(menu.volta)
		elif modo == "pausa":
			_continuar()
		elif menu.pagina == "sala":
			rede.sair()
			menu.mostrar("online")
		elif menu.pagina == "criar":
			menu.mostrar("online")
		elif menu.pagina in ["bots", "online"]:
			menu.mostrar("menu")
		elif modo == "final":
			_ir_menu()
		else:
			get_tree().quit()
	elif (q == NOTIFICATION_APPLICATION_FOCUS_OUT or q == NOTIFICATION_APPLICATION_PAUSED) and not has_meta("piloto"):
		_pausar()

# ---------- comandos ----------
func _acao(a: String) -> void:
	var o := p.pedido()
	match a:
		"pausa":
			_pausar()
		"agachar":
			hud.agachado = hud.deitado or not hud.agachado
			hud.deitado = false
		"deitar":
			hud.deitado = not hud.deitado
			hud.agachado = false
		"recarregar":
			o.recarregar = true
		"granada":
			o.granada = p.fase == "jogo"
		"carga":
			o.carga = p.fase == "jogo"
		"refazer":
			if p.treino:
				p.recomecar()
		_:
			if a.begins_with("arma") and p.fase == "preparo":
				a = "primaria%d" % (int(a[4])-1)
			if a.begins_with("primaria"):
				cfg.primaria = Dados.primarias[int(a[8])]
				p.escolher(p.eu, cfg.primaria)
				_salvar()
			elif a.begins_with("arma") and int(a[4]) < 4:
				slot = int(a[4])-1

func _input(e: InputEvent) -> void:
	if modo != "jogo":
		return
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		if not hud.tocando:
			hud.tocando = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		hud.toque(e)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion and not hud.tocando and e.device != InputEvent.DEVICE_ID_EMULATION:
		_girar(e.screen_relative, 0.0022)
	elif e is InputEventMouseButton and e.pressed and p.fase != "preparo" and e.device != InputEvent.DEVICE_ID_EMULATION:
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			slot = (slot+1)%3
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP:
			slot = (slot+2)%3
	elif e is InputEventKey and e.pressed and not e.echo:
		if hud.tocando and not OS.has_feature("mobile"): # voltou para o teclado
			hud.tocando = false
			hud.soltar()
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		var a: String = { KEY_C:"agachar", KEY_Z:"deitar", KEY_R:"recarregar", KEY_G:"granada", KEY_F:"carga", KEY_T:"refazer", KEY_1:"arma1", KEY_2:"arma2", KEY_3:"arma3", KEY_4:"arma4", KEY_ESCAPE:"pausa" }.get(e.physical_keycode, "")
		if a:
			_acao(a)
			get_viewport().set_input_as_handled()

func _girar(d: Vector2, k: float) -> void:
	var j := p.eu
	if not j.vivo or j.piloto:
		return
	var s: float = k*cfg.sens*(1-(1-p.arma(j).zoom)*j.mira)
	j.yaw -= d.x*s
	j.pitch = clampf(j.pitch-d.y*s, -1.5, 1.5)
	vis.mouse += d*k/0.0022

func _grude() -> float: # no toque a mira fica mais lenta em cima de um alvo à vista; ela nunca se move sozinha
	var j := p.eu
	var o := p.olhos(j)
	var f := Partida.frente(j.yaw, j.pitch)
	for e in p.jogadores:
		if e.time == j.time or not e.vivo:
			continue
		var h := e.y+e.alt*0.62
		var dx := e.x-o[0]
		var dy := h-o[1]
		var dz := e.z-o[2]
		var d := maxf(0.01, sqrt(dx*dx+dy*dy+dz*dz))
		if (dx*f[0]+dy*f[1]+dz*f[2])/d > cos(atan(0.65/d)+0.02) and p.mundo.ve(o[0], o[1], o[2], e.x, h, e.z):
			return 0.55
	return 1

func _comandos() -> void:
	var o := p.pedido()
	var T := func(k: Key) -> float: return 1.0 if not hud.tocando and Input.is_physical_key_pressed(k) else 0.0
	var f: float = T.call(KEY_W)-T.call(KEY_S)+hud.andar.y
	var l: float = T.call(KEY_D)-T.call(KEY_A)+hud.andar.x
	var s := sin(p.eu.yaw)
	var c := cos(p.eu.yaw)
	var mouse := not hud.tocando
	o.wx = -s*f+c*l
	o.wz = -c*f-s*l
	o.pular = T.call(KEY_SPACE) > 0 or hud.pular
	o.correr = T.call(KEY_SHIFT) > 0 or (hud.correr and not hud.agachado and not hud.deitado and not hud.mirar)
	if o.pular or (o.correr and f > 0):
		hud.agachado = false
		hud.deitado = false
	o.agachar = hud.agachado
	o.deitar = hud.deitado
	o.inclinar = clampf(T.call(KEY_E)-T.call(KEY_Q)+hud.inclinar, -1, 1)
	o.atirar = hud.atirar or (mouse and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	o.mirar = hud.mirar or (mouse and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	o.slot = slot

# ---------- ritmo: regras a 60 por segundo, desenho na velocidade da tela ----------
func _guardar() -> void:
	vis.guardar()
	var j := p.foco()
	var o := p.olhos(j)
	antes = { "olho":Vector3(o[0], o[1]-j.degrau, o[2]), "mira":j.mira, "coice":j.coice, "inclina":j.inclina }

func _physics_process(dt: float) -> void:
	var rola := online != null and modo == "pausa" # a partida online não para no menu
	if modo != "jogo" and not rola:
		return
	_guardar()
	if rola:
		online.entrada = Jogador.Ordem.new()
		online.entrada.slot = slot
	elif not has_meta("piloto"):
		_comandos()
	p.atualizar(dt)
	var s := ceili(p.relogio)
	if p.fase == "preparo" and s <= 3 and s > 0 and s != _conta:
		som.tocar("conta")
	_conta = s
	hud.tique()

func _aliviar(dt: float) -> void: # aparelho não dá conta: desenha o 3D em resolução menor, sem mexer no texto
	_lento += dt
	_qtd += 1
	if _lento < 1.5:
		return
	var vp := get_viewport()
	_ruins = _ruins+1 if _qtd/_lento < 50 else 0
	if _ruins >= 3 and vp.scaling_3d_scale > 0.6: # trocar a resolução pode dar um tranco: no máximo duas trocas, só se a lentidão durar
		vp.scaling_3d_scale = 0.77 if vp.scaling_3d_scale > 0.8 else 0.6
		_ruins = 0
	_lento = 0
	_qtd = 0

func _process(dt: float) -> void:
	if modo == "jogo" and dt < 0.2 and not has_meta("piloto"):
		_aliviar(dt)
	dt = minf(dt, 0.1)
	if modo == "preparo":
		return
	if modo == "menu":
		vis.menu(dt, menu.largura()/get_viewport().get_visible_rect().size.x)
	else:
		var anda := modo == "jogo" or (online != null and modo == "pausa")
		vis.quadro(dt if anda else 0.0, Engine.get_physics_interpolation_fraction() if anda else 1.0, antes)
	hud.ping = rede.ping if online else -1
	som.ouvido = vis.cam.position
	hud.fov = vis.cam.fov

func _aviso(t: String, d: Dictionary) -> void:
	var meu: bool = d.has("j") and d.j == p.foco()
	var pos = Vector3(d.j.x, d.j.y+1, d.j.z) if d.has("j") and not meu else null
	match t:
		"recomecou", "preparo":
			vis.recomecar(d.caidos)
			hud.limpar()
			if t == "preparo":
				var a := p.eu.time == p.atacante
				hud.avisar("Ataque" if a else "Defesa", "Elimine todos antes do tempo acabar" if a else "Resista até o tempo acabar", 3.5)
			hud.agachado = false
			hud.deitado = false
			hud.mirar = false
			slot = 0
			_guardar()
		"valendo":
			som.tocar("valendo")
			hud.avisar("Invada!" if p.eu.time == p.atacante else "Defenda!", "", 1.2)
		"fimRodada":
			var g: bool = d.time == p.eu.time
			var n := "%d a %d" % [p.placar[p.eu.time], p.placar[1-p.eu.time]]
			hud.avisar("Rodada sua" if g else "Rodada deles", "O tempo acabou, ponto da defesa. "+n if d.motivo == "tempo" else n, 2.8)
			som.tocar("venceu" if g else "perdeu")
		"final":
			if online:
				online = null
				rede.acabou()
			modo = "final"
			hud.soltar()
			hud.visible = false
			menu.mostrar("final")
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		"voltou":
			if meu:
				hud.agachado = false
				hud.deitado = false
				slot = 0
				_guardar()
		"tiro":
			vis.tiro(d)
			som.tocar(d.arma, pos, (0.55 if meu else 0.9)*(0.4 if d.abafada else 1.0))
		"quebrou":
			vis.quebrar(d.caidos, d.x, d.z)
			var q: Mundo.Bloco = d.caidos[0]
			som.tocar("quebra", Vector3((q.x0+q.x1)/2, 1, (q.z0+q.z1)/2), 0.8)
		"explosao":
			vis.explosao(d)
			som.tocar("explosao", Vector3(d.x, d.y, d.z))
		"dano":
			if d.autor == p.eu and d.e != p.eu:
				hud.acertou(d)
				som.tocar("matou" if d.matou else "cabeca" if d.cabeca else "acerto")
			if d.e == p.eu:
				hud.feriu(d)
				som.tocar("ferido")
		"morte":
			hud.caiu(d)
			if d.e == p.eu and not p.treino:
				hud.avisar("Eliminado", "pela própria explosão" if d.autor == d.e else "por %s, com %d de vida" % [d.autor.nome, d.autor.vida], 2.5)
		"passo":
			som.tocar("passo", pos, 1.0 if d.j.correndo else 0.35)
		"bipe":
			som.tocar("bipe", Vector3(d.c.x, d.c.y, d.c.z))
		"quica":
			som.tocar("quica", Vector3(d.g.x, d.g.y, d.g.z))
		_:
			som.tocar(t, pos, 0.6 if meu else 1.0)
