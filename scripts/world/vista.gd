class_name Vista
extends SubViewportContainer
## A view of a place in true 3D, behind the menus: the walled town on its hill (or a castle, a
## village, an abbey, an inn, ruins), the river with its stone bridge, the road, vineyards,
## cypresses and fields, the company camped outside, under the sky of the hour and the weather.
## Built from the same pieces as the campaign map, only closer and richer.

static var holding := 0            # while > 0 the map must leave the global light alone

var spec := {}
var cam: Camera3D
var _t := 0.0
var _eye := Vector3.ZERO
var _aim := Vector3.ZERO
var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _plot := 13.0                  # radius of the flat top the place stands on
var _high := 5.0
var _road: Array = []              # [Vector2, ...] from the gate to the foreground
var _fires: Array = []

## spec: kind ("town", "castle", "village", "abbey", "inn", "ruin", "lair"), seed, banner, capital,
## hour, weather, camp (bool), panel (share of the width covered on the left), drift (bool), season
## the town in the afternoon, dimmed: the room behind the setting-up screens
static func behind(root: Control, seed_n := 21, dim := 0.58) -> void:
	var v := Vista.new()
	v.setup({"kind": "town", "seed": seed_n, "capital": true, "banner": Color(0.62, 0.13, 0.1), "camp": true, "hour": 17.2})
	root.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.045, 0.035, dim)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func setup(p: Dictionary) -> void:
	spec = p

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	holding += 1
	var vp := SubViewport.new()
	vp.own_world_3d = true
	Look.finish(self, vp)
	add_child(vp)
	var hour: float = spec.get("hour", 16.8)
	var weather: String = spec.get("weather", "Sereno")
	var env := Look.environment(weather, false, hour)
	vp.add_child(env)
	var sun := Look.sun(150.0, weather, hour)
	vp.add_child(sun)
	RenderingServer.global_shader_parameter_set("fog_par", Vector4(70.0, 0.0042, 0.8, 0.01))
	RenderingServer.global_shader_parameter_set("focus", Vector4(0, 0, 0, 0))
	RenderingServer.global_shader_parameter_set("sight", Vector4(0, 0, 0, 0))
	_rng.seed = int(spec.get("seed", 7)) * 31 + 5
	_noise.seed = int(spec.get("seed", 7))
	_noise.frequency = 0.035
	var kind: String = spec.get("kind", "town")
	if kind in ["village", "inn"]:
		_plot = 9.0
		_high = 2.4
	elif kind == "castle":
		_plot = 9.5
		_high = 7.0
	elif kind in ["abbey", "ruin", "lair", "work"]:
		_plot = 9.0
		_high = 4.0
	_lay_road()
	var world := Node3D.new()
	vp.add_child(world)
	_terrain(world)
	_river(world)
	_bridge(world)
	_roadway(world)
	_place(world, kind)
	_green(world, kind)
	if spec.get("camp", false):
		_camp(world)
	cam = Camera3D.new()
	cam.fov = 38.0
	cam.far = 600.0
	vp.add_child(cam)
	var far := 1.0 if kind == "town" else 0.8
	_eye = Vector3(-4.0, _high + 12.5 * far, 55.0 * far)
	_aim = Vector3(0.0, _high * 0.75 + 1.6, -3.0)
	_aim_camera(0.0)
	set_process(true)

func _exit_tree() -> void:
	holding = maxi(0, holding - 1)

func _process(delta: float) -> void:
	_t += delta
	_aim_camera(_t)
	for f in _fires:
		(f as OmniLight3D).light_energy = 1.2 + 0.35 * sin(_t * 11.0) + 0.2 * sin(_t * 23.0)

func _aim_camera(t: float) -> void:
	if cam == null:
		return
	var sway := Vector3(sin(t * 0.11) * 2.2, sin(t * 0.07) * 0.5, cos(t * 0.09) * 1.0) if spec.get("drift", true) else Vector3.ZERO
	cam.position = _eye + sway
	cam.look_at(_aim, Vector3.UP)
	# slide the picture so the place sits in the free part of the screen, beside the menu
	var panel: float = spec.get("panel", 0.0)
	var aspect := size.x / maxf(1.0, size.y)
	cam.h_offset = -panel * cam.position.distance_to(_aim) * tan(deg_to_rad(cam.fov * 0.5)) * aspect

