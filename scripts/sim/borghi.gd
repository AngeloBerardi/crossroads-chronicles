class_name Borghi
extends RefCounted
## Settlements as living things: prosperity, loyalty, security, food stocks, militia, buildings raised
## project by project (or a daily default when the queue is empty), villages that produce raw goods for
## their town, a market where stock sets the price, workshops that turn raw goods into wares, and the
## notables: the people who matter in each town and village, who give you recruits as they come to
## trust you and ask favours of you. Pure and static, state on c.towns, c.sites, c.notables.

# ---------------------------------------------------------------- goods
const GOODS := {
	"grano": {"base": 10, "food": true}, "pesce": {"base": 14, "food": true}, "uva": {"base": 12, "food": true}, "olive": {"base": 13, "food": true},
	"lana": {"base": 18}, "pelli": {"base": 16}, "ferro": {"base": 26, "w": 2}, "legno": {"base": 12, "w": 2}, "argilla": {"base": 8, "w": 2}, "sale": {"base": 24, "food": true},
	"spezie": {"base": 60, "food": true},
	"vino": {"base": 28, "food": true}, "olio": {"base": 30, "food": true}, "birra": {"base": 20, "food": true}, "panno": {"base": 46},
	"cuoio": {"base": 38}, "attrezzi": {"base": 52}, "vasellame": {"base": 26, "w": 2}, "arredi": {"base": 40, "w": 2},
	"formaggio": {"base": 22, "food": true}, "miele": {"base": 26, "food": true}, "marmo": {"base": 34, "w": 3}, "argento": {"base": 110},
	"seta": {"base": 95}, "vetro": {"base": 48}, "carta": {"base": 44}, "tinture": {"base": 40},
}
const GOOD_NAME := {"grano": "Grano", "pesce": "Pesce", "uva": "Uva", "olive": "Olive", "lana": "Lana", "pelli": "Pelli", "ferro": "Ferro", "legno": "Legname",
	"argilla": "Argilla", "sale": "Sale", "spezie": "Spezie", "vino": "Vino", "olio": "Olio", "birra": "Birra", "panno": "Panno", "cuoio": "Cuoio",
	"attrezzi": "Attrezzi", "vasellame": "Vasellame", "arredi": "Arredi", "formaggio": "Formaggio", "miele": "Miele", "marmo": "Marmo",
	"argento": "Argento", "seta": "Seta", "vetro": "Vetro", "carta": "Carta", "tinture": "Tinture"}
## workshops: [input, output]
const WORKSHOPS := {"cantina": ["uva", "vino"], "frantoio": ["olive", "olio"], "birrificio": ["grano", "birra"], "lanificio": ["lana", "panno"],
	"conceria": ["pelli", "cuoio"], "fucina": ["ferro", "attrezzi"], "vasaio": ["argilla", "vasellame"], "falegnameria": ["legno", "arredi"]}
const WORKSHOP_NAME := {"cantina": "Cantina", "frantoio": "Frantoio", "birrificio": "Birrificio", "lanificio": "Lanificio", "conceria": "Conceria",
	"fucina": "Fucina", "vasaio": "Bottega del vasaio", "falegnameria": "Falegnameria"}
## what villages make, by culture
const VILLAGE_GOODS := {"north": ["grano", "lana", "pelli", "ferro", "legno", "formaggio"], "south": ["grano", "uva", "olive", "pelli", "argilla", "miele"],
	"coast": ["pesce", "sale", "uva", "olive", "lana", "miele"], "boreali": ["pelli", "legno", "pesce", "miele", "ferro", "grano"],
	"steppa": ["lana", "pelli", "formaggio", "grano", "miele", "argilla"], "monti": ["ferro", "lana", "legno", "formaggio", "pelli", "argilla"],
	"deserto": ["sale", "argilla", "lana", "grano", "olive", "miele"], "savana": ["grano", "pelli", "argilla", "miele", "legno", "lana"],
	"foresta": ["legno", "pesce", "miele", "argilla", "pelli", "grano"], "isole": ["pesce", "sale", "legno", "uva", "miele", "olive"]}

# ---------------------------------------------------------------- buildings
const BUILD_TOWN := ["mura", "caserma", "campi", "granaio", "fornaci", "mercato", "acquedotto", "foro", "officine"]
const BUILD_CASTLE := ["mura", "caserma", "campi", "granaio", "giardini", "prigione", "fornaci"]
const BUILDINGS := {
	"mura": {"name": "Fortificazioni", "desc": "Mura e torri: guarnigione più grande, la porta regge di più.", "cost": 900},
	"caserma": {"name": "Caserma", "desc": "Più uomini di guarnigione mantenuti.", "cost": 700},
	"campi": {"name": "Campi d'addestramento", "desc": "Guarnigione e milizia più esperte; sicurezza in più.", "cost": 650},
	"granaio": {"name": "Granaio", "desc": "Scorte di cibo più grandi: si resiste di più agli assedi.", "cost": 500},
	"fornaci": {"name": "Fornaci da calce", "desc": "I cantieri vanno più svelti.", "cost": 450},
	"mercato": {"name": "Mercato", "desc": "Tasse più alte del 12% per livello.", "cost": 800},
	"acquedotto": {"name": "Acquedotto", "desc": "La prosperità cresce più svelta; lealtà in più.", "cost": 900},
	"foro": {"name": "Palazzo del popolo", "desc": "Influenza ogni giorno al signore.", "cost": 850},
	"officine": {"name": "Officine", "desc": "Le botteghe producono di più; prosperità in più.", "cost": 750},
	"giardini": {"name": "Orti del castello", "desc": "Cibo prodotto ogni giorno.", "cost": 400},
	"prigione": {"name": "Prigione", "desc": "Sicurezza e lealtà in più nelle terre intorno.", "cost": 450},
}
const DEFAULTS := {"milizia": "Addestrare la milizia", "feste": "Feste e giochi", "irrigazione": "Lavori nei campi"}

