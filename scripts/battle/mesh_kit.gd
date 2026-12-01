class_name MeshKit
extends RefCounted
## Low-poly models built from boxes (no imported assets): soldiers, horses, trees, houses.
## Soldiers face -Z. Magenta = team colour; UV.x = 1 weapon arm, UV.y = 1 legs (see soldier.gdshader).

const TEAM := Color(1, 0, 1)
const SKIN := Color(0.86, 0.68, 0.52)
const STEEL := Color(0.62, 0.64, 0.68)
const DARK := Color(0.25, 0.22, 0.2)
const WOOD := Color(0.48, 0.33, 0.2)
const LEATHER := Color(0.42, 0.3, 0.2)
const HORSE := Color(0.42, 0.28, 0.18)
const GOLD := Color(0.92, 0.75, 0.3)

static func box(st: SurfaceTool, c: Vector3, s: Vector3, col: Color, uvf := Vector2.ZERO) -> void:
	var h := s * 0.5
	var p := [
		Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	var faces := [[0, 3, 2, 1, Vector3(0, 0, -1)], [4, 5, 6, 7, Vector3(0, 0, 1)], [0, 4, 7, 3, Vector3(-1, 0, 0)],
		[1, 2, 6, 5, Vector3(1, 0, 0)], [3, 7, 6, 2, Vector3(0, 1, 0)], [0, 1, 5, 4, Vector3(0, -1, 0)]]
	for f in faces:
		var nrm: Vector3 = f[4]
		var shade := 1.0 if nrm.y > 0.5 else (0.78 if nrm.y < -0.5 else (0.9 if absf(nrm.x) > 0.5 else 0.84))
		var cc := col if col == TEAM else Color(col.r * shade, col.g * shade, col.b * shade)
		for k in [0, 2, 1, 0, 3, 2]:   # clockwise seen from outside = front face in Godot
			st.set_color(cc)
			st.set_uv(uvf)
			st.set_normal(nrm)
			st.add_vertex(c + p[f[k]])


## triangle with its own (flat) normal, wound to face away from `inside` (same winding as box())
static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, inside := Vector3(INF, 0, 0)) -> void:
	var nrm := (b - a).cross(c - a).normalized()
	if inside.x != INF and nrm.dot((a + b + c) / 3.0 - inside) < 0.0:
		var t := b
		b = c
		c = t
		nrm = -nrm
	for v in [a, c, b]:   # clockwise seen from outside
		st.set_color(col)
		st.set_uv(Vector2.ZERO)
		st.set_normal(nrm)
		st.add_vertex(v)

## low-poly blob (jittered low-res sphere), flat shaded: canopies, bushes, smoke
static func blob(st: SurfaceTool, c: Vector3, r: Vector3, col: Color, rng: RandomNumberGenerator, seg := 10, rings := 6) -> void:
	var pts: Array = []
	for j in rings + 1:
		var row: Array = []
		var phi := PI * float(j) / rings
		for i in seg:
			var th := TAU * float(i) / seg + (0.5 if j % 2 == 1 else 0.0) * TAU / seg
			var k := 1.0 if (j == 0 or j == rings) else rng.randf_range(0.82, 1.12)
			row.append(c + Vector3(sin(phi) * cos(th) * r.x * k, cos(phi) * r.y * k, sin(phi) * sin(th) * r.z * k))
		pts.append(row)
	for j in rings:
		for i in seg:
			var a: Vector3 = pts[j][i]
			var b: Vector3 = pts[j][(i + 1) % seg]
			var cc: Vector3 = pts[j + 1][i]
			var d: Vector3 = pts[j + 1][(i + 1) % seg]
			var shade := 1.0 - 0.18 * float(j) / rings
			var cl := Color(col.r * shade, col.g * shade, col.b * shade)
			if j > 0:
				tri(st, a, b, cc, cl, c)
			if j < rings - 1:
				tri(st, b, d, cc, cl, c)

