extends Control
## Battle screen: the 3D field, general's camera, platoon cards, orders, and the captain in person.
## Gestures: tap a platoon = select; tap ground = move; drag with a selection = draw the battle line
## (length = width of the front, facing = forward); tap an enemy = attack; one finger with nothing
## selected = pan; two fingers = pan, pinch to zoom, twist to rotate.

var sim: BattleSim
var cfg: Dictionary
var view: BattleView
var svc: SubViewportContainer
var svp: SubViewport
var cam: Camera3D
var acc := 0.0
var speed := 1.0
var paused := false

# camera rig
var pivot := Vector3(120, 0, 200)
var yaw := 0.0
var dist := 70.0
var intro := 1.0           # < 1 while the camera sweeps in at the start (a touch hurries it)
var intro_speed := 0.3
const DIST_MIN := 14.0
const DIST_MAX := 240.0

# input
var touches := {}
var drag_start := Vector2.ZERO
var drag_world := Vector2.ZERO
var dragging := false
var drag_mode := ""          # pan | line | move
var press_time := 0
var pinch0 := 0.0
var twist0 := 0.0
var sel: Array = []          # selected regiment ids (side 0)
var run_mode := false

# hud
var hud: Control
var cards_box: HBoxContainer
var cards: Array = []
var top_time: Label
var top_msg: Label
var balance: Control
var start_btn: Button
var fan: Control
var fan_open := false
var cap_btn: Control
var joy: Control
var joy_center := Vector2.ZERO
var joy_vec := Vector2.ZERO
var joy_touch := -1
var direct_box: Control
var end_panel: Control
var speed_btn: Button
var pause_btn: Button
var toast: Label
var toast_t := 0.0
var clash_t := 0.0
var tags: Control
var tag_pos := {}        # reg id -> screen position of its tag
var cmd_bar: CommandBar
var pad: CaptainPad
var foe_box: Control
var foe_desc: Label
var said := {}           # event kind -> tick of the last notice, so sieges do not flood the screen

func _ready() -> void:
	theme = UI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Settings.crumb("battaglia: apertura, renderer %s, gpu %s, qualità %d, figure max %d" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name(), Settings.quality, Settings.max_per_side])
	cfg = Game.pending_battle
	sim = BattleSim.new()
	sim.setup(cfg)
	Settings.crumb("simulazione pronta: %d figure, meteo %s, assedio %s" % [sim.n, sim.weather, str(sim.siege)])
	sim.event.connect(_on_event)
	_build_world()
	Settings.crumb("mondo 3D costruito")
	_build_hud()
	Settings.crumb("interfaccia costruita")
	RenderingServer.frame_post_draw.connect(_frame_drawn)
	RenderingServer.frame_pre_draw.connect(_frame_start)
	pivot = Vector3(sim.W * 0.5, 0, sim.H - 46)
	yaw = 0.0
	dist = 105.0
	if sim.siege and sim.def_side == 0:
		# from inside the town, looking out over our own walls
		pivot = Vector3(sim.W * 0.5, 0, sim.wall_y + 10.0)
		dist = 92.0
	# tools that take pictures start straight at the general's view
	if OS.get_cmdline_user_args().is_empty():
		intro = 0.0
	_cam_update()
	if not Settings.lean_battle:
		Sfx.music("battle")
		_toast(L.t("In guardia!"))
	if cfg.get("lesson", false):
		Lessons.battle(self)

func _exit_tree() -> void:
	Sfx.music("")
	if RenderingServer.frame_post_draw.is_connected(_frame_drawn):
		RenderingServer.frame_post_draw.disconnect(_frame_drawn)
	if RenderingServer.frame_pre_draw.is_connected(_frame_start):
		RenderingServer.frame_pre_draw.disconnect(_frame_start)

# ---------------------------------------------------------------- world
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
	view = BattleView.new()
	view.hour = float(cfg.get("hour", -1.0))
	view.hero_look = cfg.get("hero_look", {})
	svp.add_child(view)
	view.build(sim)
	cam = Camera3D.new()
	cam.fov = 40.0
	cam.far = 1500.0
	svp.add_child(cam)
	cam.current = true

func _cam_update() -> void:
	if sim.direct and sim.captain_reg[0] >= 0 and not sim.captain_dead[0]:
		var c: Regiment = sim.regs[sim.captain_reg[0]]
		var i := c.members[0]
		var p := view.world(lerpf(view.px[i], sim.sx[i], acc / BattleSim.DT), lerpf(view.py[i], sim.sy[i], acc / BattleSim.DT))
		pivot = pivot.lerp(p, 0.25)
		var hd := Vector2(sim.sfx[i], sim.sfy[i])
		if joy_vec.length() > 0.2:
			var want := atan2(hd.x, hd.y)
			yaw = lerp_angle(yaw, want, 0.04)
		dist = lerpf(dist, 26.0, 0.1)
	pivot.x = clampf(pivot.x, -20, sim.W + 20)
	pivot.z = clampf(pivot.z, -20, sim.H + 20)
	pivot.y = sim.terrain.height(clampf(pivot.x, 0, sim.W), clampf(pivot.z, 0, sim.H))
	# close in, the eye comes down among the men and the sky opens; far out, it looks down like a general
	# the opening: from among the men, with the hills behind, up to the general's view
	var e := smoothstep(0.0, 1.0, intro)
	var d := lerpf(24.0, dist, e)
	var turn := yaw + (1.0 - e) * 0.8
	var k := clampf((d - DIST_MIN) / (DIST_MAX - DIST_MIN), 0.0, 1.0)
	var pitch := deg_to_rad(lerpf(11.0, 56.0, pow(k, 0.66)))
	var off := Vector3(sin(turn) * cos(pitch), sin(pitch), cos(turn) * cos(pitch)) * d
	cam.position = pivot + off + Vector3(0, 2.0, 0)
	var gh := sim.terrain.height(clampf(cam.position.x, 0, sim.W), clampf(cam.position.z, 0, sim.H))
	if cam.position.y < gh + 3.0:
		cam.position.y = gh + 3.0
	var aim := pivot + Vector3(0, 1.5 + 2.6 * (1.0 - smoothstep(0.0, 0.3, k)), 0)
	cam.look_at(aim, Vector3.UP)
	# stones landing and walls coming down are felt
	var jolt := view.shake * view.shake * 0.5
	var t := Time.get_ticks_msec() * 0.001
	cam.h_offset = sin(t * 61.0) * jolt
	cam.v_offset = cos(t * 47.0) * jolt
	view.eye = cam.position
	view.follow(pivot, d, turn)
	PixelArt.snap(cam, svc, cam.position.distance_to(aim))