# ---------------------------------------------------------------- notables
const NOTABLE_KINDS := {"mercante": "Mercante", "artigiano": "Artigiano", "capobanda": "Capobanda", "proprietario": "Possidente", "capovillaggio": "Capo del villaggio"}
const FAVOURED := {"mercante": ["archer", "foot"], "artigiano": ["foot"], "capobanda": ["foot", "archer"], "proprietario": ["cav", "foot"], "capovillaggio": ["foot", "archer"]}
const EPITHETS := ["il Guercio", "lo Sfregiato", "Mano Lesta", "il Rosso", "Mezzolitro", "il Muto", "Coltello", "il Bello"]
const SLOT_REL := [-10, 0, 6, 15, 28, 45]

# ================================================================= setup
static func init(c: Campaign) -> void:
	c.notables = []
	for t in c.towns:
		ensure_town(c, t)
		if t["kind"] == "town":
			for k in ["mercante", "artigiano", "capobanda", "proprietario"]:
				_new_notable(c, k, "t%d" % int(t["id"]), t["f"])
	for s in c.sites:
		if s["kind"] != "villaggio":
			continue
		ensure_village(c, s)
		_new_notable(c, "capovillaggio", "v%d" % int(s["id"]), "")
		if c.rng.randf() < 0.6:
			_new_notable(c, "proprietario", "v%d" % int(s["id"]), "")
	# a few workshops already run in every town
	for t in c.towns:
		if t["kind"] != "town":
			continue
		var cul := _culture(t)
		var opts := WORKSHOPS.keys().filter(func(w): return WORKSHOPS[w][0] in VILLAGE_GOODS[cul] or c.rng.randf() < 0.25)
		t["ws"] = []
		for k in 3:
			if not opts.is_empty():
				t["ws"].append(opts[c.rng.randi_range(0, opts.size() - 1)])

static func _culture(t: Dictionary) -> String:
	return str(DB.FACTIONS.get(t.get("orig", t["f"]), DB.FACTIONS["valdor"])["culture"])

static func ensure_town(c: Campaign, t: Dictionary) -> void:
	if t.has("pro"):
		return
	var town: bool = t["kind"] == "town"
	t["orig"] = t["f"] if t["f"] != "player" else "valdor"
	t["pro"] = float(c.rng.randi_range(2500, 6000) if town else c.rng.randi_range(700, 1500))
	t["sec"] = 55.0
	t["foodst"] = 60.0 if town else 40.0
	t["mil"] = float(c.rng.randi_range(25, 55) if town else c.rng.randi_range(10, 25))
	if not t.has("loyal"):
		t["loyal"] = 60.0
	var old: Dictionary = t.get("build", {})
	var b := {}
	for k in (BUILD_TOWN if town else BUILD_CASTLE):
		b[k] = clampi(int(old.get(k, 0)), 0, 3)
	b["mura"] = maxi(1, int(b["mura"]))
	t["build"] = b
	t["queue"] = []
	t["prog"] = 0.0
	t["def"] = "milizia"
	if not t.has("tax"):
		t["tax"] = 1
	if not t.has("gov"):
		t["gov"] = ""
	t["low"] = 0
	restock(c, t)

static func ensure_village(c: Campaign, s: Dictionary) -> void:
	if s.has("prod"):
		return
	var tid := int(s.get("town", -1))
	var cul := "south"
	if tid >= 0:
		cul = _culture(c.towns[tid])
	var opts: Array = VILLAGE_GOODS[cul]
	s["prod"] = opts[(int(s["id"]) * 7 + c.seed) % opts.size()]
	s["hearth"] = float(c.rng.randi_range(250, 700))
	s["looted"] = -99

static func _new_notable(c: Campaign, kind: String, home: String, _f: String) -> Dictionary:
	var first: String = Nobili.M_NAMES[c.rng.randi_range(0, Nobili.M_NAMES.size() - 1)]
	var name := ""
	match kind:
		"mercante": name = "Messer %s il mercante" % first
		"artigiano": name = "Mastro %s" % first
		"capobanda": name = "%s %s" % [first, EPITHETS[c.rng.randi_range(0, EPITHETS.size() - 1)]]
		"proprietario": name = "Ser %s, possidente" % first
		_: name = "Vecchio %s" % first
	var n := {"id": c.notables.size(), "name": name, "kind": kind, "home": home, "power": c.rng.randi_range(20, 160), "rel": c.rng.randi_range(-3, 6),
		"slots": [{}, {}, {}, {}, {}, {}], "issue": {}}
	for k in 3:
		n["slots"][k] = _troop(c, n)
	c.notables.append(n)
	return n

static func notables_at(c: Campaign, home: String) -> Array:
	return c.notables.filter(func(n): return n["home"] == home)

static func home_name(c: Campaign, home: String) -> String:
	var i := int(home.substr(1))
	return str(c.towns[i]["name"]) if home.begins_with("t") else str(c.sites[i]["name"])

static func home_realm(c: Campaign, home: String) -> String:
	var i := int(home.substr(1))
	if home.begins_with("t"):
		return str(c.towns[i]["f"])
	var tid := int(c.sites[i].get("town", -1))
	return str(c.towns[tid]["f"]) if tid >= 0 else ""

