class_name Flora
extends RefCounted
## Trees, bushes, grass and stones built in code for the foliage shader.
## Vertex colour = base colour; UV.y = sway (0 at the root, 1 at the top of the crown).
## Crowns are masses of leaf cards (clumps painted by tools/make_textures.py) that face the camera,
## around a small dark core; their normals point away from the crown centre: soft, rounded light.
## `lod`: 0 = close (battle), 1 = medium, 2 = far (campaign map).

const BARK := Color(0.21, 0.115, 0.062)
const BARK_GREY := Color(0.36, 0.30, 0.22)
const LEAF := Color(0.19, 0.38, 0.045)
const LEAF_DARK := Color(0.055, 0.21, 0.05)
const NEEDLE := Color(0.035, 0.155, 0.075)
const OLIVE := Color(0.33, 0.43, 0.19)

# cells of the leaf atlas
const BROAD := 0
const NEEDLES := 1
const SMALL := 2
const HANGING := 3

static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	return st

static var ao_now := 0.0   # crown occlusion written into UV.x by lump() (0 = none)
static var leaf_now := BROAD   # which leaf clump lump() uses
static var card_now := Color(0, 0, 0, 0)   # CUSTOM0: corner x, corner y, half size, atlas cell

static func _v(st: SurfaceTool, p: Vector3, n: Vector3, col: Color, sway: float) -> void:
	st.set_color(col)
	st.set_custom(0, card_now)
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

## one leaf card: four vertices on the same point, pushed apart by the shader toward the camera
static func card(st: SurfaceTool, p: Vector3, size: float, n: Vector3, col: Color, sway: float, cell: int, ao: float) -> void:
	ao_now = ao
	var q := [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]
	for k in [0, 1, 2, 0, 2, 3]:
		var c: Vector2 = q[k]
		card_now = Color(c.x, c.y, size, cell)
		_v(st, p, n, col, sway)
	card_now = Color(0, 0, 0, 0)
	ao_now = 0.0

## greens painted warmer and richer than their plain values
static func _leafy(col: Color) -> Color:
	if col.g > col.r and col.g > col.b + 0.07:
		return Color(col.r * 0.95, col.g * 1.04, col.b * 0.55)
	return col

## a mass of foliage: a dark core wrapped in leaf cards (small ones stay solid: fruit, flower heads)
static func lump(st: SurfaceTool, c: Vector3, r: Vector3, col: Color, rng: RandomNumberGenerator, crown: Vector3,
		h_top: float, seg := 7, rings := 5, jag := 0.16) -> void:
	var avg := (r.x + r.y + r.z) / 3.0
	if avg < 0.2:
		ball(st, c, r, col, rng, crown, h_top, seg, rings, jag, 0.0)
		return
	col = _leafy(col)
	var narrow := minf(r.x, r.z)
	var tall := maxf(1.0, r.y / maxf(0.05, narrow))
	var detail := 1.0 if seg >= 7 else (0.66 if seg == 6 else 0.46)
	var n := maxi(4, int(clampf(5.0 + narrow * 5.0 * tall, 5.0, 22.0) * detail))
	var size := minf(avg, narrow * 1.25) * 0.72 * (1.0 if seg >= 7 else (1.18 if seg == 6 else 1.36))
	if avg > 0.5:
		ball(st, c, r * 0.56, col.darkened(0.22), rng, crown, h_top, 5, 3, jag, 0.55)
	var turn := rng.randf() * TAU
	for k in n:
		var fy := 1.0 - 2.0 * (k + 0.5) / n
		var rad := sqrt(maxf(0.0, 1.0 - fy * fy))
		var th := turn + k * 2.39996
		var d := Vector3(cos(th) * rad, fy, sin(th) * rad)
		var p := c + d * r * rng.randf_range(0.64, 0.9)
		var nrm := ((p - crown).normalized() * 0.65 + d * 0.35 + Vector3(0, 0.12, 0)).normalized()
		var outer := clampf((p - crown).length() / maxf(0.5, avg + (c - crown).length()), 0.0, 1.0)
		var ao := clampf(0.2 + 0.4 * outer + 0.45 * (nrm.y * 0.5 + 0.5) + rng.randf_range(-0.06, 0.06), 0.18, 1.0)
		var jit := rng.randf_range(-0.07, 0.09)
		var cl := Color(col.r * (1.0 + jit * 1.6), col.g * (1.0 + jit), col.b)
		card(st, p, size * rng.randf_range(0.86, 1.14), nrm, cl, clampf(p.y / h_top, 0.0, 1.0), leaf_now, ao)