# ---------------------------------------------------------------- the lie of the land

func river_z(x: float) -> float:
	return 20.0 + 4.5 * sin(x * 0.065 + float(int(spec.get("seed", 7)) % 7)) + x * 0.07

func height(x: float, z: float) -> float:
	var d := Vector2(x, z + 4.0).length()
	var h := _high * (1.0 - smoothstep(_plot, _plot * 2.4, d))
	# rolling ground around the hill, higher country at the back and the sides
	var rough := smoothstep(_plot, _plot + 9.0, d)
	h += _noise.get_noise_2d(x, z) * 2.2 * rough
	h += (6.0 + 9.0 * _noise.get_noise_2d(x * 0.6 + 80.0, z * 0.6)) * smoothstep(38.0, 85.0, -z + absf(x) * 0.25)
	h += 7.0 * smoothstep(52.0, 95.0, absf(x)) * (0.6 + _noise.get_noise_2d(x, z * 1.3))
	# the river has cut its bed
	var rd := absf(z - river_z(x))
	h = lerpf(h, -1.2, 1.0 - smoothstep(3.0, 7.5, rd))
	return h

func _road_dist(p: Vector2) -> float:
	var best := 999.0
	for k in _road.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, _road[k], _road[k + 1])))
	return best

func _lay_road() -> void:
	var pts := [Vector2(2.0, _plot - 5.0), Vector2(3.0, _plot - 0.5), Vector2(7.0, 12.0), Vector2(5.0, 17.0), Vector2(4.0, 27.0), Vector2(9.0, 34.0), Vector2(7.0, 44.0), Vector2(14.0, 62.0)]
	# smoothed: a spline through the way points
	_road = []
	for k in pts.size() - 1:
		var p0: Vector2 = pts[maxi(0, k - 1)]
		var p1: Vector2 = pts[k]
		var p2: Vector2 = pts[k + 1]
		var p3: Vector2 = pts[mini(pts.size() - 1, k + 2)]
		for s in 6:
			_road.append(p1.cubic_interpolate(p2, p0, p3, s / 6.0))
	_road.append(pts[-1])