## a squad the notable can send you: kind, culture and power decide type and quality
static func _troop(c: Campaign, n: Dictionary) -> Dictionary:
	var f := home_realm(c, n["home"])
	var cul: String = str(DB.FACTIONS.get(f, DB.FACTIONS["valdor"])["culture"])
	var pool: Array = DB.CULTURES[cul]
	var max_tier := 1 + int(n["power"]) / 70
	if c.rng.randf() < 0.15:
		max_tier += 1
	var fav: Array = FAVOURED.get(n["kind"], ["foot"])
	var cands: Array = []
	for u in pool:
		var ud: Dictionary = DB.UNITS[u]
		if int(ud["tier"]) <= max_tier and (str(ud["kind"]) in fav or u == "militia"):
			cands.append(u)
	if cands.is_empty():
		cands = ["militia"]
	# weight toward the best allowed
	cands.sort_custom(func(a, b): return int(DB.UNITS[a]["tier"]) > int(DB.UNITS[b]["tier"]))
	var pick: String = cands[mini(cands.size() - 1, int(c.rng.randf() * c.rng.randf() * cands.size()))]
	return {"type": pick, "men": 2 + int(n["power"]) / 40}

## how many of the six slots a notable opens to you
static func open_slots(c: Campaign, n: Dictionary) -> int:
	var rel := int(n["rel"])
	var k := 0
	for th in SLOT_REL:
		if rel >= th:
			k += 1
	var f := home_realm(c, n["home"])
	if f == "player":
		k += 2
	elif f != "" and (f == c.vassal_of or c.contract.get("f", "") == f):
		k += 1
	if c.hostile_to_player(f):
		k -= 2
	return clampi(k + int(Eroe.fx(c, "slots")), 0, 6)

static func slot_cost(c: Campaign, s: Dictionary) -> int:
	return int(DB.unit(s["type"])["cost"] * int(s["men"]) / 10.0 * (1.0 - Eroe.fx(c, "recruit") - 0.03 * Eroe.old_level(c, "carisma")))

static func recruit(c: Campaign, nid: int, slot: int) -> String:
	var n: Dictionary = c.notables[nid]
	if slot >= open_slots(c, n):
		return "Non vi conosce abbastanza."
	var s: Dictionary = n["slots"][slot]
	if s.is_empty():
		return "Nessuno da arruolare."
	var cost := slot_cost(c, s)
	if c.gold < cost:
		return "Oro insufficiente."
	var m := c.me()
	var u := DB.unit(s["type"])
	if Truppe.room(c) < int(s["men"]):
		return "La compagnia è al completo: servono livelli e talenti di Condotta."
	Truppe.add(c, str(s["type"]), int(s["men"]), 0, int(Eroe.fx(c, "recruit_px")))
	Truppe.normalize(c)
	c.gold -= cost
	n["slots"][slot] = {}
	Eroe.practice(c, "comando", 2.0)
	Eroe.practice(c, "fascino", 1.0)
	return ""

# ================================================================= daily life
static func new_day(c: Campaign) -> void:
	var day := c.day()
	var besieged := {}
	for p in c.parties:
		if p["goal"] == "siege" and not p.get("gone", false):
			var tt: Dictionary = c.towns[int(p["goal_id"])]
			if Vector2(p["x"], p["y"]).distance_to(Vector2(tt["x"], tt["y"])) < 9.0:
				besieged[int(tt["id"])] = true
	if not c.siege_camp.is_empty():
		besieged[int(c.siege_camp["town"])] = true
	var near_bandits := {}
	for p in c.parties:
		if p["kind"] == "bandit" and not p.get("gone", false):
			for t in c.towns:
				if Vector2(p["x"], p["y"]).distance_to(Vector2(t["x"], t["y"])) < 40.0:
					near_bandits[int(t["id"])] = int(near_bandits.get(int(t["id"]), 0)) + 1
	# villages: production goes to their town, raided ones recover
	var food_in := {}
	for s in c.sites:
		if s["kind"] != "villaggio":
			continue
		ensure_village(c, s)
		var tid := int(s.get("town", -1))
		if tid < 0:
			continue
		if day < int(s["looted"]):
			continue
		s["hearth"] = minf(1000.0, float(s["hearth"]) + 0.6)
		if besieged.has(tid):
			continue
		var t: Dictionary = c.towns[tid]
		var amount := float(s["hearth"]) / 160.0
		t["stock"][s["prod"]] = float(t["stock"].get(s["prod"], 0.0)) + amount
		if GOODS[s["prod"]].get("food", false):
			food_in[tid] = float(food_in.get(tid, 0.0)) + amount * 1.3
	for t in c.towns:
		ensure_town(c, t)
		_town_day(c, t, besieged.has(int(t["id"])), float(food_in.get(int(t["id"]), 0.0)), int(near_bandits.get(int(t["id"]), 0)))
	# notables: recruits come forward, favours are asked, power shifts
	for n in c.notables:
		for k in 6:
			if (n["slots"][k] as Dictionary).is_empty() and c.rng.randf() < 0.12:
				n["slots"][k] = _troop(c, n)
		if (n["issue"] as Dictionary).is_empty() and c.rng.randf() < 0.03:
			n["issue"] = _new_issue(c, n)
		elif not (n["issue"] as Dictionary).is_empty() and not n["issue"].get("taken", false) and day > int(n["issue"]["expires"]):
			n["issue"] = {}
	_issues_day(c)