# ---------------------------------------------------------------- loop
var trace_t := 0.0
var frames_drawn := 0

func _frame_start() -> void:
	Settings.stage("il telefono sta disegnando")

func _frame_drawn() -> void:
	frames_drawn += 1
	Settings.stage("fotogramma disegnato (%d)" % frames_drawn)
	if frames_drawn <= 3 or frames_drawn == 30 or frames_drawn == 120:
		Settings.crumb("fotogramma %d disegnato" % frames_drawn)

## a line a second in user://battle_trace.txt (opened and closed each time, so it survives a hard crash)
func _trace(delta: float) -> void:
	trace_t -= delta
	if trace_t > 0.0:
		return
	trace_t = 1.0
	var down := 0
	var fight := 0
	for i in sim.n:
		if sim.sst[i] == 1:
			down += 1
		elif sim.sst[i] == 0 and sim.tick - sim.satk[i] < 10:
			fight += 1
	var line := "t=%.1f %s fps=%d mem=%dMB caduti=%d mischia=%d frecce=%d polvere=%d vista=%d%s%s\n" % [sim.tick * BattleSim.DT, sim.phase, Engine.get_frames_per_second(),
		OS.get_static_memory_usage() / 1048576, down, fight, view.arrows_used, view.fx_used, int(dist), " capitano" if sim.direct else "", " essenziale" if Settings.lean_battle else ""]
	var f := FileAccess.open("user://battle_trace.txt", FileAccess.READ_WRITE if FileAccess.file_exists("user://battle_trace.txt") else FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_string(line)
		f.close()

func _input(e: InputEvent) -> void:
	if intro < 1.0 and ((e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed)):
		intro_speed = 2.5

func _process(delta: float) -> void:
	Settings.stage("inizio del fotogramma")
	_trace(delta)
	if sim.phase == "battle" and not paused:
		acc += delta * speed * Settings.battle_speed
		var steps := 0
		while acc >= BattleSim.DT and steps < 4:
			view.snapshot()
			if sim.direct:
				sim.direct_dir = _joy_field()
			Settings.stage("simulazione, turno %d" % sim.tick)
			sim.step(1)
			acc -= BattleSim.DT
			steps += 1
			Settings.stage("suoni della mischia")
			_battle_sounds()
		if steps == 4:
			acc = 0.0
	view.selected = {}
	for id in sel:
		view.selected[id] = true
	Settings.stage("figure 3D")
	view.update(clampf(acc / BattleSim.DT, 0.0, 1.0))
	Settings.stage("camera")
	intro = minf(1.0, intro + delta * intro_speed)
	_cam_update()
	Settings.stage("interfaccia")
	_hud_update(delta)
	Settings.stage("fine del codice, ora disegna il telefono")

func _joy_field() -> Vector2:
	if joy_vec.length() < 0.15:
		return Vector2.ZERO
	# joystick is relative to the camera
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var rt := Vector2(cos(yaw), -sin(yaw))
	return (rt * joy_vec.x - fwd * joy_vec.y).limit_length(1.0)

func _battle_sounds() -> void:
	clash_t -= BattleSim.DT
	if clash_t > 0.0:
		return
	var near := 0
	var p := Vector2(pivot.x, pivot.z)
	for i in range(0, sim.n, 3):
		if sim.sst[i] == 0 and sim.satk[i] == sim.tick and sim.regs[sim.sreg[i]].kind() != "archer":
			if absf(sim.sx[i] - p.x) < dist and absf(sim.sy[i] - p.y) < dist:
				near += 1
	if near > 0:
		Sfx.play("clash", clampf(near / 6.0, 0.25, 1.0) * clampf(60.0 / dist, 0.3, 1.0))
		clash_t = 0.12

var first_events := {}

## a notice at most once every few seconds for the same kind of thing
func _say(kind: String, text: String, every := 60) -> void:
	if sim.tick - int(said.get(kind, -1000)) >= every:
		said[kind] = sim.tick
		_toast(text)

func _on_event(kind: String, d: Dictionary) -> void:
	if not first_events.has(kind):
		first_events[kind] = true
		Settings.crumb("primo evento: " + kind)
	var ours := sim.siege and sim.def_side == 0   # the walls are ours
	match kind:
		"volley":
			if sim.regs[d["reg"]].pos.distance_to(Vector2(pivot.x, pivot.z)) < dist * 1.5:
				Sfx.play("volley", 0.6)
		"charge":
			if sim.regs[d["reg"]].side == 0:
				Sfx.play("horn", 0.7)
		"rout":
			var r: Regiment = sim.regs[d["reg"]]
			_toast(L.t("In rotta: ") + L.unit_name(r.type) + (L.t(" (nemici)") if r.side == 1 else ""))
		"rally":
			_toast(L.t("Si riorganizzano: ") + L.unit_name(sim.regs[d["reg"]].type))
		"ability":
			if d["side"] == 1:
				var r: Regiment = sim.regs[d["reg"]]
				_say("ability", L.t("Il nemico: ") + L.t(DB.ABILITIES[d["ab"]]["name"]) + "  (" + L.unit_name(r.type) + ")", 40)
		"captain_down":
			_toast(L.t("Il capitano è caduto!") if d["side"] == 0 else L.t("Il condottiero nemico è caduto!"))
			if d["side"] == 0 and sim.direct:
				_set_direct(false)
		"cry":
			Sfx.play("horn", 1.0)
		"gate":
			_toast(L.t("La nostra porta è sfondata!") if ours else L.t("La porta è sfondata!"))
			Sfx.play("drum", 1.0)
		"breach":
			_toast(L.t("Le nostre mura crollano: c'è una breccia!") if ours else L.t("Le mura crollano: c'è una breccia!"))
			Sfx.play("boom", 1.0)
		"ladder":
			_say("ladder", L.t("Scale alle nostre mura!") if ours else L.t("Le scale sono alle mura!"), 90)
		"ladder_down":
			_say("ladder_down", L.t("Una scala è stata rovesciata"), 60)
		"tower":
			_toast(L.t("La torre d'assedio ha calato il ponte!"))
			Sfx.play("drum", 0.9)
		"ram":
			Sfx.play("boom", 0.6)
		"engine_fire":
			var r: Regiment = sim.regs[d["reg"]]
			if r.pos.distance_to(Vector2(pivot.x, pivot.z)) < dist * 1.8:
				Sfx.play("volley" if d["machine"] == "ballista" else "whoosh", 0.7)
		"engine_lost":
			_toast((L.t("Distrutta: ") if d["side"] == 1 else L.t("Abbiamo perso: ")) + L.unit_name(d["machine"]))
			Sfx.play("boom", 0.9)
		"sortie":
			_toast(L.t("Porta aperta: fuori per la sortita!") if d["open"] else L.t("Porta richiusa"))
			Sfx.play("drum", 0.7)
		"oil":
			_toast(L.t("Olio bollente sulla porta!"))
			Sfx.play("volley", 1.0)
		"swing":
			Sfx.play("whoosh", 0.55 if not d["heavy"] else 0.85)
		"swing_hit":
			if int(d["hits"]) > 0:
				Sfx.play("clash", 0.9)
				if d["heavy"]:
					view.shake = maxf(view.shake, 0.35)
		"parry":
			Sfx.play("clang", 1.0)
			_say("parry", L.t("Parata!"), 15)
		"over":
			_show_end()

# ---------------------------------------------------------------- hud
func _build_hud() -> void:
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.gui_input.connect(_on_field_input)
	add_child(hud)
	tags = Control.new()
	tags.set_anchors_preset(Control.PRESET_FULL_RECT)
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tags.draw.connect(_draw_tags)
	hud.add_child(tags)
	# top bar
	var top := UI.hbox(8)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 12; top.offset_right = -12; top.offset_top = 10
	hud.add_child(top)
	balance = Control.new()
	balance.custom_minimum_size = Vector2(260, 22)
	balance.draw.connect(_draw_balance)
	balance.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(balance)
	top_time = UI.label("", 22)
	top_time.custom_minimum_size = Vector2(80, 0)
	top_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(top_time)
	top_msg = UI.label("", 20, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER)
	top_msg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(top_msg)
	pause_btn = UI.icon_button("pause", _toggle_pause, 52)
	top.add_child(pause_btn)
	speed_btn = UI.button("x1", _cycle_speed, 64, 52)
	top.add_child(speed_btn)
	top.add_child(UI.icon_button("x", _ask_quit, 52))
	# toast
	toast = UI.label("", 24, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER)
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.offset_top = 70
	toast.offset_left = -300; toast.offset_right = 300
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(toast)
	# bottom: cards between two medallions
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	scroll.offset_left = 128; scroll.offset_right = -128
	scroll.offset_top = -118; scroll.offset_bottom = -6
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hud.add_child(scroll)
	cards_box = UI.hbox(6)
	scroll.add_child(cards_box)
	_add_card(-1)
	for g in [-2, -3, -4]:
		_add_card(g)
	for r in sim.regs:
		if r.side == 0 and not r.captain and not r.ally:
			_add_card(r.id)
	# medallions
	var ord := _medallion("flag", L.t("Ordini"), _toggle_fan)
	ord.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ord.position = Vector2(14, -122)
	ord.offset_left = 14; ord.offset_top = -124; ord.offset_right = 124; ord.offset_bottom = -14
	hud.add_child(ord)
	cap_btn = _medallion("captain", L.t("Capitano"), func(): _set_direct(not sim.direct))
	cap_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cap_btn.offset_left = -124; cap_btn.offset_top = -124; cap_btn.offset_right = -14; cap_btn.offset_bottom = -14
	hud.add_child(cap_btn)
	if sim.captain_reg[0] < 0:
		cap_btn.visible = false
	if not view.hero_look.is_empty():
		# his own face on the button that puts you in his saddle
		cap_btn.get_child(0).visible = false
		var face := Portraits.round_of(Portraits.captain(view.hero_look, 128), 76)
		face.position = Vector2(17, 6)
		face.size = Vector2(76, 76)
		cap_btn.add_child(face)
	_build_fan()
	_build_direct()
	cmd_bar = CommandBar.new()
	cmd_bar.setup(self)
	cmd_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	cmd_bar.offset_left = 128; cmd_bar.offset_right = -128
	cmd_bar.offset_top = -184; cmd_bar.offset_bottom = -126
	cmd_bar.visible = false
	hud.add_child(cmd_bar)
	_build_foe()
	# deploy button
	start_btn = UI.primary(L.t("Alla battaglia!"), _start)
	start_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	start_btn.offset_left = -130; start_btn.offset_right = 130
	start_btn.offset_top = -200; start_btn.offset_bottom = -136
	hud.add_child(start_btn)

func _medallion(glyph: String, tip: String, cb: Callable) -> Control:
	var m := Button.new()
	m.custom_minimum_size = Vector2(110, 110)
	m.tooltip_text = tip
	var st := UI.sb(UI.WOOD_L, UI.BRASS, 4, 55, 0)
	m.add_theme_stylebox_override("normal", st)
	m.add_theme_stylebox_override("hover", st)
	m.add_theme_stylebox_override("pressed", UI.sb(UI.BRASS_D, UI.BRASS, 4, 55, 0))
	m.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	var g := Glyph.new()
	g.kind = glyph
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.offset_left = 26; g.offset_top = 22; g.offset_right = -26; g.offset_bottom = -30
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(g)
	var l := UI.label(tip, 16, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER)
	l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -30; l.offset_bottom = -8
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(l)
	return m

const ORDER_CATS := [["muovi", "Muovi"], ["fronte", "Fronte"], ["schiera", "Schiera"], ["tiro", "Tiro"]]
var order_cat := "muovi"
var order_grid: HFlowContainer
var minimap: Control

func _build_fan() -> void:
	fan = UI.card(10, Color(0.06, 0.05, 0.045, 0.92))
	fan.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	fan.offset_left = 14; fan.offset_top = -384; fan.offset_right = 600; fan.offset_bottom = -132
	fan.visible = false
	hud.add_child(fan)
	var v := UI.vbox(8)
	fan.add_child(v)
	var cats := UI.hbox(6)
	cats.name = "cats"
	v.add_child(cats)
	order_grid = HFlowContainer.new()
	order_grid.add_theme_constant_override("h_separation", 6)
	order_grid.add_theme_constant_override("v_separation", 6)
	v.add_child(order_grid)
	var hint := UI.label("", 14, UI.MUTED)
	hint.name = "hint"
	v.add_child(hint)
	_fill_orders()
	# the whole field at a glance, top right
	minimap = Control.new()
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	var mw := 190.0
	var mh := mw * sim.H / sim.W
	minimap.offset_left = -mw - 14; minimap.offset_right = -14; minimap.offset_top = 72; minimap.offset_bottom = 72 + mh
	minimap.mouse_filter = Control.MOUSE_FILTER_STOP
	minimap.draw.connect(_draw_minimap)
	minimap.gui_input.connect(func(e: InputEvent):
		var pos := Vector2(-1, -1)
		if e is InputEventScreenTouch and e.pressed:
			pos = e.position
		elif e is InputEventScreenDrag:
			pos = e.position
		elif e is InputEventMouseButton and e.pressed:
			pos = e.position
		if pos.x >= 0.0:
			pivot.x = pos.x / minimap.size.x * sim.W
			pivot.z = pos.y / minimap.size.y * sim.H
			minimap.accept_event())
	hud.add_child(minimap)

func _fill_orders() -> void:
	var cats: HBoxContainer = fan.get_child(0).get_node("cats")
	for ch in cats.get_children():
		ch.queue_free()
	for ct in ORDER_CATS:
		var key: String = ct[0]
		cats.add_child(UI.pill(L.t(ct[1]), func():
			order_cat = key
			_fill_orders(), key == order_cat, 0, 42))
	for ch in order_grid.get_children():
		ch.queue_free()
	var items: Array = []
	match order_cat:
		"muovi":
			items = [["charge", "Carica", _o_charge], ["up", "Avanza", _o_step.bind(22.0)], ["retreat", "Arretra", _o_step.bind(-18.0)],
				["hold", "Tieni", _o_hold], ["captain", "Seguimi", _o_follow], ["run", "Corsa", _o_run], ["x", "Ritirata", _o_retreat]]
		"fronte":
			items = [["target", "Verso il nemico", _o_face_enemy], ["face", "Gira a sinistra", _o_turn.bind(-PI / 4.0)],
				["face", "Gira a destra", _o_turn.bind(PI / 4.0)], ["face", "Dietro front", _o_turn.bind(PI)]]
		"schiera":
			items = [["line", "Linea", _form.bind("linea")], ["tight", "Serrata", _form.bind("serrata")], ["loose", "Sparsa", _form.bind("sparsa")],
				["ring", "Cerchio", _form.bind("cerchio")], ["square", "Quadrato", _form.bind("quadrato")], ["wedge", "Cuneo", _form.bind("cuneo")],
				["column", "Colonna", _form.bind("colonna")]]
		"tiro":
			items = [["fire", "A volontà", _o_fire_mode.bind(true)], ["hold", "A comando", _o_fire_mode.bind(false)],
				["ai", "Affida al campo", _o_ai.bind(true)], ["captain", "Riprendi", _o_ai.bind(false)]]
	for it in items:
		var cb: Callable = it[2]
		order_grid.add_child(UI.tile(it[0], L.t(it[1]), func():
			cb.call()
			Sfx.play("order"), 84, 74))
	var hint: Label = fan.get_child(0).get_node("hint")
	hint.text = L.t("Gli ordini valgono per i reparti scelti nelle carte (o per tutti, se non ne scegli nessuno).")

## the platoons an order goes to: the selection, or all of yours
func _targets(include_ai := false) -> Array:
	var a: Array = sel.duplicate() if not sel.is_empty() else _mine()
	return a.filter(func(id): return include_ai or not sim.regs[id].ai_ctrl)

func _o_step(m: float) -> void:
	for id in _targets():
		sim.order_advance(id, m)

func _o_follow() -> void:
	for id in _targets():
		sim.order_follow(id)

func _o_face_enemy() -> void:
	for id in _targets():
		var r: Regiment = sim.regs[id]
		var t := _nearest_enemy(r.pos)
		if t >= 0:
			sim.order_face(id, sim.regs[t].pos - r.pos)

func _o_turn(a: float) -> void:
	for id in _targets():
		sim.order_face(id, sim.regs[id].face.rotated(a))

func _o_fire_mode(on: bool) -> void:
	for id in _targets():
		sim.regs[id].fire_at_will = on
	_toast(L.t("Tiro a volontà") if on else L.t("Si tira solo a comando"))

func _o_ai(on: bool) -> void:
	for id in _targets(true):
		sim.delegate(id, on)
	_toast(L.t("I reparti scelti combattono da soli") if on else L.t("Di nuovo ai vostri ordini"))

func _form(f: String) -> void:
	for id in _targets():
		sim.order_form(id, f)
	_toast(L.t("Formazione: ") + L.t(f.capitalize()))

func _draw_minimap() -> void:
	Settings.stage("mappa piccola")
	var s := minimap.size
	var k := Vector2(s.x / sim.W, s.y / sim.H)
	minimap.draw_rect(Rect2(Vector2.ZERO, s), Color(0.12, 0.16, 0.08, 0.82))
	if sim.phase == "deploy":
		var z := sim.deploy_zone(0)
		minimap.draw_rect(Rect2(z.position * k, z.size * k), Color(UI.BRASS, 0.18))
	if sim.siege:
		minimap.draw_line(Vector2(0, sim.wall_y * k.y), Vector2(s.x, sim.wall_y * k.y), UI.PARCH, 2.0)
	var c0: Color = view.soldier_mat.get_shader_parameter("team0")
	var c1: Color = view.soldier_mat.get_shader_parameter("team1")
	for r in sim.regs:
		if r.alive <= 0 or r.mstate == Regiment.M.GONE:
			continue
		var p := view.centroid(r) * k
		var col := c0 if r.side == 0 else c1
		if r.mstate == Regiment.M.ROUTING:
			col = col.darkened(0.5)
		var rad := 3.0 if r.captain else clampf(sqrt(float(r.alive)) * 0.7, 3.0, 7.0)
		minimap.draw_circle(p, rad + 1.0, Color(0, 0, 0, 0.7))
		minimap.draw_circle(p, rad, col)
		if sel.has(r.id):
			minimap.draw_arc(p, rad + 3.0, 0, TAU, 12, UI.BRASS, 2.0)
	minimap.draw_arc(Vector2(pivot.x, pivot.z) * k, maxf(6.0, dist * k.x * 0.5), 0, TAU, 16, Color(1, 1, 1, 0.6), 1.5)
	minimap.draw_rect(Rect2(Vector2.ZERO, s), UI.LINE, false, 1.5)

func _build_direct() -> void:
	direct_box = Control.new()
	direct_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	direct_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	direct_box.visible = false
	hud.add_child(direct_box)
	joy = Control.new()
	joy.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy.offset_left = 150; joy.offset_top = -250; joy.offset_right = 350; joy.offset_bottom = -50
	joy.mouse_filter = Control.MOUSE_FILTER_STOP
	joy.draw.connect(func():
		var c := joy.size * 0.5
		joy.draw_circle(c, 92, Color(0, 0, 0, 0.3))
		joy.draw_arc(c, 92, 0, TAU, 32, UI.BRASS_D, 3)
		joy.draw_circle(c + joy_vec * 70.0, 36, Color(UI.BRASS, 0.85)))
	joy.gui_input.connect(_on_joy)
	direct_box.add_child(joy)
	pad = CaptainPad.new()
	pad.setup(self)
	direct_box.add_child(pad)

## who commands the other side, and how he likes to fight
func _build_foe() -> void:
	var g: AiGeneral = sim.ai[1]
	if g == null:
		return
	foe_box = UI.card(8, Color(0.06, 0.05, 0.045, 0.85))
	foe_box.position = Vector2(12, 68)
	foe_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := UI.vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foe_box.add_child(v)
	var h := UI.hbox(8)
	h.add_child(UI.engraved("helm", 22))
	var doc: Dictionary = AiGeneral.DOCTRINES[g.doctrine]
	h.add_child(UI.label(L.t(doc["name"]) + "  ·  " + L.t(AiGeneral.SKILLS[g.level]), 17))
	v.add_child(h)
	foe_desc = UI.label(L.t(doc["desc"]), 14, UI.MUTED)
	foe_desc.custom_minimum_size = Vector2(300, 0)
	foe_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(foe_desc)
	hud.add_child(foe_box)

func _add_card(id: int) -> void:
	var c := RegCard.new()
	c.sim = sim
	c.reg_id = id
	c.tapped.connect(_on_card)
	cards_box.add_child(c)
	cards.append(c)

func _draw_balance() -> void:
	var p0 := sim.side_power(0)
	var p1 := sim.side_power(1)
	var k := p0 / maxf(1.0, p0 + p1)
	var r := Rect2(Vector2.ZERO, balance.size)
	balance.draw_rect(r, Color(0, 0, 0, 0.5))
	balance.draw_rect(Rect2(2, 2, (r.size.x - 4) * k, r.size.y - 4), DB.faction_color(sim.factions[0]))
	balance.draw_rect(Rect2(2 + (r.size.x - 4) * k, 2, (r.size.x - 4) * (1.0 - k), r.size.y - 4), view.soldier_mat.get_shader_parameter("team1"))
	balance.draw_rect(r, UI.BRASS_D, false, 2.0)

## A small standard above every platoon: team colour, troop icon, morale; selected ones in brass.
func _draw_tags() -> void:
	tag_pos.clear()
	if Settings.lean_battle:
		return
	Settings.stage("stendardi sopra i plotoni")
	if sim.siege:
		_draw_siege_marks()
	var f := get_theme_default_font()
	var c1: Color = view.soldier_mat.get_shader_parameter("team1")
	var c0: Color = view.soldier_mat.get_shader_parameter("team0")
	for r in sim.regs:
		if r.alive <= 0 or r.mstate == Regiment.M.GONE:
			continue
		var c := view.centroid(r)
		var w := view.world(c.x, c.y) + Vector3(0, 6.5 if not r.captain else 4.5, 0)
		if cam.is_position_behind(w):
			continue
		var p := PixelArt.to_screen(svc, cam.unproject_position(w))
		tag_pos[r.id] = p
		var big := sel.has(r.id)
		var s := 34.0 if dist < 140.0 else 26.0
		var rect := Rect2(p - Vector2(s * 0.5, s), Vector2(s, s))
		var team := (c0.lightened(0.35) if r.ally else c0) if r.side == 0 else c1
		var border := UI.BRASS if big else Color(0.1, 0.07, 0.05)
		if r.mstate == Regiment.M.ROUTING:
			border = UI.RED if (Time.get_ticks_msec() / 250) % 2 == 0 else Color(0.1, 0.07, 0.05)
		tags.draw_rect(rect.grow(2.0 if big else 1.0), border)
		tags.draw_rect(rect, team.darkened(0.15))
		Glyph.paint(tags, "captain" if r.captain else Glyph.for_unit(r.type), rect.position + Vector2(4, 4), s - 8, UI.PARCH)
		# pennant point
		tags.draw_primitive(PackedVector2Array([rect.position + Vector2(0, s), rect.position + Vector2(s, s), p + Vector2(0, 7)]), PackedColorArray([border, border, border]), PackedVector2Array())
		# an ability at work shows its sign beside the standard
		if r.boost_t > 0 and DB.ABILITIES.has(r.boost):
			var at := rect.position + Vector2(-15, s * 0.4)
			tags.draw_circle(at, 11, Color(0.08, 0.06, 0.04, 0.9))
			tags.draw_arc(at, 11, 0, TAU, 16, UI.BRASS, 1.5)
			Glyph.paint(tags, DB.ABILITIES[r.boost]["icon"], at - Vector2(8, 8), 16.0, UI.PARCH)
		if r.machine != "":
			var part := clampf(r.mhp / maxf(1.0, r.mmax), 0.0, 1.0)
			tags.draw_rect(Rect2(rect.position + Vector2(0, -12), Vector2(s, 4)), Color(0, 0, 0, 0.6))
			tags.draw_rect(Rect2(rect.position + Vector2(0, -12), Vector2(s * part, 4)), UI.PARCH)
		var m := clampf(r.morale / maxf(1.0, float(r.u["morale"]) + r.xp * 4), 0.0, 1.0)
		var mc := UI.GREEN if r.mstate == Regiment.M.OK else (UI.BRASS if r.mstate == Regiment.M.SHAKEN else UI.RED)
		tags.draw_rect(Rect2(rect.position + Vector2(0, -6), Vector2(s, 4)), Color(0, 0, 0, 0.6))
		tags.draw_rect(Rect2(rect.position + Vector2(0, -6), Vector2(s * m, 4)), mc)
		if big and r.side == 0:
			var men := str(int(round(r.alive * r.ratio)))
			tags.draw_string_outline(f, rect.position + Vector2(s + 5, s * 0.7), men, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0, 0, 0, 0.8))
			tags.draw_string(f, rect.position + Vector2(s + 5, s * 0.7), men, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.PARCH)

