class_name Figures
extends RefCounted
## People and animals for the soldier shader: lofted bodies with smooth normals, turned helmets,
## curved shields, and the horse sculpted with Blender (tools/make_horse.py). Faces -Z, a man is
## about 1.8 tall. Markers the shader recolours per man: magenta = team, cyan = team accent, skin
## tone, yellow = hair, orange = beard (some men have none), alpha 0.85 = a horse's hide.
## UV.x = 1 on the weapon and its arm (thrust); UV.y = 1 on animals' legs (simple swing); the rig
## of people and horses is in UV2 (see Sculpt and shaders/soldier_anim.gdshaderinc).
## `level` picks the detail: 0 near, 1 middle, 2 far.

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
const SLIT := Color(0.07, 0.06, 0.06)
const ARM := Vector2(1, 0)
const LEG := Vector2(0, 1)

static var lo := false      # lightest quality: never the nearest detail
static var level := 0       # 0 near, 1 middle, 2 far
static var fine := 1        # 2 or 3 for portraits: rounder, seen from close
static var beardless := false

static var _horse_pack: ModelPack

static func lv() -> int:
	return maxi(level, 1 if lo else 0)

## sides of a rounded part that has `n` of them up close
static func sides(n: int) -> int:
	match lv():
		1: n = maxi(5, int(round(n * 0.62)))
		2: n = maxi(3, int(round(n * 0.38)))
	return n * fine if n > 4 else n

static func _st() -> Sculpt:
	return Sculpt.new()

# ---------------------------------------------------------------- the basic shapes

## a triangle wound so that it faces along the given normals
static func _tri(st: Sculpt, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, col: Color, uv: Vector2) -> void:
	var i := st.vert(a, na, col, uv)
	var j := st.vert(b, nb, col, uv)
	var k := st.vert(c, nc, col, uv)
	st.face(i, j, k)

## a skin stretched over cross sections: each ring is [centre, half width, half depth, colour?],
## its width along X, set square to the path. The normals are smooth.
static func loft(st: Sculpt, rings: Array, seg: int, col: Color, uv := Vector2.ZERO, caps := true) -> void:
	if lv() == 2 and rings.size() > 3:
		var thin: Array = [rings[0]]
		for i in range(2, rings.size() - 1, 2):
			thin.append(rings[i])
		thin.append(rings[-1])
		rings = thin
	var n := rings.size()
	if n < 2:
		return
	var pts: Array = []
	var tans: Array = []
	for i in n:
		var c: Vector3 = rings[i][0]
		var tan: Vector3 = ((rings[mini(n - 1, i + 1)][0] as Vector3) - (rings[maxi(0, i - 1)][0] as Vector3)).normalized()
		if tan.length_squared() < 0.5:
			tan = Vector3.UP
		var side := Vector3.RIGHT if absf(tan.x) < 0.95 else Vector3.BACK
		var other := tan.cross(side).normalized()
		side = other.cross(tan).normalized()
		var row := PackedVector3Array()
		row.resize(seg)
		var rx: float = rings[i][1]
		var rz: float = rings[i][2]
		for k in seg:
			var t := TAU * k / seg
			row[k] = c + side * (cos(t) * rx) + other * (sin(t) * rz)
		pts.append(row)
		tans.append(tan)
	var ids: Array = []
	for i in n:
		var row: PackedVector3Array = pts[i]
		var c: Vector3 = rings[i][0]
		var colr: Color = rings[i][3] if (rings[i] as Array).size() > 3 else col
		var line := PackedInt32Array()
		line.resize(seg)
		for k in seg:
			var du: Vector3 = row[(k + 1) % seg] - row[(k + seg - 1) % seg]
			var dv: Vector3 = (pts[mini(n - 1, i + 1)] as PackedVector3Array)[k] - (pts[maxi(0, i - 1)] as PackedVector3Array)[k]
			var nor := du.cross(dv)
			var radial := row[k] - c
			if nor.length_squared() < 1e-10:
				nor = radial
			if nor.dot(radial) < 0.0:
				nor = -nor
			line[k] = st.vert(row[k], nor.normalized(), colr, uv)
		ids.append(line)
	for i in n - 1:
		for k in seg:
			var a: int = ids[i][k]
			var b: int = ids[i][(k + 1) % seg]
			var c: int = ids[i + 1][(k + 1) % seg]
			var d: int = ids[i + 1][k]
			st.face(a, b, c)
			st.face(a, c, d)
	if caps and lv() < 2:
		for e in 2:
			var i := 0 if e == 0 else n - 1
			var out: Vector3 = (tans[i] as Vector3) * (-1.0 if e == 0 else 1.0)
			var colr: Color = rings[i][3] if (rings[i] as Array).size() > 3 else col
			var mid := st.vert(rings[i][0], out, colr, uv)
			var line := PackedInt32Array()
			for k in seg:
				line.append(st.vert((pts[i] as PackedVector3Array)[k], out, colr, uv))
			for k in seg:
				st.face(mid, line[k], line[(k + 1) % seg])

## a tapered tube from a to b with elliptical ends (rx, rz) — shafts, straps, small parts
static func prism(st: Sculpt, a: Vector3, b: Vector3, ra: Vector2, rb: Vector2, seg: int, col: Color, uv := Vector2.ZERO, caps := true, col_b := Color(-1, 0, 0)) -> void:
	if lv() == 2:
		seg = 3 if maxf(ra.x, ra.y) < 0.06 else maxi(4, seg / 2)
		caps = false
	elif lv() == 1:
		seg = maxi(4, seg - 2)
		caps = caps and seg > 4
	if seg > 4:
		seg *= fine
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(axis).normalized()
	var cb := col if col_b.r < 0.0 else col_b
	var ia := PackedInt32Array()
	var ib := PackedInt32Array()
	for i in seg:
		var t := TAU * float(i) / seg
		var n := (side * cos(t) / maxf(ra.x, 0.001) + up * sin(t) / maxf(ra.y, 0.001)).normalized()
		ia.append(st.vert(a + side * cos(t) * ra.x + up * sin(t) * ra.y, n, col, uv))
		ib.append(st.vert(b + side * cos(t) * rb.x + up * sin(t) * rb.y, n, cb, uv))
	for i in seg:
		var j := (i + 1) % seg
		st.face(ia[i], ia[j], ib[j])
		st.face(ia[i], ib[j], ib[i])
	if caps:
		for e in 2:
			var at := a if e == 0 else b
			var out := -axis if e == 0 else axis
			var r := ra if e == 0 else rb
			var c := col if e == 0 else cb
			var mid := st.vert(at, out, c, uv)
			var line := PackedInt32Array()
			for i in seg:
				var t := TAU * float(i) / seg
				line.append(st.vert(at + side * cos(t) * r.x + up * sin(t) * r.y, out, c, uv))
			for i in seg:
				st.face(mid, line[i], line[(i + 1) % seg])

static func ellipsoid(st: Sculpt, c: Vector3, r: Vector3, col: Color, uv := Vector2.ZERO, seg := 8, rings := 5) -> void:
	if lv() == 1:
		seg = maxi(5, seg - 2)
		rings = maxi(3, rings - 1)
	elif lv() == 2:
		seg = maxi(4, seg / 2)
		rings = maxi(2, rings / 2)
	seg *= fine
	rings *= fine
	var ids: Array = []
	for j in rings + 1:
		var phi := PI * float(j) / rings
		var line := PackedInt32Array()
		var count := 1 if (j == 0 or j == rings) else seg
		for i in count:
			var th := TAU * float(i) / seg
			var u := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			line.append(st.vert(c + Vector3(u.x * r.x, u.y * r.y, u.z * r.z), Vector3(u.x / r.x, u.y / r.y, u.z / r.z).normalized(), col, uv))
		ids.append(line)
	for j in rings:
		for i in seg:
			var i2 := (i + 1) % seg
			if j == 0:
				st.face(ids[0][0], ids[1][i], ids[1][i2])
			elif j == rings - 1:
				st.face(ids[j][i], ids[j][i2], ids[rings][0])
			else:
				st.face(ids[j][i], ids[j][i2], ids[j + 1][i2])
				st.face(ids[j][i], ids[j + 1][i2], ids[j + 1][i])

## a turned shape from a profile of (radius, height) pairs (helmets, hats, bucklers).
## `from` and `span` (radians) leave an opening; the front is at -PI / 2.
static func lathe(st: Sculpt, c: Vector3, prof: Array, seg: int, col: Color, uv := Vector2.ZERO, sq := 1.0, from := 0.0, span := TAU) -> void:
	if lv() == 1:
		seg = maxi(6, seg - 3)
	elif lv() == 2:
		seg = maxi(5, seg / 2)
		if prof.size() > 3:
			prof = [prof[0], prof[prof.size() / 2], prof[-1]]
	seg *= fine
	var full := span >= TAU - 0.01
	var count := seg if full else seg + 1
	for j in prof.size() - 1:
		var p0: Vector2 = prof[j]
		var p1: Vector2 = prof[j + 1]
		var slope := Vector2(p1.y - p0.y, -(p1.x - p0.x)).normalized()
		var a := PackedInt32Array()
		var b := PackedInt32Array()
		for i in count:
			var t := from + span * float(i) / seg
			var n := Vector3(cos(t) * slope.x, slope.y, sin(t) * slope.x / sq).normalized()
			if n.length_squared() < 0.5:
				n = Vector3.UP
			a.append(st.vert(c + Vector3(cos(t) * p0.x, p0.y, sin(t) * p0.x * sq), n, col, uv))
			b.append(st.vert(c + Vector3(cos(t) * p1.x, p1.y, sin(t) * p1.x * sq), n, col, uv))
		for i in seg:
			var k := (i + 1) % count
			st.face(a[i], a[k], b[k])
			st.face(a[i], b[k], b[i])

static func box(st: Sculpt, c: Vector3, s: Vector3, col: Color, uv := Vector2.ZERO, b := Basis.IDENTITY) -> void:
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
		var q := PackedInt32Array()
		for k in 4:
			q.append(st.vert(c + b * (p[k] as Vector3), nn, col, uv))
		st.face(q[0], q[1], q[2])
		st.face(q[0], q[2], q[3])

## a cloth or plate surface through rows of points (all the same length), seen from both sides
static func cloth(st: Sculpt, rows: Array, col: Color, uv := Vector2.ZERO, out := Vector3.BACK) -> void:
	var ids: Array = []
	var nr := rows.size()
	var nc: int = (rows[0] as Array).size()
	for j in nr:
		var line := PackedInt32Array()
		for i in nc:
			var du: Vector3 = (rows[j][mini(nc - 1, i + 1)] as Vector3) - (rows[j][maxi(0, i - 1)] as Vector3)
			var dv: Vector3 = (rows[mini(nr - 1, j + 1)][i] as Vector3) - (rows[maxi(0, j - 1)][i] as Vector3)
			var n := du.cross(dv).normalized()
			if n.dot(out) < 0.0:
				n = -n
			line.append(st.vert(rows[j][i], n, col, uv))
		ids.append(line)
	for j in nr - 1:
		for i in nc - 1:
			st.face(ids[j][i], ids[j][i + 1], ids[j + 1][i + 1])
			st.face(ids[j][i], ids[j + 1][i + 1], ids[j + 1][i])