static func _town_day(c: Campaign, t: Dictionary, sieged: bool, food_in: float, bandits: int) -> void:
	var b: Dictionary = t["build"]
	var town: bool = t["kind"] == "town"
	var f: String = t["f"]
	# food
	var eat := float(t["pro"]) / 3000.0 + float(t["garrison"]) / 150.0 + float(t["mil"]) / 150.0
	var make := food_in + 2.2 + _lv(b, "giardini") * 3.0 + (1.0 if not town else 0.0) + (1.5 if t["def"] == "irrigazione" else 0.0)
	if sieged:
		make = 0.0
	if Politica.has(c, f, "caccia"):
		make += 2.0
	var cap := (120.0 if town else 70.0) + _lv(b, "granaio") * 100.0
	t["foodst"] = clampf(float(t["foodst"]) + make - eat, 0.0, cap)
	var starving := float(t["foodst"]) <= 0.0
	# prosperity
	var dp := 0.0
	if starving:
		dp -= 12.0
	elif not sieged:
		dp += 2.0 + _lv(b, "acquedotto") * 1.0 + _lv(b, "officine") * 0.6 + (1.0 if t["def"] == "irrigazione" else 0.0)
	if sieged:
		dp -= 3.0
	if float(t["sec"]) < 30.0:
		dp -= 1.5
	if Politica.has(c, f, "pedaggi"):
		dp -= 0.2
	if Politica.has(c, f, "tassa_guerra") and town:
		dp -= 1.0
	t["pro"] = clampf(float(t["pro"]) + dp, 200.0, 10000.0 if town else 3000.0)
	# loyalty
	var target := 55.0
	if _culture(t) == str(DB.FACTIONS.get(f, DB.FACTIONS["valdor"])["culture"]) or f == "player" and _culture(t) == str(DB.FACTIONS.get(c.vassal_of if c.vassal_of != "" else "valdor", DB.FACTIONS["valdor"])["culture"]):
		target += 10.0
	else:
		target -= 10.0
	if f == "player":
		target += [12.0, 0.0, -18.0][int(t["tax"])]
		if str(t["gov"]) != "":
			target += 6.0
		target += Eroe.fx(c, "loyal") * 10.0
		if c.spouse != "":
			target += 3.0
	if starving:
		target -= 25.0
	target += _lv(b, "acquedotto") * 2.0 + _lv(b, "prigione") * 2.0
	for pk in [["borghi", 6.0], ["condono", 12.0], ["tribuni", 6.0], ["giurie", 3.0], ["moneta", -8.0], ["mercato", -4.0], ["corvee", -4.0], ["caccia", -1.5], ["pascoli", 3.0]]:
		if Politica.has(c, f, pk[0]):
			target += float(pk[1])
	var dl := (target - float(t["loyal"])) * 0.06 + (1.0 if t["def"] == "feste" else 0.0)
	t["loyal"] = clampf(float(t["loyal"]) + dl, 0.0, 100.0)
	# security
	var st := 40.0 + float(t["garrison"]) / 8.0 + _lv(b, "campi") * 5.0 + _lv(b, "prigione") * 6.0 - bandits * 8.0
	if Politica.has(c, f, "magistrati") or Politica.has(c, f, "balivi"):
		st += 10.0
	t["sec"] = clampf(float(t["sec"]) + (st - float(t["sec"])) * 0.08, 0.0, 100.0)
	# militia
	var mt := 10.0 + float(t["pro"]) / (200.0 if town else 60.0) + _lv(b, "caserma") * 8.0
	if Politica.has(c, f, "cantoni") or Politica.has(c, f, "milizie"):
		mt *= 1.2
	t["mil"] = clampf(float(t["mil"]) + clampf(mt - float(t["mil"]), -2.0, 1.0) + (1.0 if t["def"] == "milizia" else 0.0), 0.0, 400.0)
	# construction
	var pts := 8.0 + float(t["pro"]) / 450.0 + _lv(b, "fornaci") * 6.0
	if str(t["gov"]) != "":
		pts *= 1.25
	pts *= 1.0 + Eroe.fx(c, "build") if f == "player" else 1.0
	if Politica.has(c, f, "corvee"):
		pts *= 1.2
	if not (t["queue"] as Array).is_empty():
		t["prog"] = float(t["prog"]) + pts
		var cur: String = t["queue"][0]
		var need := build_points(t, cur)
		if float(t["prog"]) >= need:
			t["prog"] = float(t["prog"]) - need
			b[cur] = int(b[cur]) + 1
			t["queue"].pop_front()
			if f == "player":
				c._note("A %s si completa: %s, livello %d.", [t["name"], BUILDINGS[cur]["name"], int(b[cur])])
	elif f != "player" and c.rng.randf() < 0.02:
		# AI lords build too
		var opts: Array = (BUILD_TOWN if town else BUILD_CASTLE).filter(func(k): return int(b[k]) < 3)
		if not opts.is_empty():
			t["queue"].append(opts[c.rng.randi_range(0, opts.size() - 1)])
	# (the market itself settles in Commercio._produce)
	# influence from the palace of the people
	if f == "player" and _lv(b, "foro") > 0:
		c.influence_f += _lv(b, "foro") * 0.5
	# revolt
	if float(t["loyal"]) < 10.0:
		t["low"] = int(t["low"]) + 1
	else:
		t["low"] = 0
	if int(t["low"]) >= 6:
		t["low"] = 0
		_revolt(c, t)

static func _lv(b: Dictionary, k: String) -> int:
	return int(b.get(k, 0))

