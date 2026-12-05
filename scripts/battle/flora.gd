class_name Flora
extends RefCounted
## Trees, bushes, grass and stones built in code for the foliage shader (no imported assets).
## Vertex colour = base colour; UV.y = sway (0 at the root, 1 at the top of the crown).
## Crowns are clusters of lumps whose normals point away from the crown centre: soft, leafy light.
## `lod`: 0 = close (battle), 1 = medium, 2 = far (campaign map).

const BARK := Color(0.33, 0.25, 0.18)
const BARK_GREY := Color(0.5, 0.48, 0.44)
const LEAF := Color(0.25, 0.42, 0.14)
const LEAF_DARK := Color(0.13, 0.27, 0.13)
const NEEDLE := Color(0.11, 0.24, 0.16)
const OLIVE := Color(0.43, 0.5, 0.36)

static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static var ao_now := 0.0   # crown occlusion written into UV.x by lump() (0 = none)

static func _v(st: SurfaceTool, p: Vector3, n: Vector3, col: Color, sway: float) -> void:
	st.set_color(col)
	st.set_uv(Vector2(ao_now, sway))
	st.set_normal(n)
	st.add_vertex(p)

## one triangle, wound so that its face looks along `n` (Godot: clockwise seen from the front)
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3,
		ca: Color, cb: Color, cc: Color, sa: float, sb: float, sc: float) -> void:
	var face := (b - a).cross(c - a)
	if face.dot(na + nb + nc) > 0.0:
		_v(st, a, na, ca, sa); _v(st, c, nc, cc, sc); _v(st, b, nb, cb, sb)
	else:
		_v(st, a, na, ca, sa); _v(st, b, nb, cb, sb); _v(st, c, nc, cc, sc)

## a tapered, slightly bent trunk or branch from `a` to `b`
static func limb(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, col: Color, seg: int, h_top: float) -> void:
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(axis).normalized()
	var top := col.lightened(0.08)
	for i in seg:
		var t0 := TAU * float(i) / seg
		var t1 := TAU * float(i + 1) / seg
		var d0 := side * cos(t0) + up * sin(t0)
		var d1 := side * cos(t1) + up * sin(t1)
		var s0 := clampf(a.y / h_top, 0.0, 1.0) * 0.6
		var s1 := clampf(b.y / h_top, 0.0, 1.0) * 0.6
		var shade := 0.8 + 0.2 * cos(t0 - 0.8)
		var c0 := Color(col.r * shade, col.g * shade, col.b * shade)
		var c1 := Color(top.r * shade, top.g * shade, top.b * shade)
		_tri(st, a + d0 * r0, a + d1 * r0, b + d1 * r1, d0, d1, d1, c0, c0, c1, s0, s0, s1)
		_tri(st, a + d0 * r0, b + d1 * r1, b + d0 * r1, d0, d1, d0, c0, c1, c1, s0, s1, s1)

## a leafy lump: jittered sphere, normals bent away from the crown centre
static func lump(st: SurfaceTool, c: Vector3, r: Vector3, col: Color, rng: RandomNumberGenerator, crown: Vector3,
		h_top: float, seg := 7, rings := 5, jag := 0.16) -> void:
	var pts: Array = []
	for j in rings + 1:
		var row: Array = []
		var phi := PI * float(j) / rings
		for i in seg:
			var th := TAU * (float(i) + (0.5 if j % 2 == 1 else 0.0)) / seg
			var k := 1.0 if (j == 0 or j == rings) else rng.randf_range(1.0 - jag, 1.0 + jag)
			row.append(c + Vector3(sin(phi) * cos(th) * r.x * k, cos(phi) * r.y * k, sin(phi) * sin(th) * r.z * k))
		pts.append(row)
	var light := col.lightened(0.12)
	var under := col.darkened(0.25)
	for j in rings:
		for i in seg:
			var q := [pts[j][i], pts[j][(i + 1) % seg], pts[j + 1][i], pts[j + 1][(i + 1) % seg]]
			var ns: Array = []
			var cs: Array = []
			var ss: Array = []
			for p in q:
				var pv: Vector3 = p
				var n := ((pv - crown).normalized() * 0.7 + (pv - c).normalized() * 0.3).normalized()
				ns.append(n)
				var up := clampf(n.y * 0.5 + 0.5, 0.0, 1.0)
				var cl := under.lerp(light, up)
				var jit := rng.randf_range(-0.03, 0.03)
				cs.append(Color(cl.r + jit, cl.g + jit * 1.4, cl.b + jit * 0.5))
				ss.append(clampf(pv.y / h_top, 0.0, 1.0))
			# occlusion: deep inside and low in the crown is darker, the sunny outer top is bright
			var mid: Vector3 = (q[0] + q[3]) * 0.5
			var outer := clampf((mid - crown).length() / maxf(0.5, r.x + (c - crown).length()), 0.0, 1.0)
			ao_now = clampf(0.25 + 0.45 * outer + 0.3 * ((ns[0] as Vector3).y * 0.5 + 0.5), 0.2, 1.0)
			if j > 0:
				_tri(st, q[0], q[1], q[2], ns[0], ns[1], ns[2], cs[0], cs[1], cs[2], ss[0], ss[1], ss[2])
			if j < rings - 1:
				_tri(st, q[1], q[3], q[2], ns[1], ns[3], ns[2], cs[1], cs[3], cs[2], ss[1], ss[3], ss[2])
	ao_now = 0.0