## cone (conifers, tents)
static func cone(st: SurfaceTool, base: Vector3, r: float, h: float, col: Color, seg := 6) -> void:
	var top := base + Vector3(0, h, 0)
	for i in seg:
		var a := base + Vector3(cos(TAU * i / seg) * r, 0, sin(TAU * i / seg) * r)
		var b := base + Vector3(cos(TAU * (i + 1) / seg) * r, 0, sin(TAU * (i + 1) / seg) * r)
		var shade := 0.85 + 0.15 * cos(TAU * i / seg - 0.8)
		var mid := base + Vector3(0, h * 0.3, 0)
		tri(st, a, top, b, Color(col.r * shade, col.g * shade, col.b * shade), mid)
		tri(st, a, b, base, col.darkened(0.3), mid)

## gable roof as a prism over a w x d footprint
static func gable(st: SurfaceTool, c: Vector3, w: float, d: float, h: float, col: Color) -> void:
	var x := w * 0.5 + 0.15
	var z := d * 0.5 + 0.15
	var A := c + Vector3(-x, 0, -z); var B := c + Vector3(x, 0, -z)
	var C := c + Vector3(x, 0, z); var D := c + Vector3(-x, 0, z)
	var E := c + Vector3(-x, h, 0); var F := c + Vector3(x, h, 0)
	var mid := c + Vector3(0, h * 0.3, 0)
	tri(st, A, E, F, col, mid); tri(st, A, F, B, col, mid)
	var c2 := col.darkened(0.15)
	tri(st, C, F, E, c2, mid); tri(st, C, E, D, c2, mid)
	var wall := Color(0.86, 0.8, 0.68)
	tri(st, A + Vector3(0.15, 0, 0.15), D + Vector3(0.15, 0, -0.15), E + Vector3(0.15, -0.1, 0), wall, mid + Vector3(1, 0, 0))
	tri(st, B + Vector3(-0.15, 0, 0.15), F + Vector3(-0.15, -0.1, 0), C + Vector3(-0.15, 0, -0.15), wall, mid - Vector3(1, 0, 0))

static func material(ink := true, width := 0.06) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if ink and Settings.outline:
		var o := ShaderMaterial.new()
		o.shader = load("res://shaders/ink.gdshader")
		o.set_shader_parameter("width", width)
		m.next_pass = o
	return m

## rotated box: same as box() but turned by `b` (walls on a ring, beams)
static func obox(st: SurfaceTool, c: Vector3, s: Vector3, b: Basis, col: Color) -> void:
	var tmp := SurfaceTool.new()
	tmp.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(tmp, Vector3.ZERO, s, col)
	var arr := tmp.commit().surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	for k in vs.size():
		st.set_color(cs[k])
		st.set_uv(Vector2.ZERO)
		st.set_normal(b * ns[k])
		st.add_vertex(c + b * vs[k])

static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func _foot(st: SurfaceTool, helmet := STEEL) -> void:
	var legs := Vector2(0, 1)
	box(st, Vector3(-0.12, 0.42, 0), Vector3(0.17, 0.84, 0.2), DARK, legs)
	box(st, Vector3(0.12, 0.42, 0), Vector3(0.17, 0.84, 0.2), DARK, legs)
	box(st, Vector3(0, 1.12, 0), Vector3(0.5, 0.62, 0.3), TEAM)
	box(st, Vector3(0, 0.86, 0), Vector3(0.52, 0.1, 0.32), LEATHER)
	box(st, Vector3(0, 1.58, 0), Vector3(0.25, 0.27, 0.25), SKIN)
	box(st, Vector3(0, 1.75, 0), Vector3(0.3, 0.13, 0.3), helmet)
	box(st, Vector3(-0.32, 1.12, -0.05), Vector3(0.14, 0.52, 0.16), TEAM)

