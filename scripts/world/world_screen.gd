extends Control
## Campaign map: a pixelated 3D land of realms. Tap to march, tap a town to enter, tap an army to meet it.
## Time runs while the company marches (or camps).

const VSCALE := 16.0
var c: Campaign
var svc: SubViewportContainer
var cam: Camera3D
var pivot := Vector3.ZERO
var dist := 95.0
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
var goal_site := -1
var goal_party := -1
var site_nodes := {}
var food_lbl: Label
var lvl_lbl: Label
var weather_fx: CPUParticles3D
var weather_now := ""

func _ready() -> void:
	theme = UI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	c = Game.campaign
	c.encounter.connect(_on_encounter)
	c.road_event.connect(_on_road_event)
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
	elif c.event >= 0:
		_on_road_event(c.event)

# ---------------------------------------------------------------- 3D
func _build_world() -> void:
	svc = SubViewportContainer.new()
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.stretch_shrink = clampi(Settings.pixel_scale, 1, 6)
	svc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if Settings.pixel_scale > 1 else CanvasItem.TEXTURE_FILTER_LINEAR
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)
	var vp := SubViewport.new()
	vp.msaa_3d = Viewport.MSAA_2X
	svc.add_child(vp)
	world3d = Node3D.new()
	vp.add_child(world3d)
	world_env = Look.environment("Sereno", true)
	world3d.add_child(world_env)
	world3d.add_child(Look.sun(260.0))
	cam = Camera3D.new()
	cam.fov = 40
	cam.far = 3000
	vp.add_child(cam)
	cam.current = true
	_terrain()
	# towns
	for t in c.towns:
		var n := Node3D.new()
		n.position = Vector3(t["x"], _h(t["x"], t["y"]), t["y"])
		n.scale = Vector3.ONE * 1.25
		world3d.add_child(n)
		town_nodes[int(t["id"])] = n
		_town_meshes(n, t)
	for st in c.sites:
		var n := Node3D.new()
		n.position = Vector3(st["x"], _h(st["x"], st["y"]), st["y"])
		n.scale = Vector3.ONE * 0.7
		world3d.add_child(n)
		site_nodes[int(st["id"])] = n
		_site_meshes(n, st)
	_weather_particles()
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
	return _lift(c.height(x, y))

## land height on screen: gentle plains, mountains that really rise
func _lift(h: float) -> float:
	if h <= 0.0:
		return h * 0.6 * VSCALE
	var m := maxf(0.0, h - 0.3)
	return h * VSCALE + m * m * 70.0

## Faceted low-poly land: every triangle has its own flat normal and colour (meadows, fields near
## towns, woods, rock on the steep slopes, snow on the peaks, beaches, dirt roads).
func _terrain() -> void:
	var RES := 300
	var step := Campaign.SIZE / RES
	var fn := FastNoiseLite.new()
	fn.seed = c.seed + 5
	fn.frequency = 0.025
	var fields := FastNoiseLite.new()
	fields.seed = c.seed + 9
	fields.noise_type = FastNoiseLite.TYPE_CELLULAR
	fields.frequency = 0.09
	var rng := RandomNumberGenerator.new()
	rng.seed = c.seed
	# roads between nearby towns
	var roads: Array = []
	for t in c.towns:
		var near: Array = c.towns.duplicate()
		near.sort_custom(func(a1, b1): return Vector2(a1["x"], a1["y"]).distance_to(Vector2(t["x"], t["y"])) < Vector2(b1["x"], b1["y"]).distance_to(Vector2(t["x"], t["y"])))
		for k in range(1, mini(3, near.size())):
			if Vector2(near[k]["x"], near[k]["y"]).distance_to(Vector2(t["x"], t["y"])) < 120.0:
				roads.append([Vector2(t["x"], t["y"]), Vector2(near[k]["x"], near[k]["y"])])
	var P := func(i: int, j: int) -> Vector3:
		var x := i * step
		var y := j * step
		var h := c.height(x, y)
		return Vector3(x, _lift(h), y)
	var pts: Array = []
	for j in RES + 1:
		var row: Array = []
		for i in RES + 1:
			row.append(P.call(i, j))
		pts.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trees: Array = []
	var pines: Array = []
	var birches: Array = []
	var rocks: Array = []
	for j in RES:
		for i in RES:
			var a: Vector3 = pts[j][i]
			var b: Vector3 = pts[j][i + 1]
			var cc: Vector3 = pts[j + 1][i]
			var d: Vector3 = pts[j + 1][i + 1]
			var tris := [[a, b, d], [a, d, cc]] if (i + j) % 2 == 0 else [[a, b, cc], [b, d, cc]]
			for tri in tris:
				var p0: Vector3 = tri[0]
				var p1: Vector3 = tri[1]
				var p2: Vector3 = tri[2]
				var cen := (p0 + p1 + p2) / 3.0
				var nrm := (p2 - p0).cross(p1 - p0).normalized()
				if nrm.y < 0.0:
					nrm = -nrm
				var col := _land_colour(cen, nrm, fn, fields, roads, rng)
				for v in [p0, p1, p2]:
					st.set_color(col)
					st.set_normal(nrm)
					st.add_vertex(v)
			# vegetation and stones for this cell
			var cx := (i + 0.5) * step
			var cy := (j + 0.5) * step
			var h := c.height(cx, cy)
			var nv := fn.get_noise_2d(cx, cy)
			if h > 0.05 and h < 0.5 and not _near_road(Vector2(cx, cy), roads, 4.0) and not _near_town(Vector2(cx, cy), 13.0):
				var wood := nv > 0.15 or h > 0.33
				var dens := 0.42 if wood else 0.025
				if rng.randf() < dens:
					var tx := cx + rng.randf_range(-1.0, 1.0)
					var ty := cy + rng.randf_range(-1.0, 1.0)
					var tp := Vector3(tx, _h(tx, ty), ty)
					if h > 0.32 or rng.randf() < 0.2:
						pines.append(tp)
					elif rng.randf() < 0.18:
						birches.append(tp)
					else:
						trees.append(tp)
			if h > 0.38 and h < 0.62 and rng.randf() < 0.08:
				rocks.append(Vector3(cx, _h(cx, cy), cy))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var gm := StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo = true
	gm.roughness = 0.95
	gm.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mi.material_override = gm
	world3d.add_child(mi)
	# sea
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(Campaign.SIZE * 3, Campaign.SIZE * 3)
	pm.subdivide_width = 60
	pm.subdivide_depth = 60
	sea.mesh = pm
	sea.position = Vector3(Campaign.SIZE * 0.5, 0.25, Campaign.SIZE * 0.5)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/water.gdshader")
	sea.material_override = sm
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world3d.add_child(sea)
	_scatter_map(MeshKit.tree(false, c.seed), trees, rng, 0.55, 0.9)
	_scatter_map(MeshKit.pine(), pines, rng, 0.6, 1.0)
	_scatter_map(MeshKit.birch(c.seed), birches, rng, 0.55, 0.85)
	_scatter_map(MeshKit.rock(), rocks, rng, 0.8, 1.8)
	_river_meshes()
	_realm_overlay()

