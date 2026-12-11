class_name MeshKit
extends RefCounted
## Low-poly models built from boxes (no imported assets): soldiers, horses, trees, houses.
## Soldiers face -Z. Magenta = team colour, cyan = team accent (stripes, plumes), both shaded like
## any other colour (the shader keeps the shade); UV.x = 1 weapon arm, UV.y = 1 legs (soldier.gdshader).

const TEAM := Color(1, 0, 1)
const ACCENT := Color(0, 1, 1)
const CLOTH := Color(0.55, 0.5, 0.42)
const BOOT := Color(0.24, 0.17, 0.12)
const MAIL := Color(0.5, 0.52, 0.55)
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
		var cc := Color(col.r * shade, col.g * shade, col.b * shade)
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

static func material(ink := true, width := 0.06, flutter := 0.0, two_sided := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/solid_2s.gdshader" if two_sided else "res://shaders/solid.gdshader")
	m.set_shader_parameter("flutter", flutter)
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

## team colours into a mesh that carries the magenta / cyan markers (map figures, banners)
static func tint(src: ArrayMesh, team: Color, accent := Color(0.92, 0.86, 0.7)) -> ArrayMesh:
	var arr := src.surface_get_arrays(0)
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	for k in cols.size():
		var c := cols[k]
		if c.a < 0.75:
			continue
		if c.a < 0.9:
			# a horse's hide left to the shader: here a plain bay
			var coat := Color(0.36, 0.2, 0.11) if c.g < 0.25 else Color(0.1, 0.07, 0.05) if c.g < 0.75 else Color(0.36, 0.2, 0.11)
			cols[k] = Color(coat.r * c.r, coat.g * c.r, coat.b * c.r)
			continue
		if c.r > 0.5 and c.g < 0.1 and c.b > 0.5:
			cols[k] = Color(team.r * c.r, team.g * c.r, team.b * c.r)
		elif c.r < 0.1 and c.g > 0.5 and c.b > 0.5:
			cols[k] = Color(accent.r * c.g, accent.g * c.g, accent.b * c.g)
		elif c.r > 0.6 and c.g > 0.6 and c.b < 0.1:
			cols[k] = Color(0.26, 0.17, 0.1)
		elif c.r > 0.6 and c.g > 0.35 and c.g < 0.65 and c.b < 0.1:
			cols[k] = Color(0.3, 0.2, 0.12)
	arr[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## box tilted about x (forward lean, sloped parts)
static func xbox(st: SurfaceTool, c: Vector3, s: Vector3, ang: float, col: Color, uvf := Vector2.ZERO) -> void:
	_obox_uv(st, c, s, Basis(Vector3.RIGHT, ang), col, uvf)

static func _obox_uv(st: SurfaceTool, c: Vector3, s: Vector3, b: Basis, col: Color, uvf: Vector2) -> void:
	var tmp := SurfaceTool.new()
	tmp.begin(Mesh.PRIMITIVE_TRIANGLES)
	box(tmp, Vector3.ZERO, s, col)
	var arr := tmp.commit().surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	for k in vs.size():
		st.set_color(cs[k])
		st.set_uv(uvf)
		st.set_normal(b * ns[k])
		st.add_vertex(c + b * vs[k])

## helmets of the age: open sallet, kettle hat, barbute, leather cap, closed great helm
static func _helmet(st: SurfaceTool, kind: String, y: float, z := 0.0) -> void:
	match kind:
		"kettle":
			box(st, Vector3(0, y + 0.1, z), Vector3(0.3, 0.14, 0.3), STEEL)
			box(st, Vector3(0, y + 0.03, z), Vector3(0.5, 0.03, 0.5), STEEL.darkened(0.1))
		"sallet":
			box(st, Vector3(0, y + 0.1, z), Vector3(0.3, 0.16, 0.32), STEEL)
			xbox(st, Vector3(0, y + 0.0, z + 0.2), Vector3(0.28, 0.04, 0.18), -0.5, STEEL.darkened(0.08))
		"barbute":
			box(st, Vector3(0, y + 0.02, z + 0.01), Vector3(0.3, 0.32, 0.3), STEEL)
			box(st, Vector3(0, y - 0.02, z - 0.155), Vector3(0.07, 0.18, 0.02), DARK)
		"cap":
			box(st, Vector3(0, y + 0.08, z), Vector3(0.29, 0.12, 0.29), LEATHER)
		"great":
			box(st, Vector3(0, y + 0.0, z), Vector3(0.32, 0.36, 0.32), STEEL.lightened(0.05))
			box(st, Vector3(0, y + 0.02, z - 0.165), Vector3(0.24, 0.03, 0.02), DARK)
			box(st, Vector3(0, y + 0.26, z + 0.02), Vector3(0.05, 0.16, 0.22), ACCENT)
		"hood":
			box(st, Vector3(0, y + 0.05, z + 0.02), Vector3(0.31, 0.24, 0.31), Color(0.32, 0.36, 0.22))
		_:
			box(st, Vector3(0, y + 0.08, z), Vector3(0.29, 0.12, 0.29), STEEL)

## a man on foot: hose and boots, tabard over mail, belt, shoulders, head and helmet, left arm
static func _foot(st: SurfaceTool, helmet := "kettle", armour := MAIL, heavy := false) -> void:
	var legs := Vector2(0, 1)
	for sx in [-0.11, 0.11]:
		box(st, Vector3(sx, 0.5, 0), Vector3(0.15, 0.62, 0.17), DARK, legs)
		box(st, Vector3(sx, 0.12, -0.03), Vector3(0.16, 0.24, 0.26), BOOT, legs)
	# mail shirt showing at the hips, tabard in the team colour with the accent stripe
	box(st, Vector3(0, 0.86, 0), Vector3(0.46, 0.18, 0.28), armour)
	box(st, Vector3(0, 1.17, 0), Vector3(0.48, 0.52, 0.3), TEAM)
	box(st, Vector3(0, 0.83, -0.005), Vector3(0.5, 0.22, 0.3), TEAM)
	box(st, Vector3(0, 1.1, -0.155), Vector3(0.12, 0.62, 0.02), ACCENT)
	box(st, Vector3(0, 0.95, 0), Vector3(0.5, 0.07, 0.32), LEATHER)
	box(st, Vector3(0.12, 0.93, -0.17), Vector3(0.08, 0.08, 0.03), GOLD)
	if heavy:
		box(st, Vector3(0, 1.22, -0.13), Vector3(0.42, 0.42, 0.08), STEEL)
	# shoulders and neck
	for sx in [-0.27, 0.27]:
		box(st, Vector3(sx, 1.4, 0), Vector3(0.18, 0.12, 0.26), STEEL if heavy else armour)
	box(st, Vector3(0, 1.48, 0), Vector3(0.14, 0.08, 0.14), SKIN)
	box(st, Vector3(0, 1.62, 0), Vector3(0.24, 0.26, 0.25), SKIN)
	box(st, Vector3(0, 1.58, -0.13), Vector3(0.06, 0.06, 0.03), SKIN.darkened(0.15))
	_helmet(st, helmet, 1.72)
	# left (shield) arm
	box(st, Vector3(-0.32, 1.2, -0.03), Vector3(0.13, 0.4, 0.15), armour)
	box(st, Vector3(-0.33, 0.97, -0.1), Vector3(0.11, 0.12, 0.12), SKIN)

## the right arm, which thrusts (UV.x = 1)
static func _arm(st: SurfaceTool, fwd := 0.12) -> void:
	var arm := Vector2(1, 0)
	box(st, Vector3(0.32, 1.22, -0.04), Vector3(0.13, 0.36, 0.15), MAIL, arm)
	box(st, Vector3(0.33, 1.03, -fwd), Vector3(0.12, 0.2, 0.14), TEAM, arm)
	box(st, Vector3(0.33, 0.97, -fwd - 0.08), Vector3(0.1, 0.1, 0.1), SKIN, arm)

## heater shield with the team field, an accent band and a steel rim
static func _shield(st: SurfaceTool, c: Vector3, h := 0.66, w := 0.5) -> void:
	box(st, c, Vector3(0.06, h, w), TEAM)
	box(st, c + Vector3(-0.035, 0, 0), Vector3(0.02, h * 0.95, w * 0.28), ACCENT)
	box(st, c + Vector3(0, -h * 0.5 - 0.06, 0), Vector3(0.06, 0.14, w * 0.5), TEAM)
	box(st, c + Vector3(0.0, h * 0.5, 0), Vector3(0.07, 0.03, w + 0.02), STEEL.darkened(0.1))
	box(st, c + Vector3(-0.045, h * 0.1, 0), Vector3(0.03, 0.08, 0.08), STEEL)

static func _horse(st: SurfaceTool, hc: Color, barded: bool) -> void:
	var legs := Vector2(0, 1)
	var hoof := Color(0.15, 0.12, 0.1)
	for lx in [-0.19, 0.19]:
		for lz in [-0.6, 0.62]:
			box(st, Vector3(lx, 0.72, lz), Vector3(0.16, 0.34, 0.2), hc, legs)
			box(st, Vector3(lx, 0.36, lz), Vector3(0.11, 0.46, 0.12), hc.darkened(0.08), legs)
			box(st, Vector3(lx, 0.07, lz - 0.01), Vector3(0.13, 0.1, 0.15), hoof, legs)
	# barrel, chest and rump
	box(st, Vector3(0, 1.17, 0), Vector3(0.54, 0.56, 1.25), hc)
	box(st, Vector3(0, 1.14, -0.62), Vector3(0.5, 0.5, 0.3), hc.lightened(0.03))
	box(st, Vector3(0, 1.2, 0.6), Vector3(0.52, 0.52, 0.36), hc.darkened(0.03))
	# neck, head, ears, mane, tail
	xbox(st, Vector3(0, 1.62, -0.88), Vector3(0.26, 0.66, 0.34), -0.55, hc)
	xbox(st, Vector3(0, 1.9, -1.14), Vector3(0.22, 0.24, 0.52), -0.7, hc)
	xbox(st, Vector3(0, 1.74, -1.31), Vector3(0.17, 0.15, 0.14), -0.7, hc.darkened(0.25))
	for ex in [-0.07, 0.07]:
		box(st, Vector3(ex, 2.13, -1.0), Vector3(0.05, 0.12, 0.05), hc.darkened(0.1))
	xbox(st, Vector3(0, 1.74, -0.76), Vector3(0.06, 0.6, 0.12), -0.55, DARK)
	xbox(st, Vector3(0, 1.05, 0.88), Vector3(0.1, 0.66, 0.12), -0.35, DARK)
	# saddle and harness
	box(st, Vector3(0, 1.48, 0.0), Vector3(0.58, 0.08, 0.6), LEATHER)
	box(st, Vector3(0, 1.56, 0.26), Vector3(0.4, 0.14, 0.08), LEATHER.darkened(0.2))
	xbox(st, Vector3(0, 1.95, -1.05), Vector3(0.24, 0.04, 0.3), -0.7, LEATHER.darkened(0.3))
	if barded:
		# caparison in the team colour down to the knees, accent hem, steel chanfron
		box(st, Vector3(0, 1.1, 0.02), Vector3(0.62, 0.54, 1.56), TEAM)
		box(st, Vector3(0, 0.84, 0.02), Vector3(0.64, 0.05, 1.58), ACCENT)
		xbox(st, Vector3(0, 1.62, -0.88), Vector3(0.3, 0.6, 0.38), -0.55, TEAM)
		xbox(st, Vector3(0, 1.93, -1.15), Vector3(0.24, 0.1, 0.46), -0.7, STEEL)
	else:
		box(st, Vector3(0, 1.42, 0.02), Vector3(0.6, 0.12, 0.9), TEAM)

## rider seated on the saddle
static func _rider(st: SurfaceTool, helmet: String, body: Color, heavy: bool) -> void:
	var y := 0.55
	for sx in [-0.27, 0.27]:
		box(st, Vector3(sx, 1.44, -0.08), Vector3(0.14, 0.18, 0.44), DARK)
		box(st, Vector3(sx, 1.15, -0.25), Vector3(0.13, 0.42, 0.15), BOOT)
	box(st, Vector3(0, 1.62 + y * 0.6, 0.02), Vector3(0.46, 0.5, 0.3), body)
	box(st, Vector3(0, 1.62 + y * 0.6 - 0.02, -0.155), Vector3(0.11, 0.48, 0.02), ACCENT)
	box(st, Vector3(0, 1.62, 0.02), Vector3(0.5, 0.18, 0.34), body)
	box(st, Vector3(0, 1.72, 0.02), Vector3(0.5, 0.06, 0.34), LEATHER)
	for sx in [-0.26, 0.26]:
		box(st, Vector3(sx, 2.18, 0.02), Vector3(0.17, 0.11, 0.26), STEEL if heavy else MAIL)
	box(st, Vector3(0, 2.36, 0.02), Vector3(0.24, 0.26, 0.25), SKIN)
	_helmet(st, helmet, 2.46, 0.02)
	box(st, Vector3(-0.31, 1.97, -0.06), Vector3(0.13, 0.42, 0.15), MAIL)

static func soldier(kind: String) -> ArrayMesh:
	return Figures.soldier(kind)

## the older block soldiers (kept for reference and for very weak phones)
static func soldier_blocks(kind: String) -> ArrayMesh:
	var st := _begin()
	var arm := Vector2(1, 0)
	match kind:
		"sword":
			_foot(st, "sallet", MAIL, true)
			_arm(st)
			box(st, Vector3(0.34, 0.97, -0.3), Vector3(0.05, 0.05, 0.12), DARK, arm)
			box(st, Vector3(0.34, 0.97, -0.36), Vector3(0.22, 0.04, 0.04), STEEL, arm)
			box(st, Vector3(0.34, 1.0, -0.75), Vector3(0.05, 0.03, 0.78), STEEL.lightened(0.1), arm)
			_shield(st, Vector3(-0.44, 1.12, -0.14))
		"spear":
			_foot(st, "kettle")
			_arm(st, 0.1)
			box(st, Vector3(0.34, 1.0, -0.4), Vector3(0.05, 0.05, 2.5), WOOD, arm)
			box(st, Vector3(0.34, 1.0, -1.74), Vector3(0.03, 0.09, 0.26), STEEL.lightened(0.1), arm)
			_shield(st, Vector3(-0.44, 1.12, -0.12), 0.6, 0.46)
		"militia":
			_foot(st, "cap", CLOTH)
			_arm(st, 0.1)
			box(st, Vector3(0.34, 1.0, -0.3), Vector3(0.05, 0.05, 2.0), WOOD, arm)
			xbox(st, Vector3(0.34, 1.04, -1.38), Vector3(0.03, 0.18, 0.24), 0.3, STEEL, arm)
		"halberd":
			_foot(st, "barbute", MAIL, true)
			_arm(st, 0.08)
			box(st, Vector3(0.3, 1.5, -0.55), Vector3(0.05, 2.4, 0.05), WOOD, arm)
			box(st, Vector3(0.3, 2.5, -0.68), Vector3(0.03, 0.34, 0.24), STEEL, arm)
			box(st, Vector3(0.3, 2.48, -0.45), Vector3(0.03, 0.12, 0.18), STEEL, arm)
			box(st, Vector3(0.3, 2.86, -0.55), Vector3(0.03, 0.36, 0.04), STEEL.lightened(0.1), arm)
		"xbow":
			_foot(st, "kettle")
			_arm(st, 0.16)
			box(st, Vector3(0.12, 1.24, -0.42), Vector3(0.08, 0.08, 0.72), WOOD, arm)
			box(st, Vector3(0.12, 1.24, -0.76), Vector3(0.7, 0.04, 0.05), DARK, arm)
			box(st, Vector3(0.12, 1.2, -0.82), Vector3(0.1, 0.1, 0.03), STEEL, arm)
			# the big pavise slung on the back
			box(st, Vector3(0, 1.15, 0.24), Vector3(0.62, 1.05, 0.05), TEAM)
			box(st, Vector3(0, 1.15, 0.27), Vector3(0.16, 0.95, 0.02), ACCENT)
		"pike":
			_foot(st, "barbute", MAIL, true)
			_arm(st, 0.1)
			box(st, Vector3(0.24, 1.32, -1.55), Vector3(0.05, 0.05, 4.4), WOOD, arm)
			box(st, Vector3(0.24, 1.32, -3.8), Vector3(0.04, 0.04, 0.22), STEEL.lightened(0.1), arm)
			box(st, Vector3(-0.3, 1.24, -0.22), Vector3(0.11, 0.12, 0.2), SKIN)
		"archer":
			_foot(st, "hood", Color(0.42, 0.38, 0.3))
			_arm(st, 0.1)
			# the longbow held in the left hand, a quiver on the back
			box(st, Vector3(-0.38, 1.25, -0.28), Vector3(0.04, 0.9, 0.05), WOOD)
			xbox(st, Vector3(-0.38, 1.86, -0.24), Vector3(0.04, 0.4, 0.05), 0.35, WOOD)
			xbox(st, Vector3(-0.38, 0.65, -0.24), Vector3(0.04, 0.4, 0.05), -0.35, WOOD)
			box(st, Vector3(-0.38, 1.25, -0.16), Vector3(0.01, 1.6, 0.01), Color(0.9, 0.88, 0.8))
			xbox(st, Vector3(0.12, 1.3, 0.2), Vector3(0.14, 0.5, 0.12), 0.25, LEATHER)
			xbox(st, Vector3(0.12, 1.6, 0.26), Vector3(0.12, 0.12, 0.08), 0.25, Color(0.9, 0.88, 0.8))
		"cav", "knight", "captain":
			var hc := HORSE
			if kind == "knight":
				hc = Color(0.3, 0.29, 0.28)
			elif kind == "captain":
				hc = Color(0.88, 0.86, 0.82)
			_horse(st, hc, kind != "cav")
			_rider(st, "great" if kind == "knight" else ("sallet" if kind == "cav" else "great"), TEAM if kind != "captain" else GOLD, kind != "cav")
			box(st, Vector3(0.31, 1.97, -0.1), Vector3(0.13, 0.42, 0.15), MAIL, arm)
			if kind == "knight":
				box(st, Vector3(0.33, 2.0, -1.3), Vector3(0.07, 0.07, 3.2), WOOD.lightened(0.1), arm)
				box(st, Vector3(0.33, 2.0, -0.35), Vector3(0.14, 0.14, 0.18), STEEL, arm)
				box(st, Vector3(0.33, 2.0, -2.94), Vector3(0.05, 0.05, 0.16), STEEL, arm)
				_shield(st, Vector3(-0.42, 2.0, -0.05), 0.55, 0.42)
			elif kind == "cav":
				box(st, Vector3(0.33, 2.05, -0.85), Vector3(0.05, 0.05, 2.5), WOOD, arm)
				box(st, Vector3(0.33, 2.05, -2.15), Vector3(0.03, 0.08, 0.22), STEEL, arm)
				box(st, Vector3(0.33, 2.12, -1.85), Vector3(0.02, 0.22, 0.36), TEAM, arm)
			else:
				box(st, Vector3(0.34, 1.95, -0.6), Vector3(0.05, 0.04, 0.85), STEEL.lightened(0.1), arm)
				box(st, Vector3(0.34, 1.95, -0.2), Vector3(0.2, 0.04, 0.04), GOLD, arm)
				box(st, Vector3(0, 2.15, 0.2), Vector3(0.52, 0.8, 0.06), Color(0.68, 0.1, 0.09))
				box(st, Vector3(0, 2.86, 0.04), Vector3(0.06, 0.26, 0.24), Color(0.85, 0.14, 0.1))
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

static func _wheel(st: SurfaceTool, c: Vector3, r: float) -> void:
	# an eight-spoked wheel: rim as an octagon of boards, a hub, two crossed spokes
	for k in 8:
		var t := TAU * k / 8.0
		obox(st, c + Vector3(0, sin(t) * r, cos(t) * r), Vector3(0.1, 0.12, r * 0.8), Basis(Vector3.RIGHT, -t - PI * 0.5), WOOD.darkened(0.15))
	box(st, c, Vector3(0.18, 0.2, 0.2), DARK)
	obox(st, c, Vector3(0.06, r * 1.9, 0.06), Basis(Vector3.RIGHT, 0.4), WOOD)
	obox(st, c, Vector3(0.06, r * 1.9, 0.06), Basis(Vector3.RIGHT, 0.4 + PI * 0.5), WOOD)

static func cart() -> ArrayMesh:
	var st := _begin()
	# bed, side boards, an arched canvas cover over hoops
	box(st, Vector3(0, 0.95, 0.4), Vector3(1.4, 0.16, 2.4), WOOD)
	for x in [-0.68, 0.68]:
		box(st, Vector3(x, 1.2, 0.4), Vector3(0.06, 0.4, 2.4), WOOD.lightened(0.05))
	var canvas := Color(0.88, 0.84, 0.72)
	for k in 5:
		var t := PI * (0.1 + 0.8 * k / 4.0)
		obox(st, Vector3(cos(t) * 0.66, 1.4 + sin(t) * 0.62, 0.45), Vector3(0.48, 0.07, 2.2), Basis(Vector3.FORWARD, t - PI * 0.5), canvas.darkened(0.04 * k))
	box(st, Vector3(0, 1.75, 1.58), Vector3(1.2, 0.6, 0.04), canvas.darkened(0.1))
	box(st, Vector3(0, 1.3, 0.9), Vector3(0.6, 0.4, 0.5), Color(0.55, 0.4, 0.25))
	for x in [-0.78, 0.78]:
		for z in [-0.45, 1.25]:
			_wheel(st, Vector3(x, 0.5, z), 0.48)
	box(st, Vector3(0, 0.5, -0.45), Vector3(1.6, 0.08, 0.08), DARK)
	box(st, Vector3(0, 0.5, 1.25), Vector3(1.6, 0.08, 0.08), DARK)
	# shafts and a mule
	for x in [-0.35, 0.35]:
		box(st, Vector3(x, 0.9, -1.4), Vector3(0.06, 0.06, 1.6), WOOD)
	var legs := Vector2(0, 1)
	var mule := Color(0.4, 0.33, 0.27)
	for x in [-0.15, 0.15]:
		for z in [-1.4, -2.2]:
			box(st, Vector3(x, 0.42, z), Vector3(0.11, 0.84, 0.12), mule, legs)
	box(st, Vector3(0, 1.0, -1.8), Vector3(0.44, 0.44, 1.1), mule)
	obox(st, Vector3(0, 1.32, -2.42), Vector3(0.2, 0.5, 0.26), Basis(Vector3.RIGHT, -0.6), mule)
	obox(st, Vector3(0, 1.48, -2.68), Vector3(0.18, 0.2, 0.42), Basis(Vector3.RIGHT, -0.7), mule.darkened(0.1))
	for x in [-0.06, 0.06]:
		box(st, Vector3(x, 1.78, -2.5), Vector3(0.05, 0.28, 0.06), mule.darkened(0.15))
	box(st, Vector3(0.9, 1.9, 1.4), Vector3(0.08, 1.4, 0.08), WOOD)
	box(st, Vector3(1.25, 2.3, 1.4), Vector3(0.7, 0.45, 0.04), TEAM)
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

static func haystack() -> ArrayMesh:
	var st := _begin()
	box(st, Vector3(0, 0.45, 0), Vector3(1.9, 0.9, 1.9), Color(0.8, 0.68, 0.36))
	cone(st, Vector3(0, 0.9, 0), 1.35, 1.2, Color(0.84, 0.72, 0.4), 8)
	return st.commit()

## a standard: pole with a gilt finial, a crossbar and a swallow-tailed banner with an accent band
static func flag() -> ArrayMesh:
	var st := _begin()
	box(st, Vector3(0, 3.0, 0), Vector3(0.1, 6.0, 0.1), WOOD)
	box(st, Vector3(0.75, 5.75, 0), Vector3(1.6, 0.06, 0.06), WOOD.darkened(0.1))
	box(st, Vector3(0.75, 5.1, 0), Vector3(1.4, 1.2, 0.05), TEAM)
	box(st, Vector3(0.75, 5.1, 0.005), Vector3(1.4, 0.24, 0.05), ACCENT)
	box(st, Vector3(0.34, 4.25, 0), Vector3(0.58, 0.5, 0.05), TEAM)
	box(st, Vector3(1.16, 4.25, 0), Vector3(0.58, 0.5, 0.05), TEAM)
	box(st, Vector3(0, 6.1, 0), Vector3(0.24, 0.24, 0.24), GOLD)
	box(st, Vector3(0, 6.35, 0), Vector3(0.08, 0.3, 0.08), GOLD)
	return st.commit()

static func arrow() -> ArrayMesh:
	var st := _begin()
	box(st, Vector3(0, 0, 0), Vector3(0.05, 0.05, 0.9), Color(0.3, 0.22, 0.14))
	return st.commit()
