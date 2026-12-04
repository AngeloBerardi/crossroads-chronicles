class_name Eroe
extends RefCounted
## The captain as a person: six attributes, eighteen skills that grow by doing (0..300),
## focus points that speed up learning,
## five traits shaped by deeds, and the roles companions take in the company. What a level buys
## is a talent (see Capitano).
## Pure and static: everything lives in Campaign.hero.

const ATTR := {
	"vigore": ["una_mano", "due_mani", "aste"],
	"controllo": ["arco", "balestra", "lancio"],
	"resistenza": ["cavalcare", "atletica", "forgiare"],
	"astuzia": ["esplorare", "tattica", "furfanteria"],
	"socialita": ["fascino", "comando", "commercio"],
	"intelletto": ["amministrare", "medicina", "ingegneria"],
}
const ATTR_NAME := {"vigore": "Vigore", "controllo": "Controllo", "resistenza": "Resistenza", "astuzia": "Astuzia", "socialita": "Socialità", "intelletto": "Intelletto"}
const SKILL_NAME := {
	"una_mano": "Una mano", "due_mani": "Due mani", "aste": "Armi in asta",
	"arco": "Arco", "balestra": "Balestra", "lancio": "Lancio",
	"cavalcare": "Cavalcare", "atletica": "Atletica", "forgiare": "Forgiare",
	"esplorare": "Esplorare", "tattica": "Tattica", "furfanteria": "Furfanteria",
	"fascino": "Fascino", "comando": "Comando", "commercio": "Commercio",
	"amministrare": "Amministrare", "medicina": "Medicina", "ingegneria": "Ingegneria",
}
const SKILL_DESC := {
	"una_mano": "Spade, asce e mazze con lo scudo. Cresce colpendo in mischia.",
	"due_mani": "Spadoni e asce a due mani. Cresce colpendo in mischia.",
	"aste": "Lance, picche e alabarde. Cresce colpendo e caricando.",
	"arco": "Tiro con l'arco del capitano. Cresce colpendo da lontano.",
	"balestra": "Tiro con la balestra. Cresce colpendo da lontano.",
	"lancio": "Giavellotti e asce da lancio.",
	"cavalcare": "Il capitano in sella e la marcia della compagnia. Cresce viaggiando a cavallo.",
	"atletica": "Fiato e gambe. Cresce marciando e combattendo a piedi.",
	"forgiare": "La fucina: forgiare e fondere armi. Cresce lavorando il ferro.",
	"esplorare": "Vedere prima e più lontano, trovare la strada. Cresce viaggiando.",
	"tattica": "Lo schieramento e i colpi dei reparti. Cresce vincendo battaglie, anche contro forze maggiori.",
	"furfanteria": "Bottino, prigionieri, briganti. Cresce razziando e vendendo prigionieri.",
	"fascino": "Rapporti con signori e popolani. Cresce parlando e convincendo.",
	"comando": "Quanti uomini ti seguono e quanto tengono. Cresce guidando la compagnia.",
	"commercio": "Prezzi migliori e botteghe che rendono. Cresce comprando e vendendo.",
	"amministrare": "Feudi, tasse e viveri. Cresce governando città e castelli.",
	"medicina": "Feriti che tornano nei ranghi. Cresce curando dopo le battaglie.",
	"ingegneria": "Assedi, macchine e mura. Cresce assediando e costruendo.",
}
# The perks that used to hang off each skill are gone: a level now buys a talent (Capitano).
# Skills still grow by doing and still count (prices, persuasion, sieges, healing...).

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

# old six skills (0..6) -> new skills (0..300)
const OLD := {"comando": "comando", "tattica": "tattica", "commercio": "commercio", "carisma": "fascino", "forza": "una_mano", "cavalcare": "cavalcare"}

static func skills() -> Array:
	var a: Array = []
	for at in ATTR:
		a.append_array(ATTR[at])
	return a

static func attr_of(sk: String) -> String:
	for at in ATTR:
		if sk in ATTR[at]:
			return at
	return "vigore"

