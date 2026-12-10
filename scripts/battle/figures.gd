class_name Figures
extends RefCounted
## People and animals with rounded shapes (tapered prisms, ellipsoids, turned helmets) for the
## soldier shader. Faces -Z, about 1.8 tall. Markers the shader recolours per man: magenta = team,
## cyan = team accent, skin tone, yellow = hair, orange = beard (some men have none).
## UV.x = 1 on the weapon arm (thrust), UV.y = 1 on legs (walk swing).

const TEAM := Color(1, 0, 1)
const ACCENT := Color(0, 1, 1)
const SKIN := Color(0.86, 0.68, 0.52)
const HAIR := Color(1, 1, 0)
const BEARD := Color(1, 0.5, 0)
const STEEL := Color(0.60, 0.63, 0.70)
const MAIL := Color(0.52, 0.54, 0.57)
const DARK := Color(0.22, 0.2, 0.19)
const HOSE := Color(0.48, 0.39, 0.29)
const BOOT := Color(0.36, 0.24, 0.15)
const LEATHER := Color(0.42, 0.3, 0.2)
const WOOD := Color(0.48, 0.33, 0.2)
const GOLD := Color(0.92, 0.75, 0.3)
const CLOTH := Color(0.55, 0.5, 0.42)
const ARM := Vector2(1, 0)
static var lo := false   # lightest quality: fewer sides on every rounded part
static var fine := 1    # 2 or 3 for portraits: rounder, seen from close
# heads are modelled life-size and swelled around the neck, so faces and helmets read from afar
static var swell := 1.0
static var swell_at := Vector3.ZERO
const LEG := Vector2(0, 1)

static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func _v(st: SurfaceTool, p: Vector3, n: Vector3, col: Color, uv: Vector2) -> void:
	if swell != 1.0:
		p = swell_at + (p - swell_at) * swell
	st.set_color(col)
	st.set_uv(uv)
	st.set_normal(n)
	st.add_vertex(p)

## a triangle wound so that it faces along the given normals
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, col: Color, uv: Vector2) -> void:
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		_v(st, a, na, col, uv); _v(st, c, nc, col, uv); _v(st, b, nb, col, uv)
	else:
		_v(st, a, na, col, uv); _v(st, b, nb, col, uv); _v(st, c, nc, col, uv)

static func _frame(axis: Vector3) -> Array:
	var side := axis.cross(Vector3.FORWARD if absf(axis.normalized().z) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(axis).normalized()
	return [side, up]

## a tapered prism from a to b with elliptical ends (rx, rz) — limbs, torsos, necks, horse bodies
static func prism(st: SurfaceTool, a: Vector3, b: Vector3, ra: Vector2, rb: Vector2, seg: int, col: Color, uv := Vector2.ZERO, caps := true, col_b := Color(-1, 0, 0)) -> void:
	if lo:
		seg = maxi(4, seg - 2)
		caps = caps and seg > 4
	if seg > 4:
		seg *= fine
	var axis := (b - a).normalized()
	var f := _frame(axis)
	var sx: Vector3 = f[0]
	var sz: Vector3 = f[1]
	var cb := col if col_b.r < 0.0 else col_b
	for i in seg:
		var t0 := TAU * float(i) / seg
		var t1 := TAU * float(i + 1) / seg
		var d0 := sx * cos(t0) * ra.x + sz * sin(t0) * ra.y
		var d1 := sx * cos(t1) * ra.x + sz * sin(t1) * ra.y
		var e0 := sx * cos(t0) * rb.x + sz * sin(t0) * rb.y
		var e1 := sx * cos(t1) * rb.x + sz * sin(t1) * rb.y
		var n0 := (sx * cos(t0) / maxf(ra.x, 0.001) + sz * sin(t0) / maxf(ra.y, 0.001)).normalized()
		var n1 := (sx * cos(t1) / maxf(ra.x, 0.001) + sz * sin(t1) / maxf(ra.y, 0.001)).normalized()
		_tri(st, a + d0, a + d1, b + e1, n0, n1, n1, col, uv)
		_tri(st, a + d0, b + e1, b + e0, n0, n1, n0, cb, uv)
		if caps:
			_tri(st, a, a + d1, a + d0, -axis, -axis, -axis, col, uv)
			_tri(st, b, b + e0, b + e1, axis, axis, axis, cb, uv)

static func ellipsoid(st: SurfaceTool, c: Vector3, r: Vector3, col: Color, uv := Vector2.ZERO, seg := 8, rings := 5) -> void:
	if lo:
		seg = maxi(4, seg - 3)
		rings = maxi(3, rings - 2)
	seg *= fine
	rings *= fine
	var pts: Array = []
	var ns: Array = []
	for j in rings + 1:
		var phi := PI * float(j) / rings
		var row: Array = []
		var nrow: Array = []
		for i in seg:
			var th := TAU * float(i) / seg
			var u := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			row.append(c + Vector3(u.x * r.x, u.y * r.y, u.z * r.z))
			nrow.append(Vector3(u.x / r.x, u.y / r.y, u.z / r.z).normalized())
		pts.append(row)
		ns.append(nrow)
	for j in rings:
		for i in seg:
			var i2 := (i + 1) % seg
			if j > 0:
				_tri(st, pts[j][i], pts[j][i2], pts[j + 1][i], ns[j][i], ns[j][i2], ns[j + 1][i], col, uv)
			if j < rings - 1:
				_tri(st, pts[j][i2], pts[j + 1][i2], pts[j + 1][i], ns[j][i2], ns[j + 1][i2], ns[j + 1][i], col, uv)

## a turned shape from a profile of (radius, height) pairs (helmets, hats, bucklers)
static func lathe(st: SurfaceTool, c: Vector3, prof: Array, seg: int, col: Color, uv := Vector2.ZERO, sq := 1.0) -> void:
	if lo:
		seg = maxi(5, seg - 4)
	seg *= fine
	for j in prof.size() - 1:
		var p0: Vector2 = prof[j]
		var p1: Vector2 = prof[j + 1]
		for i in seg:
			var t0 := TAU * float(i) / seg
			var t1 := TAU * float(i + 1) / seg
			var a := c + Vector3(cos(t0) * p0.x, p0.y, sin(t0) * p0.x * sq)
			var b := c + Vector3(cos(t1) * p0.x, p0.y, sin(t1) * p0.x * sq)
			var cc := c + Vector3(cos(t1) * p1.x, p1.y, sin(t1) * p1.x * sq)
			var d := c + Vector3(cos(t0) * p1.x, p1.y, sin(t0) * p1.x * sq)
			var slope := Vector2(p1.y - p0.y, -(p1.x - p0.x)).normalized()
			var n0 := Vector3(cos(t0) * slope.x, slope.y, sin(t0) * slope.x).normalized()
			var n1 := Vector3(cos(t1) * slope.x, slope.y, sin(t1) * slope.x).normalized()
			if n0.length() < 0.5:
				n0 = Vector3.UP
				n1 = Vector3.UP
			_tri(st, a, b, cc, n0, n1, n1, col, uv)
			_tri(st, a, cc, d, n0, n1, n0, col, uv)

static func box(st: SurfaceTool, c: Vector3, s: Vector3, col: Color, uv := Vector2.ZERO, b := Basis.IDENTITY) -> void:
	var h := s * 0.5
	var faces := [[Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 1, 0)], [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)], [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)], [Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)]]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var w: Vector3 = f[2]
		var o := Vector3(n.x * h.x, n.y * h.y, n.z * h.z)
		var uu := Vector3(u.x * h.x, u.y * h.y, u.z * h.z)
		var ww := Vector3(w.x * h.x, w.y * h.y, w.z * h.z)
		var p := [o - uu - ww, o + uu - ww, o + uu + ww, o - uu + ww]
		var nn: Vector3 = b * n
		for k in 4:
			p[k] = c + b * (p[k] as Vector3)
		_tri(st, p[0], p[1], p[2], nn, nn, nn, col, uv)
		_tri(st, p[0], p[2], p[3], nn, nn, nn, col, uv)

# ---------------------------------------------------------------- the body

## head with a face: nose, brows, eyes, ears, hair under the helmet, maybe a beard
static func head(st: SurfaceTool, c: Vector3, bare := false) -> void:
	ellipsoid(st, c, Vector3(0.105, 0.13, 0.115), SKIN, Vector2.ZERO, 8, 5)
	box(st, c + Vector3(0, -0.01, -0.115), Vector3(0.035, 0.05, 0.04), SKIN.darkened(0.08))
	for sx in [-0.04, 0.04]:
		box(st, c + Vector3(sx, 0.025, -0.104), Vector3(0.026, 0.016, 0.01), Color(0.1, 0.08, 0.07))
		box(st, c + Vector3(sx, 0.05, -0.104), Vector3(0.04, 0.012, 0.012), HAIR)
		ellipsoid(st, c + Vector3(sx * 2.6, 0.0, 0.0), Vector3(0.018, 0.035, 0.025), SKIN.darkened(0.05), Vector2.ZERO, 5, 3)
	# hair: a cap at the back and top (shows under hats and hoods)
	ellipsoid(st, c + Vector3(0, 0.035, 0.018), Vector3(0.112, 0.11 if bare else 0.1, 0.12), HAIR, Vector2.ZERO, 8, 4)
	# beard (the shader removes it from about half the men)
	if not beardless:
		ellipsoid(st, c + Vector3(0, -0.075, -0.05), Vector3(0.085, 0.07, 0.07), BEARD, Vector2.ZERO, 7, 4)