static func _revolt(c: Campaign, t: Dictionary) -> void:
	var to := str(t.get("orig", ""))
	if to == "" or to == t["f"] or c.fallen.has(to):
		to = "bandits"
	if t["f"] == "player":
		c._note("%s si ribella e chiude le porte! La lealtà era a terra.", [t["name"]])
	else:
		c._note("%s si ribella a %s.", [t["name"], DB.FACTIONS.get(t["f"], DB.FACTIONS["valdor"])["name"]])
	t["f"] = to
	t["garrison"] = int(t["mil"]) + 40
	t["loyal"] = 50.0
	t["queue"] = []
	var rc := Nobili.ruling_clan(c, to)
	t["clan"] = int(rc.get("id", -1))

## how much of a good a market of this size holds in an ordinary week: deep for cheap goods,
## shallow for precious ones, so that a few bales of silk already move the price
static func depth(t: Dictionary, g: String) -> float:
	var size := clampf(float(t.get("pro", 3000.0)) / 4000.0, 0.6, 2.0)
	if t.get("kind", "town") != "town":
		size *= 0.4
	return clampf(1500.0 / float(GOODS[g]["base"]), 14.0, 130.0) * size

## what the stalls settle to: heaped where the thing is made, bare where it is wanted
static func equilibrium(t: Dictionary, g: String) -> float:
	var k := 1.0
	if (t.get("spec", []) as Array).has(g):
		k = 2.8
	elif (t.get("want", []) as Array).has(g):
		k = 0.28
	for w in t.get("ws", []):
		var io: Array = WORKSHOPS.get(w, ["grano", "birra"])
		if io[1] == g:
			k *= 1.35
		elif io[0] == g:
			k *= 0.75
	if t.get("port", false) and Commercio.LUXURY.has(g):
		k *= 1.9
	return depth(t, g) * k

static func restock(c: Campaign, t: Dictionary) -> void:
	var st := {}
	for g in GOODS:
		st[g] = equilibrium(t, g) * c.rng.randf_range(0.85, 1.15)
	t["stock"] = st
	_prices(c, t)

static func _work(t: Dictionary, w: String, rate: float) -> float:
	var io: Array = WORKSHOPS.get(w, ["grano", "birra"])
	var have := float(t["stock"].get(io[0], 0.0))
	var n := minf(have, rate * (1.0 + int(t["build"].get("officine", 0)) * 0.25))
	t["stock"][io[0]] = have - n
	t["stock"][io[1]] = float(t["stock"].get(io[1], 0.0)) + n
	return n

static func _prices(c: Campaign, t: Dictionary) -> void:
	var p := {}
	for g in GOODS:
		p[g] = price(t, g)
	t["prices"] = p

static func price(t: Dictionary, g: String) -> int:
	return price_at(t, g, float(t["stock"].get(g, 0.0)))

## the price when the stalls hold `stock`; fairs, famines and shortages (Eventi) weigh on top
static func price_at(t: Dictionary, g: String, stock: float) -> int:
	var ref := depth(t, g)
	var ratio := (maxf(0.0, stock) + 0.25 * ref) / (1.25 * ref)
	var k := clampf(pow(ratio, -0.55), 0.5, 2.4) * float((t.get("ev", {}) as Dictionary).get(g, 1.0))
	return maxi(2, int(round(float(GOODS[g]["base"]) * k)))

## the player's workshop: buys its input in town, sells its output, keeps the difference
static func workshop_income(c: Campaign, t: Dictionary, w: String) -> int:
	if not t.has("stock"):
		return 20
	var io: Array = WORKSHOPS.get(w, ["grano", "birra"])
	var made := 5.0 * (1.0 + int(t["build"].get("officine", 0)) * 0.25)
	var margin := float(price(t, io[1])) - float(price(t, io[0])) * 0.9
	var v := int(made * maxf(0.0, margin) * (1.0 + Eroe.fx(c, "workshop")))
	if Politica.has(c, t["f"], "monopoli"):
		v = int(v * 0.9)
	return v

static func workshop_day(c: Campaign) -> int:
	var tot := 0
	for w in c.workshops:
		var t: Dictionary = c.towns[int(w["town"])]
		if c.hostile_to_player(t["f"]) and t["f"] != "player":
			continue
		ensure_town(c, t)
		var kind := _ws_kind(str(w["good"]))
		w["good"] = kind
		_work(t, kind, 5.0)
		tot += workshop_income(c, t, kind)
	c.gold += tot
	return tot

static func _ws_kind(g: String) -> String:
	if WORKSHOPS.has(g):
		return g
	return {"grano": "birrificio", "vino": "cantina", "lana": "lanificio", "ferro": "fucina", "sale": "vasaio", "spezie": "cantina"}.get(g, "cantina")

static func buy_workshop(c: Campaign, tid: int, w: String) -> String:
	var n := c.workshops.filter(func(x): return true).size()
	if n >= 1 + Politica.clan_tier(c):
		return "Il rango del clan non permette altre botteghe."
	for x in c.workshops:
		if int(x["town"]) == tid:
			return "Avete già una bottega in questa città."
	var cost := workshop_cost(c.towns[tid])
	if c.gold < cost:
		return "Oro insufficiente."
	c.gold -= cost
	c.workshops.append({"town": tid, "good": w})
	c._note("Comprate una %s a %s.", [WORKSHOP_NAME[w].to_lower(), c.towns[tid]["name"]])
	return ""

static func workshop_cost(t: Dictionary) -> int:
	return 1200 + int(float(t.get("pro", 3000)) / 5.0)