func _land_colour(cen: Vector3, nrm: Vector3, fn: FastNoiseLite, fields: FastNoiseLite, roads: Array, rng: RandomNumberGenerator) -> Color:
	var h := c.height(cen.x, cen.z)
	var n := fn.get_noise_2d(cen.x, cen.z)
	var jit := rng.randf_range(-0.035, 0.035)
	var col: Color
	if h < -0.02:
		col = Color(0.5, 0.48, 0.36)
	elif h < 0.035:
		col = Color(0.86, 0.79, 0.58)
	elif h > 0.66 and nrm.y > 0.55:
		col = Color(0.9, 0.91, 0.94)
	elif nrm.y < 0.72 or h > 0.46:
		col = Color(0.42, 0.39, 0.34).lerp(Color(0.55, 0.52, 0.45), n * 0.5 + 0.5)
	else:
		col = Color(0.27, 0.43, 0.15).lerp(Color(0.41, 0.52, 0.19), n * 0.5 + 0.5)
		if h > 0.3 or n > 0.15:
			col = col.lerp(Color(0.2, 0.33, 0.14), 0.55)
		# fields around the towns: a patchwork of crops
		if _near_town(Vector2(cen.x, cen.z), 30.0) and h < 0.3:
			var f := fields.get_noise_2d(cen.x, cen.z)
			if f > 0.2:
				col = Color(0.78, 0.68, 0.36)
			elif f > -0.1:
				col = Color(0.58, 0.56, 0.28)
			elif f > -0.35:
				col = Color(0.55, 0.42, 0.28)
		if _near_road(Vector2(cen.x, cen.z), roads, 1.6):
			col = Color(0.64, 0.55, 0.39)
	var ao := lerpf(0.78, 1.0, clampf((nrm.y - 0.55) / 0.45, 0.0, 1.0))
	return Color((col.r + jit) * ao, (col.g + jit) * ao, (col.b + jit * 0.6) * ao)

func _river_meshes() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for rv in c.rivers:
		var path: PackedVector2Array = rv
		for k in path.size() - 1:
			var a := path[k]
			var b := path[k + 1]
			var w := lerpf(1.2, 4.5, float(k) / path.size())
			var dir := (b - a).normalized()
			var rt := Vector2(-dir.y, dir.x) * w
			var pa := [a + rt, a - rt, b - rt, b + rt]
			var v3: Array = []
			for q in pa:
				var qq: Vector2 = q
				v3.append(Vector3(qq.x, maxf(_h(qq.x, qq.y), 0.0) + 0.45, qq.y))
			for idx in [0, 2, 1, 0, 3, 2]:
				st.set_normal(Vector3.UP)
				st.set_color(Color(0.26, 0.48, 0.62))
				st.add_vertex(v3[idx])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.2
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world3d.add_child(mi)

var overlay: MeshInstance3D
var world_env: WorldEnvironment
var overlay_sig := ""

## realms painted on the land: a light wash of each realm's colour, stronger on the borders
func _realm_overlay() -> void:
	var sig := ""
	for t in c.towns:
		sig += str(t["f"]).substr(0, 2)
	if sig == overlay_sig:
		return
	overlay_sig = sig
	if overlay:
		overlay.queue_free()
	var G := 120
	var step := Campaign.SIZE / G
	var own := []
	own.resize((G + 1) * (G + 1))
	for j in G + 1:
		for i in G + 1:
			var x := i * step
			var y := j * step
			if c.height(x, y) <= 0.0:
				own[j * (G + 1) + i] = ""
				continue
			var best := ""
			var bd := 1e9
			for t in c.towns:
				var d := Vector2(t["x"], t["y"]).distance_squared_to(Vector2(x, y))
				if d < bd:
					bd = d
					best = t["f"]
			own[j * (G + 1) + i] = best if bd < 110.0 * 110.0 else ""
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in G:
		for i in G:
			var o: String = own[j * (G + 1) + i]
			if o == "":
				continue
			var border := false
			for q in [own[j * (G + 1) + i + 1], own[(j + 1) * (G + 1) + i], own[(j + 1) * (G + 1) + i + 1]]:
				if q != o:
					border = true
			var col := DB.faction_color(o)
			col.a = 0.55 if border else 0.16
			var corners := [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]
			var v3: Array = []
			for cc in corners:
				var x: float = cc.x * step
				var y: float = cc.y * step
				v3.append(Vector3(x, maxf(_h(x, y), 0.0) + 0.9, y))
			for idx in [0, 2, 1, 0, 3, 2]:
				st.set_color(col)
				st.add_vertex(v3[idx])
	overlay = MeshInstance3D.new()
	overlay.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	overlay.material_override = m
	overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world3d.add_child(overlay)

func _near_road(p: Vector2, roads: Array, w: float) -> bool:
	for rd in roads:
		if Geometry2D.get_closest_point_to_segment(p, rd[0], rd[1]).distance_to(p) < w:
			return true
	return false

func _near_town(p: Vector2, r: float) -> bool:
	for t in c.towns:
		if Vector2(t["x"], t["y"]).distance_to(p) < r:
			return true
	return false

## vegetation in 120 m chunks: far chunks are culled, so the forests can be dense up close
func _scatter_map(mesh: Mesh, pts: Array, rng: RandomNumberGenerator, s0: float, s1: float) -> void:
	if pts.is_empty():
		return
	var CH := 120.0
	var chunks := {}
	for p in pts:
		var key := Vector2i(int(p.x / CH), int(p.z / CH))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(p)
	var mat := _vc_mat()
	for key in chunks:
		var list: Array = chunks[key]
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.mesh = mesh
		m.instance_count = list.size()
		for k in list.size():
			var sc := rng.randf_range(s0, s1)
			m.set_instance_transform(k, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), list[k]))
		var tm := MultiMeshInstance3D.new()
		tm.multimesh = m
		tm.material_override = mat
		tm.visibility_range_end = 330.0
		tm.visibility_range_end_margin = 30.0
		tm.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		world3d.add_child(tm)

func _vc_mat() -> StandardMaterial3D:
	return MeshKit.material(true, 0.07)

func _town_meshes(n: Node3D, t: Dictionary) -> void:
	for ch in n.get_children():
		ch.queue_free()
	var col := DB.faction_color(t["f"])
	if t.get("kind", "town") == "castle":
		var cm := MeshInstance3D.new()
		cm.mesh = MeshKit.castle(col, int(t["id"]))
		cm.material_override = _vc_mat()
		cm.scale = Vector3.ONE * 0.75
		n.add_child(cm)
		return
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
	if t.has("capital"):
		var ch := MeshInstance3D.new()
		ch.mesh = MeshKit.cathedral()
		ch.material_override = _vc_mat()
		ch.position = Vector3(-2.0, 0, 2.0)
		ch.scale = Vector3.ONE * 0.55
		n.add_child(ch)

