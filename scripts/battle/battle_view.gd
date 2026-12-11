class_name BattleView
extends Node3D
## Draws a BattleSim: terrain, meadows, woods, far hills and crags, every soldier (MultiMesh, animated on the GPU), banners, arrows,
## order previews. It never changes the sim.

const MESHES := ["recruit", "militia", "sword", "rotella", "spear", "pike", "halberd", "mace", "marine", "zweihander", "archer", "javelin", "xbow", "longbow", "handgun", "pavise", "cav", "mxbow", "stradiot", "knight", "gendarme", "captain", "hero", "silverguard", "brokenlance", "arsenal", "thorns", "aurato", "ironpike", "brenta", "forester", "reefman", "bandit", "brigand", "bor_levy", "bor_axes", "bor_hunters", "bor_shields", "bor_skiers", "bor_hearth", "bor_riders", "jarlguard", "bearskins", "greywolves", "ste_herder", "ste_fieldarch", "ste_lightlance", "ste_horsearch", "ste_steppebow", "ste_cataphract", "ste_falcons", "hordeguard", "khaneagles", "mon_levy", "mon_pikes", "mon_xbow", "mon_close", "mon_axes", "mon_heavyxbow", "mon_riders", "ironsquare", "des_levy", "des_dunes", "des_slings", "des_sabres", "des_camels", "des_fire", "des_veiled", "sapphirelances", "sultanbows", "sav_levy", "sav_jav", "sav_runners", "sav_shields", "sav_archers", "sav_lions", "sav_elephants", "livingtowers", "hidewall", "for_levy", "for_blow", "for_bamboo", "for_ambush", "for_vault", "for_panther", "for_buffalo", "templeguard", "poisonmasters", "iso_levy", "iso_marines", "iso_harpoon", "iso_boarders", "iso_bowmen", "iso_corsairs", "iso_guns", "admiralguard", "pearldivers", "hoplites"]
const S := 1.25   # soldiers a bit larger than life so platoons read at a distance
const MOUNTED := ["cav", "mxbow", "stradiot", "knight", "gendarme", "captain", "hero", "brenta", "bor_riders", "ste_lightlance", "ste_horsearch", "ste_cataphract", "ste_falcons", "hordeguard", "khaneagles", "mon_riders", "des_camels", "des_veiled", "sapphirelances", "sultanbows", "sav_elephants", "livingtowers", "for_buffalo"]
const LOD_NEAR := 20.0    # metres from the eye: the full model within, the middle one beyond
const LOD_MID := 55.0     # and the light one beyond this
const SHADOWS_OWN := GeometryInstance3D.SHADOW_CASTING_SETTING_ON

var sim: BattleSim
# one MultiMesh per platoon: it is skipped when out of sight and wears the model its distance asks
var groups: Array = []       # {"kind", "count", "lod", "mi", "shade"}
var group_of := PackedInt32Array()  # soldier -> its group
var slot_of := PackedInt32Array()   # soldier -> slot in its group
var gbuf: Array = []         # group -> PackedFloat32Array (20 floats each: transform, colour, custom)
var eye := Vector3(0, 40, 0)        # where the camera is (set by the screen)
var _models := {}            # "kind/lod" -> ArrayMesh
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
var works: SiegeView        # sieges only
var rocks: MultiMeshInstance3D
var fx: MultiMeshInstance3D
var motes_list: Array = []  # [pos, vel, age, life, size0, size1, colour, gravity]
var fx_seen := 0
var shake := 0.0            # the screen adds it to the camera: walls falling, stones landing
var hour := -1.0           # time of day of the light (set before build; else drawn from the seed)
var hero_look := {}        # the captain of side 0 as the player made him (set before build)
var meadow: Meadow
var motes: CPUParticles3D  # pollen by day, fireflies by night
var birds: Array = []
var world_env: WorldEnvironment
var _mark := 0

