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
	var col := UI.vbox(14)
	col.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	col.offset_left = 70
	col.offset_top = -260
	col.offset_bottom = 260
	col.offset_right = 520
	add_child(col)
	col.add_child(UI.label("CROSSROADS", 64, UI.BRASS))
	col.add_child(UI.label("CHRONICLES", 64, UI.BRASS))
	col.add_child(UI.label(L.t("Compagnie di ventura, battaglie a plotoni, regni che cambiano"), 20, UI.PARCH))
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 18)
	col.add_child(sp)
	if Game.has_save():
		col.add_child(UI.primary(L.t("Continua la campagna"), func():
			if Game.load_campaign():
				Game.goto("world"), 360))
		col.add_child(UI.button(L.t("Nuova campagna"), Game.new_campaign, 360))
	else:
		col.add_child(UI.primary(L.t("Nuova campagna"), Game.new_campaign, 360))
	col.add_child(UI.button(L.t("Battaglia rapida"), func(): Game.goto("quick"), 360))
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
	svc.stretch_shrink = clampi(Settings.pixel_scale + 1, 2, 6)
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
	cam.fov = 45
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
	cam.position = c + Vector3(sin(a) * 95.0, 42.0, cos(a) * 95.0)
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
	cam.fov = 45
	vp.add_child(cam)
	cam.current = true