func _site_meshes(n: Node3D, st: Dictionary) -> void:
	var mat := _vc_mat()
	var stl := SurfaceTool.new()
	stl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(st["id"]) * 17 + 3
	match st["kind"]:
		"villaggio":
			for k in 3:
				var h := MeshInstance3D.new()
				h.mesh = MeshKit.house(Color(0.66, 0.5, 0.3), false)
				h.material_override = mat
				h.position = Vector3(cos(k * 2.1) * 2.6, 0, sin(k * 2.1) * 2.6)
				h.rotation.y = rng.randf() * TAU
				h.scale = Vector3.ONE * 0.5
				n.add_child(h)
			MeshKit.box(stl, Vector3(4, 0.05, 1), Vector3(4, 0.1, 3), Color(0.72, 0.62, 0.3))
			MeshKit.box(stl, Vector3(-4, 0.05, -1), Vector3(3, 0.1, 4), Color(0.6, 0.55, 0.28))
		"monastero":
			MeshKit.box(stl, Vector3(0, 1.2, 0), Vector3(6, 2.4, 3), Color(0.92, 0.9, 0.84))
			MeshKit.gable(stl, Vector3(0, 2.4, 0), 6, 3, 1.4, Color(0.5, 0.48, 0.5))
			MeshKit.box(stl, Vector3(2.6, 2.6, 1.6), Vector3(1.4, 5.2, 1.4), Color(0.92, 0.9, 0.84))
			MeshKit.cone(stl, Vector3(2.6, 5.2, 1.6), 1.0, 1.6, Color(0.5, 0.48, 0.5), 4)
		"locanda":
			var h := MeshInstance3D.new()
			h.mesh = MeshKit.house(Color(0.7, 0.32, 0.2), true)
			h.material_override = mat
			h.scale = Vector3.ONE * 0.7
			n.add_child(h)
			MeshKit.box(stl, Vector3(2.4, 1.6, -1.2), Vector3(0.1, 3.2, 0.1), MeshKit.WOOD)
			MeshKit.box(stl, Vector3(2.4, 2.8, -1.7), Vector3(0.08, 0.6, 0.9), UI.BRASS)
			MeshKit.box(stl, Vector3(-2.6, 0.5, 1.5), Vector3(1.2, 1.0, 1.2), MeshKit.WOOD)
		"rovina":
			for k in 6:
				var a := k * TAU / 6.0
				var hh := rng.randf_range(0.6, 3.2)
				MeshKit.obox(stl, Vector3(cos(a) * 3.0, hh * 0.5, sin(a) * 3.0), Vector3(2.6, hh, 0.6), Basis(Vector3.UP, -a + PI * 0.5), Color(0.62, 0.6, 0.56))
			MeshKit.box(stl, Vector3(0, 2.4, 0), Vector3(1.6, 4.8, 1.6), Color(0.55, 0.53, 0.5))
	var mi := MeshInstance3D.new()
	mi.mesh = stl.commit()
	mi.material_override = mat
	n.add_child(mi)

var clouds: Array = []

func _clouds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = c.seed + 77
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1, 1, 1, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for k in 10:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for q in 4:
			MeshKit.blob(st, Vector3(q * 7.0 - 10.0, rng.randf_range(-1, 2), rng.randf_range(-4, 4)), Vector3(rng.randf_range(6, 10), rng.randf_range(3, 5), rng.randf_range(5, 8)), Color(0.98, 0.98, 1.0), rng, 6, 3)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.position = Vector3(rng.randf_range(0, Campaign.SIZE), rng.randf_range(55, 75), rng.randf_range(0, Campaign.SIZE))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		world3d.add_child(mi)
		clouds.append(mi)

func _weather_particles() -> void:
	pass

func _weather_update() -> void:
	if c.weather != weather_now:
		weather_now = c.weather
		if weather_fx:
			weather_fx.queue_free()
		weather_fx = Look.precipitation(c.weather, 110.0)
		world3d.add_child(weather_fx)
	weather_fx.position = pivot + Vector3(0, 70, 0)

func _party_node(p: Dictionary) -> Node3D:
	var id := int(p["id"])
	if party_nodes.has(id):
		return party_nodes[id]
	var n := Node3D.new()
	var col := DB.faction_color(p["f"])
	var fig := MeshInstance3D.new()
	var kind := "captain" if p["kind"] == "player" or p["kind"] == "clan" else ("knight" if p["kind"] == "lord" else ("militia" if p["kind"] == "villagers" else "sword"))
	fig.mesh = _tinted(MeshKit.cart() if p["kind"] == "caravan" else MeshKit.soldier(kind), col)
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
		elif not moving and goal_site >= 0 and not camping:
			_open_site(goal_site)
			goal_site = -1
	# catching up with a party you are following: talk to it
	if goal_party >= 0 and modal == null:
		var gp := c.party_by_id(goal_party)
		if gp.is_empty():
			goal_party = -1
		else:
			c.move_to(gp["x"], gp["y"])
			if Vector2(m["x"], m["y"]).distance_to(Vector2(gp["x"], gp["y"])) < 5.5:
				goal_party = -1
				c.move_to(m["x"], m["y"])
				_talk(int(gp["id"]))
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
	_weather_update()
	if world_env:
		world_env.environment.fog_density = 0.0009 * clampf(140.0 / dist, 0.15, 1.0)
	if overlay:
		(overlay.material_override as StandardMaterial3D).albedo_color = Color(1, 1, 1, clampf((dist - 90.0) / 160.0, 0.25, 1.0))
	if Engine.get_process_frames() % 120 == 0:
		_realm_overlay()
	dest.visible = moving
	dest.position = Vector3(m["tx"], _h(m["tx"], m["ty"]) + 0.3, m["ty"])
	if follow:
		pivot = pivot.lerp(Vector3(m["x"], 0, m["y"]), 0.08)
	pivot.y = _h(pivot.x, pivot.z)
	var pitch := deg_to_rad(lerpf(30.0, 60.0, clampf((dist - 30.0) / 260.0, 0, 1)))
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
	food_lbl = _stat(bh, "food")
	day_lbl = _stat(bh, "flag")
	lvl_lbl = _stat(bh, "crown")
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
	if dist < 200.0:
		for st in c.sites:
			_label_at(Vector3(st["x"], _h(st["x"], st["y"]) + 5.0, st["y"]), L.t(st["name"]), Color(UI.PARCH, 0.85), 15)
	for t in c.towns:
		var castle: bool = t.get("kind", "town") == "castle"
		if castle and dist > 380.0:
			continue
		var tn: String = t["name"]
		if t.has("capital") and t["f"] == t["capital"]:
			tn += "  · " + L.t("capitale")
		if int(t.get("tourney", 0)) >= c.day():
			tn += "  · " + L.t("torneo")
		var lc := UI.BRASS if t["f"] == "player" else DB.faction_color(t["f"]).lerp(UI.PARCH, 0.6)
		_label_at(Vector3(t["x"], _h(t["x"], t["y"]) + 9.0, t["y"]), tn, lc, 16 if castle else 20)
	if dist > 260.0:
		for f in DB.REALMS:
			var own := c.towns.filter(func(t): return t["f"] == f)
			if own.is_empty():
				continue
			var cen := Vector3.ZERO
			for t in own:
				cen += Vector3(t["x"], 0, t["y"])
			cen /= own.size()
			_label_at(cen + Vector3(0, 30, 0), L.faction_name(f).to_upper(), DB.faction_color(f).lightened(0.35), 30)
	for p in c.parties:
		if dist > 260.0 and p["kind"] != "player" and not p.get("king", false):
			continue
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
	men_lbl.text = "%d" % c.men(m)
	var days_food := c.food / maxi(1, Cronache.food_per_day(c))
	food_lbl.text = str(days_food) + L.t("g")
	food_lbl.add_theme_color_override("font_color", UI.RED.lightened(0.3) if days_food < 3 else UI.PARCH)
	day_lbl.text = L.t("G%d %s · %s") % [c.day(), L.t(Cronache.season(c)), L.t(c.weather)]
	lvl_lbl.text = L.t("Liv. %d") % int(c.hero["lvl"]) + ("+" if int(c.hero["pts"]) > 0 else "")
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
			dist = clampf(dist * 0.9, 40, 700)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			dist = clampf(dist * 1.1, 40, 700)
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
				dist = clampf(dist * pinch0 / maxf(10, d), 40, 700)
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
	goal_site = -1
	for st in c.sites:
		if Vector2(st["x"], st["y"]).distance_to(p) < 5.0:
			c.move_to(st["x"], st["y"] + 3.0)
			goal_site = int(st["id"])
			if Vector2(c.me()["x"], c.me()["y"]).distance_to(Vector2(st["x"], st["y"])) < 6.0:
				_open_site(goal_site)
				goal_site = -1
			Sfx.play("order")
			return
	for t in c.towns:
		if Vector2(t["x"], t["y"]).distance_to(p) < 7.0:
			c.move_to(t["x"], t["y"] + 4.0)
			goal_town = int(t["id"])
			if Vector2(c.me()["x"], c.me()["y"]).distance_to(Vector2(t["x"], t["y"])) < 7.0:
				_open_town(goal_town)
				goal_town = -1
			Sfx.play("order")
			return
	goal_party = -1
	for q in c.parties:
		if q["kind"] != "player" and Vector2(q["x"], q["y"]).distance_to(p) < 5.0:
			c.move_to(q["x"], q["y"])
			goal_party = int(q["id"])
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
	v.add_child(UI.button(L.t("Parla"), func(): _talk(pid)))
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

