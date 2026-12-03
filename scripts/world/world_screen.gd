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
	if not c.last_loot.is_empty():
		_loot_panel()
	elif c.pending >= 0 and not c.party_by_id(c.pending).is_empty():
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

var ridge: FastNoiseLite
var roll: FastNoiseLite

func _h(x: float, y: float) -> float:
	if ridge == null:
		_noises()
	var h := _smooth(x, y)
	var v := _lift(h)
	if h > 0.02:
		# ridges and valleys on the mountains, gentle rolls on the plains (view only)
		var m := clampf((h - 0.22) / 0.3, 0.0, 1.0)
		var r := 1.0 - absf(ridge.get_noise_2d(x, y))
		var r2 := 1.0 - absf(ridge.get_noise_2d(x * 2.7 + 50.0, y * 2.7))
		v += (r * r * 26.0 - 9.0) * m + (r2 * r2 * 7.0 - 2.5) * m * m
		v += roll.get_noise_2d(x, y) * 1.4 * clampf(h * 12.0, 0.0, 1.0) * (1.0 - m)
	return v

func _noises() -> void:
	ridge = FastNoiseLite.new()
	ridge.seed = c.seed + 21
	ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ridge.frequency = 0.022
	ridge.fractal_octaves = 3
	roll = FastNoiseLite.new()
	roll.seed = c.seed + 22
	roll.frequency = 0.03

## the campaign height, smoothed (Catmull-Rom) between the grid points
func _smooth(x: float, y: float) -> float:
	var NG := Campaign.NG
	var fx := clampf(x / Campaign.SIZE * (NG - 1), 0.0, NG - 1.001)
	var fy := clampf(y / Campaign.SIZE * (NG - 1), 0.0, NG - 1.001)
	var i := int(fx)
	var j := int(fy)
	var tx := fx - i
	var ty := fy - j
	var r := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	for k in 4:
		var jj := clampi(j - 1 + k, 0, NG - 1) * NG
		r[k] = BattleTerrain._cr(c.heights[jj + clampi(i - 1, 0, NG - 1)], c.heights[jj + i], c.heights[jj + mini(i + 1, NG - 1)], c.heights[jj + mini(i + 2, NG - 1)], tx)
	return BattleTerrain._cr(r[0], r[1], r[2], r[3], ty)

## land height on screen: gentle plains, mountains that really rise
func _lift(h: float) -> float:
	if h <= 0.0:
		return h * 0.6 * VSCALE
	var m := maxf(0.0, h - 0.3)
	return h * VSCALE + m * m * 70.0

## Smooth land drawn by shaders/land.gdshader: meadows, a patchwork of fields around towns and villages,
## woods, rock and snow on the mountains, beaches. Then the sea, rivers, roads, forests and farms.
func _terrain() -> void:
	var RES := 320
	var step := Campaign.SIZE / RES
	var t0 := Time.get_ticks_msec()
	_noises()
	var fn := FastNoiseLite.new()
	fn.seed = c.seed + 5
	fn.frequency = 0.025
	var rng := RandomNumberGenerator.new()
	rng.seed = c.seed
	var roads := _road_list()
	var farm := _farm_grid()
	var road_mask := _road_grid(roads)
	var W := RES + 1
	var verts := PackedVector3Array()
	var raw := PackedFloat32Array()
	verts.resize(W * W)
	raw.resize(W * W)
	for j in W:
		for i in W:
			var x := i * step
			var y := j * step
			verts[j * W + i] = Vector3(x, _h(x, y), y)
			raw[j * W + i] = _smooth(x, y)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in W:
		for i in W:
			var k := j * W + i
			var x := i * step
			var y := j * step
			var hl := verts[j * W + maxi(i - 1, 0)].y
			var hr := verts[j * W + mini(i + 1, W - 1)].y
			var hd := verts[maxi(j - 1, 0) * W + i].y
			var hu := verts[mini(j + 1, W - 1) * W + i].y
			var nrm := Vector3(hl - hr, 2.0 * step, hd - hu).normalized()
			var h := raw[k]
			var fm := _grid_at(farm, x, y) * clampf((0.3 - h) / 0.06, 0.0, 1.0) * clampf((nrm.y - 0.9) / 0.06, 0.0, 1.0)
			var wood := 0.0
			if h > 0.05 and h < 0.55:
				wood = clampf((fn.get_noise_2d(x, y) + 0.05) * 5.0, 0.0, 1.0)
				if h > 0.3:
					wood = maxf(wood, clampf((fn.get_noise_2d(x, y) + 0.35) * 5.0, 0.0, 0.8))
				wood *= 1.0 - fm
			st.set_color(Color(fm, wood, _grid_at(road_mask, x, y), 1.0))
			st.set_uv(Vector2(h, 0.0))
			st.set_normal(nrm)
			st.add_vertex(verts[k])
	for j in RES:
		for i in RES:
			var a := j * W + i
			for q in [a, a + 1, a + W + 1, a, a + W + 1, a + W]:
				st.add_index(q)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var lm := ShaderMaterial.new()
	lm.shader = load("res://shaders/land.gdshader")
	mi.material_override = lm
	world3d.add_child(mi)
	land_mat = lm
	_season_look()
	# sea: depth from a height texture of the coast, so shallows and surf follow the land
	var img := Image.create(Campaign.NG, Campaign.NG, false, Image.FORMAT_RF)
	for j in Campaign.NG:
		for i in Campaign.NG:
			img.set_pixel(i, j, Color(c.heights[j * Campaign.NG + i], 0, 0))
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(Campaign.SIZE * 3, Campaign.SIZE * 3)
	pm.subdivide_width = 90
	pm.subdivide_depth = 90
	sea.mesh = pm
	sea.position = Vector3(Campaign.SIZE * 0.5, 0.25, Campaign.SIZE * 0.5)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/water.gdshader")
	sm.set_shader_parameter("hmap", ImageTexture.create_from_image(img))
	sm.set_shader_parameter("map_size", Campaign.SIZE)
	sea.material_override = sm
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world3d.add_child(sea)
	_river_meshes()
	_road_meshes(roads)
	_forests(fn, farm, road_mask, rng)
	_farms(farm, rng)
	_realm_overlay()
	print("mappa: terreno in %d ms" % (Time.get_ticks_msec() - t0))

var land_mat: ShaderMaterial

## the land follows the seasons: dry late in the year, snow lower in winter
func _season_look() -> void:
	if land_mat == null:
		return
	var se := Cronache.season(c)
	land_mat.set_shader_parameter("snow_line", 0.42 if se == "Inverno" else (0.56 if se == "Autunno" else 0.6))
	land_mat.set_shader_parameter("season_dry", 0.8 if se == "Autunno" else (0.5 if se == "Estate" else 0.0))

## roads between nearby towns (and to the villages and castles around them)
func _road_list() -> Array:
	var roads: Array = []
	var seen := {}
	for t in c.towns:
		var near: Array = c.towns.duplicate()
		var tp := Vector2(t["x"], t["y"])
		near.sort_custom(func(a1, b1): return Vector2(a1["x"], a1["y"]).distance_to(tp) < Vector2(b1["x"], b1["y"]).distance_to(tp))
		for k in range(1, mini(4, near.size())):
			var np := Vector2(near[k]["x"], near[k]["y"])
			var key := "%d-%d" % [mini(int(t["id"]), int(near[k]["id"])), maxi(int(t["id"]), int(near[k]["id"]))]
			if np.distance_to(tp) < 130.0 and not seen.has(key):
				seen[key] = true
				roads.append([tp, np])
	return roads

## a coarse grid (one cell every 4 units) with values 0..1, read with bilinear filtering
const GRID := 181

func _grid_at(g: PackedFloat32Array, x: float, y: float) -> float:
	var fx := clampf(x / Campaign.SIZE * (GRID - 1), 0.0, GRID - 1.001)
	var fy := clampf(y / Campaign.SIZE * (GRID - 1), 0.0, GRID - 1.001)
	var i := int(fx)
	var j := int(fy)
	return lerpf(lerpf(g[j * GRID + i], g[j * GRID + i + 1], fx - i), lerpf(g[(j + 1) * GRID + i], g[(j + 1) * GRID + i + 1], fx - i), fy - j)

## farmland: rings of fields around towns and villages, broken up by noise
func _farm_grid() -> PackedFloat32Array:
	var g := PackedFloat32Array()
	g.resize(GRID * GRID)
	var cn := FastNoiseLite.new()
	cn.seed = c.seed + 9
	cn.frequency = 0.04
	var places: Array = []
	for t in c.towns:
		if t.get("kind", "town") == "town":
			places.append([Vector2(t["x"], t["y"]), 36.0])
		else:
			places.append([Vector2(t["x"], t["y"]), 16.0])
	for sv in c.sites:
		if sv["kind"] == "villaggio":
			places.append([Vector2(sv["x"], sv["y"]), 24.0])
	var cell := Campaign.SIZE / (GRID - 1)
	for j in GRID:
		for i in GRID:
			var p := Vector2(i * cell, j * cell)
			var best := 0.0
			for pl in places:
				var d: float = (pl[0] as Vector2).distance_to(p)
				var r: float = pl[1]
				if d < r * 1.3:
					best = maxf(best, 1.0 - smoothstep(r * 0.6, r * 1.3, d))
			best *= clampf(0.75 + cn.get_noise_2d(p.x, p.y) * 1.2, 0.0, 1.0)
			g[j * GRID + i] = best
	return g

## where the roads run (for keeping trees off them and darkening the verges)
func _road_grid(roads: Array) -> PackedFloat32Array:
	var g := PackedFloat32Array()
	g.resize(GRID * GRID)
	var cell := Campaign.SIZE / (GRID - 1)
	for rd in roads:
		var pts := _road_path(rd[0], rd[1])
		for p in pts:
			var i := int(round(p.x / cell))
			var j := int(round(p.y / cell))
			for oy in [-1, 0, 1]:
				for ox in [-1, 0, 1]:
					var ii: int = clampi(i + ox, 0, GRID - 1)
					var jj: int = clampi(j + oy, 0, GRID - 1)
					g[jj * GRID + ii] = maxf(g[jj * GRID + ii], 1.0 if (ox == 0 and oy == 0) else 0.3)
	return g