## a jittered sphere, normals bent away from the crown centre (cores, fruit, flower heads)
static func ball(st: SurfaceTool, c: Vector3, r: Vector3, col: Color, rng: RandomNumberGenerator, crown: Vector3,
		h_top: float, seg := 7, rings := 5, jag := 0.16, ao_k := 1.0) -> void:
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
			ao_now = clampf(0.25 + 0.45 * outer + 0.3 * ((ns[0] as Vector3).y * 0.5 + 0.5), 0.2, 1.0) * ao_k if ao_k > 0.0 else 0.0
			if j > 0:
				_tri(st, q[0], q[1], q[2], ns[0], ns[1], ns[2], cs[0], cs[1], cs[2], ss[0], ss[1], ss[2])
			if j < rings - 1:
				_tri(st, q[1], q[3], q[2], ns[1], ns[3], ns[2], cs[1], cs[3], cs[2], ss[1], ss[3], ss[2])
	ao_now = 0.0

## one tier of a fir: a dark cone dressed in drooping clumps of needles
static func tier(st: SurfaceTool, y: float, r: float, h: float, col: Color, rng: RandomNumberGenerator, h_top: float, seg := 10) -> void:
	var tip := Vector3(0, y + h, 0)
	var core := col.darkened(0.3)
	ao_now = 0.4
	for i in 6:
		var a0 := TAU * i / 6.0
		var a1 := TAU * (i + 1) / 6.0
		var p0 := Vector3(cos(a0) * r * 0.55, y, sin(a0) * r * 0.55)
		var p1 := Vector3(cos(a1) * r * 0.55, y, sin(a1) * r * 0.55)
		_tri(st, p0, p1, tip, Vector3(p0.x, r * 0.6, p0.z).normalized(), Vector3(p1.x, r * 0.6, p1.z).normalized(), Vector3.UP,
			core, core, col, y / h_top, y / h_top, tip.y / h_top)
	ao_now = 0.0
	var turn := rng.randf() * TAU
	for i in seg:
		var th := turn + TAU * i / seg + rng.randf_range(-0.12, 0.12)
		var p := Vector3(cos(th) * r * 0.62, y + h * 0.12 + rng.randf_range(-0.1, 0.1), sin(th) * r * 0.62)
		var n := Vector3(cos(th), 0.75, sin(th)).normalized()
		card(st, p, r * 0.6 * (1.0 if seg >= 7 else 1.25), n, col.lightened(rng.randf_range(0.0, 0.08)), p.y / h_top, NEEDLES, rng.randf_range(0.6, 0.88))
	card(st, Vector3(0, y + h * 0.62, 0), r * 0.46, Vector3.UP, col.lightened(0.12), (y + h) / h_top, NEEDLES, 0.95)

# ---------------------------------------------------------------- trees

static func oak(seed := 1, lod := 0) -> ArrayMesh:
	leaf_now = BROAD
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
	leaf_now = NEEDLES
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
	leaf_now = NEEDLES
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
	leaf_now = SMALL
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
	leaf_now = SMALL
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
	leaf_now = SMALL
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
	leaf_now = BROAD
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

## one weathered block of rock: a jittered sphere with soft facets, darker below, mossy on top
static func _rock(st: SurfaceTool, c: Vector3, r: Vector3, rng: RandomNumberGenerator, moss: bool, col := Color(0.40, 0.36, 0.28)) -> void:
	var seg := 8
	var rings := 5
	var pts: Array = []
	for j in rings + 1:
		var row: Array = []
		var phi := PI * float(j) / rings
		for i in seg:
			var th := TAU * (float(i) + (0.5 if j % 2 == 1 else 0.0)) / seg
			var k := 1.0 if (j == 0 or j == rings) else rng.randf_range(0.78, 1.18)
			# squarish: flatten the sphere toward a block
			var d := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			d = Vector3(signf(d.x) * pow(absf(d.x), 0.75), signf(d.y) * pow(absf(d.y), 0.75), signf(d.z) * pow(absf(d.z), 0.75))
			row.append(c + d * r * k)
		pts.append(row)
	for j in rings:
		for i in seg:
			var q := [pts[j][i], pts[j][(i + 1) % seg], pts[j + 1][i], pts[j + 1][(i + 1) % seg]]
			for t in [[q[0], q[1], q[2]], [q[1], q[3], q[2]]]:
				var p0: Vector3 = t[0]
				var p1: Vector3 = t[1]
				var p2: Vector3 = t[2]
				var n := (p1 - p0).cross(p2 - p0).normalized()
				if n.length_squared() < 0.5:
					continue
				var mid := (p0 + p1 + p2) / 3.0
				if n.dot(mid - c) < 0.0:
					n = -n
				var cl := col * rng.randf_range(0.9, 1.12)
				cl.a = 1.0
				if moss and n.y > 0.62:
					cl = Color(0.17, 0.30, 0.04).lerp(Color(0.30, 0.40, 0.05), rng.randf())
				var low := clampf((mid.y - c.y) / maxf(0.1, r.y) * 0.5 + 0.5, 0.0, 1.0)
				cl = cl.darkened(0.28 * (1.0 - low))
				var ns: Array = []
				for p in [p0, p1, p2]:
					ns.append((n * 0.72 + ((p as Vector3) - c).normalized() * 0.28).normalized())
				_tri(st, p0, p1, p2, ns[0], ns[1], ns[2], cl, cl, cl, 0.0, 0.0, 0.0)