func build(p_sim: BattleSim) -> void:
	sim = p_sim
	if hour < 0.0:
		hour = [8.4, 10.5, 13.5, 16.8, 18.3][absi(sim.terrain.seed) % 5]
	_environment()
	Settings.crumb("vista: ambiente")
	_terrain()
	Settings.crumb("vista: terreno")
	soldier_mat = ShaderMaterial.new()
	soldier_mat.shader = load("res://shaders/soldier.gdshader")
	var c0 := DB.faction_color(sim.factions[0])
	soldier_mat.set_shader_parameter("team0", c0)
	if not hero_look.is_empty():
		soldier_mat.set_shader_parameter("accent0", Aspetto.accent(hero_look))
	soldier_mat.set_shader_parameter("team1", _apart(DB.faction_color(sim.factions[1]), c0))
	if Settings.outline:
		var ink := ShaderMaterial.new()
		ink.shader = load("res://shaders/soldier_ink.gdshader")
		ink.set_shader_parameter("width", 0.045)
		soldier_mat.next_pass = ink
	slot_of.resize(sim.n)
	group_of.resize(sim.n)
	phase.resize(sim.n)
	var found := {}
	for i in sim.n:
		var r: Regiment = sim.regs[sim.sreg[i]]
		var k: String = r.u["mesh"]
		if r.captain and r.side == 0 and not hero_look.is_empty():
			k = "hero"
		var key := "%d/%s" % [r.id, k]
		if not found.has(key):
			found[key] = groups.size()
			groups.append({"kind": k, "count": 0, "lod": 2, "mi": null, "shade": null})
		var g: int = found[key]
		group_of[i] = g
		slot_of[i] = groups[g]["count"]
		groups[g]["count"] += 1
		phase[i] = fmod(i * 0.6180339, 1.0)
	for g: Dictionary in groups:
		for lod in 3:
			_model(g["kind"], lod)
		g["mi"] = _platoon(g, SHADOWS_OWN)
		# close platoons throw their shadow with the light model: same shape on the ground, a
		# fraction of the triangles
		if Settings.shadows:
			g["shade"] = _platoon(g, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
			(g["shade"] as MultiMeshInstance3D).visible = false
		var b := PackedFloat32Array()
		b.resize(int(g["count"]) * 20)
		for q in int(g["count"]):
			for z in 4:
				b[q * 20 + 12 + z] = 1.0
		gbuf.append(b)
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
	_atmosphere()
	var amat := StandardMaterial3D.new()
	amat.vertex_color_use_as_albedo = true
	arrows.material_override = amat
	add_child(arrows)
	if sim.siege:
		_walls()
	_pools()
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

func _model(kind: String, lod: int) -> ArrayMesh:
	var key := "%s/%d" % [kind, lod]
	if not _models.has(key):
		Figures.lo = Settings.quality == 0
		Figures.level = lod
		_models[key] = HeroFigure.rider(hero_look, false) if kind == "hero" else MeshKit.soldier(kind)
		Figures.level = 0
		Figures.lo = false
	return _models[key]

func _platoon(g: Dictionary, casts: GeometryInstance3D.ShadowCastingSetting) -> MultiMeshInstance3D:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.use_colors = true   # white: some renderers multiply COLOR by the instance colour
	m.mesh = _model(g["kind"], 2)
	m.instance_count = g["count"]
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = m
	mi.material_override = soldier_mat
	mi.cast_shadow = casts
	mi.custom_aabb = AABB(Vector3(-40, -10, -40), Vector3(sim.W + 80, 60, sim.H + 80))
	add_child(mi)
	return mi

## what a siege adds: the walls, the gate, ladders and machines (SiegeView) and the town behind
func _walls() -> void:
	works = SiegeView.new()
	add_child(works)
	works.build(self, soldier_mat.get_shader_parameter("team1" if sim.def_side == 1 else "team0"),
		soldier_mat.get_shader_parameter("team0" if sim.def_side == 1 else "team1"))
	_town_inside()

## the town behind the walls: rows of houses along streets, the cathedral and the town hall beyond
## the open square where the defenders form up
func _town_inside() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sim.terrain.seed + 5
	var st := Arch.begin()
	var gx := (sim.gate0 + sim.gate1) * 0.5
	var o := sim.out
	var face := 0.0 if o > 0.0 else PI
	var banner: Color = soldier_mat.get_shader_parameter("team1" if sim.def_side == 1 else "team0")
	var d := 7.0
	var row := 0
	while d < 175.0:
		var y := sim.wall_y - o * d
		var x := -40.0
		while x < sim.W + 40.0:
			var square := x > 4.0 and x < sim.W - 4.0 and d < 50.0
			var w := rng.randf_range(4.0, 6.0)
			if not square and absf(x - gx) > 7.0 and fmod(absf(x + 400.0), 30.0) > 5.0:
				Arch.house(st, Vector3(x, _ground_y(x, y) - 0.2, y), PI if row % 2 == 0 else 0.0, w - 0.3, rng.randf_range(3.2, 4.2), rng.randi_range(2, 3), rng)
			x += w
		d += 6.0 if row % 2 == 0 else 9.0
		row += 1
	var cz := sim.wall_y - o * 64.0
	Arch.church(st, Vector3(gx + 26.0, _ground_y(gx + 26.0, cz) - 0.2, cz), PI + face, 2.2, true)
	var pz := sim.wall_y - o * 60.0
	Arch.palazzo(st, Vector3(gx - 24.0, _ground_y(gx - 24.0, pz) - 0.2, pz), face, 2.0, banner)
	var kz := sim.wall_y - o * 52.0
	Arch.well(st, Vector3(gx + 12.0, _ground_y(gx + 12.0, kz), kz), 1.6)
	# the square: whoever holds this banner holds the town
	Arch.cylinder(st, Vector3(sim.keep.x, _ground_y(sim.keep.x, sim.keep.y) - 0.1, sim.keep.y), 3.2, 0.55, 10, Arch.C_STONE, Arch.STONE)
	Arch.flag(st, Vector3(sim.keep.x, _ground_y(sim.keep.x, sim.keep.y) + 0.45, sim.keep.y), 3.0, banner)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Arch.material()
	add_child(mi)
	ground_mat.set_shader_parameter("town_z", sim.wall_y + o * 1.5)
	ground_mat.set_shader_parameter("town_dir", o)

## farmhouses, barns and haystacks on the hills around the field (never on the field itself)
func _countryside() -> void:
	if sim.siege:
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

## dust, smoke, splinters, flying stones: small pools drawn with one MultiMesh each (no GPU
## particles: steadier on phones)
func _pools() -> void:
	var dm := MultiMesh.new()
	dm.transform_format = MultiMesh.TRANSFORM_3D
	dm.use_colors = true
	var dq := SphereMesh.new()
	dq.radius = 0.5
	dq.height = 0.9
	dq.radial_segments = 6
	dq.rings = 3
	var dmat := StandardMaterial3D.new()
	dmat.vertex_color_use_as_albedo = true
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dq.material = dmat
	dm.mesh = dq
	dm.instance_count = 420
	_park(dm, 0, dm.instance_count)
	fx = MultiMeshInstance3D.new()
	fx.multimesh = dm
	fx.extra_cull_margin = 400.0
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fx)
	var rm := MultiMesh.new()
	rm.transform_format = MultiMesh.TRANSFORM_3D
	var rq := SphereMesh.new()
	rq.radius = 0.5
	rq.height = 1.0
	rq.radial_segments = 6
	rq.rings = 3
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.46, 0.42, 0.36)
	rmat.roughness = 1.0
	rq.material = rmat
	rm.mesh = rq
	rm.instance_count = 90
	_park(rm, 0, rm.instance_count)
	rocks = MultiMeshInstance3D.new()
	rocks.multimesh = rm
	rocks.extra_cull_margin = 400.0
	add_child(rocks)

func _mote(pos: Vector3, vel: Vector3, life: float, size0: float, size1: float, col: Color, gravity := 0.0) -> void:
	if motes_list.size() < fx.multimesh.instance_count:
		motes_list.append([pos, vel, 0.0, life, size0, size1, col, gravity])

func _rand_v(r: float, up0: float, up1: float) -> Vector3:
	return Vector3(randf_range(-r, r), randf_range(up0, up1), randf_range(-r, r))

