class_name Fauna
extends RefCounted
## The wild beasts of the climates, modelled in code with the soft shapes of Figures: deer, boar,
## wolves, goats, elk, bears, reindeer, seals, wild horses, bison, camels, vultures, gazelles,
## elephants, lions, parrots, monkeys, tigers. They face -z and stand on y = 0, sized in metres.
## UV marks what the shader moves (shaders/fauna.gdshader): LEG the legs, HEAD the neck and head.

const LEG := Vector2(0, 1)
const HEAD := Vector2(0.5, 0)
const WING := Vector2(1, 0)

## who lives in every climate (Mappa.biome): [kind, how many in a herd (least, most), weight]
const HERDS := [
	[["deer", 3, 7, 0.5], ["boar", 2, 5, 0.3], ["wolf", 2, 4, 0.2]],
	[["goat", 5, 11, 0.6], ["sheep", 8, 16, 0.4]],
	[["elk", 2, 4, 0.4], ["bear", 1, 2, 0.2], ["wolf", 3, 6, 0.4]],
	[["reindeer", 6, 14, 0.7], ["seal", 3, 8, 0.3]],
	[["wildhorse", 4, 10, 0.55], ["bison", 4, 10, 0.45]],
	[["camel", 2, 6, 0.65], ["vulture", 2, 5, 0.35]],
	[["gazelle", 6, 14, 0.5], ["elephant", 2, 5, 0.28], ["lion", 2, 5, 0.22]],
	[["parrot", 4, 9, 0.35], ["monkey", 3, 8, 0.4], ["tiger", 1, 2, 0.25]],
]
const KINDS := ["deer", "boar", "wolf", "goat", "sheep", "elk", "bear", "reindeer", "seal", "wildhorse", "bison",
	"camel", "vulture", "gazelle", "elephant", "lion", "parrot", "monkey", "tiger"]

## the herd for a climate, drawn with `r` in 0..1
static func pick(biome: int, r: float) -> Array:
	var rows: Array = HERDS[clampi(biome, 0, HERDS.size() - 1)]
	var left := r
	for row in rows:
		left -= float(row[3])
		if left <= 0.0:
			return row
	return rows[rows.size() - 1]

static func model(kind: String) -> ArrayMesh:
	match kind:
		"sheep": return Figures.sheep()
		"seal": return _seal()
		"vulture": return _bird(Color(0.17, 0.13, 0.11), Color(0.72, 0.52, 0.46), 1.0, 0.42)
		"parrot": return _bird(Color(0.82, 0.12, 0.08), Color(0.12, 0.34, 0.78), 0.46, 0.05)
		"monkey": return _monkey()
	var o: Dictionary = {}
	match kind:
		"deer": o = {"h": 0.98, "l": 0.55, "w": 0.19, "t": 0.22, "col": Color(0.55, 0.34, 0.17), "neck": 0.34, "up": 0.5, "head": 0.1, "leg": 0.045, "horns": "antlers", "rump": Color(0.92, 0.86, 0.72)}
		"elk": o = {"h": 1.5, "l": 0.8, "w": 0.3, "t": 0.36, "col": Color(0.32, 0.22, 0.14), "neck": 0.42, "up": 0.45, "head": 0.17, "leg": 0.07, "horns": "palmate", "hump": 0.14}
		"reindeer": o = {"h": 1.0, "l": 0.6, "w": 0.24, "t": 0.27, "col": Color(0.46, 0.38, 0.30), "neck": 0.3, "up": 0.28, "head": 0.12, "leg": 0.055, "horns": "antlers", "ruff": Color(0.88, 0.86, 0.80)}
		"boar": o = {"h": 0.52, "l": 0.46, "w": 0.22, "t": 0.26, "col": Color(0.24, 0.17, 0.13), "neck": 0.1, "up": -0.02, "head": 0.15, "leg": 0.05, "tusks": true, "mane": Color(0.14, 0.1, 0.08), "hump": 0.08}
		"wolf": o = {"h": 0.62, "l": 0.45, "w": 0.15, "t": 0.18, "col": Color(0.46, 0.44, 0.41), "neck": 0.22, "up": 0.2, "head": 0.11, "leg": 0.04, "brush": true}
		"goat": o = {"h": 0.58, "l": 0.38, "w": 0.15, "t": 0.18, "col": Color(0.72, 0.62, 0.46), "neck": 0.2, "up": 0.3, "head": 0.09, "leg": 0.035, "horns": "curved"}
		"bear": o = {"h": 0.8, "l": 0.68, "w": 0.4, "t": 0.44, "col": Color(0.30, 0.18, 0.10), "neck": 0.18, "up": 0.08, "head": 0.24, "leg": 0.13, "hump": 0.14, "ears": 0.09}
		"wildhorse": o = {"h": 1.18, "l": 0.68, "w": 0.26, "t": 0.31, "col": Color(0.52, 0.33, 0.16), "neck": 0.45, "up": 0.55, "head": 0.13, "leg": 0.06, "mane": Color(0.16, 0.09, 0.05), "brush": true}
		"bison": o = {"h": 1.2, "l": 0.8, "w": 0.4, "t": 0.46, "col": Color(0.27, 0.17, 0.10), "neck": 0.22, "up": -0.14, "head": 0.27, "leg": 0.1, "hump": 0.34, "horns": "short", "mane": Color(0.18, 0.11, 0.06)}
		"camel": o = {"h": 1.62, "l": 0.78, "w": 0.3, "t": 0.36, "col": Color(0.76, 0.58, 0.33), "neck": 0.62, "up": 0.6, "head": 0.14, "leg": 0.075, "humps": 2}
		"gazelle": o = {"h": 0.74, "l": 0.4, "w": 0.13, "t": 0.16, "col": Color(0.78, 0.55, 0.26), "neck": 0.24, "up": 0.42, "head": 0.075, "leg": 0.028, "horns": "lyre", "rump": Color(0.95, 0.92, 0.84), "flank": Color(0.22, 0.13, 0.07)}
		"elephant": o = {"h": 2.25, "l": 1.2, "w": 0.7, "t": 0.78, "col": Color(0.44, 0.40, 0.39), "neck": 0.28, "up": 0.28, "head": 0.52, "leg": 0.24, "trunk": true, "tusks": true, "ears": 0.55}
		"lion": o = {"h": 0.82, "l": 0.62, "w": 0.22, "t": 0.25, "col": Color(0.80, 0.58, 0.24), "neck": 0.18, "up": 0.24, "head": 0.18, "leg": 0.075, "mane": Color(0.46, 0.25, 0.09), "ruff": Color(0.50, 0.28, 0.10), "tuft": true}
		"tiger": o = {"h": 0.8, "l": 0.68, "w": 0.23, "t": 0.25, "col": Color(0.88, 0.44, 0.07), "neck": 0.18, "up": 0.18, "head": 0.18, "leg": 0.08, "stripes": true, "tuft": true}
		_: o = {"h": 0.8, "l": 0.5, "w": 0.2, "t": 0.22, "col": Color(0.5, 0.35, 0.2), "neck": 0.2, "up": 0.3, "head": 0.12, "leg": 0.05}
	return _quad(o)