# ---------------------------------------------------------------- the head

## head with a face: nose, brows, eyes, ears, mouth, hair under the helmet, maybe a beard
static func head(st: Sculpt, c: Vector3, bare := false) -> void:
	loft(st, [[c + Vector3(0, -0.112, -0.026), 0.030, 0.034], [c + Vector3(0, -0.094, -0.018), 0.064, 0.074],
		[c + Vector3(0, -0.055, -0.010), 0.088, 0.100], [c + Vector3(0, -0.008, -0.002), 0.103, 0.113],
		[c + Vector3(0, 0.045, 0.004), 0.105, 0.115], [c + Vector3(0, 0.095, 0.008), 0.086, 0.098],
		[c + Vector3(0, 0.124, 0.012), 0.046, 0.054]], sides(12), SKIN)
	if lv() == 0:
		loft(st, [[c + Vector3(0, 0.022, -0.103), 0.010, 0.010], [c + Vector3(0, -0.006, -0.120), 0.014, 0.016],
			[c + Vector3(0, -0.026, -0.121), 0.022, 0.015]], 6, SKIN.darkened(0.04))
		for sx in [-1.0, 1.0]:
			ellipsoid(st, c + Vector3(sx * 0.038, 0.010, -0.106), Vector3(0.015, 0.012, 0.009), Color(0.10, 0.07, 0.06), Vector2.ZERO, 6, 4)
			prism(st, c + Vector3(sx * 0.016, 0.036, -0.112), c + Vector3(sx * 0.064, 0.038, -0.098), Vector2(0.007, 0.007), Vector2(0.004, 0.004), 4, HAIR)
			ellipsoid(st, c + Vector3(sx * 0.106, 0.000, 0.004), Vector3(0.016, 0.033, 0.022), SKIN.darkened(0.06), Vector2.ZERO, 6, 4)
		prism(st, c + Vector3(-0.026, -0.058, -0.103), c + Vector3(0.026, -0.058, -0.103), Vector2(0.006, 0.006), Vector2(0.006, 0.006), 4, SKIN.darkened(0.32))
	elif lv() == 1:
		for sx in [-0.038, 0.038]:
			box(st, c + Vector3(sx, 0.014, -0.108), Vector3(0.028, 0.020, 0.008), Color(0.12, 0.08, 0.07))
	# hair: a cap at the back and top (shows under hats and hoods)
	ellipsoid(st, c + Vector3(0, 0.032, 0.022), Vector3(0.114, 0.106 if bare else 0.096, 0.118), HAIR, Vector2.ZERO, 10, 5)
	# beard (the shader removes it from about half the men)
	if not beardless and lv() < 2:
		loft(st, [[c + Vector3(0, -0.068, -0.044), 0.090, 0.062], [c + Vector3(0, -0.096, -0.054), 0.074, 0.056],
			[c + Vector3(0, -0.134, -0.044), 0.034, 0.032]], sides(10), BEARD)
		if lv() == 0:
			for sx in [-1.0, 1.0]:
				prism(st, c + Vector3(0, -0.042, -0.112), c + Vector3(sx * 0.048, -0.060, -0.098), Vector2(0.011, 0.009), Vector2(0.005, 0.005), 4, BEARD)

static func helmet(st: Sculpt, kind: String, c: Vector3) -> void:
	match kind:
		"kettle":
			lathe(st, c, [Vector2(0.245, -0.012), Vector2(0.240, 0.006), Vector2(0.135, 0.030), Vector2(0.126, 0.090), Vector2(0.095, 0.145), Vector2(0.045, 0.172), Vector2(0.0, 0.178)], 14, STEEL)
			lathe(st, c, [Vector2(0.132, 0.034), Vector2(0.132, 0.056)], 14, STEEL.darkened(0.2))
		"sallet":
			lathe(st, c + Vector3(0, 0, 0.014), [Vector2(0.128, -0.025), Vector2(0.134, 0.040), Vector2(0.112, 0.108), Vector2(0.062, 0.150), Vector2(0.0, 0.164)], 14, STEEL, Vector2.ZERO, 1.16)
			# the tail that guards the neck
			lathe(st, c + Vector3(0, 0, 0.02), [Vector2(0.188, -0.090), Vector2(0.140, -0.012)], 10, STEEL.darkened(0.08), Vector2.ZERO, 1.2, PI * 0.12, PI * 0.76)
			lathe(st, c + Vector3(0, 0, 0.014), [Vector2(0.137, 0.022), Vector2(0.137, 0.040)], 14, STEEL.darkened(0.25), Vector2.ZERO, 1.16)
		"barbute":
			lathe(st, c + Vector3(0, -0.005, 0), [Vector2(0.134, 0.015), Vector2(0.130, 0.075), Vector2(0.105, 0.130), Vector2(0.055, 0.162), Vector2(0.0, 0.172)], 14, STEEL)
			# cheeks and neck, open in front so the eyes and mouth show
			lathe(st, c + Vector3(0, -0.005, 0), [Vector2(0.118, -0.130), Vector2(0.132, -0.060), Vector2(0.136, 0.016)], 12, STEEL.darkened(0.04), Vector2.ZERO, 1.0, -PI * 0.5 + 0.52, TAU - 1.04)
			prism(st, c + Vector3(0, 0.030, -0.134), c + Vector3(0, -0.040, -0.128), Vector2(0.012, 0.008), Vector2(0.010, 0.006), 4, STEEL.darkened(0.1))
		"great":
			lathe(st, c + Vector3(0, -0.005, 0), [Vector2(0.128, -0.125), Vector2(0.138, 0.060), Vector2(0.126, 0.110), Vector2(0.070, 0.148), Vector2(0.0, 0.162)], 14, STEEL.lightened(0.05))
			lathe(st, c, [Vector2(0.142, 0.006), Vector2(0.142, 0.026)], 8, SLIT, Vector2.ZERO, 1.0, -PI * 0.5 - 0.75, 1.5)
			prism(st, c + Vector3(0, 0.162, -0.02), c + Vector3(0, -0.11, -0.142), Vector2(0.010, 0.006), Vector2(0.008, 0.004), 4, GOLD)
			if lv() == 0:
				for k in 6:
					box(st, c + Vector3((k % 3 - 1) * 0.028 + 0.045, -0.045 - int(k / 3) * 0.03, -0.134), Vector3(0.011, 0.011, 0.006), SLIT)
			ellipsoid(st, c + Vector3(0, 0.185, 0.03), Vector3(0.032, 0.075, 0.095), ACCENT, Vector2.ZERO, 8, 4)
		"cap":
			lathe(st, c, [Vector2(0.126, 0.006), Vector2(0.134, 0.050), Vector2(0.118, 0.095), Vector2(0.070, 0.128), Vector2(0.0, 0.136)], 12, LEATHER)
			lathe(st, c, [Vector2(0.134, 0.000), Vector2(0.134, 0.030)], 12, LEATHER.darkened(0.3))
		"hood":
			var green := Color(0.46, 0.55, 0.27)
			lathe(st, c + Vector3(0, -0.02, 0.012), [Vector2(0.126, -0.075), Vector2(0.144, 0.020), Vector2(0.126, 0.110), Vector2(0.060, 0.152), Vector2(0.0, 0.160)], 14, green, Vector2.ZERO, 1.06, -PI * 0.5 + 0.7, TAU - 1.4)
			lathe(st, c + Vector3(0, -0.02, 0.012), [Vector2(0.144, 0.040), Vector2(0.126, 0.110), Vector2(0.060, 0.152), Vector2(0.0, 0.160)], 6, green, Vector2.ZERO, 1.06, -PI * 0.5 - 0.7, 1.4)
			prism(st, c + Vector3(0, 0.11, 0.13), c + Vector3(0, -0.05, 0.23), Vector2(0.040, 0.030), Vector2(0.006, 0.006), 6, green.darkened(0.08))
			lathe(st, c + Vector3(0, -0.215, 0.012), [Vector2(0.235, -0.02), Vector2(0.175, 0.045), Vector2(0.122, 0.115)], 14, green.darkened(0.1), Vector2.ZERO, 0.8)
		"straw":
			var straw := Color(0.85, 0.74, 0.44)
			lathe(st, c, [Vector2(0.285, -0.006), Vector2(0.270, 0.014), Vector2(0.130, 0.034), Vector2(0.118, 0.100), Vector2(0.080, 0.130), Vector2(0.0, 0.136)], 14, straw)
			lathe(st, c, [Vector2(0.128, 0.036), Vector2(0.124, 0.064)], 14, LEATHER.darkened(0.1))
		"morion":
			lathe(st, c, [Vector2(0.232, -0.030), Vector2(0.205, 0.018), Vector2(0.134, 0.036), Vector2(0.124, 0.105), Vector2(0.080, 0.158), Vector2(0.0, 0.176)], 14, STEEL.lightened(0.04), Vector2.ZERO, 1.28)
			ellipsoid(st, c + Vector3(0, 0.155, 0.0), Vector3(0.012, 0.070, 0.175), STEEL, Vector2.ZERO, 8, 6)
		"armet":
			lathe(st, c + Vector3(0, -0.005, 0), [Vector2(0.095, -0.140), Vector2(0.138, -0.040), Vector2(0.138, 0.060), Vector2(0.105, 0.130), Vector2(0.055, 0.164), Vector2(0.0, 0.172)], 14, STEEL.darkened(0.1))
			lathe(st, c, [Vector2(0.143, -0.002), Vector2(0.143, 0.016)], 8, SLIT, Vector2.ZERO, 1.0, -PI * 0.5 - 0.7, 1.4)
			lathe(st, c + Vector3(0, -0.012, -0.012), [Vector2(0.105, -0.115), Vector2(0.150, -0.050), Vector2(0.146, -0.012)], 8, STEEL.darkened(0.02), Vector2.ZERO, 1.05, -PI * 0.5 - 0.9, 1.8)
			prism(st, c + Vector3(0, 0.168, -0.03), c + Vector3(0, 0.10, 0.115), Vector2(0.014, 0.014), Vector2(0.010, 0.010), 4, STEEL)
		"gilded":
			lathe(st, c, [Vector2(0.182, -0.026), Vector2(0.146, 0.026), Vector2(0.128, 0.100), Vector2(0.075, 0.150), Vector2(0.0, 0.178)], 14, GOLD)
			lathe(st, c, [Vector2(0.136, 0.040), Vector2(0.134, 0.060)], 14, GOLD.darkened(0.3))
		"tallcap":
			lathe(st, c + Vector3(0, -0.02, 0), [Vector2(0.134, 0.0), Vector2(0.130, 0.06), Vector2(0.118, 0.27), Vector2(0.092, 0.308), Vector2(0.0, 0.318)], 12, Color(0.62, 0.13, 0.11))
			lathe(st, c + Vector3(0, -0.035, 0), [Vector2(0.142, 0.0), Vector2(0.142, 0.055)], 12, DARK)
		"bandana":
			var red := Color(0.66, 0.16, 0.12)
			lathe(st, c, [Vector2(0.130, 0.022), Vector2(0.126, 0.078), Vector2(0.082, 0.124), Vector2(0.0, 0.138)], 12, red, Vector2.ZERO, 1.06)
			prism(st, c + Vector3(0.02, 0.04, 0.13), c + Vector3(0.075, -0.12, 0.19), Vector2(0.032, 0.012), Vector2(0.006, 0.003), 4, red.darkened(0.1))
		"sailor":
			lathe(st, c, [Vector2(0.132, 0.018), Vector2(0.140, 0.062), Vector2(0.105, 0.110), Vector2(0.0, 0.128)], 12, ACCENT, Vector2.ZERO, 1.06)
			loft(st, [[c + Vector3(0, 0.09, 0.09), 0.06, 0.04], [c + Vector3(0, 0.06, 0.17), 0.04, 0.032], [c + Vector3(0, -0.03, 0.22), 0.016, 0.016]], 6, ACCENT)
		"plumedhat":
			var felt := Color(0.2, 0.26, 0.14)
			lathe(st, c, [Vector2(0.250, -0.012), Vector2(0.235, 0.016), Vector2(0.135, 0.030), Vector2(0.116, 0.095), Vector2(0.070, 0.120), Vector2(0.0, 0.124)], 14, felt, Vector2.ZERO, 1.1)
			lathe(st, c, [Vector2(0.130, 0.032), Vector2(0.124, 0.058)], 14, GOLD.darkened(0.15), Vector2.ZERO, 1.1)
			plume(st, c + Vector3(0.09, 0.06, 0.0), Color(0.92, 0.9, 0.82))
		_:
			TroopModels.helmet(st, kind, c)

