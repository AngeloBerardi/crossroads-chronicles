extends Control
## Campaign map: a pixelated 3D land of realms. Tap to march, tap a town to enter, tap an army to meet it.
## Time runs while the company marches (or camps).

const VSCALE := 16.0
var c: Campaign
var svc: SubViewportContainer
var cam: Camera3D
var pivot := Vector3.ZERO
var dist := 82.0
var sun: DirectionalLight3D
var pitch := 0.0
var _rest := NAN               # the height of the land under the eye, eased
var _climb := 0.0              # how much steeper it looks to see over a mountain
var _lift := 0.0               # how much higher it flies to stay out of the ground
var yaw := 0.0
var follow := true
var running := false
var camping := false
var speed := 1.0
var party_nodes := {}      # party id -> Node3D
var _tokens := {}          # kind/faction -> figurine mesh
var _into := {}            # place -> angles of its roads
## how far the houses of each kind of place reach, in map units
const SITE_RADIUS := {"villaggio": 6.8, "monastero": 6.0, "locanda": 5.0}
var town_nodes := {}
var dest: MeshInstance3D
var touches := {}
var drag_start := Vector2.ZERO
var dragging := false
var pinch0 := 0.0
var twist0 := 0.0
var goal_town := -1
var modal: Control
var view: Vista                 # the 3D view of the place you are visiting, under its menus
var view_key := ""
var flag_cache := {}
var world3d: Node3D
var names: Control
var goal_site := -1
var goal_party := -1
var site_nodes := {}
var weather_fx: CPUParticles3D
var weather_now := ""

# ---- scale and time: the nearer the eye, the more true the world
const CURVE_R := 4400.0        # the radius the horizon bends with, seen from high up
const LAY_NEAR := 1900.0       # roads, rivers and realm colours are made for lands this near
var curve_k := 0.0             # how fast the land falls away now (0 close by: it looks flat)
var _wrapped: Array = []       # [node, x]: meshes to keep on the near side of the round world
var _laid := {}                # land index -> roads and rivers made
var _overlays := {}            # land index -> {mesh, sig}
var _road_index := {}          # cell of 64 units -> roads passing there
var _moored: Node3D            # your ship at anchor
var _sea_said := -1
const ZOOM_MIN := 5.0
const ZOOM_MAX := 1400.0
const PACE_STD := 2.2          # game hours a second, seen from high up
const PACE_NEAR := 9.0         # from this close the company walks like men do
const PACE_FAR := 90.0         # from this far the clock runs at full speed
const WALK := 0.47             # units a second: a man's pace, at about 3 metres a unit
var columns: WorldColumns      # the companies seen from near
var grass: WorldGrass          # grass, bushes and stones under a close eye
var _acc := 0.0                # game hours not yet simulated
var _alpha := 1.0              # how far between the last two steps of the simulation
var _was := {}                 # party id -> where it stood before the last step
var zoom_back := 90.0          # where the eye returns after a close look

## how close the clock is to full speed: 0 a man's pace, 1 the usual speed of the map
func pace_k() -> float:
	return clampf(log(maxf(dist, 0.1) / PACE_NEAR) / log(PACE_FAR / PACE_NEAR), 0.0, 1.0)

## game hours that pass in a real second
func pace() -> float:
	if not c.voyage.is_empty():
		return PACE_STD * 2.4 * speed
	var real := WALK / maxf(1.0, c.speed(c.me()))
	var k := pace_k()
	if camping:
		k = maxf(k, 0.7)     # waiting is meant to pass the time
	return exp(lerpf(log(real), log(PACE_STD), k)) * speed

## x written on the side of the round world the eye is on
func sx(x: float) -> float:
	return Mappa.near_x(x, pivot.x)

## how far a map point lies below the eye's horizon
func drop(x: float, z: float) -> float:
	if curve_k <= 0.0:
		return 0.0
	var dx := x - pivot.x
	var dz := z - pivot.z
	return (dx * dx + dz * dz) * curve_k

func _away(x: float, z: float) -> float:
	return Vector2(Mappa.dx(pivot.x, x), z - pivot.z).length()

## a company as drawn: between the last two steps of the simulation
func where(p: Dictionary) -> Vector2:
	var now := Vector2(p["x"], p["y"])
	var was: Vector2 = _was.get(int(p["id"]), now)
	if was.distance_squared_to(now) > 6.0:
		return now      # moved by other means than walking (a battle lost, a ship, a prison)
	return was.lerp(now, _alpha)

## the walls of a town on the map, in map units
func town_radius(t: Dictionary) -> float:
	if t.get("kind", "town") == "castle":
		return 7.2 * 0.8
	return 12.5 * _town_size(t) * 0.75

func _town_size(t: Dictionary) -> float:
	return 1.15 if t.has("capital") else clampf(0.85 + 0.15 * float(t.get("prosper", 1.0)), 0.9, 1.08)

## the walled or built-up place a point stands in: [centre, radius], or [] out in the open
func place_at(p: Vector2) -> Array:
	for t in c.towns:
		if absf(p.x - t["x"]) < 14.0 and absf(p.y - t["y"]) < 14.0:
			var o := Vector2(t["x"], t["y"])
			if p.distance_to(o) < town_radius(t) + 0.5:
				return [o, town_radius(t)]
	for s in c.sites:
		if s["kind"] in SITE_RADIUS and absf(p.x - s["x"]) < 10.0 and absf(p.y - s["y"]) < 10.0:
			var o := Vector2(s["x"], s["y"])
			if p.distance_to(o) < float(SITE_RADIUS[s["kind"]]) + 0.5:
				return [o, float(SITE_RADIUS[s["kind"]])]
	return []

## the angles the roads come in from, on a circle of this radius (ends there or passes through)
func roads_into(at: Vector2, reach: float) -> Array:
	var key := "%d/%d/%d" % [int(at.x), int(at.y), int(reach * 10.0)]
	if _into.has(key):
		return _into[key]
	var out: Array = []
	if _road_index.is_empty():
		for i in c.roads.size():
			for p: Vector2 in c.roads[i]["pts"]:
				var cell := Vector2i(int(p.x / 64.0), int(p.y / 64.0))
				if not _road_index.has(cell):
					_road_index[cell] = {}
				_road_index[cell][i] = true
	var near := {}
	for cj in range(int((at.y - reach - 8.0) / 64.0), int((at.y + reach + 8.0) / 64.0) + 1):
		for ci in range(int((at.x - reach - 8.0) / 64.0), int((at.x + reach + 8.0) / 64.0) + 1):
			near.merge(_road_index.get(Vector2i(ci, cj), {}))
	for ri in near:
		var pts: PackedVector2Array = c.roads[ri]["pts"]
		var was := false
		for k in pts.size():
			var inside := absf(pts[k].x - at.x) < reach and absf(pts[k].y - at.y) < reach and pts[k].distance_to(at) < reach
			if k > 0 and inside != was:
				var a := ((pts[k - 1] if inside else pts[k]) - at).angle()
				if out.all(func(b: float): return absf(angle_difference(a, b)) > 0.3):
					out.append(a)
			was = inside
	_into[key] = out
	return out

## a close look at the company, or back to where you were
func look_close() -> void:
	if dist > 16.0:
		zoom_back = dist
		dist_goal = 9.0
		follow = true
	else:
		dist_goal = maxf(60.0, zoom_back)

func _ready() -> void:
	theme = UI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	c = Game.campaign
	c.encounter.connect(_on_encounter)
	c.road_event.connect(_on_road_event)
	c.sea_event.connect(_on_sea_event)
	c.note.connect(func(_t): _toast(Game.note_text(c.chron[-1])))
	_build_world()
	_build_hud()
	var m := c.me()
	pivot = Vector3(m["x"], 0, m["y"])
	if not c.voyage.is_empty():
		dist = maxf(dist, 90.0)
	if Game.last_report != "":
		_toast(Game.note_text(c.chron[-1]))
		Game.last_report = ""
	Sfx.music("camp")
	if not c.captive.is_empty() or c.victory != "":
		_fate()
	elif not c.last_loot.is_empty():
		_loot_panel()
	elif c.pending >= 0 and not c.party_by_id(c.pending).is_empty():
		_on_encounter(c.pending)
	elif c.event >= 0:
		_on_road_event(c.event)
	elif Game.fresh and not Settings.toured and OS.get_cmdline_user_args().is_empty():
		_offer_tour()
	Game.fresh = false

func _exit_tree() -> void:
	# battles and menus are flat country
	RenderingServer.global_shader_parameter_set("curve", Vector4.ZERO)

func _offer_tour() -> void:
	var v := _modal(L.t("Benvenuto, capitano"), 560)
	v.add_child(UI.wrap(L.t("Vuoi un giro guidato dei primi passi: marciare, entrare in città, pagare la truppa? Dura due minuti."), 20, UI.PARCH))
	v.add_child(UI.primary(L.t("Mostrami"), func():
		_close()
		Lessons.world(self)))
	v.add_child(UI.button(L.t("So già giocare"), func():
		Settings.toured = true
		Settings.save_cfg()
		_close()))

# ---------------------------------------------------------------- 3D
func _build_world() -> void:
	svc = SubViewportContainer.new()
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
	world3d = Node3D.new()
	vp.add_child(world3d)
	world_env = Look.environment(c.weather, true, fmod(c.hours, 24.0))
	world3d.add_child(world_env)
	sun = Look.sun(260.0, c.weather, fmod(c.hours, 24.0), true)
	world3d.add_child(sun)
	cam = Camera3D.new()
	cam.fov = 42
	cam.far = 5000
	vp.add_child(cam)
	cam.current = true
	# no soldiers of the last battle pressing the grass or thinning the woods
	RenderingServer.global_shader_parameter_set("presence_rect", Vector4.ZERO)
	_terrain()
	# towns
	for t in c.towns:
		var n := Node3D.new()
		n.position = Vector3(t["x"], _h(t["x"], t["y"]), t["y"])
		n.scale = Vector3.ONE * (0.8 if t.get("kind", "town") == "castle" else 0.75)
		world3d.add_child(n)
		n.set_meta("f", t["f"])
		town_nodes[int(t["id"])] = n
		_town_meshes(n, t)
	for st in c.sites:
		var n := Node3D.new()
		n.position = Vector3(st["x"], _h(st["x"], st["y"]), st["y"])
		n.scale = Vector3.ONE * 0.75
		world3d.add_child(n)
		site_nodes[int(st["id"])] = n
		_site_meshes(n, st)
	_ports()
	var m0 := c.me()
	pivot = Vector3(m0["x"], 0, m0["y"])
	tiles.warm(Vector2(m0["x"], m0["y"]))
	columns = WorldColumns.new()
	world3d.add_child(columns)
	columns.setup(self)
	grass = WorldGrass.new()
	world3d.add_child(grass)
	grass.setup(self)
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
	WorldLife.setup(self)

var relief: Relief
var tiles: WorldTiles
var land_mat: ShaderMaterial
var town_places := {}      # town id -> place record in the tiles
var owner_ready := false

func _h(x: float, y: float) -> float:
	return relief.h(x, y)

func _smooth(x: float, y: float) -> float:
	return relief.smooth(x, y)

## The large land: drawn in tiles that worker threads build around the camera (WorldTiles);
## the sea, the rivers, the roads and bridges, the ports, the places, the realm wash.
func _terrain() -> void:
	var t0 := Time.get_ticks_msec()
	relief = Relief.new()
	relief.build(c)
	land_mat = ShaderMaterial.new()
	land_mat.shader = load("res://shaders/land.gdshader")
	_season_look()
	tiles = WorldTiles.new()
	world3d.add_child(tiles)
	tiles.setup(c, relief, land_mat)
	# sea: depth from a height texture of the coast, so shallows and surf follow the land
	var img := Image.create(Mappa.NX - 1, Mappa.NY, false, Image.FORMAT_RF)
	for gy in Mappa.NY:
		for gx in Mappa.NX - 1:
			img.set_pixel(gx, gy, Color(c.heights[gy * Mappa.NX + gx], 0, 0))
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(7200.0, Mappa.H + 2400.0)
	pm.subdivide_width = 180
	pm.subdivide_depth = 130
	sea.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/water.gdshader")
	sm.set_shader_parameter("hmap", ImageTexture.create_from_image(img))
	sm.set_shader_parameter("map_size", Vector2(Mappa.W, Mappa.H))
	sea.material_override = sm
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea.name = "sea"
	sea.position = Vector3(c.me()["x"], 0.25, Mappa.H * 0.5)
	world3d.add_child(sea)
	_sea = sea
	tiles.add_job(_owner_job.bind(relief), _owner_done)
	# the chart of the world for the compass and the atlas, drawn out of the way
	if not Atlas.land_ready(c):
		var world := c
		tiles.add_job(func(): return Atlas.land_image(world), func(img): Atlas.keep_land(world.seed, img))
	_lay_land(c.home_land())
	print("mappa: terreno avviato in %d ms" % (Time.get_ticks_msec() - t0))