## a ring of drooping needles (one tier of a fir): star-shaped rim, tip on top
static func tier(st: SurfaceTool, y: float, r: float, h: float, col: Color, rng: RandomNumberGenerator, h_top: float, seg := 10) -> void:
	var tip := Vector3(0, y + h, 0)
	var rim: Array = []
	for i in seg * 2:
		var th := TAU * float(i) / (seg * 2) + rng.randf_range(-0.08, 0.08)
		var rr := r * (1.0 if i % 2 == 0 else 0.72) * rng.randf_range(0.9, 1.08)
		var dy := -0.25 * r if i % 2 == 0 else 0.05 * r
		rim.append(Vector3(cos(th) * rr, y + dy, sin(th) * rr))
	var inner := Vector3(0, y + h * 0.15, 0)
	var light := col.lightened(0.1)
	var dark := col.darkened(0.3)
	for i in rim.size():
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[(i + 1) % rim.size()]
		var na := Vector3(a.x, r * 0.8, a.z).normalized()
		var nb := Vector3(b.x, r * 0.8, b.z).normalized()
		var shade := 0.85 + 0.15 * cos(atan2(a.z, a.x) - 0.8)
		var cl := Color(light.r * shade, light.g * shade, light.b * shade)
		_tri(st, a, b, tip, na, nb, Vector3.UP, cl, cl, light, a.y / h_top, b.y / h_top, tip.y / h_top)
		_tri(st, a, inner, b, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, dark, dark, dark, a.y / h_top, inner.y / h_top, b.y / h_top)

# ---------------------------------------------------------------- trees

static func oak(seed := 1, lod := 0) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var h := 6.2
	var seg: int = [7, 5, 4][lod]
	limb(st, Vector3(0, -0.3, 0), Vector3(0.15, 2.6, 0.05), 0.34, 0.22, BARK, seg, h)
	if lod < 2:
		limb(st, Vector3(0.1, 2.0, 0.0), Vector3(1.3, 3.5, 0.4), 0.14, 0.07, BARK, 4, h)
		limb(st, Vector3(0.1, 2.3, 0.0), Vector3(-1.1, 3.7, -0.5), 0.13, 0.06, BARK, 4, h)
	var crown := Vector3(0.1, 4.1, 0)
	var n: int = [14, 6, 3][lod]
	var ls: Array = [[6, 4], [6, 4], [5, 3]][lod]
	lump(st, crown, Vector3(1.9, 1.45, 1.9), LEAF.darkened(0.1), rng, crown, h, ls[0], ls[1])
	for k in n - 1:
		var a := TAU * float(k) / (n - 1) * 2.0 + rng.randf_range(-0.3, 0.3)
		var up := rng.randf_range(-0.7, 1.4)
		var d := rng.randf_range(1.2, 1.9) * (1.0 - absf(up) * 0.18)
		var c := crown + Vector3(cos(a) * d, up, sin(a) * d)
		var s := rng.randf_range(0.7, 1.15) if lod == 0 else rng.randf_range(0.9, 1.35)
		var lc := LEAF.lerp(LEAF_DARK, rng.randf_range(0.0, 0.45)).lerp(Color(0.36, 0.48, 0.16), rng.randf_range(0.0, 0.3))
		lump(st, c, Vector3(s, s * 0.8, s), lc, rng, crown, h, ls[0], ls[1])
		if lod == 0 and k % 3 == 0:
			limb(st, Vector3(0.1, 2.6, 0.0), crown + (c - crown) * 0.6, 0.1, 0.04, BARK, 4, h)
	return st.commit()