func _terrain(world: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := -110.0
	var z0 := -125.0
	var step := 1.8
	var nx := int(220.0 / step) + 1
	var nz := int(195.0 / step) + 1
	for j in nz:
		for i in nx:
			var x := x0 + i * step
			var z := z0 + j * step
			var y := height(x, z)
			var d := Vector2(x, z + 4.0).length()
			var patch := _noise.get_noise_2d(x * 1.7 + 31.0, z * 1.7)
			var farm := smoothstep(0.0, 0.18, patch) * smoothstep(_plot + 6.0, _plot + 11.0, d) * smoothstep(6.0, 9.0, absf(z - river_z(x))) * (1.0 - smoothstep(4.0, 7.0, y))
			var wood := smoothstep(0.05, 0.3, _noise.get_noise_2d(x * 1.2 - 40.0, z * 1.2 + 12.0)) * smoothstep(30.0, 50.0, -z + absf(x) * 0.4)
			var verge := 1.0 - smoothstep(1.2, 3.2, _road_dist(Vector2(x, z)))
			st.set_color(Color(farm, wood, verge))
			st.set_uv(Vector2(0.19 + clampf(y, -1.5, 24.0) * 0.0062 if y > -0.6 else 0.02, 0))
			st.add_vertex(Vector3(x, y, z))
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			st.add_index(a); st.add_index(a + 1); st.add_index(a + nx)
			st.add_index(a + 1); st.add_index(a + nx + 1); st.add_index(a + nx)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/land.gdshader")
	mat.set_shader_parameter("snow_line", 0.42 if spec.get("season", "") == "Inverno" else 0.7)
	mat.set_shader_parameter("climate", Vector2(0.55, 0.6))   # the land of home: temperate and green
	mat.set_shader_parameter("season_dry", 1.0 if spec.get("season", "") == "Autunno" else 0.0)
	mi.material_override = mat
	world.add_child(mi)

func _river(world: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	var prev := Vector3.ZERO
	var n := 110
	var rows: Array = []
	for k in n + 1:
		var x := -110.0 + 220.0 * k / n
		var c := Vector3(x, -0.55, river_z(x))
		if k > 0:
			along += c.distance_to(prev)
		prev = c
		var slope := (river_z(x + 0.5) - river_z(x - 0.5))
		var side := Vector3(-slope, 0, 1.0).normalized() * 4.6
		rows.append([c - side, c + side, along])
	for k in n:
		var a: Array = rows[k]
		var b: Array = rows[k + 1]
		for v in [[a[0], a[2], 0.0], [b[0], b[2], 0.0], [a[1], a[2], 1.0], [b[0], b[2], 0.0], [b[1], b[2], 1.0], [a[1], a[2], 1.0]]:
			st.set_uv(Vector2(v[1] * 6.0, v[2]))
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/water.gdshader")
	mat.set_shader_parameter("river", 1.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)

## the stone bridge where the road meets the water: three arches under a humped deck
func _bridge(world: Node3D) -> void:
	var cx := 4.6
	var cz := river_z(cx)
	var st := Arch.begin()
	var col := Arch.C_STONE
	var half := 8.0
	var wide := 2.5
	var deck := func(u: float) -> float: return 0.55 + 0.75 * (1.0 - u * u)
	var n := 32
	for k in n:
		var u0 := -1.0 + 2.0 * k / n
		var u1 := -1.0 + 2.0 * (k + 1) / n
		var um := (u0 + u1) * 0.5
		var z := cz + um * half
		var top: float = deck.call(um)
		var len := half * 2.0 / n + 0.03
		# the vault under this slice: springing from the water between the piers
		var t := fposmod((um * 0.5 + 0.5) * 3.0, 1.0)
		var arch := sqrt(maxf(0.0, 1.0 - pow(t * 2.0 - 1.0, 2.0))) if absf(um) < 0.92 else 0.0
		var under := -1.2 + arch * (top + 0.75)
		var th := maxf(0.25, top - under)
		Arch.block(st, Vector3(cx, top - th, z), Vector3(wide, th, len), Basis.IDENTITY, col.darkened(0.03 if k % 2 == 0 else 0.0), Arch.STONE, Arch.COBBLE, Color(0.64, 0.58, 0.48))
		for sx in [-1.0, 1.0]:
			Arch.block(st, Vector3(cx + sx * (wide * 0.5 - 0.1), top, z), Vector3(0.24, 0.5, len), Basis.IDENTITY, col.darkened(0.06), Arch.STONE, Arch.STONE)
	var mi := MeshInstance3D.new()
	mi.mesh = Arch.commit(st, Arch.material())
	world.add_child(mi)

func _roadway(world: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	for k in _road.size():
		var p: Vector2 = _road[k]
		var d: Vector2 = (_road[mini(k + 1, _road.size() - 1)] - _road[maxi(k - 1, 0)]).normalized()
		var side := d.orthogonal() * 0.85
		var l := p + side
		var r := p - side
		rows.append([Vector3(l.x, height(l.x, l.y) + 0.09, l.y), Vector3(r.x, height(r.x, r.y) + 0.09, r.y)])
	var cz := river_z(4.6)
	for k in rows.size() - 1:
		# the bridge carries the road over the water
		if absf(_road[k].y - cz) < 7.2:
			continue
		var a: Array = rows[k]
		var b: Array = rows[k + 1]
		var shade := Color(0.66, 0.54, 0.36).darkened(0.06 * (k % 3))
		for v in [a[0], b[0], a[1], b[0], b[1], a[1]]:
			st.set_color(shade)
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MeshKit.material(false, 0.0, 0.0, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)

# ---------------------------------------------------------------- the place on its hill

func _place(world: Node3D, kind: String) -> void:
	var seed: int = spec.get("seed", 7)
	var banner: Color = spec.get("banner", Color(0.7, 0.14, 0.12))
	# the builders put a gate on a fixed side: turn the whole place so that it looks at the road
	var turn := deg_to_rad(-62.0) if kind == "town" else (deg_to_rad(-28.0) if kind == "castle" else 0.0)
	var centre := Vector2(0.0, -4.0)
	var basis := Basis(Vector3.UP, turn)
	var ground := func(x: float, z: float) -> float:
		var w := basis * Vector3(x, 0, z)
		return height(w.x + centre.x, w.z + centre.y)
	var arr: Array
	var scale := 1.0
	match kind:
		"castle":
			arr = Places.castle(seed, banner, ground, 0)
			scale = 1.15
		"village": arr = Places.village(seed, ground, 0)
		"abbey": arr = Places.abbey(seed, ground, 0)
		"inn": arr = Places.inn(seed, ground, 0)
		"ruin": arr = Places.ruin(seed, ground, false, 0)
		"lair": arr = Places.ruin(seed, ground, true, 0)
		"work":
			arr = Places.work(spec.get("work", ""), seed, ground, 0)
			scale = 1.2
		_:
			arr = Places.town(seed, banner, spec.get("capital", false), 1.45, ground, 0)
	var mi := MeshInstance3D.new()
	mi.mesh = Places.mesh(arr)
	mi.material_override = Arch.material()
	mi.position = Vector3(centre.x, 0, centre.y)
	mi.basis = basis.scaled(Vector3(scale, scale, scale))
	if scale != 1.0:
		mi.position.y = -_high * (scale - 1.0)
	world.add_child(mi)
	if kind == "town":
		# the old tower that everyone sees from the road
		var st := Arch.begin()
		var at := Vector2(-3.5, -9.0)
		Arch.square_tower(st, Vector3(at.x, height(at.x, at.y) - 0.4, at.y), 2.4, 8.6, Arch.C_STONE.lerp(Color(0.8, 0.66, 0.5), 0.3))
		Arch.flag(st, Vector3(at.x, height(at.x, at.y) + 8.8, at.y), 1.0, banner)
		var tw := MeshInstance3D.new()
		tw.mesh = Arch.commit(st, Arch.material())
		world.add_child(tw)
	_smoke(world, centre)
	# farms in the country around
	var st2 := Arch.begin()
	for k in 7:
		var spot: Vector2 = [Vector2(-30, 3), Vector2(31, -4), Vector2(-42, -22), Vector2(24, -30), Vector2(-24, 38), Vector2(36, 36), Vector2(46, 12)][k]
		if _road_dist(spot) < 5.0 or absf(spot.y - river_z(spot.x)) < 8.0:
			continue
		var y := height(spot.x, spot.y) - 0.15
		if k % 3 == 1:
			Arch.barn(st2, Vector3(spot.x, y, spot.y), _rng.randf() * TAU)
		else:
			Arch.farmhouse(st2, Vector3(spot.x, y, spot.y), _rng.randf_range(-0.6, 0.6), _rng)
	var fm := MeshInstance3D.new()
	fm.mesh = Arch.commit(st2, Arch.material())
	world.add_child(fm)

func _smoke(world: Node3D, centre: Vector2) -> void:
	var puff := SphereMesh.new()
	puff.radius = 0.35
	puff.height = 0.7
	puff.radial_segments = 8
	puff.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.86, 0.83, 0.8, 0.34)
	puff.material = mat
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.5))
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	for k in 3:
		var a := _rng.randf() * TAU
		var p := centre + Vector2(cos(a), sin(a)) * _rng.randf_range(2.5, _plot * 0.6)
		var fx := CPUParticles3D.new()
		fx.mesh = puff
		fx.amount = 14
		fx.lifetime = 5.5
		fx.preprocess = 5.5
		fx.direction = Vector3(0.4, 1, 0)
		fx.spread = 10.0
		fx.gravity = Vector3(0.18, 0.05, 0.05)
		fx.initial_velocity_min = 0.5
		fx.initial_velocity_max = 0.8
		fx.scale_amount_curve = grow
		fx.color_ramp = fade
		fx.position = Vector3(p.x, height(p.x, p.y) + 3.2, p.y)
		world.add_child(fx)

