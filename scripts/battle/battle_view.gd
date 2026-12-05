class_name BattleView
extends Node3D
## Draws a BattleSim: terrain, woods, every soldier (MultiMesh, animated on the GPU), banners, arrows,
## order previews. It never changes the sim.

const MESHES := ["militia", "sword", "spear", "pike", "halberd", "archer", "xbow", "cav", "knight", "captain"]
const S := 1.25   # soldiers a bit larger than life so platoons read at a distance

var sim: BattleSim
var mm := {}                 # mesh kind -> MultiMeshInstance3D
var slot_of := PackedInt32Array()   # soldier -> slot in its multimesh
var kind_of := PackedStringArray()  # soldier -> mesh kind
var bufs := {}               # mesh kind -> PackedFloat32Array (20 floats each: transform, colour, custom)
var counts := {}
var px := PackedFloat32Array()      # previous tick positions (interpolation)
var py := PackedFloat32Array()
var phase := PackedFloat32Array()
var banners: Array = []      # per regiment Node3D
var rings: Array = []
var arrows: MultiMeshInstance3D
var ghost: MeshInstance3D
var ground: MeshInstance3D
var ground_mat: ShaderMaterial
var soldier_mat: ShaderMaterial
var selected := {}           # reg id -> true
var sun: DirectionalLight3D
var dust: MultiMeshInstance3D
var puffs: Array = []      # [position, age]
var gate_node: MeshInstance3D

func build(p_sim: BattleSim) -> void:
	sim = p_sim
	_environment()
	Settings.crumb("vista: ambiente")
	_terrain()
	Settings.crumb("vista: terreno")
	soldier_mat = ShaderMaterial.new()
	soldier_mat.shader = load("res://shaders/soldier.gdshader")
	soldier_mat.set_shader_parameter("team0", DB.faction_color(sim.factions[0]))
	var c1 := DB.faction_color(sim.factions[1])
	if c1.is_equal_approx(DB.faction_color(sim.factions[0])):
		c1 = Color(0.7, 0.18, 0.16)
	soldier_mat.set_shader_parameter("team1", c1)
	if Settings.outline:
		var ink := ShaderMaterial.new()
		ink.shader = load("res://shaders/soldier_ink.gdshader")
		ink.set_shader_parameter("width", 0.045)
		soldier_mat.next_pass = ink
	slot_of.resize(sim.n)
	kind_of.resize(sim.n)
	phase.resize(sim.n)
	for k in MESHES:
		counts[k] = 0
	for i in sim.n:
		var r: Regiment = sim.regs[sim.sreg[i]]
		var k: String = r.u["mesh"]
		kind_of[i] = k
		slot_of[i] = counts[k]
		counts[k] += 1
		phase[i] = fmod(i * 0.6180339, 1.0)
	Figures.lo = Settings.quality == 0
	for k in MESHES:
		if counts[k] == 0:
			continue
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_custom_data = true
		m.use_colors = true   # white: some renderers multiply COLOR by the instance colour
		m.mesh = MeshKit.soldier(k)
		m.instance_count = counts[k]
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = m
		mi.material_override = soldier_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Settings.shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 400.0
		add_child(mi)
		mm[k] = mi
		var b := PackedFloat32Array()
		b.resize(counts[k] * 20)
		for q in counts[k]:
			for z in 4:
				b[q * 20 + 12 + z] = 1.0
		bufs[k] = b
	Figures.lo = false
	# banners and selection rings
	var flags := [_tinted_flag(0), _tinted_flag(1)]
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 2.6
	ring_mesh.outer_radius = 3.0
	ring_mesh.rings = 16
	ring_mesh.ring_segments = 4
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(0.95, 0.8, 0.35)
	for r in sim.regs:
		var b := MeshInstance3D.new()
		b.mesh = flags[r.side]
		b.scale = Vector3.ONE * 1.3
		b.visible = not r.captain
		add_child(b)
		banners.append(b)
		var ring := MeshInstance3D.new()
		ring.mesh = ring_mesh
		ring.material_override = ring_mat
		ring.visible = false
		add_child(ring)
		rings.append(ring)
	# arrows
	var am := MultiMesh.new()
	am.transform_format = MultiMesh.TRANSFORM_3D
	am.mesh = MeshKit.arrow()
	am.instance_count = 900
	_park(am, 0, am.instance_count)
	arrows = MultiMeshInstance3D.new()
	arrows.multimesh = am
	arrows.extra_cull_margin = 400.0
	var amat := StandardMaterial3D.new()
	amat.vertex_color_use_as_albedo = true
	arrows.material_override = amat
	add_child(arrows)
	if sim.siege:
		_walls()
	# dust puffs: a small pool drawn with one MultiMesh (no GPU particles: steadier on phones)
	var dm := MultiMesh.new()
	dm.transform_format = MultiMesh.TRANSFORM_3D
	var dq := SphereMesh.new()
	dq.radius = 0.5
	dq.height = 0.9
	dq.radial_segments = 6
	dq.rings = 3
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.78, 0.7, 0.55, 0.45) if sim.terrain.biome != "snow" else Color(0.95, 0.95, 1.0, 0.5)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dq.material = dmat
	dm.mesh = dq
	dm.instance_count = 160
	_park(dm, 0, dm.instance_count)
	dust = MultiMeshInstance3D.new()
	dust.multimesh = dm
	dust.extra_cull_margin = 400.0
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)
	# order preview
	ghost = MeshInstance3D.new()
	ghost.mesh = ArrayMesh.new()
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.vertex_color_use_as_albedo = true
	gm.no_depth_test = true
	ghost.material_override = gm
	add_child(ghost)
	snapshot()