static func fir(seed := 2, lod := 0) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var h := 8.4
	limb(st, Vector3(0, -0.3, 0), Vector3(0, 2.0, 0), 0.24, 0.18, BARK, [6, 5, 4][lod], h)
	var tiers: int = [7, 5, 3][lod]
	var seg: int = [10, 7, 5][lod]
	for k in tiers:
		var f := float(k) / tiers
		var y := 1.2 + f * 5.6
		var r := lerpf(2.1, 0.55, f)
		tier(st, y, r, lerpf(1.9, 1.5, f), NEEDLE.lerp(NEEDLE.lightened(0.15), f), rng, h, seg)
	return st.commit()

## the dark flame-shaped cypress of Italian hills
static func cypress(seed := 3, lod := 0) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var h := 9.0
	limb(st, Vector3(0, -0.3, 0), Vector3(0, 1.0, 0), 0.2, 0.16, BARK, 5, h)
	var col := Color(0.1, 0.22, 0.12)
	var n: int = [6, 4, 2][lod]
	var ls: Array = [[7, 5], [6, 4], [5, 3]][lod]
	for k in n:
		var f := float(k) / maxf(1.0, n - 1)
		var y := 2.2 + f * 5.2
		var r := lerpf(0.95, 0.35, f) * rng.randf_range(0.92, 1.08)
		lump(st, Vector3(rng.randf_range(-0.08, 0.08), y, 0), Vector3(r, 1.5 - f * 0.4, r), col.lerp(col.lightened(0.12), f), rng, Vector3(0, y, 0), h, ls[0], ls[1], 0.12)
	return st.commit()

## the stone pine: tall bare trunk and a wide flat umbrella
static func stone_pine(seed := 4, lod := 0) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var h := 8.5
	var seg: int = [6, 5, 4][lod]
	limb(st, Vector3(0, -0.3, 0), Vector3(0.4, 3.6, 0.1), 0.3, 0.22, Color(0.42, 0.28, 0.2), seg, h)
	limb(st, Vector3(0.4, 3.6, 0.1), Vector3(0.9, 6.0, 0.2), 0.22, 0.14, Color(0.42, 0.28, 0.2), seg, h)
	if lod < 2:
		limb(st, Vector3(0.7, 5.2, 0.15), Vector3(-0.9, 6.4, -0.3), 0.12, 0.07, BARK, 4, h)
		limb(st, Vector3(0.8, 5.6, 0.15), Vector3(2.0, 6.5, 0.8), 0.11, 0.06, BARK, 4, h)
	var crown := Vector3(0.6, 6.3, 0.1)
	var n: int = [7, 5, 3][lod]
	var ls: Array = [[8, 4], [6, 3], [5, 3]][lod]
	lump(st, crown + Vector3(0, 0.6, 0), Vector3(2.8, 0.9, 2.8), Color(0.17, 0.33, 0.16), rng, crown, h, ls[0], ls[1])
	for k in n - 1:
		var a := TAU * float(k) / (n - 1)
		var c := crown + Vector3(cos(a) * 2.0, rng.randf_range(0.0, 0.5), sin(a) * 2.0)
		lump(st, c, Vector3(1.5, 0.6, 1.5), Color(0.15, 0.3, 0.15).lightened(rng.randf_range(0.0, 0.1)), rng, crown - Vector3(0, 0.8, 0), h, ls[0], ls[1])
	return st.commit()

## a gnarled olive: short twisted trunks, silvery crown
static func olive(seed := 5, lod := 0) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var h := 4.2
	var seg: int = [6, 5, 4][lod]
	limb(st, Vector3(0, -0.3, 0), Vector3(0.3, 1.2, 0.1), 0.36, 0.26, BARK_GREY, seg, h)
	limb(st, Vector3(0.3, 1.2, 0.1), Vector3(-0.5, 2.2, -0.2), 0.2, 0.12, BARK_GREY, seg, h)
	limb(st, Vector3(0.3, 1.2, 0.1), Vector3(1.0, 2.1, 0.3), 0.2, 0.12, BARK_GREY, seg, h)
	var crown := Vector3(0.2, 2.6, 0)
	var n: int = [6, 4, 3][lod]
	var ls: Array = [[7, 4], [6, 3], [5, 3]][lod]
	for k in n:
		var a := TAU * float(k) / n + rng.randf()
		var c := crown + Vector3(cos(a) * 0.9, rng.randf_range(-0.2, 0.5), sin(a) * 0.9)
		lump(st, c, Vector3(1.1, 0.75, 1.1), OLIVE.lerp(OLIVE.darkened(0.2), rng.randf()), rng, crown, h, ls[0], ls[1], 0.22)
	return st.commit()