## a boulder with a smaller stone leaning on it
static func stone(seed := 10, moss := true) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	_rock(st, Vector3(0, 0.22, 0), Vector3(1.0, 0.62, 0.8), rng, moss)
	_rock(st, Vector3(0.85, 0.05, 0.4), Vector3(0.45, 0.34, 0.42), rng, moss)
	return st.commit()

## a tall crag of layered rock, a landmark on the hills around a battlefield (about 14 high)
static func crag(seed := 31, moss := true) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var y := 0.0
	var w := 4.2
	var off := Vector3.ZERO
	for k in 5:
		var h := rng.randf_range(2.2, 3.6)
		var col := Color(0.46, 0.37, 0.25) if k % 2 == 0 else Color(0.38, 0.33, 0.27)
		_rock(st, off + Vector3(0, y + h * 0.4, 0), Vector3(w, h * 0.62, w * 0.85), rng, moss and k >= 3, col)
		y += h * 0.78
		w *= rng.randf_range(0.74, 0.9)
		off += Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
	for k in 3:
		var a := rng.randf() * TAU
		_rock(st, Vector3(cos(a) * 4.5, 0.6, sin(a) * 4.5), Vector3(2.2, 1.8, 2.0) * rng.randf_range(0.6, 1.1), rng, moss)
	return st.commit()

## a fallen trunk lying in the grass
static func log_mesh() -> ArrayMesh:
	var st := _st()
	limb(st, Vector3(-1.6, 0.25, 0), Vector3(1.6, 0.3, 0.2), 0.3, 0.24, BARK, 6, 4.0)
	return st.commit()

## chestnut: a broad dense dome, dark glossy leaves, a stout trunk
static func chestnut(seed := 11, lod := 0) -> ArrayMesh:
	leaf_now = BROAD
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
	leaf_now = HANGING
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
	leaf_now = SMALL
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
	leaf_now = BROAD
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
	leaf_now = BROAD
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
	leaf_now = SMALL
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
	leaf_now = SMALL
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

# ---------------------------------------------------------------- the trees of the far climates

## a long leaf of palm, fern or banana: a folded blade that rises and then droops
static func frond(st: SurfaceTool, base: Vector3, ang: float, length: float, rise: float, droop: float, width: float,
		col: Color, h_top: float, parts := 5) -> void:
	var d := Vector3(cos(ang), 0, sin(ang))
	var side := Vector3(-d.z, 0, d.x)
	var prev := base
	var pw := width * 0.25
	for i in range(1, parts + 1):
		var t := float(i) / parts
		var at := base + d * length * t + Vector3(0, rise * sin(t * PI * 0.62) - droop * t * t, 0)
		var w := width * sin(PI * clampf(t * 0.82 + 0.12, 0.0, 1.0)) if i < parts else 0.02
		var fold := Vector3(0, w * 0.45, 0)
		var l0 := prev + side * pw - Vector3(0, pw * 0.45, 0)
		var r0 := prev - side * pw - Vector3(0, pw * 0.45, 0)
		var l1 := at + side * w - fold
		var r1 := at - side * w - fold
		var nl := (Vector3.UP + side * 0.5).normalized()
		var nr := (Vector3.UP - side * 0.5).normalized()
		var c0 := col.darkened(0.22 - 0.22 * (t - 1.0 / parts))
		var c1 := col.lightened(0.1 * t)
		var s0 := clampf(prev.y / h_top, 0.0, 1.0)
		var s1 := clampf(0.5 + t * 0.5, 0.0, 1.0)
		_tri(st, prev, l0, l1, Vector3.UP, nl, nl, c0, c0, c1, s0, s0, s1)
		_tri(st, prev, l1, at, Vector3.UP, nl, Vector3.UP, c0, c1, c1, s0, s1, s1)
		_tri(st, prev, at, r1, Vector3.UP, Vector3.UP, nr, c0, c1, c1, s0, s1, s1)
		_tri(st, prev, r1, r0, Vector3.UP, nr, nr, c0, c1, c0, s0, s1, s0)
		prev = at
		pw = w