# ---------------------------------------------------------------- the body

## both legs standing, hose and turned-down boots
static func legs(st: Sculpt, hose := HOSE, boot := BOOT) -> void:
	for k in 2:
		var sx := -0.105 if k == 0 else 0.105
		st.limb = 8 if k == 0 else 9
		loft(st, [[Vector3(sx * 0.85, 0.975, 0.002), 0.100, 0.116], [Vector3(sx * 0.98, 0.84, 0.002), 0.094, 0.104],
			[Vector3(sx, 0.64, -0.004), 0.069, 0.076], [Vector3(sx, 0.525, -0.010), 0.062, 0.071],
			[Vector3(sx, 0.40, 0.012), 0.070, 0.085], [Vector3(sx, 0.24, 0.006), 0.051, 0.058], [Vector3(sx, 0.11, 0.0), 0.047, 0.052]], sides(9), hose, Vector2.ZERO, false)
		loft(st, [[Vector3(sx, 0.375, 0.010), 0.086, 0.100], [Vector3(sx, 0.325, 0.010), 0.073, 0.088], [Vector3(sx, 0.20, 0.004), 0.059, 0.068],
			[Vector3(sx, 0.10, 0.0), 0.060, 0.070], [Vector3(sx, 0.045, 0.004), 0.062, 0.072]], sides(9), boot, Vector2.ZERO, false)
		loft(st, [[Vector3(sx, 0.052, 0.072), 0.046, 0.044], [Vector3(sx, 0.060, 0.012), 0.064, 0.060], [Vector3(sx, 0.050, -0.085), 0.063, 0.050],
			[Vector3(sx, 0.036, -0.150), 0.052, 0.036], [Vector3(sx, 0.030, -0.188), 0.024, 0.020]], sides(8), boot.darkened(0.12))
	st.limb = 12

## a riding man's legs, thighs along the saddle and boots in the stirrups
static func riding_legs(st: Sculpt, hose := HOSE, boot := BOOT) -> void:
	st.limb = 7
	for sx in [-1.0, 1.0]:
		loft(st, [[Vector3(sx * 0.10, 1.665, 0.045), 0.098, 0.105], [Vector3(sx * 0.205, 1.605, -0.085), 0.090, 0.092],
			[Vector3(sx * 0.300, 1.485, -0.265), 0.066, 0.068], [Vector3(sx * 0.325, 1.455, -0.300), 0.060, 0.064]], sides(9), hose, Vector2.ZERO, false)
		loft(st, [[Vector3(sx * 0.325, 1.485, -0.295), 0.074, 0.080], [Vector3(sx * 0.332, 1.37, -0.278), 0.066, 0.076],
			[Vector3(sx * 0.340, 1.18, -0.232), 0.050, 0.056], [Vector3(sx * 0.340, 1.03, -0.195), 0.052, 0.058]], sides(9), boot)
		loft(st, [[Vector3(sx * 0.340, 0.99, -0.125), 0.044, 0.042], [Vector3(sx * 0.340, 0.995, -0.20), 0.060, 0.052],
			[Vector3(sx * 0.342, 0.975, -0.295), 0.052, 0.036], [Vector3(sx * 0.343, 0.97, -0.34), 0.022, 0.018]], sides(8), boot.darkened(0.12))

## the trunk of a man, lifted by `off`: shirt or mail, tabard with its stripe, plates, belt, shoulders
static func torso(st: Sculpt, off: Vector3, armour := MAIL, heavy := false, tabard := true, coat := TEAM) -> void:
	st.limb = 7 if st.mounted else 12
	var P := func(y: float, z: float) -> Vector3: return off + Vector3(0, y, z)
	var under: Color = armour if tabard else coat
	loft(st, [[P.call(0.87, 0.0), 0.185, 0.130], [P.call(1.02, 0.0), 0.166, 0.118], [P.call(1.18, -0.004), 0.196, 0.140],
		[P.call(1.32, -0.004), 0.228, 0.150], [P.call(1.41, 0.004), 0.226, 0.134], [P.call(1.465, 0.008), 0.150, 0.100],
		[P.call(1.495, 0.008), 0.066, 0.066]], sides(14), under)
	# skirt of mail or of the doublet below the belt
	loft(st, [[P.call(1.00, 0.0), 0.182, 0.132], [P.call(0.88, 0.0), 0.212, 0.156], [P.call(0.76, 0.0), 0.226, 0.170]], sides(14), under.darkened(0.06), Vector2.ZERO, false)
	if tabard:
		var rings := [[P.call(0.715, 0.0), 0.240, 0.182], [P.call(0.86, 0.0), 0.222, 0.166], [P.call(1.02, 0.0), 0.176, 0.128],
			[P.call(1.18, -0.004), 0.208, 0.150], [P.call(1.32, -0.004), 0.240, 0.160], [P.call(1.405, 0.004), 0.226, 0.140]]
		loft(st, rings, sides(14), coat, Vector2.ZERO, false)
		# the stripe down the breast and the back
		for side in [-1.0, 1.0]:
			var rows: Array = []
			for r in rings:
				var cc: Vector3 = r[0]
				var rz: float = r[2]
				var z: float = cc.z + side * (rz + 0.006)
				rows.append([Vector3(-0.047, cc.y, z - side * 0.004), Vector3(0.0, cc.y, z), Vector3(0.047, cc.y, z - side * 0.004)])
			cloth(st, rows, ACCENT, Vector2.ZERO, Vector3(0, 0, side))
	if heavy:
		loft(st, [[P.call(1.03, -0.006), 0.184, 0.140], [P.call(1.16, -0.012), 0.216, 0.164], [P.call(1.30, -0.014), 0.248, 0.176],
			[P.call(1.39, -0.004), 0.236, 0.154], [P.call(1.44, 0.004), 0.180, 0.118]], sides(14), STEEL, Vector2.ZERO, false)
		if lv() < 2:
			prism(st, P.call(1.38, -0.164), P.call(1.08, -0.170), Vector2(0.010, 0.010), Vector2(0.008, 0.008), 4, STEEL.lightened(0.15))
			lathe(st, off + Vector3(0, 1.43, 0.006), [Vector2(0.118, 0.0), Vector2(0.075, 0.062)], 12, STEEL.lightened(0.08))
	# belt and buckle
	loft(st, [[P.call(0.975, 0.0), 0.192, 0.144], [P.call(1.035, 0.0), 0.186, 0.140]], sides(14), LEATHER, Vector2.ZERO, false)
	if lv() == 0:
		box(st, P.call(1.005, -0.145), Vector3(0.062, 0.056, 0.016), GOLD)
		box(st, P.call(1.005, -0.150), Vector3(0.030, 0.026, 0.012), DARK)
		ellipsoid(st, off + Vector3(0.17, 0.94, 0.05), Vector3(0.052, 0.068, 0.055), LEATHER.darkened(0.2), Vector2.ZERO, 7, 4)
	for sx in [-1.0, 1.0]:
		var sh := off + Vector3(sx * 0.245, 1.385, 0.002)
		ellipsoid(st, sh, Vector3(0.100, 0.076, 0.102), STEEL if heavy else armour, Vector2.ZERO, 10, 5)
		if heavy and lv() < 2:
			lathe(st, sh + Vector3(sx * 0.012, -0.062, 0), [Vector2(0.092, 0.0), Vector2(0.086, 0.052)], 10, STEEL.darkened(0.1))
	if lv() < 2:
		prism(st, P.call(1.47, 0.006), P.call(1.545, 0.004), Vector2(0.056, 0.056), Vector2(0.050, 0.052), 8, SKIN, Vector2.ZERO, false)

## an arm bent at the elbow, the hand closed
static func arm(st: Sculpt, shoulder: Vector3, elbow: Vector3, hand: Vector3, upper: Color, fore: Color, glove := SKIN, uv := Vector2.ZERO) -> void:
	var down := (elbow - shoulder).normalized()
	loft(st, [[shoulder - down * 0.035, 0.044, 0.044], [shoulder.lerp(elbow, 0.18), 0.066, 0.066], [shoulder.lerp(elbow, 0.68), 0.051, 0.053], [elbow, 0.047, 0.049]], sides(8), upper, uv, false)
	var wrist := hand.lerp(elbow, 0.17)
	loft(st, [[elbow, 0.049, 0.049], [elbow.lerp(wrist, 0.3), 0.053, 0.053], [wrist, 0.033, 0.034]], sides(8), fore, uv, false)
	if lv() < 2:
		lathe(st, wrist + Vector3(0, -0.02, 0), [Vector2(0.040, 0.0), Vector2(0.048, 0.04)], 8, fore.darkened(0.25), uv)
	var out := (hand - wrist).normalized()
	loft(st, [[wrist, 0.031, 0.031], [hand, 0.045, 0.043], [hand + out * 0.045, 0.034, 0.032]], sides(7), glove, uv)
	if lv() == 0:
		prism(st, hand + Vector3(0, 0.03, 0.0), hand + out * 0.035 + Vector3(0, 0.045, 0.0), Vector2(0.015, 0.015), Vector2(0.012, 0.012), 5, glove.darkened(0.05), uv)

