extends Control
## Battle screen: pixelated 3D field, general's camera, platoon cards, orders, and the captain in person.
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
const DIST_MIN := 18.0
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

func _ready() -> void:
	theme = UI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	cfg = Game.pending_battle
	sim = BattleSim.new()
	sim.setup(cfg)
	sim.event.connect(_on_event)
	_build_world()
	_build_hud()
	pivot = Vector3(sim.W * 0.5, 0, sim.H - 46)
	yaw = 0.0
	dist = 105.0
	_cam_update()
	Sfx.music("battle")
	if sim.arena:
		sim.start()
		_set_direct(true)
		cap_btn.visible = false
		start_btn.visible = false
		_toast(L.t("In guardia!"))

func _exit_tree() -> void:
	Sfx.music("")

# ---------------------------------------------------------------- world
func _build_world() -> void:
	svc = SubViewportContainer.new()
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.stretch_shrink = clampi(Settings.pixel_scale, 1, 6)
	svc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)
	svp = SubViewport.new()
	svp.msaa_3d = Viewport.MSAA_DISABLED
	svp.handle_input_locally = false
	svc.add_child(svp)
	view = BattleView.new()
	svp.add_child(view)
	view.build(sim)
	cam = Camera3D.new()
	cam.fov = 34.0
	cam.far = 1200.0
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
	var k := (dist - DIST_MIN) / (DIST_MAX - DIST_MIN)
	var pitch := deg_to_rad(lerpf(26.0, 60.0, k))
	var off := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
	cam.position = pivot + off + Vector3(0, 2.0, 0)
	var gh := sim.terrain.height(clampf(cam.position.x, 0, sim.W), clampf(cam.position.z, 0, sim.H))
	if cam.position.y < gh + 3.0:
		cam.position.y = gh + 3.0
	cam.look_at(pivot + Vector3(0, 1.5, 0), Vector3.UP)

# ---------------------------------------------------------------- loop
func _process(delta: float) -> void:
	if sim.phase == "battle" and not paused:
		acc += delta * speed * Settings.battle_speed
		var steps := 0
		while acc >= BattleSim.DT and steps < 4:
			view.snapshot()
			if sim.direct:
				sim.direct_dir = _joy_field()
			sim.step(1)
			acc -= BattleSim.DT
			steps += 1
			_battle_sounds()
		if steps == 4:
			acc = 0.0
	view.selected = {}
	for id in sel:
		view.selected[id] = true
	view.update(clampf(acc / BattleSim.DT, 0.0, 1.0))
	_cam_update()
	_hud_update(delta)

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

func _on_event(kind: String, d: Dictionary) -> void:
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
		"captain_down":
			_toast(L.t("Il capitano è caduto!") if d["side"] == 0 else L.t("Il condottiero nemico è caduto!"))
			if d["side"] == 0 and sim.direct:
				_set_direct(false)
		"cry":
			Sfx.play("horn", 1.0)
		"gate":
			_toast(L.t("La porta è sfondata!"))
			Sfx.play("drum", 1.0)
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
	_build_fan()
	_build_direct()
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

