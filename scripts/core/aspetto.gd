class_name Aspetto
extends RefCounted
## How the captain looks: face, hair, clothes, arms and horse, as small numbers that index the
## lists below. The same dictionary draws him everywhere (portraits, camp, battle, duel).
## Pure data: no nodes.

const SKINS := [Color(0.94, 0.78, 0.65), Color(0.87, 0.68, 0.52), Color(0.76, 0.56, 0.40), Color(0.60, 0.42, 0.29), Color(0.40, 0.27, 0.19)]
const EYES := [Color(0.12, 0.08, 0.06), Color(0.36, 0.24, 0.10), Color(0.16, 0.34, 0.62), Color(0.16, 0.42, 0.24)]
const HAIRS := ["Corti", "Rasati", "Caschetto", "Lunghi", "Coda", "Treccia", "Ricci", "Calvo"]
const TINTS := [Color(0.10, 0.08, 0.07), Color(0.27, 0.17, 0.11), Color(0.46, 0.26, 0.13), Color(0.78, 0.62, 0.33), Color(0.66, 0.26, 0.11), Color(0.55, 0.53, 0.51), Color(0.88, 0.86, 0.82)]
const BEARDS := ["Nessuna", "Baffi", "Pizzetto", "Barba corta", "Barba folta", "Barba lunga"]
const MARKS := ["Nessuno", "Cicatrice", "Benda sull'occhio", "Lentiggini"]
const HATS := ["A capo scoperto", "Cappuccio", "Berretto", "Cappello piumato", "Fazzoletto", "Cuffia di maglia", "Celata", "Barbuta", "Morione", "Armetto", "Elmo dorato"]
const ARMOURS := ["Giubba", "Cotta di maglia", "Brigantina", "Armatura a piastre"]
const COLOURS := [Color(0.16, 0.30, 0.80), Color(0.70, 0.14, 0.12), Color(0.15, 0.45, 0.22), Color(0.46, 0.17, 0.52), Color(0.86, 0.45, 0.12),
	Color(0.80, 0.62, 0.17), Color(0.15, 0.14, 0.17), Color(0.86, 0.84, 0.78), Color(0.10, 0.50, 0.56), Color(0.45, 0.08, 0.18)]
const ACCENTS := [Color(0.92, 0.86, 0.70), Color(0.90, 0.70, 0.22), Color(0.80, 0.82, 0.86), Color(0.14, 0.13, 0.15), Color(0.72, 0.16, 0.13),
	Color(0.20, 0.36, 0.78), Color(0.20, 0.50, 0.26)]
const EMBLEMS := ["Nessuno", "Palo", "Fascia", "Banda", "Croce", "Capriolo", "Inquartato", "Stella", "Luna", "Torre"]
const HORSES := ["Leardo", "Baio", "Morello", "Grigio", "Sauro", "Pezzato"]
const COATS := [Color(0.90, 0.88, 0.84), Color(0.43, 0.25, 0.14), Color(0.13, 0.11, 0.11), Color(0.50, 0.49, 0.50), Color(0.64, 0.35, 0.14), Color(0.90, 0.87, 0.80)]
const BARDS := ["Sella semplice", "Gualdrappa", "Bardatura di ferro"]

const NAMES_M := ["Alberico", "Braccio", "Castruccio", "Facino", "Guidobaldo", "Niccolò", "Ranuccio", "Sigismondo", "Taddeo", "Ugolino", "Bartolomeo", "Muzio"]
const NAMES_F := ["Bianca", "Caterina", "Fiammetta", "Ginevra", "Isotta", "Matilde", "Orsina", "Violante", "Tessa", "Ippolita", "Brigida", "Marzia"]
const BYNAMES := ["da Montefalco", "dal Verme", "di Rocca Alta", "delle Querce", "da Pietrasanta", "del Ponte", "da Collebruno", "di Valdombra"]