static func helmet(st: SurfaceTool, kind: String, c: Vector3) -> void:
	match kind:
		"kettle":
			lathe(st, c, [Vector2(0.24, 0.0), Vector2(0.24, 0.015), Vector2(0.125, 0.03), Vector2(0.12, 0.1), Vector2(0.08, 0.16), Vector2(0.0, 0.18)], 10, STEEL)
		"sallet":
			lathe(st, c + Vector3(0, 0, 0.02), [Vector2(0.15, -0.06), Vector2(0.13, 0.04), Vector2(0.1, 0.12), Vector2(0.0, 0.16)], 10, STEEL, Vector2.ZERO, 1.25)
		"barbute":
			lathe(st, c + Vector3(0, -0.12, 0), [Vector2(0.125, 0.0), Vector2(0.135, 0.12), Vector2(0.125, 0.2), Vector2(0.08, 0.27), Vector2(0.0, 0.29)], 10, STEEL)
			box(st, c + Vector3(0, -0.04, -0.13), Vector3(0.04, 0.12, 0.02), Color(0.1, 0.09, 0.09))
			box(st, c + Vector3(0, 0.03, -0.13), Vector3(0.14, 0.03, 0.02), Color(0.1, 0.09, 0.09))
		"great":
			lathe(st, c + Vector3(0, -0.14, 0), [Vector2(0.135, 0.0), Vector2(0.14, 0.2), Vector2(0.12, 0.27), Vector2(0.0, 0.31)], 10, STEEL.lightened(0.06))
			box(st, c + Vector3(0, 0.02, -0.14), Vector3(0.18, 0.025, 0.02), Color(0.1, 0.09, 0.09))
			ellipsoid(st, c + Vector3(0, 0.25, 0.03), Vector3(0.04, 0.12, 0.1), ACCENT, Vector2.ZERO, 6, 3)
		"cap":
			lathe(st, c, [Vector2(0.125, 0.0), Vector2(0.12, 0.08), Vector2(0.07, 0.13), Vector2(0.0, 0.14)], 8, LEATHER)
		"hood":
			ellipsoid(st, c + Vector3(0, -0.01, 0.02), Vector3(0.13, 0.15, 0.135), Color(0.46, 0.55, 0.27), Vector2.ZERO, 8, 5)
			prism(st, c + Vector3(0, -0.12, 0.02), c + Vector3(0, -0.2, 0.03), Vector2(0.14, 0.14), Vector2(0.2, 0.17), 8, Color(0.42, 0.50, 0.25))
		"straw":
			lathe(st, c, [Vector2(0.27, 0.0), Vector2(0.26, 0.02), Vector2(0.12, 0.04), Vector2(0.1, 0.12), Vector2(0.0, 0.13)], 10, Color(0.85, 0.74, 0.44))
		"morion":
			lathe(st, c, [Vector2(0.23, -0.02), Vector2(0.2, 0.025), Vector2(0.13, 0.035), Vector2(0.12, 0.11), Vector2(0.07, 0.17), Vector2(0.0, 0.18)], 12, STEEL.lightened(0.04), Vector2.ZERO, 1.25)
			ellipsoid(st, c + Vector3(0, 0.16, 0.0), Vector3(0.015, 0.07, 0.17), STEEL, Vector2.ZERO, 6, 4)
		"armet":
			lathe(st, c + Vector3(0, -0.14, 0), [Vector2(0.1, 0.0), Vector2(0.14, 0.14), Vector2(0.13, 0.24), Vector2(0.08, 0.3), Vector2(0.0, 0.32)], 12, STEEL.darkened(0.12))
			box(st, c + Vector3(0, 0.01, -0.135), Vector3(0.17, 0.022, 0.02), Color(0.08, 0.07, 0.07))
			ellipsoid(st, c + Vector3(0, -0.07, -0.1), Vector3(0.08, 0.06, 0.06), STEEL.darkened(0.2), Vector2.ZERO, 6, 3)
		"gilded":
			lathe(st, c, [Vector2(0.18, -0.02), Vector2(0.14, 0.03), Vector2(0.12, 0.11), Vector2(0.06, 0.16), Vector2(0.0, 0.18)], 12, GOLD)
		"tallcap":
			lathe(st, c + Vector3(0, -0.02, 0), [Vector2(0.135, 0.0), Vector2(0.13, 0.04), Vector2(0.115, 0.28), Vector2(0.09, 0.31), Vector2(0.0, 0.32)], 10, Color(0.62, 0.13, 0.11))
			lathe(st, c + Vector3(0, -0.03, 0), [Vector2(0.14, 0.0), Vector2(0.14, 0.05)], 10, DARK)
		"bandana":
			ellipsoid(st, c + Vector3(0, 0.03, 0.01), Vector3(0.132, 0.09, 0.14), Color(0.66, 0.16, 0.12), Vector2.ZERO, 8, 4)
			prism(st, c + Vector3(0.02, 0.02, 0.13), c + Vector3(0.07, -0.12, 0.19), Vector2(0.03, 0.012), Vector2(0.008, 0.004), 4, Color(0.6, 0.13, 0.1))
		"sailor":
			ellipsoid(st, c + Vector3(0, 0.05, 0.02), Vector3(0.14, 0.085, 0.145), ACCENT, Vector2.ZERO, 8, 4)
			prism(st, c + Vector3(0, 0.09, 0.08), c + Vector3(0, -0.03, 0.22), Vector2(0.05, 0.05), Vector2(0.02, 0.02), 5, ACCENT)
		"plumedhat":
			lathe(st, c, [Vector2(0.24, 0.0), Vector2(0.23, 0.02), Vector2(0.13, 0.03), Vector2(0.11, 0.1), Vector2(0.0, 0.12)], 12, Color(0.2, 0.26, 0.14), Vector2.ZERO, 1.1)
			plume(st, c + Vector3(0.09, 0.06, 0.0), Color(0.92, 0.9, 0.82))
		_:
			pass

## legs, hips, torso in the tabard, belt, shoulders, neck and head with a helmet, the left arm
static func body(st: SurfaceTool, helm := "kettle", armour := MAIL, heavy := false, tabard := true, coat := TEAM) -> void:
	for sx in [-0.1, 0.1]:
		prism(st, Vector3(sx, 0.08, 0.0), Vector3(sx, 0.5, 0.0), Vector2(0.065, 0.07), Vector2(0.075, 0.08), 6, HOSE, LEG, false)
		prism(st, Vector3(sx, 0.5, 0.0), Vector3(sx * 1.05, 0.9, 0.0), Vector2(0.075, 0.08), Vector2(0.095, 0.1), 6, HOSE.lightened(0.04), LEG, false)
		box(st, Vector3(sx, 0.06, -0.035), Vector3(0.12, 0.13, 0.26), BOOT, LEG)
		prism(st, Vector3(sx, 0.1, 0.0), Vector3(sx, 0.36, 0.0), Vector2(0.08, 0.085), Vector2(0.078, 0.082), 6, BOOT.lightened(0.05), LEG, false)
	# mail skirt and the tabard over it
	prism(st, Vector3(0, 0.74, 0), Vector3(0, 1.0, 0), Vector2(0.25, 0.17), Vector2(0.22, 0.15), 8, armour)
	if tabard:
		prism(st, Vector3(0, 0.78, 0), Vector3(0, 1.43, 0), Vector2(0.235, 0.165), Vector2(0.235, 0.16), 8, coat, Vector2.ZERO, true, coat)
		box(st, Vector3(0, 1.08, -0.165), Vector3(0.1, 0.62, 0.012), ACCENT)
	else:
		prism(st, Vector3(0, 0.94, 0), Vector3(0, 1.43, 0), Vector2(0.21, 0.15), Vector2(0.235, 0.16), 8, coat)
	if heavy:
		prism(st, Vector3(0, 1.0, -0.02), Vector3(0, 1.38, -0.02), Vector2(0.215, 0.16), Vector2(0.23, 0.17), 8, STEEL)
	prism(st, Vector3(0, 0.95, 0), Vector3(0, 1.0, 0), Vector2(0.245, 0.17), Vector2(0.245, 0.17), 8, LEATHER)
	box(st, Vector3(0.1, 0.97, -0.17), Vector3(0.07, 0.07, 0.02), GOLD)
	for sx in [-0.25, 0.25]:
		ellipsoid(st, Vector3(sx, 1.39, 0), Vector3(0.11, 0.08, 0.11), STEEL if heavy else armour, Vector2.ZERO, 7, 4)
	prism(st, Vector3(0, 1.42, 0), Vector3(0, 1.53, 0), Vector2(0.055, 0.055), Vector2(0.05, 0.05), 6, SKIN, Vector2.ZERO, false)
	swell = 1.26
	swell_at = Vector3(0, 1.5, 0)
	head(st, Vector3(0, 1.63, 0), helm == "")
	helmet(st, helm, Vector3(0, 1.69, 0))
	swell = 1.0
	# left arm, bent forward at the elbow (it holds the shield or the bow)
	prism(st, Vector3(-0.29, 1.38, 0.0), Vector3(-0.31, 1.13, 0.02), Vector2(0.06, 0.06), Vector2(0.055, 0.055), 6, armour)
	prism(st, Vector3(-0.31, 1.13, 0.02), Vector3(-0.3, 1.02, -0.17), Vector2(0.052, 0.052), Vector2(0.045, 0.045), 6, coat if tabard else armour)
	ellipsoid(st, Vector3(-0.3, 1.0, -0.2), Vector3(0.045, 0.05, 0.05), SKIN, Vector2.ZERO, 6, 3)

## the right arm, which thrusts (UV.x = 1), hand at `hand`
static func right_arm(st: SurfaceTool, hand := Vector3(0.31, 1.0, -0.2), armour := MAIL, sleeve := TEAM) -> void:
	var elbow := Vector3(0.32, 1.13, 0.02)
	prism(st, Vector3(0.29, 1.38, 0.0), elbow, Vector2(0.06, 0.06), Vector2(0.055, 0.055), 6, armour, ARM)
	prism(st, elbow, hand + Vector3(0, 0.02, 0.03), Vector2(0.052, 0.052), Vector2(0.045, 0.045), 6, sleeve, ARM)
	ellipsoid(st, hand, Vector3(0.045, 0.05, 0.05), SKIN, ARM, 6, 3)