## the town wall across the field: a walkway at the height the sim uses (4.4), swallowtail merlons,
## square towers every forty metres, a gatehouse with two towers, and a gate of planks that falls
func _walls() -> void:
	var st := Arch.begin()
	var stone := Arch.C_STONE
	var rng := RandomNumberGenerator.new()
	rng.seed = sim.terrain.seed + 3
	var x := -60.0
	while x < sim.W + 60.0:
		var x1 := minf(x + 8.0, sim.W + 60.0)
		var mid := (x + x1) * 0.5
		if not (mid > sim.gate0 - 4.0 and mid < sim.gate1 + 4.0):
			var a := Vector3(x, _ground_y(x, sim.wall_y), sim.wall_y)
			var b := Vector3(x1, _ground_y(x1, sim.wall_y), sim.wall_y)
			Arch.wall(st, a, b, 4.4, 2.4, stone.darkened(rng.randf_range(0.0, 0.05)))
			if int(round(x)) % 40 == 0:
				Arch.square_tower(st, Vector3(mid, _ground_y(mid, sim.wall_y) - 0.6, sim.wall_y - 0.4), 4.4, 8.2, stone.darkened(0.06),
					Arch.C_ROOF if int(round(x)) % 80 == 0 else Color(-1, 0, 0))
		x = x1
	# the gatehouse: two tall towers and a bridge of stone over the gate with an arch
	for gx in [sim.gate0 - 2.4, sim.gate1 + 2.4]:
		Arch.square_tower(st, Vector3(gx, _ground_y(gx, sim.wall_y) - 0.6, sim.wall_y - 0.3), 4.8, 9.4, stone.darkened(0.1))
	var gm := (sim.gate0 + sim.gate1) * 0.5
	var gy := _ground_y(gm, sim.wall_y)
	Arch.block(st, Vector3(gm, gy + 5.2, sim.wall_y - 0.3), Vector3(sim.gate1 - sim.gate0 + 0.4, 3.4, 2.8), Basis.IDENTITY, stone.darkened(0.04), Arch.STONE, Arch.STONE)
	Arch.merlons(st, Vector3(sim.gate0, gy + 8.6, sim.wall_y + 1.1), Vector3(sim.gate1, gy + 8.6, sim.wall_y + 1.1), 0.3, stone, true, 0.6)
	Arch.flag(st, Vector3(sim.gate0 - 2.4, _ground_y(sim.gate0, sim.wall_y) + 10.6, sim.wall_y - 0.3), 1.6, soldier_mat.get_shader_parameter("team1"))
	var w := MeshInstance3D.new()
	w.mesh = st.commit()
	w.material_override = Arch.material()
	add_child(w)
	var g := Arch.begin()
	var gw := sim.gate1 - sim.gate0
	Arch.block(g, Vector3(gm, gy - 0.2, sim.wall_y + 0.2), Vector3(gw, 5.4, 0.6), Basis.IDENTITY, Arch.C_WOOD, Arch.WOOD, Arch.WOOD)
	for k in 3:
		Arch.block(g, Vector3(gm, gy + 0.8 + k * 1.6, sim.wall_y + 0.53), Vector3(gw - 0.3, 0.18, 0.06), Basis.IDENTITY, Color(0.2, 0.2, 0.22), Arch.PLAIN, Arch.PLAIN)
	gate_node = MeshInstance3D.new()
	gate_node.mesh = g.commit()
	gate_node.material_override = w.material_override
	add_child(gate_node)
	_town_inside()

## the town behind the walls: rows of houses along streets, the cathedral and the town hall beyond
## the open square where the defenders form up
func _town_inside() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sim.terrain.seed + 5
	var st := Arch.begin()
	var gx := (sim.gate0 + sim.gate1) * 0.5
	var y := sim.wall_y - 7.0
	var row := 0
	while y > -75.0:
		var x := -40.0
		while x < sim.W + 40.0:
			var square := x > 4.0 and x < sim.W - 4.0 and y > sim.wall_y - 50.0
			var w := rng.randf_range(4.0, 6.0)
			if not square and absf(x - gx) > 7.0 and fmod(absf(x + 400.0), 30.0) > 5.0:
				Arch.house(st, Vector3(x, _ground_y(x, y) - 0.2, y), PI if row % 2 == 0 else 0.0, w - 0.3, rng.randf_range(3.2, 4.2), rng.randi_range(2, 3), rng)
			x += w
		y -= 6.0 if row % 2 == 0 else 9.0
		row += 1
	Arch.church(st, Vector3(gx + 26.0, _ground_y(gx + 26.0, sim.wall_y - 64.0) - 0.2, sim.wall_y - 64.0), PI, 2.2, true)
	Arch.palazzo(st, Vector3(gx - 24.0, _ground_y(gx - 24.0, sim.wall_y - 60.0) - 0.2, sim.wall_y - 60.0), 0.0, 2.0, soldier_mat.get_shader_parameter("team1"))
	Arch.well(st, Vector3(gx + 12.0, _ground_y(gx + 12.0, sim.wall_y - 30.0), sim.wall_y - 30.0), 1.6)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Arch.material()
	add_child(mi)
	ground_mat.set_shader_parameter("town_z", sim.wall_y + 1.5)