## a small show at a point (the view only: nothing here changes the battle)
func burst(kind: String, at: Vector3) -> void:
	var earth := Color(0.78, 0.68, 0.5, 0.55) if sim.terrain.biome != "snow" else Color(0.95, 0.96, 1.0, 0.6)
	var stone := Color(0.62, 0.57, 0.48, 1.0)
	var wood := Color(0.42, 0.28, 0.17, 1.0)
	match kind:
		"dust":
			_mote(at, _rand_v(0.3, 0.4, 0.9), 1.2, 0.5, 2.2, earth)
		"smoke":
			for q in 3:
				_mote(at + Vector3(0, 1.4, 0) + _rand_v(0.4, 0.0, 0.4), _rand_v(0.4, 0.3, 0.8) + Vector3(0.5, 0, 0.2), 2.6, 0.45, 2.6, Color(0.93, 0.92, 0.88, 0.6))
			_mote(at + Vector3(0, 1.4, 0), Vector3.ZERO, 0.12, 0.7, 1.1, Color(1.0, 0.75, 0.25, 0.95))
		"stone":
			for q in 10:
				_mote(at, _rand_v(5.0, 2.0, 8.0), 1.4, 0.35, 0.3, stone, 14.0)
			for q in 7:
				_mote(at + _rand_v(1.2, 0.0, 0.5), _rand_v(1.0, 0.5, 1.8), 1.8, 1.0, 3.6, earth)
			shake = maxf(shake, 0.35)
		"bolt":
			for q in 4:
				_mote(at, _rand_v(1.5, 0.5, 2.5), 0.8, 0.4, 1.1, earth)
		"ram":
			for q in 6:
				_mote(at + _rand_v(2.0, 0.5, 3.0), _rand_v(2.5, 0.0, 3.0) + Vector3(0, 0, sim.out * 2.0), 1.0, 0.2, 0.18, wood, 10.0)
			for q in 3:
				_mote(at + _rand_v(2.0, 0.0, 1.0), _rand_v(0.5, 0.4, 1.0), 1.4, 0.8, 2.4, earth)
			shake = maxf(shake, 0.18)
		"wreck":
			for q in 22:
				_mote(at + _rand_v(1.5, 0.0, 2.0), _rand_v(5.0, 1.0, 7.0), 1.5, 0.4, 0.3, wood, 13.0)
			for q in 8:
				_mote(at + _rand_v(2.0, 0.0, 1.0), _rand_v(1.0, 0.5, 1.5), 2.2, 1.2, 4.0, earth)
			shake = maxf(shake, 0.5)
		"collapse":
			for q in 36:
				_mote(at + _rand_v(5.0, 0.0, 3.0), _rand_v(5.0, 0.0, 6.0), 1.8, 0.6, 0.45, stone, 14.0)
			for q in 28:
				_mote(at + _rand_v(7.0, -0.5, 2.0), _rand_v(2.0, 0.4, 2.4), 3.5, 2.0, 7.0, Color(0.8, 0.74, 0.62, 0.7))
			shake = maxf(shake, 1.0)
		"oil":
			for q in 30:
				_mote(at + Vector3(randf_range(-4, 4), 5.4, randf_range(-1, 1)), _rand_v(1.0, -1.0, 1.0), 1.0, 0.45, 0.35, Color(0.2, 0.13, 0.05, 0.95), 12.0)
			for q in 22:
				_mote(at + _rand_v(4.0, 0.2, 1.0), _rand_v(0.4, 1.0, 3.0), randf_range(0.5, 1.4), 1.1, 0.2, Color(1.0, randf_range(0.4, 0.7), 0.1, 0.9))
			for q in 10:
				_mote(at + _rand_v(3.0, 1.0, 2.0), _rand_v(0.5, 0.8, 1.8), 2.8, 1.0, 4.0, Color(0.2, 0.18, 0.16, 0.6))
		"burning":
			_mote(at, _rand_v(0.3, 0.8, 1.6), 2.4, 0.6, 2.6, Color(0.22, 0.2, 0.18, 0.55))
			_mote(at, _rand_v(0.2, 0.5, 1.2), 0.5, 0.7, 0.2, Color(1.0, 0.55, 0.1, 0.9))

func _read_impacts() -> void:
	for im in sim.impacts:
		if int(im[4]) <= fx_seen:
			continue
		fx_seen = int(im[4])
		var kind: String = im[3]
		var at := world(im[1], im[2])
		burst(kind, at + Vector3(0, 1.5 if kind == "ram" else 0.2, 0))

## the enemy never wears a colour that can be taken for yours
static func _apart(theirs: Color, ours: Color) -> Color:
	var far := func(a: Color, b: Color) -> float: return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()
	if far.call(theirs, ours) > 0.34:
		return theirs
	for other: Color in [Color(0.70, 0.18, 0.16), Color(0.82, 0.66, 0.20), Color(0.18, 0.46, 0.24), Color(0.17, 0.16, 0.18), Color(0.85, 0.83, 0.78)]:
		if far.call(other, ours) > 0.5:
			return other
	return theirs

func _tinted_flag(side: int) -> ArrayMesh:
	var col: Color = soldier_mat.get_shader_parameter("team1") if side == 1 else soldier_mat.get_shader_parameter("team0")
	var m := MeshKit.tint(MeshKit.flag() if side == 1 or hero_look.is_empty() else HeroFigure.flag(hero_look), col)
	m.surface_set_material(0, MeshKit.material(true, 0.05, 1.0, true))
	return m

func _environment() -> void:
	world_env = Look.environment(sim.weather, false, hour)
	add_child(world_env)
	sun = Look.sun(120.0, sim.weather, hour)
	add_child(sun)
	if sim.weather == "Pioggia" or sim.weather == "Neve":
		var pr := Look.precipitation(sim.weather, 130.0)
		pr.position = Vector3(sim.W * 0.5, 60, sim.H * 0.5)
		if Settings.quality == 0:
			pr.amount = 160
		add_child(pr)

