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

## the town wall across the field, with towers and a gate that falls
func _walls() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := Color(0.78, 0.74, 0.66)
	var x := -40.0
	while x < sim.W + 40.0:
		var x1 := minf(x + 8.0, sim.W + 40.0)
		var mid := (x + x1) * 0.5
		if not (mid > sim.gate0 - 3.0 and mid < sim.gate1 + 3.0):
			var h := sim.terrain.height(clampf(mid, 0, sim.W), sim.wall_y)
			MeshKit.box(st, Vector3(mid, h + 2.2, sim.wall_y), Vector3(x1 - x, 4.4, 2.2), stone)
			for q in 3:
				MeshKit.box(st, Vector3(x + 1.3 + q * 2.7, h + 4.8, sim.wall_y + 0.8), Vector3(1.2, 0.8, 0.5), stone.darkened(0.05))
			if int(x) % 40 == 0:
				MeshKit.box(st, Vector3(mid, h + 3.5, sim.wall_y), Vector3(4.0, 7.0, 4.0), stone.darkened(0.08))
				MeshKit.gable(st, Vector3(mid, h + 7.0, sim.wall_y), 4.0, 4.0, 2.2, Color(0.62, 0.3, 0.2))
		x = x1
	for gx in [sim.gate0 - 2.0, sim.gate1 + 2.0]:
		var h2 := sim.terrain.height(gx, sim.wall_y)
		MeshKit.box(st, Vector3(gx, h2 + 4.0, sim.wall_y), Vector3(4.5, 8.0, 4.5), stone.darkened(0.1))
		MeshKit.gable(st, Vector3(gx, h2 + 8.0, sim.wall_y), 4.5, 4.5, 2.4, Color(0.62, 0.3, 0.2))
	var w := MeshInstance3D.new()
	w.mesh = st.commit()
	w.material_override = MeshKit.material(true, 0.08)
	add_child(w)
	var g := SurfaceTool.new()
	g.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gh := sim.terrain.height(sim.W * 0.5, sim.wall_y)
	MeshKit.box(g, Vector3(sim.W * 0.5, gh + 2.5, sim.wall_y), Vector3(sim.gate1 - sim.gate0, 5.0, 0.8), MeshKit.WOOD)
	MeshKit.box(g, Vector3(sim.W * 0.5, gh + 2.5, sim.wall_y + 0.45), Vector3(sim.gate1 - sim.gate0 - 1.0, 0.3, 0.1), MeshKit.DARK)
	gate_node = MeshInstance3D.new()
	gate_node.mesh = g.commit()
	gate_node.material_override = MeshKit.material(true, 0.06)
	add_child(gate_node)

func _tinted_flag(side: int) -> ArrayMesh:
	var col: Color = soldier_mat.get_shader_parameter("team1") if side == 1 else soldier_mat.get_shader_parameter("team0")
	var src := MeshKit.flag()
	var arr := src.surface_get_arrays(0)
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	for k in cols.size():
		var c := cols[k]
		if c.r > 0.9 and c.g < 0.1 and c.b > 0.9:
			cols[k] = col
	arr[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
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
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)   # faceted, like the campaign map
	var N := BattleTerrain.N
	var margin := 60.0
	# a wider skirt around the field so the horizon is not empty
	var ext := N + 8
	var cols := PackedColorArray()
	var verts := PackedVector3Array()
	for j in ext:
		for i in ext:
			var x := (i - 4) * t.w / (N - 1)
			var y := (j - 4) * t.h / (N - 1)
			var hv := t.height(clampf(x, 0, t.w), clampf(y, 0, t.h))
			var out := x < 0 or y < 0 or x > t.w or y > t.h
			if out:
				hv += 2.0 + absf(sin(x * 0.07) * cos(y * 0.05)) * 6.0
			verts.append(Vector3(x, hv, y))
			var gc: Array = Look.grass(t.biome)
			var g: Color = gc[0].lerp(gc[1], clampf(hv / 9.0 + 0.4, 0, 1))
			if not out and t.is_forest(x, y):
				g = gc[0].darkened(0.18)
			if hv > 6.0:
				g = g.lerp(Color(0.62, 0.6, 0.48), 0.35)
			cols.append(g)
	for j in ext - 1:
		for i in ext - 1:
			var a := j * ext + i
			var quad := [a, a + 1, a + ext + 1, a, a + ext + 1, a + ext]
			for q in quad:
				st.set_color(cols[q])
				st.add_vertex(verts[q])
	st.generate_normals()
	ground = MeshInstance3D.new()
	ground.mesh = st.commit()
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = load("res://shaders/ground.gdshader")
	ground.material_override = ground_mat
	add_child(ground)
	var z := sim.deploy_zone(0)
	ground_mat.set_shader_parameter("zone", Vector4(z.position.x, z.position.y, z.end.x, z.end.y))
	ground_mat.set_shader_parameter("zone_on", 1.0)
	# woods and rocks
	var rng := RandomNumberGenerator.new()
	rng.seed = t.seed + 99
	var trees: Array = []
	var tk := Settings.trees()
	for j in N:
		for i in N:
			if t.forest[j * N + i] == 1:
				for k in 2:
					if rng.randf() > tk:
						continue
					var x := i * t.w / (N - 1) + rng.randf_range(-2.0, 2.0)
					var y := j * t.h / (N - 1) + rng.randf_range(-2.0, 2.0)
					trees.append(Vector3(x, t.height(x, y), y))
	for k in 70:
		var x := rng.randf_range(-margin, t.w + margin)
		var y := rng.randf_range(-margin, t.h + margin)
		if x < -4 or y < -4 or x > t.w + 4 or y > t.h + 4:
			trees.append(Vector3(x, t.height(clampf(x, 0, t.w), clampf(y, 0, t.h)) + 2.0, y))
	var pines: Array = []
	var oaks: Array = []
	for k in trees.size():
		(pines if k % 3 == 0 else oaks).append(trees[k])
	_scatter(MeshKit.tree(false, t.seed), oaks, rng, 0.8, 1.3)
	_scatter(MeshKit.pine(), pines, rng, 0.9, 1.4)
	var bushes: Array = []
	var rocks: Array = []
	for k in 50:
		var x := rng.randf_range(5, t.w - 5)
		var y := rng.randf_range(5, t.h - 5)
		bushes.append(Vector3(x, t.height(x, y), y))
	for k in 24:
		var x := rng.randf_range(5, t.w - 5)
		var y := rng.randf_range(5, t.h - 5)
		rocks.append(Vector3(x, t.height(x, y), y))
	_scatter(MeshKit.bush(t.seed), bushes, rng, 0.7, 1.5)
	_scatter(MeshKit.rock(), rocks, rng, 0.6, 1.6)

func _scatter(mesh: Mesh, pts: Array, rng: RandomNumberGenerator, s0: float, s1: float) -> void:
	if pts.is_empty():
		return
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = mesh
	m.instance_count = pts.size()
	for k in pts.size():
		var s := rng.randf_range(s0, s1)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s))
		m.set_instance_transform(k, Transform3D(b, pts[k]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = m
	mi.material_override = MeshKit.material(true, 0.08)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Settings.shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## Copy positions before a sim step, for smooth interpolation between ticks.
func snapshot() -> void:
	px = sim.sx.duplicate()
	py = sim.sy.duplicate()

func world(x: float, y: float) -> Vector3:
	return Vector3(x, sim.terrain.height(x, y), y)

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
		var h := t.height(x, y)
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