## a heater shield: pointed below, team field, accent pale, steel rim and boss
static func shield(st: SurfaceTool, c: Vector3, h := 0.66, w := 0.48) -> void:
	var pts := [Vector2(-w * 0.5, h * 0.5), Vector2(w * 0.5, h * 0.5), Vector2(w * 0.5, -h * 0.05), Vector2(w * 0.32, -h * 0.36), Vector2(0, -h * 0.5), Vector2(-w * 0.32, -h * 0.36), Vector2(-w * 0.5, -h * 0.05)]
	var th := 0.05
	var out := Vector3(-1, 0, 0)
	var P := func(p: Vector2, x: float) -> Vector3: return c + Vector3(x, p.y, p.x)
	for k in pts.size():
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[(k + 1) % pts.size()]
		_tri(st, P.call(Vector2.ZERO, -th), P.call(a, -th), P.call(b, -th), out, out, out, TEAM, Vector2.ZERO)
		_tri(st, P.call(Vector2.ZERO, th), P.call(b, th), P.call(a, th), -out, -out, -out, LEATHER, Vector2.ZERO)
		var e := Vector3(0, b.y - a.y, b.x - a.x).cross(Vector3(1, 0, 0)).normalized()
		_tri(st, P.call(a, -th), P.call(b, -th), P.call(b, th), e, e, e, STEEL.darkened(0.15), Vector2.ZERO)
		_tri(st, P.call(a, -th), P.call(b, th), P.call(a, th), e, e, e, STEEL.darkened(0.15), Vector2.ZERO)
	box(st, c + Vector3(-th - 0.006, h * 0.08, 0), Vector3(0.01, h * 0.8, w * 0.26), ACCENT)
	ellipsoid(st, c + Vector3(-th - 0.01, h * 0.12, 0), Vector3(0.03, 0.06, 0.06), STEEL, Vector2.ZERO, 6, 3)

# ---------------------------------------------------------------- horse

static func horse(st: SurfaceTool, hc: Color, barded: bool) -> void:
	var hoof := Color(0.14, 0.11, 0.1)
	for lx in [-0.17, 0.17]:
		for lz in [-0.56, 0.6]:
			var back: bool = lz > 0.0
			prism(st, Vector3(lx, 1.05, lz), Vector3(lx, 0.62, lz + (0.05 if back else 0.0)), Vector2(0.11, 0.14), Vector2(0.07, 0.08), 6, hc, LEG, false)
			prism(st, Vector3(lx, 0.62, lz + (0.05 if back else 0.0)), Vector3(lx, 0.12, lz), Vector2(0.055, 0.06), Vector2(0.05, 0.055), 6, hc.darkened(0.1), LEG, false)
			prism(st, Vector3(lx, 0.12, lz), Vector3(lx, 0.0, lz - 0.02), Vector2(0.065, 0.07), Vector2(0.07, 0.08), 6, hoof, LEG)
	# barrel, chest and rump as one long rounded body
	prism(st, Vector3(0, 1.2, 0.78), Vector3(0, 1.2, -0.72), Vector2(0.26, 0.3), Vector2(0.26, 0.31), 10, hc, Vector2.ZERO, false)
	ellipsoid(st, Vector3(0, 1.2, 0.74), Vector3(0.27, 0.31, 0.22), hc.darkened(0.03), Vector2.ZERO, 10, 5)
	ellipsoid(st, Vector3(0, 1.18, -0.72), Vector3(0.26, 0.31, 0.24), hc.lightened(0.02), Vector2.ZERO, 10, 5)
	# neck and head
	prism(st, Vector3(0, 1.32, -0.78), Vector3(0, 1.88, -1.08), Vector2(0.15, 0.22), Vector2(0.11, 0.15), 8, hc)
	prism(st, Vector3(0, 1.98, -1.04), Vector3(0, 1.66, -1.42), Vector2(0.1, 0.12), Vector2(0.075, 0.08), 8, hc)
	ellipsoid(st, Vector3(0, 1.94, -1.06), Vector3(0.1, 0.12, 0.13), hc, Vector2.ZERO, 7, 4)
	ellipsoid(st, Vector3(0, 1.64, -1.43), Vector3(0.08, 0.07, 0.08), hc.darkened(0.25), Vector2.ZERO, 6, 3)
	for ex in [-0.06, 0.06]:
		prism(st, Vector3(ex, 2.04, -1.0), Vector3(ex * 1.2, 2.18, -0.98), Vector2(0.03, 0.02), Vector2(0.005, 0.005), 4, hc.darkened(0.1))
		box(st, Vector3(ex * 1.55, 1.88, -1.17), Vector3(0.02, 0.025, 0.035), Color(0.06, 0.05, 0.05))
	prism(st, Vector3(0, 1.98, -1.0), Vector3(0, 1.42, -0.7), Vector2(0.03, 0.08), Vector2(0.03, 0.09), 4, DARK)
	prism(st, Vector3(0, 1.32, 0.9), Vector3(0, 0.72, 1.06), Vector2(0.06, 0.07), Vector2(0.09, 0.05), 6, DARK)
	# saddle, cloth, bridle
	prism(st, Vector3(0, 1.48, 0.25), Vector3(0, 1.48, -0.22), Vector2(0.3, 0.06), Vector2(0.3, 0.06), 8, LEATHER)
	box(st, Vector3(0, 1.62, 0.24), Vector3(0.36, 0.14, 0.06), LEATHER.darkened(0.2))
	box(st, Vector3(0, 1.62, -0.22), Vector3(0.3, 0.1, 0.06), LEATHER.darkened(0.2))
	box(st, Vector3(0, 1.78, -1.26), Vector3(0.2, 0.025, 0.12), LEATHER.darkened(0.3))
	if barded:
		prism(st, Vector3(0, 1.08, 0.82), Vector3(0, 1.08, -0.78), Vector2(0.32, 0.34), Vector2(0.32, 0.35), 10, TEAM, Vector2.ZERO, false)
		prism(st, Vector3(0, 0.8, 0.82), Vector3(0, 0.8, -0.78), Vector2(0.33, 0.06), Vector2(0.33, 0.06), 10, ACCENT, Vector2.ZERO, false)
		prism(st, Vector3(0, 1.36, -0.82), Vector3(0, 1.86, -1.1), Vector2(0.18, 0.25), Vector2(0.13, 0.17), 8, TEAM)
		prism(st, Vector3(0, 2.0, -1.03), Vector3(0, 1.7, -1.4), Vector2(0.11, 0.13), Vector2(0.085, 0.09), 8, STEEL)
	else:
		prism(st, Vector3(0, 1.43, 0.42), Vector3(0, 1.43, -0.36), Vector2(0.33, 0.1), Vector2(0.33, 0.1), 8, TEAM, Vector2.ZERO, true)

## a rider seated on the saddle (no left/right walk swing: the horse walks)
static func rider(st: SurfaceTool, helm: String, coat: Color, heavy: bool) -> void:
	for sx in [-0.24, 0.24]:
		prism(st, Vector3(sx * 0.6, 1.62, 0.02), Vector3(sx, 1.5, -0.3), Vector2(0.08, 0.09), Vector2(0.075, 0.08), 6, HOSE)
		prism(st, Vector3(sx, 1.5, -0.3), Vector3(sx * 1.05, 1.12, -0.2), Vector2(0.07, 0.075), Vector2(0.07, 0.075), 6, BOOT)
		box(st, Vector3(sx * 1.05, 1.08, -0.26), Vector3(0.11, 0.1, 0.24), BOOT)
	prism(st, Vector3(0, 1.58, 0.02), Vector3(0, 2.18, 0.02), Vector2(0.23, 0.17), Vector2(0.24, 0.16), 8, coat)
	box(st, Vector3(0, 1.9, -0.155), Vector3(0.1, 0.56, 0.012), ACCENT)
	if heavy:
		prism(st, Vector3(0, 1.75, 0.0), Vector3(0, 2.12, 0.0), Vector2(0.22, 0.17), Vector2(0.235, 0.17), 8, STEEL)
	prism(st, Vector3(0, 1.7, 0.02), Vector3(0, 1.75, 0.02), Vector2(0.245, 0.18), Vector2(0.245, 0.18), 8, LEATHER)
	for sx in [-0.25, 0.25]:
		ellipsoid(st, Vector3(sx, 2.14, 0.02), Vector3(0.11, 0.08, 0.11), STEEL if heavy else MAIL, Vector2.ZERO, 7, 4)
	prism(st, Vector3(0, 2.17, 0.02), Vector3(0, 2.28, 0.02), Vector2(0.055, 0.055), Vector2(0.05, 0.05), 6, SKIN, Vector2.ZERO, false)
	swell = 1.24
	swell_at = Vector3(0, 2.25, 0.02)
	head(st, Vector3(0, 2.38, 0.02))
	helmet(st, helm, Vector3(0, 2.44, 0.02))
	swell = 1.0
	prism(st, Vector3(-0.29, 2.13, 0.02), Vector3(-0.31, 1.88, 0.04), Vector2(0.06, 0.06), Vector2(0.055, 0.055), 6, MAIL)
	prism(st, Vector3(-0.31, 1.88, 0.04), Vector3(-0.28, 1.78, -0.18), Vector2(0.052, 0.052), Vector2(0.045, 0.045), 6, coat)
	ellipsoid(st, Vector3(-0.28, 1.76, -0.2), Vector3(0.045, 0.05, 0.05), SKIN, Vector2.ZERO, 6, 3)

# ---------------------------------------------------------------- soldiers

## a round buckler: team field, steel rim and boss
static func rotella(st: SurfaceTool, c: Vector3, r := 0.28) -> void:
	var out := Vector3(-1, 0, 0)
	var n := 12
	for k in n:
		var a := TAU * k / n
		var b := TAU * (k + 1) / n
		var pa := Vector3(0, sin(a) * r, cos(a) * r)
		var pb := Vector3(0, sin(b) * r, cos(b) * r)
		var front := c + Vector3(-0.07, 0, 0)
		_tri(st, front, c + pa, c + pb, out, out, out, TEAM, Vector2.ZERO)
		_tri(st, c + Vector3(0.02, 0, 0), c + pb, c + pa, -out, -out, -out, LEATHER, Vector2.ZERO)
		prism(st, c + pa, c + pb, Vector2(0.022, 0.022), Vector2(0.022, 0.022), 4, STEEL.darkened(0.1))
		if k % 3 == 0:
			prism(st, front, c + pa * 0.92, Vector2(0.012, 0.012), Vector2(0.012, 0.012), 3, ACCENT)
	ellipsoid(st, c + Vector3(-0.08, 0, 0), Vector3(0.05, 0.085, 0.085), STEEL, Vector2.ZERO, 8, 4)

