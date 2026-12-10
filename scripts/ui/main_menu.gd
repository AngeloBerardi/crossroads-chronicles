extends Control
## Title screen: a live battle plays behind the menu (two AI generals) under a low sun, the camera
## drifting just above the heads of one army with the hills and mountains beyond.

var sim: BattleSim
var view: BattleView
var cam: Camera3D
var focus := Vector3.ZERO
var hour := 17.4
var t := 0.0
var acc := 0.0

func _ready() -> void:
	theme = UI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop()
	# darker only on the left, behind the words: the right side stays bright
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 0.72])
	grad.colors = PackedColorArray([Color(0.07, 0.05, 0.04, 0.72), Color(0.07, 0.05, 0.04, 0.34), Color(0.07, 0.05, 0.04, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.width = 256
	gt.height = 4
	var shade := TextureRect.new()
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var col := UI.vbox(10)
	col.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	col.offset_left = 70
	col.offset_top = -260
	col.offset_bottom = 260
	col.offset_right = 520
	add_child(col)
	col.add_child(UI.label("CROSSROADS", 54, UI.BRASS))
	col.add_child(UI.label("CHRONICLES", 54, UI.BRASS))
	col.add_child(UI.label(L.t("Compagnie di ventura, battaglie a plotoni, regni che cambiano"), 20, UI.PARCH))
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 6)
	col.add_child(sp)
	if Game.has_save():
		col.add_child(UI.with_icon(UI.primary(L.t("Continua la campagna"), func():
			if Game.load_campaign():
				Game.goto("world"), 360), "play"))
		col.add_child(UI.with_icon(UI.button(L.t("Nuova campagna"), func(): Game.goto("newgame"), 360), "banner"))
	else:
		col.add_child(UI.with_icon(UI.primary(L.t("Nuova campagna"), func(): Game.goto("newgame"), 360), "banner"))
	if Game.old_save:
		col.add_child(UI.wrap(L.t("Il mondo è diventato quattro volte più grande: la vecchia campagna non si può continuare. Iniziatene una nuova."), 16, UI.BRASS))
	col.add_child(UI.with_icon(UI.button(L.t("Battaglia rapida"), func(): Game.goto("quick"), 360), "sword"))
	col.add_child(UI.with_icon(UI.button(L.t("Come si gioca"), _help, 360), "book"))
	if Settings.crashed:
		Settings.crashed = false
		var note := UI.card(12, Color(0.3, 0.08, 0.06, 0.9), UI.RED)
		note.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		note.offset_left = -520; note.offset_top = 16; note.offset_right = -16
		var nv := UI.vbox(6)
		note.add_child(nv)
		nv.add_child(UI.wrap(L.t("L'ultima battaglia si è chiusa di colpo. La grafica è scesa a «%s». Apri il registro e mandami uno screenshot.") % L.t(Settings.QUALITY[Settings.quality]["name"]), 17))
		var st := Settings.last_stage()
		if st != "":
			nv.add_child(UI.wrap(st, 14, UI.PARCH))
		var tr := Settings.trace_newest(5)
		if tr != "":
			nv.add_child(UI.wrap(tr, 13, UI.MUTED))
		nv.add_child(UI.button(L.t("Apri il registro"), func(): UI.log_overlay(self), 0, 48))
		add_child(note)
	col.add_child(UI.with_icon(UI.button(L.t("Impostazioni"), func(): Game.goto("settings"), 360), "gear"))
	if not OS.has_feature("mobile"):
		col.add_child(UI.with_icon(UI.button(L.t("Esci"), func(): get_tree().quit(), 360), "back"))
	var ver := UI.label("v0.1  ·  Godot 4", 16, Color(UI.PARCH, 0.6))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.offset_left = -220; ver.offset_top = -36; ver.offset_right = -16; ver.offset_bottom = -8
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(ver)
	Sfx.music("camp")
	get_tree().create_timer(4.0).timeout.connect(Settings.renderer_ok)

func _backdrop() -> void:
	var svc := SubViewportContainer.new()
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.stretch_shrink = PixelArt.shrink(1)
	svc.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)
	PixelArt.apply(svc)
	var vp := SubViewport.new()
	Look.finish(svc, vp)
	svc.add_child(vp)
	hour = [7.2, 10.0, 17.4, 18.5][randi() % 4]
	_stage(vp, [["spears", 40], ["swords", 40], ["archers", 30], ["knights", 16]], "player",
		[["pikes", 48], ["halberds", 36], ["xbows", 30], ["lightcav", 20]], "serrata")

func _stage(vp: Node, mine: Array, my_fac: String, theirs: Array, their_fac: String) -> void:
	var armies: Array = []
	for side in [[mine, my_fac, 2], [theirs, their_fac, 1]]:
		var regs: Array = []
		for r in side[0]:
			regs.append({"type": r[0], "men": r[1]})
		armies.append({"regs": regs, "captain": true, "faction": side[1], "ai": side[2]})
	sim = BattleSim.new()
	sim.setup({"seed": randi() % 9999, "max_per_side": mini(Settings.max_per_side, 180), "armies": armies})
	sim.start()
	sim.step(90)   # the lines are already on the move when the title appears
	view = BattleView.new()
	view.hour = hour
	vp.add_child(view)
	view.build(sim)
	cam = Camera3D.new()
	cam.fov = 40
	cam.far = 1500.0
	vp.add_child(cam)
	cam.current = true
	focus = _front()
	acc = 0.0

## where the near army stands
func _front() -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for i in sim.n:
		if sim.sst[i] == 0 and sim.regs[sim.sreg[i]].side == 0:
			sum += Vector3(sim.sx[i], 0, sim.sy[i])
			n += 1
	return sum / n if n > 0 else Vector3(sim.W * 0.5, 0, sim.H * 0.5)

func _process(delta: float) -> void:
	t += delta
	acc = minf(acc + delta, 0.5)
	while acc >= BattleSim.DT:
		view.snapshot()
		sim.step(1)
		acc -= BattleSim.DT
	if sim.phase == "over":
		# a fresh battle when this one ends
		var vp := view.get_parent()
		for c in vp.get_children():
			c.queue_free()
		_stage(vp, [["swords", 40], ["spears", 40], ["archers", 30], ["lightcav", 20]], "lagune",
			[["militia", 50], ["pikes", 48], ["xbows", 30], ["knights", 16]], "orsini")
		return
	view.update(acc / BattleSim.DT)
	focus = focus.lerp(_front(), 1.0 - exp(-delta * 0.4))
	var yaw := 0.42 + sin(t * 0.045) * 0.5
	var dist := 34.0 + sin(t * 0.031) * 5.0
	var ground := view._ground_y(focus.x, focus.z)
	var back := Vector3(sin(yaw), 0, cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	# aim left of the army, so it stands clear of the menu
	var aim := focus - right * 9.0 - back * 8.0 + Vector3(0, ground + 4.5, 0)
	cam.position = focus - right * 6.0 + back * dist + Vector3(0, ground + 10.5, 0)
	cam.look_at(aim, Vector3.UP)
	view.follow(focus + Vector3(0, ground, 0), dist, yaw)

const HELP := [
	["La battaglia", "Tocca un plotone (o il suo stendardo) per sceglierlo. Tocca il campo per farlo marciare. Trascina il dito con un plotone scelto per disegnare la linea: la lunghezza è il fronte, il verso è avanti. Tocca un nemico per attaccarlo. Due dita: sposta, avvicina e ruota la visuale."],
	["Ordini e capitano", "La barra degli ordini a sinistra ha quattro famiglie: Muovi (carica, avanza, ripiega, tieni, seguimi, corsa, ritirata), Fronte (verso il nemico, gira), Schiera (linea, serrata, sparsa, cerchio, quadrato, cuneo, colonna) e Tiro (a volontà o a comando). Si può anche affidare un reparto all'intelligenza del campo. Il medaglione a destra ti mette in sella al capitano: joystick, carica e grido. La mappa in alto a destra mostra tutto il campo: toccala per spostare la vista."],
	["Le formazioni", "Serrata: più difesa, più lenta, soffre i tiri. Sparsa: i tiri fanno poco. Cerchio e quadrato: niente fianchi scoperti, il quadrato ferma i cavalli. Cuneo: cariche più forti. Colonna: marcia svelta, poca difesa."],
	["Come si vince", "Prendi il fianco e le spalle, tieni le alture, non stancare gli uomini prima dello scontro, usa i cavalli contro tiratori e reparti già impegnati. Le picche fermano le cariche. Un plotone che perde troppi uomini fugge, e la paura si propaga."],
	["La campagna", "Tocca la mappa per marciare: il tempo scorre mentre la compagnia si muove. Ogni giorno paghi gli uomini e consumi viveri. Firma condotte con i regni, entra nelle città per arruolare, commerciare e armarti, visita villaggi, monasteri, locande e rovine."],
	["Il libro del capitano", "In basso sulla mappa: Personaggio (sei attributi, diciotto abilità che crescono facendo, focus e talenti a scelta), Inventario (dieci slot di equipaggiamento, salmerie, armaiolo e fucina), Truppe (promozioni, morale, prigionieri), Missioni (incarichi e diario), Clan (rango, compagni con ruoli, feudi, conti), Regno (diplomazia, leggi da votare, eserciti radunati con l'influenza), Enciclopedia."],
	["Città e assedi", "Entrando in città si apre il menu: reclute, mercato, armaiolo, taverna (mercenari, compagni, voci, riscatti), palazzo (condotte, incarichi, giuramento di fedeltà, governo del feudo), arena, botteghe. Davanti a mura nemiche si monta il campo: ariete, torri, trabucco, o la fame."],
]

func _help() -> void:
	var box := Control.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(box)
	box.add_child(UI.dim())
	var p := UI.panel(Vector2(760, 0))
	var sc := Pager.new()
	sc.custom_minimum_size = Vector2(730, minf(560.0, get_viewport_rect().size.y - 100))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(sc)
	var v := UI.vbox(10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	v.add_child(UI.label(L.t("Come si gioca"), 32, UI.BRASS, HORIZONTAL_ALIGNMENT_CENTER))
	for h in HELP:
		v.add_child(UI.label(L.t(h[0]), 24, UI.BRASS))
		var l := UI.label(L.t(h[1]), 19)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		v.add_child(l)
	v.add_child(UI.primary(L.t("Chiudi"), func(): box.queue_free()))
	box.add_child(UI.center(p))