static func soldier(kind: String) -> ArrayMesh:
	var st := _begin()
	var arm := Vector2(1, 0)
	match kind:
		"sword":
			_foot(st)
			box(st, Vector3(0.32, 1.14, -0.12), Vector3(0.14, 0.5, 0.16), TEAM, arm)
			box(st, Vector3(0.34, 1.0, -0.55), Vector3(0.07, 0.07, 0.75), STEEL, arm)
			box(st, Vector3(-0.42, 1.08, -0.15), Vector3(0.08, 0.62, 0.5), TEAM)
			box(st, Vector3(-0.465, 1.08, -0.15), Vector3(0.02, 0.4, 0.3), GOLD)
		"spear":
			_foot(st)
			box(st, Vector3(0.32, 1.14, -0.1), Vector3(0.14, 0.5, 0.16), TEAM, arm)
			box(st, Vector3(0.32, 1.32, -0.55), Vector3(0.06, 0.06, 2.4), WOOD, arm)
			box(st, Vector3(0.32, 1.32, -1.82), Vector3(0.09, 0.09, 0.22), STEEL, arm)
			box(st, Vector3(-0.42, 1.08, -0.12), Vector3(0.08, 0.5, 0.42), TEAM)
		"militia":
			_foot(st, LEATHER)
			box(st, Vector3(0.32, 1.14, -0.1), Vector3(0.14, 0.5, 0.16), TEAM, arm)
			box(st, Vector3(0.32, 1.25, -0.45), Vector3(0.06, 0.06, 1.9), WOOD, arm)
			box(st, Vector3(0.32, 1.25, -1.45), Vector3(0.08, 0.08, 0.18), STEEL, arm)
		"halberd":
			_foot(st)
			box(st, Vector3(0.3, 1.14, -0.1), Vector3(0.14, 0.5, 0.16), TEAM, arm)
			box(st, Vector3(0.3, 1.5, -0.55), Vector3(0.06, 2.3, 0.06), WOOD, arm)
			box(st, Vector3(0.3, 2.55, -0.62), Vector3(0.08, 0.36, 0.34), STEEL, arm)
			box(st, Vector3(0.3, 2.85, -0.55), Vector3(0.05, 0.3, 0.05), STEEL, arm)
		"xbow":
			_foot(st)
			box(st, Vector3(0.32, 1.18, -0.12), Vector3(0.14, 0.48, 0.16), TEAM, arm)
			box(st, Vector3(0.1, 1.3, -0.45), Vector3(0.1, 0.1, 0.75), WOOD, arm)
			box(st, Vector3(0.1, 1.3, -0.78), Vector3(0.75, 0.06, 0.06), DARK, arm)
			box(st, Vector3(-0.42, 1.0, 0.0), Vector3(0.08, 0.7, 0.5), TEAM)
		"pike":
			_foot(st, DARK)
			box(st, Vector3(0.3, 1.14, -0.1), Vector3(0.14, 0.5, 0.16), TEAM, arm)
			box(st, Vector3(0.22, 1.38, -1.5), Vector3(0.06, 0.06, 4.2), WOOD, arm)
			box(st, Vector3(0.22, 1.38, -3.65), Vector3(0.08, 0.08, 0.25), STEEL, arm)
		"archer":
			_foot(st, Color(0.3, 0.38, 0.22))
			box(st, Vector3(0.32, 1.18, -0.12), Vector3(0.14, 0.48, 0.16), TEAM, arm)
			box(st, Vector3(-0.4, 1.3, -0.3), Vector3(0.06, 1.5, 0.08), WOOD)
			box(st, Vector3(-0.4, 2.02, -0.22), Vector3(0.06, 0.12, 0.16), WOOD)
			box(st, Vector3(-0.4, 0.58, -0.22), Vector3(0.06, 0.12, 0.16), WOOD)
			box(st, Vector3(0.12, 1.25, 0.2), Vector3(0.14, 0.45, 0.12), LEATHER)
		"cav", "knight", "captain":
			var legs := Vector2(0, 1)
			var hc := HORSE if kind != "knight" else Color(0.32, 0.3, 0.3)
			if kind == "captain":
				hc = Color(0.9, 0.88, 0.84)
			for lx in [-0.2, 0.2]:
				for lz in [-0.62, 0.62]:
					box(st, Vector3(lx, 0.45, lz), Vector3(0.15, 0.9, 0.15), hc, legs)
			box(st, Vector3(0, 1.18, 0), Vector3(0.52, 0.56, 1.6), hc)
			box(st, Vector3(0, 1.08, 0.05), Vector3(0.58, 0.36, 1.25), TEAM)
			box(st, Vector3(0, 1.6, -0.86), Vector3(0.3, 0.62, 0.36), hc)
			box(st, Vector3(0, 1.86, -1.12), Vector3(0.24, 0.26, 0.55), hc)
			box(st, Vector3(0, 1.2, 0.86), Vector3(0.1, 0.5, 0.12), DARK)
			# rider
			box(st, Vector3(-0.27, 1.55, -0.05), Vector3(0.14, 0.42, 0.2), DARK)
			box(st, Vector3(0.27, 1.55, -0.05), Vector3(0.14, 0.42, 0.2), DARK)
			box(st, Vector3(0, 1.95, -0.05), Vector3(0.46, 0.58, 0.3), TEAM if kind != "captain" else GOLD)
			box(st, Vector3(0, 2.4, -0.05), Vector3(0.25, 0.27, 0.25), SKIN)
			box(st, Vector3(0, 2.57, -0.05), Vector3(0.3, 0.14, 0.3), STEEL if kind != "captain" else GOLD)
			box(st, Vector3(-0.3, 1.98, -0.1), Vector3(0.13, 0.48, 0.15), TEAM)
			box(st, Vector3(0.3, 1.98, -0.15), Vector3(0.13, 0.48, 0.15), TEAM, arm)
			if kind == "knight":
				box(st, Vector3(0.32, 2.0, -1.2), Vector3(0.08, 0.08, 3.0), WOOD, arm)
				box(st, Vector3(0.32, 2.0, -2.75), Vector3(0.11, 0.11, 0.2), STEEL, arm)
			elif kind == "cav":
				box(st, Vector3(0.32, 2.1, -0.9), Vector3(0.06, 0.06, 2.4), WOOD, arm)
				box(st, Vector3(0.32, 2.35, -1.9), Vector3(0.04, 0.3, 0.5), TEAM, arm)
			else:
				box(st, Vector3(0.34, 1.9, -0.6), Vector3(0.07, 0.07, 0.85), STEEL, arm)
			if kind == "captain":
				box(st, Vector3(0, 2.85, 0.05), Vector3(0.08, 0.4, 0.3), Color(0.75, 0.12, 0.1))
				box(st, Vector3(0, 2.0, 0.3), Vector3(0.5, 0.75, 0.08), Color(0.7, 0.12, 0.1))
	return st.commit()

