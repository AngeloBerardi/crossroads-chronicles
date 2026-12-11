class_name Eroe
extends RefCounted
## The captain as a person: five traits shaped by deeds, the roles companions take in the company,
## and what he learns by doing (experience). Everything that makes him better is a talent bought
## with the points of his levels (see Capitano); `fx` is the one place where engines read the
## effects.
## Pure and static: everything lives in Campaign.hero.

const TRAITS := ["onore", "misericordia", "valore", "generosita", "calcolo"]
const TRAIT_NAME := {"onore": "Onore", "misericordia": "Misericordia", "valore": "Valore", "generosita": "Generosità", "calcolo": "Calcolo"}
const TRAIT_LEVELS := ["Spregevole", "Dubbio", "", "Stimato", "Esemplare"]

## companion roles in the company and what they bring
const ROLES := {
	"quartiermastro": {"name": "Quartiermastro", "desc": "Viveri il 15% in meno, paghe il 5% in meno", "fx": {"food": 0.15, "wage": 0.05}},
	"esploratore": {"name": "Esploratore", "desc": "Compagnia più svelta del 5%, vedi più lontano", "fx": {"speed": 0.05, "sight": 0.25}},
	"cerusico": {"name": "Cerusico", "desc": "Il 12% dei caduti si salva", "fx": {"heal": 0.12}},
	"ingegnere": {"name": "Ingegnere", "desc": "Porte e macchine: +25%", "fx": {"siege": 0.25, "engines": 0.15}},
}

## the talents a past life brings along, free
const STARTS := {
	"mercenario": ["polso", "compagnia"],
	"veterano": ["terreno", "scudi"],
	"mercante": ["affari", "muli_buoni"],
	"nobile": ["parola", "corte"],
}

## experience earned for each unit of practice (travelling, trading, fighting, ruling...)
const XP_PER_PRACTICE := 0.25

## make sure the hero dictionary has its parts
static func ensure(c: Campaign) -> void:
	var h: Dictionary = c.hero
	if not h.has("tal"):
		h["tal"] = {}
	if not h.has("traits"):
		h["traits"] = {}
	for t in TRAITS:
		if not h["traits"].has(t):
			h["traits"][t] = 0
	if not h.has("roles"):
		h["roles"] = {}
	if not h.has("free"):
		h["free"] = 0
	if not h.has("practice"):
		h["practice"] = 0.0

## fresh hero shaped by the origin chosen in the new campaign screen
static func create(c: Campaign, origin: String) -> void:
	ensure(c)
	var h: Dictionary = c.hero
	h["tal"] = {}
	var given: Array = STARTS.get(origin, STARTS["mercenario"])
	for id in given:
		h["tal"][id] = 1
	h["free"] = given.size()

## a deed that teaches: n is the raw amount of practice, turned into experience little by little
static func learn(c: Campaign, n: float) -> void:
	if n <= 0.0:
		return
	var h: Dictionary = c.hero
	h["practice"] = float(h.get("practice", 0.0)) + n * XP_PER_PRACTICE
	var whole := int(h["practice"])
	if whole > 0:
		h["practice"] = float(h["practice"]) - whole
		c.gain_xp(whole)

## a new level: a talent point, one more every fifth
static func on_level(c: Campaign) -> void:
	if int(c.hero["lvl"]) % 5 == 0:
		c._note("Due punti talento da spendere nell'albero del capitano.", [])
	else:
		c._note("Un punto talento da spendere nell'albero del capitano.", [])

## points waiting to be spent (talents), for the badges
static func open_perks(c: Campaign) -> int:
	return Capitano.points(c)

## sum of an effect across the captain's talents and the companions' roles
static func fx(c: Campaign, key: String) -> float:
	var v := Capitano.fx(c, key)
	var roles: Dictionary = c.hero.get("roles", {})
	for r in roles:
		if str(roles[r]) != "" and c.companions.has(roles[r]) and ROLES.has(r):
			v += float(ROLES[r]["fx"].get(key, 0.0))
	return v

static func trait_val(c: Campaign, t: String) -> int:
	return int(c.hero.get("traits", {}).get(t, 0))

## deeds move traits slowly: three nudges make one step (-2..2)
static func deed(c: Campaign, t: String, d: int) -> void:
	var h: Dictionary = c.hero
	if not h.has("traits"):
		return
	var key := "_" + t
	h[key] = int(h.get(key, 0)) + d
	if absi(int(h[key])) >= 3:
		var step := signi(int(h[key]))
		h[key] = 0
		var old := trait_val(c, t)
		h["traits"][t] = clampi(old + step, -2, 2)
		if int(h["traits"][t]) != old:
			c._note("Si parla del capitano: %s %s.", [TRAIT_NAME[t], "cresce" if step > 0 else "cala"])

static func trait_label(c: Campaign, t: String) -> String:
	var v := trait_val(c, t)
	var lv: String = TRAIT_LEVELS[v + 2]
	return TRAIT_NAME[t] + (": " + lv if lv != "" else ": nella media")

## lords like captains whose traits match theirs
static func lord_liking(c: Campaign, lord_trait: String) -> int:
	match lord_trait:
		"onorevole": return trait_val(c, "onore") * 2
		"crudele": return -trait_val(c, "misericordia")
		"generoso": return trait_val(c, "generosita") * 2
		"prudente": return trait_val(c, "calcolo")
		"ambizioso": return trait_val(c, "valore")
	return 0

## what a day on the road teaches
static func daily(c: Campaign, moved: bool) -> void:
	var n := 5.0 if moved else 0.0
	n += c.men(c.me()) / 40.0
	n += c.towns.filter(func(t): return t["f"] == "player").size() * 3.0
	n += c.workshops.size() * 0.6
	learn(c, n)