# ---------------------------------------------------------------- fiefs: money and projects
static func build_points(t: Dictionary, k: String) -> float:
	return float(BUILDINGS[k]["cost"]) * (int(t["build"].get(k, 0)) + 1)

static func queue(c: Campaign, tid: int, k: String) -> String:
	var t: Dictionary = c.towns[tid]
	if int(t["build"].get(k, 0)) + (t["queue"] as Array).count(k) >= 3:
		return "Già al massimo."
	t["queue"].append(k)
	return ""

## pay to finish the current project at once (one florin per missing point, cheaper with engineering)
static func rush_cost(c: Campaign, t: Dictionary) -> int:
	if (t["queue"] as Array).is_empty():
		return 0
	var missing := build_points(t, t["queue"][0]) - float(t["prog"])
	return int(missing * (1.0 - Eroe.fx(c, "build")) * (1.0 - Eroe.sk(c, "ingegneria") / 800.0))

static func rush(c: Campaign, tid: int) -> String:
	var t: Dictionary = c.towns[tid]
	var cost := rush_cost(c, t)
	if cost <= 0:
		return "Nessun cantiere aperto."
	if c.gold < cost:
		return "Oro insufficiente."
	c.gold -= cost
	t["prog"] = build_points(t, t["queue"][0])
	Eroe.practice(c, "ingegneria", 6.0)
	Eroe.practice(c, "amministrare", 4.0)
	_town_day_finish(c, t)
	return ""

static func _town_day_finish(c: Campaign, t: Dictionary) -> void:
	var cur: String = t["queue"][0]
	t["build"][cur] = int(t["build"][cur]) + 1
	t["prog"] = 0.0
	t["queue"].pop_front()
	c._note("A %s si completa: %s, livello %d.", [t["name"], BUILDINGS[cur]["name"], int(t["build"][cur])])

static func rent(c: Campaign, t: Dictionary) -> int:
	ensure_town(c, t)
	var r := 8.0 + float(t["pro"]) / 90.0
	r *= float([0.7, 1.0, 1.45][int(t["tax"])])
	r *= 1.0 + 0.12 * int(t["build"].get("mercato", 0))
	if str(t["gov"]) != "":
		r *= 1.15
	if float(t["loyal"]) < 30.0:
		r *= 0.7
	r *= 1.0 + Eroe.fx(c, "tax") + Eroe.sk(c, "amministrare") / 1000.0
	# villages bound to the fief pay their share
	for s in c.sites:
		if s["kind"] == "villaggio" and int(s.get("town", -1)) == int(t["id"]) and c.day() >= int(s.get("looted", -99)):
			r += float(s.get("hearth", 300)) / 60.0
	var f := Politica.my_realm(c)
	for pk in [["mercato", 1.15], ["borghi", 0.95], ["magistrati", 0.95], ["cantoni", 0.9], ["commons", 0.95], ["liberta", 0.95]]:
		if Politica.has(c, f, pk[0]):
			r *= float(pk[1])
	return int(r)

static func garrison_cap(t: Dictionary) -> int:
	var b: Dictionary = t.get("build", {})
	var base := 150 if t["kind"] == "town" else 90
	return base + 70 * int(b.get("mura", 1)) + 60 * int(b.get("caserma", 0))

static func garrison_wage(t: Dictionary) -> int:
	return int(float(t["garrison"]) / 10.0)

## the line that explains a number (for the fief screen)
static func why_loyalty(c: Campaign, t: Dictionary) -> String:
	var parts: Array = []
	parts.append("cultura " + ("affine" if _culture(t) == str(DB.FACTIONS.get(c.vassal_of if c.vassal_of != "" else "valdor", DB.FACTIONS["valdor"])["culture"]) else "straniera"))
	parts.append("tasse " + str(["basse", "giuste", "alte"][int(t["tax"])]))
	if str(t["gov"]) != "":
		parts.append("governatore presente")
	if float(t["foodst"]) <= 0.0:
		parts.append("fame")
	if t["def"] == "feste":
		parts.append("feste")
	return ", ".join(parts)

# ================================================================= villages
static func village_realm(c: Campaign, s: Dictionary) -> String:
	var tid := int(s.get("town", -1))
	return str(c.towns[tid]["f"]) if tid >= 0 else ""

static func village_price(c: Campaign, s: Dictionary) -> int:
	return maxi(2, int(float(GOODS[s["prod"]]["base"]) * 0.75 * (1.0 - Eroe.fx(c, "price"))))

static func buy_produce(c: Campaign, sid: int, qty: int) -> String:
	var s: Dictionary = c.sites[sid]
	qty = mini(qty, Cronache.room_for(c, s["prod"]))
	if qty <= 0:
		return "I carri sono pieni."
	var cost := village_price(c, s) * qty
	if c.gold < cost:
		return "Oro insufficiente."
	c.gold -= cost
	Commercio.note_cost(c, s["prod"], qty, cost)
	c.cargo[s["prod"]] = int(c.cargo.get(s["prod"], 0)) + qty
	if GOODS[s["prod"]].get("food", false):
		c.food += qty * 2
	Eroe.practice(c, "commercio", 1.0)
	return ""

