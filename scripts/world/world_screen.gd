extends Control
## Campaign map: a pixelated 3D land of realms. Tap to march, tap a town to enter, tap an army to meet it.
## Time runs while the company marches (or camps).

const VSCALE := 16.0
var c: Campaign
var svc: SubViewportContainer
var cam: Camera3D
var pivot := Vector3.ZERO
var dist := 150.0
var yaw := 0.0
var follow := true
var running := false
var camping := false
var speed := 1.0
var party_nodes := {}      # party id -> Node3D
var town_nodes := {}
var dest: MeshInstance3D
var touches := {}
var drag_start := Vector2.ZERO
var dragging := false
var pinch0 := 0.0
var goal_town := -1
var modal: Control
var gold_lbl: Label
var men_lbl: Label
var day_lbl: Label
var con_lbl: Label
var toast: Label
var toast_t := 0.0
var speed_btn: Button
var camp_btn: Button
var flag_cache := {}
var world3d: Node3D
var names: Control

func _ready() -> void:
	theme = UI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	c = Game.campaign
	c.encounter.connect(_on_encounter)
	c.note.connect(func(_t): _toast(Game.note_text(c.chron[-1])))
	_build_world()
	_build_hud()
	var m := c.me()
	pivot = Vector3(m["x"], 0, m["y"])
	if Game.last_report != "":
		_toast(Game.note_text(c.chron[-1]))
		Game.last_report = ""
	Sfx.music("camp")
	if c.pending >= 0 and not c.party_by_id(c.pending).is_empty():
		_on_encounter(c.pending)

# ---------------------------------------------------------------- 3D
func _build_world() -> void:
	svc = SubViewportContainer.new()
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.stretch_shrink = clampi(Settings.pixel_scale, 1, 6)
	svc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)
	var vp := SubViewport.new()
	svc.add_child(vp)
	world3d = Node3D.new()
	vp.add_child(world3d)
	world3d.add_child(Look.environment())
	world3d.add_child(Look.sun(320.0))
	cam = Camera3D.new()
	cam.fov = 34
	cam.far = 2000
	vp.add_child(cam)
	cam.current = true
	_terrain()
	# towns
	for t in c.towns:
		var n := Node3D.new()
		n.position = Vector3(t["x"], _h(t["x"], t["y"]), t["y"])
		world3d.add_child(n)
		town_nodes[int(t["id"])] = n
		_town_meshes(n, t)
	dest = MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 1.6
	dm.bottom_radius = 1.6
	dm.height = 0.3
	dm.radial_segments = 8
	dest.mesh = dm
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = UI.BRASS
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dest.material_override = dmat
	world3d.add_child(dest)

func _h(x: float, y: float) -> float:
	return maxf(0.0, c.height(x, y)) * VSCALE

func _terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var N := Campaign.NG
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = c.seed
	var trees: Array = []
	var fn := FastNoiseLite.new()
	fn.seed = c.seed + 5
	fn.frequency = 0.03
	for j in N:
		for i in N:
			var x := i * Campaign.SIZE / (N - 1)
			var y := j * Campaign.SIZE / (N - 1)
			var h: float = c.heights[j * N + i]
			var col := Color(0.35, 0.55, 0.28)
			var vy := maxf(h, -0.3) * VSCALE
			if h < 0.0:
				col = Color(0.75, 0.7, 0.5).darkened(clampf(-h * 3.0, 0, 0.6))
			elif h < 0.04:
				col = Color(0.82, 0.76, 0.54)
			elif h < 0.3:
				col = Look.GRASS.lerp(Look.GRASS_HI, fn.get_noise_2d(x, y) * 0.5 + 0.5)
				if fn.get_noise_2d(x, y) > 0.25 and rng.randf() < 0.6:
					trees.append(Vector3(x + rng.randf_range(-1.5, 1.5), vy, y + rng.randf_range(-1.5, 1.5)))
			elif h < 0.45:
				col = Look.GRASS.darkened(0.15)
				if rng.randf() < 0.5:
					trees.append(Vector3(x, vy, y))
			elif h < 0.62:
				col = Color(0.5, 0.47, 0.41)
			else:
				col = Color(0.8, 0.82, 0.86)
			verts.append(Vector3(x, vy, y))
			cols.append(col)
	for j in N - 1:
		for i in N - 1:
			var a := j * N + i
			for q in [a, a + 1, a + N + 1, a, a + N + 1, a + N]:
				st.set_color(cols[q])
				st.add_vertex(verts[q])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var gm := ShaderMaterial.new()
	gm.shader = load("res://shaders/ground.gdshader")
	mi.material_override = gm
	world3d.add_child(mi)
	# sea
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(Campaign.SIZE * 3, Campaign.SIZE * 3)
	sea.mesh = pm
	sea.position = Vector3(Campaign.SIZE * 0.5, 0.15, Campaign.SIZE * 0.5)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.2, 0.42, 0.6)
	sm.roughness = 0.4
	sea.material_override = sm
	world3d.add_child(sea)
	# forests: oaks low, pines up the hills
	var oaks: Array = []
	var pines: Array = []
	for tp in trees:
		(pines if tp.y > 0.32 * VSCALE or rng.randf() < 0.25 else oaks).append(tp)
	for pair in [[MeshKit.tree(false, c.seed), oaks, 0.55, 0.85], [MeshKit.pine(), pines, 0.6, 0.95]]:
		if pair[1].is_empty():
			continue
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.mesh = pair[0]
		m.instance_count = pair[1].size()
		for k in pair[1].size():
			var sc := rng.randf_range(pair[2], pair[3])
			m.set_instance_transform(k, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), pair[1][k]))
		var tm := MultiMeshInstance3D.new()
		tm.multimesh = m
		tm.material_override = MeshKit.material(true, 0.1)
		world3d.add_child(tm)