## small things that make the air alive: drifting pollen or fireflies, birds wheeling over the field
func _atmosphere() -> void:
	if Settings.quality == 0:
		return
	var night := hour >= 20.0 or hour < 5.5
	if sim.weather != "Pioggia" and sim.weather != "Neve":
		motes = CPUParticles3D.new()
		motes.amount = 90
		motes.lifetime = 7.0
		motes.preprocess = 7.0
		motes.local_coords = false
		motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		motes.emission_box_extents = Vector3(26, 5, 26)
		motes.direction = Vector3(0.86, 0.15, 0.51)
		motes.spread = 35.0
		motes.gravity = Vector3(0, -0.05, 0)
		motes.initial_velocity_min = 0.5
		motes.initial_velocity_max = 1.7
		var q := QuadMesh.new()
		q.size = Vector2(0.11, 0.11)
		var qm := StandardMaterial3D.new()
		qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		qm.billboard_keep_scale = true
		var dot := Gradient.new()
		dot.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		dot.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
		var dtex := GradientTexture2D.new()
		dtex.gradient = dot
		dtex.fill = GradientTexture2D.FILL_RADIAL
		dtex.fill_from = Vector2(0.5, 0.5)
		dtex.fill_to = Vector2(1.0, 0.5)
		dtex.width = 32
		dtex.height = 32
		qm.albedo_texture = dtex
		qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		qm.albedo_color = Color(0.75, 1.0, 0.35) if night else (Color(0.95, 0.55, 0.15) if sim.terrain.biome == "autumn" else Color(1.0, 0.97, 0.72))
		q.material = qm
		motes.mesh = q
		motes.scale_amount_min = 0.5
		motes.scale_amount_max = 1.3
		motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(motes)
	if not night and sim.weather != "Pioggia":
		var wing := ArrayMesh.new()
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, -0.35), Vector3(-1.2, 0.35, 0.25), Vector3(0, 0, 0.2),
			Vector3(0, 0, -0.35), Vector3(0, 0, 0.2), Vector3(1.2, 0.35, 0.25)])
		wing.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.albedo_color = Color(0.17, 0.2, 0.3)
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		for k in 11:
			var mi := MeshInstance3D.new()
			mi.mesh = wing
			mi.material_override = bm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			birds.append([mi, k])

func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for b in birds:
		var mi: MeshInstance3D = b[0]
		var k: int = b[1]
		var flock := k / 4
		var r := 38.0 + flock * 22.0 + (k % 4) * 2.5
		var a := t * (0.11 + flock * 0.02) + flock * 2.2 - (k % 4) * 0.07
		var c := Vector3(sim.W * (0.3 + 0.2 * flock), 0, sim.H * (0.25 + 0.2 * flock))
		mi.position = c + Vector3(cos(a) * r, 24.0 + flock * 6.0 + sin(t * 0.7 + k) * 1.2, sin(a) * r)
		mi.rotation.y = -a + PI
		mi.scale = Vector3(1.0, 0.4 + 1.1 * absf(sin(t * 5.0 + k * 1.7)), 1.0) * 0.8

## the camera moved: keep the meadow, the motes and the sharpness of the shadows with it
func follow(pivot: Vector3, dist: float, yaw: float) -> void:
	if meadow:
		meadow.follow(pivot, dist, yaw)
	if motes:
		motes.position = pivot + Vector3(0, 3.5, 0)
	if sun:
		sun.directional_shadow_max_distance = clampf(dist * 1.9 + 24.0, 60.0, 230.0)
	RenderingServer.global_shader_parameter_set("sight", Vector4(pivot.x, pivot.y + 1.0, pivot.z, clampf(dist * 0.2, 6.0, 16.0)))
	# banners stay a readable size: smaller close by, larger from the general's height
	var k := clampf(dist / 80.0, 0.62, 1.45)
	for b in banners:
		(b as Node3D).scale = Vector3.ONE * k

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
	var gc: Array = Look.grass(t.biome, t.clima)
	ground_mat.set_shader_parameter("grass_a", gc[0])
	ground_mat.set_shader_parameter("grass_b", gc[1])
	ground_mat.set_shader_parameter("grass_dry", gc[2])
	ground_mat.set_shader_parameter("dryness", 0.8 if t.biome == "autumn" else 0.2)
	ground_mat.set_shader_parameter("snow", 1.0 if t.biome == "snow" else 0.0)
	ground_mat.set_shader_parameter("detail", 0.0 if Settings.quality == 0 else 1.0)
	ground.material_override = ground_mat
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	var z := sim.deploy_zone(0)
	ground_mat.set_shader_parameter("zone", Vector4(z.position.x, z.position.y, z.end.x, z.end.y))
	ground_mat.set_shader_parameter("zone_on", 1.0)
	_far_land()
	_vegetation()
	_meadow()