static func take_supplies(c: Campaign, sid: int) -> String:
	var s: Dictionary = c.sites[sid]
	var f := village_realm(c, s)
	c.food += 25
	c.cargo[s["prod"]] = int(c.cargo.get(s["prod"], 0)) + 6
	s["hearth"] = maxf(50.0, float(s["hearth"]) - 60.0)
	for n in notables_at(c, "v%d" % int(s["id"])):
		n["rel"] = int(n["rel"]) - 8
	c.rep[f] = int(c.rep.get(f, 0)) - 4
	Regno.add_crime(c, f, 12)
	Eroe.deed(c, "misericordia", -1)
	Eroe.practice(c, "furfanteria", 6.0)
	return "Gli abitanti consegnano viveri e merce, a denti stretti."

static func loot(c: Campaign, sid: int) -> String:
	var s: Dictionary = c.sites[sid]
	var f := village_realm(c, s)
	var gold := int(float(s["hearth"]) * 1.2 * (1.0 + Eroe.fx(c, "loot")))
	c.gold += gold
	c.food += 40
	c.cargo[s["prod"]] = int(c.cargo.get(s["prod"], 0)) + 12
	s["hearth"] = maxf(50.0, float(s["hearth"]) * 0.5)
	s["looted"] = c.day() + 12
	s["used"] = c.day()
	for n in notables_at(c, "v%d" % int(s["id"])):
		n["rel"] = int(n["rel"]) - 30
	c.rep[f] = int(c.rep.get(f, 0)) - 12
	Regno.add_crime(c, f, 30)
	Eroe.deed(c, "misericordia", -2)
	Eroe.deed(c, "onore", -1)
	Eroe.practice(c, "furfanteria", 15.0)
	c._note("Avete razziato %s: %d fiorini, viveri e merce.", [s["name"], gold])
	return "Il villaggio brucia alle vostre spalle."

static func hearth_label(s: Dictionary) -> String:
	var h := float(s.get("hearth", 300))
	if h < 150: return "misero"
	if h < 350: return "povero"
	if h < 600: return "operoso"
	if h < 850: return "fiorente"
	return "ricchissimo"

static func pro_label(t: Dictionary) -> String:
	var p := float(t.get("pro", 3000)) * (1.0 if t["kind"] == "town" else 3.3)
	if p < 1500: return "in miseria"
	if p < 3000: return "povera"
	if p < 5000: return "operosa"
	if p < 7500: return "fiorente"
	return "ricchissima"

# ================================================================= issues (favours notables ask)
const ISSUES := ["consegna", "briganti", "reclute", "prestito", "mandria"]

static func _new_issue(c: Campaign, n: Dictionary) -> Dictionary:
	var village := str(n["home"]).begins_with("v")
	var kinds := ISSUES.filter(func(k): return (k != "mandria" or village) and (k != "prestito" or not village))
	var kind: String = kinds[c.rng.randi_range(0, kinds.size() - 1)]
	var power := int(n["power"])
	var iss := {"kind": kind, "expires": c.day() + 12, "reward": 180 + power * 2 + c.rng.randi_range(0, 120)}
	match kind:
		"consegna":
			var goods := ["grano", "vino", "olio", "panno", "attrezzi", "cuoio", "ferro", "birra"]
			iss["good"] = goods[c.rng.randi_range(0, goods.size() - 1)]
			iss["qty"] = c.rng.randi_range(6, 14)
			iss["text"] = "Mi servono %d carichi di %s, e i mercanti di qui non ne portano più." % [int(iss["qty"]), str(GOOD_NAME[iss["good"]]).to_lower()]
			iss["reward"] = int(iss["reward"]) + int(GOODS[iss["good"]]["base"]) * int(iss["qty"])
		"briganti":
			iss["text"] = "Una banda di briganti si è accampata qui vicino. Taglieggia chiunque passi."
		"reclute":
			var pool: Array = ["militia", "spears", "archers", "swords"]
			iss["unit"] = pool[c.rng.randi_range(0, pool.size() - 1)]
			iss["men"] = c.rng.randi_range(3, 6)
			iss["text"] = "La nostra milizia è allo sbando. Lasciateci %d dei vostri %s esperti a insegnare il mestiere." % [int(iss["men"]), L_unit(iss["unit"])]
		"prestito":
			iss["gold"] = 200 + power * 2
			iss["text"] = "Un affare è andato storto: mi servono %d fiorini subito. Li renderò con gli interessi." % int(iss["gold"])
		"mandria":
			iss["text"] = "Ladri di bestiame ci hanno portato via la mandria. Sono ancora nei dintorni."
	return iss

static func L_unit(u: String) -> String:
	return {"militia": "miliziani", "spears": "lancieri", "archers": "arcieri", "swords": "spadaccini"}.get(u, u)

## accept the favour: some favours put a target on the map
static func take_issue(c: Campaign, nid: int) -> String:
	var n: Dictionary = c.notables[nid]
	var iss: Dictionary = n["issue"]
	if iss.is_empty():
		return "Non chiede nulla."
	iss["taken"] = true
	iss["until"] = c.day() + 15
	var home := str(n["home"])
	var pos := _home_pos(c, home)
	match iss["kind"]:
		"briganti", "mandria":
			var p := c._land_near(pos.x, pos.y, 22.0)
			var men := 8 if iss["kind"] == "mandria" else 15
			var b := c._party("bandit", "bandits", "Ladri di bestiame" if iss["kind"] == "mandria" else "Briganti", p.x, p.y, [{"type": "bandits", "men": men, "xp": 1}, {"type": "brigands", "men": men / 2, "xp": 0}], false, 1)
			b["goal"] = "roam"
			b["issue_of"] = nid
			iss["target"] = int(b["id"])
		"prestito":
			if c.gold < int(iss["gold"]):
				iss["taken"] = false
				return "Oro insufficiente."
			c.gold -= int(iss["gold"])
			iss["repay"] = c.day() + 10
	var tid := _home_town(c, home)
	c.quests.append({"kind": "favore", "nid": nid, "town": tid, "reward": int(iss["reward"]), "until": int(iss["until"]), "title": _issue_title(c, n)})
	c._note("Accettate di aiutare %s.", [n["name"]])
	return ""