func _build_fan() -> void:
	fan = Control.new()
	fan.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	fan.offset_left = 0; fan.offset_top = -360; fan.offset_right = 360; fan.offset_bottom = 0
	fan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fan.visible = false
	hud.add_child(fan)
	var items := [
		["charge", L.t("Carica"), _o_charge],
		["hold", L.t("Tieni"), _o_hold],
		["run", L.t("Corsa"), _o_run],
		["loose", L.t("Larga"), _o_loose],
		["fire", L.t("Tiro libero"), _o_fire],
		["retreat", L.t("Ripiega"), _o_retreat],
	]
	var c := Vector2(69, 291)
	for k in items.size():
		var a := deg_to_rad(-95.0 + k * (85.0 / (items.size() - 1)))
		var p := c + Vector2(cos(a), sin(a)) * 190.0
		var b := UI.icon_button(items[k][0], items[k][2], 62, items[k][1])
		b.position = p - Vector2(31, 31)
		b.name = items[k][0]
		fan.add_child(b)
		var l := UI.label(items[k][1], 15, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER)
		l.position = p + Vector2(-50, 30)
		l.size = Vector2(100, 20)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fan.add_child(l)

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
	var acts := UI.hbox(14)
	acts.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	acts.offset_left = -400; acts.offset_top = -100; acts.offset_right = -140; acts.offset_bottom = -26
	acts.alignment = BoxContainer.ALIGNMENT_END
	direct_box.add_child(acts)
	acts.add_child(UI.icon_button("charge", func():
		sim.direct_charge = 25
		Sfx.play("horn", 0.8), 74, L.t("Carica")))
	acts.add_child(UI.icon_button("cry", func():
		if not sim.captain_cry(0):
			_toast(L.t("Il grido non è pronto")), 74, L.t("Grido")))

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
		var p := cam.unproject_position(w) * float(svc.stretch_shrink)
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
	elif sim.direct:
		top_msg.text = L.t("Al comando del capitano")
	else:
		top_msg.text = ""
	start_btn.visible = sim.phase == "deploy" and not sim.arena
	for c in cards:
		c.selected = (c.reg_id >= 0 and sel.has(c.reg_id)) or (c.reg_id == -1 and sel.size() > 1 and sel.size() == _mine().size())
	if toast_t > 0.0:
		toast_t -= delta
		toast.modulate.a = clampf(toast_t, 0.0, 1.0)
	if fan.visible:
		(fan.get_node("run") as Button).modulate = UI.BRASS if run_mode else Color.WHITE
	if direct_box.visible:
		joy.queue_redraw()
	if sim.captain_reg[0] >= 0 and sim.captain_dead[0]:
		cap_btn.modulate = Color(0.5, 0.5, 0.5)

func _toast(t: String) -> void:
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
	sim.start()
	sel.clear()
	Sfx.play("horn", 1.0)
	_toast(L.t("Avanti!"))

func _toggle_pause() -> void:
	paused = not paused
	(pause_btn.get_child(0) as Glyph).kind = "play" if paused else "pause"

func _cycle_speed() -> void:
	speed = 2.0 if speed == 1.0 else (4.0 if speed == 2.0 else 1.0)
	speed_btn.text = "x%d" % int(speed)

func _toggle_fan() -> void:
	fan.visible = not fan.visible

func _o_charge() -> void:
	for id in sel:
		var r: Regiment = sim.regs[id]
		var t := _nearest_enemy(r.pos)
		if t >= 0:
			sim.order_attack(id, t, true)
	Sfx.play("horn", 0.6)

func _o_hold() -> void:
	for id in sel:
		sim.order_hold(id)

func _o_run() -> void:
	run_mode = not run_mode
	for id in sel:
		sim.regs[id].run = run_mode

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
	for id in sel:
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
	if not on and sim.arena and not sim.captain_dead[0]:
		return
	sim.direct = on
	direct_box.visible = on
	cards_box.get_parent().visible = not on
	fan.visible = false
	if not on:
		if sim.arena:
			return
		dist = 100.0
		joy_vec = Vector2.ZERO

func _on_joy(e: InputEvent) -> void:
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
	var vp := screen / float(svc.stretch_shrink)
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
	if fan.visible:
		fan.visible = false
	if sim.direct:
		return
	var p := _field_point(screen)
	var on := _tag_at(screen)
	if on < 0:
		on = _reg_at(p)
	if on >= 0 and sim.regs[on].captain:
		on = -1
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
	var p := UI.panel(Vector2(520, 0))
	var v := UI.vbox(12)
	p.add_child(v)
	var won: bool = res["winner"] == 0
	v.add_child(UI.label(L.t("Vittoria") if won else L.t("Sconfitta"), 44, UI.BRASS if won else UI.RED, HORIZONTAL_ALIGNMENT_CENTER))
	var lost0 := 0
	for x in res["lost"][0].values():
		lost0 += x
	var lost1 := 0
	for x in res["lost"][1].values():
		lost1 += x
	v.add_child(UI.label(L.t("Nemici caduti: ") + str(lost1), 24, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(L.t("Nostre perdite: ") + str(lost0), 24, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
	if res["captain_dead"][0]:
		v.add_child(UI.label(L.t("Il capitano è ferito gravemente"), 20, UI.RED, HORIZONTAL_ALIGNMENT_CENTER))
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