## the country beyond the field: rolling hills with clumps of woods and tall crags, out to the haze
func _far_land() -> void:
	var t := sim.terrain
	var n := FastNoiseLite.new()
	n.seed = t.seed * 3 + 17
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.0065
	var step := 12.0
	var ext := 480.0
	var nx := int((t.w + ext * 2.0) / step) + 1
	var ny := int((t.h + ext * 2.0) / step) + 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in ny:
		for i in nx:
			var x := -ext + i * step
			var y := -ext + j * step
			var d := _outside(x, y)
			var hv := _far_y(n, x, y)
			st.set_color(Color(clampf(n.get_noise_2d(x * 3.0, y * 3.0) * 3.0, 0.0, 1.0) if d > 30.0 else 0.0, clampf(hv / 30.0 + 0.4, 0.0, 1.0), 1.0))
			st.add_vertex(Vector3(x, hv - (1.8 if d < 40.0 else 0.0), y))
	for j in ny - 1:
		for i in nx - 1:
			var x := -ext + i * step
			var y := -ext + j * step
			if x > -20.0 and y > -20.0 and x + step < t.w + 20.0 and y + step < t.h + 20.0:
				continue
			var a := j * nx + i
			for q in [a, a + 1, a + nx + 1, a, a + nx + 1, a + nx]:
				st.add_index(q)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = ground_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var rng := RandomNumberGenerator.new()
	rng.seed = t.seed + 41
	var mat := Flora.material()
	var snow := t.biome == "snow"
	mat.set_shader_parameter("dryness", 0.65 if t.biome == "autumn" else 0.05)
	mat.set_shader_parameter("snow", 1.0 if snow else 0.0)
	# woods in clumps on the far hills
	var broad: Array = []
	var firs: Array = []
	var hills: Array = CLIMES[t.clima]["hills"]
	for k in int([500, 1400, 2200][Settings.quality] * float(hills[2])):
		var x := rng.randf_range(-230.0, t.w + 230.0)
		var y := rng.randf_range(-230.0, t.h + 230.0)
		var d := _outside(x, y)
		if d < 34.0 or n.get_noise_2d(x * 3.0, y * 3.0) < 0.1 or _in_town_area(x, y):
			continue
		var p := Vector3(x, _far_y(n, x, y) - 0.4, y)
		(firs if ((snow and t.clima == 0) or n.get_noise_2d(x * 1.3 + 90.0, y * 1.3) > 0.12) else broad).append(p)
	Flora.scatter(self, Flora.far(hills[0]), broad, rng, 1.0, 1.7, mat)
	Flora.scatter(self, Flora.far(hills[1]), firs, rng, 1.0, 1.6, mat)
	# crags: two tall ones beyond the enemy, others around
	var crags: Array = []
	var spots := [Vector2(t.w * 0.12, -72.0), Vector2(t.w * 0.86, -128.0), Vector2(-86.0, t.h * 0.34), Vector2(t.w + 74.0, t.h * 0.18),
		Vector2(t.w + 118.0, t.h * 0.7), Vector2(-130.0, t.h * 0.9)]
	for k in spots.size():
		var sp: Vector2 = spots[k] + Vector2(rng.randf_range(-14, 14), rng.randf_range(-14, 14))
		if _in_town_area(sp.x, sp.y):
			continue
		crags.append(Vector3(sp.x, _far_y(n, sp.x, sp.y) - 2.0, sp.y))
	Flora.scatter(self, Flora.crag(t.seed + 2, not snow), crags, rng, 1.1, 2.3, mat, Settings.shadows)

func _outside(x: float, y: float) -> float:
	return maxf(0.0, maxf(maxf(-x, x - sim.terrain.w), maxf(-y, y - sim.terrain.h)))

func _far_y(n: FastNoiseLite, x: float, y: float) -> float:
	var d := _outside(x, y)
	var hv := _ground_y(x, y)
	if d > 40.0:
		var k := smoothstep(40.0, 190.0, d)
		if _in_town_area(x, y):
			k *= 0.1
		hv += k * (n.get_noise_2d(x, y) * 30.0 + 6.0) + smoothstep(220.0, 470.0, d) * (14.0 + n.get_noise_2d(y, x) * 24.0)
	return hv

## where a besieged town stands, beyond the north edge
func _in_town_area(x: float, y: float) -> bool:
	var d := (sim.wall_y - y) * sim.out
	return sim.siege and d > 0.0 and d < 210.0 and x > -70.0 and x < sim.W + 70.0

## the blades and flowers around the camera
func _meadow() -> void:
	var t := sim.terrain
	var rng := RandomNumberGenerator.new()
	rng.seed = t.seed + 5
	meadow = Meadow.new()
	add_child(meadow)
	var grows := func(x: float, y: float) -> float:
		if _field_at(x, y) >= 0 or (sim.siege and (y - sim.wall_y) * sim.out < 2.0):
			return 0.0
		var k: float = float(CLIMES[t.clima]["grass"])
		if x > 0.0 and y > 0.0 and x < t.w and y < t.h:
			k *= 1.0 - 0.7 * _wood_at(x, y)
		return k
	meadow.build(t.w, t.h, _ground_y, grows, Look.grass(t.biome, t.clima), 0.8 if t.biome == "autumn" else 0.2, 1.0 if t.biome == "snow" else 0.0, rng)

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
	return sim.siege and (p.z - sim.wall_y) * sim.out < 62.0 and p.x > -8.0 and p.x < sim.W + 8.0

func _keep_out(list: Array) -> Array:
	return list.filter(func(p): return not _in_town(p))

## what grows on a battlefield of each climate (the index is Mappa.biome). "wood" and "lone": the trees
## of the woods and of the open ground with their shares (empty: the countryside of home, in code);
## "line": the two trees of the horizon; "hills": the far clumps on the hills (and how many);
## "scrub": the colour of the bushes (none: green ones); "grass": how much grass; "plots": the fields
const CLIMES := [
	{"wood": [], "lone": [], "line": ["oak", "fir"], "hills": ["broad", "fir", 1.0], "grass": 1.0, "plots": 3, "plants": true},
	{"wood": [["pine", 0.3], ["oak", 0.32], ["olive", 0.2], ["cypress", 0.18]], "lone": [], "line": ["pine", "olive"], "hills": ["umbrella", "olive", 1.0],
		"scrub": Color(0.33, 0.36, 0.17), "grass": 0.85, "plots": 3, "plants": true},
	{"wood": [["fir", 0.55], ["larch", 0.25], ["birch", 0.2]], "lone": [["fir", 0.5], ["birch", 0.3], ["heath", 0.2]], "line": ["fir", "larch"],
		"hills": ["fir", "fir", 1.4], "scrub": Color(0.1, 0.2, 0.1), "grass": 0.9, "plots": 1, "plants": true},
	{"wood": [["heath", 0.6], ["fir", 0.4]], "lone": [["heath", 0.8], ["birch", 0.2]], "line": ["heath", "fir"],
		"hills": ["scrub", "fir", 0.45], "scrub": Color(0.38, 0.27, 0.14), "grass": 0.5, "plots": 0, "plants": false},
	{"wood": [["scrub", 0.7], ["birch", 0.15], ["poplar", 0.15]], "lone": [["scrub", 0.85], ["poplar", 0.15]], "line": ["scrub", "poplar"],
		"hills": ["scrub", "column", 0.3], "scrub": Color(0.5, 0.42, 0.18), "grass": 1.0, "plots": 2, "plants": true},
	{"wood": [["palm", 0.5], ["scrub", 0.5]], "lone": [["cactus", 0.45], ["scrub", 0.4], ["palm", 0.15]], "line": ["scrub", "cactus"],
		"hills": ["scrub", "cactus", 0.22], "scrub": Color(0.58, 0.47, 0.27), "grass": 0.06, "plots": 0, "plants": false},
	{"wood": [["acacia", 0.6], ["baobab", 0.1], ["scrub", 0.3]], "lone": [["acacia", 0.45], ["scrub", 0.45], ["baobab", 0.1]], "line": ["acacia", "scrub"],
		"hills": ["acacia", "scrub", 0.45], "scrub": Color(0.55, 0.43, 0.15), "grass": 1.0, "plots": 1, "plants": true},
	{"wood": [["jungle", 0.4], ["palm", 0.18], ["broadleaf", 0.27], ["bamboo", 0.15]], "lone": [["palm", 0.4], ["broadleaf", 0.4], ["bamboo", 0.2]],
		"line": ["jungle", "palm"], "hills": ["jungle", "palm", 1.5], "scrub": Color(0.08, 0.24, 0.07), "grass": 1.0, "plots": 1, "plants": true},
]