## a four-legged beast from its measures: shoulder height h, half length l, half width w, half depth t
static func _quad(o: Dictionary) -> ArrayMesh:
	var st := Figures._st()
	Beasts.quad_into(st, o)
	return st.commit()

static func _seal() -> ArrayMesh:
	var st := Figures._st()
	var col := Color(0.34, 0.33, 0.35)
	Figures.loft(st, [[Vector3(0, 0.12, 0.85), 0.05, 0.05], [Vector3(0, 0.2, 0.45), 0.2, 0.18], [Vector3(0, 0.3, -0.05), 0.31, 0.3], [Vector3(0, 0.4, -0.45), 0.2, 0.22]], 9, col)
	Figures.ellipsoid(st, Vector3(0, 0.55, -0.62), Vector3(0.16, 0.15, 0.18), col.lightened(0.08), HEAD, 8, 5)
	Figures.ellipsoid(st, Vector3(0, 0.52, -0.8), Vector3(0.08, 0.06, 0.06), Color(0.55, 0.52, 0.5), HEAD, 6, 4)
	for sx in [-1.0, 1.0]:
		Figures.ellipsoid(st, Vector3(sx * 0.1, 0.62, -0.72), Vector3.ONE * 0.027, Color(0.03, 0.03, 0.03), HEAD, 5, 3)
		Figures.ellipsoid(st, Vector3(sx * 0.32, 0.05, -0.2), Vector3(0.2, 0.04, 0.1), col.darkened(0.2), LEG, 6, 3)
		Figures.ellipsoid(st, Vector3(sx * 0.12, 0.08, 0.95), Vector3(0.09, 0.03, 0.17), col.darkened(0.2), Vector2.ZERO, 6, 3)
	return st.commit()