static func birch(seed := 6, lod := 0) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var h := 7.0
	limb(st, Vector3(0, -0.3, 0), Vector3(0.1, 4.6, 0), 0.17, 0.09, Color(0.86, 0.85, 0.8), [6, 5, 4][lod], h)
	var crown := Vector3(0.1, 4.8, 0)
	var n: int = [5, 4, 2][lod]
	var ls: Array = [[7, 5], [6, 4], [5, 3]][lod]
	for k in n:
		var f := float(k) / maxf(1.0, n - 1)
		var c := crown + Vector3(rng.randf_range(-0.5, 0.5), -1.0 + f * 2.2, rng.randf_range(-0.5, 0.5))
		lump(st, c, Vector3(1.1, 1.2, 1.1) * lerpf(1.0, 0.65, f), Color(0.42, 0.56, 0.22).lerp(Color(0.5, 0.6, 0.24), rng.randf()), rng, crown, h, ls[0], ls[1])
	return st.commit()

## tall poplar: a narrow column of light leaves (riverbanks)
static func poplar(seed := 7, lod := 0) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var h := 10.0
	limb(st, Vector3(0, -0.3, 0), Vector3(0, 2.0, 0), 0.22, 0.17, BARK_GREY, 5, h)
	var n: int = [5, 3, 2][lod]
	var ls: Array = [[7, 5], [6, 4], [5, 3]][lod]
	for k in n:
		var f := float(k) / maxf(1.0, n - 1)
		var y := 3.0 + f * 5.5
		var r := lerpf(1.25, 0.6, f)
		lump(st, Vector3(0, y, 0), Vector3(r, 1.9, r), Color(0.32, 0.47, 0.18).lightened(f * 0.08), rng, Vector3(0, y, 0), h, ls[0], ls[1])
	return st.commit()

static func bush(seed := 8, lod := 0) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var crown := Vector3(0, 0.3, 0)
	var n: int = [4, 3, 2][lod]
	for k in n:
		var a := TAU * float(k) / n + rng.randf()
		var c := crown + Vector3(cos(a) * 0.45, rng.randf_range(0.1, 0.4), sin(a) * 0.45)
		lump(st, c, Vector3(0.75, 0.6, 0.75), Color(0.22, 0.38, 0.15).lerp(Color(0.3, 0.42, 0.16), rng.randf()), rng, crown, 1.4, 6, 4, 0.22)
	return st.commit()

## a tuft of grass blades (and sometimes a few flowers): three crossed fans of thin triangles
static func tuft(seed := 9, flowers := false) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var base := Color(0.34, 0.48, 0.17)
	for k in 9:
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x)
		var o := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
		var hh := rng.randf_range(0.35, 0.7)
		var lean := d * rng.randf_range(0.1, 0.3)
		var c0 := base.darkened(0.2)
		var c1 := base.lightened(rng.randf_range(0.0, 0.2))
		_tri(st, o - side * 0.05, o + side * 0.05, o + lean + Vector3(0, hh, 0), Vector3.UP, Vector3.UP, Vector3.UP, c0, c0, c1, 0.0, 0.0, 1.0)
	if flowers:
		var fc: Color = [Color(0.95, 0.92, 0.85), Color(0.95, 0.8, 0.25), Color(0.62, 0.45, 0.8), Color(0.85, 0.25, 0.2)][seed % 4]
		for k in 3:
			var p := Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.45, 0.6), rng.randf_range(-0.3, 0.3))
			_tri(st, p + Vector3(-0.07, 0, -0.05), p + Vector3(0.07, 0, -0.05), p + Vector3(0, 0.02, 0.08), Vector3.UP, Vector3.UP, Vector3.UP, fc, fc, fc, 1.0, 1.0, 1.0)
	return st.commit()