func _tag_at(screen: Vector2) -> int:
	for id in tag_pos:
		var p: Vector2 = tag_pos[id]
		if Rect2(p - Vector2(22, 40), Vector2(44, 46)).has_point(screen):
			return id
	return -1

func _hud_update(delta: float) -> void:
	balance.queue_redraw()
	tags.queue_redraw()
	var secs := sim.tick / 10
	top_time.text = "%d:%02d" % [secs / 60, secs % 60]
	if sim.phase == "deploy":
		top_msg.text = L.t("Schieramento: trascina per disegnare la linea")
	elif sim.siege and sim.keep_t > 0:
		top_msg.text = L.t("La piazza sta cadendo: %d%%") % mini(100, sim.keep_t * 100 / 250)
	elif sim.direct:
		top_msg.text = L.t("Al comando del capitano")
	else:
		top_msg.text = ""
	cmd_bar.refresh()
	if fan.visible:
		cmd_bar.visible = false
	if foe_box:
		if foe_desc.visible != (sim.phase == "deploy"):
			foe_desc.visible = sim.phase == "deploy"
			foe_box.reset_size()
	start_btn.visible = sim.phase == "deploy"
	for c in cards:
		c.selected = (c.reg_id >= 0 and sel.has(c.reg_id)) or (c.reg_id == -1 and sel.size() > 1 and sel.size() == _mine().size())
	if toast_t > 0.0:
		toast_t -= delta
		toast.modulate.a = clampf(toast_t, 0.0, 1.0)
	if minimap and not Settings.lean_battle:
		minimap.queue_redraw()
	if direct_box.visible:
		joy.queue_redraw()
	if sim.captain_reg[0] >= 0 and sim.captain_dead[0]:
		cap_btn.modulate = Color(0.5, 0.5, 0.5)

