extends Control
## The lists: two fighters, a crowd behind the fence, one compass for the guard under the left
## thumb and one for the blows under the right. The rules are DuelSim; this shows and feeds them.

const FENCE := 9.4

var cfg: Dictionary
var sim: DuelSim
var acc := 0.0
var started := false
var paused := false
var slow := 0.0                 # seconds of slowed time left (a parry, the last blow)
var done_t := 0.0
var shake := 0.0
var cheer := 0.0

var svc: SubViewportContainer
var svp: SubViewport
var cam: Camera3D
var rigs: Array = []
var crowd: MultiMesh
var crowd_data: Array = []
var hud: Control
var atk: DuelRose
var guard: DuelRose
var keys := {}                  # name -> TouchKey
var fwd := false
var back := false
var floats: Array = []          # {pos, text, col, t, size}
var banner := ""
var banner_col := Color.WHITE
var banner_t := 0.0
var overlay: Control
var _cam_dir := Vector3(0, 0, -1)
var _bars := [[1.0, 1.0], [1.0, 1.0]]   # the red left behind by a blow, draining after it

func _ready() -> void:
	cfg = Game.pending_battle
	if cfg.is_empty():
		cfg = {"seed": 3, "style": "irruento", "level": 1, "fighters": [{"name": "Il Capitano"}, {"name": "Ruggero il Rosso", "weapon": "ascia"}]}
	sim = DuelSim.new()
	sim.setup(cfg)
	sim.event.connect(_on_event)
	_build_world()
	_build_hud()
	_place(1.0)
	if cfg.get("lesson", false):
		_begin()
		Lessons.duel(self)
	else:
		_intro()
	if not Settings.lean_battle:
		Sfx.music("battle")

# ---------------------------------------------------------------- the place
func _build_world() -> void:
	svc = SubViewportContainer.new()
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.stretch_shrink = PixelArt.shrink()
	svc.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)
	PixelArt.apply(svc)
	svp = SubViewport.new()
	Look.finish(svc, svp)
	svp.handle_input_locally = false
	svc.add_child(svp)
	var root := Node3D.new()
	svp.add_child(root)
	var hour := float(cfg.get("hour", 11.0))
	if hour < 6.5 or hour > 19.0:
		hour = 18.4                      # nobody fights blind: at night the lists are shown at dusk
	var weather := str(cfg.get("weather", "Sereno"))
	root.add_child(Look.environment(weather, false, hour))
	root.add_child(Look.sun(40.0, weather, hour))
	if weather in ["Pioggia", "Neve"]:
		var fx := Look.precipitation(weather, 18.0)
		fx.position = Vector3(0, 12, 0)
		root.add_child(fx)
	_ground(root)
	_ring(root)
	_crowd(root)
	_town(root)
	cam = Camera3D.new()
	cam.fov = 48.0
	cam.far = 900.0
	root.add_child(cam)
	cam.current = true
	var ours := DB.faction_color("player")
	var teams := [ours, BattleView._apart(Color(0.70, 0.18, 0.16), ours)]
	for i in 2:
		var d: Dictionary = cfg["fighters"][i]
		var m: DuelSim.Fighter = sim.f[i]
		var rig := FighterRig.new()
		rig.mirror = 1.0 if i == 0 else -1.0
		root.add_child(rig)
		var spec := {"weapon": m.weapon, "shield": m.shield, "helm": d.get("helm", "kettle" if i == 1 else ""),
			"armour": d.get("armour", "mail"), "team": teams[i], "accent": Color(0.92, 0.86, 0.7),
			"id": 0.3 if i == 0 else 0.1 + fmod(float(int(cfg.get("seed", 1)) % 97) * 0.113, 0.85),
			"female": d.get("female", false), "cloak": i == 0}
		var look: Dictionary = d.get("look", {})
		if not look.is_empty():
			spec["look"] = look
			spec["armour"] = ["cloth", "mail", "cloth", "plate"][int(look["armour"])]
			spec["accent"] = Aspetto.accent(look)
			spec["female"] = int(look["f"]) == 1
		rig.build(spec)
		rig.scale = Vector3.ONE * float(d.get("size", 1.0))
		rigs.append(rig)