## a boulder: jittered low sphere, flat faces, moss on top
static func stone(seed := 10, moss := true) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pts: Array = []
	var seg := 7
	var rings := 4
	for j in rings + 1:
		var row: Array = []
		var phi := PI * 0.5 * float(j) / rings
		for i in seg:
			var th := TAU * float(i) / seg
			var k := rng.randf_range(0.75, 1.15) if j < rings else 1.0
			row.append(Vector3(cos(phi) * cos(th) * k, sin(phi) * 0.65 * k - 0.15, cos(phi) * sin(th) * k * 0.8))
		pts.append(row)
	var rock := Color(0.52, 0.5, 0.46)
	for j in rings:
		for i in seg:
			var a: Vector3 = pts[j][i]
			var b: Vector3 = pts[j][(i + 1) % seg]
			var c: Vector3 = pts[j + 1][i]
			var d: Vector3 = pts[j + 1][(i + 1) % seg]
			for t in [[a, b, c], [b, d, c]]:
				var p0: Vector3 = t[0]
				var p1: Vector3 = t[1]
				var p2: Vector3 = t[2]
				var n := (p1 - p0).cross(p2 - p0).normalized()
				if n.dot((p0 + p1 + p2) / 3.0 - Vector3(0, -0.2, 0)) < 0.0:
					n = -n
				var cl := rock.lerp(rock.lightened(0.15), rng.randf())
				if moss and n.y > 0.6:
					cl = cl.lerp(Color(0.3, 0.4, 0.18), 0.55)
				cl = Color(cl.r * (0.8 + 0.2 * n.y), cl.g * (0.8 + 0.2 * n.y), cl.b * (0.8 + 0.2 * n.y))
				_tri(st, p0, p1, p2, n, n, n, cl, cl, cl, 0.0, 0.0, 0.0)
	return st.commit()

## a fallen trunk lying in the grass
static func log_mesh() -> ArrayMesh:
	var st := _st()
	limb(st, Vector3(-1.6, 0.25, 0), Vector3(1.6, 0.3, 0.2), 0.3, 0.24, BARK, 6, 4.0)
	return st.commit()

## chestnut: a broad dense dome, dark glossy leaves, a stout trunk
static func chestnut(seed := 11, lod := 0) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var h := 7.0
	limb(st, Vector3(0, -0.3, 0), Vector3(0.0, 2.2, 0.1), 0.48, 0.32, BARK.darkened(0.1), [7, 5, 4][lod], h)
	var crown := Vector3(0, 4.3, 0)
	var n: int = [12, 6, 3][lod]
	lump(st, crown, Vector3(2.5, 1.9, 2.5), Color(0.17, 0.32, 0.1), rng, crown, h, 7, 4)
	for k in n - 1:
		var a := TAU * float(k) / (n - 1) + rng.randf()
		var up := rng.randf_range(-0.4, 1.3)
		var c := crown + Vector3(cos(a) * 2.0, up, sin(a) * 2.0)
		var s := rng.randf_range(0.8, 1.2)
		lump(st, c, Vector3(s, s * 0.8, s), Color(0.18, 0.33, 0.11).lerp(Color(0.28, 0.42, 0.14), rng.randf()), rng, crown, h, 6, 4)
	return st.commit()

## weeping willow by the water: a short trunk and long hanging curtains of leaves
static func willow(seed := 12, lod := 0) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var h := 6.0
	limb(st, Vector3(0, -0.3, 0), Vector3(0.2, 2.6, 0), 0.32, 0.22, BARK_GREY.darkened(0.1), [6, 5, 4][lod], h)
	var crown := Vector3(0.2, 3.6, 0)
	lump(st, crown, Vector3(1.8, 1.2, 1.8), Color(0.42, 0.52, 0.22), rng, crown, h, 7, 4)
	var n: int = [12, 7, 4][lod]
	for k in n:
		var a := TAU * float(k) / n + rng.randf_range(-0.2, 0.2)
		var c := crown + Vector3(cos(a) * 1.7, -1.0, sin(a) * 1.7)
		lump(st, c, Vector3(0.55, 1.5, 0.55), Color(0.45, 0.56, 0.24).lerp(Color(0.36, 0.48, 0.2), rng.randf()), rng, crown + Vector3(0, 0.5, 0), h, 5, 4, 0.25)
	return st.commit()

## a fruit tree of the orchards: small round crown dotted with fruit
static func fruit_tree(seed := 13, lod := 0) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var h := 4.0
	limb(st, Vector3(0, -0.3, 0), Vector3(0.1, 1.4, 0), 0.16, 0.12, BARK, 5, h)
	limb(st, Vector3(0.1, 1.2, 0), Vector3(0.7, 2.1, 0.2), 0.08, 0.05, BARK, 4, h)
	limb(st, Vector3(0.1, 1.3, 0), Vector3(-0.6, 2.2, -0.2), 0.08, 0.05, BARK, 4, h)
	var crown := Vector3(0.1, 2.5, 0)
	for k in [6, 4, 2][lod]:
		var a := TAU * float(k) / 6.0 + rng.randf()
		lump(st, crown + Vector3(cos(a) * 0.7, rng.randf_range(-0.2, 0.5), sin(a) * 0.7), Vector3(0.85, 0.7, 0.85), Color(0.3, 0.46, 0.16).lerp(Color(0.38, 0.5, 0.18), rng.randf()), rng, crown, h, 6, 4)
	if lod < 2:
		var fruit: Color = [Color(0.85, 0.25, 0.15), Color(0.95, 0.6, 0.15), Color(0.9, 0.82, 0.3)][seed % 3]
		for k in 14:
			var t := rng.randf() * TAU
			var p := crown + Vector3(cos(t) * 1.25, rng.randf_range(-0.5, 0.6), sin(t) * 1.25)
			lump(st, p, Vector3(0.11, 0.11, 0.11), fruit, rng, p, h, 4, 3, 0.0)
	return st.commit()