func _toast(t: String) -> void:
	Settings.crumb("avviso: " + t)
	toast.text = t
	toast_t = 3.0

# ---------------------------------------------------------------- commands
func _mine() -> Array:
	var a: Array = []
	for r in sim.regs:
		if r.side == 0 and not r.captain and not r.ally and r.is_active():
			a.append(r.id)
	return a

func _start() -> void:
	Settings.crumb("ordine di battaglia: si parte")
	sim.start()
	sel.clear()
	Sfx.play("horn", 1.0)
	_toast(L.t("Avanti!"))

func _toggle_pause() -> void:
	paused = not paused
	var pg = pause_btn.get_child(0)
	if pg is Glyph or pg is Medal:
		pg.kind = "play" if paused else "pause"

func _cycle_speed() -> void:
	speed = 2.0 if speed == 1.0 else (4.0 if speed == 2.0 else 1.0)
	speed_btn.text = "x%d" % int(speed)

func _toggle_fan() -> void:
	fan.visible = not fan.visible

func _o_charge() -> void:
	for id in _targets():
		var r: Regiment = sim.regs[id]
		var t := _nearest_enemy(r.pos)
		if t >= 0:
			sim.order_attack(id, t, true)
	Sfx.play("horn", 0.6)

func _o_hold() -> void:
	for id in _targets():
		sim.order_hold(id)