## the larch: a thin conifer of soft yellow-green, its tiers apart
static func larch(seed := 21, lod := 0) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var h := 9.2
	limb(st, Vector3(0, -0.3, 0), Vector3(0.05, 7.8, 0), 0.2, 0.05, Color(0.3, 0.19, 0.12), [6, 5, 4][lod], h)
	var tiers: int = [7, 5, 3][lod]
	var seg: int = [8, 6, 5][lod]
	var col := Color(0.30, 0.40, 0.10)
	for k in tiers:
		var f := float(k) / tiers
		tier(st, 1.8 + f * 6.0, lerpf(1.7, 0.45, f), lerpf(1.2, 1.1, f), col.lerp(col.lightened(0.18), f), rng, h, seg)
	return st.commit()

## a palm: a leaning ringed trunk and a head of long fronds, with its fruit
static func palm(seed := 22, lod := 0) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var h := 8.0
	var seg: int = [6, 5, 4][lod]
	var lean := Vector3(rng.randf_range(0.5, 1.0), 0, rng.randf_range(-0.3, 0.3))
	var parts: int = [6, 3, 2][lod]
	var prev := Vector3(0, -0.3, 0)
	for k in range(1, parts + 1):
		var t := float(k) / parts
		var at := lean * t * t + Vector3(0, 6.2 * t, 0)
		limb(st, prev, at, lerpf(0.3, 0.17, t - 1.0 / parts) * (1.12 if k % 2 == 0 else 1.0), lerpf(0.3, 0.17, t), Color(0.40, 0.28, 0.16).darkened(0.08 * (k % 2)), seg, h)
		prev = at
	var n: int = [9, 7, 5][lod]
	var leaf := Color(0.20, 0.40, 0.07)
	for k in n:
		var a := TAU * float(k) / n + rng.randf_range(-0.2, 0.2)
		var up := rng.randf_range(0.4, 1.4) if k % 2 == 0 else rng.randf_range(0.1, 0.6)
		frond(st, prev, a, rng.randf_range(2.5, 3.2), up, rng.randf_range(1.2, 2.2), 0.55, leaf.lerp(Color(0.34, 0.44, 0.09), rng.randf()), h, [6, 4, 3][lod])
	if lod < 2:
		for k in 4:
			var a2 := TAU * k / 4.0 + 0.4
			ball(st, prev + Vector3(cos(a2) * 0.24, -0.25, sin(a2) * 0.24), Vector3(0.17, 0.2, 0.17), Color(0.45, 0.26, 0.08), rng, prev, h, 5, 3, 0.0, 0.0)
	return st.commit()

## the tall cactus of the dry lands: a fluted column with raised arms
static func cactus(seed := 23, lod := 0) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var h := 5.0
	var seg: int = [8, 6, 4][lod]
	var col := Color(0.24, 0.36, 0.17)
	var top := Vector3(0, rng.randf_range(3.4, 4.4), 0)
	limb(st, Vector3(0, -0.3, 0), top, 0.34, 0.3, col, seg, h)
	ball(st, top, Vector3(0.3, 0.26, 0.3), col.lightened(0.1), rng, top, h, seg, 3, 0.0, 0.0)
	for k in 1 + rng.randi() % 2 + (1 if seed % 2 == 0 else 0):
		var a := TAU * k / 2.6 + rng.randf()
		var d := Vector3(cos(a), 0, sin(a))
		var y := rng.randf_range(1.4, 2.4)
		var elbow := Vector3(0, y, 0) + d * rng.randf_range(0.75, 0.95)
		var tip := elbow + Vector3(0, rng.randf_range(0.8, 1.5), 0)
		limb(st, Vector3(0, y, 0), elbow, 0.2, 0.2, col, seg, h)
		ball(st, elbow, Vector3(0.21, 0.21, 0.21), col, rng, elbow, h, seg, 3, 0.0, 0.0)
		limb(st, elbow, tip, 0.21, 0.19, col.lightened(0.04), seg, h)
		ball(st, tip, Vector3(0.19, 0.17, 0.19), col.lightened(0.12), rng, tip, h, seg, 3, 0.0, 0.0)
		if lod == 0 and k == 0:
			ball(st, tip + Vector3(0, 0.17, 0), Vector3(0.09, 0.07, 0.09), Color(0.85, 0.3, 0.35), rng, tip, h, 5, 3, 0.0, 0.0)
	return st.commit()