## a grapevine on its stake (vineyard rows)
static func vine(seed := 14) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	limb(st, Vector3(0, -0.1, 0), Vector3(0, 1.5, 0), 0.04, 0.035, Color(0.5, 0.45, 0.38), 4, 1.6)
	limb(st, Vector3(0, -0.1, 0.05), Vector3(0.05, 0.9, 0.05), 0.06, 0.05, BARK, 4, 1.6)
	var crown := Vector3(0, 1.05, 0)
	for k in 4:
		lump(st, crown + Vector3(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.2, 0.3), rng.randf_range(-0.15, 0.15)), Vector3(0.38, 0.3, 0.26), Color(0.28, 0.44, 0.14).lerp(Color(0.4, 0.5, 0.16), rng.randf()), rng, crown, 1.6, 5, 3, 0.25)
	for k in 3:
		var p := crown + Vector3(rng.randf_range(-0.3, 0.3), -0.25, rng.randf_range(-0.18, 0.18))
		lump(st, p, Vector3(0.07, 0.13, 0.07), Color(0.3, 0.12, 0.28), rng, p, 1.6, 4, 3, 0.0)
	return st.commit()

## a row of vines one unit long along z (stretched per row), stakes at the ends, a wire of leaves
static func vine_row(seed := 18) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for z in [-0.5, 0.5]:
		limb(st, Vector3(0, -0.05, z), Vector3(0, 1.1, z), 0.03, 0.03, Color(0.5, 0.45, 0.38), 4, 1.2)
	for k in 6:
		var c := Vector3(rng.randf_range(-0.04, 0.04), 0.75 + rng.randf_range(-0.05, 0.08), -0.42 + k * 0.17)
		lump(st, c, Vector3(0.22, 0.26, 0.12), Color(0.28, 0.44, 0.14).lerp(Color(0.42, 0.5, 0.16), rng.randf()), rng, c - Vector3(0, 0.1, 0), 1.2, 5, 3, 0.25)
	return st.commit()

## a clump of ripe wheat: many thin stalks with heavy ears
static func wheat(seed := 15) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for k in 14:
		var o := Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35))
		var hh := rng.randf_range(0.8, 1.05)
		var lean := Vector3(rng.randf_range(-0.08, 0.08), 0, rng.randf_range(-0.08, 0.08))
		var c0 := Color(0.62, 0.52, 0.24)
		var c1 := Color(0.86, 0.72, 0.36).lerp(Color(0.78, 0.6, 0.28), rng.randf())
		_tri(st, o - Vector3(0.012, 0, 0), o + Vector3(0.012, 0, 0), o + lean + Vector3(0, hh, 0), Vector3.UP, Vector3.UP, Vector3.UP, c0, c0, c1, 0.0, 0.0, 1.0)
		var e := o + lean + Vector3(0, hh, 0)
		_tri(st, e + Vector3(-0.03, -0.14, 0), e + Vector3(0.03, -0.14, 0), e + Vector3(0, 0.04, 0), Vector3.UP, Vector3.UP, Vector3.UP, c1, c1, c1.lightened(0.1), 1.0, 1.0, 1.0)
		_tri(st, e + Vector3(0, -0.14, -0.03), e + Vector3(0, -0.14, 0.03), e + Vector3(0, 0.04, 0), Vector3.UP, Vector3.UP, Vector3.UP, c1.darkened(0.08), c1.darkened(0.08), c1, 1.0, 1.0, 1.0)
	return st.commit()

## reeds and rushes at the water's edge
static func reeds(seed := 16) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for k in 12:
		var o := Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
		var hh := rng.randf_range(1.1, 1.8)
		var lean := Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
		var c0 := Color(0.3, 0.38, 0.16)
		var c1 := Color(0.5, 0.56, 0.26)
		_tri(st, o - Vector3(0.025, 0, 0), o + Vector3(0.025, 0, 0), o + lean + Vector3(0, hh, 0), Vector3.UP, Vector3.UP, Vector3.UP, c0, c0, c1, 0.0, 0.0, 1.0)
		if k % 3 == 0:
			limb(st, o + lean * 0.8 + Vector3(0, hh * 0.78, 0), o + lean * 0.9 + Vector3(0, hh * 0.92, 0), 0.04, 0.035, Color(0.38, 0.26, 0.16), 4, hh)
	return st.commit()