# ---------------------------------------------------------------- trees, vines, fields

func _free(p: Vector2, gap := 1.0) -> bool:
	if absf(p.y - river_z(p.x)) < 5.6 * gap or _road_dist(p) < 1.9 * gap:
		return false
	if Vector2(p.x, p.y + 4.0).length() < _plot + 1.5:
		return false
	if spec.get("camp", false) and p.distance_to(Vector2(-6.0, 11.0)) < 7.5:
		return false
	return true

## between the eye and the place only low things may grow
func _tall_ok(p: Vector2) -> bool:
	return not (p.y > 8.0 and absf(p.x + 2.0) < 12.0 + (p.y - 8.0) * 0.45)

func _at(p: Vector2, sink := 0.1) -> Vector3:
	return Vector3(p.x, height(p.x, p.y) - sink, p.y)

func _green(world: Node3D, _kind: String) -> void:
	var mat := Flora.material()
	var season: String = spec.get("season", "")
	if season == "Autunno":
		mat.set_shader_parameter("dryness", 0.8)
	elif season == "Inverno":
		mat.set_shader_parameter("snow", 0.7)
	# cypresses keep the road company
	var cyp: Array = []
	for k in range(3, _road.size() - 1, 3):
		var p: Vector2 = _road[k]
		var d: Vector2 = (_road[k + 1] - _road[k - 1]).normalized().orthogonal()
		for s in [-1.0, 1.0]:
			var q: Vector2 = p + d * s * 2.3
			if absf(q.y - river_z(q.x)) > 7.0 and _rng.randf() < 0.72 and (q.y < 36.0 or absf(q.x) > 24.0) and Vector2(q.x, q.y + 4.0).length() > _plot + 1.0 and not (spec.get("camp", false) and q.distance_to(Vector2(-6.0, 11.0)) < 7.5):
				cyp.append(_at(q))
	# and stand in little companies on the slopes
	for g in 10:
		var c := Vector2(_rng.randf_range(-45, 45), _rng.randf_range(-40, 45))
		for k in _rng.randi_range(2, 5):
			var q := c + Vector2(_rng.randf_range(-2.5, 2.5), _rng.randf_range(-2.5, 2.5))
			if _free(q) and _tall_ok(q):
				cyp.append(_at(q))
	Flora.scatter(world, Flora.cypress(3), cyp, _rng, 0.75, 1.15, mat, true)
	var banks: Array = []
	var reed: Array = []
	for k in 90:
		var x := _rng.randf_range(-70, 70)
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var q := Vector2(x, river_z(x) + side * _rng.randf_range(5.4, 7.6))
		if _road_dist(q) > 3.0 and _tall_ok(q) and not (side < 0.0 and spec.get("camp", false) and absf(x + 6.0) < 8.0):
			banks.append(_at(q))
		var r := Vector2(x + 1.0, river_z(x + 1.0) + side * _rng.randf_range(3.9, 4.5))
		if absf(r.x - 4.6) > 3.0:
			reed.append(_at(r, 0.0))
	Flora.scatter(world, Flora.poplar(7), banks.slice(0, 30), _rng, 0.6, 1.0, mat, true)
	Flora.scatter(world, Flora.willow(12), banks.slice(30, 52), _rng, 0.55, 0.8, mat, true)
	Flora.scatter(world, Flora.bush(8), banks.slice(52), _rng, 0.7, 1.2, mat)
	Flora.scatter(world, Flora.reeds(16), reed, _rng, 0.6, 1.0, mat)
	# vineyards on the sunny slopes: straight rows
	var rows := MultiMesh.new()
	rows.transform_format = MultiMesh.TRANSFORM_3D
	rows.use_custom_data = true
	rows.use_colors = true
	rows.mesh = Flora.vine_row()
	var xf: Array = []
	for plot in [[Vector2(-20, 8), 0.5], [Vector2(20, 7), -0.35], [Vector2(22, 36), 0.15], [Vector2(-34, 34), -0.2], [Vector2(-27, -10), 0.9]]:
		var o: Vector2 = plot[0]
		var a: float = plot[1]
		var u := Vector2(cos(a), sin(a))
		var v := Vector2(-u.y, u.x)
		for i in 7:
			for j in 9:
				var q: Vector2 = o + u * (i - 3.0) * 1.35 + v * (j - 4.0) * 1.0
				if _free(q):
					xf.append(Transform3D(Basis(Vector3.UP, atan2(v.x, v.y)).scaled(Vector3(0.9, 0.85, 1.0)), _at(q, 0.05)))
	rows.instance_count = xf.size()
	for k in xf.size():
		rows.set_instance_transform(k, xf[k])
		rows.set_instance_color(k, Color.WHITE)
		rows.set_instance_custom_data(k, Color(_rng.randf() * 0.4, _rng.randf(), _rng.randf(), 1.0))
	var vm := MultiMeshInstance3D.new()
	vm.multimesh = rows
	vm.material_override = mat
	world.add_child(vm)
	# olive groves, orchards, wheat
	var olives: Array = []
	for i in 6:
		for j in 6:
			var q := Vector2(26.0 + i * 3.2 + _rng.randf_range(-0.4, 0.4), -24.0 + j * 3.2 + _rng.randf_range(-0.4, 0.4))
			if _free(q):
				olives.append(_at(q))
	Flora.scatter(world, Flora.olive(5), olives, _rng, 0.55, 0.8, mat, true)
	var wheat: Array = []
	for k in 520:
		var q := Vector2(_rng.randf_range(-24, -10), _rng.randf_range(29, 40)) if k < 260 else Vector2(_rng.randf_range(15, 30), _rng.randf_range(11, 18))
		if _free(q, 0.9):
			wheat.append(_at(q, 0.1))
	Flora.scatter(world, Flora.wheat(15), wheat, _rng, 0.55, 0.8, mat)
	# woods: oaks and chestnuts close by, firs and rounder masses far off
	var oaks: Array = []
	var firs: Array = []
	var pines: Array = []
	var bushes: Array = []
	var flowers: Array = []
	var stones: Array = []
	for k in 2600:
		var q := Vector2(_rng.randf_range(-100, 100), _rng.randf_range(-110, 55))
		if not _free(q):
			continue
		if not _tall_ok(q):
			continue
		var wood := _noise.get_noise_2d(q.x * 1.2 - 40.0, q.y * 1.2 + 12.0)
		var back := -q.y + absf(q.x) * 0.4
		if wood > 0.1 and back > 30.0:
			(firs if height(q.x, q.y) > 7.0 else oaks).append(_at(q, 0.3))
		elif k % 23 == 0:
			oaks.append(_at(q, 0.2))
		elif k % 37 == 0:
			pines.append(_at(q, 0.2))
		elif k % 11 == 0:
			bushes.append(_at(q, 0.1))
	for k in 260:
		var q := Vector2(_rng.randf_range(-30, 30), _rng.randf_range(4, 46))
		if _free(q, 0.8):
			if k % 7 == 0:
				stones.append(_at(q, 0.2))
			else:
				flowers.append(_at(q, 0.05))
	Flora.scatter(world, Flora.oak(1, 1), oaks, _rng, 0.55, 0.95, mat, true)
	Flora.scatter(world, Flora.fir(2, 1), firs, _rng, 0.6, 1.0, mat)
	Flora.scatter(world, Flora.stone_pine(4), pines, _rng, 0.6, 0.85, mat, true)
	Flora.scatter(world, Flora.bush(8), bushes, _rng, 0.5, 1.1, mat)
	Flora.scatter(world, Flora.wildflowers("poppy"), flowers.slice(0, flowers.size() / 2), _rng, 0.6, 1.1, mat)
	Flora.scatter(world, Flora.wildflowers("daisy"), flowers.slice(flowers.size() / 2), _rng, 0.6, 1.1, mat)
	Flora.scatter(world, Flora.stone(10), stones, _rng, 0.3, 0.9, mat, true)