## a name from a list of [name, share] by a roll in 0..1
static func _choose(table: Array, r: float) -> String:
	var left := r
	for row in table:
		left -= float(row[1])
		if left <= 0.0:
			return str(row[0])
	return str((table[table.size() - 1] as Array)[0])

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
	mat.set_shader_parameter("clears", 1.0)
	mat.set_shader_parameter("snow", 1.0 if snow else 0.0)
	var sh := Settings.shadows
	var oaks: Array = []
	var chestnuts: Array = []
	var firs: Array = []
	var birches: Array = []
	var bushes: Array = []
	var cypresses: Array = []
	var pines: Array = []
	var olives: Array = []
	var clima: int = t.clima
	var zone: Dictionary = CLIMES[clima]
	# the trees of other climates, by name
	var more := {}
	var put := func(sp: String, p: Vector3) -> void:
		match sp:
			"oak": oaks.append(p)
			"chestnut": chestnuts.append(p)
			"fir": firs.append(p)
			"birch": birches.append(p)
			"cypress": cypresses.append(p)
			"pine": pines.append(p)
			"olive": olives.append(p)
			_:
				if not more.has(sp):
					more[sp] = []
				(more[sp] as Array).append(p)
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
			for k in 2:
				if rng.randf() > tk * 0.9:
					continue
				var x := i * t.w / (N - 1) + rng.randf_range(-2.0, 2.0)
				var y := j * t.h / (N - 1) + rng.randf_range(-2.0, 2.0)
				var p := Vector3(x, t.height_view(x, y) - 0.1, y)
				var r := rng.randf()
				if not (zone["wood"] as Array).is_empty():
					put.call(_choose(zone["wood"], r), p)
				elif snow or r < 0.3:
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
	var deploy := [sim.deploy_zone(0), sim.deploy_zone(1)]
	for k in int(18 * tk):
		var x := rng.randf_range(8, t.w - 8)
		var y := rng.randf_range(8, t.h - 8)
		if t.is_forest(x, y) or (deploy[0] as Rect2).has_point(Vector2(x, y)) or (deploy[1] as Rect2).has_point(Vector2(x, y)):
			continue
		var p := Vector3(x, t.height_view(x, y) - 0.1, y)
		var r := rng.randf()
		if not (zone["lone"] as Array).is_empty():
			put.call(_choose(zone["lone"], r), p)
		elif snow:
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
		(far_firs if ((snow and clima == 0) or rng.randf() < 0.35) else far).append(p)
	var made := {}
	var rads: Array = []
	for k in more:
		made[k] = Flora.make(k, t.seed + 20 + (k as String).length(), lod)
		var box: AABB = (made[k] as Mesh).get_aabb()
		rads.append([more[k], maxf(box.size.x, box.size.z) * 0.5 * 1.05])
	for lst in [oaks, chestnuts, firs, birches, cypresses, pines, olives, bushes] + more.values():
		var kept := _keep_out(lst)
		lst.clear()
		lst.append_array(kept)
	# crowns touch, they do not grow into each other (radii of the models, at their mean size)
	Flora.space_out([[cypresses, 1.0], [pines, 3.7], [oaks, 2.8], [chestnuts, 3.1], [olives, 2.3], [firs, 2.2], [birches, 1.4], [bushes, 1.3]] + rads)
	var planted := [
		[Flora.scatter(self, Flora.oak(t.seed, lod), oaks, rng, 0.85, 1.35, mat), "broad"],
		[Flora.scatter(self, Flora.chestnut(t.seed + 9, lod), chestnuts, rng, 0.8, 1.2, mat), "chestnut"],
		[Flora.scatter(self, Flora.fir(t.seed + 1, lod), firs, rng, 0.85, 1.3, mat), "fir"],
		[Flora.scatter(self, Flora.birch(t.seed + 2, lod), birches, rng, 0.85, 1.2, mat), "light"],
		[Flora.scatter(self, Flora.cypress(t.seed + 3, lod), cypresses, rng, 0.85, 1.15, mat), "column"],
		[Flora.scatter(self, Flora.stone_pine(t.seed + 4, lod), pines, rng, 0.85, 1.2, mat), "umbrella"],
		[Flora.scatter(self, Flora.olive(t.seed + 5, lod), olives, rng, 0.9, 1.25, mat), "olive"]]
	for k in more:
		planted.append([Flora.scatter(self, made[k], more[k], rng, 0.85, 1.3, mat), Flora.FAR_KIND[k]])
	if sh:
		for p in planted:
			Flora.shade(p[0], Flora.far(p[1]))
	var line: Array = zone["line"]
	Flora.scatter(self, Flora.make(line[0], t.seed + 7, 2), far, rng, 1.0, 1.6, mat)
	Flora.scatter(self, Flora.make(line[1], t.seed + 8, 2), far_firs, rng, 1.0, 1.5, mat)
	Flora.scatter(self, Flora.scrub(t.seed, lod, zone["scrub"]) if zone.has("scrub") and clima != Mappa.BOREALE else Flora.bush(t.seed, lod), bushes, rng, 0.8, 1.6, mat)
	# stones, small clusters, and a few fallen logs
	var stones: Array = []
	for k in 14:
		var x := rng.randf_range(5, t.w - 5)
		var y := rng.randf_range(5, t.h - 5)
		for q in rng.randi_range(1, 4):
			var sx := x + rng.randf_range(-2.5, 2.5)
			var sy := y + rng.randf_range(-2.5, 2.5)
			stones.append(Vector3(sx, t.height_view(sx, sy), sy))
	Flora.scatter(self, Flora.stone(t.seed, not snow and clima in [0, Mappa.MEDITERRANEO, Mappa.BOREALE, Mappa.GIUNGLA]), _keep_out(stones), rng, 0.35, 1.3, mat)
	var logs: Array = []
	for k in 6:
		var x := rng.randf_range(5, t.w - 5)
		var y := rng.randf_range(5, t.h - 5)
		logs.append(Vector3(x, t.height_view(x, y), y))
	Flora.scatter(self, Flora.log_mesh(), _keep_out(logs), rng, 0.8, 1.2, mat)
	# on the lightest quality there are no blades (Meadow): a few tufts stand in for them
	var tufts: int = 0 if (snow or Settings.quality > 0) else int(1500 * float(zone["grass"]))
	var grass: Array = []
	var flowers: Array = []
	for k in tufts:
		var x := rng.randf_range(0, t.w)
		var y := rng.randf_range(0, t.h)
		var p := Vector3(x, t.height_view(x, y) - 0.05, y)
		(flowers if rng.randf() < 0.12 else grass).append(p)
	var gmat := Flora.material()
	gmat.set_shader_parameter("dryness", 0.75 if t.biome == "autumn" else 0.15)
	gmat.set_shader_parameter("sway_k", 2.0)
	_countryside()
	_fields(gmat, mat, rng)
	grass = grass.filter(func(p): return _field_at(p.x, p.z) < 0)
	flowers = flowers.filter(func(p): return _field_at(p.x, p.z) < 0)
	Flora.scatter(self, Flora.tuft(t.seed), _keep_out(grass), rng, 0.8, 1.5, gmat)
	Flora.scatter(self, Flora.tuft(t.seed + 1, true), _keep_out(flowers), rng, 0.8, 1.3, gmat)
	# wild plants at the woods' edges and among the grass: ferns, thistles, poppies
	var wild := {"fern": [], "thistle": [], "poppy": []}
	for k in int(260 * tk * (1.0 if zone["plants"] else 0.0)):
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
	_wildlife(rng)