## poppies, thistles and ferns: the wild plants of the meadow edges
static func wildflowers(kind: String, seed := 17) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	match kind:
		"poppy":
			for k in 7:
				var o := Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
				var hh := rng.randf_range(0.45, 0.7)
				_tri(st, o - Vector3(0.01, 0, 0), o + Vector3(0.01, 0, 0), o + Vector3(0, hh, 0), Vector3.UP, Vector3.UP, Vector3.UP, Color(0.3, 0.42, 0.16), Color(0.3, 0.42, 0.16), Color(0.3, 0.42, 0.16), 0.0, 0.0, 1.0)
				lump(st, o + Vector3(0, hh, 0), Vector3(0.07, 0.04, 0.07), Color(0.85, 0.12, 0.08), rng, o + Vector3(0, hh - 0.05, 0), 0.8, 5, 2, 0.1)
		"thistle":
			limb(st, Vector3(0, 0, 0), Vector3(0, 0.8, 0), 0.03, 0.02, Color(0.36, 0.44, 0.24), 4, 1.0)
			for k in 5:
				var a := TAU * k / 5.0
				_tri(st, Vector3(0, 0.1 + k * 0.12, 0), Vector3(cos(a) * 0.35, 0.2 + k * 0.12, sin(a) * 0.35), Vector3(cos(a + 0.4) * 0.2, 0.12 + k * 0.12, sin(a + 0.4) * 0.2), Vector3.UP, Vector3.UP, Vector3.UP, Color(0.42, 0.5, 0.32), Color(0.42, 0.5, 0.32), Color(0.42, 0.5, 0.32), 0.2, 0.4, 0.3)
			lump(st, Vector3(0, 0.86, 0), Vector3(0.08, 0.08, 0.08), Color(0.6, 0.38, 0.7), rng, Vector3(0, 0.8, 0), 1.0, 5, 3, 0.1)
		_:
			# fern: arching fronds
			for k in 7:
				var a := TAU * k / 7.0 + rng.randf() * 0.3
				var d := Vector3(cos(a), 0, sin(a))
				var side := Vector3(-d.z, 0, d.x) * 0.12
				var tip := d * 0.75 + Vector3(0, 0.35, 0)
				var mid := d * 0.4 + Vector3(0, 0.5, 0)
				var g := Color(0.22, 0.4, 0.14).lerp(Color(0.3, 0.46, 0.16), rng.randf())
				_tri(st, Vector3.ZERO, mid + side, mid - side, Vector3.UP, Vector3.UP, Vector3.UP, g.darkened(0.2), g, g, 0.0, 0.6, 0.6)
				_tri(st, mid + side, tip, mid - side, Vector3.UP, Vector3.UP, Vector3.UP, g, g.lightened(0.1), g, 0.6, 1.0, 0.6)
	return st.commit()