## legs, torso in the tabard, neck and head with a helmet, the left arm
static func body(st: Sculpt, helm := "kettle", armour := MAIL, heavy := false, tabard := true, coat := TEAM) -> void:
	st.mounted = false
	legs(st, HOSE if not heavy else HOSE.darkened(0.12))
	torso(st, Vector3.ZERO, armour, heavy, tabard, coat)
	st.limb = 12
	st.swell = 1.19
	st.swell_at = Vector3(0, 1.5, 0)
	head(st, Vector3(0, 1.64, 0), helm == "")
	helmet(st, helm, Vector3(0, 1.69, 0))
	st.swell = 1.0
	# left arm, bent forward at the elbow (it holds the shield or the bow)
	st.limb = 10
	arm(st, Vector3(-0.262, 1.385, 0.0), Vector3(-0.31, 1.135, 0.022), Vector3(-0.30, 1.005, -0.195), armour, coat if tabard else armour)
	st.limb = 12

## the right arm, which thrusts (UV.x = 1), hand at `hand`
static func right_arm(st: Sculpt, hand := Vector3(0.31, 1.0, -0.2), armour := MAIL, sleeve := TEAM) -> void:
	var elbow := Vector3(0.325, 1.135, 0.022)
	if hand.y > 1.4:
		elbow = Vector3(0.37, 1.34, 0.07)
	elif hand.x < 0.22:
		elbow = Vector3(0.33, 1.16, -0.06)
	arm(st, Vector3(0.262, 1.385, 0.0), elbow, hand, armour, sleeve, SKIN, ARM)

## the right arm of a rider, raised to hold a weapon
static func rider_arm(st: Sculpt, sleeve: Color, armour := MAIL) -> void:
	arm(st, Vector3(0.262, 2.125, 0.022), Vector3(0.325, 1.885, 0.044), Vector3(0.32, 1.92, -0.21), armour, sleeve, SKIN, ARM)

# ---------------------------------------------------------------- shields

## a heater shield on the left side: curved, pointed below, team field, accent pale, steel rim
static func shield(st: Sculpt, c: Vector3, h := 0.66, w := 0.48, field := TEAM, pale := ACCENT) -> void:
	var keep := st.limb
	if not st.mounted:
		st.limb = 10
	var rows := [[0.50, 0.50], [0.22, 0.50], [-0.06, 0.50], [-0.25, 0.40], [-0.40, 0.24], [-0.50, 0.0]]
	if lv() == 2:
		rows = [[0.50, 0.50], [-0.06, 0.50], [-0.50, 0.0]]
	var cols := [-1.0, -0.30, 0.30, 1.0]
	var bend := w * 0.16
	# turned a little towards the enemy, as a man carries it
	var turn := Basis(Vector3.UP, -0.95)
	var at := func(row: Array, u: float, x: float) -> Vector3:
		return c + turn * Vector3(x - bend * (1.0 - u * u) + bend * 0.5, float(row[0]) * h, u * float(row[1]) * w)
	for side in 2:
		var x := -0.035 if side == 0 else 0.005
		var out := turn * (Vector3(-1, 0, 0) if side == 0 else Vector3(1, 0, 0))
		for k in cols.size() - 1:
			var grid: Array = []
			for r in rows:
				grid.append([at.call(r, cols[k], x), at.call(r, cols[k + 1], x)])
			var colour: Color = LEATHER if side == 1 else (pale if k == 1 else field)
			cloth(st, grid, colour, Vector2.ZERO, out)
	if lv() < 2:
		var rim: Array = []
		for r in rows:
			rim.append(at.call(r, -1.0, -0.015))
		for r in range(rows.size() - 1, -1, -1):
			rim.append(at.call(rows[r], 1.0, -0.015))
		for k in rim.size():
			var a: Vector3 = rim[k]
			var b: Vector3 = rim[(k + 1) % rim.size()]
			if a.distance_to(b) > 0.02:
				prism(st, a, b, Vector2(0.024, 0.024), Vector2(0.024, 0.024), 5, STEEL.darkened(0.15), Vector2.ZERO, false)
		ellipsoid(st, c + turn * Vector3(-0.045 - bend * 0.5, h * 0.12, 0), Vector3(0.045, 0.06, 0.045), STEEL, Vector2.ZERO, 8, 4)
	st.limb = keep

## a round buckler: domed team field, steel rim and boss
static func rotella(st: Sculpt, c: Vector3, r := 0.28) -> void:
	var keep := st.limb
	if not st.mounted:
		st.limb = 10
	var n := sides(14)
	var turn := Basis(Vector3.UP, -0.95)
	var out := turn * Vector3(-1, 0, 0)
	var mid := c + turn * Vector3(-0.075, 0, 0)
	var half: Array = []
	var rim: Array = []
	for k in n:
		var a := TAU * k / n
		var d := Vector3(0, sin(a), cos(a))
		half.append(c + turn * (Vector3(-0.055, 0, 0) + d * r * 0.6))
		rim.append(c + turn * (d * r))
	for k in n:
		var j := (k + 1) % n
		var nh: Vector3 = turn * (Vector3(-1.0, 0, 0) + (turn.inverse() * ((half[k] as Vector3) - c)) * Vector3(0, 1, 1) * 1.2).normalized()
		var nj: Vector3 = turn * (Vector3(-1.0, 0, 0) + (turn.inverse() * ((half[j] as Vector3) - c)) * Vector3(0, 1, 1) * 1.2).normalized()
		_tri(st, mid, half[k], half[j], out, nh, nj, TEAM, Vector2.ZERO)
		var nr: Vector3 = turn * (Vector3(-0.8, 0, 0) + (turn.inverse() * ((rim[k] as Vector3) - c)) * Vector3(0, 1, 1) * 2.2).normalized()
		var ns: Vector3 = turn * (Vector3(-0.8, 0, 0) + (turn.inverse() * ((rim[j] as Vector3) - c)) * Vector3(0, 1, 1) * 2.2).normalized()
		var colour: Color = ACCENT if (k * 4 / n) % 2 == 0 else TEAM
		_tri(st, half[k], rim[k], rim[j], nh, nr, ns, colour, Vector2.ZERO)
		_tri(st, half[k], rim[j], half[j], nh, ns, nj, colour, Vector2.ZERO)
		_tri(st, c + turn * Vector3(0.02, 0, 0), rim[j], rim[k], -out, -out, -out, LEATHER, Vector2.ZERO)
		if lv() < 2:
			prism(st, rim[k], rim[j], Vector2(0.02, 0.02), Vector2(0.02, 0.02), 5, STEEL.darkened(0.1), Vector2.ZERO, false)
	ellipsoid(st, c + turn * Vector3(-0.08, 0, 0), Vector3(0.065, 0.085, 0.065), STEEL, Vector2.ZERO, 10, 5)
	st.limb = keep

# ---------------------------------------------------------------- the horse

## a coat the shader picks for each animal: 0 any, 0.5 dark ones, 1 light ones
static func herd(family := 0.0) -> Color:
	return Color(0, family, 0, 0)

static func horse_part(name: String) -> Array:
	if _horse_pack == null:
		_horse_pack = load("res://assets/models/horse.res")
	return _horse_pack.parts["%s/%d" % [name, lv()]]

## the horse and its tack. `hc` is a coat colour, or `herd()`. `barded` adds the long cloth.
## `o`: "plate" steel, "saddle" (default true), "cloth_col"/"hem_col" to dye the long cloth,
## "pinto" a second colour in patches.
static func horse(st: Sculpt, hc: Color, barded: bool, o := {}) -> void:
	var keep := st.limb
	var mixed := hc.a == 0.0
	var patch: Color = o.get("pinto", Color(0, 0, 0, 0))
	var paint := func(c: Color, p: Vector3) -> Color:
		if c.a > 0.9 or c.a < 0.8:
			return c
		var shade := c.r
		var kind := c.g
		if mixed:
			return Color(shade, kind, hc.g, 0.85)
		var base := hc
		if patch.a > 0.0 and sin(p.z * 6.3 + 1.2) + sin(p.y * 7.9 - p.x * 5.0) + sin(p.z * 3.1 + p.x * 9.0) > 0.9:
			base = patch
		var points := base.darkened(0.55) if base.get_luminance() < 0.6 else base.darkened(0.28)
		var out := base.lerp(points, clampf(kind * 2.0, 0.0, 1.0)) if kind < 0.75 else base
		out *= shade
		out.a = 0.5
		return out
	st.add_arrays(horse_part("body"), paint)
	st.add_arrays(horse_part("mane"), paint)
	if o.get("saddle", true):
		st.add_arrays(horse_part("saddle"), paint)
		if not barded:
			st.add_arrays(horse_part("blanket"), paint)
		if lv() == 0:
			if not barded:
				st.add_arrays(horse_part("straps"), paint)
			st.add_arrays(horse_part("bridle"), paint)
	if barded:
		var cc: Color = o.get("cloth_col", TEAM)
		var hem: Color = o.get("hem_col", ACCENT)
		st.add_arrays(horse_part("caparison"), func(c: Color, _p: Vector3) -> Color:
			if c.r > 0.9 and c.g < 0.1 and c.b > 0.9:
				return cc
			if c.r < 0.1 and c.g > 0.9 and c.b > 0.9:
				return hem
			return c)
	if o.get("plate", false):
		st.add_arrays(horse_part("headplate"))
		if not barded:
			st.add_arrays(horse_part("plate"))
	st.limb = keep

## a rider seated on the saddle (the horse does the walking)
static func rider(st: Sculpt, helm: String, coat: Color, heavy: bool) -> void:
	st.mounted = true
	riding_legs(st, HOSE if not heavy else STEEL.darkened(0.2))
	torso(st, Vector3(0, 0.74, 0.02), STEEL if heavy else MAIL, heavy, true, coat)
	st.limb = 7
	st.swell = 1.19
	st.swell_at = Vector3(0, 2.25, 0.02)
	head(st, Vector3(0, 2.39, 0.02))
	helmet(st, helm, Vector3(0, 2.44, 0.02))
	st.swell = 1.0
	# the left hand holds the reins
	arm(st, Vector3(-0.262, 2.125, 0.022), Vector3(-0.318, 1.885, 0.05), Vector3(-0.17, 1.80, -0.23), MAIL, coat)

# ---------------------------------------------------------------- weapons shared by the models

## an upright shaft with a leaf-shaped head, for men standing at ease
static func upright(st: Sculpt, x: float, z: float, foot: float, tip: float, thick := 0.022, uv := Vector2(1, 0)) -> void:
	prism(st, Vector3(x, foot, z), Vector3(x, tip, z), Vector2(thick, thick), Vector2(thick * 0.85, thick * 0.85), 7, WOOD, uv, false)
	spearhead(st, [Vector3(x, tip, z), Vector3.UP], 0.28, 0.048)

## a crest of feathers on a helmet
static func plume(st: Sculpt, at: Vector3, col: Color) -> void:
	loft(st, [[at + Vector3(0, 0.0, -0.01), 0.018, 0.024], [at + Vector3(0, 0.13, 0.03), 0.040, 0.060], [at + Vector3(0, 0.16, 0.12), 0.046, 0.070],
		[at + Vector3(0, 0.10, 0.22), 0.034, 0.052], [at + Vector3(0, 0.0, 0.27), 0.006, 0.010]], sides(8), col)