func _ground(root: Node3D) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(600, 600)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/arena.gdshader")
	mat.set_shader_parameter("ring", FENCE)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	root.add_child(mi)

func _ring(root: Node3D) -> void:
	var st := Arch.begin()
	var n := 32
	for k in n:
		var a := TAU * k / n
		var b := TAU * (k + 1) / n
		Arch.fence(st, Vector3(cos(a), 0, sin(a)) * FENCE, Vector3(cos(b), 0, sin(b)) * FENCE)
	var colours := [Color(0.16, 0.30, 0.80), Color(0.70, 0.18, 0.16), Color(0.85, 0.68, 0.22), Color(0.2, 0.5, 0.28)]
	for k in 12:
		var a := TAU * (k + 0.5) / 12.0
		Arch.flag(st, Vector3(cos(a), 0, sin(a)) * (FENCE + 0.35), 1.7, colours[k % colours.size()])
	for k in 5:
		var a := TAU * (k + 0.2) / 5.0
		var p := Vector3(cos(a), 0, sin(a)) * 17.0
		Arch.tent(st, p, -a + PI * 0.5, colours[(k + 1) % colours.size()])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Arch.material()
	root.add_child(mi)

## the town came out to watch: they bob, and raise their arms when a blow lands
func _crowd(root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cfg.get("seed", 1))
	# townsfolk of every sort: hats, hoods and bare heads, gowns and jerkins
	var kinds := [["straw", Color(0.62, 0.52, 0.36)], ["hood", Figures.TEAM], ["", Figures.TEAM], ["cap", Figures.CLOTH], ["plumedhat", Figures.TEAM], ["kettle", Figures.TEAM]]
	var per := 9 if Settings.quality == 0 else 16
	for k in kinds.size():
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/soldier.gdshader")
		var cols := [[Color(0.58, 0.24, 0.18), Color(0.22, 0.38, 0.30)], [Color(0.66, 0.54, 0.28), Color(0.36, 0.28, 0.44)],
			[Color(0.2, 0.34, 0.58), Color(0.5, 0.32, 0.2)], [Color(0.72, 0.66, 0.52), Color(0.42, 0.5, 0.24)],
			[Color(0.46, 0.18, 0.4), Color(0.18, 0.42, 0.46)], [Color(0.7, 0.18, 0.16), Color(0.16, 0.3, 0.8)]]
		mat.set_shader_parameter("team0", cols[k][0])
		mat.set_shader_parameter("team1", cols[k][1])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = _spectator(kinds[k][0], kinds[k][1])
		mm.instance_count = per
		var data: Array = []
		for i in per:
			var a := TAU * (i + rng.randf() * 0.7 + float(k) / kinds.size()) / per
			var r := rng.randf_range(FENCE + 0.9, FENCE + 3.2)
			var p := Vector3(cos(a) * r, 0, sin(a) * r)
			var face := Basis(Vector3.UP, atan2(p.x, p.z))
			mm.set_instance_transform(i, Transform3D(face, p))
			mm.set_instance_color(i, Color.WHITE)
			var c := Color(rng.randf(), 0.05, 0.0, float(i % 2))
			mm.set_instance_custom_data(i, c)
			data.append(c)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		crowd_data.append([mm, data])

func _spectator(helm: String, coat: Color) -> ArrayMesh:
	var st := Figures._st()
	var guard_man := helm == "kettle"
	Figures.body(st, helm, Figures.MAIL if guard_man else Figures.CLOTH, false, guard_man, coat)
	Figures.right_arm(st, Vector3(0.28, 1.02, -0.18), Figures.CLOTH, coat)
	if guard_man:
		Figures.upright(st, 0.31, -0.22, 0.05, 1.9)
	return st.commit()