## very simple trees for the far campaign map (a few dozen triangles each)
static func far(kind: String) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	match kind:
		"fir":
			limb(st, Vector3(0, -0.3, 0), Vector3(0, 1.4, 0), 0.25, 0.2, BARK, 4, 8.0)
			tier(st, 1.4, 2.0, 3.4, NEEDLE, rng, 8.0, 5)
			tier(st, 4.0, 1.3, 3.2, NEEDLE.lightened(0.1), rng, 8.0, 5)
		"umbrella":
			limb(st, Vector3(0, -0.3, 0), Vector3(0.3, 5.5, 0), 0.28, 0.18, Color(0.42, 0.28, 0.2), 4, 8.0)
			lump(st, Vector3(0.3, 6.3, 0), Vector3(2.8, 1.0, 2.8), Color(0.16, 0.32, 0.16), rng, Vector3(0.3, 5.6, 0), 8.0, 6, 3)
		"olive":
			limb(st, Vector3(0, -0.3, 0), Vector3(0, 1.4, 0), 0.3, 0.2, BARK_GREY, 4, 4.0)
			lump(st, Vector3(0, 2.4, 0), Vector3(1.8, 1.1, 1.8), OLIVE, rng, Vector3(0, 2.0, 0), 4.0, 6, 3, 0.2)
		"chestnut":
			limb(st, Vector3(0, -0.3, 0), Vector3(0, 2.2, 0), 0.45, 0.3, BARK, 4, 7.0)
			lump(st, Vector3(0, 4.3, 0), Vector3(2.9, 2.3, 2.9), Color(0.18, 0.33, 0.11), rng, Vector3(0, 3.9, 0), 7.0, 6, 4, 0.2)
		"willow":
			limb(st, Vector3(0, -0.3, 0), Vector3(0.2, 2.6, 0), 0.3, 0.22, BARK_GREY, 4, 6.0)
			lump(st, Vector3(0.2, 3.2, 0), Vector3(2.3, 1.8, 2.3), Color(0.44, 0.54, 0.23), rng, Vector3(0.2, 3.6, 0), 6.0, 6, 4, 0.2)
		"fruit":
			limb(st, Vector3(0, -0.3, 0), Vector3(0, 1.4, 0), 0.15, 0.12, BARK, 4, 4.0)
			lump(st, Vector3(0, 2.5, 0), Vector3(1.3, 1.0, 1.3), Color(0.32, 0.47, 0.17), rng, Vector3(0, 2.2, 0), 4.0, 6, 3, 0.2)
		"column", "column_light":
			var col := Color(0.1, 0.22, 0.12) if kind == "column" else Color(0.32, 0.47, 0.18)
			limb(st, Vector3(0, -0.3, 0), Vector3(0, 1.2, 0), 0.2, 0.16, BARK, 4, 9.0)
			lump(st, Vector3(0, 5.0, 0), Vector3(0.95, 4.2, 0.95), col, rng, Vector3(0, 5.0, 0), 9.0, 5, 4, 0.1)
		_:
			var col2 := LEAF if kind == "broad" else Color(0.42, 0.56, 0.22)
			limb(st, Vector3(0, -0.3, 0), Vector3(0, 2.4, 0), 0.32, 0.22, BARK, 4, 6.0)
			lump(st, Vector3(0, 4.1, 0), Vector3(2.4, 2.0, 2.4), col2, rng, Vector3(0, 3.8, 0), 6.0, 6, 4, 0.2)
	return st.commit()

# ---------------------------------------------------------------- scattering

## keep trees from growing into each other: `groups` = [[points, crown radius], ...]; a point is
## dropped when its crown would overlap a kept one by more than (1 - k) of the two radii.
## Groups earlier in the list win (put planted rows first). Points are Vector3 (x, height, z).
static func space_out(groups: Array, k := 0.62) -> void:
	var cell := 4.0
	var grid := {}
	var rmax := 0.0
	for g in groups:
		rmax = maxf(rmax, float(g[1]))
	for g in groups:
		var lst: Array = g[0]
		var r: float = g[1]
		var reach := ceili((r + rmax) * k / cell)
		var kept: Array = []
		for p in lst:
			var cx := floori(p.x / cell)
			var cz := floori(p.z / cell)
			var ok := true
			for dz in range(-reach, reach + 1):
				for dx in range(-reach, reach + 1):
					for q in grid.get(Vector2i(cx + dx, cz + dz), []):
						var qp: Vector3 = q[0]
						var lim := (r + float(q[1])) * k
						if (p.x - qp.x) * (p.x - qp.x) + (p.z - qp.z) * (p.z - qp.z) < lim * lim:
							ok = false
							break
					if not ok:
						break
				if not ok:
					break
			if ok:
				kept.append(p)
				var key := Vector2i(cx, cz)
				if not grid.has(key):
					grid[key] = []
				grid[key].append([p, r])
		lst.clear()
		lst.append_array(kept)

static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/foliage.gdshader")
	return m

## one MultiMesh of a model at many points, each with its own turn, size and tint
static func scatter(parent: Node3D, mesh: Mesh, pts: Array, rng: RandomNumberGenerator, s0: float, s1: float, mat: Material,
		shadows := false, vis_end := 0.0) -> MultiMeshInstance3D:
	if pts.is_empty():
		return null
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.use_colors = true   # white: the compatibility renderer multiplies COLOR by the instance colour
	m.mesh = mesh
	m.instance_count = pts.size()
	for k in pts.size():
		var s := rng.randf_range(s0, s1)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.12), s))
		m.set_instance_transform(k, Transform3D(b, pts[k]))
		m.set_instance_custom_data(k, Color(rng.randf() * rng.randf(), rng.randf(), rng.randf(), 1.0))
		m.set_instance_color(k, Color.WHITE)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_end > 0.0:
		mi.visibility_range_end = vis_end
		mi.visibility_range_end_margin = vis_end * 0.1
	parent.add_child(mi)
	return mi