var _sea: MeshInstance3D

## the roads, rivers and bridges of a land, worked out by a worker when the eye first comes near
func _lay_land(li: int) -> void:
	if _laid.has(li):
		return
	_laid[li] = true
	var of_land := func(line: PackedVector2Array) -> bool:
		var at := Mappa.land_at(c, line[line.size() / 2])
		if at < 0:
			at = Mappa.land_at(c, line[0])
		return at == li
	var roads: Array = c.roads.filter(func(r): return (r["pts"] as PackedVector2Array).size() > 1 and of_land.call(r["pts"]))
	var rivers: Array = c.rivers.filter(func(r): return (r as PackedVector2Array).size() > 1 and of_land.call(r))
	var bridges: Array = c.bridges.filter(func(b): return Mappa.land_at(c, b["p"]) == li)
	var rel := relief
	var water := _river_mat()
	var earth := _road_mat()
	tiles.add_job(func(): return _river_arrays(rivers, rel), func(lots): _add_lots(lots, water))
	tiles.add_job(func(): return _road_arrays(roads, rel), func(lots): _add_lots(lots, earth))
	if not bridges.is_empty():
		var centre: Vector2 = bridges[0]["p"]
		tiles.add_job(func(): return Places.bridges(bridges, func(x, z): return rel.h(x, z)), func(arr): _add_mesh(arr, tiles.arch_mat, true, centre.x))

static func _owner_job(rel: Relief) -> bool:
	rel.build_owner()
	return true

func _owner_done(_r) -> void:
	owner_ready = true
	_realm_overlay()

func _add_lots(lots, mat: Material) -> void:
	for key: Vector2i in (lots as Dictionary):
		_add_mesh(lots[key], mat, false, (key.x + 0.5) * 180.0)

func _add_mesh(arr, mat: Material, arch: bool, x := 0.0) -> void:
	if arr == null or (arr as Array).is_empty() or (arr as Array)[Mesh.ARRAY_VERTEX] == null:
		return
	var mi := MeshInstance3D.new()
	if arch:
		mi.mesh = Places.mesh(arr)
	else:
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.x = round((pivot.x - x) / Mappa.W) * Mappa.W
	world3d.add_child(mi)
	_wrapped.append([mi, x])

## the land follows the seasons: dry late in the year, snow lower in winter
func _season_look() -> void:
	if land_mat == null:
		return
	var se := Cronache.season(c)
	land_mat.set_shader_parameter("snow_line", 0.42 if se == "Inverno" else (0.56 if se == "Autunno" else 0.6))
	land_mat.set_shader_parameter("season_dry", 0.8 if se == "Autunno" else (0.5 if se == "Estate" else 0.0))

func _road_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/road.gdshader")
	return m

func _river_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/water.gdshader")
	m.set_shader_parameter("river", 1.0)
	return m

## the roads as ribbons of beaten earth with grassy verges (lanes are narrower), laid on the ground
## as it is drawn and cut in squares so only what is in sight is drawn — worker thread
static func _road_arrays(roads: Array, rel: Relief) -> Dictionary:
	var lots := {}
	var heights := {}
	var dirt := Color(0.6, 0.5, 0.36)
	var verge := Color(0.42, 0.42, 0.26)
	for rd in roads:
		var pts := _resample(Relief.chaikin(rd["pts"], 1), 1.25)
		var lane: bool = rd["kind"] != "strada"
		var ws := PackedFloat32Array([-0.62, -0.38, 0.38, 0.62]) if lane else PackedFloat32Array([-1.0, -0.66, 0.66, 1.0])
		var cs := [verge, dirt, dirt, verge]
		var row := []
		var along := 0.0
		for k in pts.size():
			var a := pts[k]
			var back := pts[maxi(k - 1, 0)]
			var next := pts[mini(k + 1, pts.size() - 1)]
			var na := (next - back).normalized().orthogonal()
			along += a.distance_to(back)
			var here: Array = []
			for q in 4:
				var p := a + na * ws[q]
				here.append([Vector3(p.x, WorldTiles.grid_y(rel, heights, p.x, p.y) + 0.02, p.y), Vector2(ws[q] / ws[3], along), cs[q]])
			if k > 0 and rel.smooth(a.x, a.y) > 0.01 and rel.smooth(back.x, back.y) > 0.01:
				var st := _lot(lots, a)
				for q in 3:
					for v in [row[q], here[q], here[q + 1], row[q], here[q + 1], row[q + 1]]:
						st.set_color(v[2])
						st.set_uv(v[1])
						st.set_normal(Vector3.UP)
						st.add_vertex(v[0])
			row = here
	var out := {}
	for key in lots:
		out[key] = (lots[key] as SurfaceTool).commit_to_arrays()
	return out

## the SurfaceTool of the square of land a point is in
static func _lot(lots: Dictionary, p: Vector2) -> SurfaceTool:
	var key := Vector2i(int(p.x / 180.0), int(p.y / 180.0))
	if not lots.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		lots[key] = st
	return lots[key]

