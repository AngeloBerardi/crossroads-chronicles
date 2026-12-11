class_name WorldGrass
extends Node3D
## What grows and lies under a close eye on the campaign map: blades bending in the wind, flowers,
## bushes at the edge of the woods and stones on the slopes. One patch that follows the point looked
## at, so the whole world has it at the price of a small square.

const CLOSE := 44.0          # drawn only when the camera is nearer than this
const STEP := 1.25           # one texel of the height picture
const STRIDE := 4            # per cell of the height picture: height, grass allowed, warmth, wetness
const BLADE := 0.36          # blades of the battlefield, at the map's scale (about 3 m a unit)

var ws
var radius := 0.0
var _half := 0.0
var _mats: Array[ShaderMaterial] = []
var _details: Node3D
var _built := Vector2(-1e9, -1e9)
var _flora: ShaderMaterial
var _bushes := {}            # climate -> bush or scrub of its colour
var _stone: ArrayMesh
var _stone_bare: ArrayMesh

func setup(p_ws) -> void:
	ws = p_ws
	var q := clampi(Settings.quality, 0, 2)
	radius = [0.0, 13.0, 17.0][q]
	_half = radius + 9.0
	_flora = Flora.material()
	_flora.set_shader_parameter("sway_k", 0.4)
	_flora.set_shader_parameter("clears", 1.0)
	var green := Flora.bush(8, 1)
	_bushes = {Mappa.TEMPERATO: green, Mappa.GIUNGLA: Flora.scrub(8, 1, Color(0.08, 0.24, 0.07)),
		Mappa.BOREALE: Flora.scrub(9, 1, Color(0.1, 0.2, 0.1)), Mappa.MEDITERRANEO: Flora.scrub(10, 1, Color(0.33, 0.36, 0.17)),
		Mappa.STEPPA: Flora.scrub(11, 1, Color(0.5, 0.42, 0.18)), Mappa.SAVANA: Flora.scrub(12, 1, Color(0.55, 0.43, 0.15)),
		Mappa.DESERTO: Flora.scrub(13, 1, Color(0.58, 0.47, 0.27)), Mappa.TUNDRA: Flora.scrub(14, 1, Color(0.38, 0.27, 0.14))}
	_stone = Flora.stone(10)
	_stone_bare = Flora.stone(10, false)
	visible = false
	if radius <= 0.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = ws.c.seed + 404
	var spacing: float = [1.0, 0.5, 0.44][q]
	_patch(Meadow.tuft_mesh(rng), false, spacing, rng)
	_patch(Meadow.flower_mesh(rng), true, spacing * 3.2, rng)

func _patch(mesh: Mesh, flower: bool, spacing: float, rng: RandomNumberGenerator) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/grass.gdshader")
	mat.set_shader_parameter("grass_a", Color(0.34, 0.56, 0.18))
	mat.set_shader_parameter("grass_b", Color(0.58, 0.72, 0.21))
	mat.set_shader_parameter("grass_dry", Color(0.84, 0.72, 0.31))
	mat.set_shader_parameter("radius", radius)
	mat.set_shader_parameter("grow", 1.0)
	mat.set_shader_parameter("land", 1.0)
	mat.set_shader_parameter("bend_k", BLADE)
	mat.set_shader_parameter("is_flower", 1.0 if flower else 0.0)
	_mats.append(mat)
	var n := int(radius * 2.0 / spacing)
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = mesh
	m.instance_count = n * n
	for j in n:
		for i in n:
			var at := Vector3(-radius + (i + rng.randf()) * spacing, 0.0, -radius + (j + rng.randf()) * spacing)
			var s := rng.randf_range(0.75, 1.2) * BLADE
			m.set_instance_transform(j * n + i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), at))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-100, -100, -100), Vector3(1640, 400, 1640))
	add_child(mi)

## every frame: keep the patch under the eye
func follow(at: Vector3, dist: float, yaw: float) -> void:
	visible = radius > 0.0 and dist < CLOSE
	if not visible:
		return
	# a little ahead of the point looked at, where most of the screen is
	var c := Vector2(at.x - sin(yaw) * radius * 0.2, at.z - cos(yaw) * radius * 0.2)
	if c.distance_to(_built) > 5.0:
		_build(c)
	for m in _mats:
		m.set_shader_parameter("center", c)
		m.set_shader_parameter("season_dry", (ws.land_mat as ShaderMaterial).get_shader_parameter("season_dry"))