## a road winds a little between its two ends
func _road_path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var d := a.distance_to(b)
	var n := maxi(4, int(d / 2.0))
	var side := (b - a).normalized().orthogonal()
	var ph := float(int(a.x * 7.0 + b.y * 3.0) % 100)
	for k in n + 1:
		var t := float(k) / n
		var w := sin(t * PI) * (sin(t * 9.0 + ph) * 3.2 + sin(t * 23.0 + ph * 2.0) * 1.1)
		pts.append(a.lerp(b, t) + side * w)
	return pts

func _road_meshes(roads: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dirt := Color(0.6, 0.5, 0.36)
	var verge := Color(0.42, 0.42, 0.26)
	for rd in roads:
		var pts := _road_path(rd[0], rd[1])
		for k in pts.size() - 1:
			var a := pts[k]
			var b := pts[k + 1]
			if _smooth(a.x, a.y) < 0.01 or _smooth(b.x, b.y) < 0.01:
				continue
			var na := (b - a).normalized().orthogonal()
			var ws := PackedFloat32Array([-1.25, -0.7, 0.7, 1.25])
			var cs := [verge, dirt, dirt, verge]
			for q in 3:
				var p0 := a + na * ws[q]
				var p1 := a + na * ws[q + 1]
				var p2 := b + na * ws[q + 1]
				var p3 := b + na * ws[q]
				var v := [Vector3(p0.x, _h(p0.x, p0.y) + 0.18, p0.y), Vector3(p1.x, _h(p1.x, p1.y) + 0.18, p1.y),
					Vector3(p2.x, _h(p2.x, p2.y) + 0.18, p2.y), Vector3(p3.x, _h(p3.x, p3.y) + 0.18, p3.y)]
				var vc := [cs[q], cs[q + 1], cs[q + 1], cs[q]]
				for idx in [0, 1, 2, 0, 2, 3]:
					st.set_color(vc[idx])
					st.set_normal(Vector3.UP)
					st.add_vertex(v[idx])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world3d.add_child(mi)

## rivers: smoothed courses that widen towards the sea, drawn with the water shader in river mode
func _river_meshes() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for rv in c.rivers:
		var path: PackedVector2Array = _chaikin(rv, 3)
		var along := 0.0
		for k in path.size() - 1:
			var a := path[k]
			var b := path[k + 1]
			var f0 := float(k) / path.size()
			var f1 := float(k + 1) / path.size()
			var wa := lerpf(1.0, 4.2, f0)
			var wb := lerpf(1.0, 4.2, f1)
			var da := (b - a).normalized()
			var db := da if k + 2 >= path.size() else (path[k + 2] - b).normalized()
			var ra := da.orthogonal() * wa
			var rb := db.orthogonal() * wb
			var l0 := along
			along += a.distance_to(b)
			var pa := [a + ra, a - ra, b - rb, b + rb]
			var uv := [Vector2(l0, 0), Vector2(l0, 1), Vector2(along, 1), Vector2(along, 0)]
			var v3: Array = []
			for q in pa:
				var qq: Vector2 = q
				v3.append(Vector3(qq.x, maxf(_h(qq.x, qq.y), 0.0) + 0.35, qq.y))
			for idx in [0, 2, 1, 0, 3, 2]:
				st.set_normal(Vector3.UP)
				st.set_uv(uv[idx])
				st.set_color(Color(1, 1, 1))
				st.add_vertex(v3[idx])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/water.gdshader")
	m.set_shader_parameter("river", 1.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world3d.add_child(mi)

func _chaikin(src: PackedVector2Array, it: int) -> PackedVector2Array:
	var p := src
	for k in it:
		var q := PackedVector2Array()
		q.append(p[0])
		for i in p.size() - 1:
			q.append(p[i].lerp(p[i + 1], 0.25))
			q.append(p[i].lerp(p[i + 1], 0.75))
		q.append(p[p.size() - 1])
		p = q
	return p

## Forests in two levels of detail: fuller trees in chunks near the camera, simple ones far away.
## Oaks on the plains, firs on the mountains, umbrella pines and olives by the sea, cypresses near
## the towns, poplars along the rivers.
func _forests(fn: FastNoiseLite, farm: PackedFloat32Array, road_mask: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var dens := Settings.trees()
	var sp := {"oak": [], "fir": [], "pine": [], "olive": [], "cypress": [], "poplar": [], "birch": [], "chestnut": [], "willow": [], "fruit": []}
	var step := 1.7
	var n := int(Campaign.SIZE / step)
	for j in n:
		for i in n:
			var x := (i + rng.randf()) * step
			var y := (j + rng.randf()) * step
			var h := _smooth(x, y)
			if h < 0.03 or h > 0.6:
				continue
			if _grid_at(road_mask, x, y) > 0.55 or _near_town(Vector2(x, y), 10.0):
				continue
			var fm := _grid_at(farm, x, y)
			var nv := fn.get_noise_2d(x, y)
			var wood := nv > 0.0 or (h > 0.3 and nv > -0.3)
			var p_tree := 0.0
			if wood and fm < 0.45:
				p_tree = minf(1.0, 1.3 * dens) * (1.0 if h < 0.48 else 0.45) * (1.0 - fm * 0.8)
			elif fm > 0.3:
				p_tree = 0.05 * dens
			else:
				p_tree = 0.02 * dens
			if rng.randf() > p_tree:
				continue
			var p := Vector3(x, _h(x, y) - 0.15, y)
			var r := rng.randf()
			if h > 0.4:
				sp["fir"].append(p)
			elif h > 0.3:
				sp["fir" if r < 0.5 else "oak"].append(p)
			elif h < 0.1 and not wood:
				sp["pine" if r < 0.55 else "olive"].append(p)
			elif fm > 0.3:
				# along the field edges: hedgerow trees
				sp["cypress" if r < 0.45 else ("oak" if r < 0.75 else "fruit")].append(p)
			elif h < 0.1:
				sp["pine" if r < 0.45 else "oak"].append(p)
			elif h > 0.18:
				sp["chestnut" if r < 0.45 else ("oak" if r < 0.85 else "birch")].append(p)
			else:
				sp["oak" if r < 0.7 else ("chestnut" if r < 0.9 else "birch")].append(p)
	for rv in c.rivers:
		var path: PackedVector2Array = rv
		for k in range(2, path.size() - 2, 2):
			if rng.randf() > 0.55 * dens:
				continue
			var a := path[k]
			var side := (path[k + 1] - a).normalized().orthogonal() * (5.5 + rng.randf() * 2.0) * (1.0 if rng.randf() < 0.5 else -1.0)
			var q := a + side
			if _smooth(q.x, q.y) > 0.03:
				sp["poplar" if rng.randf() < 0.6 else "willow"].append(Vector3(q.x, _h(q.x, q.y) - 0.15, q.y))
	# olive groves and orchards: trees in a grid on their plots
	var done := {}
	var fstep := 2.0
	for j in int(Campaign.SIZE / fstep):
		for i in int(Campaign.SIZE / fstep):
			var x := i * fstep
			var y := j * fstep
			if _grid_at(farm, x, y) < 0.55:
				continue
			var fa := Places.field_at(Vector2(x, y))
			if fa[0] != "orchard":
				continue
			var key := "%d_%d_%d" % [int(fa[1] * 1000), int(fa[2].x), int(fa[2].y)]
			if done.has(key):
				continue
			done[key] = true
			var olive := Places.hash12(fa[2] + Vector2(7.0, 3.0)) < 0.6
			for a in 3:
				for b in 2:
					var q := Places.field_point(fa[1], fa[2], (a + 0.5) / 3.0, (b + 0.5) / 2.0)
					var hh := _smooth(q.x, q.y)
					if hh > 0.04 and hh < 0.3 and not _near_town(q, 9.0):
						sp["olive" if olive else "fruit"].append(Vector3(q.x, _h(q.x, q.y) - 0.1, q.y))
	var total := 0
	for k in sp:
		total += (sp[k] as Array).size()
	print("mappa: %d alberi" % total)
	var mat := Flora.material()
	mat.set_shader_parameter("wind", 0.6)
	var near := {"oak": Flora.oak(c.seed, 1), "fir": Flora.fir(c.seed, 1), "pine": Flora.stone_pine(c.seed, 1), "olive": Flora.olive(c.seed, 1),
		"cypress": Flora.cypress(c.seed, 1), "poplar": Flora.poplar(c.seed, 1), "birch": Flora.birch(c.seed, 1),
		"chestnut": Flora.chestnut(c.seed, 1), "willow": Flora.willow(c.seed, 1), "fruit": Flora.fruit_tree(c.seed, 1)}
	var far := {"oak": Flora.far("broad"), "fir": Flora.far("fir"), "pine": Flora.far("umbrella"), "olive": Flora.far("olive"),
		"cypress": Flora.far("column"), "poplar": Flora.far("column_light"), "birch": Flora.far("broad_light"),
		"chestnut": Flora.far("chestnut"), "willow": Flora.far("willow"), "fruit": Flora.far("fruit")}
	for k in sp:
		_chunked(sp[k], near[k], far[k], mat, rng, 0.55 if k in ["olive", "fruit"] else 0.85, 0.75 if k in ["olive", "fruit"] else 1.3)
	_vineyards(farm, mat, rng)
	_life(farm, rng)

## near chunks of 150 units drawn up to 250 from the camera, far chunks of 240 units beyond that
func _chunked(pts: Array, near_mesh: Mesh, far_mesh: Mesh, mat: Material, rng: RandomNumberGenerator, s0 := 0.85, s1 := 1.3) -> void:
	if pts.is_empty():
		return
	for lvl in 2:
		var CH := 150.0 if lvl == 0 else 240.0
		var chunks := {}
		for p in pts:
			var key := Vector2i(int(p.x / CH), int(p.z / CH))
			if not chunks.has(key):
				chunks[key] = []
			chunks[key].append(p)
		var r2 := RandomNumberGenerator.new()
		r2.seed = rng.seed
		for key in chunks:
			var list: Array = chunks[key]
			var mi := Flora.scatter(world3d, near_mesh if lvl == 0 else far_mesh, list, r2, s0, s1, mat)
			if lvl == 0:
				mi.visibility_range_end = 200.0
				mi.visibility_range_end_margin = 15.0
			else:
				mi.visibility_range_begin = 185.0
				mi.visibility_range_begin_margin = 15.0

## vineyards: rows of vines on their plots (drawn only near the camera)
func _vineyards(farm: PackedFloat32Array, mat: Material, rng: RandomNumberGenerator) -> void:
	var done := {}
	var rows: Array = []
	var fstep := 2.0
	for j in int(Campaign.SIZE / fstep):
		for i in int(Campaign.SIZE / fstep):
			var x := i * fstep
			var y := j * fstep
			if _grid_at(farm, x, y) < 0.55:
				continue
			var fa := Places.field_at(Vector2(x, y))
			if fa[0] != "vines":
				continue
			var key := "%d_%d_%d" % [int(fa[1] * 1000), int(fa[2].x), int(fa[2].y)]
			if done.has(key):
				continue
			done[key] = true
			for k in 9:
				var a := Places.field_point(fa[1], fa[2], (k + 0.5) / 9.0, 0.08)
				var b := Places.field_point(fa[1], fa[2], (k + 0.5) / 9.0, 0.92)
				var m := (a + b) * 0.5
				var hh := _smooth(m.x, m.y)
				if hh < 0.04 or hh > 0.3 or _near_town(m, 9.0):
					continue
				rows.append([Vector3(m.x, _h(m.x, m.y) - 0.05, m.y), a.distance_to(b), atan2(b.x - a.x, b.y - a.y)])
	if rows.is_empty():
		return
	var mesh := Flora.vine_row(c.seed)
	var CH := 120.0
	var chunks := {}
	for r in rows:
		var p: Vector3 = r[0]
		var key := Vector2i(int(p.x / CH), int(p.z / CH))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(r)
	for key in chunks:
		var list: Array = chunks[key]
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_custom_data = true
		m.use_colors = true
		m.mesh = mesh
		m.instance_count = list.size()
		for k in list.size():
			var r: Array = list[k]
			var b := Basis(Vector3.UP, r[2]).scaled(Vector3(0.9, 0.7, r[1]))
			m.set_instance_transform(k, Transform3D(b, r[0]))
			m.set_instance_custom_data(k, Color(rng.randf() * 0.3, rng.randf(), rng.randf(), 1))
			m.set_instance_color(k, Color.WHITE)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = m
		mi.material_override = mat
		mi.visibility_range_end = 170.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world3d.add_child(mi)
	print("mappa: %d filari di vite" % rows.size())

## life in the countryside: peasants at work in the fields, flocks of sheep, cows by the farms
func _life(farm: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var men: Array = []
	var sheep: Array = []
	var cows: Array = []
	var homes: Array = []
	for sv in c.sites:
		if sv["kind"] == "villaggio":
			homes.append(Vector2(sv["x"], sv["y"]))
	for t in c.towns:
		homes.append(Vector2(t["x"], t["y"]))
	for hp in homes:
		# a few peasants in the nearby plots
		for k in 4:
			var p: Vector2 = hp + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(12.0, 26.0)
			var fa := Places.field_at(p)
			if _grid_at(farm, p.x, p.y) > 0.5 and fa[0] in ["wheat", "plough", "young"] and _smooth(p.x, p.y) > 0.04:
				men.append([p, rng.randf() * TAU])
		# a flock on the grass beyond the fields, with its shepherd
		if rng.randf() < 0.7:
			var fp: Vector2 = hp + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(26.0, 40.0)
			var fh := _smooth(fp.x, fp.y)
			if fh > 0.05 and fh < 0.4:
				for k in rng.randi_range(7, 14):
					sheep.append([fp + Vector2(rng.randf_range(-3.5, 3.5), rng.randf_range(-3.5, 3.5)), rng.randf() * TAU])
				men.append([fp + Vector2(4.0, 0.0), rng.randf() * TAU])
		if rng.randf() < 0.6:
			var cp: Vector2 = hp + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(14.0, 22.0)
			if _smooth(cp.x, cp.y) > 0.05:
				for k in rng.randi_range(2, 4):
					cows.append([cp + Vector2(rng.randf_range(-2.5, 2.5), rng.randf_range(-2.5, 2.5)), rng.randf() * TAU])
	var mat := _vc_mat()
	for pair in [[MeshKit.tint(Figures.soldier("peasant"), Color(0.55, 0.45, 0.3)), men, 1.1], [Figures.sheep(), sheep, 0.9], [Figures.cow(), cows, 1.0]]:
		var list: Array = pair[1]
		if list.is_empty():
			continue
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.mesh = pair[0]
		m.instance_count = list.size()
		for k in list.size():
			var p: Vector2 = list[k][0]
			var sc: float = pair[2] * rng.randf_range(0.9, 1.1)
			m.set_instance_transform(k, Transform3D(Basis(Vector3.UP, list[k][1]).scaled(Vector3(sc, sc, sc)), Vector3(p.x, _h(p.x, p.y), p.y)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = m
		mi.material_override = mat
		mi.visibility_range_end = 160.0
		world3d.add_child(mi)

## farmhouses and haystacks scattered in the fields
func _farms(farm: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var houses: Array = []
	var stacks: Array = []
	for k in 2600:
		var x := rng.randf_range(10, Campaign.SIZE - 10)
		var y := rng.randf_range(10, Campaign.SIZE - 10)
		var fm := _grid_at(farm, x, y)
		if fm < 0.45 or _near_town(Vector2(x, y), 12.0) or _smooth(x, y) < 0.04:
			continue
		if rng.randf() < 0.05:
			houses.append(Vector3(x, _h(x, y), y))
		elif rng.randf() < 0.06:
			stacks.append(Vector3(x, _h(x, y), y))
	# built at 1/0.6 scale inside a node scaled 0.6, to match the houses of the towns
	var K := 1.0 / 0.6
	var st := Arch.begin()
	for p in houses:
		var q: Vector3 = p * K
		Arch.farmhouse(st, q + Vector3(0, -0.3, 0), rng.randf() * TAU, rng)
		if rng.randf() < 0.5:
			var bx := q.x + rng.randf_range(4.0, 5.0)
			var bz := q.z + rng.randf_range(-3.0, 3.0)
			Arch.barn(st, Vector3(bx, _h(bx / K, bz / K) * K - 0.2, bz), rng.randf() * TAU)
	for p in stacks:
		var q2: Vector3 = p * K
		Arch.cylinder(st, q2, 0.7, 0.8, 7, Color(0.82, 0.7, 0.38), Arch.STRAW)
		Arch.cone(st, q2 + Vector3(0, 0.8, 0), 0.75, 1.0, 7, Color(0.84, 0.72, 0.4), Arch.STRAW)
	if houses.is_empty() and stacks.is_empty():
		return
	if arch_mat == null:
		arch_mat = Arch.material()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = arch_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * 0.6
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
	var G := 180
	var step := Campaign.SIZE / G
	var own := []
	own.resize((G + 1) * (G + 1))
	for j in G + 1:
		for i in G + 1:
			var x := i * step
			var y := j * step
			if c.height(x, y) <= 0.02:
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
			var sea := false
			for q in [own[j * (G + 1) + i + 1], own[(j + 1) * (G + 1) + i], own[(j + 1) * (G + 1) + i + 1]]:
				if q == "":
					sea = true
				elif q != o:
					border = true
			if sea:
				continue
			var col := DB.faction_color(o)
			col.a = 0.5 if border else 0.1
			var corners := [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]
			var v3: Array = []
			for cc in corners:
				var x: float = cc.x * step
				var y: float = cc.y * step
				v3.append(Vector3(x, maxf(_h(x, y), 0.0) + 1.2, y))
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

func _vc_mat() -> StandardMaterial3D:
	return MeshKit.material(true, 0.07)

var arch_mat: ShaderMaterial

## the ground under a place, in the place's own units (so houses follow the slope)
func _ground_fn(n: Node3D) -> Callable:
	var o := n.position
	var sc := n.scale.x
	return func(x: float, z: float) -> float: return (_h(o.x + x * sc, o.z + z * sc) - o.y) / sc

## a place drawn twice: full detail near the camera, a lighter version far away
func _two_lods(n: Node3D, near: ArrayMesh, far: ArrayMesh) -> void:
	if arch_mat == null:
		arch_mat = Arch.material()
	var a := MeshInstance3D.new()
	a.mesh = near
	a.material_override = arch_mat
	var r := 120.0 if Settings.quality == 0 else 200.0
	a.visibility_range_end = r
	a.visibility_range_end_margin = 15.0
	n.add_child(a)
	var b := MeshInstance3D.new()
	b.mesh = far
	b.material_override = arch_mat
	b.visibility_range_begin = r - 15.0
	b.visibility_range_begin_margin = 15.0
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(b)

func _town_meshes(n: Node3D, t: Dictionary) -> void:
	for ch in n.get_children():
		ch.queue_free()
	var col := DB.faction_color(t["f"])
	var g := _ground_fn(n)
	var seed := int(t["id"]) * 31 + 7 + c.seed
	if t.get("kind", "town") == "castle":
		_two_lods(n, Places.castle(seed, col, g, 0), Places.castle(seed, col, g, 1))
		return
	var cap := t.has("capital")
	var size := 1.15 if cap else clampf(0.85 + 0.15 * float(t.get("prosper", 1.0)), 0.9, 1.08)
	_two_lods(n, Places.town(seed, col, cap, size, g, 0), Places.town(seed, col, cap, size, g, 1))

func _site_meshes(n: Node3D, st: Dictionary) -> void:
	var g := _ground_fn(n)
	var seed := int(st["id"]) * 17 + 3 + c.seed
	match st["kind"]:
		"villaggio":
			_two_lods(n, Places.village(seed, g, 0), Places.village(seed, g, 1))
		"monastero":
			_two_lods(n, Places.abbey(seed, g, 0), Places.abbey(seed, g, 1))
		"locanda":
			_two_lods(n, Places.inn(seed, g, 0), Places.inn(seed, g, 1))
		_:
			var lair: bool = st.get("lair", false)
			_two_lods(n, Places.ruin(seed, g, lair, 0), Places.ruin(seed, g, lair, 1))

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
	var grp := Places.party(str(p["kind"]), col)
	grp.surface_set_material(0, _vc_mat())
	fig.mesh = grp
	fig.scale = Vector3.ONE * 2.3
	n.add_child(fig)
	if p["kind"] == "caravan":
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
	var m := MeshKit.tint(src, col)
	m.surface_set_material(0, _vc_mat())
	return m

# ---------------------------------------------------------------- loop
func _process(delta: float) -> void:
	var m := c.me()
	var moving := Vector2(m["x"], m["y"]).distance_to(Vector2(m["tx"], m["ty"])) > 0.6
	running = (moving or camping) and modal == null and not paused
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
		_season_look()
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
var paused := false
var inf_lbl: Label
var mor_lbl: Label
var date_lbl: Label
var nav_box: HBoxContainer
var time_btns: Array = []
var nav_t := 0.0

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
	# top left: the company at a glance
	var card := UI.card(10, Color(0.07, 0.06, 0.05, 0.82))
	card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	card.offset_left = 12; card.offset_top = 10
	hud.add_child(card)
	var v := UI.vbox(4)
	card.add_child(v)
	var title := UI.hbox(10)
	title.add_child(UI.label(str(c.hero["name"]), 20, UI.BRASS))
	lvl_lbl = UI.label("", 16, UI.MUTED)
	title.add_child(lvl_lbl)
	v.add_child(title)
	var row := UI.hbox(12)
	gold_lbl = _stat(row, "coin")
	inf_lbl = _stat(row, "crown")
	men_lbl = _stat(row, "men")
	food_lbl = _stat(row, "food")
	mor_lbl = _stat(row, "flag")
	v.add_child(row)
	con_lbl = UI.label("", 15, UI.MUTED)
	v.add_child(con_lbl)
	# top right: centre on the company, menu
	var tr := UI.hbox(8)
	tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr.offset_left = -136; tr.offset_top = 10; tr.offset_right = -12
	tr.alignment = BoxContainer.ALIGNMENT_END
	hud.add_child(tr)
	tr.add_child(UI.icon_button("target", func():
		follow = true
		var m := c.me()
		pivot = Vector3(m["x"], 0, m["y"]), 56, L.t("Centra")))
	tr.add_child(UI.icon_button("gear", _menu, 56, L.t("Menu")))
	# bottom left: time
	var tc := UI.card(8, Color(0.07, 0.06, 0.05, 0.82))
	tc.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	tc.offset_left = 12; tc.offset_bottom = -10; tc.offset_top = -112
	tc.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hud.add_child(tc)
	var tv := UI.vbox(4)
	tc.add_child(tv)
	date_lbl = UI.label("", 16, UI.PARCH)
	tv.add_child(date_lbl)
	var th := UI.hbox(6)
	tv.add_child(th)
	time_btns = []
	for k in [["pause", "Pausa"], ["play", "Avanti"], ["fast", "Veloce"]]:
		var key: String = k[0]
		var b := UI.icon_button(key, func(): _time(key), 52, L.t(k[1]))
		th.add_child(b)
		time_btns.append(b)
	camp_btn = UI.icon_button("tent", func():
		camping = not camping
		if camping:
			paused = false
		_time_marks(), 52, L.t("Aspetta qui"))
	th.add_child(camp_btn)
	# bottom centre: the book
	nav_box = UI.hbox(6)
	nav_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	nav_box.offset_left = -370; nav_box.offset_right = 470; nav_box.offset_top = -90; nav_box.offset_bottom = -8
	nav_box.alignment = BoxContainer.ALIGNMENT_CENTER
	hud.add_child(nav_box)
	_nav()
	toast = UI.label("", 22, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER)
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.offset_top = 96; toast.offset_left = -360; toast.offset_right = 360
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(toast)
	_time_marks()

func _nav() -> void:
	for ch in nav_box.get_children():
		ch.queue_free()
	var perks := Eroe.open_perks(c) + int(c.hero.get("fp", 0)) + int(c.hero.get("ap", 0))
	var promo := 0
	for r in c.me()["regs"]:
		if Mondo.can_promote(r):
			promo += 1
	var items := [["person", "Personaggio", "personaggio", str(perks) if perks > 0 else ""], ["bag", "Inventario", "inventario", ""],
		["people", "Truppe", "truppe", str(promo) if promo > 0 else ""], ["scroll", "Missioni", "missioni", str(c.quests.size()) if c.quests.size() > 0 else ""],
		["flag", "Clan", "clan", ""], ["castle", "Regno", "regno", ""], ["book", "Enciclopedia", "enciclopedia", ""]]
	for it in items:
		var key: String = it[2]
		nav_box.add_child(UI.tile(it[0], L.t(it[1]), func(): open_book(key), 112, 82, it[3]))

func _time(k: String) -> void:
	match k:
		"pause":
			paused = true
		"play":
			paused = false
			speed = 1.0
		"fast":
			paused = false
			speed = 3.0
	_time_marks()

func _time_marks() -> void:
	if time_btns.is_empty():
		return
	var act := 0 if paused else (2 if speed > 1.0 else 1)
	for k in 3:
		(time_btns[k] as Button).modulate = UI.BRASS.lightened(0.3) if k == act else Color(1, 1, 1, 0.75)
	camp_btn.modulate = UI.BRASS.lightened(0.3) if camping else Color(1, 1, 1, 0.75)

func _stat(box: HBoxContainer, g: String) -> Label:
	var gl := Glyph.new()
	gl.kind = g
	gl.custom_minimum_size = Vector2(24, 24)
	gl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(gl)
	var l := UI.label("", 19)
	box.add_child(l)
	return l

## the book over the map: character, inventory, troops, quests, clan, realm, encyclopedia
func open_book(tab: String, sub := "", town := -1) -> void:
	_close()
	var b := Libro.new()
	b.setup(self, tab, sub, town)
	modal = b
	add_child(b)

func close_book() -> void:
	_close()
	_nav()

func say(t: String) -> void:
	_toast(t)

func go_to_town(tid: int) -> void:
	_close()
	var t: Dictionary = c.towns[tid]
	c.move_to(t["x"], t["y"] + 4.0)
	goal_town = tid
	follow = true
	paused = false
	_time_marks()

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
	inf_lbl.text = str(c.influence)
	men_lbl.text = "%d" % c.men(m)
	var days_food := c.food / maxi(1, Cronache.food_per_day(c))
	food_lbl.text = str(days_food) + L.t("g")
	food_lbl.add_theme_color_override("font_color", UI.RED.lightened(0.3) if days_food < 3 else UI.PARCH)
	mor_lbl.text = str(int(c.morale))
	mor_lbl.add_theme_color_override("font_color", UI.RED.lightened(0.3) if c.morale < 30 else UI.PARCH)
	date_lbl.text = L.t("Giorno %d  ·  %s  ·  %s") % [c.day(), L.t(Cronache.season(c)), L.t(c.weather)] + ("  ·  " + L.t("in pausa") if paused else "")
	lvl_lbl.text = L.t("Liv. %d") % int(c.hero["lvl"])
	if not c.army.is_empty():
		con_lbl.text = L.t("Esercito: %d signori  ·  coesione %d") % [c.army["lords"].size(), int(c.army["cohesion"])]
	elif c.vassal_of != "":
		con_lbl.text = L.t("Vassallo di %s") % L.faction_name(c.vassal_of)
	elif c.contract.is_empty():
		con_lbl.text = L.t("Compagnia libera  ·  nessuna condotta")
	else:
		con_lbl.text = L.t("Condotta: %s fino al giorno %d") % [L.faction_name(c.contract["f"]), int(c.contract["until"])]
	nav_t -= delta
	if nav_t <= 0.0 and modal == null:
		nav_t = 2.0
		_nav()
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
	if paused:
		paused = false
	_time_marks()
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

const TOWN_PAGES := {"reclute": "Reclutamento", "mercato": "Mercato", "bottega": "Bottega", "incarichi": "Notabili", "condotta": "Condotta",
	"prigionieri": "Mercante di riscatti", "torneo": "Arena", "feudo": "Governo del feudo", "festa": "Festa", "taverna": "Taverna", "rocca": "Rocca", "notabili": "Notabili", "signori": "Signori presenti"}
const TOWN_LINES := ["Le campane chiamano al mercato; dalle botteghe arriva odore di cuoio e di ferro battuto.",
	"Bandiere sulle torri, carri alle porte, e la guardia che vi squadra dall'alto.",
	"Vicoli stretti, osterie piene e un viavai di mercanti venuti da lontano.",
	"Sulla piazza si gioca a dadi e si arruolano gli uomini: qui si trova sempre chi cerca paga."]

func _side_modal(title: String, sub: String) -> VBoxContainer:
	_close()
	modal = Control.new()
	modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(modal)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.add_child(shade)
	var p := UI.card(18, Color(0.06, 0.05, 0.045, 0.95))
	p.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	p.offset_left = 14; p.offset_top = 14; p.offset_bottom = -14; p.offset_right = 560
	modal.add_child(p)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(sc)
	var v := UI.vbox(8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	v.add_child(UI.label(title, 34, UI.BRASS))
	if sub != "":
		v.add_child(UI.label(sub, 18, UI.MUTED))
	return v

## one big menu entry, like the town menus of the great sandbox games: icon, text, a line of detail
func _entry(v: VBoxContainer, glyph: String, text: String, detail: String, cb: Callable, enabled := true) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 64 if detail != "" else 54)
	b.disabled = not enabled
	b.add_theme_stylebox_override("normal", UI.sb(Color(1, 1, 1, 0.04), UI.LINE, 1, 10, 0))
	b.add_theme_stylebox_override("hover", UI.sb(Color(UI.BRASS, 0.18), UI.BRASS, 1, 10, 0))
	b.add_theme_stylebox_override("pressed", UI.sb(Color(UI.BRASS, 0.35), UI.BRASS, 1, 10, 0))
	b.add_theme_stylebox_override("disabled", UI.sb(Color(0, 0, 0, 0.2), Color(UI.LINE, 0.15), 1, 10, 0))
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	var h := UI.hbox(12)
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12; h.offset_right = -12
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var g := Glyph.new()
	g.kind = glyph
	g.custom_minimum_size = Vector2(32, 32)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(g)
	var tv := UI.vbox(0)
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(UI.label(text, 20, UI.PARCH if enabled else UI.MUTED))
	if detail != "":
		tv.add_child(UI.label(detail, 14, UI.MUTED))
	h.add_child(tv)
	v.add_child(b)

func _town_menu(tid: int) -> void:
	var t: Dictionary = c.towns[tid]
	var own: bool = t["f"] == "player"
	var castle: bool = t.get("kind", "town") == "castle"
	var who := L.t("Il tuo feudo") if own else L.faction_name(t["f"])
	if str(t.get("owner", "")) != "" and not own:
		who += "  ·  " + L.t("signore: ") + str(t["owner"])
	if t.has("capital") and t["f"] == t["capital"]:
		who += "  ·  " + L.t("capitale")
	var v := _side_modal(t["name"], (L.t("Castello") if castle else L.t("Città")) + "  ·  " + who)
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_child(UI.chip(L.t("Guarnigione %d") % int(t["garrison"]), UI.PARCH, 14))
	Borghi.ensure_town(c, t)
	chips.add_child(UI.chip(L.t("Prosperità: %s") % L.t(Borghi.pro_label(t)), UI.BRASS, 14))
	chips.add_child(UI.chip(L.t("Cibo %d") % int(t["foodst"]), UI.GREEN if float(t["foodst"]) > 10 else UI.RED, 14))
	chips.add_child(UI.chip(L.t("Milizia %d") % int(t["mil"]), UI.PARCH, 14))
	if own:
		Regno.fief(t)
		chips.add_child(UI.chip(L.t("Lealtà %d") % int(t["loyal"]), UI.GREEN if float(t["loyal"]) >= 40 else UI.RED, 14))
		chips.add_child(UI.chip(L.t("Rendita %d") % Regno.rent(c, t), UI.BRASS, 14))
	if int(t.get("tourney", 0)) >= c.day():
		chips.add_child(UI.chip(L.t("Torneo"), UI.BRASS, 14))
	if Regno.feast_here(c, tid):
		chips.add_child(UI.chip(L.t("Festa"), UI.BRASS, 14))
	var rel := int(c.rep.get(t["f"], 0))
	if not own and t["f"] != "bandits":
		chips.add_child(UI.chip(L.t("Stima %d") % rel, UI.GREEN if rel >= 0 else UI.RED, 14))
	v.add_child(chips)
	# wanted man
	if not c.hostile_to_player(t["f"]) and Regno.wanted(c, t["f"]):
		v.add_child(UI.wrap(L.t("Le guardie vi riconoscono: c'è una taglia sulla vostra testa."), 19, UI.RED.lightened(0.3)))
		var bt := Regno.bounty(c, t["f"])
		_entry(v, "coin", L.t("Paga la taglia") + " (%d)" % bt, "", func():
			_say(Regno.pay_bounty(c, t["f"]))
			_open_town(tid), c.gold >= bt)
		v.add_child(UI.primary(L.t("Vai via"), _close))
		return
	# enemy walls: the siege camp
	if not c.can_enter(t):
		var est := Cronache.garrison_army(c, t)
		var gm := 0
		for r in est:
			gm += int(r["men"])
		v.add_child(UI.wrap(L.t("Le porte restano chiuse: qui sei un nemico. Difensori: circa %d uomini dietro le mura.") % gm, 18, UI.PARCH))
		var camp: Dictionary = c.siege_camp if int(c.siege_camp.get("town", -1)) == tid else {}
		if not camp.is_empty():
			var have: Array = []
			for k in Campaign.ENGINES:
				if int(camp.get(k, 0)) > 0:
					have.append(L.t(Campaign.ENGINES[k]["name"]) + (" x%d" % int(camp[k]) if int(camp[k]) > 1 else ""))
			v.add_child(UI.label(L.t("Campo d'assedio: giorno %d  ·  ") % int(camp.get("days", 0)) + (", ".join(have) if not have.is_empty() else L.t("nessuna macchina")), 16, UI.BRASS))
		v.add_child(UI.section(L.t("Campo d'assedio")))
		for k in Campaign.ENGINES:
			var kk: String = k
			var cost := c.engine_cost(k)
			_entry(v, "anvil", L.t("Costruisci: %s") % L.t(Campaign.ENGINES[k]["name"]) + "  (%d)" % cost, L.t(Campaign.ENGINES[k]["desc"]) + "  " + L.t("Tempo: %d ore") % int(c.engine_hours(k)), func():
				_say(c.build_engine(tid, kk))
				_open_town(tid), c.gold >= cost)
		_entry(v, "hourglass", L.t("Stringi l'assedio per un giorno"), L.t("La guarnigione patisce la fame; ma servono viveri anche a voi."), func():
			_toast(L.t(c.starve(tid)))
			_open_town(tid))
		v.add_child(UI.primary(L.t("Assalta le mura"), func():
			_close()
			Game.save_campaign()
			Game.start_battle(c.siege_cfg(tid, Settings.max_per_side), "campaign")))
		_entry(v, "retreat", L.t("Togli l'assedio"), "", func():
			c.siege_camp = {}
			_close())
		return
	Mondo.progress(c, "town", tid)
	v.add_child(UI.wrap(L.t(TOWN_LINES[(tid + c.day() / 5) % TOWN_LINES.size()]), 17, UI.PARCH))
	if Regno.feast_here(c, tid):
		_entry(v, "crown", L.t("Vai alla festa"), L.t("Signori, musici, e forse un matrimonio."), func(): _open_town(tid, "festa"))
	if castle:
		_entry(v, "people", L.t("Recluta truppe"), L.t("Reparti %d / %d  ·  volontari: %d tipi") % [c.me()["regs"].size(), c.max_regs(), t["pool"].size()], func(): _open_town(tid, "reclute"))
	else:
		var nots := Borghi.notables_at(c, "t%d" % tid)
		var favs := nots.filter(func(n): return not (n["issue"] as Dictionary).is_empty()).size()
		_entry(v, "people", L.t("Notabili: reclute e favori"), L.t("%d notabili  ·  %d chiedono un favore  ·  reparti %d / %d") % [nots.size(), favs, c.me()["regs"].size(), c.max_regs()], func(): _open_town(tid, "notabili"))
	var present := _lords_here(tid)
	if not present.is_empty():
		_entry(v, "crown", L.t("Signori presenti"), ", ".join(present.map(func(h): return str(h["name"]))), func(): _open_town(tid, "signori"))
	if own:
		_entry(v, "castle", L.t("Gestisci il feudo"), L.t("Prosperità, lealtà, cibo, cantieri, tasse, governatore"), func(): _open_town(tid, "feudo"))
	if not castle:
		_entry(v, "coin", L.t("Mercato"), L.t("Viveri, merci da commerciare, carovane"), func(): _open_town(tid, "mercato"))
	_entry(v, "sword", L.t("Armaiolo e fucina"), L.t("Armi, armature, cavalli. Vendi il bottino, forgia"), func(): open_book("inventario", "", tid))
	if not castle:
		_entry(v, "food", L.t("Taverna"), L.t("Mercenari, compagni, voci, riscatti dei prigionieri"), func(): _open_town(tid, "taverna"))
	_entry(v, "castle", L.t("Rocca") if castle else L.t("Palazzo del signore"), L.t("Condotte, incarichi dei notabili") + (", " + L.t("governo del feudo") if own else ""), func(): _open_town(tid, "rocca"))
	if not castle:
		_entry(v, "shield", L.t("Arena"), L.t("Torneo in corso!") if int(t.get("tourney", 0)) >= c.day() else L.t("Allenamento con i campioni del posto"), func(): _open_town(tid, "torneo"))
		_entry(v, "anvil", L.t("Botteghe"), L.t("Comprane una: rende ogni giorno"), func(): _open_town(tid, "bottega"))
	_entry(v, "hourglass", L.t("Aspetta qui un giorno"), L.t("Riposo per gli uomini; arrivano nuovi volontari e nuove merci"), func():
		c.advance(24.0)
		c.morale = minf(100.0, c.morale + 3.0)
		_open_town(tid))
	v.add_child(UI.primary(L.t("Esci"), func():
		Game.save_campaign()
		_close()))

func _open_town(tid: int, tab := "menu") -> void:
	var t: Dictionary = c.towns[tid]
	if tab == "menu" or not c.can_enter(t) or (not c.hostile_to_player(t["f"]) and Regno.wanted(c, t["f"])):
		_town_menu(tid)
		return
	var own: bool = t["f"] == "player"
	var v := _modal(t["name"] + "  ·  " + L.t(TOWN_PAGES.get(tab, "")), 780)
	match tab:
		"rocca":
			v.add_child(UI.wrap(L.t("Il castellano vi riceve nella sala grande. Chi governa qui decide condotte e incarichi."), 19))
			_row(v, "flag", L.t("Condotta: servire il regno da mercenari"), L.t("Apri"), func(): _open_town(tid, "condotta"))
			if t["kind"] == "town":
				_row(v, "scroll", L.t("Notabili: incarichi e favori"), L.t("Apri"), func(): _open_town(tid, "notabili"))
			if own:
				_row(v, "castle", L.t("Governo del feudo: tasse, edifici, guarnigione"), L.t("Apri"), func(): _open_town(tid, "feudo"))
			if c.vassal_of == "" and not own and t["f"] != "player" and c.contract.is_empty() and int(c.rep.get(t["f"], 0)) >= 20 and Politica.can_vassal(c):
				_row(v, "crown", L.t("Giura fedeltà a %s (diventi vassallo: influenza, leggi, eserciti)") % L.faction_name(t["f"]), L.t("Giura"), func():
					c.vassal_of = t["f"]
					c.influence += 30
					c._note("Il capitano giura fedeltà a %s.", [DB.FACTIONS[t["f"]]["name"]])
					_open_town(tid, "rocca"))
			elif c.vassal_of == "" and not own:
				v.add_child(UI.label(L.t("Per giurare fedeltà servono stima 20 con il regno e rango del clan 2."), 15, UI.MUTED))
		"taverna":
			v.add_child(UI.wrap(L.t("Fumo, vino, dadi sul tavolo. Qui si compra di tutto: spade, notizie, uomini."), 19))
			# mercenaries: a ready platoon, dearer than volunteers
			var cul: String = DB.FACTIONS.get(t["f"], DB.FACTIONS["valdor"])["culture"]
			var pool: Array = DB.CULTURES[cul]
			var mt: String = pool[(tid * 7 + c.day() / 3) % pool.size()]
			var mn := int(DB.unit(mt)["men"]) * 3 / 4
			var mc := int(DB.unit(mt)["cost"] * mn / 10.0 * 1.6)
			_row(v, Glyph.for_unit(mt), L.t("Mercenari: %d %s, già addestrati") % [mn, L.unit_name(mt)], "%d" % mc, func():
				if c.gold >= mc and c.me()["regs"].size() < c.max_regs():
					c.gold -= mc
					c.me()["regs"].append({"type": mt, "men": mn, "xp": 2})
					Eroe.practice(c, "comando", 3.0)
					_toast(L.t("I mercenari si uniscono alla compagnia."))
				else:
					_toast(L.t("Non è possibile adesso."))
				_open_town(tid, "taverna"), c.gold >= mc, 120)
			# a companion looking for work
			var free: Array = []
			for k in Cronache.COMPANIONS:
				if not c.companions.has(k["id"]):
					free.append(k)
			if not free.is_empty():
				var k: Dictionary = free[(tid + c.day() / 7) % free.size()]
				_row(v, "person", L.t(k["name"]) + ": «" + L.t(k["join"]) + "»\n" + L.t(k["desc"]) + "  " + L.t("Paga: %d al giorno.") % int(k["wage"]), L.t("Ingaggia") + " %d" % int(k["cost"]), func():
					if c.gold >= int(k["cost"]):
						c.gold -= int(k["cost"])
						c.companions.append(k["id"])
						c._note("%s si unisce alla compagnia.", [k["name"]])
					_open_town(tid, "taverna"), c.gold >= int(k["cost"]), 150)
			if not c.prisoners.is_empty():
				_row(v, "chain", L.t("Il mercante di riscatti compra i prigionieri"), L.t("Apri"), func(): _open_town(tid, "prigionieri"))
			_row(v, "food", L.t("Offri da bere a tutti (morale, generosità)"), "40", func():
				if c.gold >= 40:
					c.gold -= 40
					c.morale = minf(100.0, c.morale + 6.0)
					Eroe.deed(c, "generosita", 1)
					_toast(L.t("Gli uomini brindano al capitano."))
				_open_town(tid, "taverna"), c.gold >= 40, 110)
			v.add_child(UI.section(L.t("Voci")))
			var rumours: Array = []
			for tt in c.towns:
				if int(tt.get("tourney", 0)) >= c.day():
					rumours.append(L.t("A %s c'è un torneo.") % tt["name"])
					break
			for k in c.wars:
				if c.wars[k] and rumours.size() < 4:
					var parts: PackedStringArray = str(k).split("|")
					rumours.append(L.t("%s e %s sono in guerra.") % [L.faction_name(parts[0]), L.faction_name(parts[1])])
			for p in c.parties:
				if p.get("king", false) and rumours.size() < 6:
					var bd := 1e9
					var near := ""
					for tt in c.towns:
						var d := Vector2(p["x"], p["y"]).distance_to(Vector2(tt["x"], tt["y"]))
						if d < bd:
							bd = d
							near = tt["name"]
					rumours.append(L.t("%s è stato visto vicino a %s.") % [L.t(p["name"]), near])
			for r in rumours:
				v.add_child(UI.wrap("· " + r, 17, UI.MUTED))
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
			Borghi.ensure_town(c, t)
			var has_ws := c.workshops.filter(func(w): return int(w["town"]) == tid)
			v.add_child(UI.wrap(L.t("Una bottega compra in città la materia prima e vende il lavorato: rende la differenza, ogni giorno. Il rango del clan decide quante potete averne (ora %d)." ) % (1 + Politica.clan_tier(c)), 17, UI.MUTED))
			if not has_ws.is_empty():
				var kind := Borghi._ws_kind(str(has_ws[0]["good"]))
				v.add_child(UI.label(L.t("La vostra %s rende circa %d fiorini al giorno.") % [L.t(Borghi.WORKSHOP_NAME[kind]).to_lower(), Borghi.workshop_income(c, t, kind)], 20, UI.BRASS))
			else:
				var cost := Borghi.workshop_cost(t)
				for w in Borghi.WORKSHOPS:
					var ww: String = w
					var io: Array = Borghi.WORKSHOPS[w]
					_row(v, "anvil", L.t(Borghi.WORKSHOP_NAME[w]) + "  ·  " + L.t("%s %d → %s %d  ·  circa %d al giorno") % [L.t(Borghi.GOOD_NAME[io[0]]), Borghi.price(t, io[0]), L.t(Borghi.GOOD_NAME[io[1]]), Borghi.price(t, io[1]), Borghi.workshop_income(c, t, w)], "%d" % cost, func():
						_say(Borghi.buy_workshop(c, tid, ww))
						_open_town(tid, "bottega"), c.gold >= cost, 110)
			var here := (t.get("ws", []) as Array).map(func(w): return L.t(Borghi.WORKSHOP_NAME[w]))
			v.add_child(UI.label(L.t("Botteghe già in città: ") + ", ".join(here), 16, UI.MUTED))
		"notabili":
			_notables_page(v, "t%d" % tid, func(): _open_town(tid, "notabili"))
		"signori":
			for h in _lords_here(tid):
				var hid: int = int(h["id"])
				_row(v, "knight", str(h["name"]) + "\n" + _hero_line(h), L.t("Parla"), func(): _hero_talk(hid, func(): _open_town(tid, "signori")), true, 110)
		"torneo" when int(t.get("tourney", 0)) < c.day():
			v.add_child(UI.wrap(L.t("Nessun torneo, oggi. I campioni del posto si allenano con chi paga: una sfida in persona, con armi smussate. Il capitano impara."), 19))
			v.add_child(UI.primary(L.t("Allenati (20 fiorini)"), func():
				if c.gold < 20:
					_toast(L.t("Oro insufficiente."))
					return
				c.gold -= 20
				_close()
				Game.save_campaign()
				Game.start_battle(Cronache.arena_cfg(c, 1, randi() % 99999), "practice")))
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
				elif not Politica.can_mercenary(c):
					v.add_child(UI.wrap(L.t("Nessun regno assolda una compagnia senza nome: serve il rango 1 del clan (50 di fama)."), 19))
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
			_fief_page(v, tid)
		"festa":
			v.add_child(UI.label(L.t("Musici, banchetti e i signori di %s al completo.") % L.faction_name(c.feast["f"]), 20))
			if not c.feast.get("went", false):
				v.add_child(UI.button(L.t("Partecipa alla festa (stima, fama, conoscenze)"), func():
					_say(Regno.attend(c))
					_open_town(tid, "festa")))
			if c.spouse == "" and c.feast.get("went", false):
				var ladies := Nobili.suitors(c).filter(func(h): return Nobili.realm_of(c, h) == str(c.feast["f"]))
				if not ladies.is_empty():
					v.add_child(UI.section(L.t("Alla festa, da maritare")))
				for h in ladies.slice(0, 4):
					var hid: int = int(h["id"])
					_row(v, "person", str(h["name"]) + "\n" + _hero_line(h), L.t("Corteggia"), func(): _persuade(hid, "sposa", func(): _open_town(tid, "festa")), true, 130)
			if c.spouse != "":
				v.add_child(UI.label(L.t("Siete sposato con %s.") % L.t(c.spouse), 19, Color(UI.PARCH, 0.85)))
	v.add_child(UI.primary(L.t("Indietro"), func(): _open_town(tid, "menu")))

func _open_site(sid: int) -> void:
	var st: Dictionary = c.sites[sid]
	var v := _modal(L.t(st["name"]), 680)
	match st["kind"]:
		"villaggio":
			Borghi.ensure_village(c, st)
			var vf := Borghi.village_realm(c, st)
			var tt: Dictionary = c.towns[int(st.get("town", 0))]
			v.add_child(UI.label(L.t("Villaggio %s  ·  produce %s  ·  legato a %s (%s)") % [L.t(Borghi.hearth_label(st)), L.t(Borghi.GOOD_NAME[st["prod"]]).to_lower(), tt["name"], L.faction_name(vf) if vf != "player" else L.t("vostro")], 18, UI.MUTED))
			if c.day() < int(st.get("looted", -99)):
				v.add_child(UI.wrap(L.t("Il villaggio è stato razziato: case bruciate, nessuno ha nulla da vendere. Si riprenderà fra %d giorni.") % (int(st["looted"]) - c.day()), 19, UI.RED.lightened(0.3)))
			else:
				var pr := Borghi.village_price(c, st)
				for q in [5, 15]:
					var qq: int = q
					_row(v, "bag", L.t("Compra %d %s") % [q, L.t(Borghi.GOOD_NAME[st["prod"]]).to_lower()], "%d" % (pr * q), func():
						_say(Borghi.buy_produce(c, sid, qq))
						_open_site(sid), c.gold >= pr * q, 110)
				for q in [20, 50]:
					var qq2: int = q
					_row(v, "food", L.t("Compra %d viveri") % q, "%d" % int(q * 0.8), func():
						if not Cronache.buy_food(c, qq2, 0.8):
							_toast(L.t("Oro insufficiente."))
						_open_site(sid), c.gold >= int(q * 0.8), 110)
				v.add_child(UI.section(L.t("Gente del villaggio")))
				_notables_page(v, "v%d" % sid, func(): _open_site(sid))
				if vf != "player":
					_row(v, "hold", L.t("Prendi le provviste con la forza (viveri e merce; i paesani non dimenticano)"), L.t("Prendi"), func():
						_toast(L.t(Borghi.take_supplies(c, sid)))
						_open_site(sid), true, 110)
				if c.hostile_to_player(vf):
					_row(v, "fire", L.t("Razzia e brucia il villaggio (oro, viveri, merce; il regno se ne ricorderà)"), L.t("Razzia"), func():
						c.advance(10.0)
						_toast(L.t(Borghi.loot(c, sid)))
						_close(), true, 120)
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

func _company(_tab := "") -> void:
	open_book("truppe")

func _upkeep() -> int:
	var cost := 0
	for r in c.me()["regs"]:
		cost += int(ceil(DB.unit(r["type"])["upkeep"] * float(r["men"]) / 10.0))
	for id in c.companions:
		cost += int(Cronache.companion(id).get("wage", 0))
	return cost

func _chronicle(_tab := "") -> void:
	open_book("missioni")

## after a won battle: what was picked up on the field
func _loot_panel() -> void:
	var items: Array = c.last_loot
	c.last_loot = []
	var v := _modal(L.t("Dopo la battaglia"), 640)
	v.add_child(UI.label(Game.note_text(c.chron[-1]), 20, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.section(L.t("Raccolto sul campo, ora nelle salmerie")))
	var count := {}
	for id in items:
		count[id] = int(count.get(id, 0)) + 1
	for id in count:
		var it := Armeria.item(id)
		_row(v, "bag", "%s  x%d  ·  %s" % [L.t(it.get("n", id)), int(count[id]), Armeria.stat_line(id)], "", func(): pass)
	var h := UI.hbox(10)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(UI.button(L.t("Apri l'inventario"), func(): open_book("inventario"), 260, 54))
	h.add_child(UI.primary(L.t("Avanti"), _close, 200, 54))
	v.add_child(h)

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
	if p.has("hero") and not c.at_war("player", p["f"]):
		var hid: int = int(p["hero"])
		_row(v, "crown", L.t("Parliamo d'altro: nozze, alleanze, eserciti..."), L.t("Parla"), func(): _hero_talk(hid, func(): _talk(pid)), true, 110)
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

# ---------------------------------------------------------------- the people: notables, lords, persuasion, barter
func _hero_line(h: Dictionary) -> String:
	var cl: Dictionary = c.clans[int(h["clan"])]
	var bits: Array = [L.t("clan") + " " + str(cl["name"]), L.t("%d anni") % Nobili.age_of(c, h)]
	if h.get("met", false):
		bits.append(L.t(Mondo.TRAIT_TXT.get(h["trait"], "")))
	bits.append(L.t("rapporto") + " %d" % int(h["rel"]))
	if int(h["spouse"]) >= 0:
		bits.append(L.t("sposato con") + " " + Nobili.name_of(c, int(h["spouse"])))
	return "  ·  ".join(bits)

## lords in the keep: their party camps by the walls, or they live in a fief of their clan
func _lords_here(tid: int) -> Array:
	var t: Dictionary = c.towns[tid]
	var out: Array = []
	for p in c.parties:
		if p["kind"] == "lord" and not p.get("gone", false) and p.has("hero") and not c.at_war("player", p["f"]):
			if Vector2(p["x"], p["y"]).distance_to(Vector2(t["x"], t["y"])) < 12.0:
				out.append(c.heroes[int(p["hero"])])
	var cid := int(t.get("clan", -1))
	if cid > 0:
		for h in Nobili.members_of(c, cid):
			if int(h["party"]) < 0 and h["pris"] == "" and Nobili.age_of(c, h) >= 16 and not out.has(h):
				out.append(h)
	return out.slice(0, 6)

func _notables_page(v: VBoxContainer, home: String, back: Callable) -> void:
	var list := Borghi.notables_at(c, home)
	if list.is_empty():
		v.add_child(UI.label(L.t("Nessuno di importante, qui."), 18, UI.MUTED))
	for n in list:
		var nid: int = int(n["id"])
		var card := UI.card(10, Color(0, 0, 0, 0.25))
		v.add_child(card)
		var cv := UI.vbox(6)
		card.add_child(cv)
		var power := int(n["power"])
		var pw := L.t("potente") if power >= 150 else (L.t("influente") if power >= 70 else L.t("di poco conto"))
		cv.add_child(UI.label(str(n["name"]), 20, UI.BRASS))
		cv.add_child(UI.label(L.t(Borghi.NOTABLE_KINDS[n["kind"]]) + "  ·  " + pw + "  ·  " + L.t("rapporto") + " %d" % int(n["rel"]), 15, UI.MUTED))
		var open := Borghi.open_slots(c, n)
		var sh := HFlowContainer.new()
		sh.add_theme_constant_override("h_separation", 6)
		sh.add_theme_constant_override("v_separation", 6)
		cv.add_child(sh)
		for k in 6:
			var kk: int = k
			var slot: Dictionary = n["slots"][k]
			var b := Button.new()
			b.custom_minimum_size = Vector2(110, 64)
			b.add_theme_font_size_override("font_size", 14)
			if slot.is_empty():
				b.text = "—"
				b.disabled = true
			else:
				var cost := Borghi.slot_cost(c, slot)
				b.text = "%s\n%d  ·  %d" % [L.unit_name(slot["type"]), int(slot["men"]), cost]
				b.disabled = k >= open or c.gold < cost
				if k >= open:
					b.text = "%s\n%s" % [L.unit_name(slot["type"]), L.t("chiuso")]
			b.pressed.connect(func():
				Sfx.play("click")
				_say(Borghi.recruit(c, nid, kk))
				back.call())
			sh.add_child(b)
		if open < 6:
			cv.add_child(UI.label(L.t("Più vi stima, più posti vi apre (ora %d su 6).") % open, 14, UI.MUTED))
		var iss: Dictionary = n["issue"]
		if not iss.is_empty():
			cv.add_child(UI.wrap("«" + L.t(iss.get("text", "")) + "»", 17, UI.PARCH))
			if not iss.get("taken", false):
				_row(cv, "scroll", L.t("Ricompensa: %d fiorini, e la sua amicizia") % int(iss["reward"]), L.t("Accetta"), func():
					_say(Borghi.take_issue(c, nid))
					back.call(), true, 120)
			elif Borghi.can_complete(c, nid):
				_row(cv, "check", L.t("Potete chiudere il favore adesso."), L.t("Consegna"), func():
					_say(Borghi.complete(c, nid))
					back.call(), true, 120)
			else:
				cv.add_child(UI.label(L.t("Favore in corso, entro il giorno %d.") % int(iss.get("until", 0)), 15, UI.BRASS))

func _fief_page(v: VBoxContainer, tid: int) -> void:
	var t: Dictionary = c.towns[tid]
	Borghi.ensure_town(c, t)
	Regno.fief(t)
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 20)
	g.add_theme_constant_override("v_separation", 6)
	v.add_child(g)
	var stats := [["Prosperità", "%d (%s)" % [int(t["pro"]), L.t(Borghi.pro_label(t))]], ["Lealtà", "%d" % int(t["loyal"])], ["Sicurezza", "%d" % int(t["sec"])],
		["Cibo", "%d" % int(t["foodst"])], ["Milizia", "%d" % int(t["mil"])], ["Guarnigione", "%d / %d" % [int(t["garrison"]), Borghi.garrison_cap(t)]],
		["Rendita", "%d al giorno" % Regno.rent(c, t)], ["Paga guarnigione", "%d al giorno" % Borghi.garrison_wage(t)]]
	for st in stats:
		g.add_child(UI.label(L.t(st[0]), 16, UI.MUTED))
		g.add_child(UI.label(L.t(st[1]), 18))
	v.add_child(UI.label(L.t("Lealtà: ") + L.t(Borghi.why_loyalty(c, t)), 15, UI.MUTED))
	if float(t["loyal"]) < 25.0:
		v.add_child(UI.label(L.t("Il popolo mormora: sotto 10 di lealtà per sei giorni la città si ribella."), 17, UI.RED.lightened(0.3)))
	var th := UI.hbox(8)
	th.add_child(UI.label(L.t("Tasse:"), 19))
	for k in 3:
		var kk: int = k
		th.add_child(UI.pill(L.t(Regno.TAX[k]), func():
			t["tax"] = kk
			_open_town(tid, "feudo"), int(t["tax"]) == k, 110, 42))
	v.add_child(th)
	v.add_child(UI.section(L.t("Cantieri")))
	var q: Array = t["queue"]
	if q.is_empty():
		v.add_child(UI.label(L.t("Nessun cantiere: la città lavora a «%s».") % L.t(Borghi.DEFAULTS[t["def"]]), 17))
	else:
		var cur: String = q[0]
		v.add_child(UI.label(L.t("In costruzione: %s (livello %d)") % [L.t(Borghi.BUILDINGS[cur]["name"]), int(t["build"][cur]) + 1], 18, UI.BRASS))
		v.add_child(UI.bar(float(t["prog"]), Borghi.build_points(t, cur), UI.BRASS, 10))
		var rc := Borghi.rush_cost(c, t)
		_row(v, "coin", L.t("Paga gli operai per finire subito"), "%d" % rc, func():
			_say(Borghi.rush(c, tid))
			_open_town(tid, "feudo"), c.gold >= rc, 110)
		if q.size() > 1:
			v.add_child(UI.label(L.t("Poi: ") + ", ".join(q.slice(1).map(func(k): return L.t(Borghi.BUILDINGS[k]["name"]))), 15, UI.MUTED))
	var dh := UI.hbox(6)
	dh.add_child(UI.label(L.t("Senza cantieri:"), 17))
	for d in Borghi.DEFAULTS:
		var dd: String = d
		dh.add_child(UI.pill(L.t(Borghi.DEFAULTS[d]), func():
			t["def"] = dd
			_open_town(tid, "feudo"), t["def"] == d, 0, 40))
	v.add_child(dh)
	for bkey in t["build"]:
		var bk: String = bkey
		var lvl := int(t["build"][bkey])
		var queued := q.count(bkey)
		_row(v, "hold", "%s  %d/3%s  ·  %s" % [L.t(Borghi.BUILDINGS[bkey]["name"]), lvl, ("  (+%d in coda)" % queued) if queued > 0 else "", L.t(Borghi.BUILDINGS[bkey]["desc"])], L.t("In coda") if lvl + queued < 3 else "", func():
			_say(Borghi.queue(c, tid, bk))
			_open_town(tid, "feudo"), lvl + queued < 3, 110)
	v.add_child(UI.section(L.t("Governatore")))
	v.add_child(UI.label(L.t("Governatore: ") + (L.t(Cronache.companion(t["gov"])["name"]) if str(t["gov"]) != "" else L.t("nessuno")), 18, UI.BRASS))
	for id in c.companions:
		var cid: String = id
		if t["gov"] != id:
			_row(v, "people", L.t(Cronache.companion(id)["name"]), L.t("Nomina"), func():
				Regno.set_governor(c, tid, cid)
				_open_town(tid, "feudo"), true, 110)
	_row(v, "hold", L.t("Rinforza la guarnigione (+40 uomini)"), "200", func():
		if c.gold >= 200:
			c.gold -= 200
			t["garrison"] = mini(int(t["garrison"]) + 40, Borghi.garrison_cap(t))
		_open_town(tid, "feudo"), c.gold >= 200, 110)

## talking to a lord or lady: what you can ask depends on who they are and who you are
func _hero_talk(hid: int, back: Callable) -> void:
	var h: Dictionary = c.heroes[hid]
	h["met"] = true
	var v := _modal(str(h["name"]), 760)
	v.add_child(UI.label(_hero_line(h), 16, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var f := Nobili.realm_of(c, h)
	var greet := "Capitano." if int(h["rel"]) >= 0 else "Che volete?"
	if int(h["rel"]) >= 20:
		greet = "Che piacere vedervi, amico mio."
	v.add_child(UI.label("«" + L.t(greet) + "»", 22, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
	var mine := Politica.my_realm(c)
	var cl: Dictionary = c.clans[int(h["clan"])]
	var is_leader := int(cl["leader"]) == hid
	if c.spouse == "" and Nobili.suitors(c).has(h):
		_row(v, "person", L.t("Vorrei conoscervi meglio... (corteggiamento)"), L.t("Corteggia"), func(): _persuade(hid, "sposa", back), true, 140)
	if mine == "player" and is_leader and not cl.get("ruling", false) and f != "player":
		_row(v, "flag", L.t("Lasciate il vostro sovrano: nel mio regno avrete terre e onore."), L.t("Proponi"), func(): _persuade(hid, "clan", back), true, 140)
	if mine != "" and f == mine and int(h["party"]) >= 0:
		_row(v, "knight", L.t("Unitevi al mio esercito."), L.t("Chiedi"), func(): _persuade(hid, "esercito", back), true, 140)
	if c.hostile_to_player(f) and is_leader and cl.get("ruling", false):
		_row(v, "crown", L.t("Facciamo la pace."), L.t("Proponi"), func(): _persuade(hid, "pace", back), true, 140)
	v.add_child(UI.primary(L.t("Congedo"), back))

func _persuade(hid: int, goal: String, back: Callable, st: Dictionary = {}) -> void:
	if st.is_empty():
		st = Nobili.persuade_start(c, hid, goal)
	var h: Dictionary = c.heroes[hid]
	var v := _modal(L.t(Nobili.PERS_GOALS[goal]["name"]) + "  ·  " + str(h["name"]), 820)
	v.add_child(UI.label(L.t("Convinzione %d / %d  ·  tentativi rimasti %d") % [int(st["got"]), int(st["need"]), int(st["left"])], 19, UI.BRASS, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.bar(int(st["got"]), int(st["need"]), UI.GREEN, 14))
	for line in (st["log"] as Array).slice(-3):
		v.add_child(UI.label(L.t(line), 16, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	if st["over"]:
		if st["won"]:
			var need := Nobili.barter_need(c, goal, hid) if goal in ["sposa", "clan"] else 0
			if need > 0:
				v.add_child(UI.label(L.t("Siete d'accordo nel cuore. Ora si parla di condizioni."), 19, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
				v.add_child(UI.primary(L.t("Al tavolo delle trattative"), func(): _barter(hid, goal, {"gold": 0, "prisoners": [], "influence": 0}, back)))
			else:
				var r := Nobili.conclude(c, goal, hid)
				v.add_child(UI.label(L.t(r), 20, UI.GREEN.lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER))
				v.add_child(UI.primary(L.t("Avanti"), back))
		else:
			v.add_child(UI.label(L.t("Non si lascia convincere. Riprovate fra qualche tempo."), 19, UI.RED.lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER))
			v.add_child(UI.primary(L.t("Avanti"), back))
		return
	for i in st["offer"]:
		var ii: int = i
		var a: Array = Nobili.ARGS[i]
		var ch := Nobili.arg_chance(c, h, i)
		var risk: String = [L.t("prudente"), L.t("audace"), L.t("azzardo")][int(a[4])]
		var b := UI.button("«%s»\n%s  ·  %s  ·  %d%%" % [L.t(a[1]), L.t(Eroe.SKILL_NAME[a[2]]), risk, int(ch * 100)], func():
			Nobili.persuade_turn(c, st, ii)
			_persuade(hid, goal, back, st), 0, 76)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 16)
		v.add_child(b)
	v.add_child(UI.button(L.t("Lascia perdere"), back, 0, 46))

func _barter(hid: int, goal: String, offer: Dictionary, back: Callable) -> void:
	var need := Nobili.barter_need(c, goal, hid)
	var have := Nobili.barter_value(c, offer)
	var v := _modal(L.t("Trattativa"), 760)
	v.add_child(UI.label(L.t("Chiedono l'equivalente di %d fiorini. Offrite: %d") % [need, have], 20, UI.BRASS, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.bar(have, maxi(1, need), UI.GREEN if have >= need else UI.BRASS, 14))
	var gh := UI.hbox(8)
	gh.alignment = BoxContainer.ALIGNMENT_CENTER
	gh.add_child(UI.label(L.t("Oro: %d") % int(offer["gold"]), 19))
	for amt in [-500, -100, 100, 500]:
		var a: int = amt
		gh.add_child(UI.button("%+d" % amt, func():
			offer["gold"] = clampi(int(offer["gold"]) + a, 0, maxi(0, c.gold))
			_barter(hid, goal, offer, back), 84, 46))
	v.add_child(gh)
	var ih := UI.hbox(8)
	ih.alignment = BoxContainer.ALIGNMENT_CENTER
	ih.add_child(UI.label(L.t("Influenza: %d") % int(offer["influence"]), 19))
	for amt in [-10, 10]:
		var a2: int = amt
		ih.add_child(UI.button("%+d" % amt, func():
			offer["influence"] = clampi(int(offer["influence"]) + a2, 0, maxi(0, c.influence))
			_barter(hid, goal, offer, back), 84, 46))
	v.add_child(ih)
	for pid in c.lord_prisoners:
		var ph: Dictionary = c.heroes[int(pid)]
		var on: bool = (offer["prisoners"] as Array).has(int(pid))
		var ppid: int = int(pid)
		_row(v, "chain", L.t("Prigioniero: %s (vale %d)") % [ph["name"], Nobili.ransom(c, ph)], L.t("Togli") if on else L.t("Offri"), func():
			if on:
				offer["prisoners"].erase(ppid)
			else:
				offer["prisoners"].append(ppid)
			_barter(hid, goal, offer, back), true, 110)
	var ok := have >= need
	var bt := UI.primary(L.t("Proponi l'accordo") if ok else L.t("Non basta"), func():
		if Nobili.barter_value(c, offer) < need:
			return
		Nobili.barter_pay(c, offer)
		var r := Nobili.conclude(c, goal, hid)
		_close()
		_toast(L.t(r)))
	bt.disabled = not ok
	v.add_child(bt)
	v.add_child(UI.button(L.t("Rinuncia"), back, 0, 46))