static func _issue_title(c: Campaign, n: Dictionary) -> String:
	var iss: Dictionary = n["issue"]
	var where := home_name(c, n["home"])
	match iss["kind"]:
		"consegna": return "Porta %d %s a %s (%s)" % [int(iss["qty"]), str(GOOD_NAME[iss["good"]]).to_lower(), n["name"], where]
		"briganti": return "Sgomina i briganti vicino a %s" % where
		"mandria": return "Ritrova la mandria di %s" % where
		"reclute": return "Lascia %d %s alla milizia di %s" % [int(iss["men"]), L_unit(iss["unit"]), where]
		"prestito": return "Prestito a %s: rimborso il giorno %d" % [n["name"], int(iss.get("repay", c.day() + 10))]
	return "Favore per " + str(n["name"])

static func _home_pos(c: Campaign, home: String) -> Vector2:
	var i := int(home.substr(1))
	var d: Dictionary = c.towns[i] if home.begins_with("t") else c.sites[i]
	return Vector2(d["x"], d["y"])

static func _home_town(c: Campaign, home: String) -> int:
	var i := int(home.substr(1))
	return i if home.begins_with("t") else maxi(0, int(c.sites[i].get("town", 0)))

## can the favour be handed in right now (delivering goods, men)?
static func can_complete(c: Campaign, nid: int) -> bool:
	var iss: Dictionary = c.notables[nid]["issue"]
	if iss.is_empty() or not iss.get("taken", false):
		return false
	match iss["kind"]:
		"consegna": return int(c.cargo.get(iss["good"], 0)) >= int(iss["qty"])
		"reclute":
			for r in c.me()["regs"]:
				if r["type"] == iss["unit"] and int(r["men"]) >= int(iss["men"]) and int(r.get("xp", 0)) >= 1:
					return true
			return false
		"briganti", "mandria": return iss.get("cleared", false)
	return false

static func complete(c: Campaign, nid: int) -> String:
	var n: Dictionary = c.notables[nid]
	var iss: Dictionary = n["issue"]
	if not can_complete(c, nid):
		return "Non ancora."
	match iss["kind"]:
		"consegna":
			c.cargo[iss["good"]] = int(c.cargo[iss["good"]]) - int(iss["qty"])
			if int(c.cargo[iss["good"]]) <= 0:
				c.cargo.erase(iss["good"])
		"reclute":
			for r in c.me()["regs"]:
				if r["type"] == iss["unit"] and int(r["men"]) >= int(iss["men"]) and int(r.get("xp", 0)) >= 1:
					r["men"] = int(r["men"]) - int(iss["men"])
					break
			c.me()["regs"] = c.me()["regs"].filter(func(r): return int(r["men"]) >= 3)
			var t: Dictionary = c.towns[_home_town(c, n["home"])]
			t["mil"] = float(t.get("mil", 20)) + float(iss["men"]) * 1.5
	_reward(c, n)
	return ""

static func _reward(c: Campaign, n: Dictionary) -> void:
	var iss: Dictionary = n["issue"]
	c.gold += int(iss["reward"])
	n["rel"] = int(n["rel"]) + 8
	n["power"] = mini(300, int(n["power"]) + 10)
	c.renown += 4
	c.gain_xp(50)
	Eroe.deed(c, "onore", 1)
	Eroe.practice(c, "fascino", 12.0)
	if Eroe.fx(c, "rel") > 0.0:
		n["rel"] = int(n["rel"]) + 2
	var f := home_realm(c, n["home"])
	c.rep[f] = int(c.rep.get(f, 0)) + 2
	c.quests = c.quests.filter(func(q): return not (q.get("kind", "") == "favore" and int(q.get("nid", -1)) == int(n["id"])))
	c._note("Favore reso a %s: %d fiorini e la sua amicizia.", [n["name"], int(iss["reward"])])
	Ambizioni.count(c, "quests")
	n["issue"] = {}

## a party was beaten: favours about it are cleared
static func on_party_beaten(c: Campaign, pid: int) -> void:
	for n in c.notables:
		var iss: Dictionary = n["issue"]
		if not iss.is_empty() and int(iss.get("target", -9)) == pid:
			iss["cleared"] = true
			c._note("Il favore per %s è compiuto: tornate da lui.", [n["name"]])

static func _issues_day(c: Campaign) -> void:
	for n in c.notables:
		var iss: Dictionary = n["issue"]
		if iss.is_empty() or not iss.get("taken", false):
			continue
		if iss["kind"] == "prestito" and c.day() >= int(iss.get("repay", 0)):
			var back := int(int(iss["gold"]) * 1.3)
			c.gold += back
			n["rel"] = int(n["rel"]) + 6
			c._note("%s rende il prestito: %d fiorini.", [n["name"], back])
			iss["reward"] = 0
			_reward(c, n)
			continue
		if c.day() > int(iss["until"]):
			n["rel"] = int(n["rel"]) - 5
			c._note("Avete deluso %s.", [n["name"]])
			c.quests = c.quests.filter(func(q): return not (q.get("kind", "") == "favore" and int(q.get("nid", -1)) == int(n["id"])))
			n["issue"] = {}