## the acacia of the savannah: forked trunk and a wide, flat, thin roof of small leaves
static func acacia(seed := 24, lod := 0) -> ArrayMesh:
	leaf_now = SMALL
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var h := 6.6
	var seg: int = [6, 5, 4][lod]
	var bark := Color(0.26, 0.18, 0.11)
	var fork := Vector3(0.2, 1.8, 0.0)
	limb(st, Vector3(0, -0.3, 0), fork, 0.3, 0.2, bark, seg, h)
	var tips := [Vector3(-2.0, 4.6, -0.4), Vector3(1.9, 5.0, 0.5), Vector3(0.1, 5.4, -1.3), Vector3(0.4, 4.7, 1.6)]
	var n: int = [4, 3, 2][lod]
	for k in n:
		var tip: Vector3 = tips[k]
		limb(st, fork, fork.lerp(tip, 0.5) + Vector3(0, 0.5, 0), 0.14, 0.09, bark, 4, h)
		limb(st, fork.lerp(tip, 0.5) + Vector3(0, 0.5, 0), tip, 0.09, 0.05, bark, 4, h)
		var ls: Array = [[8, 4], [6, 3], [5, 3]][lod]
		lump(st, tip + Vector3(0, 0.25, 0), Vector3(2.0, 0.5, 2.0), Color(0.27, 0.38, 0.08).lerp(Color(0.38, 0.42, 0.1), rng.randf()), rng, tip - Vector3(0, 0.6, 0), h, ls[0], ls[1], 0.2)
	return st.commit()

## the baobab: an enormous bottle of a trunk and a few short crooked branches
static func baobab(seed := 25, lod := 0) -> ArrayMesh:
	leaf_now = SMALL
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var h := 8.0
	var seg: int = [10, 7, 5][lod]
	var bark := Color(0.44, 0.33, 0.25)
	limb(st, Vector3(0, -0.3, 0), Vector3(0, 1.6, 0), 1.0, 1.18, bark, seg, h)
	limb(st, Vector3(0, 1.6, 0), Vector3(0.05, 4.4, 0), 1.18, 0.68, bark, seg, h)
	var n: int = [6, 5, 3][lod]
	for k in n:
		var a := TAU * float(k) / n + rng.randf()
		var tip := Vector3(cos(a) * rng.randf_range(1.5, 2.3), rng.randf_range(5.2, 6.6), sin(a) * rng.randf_range(1.5, 2.3))
		limb(st, Vector3(cos(a) * 0.35, 4.1, sin(a) * 0.35), tip, 0.3, 0.1, bark, [6, 4, 4][lod], h)
		lump(st, tip + Vector3(0, 0.3, 0), Vector3(1.05, 0.55, 1.05), Color(0.30, 0.40, 0.09), rng, tip, h, 6, 3, 0.2)
	return st.commit()

## a clump of bamboo canes with their narrow leaves
static func bamboo(seed := 26, lod := 0) -> ArrayMesh:
	leaf_now = SMALL
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var h := 7.5
	var n: int = [11, 7, 4][lod]
	for k in n:
		var a := rng.randf() * TAU
		var o := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.1, 0.9)
		var top := o * 1.7 + Vector3(0, rng.randf_range(4.8, 7.0), 0)
		var cane := Color(0.42, 0.50, 0.13).lerp(Color(0.56, 0.52, 0.2), rng.randf())
		var mid := o.lerp(top, 0.5)
		limb(st, o + Vector3(0, -0.2, 0), mid, 0.085, 0.072, cane, 4, h)
		limb(st, mid, top, 0.08, 0.04, cane.lightened(0.1), 4, h)
		for l in [3, 2, 1][lod]:
			var p := o.lerp(top, 0.62 + l * 0.14)
			lump(st, p, Vector3(0.5, 0.45, 0.5), Color(0.26, 0.46, 0.09), rng, top, h, 5, 3, 0.3)
	return st.commit()