## make sure the hero dictionary has the new shape (old saves are converted once)
static func ensure(c: Campaign) -> void:
	var h: Dictionary = c.hero
	if h.has("attr"):
		return
	var old: Dictionary = h.get("sk", {})
	h["attr"] = {}
	for at in ATTR:
		h["attr"][at] = 2
	h["focus"] = {}
	h["sk"] = {}
	h["sx"] = {}
	for sk in skills():
		h["focus"][sk] = 0
		h["sk"][sk] = 10
		h["sx"][sk] = 0.0
	for k in old:
		if OLD.has(k):
			h["sk"][OLD[k]] = maxi(10, int(old[k]) * 40)
	h["fp"] = int(h.get("pts", 0)) + 2
	h["ap"] = 0
	h["perks"] = {}
	h["traits"] = {}
	for t in TRAITS:
		h["traits"][t] = 0
	h["roles"] = {}
	h["pts"] = 0

## fresh hero shaped by the origin chosen in the new campaign screen
static func create(c: Campaign, origin: String) -> void:
	c.hero["attr"] = null
	c.hero.erase("attr")
	c.hero["sk"] = {}
	ensure(c)
	var h: Dictionary = c.hero
	var boost := {
		"mercenario": [["vigore", "socialita"], ["una_mano", "comando", "tattica"], {"una_mano": 50, "comando": 40, "tattica": 30, "cavalcare": 30}],
		"esule": [["astuzia", "socialita"], ["tattica", "fascino", "aste"], {"tattica": 50, "fascino": 40, "aste": 40, "cavalcare": 40}],
		"mercante": [["socialita", "intelletto"], ["commercio", "amministrare", "fascino"], {"commercio": 60, "amministrare": 30, "fascino": 30}],
		"brigante": [["controllo", "astuzia"], ["arco", "furfanteria", "esplorare"], {"arco": 50, "furfanteria": 50, "esplorare": 30}],
	}
	var b: Array = boost.get(origin, boost["mercenario"])
	for at in b[0]:
		h["attr"][at] = 3
	for sk in b[1]:
		h["focus"][sk] = 1
	for sk in b[2]:
		h["sk"][sk] = int(b[2][sk])

static func sk(c: Campaign, s: String) -> int:
	return int(c.hero["sk"].get(s, 0))

static func attr(c: Campaign, a: String) -> int:
	return int(c.hero["attr"].get(a, 2))

static func focus(c: Campaign, s: String) -> int:
	return int(c.hero["focus"].get(s, 0))

## learning limit: past it a skill barely grows
static func limit(c: Campaign, s: String) -> int:
	return 25 + attr(c, attr_of(s)) * 14 + focus(c, s) * 32

static func rate(c: Campaign, s: String) -> float:
	var r := 0.5 + 0.22 * attr(c, attr_of(s)) + 0.55 * focus(c, s)
	var over := sk(c, s) - limit(c, s)
	if over > 0:
		r *= maxf(0.0, 1.0 - over / 30.0)
	return r

static func need(c: Campaign, s: String) -> float:
	return 8.0 + sk(c, s) * 0.45

## a deed that teaches: n is the raw amount of practice
static func practice(c: Campaign, s: String, n: float) -> void:
	if not c.hero["sk"].has(s) or n <= 0.0:
		return
	var h: Dictionary = c.hero
	h["sx"][s] = float(h["sx"].get(s, 0.0)) + n * rate(c, s)
	var gained := 0
	while float(h["sx"][s]) >= need(c, s) and sk(c, s) < 300:
		h["sx"][s] = float(h["sx"][s]) - need(c, s)
		h["sk"][s] = sk(c, s) + 1
		gained += 1
	if gained > 0:
		c.gain_xp(gained * 5)

## a level brings a focus point, every third one an attribute point
static func on_level(c: Campaign) -> void:
	var h: Dictionary = c.hero
	c._note("Un punto talento da spendere: Condotta, Addestramento, Tattica o Ventura.", [])
	h["fp"] = int(h.get("fp", 0)) + 1
	if int(h["lvl"]) % 3 == 0:
		h["ap"] = int(h.get("ap", 0)) + 1

static func add_focus(c: Campaign, s: String) -> bool:
	var h: Dictionary = c.hero
	if int(h.get("fp", 0)) <= 0 or focus(c, s) >= 5:
		return false
	if focus(c, s) >= attr(c, attr_of(s)) + 1:
		return false
	h["fp"] = int(h["fp"]) - 1
	h["focus"][s] = focus(c, s) + 1
	return true

static func add_attr(c: Campaign, a: String) -> bool:
	var h: Dictionary = c.hero
	if int(h.get("ap", 0)) <= 0 or attr(c, a) >= 10:
		return false
	h["ap"] = int(h["ap"]) - 1
	h["attr"][a] = attr(c, a) + 1
	return true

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