## an upright shaft with a leaf-shaped head, for men standing at ease
static func upright(st: SurfaceTool, x: float, z: float, foot: float, tip: float, thick := 0.022, uv := Vector2(1, 0)) -> void:
	prism(st, Vector3(x, foot, z), Vector3(x, tip, z), Vector2(thick, thick), Vector2(thick * 0.85, thick * 0.85), 6, WOOD, uv, false)
	prism(st, Vector3(x, tip, z), Vector3(x, tip + 0.28, z), Vector2(0.048, 0.01), Vector2(0.002, 0.002), 4, STEEL.lightened(0.15), uv)

## a crest of feathers on a helmet
static func plume(st: SurfaceTool, at: Vector3, col: Color) -> void:
	for k in 4:
		ellipsoid(st, at + Vector3(0, 0.08 - k * k * 0.012, k * 0.075), Vector3(0.035, 0.085 - k * 0.008, 0.07), col, Vector2.ZERO, 6, 3)

static var beardless := false

# ---------------------------------------------------------------- weapons shared by the models
## a blade from the right hand: `len` long, `wide` at the root
static func blade(st: SurfaceTool, pose: bool, len: float, wide: float, hand := Vector3(0.31, 1.0, -0.22), hilt := STEEL) -> void:
	var root := hand + Vector3(0, 0.02, -0.16)
	box(st, hand + Vector3(0, 0, -0.08), Vector3(0.04, 0.04, 0.14), DARK, ARM)
	box(st, root, Vector3(0.08 + wide * 4.0, 0.035, 0.035), hilt, ARM)
	var tip := root + (Vector3(0.06, len * 0.98, -len * 0.18) if pose else Vector3(0, 0.03, -len))
	prism(st, root, tip, Vector2(wide, 0.008), Vector2(wide * 0.25, 0.004), 4, STEEL.lightened(0.18), ARM)

## a pole arm: upright at ease, levelled in the field. Returns where the head sits.
static func pole(st: SurfaceTool, pose: bool, length: float, hand := Vector3(0.31, 1.0, -0.2), thick := 0.022) -> Array:
	if pose:
		var tip := Vector3(hand.x + 0.01, 0.1 + length, hand.z - 0.04)
		prism(st, Vector3(hand.x + 0.01, 0.1, hand.z - 0.04), tip, Vector2(thick, thick), Vector2(thick * 0.85, thick * 0.85), 6, WOOD, ARM, false)
		return [tip, Vector3.UP]
	var a := hand + Vector3(0, -0.05, length * 0.3)
	var b := hand + Vector3(0, 0.05, -length * 0.7)
	prism(st, a, b, Vector2(thick, thick), Vector2(thick * 0.85, thick * 0.85), 6, WOOD, ARM, false)
	return [b, Vector3(0, 0, -1)]

static func spearhead(st: SurfaceTool, at: Array, long := 0.28, wide := 0.045) -> void:
	var p: Vector3 = at[0]
	var d: Vector3 = at[1]
	prism(st, p, p + d * long, Vector2(wide, wide * 0.25), Vector2(0.002, 0.002), 4, STEEL.lightened(0.15), ARM)

## a bow held in the left hand, from `low` to `high`, with the string and a quiver
static func longbow(st: SurfaceTool, low: float, high: float, wood := WOOD) -> void:
	prism(st, Vector3(-0.3, 1.02, -0.22), Vector3(-0.3, high, -0.1), Vector2(0.024, 0.024), Vector2(0.012, 0.012), 5, wood)
	prism(st, Vector3(-0.3, 1.0, -0.22), Vector3(-0.3, low, -0.1), Vector2(0.024, 0.024), Vector2(0.012, 0.012), 5, wood)
	prism(st, Vector3(-0.3, high, -0.1), Vector3(-0.3, low, -0.1), Vector2(0.004, 0.004), Vector2(0.004, 0.004), 3, Color(0.9, 0.88, 0.8))

static func quiver(st: SurfaceTool) -> void:
	prism(st, Vector3(0.14, 0.95, 0.2), Vector3(0.2, 1.5, 0.24), Vector2(0.07, 0.07), Vector2(0.08, 0.08), 6, LEATHER)
	for k in 3:
		box(st, Vector3(0.16 + k * 0.03, 1.56, 0.22 + k * 0.01), Vector3(0.02, 0.1, 0.04), Color(0.92, 0.9, 0.84))

static func quiver_at(st: SurfaceTool, at: Vector3) -> void:
	prism(st, at, at + Vector3(0.06, 0.45, 0.04), Vector2(0.06, 0.06), Vector2(0.07, 0.07), 6, LEATHER)
	for k in 3:
		box(st, at + Vector3(0.03 + k * 0.025, 0.5, 0.03), Vector3(0.018, 0.09, 0.035), Color(0.92, 0.9, 0.84))

static func crossbow(st: SurfaceTool, y: float, heavy := false) -> void:
	prism(st, Vector3(0.12, y, -0.05), Vector3(0.12, y + 0.02, -0.8), Vector2(0.036, 0.036), Vector2(0.03, 0.03), 5, WOOD.darkened(0.1 if heavy else 0.0), ARM)
	var half := 0.4 if heavy else 0.34
	prism(st, Vector3(0.12 - half, y + 0.02, -0.72), Vector3(0.12, y + 0.02, -0.78), Vector2(0.018, 0.018), Vector2(0.024, 0.024), 4, STEEL.darkened(0.25) if heavy else DARK, ARM)
	prism(st, Vector3(0.12 + half, y + 0.02, -0.72), Vector3(0.12, y + 0.02, -0.78), Vector2(0.018, 0.018), Vector2(0.024, 0.024), 4, STEEL.darkened(0.25) if heavy else DARK, ARM)
	box(st, Vector3(0.12, y - 0.04, -0.84), Vector3(0.1, 0.09, 0.025), STEEL, ARM)

## an early gun: an iron barrel with bands on a wooden stock, and the match smoking
static func handgun(st: SurfaceTool, pose: bool, long: float, bands := DARK) -> void:
	var back := Vector3(0.16, 1.12, 0.12)
	var mid := Vector3(0.16, 1.2, -0.3)
	var muzzle := Vector3(0.16, 1.24, -0.3 - long)
	if pose:
		back = Vector3(0.3, 0.72, -0.2)
		mid = Vector3(0.32, 1.12, -0.26)
		muzzle = Vector3(0.36, 1.12 + long, -0.32)
	prism(st, back, mid, Vector2(0.05, 0.07), Vector2(0.035, 0.04), 5, WOOD, ARM)
	prism(st, mid, muzzle, Vector2(0.036, 0.036), Vector2(0.032, 0.032), 8, DARK.lightened(0.15), ARM)
	for k in 3:
		var q := mid.lerp(muzzle, 0.15 + 0.4 * k)
		prism(st, q, q + (muzzle - mid).normalized() * 0.035, Vector2(0.045, 0.045), Vector2(0.045, 0.045), 8, bands, ARM)
	ellipsoid(st, mid + Vector3(-0.05, 0.06, 0), Vector3(0.025, 0.025, 0.025), Color(1.0, 0.55, 0.2), ARM, 5, 3)
	ellipsoid(st, Vector3(-0.2, 0.9, 0.14), Vector3(0.06, 0.09, 0.05), LEATHER.darkened(0.15), Vector2.ZERO, 6, 3)

static func axe_head(st: SurfaceTool, at: Array, big := 1.0, col := STEEL) -> void:
	var p: Vector3 = at[0]
	var d: Vector3 = at[1]
	var side := Vector3(1, 0, 0) if d.y > 0.5 else Vector3(0, 1, 0)
	var back := p - d * 0.18
	box(st, back + side * 0.13 * big, Vector3(0.22 * big, 0.28 * big, 0.025) if d.y > 0.5 else Vector3(0.025, 0.22 * big, 0.28 * big), col, ARM)
	prism(st, back, back - side * 0.16 * big, Vector2(0.03, 0.03), Vector2(0.004, 0.004), 4, col, ARM)
	spearhead(st, [p, d], 0.26 * big, 0.026)

## puffed and slashed sleeves, the pride of the men with the great swords
static func puffs(st: SurfaceTool) -> void:
	for sx in [-0.3, 0.3]:
		ellipsoid(st, Vector3(sx, 1.28, 0.0), Vector3(0.12, 0.13, 0.12), TEAM, Vector2.ZERO, 8, 4)
		for k in 4:
			var a := TAU * k / 4.0
			box(st, Vector3(sx + cos(a) * 0.115, 1.28, sin(a) * 0.115), Vector3(0.03, 0.18, 0.03), ACCENT)

## the right arm of a rider, raised to hold a weapon
static func rider_arm(st: SurfaceTool, sleeve: Color, armour := MAIL) -> void:
	var elbow := Vector3(0.32, 1.88, 0.04)
	prism(st, Vector3(0.29, 2.13, 0.02), elbow, Vector2(0.06, 0.06), Vector2(0.055, 0.055), 6, armour, ARM)
	prism(st, elbow, Vector3(0.32, 1.92, -0.2), Vector2(0.052, 0.052), Vector2(0.045, 0.045), 6, sleeve, ARM)
	ellipsoid(st, Vector3(0.32, 1.92, -0.22), Vector3(0.045, 0.05, 0.05), SKIN, ARM, 6, 3)

## a long cloak down the back
static func cloak(st: SurfaceTool, col: Color, top := 1.42, bottom := 0.55) -> void:
	prism(st, Vector3(0, top, 0.15), Vector3(0, bottom, 0.3), Vector2(0.28, 0.03), Vector2(0.37, 0.035), 8, col)