## a blade from the right hand: `len` long, `wide` at the root
static func blade(st: Sculpt, pose: bool, len: float, wide: float, hand := Vector3(0.31, 1.0, -0.22), hilt := STEEL) -> void:
	var root := hand + Vector3(0, 0.02, -0.14)
	var tip := root + (Vector3(0.06, len * 0.98, -len * 0.18) if pose else Vector3(0, 0.03, -len))
	var dir := (tip - root).normalized()
	prism(st, root - dir * 0.17, root, Vector2(0.021, 0.021), Vector2(0.021, 0.021), 6, DARK, ARM)
	ellipsoid(st, root - dir * 0.19, Vector3(0.03, 0.03, 0.03), hilt, ARM, 6, 4)
	var cross := dir.cross(Vector3.UP).normalized() if absf(dir.y) < 0.9 else Vector3.RIGHT
	prism(st, root - cross * (0.045 + wide * 1.9), root + cross * (0.045 + wide * 1.9), Vector2(0.016, 0.016), Vector2(0.016, 0.016), 5, hilt, ARM)
	var mid := root.lerp(tip, 0.78)
	prism(st, root, mid, Vector2(wide, 0.009), Vector2(wide * 0.74, 0.007), 4, STEEL.lightened(0.2), ARM, false)
	prism(st, mid, tip, Vector2(wide * 0.74, 0.007), Vector2(0.002, 0.002), 4, STEEL.lightened(0.2), ARM, false)

## a pole arm: upright at ease, levelled in the field. Returns where the head sits.
static func pole(st: Sculpt, pose: bool, length: float, hand := Vector3(0.31, 1.0, -0.2), thick := 0.022) -> Array:
	if pose:
		var tip := Vector3(hand.x + 0.01, 0.1 + length, hand.z - 0.04)
		prism(st, Vector3(hand.x + 0.01, 0.1, hand.z - 0.04), tip, Vector2(thick, thick), Vector2(thick * 0.85, thick * 0.85), 7, WOOD, ARM, false)
		return [tip, Vector3.UP]
	var a := hand + Vector3(0, -0.05, length * 0.3)
	var b := hand + Vector3(0, 0.05, -length * 0.7)
	prism(st, a, b, Vector2(thick, thick), Vector2(thick * 0.85, thick * 0.85), 7, WOOD, ARM, false)
	return [b, Vector3(0, 0, -1)]

static func spearhead(st: Sculpt, at: Array, long := 0.28, wide := 0.045) -> void:
	var p: Vector3 = at[0]
	var d: Vector3 = at[1]
	var q := p + d * long * 0.35
	prism(st, p, q, Vector2(wide * 0.45, wide * 0.3), Vector2(wide, wide * 0.25), 4, STEEL.lightened(0.15), ARM, false)
	prism(st, q, p + d * long, Vector2(wide, wide * 0.25), Vector2(0.002, 0.002), 4, STEEL.lightened(0.15), ARM, false)

## a bow held in the left hand, from `low` to `high`, with the string
static func longbow(st: Sculpt, low: float, high: float, wood := WOOD) -> void:
	for e in [high, low]:
		var mid := Vector3(-0.3, lerpf(1.01, e, 0.55), -0.215)
		prism(st, Vector3(-0.3, 1.01, -0.215), mid, Vector2(0.024, 0.024), Vector2(0.018, 0.018), 6, wood, Vector2.ZERO, false)
		prism(st, mid, Vector3(-0.3, e, -0.09), Vector2(0.018, 0.018), Vector2(0.009, 0.009), 6, wood, Vector2.ZERO, false)
	if lv() < 2:
		prism(st, Vector3(-0.3, high, -0.09), Vector3(-0.3, low, -0.09), Vector2(0.004, 0.004), Vector2(0.004, 0.004), 3, Color(0.9, 0.88, 0.8), Vector2.ZERO, false)

static func quiver(st: Sculpt) -> void:
	quiver_at(st, Vector3(0.14, 0.95, 0.2))

static func quiver_at(st: Sculpt, at: Vector3) -> void:
	var top := at + Vector3(0.06, 0.52, 0.045)
	prism(st, at, top, Vector2(0.055, 0.055), Vector2(0.072, 0.072), 8, LEATHER)
	if lv() < 2:
		prism(st, top, top + Vector3(0.004, 0.012, 0.002), Vector2(0.08, 0.08), Vector2(0.08, 0.08), 8, LEATHER.darkened(0.3), Vector2.ZERO, false)
		for k in 3:
			var q := top + Vector3((k - 1) * 0.026, 0.01, (k % 2) * 0.022 - 0.01)
			prism(st, q, q + Vector3(0.008, 0.11, 0.002), Vector2(0.006, 0.006), Vector2(0.006, 0.006), 3, WOOD, Vector2.ZERO, false)
			box(st, q + Vector3(0.007, 0.095, 0.002), Vector3(0.006, 0.07, 0.038), Color(0.92, 0.9, 0.84))

static func crossbow(st: Sculpt, y: float, heavy := false) -> void:
	prism(st, Vector3(0.12, y, -0.05), Vector3(0.12, y + 0.02, -0.8), Vector2(0.036, 0.042), Vector2(0.028, 0.028), 6, WOOD.darkened(0.1 if heavy else 0.0), ARM)
	var half := 0.4 if heavy else 0.34
	var iron := STEEL.darkened(0.25) if heavy else DARK
	for sx in [-1.0, 1.0]:
		var mid := Vector3(0.12 + sx * half * 0.6, y + 0.02, -0.775)
		prism(st, Vector3(0.12, y + 0.02, -0.80), mid, Vector2(0.024, 0.02), Vector2(0.018, 0.016), 5, iron, ARM, false)
		prism(st, mid, Vector3(0.12 + sx * half, y + 0.02, -0.70), Vector2(0.018, 0.016), Vector2(0.009, 0.009), 5, iron, ARM, false)
		if lv() < 2:
			prism(st, Vector3(0.12 + sx * half, y + 0.02, -0.70), Vector3(0.12, y + 0.04, -0.52), Vector2(0.004, 0.004), Vector2(0.004, 0.004), 3, Color(0.85, 0.82, 0.72), ARM, false)
	box(st, Vector3(0.12, y - 0.04, -0.84), Vector3(0.1, 0.09, 0.025), STEEL, ARM)

## an early gun: an iron barrel with bands on a wooden stock, and the match smoking
static func handgun(st: Sculpt, pose: bool, long: float, bands := DARK) -> void:
	var back := Vector3(0.16, 1.12, 0.12)
	var mid := Vector3(0.16, 1.2, -0.3)
	var muzzle := Vector3(0.16, 1.24, -0.3 - long)
	if pose:
		back = Vector3(0.3, 0.72, -0.2)
		mid = Vector3(0.32, 1.12, -0.26)
		muzzle = Vector3(0.36, 1.12 + long, -0.32)
	prism(st, back, mid, Vector2(0.05, 0.07), Vector2(0.035, 0.04), 6, WOOD, ARM)
	prism(st, mid, muzzle, Vector2(0.036, 0.036), Vector2(0.032, 0.032), 8, DARK.lightened(0.15), ARM)
	for k in 3:
		var q := mid.lerp(muzzle, 0.15 + 0.4 * k)
		prism(st, q, q + (muzzle - mid).normalized() * 0.035, Vector2(0.045, 0.045), Vector2(0.045, 0.045), 8, bands, ARM)
	if lv() < 2:
		ellipsoid(st, mid + Vector3(-0.05, 0.06, 0), Vector3(0.025, 0.025, 0.025), Color(1.0, 0.55, 0.2), ARM, 5, 3)
		ellipsoid(st, Vector3(-0.2, 0.9, 0.14), Vector3(0.06, 0.09, 0.05), LEATHER.darkened(0.15), Vector2.ZERO, 6, 3)

static func axe_head(st: Sculpt, at: Array, big := 1.0, col := STEEL) -> void:
	var p: Vector3 = at[0]
	var d: Vector3 = at[1]
	var side := Vector3(1, 0, 0) if d.y > 0.5 else Vector3(0, 1, 0)
	var thin := d.cross(side).normalized() * 0.013
	var back := p - d * 0.18
	# a bearded blade: narrow at the socket, wide and curved at the edge
	for face in [1.0, -1.0]:
		var rows: Array = []
		for k in 5:
			var u := (k - 2) / 2.0
			rows.append([back + d * u * 0.06 * big + thin * face, back + side * 0.13 * big + d * u * 0.12 * big + thin * face,
				back + side * (0.24 - u * u * 0.05) * big + d * u * 0.17 * big])
		cloth(st, rows, col, ARM, thin * face)
	prism(st, back, back - side * 0.16 * big, Vector2(0.028, 0.028), Vector2(0.004, 0.004), 4, col, ARM)
	spearhead(st, [p, d], 0.26 * big, 0.026)

## puffed and slashed sleeves, the pride of the men with the great swords
static func puffs(st: Sculpt) -> void:
	for sx in [-0.3, 0.3]:
		ellipsoid(st, Vector3(sx, 1.28, 0.0), Vector3(0.115, 0.13, 0.115), TEAM, Vector2.ZERO, 10, 5)
		if lv() < 2:
			for k in 5:
				var a := TAU * k / 5.0
				loft(st, [[Vector3(sx + cos(a) * 0.07, 1.39, sin(a) * 0.07), 0.012, 0.012], [Vector3(sx + cos(a) * 0.113, 1.28, sin(a) * 0.113), 0.020, 0.020],
					[Vector3(sx + cos(a) * 0.07, 1.17, sin(a) * 0.07), 0.012, 0.012]], 5, ACCENT, Vector2.ZERO, false)

## a long cloak from the shoulders, falling in folds
static func cloak(st: Sculpt, col: Color, top := 1.42, bottom := 0.55, z := 0.0, spread := 0.37) -> void:
	var rows: Array = []
	var nr := 5 if lv() < 2 else 3
	var nc := 7 if lv() < 2 else 4
	for j in nr:
		var t := float(j) / (nr - 1)
		var y := lerpf(top + 0.02, bottom, t)
		var half := lerpf(0.23, spread, sqrt(t))
		var line: Array = []
		for i in nc:
			var u := -1.0 + 2.0 * i / (nc - 1)
			var fold := sin(u * 7.0) * 0.03 * t
			line.append(Vector3(u * half, y, z + lerpf(0.13, 0.30, t) - u * u * lerpf(0.09, 0.06, t) + fold))
		rows.append(line)
	cloth(st, rows, col, Vector2.ZERO, Vector3.BACK)

# ---------------------------------------------------------------- soldiers

