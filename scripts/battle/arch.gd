class_name Arch
extends RefCounted
## Buildings in code for shaders/building.gdshader: every face carries its kind (UV.x) and its own
## coordinates in units (CUSTOM0 = u, v, width, height), so the shader draws stone courses, roof
## tiles, windows with shutters, planks and bricks without extra triangles.
## Italian look: ochre and pink plaster, terracotta roofs, bell towers, swallowtail merlons, domes.

const PLAIN := 0
const STONE := 1
const TILES := 2
const PLASTER := 3
const WOOD := 4
const BRICK := 5
const RUBBLE := 6
const STRAW := 7
const DARK := 8
const BLANK := 9
const COBBLE := 10

const C_STONE := Color(0.86, 0.79, 0.65)
const C_STONE_D := Color(0.70, 0.64, 0.53)
const C_ROOF := Color(0.72, 0.38, 0.24)
const C_WOOD := Color(0.45, 0.31, 0.2)
const C_BRICK := Color(0.66, 0.36, 0.26)
const PLASTERS := [Color(0.88, 0.76, 0.56), Color(0.9, 0.82, 0.66), Color(0.86, 0.66, 0.52), Color(0.82, 0.78, 0.68), Color(0.9, 0.72, 0.5), Color(0.8, 0.6, 0.48)]
const ROOFS := [Color(0.72, 0.38, 0.24), Color(0.66, 0.34, 0.22), Color(0.76, 0.44, 0.28), Color(0.62, 0.4, 0.3)]

static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	return st

static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/building.gdshader")
	if Settings.outline:
		var o := ShaderMaterial.new()
		o.shader = load("res://shaders/ink.gdshader")
		o.set_shader_parameter("width", 0.05)
		m.next_pass = o
	return m

static func _v(st: SurfaceTool, p: Vector3, n: Vector3, col: Color, kind: int, f: Color) -> void:
	st.set_color(col)
	st.set_uv(Vector2(kind, 0))
	st.set_custom(0, f)
	st.set_normal(n)
	st.add_vertex(p)

## a quad seen from outside: p0 bottom-left, p1 bottom-right, p2 top-right, p3 top-left
static func quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, col: Color, kind: int, w := -1.0, h := -1.0) -> void:
	if w < 0.0:
		w = p0.distance_to(p1)
	if h < 0.0:
		h = p0.distance_to(p3)
	var n := (p1 - p0).cross(p3 - p0).normalized()
	var f0 := Color(0, 0, w, h); var f1 := Color(w, 0, w, h); var f2 := Color(w, h, w, h); var f3 := Color(0, h, w, h)
	_v(st, p0, n, col, kind, f0); _v(st, p2, n, col, kind, f2); _v(st, p1, n, col, kind, f1)
	_v(st, p0, n, col, kind, f0); _v(st, p3, n, col, kind, f3); _v(st, p2, n, col, kind, f2)