## herds of the climate's wild beasts grazing beyond the field's edges, never on it
func _wildlife(rng: RandomNumberGenerator) -> void:
	var t := sim.terrain
	var mat := Fauna.material()
	var level := Figures.level
	Figures.level = 1
	var herds := {}
	for k in 3:
		var row := Fauna.pick(t.clima, rng.randf())
		var kind: String = row[0]
		if kind == "seal":
			kind = "reindeer"
		var side := rng.randi() % 4
		var u := rng.randf()
		var d := rng.randf_range(16.0, 70.0)
		var at := Vector2.ZERO
		match side:
			0: at = Vector2(u * t.w, -d)
			1: at = Vector2(u * t.w, t.h + d)
			2: at = Vector2(-d, u * t.h)
			_: at = Vector2(t.w + d, u * t.h)
		if _in_town_area(at.x, at.y):
			continue
		var list: Array = herds.get(kind, [])
		var face := rng.randf() * TAU
		for q in rng.randi_range(int(row[1]), int(row[2])):
			var x := at.x + rng.randf_range(-7.0, 7.0)
			var y := at.y + rng.randf_range(-7.0, 7.0)
			var p := Vector3(x, _ground_y(x, y), y)
			list.append(p)
		herds[kind] = list
	for kind in herds:
		var mi := Flora.scatter(self, Fauna.model(kind), herds[kind], rng, 0.92, 1.1, mat)
		if mi:
			mi.visibility_range_end = 260.0
	Figures.level = level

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
	if sim.siege:
		return
	var tries := 0
	var want: int = int(CLIMES[t.clima]["plots"])
	while plots.size() < want and tries < 40:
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
	if works:
		works.snapshot()

func world(x: float, y: float) -> Vector3:
	return Vector3(x, sim.terrain.height_view(x, y), y)