## a giant of the rainforest: buttressed trunk, a heavy layered crown, hanging lianas
static func jungle(seed := 27, lod := 0) -> ArrayMesh:
	leaf_now = BROAD
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var h := 10.5
	var seg: int = [7, 5, 4][lod]
	var bark := Color(0.27, 0.2, 0.14)
	limb(st, Vector3(0, -0.3, 0), Vector3(0.1, 6.8, 0), 0.5, 0.26, bark, seg, h)
	if lod < 2:
		for k in 4:
			var a := TAU * k / 4.0 + 0.5
			limb(st, Vector3(cos(a) * 1.1, -0.3, sin(a) * 1.1), Vector3(cos(a) * 0.2, 1.9, sin(a) * 0.2), 0.14, 0.12, bark, 4, h)
	var crown := Vector3(0.1, 7.6, 0)
	var n: int = [9, 5, 3][lod]
	var ls: Array = [[7, 4], [6, 4], [5, 3]][lod]
	lump(st, crown + Vector3(0, 0.7, 0), Vector3(2.4, 1.5, 2.4), Color(0.10, 0.28, 0.07), rng, crown, h, ls[0], ls[1])
	for k in n - 1:
		var a2 := TAU * float(k) / (n - 1) + rng.randf()
		var p := crown + Vector3(cos(a2) * 2.3, rng.randf_range(-0.9, 0.7), sin(a2) * 2.3)
		lump(st, p, Vector3(1.35, 0.8, 1.35), Color(0.11, 0.30, 0.07).lerp(Color(0.24, 0.42, 0.09), rng.randf()), rng, crown, h, ls[0], ls[1])
	if lod < 2:
		leaf_now = HANGING
		for k in [6, 3, 0][lod]:
			var a3 := rng.randf() * TAU
			var top := crown + Vector3(cos(a3) * 2.2, -0.6, sin(a3) * 2.2)
			var low := top - Vector3(0, rng.randf_range(2.4, 4.6), 0)
			limb(st, top, low, 0.035, 0.02, Color(0.2, 0.26, 0.08), 3, h)
			lump(st, top.lerp(low, 0.4), Vector3(0.35, 0.9, 0.35), Color(0.18, 0.38, 0.08), rng, top, h, 5, 3, 0.25)
	return st.commit()

## a dry, wiry shrub of the steppe, the desert and the tundra
static func scrub(seed := 28, lod := 0, col := Color(0.36, 0.38, 0.17)) -> ArrayMesh:
	leaf_now = SMALL
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var crown := Vector3(0, 0.25, 0)
	if lod < 2:
		for k in [6, 3, 0][lod]:
			var a := rng.randf() * TAU
			limb(st, Vector3(0, -0.05, 0), Vector3(cos(a) * rng.randf_range(0.3, 0.75), rng.randf_range(0.45, 0.95), sin(a) * rng.randf_range(0.3, 0.75)), 0.04, 0.01, Color(0.32, 0.23, 0.13), 3, 1.2)
	var n: int = [4, 3, 2][lod]
	for k in n:
		var a2 := TAU * float(k) / n + rng.randf()
		var c := crown + Vector3(cos(a2) * 0.42, rng.randf_range(0.0, 0.35), sin(a2) * 0.42)
		lump(st, c, Vector3(0.52, 0.4, 0.52), col.lerp(col.darkened(0.2), rng.randf()), rng, crown, 1.2, 5, 3, 0.3)
	return st.commit()

## a big-leaved plant of the forest floor (banana, tree fern)
static func broadleaf(seed := 29, lod := 0) -> ArrayMesh:
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var top := Vector3(0, 1.1, 0)
	limb(st, Vector3(0, -0.2, 0), top, 0.12, 0.08, Color(0.3, 0.36, 0.1), 4, 3.0)
	var n: int = [8, 6, 4][lod]
	for k in n:
		var a := TAU * float(k) / n + rng.randf_range(-0.3, 0.3)
		frond(st, top, a, rng.randf_range(1.3, 2.1), rng.randf_range(0.6, 1.4), rng.randf_range(0.5, 1.3), 0.5, Color(0.14, 0.40, 0.08).lerp(Color(0.3, 0.5, 0.1), rng.randf()), 3.0, [5, 3, 2][lod])
	return st.commit()

## the far clump that stands for each tree (see far()), by the tree's name
const FAR_KIND := {"oak": "broad", "chestnut": "chestnut", "birch": "light", "fir": "fir", "cypress": "column", "pine": "umbrella",
	"olive": "olive", "poplar": "column_light", "willow": "willow", "fruit": "fruit", "larch": "fir", "palm": "palm", "cactus": "cactus",
	"acacia": "acacia", "baobab": "baobab", "bamboo": "column_light", "jungle": "jungle", "broadleaf": "scrub", "scrub": "scrub", "heath": "scrub"}