## the same line with no stretch longer than `gap`
static func _resample(src: PackedVector2Array, gap: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if src.size() == 0:
		return out
	out.append(src[0])
	for i in src.size() - 1:
		var d := src[i].distance_to(src[i + 1])
		var n := maxi(1, int(ceil(d / gap)))
		for k in range(1, n + 1):
			out.append(src[i].lerp(src[i + 1], float(k) / n))
	return out

static func _river_arrays(rivers: Array, rel: Relief) -> Dictionary:
	var lots := {}
	var heights := {}
	for rv in rivers:
		var path: PackedVector2Array = Relief.chaikin(rv, 3)
		var along := 0.0
		var edge: Array = []
		for k in path.size():
			var a := path[k]
			var back := path[maxi(k - 1, 0)]
			var next := path[mini(k + 1, path.size() - 1)]
			var side := (next - back).normalized().orthogonal() * lerpf(1.0, 4.2, float(k) / path.size())
			along += a.distance_to(back)
			var top := 0.0
			for f in [-0.8, 0.0, 0.8]:
				var q: Vector2 = a + side * f
				top = maxf(top, WorldTiles.grid_y(rel, heights, q.x, q.y))
			var here := [Vector3(a.x + side.x, top + 0.06, a.y + side.y), Vector3(a.x - side.x, top + 0.06, a.y - side.y), along]
			if k > 0:
				var st := _lot(lots, a)
				var pa := [edge[0], edge[1], here[1], here[0]]
				var uv := [Vector2(edge[2], 0), Vector2(edge[2], 1), Vector2(along, 1), Vector2(along, 0)]
				for idx in [0, 2, 1, 0, 3, 2]:
					st.set_normal(Vector3.UP)
					st.set_uv(uv[idx])
					st.set_color(Color(1, 1, 1))
					st.add_vertex(pa[idx])
			edge = here
	var out := {}
	for key in lots:
		out[key] = (lots[key] as SurfaceTool).commit_to_arrays()
	return out

var world_env: WorldEnvironment
var _wash: Shader = preload("res://shaders/wash.gdshader")

## realms painted on the land: a light wash of each realm's colour, stronger on the borders; one
## sheet for each land, made when the eye draws near it and again when a town changes hands
## (the nearest town of every cell is worked out once, in a worker thread: Relief.build_owner)
func _realm_overlay() -> void:
	if not owner_ready:
		return
	var by_land := {}
	for t in c.towns:
		var li := int(t.get("land", 0))
		if not by_land.has(li):
			by_land[li] = []
		by_land[li].append(t)
	for li in by_land:
		var mine: Array = by_land[li]
		var box := Rect2(mine[0]["x"], mine[0]["y"], 0, 0)
		for t in mine:
			box = box.expand(Vector2(t["x"], t["y"]))
		if _away(box.get_center().x, box.get_center().y) > LAY_NEAR and not _overlays.has(li):
			continue
		var sig := ""
		for t in mine:
			sig += str(t["f"]) + "|"
		if _overlays.has(li) and _overlays[li]["sig"] == sig:
			continue
		if _overlays.has(li):
			var old: MeshInstance3D = _overlays[li]["mesh"]
			_wrapped = _wrapped.filter(func(w): return w[0] != old)
			old.queue_free()
		_overlays[li] = {"sig": sig, "mesh": _wash_sheet(box.grow(190.0))}
		return       # one land a turn

func _wash_sheet(box: Rect2) -> MeshInstance3D:
	var X := Relief.OWN_X
	var step := Relief.OWN_CELL
	var heights := {}
	var corner := func(i: int, j: int) -> Vector3:
		var key := j * 100000 + i
		var v = heights.get(key)
		if v == null:
			v = maxf(_h(i * step, j * step), 0.0) + 1.4
			heights[key] = v
		return Vector3(i * step, v, j * step)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var of := func(i: int, j: int) -> String:
		var ti: int = relief.owner[clampi(j, 0, Relief.OWN_Y - 1) * X + posmod(i, X)]
		return "" if ti < 0 else str(c.towns[ti]["f"])
	for j in range(maxi(0, int(box.position.y / step)), mini(Relief.OWN_Y - 2, int(box.end.y / step)) + 1):
		for i in range(maxi(0, int(box.position.x / step)), mini(X - 2, int(box.end.x / step)) + 1):
			var o: String = of.call(i, j)
			if o == "":
				continue
			var border := false
			var sea := false
			for q: String in [of.call(i + 1, j), of.call(i, j + 1), of.call(i + 1, j + 1)]:
				if q == "":
					sea = true
				elif q != o:
					border = true
			if sea:
				continue
			var col := DB.faction_color(o)
			col.a = 0.5 if border else 0.1
			var v3 := [corner.call(i, j), corner.call(i + 1, j), corner.call(i + 1, j + 1), corner.call(i, j + 1)]
			for idx in [0, 2, 1, 0, 3, 2]:
				st.set_color(col)
				st.add_vertex(v3[idx])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = _wash
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.x = round((pivot.x - box.get_center().x) / Mappa.W) * Mappa.W
	world3d.add_child(mi)
	_wrapped.append([mi, box.get_center().x])
	return mi

func _near_road(p: Vector2, roads: Array, w: float) -> bool:
	for rd in roads:
		if Geometry2D.get_closest_point_to_segment(p, rd[0], rd[1]).distance_to(p) < w:
			return true
	return false

func _near_town_old(p: Vector2, r: float) -> bool:
	for t in c.towns:
		if Vector2(t["x"], t["y"]).distance_to(p) < r:
			return true
	return false

func _vc_mat() -> ShaderMaterial:
	return MeshKit.material(true, 0.07)

## the ground under a place, in the place's own units (so houses follow the slope)
func _ground_fn(n: Node3D) -> Callable:
	var o := n.position
	var sc := n.scale.x
	var rel := relief
	return func(x: float, z: float) -> float: return (rel.h(o.x + x * sc, o.z + z * sc) - o.y) / sc

func _town_build(n: Node3D, t: Dictionary) -> Callable:
	var col := DB.faction_color(t["f"])
	var g := _ground_fn(n)
	var seed := int(t["id"]) * 31 + 7 + c.seed
	if t.get("kind", "town") == "castle":
		return func(): return [Places.castle(seed, col, g, 0, true), Places.castle(seed, col, g, 1, true)]
	var cap := t.has("capital")
	var size := _town_size(t)
	var roads := roads_into(Vector2(t["x"], t["y"]), town_radius(t))
	return func(): return [Places.town(seed, col, cap, size, g, 0, true, roads), Places.town(seed, col, cap, size, g, 1, true, roads)]

func _town_meshes(n: Node3D, t: Dictionary) -> void:
	var tid := int(t["id"])
	var maker := func(): return _town_build(n, t)
	if town_places.has(tid):
		tiles.rebuild(town_places[tid], maker)
	else:
		town_places[tid] = tiles.add_place(n, maker)

func _site_meshes(n: Node3D, st: Dictionary) -> void:
	tiles.add_place(n, func(): return _site_build(n, st))["small"] = true

func _site_build(n: Node3D, st: Dictionary) -> Callable:
	var g := _ground_fn(n)
	var seed := int(st["id"]) * 17 + 3 + c.seed
	var kind: String = st["kind"]
	var lair: bool = st.get("lair", false)
	var build: Callable
	match kind:
		"villaggio":
			var roads := roads_into(Vector2(st["x"], st["y"]), float(SITE_RADIUS["villaggio"]))
			build = func(): return [Places.village(seed, g, 0, true, roads), Places.village(seed, g, 1, true, roads)]
		"monastero":
			build = func(): return [Places.abbey(seed, g, 0), Places.abbey(seed, g, 1)]
		"locanda":
			build = func(): return [Places.inn(seed, g, 0), Places.inn(seed, g, 1)]
		"rovina":
			build = func(): return [Places.ruin(seed, g, lair, 0), Places.ruin(seed, g, lair, 1)]
		_:
			build = func(): return [Places.work(kind, seed, g, 0), Places.work(kind, seed, g, 1)]
	return build

## a ship at the pier of every port, on the side where the sea is
func _ports() -> void:
	for t in Strade.ports(c):
		var best := Vector2.ZERO
		var bh := 1.0
		for k in 24:
			var a := TAU * k / 24.0
			var p := Vector2(t["x"], t["y"]) + Vector2.from_angle(a) * 15.0
			var h := c.height(p.x, p.y)
			if h < bh:
				bh = h
				best = p
		if bh > 0.0:
			continue
		var n := Node3D.new()
		var dir := (best - Vector2(t["x"], t["y"])).normalized()
		var shore := Vector2(t["x"], t["y"]) + dir * 9.0
		n.position = Vector3(shore.x, 0.4, shore.y)
		n.rotation.y = atan2(dir.x, dir.y) + PI
		world3d.add_child(n)
		var col := DB.faction_color(t["f"])
		var seed := int(t["id"]) + c.seed
		tiles.add_place(n, func(): return func(): return [Places.port(seed, col), Places.port(seed, col)])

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
	fig.mesh = _token_mesh(str(p["kind"]), str(p["f"]), col)
	fig.scale = Vector3.ONE * 2.3
	n.add_child(fig)
	if p["kind"] == "caravan":
		var fl := MeshInstance3D.new()
		fl.mesh = _tinted(MeshKit.flag(), col)
		fl.position = Vector3(2.2, 0, 0)
		fl.scale = Vector3.ONE * 1.4
		n.add_child(fl)
	if p["kind"] == "player":
		fig.scale = Vector3.ONE * 3.0
		var hull := MeshInstance3D.new()
		hull.name = "ship"
		hull.material_override = tiles.arch_mat
		hull.visible = false
		n.add_child(hull)
		# a brass pin floating over the company, drawn over everything: you always see where you are
		var pin := MeshInstance3D.new()
		pin.name = "pin"
		var pm := PrismMesh.new()
		pm.size = Vector3(3.6, 4.0, 1.0)
		pin.mesh = pm
		pin.rotation_degrees.z = 180.0
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = UI.BRASS.lightened(0.15)
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.no_depth_test = true
		pmat.render_priority = 10
		pin.material_override = pmat
		pin.position.y = 11.0
		n.add_child(pin)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 2.4
		tm.outer_radius = 2.9
		tm.ring_segments = 4
		ring.mesh = tm
		var rm := StandardMaterial3D.new()
		rm.albedo_color = UI.BRASS
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.no_depth_test = true
		rm.render_priority = 9
		ring.material_override = rm
		ring.position.y = 0.3
		n.add_child(ring)
	world3d.add_child(n)
	party_nodes[id] = n
	return n

## the figurine seen from afar: light models, one mesh for every company of a kind and a colour
func _token_mesh(kind: String, f: String, col: Color) -> ArrayMesh:
	var key := kind + "/" + f
	if kind == "player" or not _tokens.has(key):
		Figures.level = 1 if kind == "player" else 2
		var grp := Places.party(kind, col, c.hero["look"] if kind == "player" else {})
		Figures.level = 0
		grp.surface_set_material(0, _vc_mat())
		_tokens[key] = grp
	return _tokens[key]

## the captain changed: draw him and his banner anew
func relook() -> void:
	if party_nodes.has(0):
		party_nodes[0].queue_free()
		party_nodes.erase(0)
	columns.clear()
	hud_ui.crest.tex = Portraits.captain(c.hero["look"], 128)

## the ship that carries the company: yours, or the merchant that has taken you aboard
func _ship_kind() -> String:
	var k := str(c.voyage.get("ship", ""))
	return k if k != "" else "cocca"

func _ship_at_anchor() -> void:
	var want := "" if c.ship.is_empty() or not c.voyage.is_empty() else "%s %d %d" % [c.ship["kind"], int(c.ship["x"]), int(c.ship["y"])]
	if _moored and _moored.get_meta("what", "") != want:
		_moored.queue_free()
		_moored = null
	if want != "" and _moored == null:
		var mi := MeshInstance3D.new()
		mi.mesh = Places.mesh(Places.ship(str(c.ship["kind"]), DB.faction_color("player")))
		mi.material_override = tiles.arch_mat
		mi.set_meta("what", want)
		world3d.add_child(mi)
		_moored = mi
	if _moored:
		_moored.position = Vector3(sx(c.ship["x"]), 0.35 + sin(_anim_t * 1.7) * 0.08 - drop(sx(c.ship["x"]), c.ship["y"]), c.ship["y"])

func _tinted(src: ArrayMesh, col: Color) -> ArrayMesh:
	var m := MeshKit.tint(src, col)
	m.surface_set_material(0, _vc_mat())
	return m

# ---------------------------------------------------------------- loop
## the clock runs in small even steps, however fast or slow it is seen to run
func _simulate(delta: float) -> void:
	var rate := pace()
	# a step costs the same however long: at full speed, fewer and longer ones
	var step := clampf(rate / 18.0, 0.016, 0.125)
	_acc = minf(_acc + delta * rate, step * 6.0)
	while _acc >= step:
		_acc -= step
		for p in c.parties:
			_was[int(p["id"])] = Vector2(p["x"], p["y"])
		if c.advance(step):
			running = false
			_acc = 0.0
			_was.clear()
			break
	_alpha = clampf(_acc / step, 0.0, 1.0)

## word comes that a town of yours is surrounded
func _on_alarm(tid: int) -> void:
	var t: Dictionary = c.towns[tid]
	if not t.has("siege"):
		return
	var p := c.party_by_id(int(t["siege"]["by"]))
	if p.is_empty():
		return
	var v := _modal(L.t("La vostra %s è sotto assedio!") % t["name"], 620.0)
	Sfx.play("drum", 1.0)
	v.add_child(UI.wrap(L.t("%s, con %d uomini, assedia %s. Tra %d giorni darà l'assalto.") % [L.t(p["name"]), c.men(p), t["name"], int(t["siege"]["need"])], 19))
	v.add_child(UI.primary(L.t("Marcia in soccorso"), func():
		_close()
		goal_town = tid
		c.move_to(t["x"], t["y"])
		follow = true))
	v.add_child(UI.button(L.t("Lascia che si difendano"), _close))

func _process(delta: float) -> void:
	if c.alarm >= 0 and modal == null:
		var at := c.alarm
		c.alarm = -1
		_on_alarm(at)
	var m := c.me()
	pivot.x = fposmod(pivot.x, Mappa.W)
	var afloat := not c.voyage.is_empty()
	var moving := Vector2(m["x"], m["y"]).distance_to(Vector2(m["tx"], m["ty"])) > 0.6
	running = (moving or camping or afloat) and modal == null and not paused
	if running:
		_simulate(delta)
		afloat = not c.voyage.is_empty()
	if afloat:
		goal_town = -1
		goal_site = -1
		goal_party = -1
		if c.voyage.has("fight") and modal == null:
			_on_sea_event("pirati")
	if modal == null and not paused and not camping and not afloat and Vector2(m["x"], m["y"]).distance_to(Vector2(m["tx"], m["ty"])) <= 0.6:
		# arrived where you were heading: knock at the gate
		if goal_town >= 0:
			var tid := goal_town
			goal_town = -1
			_open_town(tid)
		elif goal_site >= 0:
			var sid := goal_site
			goal_site = -1
			_open_site(sid)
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
	# the horizon bends as the eye climbs
	curve_k = smoothstep(150.0, 750.0, dist) / (2.0 * CURVE_R) if Vista.holding == 0 else 0.0
	RenderingServer.global_shader_parameter_set("curve", Vector4(pivot.x, pivot.z, curve_k, 0))
	if _sea:
		_sea.position.x = pivot.x
	for w in _wrapped:
		(w[0] as Node3D).position.x = round((pivot.x - float(w[1])) / Mappa.W) * Mappa.W
	_ship_at_anchor()
	# sync nodes: from near the companies are men marching, from far their tokens
	var near := dist < WorldColumns.SHOW and Vista.holding == 0 and not afloat
	columns.update(delta, near)
	var token := clampf(dist / 80.0, 0.55, 1.0)
	var seen := {}
	for p in c.parties:
		var at := where(p)
		# only the companies of this part of the world are given a body
		if p["kind"] != "player" and _away(at.x, at.y) > maxf(900.0, dist * 1.5):
			continue
		var n := _party_node(p)
		var ax := sx(at.x)
		var target := Vector3(ax, maxf(_h(at.x, at.y), 0.0), at.y)
		if p["kind"] == "player" and afloat:
			target.y = 0.35 + sin(_anim_t * 1.7) * 0.1
		target.y -= drop(ax, at.y)
		n.position = n.position.lerp(target, 0.3) if n.position != Vector3.ZERO and absf(n.position.x - target.x) < 400.0 else target
		var real: bool = columns.shown.has(int(p["id"]))
		# from close by, a figurine on the horizon is a speck that costs as much as one next door
		var out_of_sight: bool = p["kind"] != "player" and ((dist < 160.0 and _away(at.x, at.y) > maxf(150.0, dist * 5.0))
			or (dist > 260.0 and p["kind"] != "lord"))
		n.visible = not real and not out_of_sight
		var fig := n.get_child(0) as Node3D
		fig.scale = Vector3.ONE * (3.0 if p["kind"] == "player" else 2.3) * token
		if p["kind"] == "player":
			fig.visible = not afloat
			var hull := n.get_node("ship") as MeshInstance3D
			hull.visible = afloat
			if afloat:
				if hull.get_meta("kind", "") != _ship_kind():
					hull.set_meta("kind", _ship_kind())
					hull.mesh = Places.mesh(Places.ship(_ship_kind(), DB.faction_color("player")))
				hull.scale = Vector3.ONE * clampf(dist / 55.0, 0.7, 5.0)
				var way: Vector2 = Mare.along(c.voyage, float(c.voyage["done"]))[1]
				hull.rotation.z = sin(_anim_t * 1.3) * 0.05
				n.rotation.y = lerp_angle(n.rotation.y, atan2(-way.x, -way.y), 0.08)
		var dir := Vector2(p["tx"] - p["x"], p["ty"] - p["y"])
		if dir.length() > 0.3 and not (afloat and p["kind"] == "player"):
			n.rotation.y = lerp_angle(n.rotation.y, atan2(-dir.x, -dir.y), 0.2)
		seen[int(p["id"])] = true
		if p["kind"] == "player":
			# the woods open around the company and between it and the eye (see foliage.gdshader)
			var wide := clampf(dist * 0.11, 1.1, 6.5)
			RenderingServer.global_shader_parameter_set("focus", Vector4(n.position.x, n.position.y, n.position.z, wide))
			RenderingServer.global_shader_parameter_set("sight", Vector4(n.position.x, n.position.y + wide * 0.3, n.position.z, wide))
			var pin: Node3D = n.get_node_or_null("pin")
			if pin:
				pin.position.y = 11.0 + 0.8 * sin(_anim_t * 3.0)
				pin.rotation.y = _anim_t * 1.5 - n.rotation.y
	for id in party_nodes.keys():
		if not seen.has(id):
			party_nodes[id].queue_free()
			party_nodes.erase(id)
			_was.erase(id)
	for t in c.towns:
		var tn: Node3D = town_nodes[int(t["id"])]
		if tn.get_meta("f", "") != t["f"]:
			tn.set_meta("f", t["f"])
			_town_meshes(tn, t)
	_weather_update()
	for o in _overlays.values():
		((o["mesh"] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("strength", clampf((dist - 90.0) / 160.0, 0.25, 1.0))
	if tiles:
		tiles.update(Vector2(pivot.x, pivot.z))
		tiles.zoomed(dist)
	if Engine.get_process_frames() % 40 == 0:
		_realm_overlay()
		_season_look()
		var sh := Mappa.shapes(c.seed)
		for li in sh.size():
			var at_l: Vector2 = sh[li]["at"]
			if _away(at_l.x, at_l.y) < maxf((sh[li]["r"] as Vector2).x + 300.0, minf(LAY_NEAR, dist * 2.0)):
				_lay_land(li)
	dest.visible = moving and not afloat
	dest.position = Vector3(sx(m["tx"]), tiles.walk_y(m["tx"], m["ty"]) + 0.3 * token - drop(sx(m["tx"]), m["ty"]), m["ty"])
	var dp := (1.0 + 0.25 * sin(_anim_t * 5.0)) * clampf(dist / 90.0, 0.18, 1.0)
	dest.scale = Vector3(dp, clampf(dist / 90.0, 0.18, 1.0), dp)
	dest.rotation.y += delta * 1.5
	# camera: smooth zoom, a glide after a flick
	if dist_goal > 0.0:
		dist = lerpf(dist, dist_goal, 1.0 - exp(-9.0 * delta))
		if absf(dist - dist_goal) < 0.5:
			dist_goal = -1.0
	if touches.is_empty() and pan_vel.length() > 0.05:
		pivot += pan_vel * delta
		pan_vel *= exp(-4.5 * delta)
		follow = false
	WorldLife.update(self, delta)
	if follow:
		var me := where(m)
		if columns.shown.has(int(m["id"])):
			me += columns.cols[int(m["id"])]["off"] as Vector2
		var goal := Vector3(sx(me.x), 0, me.y)
		pivot = pivot.lerp(goal, 1.0 - exp(-(5.0 if dist < 30.0 else 4.0) * delta))
	pivot.z = clampf(pivot.z, 40.0, Mappa.H - 40.0)
	# the eye rides the land softly: over crags and crests it glides, it never jumps
	var under: float = maxf(0.0, tiles.walk_y(pivot.x, pivot.z) if dist < 60.0 else _h(pivot.x, pivot.z))
	if is_nan(_rest) or absf(under - _rest) > 40.0:
		_rest = under
	_rest = lerpf(_rest, under, 1.0 - exp(-(7.0 if dist < 20.0 else 3.0) * delta))
	pivot.y = _rest
	# the light of the hour and the weather of the day (unless a place's view has the stage)
	var free := Vista.holding == 0
	svc.visible = free
	if free and Engine.get_process_frames() % 6 == 0:
		Look.apply(fmod(c.hours, 24.0), c.weather, true, sun, world_env.environment)
	if free and c.weather != "Nebbia":
		# the higher the eye, the farther off the haze begins: the realm never washes out
		RenderingServer.global_shader_parameter_set("fog_par", Vector4(maxf(150.0, dist * 1.25), 0.0011 * clampf(180.0 / dist, 0.2, 1.0), 0.8, 0.004))
	if sun:
		# close in the shadows are drawn sharp, far out they reach across the valleys
		sun.directional_shadow_max_distance = clampf(dist * 2.6 + 12.0, 28.0, 420.0)
		# from high up the shadows cannot be told apart, and they draw everything twice
		sun.shadow_enabled = Settings.shadows and dist < 170.0
	# close in the eye comes down and the horizon opens; far out it looks down on the realm
	var want := deg_to_rad(lerpf(19.0, 60.0, pow(clampf((dist - 34.0) / 280.0, 0, 1), 0.6)))
	if dist < 34.0:
		want = deg_to_rad(lerpf(15.0, 19.0, clampf((dist - ZOOM_MIN) / 29.0, 0.0, 1.0)))
	# turned by two fingers while close; far out north is up again
	if dist > 70.0 and touches.size() < 2:
		yaw = lerp_angle(yaw, 0.0, 1.0 - exp(-3.0 * delta))
	cam.near = clampf(dist * 0.03, 0.16, 4.0)
	cam.far = clampf(dist * 45.0, 900.0, 5000.0)
	# a mountain in the way: climb until the company is in sight again
	var clear := want
	while clear < deg_to_rad(66.0) and _hidden(clear):
		clear += deg_to_rad(3.0)
	# quick to rise, slow to come down: crest after crest does not make it bob
	_climb = lerpf(_climb, clear - want, 1.0 - exp(-(2.2 if clear - want > _climb else 0.6) * delta))
	want += _climb
	pitch = want if pitch <= 0.0 else lerpf(pitch, want, 1.0 - exp(-5.0 * delta))
	cam.position = pivot + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
	var lift := minf(7.0, 0.25 + dist * 0.09) * (1.0 - smoothstep(45.0, 115.0, dist))
	var aim := pivot + Vector3(0, lift, 0)
	# never under the ground
	var short_by := 0.0
	var ground := -1e9
	if dist < 120.0:
		ground = tiles.ground_y(cam.position.x, cam.position.z)
		var ahead := cam.position.lerp(pivot, 0.18)
		short_by = maxf(0.0, maxf(ground + 0.5 - cam.position.y, tiles.ground_y(ahead.x, ahead.z) + 0.4 - ahead.y))
	_lift = lerpf(_lift, short_by, 1.0 - exp(-(6.0 if short_by > _lift else 1.2) * delta))
	cam.position.y = maxf(cam.position.y + _lift, ground + 0.15)
	cam.look_at(aim, Vector3.UP)
	grass.follow(pivot, dist, yaw)
	PixelArt.snap(cam, svc, dist)
	_hud_update(delta)
	if modal == null and view == null and (not c.captive.is_empty() or c.victory != ""):
		_fate()

# ---------------------------------------------------------------- the notice board
## armed bands with a price on their heads within a few days of a town
func _bands_near(tid: int) -> Array:
	var home := Vector2(c.towns[tid]["x"], c.towns[tid]["y"])
	var out := c.parties.filter(func(p): return p.has("band") and not p.get("gone", false) and Vector2(p["x"], p["y"]).distance_to(home) < 420.0)
	out.sort_custom(func(a, b): return Vector2(a["x"], a["y"]).distance_to(home) < Vector2(b["x"], b["y"]).distance_to(home))
	return out

static func _bearing(v: Vector2) -> String:
	var names := ["levante", "scirocco", "mezzogiorno", "libeccio", "ponente", "maestro", "tramontana", "grecale"]
	return names[posmod(int(round(v.angle() / (PI / 4.0))), 8)]

## leave the town and march after a wanted band
func _hunt(pid: int) -> void:
	var p := c.party_by_id(pid)
	if p.is_empty():
		_toast(L.t("La banda si è dispersa."))
		return
	_close()
	c.move_to(p["x"], p["y"], true)
	follow = true

# ---------------------------------------------------------------- captivity and triumph
## what cannot wait: the captain in chains, or a road walked to its end
func _fate() -> void:
	if not c.captive.is_empty():
		_captivity()
	elif c.victory != "":
		_triumph()

func _captivity(said := "") -> void:
	var by := str(c.captive["by"])
	var v := _modal(L.t("In catene"), 760)
	if said != "":
		v.add_child(UI.wrap(said, 19, UI.RED.lightened(0.35)))
	v.add_child(UI.wrap(L.t("Vi hanno disarmato e chiuso sotto chiave. La compagnia aspetta fuori, senza capitano."), 19))
	v.add_child(UI.label(L.t("Vi tiene: %s") % L.t(by), 18, UI.BRASS))
	var sum := int(c.captive["ransom"])
	_row(v, "coin", L.t("Pagate il riscatto: libero entro domani. In cassa avete %d fiorini.") % c.gold, "%d" % sum, func():
		_say(Sorte.pay(c))
		_after_fate(), c.gold >= sum, 190)
	_row(v, "run", L.t("Tentate la fuga di notte. Riesce %d volte su cento; se vi riprendono restate feriti e il riscatto sale.") % int(round(Sorte.escape_chance(c) * 100.0)), L.t("Fuggi"), func():
		if Sorte.escape(c):
			_after_fate()
		else:
			_captivity(L.t("Vi riprendono al muro. Due giorni di ferri e qualche costola rotta.")), true, 190)
	_row(v, "hourglass", L.t("Aspettate che vi lascino andare: una o due settimane, uomini che se ne vanno e quasi un terzo della cassa."), L.t("Aspetta"), func():
		var days := Sorte.wait_out(c)
		_toast(L.t("Dopo %d giorni di prigionia il capitano è libero.") % days)
		_after_fate(), true, 190)

func _after_fate() -> void:
	_close()
	var m := c.me()
	pivot = Vector3(m["x"], 0, m["y"])
	follow = true
	Game.save_campaign()

func _triumph() -> void:
	var path: String = c.victory
	var p: Dictionary = Ambizioni.PATHS[path]
	var v := _modal(L.t(p["end"]), 760)
	var icon := Glyph.new()
	icon.kind = p["icon"]
	icon.custom_minimum_size = Vector2(110, 110)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(icon)
	v.add_child(UI.wrap(L.t(p["tale"]), 21, UI.PARCH))
	v.add_child(UI.label(L.t("Giorno %d  ·  fama %d  ·  battaglie vinte %d  ·  luoghi vostri %d  ·  fiorini %d") % [c.day(), c.renown,
		Ambizioni.value(c, "wins"), Ambizioni.value(c, "holds"), c.gold], 17, UI.BRASS, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.wrap(L.t("La storia continua: restano altre strade da percorrere."), 17, UI.MUTED))
	v.add_child(UI.primary(L.t("Continua"), func():
		c.victory = ""
		_close()
		Game.save_campaign(), 0, 56))

# ---------------------------------------------------------------- hud
var paused := false
var siege_report: Array = []     # what the last day of siege brought
var siege_report_tid := -1

var hud_ui: Hud

## is there ground between the eye (at this pitch) and the spot it looks at?
func _hidden(at: float) -> bool:
	var back := Vector3(sin(yaw) * cos(at), sin(at), cos(yaw) * cos(at)) * dist
	var margin := clampf(dist * 0.035, 0.12, 2.5)
	for k in range(2, 13):
		var p := pivot + back * (k / 12.0)
		if _h(p.x, p.z) + margin > p.y:
			return true
	return false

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
	hud_ui = Hud.new()
	hud_ui.setup(self)
	hud.add_child(hud_ui)
	_time_marks()

func _nav() -> void:
	if hud_ui:
		hud_ui.dock_badges()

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
	if hud_ui:
		hud_ui.marks()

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
	if not c.voyage.is_empty():
		_toast(L.t("In mare la rotta è già tracciata."))
		return
	if int(t.get("land", 0)) != c.home_land():
		_offer_passage(Vector2(t["x"], t["y"]), int(t.get("land", 0)))
		return
	c.move_to(t["x"], t["y"] + 4.0, true)
	goal_town = tid
	follow = true
	paused = false
	_time_marks()

## the whole world on one sheet: travel from there to any town or place
func open_atlas() -> void:
	_close()
	paused = true
	_time_marks()
	var a := Atlas.new()
	a.setup(self)
	add_child(a)

## a point of the atlas: march there, or set sail
func go_to_point(p: Vector2) -> void:
	_close()
	if not c.voyage.is_empty():
		paused = false
		_time_marks()
		_toast(L.t("In mare la rotta è già tracciata."))
		return
	var li := Mappa.land_at(c, p)
	if li >= 0 and li != c.home_land():
		_offer_passage(p, li)
	elif Mappa.reachable(c, p.x, p.y):
		c.move_to(p.x, p.y)
		goal_town = -1
		goal_site = -1
		goal_party = -1
		follow = true
		paused = false
		_time_marks()
	elif Mare.near_ship(c):
		_offer_passage(p, c.home_land())

func go_to_site(sid: int) -> void:
	_close()
	var st: Dictionary = c.sites[sid]
	if not c.voyage.is_empty():
		_toast(L.t("In mare la rotta è già tracciata."))
		return
	var li := Mappa.land_at(c, Vector2(st["x"], st["y"]))
	if li >= 0 and li != c.home_land():
		_offer_passage(Vector2(st["x"], st["y"]), li)
		return
	c.move_to(st["x"], st["y"] + 3.0, true)
	goal_site = sid
	goal_town = -1
	follow = true
	paused = false
	_time_marks()

func _label_at(w: Vector3, text: String, col: Color, size := 18) -> void:
	if cam.is_position_behind(w):
		return
	var p := _screen(w)
	var f := UI.TITLE if UI.TITLE else get_theme_default_font()
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := p - Vector2(tw * 0.5, 0)
	names.draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 7, Color(0, 0, 0, 0.55))
	names.draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

const EVENT_ICON := {"fiera": "fair", "carestia": "food", "peste": "plague", "incendio": "torch", "pellegrini": "church", "mercanti": "scales", "raccolto": "wheat", "embargo": "lock"}
var _plates: Array = []          # rects already drawn this frame (labels do not overlap)
var ripples: Array = []          # [screen pos, age] of the last taps
var dist_goal := -1.0            # smooth zoom target (wheel)
var pan_vel := Vector3.ZERO      # glide after a flick
var life := {}                   # birds, smoke, walking: see WorldLife
var _anim_t := 0.0

## a point of the land (x written on the near side) as it falls on the screen, curve and all
func _screen(w: Vector3) -> Vector2:
	w.y -= drop(w.x, w.z)
	return PixelArt.to_screen(svc, cam.unproject_position(w))

## a name plate over the map: dark enamel, a medallion in the faction colour, small icons for
## what is going on there; skipped if it would cover a plate already drawn
func _plate(w: Vector3, text: String, glyph: String, ring: Color, fs: int, icons: Array = [], border := Color(0, 0, 0, 0), big := false) -> bool:
	if cam.is_position_behind(w):
		return false
	var p := _screen(w)
	var vs := names.size
	if p.x < -100 or p.y < -40 or p.x > vs.x + 100 or p.y > vs.y + 40:
		return false
	var f := (UI.TITLE if big else UI.BOLD) if UI.BOLD else get_theme_default_font()
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var hgt := float(fs) + 12.0
	var ms := hgt + 6.0
	var iw := icons.size() * (hgt - 4.0)
	var wdt := ms * 0.6 + tw + iw + 18.0
	var r := Rect2(p - Vector2(wdt * 0.5, hgt), Vector2(wdt, hgt))
	for q in _plates:
		if (q as Rect2).grow(2.0).intersects(r):
			return false
	_plates.append(r)
	var bc := border if border.a > 0.0 else Color(UI.BRASS, 0.5)
	names.draw_style_box(UI.grad_box(Color(0.14, 0.11, 0.09, 0.88), Color(0.04, 0.035, 0.03, 0.88), bc, int(hgt * 0.5), 1), r)
	# little pointer down to the place
	var tip := PackedVector2Array([Vector2(p.x - 5, r.end.y - 1), Vector2(p.x + 5, r.end.y - 1), Vector2(p.x, r.end.y + 6)])
	names.draw_colored_polygon(tip, Color(0.04, 0.035, 0.03, 0.88))
	# the medallion on the left
	var mc := Vector2(r.position.x + ms * 0.3, r.position.y + hgt * 0.5)
	names.draw_circle(mc + Vector2(0, 1.5), ms * 0.5, Color(0, 0, 0, 0.4))
	names.draw_circle(mc, ms * 0.5, ring.darkened(0.45))
	names.draw_circle(mc, ms * 0.5 - 2.0, ring)
	names.draw_circle(mc, ms * 0.5 - 4.0, ring.darkened(0.25))
	var isz := ms * 0.66
	Glyph.paint(names, glyph, mc - Vector2(isz, isz) * 0.5, isz, UI.PARCH)
	var tx := r.position.x + ms * 0.6 + 8.0
	names.draw_string(f, Vector2(tx, r.position.y + hgt * 0.5 + fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.PARCH)
	var ix := tx + tw + 4.0
	for g in icons:
		Glyph.paint(names, g, Vector2(ix, r.position.y + 2.0), hgt - 4.0, UI.PARCH)
		ix += hgt - 4.0
	return true

func _draw_names() -> void:
	_plates = hud_ui.covered() if hud_ui else []
	_draw_route()
	_draw_ripples()
	var m := c.me()
	var evs := {}
	for n in c.news:
		if int(n.get("town", -1)) >= 0 and EVENT_ICON.has(n["kind"]):
			evs[int(n["town"])] = EVENT_ICON[n["kind"]]
	# how far names are worth reading
	var reach := maxf(520.0, dist * 1.7)
	# realm names, engraved and faint, when looking from high up
	if dist > 260.0:
		var by_realm := {}
		for t in c.towns:
			if not by_realm.has(t["f"]):
				by_realm[t["f"]] = []
			by_realm[t["f"]].append(t)
		for f in by_realm:
			if not DB.REALMS.has(f):
				continue
			var own: Array = by_realm[f]
			var cen := Vector3.ZERO
			for t in own:
				cen += Vector3(t["x"], 0, t["y"])
			cen /= own.size()
			if _away(cen.x, cen.z) > reach or not Mare.known(c, Vector2(cen.x, cen.z)):
				continue
			cen.x = sx(cen.x)
			var a := clampf((dist - 260.0) / 120.0, 0.0, 1.0)
			var rp := _screen(cen + Vector3(0, 30, 0))
			var blocked := false
			for q in _plates:
				if (q as Rect2).grow(30.0).has_point(rp):
					blocked = true
			if blocked:
				continue
			_label_at(cen + Vector3(0, 30, 0), " ".join(L.faction_name(f).to_upper().split("")).replace("   ", "  "), Color(DB.faction_color(f).lightened(0.45), 0.85 * a), 26)
	# towns first, then castles, places, armies
	var order := c.towns.filter(func(t): return _away(t["x"], t["y"]) < reach and Mare.known(c, Vector2(t["x"], t["y"])))
	order.sort_custom(func(x, y): return (0 if x.get("kind", "town") == "town" else 1) < (0 if y.get("kind", "town") == "town" else 1))
	for t in order:
		var castle: bool = t.get("kind", "town") == "castle"
		if castle and dist > 380.0:
			continue
		if not castle and dist > 900.0 and not (t.has("capital") and t["f"] == t["capital"]):
			continue
		var icons: Array = []
		var ringed: bool = t.has("siege") or int(c.siege_camp.get("town", -1)) == int(t["id"])
		if ringed:
			icons.append("siege")
		if t.has("capital") and t["f"] == t["capital"]:
			icons.append("crown")
		if int(t.get("tourney", 0)) >= c.day():
			icons.append("shield")
		if evs.has(int(t["id"])):
			icons.append(evs[int(t["id"])])
		if t.get("port", false) and dist < 260.0:
			icons.append("anchor")
		var ring := UI.BRASS if t["f"] == "player" else DB.faction_color(t["f"])
		var hostile := c.hostile_to_player(t["f"])
		# a town under siege pulses in red
		var edge := UI.RED.lightened(0.2) if hostile else Color(0, 0, 0, 0)
		if ringed:
			edge = UI.RED.lerp(UI.BRASS, 0.5 + 0.5 * sin(_anim_t * 4.0))
		_plate(Vector3(sx(t["x"]), _h(t["x"], t["y"]) + minf(9.0 if not castle else 7.0, 2.4 + dist * 0.13), t["y"]), str(t["name"]), "tower" if castle else "castle", ring, 14 if castle else 17, icons, edge, not castle)
	var my: Node3D = party_nodes.get(int(m["id"]))
	if my:
		_plate(_drawn_at(m, my) + Vector3(0, clampf(dist * 0.12, 1.2, 12.0), 0), "%d" % c.men(m), "captain", UI.BRASS, 15, [], UI.BRASS)
	if dist < 220.0:
		for st in c.sites:
			if _away(st["x"], st["y"]) < reach:
				_plate(Vector3(sx(st["x"]), _h(st["x"], st["y"]) + minf(5.0, 1.6 + dist * 0.07), st["y"]), L.t(st["name"]), Hud.site_icon(str(st["kind"])), Color(0.45, 0.38, 0.28), 13)
	for p in c.parties:
		if p["kind"] == "player":
			continue
		if dist > 260.0 and not p.get("king", false):
			continue
		var n: Node3D = party_nodes.get(int(p["id"]))
		if n == null or _away(p["x"], p["y"]) > reach:
			continue
		var hostile: bool = c.at_war("player", p["f"]) or p["f"] == "bandits"
		var g := "helm"
		match str(p["kind"]):
			"caravan": g = "cart"
			"villager": g = "wheat"
			"bandit", "bandits": g = "skull"
		if p["f"] == "bandits":
			g = "skull"
		if p.get("king", false):
			g = "crown"
		var txt := "%d" % c.men(p)
		if dist < 140.0 and p["kind"] == "lord":
			txt = L.t(p["name"]) + "  " + txt
		_plate(_drawn_at(p, n) + Vector3(0, clampf(dist * 0.1, 1.3, 10.0), 0), txt, g, UI.RED if hostile else DB.faction_color(p["f"]), 13, [], UI.RED.lightened(0.25) if hostile else Color(0, 0, 0, 0))

## where a company's name hangs: over its token, or over the head of its column
func _drawn_at(p: Dictionary, n: Node3D) -> Vector3:
	var id := int(p["id"])
	if not columns.shown.has(id):
		return n.position
	var q := where(p) + (columns.cols[id]["off"] as Vector2)
	return Vector3(sx(q.x), tiles.walk_y(q.x, q.y), q.y)

## the road ahead as marching dashes on the ground
func _draw_route() -> void:
	var m := c.me()
	var tgt := Vector2(m["tx"], m["ty"])
	var at := where(m)
	var pts: Array = [at]
	if not c.voyage.is_empty():
		# the sea route still to be run
		var done := float(c.voyage["done"])
		var all := float(c.voyage["len"])
		var d := done
		while d < all and pts.size() < 90:
			d = minf(all, d + 24.0)
			pts.append(Mare.along(c.voyage, d)[0])
		tgt = pts[pts.size() - 1]
	else:
		if at.distance_to(tgt) < 0.8:
			return
		for wpt in m.get("way", []):
			pts.append(Vector2(float(wpt[0]), float(wpt[1])))
		pts.append(tgt)
	var scr := PackedVector2Array()
	var lift := clampf(dist * 0.01, 0.06, 0.6)
	for q in pts:
		var w := Vector3(sx(q.x), maxf(0.0, tiles.walk_y(q.x, q.y)) + lift, q.y)
		if cam.is_position_behind(w):
			break
		scr.append(_screen(w))
	if scr.size() < 2:
		return
	names.draw_polyline(scr, Color(0, 0, 0, 0.35), 6.0, true)
	# dashes that move towards the goal
	var dash := 14.0
	var gap := 10.0
	var off := fmod(_anim_t * 40.0, dash + gap)
	var acc := -off
	for i in scr.size() - 1:
		var a2: Vector2 = scr[i]
		var b2: Vector2 = scr[i + 1]
		var L2 := a2.distance_to(b2)
		if L2 < 0.01:
			continue
		var d := (b2 - a2) / L2
		var s0 := acc
		while s0 < L2:
			var s1 := minf(s0 + dash, L2)
			if s1 > 0.0:
				names.draw_line(a2 + d * maxf(s0, 0.0), a2 + d * s1, UI.BRASS.lightened(0.35), 3.0, true)
			s0 += dash + gap
		acc = s0 - L2 - (dash + gap)
	# the goal: a pulsing ring
	var gp: Vector2 = scr[scr.size() - 1]
	var k := fmod(_anim_t, 1.2) / 1.2
	names.draw_arc(gp, 8.0 + k * 18.0, 0, TAU, 28, Color(UI.BRASS, 1.0 - k), 3.0, true)
	names.draw_circle(gp, 5.0, UI.BRASS)

## a ring that spreads where the finger touched the map
func _draw_ripples() -> void:
	for r in ripples:
		var k: float = r[1] / 0.55
		names.draw_arc(r[0], 6.0 + k * 34.0, 0, TAU, 32, Color(1, 0.95, 0.8, 0.8 * (1.0 - k)), 3.0 * (1.0 - k) + 1.0, true)

func _hud_update(delta: float) -> void:
	_anim_t += delta
	for r in ripples:
		r[1] += delta
	ripples = ripples.filter(func(r): return r[1] < 0.55)
	names.queue_redraw()
	hud_ui.refresh(delta)

func _toast(t: String) -> void:
	if hud_ui:
		hud_ui.notify(t)
	if modal == null and view == null:
		return
	# a menu hides the notices of the map: say it again on top
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ornate.card("active", 10))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UI.label(t, 16, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(520, 0)
	p.add_child(l)
	add_child(p)
	p.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_left = 0; p.offset_right = 0; p.offset_top = -14; p.offset_bottom = -14
	var tw := p.create_tween()
	tw.tween_interval(2.8)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)

# ---------------------------------------------------------------- input
func _ground(screen: Vector2) -> Vector2:
	var vp := PixelArt.to_view(svc, screen)
	var o := cam.project_ray_origin(vp)
	var d := cam.project_ray_normal(vp)
	var t := 0.0
	var p := o
	var fine := clampf(dist * 0.012, 0.1, 0.6)
	for k in 320:
		p = o + d * t
		var under := maxf(0.0, _h(p.x, p.z)) - drop(p.x, p.z)
		if p.y <= under + fine * 0.3:
			break
		t += maxf(fine, (p.y - under) * 0.6)
	return Vector2(p.x, p.z)        # x on the near side of the round world

func _on_input(e: InputEvent) -> void:
	if modal != null:
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			dist_goal = clampf((dist_goal if dist_goal > 0.0 else dist) * 0.82, ZOOM_MIN, ZOOM_MAX)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			dist_goal = clampf((dist_goal if dist_goal > 0.0 else dist) * 1.22, ZOOM_MIN, ZOOM_MAX)
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			touches[e.index] = e.position
			if touches.size() == 1:
				drag_start = e.position
				dragging = false
				pan_vel = Vector3.ZERO
			else:
				var v := touches.values()
				pinch0 = (v[0] as Vector2).distance_to(v[1])
				twist0 = ((v[1] as Vector2) - (v[0] as Vector2)).angle()
		else:
			touches.erase(e.index)
			if touches.is_empty() and not dragging:
				pan_vel = Vector3.ZERO
				_tap(e.position)
			if touches.is_empty():
				dragging = false
	elif e is InputEventScreenDrag:
		touches[e.index] = e.position
		if touches.size() >= 2:
			var v := touches.values()
			var d := (v[0] as Vector2).distance_to(v[1])
			if pinch0 > 10:
				dist = clampf(dist * pinch0 / maxf(10, d), ZOOM_MIN, ZOOM_MAX)
				dist_goal = -1.0
			pinch0 = d
			# a twist of the fingers turns the view when close to the ground
			var twist := ((v[1] as Vector2) - (v[0] as Vector2)).angle()
			if dist < 70.0:
				yaw = wrapf(yaw + wrapf(twist - twist0, -PI, PI), -PI, PI)
			twist0 = twist
			dragging = true
			return
		if e.position.distance_to(drag_start) > 14:
			dragging = true
			follow = false
			var k := dist / 500.0 * float(svc.stretch_shrink) * 0.5
			var mv := Vector3(-e.relative.x * cos(yaw) - e.relative.y * sin(yaw), 0, e.relative.x * sin(yaw) - e.relative.y * cos(yaw)) * k
			pivot += mv
			pan_vel = pan_vel.lerp(mv * 60.0, 0.5)

func _tap(screen: Vector2) -> void:
	ripples.append([screen, 0.0])
	if not c.voyage.is_empty():
		paused = false
		_time_marks()
		_toast(L.t("In mare la rotta è già tracciata."))
		return
	# what is under the finger on screen (name plates included) wins over the ground
	var best := 46.0 * 46.0
	var pick := {}
	for t in c.towns:
		if _away(t["x"], t["y"]) > maxf(600.0, dist * 2.0):
			continue
		for hh in [0.0, minf(9.0, 2.4 + dist * 0.13)]:
			var w := Vector3(sx(t["x"]), _h(t["x"], t["y"]) + hh, t["y"])
			if not cam.is_position_behind(w):
				var d := _screen(w).distance_squared_to(screen + Vector2(0, 12.0 if hh > 0.0 else 0.0))
				if d < best:
					best = d
					pick = {"town": int(t["id"])}
	if dist < 220.0:
		for st in c.sites:
			if _away(st["x"], st["y"]) > 600.0:
				continue
			var w := Vector3(sx(st["x"]), _h(st["x"], st["y"]) + 2.0, st["y"])
			if not cam.is_position_behind(w):
				var d := _screen(w).distance_squared_to(screen)
				if d < best:
					best = d
					pick = {"site": int(st["id"])}
	if not pick.is_empty():
		var p0: Vector2
		if pick.has("town"):
			var t: Dictionary = c.towns[pick["town"]]
			p0 = Vector2(t["x"], t["y"])
		else:
			var st: Dictionary = c.sites[pick["site"]]
			p0 = Vector2(st["x"], st["y"])
		screen = _screen(Vector3(sx(p0.x), _h(p0.x, p0.y), p0.y))
	var p := _ground(screen)
	follow = true
	camping = false
	if paused:
		paused = false
	_time_marks()
	goal_town = -1
	goal_site = -1
	goal_party = -1
	var finger := clampf(dist * 0.09, 1.4, 5.0)
	# another shore: it takes a ship
	var there := Mappa.land_at(c, Vector2(Mappa.wrap_x(p.x), p.y))
	if there >= 0 and there != c.home_land():
		_offer_passage(Vector2(Mappa.wrap_x(p.x), p.y), there)
		return
	for st in c.sites:
		if Vector2(sx(st["x"]), st["y"]).distance_to(p) < maxf(finger, 3.5):
			c.move_to(st["x"], st["y"] + 3.0, true)
			goal_site = int(st["id"])
			if Vector2(c.me()["x"], c.me()["y"]).distance_to(Vector2(st["x"], st["y"])) < 6.0:
				_open_site(goal_site)
				goal_site = -1
			Sfx.play("order")
			return
	for t in c.towns:
		if Vector2(sx(t["x"]), t["y"]).distance_to(p) < maxf(minf(finger + 2.0, 7.0), town_radius(t)):
			c.move_to(t["x"], t["y"] + 4.0, true)
			goal_town = int(t["id"])
			if Vector2(c.me()["x"], c.me()["y"]).distance_to(Vector2(t["x"], t["y"])) < 7.0:
				_open_town(goal_town)
				goal_town = -1
			Sfx.play("order")
			return
	for q in c.parties:
		var qa := where(q)
		if q["kind"] != "player" and Vector2(sx(qa.x), qa.y).distance_to(p) < finger:
			c.move_to(q["x"], q["y"])
			goal_party = int(q["id"])
			Sfx.play("order")
			return
	if Mappa.reachable(c, Mappa.wrap_x(p.x), p.y):
		c.move_to(Mappa.wrap_x(p.x), p.y)
		Sfx.play("order")
	elif Mare.near_ship(c):
		_offer_passage(Vector2(Mappa.wrap_x(p.x), p.y), c.home_land())
	else:
		_toast(L.t("Non si passa di lì."))

## a tap beyond the sea: with your ship at hand you may set sail for that coast, otherwise you
## are told where passage is to be had
func _offer_passage(p: Vector2, li: int) -> void:
	if not Mare.near_ship(c):
		_toast(L.t("Per arrivarci serve una nave: cercate un passaggio in un porto."))
		return
	var plan := Mare.landfall(c, p)
	if plan.has("why"):
		_toast(L.t(plan["why"]))
		return
	var length := Mare.length(plan["route"])
	var v := _modal(L.t("Si salpa?"), 560)
	var land_name := L.t(Mappa.LANDS[int(plan["land"])]["name"]) if Mare.known(c, plan["at"]) else L.t("Terre sconosciute")
	v.add_child(UI.wrap(L.t("Rotta per: %s. Circa %d giorni di navigazione, con la vostra nave.") % [land_name, Mare.days_for(c, length, str(c.ship["kind"]))], 19, UI.PARCH))
	v.add_child(UI.primary(L.t("Salpa"), func():
		var why := Mare.sail_own(c, p)
		_close()
		if why != "":
			_toast(L.t(why))
		else:
			set_sail()))
	v.add_child(UI.button(L.t("Restiamo a terra"), _close))

## the anchor is up: the eye draws back to follow the ship
func set_sail() -> void:
	follow = true
	paused = false
	camping = false
	dist_goal = maxf(dist, 120.0)
	_time_marks()
	Sfx.play("drum", 0.7)
	Game.save_campaign()

## something happens in mid ocean
func _on_sea_event(kind: String) -> void:
	if kind != "pirati" or c.voyage.is_empty() or not c.voyage.has("fight"):
		return
	running = false
	c.parties = c.parties.filter(func(p): return not p.get("pirate", false))
	var foes := Mare.pirates(c)
	var pid := int(foes["id"])
	var men := c.men(foes)
	c.parties.erase(foes)       # they join the world only if it comes to blows
	var v := _modal(L.t("Vele nere all'orizzonte"), 620)
	if _sea_said != c.day():
		_sea_said = c.day()
		Sfx.play("drum", 0.8)
	var head := UI.hbox(12)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(UI.medal("skull", 60, UI.RED, Color(0.12, 0.1, 0.08)))
	head.add_child(UI.ichip("men", str(c.men(c.me())), UI.BLUE, L.t("Noi")))
	head.add_child(UI.ichip("men", str(men), UI.RED, L.t("Loro")))
	v.add_child(head)
	v.add_child(UI.wrap(L.t("I pirati accostano per l'arrembaggio."), 19, UI.PARCH))
	var fight := func(auto: bool):
		c.parties.append(foes)
		_close()
		if auto:
			var res := c.autoresolve(pid)
			c.apply_battle(pid, res)
			Game.save_campaign()
			_toast(Game.note_text(c.chron[-1]))
		else:
			Game.save_campaign()
			Game.start_battle(c.battle_cfg(pid, Settings.max_per_side), "campaign")
	v.add_child(UI.with_icon(UI.primary(L.t("Respingi l'arrembaggio"), fight.bind(false)), "sword", 34))
	v.add_child(UI.with_icon(UI.button(L.t("Lascia fare ai capitani"), fight.bind(true)), "dice"))
	var toll := Mare.toll(c)
	var pay := UI.with_icon(UI.button(L.t("Paga il pedaggio (%d fiorini)") % toll, func():
		if Mare.pay(c):
			_close()
			_toast(Game.note_text(c.chron[-1]))), "coin")
	pay.disabled = c.gold < toll
	v.add_child(pay)
	if not c.voyage.get("fled", false):
		v.add_child(UI.with_icon(UI.button(L.t("Forza le vele (%d%% di riuscita)") % int(Mare.flee_chance(c) * 100.0), func():
			c.voyage["fled"] = true
			if Mare.flee(c):
				c.voyage.erase("fled")
				_close()
				_toast(Game.note_text(c.chron[-1]))
			else:
				_toast(L.t("Non ci mollano: tocca difendersi o pagare."))
				_on_sea_event("pirati")), "retreat"))

# ---------------------------------------------------------------- panels
func _modal(title: String, w := 640.0, keep_view := false, aside := false) -> VBoxContainer:
	if keep_view:
		_drop()
	else:
		_close()
	modal = Control.new()
	modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(modal)
	if not aside:
		modal.add_child(UI.dim())
	var p := UI.panel(Vector2(w, 0))
	p.add_theme_stylebox_override("panel", Ornate.panel(26))
	var sc := Pager.new()
	sc.key = "modal:" + title          # rebuilt after an action: stay on the same page
	sc.custom_minimum_size = Vector2(w - 52, 0)
	sc.max_h = minf(600.0, get_viewport_rect().size.y - 110)
	p.add_child(sc)
	var v := UI.vbox(10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	var head := UI.label(title, 30, UI.BRASS, HORIZONTAL_ALIGNMENT_CENTER)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(head)
	if aside:
		# down the left side, so that the place stays in sight
		var box := UI.center(p)
		box.set_anchors_preset(Control.PRESET_LEFT_WIDE)
		box.offset_right = w + 20
		modal.add_child(box)
	else:
		modal.add_child(UI.center(p))
	UI.pop_in(p)
	return v

func _drop() -> void:
	if modal:
		modal.queue_free()
		modal = null

## leave whatever is open, the view of the place with it
func _close() -> void:
	_drop()
	if view:
		view.queue_free()
		view = null
		view_key = ""

## the 3D view of a place, kept while you move between its pages
func _show_view(key: String, spec: Dictionary) -> void:
	if view and view_key == key:
		return
	if view:
		view.queue_free()
	view = Vista.new()
	view.setup(spec)
	view_key = key
	add_child(view)

func _town_view(tid: int) -> void:
	var t: Dictionary = c.towns[tid]
	var own: bool = t["f"] == "player"
	_show_view("t%d%s" % [tid, t["f"]], {"kind": "castle" if t.get("kind", "town") == "castle" else "town", "seed": tid * 13 + 7,
		"banner": DB.faction_color("player") if own else DB.faction_color(t["f"]), "capital": t.has("capital") and t["f"] == t["capital"],
		"hour": fmod(c.hours, 24.0), "weather": c.weather, "camp": true, "look": c.hero["look"], "panel": SIDE_W / maxf(1.0, get_viewport_rect().size.x),
		"season": Cronache.season(c)})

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
	var hostile: bool = c.at_war("player", e["f"]) or e["f"] == "bandits"
	var head := UI.hbox(12)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(head)
	if e["kind"] == "lord" and e.has("hero"):
		head.add_child(_face(int(e["hero"]), 76))
	else:
		head.add_child(UI.medal("skull" if e["f"] == "bandits" else ("crown" if e.get("king", false) else "helm"), 64, UI.RED if hostile else DB.faction_color(e["f"]), Color(0.12, 0.1, 0.08)))
	var hv := UI.vbox(0)
	hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(hv)
	hv.add_child(UI.title(L.t(e["name"]), 24, UI.PARCH))
	hv.add_child(UI.label(L.faction_name(e["f"]), 16, UI.MUTED))
	# who is stronger: a tug of war bar
	var mine: float = c.power(c.me())
	var theirs: float = c.power(e)
	var pw: float = theirs / maxf(1.0, mine)
	var est := L.t("Più deboli di noi") if pw < 0.8 else (L.t("Forze pari") if pw < 1.25 else L.t("Più forti di noi"))
	var bar_row := UI.hbox(8)
	bar_row.add_child(UI.ichip("men", str(c.men(c.me())), UI.BLUE, L.t("Noi")))
	var tug := UI.bar(mine, mine + theirs, UI.BLUE.lightened(0.1), 14)
	tug.add_theme_stylebox_override("background", UI.sb(UI.RED.darkened(0.1), Color(0, 0, 0, 0.6), 1, 6, 0))
	tug.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tug.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar_row.add_child(tug)
	bar_row.add_child(UI.ichip("men", str(c.men(e)), UI.RED, L.t("Loro")))
	v.add_child(bar_row)
	v.add_child(UI.label(est + ("  ·  " + L.t("Generale: ") + L.t(["Recluta", "Capitano", "Veterano", "Maestro di guerra"][clampi(int(e["rank"]), 0, 3)]) if e["kind"] == "lord" else ""), 17, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
	var units := {}
	for r in e["regs"]:
		units[r["type"]] = int(units.get(r["type"], 0)) + int(r["men"])
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	for k in units:
		flow.add_child(UI.ichip(Glyph.for_unit(k), "%s %d" % [L.unit_name(k), units[k]], UI.PARCH, "", 15))
	v.add_child(flow)
	v.add_child(UI.with_icon(UI.button(L.t("Parla"), func(): _talk(pid)), "scroll"))
	for t in c.towns:
		if t["f"] == "player" and t.has("siege") and int(t["siege"]["by"]) == pid:
			var tid := int(t["id"])
			v.add_child(UI.with_icon(UI.button(L.t("Entra in %s e difendi le mura") % t["name"], func():
				_close()
				c.pending = -1
				Game.save_campaign()
				Game.start_battle(c.defence_cfg(tid, Settings.max_per_side), "campaign")), "tower"))
	v.add_child(UI.with_icon(UI.primary(L.t("Schierati e combatti"), func():
		_close()
		Game.save_campaign()
		Game.start_battle(c.battle_cfg(pid, Settings.max_per_side), "campaign")), "sword", 34))
	v.add_child(UI.with_icon(UI.button(L.t("Lascia fare ai capitani"), func():
		var res := c.autoresolve(pid)
		c.apply_battle(pid, res)
		Game.save_campaign()
		_close()
		_toast(Game.note_text(c.chron[-1]))), "dice"))
	v.add_child(UI.with_icon(UI.button(L.t("Ripiega"), func():
		_toast(L.t(c.flee(pid)))
		_close()), "retreat"))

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

func _row(v: VBoxContainer, glyph: String, text: String, btn: String, cb: Callable, enabled := true, bw := 190.0, pic: Texture2D = null) -> void:
	var h := UI.hbox(10)
	if pic:
		# a face or a soldier in the round, from our own figures
		var tr := TextureRect.new()
		tr.texture = pic
		tr.custom_minimum_size = pic.get_size()
		tr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		h.add_child(tr)
	elif glyph != "":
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

const TOWN_PAGES := {"reclute": "Reclutamento", "mercato": "Mercato", "bottega": "Bottega", "incarichi": "Bacheca", "condotta": "Condotta",
	"prigionieri": "Mercante di riscatti", "torneo": "Arena", "feudo": "Governo del feudo", "festa": "Festa", "taverna": "Taverna", "rocca": "Rocca", "notabili": "Notabili", "signori": "Signori presenti",
	"gilda": "Gilda dei mercanti", "banco": "Banco", "porto": "Porto", "magazzino": "Magazzino"}
const SIDE_W := 500.0
var town_side := 0          # the open face of the city menu: 0 people, 1 trades
var town_seen := -1

## the screen of a place: its 3D view, your strip on top, the menu down the left side
func _side_modal(title: String, sub: String, crest := "", crest_col := UI.BRASS, tid := -1) -> VBoxContainer:
	_drop()
	if tid >= 0:
		_town_view(tid)
	modal = Control.new()
	modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(modal)
	# --- the strip across the top
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", Ornate.bar(6))
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = TopBar.H
	modal.add_child(bar)
	var top := UI.hbox(8)
	bar.add_child(top)
	top.add_child(TopBar.captain(c))
	var food := c.food / maxi(1, Cronache.food_per_day(c))
	for chip in [UI.ichip("men", "%d / %d" % [Truppe.men(c), Truppe.cap(c)], UI.PARCH), UI.ichip("food", L.t("%d giorni") % food, UI.PARCH if food > 3 else UI.RED)]:
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(chip)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	for t in [["personaggio", "Capitano"], ["inventario", "Inventario"], ["truppe", "Truppe"], ["clan", "Clan"], ["missioni", "Missioni"]]:
		var key: String = t[0]
		top.add_child(UI.tab_button(L.t(t[1]), func(): open_book(key, "", tid if key == "inventario" else -1), false, "", 0, 50, 13))
	top.add_child(TopBar.close_button(func():
		Game.save_campaign()
		_close()))
	# --- the menu
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ornate.side(14))
	p.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	p.offset_top = TopBar.H
	p.offset_right = SIDE_W
	modal.add_child(p)
	UI.slide_in(p, Vector2(-100, 0), 0.0, 0.25)
	var outer := UI.vbox(8)
	p.add_child(outer)
	var head := UI.hbox(12)
	outer.add_child(head)
	if crest != "":
		head.add_child(UI.medal(crest, 58, crest_col, crest_col.darkened(0.7)))
	var hv := UI.vbox(0)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(hv)
	var nm := UI.title(title, 28 if title.length() < 20 else 22, UI.BRASS)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hv.add_child(nm)
	if sub != "":
		hv.add_child(UI.wrap(sub, 14, UI.MUTED))
	var sc := Pager.new()
	sc.key = "side:%d:%s" % [tid, title]
	outer.add_child(sc)
	var v := UI.vbox(8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	v.set_meta("outer", outer)
	return v

## the one way out, pinned under the menu
func _way_out(v: VBoxContainer, text: String, cb: Callable) -> void:
	var outer: VBoxContainer = v.get_meta("outer")
	outer.add_child(UI.leave(text, cb))

## one line of the place's menu; two abreast (one, if `cols` is set to 1 on the box)
func _entry(v: VBoxContainer, glyph: String, text: String, detail: String, cb: Callable, enabled := true) -> void:
	var cols: int = v.get_meta("cols", 2)
	var grid: GridContainer = null
	if v.get_child_count() > 0 and v.get_child(v.get_child_count() - 1) is GridContainer and v.get_child(v.get_child_count() - 1).has_meta("entries"):
		grid = v.get_child(v.get_child_count() - 1)
	else:
		grid = GridContainer.new()
		grid.columns = cols
		grid.set_meta("entries", true)
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 6)
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(grid)
	var b := UI.entry(glyph, text, detail, cb, enabled, 56)
	grid.add_child(b)

func _town_menu(tid: int) -> void:
	var t: Dictionary = c.towns[tid]
	var own: bool = t["f"] == "player"
	var castle: bool = t.get("kind", "town") == "castle"
	var who := L.t("Il tuo feudo") if own else L.faction_name(t["f"])
	if str(t.get("owner", "")) != "" and not own:
		who += "  ·  " + L.t("signore: ") + str(t["owner"])
	if t.has("capital") and t["f"] == t["capital"]:
		who += "  ·  " + L.t("capitale")
	var v := _side_modal(t["name"], (L.t("Castello") if castle else L.t("Città")) + "  ·  " + who, "tower" if castle else "castle", UI.BRASS if own else DB.faction_color(t["f"]), tid)
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 6)
	var stat := func(glyph: String, name: String, value: String, col: Color) -> Control:
		return UI.ichip(glyph, name + "  " + value, col, name)
	Borghi.ensure_town(c, t)
	# from outside a closed gate you only see what the siege page counts
	if c.can_enter(t):
		chips.add_child(stat.call("growth", L.t("Prosperità"), L.t(Borghi.pro_label(t)), UI.BRASS))
		chips.add_child(stat.call("helm", L.t("Guarnigione"), str(int(t["garrison"])), UI.PARCH))
		chips.add_child(stat.call("food", L.t("Cibo"), str(int(t["foodst"])), UI.GREEN if float(t["foodst"]) > 10 else UI.RED))
		chips.add_child(stat.call("spear", L.t("Milizia"), str(int(t["mil"])), UI.PARCH))
	if own:
		Regno.fief(t)
		chips.add_child(stat.call("heart", L.t("Lealtà"), str(int(t["loyal"])), UI.GREEN if float(t["loyal"]) >= 40 else UI.RED))
		chips.add_child(stat.call("coin", L.t("Rendita"), str(Regno.rent(c, t)), UI.BRASS))
	if int(t.get("tourney", 0)) >= c.day():
		chips.add_child(UI.ichip("shield", L.t("Torneo"), UI.BRASS))
	if Regno.feast_here(c, tid):
		chips.add_child(UI.ichip("cup", L.t("Festa"), UI.BRASS))
	if t.get("port", false):
		chips.add_child(UI.ichip("anchor", L.t("Porto"), UI.BLUE))
	if Eventi.plague_at(c, t):
		chips.add_child(UI.ichip("plague", L.t("Peste"), UI.RED))
	var rel := int(c.rep.get(t["f"], 0))
	if not own and t["f"] != "bandits":
		chips.add_child(stat.call("seal", L.t("Stima"), ("+" if rel > 0 else "") + str(rel), UI.GREEN if rel >= 0 else UI.RED))
	v.add_child(chips)
	# wanted man
	if not c.hostile_to_player(t["f"]) and Regno.wanted(c, t["f"]):
		v.add_child(UI.wrap(L.t("Le guardie vi riconoscono: c'è una taglia sulla vostra testa."), 19, UI.RED.lightened(0.3)))
		var bt := Regno.bounty(c, t["f"])
		_entry(v, "skull", L.t("Paga la taglia") + " (%d)" % bt, "", func():
			_say(Regno.pay_bounty(c, t["f"]))
			_open_town(tid), c.gold >= bt)
		_way_out(v, L.t("Vai via"), _close)
		return
	# enemy walls: the siege camp
	if not c.can_enter(t):
		v.set_meta("cols", 1)
		SiegePage.build(self, v, tid)
		_way_out(v, L.t("Vai via"), _close)
		return
	if own and t.has("siege"):
		SiegePage.defence(self, v, tid)
	if own and int(t.get("fresh", -1)) == c.day():
		v.add_child(UI.with_icon(UI.button(L.t("Lascia saccheggiare (+%d fiorini, odio e rovine)") % Assedi.sack_value(t), func():
			_say(Assedi.sack(c, tid))
			Game.save_campaign()
			_open_town(tid)), "fire"))
	Mondo.progress(c, "town", tid)
	if Eventi.plague_at(c, t) and int(t.get("pl_day", -1)) != c.day():
		t["pl_day"] = c.day()
		_toast(L.t(Eventi.on_enter(c, t)))
	# a city has two faces, its people and its trades; a castle has only the first
	if tid != town_seen:
		town_seen = tid
		town_side = 0
	var side := 0 if castle else town_side
	Pager.tag(v, str(side))          # the other face of the city starts from its first page
	var nots := Borghi.notables_at(c, "t%d" % tid)
	var favs := nots.filter(func(n): return not (n["issue"] as Dictionary).is_empty()).size()
	var wanted := _bands_near(tid).size()
	if not castle:
		var due := Commercio.taken_orders(c).filter(func(o): return int(o["to"]) == tid).size()
		var row := UI.hbox(8)
		for k in 2:
			var n := (favs + wanted) if k == 0 else due
			var kk: int = k
			var b := UI.tab_button(L.t(["La città", "Gli affari"][k]), func():
				town_side = kk
				_open_town(tid), side == k, str(n) if n > 0 else "", 0, 46, 16)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(b)
		v.add_child(row)
	if side == 0:
		if Regno.feast_here(c, tid):
			_entry(v, "cup", L.t("La festa"), L.t("Signori e musici"), func(): _open_town(tid, "festa"))
		if castle:
			_entry(v, "people", L.t("Recluta"), L.t("Volontari: %d tipi") % t["pool"].size(), func(): _open_town(tid, "reclute"))
		else:
			_entry(v, "people", L.t("Notabili"), L.t("Reclute e favori (%d)") % favs if favs > 0 else L.t("Reclute e favori"), func(): _open_town(tid, "notabili"))
		var present := _lords_here(tid)
		if not present.is_empty():
			_entry(v, "crown", L.t("Signori"), ", ".join(present.map(func(h): return str(h["name"]))), func(): _open_town(tid, "signori"))
		if own:
			_entry(v, "seal", L.t("Il feudo"), L.t("Tasse e cantieri"), func(): _open_town(tid, "feudo"))
		if not castle:
			_entry(v, "scroll", L.t("Bacheca"), L.t("Incarichi e taglie (%d)") % wanted if wanted > 0 else L.t("Incarichi"), func(): _open_town(tid, "incarichi"))
			_entry(v, "cup", L.t("Taverna"), L.t("Mercenari e voci"), func(): _open_town(tid, "taverna"))
		_entry(v, "castle", L.t("Rocca") if castle else L.t("Palazzo"), L.t("Condotte e incarichi"), func(): _open_town(tid, "rocca"))
		if castle:
			_entry(v, "anvil", L.t("Armaiolo"), L.t("Armi, cavalli, fucina"), func(): open_book("inventario", "", tid))
		else:
			_entry(v, "swords", L.t("Arena"), L.t("Torneo in corso!") if int(t.get("tourney", 0)) >= c.day() else L.t("Duelli di prova"), func(): _open_town(tid, "torneo"))
		_entry(v, "hourglass", L.t("Aspetta"), L.t("Un giorno di riposo"), func():
			c.advance(24.0)
			c.morale = minf(100.0, c.morale + 3.0)
			_open_town(tid))
	else:
		_entry(v, "stall", L.t("Mercato"), L.t("Viveri e merci"), func(): _open_town(tid, "mercato"))
		_entry(v, "anvil", L.t("Armaiolo"), L.t("Armi, cavalli, fucina"), func(): open_book("inventario", "", tid))
		_entry(v, "tools", L.t("Botteghe"), L.t("Rendono ogni giorno"), func(): _open_town(tid, "bottega"))
		TradeUI.town_entries(self, v, tid)
	_way_out(v, L.t("Esci dall'insediamento"), func():
		Game.save_campaign()
		_close())
	_camp_note()

## a word under the tents in the view
func _camp_note() -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ornate.card("normal", 10))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(UI.label(L.t("Compagnia accampata: %d / %d uomini") % [Truppe.men(c), Truppe.cap(c)], 15, UI.PARCH))
	modal.add_child(p)
	p.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_left = -16; p.offset_right = -16; p.offset_top = -14; p.offset_bottom = -14

func _open_town(tid: int, tab := "menu") -> void:
	var t: Dictionary = c.towns[tid]
	if tab == "menu" or not c.can_enter(t) or (not c.hostile_to_player(t["f"]) and Regno.wanted(c, t["f"])):
		_town_menu(tid)
		return
	var own: bool = t["f"] == "player"
	_town_view(tid)
	var v := _modal(t["name"] + "  ·  " + L.t(TOWN_PAGES.get(tab, "")), 1100.0 if tab == "mercato" else 780.0, true)
	if TradeUI.handles(tab):
		TradeUI.page(self, v, tid, tab)
		v.add_child(UI.button(L.t("Indietro"), func(): _open_town(tid, "menu"), 0, 50))
		return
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
				if c.gold >= mc and Truppe.room(c) >= mn:
					c.gold -= mc
					Truppe.add(c, mt, mn, 2)
					Truppe.normalize(c)
					Eroe.practice(c, "comando", 3.0)
					_toast(L.t("I mercenari si uniscono alla compagnia."))
				else:
					_toast(L.t("Non è possibile adesso."))
				_open_town(tid, "taverna"), c.gold >= mc, 120, Portraits.unit(mt, 60, 68))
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
					_open_town(tid, "taverna"), c.gold >= int(k["cost"]), 150, Portraits.companion(str(k["id"]), 68))
			if not c.prisoners.is_empty():
				_row(v, "chain", L.t("Il mercante di riscatti compra i prigionieri"), L.t("Apri"), func(): _open_town(tid, "prigionieri"))
			_row(v, "scroll", L.t("Offri da bere ai mercanti: raccontano i prezzi delle città vicine"), "15", func():
				if c.gold >= 15:
					c.gold -= 15
					var heard := Commercio.hear_prices(c, t)
					_toast(L.t("Ora conoscete i prezzi di: ") + ", ".join(heard) if not heard.is_empty() else L.t("Nessuna novità."))
				_open_town(tid, "taverna"), c.gold >= 15, 110)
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
			v.add_child(UI.label(L.t("Uomini: %d / %d") % [Truppe.men(c), Truppe.cap(c)], 18, Color(UI.PARCH, 0.8)))
			for u in t["pool"].keys():
				var cost := c.recruit_cost(tid, u)
				var uu: String = u
				if DB.UNITS[uu].has("realm") and not Schiere.glory_open(c, t):
					_row(v, Glyph.for_unit(u), "%s  ·  %d %s" % [L.unit_name(u), int(t["pool"][u]), L.t("uomini")], L.t("Bloccati"), func():
						_say(Schiere.GLORY_LOCK))
					continue
				_row(v, Glyph.for_unit(u), "%s  ·  %d %s" % [L.unit_name(u), int(t["pool"][u]), L.t("uomini")], L.t("Arruola") + " %d" % cost, func():
					_say(c.recruit(tid, uu))
					_open_town(tid, "reclute"), c.gold >= cost, 190, Portraits.unit(uu, 60, 68))
			var rc := c.refit_cost()
			if rc > 0:
				_row(v, "people", L.t("Completa i ranghi dei reparti"), "%d" % rc, func():
					if c.refit():
						_toast(L.t("I reparti sono di nuovo al completo."))
					_open_town(tid, "reclute"), c.gold >= rc)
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
				var cfg := Cronache.duel_cfg(c, clampi(int(c.hero["lvl"]) / 6, 0, 3), randi() % 99999)
				cfg["title"] = L.t("Allenamento")
				Game.start_battle(cfg, "practice")))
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
				Game.start_battle(Game.tourney_cfg(), "tourney")))
		"condotta":
			if c.contract.is_empty():
				if t["f"] == "player":
					v.add_child(UI.label(L.t("Qui comandi tu: le condotte si firmano nelle città dei regni."), 20))
				elif not Politica.can_mercenary(c):
					v.add_child(UI.wrap(L.t("Nessun regno assolda una compagnia senza nome: servono %d di fama (ne avete %d). Battete i briganti, vincete tornei, portate a termine incarichi.") % [Politica.MERCENARY_RENOWN, c.renown], 19))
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
			var mine := c.quests.filter(func(x): return int(x["town"]) == tid and x.get("kind", "") != "favore")
			v.add_child(UI.section(L.t("Incarico del podestà")))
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
			v.add_child(UI.section(L.t("Taglie affisse")))
			var bands := _bands_near(tid)
			if bands.is_empty():
				v.add_child(UI.label(L.t("Nessuna taglia: le strade qui attorno sono tranquille."), 18, UI.MUTED))
			var home := Vector2(t["x"], t["y"])
			for p in bands.slice(0, 4):
				var pid := int(p["id"])
				var away := Vector2(p["x"], p["y"]) - home
				var days := away.length() / (Cronache.march_speed(c) * 24.0)
				var far := L.t("meno di un giorno") if days < 1.0 else L.t("%d giorni di marcia") % int(ceil(days))
				_row(v, "skull", L.t("%s: %d uomini, a %s, %s  ·  taglia %d") % [L.t(p["name"]), c.men(p), L.t(_bearing(away)), far, int(p.get("bounty", 40))], L.t("Segui"), func():
					_hunt(pid), true, 110)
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
	v.add_child(UI.button(L.t("Indietro"), func(): _open_town(tid, "menu"), 0, 50))