func _o_run() -> void:
	run_mode = not run_mode
	for id in _targets():
		sim.regs[id].run = run_mode
	_toast(L.t("Di corsa") if run_mode else L.t("Al passo"))

func _o_loose() -> void:
	var on := true
	for id in sel:
		if sim.regs[id].loose:
			on = false
	for id in sel:
		sim.order_loose(id, on)
	_toast(L.t("Formazione larga") if on else L.t("Formazione serrata"))

func _o_fire() -> void:
	var on := true
	for id in sel:
		if sim.regs[id].fire_at_will:
			on = false
	for id in sel:
		sim.regs[id].fire_at_will = on
	_toast(L.t("Tiro libero") if on else L.t("Tiro a comando"))

func _o_retreat() -> void:
	for id in _targets():
		sim.order_retreat(id)

func _nearest_enemy(p: Vector2) -> int:
	var best := -1
	var bd := 1e9
	for r in sim.regs:
		if r.side == 1 and r.is_active():
			var d := r.pos.distance_to(p)
			if d < bd:
				bd = d
				best = r.id
	return best

func _on_card(id: int) -> void:
	Sfx.play("click")
	if id == -1:
		sel = _mine()
		return
	if id <= -2:
		# group buttons: all infantry, all shooters, all horse
		var kind: String = {-2: "foot", -3: "archer", -4: "cav"}[id]
		sel = _mine().filter(func(x): return sim.regs[x].kind() == kind)
		return
	if not sim.regs[id].is_active() and sim.phase != "deploy":
		return
	if sel.has(id):
		sel.erase(id)
	else:
		sel.append(id)
	# centre the camera on it when it is the only one
	if sel.size() == 1:
		var r: Regiment = sim.regs[id]
		var c := view.centroid(r)
		pivot = Vector3(c.x, 0, c.y)