static func name_for(female: bool, seed: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var firsts: Array = NAMES_F if female else NAMES_M
	return "%s %s" % [firsts[rng.randi_range(0, firsts.size() - 1)], BYNAMES[rng.randi_range(0, BYNAMES.size() - 1)]]

## how many choices each part has; "cloak" is 0 for none, then a colour
static func count(key: String) -> int:
	match key:
		"f": return 2
		"skin": return SKINS.size()
		"eyes": return EYES.size()
		"hair": return HAIRS.size()
		"tint": return TINTS.size()
		"beard": return BEARDS.size()
		"mark": return MARKS.size()
		"hat": return HATS.size()
		"armour": return ARMOURS.size()
		"color": return COLOURS.size()
		"accent": return ACCENTS.size()
		"cloak": return COLOURS.size() + 1
		"emblem": return EMBLEMS.size()
		"horse": return HORSES.size()
		"bard": return BARDS.size()
	return 1

static func standard() -> Dictionary:
	return {"f": 0, "skin": 1, "eyes": 0, "hair": 0, "tint": 1, "beard": 3, "mark": 0, "hat": 0, "armour": 3,
		"color": 0, "accent": 0, "cloak": 2, "emblem": 4, "horse": 0, "bard": 1}

## a whole new face; the same seed gives the same one
static func random(seed: int, female := -1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out := {}
	for k in standard():
		out[k] = rng.randi_range(0, count(k) - 1)
	if female >= 0:
		out["f"] = female
	# keep it likely: few marks, some bare heads, and hair on most
	out["mark"] = out["mark"] if rng.randf() < 0.25 else 0
	out["hat"] = out["hat"] if rng.randf() < 0.6 else 0
	if int(out["hair"]) == 7 and rng.randf() < 0.7:
		out["hair"] = 0
	if int(out["accent"]) == 3 and int(out["color"]) == 6:
		out["accent"] = 1
	return fix(out)

## whole numbers inside their lists (a save read back gives floats)
static func fix(look: Dictionary) -> Dictionary:
	var out := standard()
	for k in out:
		if look.has(k):
			out[k] = clampi(int(look[k]), 0, count(k) - 1)
	if int(out["f"]) == 1:
		out["beard"] = 0
	return out

static func colour(look: Dictionary) -> Color:
	return COLOURS[int(look.get("color", 0))]

static func accent(look: Dictionary) -> Color:
	return ACCENTS[int(look.get("accent", 0))]

static func key(look: Dictionary) -> String:
	var s := ""
	for k in standard():
		s += "%d." % int(look.get(k, 0))
	return s

## the charge of the coat of arms as flat shapes inside a square from -0.5 to 0.5 (y up)
static func emblem_shapes(kind: int) -> Array:
	var r := func(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
		return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])
	match kind:
		1:
			return [r.call(-0.15, -0.5, 0.15, 0.5)]
		2:
			return [r.call(-0.5, -0.15, 0.5, 0.15)]
		3:
			return [PackedVector2Array([Vector2(-0.5, 0.5), Vector2(-0.2, 0.5), Vector2(0.5, -0.2), Vector2(0.5, -0.5), Vector2(0.2, -0.5), Vector2(-0.5, 0.2)])]
		4:
			return [r.call(-0.12, -0.5, 0.12, 0.5), r.call(-0.45, -0.1, -0.12, 0.14), r.call(0.12, -0.1, 0.45, 0.14)]
		5:
			return [PackedVector2Array([Vector2(-0.5, -0.28), Vector2(0.0, 0.2), Vector2(0.5, -0.28), Vector2(0.5, 0.02), Vector2(0.0, 0.5), Vector2(-0.5, 0.02)])]
		6:
			return [r.call(-0.5, 0.0, 0.0, 0.5), r.call(0.0, -0.5, 0.5, 0.0)]
		7:
			var star := PackedVector2Array()
			for k in 10:
				var a := PI * 0.5 + TAU * k / 10.0
				star.append(Vector2(cos(a), sin(a)) * (0.46 if k % 2 == 0 else 0.19))
			return [star]
		8:
			var moon := PackedVector2Array()
			for k in 13:
				var a := deg_to_rad(40.0 + 280.0 * k / 12.0)
				moon.append(Vector2(cos(a), sin(a)) * 0.42)
			for k in range(11, 0, -1):
				var a := deg_to_rad(68.0 + 224.0 * k / 12.0)
				moon.append(Vector2(cos(a) * 0.30 + 0.12, sin(a) * 0.33))
			return [moon]
		9:
			return [r.call(-0.26, -0.45, 0.26, 0.18), r.call(-0.36, 0.18, 0.36, 0.30), r.call(-0.36, 0.30, -0.2, 0.46), r.call(-0.08, 0.30, 0.08, 0.46), r.call(0.2, 0.30, 0.36, 0.46)]
	return []