func _open_site(sid: int) -> void:
	var st: Dictionary = c.sites[sid]
	var kinds := {"villaggio": "village", "monastero": "abbey", "locanda": "inn", "rovina": "lair" if st.get("lair", false) else "ruin"}
	_show_view("s%d%s" % [sid, kinds.get(st["kind"], "work")], {"kind": kinds.get(st["kind"], "work"), "work": st["kind"], "seed": sid * 17 + 3,
		"hour": fmod(c.hours, 24.0), "weather": c.weather, "camp": true, "look": c.hero["look"], "panel": 660.0 / maxf(1.0, get_viewport_rect().size.x), "season": Cronache.season(c)})
	var v := _modal(L.t(st["name"]), 640, true, true)
	if Commercio.is_work(st):
		TradeUI.site(self, v, sid)
		v.add_child(UI.button(L.t("Riparti"), _close))
		return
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
				var cfg := Cronache.duel_cfg(c, clampi(1 + c.day() / 25, 1, 3), randi() % 99999)
				cfg["title"] = L.t("Sfida sulla strada")
				Game.start_battle(cfg, "duel")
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
	return cost + Commercio.transport_keep(c)

func _chronicle(_tab := "") -> void:
	open_book("missioni", "incarichi")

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
		_row(v, "bag", "%s  x%d  ·  %s" % [L.t(it.get("n", id)), int(count[id]), L.t(Armeria.stat_line(id))], "", func(): pass)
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
	v.add_child(UI.button(L.t("Giro guidato"), func():
		_close()
		Lessons.world(self)))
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
	if p["kind"] == "lord" and p.has("hero"):
		var face := _face(int(p["hero"]), 92)
		face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(face)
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
		if c.gold >= price * 5 and Cronache.room_for(c, g) >= 5:
			c.gold -= price * 5
			Commercio.note_cost(c, g, 5, price * 5)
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