static func tree(dark := false, seed := 1) -> ArrayMesh:
	var st := _begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var g := Color(0.36, 0.55, 0.24) if not dark else Color(0.27, 0.45, 0.22)
	box(st, Vector3(0, 1.1, 0), Vector3(0.35, 2.2, 0.35), Color(0.42, 0.3, 0.2))
	box(st, Vector3(0.35, 1.9, 0), Vector3(0.6, 0.14, 0.14), Color(0.42, 0.3, 0.2))
	blob(st, Vector3(0, 3.0, 0), Vector3(1.9, 1.4, 1.9), g, rng)
	blob(st, Vector3(0.8, 3.6, 0.4), Vector3(1.2, 1.0, 1.2), g.lightened(0.08), rng)
	blob(st, Vector3(-0.7, 3.5, -0.4), Vector3(1.1, 0.9, 1.1), g.darkened(0.05), rng)
	return st.commit()

static func birch(seed := 3) -> ArrayMesh:
	var st := _begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	box(st, Vector3(0, 1.5, 0), Vector3(0.25, 3.0, 0.25), Color(0.9, 0.88, 0.82))
	box(st, Vector3(0, 1.1, 0.13), Vector3(0.26, 0.12, 0.02), DARK)
	box(st, Vector3(0, 2.1, -0.13), Vector3(0.26, 0.1, 0.02), DARK)
	blob(st, Vector3(0, 3.5, 0), Vector3(1.2, 1.6, 1.2), Color(0.55, 0.66, 0.3), rng)
	blob(st, Vector3(0.4, 2.9, 0.3), Vector3(0.8, 0.9, 0.8), Color(0.6, 0.7, 0.32), rng)
	return st.commit()