## farmhouses, barns and haystacks on the hills around the field (never on the field itself)
func _countryside() -> void:
	if sim.siege or sim.arena:
		return
	var t := sim.terrain
	var rng := RandomNumberGenerator.new()
	rng.seed = t.seed + 11
	var st := Arch.begin()
	for k in 4:
		var left := k % 2 == 0
		var x := -rng.randf_range(22.0, 40.0) if left else t.w + rng.randf_range(22.0, 40.0)
		var y := rng.randf_range(30.0, t.h - 30.0)
		var c := Vector3(x, _ground_y(x, y) - 0.2, y)
		var rot := rng.randf() * TAU
		Arch.farmhouse(st, c, rot, rng)
		Arch.barn(st, c + Basis(Vector3.UP, rot) * Vector3(4.5, 0, 2.5), rot + 0.3)
		for q in 3:
			var hp := c + Basis(Vector3.UP, rot) * Vector3(-3.0 - q * 1.6, 0, 4.0)
			Arch.cylinder(st, hp, 0.6, 0.7, 8, Color(0.82, 0.7, 0.38), Arch.STRAW)
			Arch.cone(st, hp + Vector3(0, 0.7, 0), 0.65, 0.9, 8, Color(0.84, 0.72, 0.4), Arch.STRAW)
		Arch.fence(st, c + Basis(Vector3.UP, rot) * Vector3(-4, 0, -3), c + Basis(Vector3.UP, rot) * Vector3(4, 0, -4))
	if rng.randf() < 0.7:
		# a watchtower on the far hill
		var x2 := t.w * rng.randf_range(0.2, 0.8)
		var y2 := -rng.randf_range(25.0, 40.0)
		Arch.square_tower(st, Vector3(x2, _ground_y(x2, y2) - 0.5, y2), 3.6, 9.0, Arch.C_STONE.darkened(0.05))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Arch.material()
	add_child(mi)

func _tinted_flag(side: int) -> ArrayMesh:
	var col: Color = soldier_mat.get_shader_parameter("team1") if side == 1 else soldier_mat.get_shader_parameter("team0")
	var m := MeshKit.tint(MeshKit.flag(), col)
	m.surface_set_material(0, MeshKit.material(true, 0.05))
	return m

func _environment() -> void:
	add_child(Look.environment(sim.weather))
	sun = Look.sun(160.0, sim.weather)
	add_child(sun)
	if sim.weather == "Pioggia" or sim.weather == "Neve":
		var pr := Look.precipitation(sim.weather, 130.0)
		pr.position = Vector3(sim.W * 0.5, 60, sim.H * 0.5)
		if Settings.quality == 0:
			pr.amount = 160
		add_child(pr)