## `pose`: weapons held upright, as for a portrait (the field models level them at the enemy)
static func soldier(kind: String, pose := false) -> ArrayMesh:
	var st := _st()
	match kind:
		"recruit":
			body(st, "", CLOTH, false, false, Color(0.82, 0.76, 0.62))
			right_arm(st, Vector3(0.31, 1.02, -0.2), CLOTH, Color(0.82, 0.76, 0.62))
			box(st, Vector3(0, 1.0, -0.175), Vector3(0.42, 0.07, 0.014), TEAM)
			if pose:
				upright(st, 0.32, -0.23, 0.1, 2.05, 0.024)
			else:
				prism(st, Vector3(0.31, 0.95, 0.6), Vector3(0.31, 1.03, -1.2), Vector2(0.024, 0.024), Vector2(0.02, 0.02), 5, WOOD, ARM, false)
				prism(st, Vector3(0.31, 1.03, -1.2), Vector3(0.31, 1.04, -1.42), Vector2(0.03, 0.012), Vector2(0.002, 0.002), 4, STEEL, ARM)
		"rotella":
			body(st, "sallet", MAIL, true)
			plume(st, Vector3(0, 1.9, 0.0), ACCENT)
			right_arm(st, Vector3(0.31, 1.02, -0.22))
			box(st, Vector3(0.31, 1.02, -0.3), Vector3(0.04, 0.04, 0.12), DARK, ARM)
			box(st, Vector3(0.31, 1.03, -0.37), Vector3(0.2, 0.035, 0.035), GOLD, ARM)
			var tip := Vector3(0.36, 1.9, -0.5) if pose else Vector3(0.31, 1.03, -1.08)
			prism(st, Vector3(0.31, 1.05, -0.38), tip, Vector2(0.034, 0.008), Vector2(0.008, 0.004), 4, STEEL.lightened(0.18), ARM)
			rotella(st, Vector3(-0.4, 1.12, -0.2), 0.3)
		"pavise":
			body(st, "sallet", MAIL, true)
			right_arm(st, Vector3(0.16, 1.2, -0.3))
			prism(st, Vector3(0.14, 1.22, -0.05), Vector3(0.14, 1.24, -0.76), Vector2(0.035, 0.035), Vector2(0.03, 0.03), 5, WOOD, ARM)
			prism(st, Vector3(-0.2, 1.24, -0.72), Vector3(0.48, 1.24, -0.72), Vector2(0.022, 0.022), Vector2(0.022, 0.022), 4, STEEL.darkened(0.2), ARM)
			# the great pavise planted beside him
			box(st, Vector3(-0.5, 0.72, -0.16), Vector3(0.1, 1.36, 0.58), TEAM)
			prism(st, Vector3(-0.54, 0.1, -0.16), Vector3(-0.54, 1.46, -0.16), Vector2(0.05, 0.09), Vector2(0.05, 0.09), 6, ACCENT)
			box(st, Vector3(-0.5, 1.43, -0.16), Vector3(0.13, 0.07, 0.62), STEEL.darkened(0.1))
			box(st, Vector3(-0.5, 0.05, -0.16), Vector3(0.13, 0.07, 0.62), STEEL.darkened(0.1))
		"gendarme":
			horse(st, Color(0.2, 0.17, 0.16), true)
			# steel over the horse's chest and rump, a long fringed caparison
			prism(st, Vector3(0, 1.22, -0.66), Vector3(0, 1.22, -0.92), Vector2(0.3, 0.34), Vector2(0.22, 0.27), 10, STEEL)
			prism(st, Vector3(0, 0.72, 0.84), Vector3(0, 0.72, -0.76), Vector2(0.335, 0.1), Vector2(0.335, 0.1), 10, TEAM, Vector2.ZERO, false)
			prism(st, Vector3(0, 0.64, 0.82), Vector3(0, 0.64, -0.74), Vector2(0.34, 0.04), Vector2(0.34, 0.04), 8, GOLD, Vector2.ZERO, false)
			rider(st, "great", TEAM, true)
			plume(st, Vector3(0, 2.72, 0.0), Color(0.9, 0.9, 0.86))
			for sx in [-0.27, 0.27]:
				ellipsoid(st, Vector3(sx, 2.16, 0.02), Vector3(0.14, 0.1, 0.14), STEEL.lightened(0.1), Vector2.ZERO, 8, 4)
			var elbow_g := Vector3(0.32, 1.88, 0.04)
			prism(st, Vector3(0.29, 2.13, 0.02), elbow_g, Vector2(0.07, 0.07), Vector2(0.065, 0.065), 6, STEEL, ARM)
			prism(st, elbow_g, Vector3(0.32, 1.92, -0.2), Vector2(0.062, 0.062), Vector2(0.055, 0.055), 6, STEEL, ARM)
			ellipsoid(st, Vector3(0.32, 1.92, -0.22), Vector3(0.05, 0.055, 0.055), STEEL, ARM, 6, 3)
			if pose:
				upright(st, 0.34, -0.22, 1.1, 3.9, 0.036)
				box(st, Vector3(0.34, 3.6, -0.46), Vector3(0.012, 0.26, 0.44), TEAM, ARM)
			else:
				prism(st, Vector3(0.33, 1.92, 0.7), Vector3(0.33, 2.0, -3.0), Vector2(0.045, 0.045), Vector2(0.025, 0.025), 6, GOLD, ARM, false)
			lathe(st, Vector3(0.33, 1.92, -0.32), [Vector2(0.0, -0.1), Vector2(0.13, 0.0), Vector2(0.05, 0.1)], 8, GOLD, ARM)
			shield(st, Vector3(-0.4, 1.95, -0.08), 0.58, 0.44)
		"sword":
			body(st, "sallet", MAIL, true)
			right_arm(st, Vector3(0.31, 1.0, -0.22))
			box(st, Vector3(0.31, 1.0, -0.3), Vector3(0.04, 0.04, 0.12), DARK, ARM)
			box(st, Vector3(0.31, 1.0, -0.37), Vector3(0.22, 0.035, 0.035), STEEL, ARM)
			prism(st, Vector3(0.31, 1.0, -0.38), Vector3(0.38, 1.92, -0.52) if pose else Vector3(0.31, 1.03, -1.12), Vector2(0.03, 0.008), Vector2(0.008, 0.004), 4, STEEL.lightened(0.15), ARM)
			shield(st, Vector3(-0.42, 1.1, -0.18))
		"spear":
			body(st, "kettle")
			right_arm(st, Vector3(0.31, 1.0, -0.2))
			if pose:
				upright(st, 0.32, -0.23, 0.1, 2.45)
			else:
				prism(st, Vector3(0.31, 0.95, 0.9), Vector3(0.31, 1.05, -1.7), Vector2(0.022, 0.022), Vector2(0.02, 0.02), 5, WOOD, ARM, false)
				prism(st, Vector3(0.31, 1.05, -1.7), Vector3(0.31, 1.06, -2.0), Vector2(0.008, 0.045), Vector2(0.002, 0.002), 4, STEEL.lightened(0.15), ARM)
			shield(st, Vector3(-0.42, 1.1, -0.16), 0.62, 0.44)
		"militia":
			body(st, "straw", CLOTH, false, false, Color(0.5, 0.42, 0.32))
			right_arm(st, Vector3(0.31, 1.0, -0.2), CLOTH, TEAM)
			box(st, Vector3(0, 1.2, -0.165), Vector3(0.38, 0.12, 0.012), TEAM)
			if pose:
				prism(st, Vector3(0.32, 0.1, -0.23), Vector3(0.32, 1.85, -0.23), Vector2(0.022, 0.022), Vector2(0.02, 0.02), 5, WOOD, ARM, false)
				prism(st, Vector3(0.32, 1.85, -0.23), Vector3(0.32, 2.14, -0.34), Vector2(0.01, 0.07), Vector2(0.004, 0.02), 4, STEEL, ARM)
			else:
				prism(st, Vector3(0.31, 0.95, 0.6), Vector3(0.31, 1.04, -1.25), Vector2(0.022, 0.022), Vector2(0.02, 0.02), 5, WOOD, ARM, false)
				prism(st, Vector3(0.31, 1.04, -1.25), Vector3(0.31, 1.15, -1.45), Vector2(0.01, 0.07), Vector2(0.004, 0.02), 4, STEEL, ARM)
		"halberd":
			body(st, "barbute", MAIL, true)
			right_arm(st, Vector3(0.3, 1.05, -0.2))
			if pose:
				# lowered a little and held out, so the blade is in the picture
				prism(st, Vector3(0.32, 0.1, -0.28), Vector3(0.5, 1.86, -0.28), Vector2(0.024, 0.024), Vector2(0.022, 0.022), 6, WOOD, ARM, false)
				box(st, Vector3(0.65, 1.85, -0.28), Vector3(0.24, 0.3, 0.025), STEEL, ARM)
				box(st, Vector3(0.4, 1.85, -0.28), Vector3(0.16, 0.07, 0.025), STEEL, ARM)
				prism(st, Vector3(0.5, 1.86, -0.28), Vector3(0.53, 2.2, -0.28), Vector2(0.025, 0.012), Vector2(0.003, 0.003), 4, STEEL.lightened(0.15), ARM)
			else:
				prism(st, Vector3(0.3, 0.2, -0.5), Vector3(0.3, 2.6, -0.55), Vector2(0.022, 0.022), Vector2(0.02, 0.02), 5, WOOD, ARM, false)
				box(st, Vector3(0.3, 2.45, -0.68), Vector3(0.025, 0.3, 0.24), STEEL, ARM)
				box(st, Vector3(0.3, 2.45, -0.44), Vector3(0.025, 0.08, 0.16), STEEL, ARM)
				prism(st, Vector3(0.3, 2.6, -0.55), Vector3(0.3, 2.95, -0.55), Vector2(0.025, 0.012), Vector2(0.003, 0.003), 4, STEEL.lightened(0.15), ARM)
		"xbow":
			body(st, "kettle")
			right_arm(st, Vector3(0.14, 1.22, -0.3))
			prism(st, Vector3(0.12, 1.24, -0.05), Vector3(0.12, 1.26, -0.78), Vector2(0.035, 0.035), Vector2(0.03, 0.03), 5, WOOD, ARM)
			prism(st, Vector3(-0.22, 1.26, -0.74), Vector3(0.46, 1.26, -0.74), Vector2(0.02, 0.02), Vector2(0.02, 0.02), 4, DARK, ARM)
			box(st, Vector3(0.12, 1.2, -0.82), Vector3(0.1, 0.08, 0.025), STEEL, ARM)
			# the pavise slung on the back
			box(st, Vector3(0, 1.15, 0.24), Vector3(0.6, 1.02, 0.04), TEAM)
			box(st, Vector3(0, 1.15, 0.265), Vector3(0.15, 0.94, 0.012), ACCENT)
		"pike":
			body(st, "barbute", MAIL, true)
			right_arm(st, Vector3(0.26, 1.28, -0.22))
			if pose:
				upright(st, 0.27, -0.24, 0.1, 3.9)
			else:
				prism(st, Vector3(0.24, 1.25, 1.2), Vector3(0.24, 1.38, -3.7), Vector2(0.022, 0.022), Vector2(0.018, 0.018), 5, WOOD, ARM, false)
				prism(st, Vector3(0.24, 1.38, -3.7), Vector3(0.24, 1.39, -3.95), Vector2(0.025, 0.025), Vector2(0.002, 0.002), 4, STEEL.lightened(0.15), ARM)
		"archer":
			body(st, "hood", Color(0.42, 0.38, 0.3), false, true, TEAM)
			right_arm(st, Vector3(0.12, 1.3, -0.15), Color(0.42, 0.38, 0.3))
			# longbow in the left hand, string, quiver with fletchings
			prism(st, Vector3(-0.3, 1.02, -0.22), Vector3(-0.3, 1.82, -0.12), Vector2(0.022, 0.022), Vector2(0.012, 0.012), 5, WOOD)
			prism(st, Vector3(-0.3, 1.0, -0.22), Vector3(-0.3, 0.22, -0.12), Vector2(0.022, 0.022), Vector2(0.012, 0.012), 5, WOOD)
			prism(st, Vector3(-0.3, 1.82, -0.12), Vector3(-0.3, 0.22, -0.12), Vector2(0.004, 0.004), Vector2(0.004, 0.004), 3, Color(0.9, 0.88, 0.8))
			prism(st, Vector3(0.14, 0.95, 0.2), Vector3(0.2, 1.5, 0.24), Vector2(0.07, 0.07), Vector2(0.08, 0.08), 6, LEATHER)
			for k in 3:
				box(st, Vector3(0.16 + k * 0.03, 1.56, 0.22 + k * 0.01), Vector3(0.02, 0.1, 0.04), Color(0.92, 0.9, 0.84))
		"cav", "knight", "captain":
			var hc := Color(0.42, 0.28, 0.18)
			if kind == "knight":
				hc = Color(0.3, 0.29, 0.28)
			elif kind == "captain":
				hc = Color(0.88, 0.86, 0.82)
			horse(st, hc, kind != "cav")
			rider(st, "great" if kind != "cav" else "sallet", TEAM if kind != "captain" else GOLD, kind != "cav")
			var elbow := Vector3(0.32, 1.88, 0.04)
			prism(st, Vector3(0.29, 2.13, 0.02), elbow, Vector2(0.06, 0.06), Vector2(0.055, 0.055), 6, MAIL, ARM)
			prism(st, elbow, Vector3(0.32, 1.92, -0.2), Vector2(0.052, 0.052), Vector2(0.045, 0.045), 6, TEAM if kind != "captain" else GOLD, ARM)
			ellipsoid(st, Vector3(0.32, 1.92, -0.22), Vector3(0.045, 0.05, 0.05), SKIN, ARM, 6, 3)
			if kind == "knight":
				if pose:
					upright(st, 0.34, -0.22, 1.1, 3.8, 0.032)
				else:
					prism(st, Vector3(0.33, 1.92, 0.7), Vector3(0.33, 2.0, -2.9), Vector2(0.04, 0.04), Vector2(0.025, 0.025), 6, WOOD.lightened(0.1), ARM, false)
				lathe(st, Vector3(0.33, 1.92, -0.32), [Vector2(0.0, -0.1), Vector2(0.12, 0.0), Vector2(0.045, 0.1)], 8, STEEL, ARM)
				shield(st, Vector3(-0.4, 1.95, -0.08), 0.55, 0.42)
			elif kind == "cav":
				if pose:
					upright(st, 0.34, -0.22, 1.1, 3.3)
					box(st, Vector3(0.34, 3.12, -0.42), Vector3(0.012, 0.22, 0.38), TEAM, ARM)
				else:
					prism(st, Vector3(0.33, 1.95, 0.6), Vector3(0.33, 2.05, -2.0), Vector2(0.022, 0.022), Vector2(0.02, 0.02), 5, WOOD, ARM, false)
					prism(st, Vector3(0.33, 2.05, -2.0), Vector3(0.33, 2.06, -2.25), Vector2(0.008, 0.045), Vector2(0.002, 0.002), 4, STEEL, ARM)
					box(st, Vector3(0.33, 2.13, -1.8), Vector3(0.012, 0.2, 0.34), TEAM, ARM)
			else:
				prism(st, Vector3(0.32, 1.92, -0.3), Vector3(0.32, 1.95, -1.08), Vector2(0.03, 0.008), Vector2(0.008, 0.004), 4, STEEL.lightened(0.15), ARM)
				box(st, Vector3(0.32, 1.92, -0.3), Vector3(0.2, 0.035, 0.035), GOLD, ARM)
				prism(st, Vector3(0, 2.2, 0.16), Vector3(0, 1.45, 0.32), Vector2(0.26, 0.03), Vector2(0.34, 0.03), 6, Color(0.68, 0.1, 0.09))
				ellipsoid(st, Vector3(0, 2.8, 0.05), Vector3(0.05, 0.14, 0.12), Color(0.85, 0.14, 0.1), Vector2.ZERO, 6, 3)
		"javelin":
			body(st, "cap", CLOTH, false, true, TEAM)
			right_arm(st, Vector3(0.34, 1.62, -0.05), CLOTH)
			var a := Vector3(0.34, 1.55, 0.75) if not pose else Vector3(0.34, 0.55, -0.1)
			var b := Vector3(0.34, 1.75, -0.95) if not pose else Vector3(0.36, 2.35, -0.06)
			prism(st, a, b, Vector2(0.016, 0.016), Vector2(0.014, 0.014), 5, WOOD.lightened(0.12), ARM, false)
			spearhead(st, [b, (b - a).normalized()], 0.2, 0.03)
			# two more javelins in the shield hand
			for dx in [-0.05, 0.04]:
				prism(st, Vector3(-0.3 + dx, 0.45, -0.18), Vector3(-0.3 + dx * 2.0, 2.0, -0.2), Vector2(0.013, 0.013), Vector2(0.012, 0.012), 4, WOOD.lightened(0.12))
				spearhead(st, [Vector3(-0.3 + dx * 2.0, 2.0, -0.2), Vector3.UP], 0.14, 0.022)
			rotella(st, Vector3(-0.38, 1.05, -0.14), 0.2)
		"mace":
			body(st, "kettle", MAIL, true)
			prism(st, Vector3(0, 1.36, 0), Vector3(0, 1.47, 0), Vector2(0.2, 0.15), Vector2(0.1, 0.1), 8, STEEL.darkened(0.1))
			right_arm(st, Vector3(0.32, 1.06, -0.22))
			var head_at := Vector3(0.4, 1.78, -0.34) if pose else Vector3(0.32, 1.36, -0.66)
			prism(st, Vector3(0.32, 0.98, -0.2), head_at, Vector2(0.026, 0.026), Vector2(0.026, 0.026), 6, WOOD.darkened(0.2), ARM, false)
			ellipsoid(st, head_at, Vector3(0.09, 0.1, 0.09), STEEL.darkened(0.1), ARM, 8, 5)
			for k in 6:
				var ang := TAU * k / 6.0
				box(st, head_at + Vector3(cos(ang) * 0.1, 0, sin(ang) * 0.1), Vector3(0.05, 0.13, 0.05), STEEL, ARM, Basis(Vector3.UP, -ang))
			rotella(st, Vector3(-0.4, 1.1, -0.18), 0.25)
		"marine":
			body(st, "bandana", CLOTH, false, true, TEAM)
			box(st, Vector3(0, 1.22, -0.168), Vector3(0.4, 0.06, 0.012), ACCENT)
			box(st, Vector3(0, 1.1, -0.168), Vector3(0.4, 0.06, 0.012), ACCENT)
			right_arm(st, Vector3(0.31, 1.0, -0.22), CLOTH)
			# a short curved blade
			var hand := Vector3(0.31, 1.0, -0.24)
			box(st, hand + Vector3(0, 0, -0.12), Vector3(0.16, 0.035, 0.035), GOLD, ARM)
			var m1 := hand + (Vector3(0.05, 0.45, -0.18) if pose else Vector3(0, 0.0, -0.5))
			var m2 := m1 + (Vector3(0.12, 0.3, 0.0) if pose else Vector3(0, 0.18, -0.3))
			prism(st, hand + Vector3(0, 0.02, -0.12), m1, Vector2(0.035, 0.008), Vector2(0.045, 0.008), 4, STEEL.lightened(0.18), ARM)
			prism(st, m1, m2, Vector2(0.045, 0.008), Vector2(0.004, 0.003), 4, STEEL.lightened(0.18), ARM)
			rotella(st, Vector3(-0.38, 1.08, -0.18), 0.24)
		"longbow":
			body(st, "sallet", MAIL, false, true, TEAM)
			right_arm(st, Vector3(0.12, 1.32, -0.15))
			longbow(st, 0.06, 2.42, WOOD.lightened(0.2))
			quiver(st)
			# arrows stuck in the ground, ready
			for k in 3:
				prism(st, Vector3(0.36 + k * 0.07, 0.0, -0.4), Vector3(0.38 + k * 0.08, 0.68, -0.4), Vector2(0.008, 0.008), Vector2(0.008, 0.008), 3, WOOD)
				box(st, Vector3(0.38 + k * 0.08, 0.66, -0.4), Vector3(0.015, 0.12, 0.05), Color(0.92, 0.9, 0.84))
		"handgun":
			body(st, "kettle", CLOTH, true, true, TEAM)
			right_arm(st, Vector3(0.2, 1.14, -0.28) if not pose else Vector3(0.32, 1.1, -0.24))
			handgun(st, pose, 0.66)
		"zweihander":
			body(st, "barbute", MAIL, true)
			puffs(st)
			plume(st, Vector3(0.05, 1.96, 0.0), ACCENT)
			right_arm(st, Vector3(0.16, 1.12, -0.3))
			var h0 := Vector3(0.14, 1.12, -0.28)
			var tip0 := Vector3(0.62, 2.62, 0.1) if pose else Vector3(-0.35, 2.1, -1.3)
			var dir0 := (tip0 - h0).normalized()
			prism(st, h0 - dir0 * 0.32, h0 + dir0 * 0.12, Vector2(0.024, 0.024), Vector2(0.024, 0.024), 5, LEATHER.darkened(0.2), ARM)
			box(st, h0 + dir0 * 0.14, Vector3(0.36, 0.05, 0.05), STEEL.darkened(0.1), ARM)
			prism(st, h0 + dir0 * 0.16, tip0, Vector2(0.055, 0.01), Vector2(0.014, 0.004), 4, STEEL.lightened(0.18), ARM)
		"mxbow":
			horse(st, Color(0.36, 0.24, 0.17), false)
			rider(st, "sallet", TEAM, false)
			rider_arm(st, TEAM)
			crossbow(st, 1.92)
			quiver_at(st, Vector3(0.28, 1.35, 0.4))
		"stradiot":
			horse(st, Color(0.55, 0.45, 0.34), false)
			rider(st, "tallcap", Color(0.78, 0.72, 0.6), false)
			prism(st, Vector3(0, 2.16, 0.18), Vector3(0, 1.4, 0.55), Vector2(0.26, 0.03), Vector2(0.4, 0.035), 8, TEAM)
			rider_arm(st, TEAM, CLOTH)
			if pose:
				upright(st, 0.34, -0.22, 1.1, 3.6, 0.018)
				prism(st, Vector3(0.34, 1.1, -0.22), Vector3(0.34, 0.86, -0.22), Vector2(0.02, 0.02), Vector2(0.002, 0.002), 4, STEEL, ARM)
			else:
				prism(st, Vector3(0.33, 1.9, 1.0), Vector3(0.33, 2.1, -1.9), Vector2(0.018, 0.018), Vector2(0.016, 0.016), 5, WOOD, ARM, false)
				prism(st, Vector3(0.33, 2.1, -1.9), Vector3(0.33, 2.12, -2.12), Vector2(0.008, 0.04), Vector2(0.002, 0.002), 4, STEEL, ARM)
			rotella(st, Vector3(-0.42, 1.9, -0.06), 0.24)
		"silverguard":
			body(st, "great", STEEL, true, true, TEAM)
			plume(st, Vector3(0, 1.98, 0.0), Color(0.95, 0.95, 0.92))
			cloak(st, Color(0.9, 0.89, 0.85))
			right_arm(st, Vector3(0.31, 1.02, -0.2), STEEL, STEEL)
			var at := pole(st, pose, 2.4 if pose else 2.6)
			axe_head(st, at, 0.9, STEEL.lightened(0.15))
			shield(st, Vector3(-0.44, 1.02, -0.16), 1.0, 0.56)
		"brokenlance":
			body(st, "armet", STEEL, true, false, STEEL)
			box(st, Vector3(0, 1.1, -0.19), Vector3(0.26, 0.5, 0.015), TEAM)
			plume(st, Vector3(0, 1.98, 0.02), Color(0.82, 0.14, 0.1))
			for sx in [-0.28, 0.28]:
				ellipsoid(st, Vector3(sx, 1.4, 0), Vector3(0.14, 0.11, 0.14), STEEL.lightened(0.08), Vector2.ZERO, 8, 4)
			right_arm(st, Vector3(0.31, 1.04, -0.22), STEEL, STEEL)
			var at := pole(st, pose, 2.0, Vector3(0.31, 1.04, -0.22), 0.028)
			var top: Vector3 = at[0]
			var d: Vector3 = at[1]
			var sdir := Vector3(1, 0, 0) if pose else Vector3(0, 1, 0)
			box(st, top - d * 0.14 + sdir * 0.1, Vector3(0.14, 0.16, 0.09) if pose else Vector3(0.09, 0.14, 0.16), STEEL.darkened(0.1), ARM)
			prism(st, top - d * 0.14, top - d * 0.14 - sdir * 0.17, Vector2(0.034, 0.034), Vector2(0.003, 0.003), 4, STEEL, ARM)
			spearhead(st, at, 0.24, 0.024)
		"arsenal":
			body(st, "morion", MAIL, true, true, TEAM)
			right_arm(st, Vector3(0.14, 1.2, -0.3))
			crossbow(st, 1.22, true)
			rotella(st, Vector3(0.0, 1.16, 0.26), 0.26)
			cloak(st, Color(0.12, 0.36, 0.34), 1.42, 0.8)
		"thorns":
			body(st, "armet", Color(0.28, 0.24, 0.3), true, true, TEAM)
			cloak(st, Color(0.2, 0.13, 0.24))
			for sx in [-0.28, 0.28]:
				ellipsoid(st, Vector3(sx, 1.4, 0), Vector3(0.14, 0.1, 0.14), DARK.lightened(0.1), Vector2.ZERO, 8, 4)
				for k in 3:
					prism(st, Vector3(sx, 1.44, (k - 1) * 0.08), Vector3(sx * 1.55, 1.58, (k - 1) * 0.13), Vector2(0.025, 0.025), Vector2(0.002, 0.002), 4, STEEL)
			right_arm(st, Vector3(0.2, 1.1, -0.28), DARK.lightened(0.2), TEAM)
			var h1 := Vector3(0.18, 1.1, -0.26)
			var end1 := Vector3(0.42, 2.3, -0.1) if pose else Vector3(-0.1, 1.9, -1.0)
			prism(st, h1 - (end1 - h1).normalized() * 0.45, end1, Vector2(0.03, 0.03), Vector2(0.028, 0.028), 6, WOOD.darkened(0.25), ARM)
			box(st, end1 + Vector3(0.14, -0.1, 0), Vector3(0.26, 0.36, 0.035), STEEL.darkened(0.05), ARM)
			box(st, end1 + Vector3(0.27, -0.1, 0), Vector3(0.03, 0.44, 0.02), STEEL.lightened(0.15), ARM)
			box(st, end1 + Vector3(-0.1, -0.08, 0), Vector3(0.12, 0.1, 0.03), STEEL.darkened(0.1), ARM)
		"aurato":
			body(st, "gilded", MAIL, true, true, TEAM)
			plume(st, Vector3(0.02, 1.96, 0.0), Color(0.96, 0.94, 0.86))
			prism(st, Vector3(0, 1.0, -0.02), Vector3(0, 1.38, -0.02), Vector2(0.22, 0.17), Vector2(0.235, 0.175), 8, GOLD.darkened(0.08))
			right_arm(st, Vector3(0.2, 1.14, -0.28) if not pose else Vector3(0.32, 1.1, -0.24))
			handgun(st, pose, 0.95, GOLD)
			prism(st, Vector3(-0.28, 0.0, -0.26), Vector3(-0.3, 1.04, -0.22), Vector2(0.018, 0.018), Vector2(0.018, 0.018), 4, WOOD)
			prism(st, Vector3(-0.3, 1.04, -0.22), Vector3(-0.38, 1.18, -0.22), Vector2(0.015, 0.015), Vector2(0.006, 0.006), 4, GOLD)
			prism(st, Vector3(-0.3, 1.04, -0.22), Vector3(-0.22, 1.18, -0.22), Vector2(0.015, 0.015), Vector2(0.006, 0.006), 4, GOLD)
		"ironpike":
			body(st, "armet", Color(0.3, 0.32, 0.36), true, false, Color(0.26, 0.28, 0.32))
			box(st, Vector3(0, 1.28, -0.19), Vector3(0.3, 0.07, 0.012), TEAM.darkened(0.0))
			for sx in [-0.27, 0.27]:
				ellipsoid(st, Vector3(sx, 1.4, 0), Vector3(0.13, 0.1, 0.13), Color(0.22, 0.23, 0.27), Vector2.ZERO, 8, 4)
			right_arm(st, Vector3(0.26, 1.28, -0.22), Color(0.3, 0.32, 0.36), Color(0.26, 0.28, 0.32))
			var at := pole(st, pose, 4.3, Vector3(0.26, 1.28, -0.22))
			spearhead(st, at, 0.34, 0.035)
			var q: Vector3 = at[0] - (at[1] as Vector3) * 0.32
			if pose:
				box(st, q + Vector3(0.18, 0, 0), Vector3(0.34, 0.2, 0.012), ACCENT, ARM)
			else:
				box(st, q + Vector3(0, -0.12, 0), Vector3(0.012, 0.2, 0.34), ACCENT, ARM)
		"brenta":
			horse(st, Color(0.18, 0.14, 0.12), false)
			prism(st, Vector3(0, 1.12, 0.82), Vector3(0, 1.12, -0.74), Vector2(0.31, 0.32), Vector2(0.31, 0.32), 10, Color(0.38, 0.44, 0.16), Vector2.ZERO, false)
			prism(st, Vector3(0, 0.86, 0.82), Vector3(0, 0.86, -0.74), Vector2(0.32, 0.05), Vector2(0.32, 0.05), 8, GOLD, Vector2.ZERO, false)
			rider(st, "plumedhat", TEAM, true)
			rider_arm(st, TEAM, STEEL)
			crossbow(st, 1.92, true)
			quiver_at(st, Vector3(0.3, 1.35, 0.4))
		"forester":
			body(st, "hood", Color(0.2, 0.3, 0.18), false, true, TEAM)
			cloak(st, Color(0.17, 0.25, 0.15), 1.44, 0.5)
			prism(st, Vector3(0, 1.32, 0.0), Vector3(0, 1.45, 0.01), Vector2(0.28, 0.2), Vector2(0.12, 0.11), 10, Color(0.42, 0.34, 0.26))
			right_arm(st, Vector3(0.12, 1.32, -0.15), Color(0.28, 0.34, 0.2))
			longbow(st, 0.12, 2.28, Color(0.3, 0.2, 0.13))
			quiver(st)
			prism(st, Vector3(-0.2, 0.98, -0.14), Vector3(-0.26, 0.55, -0.16), Vector2(0.02, 0.02), Vector2(0.02, 0.02), 4, WOOD)
			box(st, Vector3(-0.31, 0.58, -0.16), Vector3(0.11, 0.13, 0.025), STEEL)
		"reefman":
			body(st, "sailor", CLOTH, false, true, TEAM)
			for k in 3:
				box(st, Vector3(0, 1.02 + k * 0.13, -0.168), Vector3(0.42, 0.045, 0.012), Color(0.92, 0.9, 0.85))
			right_arm(st, Vector3(0.32, 1.2, -0.18), CLOTH)
			var at := pole(st, pose, 2.1, Vector3(0.32, 1.2, -0.18))
			var top: Vector3 = at[0]
			var d: Vector3 = at[1]
			var sdir := Vector3(1, 0, 0) if pose else Vector3(0, 1, 0)
			prism(st, top - sdir * 0.12, top + sdir * 0.12, Vector2(0.018, 0.018), Vector2(0.018, 0.018), 4, STEEL.darkened(0.15), ARM)
			for k in [-0.12, 0.0, 0.12]:
				prism(st, top + sdir * k, top + sdir * k + d * 0.27, Vector2(0.018, 0.018), Vector2(0.003, 0.003), 4, STEEL.lightened(0.12), ARM)
			# the net over the left shoulder
			for k in 4:
				prism(st, Vector3(-0.34, 1.42, -0.1 + k * 0.07), Vector3(-0.42 - k * 0.02, 0.72, -0.2 + k * 0.1), Vector2(0.01, 0.01), Vector2(0.01, 0.01), 3, Color(0.72, 0.66, 0.5))
			for k in 4:
				prism(st, Vector3(-0.36 - k * 0.018, 1.28 - k * 0.15, -0.14), Vector3(-0.36 - k * 0.018, 1.2 - k * 0.15, 0.16), Vector2(0.009, 0.009), Vector2(0.009, 0.009), 3, Color(0.72, 0.66, 0.5))
		"bandit":
			body(st, "bandana", LEATHER, false, false, Color(0.34, 0.28, 0.2))
			box(st, Vector3(-0.08, 1.2, -0.165), Vector3(0.14, 0.18, 0.012), Color(0.46, 0.36, 0.24))
			prism(st, Vector3(-0.2, 1.4, -0.1), Vector3(0.18, 1.0, -0.15), Vector2(0.03, 0.02), Vector2(0.03, 0.02), 4, LEATHER.darkened(0.3))
			right_arm(st, Vector3(0.32, 1.04, -0.22), LEATHER, Color(0.34, 0.28, 0.2))
			var end2 := Vector3(0.4, 1.72, -0.36) if pose else Vector3(0.32, 1.34, -0.72)
			prism(st, Vector3(0.32, 0.96, -0.2), end2, Vector2(0.024, 0.024), Vector2(0.05, 0.05), 6, WOOD.darkened(0.1), ARM)
			box(st, end2 + Vector3(0.09, -0.06, 0), Vector3(0.16, 0.16, 0.025), STEEL.darkened(0.35), ARM)
		"brigand":
			body(st, "hood", LEATHER, false, false, Color(0.36, 0.3, 0.2))
			cloak(st, Color(0.3, 0.24, 0.17), 1.42, 0.7)
			right_arm(st, Vector3(0.12, 1.3, -0.15), LEATHER, Color(0.36, 0.3, 0.2))
			longbow(st, 0.5, 1.62, WOOD.darkened(0.15))
			quiver(st)
		"peasant":
			body(st, "straw", CLOTH, false, false, Color(0.62, 0.56, 0.42))
			right_arm(st, Vector3(0.28, 1.05, -0.16), CLOTH, Color(0.62, 0.56, 0.42))
			prism(st, Vector3(0.28, 0.5, -0.4), Vector3(0.28, 1.5, 0.1), Vector2(0.02, 0.02), Vector2(0.02, 0.02), 5, WOOD, ARM, false)
			box(st, Vector3(0.28, 0.46, -0.48), Vector3(0.03, 0.12, 0.2), STEEL.darkened(0.2), ARM)
	return st.commit()