## the picture of the ground around `c`: heights, and where grass may grow (not on roads, water,
## ploughed fields or in towns); then the bushes and stones of the same square
func _build(c: Vector2) -> void:
	_built = c
	var camp: Campaign = ws.c
	var relief: Relief = ws.relief
	var side := _half * 2.0
	var n := int(side / STEP) + 1
	var cell := side / n
	var corner := c - Vector2(_half, _half)
	var data := PackedFloat32Array()
	data.resize(n * n * STRIDE)
	# no blades where the season has laid snow
	var line = (ws.land_mat as ShaderMaterial).get_shader_parameter("snow_line")
	var top: float = minf(0.5, (line if line != null else 0.6) - 0.04)
	for j in n:
		var z := corner.y + (j + 0.5) * cell
		for i in n:
			var x := corner.x + (i + 0.5) * cell
			var o := (j * n + i) * STRIDE
			data[o] = ws.tiles.ground_y(x, z)
			var cl := relief.climate(x, z)
			data[o + 2] = cl.x
			data[o + 3] = cl.y
			var s := relief.smooth(x, z)
			var keep := clampf((s - 0.025) * 60.0, 0.0, 1.0) * clampf((top - s) * 12.0, 0.0, 1.0)
			var farm := relief.at(relief.farm, x, z)
			if farm > 0.45 and Places.field_at(Vector2(x, z))[0] != "fallow":
				keep *= 0.12
			if relief.at(relief.town, x, z) > 0.5:
				keep *= 0.15
			if relief.woods(x, z) > 0.05 and s > 0.05:
				keep *= 0.6
			data[o + 1] = keep
	# bare earth along the roads and the water
	for rd in camp.roads:
		_clear(data, n, corner, cell, rd["pts"], 0.7 if rd["kind"] != "strada" else 1.1, 1.0)
	for rv in camp.rivers:
		_clear(data, n, corner, cell, rv, 1.4, 4.2)
	var img := Image.create_from_data(n, n, false, Image.FORMAT_RGBAF, data.to_byte_array())
	img.convert(Image.FORMAT_RGBAH)
	var tex := ImageTexture.create_from_image(img)
	var rect := Vector4(corner.x, corner.y, 1.0 / side, 1.0 / side)
	for m in _mats:
		m.set_shader_parameter("height_tex", tex)
		m.set_shader_parameter("height_rect", rect)
	_strew(c, data, n, corner, cell)

## no grass within `w0`..`w1` of a line (w1 reached at its far end: rivers widen downstream)
func _clear(data: PackedFloat32Array, n: int, corner: Vector2, cell: float, pts: PackedVector2Array, w0: float, w1: float) -> void:
	var side := n * cell
	var size := pts.size()
	for k in size - 1:
		var a := pts[k]
		var b := pts[k + 1]
		var w := lerpf(w0, maxf(w0, w1), float(k) / size)
		if maxf(a.x, b.x) < corner.x - w or minf(a.x, b.x) > corner.x + side + w or maxf(a.y, b.y) < corner.y - w or minf(a.y, b.y) > corner.y + side + w:
			continue
		var i0 := clampi(int((minf(a.x, b.x) - w - corner.x) / cell), 0, n - 1)
		var i1 := clampi(int((maxf(a.x, b.x) + w - corner.x) / cell) + 1, 0, n - 1)
		var j0 := clampi(int((minf(a.y, b.y) - w - corner.y) / cell), 0, n - 1)
		var j1 := clampi(int((maxf(a.y, b.y) + w - corner.y) / cell) + 1, 0, n - 1)
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var p := corner + Vector2(i + 0.5, j + 0.5) * cell
				var d := Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)
				var o := (j * n + i) * STRIDE + 1
				data[o] *= clampf((d - w) / 0.6, 0.0, 1.0)

## bushes and stones on a fixed lattice of the world, so they stay put as the patch moves
func _strew(c: Vector2, data: PackedFloat32Array, n: int, corner: Vector2, cell: float) -> void:
	if _details:
		_details.queue_free()
	_details = Node3D.new()
	add_child(_details)
	var relief: Relief = ws.relief
	var bushes: Array = []
	var stones: Array = []
	var lattice := 1.7
	var reach := radius + 4.0
	var here := relief.climate(c.x, c.y)
	var biome := Mappa.biome(here.x, here.y)
	# the bushes thin out where the land is dry or frozen, the stones thicken
	var bush_k: float = [1.0, 0.9, 1.0, 0.7, 0.9, 0.3, 0.6, 1.4][biome]
	var stone_at: float = [0.975, 0.97, 0.975, 0.95, 0.975, 0.93, 0.975, 0.985][biome]
	var i0 := int(floor((c.x - reach) / lattice))
	var j0 := int(floor((c.y - reach) / lattice))
	var m := int(reach * 2.0 / lattice) + 1
	for j in range(j0, j0 + m):
		for i in range(i0, i0 + m):
			var h := Places.hash12(Vector2(i, j))
			var g := Places.hash12(Vector2(i + 37, j + 91))
			var p := Vector2((i + h) * lattice, (j + g) * lattice)
			var gi := clampi(int((p.x - corner.x) / cell), 0, n - 1)
			var gj := clampi(int((p.y - corner.y) / cell), 0, n - 1)
			var open := data[(gj * n + gi) * STRIDE + 1]
			if open < 0.3:
				continue
			var s := relief.smooth(p.x, p.y)
			var wood := relief.woods(p.x, p.y)
			var pick := Places.hash12(Vector2(i - 53, j + 17))
			var edge := wood > -0.1 and wood < 0.12
			if pick < (0.2 if edge else 0.035) * bush_k:
				bushes.append(Vector3(p.x, ws.tiles.ground_y(p.x, p.y) - 0.04, p.y))
			elif pick > (0.88 if s > 0.3 else stone_at):
				stones.append(Vector3(p.x, ws.tiles.ground_y(p.x, p.y) - 0.04, p.y))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c.x) * 7 + int(c.y)
	Flora.scatter(_details, _bushes.get(biome, _bushes[Mappa.TEMPERATO]), bushes, rng, 0.2, 0.42, _flora, Settings.shadows)
	Flora.scatter(_details, _stone_bare if biome in [Mappa.DESERTO, Mappa.TUNDRA, Mappa.SAVANA] else _stone, stones, rng, 0.1, 0.34, _flora, Settings.shadows)
