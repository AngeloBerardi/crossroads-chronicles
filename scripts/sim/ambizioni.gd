class_name Ambizioni
extends RefCounted
## What the captain works towards: a handful of first steps that teach the ways of the road, and
## three roads to glory (the crown, the counting house, the song). Each road can be walked to its
## end, and the world goes on afterwards.

const ORDER := ["passi", "corona", "banco", "gloria"]
const PATHS := {
	"passi": {"name": "Primi passi", "icon": "flag", "desc": "Come si campa con una compagnia di ventura."},
	"corona": {"name": "La corona", "icon": "crown", "desc": "Terre, mura, capitali: fino al trono.",
		"end": "Re di Corona", "tale": "Da capitano senza terra a sovrano: le campane delle vostre città suonano per l'incoronazione."},
	"banco": {"name": "Il banco", "icon": "coin", "desc": "Muli, botteghe, carovane: l'oro comanda più delle spade.",
		"end": "Principe mercante", "tale": "I re vi chiedono prestiti e le gilde aspettano un vostro cenno: la vostra insegna è su ogni strada."},
	"gloria": {"name": "La gloria", "icon": "star", "desc": "Vittorie, arene, signori abbattuti: che i cantastorie si ricordino di voi.",
		"end": "Capitano delle leggende", "tale": "Nelle taverne si canta il vostro nome, e chi vi vede all'orizzonte sceglie un'altra strada."},
}
const STEPS := {
	"passi": [
		{"title": "Una vera compagnia", "text": "Portate la compagnia a 30 uomini: volontari nei villaggi e dai notabili delle città.", "stat": "men", "goal": 30, "gold": 150, "renown": 2},
		{"title": "Sangue sulla strada", "text": "Battete una banda di briganti.", "stat": "bandit_wins", "goal": 1, "gold": 150, "renown": 3},
		{"title": "Il primo affare", "text": "Guadagnate 200 fiorini rivendendo merci: al mercato, scheda Compra, cercate il guadagno in verde.", "stat": "trade", "goal": 200, "gold": 100, "renown": 2},
		{"title": "La parola data", "text": "Portate a termine un incarico preso in bacheca o da un signore.", "stat": "quests", "goal": 1, "gold": 200, "renown": 5},
		{"title": "Uomini fatti", "text": "Promuovete dieci uomini: si fa dalla pagina Truppe, quando hanno esperienza.", "stat": "promoted", "goal": 10, "gold": 200, "renown": 4},
		{"title": "Soldo di condotta", "text": "Firmate una condotta con un regno: lo trovate nella rocca delle sue città.", "stat": "contracts", "goal": 1, "gold": 300, "renown": 8},
	],
	"corona": [
		{"title": "Una terra vostra", "text": "Prendete un luogo con un assedio, o fatevelo dare da un re.", "stat": "holds", "goal": 1, "gold": 500, "renown": 20},
		{"title": "La signoria", "text": "Tenete quattro luoghi.", "stat": "holds", "goal": 4, "gold": 1200, "renown": 30},
		{"title": "La capitale", "text": "Prendete la capitale di un regno.", "stat": "capitals", "goal": 1, "gold": 2000, "renown": 60},
		{"title": "Il trono", "text": "Tenete dodici luoghi, di cui due capitali.", "stat": "holds", "goal": 12, "need": {"capitals": 2}, "gold": 5000, "renown": 100},
	],
	"banco": [
		{"title": "Mulattiere", "text": "Guadagnate 3000 fiorini con le merci e le commesse.", "stat": "trade", "goal": 3000, "gold": 300, "renown": 8},
		{"title": "Padrone di bottega", "text": "Possedete due tra botteghe e luoghi di lavoro.", "stat": "works", "goal": 2, "gold": 500, "renown": 12},
		{"title": "Le vostre insegne sulle strade", "text": "Fate guadagnare 4000 fiorini alle carovane della compagnia.", "stat": "caravan_gain", "goal": 4000, "gold": 1000, "renown": 20},
		{"title": "Principe mercante", "text": "Abbiate 40000 fiorini tra cassa e banco, dopo averne guadagnati 20000 commerciando.", "stat": "wealth", "goal": 40000, "need": {"trade": 20000}, "gold": 0, "renown": 80},
	],
	"gloria": [
		{"title": "Un nome che corre", "text": "Vincete dieci battaglie.", "stat": "wins", "goal": 10, "gold": 400, "renown": 15},
		{"title": "Campione dell'arena", "text": "Vincete un torneo.", "stat": "tourneys", "goal": 1, "gold": 400, "renown": 20},
		{"title": "Cacciatore di signori", "text": "Sconfiggete cinque signori in battaglia.", "stat": "lords_beaten", "goal": 5, "gold": 1500, "renown": 40},
		{"title": "La leggenda", "text": "Raggiungete 800 di fama dopo aver sconfitto un re.", "stat": "renown", "goal": 800, "need": {"kings_beaten": 1}, "gold": 3000, "renown": 0},
	],
}

static func value(c: Campaign, stat: String) -> int:
	match stat:
		"men":
			return c.men(c.me())
		"holds":
			return c.towns.filter(func(t): return t["f"] == "player").size()
		"capitals":
			return c.towns.filter(func(t): return t["f"] == "player" and t.has("capital")).size()
		"works":
			return c.workshops.size() + c.holdings.size()
		"wealth":
			return c.gold + int(c.bank.get("dep", 0))
		"renown":
			return c.renown
		_:
			return int(c.deeds.get(stat, 0))

static func count(c: Campaign, stat: String, n := 1) -> void:
	c.deeds[stat] = int(c.deeds.get(stat, 0)) + n
	check(c)

static func step_of(c: Campaign, path: String) -> int:
	return int(c.ambitions.get(path, 0))

## the step being worked on in a path, with where you stand: {title, text, value, goal, need}
static func current(c: Campaign, path: String) -> Dictionary:
	var i := step_of(c, path)
	var steps: Array = STEPS[path]
	if i >= steps.size():
		return {}
	var s: Dictionary = (steps[i] as Dictionary).duplicate()
	s["value"] = mini(value(c, s["stat"]), int(s["goal"]))
	return s

static func done(c: Campaign, s: Dictionary) -> bool:
	if value(c, s["stat"]) < int(s["goal"]):
		return false
	for k in s.get("need", {}):
		if value(c, k) < int(s["need"][k]):
			return false
	return true

## grant what has been reached
static func check(c: Campaign) -> void:
	for path in ORDER:
		var steps: Array = STEPS[path]
		var i := step_of(c, path)
		while i < steps.size() and done(c, steps[i]):
			var s: Dictionary = steps[i]
			i += 1
			c.ambitions[path] = i
			c.gold += int(s.get("gold", 0))
			c.gain_renown(int(s.get("renown", 0)))
			c._note("Ambizione compiuta: %s. Premio: %d fiorini.", [s["title"], int(s.get("gold", 0))])
		if i >= steps.size() and path != "passi" and not c.deeds.has("end_" + path):
			c.deeds["end_" + path] = c.day()
			c.victory = path
			c._note("Siete %s!", [PATHS[path]["end"]])
		if i >= steps.size() and c.follow == path:
			c.follow = "corona" if path == "passi" else ""