## a person for a portrait: shoulders and head; `look` picks the headgear and the dress
static func bust(look: String, female := false) -> ArrayMesh:
	var st := _st()
	beardless = female or look == "young"
	match look:
		"captain":
			body(st, "", MAIL, true)
			prism(st, Vector3(0, 1.4, 0.14), Vector3(0, 0.8, 0.28), Vector2(0.3, 0.03), Vector2(0.34, 0.03), 6, Color(0.5, 0.09, 0.07))
			prism(st, Vector3(0, 1.44, 0), Vector3(0, 1.5, 0), Vector2(0.1, 0.1), Vector2(0.075, 0.075), 8, STEEL)
		"soldier":
			body(st, "sallet", MAIL, true)
		"guard":
			body(st, "barbute", MAIL, true)
		"merchant":
			body(st, "cap", CLOTH, false, true, TEAM)
			prism(st, Vector3(0, 1.34, 0), Vector3(0, 1.46, 0), Vector2(0.26, 0.18), Vector2(0.12, 0.11), 8, LEATHER.lightened(0.15))
		"scout":
			body(st, "hood", Color(0.42, 0.38, 0.3), false, true, TEAM)
		"friar":
			body(st, "", Color(0.34, 0.25, 0.17), false, false, Color(0.36, 0.27, 0.18))
			ellipsoid(st, Vector3(0, 1.45, 0.06), Vector3(0.17, 0.09, 0.15), Color(0.3, 0.22, 0.15), Vector2.ZERO, 8, 4)
		"farmer":
			body(st, "straw", CLOTH, false, false, Color(0.6, 0.52, 0.38))
		_:
			# nobles: a rich gown, a fur collar and a chain of office
			body(st, "", TEAM, false, true, TEAM)
			prism(st, Vector3(0, 1.32, 0), Vector3(0, 1.45, 0), Vector2(0.27, 0.19), Vector2(0.11, 0.11), 10, Color(0.86, 0.82, 0.74))
			for k in 7:
				var a := PI * (0.15 + 0.7 * k / 6.0)
				ellipsoid(st, Vector3(cos(a) * 0.15, 1.34 - sin(a) * 0.13, -0.17), Vector3(0.022, 0.022, 0.012), GOLD, Vector2.ZERO, 5, 3)
	if female:
		var top := Vector3(0, 1.66, 0)
		for sx in [-0.115, 0.115]:
			ellipsoid(st, top + Vector3(sx, -0.08, 0.03), Vector3(0.05, 0.16, 0.09), HAIR, Vector2.ZERO, 8, 5)
		ellipsoid(st, top + Vector3(0, -0.07, 0.11), Vector3(0.13, 0.19, 0.07), HAIR, Vector2.ZERO, 8, 5)
		ellipsoid(st, top + Vector3(0, 0.08, 0.01), Vector3(0.135, 0.085, 0.14), HAIR, Vector2.ZERO, 8, 4)
		prism(st, top + Vector3(0, 0.07, 0.0), top + Vector3(0, 0.1, 0.0), Vector2(0.145, 0.15), Vector2(0.14, 0.145), 10, GOLD, Vector2.ZERO, false)
	beardless = false
	return st.commit()