func _vc_mat() -> StandardMaterial3D:
	return MeshKit.material(true, 0.07)

func _town_meshes(n: Node3D, t: Dictionary) -> void:
	for ch in n.get_children():
		ch.queue_free()
	var col := DB.faction_color(t["f"])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(t["id"]) * 31 + 7
	var roofs := [Color(0.78, 0.36, 0.22), Color(0.72, 0.42, 0.26), Color(0.62, 0.5, 0.36), col.darkened(0.1)]
	var mat := _vc_mat()
	for k in 9:
		var h := MeshInstance3D.new()
		h.mesh = MeshKit.house(roofs[k % roofs.size()], k % 3 == 0)
		h.material_override = mat
		var a := k * TAU / 9.0 + rng.randf() * 0.3
		var rr := 3.4 + (k % 2) * 1.6
		h.position = Vector3(cos(a) * rr, 0, sin(a) * rr)
		h.rotation.y = -a + PI * 0.5 + rng.randf_range(-0.2, 0.2)
		h.scale = Vector3.ONE * 0.62
		n.add_child(h)
	var wall := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 16:
		if k == 4:
			continue
		var a := k * TAU / 16.0
		var wb := Basis(Vector3.UP, -a + PI * 0.5)
		var p := Vector3(cos(a) * 7.6, 0, sin(a) * 7.6)
		# a wall segment with merlons, rotated to follow the ring
		for q in [[Vector3(0, 0.55, 0), Vector3(3.1, 1.1, 0.5)], [Vector3(-1.1, 1.25, 0), Vector3(0.5, 0.3, 0.5)], [Vector3(0, 1.25, 0), Vector3(0.5, 0.3, 0.5)], [Vector3(1.1, 1.25, 0), Vector3(0.5, 0.3, 0.5)]]:
			MeshKit.obox(st, p + wb * q[0], q[1], wb, Color(0.82, 0.78, 0.7))
	wall.mesh = st.commit()
	wall.material_override = mat
	n.add_child(wall)
	var tw := MeshInstance3D.new()
	tw.mesh = MeshKit.tower(col)
	tw.material_override = _vc_mat()
	tw.scale = Vector3.ONE * 0.6
	n.add_child(tw)

func _party_node(p: Dictionary) -> Node3D:
	var id := int(p["id"])
	if party_nodes.has(id):
		return party_nodes[id]
	var n := Node3D.new()
	var col := DB.faction_color(p["f"])
	var fig := MeshInstance3D.new()
	var kind := "captain" if p["kind"] == "player" else ("knight" if p["kind"] == "lord" else "sword")
	fig.mesh = _tinted(MeshKit.soldier(kind), col)
	fig.scale = Vector3.ONE * 3.2
	n.add_child(fig)
	var fl := MeshInstance3D.new()
	fl.mesh = _tinted(MeshKit.flag(), col)
	fl.position = Vector3(2.2, 0, 0)
	fl.scale = Vector3.ONE * 1.4
	n.add_child(fl)
	if p["kind"] == "player":
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 2.4
		tm.outer_radius = 2.9
		tm.ring_segments = 4
		ring.mesh = tm
		var rm := StandardMaterial3D.new()
		rm.albedo_color = UI.BRASS
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring.material_override = rm
		n.add_child(ring)
	world3d.add_child(n)
	party_nodes[id] = n
	return n

