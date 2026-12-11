class_name Eroe
extends RefCounted
## The captain as a person. Everything he can do comes from the one talent tree (Capitano): the
## eighteen crafts the rules ask about (0..300) are what his past gave him, a little for every
## level and what the talents add. Deeds give experience; traits are shaped by what he does;
## companions take simple roles in the company.
## Pure and static: everything lives in Campaign.hero.

const SKILL_NAME := {
	"una_mano": "Una mano", "due_mani": "Due mani", "aste": "Armi in asta",
	"arco": "Arco", "balestra": "Balestra", "lancio": "Lancio",
	"cavalcare": "Cavalcare", "atletica": "Atletica", "forgiare": "Forgiare",
	"esplorare": "Esplorare", "tattica": "Tattica", "furfanteria": "Furfanteria",
	"fascino": "Fascino", "comando": "Comando", "commercio": "Commercio",
	"amministrare": "Amministrare", "medicina": "Medicina", "ingegneria": "Ingegneria",
}
const TRAITS := ["onore", "misericordia", "valore", "generosita", "calcolo"]
const TRAIT_NAME := {"onore": "Onore", "misericordia": "Misericordia", "valore": "Valore", "generosita": "Generosità", "calcolo": "Calcolo"}
const TRAIT_LEVELS := ["Spregevole", "Dubbio", "", "Stimato", "Esemplare"]

## companion roles in the company and what they bring
const ROLES := {
	"quartiermastro": {"name": "Quartiermastro", "desc": "Viveri il 15% in meno, paghe il 5% in meno", "fx": {"food": 0.15, "wage": 0.05}},
	"esploratore": {"name": "Esploratore", "desc": "Compagnia più svelta del 5%, viveri il 5% in meno", "fx": {"speed": 0.05, "food": 0.05}},
	"cerusico": {"name": "Cerusico", "desc": "Il 12% dei caduti si salva", "fx": {"heal": 0.12}},
	"ingegnere": {"name": "Ingegnere", "desc": "Porte e macchine: +25%", "fx": {"siege": 0.25, "engines": 0.15}},
}

## what his past taught him
const BASE := {
	"mercenario": {"una_mano": 50, "comando": 40, "tattica": 30, "cavalcare": 30},
	"esule": {"tattica": 50, "fascino": 40, "aste": 40, "cavalcare": 40},
	"mercante": {"commercio": 60, "amministrare": 30, "fascino": 30},
	"brigante": {"arco": 50, "furfanteria": 50, "esplorare": 30},
}
# the old six skills (0..6) of the older rules -> crafts
const OLD := {"comando": "comando", "tattica": "tattica", "commercio": "commercio", "carisma": "fascino", "forza": "una_mano", "cavalcare": "cavalcare"}
## the most that talents and roles together may give: no free food, no instant marches
const CAP := {"food": 0.6, "wage": 0.4, "price": 0.25, "forge": 0.5, "speed": 0.35, "peace": 0.7, "build": 0.4}

## make sure the hero dictionary has the right shape (saves with attributes and skills are
## converted once: the talents stay, the points come from the level)
static func ensure(c: Campaign) -> void:
	var h: Dictionary = c.hero
	if h.has("attr") or h.has("pts") or not h.has("sk"):
		for k in ["attr", "focus", "sx", "fp", "ap", "pts", "perks"]:
			h.erase(k)
		h["sk"] = {}    # extra mastery granted outside the tree
	if not h.has("traits"):
		h["traits"] = {}
		for t in TRAITS:
			h["traits"][t] = 0
	if not h.has("roles"):
		h["roles"] = {}

## fresh hero shaped by the origin chosen in the new campaign screen
static func create(c: Campaign, origin: String) -> void:
	c.hero["origin"] = origin
	ensure(c)

static func sk(c: Campaign, s: String) -> int:
	var base := int(BASE.get(str(c.hero.get("origin", "")), BASE["mercenario"]).get(s, 10))
	var v := base + 3 * (int(c.hero.get("lvl", 1)) - 1) + int(Capitano.fx(c, s)) + int(c.hero.get("sk", {}).get(s, 0))
	return clampi(v, 0, 300)

## a deed that teaches: n is the raw amount of practice, and it becomes experience
static func practice(c: Campaign, _s: String, n: float) -> void:
	if n <= 0.0:
		return
	var v := float(c.hero.get("px", 0.0)) + n * 0.2
	var whole := int(v)
	c.hero["px"] = v - whole
	if whole > 0:
		c.gain_xp(whole)

static func on_level(c: Campaign) -> void:
	c._note("Un punto talento da spendere.", [])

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
	return minf(v, float(CAP[key])) if CAP.has(key) else v

## the old 0..6 scale, still used by older rules
static func old_level(c: Campaign, k: String) -> int:
	match k:
		"forza":
			return clampi(maxi(maxi(sk(c, "una_mano"), sk(c, "due_mani")), sk(c, "aste")) / 40, 0, 7)
		_:
			return clampi(sk(c, OLD.get(k, k)) / 40, 0, 7)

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
	var horse: bool = str(c.gear.get("cavallo", "")) != ""
	if moved:
		practice(c, "cavalcare" if horse else "atletica", 3.0)
		practice(c, "esplorare", 2.0)
	var men := c.men(c.me())
	practice(c, "comando", men / 40.0)
	var fiefs := c.towns.filter(func(t): return t["f"] == "player").size()
	if fiefs > 0:
		practice(c, "amministrare", fiefs * 3.0)
	if not c.workshops.is_empty():
		practice(c, "commercio", c.workshops.size() * 0.6)