func _terrain() -> void:
	var t := sim.terrain
	var N := BattleTerrain.N
	# the field drawn at twice the grid density with smooth normals, plus a skirt of hills around it
	var SUB := 2
	var cells_n := (N - 1) * SUB
	var step := t.w / cells_n
	var skirt := 14
	var ext := cells_n + 1 + skirt * 2
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(ext * ext)
	cols.resize(ext * ext)
	for j in ext:
		for i in ext:
			var x := (i - skirt) * step
			var y := (j - skirt) * (t.h / cells_n)
			var out := x < 0.0 or y < 0.0 or x > t.w or y > t.h
			var hv := t.height_view(clampf(x, 0, t.w), clampf(y, 0, t.h))
			if out:
				var d := maxf(maxf(-x, x - t.w), maxf(-y, y - t.h))
				hv += smoothstep(0.0, 40.0, d) * (4.0 + absf(sin(x * 0.045) * cos(y * 0.037)) * 9.0)
			verts[j * ext + i] = Vector3(x, hv, y)
			cols[j * ext + i] = Color(_wood_at(x, y), clampf(hv / 12.0 + 0.5, 0.0, 1.0), 1.0 if out else 0.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in verts.size():
		st.set_color(cols[k])
		st.add_vertex(verts[k])
	for j in ext - 1:
		for i in ext - 1:
			var a := j * ext + i
			for q in [a, a + 1, a + ext + 1, a, a + ext + 1, a + ext]:
				st.add_index(q)
	st.generate_normals()
	ground = MeshInstance3D.new()
	ground.mesh = st.commit()
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = load("res://shaders/ground.gdshader")
	var gc: Array = Look.grass(t.biome)
	ground_mat.set_shader_parameter("grass_a", gc[0])
	ground_mat.set_shader_parameter("grass_b", gc[1])
	ground_mat.set_shader_parameter("dryness", 0.8 if t.biome == "autumn" else 0.25)
	ground_mat.set_shader_parameter("snow", 1.0 if t.biome == "snow" else 0.0)
	ground_mat.set_shader_parameter("detail", 0.0 if Settings.quality == 0 else 1.0)
	ground.material_override = ground_mat
	add_child(ground)
	var z := sim.deploy_zone(0)
	ground_mat.set_shader_parameter("zone", Vector4(z.position.x, z.position.y, z.end.x, z.end.y))
	ground_mat.set_shader_parameter("zone_on", 1.0)
	_vegetation()

## how wooded a point is (0..1), smoothed between the grid points
func _wood_at(x: float, y: float) -> float:
	var t := sim.terrain
	var N := BattleTerrain.N
	var fx := clampf(x / t.w * (N - 1), 0.0, N - 1.001)
	var fy := clampf(y / t.h * (N - 1), 0.0, N - 1.001)
	var i := int(fx)
	var j := int(fy)
	var a := float(t.forest[j * N + i]); var b := float(t.forest[j * N + i + 1])
	var c := float(t.forest[(j + 1) * N + i]); var d := float(t.forest[(j + 1) * N + i + 1])
	return lerpf(lerpf(a, b, fx - i), lerpf(c, d, fx - i), fy - j)

## inside the walls (sieges): no woods there, the town is drawn instead
func _in_town(p: Vector3) -> bool:
	return sim.siege and p.z < sim.wall_y + 4.0

func _keep_out(list: Array) -> Array:
	return list.filter(func(p): return not _in_town(p))

## woods, lone trees, a tree line on the horizon, bushes, stones, logs and grass
func _vegetation() -> void:
	var t := sim.terrain
	var N := BattleTerrain.N
	var rng := RandomNumberGenerator.new()
	rng.seed = t.seed + 99
	var tk := Settings.trees()
	var lod := 1 if Settings.quality == 0 else 0
	var snow := t.biome == "snow"
	var mat := Flora.material()
	mat.set_shader_parameter("dryness", 0.65 if t.biome == "autumn" else 0.05)
	var sh := Settings.shadows
	var oaks: Array = []
	var chestnuts: Array = []
	var firs: Array = []
	var birches: Array = []
	var bushes: Array = []
	for j in N:
		for i in N:
			if t.forest[j * N + i] != 1:
				continue
			var edge := false
			for o in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				var ii: int = clampi(i + o[0], 0, N - 1)
				var jj: int = clampi(j + o[1], 0, N - 1)
				if t.forest[jj * N + ii] == 0:
					edge = true
			for k in 3:
				if rng.randf() > tk * 0.85:
					continue
				var x := i * t.w / (N - 1) + rng.randf_range(-2.0, 2.0)
				var y := j * t.h / (N - 1) + rng.randf_range(-2.0, 2.0)
				var p := Vector3(x, t.height_view(x, y) - 0.1, y)
				var r := rng.randf()
				if snow or r < 0.3:
					firs.append(p)
				elif r < 0.4:
					birches.append(p)
				elif r < 0.62:
					chestnuts.append(p)
				else:
					oaks.append(p)
			if edge and rng.randf() < 0.7 * tk:
				var x2 := i * t.w / (N - 1) + rng.randf_range(-2.5, 2.5)
				var y2 := j * t.h / (N - 1) + rng.randf_range(-2.5, 2.5)
				bushes.append(Vector3(x2, t.height_view(x2, y2), y2))
	# lone trees and rows of cypresses in the open: the Italian countryside
	var cypresses: Array = []
	var pines: Array = []
	var olives: Array = []
	var deploy := [sim.deploy_zone(0), sim.deploy_zone(1)]
	for k in int(18 * tk):
		var x := rng.randf_range(8, t.w - 8)
		var y := rng.randf_range(8, t.h - 8)
		if t.is_forest(x, y) or (deploy[0] as Rect2).has_point(Vector2(x, y)) or (deploy[1] as Rect2).has_point(Vector2(x, y)):
			continue
		var p := Vector3(x, t.height_view(x, y) - 0.1, y)
		var r := rng.randf()
		if snow:
			firs.append(p)
		elif r < 0.35:
			# a short row of cypresses along a lane
			var dir := Vector2.from_angle(rng.randf() * TAU)
			for q in rng.randi_range(3, 6):
				var qx := x + dir.x * q * 4.5
				var qy := y + dir.y * q * 4.5
				if qx > 2 and qy > 2 and qx < t.w - 2 and qy < t.h - 2:
					cypresses.append(Vector3(qx, t.height_view(qx, qy) - 0.1, qy))
		elif r < 0.6:
			pines.append(p)
		elif r < 0.85:
			olives.append(p)
		else:
			oaks.append(p)
	# a tree line all around, beyond the field, so the horizon is never bare
	var far: Array = []
	var far_firs: Array = []
	var count := int(160 * maxf(tk, 0.5))
	for k in count:
		var side := k % 4
		var u := rng.randf()
		var d := rng.randf_range(10.0, 60.0)
		var x := 0.0
		var y := 0.0
		match side:
			0: x = u * t.w; y = -d
			1: x = u * t.w; y = t.h + d
			2: x = -d; y = u * t.h
			_: x = t.w + d; y = u * t.h
		var p := Vector3(x, _ground_y(x, y) - 0.2, y)
		(far_firs if (snow or rng.randf() < 0.35) else far).append(p)
	for lst in [oaks, chestnuts, firs, birches, cypresses, pines, olives, bushes]:
		var kept := _keep_out(lst)
		lst.clear()
		lst.append_array(kept)
	# crowns touch, they do not grow into each other (radii of the models, at their mean size)
	Flora.space_out([[cypresses, 1.0], [pines, 3.7], [oaks, 2.8], [chestnuts, 3.1], [olives, 2.3], [firs, 2.2], [birches, 1.4], [bushes, 1.3]])
	Flora.scatter(self, Flora.oak(t.seed, lod), oaks, rng, 0.85, 1.35, mat, sh)
	Flora.scatter(self, Flora.chestnut(t.seed + 9, lod), chestnuts, rng, 0.8, 1.2, mat, sh)
	Flora.scatter(self, Flora.fir(t.seed + 1, lod), firs, rng, 0.85, 1.3, mat, sh)
	Flora.scatter(self, Flora.birch(t.seed + 2, lod), birches, rng, 0.85, 1.2, mat, sh)
	Flora.scatter(self, Flora.cypress(t.seed + 3, lod), cypresses, rng, 0.85, 1.15, mat, sh)
	Flora.scatter(self, Flora.stone_pine(t.seed + 4, lod), pines, rng, 0.85, 1.2, mat, sh)
	Flora.scatter(self, Flora.olive(t.seed + 5, lod), olives, rng, 0.9, 1.25, mat, sh)
	Flora.scatter(self, Flora.oak(t.seed + 7, 2), far, rng, 1.0, 1.6, mat)
	Flora.scatter(self, Flora.fir(t.seed + 8, 2), far_firs, rng, 1.0, 1.5, mat)
	Flora.scatter(self, Flora.bush(t.seed, lod), bushes, rng, 0.8, 1.6, mat)
	# stones, small clusters, and a few fallen logs
	var stones: Array = []
	for k in 14:
		var x := rng.randf_range(5, t.w - 5)
		var y := rng.randf_range(5, t.h - 5)
		for q in rng.randi_range(1, 4):
			var sx := x + rng.randf_range(-2.5, 2.5)
			var sy := y + rng.randf_range(-2.5, 2.5)
			stones.append(Vector3(sx, t.height_view(sx, sy), sy))
	Flora.scatter(self, Flora.stone(t.seed, not snow), _keep_out(stones), rng, 0.35, 1.3, mat)
	var logs: Array = []
	for k in 6:
		var x := rng.randf_range(5, t.w - 5)
		var y := rng.randf_range(5, t.h - 5)
		logs.append(Vector3(x, t.height_view(x, y), y))
	Flora.scatter(self, Flora.log_mesh(), _keep_out(logs), rng, 0.8, 1.2, mat)
	# grass tufts and flowers (none on the lightest quality, none under snow)
	var tufts: int = 0 if snow else [1500, 5000, 12000][Settings.quality]
	var grass: Array = []
	var flowers: Array = []
	for k in tufts:
		var x := rng.randf_range(0, t.w)
		var y := rng.randf_range(0, t.h)
		var p := Vector3(x, t.height_view(x, y) - 0.05, y)
		(flowers if rng.randf() < 0.12 else grass).append(p)
	var gmat := Flora.material()
	gmat.set_shader_parameter("dryness", 0.75 if t.biome == "autumn" else 0.15)
	gmat.set_shader_parameter("wind", 2.0)
	_countryside()
	_fields(gmat, mat, rng)
	grass = grass.filter(func(p): return _field_at(p.x, p.z) < 0)
	flowers = flowers.filter(func(p): return _field_at(p.x, p.z) < 0)
	Flora.scatter(self, Flora.tuft(t.seed), _keep_out(grass), rng, 0.8, 1.5, gmat)
	Flora.scatter(self, Flora.tuft(t.seed + 1, true), _keep_out(flowers), rng, 0.8, 1.3, gmat)
	# wild plants at the woods' edges and among the grass: ferns, thistles, poppies
	var wild := {"fern": [], "thistle": [], "poppy": []}
	for k in int(260 * tk):
		var x := rng.randf_range(0, t.w)
		var y := rng.randf_range(0, t.h)
		if _field_at(x, y) >= 0:
			continue
		var wd := _wood_at(x, y)
		var kind := "fern" if wd > 0.3 else ("poppy" if rng.randf() < 0.55 else "thistle")
		if snow and kind != "fern":
			continue
		wild[kind].append(Vector3(x, t.height_view(x, y) - 0.03, y))
	for k in wild:
		Flora.scatter(self, Flora.wildflowers(k, t.seed + k.length()), _keep_out(wild[k]), rng, 0.8, 1.4, gmat)

## cultivated plots on the field: [centre x, centre z, half width, half depth, angle, kind]
## kinds: 0 wheat, 1 vineyard, 2 orchard, 3 ploughed, 4 young green
var plots: Array = []

func _field_at(x: float, z: float) -> int:
	for k in plots.size():
		var f: Array = plots[k]
		var d := Vector2(x - f[0], z - f[1]).rotated(-f[4])
		if absf(d.x) < f[2] and absf(d.y) < f[3]:
			return k
	return -1

func _fields(gmat: Material, mat: Material, rng: RandomNumberGenerator) -> void:
	var t := sim.terrain
	if sim.siege or sim.arena:
		return
	var tries := 0
	while plots.size() < 3 and tries < 40:
		tries += 1
		var hw := rng.randf_range(16.0, 30.0)
		var hd := rng.randf_range(11.0, 20.0)
		var cx := rng.randf_range(hw + 6.0, t.w - hw - 6.0)
		var cz := rng.randf_range(hd + 6.0, t.h - hd - 6.0)
		var ang := rng.randf_range(-0.5, 0.5)
		var ok := true
		for q in 9:
			var d := Vector2((q % 3 - 1) * hw, (q / 3 - 1) * hd).rotated(ang)
			if t.is_forest(cx + d.x, cz + d.y):
				ok = false
		for f in plots:
			if Vector2(cx, cz).distance_to(Vector2(f[0], f[1])) < hw + f[2] + 8.0:
				ok = false
		# never on the ground where the armies form up
		var r := Rect2(cx - hw - 4.0, cz - hd - 4.0, hw * 2.0 + 8.0, hd * 2.0 + 8.0)
		if r.intersects(sim.deploy_zone(0)) or r.intersects(sim.deploy_zone(1)):
			ok = false
		if not ok:
			continue
		var kind := rng.randi() % 5
		if t.biome == "snow":
			kind = 3
		elif t.biome == "autumn" and kind == 0:
			kind = 3 if rng.randf() < 0.5 else 0
		plots.append([cx, cz, hw, hd, ang, kind])
	# the ground shader draws the plots; here the crops standing on them
	var rects := PackedVector4Array()
	var info := PackedVector4Array()
	for k in 4:
		if k < plots.size():
			var f: Array = plots[k]
			rects.append(Vector4(f[0], f[1], f[2], f[3]))
			info.append(Vector4(f[4], f[5], 1.0, 0.0))
		else:
			rects.append(Vector4.ZERO)
			info.append(Vector4.ZERO)
	ground_mat.set_shader_parameter("plot_rect", rects)
	ground_mat.set_shader_parameter("plot_info", info)
	var wheat: Array = []
	var trees: Array = []
	var rows: Array = []
	var hedge: Array = []
	var stepw: float = [2.0, 1.4, 1.1][Settings.quality]
	for f in plots:
		var basis := Basis(Vector3.UP, -float(f[4]))
		match int(f[5]):
			0:
				var x := -float(f[2]) + 0.6
				while x < float(f[2]) - 0.6:
					var z := -float(f[3]) + 0.6
					while z < float(f[3]) - 0.6:
						var d := Vector2(x + rng.randf_range(-0.3, 0.3), z + rng.randf_range(-0.3, 0.3)).rotated(f[4])
						wheat.append(Vector3(f[0] + d.x, t.height_view(f[0] + d.x, f[1] + d.y) - 0.05, f[1] + d.y))
						z += stepw
					x += stepw
			1:
				var x2 := -float(f[2]) + 1.2
				while x2 < float(f[2]):
					var z2 := -float(f[3]) + 1.0
					while z2 < float(f[3]) - 1.0:
						var d2 := Vector2(x2, z2 + 1.0).rotated(f[4])
						rows.append([Vector3(f[0] + d2.x, t.height_view(f[0] + d2.x, f[1] + d2.y), f[1] + d2.y), float(f[4])])
						z2 += 2.0
					x2 += 2.4
			2:
				var x3 := -float(f[2]) + 3.0
				while x3 < float(f[2]) - 2.0:
					var z3 := -float(f[3]) + 3.0
					while z3 < float(f[3]) - 2.0:
						var d3 := Vector2(x3, z3).rotated(f[4])
						trees.append(Vector3(f[0] + d3.x, t.height_view(f[0] + d3.x, f[1] + d3.y) - 0.1, f[1] + d3.y))
						z3 += 6.5
					x3 += 6.5
		# a hedge of bushes along one long side
		if rng.randf() < 0.6:
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			var x4 := -float(f[2])
			while x4 < float(f[2]):
				var d4 := Vector2(x4, side * (float(f[3]) + 1.2)).rotated(f[4])
				hedge.append(Vector3(f[0] + d4.x, t.height_view(f[0] + d4.x, f[1] + d4.y), f[1] + d4.y))
				x4 += 2.2
	Flora.scatter(self, Flora.wheat(t.seed), wheat, rng, 0.85, 1.15, gmat)
	Flora.scatter(self, Flora.bush(t.seed + 3, 1), hedge, rng, 0.8, 1.3, mat)
	var olive := rng.randf() < 0.5
	Flora.scatter(self, Flora.olive(t.seed + 6, 0) if olive else Flora.fruit_tree(t.seed + 6, 0), trees, rng, 0.8, 1.05, mat, Settings.shadows)
	if not rows.is_empty():
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_custom_data = true
		m.use_colors = true
		m.mesh = Flora.vine_row(t.seed)
		m.instance_count = rows.size()
		for k in rows.size():
			var r: Array = rows[k]
			m.set_instance_transform(k, Transform3D(Basis(Vector3.UP, -float(r[1])).scaled(Vector3(1.0, 1.25, 2.0)), r[0]))
			m.set_instance_custom_data(k, Color(rng.randf() * (0.8 if t.biome == "autumn" else 0.2), rng.randf(), rng.randf(), 1))
			m.set_instance_color(k, Color.WHITE)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = m
		mi.material_override = mat
		add_child(mi)

## ground height also beyond the edge of the field (the skirt of hills)
func _ground_y(x: float, y: float) -> float:
	var t := sim.terrain
	var hv := t.height_view(clampf(x, 0, t.w), clampf(y, 0, t.h))
	var d := maxf(maxf(-x, x - t.w), maxf(-y, y - t.h))
	if d > 0.0:
		hv += smoothstep(0.0, 40.0, d) * (4.0 + absf(sin(x * 0.045) * cos(y * 0.037)) * 9.0)
	return hv

func snapshot() -> void:
	px = sim.sx.duplicate()
	py = sim.sy.duplicate()

func world(x: float, y: float) -> Vector3:
	return Vector3(x, sim.terrain.height_view(x, y), y)

func update(alpha: float) -> void:
	ground_mat.set_shader_parameter("zone_on", 1.0 if sim.phase == "deploy" else 0.0)
	if gate_node:
		gate_node.visible = sim.gate_hp > 0.0
	var t := sim.terrain
	for i in sim.n:
		var k := kind_of[i]
		var b: PackedFloat32Array = bufs[k]
		var o := slot_of[i] * 20
		var st := sim.sst[i]
		if st == 2:
			# fled: hide under the ground
			b[o + 3] = 0.0; b[o + 7] = -50.0; b[o + 11] = 0.0
			b[o] = 0.0; b[o + 5] = 0.0; b[o + 10] = 0.0
			continue
		var x := lerpf(px[i], sim.sx[i], alpha)
		var y := lerpf(py[i], sim.sy[i], alpha)
		var h := t.height_view(x, y)
		if sim.siege:
			if y < sim.wall_y and y > sim.wall_y - 2.6 and not (x > sim.gate0 and x < sim.gate1):
				h += 4.4   # on the wall walk
			elif sim.sclimb[i] > 0:
				h += 4.4 * float(sim.sclimb[i]) / BattleSim.CLIMB
		var fx := sim.sfx[i]
		var fy := sim.sfy[i]
		var fl := sqrt(fx * fx + fy * fy)
		if fl < 0.001:
			fx = 0.0; fy = -1.0
		else:
			fx /= fl; fy /= fl
		# basis: z = -forward, x = right
		var zx := -fx
		var zz := -fy
		var xx := zz
		var xz := -zx
		var r: Regiment = sim.regs[sim.sreg[i]]
		var team := float(r.side) + (2.0 if selected.has(r.id) else 0.0)
		if st == 1:
			# fallen: lying on the back (rotate 90 degrees about x)
			b[o] = xx * S; b[o + 1] = zx * S; b[o + 2] = 0.0; b[o + 3] = x
			b[o + 4] = 0.0; b[o + 5] = 0.0; b[o + 6] = -S; b[o + 7] = h + 0.12
			b[o + 8] = xz * S; b[o + 9] = zz * S; b[o + 10] = 0.0; b[o + 11] = y
			b[o + 16] = phase[i]; b[o + 17] = 0.0; b[o + 18] = 0.0; b[o + 19] = team
			continue
		b[o] = xx * S; b[o + 1] = 0.0; b[o + 2] = zx * S; b[o + 3] = x
		b[o + 4] = 0.0; b[o + 5] = S; b[o + 6] = 0.0; b[o + 7] = h
		b[o + 8] = xz * S; b[o + 9] = 0.0; b[o + 10] = zz * S; b[o + 11] = y
		var blow := 0.0
		var since := sim.tick - sim.satk[i]
		if since >= 0 and since < 6:
			blow = 1.0 - absf(since - 2.0) / 4.0
		var mv := 1.0 if sim.smov[i] == 1 else 0.0
		if r.run and mv > 0.0:
			mv = 1.6
		b[o + 16] = phase[i]; b[o + 17] = mv; b[o + 18] = blow; b[o + 19] = team
	for k in bufs:
		mm[k].multimesh.buffer = bufs[k]
	# banners above each platoon
	for r in sim.regs:
		var bn: MeshInstance3D = banners[r.id]
		var ring: MeshInstance3D = rings[r.id]
		if r.alive <= 0 or r.mstate == Regiment.M.GONE:
			bn.visible = false
			ring.visible = false
			continue
		var c := centroid(r)
		var p := world(c.x, c.y)
		bn.visible = not r.captain
		bn.position = p + Vector3(0, 0.5, 0)
		bn.rotation.y = atan2(-r.face.x, -r.face.y)
		var routing := r.mstate == Regiment.M.ROUTING
		bn.rotation.z = 0.5 if routing else 0.0
		ring.visible = selected.has(r.id)
		if ring.visible:
			ring.position = p + Vector3(0, 0.3, 0)
	_update_arrows()
	_puffs()

## kick up dust where the fighting is thick and where horses run
func _puffs() -> void:
	if not Settings.dust():
		return
	var dt := get_process_delta_time()
	if sim.phase == "battle" and puffs.size() < 150:
		var k := (sim.tick * 7) % maxi(1, sim.n)
		for q in 12:
			var i := (k + q * 13) % sim.n
			if sim.sst[i] != 0:
				continue
			var r: Regiment = sim.regs[sim.sreg[i]]
			if sim.tick - sim.satk[i] < 3 or (r.kind() == "cav" and sim.smov[i] == 1 and r.run):
				puffs.append([world(sim.sx[i], sim.sy[i]) + Vector3(randf_range(-0.5, 0.5), 0.3, randf_range(-0.5, 0.5)), 0.0])
	var m := dust.multimesh
	var keep: Array = []
	var n := 0
	for pf in puffs:
		pf[1] += dt
		if pf[1] > 1.2 or n >= m.instance_count:
			continue
		var sc: float = 0.5 + float(pf[1]) * 1.4
		m.set_instance_transform(n, Transform3D(Basis().scaled(Vector3(sc, sc * 0.7, sc)), (pf[0] as Vector3) + Vector3(0, float(pf[1]) * 0.8, 0)))
		n += 1
		keep.append(pf)
	puffs = keep
	_park(m, n, dust_used)
	dust_used = n

var arrows_used := 0
var dust_used := 0
var PARKED := Transform3D(Basis().scaled(Vector3(0.001, 0.001, 0.001)), Vector3(0, -500, 0))

## unused pool slots are hidden far below the ground instead of changing the visible count every
## frame (some mobile GL drivers dislike a multimesh whose drawn count keeps changing, or is zero)
func _park(m: MultiMesh, from: int, to: int) -> void:
	for i in range(from, mini(to, m.instance_count)):
		m.set_instance_transform(i, PARKED)

func centroid(r: Regiment) -> Vector2:
	var c := Vector2.ZERO
	var k := 0
	for i in r.members:
		if sim.sst[i] == 0:
			c += Vector2(sim.sx[i], sim.sy[i])
			k += 1
	return c / k if k > 0 else r.pos

func _update_arrows() -> void:
	var m := arrows.multimesh
	var k := 0
	var now := float(sim.tick)
	for s in sim.shots:
		if not s[9] or k >= m.instance_count:
			continue
		var t0 := float(s[8])
		var t1 := float(s[0])
		var u := clampf((now - t0) / maxf(1.0, t1 - t0), 0.0, 1.0)
		var a := world(s[4], s[5]) + Vector3(0, 1.6, 0)
		var b := world(s[6], s[7])
		var d := a.distance_to(b)
		var arc := d * 0.22
		var p := a.lerp(b, u) + Vector3(0, sin(u * PI) * arc, 0)
		var p2 := a.lerp(b, minf(1.0, u + 0.05)) + Vector3(0, sin(minf(1.0, u + 0.05) * PI) * arc, 0)
		var dir := p2 - p
		if dir.length() < 0.001:
			dir = b - a
		var tr := Transform3D(Basis.looking_at(dir.normalized(), Vector3.UP), p)
		m.set_instance_transform(k, tr)
		k += 1
	_park(m, k, arrows_used)
	arrows_used = k

## Order preview: little squares where the soldiers will stand, and an arrow for the facing.
var ghost_key := ""

## built as a plain ArrayMesh, and only when the preview changes (steadier on phones than an immediate mesh)
func draw_ghost(slots: Array, arrows_list: Array) -> void:
	var key := str(slots.size()) + "|" + str(arrows_list.size())
	if not slots.is_empty():
		key += str(slots[0]) + str(slots[-1])
	if not arrows_list.is_empty():
		key += str(arrows_list[0][0]) + str(arrows_list[0][1])
	if key == ghost_key:
		return
	ghost_key = key
	var am: ArrayMesh = ghost.mesh
	am.clear_surfaces()
	if slots.is_empty() and arrows_list.is_empty():
		return
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var c := Color(0.98, 0.84, 0.4)
	for s in slots:
		var p := world(s.x, s.y) + Vector3(0, 0.25, 0)
		var h := 0.28
		for q in [Vector3(-h, 0, -h), Vector3(h, 0, -h), Vector3(h, 0, h), Vector3(-h, 0, -h), Vector3(h, 0, h), Vector3(-h, 0, h)]:
			verts.append(p + q)
			cols.append(c)
	for a in arrows_list:
		var p0: Vector2 = a[0]
		var f: Vector2 = a[1]
		var tip := p0 + f * 6.0
		var rt := Vector2(-f.y, f.x)
		var pts := [p0 + rt * 0.6, tip - f * 1.5 + rt * 0.6, tip - f * 1.5 + rt * 1.6, tip, tip - f * 1.5 - rt * 1.6, tip - f * 1.5 - rt * 0.6, p0 - rt * 0.6]
		var w3: Array = []
		for q in pts:
			w3.append(world(q.x, q.y) + Vector3(0, 0.35, 0))
		var tris := [[0, 1, 5], [0, 5, 6], [2, 3, 4]]
		for tri in tris:
			for v in tri:
				verts.append(w3[v])
				cols.append(c)
	if verts.size() < 3:
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