static func pine() -> ArrayMesh:
	var st := _begin()
	box(st, Vector3(0, 0.6, 0), Vector3(0.3, 1.2, 0.3), Color(0.38, 0.27, 0.18))
	var g := Color(0.16, 0.32, 0.24)
	cone(st, Vector3(0, 0.9, 0), 1.7, 2.2, g.darkened(0.05), 12)
	cone(st, Vector3(0, 1.9, 0), 1.4, 2.1, g, 12)
	cone(st, Vector3(0, 2.9, 0), 1.05, 1.9, g.lightened(0.05), 12)
	cone(st, Vector3(0, 3.8, 0), 0.7, 1.7, g.lightened(0.1), 12)
	return st.commit()

static func bush(seed := 2) -> ArrayMesh:
	var st := _begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	blob(st, Vector3(0, 0.45, 0), Vector3(0.8, 0.55, 0.8), Color(0.33, 0.5, 0.24), rng, 5, 3)
	return st.commit()

static func rock() -> ArrayMesh:
	var st := _begin()
	box(st, Vector3(0, 0.35, 0), Vector3(1.3, 0.7, 1.0), Color(0.5, 0.5, 0.48))
	box(st, Vector3(0.25, 0.75, 0.1), Vector3(0.7, 0.4, 0.6), Color(0.58, 0.58, 0.55))
	return st.commit()

static func house(roof: Color, big := false) -> ArrayMesh:
	var st := _begin()
	var w := 3.4 if big else 2.8
	var d := 2.4
	var h := 2.4 if big else 1.9
	box(st, Vector3(0, h * 0.5, 0), Vector3(w, h, d), Color(0.88, 0.82, 0.7))
	box(st, Vector3(0, 0.15, 0), Vector3(w + 0.1, 0.3, d + 0.1), Color(0.6, 0.56, 0.5))
	# half-timber beams
	for x in [-w * 0.5 + 0.05, 0.0, w * 0.5 - 0.05]:
		box(st, Vector3(x, h * 0.5, -d * 0.5 - 0.02), Vector3(0.12, h, 0.04), Color(0.33, 0.22, 0.14))
	box(st, Vector3(0, h * 0.6, -d * 0.5 - 0.02), Vector3(w, 0.1, 0.04), Color(0.33, 0.22, 0.14))
	box(st, Vector3(-0.6, h * 0.62, -d * 0.5 - 0.03), Vector3(0.4, 0.4, 0.04), Color(0.2, 0.26, 0.36))
	box(st, Vector3(0.7, 0.55, -d * 0.5 - 0.03), Vector3(0.55, 1.0, 0.04), Color(0.36, 0.25, 0.16))
	gable(st, Vector3(0, h, 0), w, d, 1.5, roof)
	box(st, Vector3(w * 0.25, h + 1.2, 0.4), Vector3(0.35, 0.9, 0.35), Color(0.7, 0.66, 0.6))
	return st.commit()

static func tower(col: Color) -> ArrayMesh:
	var st := _begin()
	box(st, Vector3(0, 3.0, 0), Vector3(2.6, 6.0, 2.6), Color(0.72, 0.68, 0.6))
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			box(st, Vector3(x, 6.4, z), Vector3(0.6, 0.8, 0.6), Color(0.72, 0.68, 0.6))
	box(st, Vector3(0, 7.6, 0), Vector3(0.12, 2.4, 0.12), DARK)
	box(st, Vector3(0.7, 8.3, 0), Vector3(1.3, 0.8, 0.06), col)
	return st.commit()