static func tri3(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, kind: int, fa: Color, fb: Color, fc: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	_v(st, a, n, col, kind, fa); _v(st, c, n, col, kind, fc); _v(st, b, n, col, kind, fb)

## a block: four walls (kind `side`), a top (kind `top`), turned by `b` about its base centre `c`
static func block(st: SurfaceTool, c: Vector3, s: Vector3, b: Basis, col: Color, side := PLAIN, top := PLAIN, top_col := Color(-1, 0, 0)) -> void:
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	var P := func(x: float, y: float, z: float) -> Vector3: return c + b * Vector3(x, y, z)
	var y0 := 0.0
	var y1 := s.y
	var A: Vector3 = P.call(-hx, y0, -hz); var B: Vector3 = P.call(hx, y0, -hz); var C: Vector3 = P.call(hx, y0, hz); var D: Vector3 = P.call(-hx, y0, hz)
	var A2: Vector3 = P.call(-hx, y1, -hz); var B2: Vector3 = P.call(hx, y1, -hz); var C2: Vector3 = P.call(hx, y1, hz); var D2: Vector3 = P.call(-hx, y1, hz)
	var sh := [1.0, 0.9, 0.84, 0.94]
	var cs := []
	for k in 4:
		cs.append(Color(col.r * sh[k], col.g * sh[k], col.b * sh[k]))
	quad(st, B, A, A2, B2, cs[0], side)   # -z face
	quad(st, D, C, C2, D2, cs[2], side)   # +z
	quad(st, A, D, D2, A2, cs[1], side)   # -x
	quad(st, C, B, B2, C2, cs[3], side)   # +x
	var tc := col if top_col.r < 0.0 else top_col
	quad(st, A2, D2, C2, B2, tc, top, s.x, s.z)

## a gable roof over a w (x) by d (z) footprint, ridge along x, overhanging eaves
static func gable(st: SurfaceTool, c: Vector3, w: float, d: float, h: float, b: Basis, roof: Color, wall: Color, wall_kind := BLANK) -> void:
	var o := 0.18
	var x := w * 0.5 + o
	var z := d * 0.5 + o
	var P := func(px: float, py: float, pz: float) -> Vector3: return c + b * Vector3(px, py, pz)
	var A: Vector3 = P.call(-x, -0.08, -z); var B: Vector3 = P.call(x, -0.08, -z)
	var C: Vector3 = P.call(x, -0.08, z); var D: Vector3 = P.call(-x, -0.08, z)
	var E: Vector3 = P.call(-x, h, 0); var F: Vector3 = P.call(x, h, 0)
	var slope := Vector2(z, h + 0.08).length()
	quad(st, B, A, E, F, roof, TILES, 2 * x, slope)
	quad(st, D, C, F, E, roof.darkened(0.12), TILES, 2 * x, slope)
	# gable ends
	var hw := w * 0.5
	var hd := d * 0.5
	var G1: Vector3 = P.call(-hw, 0, -hd); var G2: Vector3 = P.call(-hw, 0, hd); var G3: Vector3 = P.call(-hw, h - 0.1, 0)
	tri3(st, G1, G2, G3, wall.darkened(0.06), wall_kind, Color(0, 0, d, h), Color(d, 0, d, h), Color(d * 0.5, h, d, h))
	var H1: Vector3 = P.call(hw, 0, hd); var H2: Vector3 = P.call(hw, 0, -hd); var H3: Vector3 = P.call(hw, h - 0.1, 0)
	tri3(st, H1, H2, H3, wall.darkened(0.1), wall_kind, Color(0, 0, d, h), Color(d, 0, d, h), Color(d * 0.5, h, d, h))
	# ridge
	block(st, (E + F) * 0.5 + b * Vector3(0, -0.05, 0), Vector3(2 * x + 0.05, 0.1, 0.16), b, roof.darkened(0.2), PLAIN, PLAIN)

## hipped roof (four slopes), the usual roof of an Italian house
static func hip(st: SurfaceTool, c: Vector3, w: float, d: float, h: float, b: Basis, roof: Color) -> void:
	var o := 0.2
	var x := w * 0.5 + o
	var z := d * 0.5 + o
	var r := maxf(0.0, x - z)
	var P := func(px: float, py: float, pz: float) -> Vector3: return c + b * Vector3(px, py, pz)
	var A: Vector3 = P.call(-x, -0.08, -z); var B: Vector3 = P.call(x, -0.08, -z)
	var C: Vector3 = P.call(x, -0.08, z); var D: Vector3 = P.call(-x, -0.08, z)
	var E: Vector3 = P.call(-r, h, 0); var F: Vector3 = P.call(r, h, 0)
	var sl := Vector2(z, h).length()
	quad(st, B, A, E, F, roof, TILES, 2 * x, sl)
	quad(st, D, C, F, E, roof.darkened(0.12), TILES, 2 * x, sl)
	var sl2 := Vector2(x - r, h).length()
	tri3(st, A, D, E, roof.darkened(0.06), TILES, Color(0, 0, 2 * z, sl2), Color(2 * z, 0, 2 * z, sl2), Color(z, sl2, 2 * z, sl2))
	tri3(st, C, B, F, roof.darkened(0.04), TILES, Color(0, 0, 2 * z, sl2), Color(2 * z, 0, 2 * z, sl2), Color(z, sl2, 2 * z, sl2))

static func pyramid(st: SurfaceTool, c: Vector3, w: float, h: float, roof: Color, kind := TILES) -> void:
	var x := w * 0.5 + 0.12
	var A := c + Vector3(-x, 0, -x); var B := c + Vector3(x, 0, -x)
	var C := c + Vector3(x, 0, x); var D := c + Vector3(-x, 0, x)
	var T := c + Vector3(0, h, 0)
	var sl := Vector2(x, h).length()
	var f0 := Color(0, 0, 2 * x, sl); var f1 := Color(2 * x, 0, 2 * x, sl); var f2 := Color(x, sl, 2 * x, sl)
	tri3(st, B, A, T, roof, kind, f0, f1, f2)
	tri3(st, C, B, T, roof.darkened(0.08), kind, f0, f1, f2)
	tri3(st, D, C, T, roof.darkened(0.14), kind, f0, f1, f2)
	tri3(st, A, D, T, roof.darkened(0.05), kind, f0, f1, f2)

## round wall (towers, apses, drums): u runs around, v up
static func cylinder(st: SurfaceTool, c: Vector3, r: float, h: float, seg: int, col: Color, kind := STONE, arc := TAU, a0 := 0.0) -> void:
	var len := arc * r
	for i in seg:
		var t0 := a0 + arc * float(i) / seg
		var t1 := a0 + arc * float(i + 1) / seg
		var p0 := c + Vector3(cos(t0) * r, 0, sin(t0) * r)
		var p1 := c + Vector3(cos(t1) * r, 0, sin(t1) * r)
		var u0 := len * float(i) / seg
		var u1 := len * float(i + 1) / seg
		var shade := 0.84 + 0.16 * cos((t0 + t1) * 0.5 - 0.8)
		var cc := Color(col.r * shade, col.g * shade, col.b * shade)
		var n0 := Vector3(cos(t0), 0, sin(t0))
		var n1 := Vector3(cos(t1), 0, sin(t1))
		var up := Vector3(0, h, 0)
		_v(st, p0, n0, cc, kind, Color(u0, 0, len, h)); _v(st, p1, n1, cc, kind, Color(u1, 0, len, h)); _v(st, p1 + up, n1, cc, kind, Color(u1, h, len, h))
		_v(st, p0, n0, cc, kind, Color(u0, 0, len, h)); _v(st, p1 + up, n1, cc, kind, Color(u1, h, len, h)); _v(st, p0 + up, n0, cc, kind, Color(u0, h, len, h))

static func cone(st: SurfaceTool, c: Vector3, r: float, h: float, seg: int, col: Color, kind := TILES) -> void:
	var sl := Vector2(r, h).length()
	var len := TAU * r
	for i in seg:
		var t0 := TAU * float(i) / seg
		var t1 := TAU * float(i + 1) / seg
		var p0 := c + Vector3(cos(t0) * r, 0, sin(t0) * r)
		var p1 := c + Vector3(cos(t1) * r, 0, sin(t1) * r)
		var shade := 0.84 + 0.16 * cos((t0 + t1) * 0.5 - 0.8)
		var cc := Color(col.r * shade, col.g * shade, col.b * shade)
		tri3(st, p1, p0, c + Vector3(0, h, 0), cc, kind, Color(len * (i + 1) / seg, 0, len, sl), Color(len * i / seg, 0, len, sl), Color(len * (i + 0.5) / seg, sl, len, sl))

## a dome on a drum, with ribs and a lantern (the cathedral of a capital)
static func dome(st: SurfaceTool, c: Vector3, r: float, seg: int, col: Color) -> void:
	var rings := 5
	for j in rings:
		var a0 := PI * 0.5 * float(j) / rings
		var a1 := PI * 0.5 * float(j + 1) / rings
		for i in seg:
			var t0 := TAU * float(i) / seg
			var t1 := TAU * float(i + 1) / seg
			var P := func(a: float, t: float) -> Vector3: return c + Vector3(cos(t) * cos(a) * r, sin(a) * r * 1.15, sin(t) * cos(a) * r)
			var q0: Vector3 = P.call(a0, t0); var q1: Vector3 = P.call(a0, t1); var q2: Vector3 = P.call(a1, t1); var q3: Vector3 = P.call(a1, t0)
			var rib := i % 2 == 0
			var cc := col if not rib else col.lightened(0.25)
			var shade := 0.82 + 0.18 * cos((t0 + t1) * 0.5 - 0.8)
			cc = Color(cc.r * shade, cc.g * shade, cc.b * shade)
			var w := q0.distance_to(q1)
			quad(st, q1, q0, q3, q2, cc, TILES if not rib else PLAIN, w, q0.distance_to(q3))
	block(st, c + Vector3(0, r * 1.12, 0), Vector3(r * 0.3, r * 0.35, r * 0.3), Basis.IDENTITY, Color(0.9, 0.88, 0.82), PLAIN, PLAIN)
	cone(st, c + Vector3(0, r * 1.47, 0), r * 0.2, r * 0.3, 6, Color(0.5, 0.48, 0.45), PLAIN)

## merlons along a wall top from a to b; swallowtail (ghibelline) or square (guelph)
static func merlons(st: SurfaceTool, a: Vector3, b: Vector3, thick: float, col: Color, swallow := true, size := 0.5) -> void:
	var d := a.distance_to(b)
	var n := maxi(1, int(d / (size * 2.0)))
	var dir := (b - a).normalized()
	var bs := Basis(Vector3.UP, atan2(-dir.z, dir.x))
	for k in n:
		var p := a + dir * (size * 2.0 * k + size)
		if swallow:
			block(st, p - dir * size * 0.27, Vector3(size * 0.42, size * 1.1, thick), bs, col, STONE, PLAIN)
			block(st, p + dir * size * 0.27, Vector3(size * 0.42, size * 1.1, thick), bs, col, STONE, PLAIN)
			block(st, p, Vector3(size * 0.95, size * 0.6, thick), bs, col, STONE, PLAIN)
		else:
			block(st, p, Vector3(size * 0.95, size * 0.9, thick), bs, col, STONE, PLAIN)

## a stretch of town wall between a and b (on the ground), with a walkway and merlons
static func wall(st: SurfaceTool, a: Vector3, b: Vector3, h: float, thick: float, col: Color, swallow := true, crown := true) -> void:
	var dir := b - a
	var mid := (a + b) * 0.5
	var bs := Basis(Vector3.UP, atan2(-dir.z, dir.x))
	var ground := minf(a.y, b.y) - 0.6
	block(st, Vector3(mid.x, ground, mid.z), Vector3(dir.length() + thick * 0.4, h + (mid.y - ground), thick), bs, col, STONE, STONE, col.darkened(0.1))
	if not crown:
		return
	var top := mid.y + h
	var side := bs * Vector3(0, 0, thick * 0.5 - 0.12)
	merlons(st, Vector3(a.x, top, a.z) + side, Vector3(b.x, top, b.z) + side, 0.24, col, swallow, minf(0.55, h * 0.16))

## square tower (stone), optional crown of merlons or a roof
static func square_tower(st: SurfaceTool, c: Vector3, w: float, h: float, col: Color, roof := Color(-1, 0, 0), swallow := true) -> void:
	block(st, c, Vector3(w, h, w), Basis.IDENTITY, col, STONE, STONE, col.darkened(0.1))
	# corbels and a parapet that sticks out a little
	block(st, c + Vector3(0, h - 0.05, 0), Vector3(w + 0.3, 0.3, w + 0.3), Basis.IDENTITY, col.darkened(0.05), STONE, STONE, col.darkened(0.15))
	if roof.r >= 0.0:
		pyramid(st, c + Vector3(0, h + 0.25, 0), w + 0.3, w * 0.7, roof)
	else:
		var y := h + 0.25
		var x := (w + 0.3) * 0.5 - 0.12
		for s in 4:
			var bs := Basis(Vector3.UP, s * PI * 0.5)
			merlons(st, c + bs * Vector3(-x, y, x), c + bs * Vector3(x, y, x), 0.22, col, swallow, minf(0.5, w * 0.16))

static func round_tower(st: SurfaceTool, c: Vector3, r: float, h: float, col: Color, roof: Color, seg := 10) -> void:
	cylinder(st, c, r, h, seg, col, STONE)
	cylinder(st, c + Vector3(0, h - 0.1, 0), r + 0.18, 0.4, seg, col.darkened(0.08), STONE)
	if roof.r >= 0.0:
		cone(st, c + Vector3(0, h + 0.3, 0), r + 0.3, r * 1.7, seg, roof, TILES)
	else:
		for i in seg:
			if i % 2 == 0:
				var t := TAU * (i + 0.5) / seg
				block(st, c + Vector3(cos(t) * (r + 0.05), h + 0.3, sin(t) * (r + 0.05)), Vector3(0.42, 0.45, 0.24), Basis(Vector3.UP, -t + PI * 0.5), col, STONE, PLAIN)

## an Italian town house: plaster walls with windows, stone plinth, hipped or gable roof, chimney,
## sometimes a little loggia on the top floor or shop arches at street level
static func house(st: SurfaceTool, c: Vector3, rot: float, w: float, d: float, floors: int, rng: RandomNumberGenerator) -> void:
	var b := Basis(Vector3.UP, rot)
	var wall: Color = PLASTERS[rng.randi() % PLASTERS.size()]
	wall = wall.lerp(wall.lightened(0.1), rng.randf())
	var roof: Color = ROOFS[rng.randi() % ROOFS.size()]
	var h := 0.4 + floors * 1.15
	block(st, c + b * Vector3(0, -0.6, 0), Vector3(w + 0.06, 0.95, d + 0.06), b, C_STONE_D, STONE, PLAIN)
	block(st, c, Vector3(w, h, d), b, wall, PLASTER, PLAIN)
	# string course between floors
	if floors > 1:
		block(st, c + b * Vector3(0, 1.5, 0), Vector3(w + 0.05, 0.08, d + 0.05), b, wall.lightened(0.15), PLAIN, PLAIN)
	# door
	block(st, c + b * Vector3(rng.randf_range(-w * 0.25, w * 0.25), 0.0, -d * 0.5 - 0.01), Vector3(0.5, 0.95, 0.04), b, C_WOOD.darkened(0.2), WOOD, PLAIN)
	if rng.randf() < 0.55:
		hip(st, c + b * Vector3(0, h, 0), w, d, minf(w, d) * 0.32, b, roof)
	else:
		gable(st, c + b * Vector3(0, h, 0), w, d, d * 0.36, b, roof, wall)
	if rng.randf() < 0.6:
		var cx := rng.randf_range(-w * 0.3, w * 0.3)
		block(st, c + b * Vector3(cx, h - 0.2, d * 0.18), Vector3(0.26, 0.95, 0.26), b, wall.darkened(0.1), BRICK, PLAIN)
		block(st, c + b * Vector3(cx, h + 0.72, d * 0.18), Vector3(0.36, 0.08, 0.36), b, roof.darkened(0.2), PLAIN, PLAIN)

## a farmhouse with an outside stair and a dovecote tower (the countryside "casa colonica")
static func farmhouse(st: SurfaceTool, c: Vector3, rot: float, rng: RandomNumberGenerator) -> void:
	var b := Basis(Vector3.UP, rot)
	var wall: Color = PLASTERS[rng.randi() % PLASTERS.size()].darkened(0.05)
	var roof: Color = ROOFS[rng.randi() % ROOFS.size()]
	block(st, c, Vector3(3.6, 2.6, 2.4), b, wall, PLASTER, PLAIN)
	hip(st, c + b * Vector3(0, 2.6, 0), 3.6, 2.4, 0.8, b, roof)
	block(st, c + b * Vector3(1.2, 0, 0.1), Vector3(1.3, 3.9, 1.3), b, wall.lightened(0.04), PLASTER, PLAIN)
	pyramid(st, c + b * Vector3(1.2, 3.9, 0.1), 1.3, 0.6, roof)
	# outside stair and a porch with a stone arch
	block(st, c + b * Vector3(-0.9, 0, -1.55), Vector3(1.6, 1.2, 0.7), b, C_STONE_D, RUBBLE, STONE)
	block(st, c + b * Vector3(-1.6, 0, 1.3), Vector3(1.2, 1.6, 0.6), b, C_WOOD, WOOD, PLAIN)

## a barn of planks with a straw roof
static func barn(st: SurfaceTool, c: Vector3, rot: float) -> void:
	var b := Basis(Vector3.UP, rot)
	block(st, c, Vector3(3.0, 1.7, 2.0), b, C_WOOD, WOOD, PLAIN)
	block(st, c + b * Vector3(0, 0, -1.01), Vector3(1.0, 1.4, 0.04), b, Color(0.1, 0.08, 0.07), DARK, PLAIN)
	gable(st, c + b * Vector3(0, 1.7, 0), 3.0, 2.0, 1.1, b, Color(0.7, 0.6, 0.36), C_WOOD, WOOD)

## a church: nave, aisles, apse, façade with a rose window, a bell tower; a dome if it is a cathedral
static func church(st: SurfaceTool, c: Vector3, rot: float, s: float, cathedral: bool) -> void:
	var b := Basis(Vector3.UP, rot)
	var wall := Color(0.92, 0.88, 0.8) if cathedral else Color(0.86, 0.8, 0.7)
	var roof := C_ROOF.darkened(0.05)
	var L := 6.0 * s
	var W := 2.6 * s
	var H := 3.2 * s
	block(st, c, Vector3(W, H, L), b, wall, STONE if not cathedral else BLANK, PLAIN)
	gable(st, c + b * Vector3(0, H, 0), L, W, W * 0.4, b * Basis(Vector3.UP, PI * 0.5), roof, wall, STONE)
	for sx in [-1.0, 1.0]:
		block(st, c + b * Vector3(sx * (W * 0.5 + 0.55 * s), 0, 0.3 * s), Vector3(1.1 * s, H * 0.62, L * 0.84), b, wall.darkened(0.05), STONE if not cathedral else BLANK, PLAIN)
		block(st, c + b * Vector3(sx * (W * 0.5 + 0.55 * s), H * 0.62, 0.3 * s), Vector3(1.2 * s, 0.1, L * 0.86), b, roof, TILES, TILES)
	# façade details: portal, rose window, marble bands on a cathedral
	block(st, c + b * Vector3(0, 0, -L * 0.5 - 0.02), Vector3(0.9 * s, 1.5 * s, 0.06), b, Color(0.25, 0.17, 0.12), WOOD, PLAIN)
	cylinder(st, c + b * Vector3(0, H * 0.72, -L * 0.5 - 0.01), 0.45 * s, 0.05, 10, Color(0.25, 0.3, 0.42), PLAIN)
	if cathedral:
		for k in 4:
			block(st, c + b * Vector3(0, H * (0.2 + k * 0.22), -L * 0.5 - 0.02), Vector3(W + 0.02, 0.1 * s, 0.05), b, Color(0.35, 0.4, 0.36), PLAIN, PLAIN)
		cylinder(st, c + b * Vector3(0, H * 0.85, L * 0.12), W * 0.62, H * 0.45, 12, wall, BLANK)
		dome(st, c + b * Vector3(0, H * 1.3, L * 0.12), W * 0.66, 12, Color(0.72, 0.38, 0.24))
	# apse
	cylinder(st, c + b * Vector3(0, 0, L * 0.5), W * 0.42, H * 0.75, 8, wall.darkened(0.05), STONE if not cathedral else BLANK, PI, rot)
	# bell tower
	var tw := c + b * Vector3(W * 0.5 + 1.4 * s, 0, L * 0.25)
	var th := H * (2.1 if cathedral else 1.7)
	block(st, tw, Vector3(1.2 * s, th, 1.2 * s), b, wall.darkened(0.03), STONE if not cathedral else BRICK, PLAIN)
	for q in 4:
		var bq := b * Basis(Vector3.UP, q * PI * 0.5)
		block(st, tw + bq * Vector3(0, th - 1.0 * s, -0.61 * s), Vector3(0.45 * s, 0.7 * s, 0.03), bq, Color(0.08, 0.06, 0.05), DARK, PLAIN)
	pyramid(st, tw + Vector3(0, th, 0), 1.3 * s, 1.0 * s, roof)

## the town hall: a stone palace with a tall tower, crowned with merlons
static func palazzo(st: SurfaceTool, c: Vector3, rot: float, s: float, banner: Color, simple := false) -> void:
	var b := Basis(Vector3.UP, rot)
	var col := Color(0.76, 0.7, 0.58)
	block(st, c, Vector3(4.0 * s, 3.6 * s, 3.0 * s), b, col, STONE, PLAIN)
	block(st, c + b * Vector3(0, 3.6 * s, 0), Vector3(4.4 * s, 0.4 * s, 3.4 * s), b, col.darkened(0.06), STONE, STONE)
	var y := 4.0 * s
	for q in (0 if simple else 4):
		var bq := b * Basis(Vector3.UP, q * PI * 0.5)
		var half := (2.2 if q % 2 == 0 else 1.7) * s - 0.1
		var depth := (1.7 if q % 2 == 0 else 2.2) * s - 0.1
		merlons(st, c + bq * Vector3(-half, y, depth), c + bq * Vector3(half, y, depth), 0.22, col, true, 0.36 * s)
	var tw := c + b * Vector3(1.0 * s, 0, 0)
	block(st, tw, Vector3(1.2 * s, 8.0 * s, 1.2 * s), b, col.darkened(0.04), STONE, PLAIN)
	block(st, tw + Vector3(0, 8.0 * s, 0), Vector3(1.6 * s, 0.4 * s, 1.6 * s), b, col.darkened(0.08), STONE, STONE)
	block(st, tw + Vector3(0, 8.4 * s, 0), Vector3(0.9 * s, 1.0 * s, 0.9 * s), b, col, STONE, PLAIN)
	pyramid(st, tw + Vector3(0, 9.4 * s, 0), 0.9 * s, 0.8 * s, C_ROOF.darkened(0.15))
	flag(st, tw + Vector3(0, 10.2 * s, 0), s, banner)
	block(st, c + b * Vector3(-0.8 * s, 0, -1.5 * s - 0.02), Vector3(0.8 * s, 1.4 * s, 0.05), b, Color(0.22, 0.15, 0.1), WOOD, PLAIN)

## a pole with a waving banner (team colour already chosen)
static func flag(st: SurfaceTool, base: Vector3, s: float, col: Color) -> void:
	block(st, base, Vector3(0.08 * s, 2.0 * s, 0.08 * s), Basis.IDENTITY, Color(0.3, 0.24, 0.18), PLAIN, PLAIN)
	var top := base + Vector3(0, 2.0 * s, 0)
	var p0 := top + Vector3(0.04, -0.1 * s, 0)
	var p1 := top + Vector3(1.1 * s, -0.3 * s, 0.15 * s)
	var p2 := top + Vector3(1.1 * s, -0.85 * s, 0.15 * s)
	var p3 := top + Vector3(0.04, -0.8 * s, 0)
	quad(st, p3, p2, p1, p0, col, PLAIN)
	block(st, top, Vector3(0.16 * s, 0.16 * s, 0.16 * s), Basis.IDENTITY, Color(0.9, 0.75, 0.3), PLAIN, PLAIN)

static func well(st: SurfaceTool, c: Vector3, s := 1.0) -> void:
	cylinder(st, c, 0.55 * s, 0.7 * s, 8, C_STONE, STONE)
	cylinder(st, c + Vector3(0, 0.62 * s, 0), 0.42 * s, 0.02, 8, Color(0.1, 0.16, 0.2), PLAIN)
	for sx in [-0.5, 0.5]:
		block(st, c + Vector3(sx * s, 0, 0), Vector3(0.1 * s, 1.5 * s, 0.1 * s), Basis.IDENTITY, C_WOOD, WOOD, PLAIN)
	gable(st, c + Vector3(0, 1.5 * s, 0), 1.2 * s, 0.8 * s, 0.4 * s, Basis.IDENTITY, C_ROOF, C_WOOD, WOOD)

## a market stall with a striped awning
static func stall(st: SurfaceTool, c: Vector3, rot: float, col: Color) -> void:
	var b := Basis(Vector3.UP, rot)
	block(st, c, Vector3(1.4, 0.8, 0.7), b, C_WOOD, WOOD, WOOD)
	for sx in [-0.65, 0.65]:
		block(st, c + b * Vector3(sx, 0, -0.3), Vector3(0.06, 1.6, 0.06), b, C_WOOD, PLAIN, PLAIN)
	var A := c + b * Vector3(-0.8, 1.6, -0.7); var B := c + b * Vector3(0.8, 1.6, -0.7)
	var C := c + b * Vector3(0.8, 1.25, 0.5); var D := c + b * Vector3(-0.8, 1.25, 0.5)
	quad(st, D, C, B, A, col, PLAIN)
	block(st, c + b * Vector3(0, 0.8, 0), Vector3(1.2, 0.2, 0.5), b, Color(0.8, 0.6, 0.3), STRAW, STRAW)

## a fence of posts and rails from a to b
static func fence(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var d := a.distance_to(b)
	var n := maxi(1, int(d / 1.2))
	var dir := (b - a).normalized()
	var bs := Basis(Vector3.UP, atan2(-dir.z, dir.x))
	for k in n + 1:
		block(st, a + dir * (d * k / n), Vector3(0.1, 0.8, 0.1), bs, C_WOOD, PLAIN, PLAIN)
	for y in [0.35, 0.65]:
		block(st, (a + b) * 0.5 + Vector3(0, y, 0), Vector3(d, 0.06, 0.05), bs, C_WOOD.lightened(0.05), WOOD, PLAIN)

## a tent (camps and bandit lairs)
static func tent(st: SurfaceTool, c: Vector3, rot: float, col: Color) -> void:
	var b := Basis(Vector3.UP, rot)
	var A := c + b * Vector3(-0.9, 0, -1.1); var B := c + b * Vector3(-0.9, 0, 1.1)
	var C := c + b * Vector3(0.9, 0, 1.1); var D := c + b * Vector3(0.9, 0, -1.1)
	var E := c + b * Vector3(0, 1.3, -1.1); var F := c + b * Vector3(0, 1.3, 1.1)
	quad(st, A, B, F, E, col, PLAIN)
	quad(st, C, D, E, F, col.darkened(0.12), PLAIN)
	tri3(st, D, A, E, col.darkened(0.25), DARK, Color(0, 0, 1, 1), Color(1, 0, 1, 1), Color(0.5, 1, 1, 1))
	tri3(st, B, C, F, col.darkened(0.06), PLAIN, Color(0, 0, 1, 1), Color(1, 0, 1, 1), Color(0.5, 1, 1, 1))

## a palisade of sharpened stakes along a ring
static func palisade(st: SurfaceTool, c: Vector3, r: float, gap_at := 0.0) -> void:
	var n := int(TAU * r / 0.4)
	for k in n:
		var t := TAU * k / n
		if absf(wrapf(t - gap_at, -PI, PI)) < 0.35:
			continue
		var p := c + Vector3(cos(t) * r, 0, sin(t) * r)
		var hh := 1.4 + 0.25 * sin(k * 1.7)
		block(st, p, Vector3(0.22, hh, 0.22), Basis(Vector3.UP, -t), C_WOOD.darkened(0.1), WOOD, PLAIN)
		pyramid(st, p + Vector3(0, hh, 0), 0.2, 0.3, C_WOOD.darkened(0.1), WOOD)

## a campfire: stones in a ring, logs and a flame
static func campfire(st: SurfaceTool, c: Vector3) -> void:
	for k in 7:
		var t := TAU * k / 7
		block(st, c + Vector3(cos(t) * 0.5, 0, sin(t) * 0.5), Vector3(0.22, 0.16, 0.22), Basis(Vector3.UP, t), C_STONE_D, RUBBLE, PLAIN)
	cone(st, c + Vector3(0, 0.05, 0), 0.3, 0.7, 5, Color(1.0, 0.6, 0.2), PLAIN)
	cone(st, c + Vector3(0, 0.05, 0), 0.18, 0.95, 5, Color(1.0, 0.85, 0.35), PLAIN)

## a broken wall: the top edge stepped and ragged
static func ruin_wall(st: SurfaceTool, a: Vector3, b: Vector3, h: float, thick: float, rng: RandomNumberGenerator) -> void:
	var d := a.distance_to(b)
	var n := maxi(2, int(d / 0.8))
	var dir := (b - a).normalized()
	var bs := Basis(Vector3.UP, atan2(-dir.z, dir.x))
	for k in n:
		var hh := h * clampf(0.35 + 0.65 * absf(sin(k * 0.9 + rng.randf())) + rng.randf_range(-0.2, 0.1), 0.15, 1.0)
		block(st, a + dir * (d * (k + 0.5) / n), Vector3(d / n + 0.02, hh, thick), bs, C_STONE.darkened(rng.randf_range(0.0, 0.12)), RUBBLE, RUBBLE)

## an existing mesh copied in with a transform (soldiers for groups on the map); its colours kept
static func append_mesh(st: SurfaceTool, src: ArrayMesh, xf: Transform3D) -> void:
	var arr := src.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var order: Array = []
	if idx.size() > 0:
		order = Array(idx)
	else:
		order = range(vs.size())
	for k in order:
		_v(st, xf * vs[k], (xf.basis * ns[k]).normalized(), cs[k], PLAIN, Color(0, 0, 1, 1))

## arrays of another mesh copied in with a transform (colours kept, plain surface)
static func append_arrays(st: SurfaceTool, arr: Array, xf: Transform3D) -> void:
	if arr.is_empty():
		return
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var order: Array = Array(arr[Mesh.ARRAY_INDEX]) if arr[Mesh.ARRAY_INDEX] != null else range(vs.size())
	for k in order:
		_v(st, xf * vs[k], (xf.basis * ns[k]).normalized(), cs[k], PLAIN, Color(0, 0, 1, 1))

static func commit(st: SurfaceTool, mat: Material = null) -> ArrayMesh:
	var m := st.commit()
	if mat:
		m.surface_set_material(0, mat)
	return m
