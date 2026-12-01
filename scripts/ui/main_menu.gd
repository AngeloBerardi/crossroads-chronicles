extends Control
## Title screen: a live battle plays behind the menu (two AI generals), the camera circling.

var sim: BattleSim
var view: BattleView
var cam: Camera3D
var t := 0.0
var acc := 0.0

func _ready() -> void:
	theme = UI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop()
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.08, 0.05, 0.03, 0.35)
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
		col.add_child(UI.primary(L.t("Continua la campagna"), func():
			if Game.load_campaign():
				Game.goto("world"), 360))
		col.add_child(UI.button(L.t("Nuova campagna"), func(): Game.goto("newgame"), 360))
	else:
		col.add_child(UI.primary(L.t("Nuova campagna"), func(): Game.goto("newgame"), 360))
	col.add_child(UI.button(L.t("Battaglia rapida"), func(): Game.goto("quick"), 360))
	col.add_child(UI.button(L.t("Come si gioca"), _help, 360))
	col.add_child(UI.button(L.t("Impostazioni"), func(): Game.goto("settings"), 360))
	if not OS.has_feature("mobile"):
		col.add_child(UI.button(L.t("Esci"), func(): get_tree().quit(), 360))
	var ver := UI.label("v0.1  ·  Godot 4", 16, Color(UI.PARCH, 0.6))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.offset_left = -220; ver.offset_top = -36; ver.offset_right = -16; ver.offset_bottom = -8
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(ver)
	Sfx.music("camp")

func _backdrop() -> void:
	var svc := SubViewportContainer.new()
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.stretch_shrink = clampi(Settings.pixel_scale, 1, 6)
	svc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)
	var vp := SubViewport.new()
	svc.add_child(vp)
	sim = BattleSim.new()
	var a := {"regs": [{"type": "spears", "men": 40}, {"type": "swords", "men": 40}, {"type": "archers", "men": 30}, {"type": "knights", "men": 16}], "captain": true, "faction": "valdor", "ai": 2}
	var b := {"regs": [{"type": "pikes", "men": 48}, {"type": "halberds", "men": 36}, {"type": "xbows", "men": 30}, {"type": "lightcav", "men": 20}], "captain": true, "faction": "serrata", "ai": 1}
	sim.setup({"seed": randi() % 9999, "max_per_side": mini(Settings.max_per_side, 180), "armies": [a, b]})
	sim.start()
	view = BattleView.new()
	vp.add_child(view)
	view.build(sim)
	cam = Camera3D.new()
	cam.fov = 32
	vp.add_child(cam)
	cam.current = true

func _process(delta: float) -> void:
	t += delta
	acc += delta
	while acc >= BattleSim.DT:
		view.snapshot()
		sim.step(1)
		acc -= BattleSim.DT
	if sim.phase == "over":
		# a fresh battle when this one ends
		for c in view.get_parent().get_children():
			c.queue_free()
		var vp := view.get_parent()
		_restart(vp)
		return
	view.update(acc / BattleSim.DT)
	var c := Vector3(sim.W * 0.5, 0, sim.H * 0.5)
	var a := t * 0.05
	cam.position = c + Vector3(sin(a) * 85.0, 50.0, cos(a) * 85.0)
	cam.look_at(c + Vector3(0, 0, 0), Vector3.UP)

func _restart(vp: Node) -> void:
	sim = BattleSim.new()
	var a := {"regs": [{"type": "swords", "men": 40}, {"type": "spears", "men": 40}, {"type": "archers", "men": 30}, {"type": "lightcav", "men": 20}], "captain": true, "faction": "lagune", "ai": 2}
	var b := {"regs": [{"type": "militia", "men": 50}, {"type": "pikes", "men": 48}, {"type": "xbows", "men": 30}, {"type": "knights", "men": 16}], "captain": true, "faction": "orsini", "ai": 2}
	sim.setup({"seed": randi() % 9999, "max_per_side": mini(Settings.max_per_side, 180), "armies": [a, b]})
	sim.start()
	view = BattleView.new()
	vp.add_child(view)
	view.build(sim)
	cam = Camera3D.new()
	cam.fov = 32
	vp.add_child(cam)
	cam.current = true

const HELP := [
	["La battaglia", "Tocca un plotone (o il suo stendardo) per sceglierlo. Tocca il campo per farlo marciare. Trascina il dito con un plotone scelto per disegnare la linea: la lunghezza è il fronte, il verso è avanti. Tocca un nemico per attaccarlo. Due dita: sposta, avvicina e ruota la visuale."],
	["Ordini e capitano", "Il medaglione a sinistra apre gli ordini: carica, tieni, corsa, formazione larga, tiro libero, ripiega. Quello a destra ti mette in sella al capitano: joystick per muoverti, carica e grido per rianimare i reparti vicini."],
	["Come si vince", "Prendi il fianco e le spalle, tieni le alture, non stancare gli uomini prima dello scontro, usa i cavalli contro tiratori e reparti già impegnati. Le picche fermano le cariche. Un plotone che perde troppi uomini fugge, e la paura si propaga."],
	["La campagna", "Tocca la mappa per marciare: il tempo scorre mentre la compagnia si muove. Ogni giorno paghi gli uomini e consumi viveri. Firma condotte con i regni, entra nelle città per arruolare, commerciare e armarti, visita villaggi, monasteri, locande e rovine."],
	["Crescere", "Le vittorie danno esperienza: a ogni livello il capitano ha un punto da spendere in Comando, Tattica, Commercio, Carisma, Forza o Cavalcare. I compagni ingaggiati nelle locande portano doti uniche. Prendi una città per avere un feudo che rende."],
]

func _help() -> void:
	var box := Control.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(box)
	box.add_child(UI.dim())
	var p := UI.panel(Vector2(760, 0))
	var sc := ScrollContainer.new()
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