## `pose`: weapons held upright, as for a portrait (the field models level them at the enemy)
static func soldier(kind: String, pose := false) -> ArrayMesh:
	var st := _st()
	match kind:
		"recruit":
			body(st, "", CLOTH, false, false, Color(0.82, 0.76, 0.62))
			right_arm(st, Vector3(0.31, 1.02, -0.2), CLOTH, Color(0.82, 0.76, 0.62))
			loft(st, [[Vector3(0, 0.975, 0), 0.197, 0.149], [Vector3(0, 1.045, 0), 0.19, 0.145]], sides(12), TEAM, Vector2.ZERO, false)
			if pose:
				upright(st, 0.32, -0.23, 0.1, 2.05, 0.024)
			else:
				prism(st, Vector3(0.31, 0.95, 0.6), Vector3(0.31, 1.03, -1.2), Vector2(0.024, 0.024), Vector2(0.02, 0.02), 6, WOOD, ARM, false)
				spearhead(st, [Vector3(0.31, 1.03, -1.2), Vector3(0, 0, -1)], 0.22, 0.03)
		"rotella":
			body(st, "sallet", MAIL, true)
			plume(st, Vector3(0, 1.88, 0.0), ACCENT)
			right_arm(st, Vector3(0.31, 1.02, -0.22))
			blade(st, pose, 0.72, 0.034, Vector3(0.31, 1.02, -0.22), GOLD)
			rotella(st, Vector3(-0.4, 1.12, -0.2), 0.3)
		"pavise":
			body(st, "sallet", MAIL, true)
			right_arm(st, Vector3(0.16, 1.2, -0.3))
			crossbow(st, 1.22)
			# the great pavise planted beside him
			st.limb = 0
			shield(st, Vector3(-0.52, 0.74, -0.16), 1.38, 0.62)
			prism(st, Vector3(-0.5, 0.02, -0.16), Vector3(-0.5, 0.1, -0.16), Vector2(0.03, 0.03), Vector2(0.05, 0.05), 5, STEEL)
		"gendarme":
			horse(st, herd(0.5), true, {"plate": true})
			rider(st, "great", TEAM, true)
			plume(st, Vector3(0, 2.66, 0.0), Color(0.9, 0.9, 0.86))
			arm(st, Vector3(0.262, 2.125, 0.022), Vector3(0.325, 1.885, 0.044), Vector3(0.32, 1.92, -0.21), STEEL, STEEL, STEEL, ARM)
			if pose:
				upright(st, 0.34, -0.22, 1.1, 3.9, 0.036)
				cloth(st, [[Vector3(0.34, 3.72, -0.25), Vector3(0.34, 3.70, -0.70)], [Vector3(0.34, 3.44, -0.25), Vector3(0.34, 3.52, -0.70)]], TEAM, ARM, Vector3.RIGHT)
			else:
				prism(st, Vector3(0.33, 1.92, 0.7), Vector3(0.33, 2.0, -3.0), Vector2(0.045, 0.045), Vector2(0.025, 0.025), 7, GOLD, ARM, false)
				spearhead(st, [Vector3(0.33, 2.0, -3.0), Vector3(0, 0, -1)], 0.22, 0.035)
			lathe(st, Vector3(0.33, 1.92, -0.32), [Vector2(0.0, -0.1), Vector2(0.13, 0.0), Vector2(0.05, 0.1)], 8, GOLD, ARM)
			shield(st, Vector3(-0.42, 1.93, -0.08), 0.58, 0.44)
		"sword":
			body(st, "sallet", MAIL, true)
			right_arm(st, Vector3(0.31, 1.0, -0.22))
			blade(st, pose, 0.82, 0.032)
			shield(st, Vector3(-0.42, 1.1, -0.18))
		"spear":
			body(st, "kettle")
			right_arm(st, Vector3(0.31, 1.0, -0.2))
			if pose:
				upright(st, 0.32, -0.23, 0.1, 2.45)
			else:
				prism(st, Vector3(0.31, 0.95, 0.9), Vector3(0.31, 1.05, -1.7), Vector2(0.022, 0.022), Vector2(0.02, 0.02), 6, WOOD, ARM, false)
				spearhead(st, [Vector3(0.31, 1.05, -1.7), Vector3(0, 0, -1)], 0.3, 0.045)
			shield(st, Vector3(-0.42, 1.1, -0.16), 0.62, 0.44)
		"militia":
			body(st, "straw", CLOTH, false, false, Color(0.5, 0.42, 0.32))
			right_arm(st, Vector3(0.31, 1.0, -0.2), CLOTH, TEAM)
			loft(st, [[Vector3(0, 1.16, -0.004), 0.205, 0.148], [Vector3(0, 1.28, -0.004), 0.228, 0.158]], sides(12), TEAM, Vector2.ZERO, false)
			var top := Vector3(0.32, 1.85, -0.23) if pose else Vector3(0.31, 1.04, -1.25)
			var foot := Vector3(0.32, 0.1, -0.23) if pose else Vector3(0.31, 0.95, 0.6)
			prism(st, foot, top, Vector2(0.022, 0.022), Vector2(0.02, 0.02), 6, WOOD, ARM, false)
			var d := (top - foot).normalized()
			var side := Vector3(0, 0, -1) if pose else Vector3.UP
			loft(st, [[top, 0.016, 0.016], [top + d * 0.14 + side * 0.04, 0.010, 0.040], [top + d * 0.28 + side * 0.13, 0.003, 0.012]], 5, STEEL, ARM)
			prism(st, top, top + d * 0.2 - side * 0.04, Vector2(0.012, 0.012), Vector2(0.003, 0.003), 4, STEEL, ARM)
		"halberd":
			body(st, "barbute", MAIL, true)
			right_arm(st, Vector3(0.3, 1.05, -0.2))
			var butt := Vector3(0.32, 0.1, -0.28) if pose else Vector3(0.3, 0.2, -0.5)
			var tip := Vector3(0.48, 2.1, -0.28) if pose else Vector3(0.3, 2.6, -0.55)
			prism(st, butt, tip, Vector2(0.024, 0.024), Vector2(0.022, 0.022), 7, WOOD, ARM, false)
			axe_head(st, [tip, (tip - butt).normalized()], 1.1)
		"xbow":
			body(st, "kettle")
			right_arm(st, Vector3(0.14, 1.22, -0.3))
			crossbow(st, 1.24)
			# the pavise slung on the back
			cloth(st, [[Vector3(-0.30, 1.66, 0.21), Vector3(0, 1.68, 0.27), Vector3(0.30, 1.66, 0.21)], [Vector3(-0.30, 0.68, 0.22), Vector3(0, 0.66, 0.29), Vector3(0.30, 0.68, 0.22)]], TEAM)
			cloth(st, [[Vector3(-0.07, 1.62, 0.278), Vector3(0.07, 1.62, 0.278)], [Vector3(-0.07, 0.72, 0.298), Vector3(0.07, 0.72, 0.298)]], ACCENT)
		"pike":
			body(st, "barbute", MAIL, true)
			right_arm(st, Vector3(0.26, 1.28, -0.22))
			if pose:
				upright(st, 0.27, -0.24, 0.1, 3.9)
			else:
				prism(st, Vector3(0.24, 1.25, 1.2), Vector3(0.24, 1.38, -3.7), Vector2(0.022, 0.022), Vector2(0.018, 0.018), 6, WOOD, ARM, false)
				spearhead(st, [Vector3(0.24, 1.38, -3.7), Vector3(0, 0, -1)], 0.28, 0.03)
		"archer":
			body(st, "hood", Color(0.42, 0.38, 0.3), false, true, TEAM)
			right_arm(st, Vector3(0.12, 1.3, -0.15), Color(0.42, 0.38, 0.3))
			longbow(st, 0.22, 1.82)
			quiver(st)
		"cav", "knight", "captain":
			var hc := herd(0.0)
			if kind == "knight":
				hc = herd(0.5)
			elif kind == "captain":
				hc = Color(0.88, 0.86, 0.82)
			horse(st, hc, kind != "cav")
			rider(st, "great" if kind != "cav" else "sallet", TEAM if kind != "captain" else GOLD, kind != "cav")
			rider_arm(st, TEAM if kind != "captain" else GOLD, STEEL if kind != "cav" else MAIL)
			if kind == "knight":
				if pose:
					upright(st, 0.34, -0.22, 1.1, 3.8, 0.032)
				else:
					prism(st, Vector3(0.33, 1.92, 0.7), Vector3(0.33, 2.0, -2.9), Vector2(0.04, 0.04), Vector2(0.025, 0.025), 7, WOOD.lightened(0.1), ARM, false)
					spearhead(st, [Vector3(0.33, 2.0, -2.9), Vector3(0, 0, -1)], 0.2, 0.03)
				lathe(st, Vector3(0.33, 1.92, -0.32), [Vector2(0.0, -0.1), Vector2(0.12, 0.0), Vector2(0.045, 0.1)], 8, STEEL, ARM)
				shield(st, Vector3(-0.42, 1.93, -0.08), 0.55, 0.42)
			elif kind == "cav":
				if pose:
					upright(st, 0.34, -0.22, 1.1, 3.3)
					cloth(st, [[Vector3(0.34, 3.2, -0.24), Vector3(0.34, 3.16, -0.62)], [Vector3(0.34, 2.96, -0.24), Vector3(0.34, 3.02, -0.62)]], TEAM, ARM, Vector3.RIGHT)
				else:
					prism(st, Vector3(0.33, 1.95, 0.6), Vector3(0.33, 2.05, -2.0), Vector2(0.022, 0.022), Vector2(0.02, 0.02), 6, WOOD, ARM, false)
					spearhead(st, [Vector3(0.33, 2.05, -2.0), Vector3(0, 0, -1)], 0.26, 0.04)
					cloth(st, [[Vector3(0.33, 2.04, -1.95), Vector3(0.33, 2.26, -1.62)], [Vector3(0.33, 2.03, -1.78), Vector3(0.33, 2.14, -1.55)]], TEAM, ARM, Vector3.RIGHT)
			else:
				blade(st, pose, 0.9, 0.032, Vector3(0.32, 1.92, -0.2), GOLD)
				cloak(st, Color(0.68, 0.1, 0.09), 2.14, 1.42, 0.03, 0.4)
				plume(st, Vector3(0, 2.68, 0.02), Color(0.85, 0.14, 0.1))
		"javelin":
			body(st, "cap", CLOTH, false, true, TEAM)
			right_arm(st, Vector3(0.34, 1.62, -0.05), CLOTH)
			var a := Vector3(0.34, 1.55, 0.75) if not pose else Vector3(0.34, 0.55, -0.1)
			var b := Vector3(0.34, 1.75, -0.95) if not pose else Vector3(0.36, 2.35, -0.06)
			prism(st, a, b, Vector2(0.016, 0.016), Vector2(0.014, 0.014), 6, WOOD.lightened(0.12), ARM, false)
			spearhead(st, [b, (b - a).normalized()], 0.2, 0.03)
			# two more javelins in the shield hand
			for dx in [-0.05, 0.04]:
				prism(st, Vector3(-0.3 + dx, 0.45, -0.18), Vector3(-0.3 + dx * 2.0, 2.0, -0.2), Vector2(0.013, 0.013), Vector2(0.012, 0.012), 4, WOOD.lightened(0.12))
				spearhead(st, [Vector3(-0.3 + dx * 2.0, 2.0, -0.2), Vector3.UP], 0.14, 0.022)
			rotella(st, Vector3(-0.38, 1.05, -0.14), 0.2)
		"mace":
			body(st, "kettle", MAIL, true)
			lathe(st, Vector3(0, 1.38, 0), [Vector2(0.2, 0.0), Vector2(0.1, 0.1)], 12, STEEL.darkened(0.1), Vector2.ZERO, 0.75)
			right_arm(st, Vector3(0.32, 1.06, -0.22))
			var head_at := Vector3(0.4, 1.78, -0.34) if pose else Vector3(0.32, 1.36, -0.66)
			prism(st, Vector3(0.32, 0.98, -0.2), head_at, Vector2(0.026, 0.026), Vector2(0.026, 0.026), 6, WOOD.darkened(0.2), ARM, false)
			ellipsoid(st, head_at, Vector3(0.08, 0.09, 0.08), STEEL.darkened(0.1), ARM, 10, 6)
			for k in 6:
				var ang := TAU * k / 6.0
				var out := Vector3(cos(ang), 0, sin(ang))
				prism(st, head_at + out * 0.06, head_at + out * 0.15, Vector2(0.032, 0.032), Vector2(0.004, 0.004), 4, STEEL, ARM)
			rotella(st, Vector3(-0.4, 1.1, -0.18), 0.25)
		"marine":
			body(st, "bandana", CLOTH, false, true, TEAM)
			for y in [1.10, 1.22]:
				loft(st, [[Vector3(0, y - 0.025, -0.004), 0.214 if y > 1.2 else 0.2, 0.156 if y > 1.2 else 0.146], [Vector3(0, y + 0.025, -0.004), 0.222 if y > 1.2 else 0.208, 0.16 if y > 1.2 else 0.15]], sides(14), ACCENT, Vector2.ZERO, false)
			right_arm(st, Vector3(0.31, 1.0, -0.22), CLOTH)
			# a short curved blade
			var hand := Vector3(0.31, 1.0, -0.24)
			prism(st, hand + Vector3(-0.08, 0, -0.12), hand + Vector3(0.08, 0, -0.12), Vector2(0.018, 0.018), Vector2(0.018, 0.018), 5, GOLD, ARM)
			var m1 := hand + (Vector3(0.05, 0.45, -0.18) if pose else Vector3(0, 0.0, -0.5))
			var m2 := m1 + (Vector3(0.12, 0.3, 0.0) if pose else Vector3(0, 0.18, -0.3))
			prism(st, hand + Vector3(0, 0.02, -0.12), m1, Vector2(0.035, 0.008), Vector2(0.045, 0.008), 4, STEEL.lightened(0.18), ARM, false)
			prism(st, m1, m2, Vector2(0.045, 0.008), Vector2(0.004, 0.003), 4, STEEL.lightened(0.18), ARM, false)
			rotella(st, Vector3(-0.38, 1.08, -0.18), 0.24)
		"longbow":
			body(st, "sallet", MAIL, false, true, TEAM)
			right_arm(st, Vector3(0.12, 1.32, -0.15))
			longbow(st, 0.06, 2.42, WOOD.lightened(0.2))
			quiver(st)
			# arrows stuck in the ground, ready
			st.limb = 0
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
			plume(st, Vector3(0.05, 1.93, 0.0), ACCENT)
			right_arm(st, Vector3(0.16, 1.12, -0.3))
			var h0 := Vector3(0.14, 1.12, -0.28)
			var tip0 := Vector3(0.62, 2.62, 0.1) if pose else Vector3(-0.35, 2.1, -1.3)
			var dir0 := (tip0 - h0).normalized()
			var cr := dir0.cross(Vector3.UP).normalized()
			prism(st, h0 - dir0 * 0.32, h0 + dir0 * 0.12, Vector2(0.024, 0.024), Vector2(0.024, 0.024), 6, LEATHER.darkened(0.2), ARM)
			ellipsoid(st, h0 - dir0 * 0.34, Vector3(0.036, 0.036, 0.036), STEEL.darkened(0.1), ARM, 6, 4)
			prism(st, h0 + dir0 * 0.14 - cr * 0.19, h0 + dir0 * 0.14 + cr * 0.19, Vector2(0.024, 0.024), Vector2(0.024, 0.024), 5, STEEL.darkened(0.1), ARM)
			prism(st, h0 + dir0 * 0.16, h0.lerp(tip0, 0.86), Vector2(0.056, 0.011), Vector2(0.04, 0.008), 4, STEEL.lightened(0.18), ARM, false)
			prism(st, h0.lerp(tip0, 0.86), tip0, Vector2(0.04, 0.008), Vector2(0.002, 0.002), 4, STEEL.lightened(0.18), ARM, false)
		"mxbow":
			horse(st, herd(0.0), false)
			rider(st, "sallet", TEAM, false)
			rider_arm(st, TEAM)
			crossbow(st, 1.92)
			quiver_at(st, Vector3(0.28, 1.35, 0.4))
		"stradiot":
			horse(st, herd(1.0), false)
			rider(st, "tallcap", Color(0.78, 0.72, 0.6), false)
			cloak(st, TEAM, 2.15, 1.36, 0.06, 0.42)
			rider_arm(st, TEAM, CLOTH)
			if pose:
				upright(st, 0.34, -0.22, 1.1, 3.6, 0.018)
				prism(st, Vector3(0.34, 1.1, -0.22), Vector3(0.34, 0.86, -0.22), Vector2(0.02, 0.02), Vector2(0.002, 0.002), 4, STEEL, ARM)
			else:
				prism(st, Vector3(0.33, 1.9, 1.0), Vector3(0.33, 2.1, -1.9), Vector2(0.018, 0.018), Vector2(0.016, 0.016), 5, WOOD, ARM, false)
				spearhead(st, [Vector3(0.33, 2.1, -1.9), Vector3(0, 0, -1)], 0.22, 0.035)
			rotella(st, Vector3(-0.42, 1.9, -0.06), 0.24)
		"silverguard":
			body(st, "great", STEEL, true, true, TEAM)
			plume(st, Vector3(0, 1.94, 0.0), Color(0.95, 0.95, 0.92))
			cloak(st, Color(0.9, 0.89, 0.85))
			right_arm(st, Vector3(0.31, 1.02, -0.2), STEEL, STEEL)
			var at := pole(st, pose, 2.4 if pose else 2.6)
			axe_head(st, at, 0.9, STEEL.lightened(0.15))
			shield(st, Vector3(-0.44, 1.02, -0.16), 1.0, 0.56)
		"brokenlance":
			body(st, "armet", STEEL, true, false, STEEL)
			cloth(st, [[Vector3(-0.13, 1.34, -0.19), Vector3(0, 1.35, -0.2), Vector3(0.13, 1.34, -0.19)], [Vector3(-0.13, 0.84, -0.19), Vector3(0, 0.82, -0.2), Vector3(0.13, 0.84, -0.19)]], TEAM, Vector2.ZERO, Vector3.FORWARD)
			plume(st, Vector3(0, 1.94, 0.02), Color(0.82, 0.14, 0.1))
			for sx in [-0.28, 0.28]:
				ellipsoid(st, Vector3(sx, 1.4, 0), Vector3(0.13, 0.1, 0.13), STEEL.lightened(0.08), Vector2.ZERO, 10, 5)
			right_arm(st, Vector3(0.31, 1.04, -0.22), STEEL, STEEL)
			var at := pole(st, pose, 2.0, Vector3(0.31, 1.04, -0.22), 0.028)
			var top: Vector3 = at[0]
			var d: Vector3 = at[1]
			var sdir := Vector3(1, 0, 0) if pose else Vector3(0, 1, 0)
			prism(st, top - d * 0.14, top - d * 0.14 + sdir * 0.18, Vector2(0.06, 0.06), Vector2(0.075, 0.075), 6, STEEL.darkened(0.1), ARM)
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
				ellipsoid(st, Vector3(sx, 1.4, 0), Vector3(0.14, 0.1, 0.14), DARK.lightened(0.1), Vector2.ZERO, 10, 5)
				for k in 3:
					prism(st, Vector3(sx, 1.44, (k - 1) * 0.08), Vector3(sx * 1.55, 1.58, (k - 1) * 0.13), Vector2(0.025, 0.025), Vector2(0.002, 0.002), 4, STEEL)
			right_arm(st, Vector3(0.2, 1.1, -0.28), DARK.lightened(0.2), TEAM)
			var h1 := Vector3(0.18, 1.1, -0.26)
			var end1 := Vector3(0.42, 2.3, -0.1) if pose else Vector3(-0.1, 1.9, -1.0)
			var d1 := (end1 - h1).normalized()
			prism(st, h1 - d1 * 0.45, end1, Vector2(0.03, 0.03), Vector2(0.028, 0.028), 6, WOOD.darkened(0.25), ARM)
			axe_head(st, [end1 + d1 * 0.12, d1], 1.5, STEEL.darkened(0.05))
		"aurato":
			body(st, "gilded", MAIL, true, true, TEAM)
			plume(st, Vector3(0.02, 1.94, 0.0), Color(0.96, 0.94, 0.86))
			loft(st, [[Vector3(0, 1.03, -0.01), 0.19, 0.148], [Vector3(0, 1.18, -0.016), 0.222, 0.172], [Vector3(0, 1.32, -0.018), 0.254, 0.184],
				[Vector3(0, 1.40, -0.006), 0.238, 0.16]], sides(14), GOLD.darkened(0.08), Vector2.ZERO, false)
			right_arm(st, Vector3(0.2, 1.14, -0.28) if not pose else Vector3(0.32, 1.1, -0.24))
			handgun(st, pose, 0.95, GOLD)
			prism(st, Vector3(-0.28, 0.0, -0.26), Vector3(-0.3, 1.04, -0.22), Vector2(0.018, 0.018), Vector2(0.018, 0.018), 4, WOOD)
			prism(st, Vector3(-0.3, 1.04, -0.22), Vector3(-0.38, 1.18, -0.22), Vector2(0.015, 0.015), Vector2(0.006, 0.006), 4, GOLD)
			prism(st, Vector3(-0.3, 1.04, -0.22), Vector3(-0.22, 1.18, -0.22), Vector2(0.015, 0.015), Vector2(0.006, 0.006), 4, GOLD)
		"ironpike":
			body(st, "armet", Color(0.3, 0.32, 0.36), true, false, Color(0.26, 0.28, 0.32))
			loft(st, [[Vector3(0, 1.24, -0.012), 0.24, 0.178], [Vector3(0, 1.31, -0.014), 0.256, 0.184]], sides(14), TEAM, Vector2.ZERO, false)
			for sx in [-0.27, 0.27]:
				ellipsoid(st, Vector3(sx, 1.4, 0), Vector3(0.13, 0.1, 0.13), Color(0.22, 0.23, 0.27), Vector2.ZERO, 10, 5)
			right_arm(st, Vector3(0.26, 1.28, -0.22), Color(0.3, 0.32, 0.36), Color(0.26, 0.28, 0.32))
			var at := pole(st, pose, 4.3, Vector3(0.26, 1.28, -0.22))
			spearhead(st, at, 0.34, 0.035)
			var q: Vector3 = at[0] - (at[1] as Vector3) * 0.32
			if pose:
				cloth(st, [[q + Vector3(0.0, 0.1, 0), q + Vector3(0.36, 0.08, 0)], [q + Vector3(0.0, -0.1, 0), q + Vector3(0.36, -0.04, 0)]], ACCENT, ARM, Vector3.BACK)
			else:
				cloth(st, [[q + Vector3(0, 0.0, -0.18), q + Vector3(0, 0.0, 0.18)], [q + Vector3(0, -0.22, -0.12), q + Vector3(0, -0.18, 0.2)]], ACCENT, ARM, Vector3.RIGHT)
		"brenta":
			horse(st, herd(0.5), true, {"cloth_col": Color(0.38, 0.44, 0.16), "hem_col": GOLD})
			rider(st, "plumedhat", TEAM, true)
			rider_arm(st, TEAM, STEEL)
			crossbow(st, 1.92, true)
			quiver_at(st, Vector3(0.3, 1.35, 0.4))
		"forester":
			body(st, "hood", Color(0.2, 0.3, 0.18), false, true, TEAM)
			cloak(st, Color(0.17, 0.25, 0.15), 1.44, 0.5)
			lathe(st, Vector3(0, 1.33, 0.004), [Vector2(0.285, 0.0), Vector2(0.20, 0.07), Vector2(0.11, 0.14)], 12, Color(0.42, 0.34, 0.26), Vector2.ZERO, 0.74)
			right_arm(st, Vector3(0.12, 1.32, -0.15), Color(0.28, 0.34, 0.2))
			longbow(st, 0.12, 2.28, Color(0.3, 0.2, 0.13))
			quiver(st)
			prism(st, Vector3(-0.2, 0.98, -0.14), Vector3(-0.26, 0.55, -0.16), Vector2(0.02, 0.02), Vector2(0.02, 0.02), 5, WOOD)
			prism(st, Vector3(-0.26, 0.55, -0.16), Vector3(-0.34, 0.56, -0.16), Vector2(0.05, 0.016), Vector2(0.075, 0.008), 4, STEEL)
		"reefman":
			body(st, "sailor", CLOTH, false, true, TEAM)
			for k in 3:
				var y := 1.08 + k * 0.11
				loft(st, [[Vector3(0, y, -0.004), 0.196 + k * 0.02, 0.146 + k * 0.01], [Vector3(0, y + 0.045, -0.004), 0.208 + k * 0.02, 0.154 + k * 0.008]], sides(14), Color(0.92, 0.9, 0.85), Vector2.ZERO, false)
			right_arm(st, Vector3(0.32, 1.2, -0.18), CLOTH)
			var at := pole(st, pose, 2.1, Vector3(0.32, 1.2, -0.18))
			var top: Vector3 = at[0]
			var d: Vector3 = at[1]
			var sdir := Vector3(1, 0, 0) if pose else Vector3(0, 1, 0)
			prism(st, top - sdir * 0.12, top + sdir * 0.12, Vector2(0.018, 0.018), Vector2(0.018, 0.018), 4, STEEL.darkened(0.15), ARM)
			for k in [-0.12, 0.0, 0.12]:
				prism(st, top + sdir * k, top + sdir * k + d * 0.27, Vector2(0.018, 0.018), Vector2(0.003, 0.003), 4, STEEL.lightened(0.12), ARM)
			# the net over the left shoulder
			if lv() < 2:
				for k in 4:
					prism(st, Vector3(-0.34, 1.42, -0.1 + k * 0.07), Vector3(-0.42 - k * 0.02, 0.72, -0.2 + k * 0.1), Vector2(0.01, 0.01), Vector2(0.01, 0.01), 3, Color(0.72, 0.66, 0.5))
				for k in 4:
					prism(st, Vector3(-0.36 - k * 0.018, 1.28 - k * 0.15, -0.14), Vector3(-0.36 - k * 0.018, 1.2 - k * 0.15, 0.16), Vector2(0.009, 0.009), Vector2(0.009, 0.009), 3, Color(0.72, 0.66, 0.5))
		"bandit":
			body(st, "bandana", LEATHER, false, false, Color(0.34, 0.28, 0.2))
			prism(st, Vector3(-0.2, 1.42, -0.11), Vector3(0.18, 1.02, -0.15), Vector2(0.03, 0.02), Vector2(0.03, 0.02), 4, LEATHER.darkened(0.3))
			right_arm(st, Vector3(0.32, 1.04, -0.22), LEATHER, Color(0.34, 0.28, 0.2))
			var end2 := Vector3(0.4, 1.72, -0.36) if pose else Vector3(0.32, 1.34, -0.72)
			var from2 := Vector3(0.32, 0.96, -0.2)
			prism(st, from2, end2, Vector2(0.024, 0.024), Vector2(0.034, 0.034), 6, WOOD.darkened(0.1), ARM)
			axe_head(st, [end2 + (end2 - from2).normalized() * 0.1, (end2 - from2).normalized()], 0.7, STEEL.darkened(0.35))
		"brigand":
			body(st, "hood", LEATHER, false, false, Color(0.36, 0.3, 0.2))
			cloak(st, Color(0.3, 0.24, 0.17), 1.42, 0.7)
			right_arm(st, Vector3(0.12, 1.3, -0.15), LEATHER, Color(0.36, 0.3, 0.2))
			longbow(st, 0.5, 1.62, WOOD.darkened(0.15))
			quiver(st)
		"peasant":
			body(st, "straw", CLOTH, false, false, Color(0.62, 0.56, 0.42))
			right_arm(st, Vector3(0.28, 1.05, -0.16), CLOTH, Color(0.62, 0.56, 0.42))
			prism(st, Vector3(0.28, 0.5, -0.4), Vector3(0.28, 1.5, 0.1), Vector2(0.02, 0.02), Vector2(0.02, 0.02), 6, WOOD, ARM, false)
			loft(st, [[Vector3(0.28, 0.50, -0.40), 0.014, 0.03], [Vector3(0.28, 0.44, -0.50), 0.016, 0.07], [Vector3(0.28, 0.36, -0.55), 0.004, 0.10]], 5, STEEL.darkened(0.2), ARM)
		_:
			# the soldiers of the far cultures: one builder, driven by a table
			TroopModels.build(st, kind, pose)
	return st.commit()