func _set_direct(on: bool) -> void:
	if on and (sim.captain_reg[0] < 0 or sim.captain_dead[0]):
		return
	sim.direct = on
	if not on:
		sim.direct_block(false)
	direct_box.visible = on
	cards_box.get_parent().visible = not on
	fan.visible = false
	if not on:
		dist = 100.0
		joy_vec = Vector2.ZERO

func _on_joy(e: InputEvent) -> void:
	Settings.stage("joystick del capitano")
	var pos := Vector2.ZERO
	var down := false
	var moved := false
	if e is InputEventScreenTouch:
		pos = e.position; down = e.pressed
	elif e is InputEventScreenDrag:
		pos = e.position; moved = true
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		pos = e.position; down = e.pressed
	elif e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		pos = e.position; moved = true
	else:
		return
	if down or moved:
		joy_vec = ((pos - joy.size * 0.5) / 70.0).limit_length(1.0)
	else:
		joy_vec = Vector2.ZERO
	accept_event()

# ---------------------------------------------------------------- field input
func _field_point(screen: Vector2) -> Vector2:
	var vp := PixelArt.to_view(svc, screen)
	var o := cam.project_ray_origin(vp)
	var d := cam.project_ray_normal(vp)
	# march along the ray to meet the terrain
	var t := 0.0
	var p := o
	for k in 200:
		p = o + d * t
		var h := sim.terrain.height(clampf(p.x, 0, sim.W), clampf(p.z, 0, sim.H))
		if p.y <= h:
			break
		t += maxf(0.5, (p.y - h) * 0.7)
	return Vector2(p.x, p.z)

