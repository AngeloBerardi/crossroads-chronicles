class_name HeroFigure
extends RefCounted
## The captain as the player made him: bust, on foot, on horseback and his banner, built from the
## numbers in `Aspetto`. All colours are written with alpha 0.5: shaders and tinting leave them be
## (the soldiers' colours, instead, change from man to man).

const STEEL := Figures.STEEL
const MAIL := Figures.MAIL
const LEATHER := Figures.LEATHER
const GOLD := Figures.GOLD
const DARK := Figures.DARK
const BOOT := Figures.BOOT
const HOSE := Color(0.34, 0.27, 0.21)
const ARM := Figures.ARM

## swap the team markers for the company's colours and mark every colour as final
static func _finish(src: ArrayMesh, look: Dictionary) -> ArrayMesh:
	var arr := src.surface_get_arrays(0)
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var team := Aspetto.colour(look)
	var trim := Aspetto.accent(look)
	for k in cols.size():
		var c := cols[k]
		if c.r > 0.4 and c.g < 0.1 and c.b > 0.4:
			c = team * c.r
		elif c.r < 0.1 and c.g > 0.4 and c.b > 0.4:
			c = trim * c.g
		c.a = 0.5
		cols[k] = c
	arr[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## a mesh built with the soldiers' markers, dressed as the captain: his colours and his skin
static func dress(src: ArrayMesh, look: Dictionary) -> ArrayMesh:
	var arr := src.surface_get_arrays(0)
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var skin: Color = Aspetto.SKINS[look["skin"]]
	for k in cols.size():
		var c := cols[k]
		# the soldiers' skin tone, plain or shaded (hose and leather are much darker)
		if c.a > 0.75 and c.r > 0.7 and c.b > 0.4 and absf(c.g / c.r - 0.79) < 0.04 and absf(c.b / c.r - 0.605) < 0.045:
			cols[k] = skin * (c.r / Figures.SKIN.r)
	arr[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _finish(m, look)

## the charge of the arms laid flat on a plane: `u` to the right and `v` up, as seen from outside
static func emblem(st: Sculpt, look: Dictionary, at: Vector3, u: Vector3, v: Vector3, w: float, h: float, col: Color, uv := Vector2.ZERO) -> void:
	var n := u.cross(v).normalized()
	for poly: PackedVector2Array in Aspetto.emblem_shapes(int(look.get("emblem", 0))):
		var idx := Geometry2D.triangulate_polygon(poly)
		for i in range(0, idx.size(), 3):
			var p: Array = []
			for k in 3:
				var q := poly[idx[i + k]]
				p.append(at + u * q.x * w + v * q.y * h)
			Figures._tri(st, p[0], p[1], p[2], n, n, n, col, uv)

# ---------------------------------------------------------------- the head

## face, hair, beard and headgear; `c` is the middle of the skull
static func head(st: Sculpt, c: Vector3, look: Dictionary) -> void:
	var female := int(look["f"]) == 1
	var skin: Color = Aspetto.SKINS[look["skin"]]
	var tint: Color = Aspetto.TINTS[look["tint"]]
	var hat := int(look["hat"])
	var closed := hat == 9
	var w := 0.93 if female else 1.0
	Figures.loft(st, [[c + Vector3(0, -0.126, -0.028), 0.026 * w, 0.030], [c + Vector3(0, -0.108, -0.022), 0.058 * w, 0.070],
		[c + Vector3(0, -0.068, -0.012), (0.080 if female else 0.090), 0.100], [c + Vector3(0, -0.018, -0.002), 0.103 * w, 0.112],
		[c + Vector3(0, 0.040, 0.002), 0.106 * w, 0.116], [c + Vector3(0, 0.092, 0.006), 0.088 * w, 0.100],
		[c + Vector3(0, 0.126, 0.010), 0.046, 0.056]], 14, skin)
	# nose, eyes, brows, mouth, ears
	Figures.prism(st, c + Vector3(0, 0.022, -0.108), c + Vector3(0, -0.026, -0.126), Vector2(0.012, 0.012), Vector2(0.022 if not female else 0.017, 0.016), 6, skin.darkened(0.07))
	var patched := int(look["mark"]) == 2
	for sx: float in [-0.041, 0.041]:
		if not (patched and sx < 0.0):
			Figures.ellipsoid(st, c + Vector3(sx, 0.018, -0.104), Vector3(0.022, 0.014, 0.01), Color(0.93, 0.91, 0.87), Vector2.ZERO, 6, 4)
			Figures.ellipsoid(st, c + Vector3(sx, 0.018, -0.113), Vector3(0.011, 0.012, 0.005), Aspetto.EYES[look["eyes"]], Vector2.ZERO, 6, 4)
		Figures.box(st, c + Vector3(sx, 0.047 if female else 0.044, -0.108), Vector3(0.044, 0.008 if female else 0.012, 0.014), tint.darkened(0.15), Vector2.ZERO,
			Basis(Vector3.BACK, 0.08 if sx > 0.0 else -0.08))
		Figures.ellipsoid(st, c + Vector3(signf(sx) * (0.102 if female else 0.108), 0.0, 0.0), Vector3(0.018, 0.034, 0.024), skin.darkened(0.05), Vector2.ZERO, 6, 4)
	var lips := skin.lerp(Color(0.62, 0.20, 0.18), 0.55 if female else 0.3)
	Figures.box(st, c + Vector3(0, -0.059, -0.108 if int(look["beard"]) < 2 else -0.122), Vector3(0.042, 0.011 if female else 0.008, 0.008), lips)
	match int(look["mark"]):
		1:
			Figures.box(st, c + Vector3(0.056, -0.012, -0.099), Vector3(0.008, 0.082, 0.012), skin.lerp(Color(0.6, 0.2, 0.18), 0.55), Vector2.ZERO, Basis(Vector3.BACK, 0.45))
		2:
			Figures.ellipsoid(st, c + Vector3(-0.043, 0.02, -0.108), Vector3(0.029, 0.025, 0.012), Color(0.08, 0.06, 0.05), Vector2.ZERO, 8, 4)
			Figures.box(st, c + Vector3(0.0, 0.05, -0.113), Vector3(0.17, 0.009, 0.008), Color(0.08, 0.06, 0.05), Vector2.ZERO, Basis(Vector3.BACK, 0.3))
		3:
			for d: Vector2 in [Vector2(0.05, -0.012), Vector2(0.065, -0.022), Vector2(0.038, -0.024), Vector2(0.058, -0.036), Vector2(0.026, -0.006)]:
				for sx in [-1.0, 1.0]:
					Figures.ellipsoid(st, c + Vector3(sx * d.x, d.y, -0.103 + d.x * d.x * 4.0), Vector3(0.0055, 0.0055, 0.004), skin.darkened(0.28), Vector2.ZERO, 4, 3)
	_hair(st, c, int(look["hair"]), tint, skin, hat)
	_beard(st, c, int(look["beard"]), tint)
	if closed:
		Figures.helmet(st, "armet", c + Vector3(0, 0.06, 0))
	else:
		_hat(st, c + Vector3(0, 0.06, 0), hat, look)

static func _hair(st: Sculpt, c: Vector3, style: int, tint: Color, skin: Color, hat: int) -> void:
	if style == 7:
		return
	if style == 1:
		Figures.ellipsoid(st, c + Vector3(0, 0.032, 0.012), Vector3(0.108, 0.105, 0.116), tint.lerp(skin, 0.5), Vector2.ZERO, 12, 8)
		return
	Figures.ellipsoid(st, c + Vector3(0, 0.037, 0.019), Vector3(0.114, 0.108, 0.121), tint, Vector2.ZERO, 12, 8)
	match style:
		0:
			if hat == 0:
				Figures.ellipsoid(st, c + Vector3(0.015, 0.105, -0.045), Vector3(0.085, 0.045, 0.07), tint.lightened(0.04), Vector2.ZERO, 8, 5)
		2, 3:
			var drop := 0.11 if style == 2 else 0.2
			for sx: float in [-0.102, 0.102]:
				Figures.ellipsoid(st, c + Vector3(sx, 0.03 - drop * 0.5, 0.025), Vector3(0.034, drop * 0.75, 0.082), tint, Vector2.ZERO, 8, 6)
			Figures.ellipsoid(st, c + Vector3(0, 0.02 - drop * 0.55, 0.088), Vector3(0.116, drop * 0.85, 0.058), tint.darkened(0.06), Vector2.ZERO, 10, 6)
			if hat == 0:
				Figures.ellipsoid(st, c + Vector3(0.02, 0.098, -0.055), Vector3(0.085, 0.04, 0.06), tint.lightened(0.04), Vector2.ZERO, 8, 5)
		4:
			Figures.ellipsoid(st, c + Vector3(0, 0.03, 0.135), Vector3(0.04, 0.04, 0.035), tint.darkened(0.1), Vector2.ZERO, 8, 4)
			Figures.prism(st, c + Vector3(0, 0.025, 0.15), c + Vector3(0, -0.19, 0.2), Vector2(0.045, 0.04), Vector2(0.012, 0.012), 8, tint)
		5:
			var path := [Vector3(0.06, -0.01, 0.11), Vector3(0.095, -0.07, 0.095), Vector3(0.118, -0.13, 0.05), Vector3(0.122, -0.185, -0.005),
				Vector3(0.115, -0.24, -0.052), Vector3(0.105, -0.295, -0.075), Vector3(0.1, -0.345, -0.082)]
			for k in path.size():
				var r := 0.042 - k * 0.0038
				Figures.ellipsoid(st, c + path[k], Vector3(r, r * 1.15, r), tint if k % 2 == 0 else tint.darkened(0.14), Vector2.ZERO, 7, 4)
		6:
			if hat != 0:
				return
			for k in 46:
				var y := 1.0 - 1.35 * (k + 0.5) / 46.0
				var rr := sqrt(maxf(0.0, 1.0 - y * y))
				var a := k * 2.39996
				var p := Vector3(cos(a) * rr * 0.112, y * 0.11 + 0.036, sin(a) * rr * 0.12 + 0.019)
				if p.z < -0.065 and p.y < 0.088:
					continue
				Figures.ellipsoid(st, c + p, Vector3(0.033, 0.031, 0.033), tint if k % 3 != 0 else tint.lightened(0.09), Vector2.ZERO, 6, 3)

static func _beard(st: Sculpt, c: Vector3, kind: int, tint: Color) -> void:
	if kind == 0:
		return
	for sx: float in [-1.0, 1.0]:
		Figures.prism(st, c + Vector3(sx * 0.004, -0.043, -0.122), c + Vector3(sx * 0.052, -0.062, -0.104), Vector2(0.013, 0.012), Vector2(0.005, 0.005), 6, tint)
	match kind:
		2:
			Figures.ellipsoid(st, c + Vector3(0, -0.098, -0.084), Vector3(0.034, 0.04, 0.032), tint, Vector2.ZERO, 8, 5)
		3:
			Figures.ellipsoid(st, c + Vector3(0, -0.077, -0.043), Vector3(0.09, 0.062, 0.074), tint, Vector2.ZERO, 12, 7)
		4:
			Figures.ellipsoid(st, c + Vector3(0, -0.09, -0.042), Vector3(0.106, 0.088, 0.084), tint, Vector2.ZERO, 12, 7)
		5:
			Figures.ellipsoid(st, c + Vector3(0, -0.088, -0.042), Vector3(0.1, 0.082, 0.082), tint, Vector2.ZERO, 12, 7)
			Figures.prism(st, c + Vector3(0, -0.11, -0.07), c + Vector3(0, -0.27, -0.115), Vector2(0.078, 0.042), Vector2(0.018, 0.012), 8, tint.darkened(0.05))

## headgear; `c` is the crown of the head
static func _hat(st: Sculpt, c: Vector3, hat: int, look: Dictionary) -> void:
	var cloth := Aspetto.colour(look).darkened(0.18)
	var trim := Aspetto.accent(look)
	match hat:
		1, 5:
			var col: Color = cloth if hat == 1 else MAIL
			Figures.ellipsoid(st, c + Vector3(0, -0.055, 0.032), Vector3(0.14, 0.16, 0.128), col, Vector2.ZERO, 12, 8)
			# the edge round the face
			for k in 14:
				var a := lerpf(-0.35, PI + 0.35, k / 13.0)
				var p := Vector3(cos(a) * 0.108, sin(a) * 0.135 - 0.07, -0.088)
				Figures.ellipsoid(st, c + p, Vector3(0.026, 0.03, 0.024), col.lightened(0.06), Vector2.ZERO, 6, 3)
			Figures.prism(st, c + Vector3(0, -0.18, 0.02), c + Vector3(0, -0.27, 0.025), Vector2(0.13, 0.125), Vector2(0.23, 0.18), 12, col.darkened(0.05))
		2:
			Figures.lathe(st, c, [Vector2(0.128, -0.005), Vector2(0.126, 0.075), Vector2(0.08, 0.13), Vector2(0.0, 0.145)], 14, cloth)
			Figures.lathe(st, c + Vector3(0, -0.012, 0), [Vector2(0.132, 0.0), Vector2(0.132, 0.035)], 14, trim)
		3:
			Figures.lathe(st, c, [Vector2(0.245, -0.005), Vector2(0.235, 0.015), Vector2(0.13, 0.025), Vector2(0.112, 0.1), Vector2(0.0, 0.122)], 16, cloth, Vector2.ZERO, 1.1)
			Figures.lathe(st, c + Vector3(0, 0.018, 0), [Vector2(0.135, 0.0), Vector2(0.126, 0.032)], 14, trim, Vector2.ZERO, 1.1)
			Figures.plume(st, c + Vector3(0.095, 0.07, 0.0), trim)
		4:
			Figures.ellipsoid(st, c + Vector3(0, 0.015, 0.024), Vector3(0.132, 0.072, 0.136), cloth, Vector2.ZERO, 12, 6)
			Figures.prism(st, c + Vector3(0.02, -0.04, 0.135), c + Vector3(0.07, -0.17, 0.19), Vector2(0.03, 0.012), Vector2(0.008, 0.004), 4, cloth.darkened(0.1))
		6:
			Figures.helmet(st, "sallet", c + Vector3(0, 0.032, 0))
		7:
			_barbute(st, c)
		8:
			Figures.helmet(st, "morion", c + Vector3(0, 0.022, 0))
		10:
			Figures.helmet(st, "gilded", c)
			Figures.plume(st, c + Vector3(0, 0.15, 0.02), trim)

## the closed bascinet of the footmen, open in a T so the eyes and mouth show
static func _barbute(st: Sculpt, c: Vector3) -> void:
	Figures.ellipsoid(st, c + Vector3(0, 0.018, 0.008), Vector3(0.136, 0.108, 0.14), STEEL, Vector2.ZERO, 14, 8)
	Figures.ellipsoid(st, c + Vector3(0, -0.075, 0.045), Vector3(0.132, 0.13, 0.105), STEEL.darkened(0.06), Vector2.ZERO, 12, 8)
	for sx: float in [-1.0, 1.0]:
		Figures.prism(st, c + Vector3(sx * 0.098, -0.02, -0.075), c + Vector3(sx * 0.07, -0.19, -0.095), Vector2(0.045, 0.05), Vector2(0.028, 0.03), 8, STEEL.darkened(0.03))
	Figures.box(st, c + Vector3(0, 0.012, -0.128), Vector3(0.018, 0.07, 0.012), STEEL.darkened(0.15))

# ---------------------------------------------------------------- the body

static func _sleeve(look: Dictionary) -> Color:
	return [Aspetto.colour(look).darkened(0.1), MAIL, Aspetto.colour(look).darkened(0.25), STEEL][look["armour"]]

## the trunk between `y0` (hips) and `y1` (shoulders), with the arms painted where they belong
static func _chest(st: Sculpt, look: Dictionary, y0: float, y1: float, z: float) -> void:
	var armour := int(look["armour"])
	var coat := Aspetto.colour(look)
	var trim := Aspetto.accent(look)
	var mid := (y0 + y1) * 0.5
	var h := y1 - y0
	var under: Color = [LEATHER.darkened(0.1), MAIL, coat.darkened(0.2), MAIL][armour]
	var at := func(t: float, dz := 0.0) -> Vector3: return Vector3(0, y0 + h * t, z + dz)
	Figures.loft(st, [[at.call(-0.16), 0.224, 0.168], [at.call(0.06), 0.208, 0.150], [at.call(0.30), 0.184, 0.132]], 16, under, Vector2.ZERO, false)
	var trunk := [[at.call(0.0), 0.188, 0.134], [at.call(0.28), 0.176, 0.126], [at.call(0.54, -0.004), 0.208, 0.150],
		[at.call(0.78, -0.004), 0.238, 0.160], [at.call(0.93, 0.004), 0.232, 0.142], [at.call(1.02, 0.008), 0.150, 0.104], [at.call(1.065, 0.008), 0.070, 0.070]]
	Figures.loft(st, trunk, 16, coat)
	match armour:
		0:
			# a padded jerkin laced down the front, a leather yoke over the shoulders
			for k in 4:
				for sx: float in [-1.0, 1.0]:
					Figures.box(st, Vector3(0, y0 + h * (0.4 + 0.13 * k), z - 0.158), Vector3(0.08, 0.012, 0.008), trim, Vector2.ZERO, Basis(Vector3.BACK, sx * 0.5))
			Figures.loft(st, [[at.call(0.84, -0.002), 0.246, 0.168], [at.call(0.96, 0.004), 0.222, 0.146], [at.call(1.04, 0.008), 0.120, 0.098]], 16, LEATHER, Vector2.ZERO, false)
		1:
			Figures.loft(st, [[at.call(0.88, -0.002), 0.244, 0.166], [at.call(0.99, 0.006), 0.190, 0.130], [at.call(1.08, 0.008), 0.080, 0.080]], 16, MAIL, Vector2.ZERO, false)
		2:
			for row in 5:
				for col in range(-3, 4):
					var x := col * 0.06 + (0.03 if row % 2 == 1 else 0.0)
					if absf(x) > 0.19:
						continue
					var depth := 0.158 * sqrt(maxf(0.0, 1.0 - pow(x / 0.235, 2.0)))
					Figures.ellipsoid(st, Vector3(x, y0 + h * (0.34 + 0.12 * row), z - depth), Vector3(0.012, 0.012, 0.008), GOLD, Vector2.ZERO, 5, 3)
		3:
			Figures.loft(st, [[at.call(0.30, -0.008), 0.188, 0.142], [at.call(0.52, -0.014), 0.222, 0.168], [at.call(0.76, -0.014), 0.252, 0.178],
				[at.call(0.92, -0.002), 0.240, 0.158], [at.call(1.0, 0.006), 0.180, 0.120]], 18, STEEL, Vector2.ZERO, false)
			Figures.lathe(st, at.call(0.97, 0.006), [Vector2(0.122, 0.0), Vector2(0.078, 0.07)], 14, STEEL.lightened(0.08))
			Figures.loft(st, [[at.call(0.31, -0.01), 0.196, 0.150], [at.call(0.35, -0.01), 0.200, 0.152]], 18, GOLD, Vector2.ZERO, false)
			Figures.prism(st, at.call(0.9, -0.17), at.call(0.38, -0.162), Vector2(0.01, 0.01), Vector2(0.008, 0.008), 4, STEEL.lightened(0.18))
	# belt and buckle
	Figures.loft(st, [[at.call(0.21), 0.196, 0.146], [at.call(0.30), 0.190, 0.142]], 16, LEATHER, Vector2.ZERO, false)
	Figures.box(st, Vector3(0.08, y0 + h * 0.255, z - 0.142), Vector3(0.068, 0.062, 0.02), GOLD)
	# the arms on the breast: a shield of cloth on plate, straight on the cloth otherwise
	if int(look["emblem"]) > 0:
		if armour == 3:
			Figures.box(st, Vector3(0, mid + h * 0.15, z - 0.19), Vector3(0.19, h * 0.37, 0.01), coat)
			emblem(st, look, Vector3(0, mid + h * 0.15, z - 0.198), Vector3.LEFT, Vector3.UP, 0.15, h * 0.3, trim)
		else:
			emblem(st, look, Vector3(0, mid + h * 0.14, z - 0.174), Vector3.LEFT, Vector3.UP, 0.21, h * 0.38, trim)
	for sx: float in [-0.25, 0.25]:
		var big := armour == 3
		var sh := Vector3(sx, y1 - h * 0.07, z)
		Figures.ellipsoid(st, sh, Vector3(0.106 if big else 0.092, 0.084 if big else 0.072, 0.114 if big else 0.1),
			[LEATHER, MAIL, coat.darkened(0.15), STEEL.lightened(0.05)][armour], Vector2.ZERO, 12, 7)
		if big:
			Figures.lathe(st, sh + Vector3(signf(sx) * 0.012, -0.068, 0), [Vector2(0.098, 0.0), Vector2(0.092, 0.058)], 12, STEEL.darkened(0.08))
			Figures.ellipsoid(st, Vector3(sx * 1.05, y1 + h * 0.0, z), Vector3(0.04, 0.02, 0.048), GOLD, Vector2.ZERO, 8, 4)
	Figures.prism(st, Vector3(0, y1 - 0.0, z), Vector3(0, y1 + 0.1, z), Vector2(0.056, 0.056), Vector2(0.05, 0.05), 10, Aspetto.SKINS[look["skin"]], Vector2.ZERO, false)

static func _cloak(st: Sculpt, look: Dictionary, top: float, bottom: float, z: float) -> void:
	var k := int(look["cloak"])
	if k == 0:
		return
	var col: Color = Aspetto.COLOURS[k - 1].darkened(0.12)
	Figures.cloak(st, col, top, bottom, z, 0.4)
	for sx: float in [-0.2, 0.2]:
		Figures.prism(st, Vector3(sx, top + 0.02, z + 0.12), Vector3(sx * 0.85, top - 0.06, z - 0.12), Vector2(0.05, 0.03), Vector2(0.032, 0.022), 6, col)
		Figures.ellipsoid(st, Vector3(sx * 0.85, top - 0.07, z - 0.14), Vector3(0.03, 0.03, 0.018), GOLD, Vector2.ZERO, 6, 3)

static func _arm(st: Sculpt, look: Dictionary, shoulder: Vector3, elbow: Vector3, hand: Vector3, uv := Vector2.ZERO) -> void:
	var sleeve := _sleeve(look)
	var plate := int(look["armour"]) == 3
	Figures.arm(st, shoulder, elbow, hand, sleeve, sleeve, STEEL if plate else Aspetto.SKINS[look["skin"]], uv)
	if plate:
		Figures.ellipsoid(st, elbow, Vector3(0.062, 0.062, 0.062), STEEL.lightened(0.1), uv, 10, 5)

## a heater shield on the left side bearing the arms
static func _shield(st: Sculpt, look: Dictionary, c: Vector3, h: float, w: float) -> void:
	var pts := [Vector2(-w * 0.5, h * 0.5), Vector2(w * 0.5, h * 0.5), Vector2(w * 0.5, -h * 0.05), Vector2(w * 0.32, -h * 0.36), Vector2(0, -h * 0.5), Vector2(-w * 0.32, -h * 0.36), Vector2(-w * 0.5, -h * 0.05)]
	var th := 0.045
	var turn := Basis(Vector3.UP, -0.95)
	var out := turn * Vector3(-1, 0, 0)
	var coat := Aspetto.colour(look)
	var keep := st.limb
	if not st.mounted:
		st.limb = 10
	for k in pts.size():
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[(k + 1) % pts.size()]
		var A := c + turn * Vector3(-th, a.y, a.x)
		var B := c + turn * Vector3(-th, b.y, b.x)
		Figures._tri(st, c + turn * Vector3(-th - 0.02, 0, 0), A, B, out, out, out, coat, Vector2.ZERO)
		Figures._tri(st, c + turn * Vector3(th, 0, 0), c + turn * Vector3(th, b.y, b.x), c + turn * Vector3(th, a.y, a.x), -out, -out, -out, LEATHER, Vector2.ZERO)
		Figures.prism(st, A, B, Vector2(0.022, 0.022), Vector2(0.022, 0.022), 5, STEEL.darkened(0.12))
	if int(look["emblem"]) > 0:
		emblem(st, look, c + turn * Vector3(-th - 0.028, h * 0.05, 0), turn * Vector3.BACK, Vector3.UP, w * 0.74, h * 0.66, Aspetto.accent(look))
	else:
		Figures.ellipsoid(st, c + turn * Vector3(-th - 0.015, h * 0.08, 0), Vector3(0.05, 0.07, 0.05), STEEL, Vector2.ZERO, 8, 4)
	st.limb = keep

## head and shoulders
static func bust(look: Dictionary) -> ArrayMesh:
	var st := Figures._st()
	_torso_standing(st, look)
	# the torso brings only the shield arm: the other one comes with the sword, which a bust has not
	_arm(st, look, Vector3(0.262, 1.385, 0.0), Vector3(0.315, 1.13, 0.02), Vector3(0.3, 1.0, -0.19))
	return _finish(st.commit(), look)

static func _torso_standing(st: Sculpt, look: Dictionary) -> void:
	st.limb = 12
	_chest(st, look, 0.8, 1.43, 0.0)
	_cloak(st, look, 1.43, 0.55, 0.0)
	st.limb = 10
	_arm(st, look, Vector3(-0.262, 1.385, 0.0), Vector3(-0.315, 1.13, 0.02), Vector3(-0.3, 1.0, -0.19))
	st.limb = 12
	st.swell = 1.19
	st.swell_at = Vector3(0, 1.5, 0)
	head(st, Vector3(0, 1.64, 0), look)
	st.swell = 1.0

## standing, sword in hand and shield on the arm (`pose`: the blade held upright)
static func foot(look: Dictionary, pose := true) -> ArrayMesh:
	var st := Figures._st()
	var plate := int(look["armour"]) == 3
	Figures.legs(st, STEEL.darkened(0.08) if plate else HOSE)
	_torso_standing(st, look)
	_arm(st, look, Vector3(0.262, 1.385, 0.0), Vector3(0.33, 1.13, 0.02), Vector3(0.31, 1.0, -0.2), ARM)
	Figures.blade(st, pose, 0.92, 0.032, Vector3(0.31, 1.0, -0.22), GOLD)
	_shield(st, look, Vector3(-0.42, 1.08, -0.18), 0.66, 0.48)
	return _finish(st.commit(), look)

## in the saddle of his own horse
static func rider(look: Dictionary, pose := true) -> ArrayMesh:
	var st := Figures._st()
	var hc: Color = Aspetto.COATS[look["horse"]]
	var bard := int(look["bard"])
	var o := {"plate": bard == 2}
	if int(look["horse"]) == 5:
		o["pinto"] = Color(0.42, 0.24, 0.13)
	var trim := Aspetto.accent(look)
	Figures.horse(st, hc, bard == 1, o)
	st.mounted = true
	st.limb = 7
	if bard == 1 and int(look["emblem"]) > 0:
		emblem(st, look, Vector3(0.408, 0.96, 0.48), Vector3.FORWARD, Vector3.UP, 0.32, 0.34, trim)
		emblem(st, look, Vector3(-0.408, 0.96, 0.48), Vector3.BACK, Vector3.UP, 0.32, 0.34, trim)
	var plate := int(look["armour"]) == 3
	Figures.riding_legs(st, STEEL.darkened(0.08) if plate else HOSE)
	_chest(st, look, 1.64, 2.18, 0.02)
	_cloak(st, look, 2.18, 1.42, 0.02)
	st.swell = 1.19
	st.swell_at = Vector3(0, 2.25, 0.02)
	head(st, Vector3(0, 2.39, 0.02), look)
	st.swell = 1.0
	_arm(st, look, Vector3(-0.262, 2.13, 0.02), Vector3(-0.33, 1.9, 0.04), Vector3(-0.2, 1.8, -0.22))
	_shield(st, look, Vector3(-0.42, 1.9, -0.08), 0.52, 0.4)
	_arm(st, look, Vector3(0.262, 2.13, 0.02), Vector3(0.34, 1.9, 0.04), Vector3(0.33, 1.92, -0.22), ARM)
	var tip := Vector3(0.4, 2.85, -0.5) if pose else Vector3(0.33, 1.96, -1.2)
	Figures.blade(st, pose, (tip - Vector3(0.33, 1.93, -0.36)).length(), 0.032, Vector3(0.33, 1.9, -0.22), GOLD)
	return _finish(st.commit(), look)

## the company's banner: its colour, its arms on both faces
static func flag(look: Dictionary) -> ArrayMesh:
	var st := Figures._st()
	var coat := Aspetto.colour(look)
	var trim := Aspetto.accent(look)
	var wood := Color(0.48, 0.33, 0.2)
	Figures.box(st, Vector3(0, 3.0, 0), Vector3(0.1, 6.0, 0.1), wood)
	Figures.box(st, Vector3(0.75, 5.75, 0), Vector3(1.6, 0.06, 0.06), wood.darkened(0.1))
	Figures.box(st, Vector3(0.75, 5.1, 0), Vector3(1.4, 1.2, 0.05), coat)
	Figures.box(st, Vector3(0.34, 4.25, 0), Vector3(0.58, 0.5, 0.05), coat)
	Figures.box(st, Vector3(1.16, 4.25, 0), Vector3(0.58, 0.5, 0.05), coat)
	Figures.box(st, Vector3(0, 6.1, 0), Vector3(0.24, 0.24, 0.24), GOLD)
	Figures.box(st, Vector3(0, 6.35, 0), Vector3(0.08, 0.3, 0.08), GOLD)
	if int(look["emblem"]) > 0:
		emblem(st, look, Vector3(0.75, 5.08, 0.031), Vector3.RIGHT, Vector3.UP, 1.06, 1.0, trim)
		emblem(st, look, Vector3(0.75, 5.08, -0.031), Vector3.LEFT, Vector3.UP, 1.06, 1.0, trim)
	else:
		Figures.box(st, Vector3(0.75, 5.1, 0.0), Vector3(1.4, 0.24, 0.06), trim)
	return _finish(st.commit(), look)