## a standing bird with half-open wings (vultures bald-headed, parrots bright)
static func _bird(body: Color, trim: Color, size: float, bald: float) -> ArrayMesh:
	var st := Figures._st()
	var k := size
	Figures.ellipsoid(st, Vector3(0, 0.48, 0.02) * k, Vector3(0.2, 0.24, 0.3) * k, body, Vector2.ZERO, 8, 5)
	Figures.prism(st, Vector3(0, 0.6, -0.18) * k, Vector3(0, 0.84, -0.3) * k, Vector2(0.07, 0.07) * k, Vector2(0.055, 0.055) * k, 6, body.lerp(trim, 0.7 if bald > 0.2 else 0.0), HEAD)
	Figures.ellipsoid(st, Vector3(0, 0.88, -0.32) * k, Vector3(0.09, 0.09, 0.1) * k, trim if bald > 0.2 else body, HEAD, 7, 4)
	Figures.prism(st, Vector3(0, 0.88, -0.4) * k, Vector3(0, 0.81, -0.51) * k, Vector2(0.045, 0.04) * k, Vector2(0.008, 0.008) * k, 5, Color(0.92, 0.72, 0.18), HEAD)
	for sx in [-1.0, 1.0]:
		Figures.ellipsoid(st, Vector3(sx * 0.07, 0.91, -0.37) * k, Vector3.ONE * 0.017 * k, Color(0.02, 0.02, 0.02), HEAD, 4, 3)
		Figures.ellipsoid(st, Vector3(sx * 0.32, 0.56, 0.06) * k, Vector3(0.24, 0.05, 0.19) * k, body.darkened(0.12), WING, 8, 3)
		Figures.ellipsoid(st, Vector3(sx * 0.55, 0.52, 0.14) * k, Vector3(0.17, 0.03, 0.14) * k, trim if bald <= 0.2 else body.darkened(0.35), WING, 7, 3)
		Figures.prism(st, Vector3(sx * 0.08, 0.3, 0.02) * k, Vector3(sx * 0.09, 0.0, 0.0) * k, Vector2(0.02, 0.02) * k, Vector2(0.02, 0.02) * k, 4, Color(0.6, 0.45, 0.2))
	Figures.prism(st, Vector3(0, 0.4, 0.24) * k, Vector3(0, 0.12 if bald <= 0.2 else 0.34, 0.66) * k, Vector2(0.1, 0.03) * k, Vector2(0.03, 0.012) * k, 5, trim if bald <= 0.2 else body)
	return st.commit()

static func _monkey() -> ArrayMesh:
	var st := Figures._st()
	var fur := Color(0.34, 0.22, 0.12)
	var face := Color(0.86, 0.64, 0.46)
	Figures.loft(st, [[Vector3(0, 0.18, 0.1), 0.13, 0.12], [Vector3(0, 0.38, 0.02), 0.15, 0.14], [Vector3(0, 0.58, -0.06), 0.11, 0.1]], 8, fur)
	Figures.ellipsoid(st, Vector3(0, 0.72, -0.1), Vector3(0.12, 0.12, 0.11), fur, HEAD, 8, 5)
	Figures.ellipsoid(st, Vector3(0, 0.7, -0.19), Vector3(0.08, 0.075, 0.04), face, HEAD, 7, 4)
	for sx in [-1.0, 1.0]:
		Figures.ellipsoid(st, Vector3(sx * 0.03, 0.73, -0.23), Vector3.ONE * 0.014, Color(0.03, 0.02, 0.02), HEAD, 4, 3)
		Figures.ellipsoid(st, Vector3(sx * 0.13, 0.74, -0.08), Vector3(0.035, 0.05, 0.025), face, HEAD, 6, 3)
		Figures.prism(st, Vector3(sx * 0.12, 0.52, -0.04), Vector3(sx * 0.2, 0.28, -0.14), Vector2(0.04, 0.04), Vector2(0.03, 0.03), 5, fur, LEG)
		Figures.prism(st, Vector3(sx * 0.2, 0.28, -0.14), Vector3(sx * 0.17, 0.02, -0.18), Vector2(0.03, 0.03), Vector2(0.027, 0.027), 5, fur, LEG)
		Figures.prism(st, Vector3(sx * 0.1, 0.2, 0.06), Vector3(sx * 0.2, 0.22, -0.14), Vector2(0.06, 0.06), Vector2(0.04, 0.04), 5, fur)
		Figures.prism(st, Vector3(sx * 0.2, 0.22, -0.14), Vector3(sx * 0.18, 0.02, -0.04), Vector2(0.04, 0.04), Vector2(0.025, 0.025), 5, fur, LEG)
	Figures.prism(st, Vector3(0, 0.16, 0.2), Vector3(0, 0.34, 0.52), Vector2(0.032, 0.032), Vector2(0.026, 0.026), 5, fur)
	Figures.prism(st, Vector3(0, 0.34, 0.52), Vector3(0.06, 0.66, 0.5), Vector2(0.026, 0.026), Vector2(0.02, 0.02), 5, fur)
	Figures.prism(st, Vector3(0.06, 0.66, 0.5), Vector3(0.12, 0.62, 0.34), Vector2(0.02, 0.02), Vector2(0.012, 0.012), 5, fur)
	return st.commit()

## the material that makes a herd breathe: heads bend to graze, legs shift, wings stir
static func material(ink := true, width := 0.07) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fauna.gdshader")
	if ink and Settings.outline:
		var o := ShaderMaterial.new()
		o.shader = load("res://shaders/fauna_ink.gdshader")
		o.set_shader_parameter("width", width)
		m.next_pass = o
	return m