## a person for a portrait: shoulders and head; `look` picks the headgear and the dress
static func bust(look: String, female := false) -> ArrayMesh:
	var st := _st()
	beardless = female or look == "young"
	match look:
		"captain":
			body(st, "", MAIL, true)
			cloak(st, Color(0.5, 0.09, 0.07), 1.42, 0.8)
			lathe(st, Vector3(0, 1.43, 0.004), [Vector2(0.105, 0.0), Vector2(0.075, 0.07)], 12, STEEL)
		"soldier":
			body(st, "sallet", MAIL, true)
		"guard":
			body(st, "barbute", MAIL, true)
		"merchant":
			body(st, "cap", CLOTH, false, true, TEAM)
			lathe(st, Vector3(0, 1.35, 0.004), [Vector2(0.27, 0.0), Vector2(0.19, 0.07), Vector2(0.11, 0.12)], 12, LEATHER.lightened(0.15), Vector2.ZERO, 0.7)
		"scout":
			body(st, "hood", Color(0.42, 0.38, 0.3), false, true, TEAM)
		"friar":
			body(st, "", Color(0.34, 0.25, 0.17), false, false, Color(0.36, 0.27, 0.18))
			ellipsoid(st, Vector3(0, 1.46, 0.07), Vector3(0.17, 0.09, 0.14), Color(0.3, 0.22, 0.15), Vector2.ZERO, 10, 5)
		"farmer":
			body(st, "straw", CLOTH, false, false, Color(0.6, 0.52, 0.38))
		_:
			# nobles: a rich gown, a fur collar and a chain of office
			body(st, "", TEAM, false, true, TEAM)
			lathe(st, Vector3(0, 1.34, 0.004), [Vector2(0.275, 0.0), Vector2(0.20, 0.07), Vector2(0.105, 0.12)], 14, Color(0.86, 0.82, 0.74), Vector2.ZERO, 0.72)
			for k in 7:
				var a := PI * (0.15 + 0.7 * k / 6.0)
				ellipsoid(st, Vector3(cos(a) * 0.15, 1.36 - sin(a) * 0.14, -0.19), Vector3(0.022, 0.022, 0.012), GOLD, Vector2.ZERO, 5, 3)
	if female:
		var top := Vector3(0, 1.67, 0)
		for sx in [-0.115, 0.115]:
			loft(st, [[top + Vector3(sx * 0.8, 0.06, 0.01), 0.03, 0.06], [top + Vector3(sx, -0.08, 0.03), 0.048, 0.09], [top + Vector3(sx * 1.05, -0.2, 0.02), 0.02, 0.05]], sides(9), HAIR)
		ellipsoid(st, top + Vector3(0, -0.07, 0.11), Vector3(0.13, 0.19, 0.07), HAIR, Vector2.ZERO, 10, 6)
		ellipsoid(st, top + Vector3(0, 0.08, 0.01), Vector3(0.135, 0.085, 0.14), HAIR, Vector2.ZERO, 10, 5)
		lathe(st, top + Vector3(0, 0.07, 0.01), [Vector2(0.137, 0.0), Vector2(0.126, 0.03)], 14, GOLD)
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
	loft(st, [[Vector3(0, 1.0, 0.72), 0.14, 0.2], [Vector3(0, 0.98, 0.52), 0.31, 0.34], [Vector3(0, 0.9, 0.0), 0.33, 0.35],
		[Vector3(0, 0.98, -0.5), 0.29, 0.34], [Vector3(0, 1.02, -0.68), 0.17, 0.24]], 9, hide)
	ellipsoid(st, Vector3(0.14, 1.06, 0.1), Vector3(0.2, 0.2, 0.3), Color(0.92, 0.9, 0.86), Vector2.ZERO, 7, 4)
	loft(st, [[Vector3(0, 1.06, -0.62), 0.15, 0.19], [Vector3(0, 1.02, -0.9), 0.12, 0.14], [Vector3(0, 0.9, -1.08), 0.11, 0.11], [Vector3(0, 0.85, -1.18), 0.09, 0.075]], 8, hide)
	ellipsoid(st, Vector3(0, 0.85, -1.2), Vector3(0.095, 0.075, 0.06), Color(0.8, 0.62, 0.55), Vector2.ZERO, 7, 4)
	for sx in [-1.0, 1.0]:
		prism(st, Vector3(sx * 0.08, 1.14, -0.9), Vector3(sx * 0.24, 1.22, -0.88), Vector2(0.02, 0.02), Vector2(0.008, 0.008), 4, Color(0.9, 0.86, 0.76))
	for lx in [-0.18, 0.18]:
		for lz in [-0.46, 0.5]:
			prism(st, Vector3(lx, 0.78, lz), Vector3(lx, 0.0, lz), Vector2(0.075, 0.085), Vector2(0.05, 0.055), 6, hide.darkened(0.15), LEG)
	prism(st, Vector3(0, 1.1, 0.72), Vector3(0, 0.5, 0.8), Vector2(0.02, 0.02), Vector2(0.03, 0.03), 4, hide.darkened(0.2))
	return st.commit()