# ---------------------------------------------------------------- animals for the countryside

static func sheep() -> ArrayMesh:
	var st := _st()
	var wool := Color(0.9, 0.88, 0.82)
	ellipsoid(st, Vector3(0, 0.55, 0), Vector3(0.28, 0.24, 0.42), wool, Vector2.ZERO, 8, 5)
	for k in 4:
		ellipsoid(st, Vector3((k % 2 - 0.5) * 0.3, 0.68, (k / 2 - 0.5) * 0.4), Vector3(0.14, 0.12, 0.16), wool.darkened(0.04), Vector2.ZERO, 6, 3)
	ellipsoid(st, Vector3(0, 0.66, -0.48), Vector3(0.1, 0.11, 0.15), Color(0.2, 0.18, 0.17), Vector2.ZERO, 6, 4)
	for lx in [-0.12, 0.12]:
		for lz in [-0.25, 0.25]:
			prism(st, Vector3(lx, 0.4, lz), Vector3(lx, 0.0, lz), Vector2(0.035, 0.035), Vector2(0.03, 0.03), 5, Color(0.2, 0.18, 0.17), LEG)
	return st.commit()

static func cow() -> ArrayMesh:
	var st := _st()
	var hide := Color(0.62, 0.42, 0.28)
	prism(st, Vector3(0, 0.95, 0.6), Vector3(0, 0.95, -0.55), Vector2(0.3, 0.33), Vector2(0.3, 0.33), 8, hide, Vector2.ZERO, false)
	ellipsoid(st, Vector3(0, 0.95, 0.6), Vector3(0.3, 0.33, 0.18), hide, Vector2.ZERO, 8, 4)
	ellipsoid(st, Vector3(0, 0.98, -0.56), Vector3(0.3, 0.34, 0.2), hide, Vector2.ZERO, 8, 4)
	ellipsoid(st, Vector3(0.14, 1.06, 0.1), Vector3(0.2, 0.2, 0.3), Color(0.92, 0.9, 0.86), Vector2.ZERO, 6, 3)
	prism(st, Vector3(0, 1.08, -0.7), Vector3(0, 0.9, -1.12), Vector2(0.13, 0.16), Vector2(0.1, 0.12), 7, hide)
	ellipsoid(st, Vector3(0, 0.86, -1.16), Vector3(0.11, 0.09, 0.08), Color(0.8, 0.62, 0.55), Vector2.ZERO, 6, 3)
	for sx in [-1.0, 1.0]:
		prism(st, Vector3(sx * 0.08, 1.12, -0.86), Vector3(sx * 0.24, 1.2, -0.84), Vector2(0.02, 0.02), Vector2(0.008, 0.008), 4, Color(0.9, 0.86, 0.76))
	for lx in [-0.18, 0.18]:
		for lz in [-0.5, 0.52]:
			prism(st, Vector3(lx, 0.75, lz), Vector3(lx, 0.0, lz), Vector2(0.06, 0.07), Vector2(0.05, 0.055), 6, hide.darkened(0.15), LEG)
	prism(st, Vector3(0, 1.1, 0.75), Vector3(0, 0.5, 0.82), Vector2(0.02, 0.02), Vector2(0.03, 0.03), 4, hide.darkened(0.2))
	return st.commit()