func _reg_at(p: Vector2) -> int:
	var best := -1
	var bd := 1e9
	for r in sim.regs:
		if r.alive <= 0 or r.mstate == Regiment.M.GONE or r.captain:
			continue
		var c := view.centroid(r)
		var rad := maxf(5.0, r.front_width() * 0.5 + 2.0)
		var d := c.distance_to(p)
		if d < rad and d < bd:
			bd = d
			best = r.id
	return best

func _on_field_input(e: InputEvent) -> void:
	Settings.stage("tocco sul campo")
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			dist = clampf(dist * 0.9, DIST_MIN, DIST_MAX)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			dist = clampf(dist * 1.1, DIST_MIN, DIST_MAX)
		return
	if e is InputEventMouseMotion:
		if e.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			yaw -= e.relative.x * 0.008
		elif e.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			_pan(e.relative)
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			touches[e.index] = e.position
			if touches.size() == 1:
				drag_start = e.position
				drag_world = _field_point(e.position)
				dragging = false
				press_time = Time.get_ticks_msec()
				drag_mode = ""
			elif touches.size() == 2:
				_two_start()
				view.draw_ghost([], [])
				drag_mode = "two"
		else:
			var was_two := drag_mode == "two"
			touches.erase(e.index)
			if touches.is_empty():
				if not was_two:
					if dragging:
						_drag_end(e.position)
					else:
						_tap(e.position)
				dragging = false
				drag_mode = ""
				view.draw_ghost([], [])
			elif touches.size() == 1:
				drag_mode = "two"
	elif e is InputEventScreenDrag:
		touches[e.index] = e.position
		if touches.size() >= 2:
			_two_move()
			return
		if drag_mode == "two":
			return
		if not dragging and e.position.distance_to(drag_start) > 14.0:
			dragging = true
			var on := _reg_at(drag_world)
			if sel.is_empty():
				drag_mode = "pan"
			elif on >= 0 and sel.has(on):
				drag_mode = "move"
			else:
				drag_mode = "line"
		if dragging:
			if drag_mode == "pan":
				_pan(e.relative)
			else:
				_preview(e.position)

func _pan(rel: Vector2) -> void:
	var k := dist / 600.0
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var rt := Vector3(cos(yaw), 0, -sin(yaw))
	pivot += (-rt * rel.x + fwd * rel.y) * k * float(svc.stretch_shrink) * 0.5

func _two_start() -> void:
	var p := touches.values()
	pinch0 = (p[0] as Vector2).distance_to(p[1])
	twist0 = ((p[1] as Vector2) - (p[0] as Vector2)).angle()

func _two_move() -> void:
	var p := touches.values()
	var a: Vector2 = p[0]
	var b: Vector2 = p[1]
	var d := a.distance_to(b)
	var ang := (b - a).angle()
	if pinch0 > 10.0:
		dist = clampf(dist * pinch0 / maxf(10.0, d), DIST_MIN, DIST_MAX)
	yaw += wrapf(ang - twist0, -PI, PI) * (-1.0 if Settings.camera_invert else 1.0)
	pinch0 = d
	twist0 = ang

func _tap(screen: Vector2) -> void:
	if sim.direct:
		return
	var p := _field_point(screen)
	var on := _tag_at(screen)
	if on < 0:
		on = _reg_at(p)
	if on >= 0 and sim.regs[on].captain:
		on = -1
	if on < 0 and sim.siege and sim.def_side == 1 and sim.phase == "battle":
		var throwers: Array = sel.filter(func(id): return sim.regs[id].machine in ["catapult", "trebuchet", "ballista"])
		var seg := _wall_at(screen)
		if seg >= 0 and not throwers.is_empty():
			for id in throwers:
				sim.order_bombard(id, seg)
			_toast(L.t("Le macchine battono la porta") if seg == sim.gate_i else L.t("Le macchine battono quel tratto di mura"))
			Sfx.play("order")
			return
	if on >= 0:
		var r: Regiment = sim.regs[on]
		if r.side == 0 and r.ally:
			_toast(L.t("Alleati: li guida il loro signore."))
			return
		if r.side == 0:
			Sfx.play("click")
			if sel.size() == 1 and sel[0] == on:
				sel.clear()
			else:
				sel = [on]
			return
		elif not sel.is_empty() and sim.phase == "battle":
			for id in sel:
				sim.order_attack(id, on, run_mode or sim.regs[id].kind() == "cav")
			Sfx.play("order")
			return
	if sel.is_empty():
		return
	# move keeping the group's shape
	var c := Vector2.ZERO
	for id in sel:
		c += sim.regs[id].pos
	c /= sel.size()
	var f := (p - c).normalized() if p.distance_to(c) > 6.0 else sim.regs[sel[0]].face
	for id in sel:
		var r: Regiment = sim.regs[id]
		sim.order_move(id, p + (r.pos - c), f if sel.size() > 1 or p.distance_to(r.pos) > 6.0 else r.face, run_mode)
	Sfx.play("order")

## where a stretch of wall shows on the screen (behind the camera = far off)
func _wall_screen(k: int, up := 0.5) -> Vector2:
	var sg: Dictionary = sim.segs[k]
	var w := view.world((float(sg["x0"]) + float(sg["x1"])) * 0.5, sim.wall_y) + Vector3(0, SiegeView.TALL * up, 0)
	return Vector2(-9999, -9999) if cam.is_position_behind(w) else PixelArt.to_screen(svc, cam.unproject_position(w))

## the stretch of wall under the finger, or -1
func _wall_at(screen: Vector2) -> int:
	var best := -1
	var bd := 52.0
	for k in sim.segs.size():
		var d := _wall_screen(k).distance_to(screen)
		if d < bd:
			bd = d
			best = k
	return best

## wounds of the walls and where our machines are aiming
func _draw_siege_marks() -> void:
	for k in sim.segs.size():
		var sg: Dictionary = sim.segs[k]
		if float(sg["hp"]) <= 0.0 or float(sg["hp"]) >= float(sg["max"]):
			continue
		var p := _wall_screen(k, 1.35)
		var part := float(sg["hp"]) / maxf(1.0, float(sg["max"]))
		tags.draw_rect(Rect2(p - Vector2(22, 3), Vector2(44, 6)), Color(0, 0, 0, 0.65))
		tags.draw_rect(Rect2(p - Vector2(21, 2), Vector2(42.0 * part, 4)), UI.BRASS if part > 0.4 else UI.RED)
	for r in sim.regs:
		if r.side == 0 and r.alive > 0 and r.aim.has("seg") and r.machine != "":
			var seg: int = r.aim["seg"]
			if float(sim.segs[seg]["hp"]) > 0.0:
				Glyph.paint(tags, "target", _wall_screen(seg, 0.7) - Vector2(13, 13), 26.0, UI.BRASS)

