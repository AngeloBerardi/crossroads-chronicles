class_name Meadow
extends Node3D
## The living meadow around the point the camera looks at (shaders/grass.gdshader): one patch of
## tufts and one of flowers that wrap around that point, so a whole battlefield is covered at the
## cost of a small square. Also owns the "presence" picture of the field (where soldiers stand),
## which flattens the grass and thins the crowns above the platoons.

const PRESENCE_N := 128
const MARGIN := 60.0        # the height picture reaches this far beyond the field
const STEP := 1.25          # metres per texel of the height picture

var mats: Array[ShaderMaterial] = []
var radius := 0.0

static var presence: ImageTexture     # kept alive: the shaders hold it as a global
var _img: Image
var _bytes := PackedByteArray()
var _w := 240.0
var _h := 240.0

## radius and spacing of the patch for each quality (0 = no blades at all)
static func plan(quality: int) -> Array:
	return [[], [36.0, 1.05], [48.0, 0.92]][clampi(quality, 0, 2)]

## height_fn(x, z) -> ground height; grass_fn(x, z) -> 0..1 how much grass may grow there
func build(w: float, h: float, height_fn: Callable, grass_fn: Callable, palette: Array, dryness: float, snow: float, rng: RandomNumberGenerator) -> void:
	_w = w
	_h = h
	_start_presence()
	var p := plan(Settings.quality)
	if p.is_empty():
		return
	radius = p[0]
	var spacing: float = p[1]
	var nx := int((w + MARGIN * 2.0) / STEP) + 1
	var ny := int((h + MARGIN * 2.0) / STEP) + 1
	var data := PackedFloat32Array()
	data.resize(nx * ny * 2)
	for j in ny:
		var z := -MARGIN + (h + MARGIN * 2.0) * (j + 0.5) / ny
		for i in nx:
			var x := -MARGIN + (w + MARGIN * 2.0) * (i + 0.5) / nx
			var o := (j * nx + i) * 2
			data[o] = height_fn.call(x, z)
			data[o + 1] = grass_fn.call(x, z)
	var img := Image.create_from_data(nx, ny, false, Image.FORMAT_RGF, data.to_byte_array())
	img.convert(Image.FORMAT_RGH)
	var tex := ImageTexture.create_from_image(img)
	var rect := Vector4(-MARGIN, -MARGIN, 1.0 / (w + MARGIN * 2.0), 1.0 / (h + MARGIN * 2.0))
	var blade := _material(tex, rect, palette, dryness, snow, false)
	_patch(tuft_mesh(rng), blade, spacing, rng)
	if snow < 0.5:
		var bloom := _material(tex, rect, palette, dryness, snow, true)
		_patch(flower_mesh(rng), bloom, spacing * 3.4, rng)

func _material(tex: Texture2D, rect: Vector4, palette: Array, dryness: float, snow: float, flower: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/grass.gdshader")
	m.set_shader_parameter("height_tex", tex)
	m.set_shader_parameter("height_rect", rect)
	m.set_shader_parameter("grass_a", palette[0])
	m.set_shader_parameter("grass_b", palette[1])
	m.set_shader_parameter("grass_dry", palette[2])
	m.set_shader_parameter("dryness", dryness)
	m.set_shader_parameter("snow", snow)
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("is_flower", 1.0 if flower else 0.0)
	mats.append(m)
	return m

func _patch(mesh: Mesh, mat: ShaderMaterial, spacing: float, rng: RandomNumberGenerator) -> void:
	var n := int(radius * 2.0 / spacing)
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = mesh
	m.instance_count = n * n
	for j in n:
		for i in n:
			var at := Vector3(-radius + (i + rng.randf()) * spacing, 0.0, -radius + (j + rng.randf()) * spacing)
			var s := rng.randf_range(0.8, 1.25)
			m.set_instance_transform(j * n + i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), at))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-2000, -200, -2000), Vector3(4000, 400, 4000))
	add_child(mi)