func _tinted(src: ArrayMesh, col: Color) -> ArrayMesh:
	var arr := src.surface_get_arrays(0)
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	for k in cols.size():
		var cc := cols[k]
		if cc.r > 0.9 and cc.g < 0.1 and cc.b > 0.9:
			cols[k] = col
	arr[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, _vc_mat())
	return m

# ---------------------------------------------------------------- loop
func _process(delta: float) -> void:
	var m := c.me()
	var moving := Vector2(m["x"], m["y"]).distance_to(Vector2(m["tx"], m["ty"])) > 0.6
	running = (moving or camping) and modal == null
	if running:
		var dh := delta * 2.2 * speed
		if c.advance(dh):
			running = false
		elif not moving and goal_town >= 0 and not camping:
			_open_town(goal_town)
			goal_town = -1
	# sync nodes
	var seen := {}
	for p in c.parties:
		var n := _party_node(p)
		var target := Vector3(p["x"], _h(p["x"], p["y"]), p["y"])
		n.position = n.position.lerp(target, 0.3) if n.position != Vector3.ZERO else target
		var dir := Vector2(p["tx"] - p["x"], p["ty"] - p["y"])
		if dir.length() > 0.3:
			n.rotation.y = lerp_angle(n.rotation.y, atan2(-dir.x, -dir.y), 0.2)
		seen[int(p["id"])] = true
	for id in party_nodes.keys():
		if not seen.has(id):
			party_nodes[id].queue_free()
			party_nodes.erase(id)
	for t in c.towns:
		var tn: Node3D = town_nodes[int(t["id"])]
		if tn.get_meta("f", "") != t["f"]:
			tn.set_meta("f", t["f"])
			_town_meshes(tn, t)
	dest.visible = moving
	dest.position = Vector3(m["tx"], _h(m["tx"], m["ty"]) + 0.3, m["ty"])
	if follow:
		pivot = pivot.lerp(Vector3(m["x"], 0, m["y"]), 0.08)
	pivot.y = _h(pivot.x, pivot.z)
	var pitch := deg_to_rad(lerpf(38.0, 62.0, clampf((dist - 30.0) / 260.0, 0, 1)))
	cam.position = pivot + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
	cam.look_at(pivot, Vector3.UP)
	_hud_update(delta)

# ---------------------------------------------------------------- hud
func _build_hud() -> void:
	var hud := Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.gui_input.connect(_on_input)
	add_child(hud)
	names = Control.new()
	names.set_anchors_preset(Control.PRESET_FULL_RECT)
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.draw.connect(_draw_names)
	hud.add_child(names)
	var top := UI.hbox(14)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 12; top.offset_right = -12; top.offset_top = 10
	hud.add_child(top)
	var bar := UI.panel()
	var bh := UI.hbox(14)
	bar.add_child(bh)
	gold_lbl = _stat(bh, "coin")
	men_lbl = _stat(bh, "men")
	day_lbl = _stat(bh, "flag")
	top.add_child(bar)
	con_lbl = UI.label("", 18, UI.PARCH)
	con_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(con_lbl)
	camp_btn = UI.icon_button("tent", func():
		camping = not camping
		camp_btn.modulate = UI.BRASS if camping else Color.WHITE, 56, L.t("Accampati"))
	top.add_child(camp_btn)
	speed_btn = UI.button("x1", func():
		speed = 3.0 if speed == 1.0 else 1.0
		speed_btn.text = "x%d" % int(speed), 64, 56)
	top.add_child(speed_btn)
	top.add_child(UI.icon_button("save", _menu, 56, L.t("Menu")))
	toast = UI.label("", 22, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER)
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.offset_top = 80; toast.offset_left = -360; toast.offset_right = 360
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(toast)
	var comp := _medallion("people", L.t("Compagnia"), _company)
	comp.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	comp.offset_left = 14; comp.offset_top = -124; comp.offset_right = 124; comp.offset_bottom = -14
	hud.add_child(comp)
	var chron := _medallion("map", L.t("Cronaca"), _chronicle)
	chron.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	chron.offset_left = -124; chron.offset_top = -124; chron.offset_right = -14; chron.offset_bottom = -14
	hud.add_child(chron)