## a lord or lady's face, from our own figures, in the colour of their realm
func _face(hid: int, side: float) -> Control:
	var h: Dictionary = c.heroes[hid]
	var col: Color = DB.faction_color(Nobili.realm_of(c, h)) if DB.FACTIONS.has(Nobili.realm_of(c, h)) else Portraits.TEAM
	return Portraits.round_of(Portraits.bust("noble", str(h["name"]), bool(h["female"]), 160, col), side)

## talking to a lord or lady: what you can ask depends on who they are and who you are
func _hero_talk(hid: int, back: Callable) -> void:
	var h: Dictionary = c.heroes[hid]
	h["met"] = true
	var v := _modal(str(h["name"]), 760)
	var face := _face(hid, 92)
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(face)
	var who := UI.wrap(_hero_line(h), 16, UI.MUTED)
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(who)
	var f := Nobili.realm_of(c, h)
	var greet := "Capitano." if int(h["rel"]) >= 0 else "Che volete?"
	if int(h["rel"]) >= 20:
		greet = "Che piacere vedervi, amico mio."
	var hello := UI.wrap("«" + L.t(greet) + "»", 22, UI.PARCH)
	hello.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hello)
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
		var said := UI.wrap(L.t(line), 16, UI.MUTED)
		said.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(said)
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