func _town(root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cfg.get("seed", 1)) + 5
	var st := Arch.begin()
	for k in 18:
		var a := TAU * k / 18.0 + rng.randf() * 0.2
		var r := rng.randf_range(25.0, 33.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if k == 4:
			Arch.church(st, p, -a - PI * 0.5, 1.6, false)
		elif k == 12:
			Arch.square_tower(st, p, 4.0, 11.0, Arch.C_STONE)
		else:
			Arch.house(st, p, -a - PI * 0.5, rng.randf_range(3.6, 5.4), rng.randf_range(3.2, 4.2), rng.randi_range(2, 3), rng)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Arch.material()
	root.add_child(mi)
	var mat := Flora.material()
	var oaks: Array = []
	var cypresses: Array = []
	for i in (40 if Settings.quality == 0 else 90):
		var a := rng.randf() * TAU
		var r := rng.randf_range(38.0, 80.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		(oaks if i % 3 else cypresses).append(p)
	Flora.scatter(root, Flora.oak(int(cfg.get("seed", 1)), 1), oaks, rng, 0.9, 1.5, mat)
	Flora.scatter(root, Flora.cypress(7, 1), cypresses, rng, 0.9, 1.3, mat)

# ---------------------------------------------------------------- the controls
func _build_hud() -> void:
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_hud)
	add_child(hud)
	guard = DuelRose.make(L.t("Guardia"), "shield", UI.BLUE)
	_corner(guard, Control.PRESET_BOTTOM_LEFT, Vector2(16, -288), Vector2(272, 272))
	guard.pressed.connect(func(d): sim.guard(0, d))
	guard.moved.connect(func(d): sim.guard(0, d))
	guard.released.connect(func(): sim.lower(0))
	atk = DuelRose.make(L.t("Colpisci"), "sword", UI.BRASS)
	_corner(atk, Control.PRESET_BOTTOM_RIGHT, Vector2(-288, -288), Vector2(272, 272))
	atk.pressed.connect(func(d): _blow(d))
	atk.moved.connect(func(d): _blow(d))
	var row := [["back", "retreat", L.t("Indietro")], ["fwd", "run", L.t("Avanti")], ["kick", "boot", L.t("Calcio")], ["dodge", "dodge", L.t("Schiva")]]
	for i in row.size():
		var k := TouchKey.make(row[i][1], row[i][2], Vector2(88, 88), true)
		_corner(k, Control.PRESET_CENTER_BOTTOM, Vector2(-206 + i * 108, -102), Vector2(88, 88))
		keys[row[i][0]] = k
	keys["back"].down.connect(func(): back = true)
	keys["back"].up.connect(func(): back = false)
	keys["fwd"].down.connect(func(): fwd = true)
	keys["fwd"].up.connect(func(): fwd = false)
	keys["kick"].down.connect(func(): sim.kick(0))
	keys["kick"].enabled = func() -> bool: return sim.f[0].wind >= 12.0
	keys["dodge"].down.connect(_dodge)
	keys["dodge"].enabled = func() -> bool: return sim.f[0].wind >= 20.0
	var stop := TouchKey.make("pause", "", Vector2(56, 56), true)
	_corner(stop, Control.PRESET_CENTER_TOP, Vector2(-28, 8), Vector2(56, 56))
	stop.down.connect(_pause)
	keys["pause"] = stop
	# on a computer the keys answer too, and say so on the buttons
	if not DisplayServer.is_touchscreen_available():
		guard.keycaps = ["W", "A", "D", "S"]
		atk.keycaps = ["↑", "←", "→", "↓"]
		keys["back"].keycap = "Q"
		keys["fwd"].keycap = "E"
		keys["kick"].keycap = L.t("Maiusc")
		keys["dodge"].keycap = L.t("Spazio")
	_controls(false)

# ---------------------------------------------------------------- the keyboard
## guard on WASD, blows on the arrows (hold for the heavy one), Q and E back and forward,
## Shift the kick, Space the dodge, Esc the pause; Enter or Space opens the fight
const GUARD_KEYS := {KEY_W: DuelSim.HIGH, KEY_A: DuelSim.LEFT, KEY_D: DuelSim.RIGHT, KEY_S: DuelSim.THRUST}
const BLOW_KEYS := {KEY_UP: DuelSim.HIGH, KEY_LEFT: DuelSim.LEFT, KEY_RIGHT: DuelSim.RIGHT, KEY_DOWN: DuelSim.THRUST}
const ACT_KEYS := {KEY_Q: "back", KEY_E: "fwd", KEY_SHIFT: "kick", KEY_SPACE: "dodge"}

func _input(e: InputEvent) -> void:
	if not (e is InputEventKey) or (e as InputEventKey).echo:
		return
	var ev := e as InputEventKey
	var k := int(ev.physical_keycode)
	if not started:
		if ev.pressed and overlay != null and not sim.over and k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_begin()
			get_viewport().set_input_as_handled()
		return
	if ev.pressed and (k == KEY_ESCAPE or k == KEY_P):
		if paused:
			paused = false
			_close_card()
		elif not sim.over:
			keys["pause"].press_key(true)
			keys["pause"].press_key(false)
		get_viewport().set_input_as_handled()
		return
	var live := not paused and not sim.over
	if GUARD_KEYS.has(k):
		if not ev.pressed:
			guard.key_up(GUARD_KEYS[k])
		elif live:
			guard.key_down(GUARD_KEYS[k])
	elif BLOW_KEYS.has(k):
		if not ev.pressed:
			atk.key_up(BLOW_KEYS[k])
		elif live:
			atk.key_down(BLOW_KEYS[k])
	elif ACT_KEYS.has(k):
		var key: TouchKey = keys[ACT_KEYS[k]]
		# a key that was held when the pause came must still be let go
		if not ev.pressed or live:
			key.press_key(ev.pressed)
	else:
		return
	get_viewport().set_input_as_handled()

## the lines of the keyboard, for the card before the fight and for the pause
func _key_lines(v: VBoxContainer) -> void:
	if DisplayServer.is_touchscreen_available():
		return
	var h := UI.hbox(12)
	h.add_child(UI.engraved("scroll", 28.0))
	var w := UI.wrap(L.t("Da tastiera: WASD per la guardia, frecce per colpire (tieni premuto per il colpo pesante), Q ed E per indietreggiare e avanzare, Maiusc per il calcio, Spazio per schivare, Esc per la pausa."), 17, UI.MUTED)
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(w)
	v.add_child(h)

func _corner(c: Control, preset: int, at: Vector2, size_: Vector2) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = at.x
	c.offset_top = at.y
	c.offset_right = at.x + size_.x
	c.offset_bottom = at.y + size_.y
	add_child(c)

func _controls(on: bool) -> void:
	for c in [guard, atk] + keys.values():
		c.visible = on

func _blow(d: int) -> void:
	if not sim.attack(0, d) and sim.f[0].wind < 6.0:
		_say(L.t("Senza fiato!"), UI.MUTED)

func _dodge() -> void:
	var me: DuelSim.Fighter = sim.f[0]
	var to: Vector2 = (sim.f[1].pos - me.pos).normalized()
	var side := Vector2(-to.y, to.x)
	# away from the blow: backwards, or aside when the fence is close behind
	var way := -to
	if me.pos.length() > DuelSim.RADIUS - 1.4:
		way = side if me.pos.dot(side) < 0.0 else -side
	sim.dodge(0, way)

# ---------------------------------------------------------------- before, during, after
func _card(width: float) -> VBoxContainer:
	if overlay:
		overlay.queue_free()
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	overlay.add_child(UI.dim())
	var holder := CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(holder)
	var card := UI.panel(Vector2(width, 0))
	holder.add_child(card)
	var v := UI.vbox(10)
	card.add_child(v)
	return v

func _close_card() -> void:
	if overlay:
		overlay.queue_free()
		overlay = null

func _intro() -> void:
	var me: DuelSim.Fighter = sim.f[0]
	var him: DuelSim.Fighter = sim.f[1]
	var st: Dictionary = DuelSim.STYLES[sim.style]
	var v := _card(760)
	v.add_child(UI.label(L.t(str(cfg.get("title", "Duello"))), 18, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(him.name, 34, UI.BRASS, HORIZONTAL_ALIGNMENT_CENTER))
	var rank: String = ["Principiante", "Soldato", "Veterano", "Campione"][sim.level]
	v.add_child(UI.label("%s  ·  %s  ·  %s" % [L.t(st["name"]), L.t(rank), _arms(him)], 19, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.wrap(L.t(st["desc"]), 18, UI.PARCH))
	for line in [["shield", "Guardia (pollice sinistro): copriti dal lato da cui arriva il colpo. All'ultimo istante è una parata: l'altro barcolla."],
			["sword", "Colpisci (pollice destro): tocca per un fendente, tieni per un colpo pesante, scivola su un altro lato per fintare."],
			["boot", "Il calcio apre chi si copre; la schivata salva dai colpi pesanti. Tutto costa fiato."]]:
		var h := UI.hbox(12)
		h.add_child(UI.engraved(line[0], 28.0))
		var w := UI.wrap(L.t(line[1]), 17, UI.MUTED)
		w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(w)
		v.add_child(h)
	_key_lines(v)
	v.add_child(UI.label(L.t("Le tue armi: %s") % _arms(me), 17, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
	var go := UI.primary(L.t("In guardia!"), _begin, 300.0, 60.0)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(go)

func _arms(m: DuelSim.Fighter) -> String:
	var s: String = L.t(m.w["name"])
	return L.t("%s e scudo") % s if m.shield else s

func _begin() -> void:
	_close_card()
	started = true
	_controls(true)
	Sfx.play("horn", 0.8)
	_say(L.t("Combattete!"), UI.BRASS)

func _pause() -> void:
	if not started or sim.over:
		return
	paused = true
	guard.let_go()
	atk.let_go()
	var v := _card(420)
	v.add_child(UI.label(L.t("Pausa"), 28, UI.BRASS, HORIZONTAL_ALIGNMENT_CENTER))
	_key_lines(v)
	v.add_child(UI.primary(L.t("Riprendi"), func():
		paused = false
		_close_card()))
	v.add_child(UI.button(L.t("Arrenditi"), func():
		_close_card()
		paused = false
		sim.over = true
		sim.winner = 1
		sim.f[0].state = DuelSim.S.DOWN
		_on_event("over", {"winner": 1})))

func _finish() -> void:
	_controls(false)
	var res := sim.results()
	var won := sim.winner == 0
	var v := _card(520)
	v.add_child(UI.label(L.t("Vittoria!") if won else L.t("Sconfitta"), 40, UI.BRASS if won else UI.RED, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(L.t("%s è a terra.") % (sim.f[1].name if won else sim.f[0].name), 19, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
	for row in [["sword", L.t("Colpi a segno: %d") % res["hits"][0]], ["shield", L.t("Parate perfette: %d") % res["parries"][0]],
			["hourglass", L.t("Durata: %d secondi") % int(res["ticks"] * DuelSim.DT)]]:
		var h := UI.hbox(12)
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_child(UI.engraved(row[0], 24.0))
		h.add_child(UI.label(row[1], 19))
		v.add_child(h)
	var b := UI.primary(L.t("Continua"), func(): Game.battle_finished(res), 260.0, 60.0)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(b)

func _say(text: String, col: Color) -> void:
	banner = text
	banner_col = col
	banner_t = 1.2

func _float(i: int, text: String, col: Color, size_ := 30) -> void:
	floats.append({"pos": rigs[i].position + Vector3(randf_range(-0.25, 0.25), 1.75, 0), "text": text, "col": col, "t": 1.0, "size": size_})

func _on_event(kind: String, d: Dictionary) -> void:
	match kind:
		"strike":
			Sfx.play("whoosh", 0.6 if not d["heavy"] else 0.9)
		"block":
			Sfx.play("clash", 0.8)
			_sparks(d["i"], 10)
			shake = maxf(shake, 0.08)
		"parry":
			Sfx.play("clang")
			_sparks(d["i"], 36)
			shake = maxf(shake, 0.14)
			if d["i"] == 0:
				slow = 0.45
				cheer = 1.0
				_say(L.t("Parata perfetta! Colpisci ora!"), UI.BRASS)
			else:
				_say(L.t("Ti ha parato!"), UI.RED)
		"break":
			Sfx.play("boom", 0.7)
			_sparks(d["i"], 24)
			shake = maxf(shake, 0.22)
			_say(L.t("Guardia spezzata!"), UI.RED if d["i"] == 0 else UI.BRASS)
		"evade":
			if d["i"] == 0:
				_say(L.t("Schivato!"), UI.BLUE)
		"hit":
			var i: int = d["i"]
			Sfx.play("boom" if d["heavy"] else "clash", 0.9 if d["heavy"] else 0.6)
			rigs[i].hurt()
			_float(i, str(d["dmg"]), UI.RED.lightened(0.25) if i == 0 else UI.PARCH, 40 if d["heavy"] else 28)
			shake = maxf(shake, 0.3 if d["heavy"] else 0.14)
			cheer = maxf(cheer, 1.0 if d["heavy"] else 0.6)
			if d["heavy"] and Settings.has_method("buzz"):
				Settings.buzz(60)
		"over":
			slow = 1.1
			done_t = 2.2
			cheer = 1.6
			Sfx.play("horn", 1.0)
			guard.let_go()
			atk.let_go()

func _sparks(i: int, n: int) -> void:
	var fx := CPUParticles3D.new()
	fx.amount = n
	fx.one_shot = true
	fx.explosiveness = 1.0
	fx.lifetime = 0.35
	fx.direction = Vector3(0, 0.4, 0)
	fx.spread = 180.0
	fx.gravity = Vector3(0, -9.0, 0)
	fx.initial_velocity_min = 2.0
	fx.initial_velocity_max = 5.5
	var q := BoxMesh.new()
	q.size = Vector3(0.025, 0.025, 0.09)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.85, 0.35)
	q.material = m
	fx.mesh = q
	var a: Vector3 = rigs[i].position
	var b: Vector3 = rigs[1 - i].position
	fx.position = a.lerp(b, 0.34) + Vector3(0, 1.35, 0)
	rigs[0].get_parent().add_child(fx)
	fx.emitting = true
	get_tree().create_timer(0.8).timeout.connect(fx.queue_free)

# ---------------------------------------------------------------- every frame
func _process(delta: float) -> void:
	var scale_t := 1.0
	if slow > 0.0:
		slow -= delta
		scale_t = 0.35
	if started and not paused:
		if not sim.over:
			_feet()
			if atk.held > 0.2 and atk.dir >= 0 and sim.f[0].state == DuelSim.S.WINDUP and not sim.f[0].heavy:
				sim.attack(0, atk.dir, true)
			if guard.dir >= 0 and sim.can_act(0):
				sim.guard(0, guard.dir)
			acc += minf(delta, 0.1) * scale_t
			while acc >= DuelSim.DT:
				acc -= DuelSim.DT
				sim.step()
		elif done_t > 0.0:
			done_t -= delta
			if done_t <= 0.0:
				_finish()
	var anim := 0.0 if paused else delta * scale_t
	_place(anim, delta)
	_crowd_move(delta)
	for fl in floats:
		fl["t"] -= delta * 1.1
		fl["pos"] += Vector3(0, delta * 0.7, 0)
	floats = floats.filter(func(x): return x["t"] > 0.0)
	banner_t = maxf(0.0, banner_t - delta)
	for i in 2:
		var m: DuelSim.Fighter = sim.f[i]
		var life := m.hp / m.hp_max
		_bars[i][0] = life
		_bars[i][1] = maxf(life, move_toward(_bars[i][1], life, delta * 0.35))
	hud.queue_redraw()

func _feet() -> void:
	var me: DuelSim.Fighter = sim.f[0]
	var gap := me.pos.distance_to(sim.f[1].pos)
	var to: Vector2 = (sim.f[1].pos - me.pos).normalized()
	var step := Vector2.ZERO
	if back:
		step = -to
	elif fwd:
		step = to
	elif gap > float(me.w["reach"]) * 0.92:
		step = to * 0.75                 # left to himself he keeps his own measure
	sim.step_toward(0, step)

func _place(anim: float, real := 0.016) -> void:
	for i in 2:
		var m: DuelSim.Fighter = sim.f[i]
		var rig: FighterRig = rigs[i]
		rig.position = Vector3(m.pos.x, 0, m.pos.y)
		rig.rotation.y = atan2(-m.face.x, -m.face.y)
		if anim > 0.0:
			rig.follow(m, anim, acc / DuelSim.DT)
	# over the captain's right shoulder, turning with the fight
	var a: Vector3 = rigs[0].position
	var b: Vector3 = rigs[1].position
	var dir := b - a
	if dir.length() > 0.2 and not sim.over:
		_cam_dir = _cam_dir.slerp(dir.normalized(), 1.0 - exp(-4.0 * real)).normalized()
	var right := _cam_dir.cross(Vector3.UP).normalized()
	var want := a - _cam_dir * 2.35 + right * 2.2 + Vector3(0, 2.6, 0)
	var aim := a.lerp(b, 0.6) + Vector3(0, 0.86, 0)
	if sim.over:
		want = a.lerp(b, 0.5) + right * 4.2 - _cam_dir * 1.2 + Vector3(0, 1.9, 0)
		aim = a.lerp(b, 0.5) + Vector3(0, 0.8, 0)
	cam.position = want if real <= 0.0 or not started else cam.position.lerp(want, 1.0 - exp(-7.0 * real))
	cam.look_at(aim, Vector3.UP)
	shake = move_toward(shake, 0.0, real * 1.2)
	cam.h_offset = randf_range(-1.0, 1.0) * shake * 0.2
	cam.v_offset = randf_range(-1.0, 1.0) * shake * 0.2

func _crowd_move(delta: float) -> void:
	var was := cheer
	cheer = maxf(0.0, cheer - delta * 0.9)
	if was <= 0.0:
		return
	for entry in crowd_data:
		var mm: MultiMesh = entry[0]
		var data: Array = entry[1]
		for i in data.size():
			var c: Color = data[i]
			var keen := clampf(cheer * (0.6 + c.r * 0.8), 0.0, 1.0)
			mm.set_instance_custom_data(i, Color(c.r, 0.05 + keen * 1.1, keen * 0.7, c.a))

# ---------------------------------------------------------------- the painted layer
func _screen_of(p: Vector3) -> Vector2:
	return PixelArt.to_screen(svc, cam.unproject_position(p))

func _draw_hud() -> void:
	var f := get_theme_default_font()
	var w := hud.size.x
	for i in 2:
		var m: DuelSim.Fighter = sim.f[i]
		var bw := minf(430.0, w * 0.5 - 80.0)
		var x := 20.0 if i == 0 else w - 20.0 - bw
		var al := HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		var sub: String = m.name if i == 0 else "%s · %s" % [m.name, L.t(DuelSim.STYLES[sim.style]["name"])]
		hud.draw_string_outline(f, Vector2(x, 28), sub, al, bw, 21, 7, Color(0, 0, 0, 0.85))
		hud.draw_string(f, Vector2(x, 28), sub, al, bw, 21, UI.PARCH)
		_bar(x, 38.0, bw, 18.0, _bars[i][0], _bars[i][1], UI.RED.lightened(0.08), i == 1)
		_bar(x, 62.0, bw * 0.78 if i == 0 else bw * 0.78, 10.0, m.wind / 100.0, m.wind / 100.0, UI.GREEN.lightened(0.15), i == 1, bw * 0.22 if i == 1 else 0.0)
	if started and not sim.over:
		_draw_compass()
	for fl in floats:
		var p: Vector2 = _screen_of(fl["pos"])
		var col: Color = fl["col"]
		col.a = clampf(fl["t"] * 2.0, 0.0, 1.0)
		hud.draw_string_outline(f, p + Vector2(-60, 0), fl["text"], HORIZONTAL_ALIGNMENT_CENTER, 120, fl["size"], 8, Color(0, 0, 0, col.a * 0.9))
		hud.draw_string(f, p + Vector2(-60, 0), fl["text"], HORIZONTAL_ALIGNMENT_CENTER, 120, fl["size"], col)
	if banner_t > 0.0 and overlay == null:
		var col := banner_col
		col.a = clampf(banner_t * 3.0, 0.0, 1.0)
		var s := 34 + int(10.0 * clampf((banner_t - 1.0) * 5.0, 0.0, 1.0))
		hud.draw_string_outline(f, Vector2(0, 124), banner, HORIZONTAL_ALIGNMENT_CENTER, w, s, 12, Color(0, 0, 0, col.a * 0.9))
		hud.draw_string(f, Vector2(0, 124), banner, HORIZONTAL_ALIGNMENT_CENTER, w, s, col)

func _bar(x: float, y: float, w: float, h: float, now: float, trail: float, col: Color, from_right: bool, shift := 0.0) -> void:
	x += shift
	hud.draw_rect(Rect2(x - 3, y - 3, w + 6, h + 6), Color(0, 0, 0, 0.7))
	var t := w * clampf(trail, 0.0, 1.0)
	var n := w * clampf(now, 0.0, 1.0)
	hud.draw_rect(Rect2(x + (w - t if from_right else 0.0), y, t, h), Color(1.0, 0.85, 0.5, 0.75))
	hud.draw_rect(Rect2(x + (w - n if from_right else 0.0), y, n, h), col)
	hud.draw_rect(Rect2(x - 3, y - 3, w + 6, h + 6), UI.BRASS_D, false, 2.0)

## the four sides around the opponent: red is coming at you, blue is your guard, gold your blow
func _draw_compass() -> void:
	var me: DuelSim.Fighter = sim.f[0]
	var him: DuelSim.Fighter = sim.f[1]
	var mid := _screen_of(rigs[1].position + Vector3(0, 1.15, 0))
	var mids := [-PI * 0.5, PI, 0.0, PI * 0.5]
	var r := 108.0
	for d in 4:
		hud.draw_arc(mid, r, mids[d] - 0.55, mids[d] + 0.55, 20, Color(0, 0, 0, 0.28), 7.0, true)
	if me.state == DuelSim.S.BLOCK:
		hud.draw_arc(mid, r - 13.0, mids[me.dir] - 0.62, mids[me.dir] + 0.62, 24, UI.BLUE, 9.0, true)
	elif me.state == DuelSim.S.WINDUP:
		var p := 1.0 - float(me.t) / float(maxi(1, me.length))
		hud.draw_arc(mid, r + 13.0, mids[me.dir] - 0.55 * p, mids[me.dir] + 0.55 * p, 24, Color(1.0, 0.9, 0.55) if not me.heavy else Color(1.0, 0.62, 0.2), 6.0 if not me.heavy else 10.0, true)
	if him.state == DuelSim.S.WINDUP:
		var p := 1.0 - (float(him.t) - acc / DuelSim.DT) / float(maxi(1, him.length))
		p = clampf(p, 0.0, 1.0)
		var now: bool = him.t <= DuelSim.PARRY_WINDOW and sim.level < 3 and not him.heavy
		var col := Color(1.0, 0.97, 0.75) if now else (Color(1.0, 0.55, 0.12) if him.heavy else Color(0.95, 0.22, 0.16))
		var wide := 16.0 if him.heavy else 11.0
		var a: float = mids[him.dir]
		hud.draw_arc(mid, r, a - 0.62, a + 0.62, 28, Color(col, 0.35), wide, true)
		hud.draw_arc(mid, r, a - 0.62 * p, a + 0.62 * p, 28, col, wide, true)
		var tip := mid + Vector2.from_angle(a) * (r + 12.0)
		var out := mid + Vector2.from_angle(a) * (r + 38.0)
		var across := Vector2.from_angle(a + PI * 0.5) * 16.0
		hud.draw_colored_polygon(PackedVector2Array([tip, out + across, out - across]), col)
	elif him.state == DuelSim.S.BLOCK:
		hud.draw_arc(mid, r + 2.0, mids[him.dir] - 0.4, mids[him.dir] + 0.4, 18, Color(0.85, 0.85, 0.9, 0.85), 5.0, true)
	elif him.state == DuelSim.S.STAGGER:
		var f := get_theme_default_font()
		hud.draw_string_outline(f, mid + Vector2(-100, r + 34), L.t("Scoperto!"), HORIZONTAL_ALIGNMENT_CENTER, 200, 24, 8, Color(0, 0, 0, 0.85))
		hud.draw_string(f, mid + Vector2(-100, r + 34), L.t("Scoperto!"), HORIZONTAL_ALIGNMENT_CENTER, 200, 24, UI.BRASS)