# ---------------------------------------------------------------- the company, camped by the road

func _camp(world: Node3D) -> void:
	var look: Dictionary = spec.get("look", {})
	var col: Color = Aspetto.colour(look) if not look.is_empty() else spec.get("camp_col", Color(0.16, 0.3, 0.72))
	var o := Vector2(-6.0, 11.0)
	var st := Arch.begin()
	var canvas := Color(0.9, 0.84, 0.68)
	for t in [[Vector2(-4.4, -1.8), 0.9, canvas], [Vector2(0.2, -3.4), 0.1, col.lerp(canvas, 0.15)], [Vector2(4.2, -1.4), -0.8, canvas]]:
		var p: Vector2 = o + t[0]
		var tent := Arch.begin()
		Arch.tent(tent, Vector3.ZERO, t[1], t[2])
		var ti := MeshInstance3D.new()
		ti.mesh = Arch.commit(tent, Arch.material())
		ti.position = _at(p, 0.08)
		ti.scale = Vector3(1.35, 1.4, 1.35)
		world.add_child(ti)
	Arch.campfire(st, _at(o + Vector2(0.2, 0.9), 0.0))
	Arch.stall(st, _at(o + Vector2(-4.2, 2.0), 0.0), 1.2, col)
	if look.is_empty():
		Arch.flag(st, _at(o + Vector2(3.4, 2.6), 0.0) + Vector3(0, 2.4, 0), 1.1, col)
		Arch.block(st, _at(o + Vector2(3.4, 2.6), 0.0), Vector3(0.12, 2.5, 0.12), Basis.IDENTITY, Arch.C_WOOD, Arch.WOOD, Arch.PLAIN)
	var mi := MeshInstance3D.new()
	mi.mesh = Arch.commit(st, Arch.material())
	world.add_child(mi)
	var mat := MeshKit.material(true, 0.025)
	var men := [["captain", Vector2(1.6, 2.7), 2.6], ["sword", Vector2(-1.2, 1.8), -1.1], ["spear", Vector2(1.7, 0.6), 1.6], ["archer", Vector2(-0.4, -0.5), 0.2],
		["xbow", Vector2(-2.8, 0.5), -2.2], ["militia", Vector2(4.6, 1.2), 2.9], ["halberd", Vector2(-1.8, 3.6), 3.0], ["cav", Vector2(5.4, 3.4), 2.2]]
	if not look.is_empty():
		var banner := MeshInstance3D.new()
		banner.mesh = HeroFigure.flag(look)
		banner.material_override = mat
		banner.position = _at(o + Vector2(3.4, 2.6), 0.0)
		banner.scale = Vector3.ONE * 0.6
		world.add_child(banner)
	for m in men:
		var s := MeshInstance3D.new()
		s.mesh = MeshKit.tint(Figures.soldier(m[0], true), col)
		if m[0] == "captain" and not look.is_empty():
			s.mesh = HeroFigure.rider(look)
		s.material_override = mat
		var p: Vector2 = o + m[1]
		s.position = _at(p, 0.0)
		s.rotation.y = m[2]
		s.scale = Vector3(0.92, 0.92, 0.92)
		world.add_child(s)
	var fire := OmniLight3D.new()
	fire.light_color = Color(1.0, 0.62, 0.26)
	fire.omni_range = 6.0
	fire.position = _at(o + Vector2(0.2, 0.9), 0.0) + Vector3(0, 1.0, 0)
	world.add_child(fire)
	_fires.append(fire)