func _tabs(v: VBoxContainer, tabs: Array, cur: String, cb: Callable) -> void:
	var h := UI.hbox(6)
	for t in tabs:
		var key: String = t[0]
		var b := UI.button(L.t(t[1]), func(): cb.call(key), 0, 48)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if key == cur:
			b.add_theme_stylebox_override("normal", UI.sb(UI.BRASS_D, UI.BRASS, 2))
		h.add_child(b)
	v.add_child(h)

func _row(v: VBoxContainer, glyph: String, text: String, btn: String, cb: Callable, enabled := true, bw := 190.0) -> void:
	var h := UI.hbox(10)
	if glyph != "":
		var g := Glyph.new()
		g.kind = glyph
		g.custom_minimum_size = Vector2(34, 34)
		h.add_child(g)
	var l := UI.label(text, 20)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	h.add_child(l)
	if btn != "":
		var b := UI.button(btn, cb, bw, 48)
		b.disabled = not enabled
		h.add_child(b)
	v.add_child(h)

func _say(t: String) -> void:
	if t != "":
		_toast(L.t(t))
	else:
		Sfx.play("drum", 0.4)

func _open_town(tid: int, tab := "reclute") -> void:
	var t: Dictionary = c.towns[tid]
	var v := _modal(t["name"], 760)
	var own: bool = t["f"] == "player"
	v.add_child(UI.label((L.t("Il tuo feudo") if own else L.faction_name(t["f"])) + "  ·  " + L.t("Guarnigione") + " " + str(t["garrison"]), 20, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
	if not c.hostile_to_player(t["f"]) and Regno.wanted(c, t["f"]):
		v.add_child(UI.label(L.t("Le guardie vi riconoscono: c'è una taglia sulla vostra testa."), 22, UI.RED, HORIZONTAL_ALIGNMENT_CENTER))
		var bt := Regno.bounty(c, t["f"])
		v.add_child(UI.primary(L.t("Paga la taglia") + " (%d)" % bt, func():
			_say(Regno.pay_bounty(c, t["f"]))
			_open_town(tid)))
		v.add_child(UI.button(L.t("Vai via"), _close))
		return
	if not c.can_enter(t):
		v.add_child(UI.label(L.t("Le porte restano chiuse: qui sei un nemico."), 22, UI.RED, HORIZONTAL_ALIGNMENT_CENTER))
		var est := Cronache.garrison_army(c, t)
		var gm := 0
		for r in est:
			gm += int(r["men"])
		v.add_child(UI.label(L.t("Difensori: circa %d uomini dietro le mura.") % gm, 20, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(UI.primary(L.t("Assedia la città"), func():
			_close()
			Game.save_campaign()
			Game.start_battle(c.siege_cfg(tid, Settings.max_per_side), "campaign")))
		v.add_child(UI.button(L.t("Vai via"), _close))
		return
	var tabs := [["reclute", "Reclute"], ["mercato", "Mercato"], ["bottega", "Bottega"], ["incarichi", "Incarichi"], ["condotta", "Condotta"]]
	if t.get("kind", "town") == "castle":
		tabs = [["reclute", "Reclute"]]
		if str(t.get("owner", "")) != "" and t["f"] != "player":
			v.add_child(UI.label(L.t("Castello di %s") % t["owner"], 19, Color(UI.PARCH, 0.85), HORIZONTAL_ALIGNMENT_CENTER))
	if not c.prisoners.is_empty():
		tabs.insert(1, ["prigionieri", "Prigionieri"])
	Mondo.progress(c, "town", tid)
	if int(t.get("tourney", 0)) >= c.day():
		tabs.insert(3, ["torneo", "Torneo"])
	if own:
		tabs.append(["feudo", "Feudo"])
	if Regno.feast_here(c, tid):
		tabs.insert(0, ["festa", "Festa"])
	_tabs(v, tabs, tab, func(k): _open_town(tid, k))
	match tab:
		"reclute":
			if t["pool"].is_empty():
				v.add_child(UI.label(L.t("Nessuno da arruolare. Torna fra qualche giorno."), 20))
			v.add_child(UI.label(L.t("Reparti: %d / %d") % [c.me()["regs"].size(), c.max_regs()], 18, Color(UI.PARCH, 0.8)))
			for u in t["pool"].keys():
				var cost := c.recruit_cost(tid, u)
				var uu: String = u
				_row(v, Glyph.for_unit(u), "%s  ·  %d %s" % [L.unit_name(u), int(t["pool"][u]), L.t("uomini")], L.t("Arruola") + " %d" % cost, func():
					_say(c.recruit(tid, uu))
					_open_town(tid, "reclute"), c.gold >= cost)
			var rc := c.refit_cost()
			if rc > 0:
				_row(v, "people", L.t("Completa i ranghi dei reparti"), "%d" % rc, func():
					if c.refit():
						_toast(L.t("I reparti sono di nuovo al completo."))
					_open_town(tid, "reclute"), c.gold >= rc)
		"mercato":
			var fp := Cronache.food_price(c, t)
			v.add_child(UI.label(L.t("Viveri: %d (bastano %d giorni)") % [c.food, c.food / maxi(1, Cronache.food_per_day(c))], 20))
			for q in [20, 60]:
				var qq: int = q
				_row(v, "food", L.t("Compra %d viveri") % q, "%d" % int(ceil(q * fp)), func():
					if not Cronache.buy_food(c, qq, fp):
						_toast(L.t("Oro insufficiente."))
					_open_town(tid, "mercato"), c.gold >= int(ceil(q * fp)), 120)
			_row(v, "horse", L.t("Fonda una carovana della compagnia (gira le città e porta guadagni)"), "1000", func():
				_say(Regno.own_caravan(c, tid))
				_open_town(tid, "mercato"), c.gold >= 1000, 110)
			v.add_child(UI.label(L.t("Merci  ·  carri %d / %d") % [Cronache.cargo_count(c), Cronache.capacity(c)], 22, UI.BRASS))
			for g in Cronache.GOODS:
				var gg: String = g
				var h := UI.hbox(8)
				var l := UI.label("%s  ·  %s %d  ·  %s %d  ·  %s %d" % [L.t(g.capitalize()), L.t("compra"), Cronache.buy_price(c, t, g), L.t("vendi"), Cronache.sell_price(c, t, g), L.t("hai"), int(c.cargo.get(g, 0))], 19)
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				h.add_child(l)
				h.add_child(UI.button("+5", func():
					_say(Cronache.trade(c, t, gg, 5))
					_open_town(tid, "mercato"), 70, 46))
				h.add_child(UI.button("-5", func():
					_say(Cronache.trade(c, t, gg, -5))
					_open_town(tid, "mercato"), 70, 46))
				v.add_child(h)
		"bottega":
			var has_ws := c.workshops.filter(func(w): return int(w["town"]) == tid)
			if has_ws.is_empty():
				var best := "vino"
				var bp := 0
				for g in t["prices"]:
					if int(t["prices"][g]) > bp:
						bp = int(t["prices"][g])
						best = g
				var bg: String = best
				_row(v, "coin", L.t("Apri una bottega di %s (rende circa %d al giorno)") % [L.t(best.capitalize()), Mondo.workshop_income(t, best)], "%d" % Mondo.WORKSHOP_COST, func():
					_say(Mondo.buy_workshop(c, tid, bg))
					_open_town(tid, "bottega"), c.gold >= Mondo.WORKSHOP_COST, 120)
			else:
				v.add_child(UI.label(L.t("La vostra bottega di %s rende %d fiorini al giorno.") % [L.t(str(has_ws[0]["good"]).capitalize()), Mondo.workshop_income(t, has_ws[0]["good"])], 20, UI.BRASS))
			v.add_child(UI.label(L.t("L'equipaggiamento del capitano conta nei duelli, nei tornei e in mischia."), 18, Color(UI.PARCH, 0.8)))
			for slot in Cronache.EQUIP:
				var items: Array = Cronache.EQUIP[slot]
				var cur := int(c.equip.get(slot, 0))
				v.add_child(UI.label(L.t(slot.capitalize()) + ": " + L.t(items[cur]["name"]), 22, UI.BRASS))
				for k in range(cur + 1, items.size()):
					var it: Dictionary = items[k]
					var ss: String = slot
					var kk: int = k
					var stats := ""
					for st in ["atk", "def", "dmg", "armor", "hp", "spd", "charge"]:
						if it.has(st):
							stats += " %s+%s" % [L.t(st), str(it[st])]
					_row(v, "sword" if slot == "arma" else ("hold" if slot == "armatura" else "horse"), L.t(it["name"]) + "  ·" + stats, "%d" % int(it["cost"]), func():
						_say(Cronache.buy_equip(c, ss, kk))
						_open_town(tid, "bottega"), c.gold >= int(it["cost"]), 120)
		"torneo":
			v.add_child(UI.label(L.t("Tre sfide contro campioni sempre più forti, in persona. Il vincitore prende il premio e la fama."), 20))
			v.add_child(UI.label(L.t("Iscrizione: 50 fiorini  ·  premio: %d") % (350 + 50 * c.diff), 20, UI.BRASS))
			v.add_child(UI.primary(L.t("Iscriviti al torneo"), func():
				if c.gold < 50:
					_toast(L.t("Oro insufficiente."))
					return
				c.gold -= 50
				_close()
				Game.save_campaign()
				Game.tourney_round = 1
				Game.tourney_town = tid
				Game.start_battle(Cronache.arena_cfg(c, 1, randi() % 99999), "tourney")))
		"condotta":
			if c.contract.is_empty():
				if t["f"] == "player":
					v.add_child(UI.label(L.t("Qui comandi tu: le condotte si firmano nelle città dei regni."), 20))
				else:
					var o := c.contract_offer(tid)
					var en := ""
					for f in o["enemies"]:
						en += L.faction_name(f) + "  "
					var info := UI.label(L.t("%s offre %d fiorini al giorno per %d giorni, e %d per ogni nemico battuto.") % [L.faction_name(o["f"]), o["pay"], o["days"], o["bounty"]], 20)
					info.autowrap_mode = TextServer.AUTOWRAP_WORD
					v.add_child(info)
					v.add_child(UI.label(L.t("Nemici: ") + (en if en != "" else L.t("nessuno, per ora")), 18, Color(UI.PARCH, 0.8)))
					v.add_child(UI.button(L.t("Firma la condotta"), func():
						c.sign_contract(tid)
						_open_town(tid, "condotta")))
			else:
				v.add_child(UI.label(L.t("Sei già sotto condotta con %s.") % L.faction_name(c.contract["f"]), 20))
		"prigionieri":
			var txt := ""
			for k in c.prisoners:
				txt += "%s %d   " % [L.unit_name(k), int(c.prisoners[k])]
			var pl := UI.label(txt, 20)
			pl.autowrap_mode = TextServer.AUTOWRAP_WORD
			v.add_child(pl)
			var rv := Mondo.ransom_value(c)
			_row(v, "coin", L.t("Vendi i prigionieri al mercante di riscatti"), "%d" % rv, func():
				_toast(L.t("Incassate %d fiorini.") % Mondo.sell_prisoners(c))
				_open_town(tid, "reclute"), true, 140)
			_row(v, "people", L.t("Offri ai prigionieri di passare con voi"), L.t("Arruola"), func():
				_say(Mondo.recruit_prisoners(c))
				_open_town(tid, "prigionieri" if not c.prisoners.is_empty() else "reclute"), true, 140)
		"incarichi":
			var q := Mondo.town_quest(c, tid)
			var mine := c.quests.filter(func(x): return int(x["town"]) == tid)
			if not mine.is_empty():
				v.add_child(UI.label(L.t("In corso: ") + L.t(mine[0]["title"]) + "  ·  " + L.t("entro il giorno %d") % int(mine[0]["until"]), 20))
			elif q.is_empty():
				v.add_child(UI.label(L.t("I notabili non hanno nulla per voi, oggi."), 20))
			else:
				v.add_child(UI.label(L.t(q["title"]), 22, UI.BRASS))
				v.add_child(UI.label(L.t("Ricompensa: %d fiorini  ·  tempo: %d giorni") % [int(q["reward"]), int(q["days"])], 20))
				v.add_child(UI.button(L.t("Accetta l'incarico"), func():
					Mondo.accept(c, q)
					_open_town(tid, "incarichi")))
		"feudo":
			Regno.fief(t)
			v.add_child(UI.label(L.t("Rendita: %d fiorini al giorno  ·  lealtà %d  ·  guarnigione massima %d") % [Regno.rent(c, t), int(t["loyal"]), Regno.garrison_cap(t)], 20))
			var th := UI.hbox(8)
			th.add_child(UI.label(L.t("Tasse:"), 20))
			for k in 3:
				var kk: int = k
				var tb := UI.button(L.t(Regno.TAX[k]), func():
					t["tax"] = kk
					_open_town(tid, "feudo"), 120, 46)
				if int(t["tax"]) == k:
					tb.add_theme_stylebox_override("normal", UI.sb(UI.BRASS_D, UI.BRASS, 2))
				th.add_child(tb)
			v.add_child(th)
			if float(t["loyal"]) < 30.0:
				v.add_child(UI.label(L.t("Il popolo mormora: con la lealtà troppo bassa la città si ribella."), 18, UI.RED))
			for bkey in Regno.BUILDINGS:
				var bk: String = bkey
				var bd: Dictionary = Regno.BUILDINGS[bkey]
				var lvl := int(t["build"][bkey])
				var bc := Regno.build_cost(t, bkey)
				_row(v, "hold", "%s %d/3  ·  %s" % [L.t(bd["name"]), lvl, L.t(bd["desc"])], "%d" % bc if lvl < 3 else "", func():
					_say(Regno.build(c, tid, bk))
					_open_town(tid, "feudo"), c.gold >= bc and lvl < 3, 110)
			v.add_child(UI.label(L.t("Governatore: ") + (L.t(Cronache.companion(t["gov"])["name"]) if str(t["gov"]) != "" else L.t("nessuno")), 20, UI.BRASS))
			for id in c.companions:
				var cid: String = id
				if t["gov"] != id:
					_row(v, "people", L.t(Cronache.companion(id)["name"]), L.t("Nomina"), func():
						Regno.set_governor(c, tid, cid)
						_open_town(tid, "feudo"), true, 110)
			_row(v, "hold", L.t("Rinforza la guarnigione (+40 uomini)"), "200", func():
				if c.gold >= 200:
					c.gold -= 200
					t["garrison"] = mini(int(t["garrison"]) + 40, Regno.garrison_cap(t))
				_open_town(tid, "feudo"), c.gold >= 200, 110)
		"festa":
			v.add_child(UI.label(L.t("Musici, banchetti e i signori di %s al completo.") % L.faction_name(c.feast["f"]), 20))
			if not c.feast.get("went", false):
				v.add_child(UI.button(L.t("Partecipa alla festa (stima, fama, conoscenze)"), func():
					_say(Regno.attend(c))
					_open_town(tid, "festa")))
			if not c.court.is_empty():
				v.add_child(UI.label(L.t("%s vi guarda dall'altra parte della sala. Corteggiamento: %d/3") % [L.t(c.court["lady"]), int(c.court["prog"])], 20, UI.BRASS))
				if int(c.court["prog"]) >= 3:
					v.add_child(UI.button(L.t("Chiedi la sua mano"), func():
						_say(Regno.propose(c))
						_open_town(tid, "festa")))
				else:
					v.add_child(UI.button(L.t("Corteggiala"), func():
						var r := Regno.woo(c)
						_toast(L.t(r["say"]))
						_open_town(tid, "festa")))
			if c.spouse != "":
				v.add_child(UI.label(L.t("Siete sposato con %s.") % L.t(c.spouse), 19, Color(UI.PARCH, 0.85)))
	v.add_child(UI.primary(L.t("Esci dalla città"), func():
		Game.save_campaign()
		_close()))

func _open_site(sid: int) -> void:
	var st: Dictionary = c.sites[sid]
	var v := _modal(L.t(st["name"]), 680)
	match st["kind"]:
		"villaggio":
			v.add_child(UI.label(L.t("Contadini diffidenti vendono grano e qualche braccio."), 20))
			for q in [20, 50]:
				var qq: int = q
				_row(v, "food", L.t("Compra %d viveri") % q, "%d" % int(q * 0.8), func():
					if not Cronache.buy_food(c, qq, 0.8):
						_toast(L.t("Oro insufficiente."))
					_open_site(sid), c.gold >= int(q * 0.8), 110)
			_row(v, "spear", L.t("Arruola una milizia di 25 contadini"), "60", func():
				if c.gold >= 60 and c.me()["regs"].size() < c.max_regs():
					c.gold -= 60
					c.me()["regs"].append({"type": "militia", "men": 25, "xp": 0})
				else:
					_toast(L.t("Non è possibile adesso."))
				_open_site(sid), c.gold >= 60, 110)
			if c.day() - int(st["used"]) >= 10:
				_row(v, "fire", L.t("Razzia il villaggio (oro e viveri, ma il regno se ne ricorderà)"), L.t("Razzia"), func():
					Cronache.raid(c, sid)
					_close()
					_toast(Game.note_text(c.chron[-1])), true, 120)
		"monastero":
			v.add_child(UI.label(L.t("I monaci curano i feriti e pregano per le anime dei caduti."), 20))
			var ready := c.day() - int(st["used"]) >= 7
			_row(v, "people", L.t("Lascia i feriti ai monaci (mezza giornata): un quarto degli uomini persi torna nei ranghi") if ready else L.t("I monaci hanno già troppi feriti: torna fra qualche giorno."), L.t("Cura") if ready else "", func():
				Cronache.monastery_heal(c, sid)
				_toast(L.t("I feriti tornano nei ranghi."))
				_open_site(sid), ready, 110)
			_row(v, "crown", L.t("Fai un'offerta al monastero (fama)"), "100", func():
				if c.gold >= 100:
					c.gold -= 100
					c.renown += 3
					_toast(L.t("I monaci pregheranno per la compagnia."))
				_open_site(sid), c.gold >= 100, 110)
		"locanda":
			v.add_child(UI.label(L.t("Fumo, vino e voci da ogni angolo del crocevia."), 20))
			var k := Cronache.companion(st["comp"])
			if not k.is_empty():
				v.add_child(UI.label(L.t(k["name"]), 24, UI.BRASS))
				var q := UI.label("«" + L.t(k["join"]) + "»", 19, Color(UI.PARCH, 0.9))
				q.autowrap_mode = TextServer.AUTOWRAP_WORD
				v.add_child(q)
				_row(v, "people", L.t(k["desc"]) + "  " + L.t("Paga: %d al giorno.") % int(k["wage"]), L.t("Ingaggia") + " %d" % int(k["cost"]), func():
					_say(Cronache.hire(c, sid))
					_open_site(sid), c.gold >= int(k["cost"]))
			else:
				v.add_child(UI.label(L.t("Nessuno cerca ingaggio, stasera."), 20))
			# rumours
			var tour := ""
			for t in c.towns:
				if int(t.get("tourney", 0)) >= c.day():
					tour = t["name"]
			if tour != "":
				v.add_child(UI.label(L.t("Si dice che a %s ci sia un torneo.") % tour, 19, Color(UI.PARCH, 0.8)))
			_row(v, "food", L.t("Offri da bere agli uomini (morale e fama)"), "40", func():
				if c.gold >= 40:
					c.gold -= 40
					c.renown += 1
					_toast(L.t("Gli uomini brindano al capitano."))
				_open_site(sid), c.gold >= 40, 110)
		"rovina":
			if st.get("lair", false):
				v.add_child(UI.label(L.t("Un covo di briganti: da qui partono le bande che infestano le strade."), 20, UI.RED))
			v.add_child(UI.label(L.t("Mura annerite, cunicoli, e forse qualcosa sepolto. O qualcuno in agguato."), 20))
			if c.maps > 0:
				v.add_child(UI.label(L.t("Avete una mappa: le probabilità sono migliori."), 18, UI.BRASS))
			v.add_child(UI.primary(L.t("Esplora le rovine"), func():
				var r := Cronache.explore(c, sid)
				if r.has("fight"):
					_close()
					_on_encounter(int(r["fight"]))
				elif r.has("empty"):
					_toast(L.t("Le rovine sono già state frugate da poco."))
				else:
					_close()
					_toast(Game.note_text(c.chron[-1]))))
	v.add_child(UI.button(L.t("Riparti"), _close))

func _on_road_event(ev: int) -> void:
	var e: Dictionary = Cronache.EVENTS[ev]
	var v := _modal(L.t("Sulla strada"), 680)
	var l := UI.label(L.t(e["t"]), 22)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(l)
	for k in e["c"].size():
		var ch: Dictionary = e["c"][k]
		var kk: int = k
		var pick := func():
			var out := Cronache.choose(c, ev, kk)
			c.event = -1
			_close()
			if out.get("duel", false):
				Game.save_campaign()
				Game.start_battle(Cronache.arena_cfg(c, 1 + c.day() / 20, randi() % 99999), "duel")
				return
			if out.has("ok"):
				var good: bool = out["ok"]
				_toast(L.t("Vi è andata bene.") if good else L.t("Non è andata come speravate."))
		v.add_child(UI.button(L.t(ch["t"]), pick, 0, 54))

func _company(tab := "reparti") -> void:
	var v := _modal(L.t("La Compagnia"), 760)
	_tabs(v, [["reparti", "Reparti"], ["capitano", "Capitano"], ["compagni", "Compagni"]], tab, func(k): _company(k))
	var m := c.me()
	match tab:
		"reparti":
			v.add_child(UI.label(L.t("Paga giornaliera: %d fiorini") % _upkeep() + "  ·  " + L.t("Reparti: %d / %d") % [m["regs"].size(), c.max_regs()], 20, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
			for k in m["regs"].size():
				var r: Dictionary = m["regs"][k]
				var stars := ""
				for s in int(r["xp"]):
					stars += "*"
				var idx: int = k
				_row(v, Glyph.for_unit(r["type"]), "%s  ·  %d  %s" % [L.unit_name(r["type"]), int(r["men"]), stars], L.t("Congeda"), func():
					c.dismiss(idx)
					_company("reparti"), true, 140)
				if Mondo.can_promote(r):
					for to in Mondo.UPGRADE[r["type"]]:
						var tt: String = to
						var pc := Mondo.promote_cost(r, to)
						_row(v, "", "      " + L.t("Promuovi a %s") % L.unit_name(to), "%d" % pc, func():
							_say(Mondo.promote(c, idx, tt))
							_company("reparti"), c.gold >= pc, 140)
			if not c.prisoners.is_empty():
				v.add_child(UI.label(L.t("Prigionieri al seguito: %d (si vendono o si arruolano in città)") % Mondo.prisoner_count(c), 19, Color(UI.PARCH, 0.85)))
		"capitano":
			var h: Dictionary = c.hero
			v.add_child(UI.label("%s  ·  %s %d  ·  %s %d  ·  %s %d" % [h["name"], L.t("livello"), int(h["lvl"]), L.t("fama"), c.renown, L.t("rango del clan"), Regno.tier(c)], 24, UI.BRASS, HORIZONTAL_ALIGNMENT_CENTER))
			var bar := ProgressBar.new()
			bar.max_value = c.xp_next()
			bar.value = int(h["xp"])
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(0, 16)
			v.add_child(bar)
			v.add_child(UI.label(L.t("Esperienza %d / %d  ·  punti da spendere: %d") % [int(h["xp"]), c.xp_next(), int(h["pts"])], 18, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
			var desc := {"comando": "Più reparti al seguito e più morale in campo.", "tattica": "I tuoi uomini colpiscono più spesso.",
				"commercio": "Paghi meno e vendi meglio.", "carisma": "Reclute meno care, regni più ben disposti.",
				"forza": "Il capitano ha più vita e colpisce più forte.", "cavalcare": "Il capitano è più veloce, la compagnia marcia meglio."}
			for sk in Campaign.SKILLS:
				var kk: String = sk
				var lv := int(h["sk"][sk])
				var dots := ""
				for q in 6:
					dots += "|" if q < lv else "."
				var tl := ""
				for ti in 2:
					tl += ("\n  " + ("[x] " if lv >= 3 * (ti + 1) else "[ ] ") + L.t(Campaign.TALENTS[sk][ti]))
				_row(v, "", "%s  %s\n%s%s" % [L.t(sk.capitalize()), dots, L.t(desc[sk]), tl], "+", func():
					c.raise_skill(kk)
					_company("capitano"), int(h["pts"]) > 0 and lv < 6, 60)
			var kit := ""
			for slot in Cronache.EQUIP:
				kit += L.t(Cronache.EQUIP[slot][int(c.equip.get(slot, 0))]["name"]) + "   "
			v.add_child(UI.label(L.t("Equipaggiamento: ") + kit, 18, Color(UI.PARCH, 0.85)))
		"compagni":
			if c.companions.is_empty():
				v.add_child(UI.label(L.t("Nessun compagno. Cercali nelle locande."), 20))
			v.add_child(UI.label(L.t("Squadre del clan: %d / %d") % [c.parties.filter(func(x): return x["kind"] == "clan").size(), Regno.max_bands(c)], 19, Color(UI.PARCH, 0.85)))
			for id in c.companions:
				var k := Cronache.companion(id)
				var cid: String = id
				_row(v, "people", "%s\n%s" % [L.t(k["name"]), L.t(k["desc"])], L.t("Affida una squadra"), func():
					_say(Regno.send_band(c, cid))
					_company("compagni"), Regno.max_bands(c) > 0, 210)
			if c.parties.filter(func(x): return x["kind"] == "clan").size() > 0:
				v.add_child(UI.button(L.t("Richiama le squadre"), func():
					Regno.recall_bands(c)
					_company("compagni")))
	v.add_child(UI.primary(L.t("Chiudi"), _close))

func _upkeep() -> int:
	var cost := 0
	for r in c.me()["regs"]:
		cost += int(ceil(DB.unit(r["type"])["upkeep"] * float(r["men"]) / 10.0))
	for id in c.companions:
		cost += int(Cronache.companion(id).get("wage", 0))
	return cost

func _chronicle(tab := "cronaca") -> void:
	var v := _modal(L.t("Cronaca"), 760)
	_tabs(v, [["cronaca", "Cronaca"], ["incarichi", "Incarichi"], ["signori", "Signori"], ["regni", "Regni"]], tab, func(k): _chronicle(k))
	if tab == "incarichi":
		if c.quests.is_empty():
			v.add_child(UI.label(L.t("Nessun incarico. Chiedi nelle città e ai signori."), 20))
		for q in c.quests:
			_row(v, "flag", "%s\n%s %d  ·  %s %d" % [L.t(q["title"]), L.t("ricompensa"), int(q["reward"]), L.t("entro il giorno"), int(q["until"])], "", func(): pass)
	elif tab == "signori":
		for k in c.lords:
			var lk: Dictionary = c.lords[k]
			if not lk.get("met", false):
				continue
			var nm: PackedStringArray = k.split("|")
			_row(v, "knight", "%s  ·  %s  ·  %s  ·  %s %d" % [nm[0], L.faction_name(nm[1]), L.t(Mondo.TRAIT_TXT[lk["trait"]]), L.t("rapporto"), int(lk["rel"])], "", func(): pass)
		if c.lords.values().filter(func(x): return x.get("met", false)).is_empty():
			v.add_child(UI.label(L.t("Non avete ancora parlato con nessun signore. Raggiungili sulla mappa."), 20))
	elif tab == "cronaca":
		var notes: Array = c.chron.duplicate()
		notes.reverse()
		for n in notes:
			var l := UI.label(L.t("Giorno") + " %d  ·  %s" % [int(n["d"]), Game.note_text(n)], 19)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD
			v.add_child(l)
	else:
		if c.vassal_of != "":
			v.add_child(UI.label(L.t("Siete vassallo di %s.") % L.faction_name(c.vassal_of), 22, UI.BRASS))
		var mine := c.towns.filter(func(t): return t["f"] == "player").size()
		if mine > 0 and c.vassal_of == "":
			var lords_mine := c.parties.filter(func(p): return p["kind"] == "lord" and p["f"] == "player").size()
			v.add_child(UI.label(L.t(Regno.realm_name(c)) + "  ·  " + L.t("signori al tuo servizio: %d") % lords_mine, 22, UI.BRASS))
		if mine > 0:
			v.add_child(UI.label(L.t("I tuoi feudi: %d città") % mine, 22, UI.BRASS))
		for f in DB.REALMS:
			var ff: String = f
			if c.fallen.has(f):
				v.add_child(UI.label(L.faction_name(f) + "  ·  " + L.t("caduto"), 20, Color(UI.PARCH, 0.5)))
				continue
			var kings := c.parties.filter(func(p): return p.get("king", false) and p["f"] == ff)
			var nl := c.parties.filter(func(p): return p["kind"] == "lord" and p["f"] == ff).size()
			var cap := c.towns.filter(func(t): return t.get("capital", "") == ff and t["f"] == ff)
			var foes: Array = []
			for g in DB.REALMS:
				if c.wars.get(c._wk(f, g), false):
					foes.append(L.faction_name(g))
			var info := "%s  ·  %s  ·  %d %s  ·  %s %d" % [(kings[0]["name"] if not kings.is_empty() else L.t("trono vacante")), (cap[0]["name"] if not cap.is_empty() else L.t("capitale perduta")), nl, L.t("signori"), L.t("forza"), int(c.realm_power(f) / 100.0)]
			var il := UI.label(info + ("\n" + L.t("In guerra con: ") + ", ".join(foes) if not foes.is_empty() else ""), 17, DB.faction_color(f).lerp(UI.PARCH, 0.55))
			il.autowrap_mode = TextServer.AUTOWRAP_WORD
			v.add_child(il)
			var n := c.towns.filter(func(t): return t["f"] == ff).size()
			var st := L.t("alleato") if c.allies.has(f) else (L.t("ostile") if c.hostile_to_player(f) else L.t("in pace"))
			var txt := "%s  ·  %d %s  ·  %s  ·  %s %d" % [L.faction_name(f), n, L.t("città"), st, L.t("stima"), int(c.rep.get(f, 0))]
			if c.hostile_to_player(f) and not (not c.contract.is_empty() and c.wars.get(c._wk(c.contract["f"], f), false)):
				var cost := Cronache.peace_cost(c, f)
				_row(v, "flag", txt, L.t("Pace") + " %d" % cost, func():
					_say(Cronache.propose_peace(c, ff))
					_chronicle("regni"), c.gold >= cost, 170)
			elif not c.allies.has(f) and not c.hostile_to_player(f):
				if Cronache.alliance_ok(c, f) or c.towns.filter(func(t): return t["f"] == "player").is_empty():
					_row(v, "flag", txt, L.t("Alleanza"), func():
						_say(Cronache.propose_alliance(c, ff))
						_chronicle("regni"), Cronache.alliance_ok(c, f), 170)
				else:
					_row(v, "flag", txt, L.t("Guerra"), func():
						Regno.declare_war(c, ff)
						_chronicle("regni"), true, 170)
			else:
				_row(v, "flag", txt, "", func(): pass)
		v.add_child(UI.label(L.t("Le alleanze chiedono stima (25) e fama (20). La pace si compra."), 17, Color(UI.PARCH, 0.75)))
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


# ---------------------------------------------------------------- talking
func _talk(pid: int, say := "") -> void:
	var p := c.party_by_id(pid)
	if p.is_empty():
		_close()
		return
	var title := L.t(p["name"])
	if p["kind"] == "lord":
		var lk := Mondo.meet(c, p)
		title += "  ·  " + L.faction_name(p["f"])
	var v := _modal(title, 760)
	if p["kind"] == "lord":
		var lk := Mondo.meet(c, p)
		v.add_child(UI.label(L.t(Mondo.TRAIT_TXT[lk["trait"]]) + "  ·  " + L.t("rapporto") + " %d" % int(lk["rel"]), 18, Color(UI.PARCH, 0.8), HORIZONTAL_ALIGNMENT_CENTER))
	var line := say if say != "" else Mondo.greeting(c, p)
	var q := UI.label("«" + L.t(line) + "»", 22, UI.PARCH)
	q.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(q)
	for o in Mondo.talk_options(c, p):
		var key: String = o[0]
		var cb := func():
			var r := Mondo.talk(c, p, key)
			if r.get("war", false):
				c.rep[p["f"]] = mini(int(c.rep.get(p["f"], 0)), -30)
			if r.get("battle", false):
				_close()
				_battle_with(pid, L.t(r["say"]))
				return
			if r.get("trade", false):
				_trade_with(pid)
				return
			if r.get("flee", false) or r.get("end", false):
				c.parties = c.parties.filter(func(x): return not x.get("gone", false))
				if r.get("flee", false):
					var e := c.party_by_id(pid)
					if not e.is_empty():
						var aw := c._land_near(e["x"], e["y"], 25.0)
						e["tx"] = aw.x
						e["ty"] = aw.y
					c.pending = -1
				_close()
				_toast(L.t(r["say"]))
				Game.save_campaign()
				return
			_talk(pid, r["say"])
		v.add_child(UI.button(L.t(o[1]), cb, 0, 54))

func _battle_with(pid: int, line: String) -> void:
	var v := _modal(L.t("Battaglia!"), 600)
	var q := UI.label("«" + line + "»", 22)
	q.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(q)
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

func _trade_with(pid: int) -> void:
	var p := c.party_by_id(pid)
	var v := _modal(L.t("Commercio"), 700)
	var g: String = p.get("good", "grano")
	var price := int(Cronache.GOODS[g]["base"] * (0.8 if Cronache.has(c, "trade") else 0.95))
	v.add_child(UI.label(L.t("Portano %s. Prezzo: %d il carico.") % [L.t(g.capitalize()), price], 20))
	_row(v, "coin", L.t("Compra 5 carichi"), "%d" % (price * 5), func():
		if c.gold >= price * 5 and Cronache.cargo_count(c) + 5 <= Cronache.capacity(c):
			c.gold -= price * 5
			c.cargo[g] = int(c.cargo.get(g, 0)) + 5
		else:
			_toast(L.t("Non è possibile adesso."))
		_trade_with(pid), c.gold >= price * 5, 120)
	if p["kind"] == "villagers":
		_row(v, "food", L.t("Compra 20 viveri"), "16", func():
			if not Cronache.buy_food(c, 20, 0.8):
				_toast(L.t("Oro insufficiente."))
			_trade_with(pid), c.gold >= 16, 120)
	v.add_child(UI.primary(L.t("Chiudi"), _close))