static func cart() -> ArrayMesh:
	var st := _begin()
	box(st, Vector3(0, 0.9, 0.3), Vector3(1.4, 0.5, 2.2), WOOD)
	box(st, Vector3(0, 1.45, 0.3), Vector3(1.3, 0.7, 2.0), Color(0.88, 0.84, 0.72))
	for x in [-0.75, 0.75]:
		for z in [-0.4, 1.0]:
			box(st, Vector3(x, 0.45, z), Vector3(0.12, 0.9, 0.9), DARK)
	box(st, Vector3(0, 1.0, -1.6), Vector3(0.5, 0.6, 1.4), HORSE)
	box(st, Vector3(0, 1.4, -2.3), Vector3(0.3, 0.4, 0.5), HORSE)
	for x in [-0.16, 0.16]:
		for z in [-1.2, -2.0]:
			box(st, Vector3(x, 0.4, z), Vector3(0.1, 0.8, 0.1), HORSE, Vector2(0, 1))
	box(st, Vector3(0.9, 1.9, 1.2), Vector3(0.08, 1.2, 0.08), WOOD)
	box(st, Vector3(1.2, 2.3, 1.2), Vector3(0.6, 0.4, 0.04), TEAM)
	return st.commit()

## a keep with four towers and square walls
static func castle(col: Color, seed := 1) -> ArrayMesh:
	var st := _begin()
	var stone := Color(0.74, 0.7, 0.62)
	var roof := Color(0.5, 0.25, 0.18)
	# walls with merlons
	for side in 4:
		var b := Basis(Vector3.UP, side * PI * 0.5)
		obox(st, b * Vector3(0, 1.6, 6.0), Vector3(12.0, 3.2, 1.0), b, stone)
		for q in 6:
			obox(st, b * Vector3(-5.0 + q * 2.0, 3.5, 6.2), Vector3(0.8, 0.6, 0.6), b, stone.darkened(0.06))
	for x in [-6.0, 6.0]:
		for z in [-6.0, 6.0]:
			box(st, Vector3(x, 2.6, z), Vector3(2.6, 5.2, 2.6), stone.darkened(0.04))
			cone(st, Vector3(x, 5.2, z), 1.9, 2.6, roof, 8)
	# the keep
	box(st, Vector3(0, 4.0, 0), Vector3(5.0, 8.0, 5.0), stone.lightened(0.04))
	for q in 4:
		var b2 := Basis(Vector3.UP, q * PI * 0.5)
		obox(st, b2 * Vector3(0, 8.4, 2.3), Vector3(4.8, 0.8, 0.5), b2, stone)
	box(st, Vector3(0, 9.8, 0), Vector3(0.12, 2.8, 0.12), DARK)
	box(st, Vector3(0.8, 10.6, 0), Vector3(1.5, 0.9, 0.06), col)
	# gate
	box(st, Vector3(0, 1.1, 6.55), Vector3(2.0, 2.2, 0.2), WOOD.darkened(0.2))
	return st.commit()

static func cathedral() -> ArrayMesh:
	var st := _begin()
	var w := Color(0.86, 0.82, 0.74)
	box(st, Vector3(0, 2.5, 0), Vector3(4.0, 5.0, 9.0), w)
	gable(st, Vector3(0, 5.0, 0), 9.0, 4.0, 2.6, Color(0.45, 0.44, 0.48))
	box(st, Vector3(0, 5.0, -5.0), Vector3(3.0, 10.0, 3.0), w.darkened(0.04))
	cone(st, Vector3(0, 10.0, -5.0), 2.2, 4.5, Color(0.45, 0.44, 0.48), 8)
	box(st, Vector3(0, 2.2, 4.55), Vector3(1.6, 3.0, 0.1), DARK)
	box(st, Vector3(0, 4.0, 4.55), Vector3(1.2, 1.2, 0.1), Color(0.3, 0.4, 0.6))
	return st.commit()

static func flag() -> ArrayMesh:
	var st := _begin()
	box(st, Vector3(0, 3.0, 0), Vector3(0.1, 6.0, 0.1), WOOD)
	box(st, Vector3(0.75, 5.3, 0), Vector3(1.4, 1.1, 0.06), TEAM)
	box(st, Vector3(0, 6.05, 0), Vector3(0.22, 0.22, 0.22), GOLD)
	return st.commit()

static func arrow() -> ArrayMesh:
	var st := _begin()
	box(st, Vector3(0, 0, 0), Vector3(0.05, 0.05, 0.9), Color(0.3, 0.22, 0.14))
	return st.commit()