func _stat(box: HBoxContainer, g: String) -> Label:
	var gl := Glyph.new()
	gl.kind = g
	gl.custom_minimum_size = Vector2(30, 30)
	box.add_child(gl)
	var l := UI.label("", 22)
	box.add_child(l)
	return l

func _medallion(glyph: String, tip: String, cb: Callable) -> Button:
	var m := Button.new()
	m.custom_minimum_size = Vector2(110, 110)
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
	g.offset_left = 28; g.offset_top = 22; g.offset_right = -28; g.offset_bottom = -32
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(g)
	var l := UI.label(tip, 16, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER)
	l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -30; l.offset_bottom = -8
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(l)
	return m

func _label_at(w: Vector3, text: String, col: Color, size := 18) -> void:
	if cam.is_position_behind(w):
		return
	var p := cam.unproject_position(w) * float(svc.stretch_shrink)
	var f := get_theme_default_font()
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := p - Vector2(tw * 0.5, 0)
	names.draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.85))
	names.draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _draw_names() -> void:
	for t in c.towns:
		_label_at(Vector3(t["x"], _h(t["x"], t["y"]) + 7.0, t["y"]), t["name"], UI.PARCH, 20)
	for p in c.parties:
		var hostile: bool = p["kind"] != "player" and c.at_war("player", p["f"])
		var n: Node3D = party_nodes.get(int(p["id"]))
		if n == null:
			continue
		var col := UI.RED.lightened(0.35) if hostile else (UI.BRASS if p["kind"] == "player" else UI.PARCH)
		_label_at(n.position + Vector3(0, 11.0, 0), "%s  %d" % [L.t(p["name"]), c.men(p)], col, 16)

func _hud_update(delta: float) -> void:
	names.queue_redraw()
	var m := c.me()
	gold_lbl.text = str(c.gold)
	men_lbl.text = str(c.men(m))
	var hr := int(fmod(c.hours, 24.0))
	day_lbl.text = L.t("Giorno %d, ore %d") % [c.day(), hr]
	if c.contract.is_empty():
		con_lbl.text = L.t("Nessuna condotta")
	else:
		con_lbl.text = L.t("Condotta: %s fino al giorno %d") % [L.faction_name(c.contract["f"]), int(c.contract["until"])]
	if toast_t > 0:
		toast_t -= delta
		toast.modulate.a = clampf(toast_t, 0, 1)

func _toast(t: String) -> void:
	toast.text = t
	toast_t = 4.0

# ---------------------------------------------------------------- input
func _ground(screen: Vector2) -> Vector2:
	var vp := screen / float(svc.stretch_shrink)
	var o := cam.project_ray_origin(vp)
	var d := cam.project_ray_normal(vp)
	var t := 0.0
	var p := o
	for k in 200:
		p = o + d * t
		if p.y <= _h(p.x, p.z) + 0.2:
			break
		t += maxf(0.6, (p.y - _h(p.x, p.z)) * 0.6)
	return Vector2(p.x, p.z)

func _on_input(e: InputEvent) -> void:
	if modal != null:
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			dist = clampf(dist * 0.9, 40, 420)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			dist = clampf(dist * 1.1, 40, 420)
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			touches[e.index] = e.position
			if touches.size() == 1:
				drag_start = e.position
				dragging = false
			else:
				var v := touches.values()
				pinch0 = (v[0] as Vector2).distance_to(v[1])
		else:
			touches.erase(e.index)
			if touches.is_empty() and not dragging:
				_tap(e.position)
			if touches.is_empty():
				dragging = false
	elif e is InputEventScreenDrag:
		touches[e.index] = e.position
		if touches.size() >= 2:
			var v := touches.values()
			var d := (v[0] as Vector2).distance_to(v[1])
			if pinch0 > 10:
				dist = clampf(dist * pinch0 / maxf(10, d), 40, 420)
			pinch0 = d
			dragging = true
			return
		if e.position.distance_to(drag_start) > 14:
			dragging = true
			follow = false
			var k := dist / 500.0 * float(svc.stretch_shrink) * 0.5
			pivot += Vector3(-e.relative.x * cos(yaw) - e.relative.y * sin(yaw) * -1.0, 0, e.relative.x * sin(yaw) - e.relative.y * cos(yaw)) * k