## Battle line: the drag from A to B is the front; platoons are spread along it, facing forward.
func _line_plan(screen: Vector2) -> Array:
	var a := drag_world
	var b := _field_point(screen)
	var out: Array = []
	if drag_mode == "move":
		var c := Vector2.ZERO
		for id in sel:
			c += sim.regs[id].pos
		c /= sel.size()
		var f := (b - a).normalized() if a.distance_to(b) > 2.0 else Vector2(0, -1)
		for id in sel:
			var r: Regiment = sim.regs[id]
			out.append([id, b + (r.pos - c), f, -1])
		return out
	var dir := b - a
	var L0 := dir.length()
	if L0 < 3.0:
		return out
	dir /= L0
	var fwd := Vector2(-dir.y, dir.x)
	var camf := Vector2(-sin(yaw), -cos(yaw))
	if fwd.dot(camf) < 0.0:
		fwd = -fwd
	# order platoons along the line by where they stand now
	var ids := sel.duplicate()
	ids.sort_custom(func(x, y): return sim.regs[x].pos.dot(dir) < sim.regs[y].pos.dot(dir))
	var total := 0.0
	for id in ids:
		total += maxf(4.0, sim.regs[id].alive * sim.regs[id].spacing().x / 3.0)
	var gap := 3.0
	var usable := maxf(4.0, L0 - gap * (ids.size() - 1))
	var x := 0.0
	for id in ids:
		var r: Regiment = sim.regs[id]
		var share := maxf(4.0, r.alive * r.spacing().x / 3.0) / total * usable
		var files := clampi(int(share / r.spacing().x) + 1, 1, maxi(1, r.alive))
		var mid := a + dir * (x + share * 0.5)
		out.append([id, mid, fwd, files])
		x += share + gap
	return out

func _preview(screen: Vector2) -> void:
	var plan := _line_plan(screen)
	var slots: Array = []
	var arr: Array = []
	for pl in plan:
		var r: Regiment = sim.regs[pl[0]]
		var w := r.width
		if pl[3] > 0:
			r.width = pl[3]
		var k := 0
		for i in r.members:
			if sim.sst[i] == 0:
				if k % 2 == 0 or r.alive < 40:
					slots.append(r.slot(k, pl[1], pl[2]))
				k += 1
		r.width = w
		arr.append([pl[1], pl[2]])
	view.draw_ghost(slots, arr)

func _drag_end(screen: Vector2) -> void:
	var plan := _line_plan(screen)
	for pl in plan:
		sim.order_move(pl[0], pl[1], pl[2], run_mode, pl[3])
	if not plan.is_empty():
		Sfx.play("order")

# ---------------------------------------------------------------- end
func _show_end() -> void:
	if end_panel:
		return
	var res := sim.results()
	end_panel = Control.new()
	end_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(end_panel)
	end_panel.add_child(UI.dim())
	var p := UI.panel(Vector2(760, 0))
	var v := UI.vbox(10)
	p.add_child(v)
	var won: bool = res["winner"] == 0
	v.add_child(UI.label(L.t("Vittoria") if won else L.t("Sconfitta"), 44, UI.BRASS if won else UI.RED, HORIZONTAL_ALIGNMENT_CENTER))
	var lost0 := 0
	for x in res["lost"][0].values():
		lost0 += x
	var lost1 := 0
	for x in res["lost"][1].values():
		lost1 += x
	var sh := UI.hbox(30)
	sh.alignment = BoxContainer.ALIGNMENT_CENTER
	sh.add_child(UI.stat("sword", str(lost1), L.t("nemici caduti")))
	sh.add_child(UI.stat("people", str(lost0), L.t("nostre perdite")))
	sh.add_child(UI.stat("hourglass", "%d:%02d" % [int(res["ticks"]) / 600, (int(res["ticks"]) / 10) % 60], L.t("durata")))
	if sim.captain_reg[0] >= 0:
		sh.add_child(UI.stat("captain", str(int(res["cap_kills"])), L.t("colpi a segno del capitano")))
	v.add_child(sh)
	v.add_child(UI.section(L.t("I reparti")))
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 26)
	for hd in ["Reparto", "Schierati", "In piedi", "Nemici abbattuti"]:
		g.add_child(UI.label(L.t(hd), 15, UI.MUTED))
	for row in res["per_reg"]:
		g.add_child(UI.label(L.unit_name(row[0]) + ("  (" + L.t("alleati") + ")" if row[4] else ""), 17))
		g.add_child(UI.label(str(row[1]), 17))
		g.add_child(UI.label(str(row[2]), 17, UI.PARCH if int(row[2]) > int(row[1]) / 2 else UI.RED.lightened(0.3)))
		g.add_child(UI.label(str(row[3]), 17, UI.BRASS))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(720, mini(260, 30 + 26 * res["per_reg"].size()))
	sc.add_child(g)
	v.add_child(sc)
	if res["captain_dead"][0]:
		v.add_child(UI.label(L.t("Il capitano è ferito gravemente"), 20, UI.RED, HORIZONTAL_ALIGNMENT_CENTER))
	if Game.battle_from == "campaign":
		v.add_child(UI.label(L.t("Bottino, prigionieri ed esperienza si contano sulla mappa."), 15, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var b := UI.primary(L.t("Continua"), func(): Game.battle_finished(res))
	v.add_child(b)
	end_panel.add_child(UI.center(p))
	Sfx.play("horn" if won else "drum", 1.0)

func _ask_quit() -> void:
	if sim.phase == "over":
		return
	var box := Control.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(box)
	box.add_child(UI.dim())
	var p := UI.panel()
	var v := UI.vbox(12)
	p.add_child(v)
	v.add_child(UI.label(L.t("Ritirarsi dal campo?"), 28, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(L.t("Le truppe fuggono e la battaglia è persa."), 20, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
	var h := UI.hbox(12)
	h.add_child(UI.button(L.t("Resta"), func(): box.queue_free()))
	h.add_child(UI.button(L.t("Ritirata"), func():
		box.queue_free()
		for r in sim.regs:
			if r.side == 0 and r.alive > 0 and r.mstate < Regiment.M.ROUTING:
				r.mstate = Regiment.M.ROUTING
		if sim.phase == "deploy":
			sim.start()))
	v.add_child(h)
	box.add_child(UI.center(p))