## seven curved blades
static func tuft_mesh(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 7:
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x) * rng.randf_range(0.04, 0.062)
		var o := Vector3(rng.randf_range(-0.42, 0.42), -0.02, rng.randf_range(-0.42, 0.42))
		var h := rng.randf_range(0.26, 0.56)
		var lean := d * rng.randf_range(0.06, 0.22)
		var mid := o + lean * 0.35 + Vector3(0, h * 0.6, 0)
		var top := o + lean + Vector3(0, h, 0)
		for v in [[o - side, 0.0], [o + side, 0.0], [mid + side * 0.7, 0.55], [o - side, 0.0], [mid + side * 0.7, 0.55], [mid - side * 0.7, 0.55],
				[mid - side * 0.7, 0.55], [mid + side * 0.7, 0.55], [top, 1.0]]:
			st.set_uv(Vector2(0.0, v[1]))
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	return st.commit()

## three little flowers on thin stems
static func flower_mesh(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var o := Vector3(rng.randf_range(-0.5, 0.5), 0.0, rng.randf_range(-0.5, 0.5))
		var h := rng.randf_range(0.36, 0.56)
		var top := o + Vector3(0, h, 0)
		for v in [[o - Vector3(0.012, 0, 0), 0.0], [o + Vector3(0.012, 0, 0), 0.0], [top, 0.8]]:
			st.set_uv(Vector2(0.0, v[1]))
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
		for q in 5:
			var a0 := TAU * q / 5.0
			var a1 := a0 + 0.95
			for v in [top, top + Vector3(cos(a0) * 0.1, 0.035, sin(a0) * 0.1), top + Vector3(cos(a1) * 0.1, 0.035, sin(a1) * 0.1)]:
				st.set_uv(Vector2(1.0, 0.85))
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
	return st.commit()

## keep the patch under the eye; farther cameras get a wider patch of bigger tufts
func follow(at: Vector3, dist: float, yaw: float) -> void:
	var grow := clampf(dist / 52.0, 1.0, 2.4)
	# a little ahead of the point looked at, where most of the screen is
	var c := Vector2(at.x - sin(yaw) * radius * 0.18, at.z - cos(yaw) * radius * 0.18)
	for m in mats:
		m.set_shader_parameter("center", c)
		m.set_shader_parameter("grow", grow)
	visible = dist < 175.0

# ---------------------------------------------------------------- presence

func _start_presence() -> void:
	_bytes.resize(PRESENCE_N * PRESENCE_N)
	_bytes.fill(0)
	_img = Image.create_from_data(PRESENCE_N, PRESENCE_N, false, Image.FORMAT_R8, _bytes)
	presence = ImageTexture.create_from_image(_img)
	RenderingServer.global_shader_parameter_set("presence_tex", presence)
	RenderingServer.global_shader_parameter_set("presence_rect", Vector4(0.0, 0.0, 1.0 / _w, 1.0 / _h))

## stamp where the living stand (call a few times a second)
func mark(xs: PackedFloat32Array, ys: PackedFloat32Array, states: PackedByteArray) -> void:
	_bytes.fill(0)
	var kx := PRESENCE_N / _w
	var ky := PRESENCE_N / _h
	for i in xs.size():
		if states[i] == 2:
			continue
		var cx := int(xs[i] * kx)
		var cy := int(ys[i] * ky)
		if cx < 2 or cy < 2 or cx >= PRESENCE_N - 2 or cy >= PRESENCE_N - 2:
			continue
		var o := cy * PRESENCE_N + cx
		_bytes[o] = 255
		for q in [-1, 1, -PRESENCE_N, PRESENCE_N]:
			_bytes[o + q] = maxi(_bytes[o + q], 180)
		for q in [-2, 2, -PRESENCE_N * 2, PRESENCE_N * 2, -PRESENCE_N - 1, -PRESENCE_N + 1, PRESENCE_N - 1, PRESENCE_N + 1]:
			_bytes[o + q] = maxi(_bytes[o + q], 80)
	_img.set_data(PRESENCE_N, PRESENCE_N, false, Image.FORMAT_R8, _bytes)
	presence.update(_img)