func update(alpha: float) -> void:
	ground_mat.set_shader_parameter("zone_on", 1.0 if sim.phase == "deploy" else 0.0)
	if works:
		works.update(alpha, get_process_delta_time())
	var t := sim.terrain
	var lows: Array[Vector3] = []
	var highs: Array[Vector3] = []
	lows.resize(groups.size())
	highs.resize(groups.size())
	lows.fill(Vector3(1e9, 1e9, 1e9))
	highs.fill(Vector3(-1e9, -1e9, -1e9))
	var horse := PackedByteArray()
	horse.resize(groups.size())
	for g in groups.size():
		horse[g] = 1 if MOUNTED.has(groups[g]["kind"]) else 0
	for i in sim.n:
		var g := group_of[i]
		var b: PackedFloat32Array = gbuf[g]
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
			var deep := (sim.wall_y - y) * sim.out
			if deep > 0.0 and deep < 2.4 and not (x > sim.gate0 and x < sim.gate1) and not sim.passable_at(x):
				h += SiegeView.TALL   # on the wall walk
			elif sim.sclimb[i] > 0:
				h += SiegeView.TALL * float(sim.sclimb[i]) / sim.climb_need
		var at := Vector3(x, h, y)
		lows[g] = lows[g].min(at)
		highs[g] = highs[g].max(at)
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
			if horse[g] == 1:
				# a fallen horse rolls onto its flank
				b[o] = 0.0; b[o + 1] = xx * S; b[o + 2] = zx * S; b[o + 3] = x
				b[o + 4] = -S; b[o + 5] = 0.0; b[o + 6] = 0.0; b[o + 7] = h + 0.32
				b[o + 8] = 0.0; b[o + 9] = xz * S; b[o + 10] = zz * S; b[o + 11] = y
			else:
				# fallen: lying on the back (rotate 90 degrees about x)
				b[o] = xx * S; b[o + 1] = zx * S; b[o + 2] = 0.0; b[o + 3] = x
				b[o + 4] = 0.0; b[o + 5] = 0.0; b[o + 6] = -S; b[o + 7] = h + 0.12
				b[o + 8] = xz * S; b[o + 9] = zz * S; b[o + 10] = 0.0; b[o + 11] = y
			b[o + 16] = phase[i]; b[o + 17] = -1.0; b[o + 18] = 0.0; b[o + 19] = team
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
	for g in groups.size():
		var G: Dictionary = groups[g]
		var mi: MultiMeshInstance3D = G["mi"]
		var shade: MultiMeshInstance3D = G["shade"]
		if highs[g].x < lows[g].x:
			mi.visible = false
			if shade:
				shade.visible = false
			continue
		mi.visible = true
		# a box round the platoon: the camera skips it when it is out of sight
		var area := AABB(lows[g] - Vector3(5, 2, 5), highs[g] - lows[g] + Vector3(10, 8, 10))
		mi.custom_aabb = area
		var d := eye.distance_to(eye.clamp(area.position, area.end))
		var want := 0 if d < LOD_NEAR else (1 if d < LOD_MID else 2)
		var cur: int = G["lod"]
		# a little slack, so a platoon on the border does not flicker between two models
		if want != cur and absf(d - (LOD_NEAR if mini(want, cur) == 0 else LOD_MID)) > 2.5:
			G["lod"] = want
			mi.multimesh.mesh = _model(G["kind"], want)
		mi.multimesh.buffer = gbuf[g]
		var own := shade == null or int(G["lod"]) == 2
		mi.cast_shadow = SHADOWS_OWN if own and Settings.shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if shade:
			shade.visible = not own
			if not own:
				shade.custom_aabb = area
				shade.multimesh.buffer = gbuf[g]
	_mark -= 1
	if _mark <= 0 and meadow:
		_mark = 8
		meadow.mark(sim.sx, sim.sy, sim.sst)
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
	_read_impacts()
	_update_arrows()
	_puffs()

## kick up dust where the fighting is thick and where horses run, and move every mote in the air
func _puffs() -> void:
	var dt := get_process_delta_time()
	shake = maxf(0.0, shake - dt * 1.6)
	if Settings.dust() and sim.phase == "battle" and motes_list.size() < 150:
		var k := (sim.tick * 7) % maxi(1, sim.n)
		for q in 12:
			var i := (k + q * 13) % sim.n
			if sim.sst[i] != 0:
				continue
			var r: Regiment = sim.regs[sim.sreg[i]]
			if sim.tick - sim.satk[i] < 3 or (r.kind() == "cav" and sim.smov[i] == 1 and r.run):
				burst("dust", world(sim.sx[i], sim.sy[i]) + Vector3(randf_range(-0.5, 0.5), 0.3, randf_range(-0.5, 0.5)))
	var m := fx.multimesh
	var keep: Array = []
	var n := 0
	for p in motes_list:
		p[2] += dt
		var u: float = p[2] / p[3]
		if u >= 1.0 or n >= m.instance_count:
			continue
		var vel: Vector3 = p[1]
		vel.y -= float(p[7]) * dt
		if float(p[7]) <= 0.0:
			vel *= maxf(0.0, 1.0 - dt * 0.9)
		p[1] = vel
		p[0] += vel * dt
		var sc := lerpf(p[4], p[5], sqrt(u))
		var col: Color = p[6]
		col.a *= 1.0 - u * u
		m.set_instance_transform(n, Transform3D(Basis().scaled(Vector3(sc, sc * 0.8, sc)), p[0]))
		m.set_instance_color(n, col)
		n += 1
		keep.append(p)
	motes_list = keep
	_park(m, n, fx_used)
	fx_used = n

var arrows_used := 0
var rocks_used := 0
var fx_used := 0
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
	var rm := rocks.multimesh
	var k := 0
	var q := 0
	var now := float(sim.tick)
	for s in sim.shots:
		if not s[9]:
			continue
		var kind: String = s[10]
		var t0 := float(s[8])
		var t1 := float(s[0])
		var u := clampf((now - t0) / maxf(1.0, t1 - t0), 0.0, 1.0)
		var seg := int(s[12])
		var engine := kind == "stone" or kind == "bigbolt"
		var a := world(s[4], s[5]) + Vector3(0, (6.5 if float(s[13]) > 10.0 else 2.8) if engine else 1.6, 0)
		var b := world(s[6], s[7])
		if seg >= 0:
			b.y += 2.6
		var d := a.distance_to(b)
		var arc := d * 0.22
		match kind:
			"stone": arc = d * (0.38 if float(s[13]) > 10.0 else 0.24)
			"bolt": arc = d * 0.09
			"bigbolt": arc = d * 0.05
			"ball": arc = d * 0.02
			"javelin": arc = d * 0.2
		var p := a.lerp(b, u) + Vector3(0, sin(u * PI) * arc, 0)
		if kind == "stone" or kind == "ball":
			if q < rm.instance_count:
				var sc := (1.5 if float(s[13]) > 10.0 else 1.0) if kind == "stone" else 0.22
				rm.set_instance_transform(q, Transform3D(Basis(Vector3(1, 0.4, 0.2).normalized(), u * 9.0).scaled(Vector3.ONE * sc), p))
				q += 1
			continue
		if k >= m.instance_count:
			continue
		var p2 := a.lerp(b, minf(1.0, u + 0.05)) + Vector3(0, sin(minf(1.0, u + 0.05) * PI) * arc, 0)
		var dir := p2 - p
		if dir.length() < 0.001:
			dir = b - a
		var size := Vector3.ONE
		if kind == "javelin":
			size = Vector3(1.5, 1.5, 1.8)
		elif kind == "bigbolt":
			size = Vector3(2.4, 2.4, 2.0)
		elif kind == "bolt":
			size = Vector3(1.2, 1.2, 0.7)
		m.set_instance_transform(k, Transform3D(Basis.looking_at(dir.normalized(), Vector3.UP) * Basis.from_scale(size), p))
		k += 1
	_park(m, k, arrows_used)
	arrows_used = k
	_park(rm, q, rocks_used)
	rocks_used = q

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