func _tap(screen: Vector2) -> void:
	var p := _ground(screen)
	follow = true
	camping = false
	camp_btn.modulate = Color.WHITE
	goal_town = -1
	for t in c.towns:
		if Vector2(t["x"], t["y"]).distance_to(p) < 7.0:
			c.move_to(t["x"], t["y"] + 4.0)
			goal_town = int(t["id"])
			if Vector2(c.me()["x"], c.me()["y"]).distance_to(Vector2(t["x"], t["y"])) < 7.0:
				_open_town(goal_town)
				goal_town = -1
			Sfx.play("order")
			return
	for q in c.parties:
		if q["kind"] != "player" and Vector2(q["x"], q["y"]).distance_to(p) < 5.0:
			c.move_to(q["x"], q["y"])
			Sfx.play("order")
			return
	if c.passable(p.x, p.y):
		c.move_to(p.x, p.y)
		Sfx.play("order")
	else:
		_toast(L.t("Non si passa di lì."))

# ---------------------------------------------------------------- panels
func _modal(title: String, w := 640.0) -> VBoxContainer:
	_close()
	modal = Control.new()
	modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(modal)
	modal.add_child(UI.dim())
	var p := UI.panel(Vector2(w, 0))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(w - 30, minf(560.0, get_viewport_rect().size.y - 120))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(sc)
	var v := UI.vbox(10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	v.add_child(UI.label(title, 32, UI.BRASS, HORIZONTAL_ALIGNMENT_CENTER))
	modal.add_child(UI.center(p))
	return v

func _close() -> void:
	if modal:
		modal.queue_free()
		modal = null

func back() -> void:
	if modal:
		_close()
	else:
		_menu()

func _on_encounter(pid: int) -> void:
	var e := c.party_by_id(pid)
	if e.is_empty():
		return
	var v := _modal(L.t("Incontro!"))
	Sfx.play("drum", 0.8)
	var who := L.t(e["name"]) + "  ·  " + L.faction_name(e["f"])
	v.add_child(UI.label(who, 24, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
	var pw: float = c.power(e) / maxf(1.0, c.power(c.me()))
	var est := L.t("Più deboli di noi") if pw < 0.8 else (L.t("Forze pari") if pw < 1.25 else L.t("Più forti di noi"))
	v.add_child(UI.label("%d %s  ·  %s" % [c.men(e), L.t("uomini"), est], 22, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
	if e["kind"] == "lord":
		v.add_child(UI.label(L.t("Generale: ") + L.t(["Recluta", "Capitano", "Veterano", "Maestro di guerra"][clampi(int(e["rank"]), 0, 3)]), 20, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
	var units := {}
	for r in e["regs"]:
		units[r["type"]] = int(units.get(r["type"], 0)) + int(r["men"])
	var txt := ""
	for k in units:
		txt += "%s %d   " % [L.unit_name(k), units[k]]
	var l := UI.label(txt, 18, Color(UI.PARCH, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(l)
	v.add_child(UI.primary(L.t("Schierati e combatti"), func():
		_close()
		Game.save_campaign()
		Game.start_battle(c.battle_cfg(pid, Settings.max_per_side), "campaign")))
	v.add_child(UI.button(L.t("Lascia fare ai capitani"), func():
		var res := c.autoresolve(pid)
		c.apply_battle(pid, res)
		Game.save_campaign()
		_close()
		_toast(Game.note_text(c.chron[-1]))))
	v.add_child(UI.button(L.t("Ripiega"), func():
		_toast(L.t(c.flee(pid)))
		_close()))

func _open_town(tid: int) -> void:
	var t: Dictionary = c.towns[tid]
	var v := _modal(t["name"])
	v.add_child(UI.label(L.faction_name(t["f"]) + "  ·  " + L.t("Guarnigione") + " " + str(t["garrison"]), 20, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
	if not c.can_enter(t):
		v.add_child(UI.label(L.t("Le porte restano chiuse: qui sei un nemico."), 22, UI.RED, HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(UI.button(L.t("Vai via"), _close))
		return
	v.add_child(UI.label(L.t("Reclute"), 26, UI.BRASS))
	if t["pool"].is_empty():
		v.add_child(UI.label(L.t("Nessuno da arruolare. Torna fra qualche giorno."), 20))
	for u in t["pool"].keys():
		var h := UI.hbox(10)
		var g := Glyph.new()
		g.kind = Glyph.for_unit(u)
		g.custom_minimum_size = Vector2(36, 36)
		h.add_child(g)
		var l := UI.label("%s  ·  %d %s" % [L.unit_name(u), int(t["pool"][u]), L.t("uomini")], 21)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var cost := c.recruit_cost(tid, u)
		var b := UI.button(L.t("Arruola") + " %d" % cost, func():
			var err := c.recruit(tid, u)
			if err != "":
				_toast(L.t(err))
			else:
				Sfx.play("drum", 0.5)
			_open_town(tid), 200, 48)
		b.disabled = c.gold < cost
		h.add_child(b)
		v.add_child(h)
	var rc := c.refit_cost()
	if rc > 0:
		var b := UI.button(L.t("Completa i ranghi") + " (%d)" % rc, func():
			if c.refit():
				_toast(L.t("I reparti sono di nuovo al completo."))
			_open_town(tid))
		b.disabled = c.gold < rc
		v.add_child(b)
	v.add_child(UI.label(L.t("Condotta"), 26, UI.BRASS))
	if c.contract.is_empty():
		var o := c.contract_offer(tid)
		var en := ""
		for f in o["enemies"]:
			en += L.faction_name(f) + "  "
		var info := UI.label(L.t("%s offre %d fiorini al giorno per %d giorni, e %d per ogni nemico battuto.") % [L.faction_name(o["f"]), o["pay"], o["days"], o["bounty"]], 20)
		info.autowrap_mode = TextServer.AUTOWRAP_WORD
		v.add_child(info)
		var e2 := UI.label(L.t("Nemici: ") + (en if en != "" else L.t("nessuno, per ora")), 18, Color(UI.PARCH, 0.8))
		v.add_child(e2)
		v.add_child(UI.button(L.t("Firma la condotta"), func():
			c.sign_contract(tid)
			_open_town(tid)))
	else:
		v.add_child(UI.label(L.t("Sei già sotto condotta con %s.") % L.faction_name(c.contract["f"]), 20))
	v.add_child(UI.primary(L.t("Esci dalla città"), func():
		Game.save_campaign()
		_close()))

func _company() -> void:
	var v := _modal(L.t("La Compagnia"), 680)
	var m := c.me()
	v.add_child(UI.label(L.t("Paga giornaliera: %d fiorini") % _upkeep(), 20, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
	for k in m["regs"].size():
		var r: Dictionary = m["regs"][k]
		var h := UI.hbox(10)
		var g := Glyph.new()
		g.kind = Glyph.for_unit(r["type"])
		g.custom_minimum_size = Vector2(36, 36)
		h.add_child(g)
		var stars := ""
		for s in int(r["xp"]):
			stars += "*"
		var l := UI.label("%s  ·  %d  %s" % [L.unit_name(r["type"]), int(r["men"]), stars], 21)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var idx: int = k
		h.add_child(UI.button(L.t("Congeda"), func():
			c.dismiss(idx)
			_company(), 150, 46))
		v.add_child(h)
	v.add_child(UI.label(L.t("Fama: %d") % c.renown, 20, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.primary(L.t("Chiudi"), _close))

func _upkeep() -> int:
	var cost := 0
	for r in c.me()["regs"]:
		cost += int(ceil(DB.unit(r["type"])["upkeep"] * float(r["men"]) / 10.0))
	return cost

func _chronicle() -> void:
	var v := _modal(L.t("Cronaca"), 700)
	var notes: Array = c.chron.duplicate()
	notes.reverse()
	for n in notes:
		var l := UI.label(L.t("Giorno") + " %d  ·  %s" % [int(n["d"]), Game.note_text(n)], 19)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		v.add_child(l)
	v.add_child(UI.label(L.t("Regni"), 26, UI.BRASS))
	for f in ["valdor", "serrata", "lagune", "orsini"]:
		var n := c.towns.filter(func(t): return t["f"] == f).size()
		var st := L.t("ostile") if c.hostile_to_player(f) else L.t("in pace")
		v.add_child(UI.label("%s  ·  %d %s  ·  %s" % [L.faction_name(f), n, L.t("città"), st], 20))
	v.add_child(UI.primary(L.t("Chiudi"), _close))

func _menu() -> void:
	var v := _modal(L.t("Menu"), 460)
	v.add_child(UI.button(L.t("Salva"), func():
		Game.save_campaign()
		_toast(L.t("Partita salvata."))
		_close()))
	v.add_child(UI.button(L.t("Impostazioni"), func():
		Game.save_campaign()
		Game.goto("settings")))
	v.add_child(UI.button(L.t("Salva ed esci"), func():
		Game.save_campaign()
		Game.goto("menu")))
	v.add_child(UI.primary(L.t("Riprendi"), _close))