## a tree by name (the names of WorldTiles.SPECIES and of the battle climates)
static func make(name: String, seed := 4, lod := 0) -> ArrayMesh:
	match name:
		"oak": return oak(seed, lod)
		"chestnut": return chestnut(seed, lod)
		"birch": return birch(seed, lod)
		"fir": return fir(seed, lod)
		"cypress": return cypress(seed, lod)
		"pine": return stone_pine(seed, lod)
		"olive": return olive(seed, lod)
		"poplar": return poplar(seed, lod)
		"willow": return willow(seed, lod)
		"fruit": return fruit_tree(seed, lod)
		"larch": return larch(seed, lod)
		"palm": return palm(seed, lod)
		"cactus": return cactus(seed, lod)
		"acacia": return acacia(seed, lod)
		"baobab": return baobab(seed, lod)
		"bamboo": return bamboo(seed, lod)
		"jungle": return jungle(seed, lod)
		"broadleaf": return broadleaf(seed, lod)
		"heath": return scrub(seed + 3, lod, Color(0.38, 0.27, 0.14))
	return scrub(seed, lod)


## very simple trees for the far campaign map (a few dozen triangles each)
## `low`: no trunk and fewer faces, for the phone (hundreds of these fill the distance)
static func far(kind: String, low := false) -> ArrayMesh:
	leaf_now = {"umbrella": NEEDLES, "column": NEEDLES, "olive": SMALL, "willow": HANGING, "fruit": SMALL, "column_light": SMALL,
		"acacia": SMALL, "baobab": SMALL, "scrub": SMALL}.get(kind, BROAD)
	var st := _st()
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	match kind:
		"fir":
			if not low:
				limb(st, Vector3(0, -0.3, 0), Vector3(0, 1.4, 0), 0.25, 0.2, BARK, 4, 8.0)
			tier(st, 1.4, 2.0, 3.4, NEEDLE, rng, 8.0, 4 if low else 5)
			tier(st, 4.0, 1.3, 3.2, NEEDLE.lightened(0.1), rng, 8.0, 4 if low else 5)
		"umbrella":
			if not low:
				limb(st, Vector3(0, -0.3, 0), Vector3(0.3, 5.5, 0), 0.28, 0.18, Color(0.42, 0.28, 0.2), 4, 8.0)
			lump(st, Vector3(0.3, 6.3, 0), Vector3(2.8, 1.0, 2.8), Color(0.16, 0.32, 0.16), rng, Vector3(0.3, 5.6, 0), 8.0, 5 if low else 6, 2 if low else 3)
		"olive":
			if not low:
				limb(st, Vector3(0, -0.3, 0), Vector3(0, 1.4, 0), 0.3, 0.2, BARK_GREY, 4, 4.0)
			lump(st, Vector3(0, 2.4, 0), Vector3(1.8, 1.1, 1.8), OLIVE, rng, Vector3(0, 2.0, 0), 4.0, 5 if low else 6, 2 if low else 3, 0.2)
		"chestnut":
			if not low:
				limb(st, Vector3(0, -0.3, 0), Vector3(0, 2.2, 0), 0.45, 0.3, BARK, 4, 7.0)
			lump(st, Vector3(0, 4.3, 0), Vector3(2.9, 2.3, 2.9), Color(0.18, 0.33, 0.11), rng, Vector3(0, 3.9, 0), 7.0, 5 if low else 6, 3 if low else 4, 0.2)
		"willow":
			if not low:
				limb(st, Vector3(0, -0.3, 0), Vector3(0.2, 2.6, 0), 0.3, 0.22, BARK_GREY, 4, 6.0)
			lump(st, Vector3(0.2, 3.2, 0), Vector3(2.3, 1.8, 2.3), Color(0.44, 0.54, 0.23), rng, Vector3(0.2, 3.6, 0), 6.0, 5 if low else 6, 3 if low else 4, 0.2)
		"fruit":
			if not low:
				limb(st, Vector3(0, -0.3, 0), Vector3(0, 1.4, 0), 0.15, 0.12, BARK, 4, 4.0)
			lump(st, Vector3(0, 2.5, 0), Vector3(1.3, 1.0, 1.3), Color(0.32, 0.47, 0.17), rng, Vector3(0, 2.2, 0), 4.0, 5 if low else 6, 2 if low else 3, 0.2)
		"palm":
			if not low:
				limb(st, Vector3(0, -0.3, 0), Vector3(0.7, 6.0, 0), 0.26, 0.16, Color(0.40, 0.28, 0.16), 4, 8.0)
			for k in 4 if low else 6:
				frond(st, Vector3(0.7, 6.0, 0), TAU * k / (4.0 if low else 6.0), 3.0, 0.8, 1.7, 0.75, Color(0.22, 0.40, 0.07), 8.0, 2)
		"acacia":
			if not low:
				limb(st, Vector3(0, -0.3, 0), Vector3(0.2, 4.6, 0), 0.3, 0.12, Color(0.26, 0.18, 0.11), 4, 6.0)
			lump(st, Vector3(0.2, 5.0, 0), Vector3(3.2, 0.7, 3.2), Color(0.30, 0.39, 0.09), rng, Vector3(0.2, 4.2, 0), 6.0, 5 if low else 6, 2 if low else 3, 0.2)
		"baobab":
			limb(st, Vector3(0, -0.3, 0), Vector3(0, 4.4, 0), 1.15, 0.65, Color(0.44, 0.33, 0.25), 5 if low else 7, 8.0)
			lump(st, Vector3(0, 5.7, 0), Vector3(2.2, 0.9, 2.2), Color(0.30, 0.40, 0.09), rng, Vector3(0, 4.9, 0), 8.0, 5, 2 if low else 3, 0.25)
		"cactus":
			limb(st, Vector3(0, -0.3, 0), Vector3(0, 3.8, 0), 0.4, 0.32, Color(0.24, 0.36, 0.17), 4 if low else 5, 5.0)
			limb(st, Vector3(0, 1.8, 0), Vector3(0.95, 2.2, 0), 0.22, 0.22, Color(0.24, 0.36, 0.17), 4, 5.0)
			limb(st, Vector3(0.95, 2.1, 0), Vector3(0.95, 3.3, 0), 0.22, 0.18, Color(0.26, 0.38, 0.18), 4, 5.0)
		"jungle":
			if not low:
				limb(st, Vector3(0, -0.3, 0), Vector3(0, 6.0, 0), 0.45, 0.26, BARK, 4, 10.0)
			lump(st, Vector3(0, 7.2, 0), Vector3(3.3, 2.0, 3.3), Color(0.10, 0.29, 0.07), rng, Vector3(0, 6.4, 0), 10.0, 5 if low else 6, 3 if low else 4, 0.2)
		"scrub":
			lump(st, Vector3(0, 0.7, 0), Vector3(1.1, 0.75, 1.1), Color(0.38, 0.38, 0.17), rng, Vector3(0, 0.4, 0), 2.0, 5, 2 if low else 3, 0.25)
		"column", "column_light":
			var col := Color(0.1, 0.22, 0.12) if kind == "column" else Color(0.32, 0.47, 0.18)
			if not low:
				limb(st, Vector3(0, -0.3, 0), Vector3(0, 1.2, 0), 0.2, 0.16, BARK, 4, 9.0)
			lump(st, Vector3(0, 5.0, 0), Vector3(0.95, 4.2, 0.95), col, rng, Vector3(0, 5.0, 0), 9.0, 4 if low else 5, 3 if low else 4, 0.1)
		_:
			var col2 := LEAF if kind == "broad" else Color(0.42, 0.56, 0.22)
			if not low:
				limb(st, Vector3(0, -0.3, 0), Vector3(0, 2.4, 0), 0.32, 0.22, BARK, 4, 6.0)
			lump(st, Vector3(0, 4.1, 0), Vector3(2.4, 2.0, 2.4), col2, rng, Vector3(0, 3.8, 0), 6.0, 5 if low else 6, 3 if low else 4, 0.2)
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
	m.set_shader_parameter("leaves", load("res://assets/art/leaves.png"))
	return m

## one MultiMesh of a model at many points, each with its own turn, size and tint
## let a planted MultiMesh throw its shadow with a much simpler shape: the same patch on the
## ground for a fraction of the triangles (the leaves themselves cost a lot in the shadow pass)
static func shade(mi: MultiMeshInstance3D, simple: Mesh) -> void:
	if mi == null:
		return
	var m := mi.multimesh
	var copy := MultiMesh.new()
	copy.transform_format = MultiMesh.TRANSFORM_3D
	copy.use_custom_data = true
	copy.use_colors = true
	copy.mesh = simple
	copy.instance_count = m.instance_count
	copy.buffer = m.buffer
	var s := MultiMeshInstance3D.new()
	s.multimesh = copy
	s.material_override = mi.material_override
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.get_parent().add_child(s)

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
