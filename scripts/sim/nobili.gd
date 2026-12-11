class_name Nobili
extends RefCounted
## The nobility as people: every lord is a hero with a clan, a family, an age, traits and a memory of you.
## Clans make up the realms; the leader of the ruling clan is the sovereign. Heroes marry, have children,
## grow old and die; clans rise in rank, quarrel and change sides; captured lords wait for ransom.
## Also the two ways of getting what you want with words: persuasion (rounds of arguments) and barter.
## Pure and static: c.heroes (index = id), c.clans (index = id), c.lord_prisoners.

const YEAR := 120                      # days in a year (four seasons of thirty days)
const M_NAMES := ["Ugo", "Lapo", "Guido", "Manno", "Nanni", "Taddeo", "Bindo", "Corso", "Folco", "Neri", "Arrigo", "Vanni", "Ranieri", "Gherardo", "Tano", "Ubaldo", "Bonifazio", "Ruggero", "Galeazzo", "Ottone", "Aldo", "Bernabò", "Cione", "Dino", "Ezzelino", "Filippo", "Giannozzo", "Iacopo", "Leonardo", "Matteo", "Niccolò", "Oddo", "Piero", "Rinaldo", "Simone", "Tommaso", "Uberto", "Zanobi", "Andrea", "Bartolo"]
const F_NAMES := ["Bice", "Ghita", "Tessa", "Lapa", "Cia", "Agnese", "Nella", "Isotta", "Gemma", "Fiammetta", "Costanza", "Ginevra", "Oretta", "Bianca", "Alda", "Matilde", "Beatrice", "Caterina", "Diamante", "Elena", "Filippa", "Giovanna", "Ilaria", "Lucia", "Margherita", "Nora", "Orsola", "Piccarda", "Ricciarda", "Selvaggia"]
const CLAN_NAMES := ["dei Valli", "da Montefosco", "degli Aldighieri", "di Rocca Bruna", "dei Gualandi", "da Sassoferro", "dei Lanfranchi", "da Torre Alta", "dei Malaspina", "degli Ubertini", "da Corvara", "dei Visdomini",
	"dei Cerchi", "da Castelvecchio", "degli Adimari", "dei Frescobaldi", "da Poggibonsi", "dei Pazzi", "degli Strozzi", "da Montecuccoli", "dei Guidi", "da Romena", "degli Alberti", "dei Tolomei",
	"da Polenta", "dei Manfredi", "degli Ordelaffi", "da Carrara", "dei Caminesi", "da Camino", "dei Rossi", "degli Scotti"]
const LTRAITS := ["onorevole", "avido", "crudele", "prudente", "ambizioso"]

# ---------------------------------------------------------------- setup
static func init(c: Campaign) -> void:
	c.heroes = []
	c.clans = []
	c.lord_prisoners = []
	# clan 0 is the player's
	c.clans.append({"id": 0, "name": "Compagnia di " + str(c.hero["name"]), "f": "player", "renown": c.renown, "leader": -1, "gold": 0, "ruling": false})
	var used := 0
	var families := {}      # culture -> how many of its family names are taken
	for f in DB.REALMS:
		var lords := c.parties.filter(func(p): return p["kind"] == "lord" and p["f"] == f)
		var kings := lords.filter(func(p): return p.get("king", false))
		var others := lords.filter(func(p): return not p.get("king", false))
		var nclans := clampi(2 + others.size() / 2, 3, 5)
		var ids: Array = []
		for k in nclans:
			var cul: String = DB.FACTIONS[f]["culture"]
			var house: String
			if DB.NOBLE_NAMES.has(cul):
				var list: Array = DB.NOBLE_NAMES[cul][2]
				var taken := int(families.get(cul, 0))
				house = str(list[taken % list.size()])
				families[cul] = taken + 1
			else:
				house = CLAN_NAMES[used % CLAN_NAMES.size()]
				used += 1
			var cl := {"id": c.clans.size(), "name": house, "f": f, "renown": 900 - k * 180 + c.rng.randi_range(0, 120), "leader": -1, "gold": 2000 + c.rng.randi_range(0, 3000), "ruling": k == 0}
			c.clans.append(cl)
			ids.append(int(cl["id"]))
		# the sovereign leads the ruling clan
		var order: Array = kings + others
		for k in order.size():
			var p: Dictionary = order[k]
			var cid: int = ids[k % ids.size()]
			var female := c.rng.randf() < 0.18
			var age := c.rng.randi_range(24, 55) if k > 0 else c.rng.randi_range(40, 62)
			var h := new_hero(c, female, age, cid)
			if k == 0:
				h["name"] = str(p["name"])
			link(c, p, h)
		# every clan needs a leader, a spouse and children
		for cid in ids:
			var cl: Dictionary = c.clans[cid]
			var members := members_of(c, cid)
			if members.is_empty():
				var h := new_hero(c, false, c.rng.randi_range(30, 55), cid)
				members.append(h)
			members.sort_custom(func(a, b): return int(a["born"]) < int(b["born"]))
			var lead: Dictionary = members[0]
			cl["leader"] = int(lead["id"])
			if c.rng.randf() < 0.8:
				var sp := new_hero(c, not lead["female"], maxi(20, age_of(c, lead) + c.rng.randi_range(-8, 3)), cid)
				marry(c, lead, sp, false)
				for kk in c.rng.randi_range(0, 3):
					var kid := new_hero(c, c.rng.randf() < 0.5, c.rng.randi_range(1, mini(22, age_of(c, sp) - 18)), cid)
					kid["par"] = [int(lead["id"]), int(sp["id"])]
					lead["kids"].append(int(kid["id"]))
					sp["kids"].append(int(kid["id"]))
	# castle owners are heroes now
	for t in c.towns:
		if t["kind"] == "castle" and t["f"] != "player":
			var cl := clans_of(c, t["f"])
			if not cl.is_empty():
				var pick: Dictionary = cl[c.rng.randi_range(0, cl.size() - 1)]
				t["clan"] = int(pick["id"])
				t["owner"] = name_of(c, int(pick["leader"]))
		elif t["kind"] == "town" and t["f"] != "player":
			var rc := ruling_clan(c, t["f"])
			if not rc.is_empty():
				t["clan"] = int(rc["id"])
				t["owner"] = name_of(c, int(rc["leader"]))
	refresh_index(c)

static func new_hero(c: Campaign, female: bool, age: int, clan: int) -> Dictionary:
	var cl: Dictionary = c.clans[clan]
	var names: Array = F_NAMES if female else M_NAMES
	var title := "Donna" if female else "Ser"
	var cul: String = str(DB.FACTIONS.get(str(cl["f"]), {}).get("culture", ""))
	if DB.NOBLE_NAMES.has(cul):
		var book: Array = DB.NOBLE_NAMES[cul]
		names = book[1 if female else 0]
		title = book[4 if female else 3]
	var first: String = names[c.rng.randi_range(0, names.size() - 1)]
	var h := {"id": c.heroes.size(), "name": title + " " + first + " " + str(cl["name"]), "female": female,
		"born": c.day() - age * YEAR - c.rng.randi_range(0, YEAR - 1), "clan": clan, "trait": LTRAITS[c.rng.randi_range(0, LTRAITS.size() - 1)],
		"rel": c.rng.randi_range(-5, 5), "met": false, "alive": true, "spouse": -1, "kids": [], "par": [], "party": -1, "pris": "",
		"sk": {"comando": c.rng.randi_range(20, 160), "tattica": c.rng.randi_range(20, 160), "fascino": c.rng.randi_range(10, 150)}}
	h["rel"] = int(h["rel"]) + Eroe.lord_liking(c, h["trait"])
	c.heroes.append(h)
	return h

static func link(c: Campaign, p: Dictionary, h: Dictionary) -> void:
	p["hero"] = int(h["id"])
	p["name"] = h["name"]
	h["party"] = int(p["id"])

## lookups (the lord dictionaries of older code are the heroes themselves)
static func refresh_index(c: Campaign) -> void:
	c.lords = {}
	for h in c.heroes:
		c.lords["h%d" % int(h["id"])] = h

static func hero_of(c: Campaign, p: Dictionary) -> Dictionary:
	var id := int(p.get("hero", -1))
	if id < 0 or id >= c.heroes.size():
		return {}
	return c.heroes[id]

static func age_of(c: Campaign, h: Dictionary) -> int:
	return int((c.day() - int(h["born"])) / YEAR)

static func name_of(c: Campaign, id: int) -> String:
	if id < 0 or id >= c.heroes.size():
		return ""
	return str(c.heroes[id]["name"])

static func realm_of(c: Campaign, h: Dictionary) -> String:
	return str(c.clans[int(h["clan"])]["f"])

static func members_of(c: Campaign, cid: int) -> Array:
	return c.heroes.filter(func(h): return int(h["clan"]) == cid and h["alive"])

static func clans_of(c: Campaign, f: String) -> Array:
	return c.clans.filter(func(cl): return cl["f"] == f and int(cl["id"]) != 0 and members_of(c, int(cl["id"])).size() > 0)

static func ruling_clan(c: Campaign, f: String) -> Dictionary:
	for cl in c.clans:
		if cl["f"] == f and cl.get("ruling", false):
			return cl
	return {}

static func ruler(c: Campaign, f: String) -> Dictionary:
	var rc := ruling_clan(c, f)
	if rc.is_empty() or int(rc["leader"]) < 0:
		return {}
	return c.heroes[int(rc["leader"])]

static func clan_tier(cl: Dictionary) -> int:
	var t := 0
	for k in Politica.CLAN_TIERS.size():
		if int(cl["renown"]) >= Politica.CLAN_TIERS[k]:
			t = k
	return t

static func fiefs_of_clan(c: Campaign, cid: int) -> Array:
	return c.towns.filter(func(t): return int(t.get("clan", -1)) == cid and t["f"] != "player")

## an adult lord free to raise a party (or a new young knight of the realm)
static func free_lord(c: Campaign, f: String) -> Dictionary:
	for cl in clans_of(c, f):
		for h in members_of(c, int(cl["id"])):
			if int(h["party"]) < 0 and h["pris"] == "" and age_of(c, h) >= 18 and age_of(c, h) <= 65 and (not h["female"] or c.rng.randf() < 0.4):
				return h
	var cls := clans_of(c, f)
	if cls.is_empty():
		return {}
	var cl: Dictionary = cls[c.rng.randi_range(0, cls.size() - 1)]
	return new_hero(c, c.rng.randf() < 0.15, c.rng.randi_range(19, 30), int(cl["id"]))

static func marry(c: Campaign, a: Dictionary, b: Dictionary, note := true) -> void:
	a["spouse"] = int(b["id"])
	b["spouse"] = int(a["id"])
	# the wife joins the husband's clan (or the one that asked)
	b["clan"] = a["clan"]
	if note:
		c._note("Nozze: %s sposa %s.", [a["name"], b["name"]])

# ---------------------------------------------------------------- the days pass
static func new_day(c: Campaign) -> void:
	var day := c.day()
	for h in c.heroes:
		if not h["alive"]:
			continue
		var age := age_of(c, h)
		# old age
		if age > 58 and c.rng.randf() < (age - 58) * 0.00035:
			die(c, h, "di vecchiaia")
			continue
		# births
		if h["female"] and int(h["spouse"]) == -2 and age >= 18 and age <= 40 and c.rng.randf() < 1.0 / (YEAR * 1.2):
			var kid0 := new_hero(c, c.rng.randf() < 0.5, 0, 0)
			kid0["name"] = ("Donna " if kid0["female"] else "Ser ") + str(kid0["name"]).split(" ")[1] + " " + _captain_house(c)
			kid0["par"] = [int(h["id"])]
			h["kids"].append(int(kid0["id"]))
			c._note("Al capitano e a %s nasce %s.", [h["name"], kid0["name"]])
		elif h["female"] and int(h["spouse"]) >= 0 and age >= 18 and age <= 40 and c.rng.randf() < 1.0 / (YEAR * 1.6):
			var sp: Dictionary = c.heroes[int(h["spouse"])]
			if sp["alive"]:
				var kid := new_hero(c, c.rng.randf() < 0.5, 0, int(h["clan"]))
				kid["par"] = [int(h["id"]), int(sp["id"])]
				h["kids"].append(int(kid["id"]))
				sp["kids"].append(int(kid["id"]))
		# coming of age
		if (day - int(h["born"])) == 18 * YEAR and int(h["clan"]) != 0:
			c._note("%s compie diciotto anni e prende le armi.", [h["name"]])
	# the nobility marries among itself
	if day % 15 == 0:
		_matchmaking(c)
	# prisoners held by realms go home after a while; yours earn ransom offers
	if day % 7 == 0:
		for hid in c.lord_prisoners:
			var h: Dictionary = c.heroes[int(hid)]
			c._note("%s offre %d fiorini per il riscatto di %s.", [DB.FACTIONS.get(realm_of(c, h), DB.FACTIONS["valdor"])["name"], ransom(c, h), h["name"]])
	for h in c.heroes:
		if h["alive"] and h["pris"] != "" and h["pris"] != "player" and c.rng.randf() < 0.04:
			h["pris"] = ""
	# clans gain renown in war and may change sides
	if day % 20 == 0:
		_defections(c)
	for cl in c.clans:
		if int(cl["id"]) == 0:
			cl["renown"] = c.renown

static func die(c: Campaign, h: Dictionary, how: String) -> void:
	h["alive"] = false
	h["died"] = c.day()
	if int(h["party"]) >= 0:
		var p := c.party_by_id(int(h["party"]))
		if not p.is_empty():
			p["gone"] = true
	h["party"] = -1
	c.lord_prisoners.erase(int(h["id"]))
	if int(h["spouse"]) >= 0:
		c.heroes[int(h["spouse"])]["spouse"] = -1
	if int(h["clan"]) == 0 and str(h["name"]) == c.spouse:
		c.spouse = ""
	c._note("%s muore %s.", [h["name"], how])
	var cl: Dictionary = c.clans[int(h["clan"])]
	if int(cl["leader"]) == int(h["id"]):
		_succession(c, cl, h)

static func _succession(c: Campaign, cl: Dictionary, dead: Dictionary) -> void:
	var heirs := members_of(c, int(cl["id"])).filter(func(x): return age_of(c, x) >= 16)
	heirs.sort_custom(func(a, b):
		var ak: bool = (dead["kids"] as Array).has(int(a["id"]))
		var bk: bool = (dead["kids"] as Array).has(int(b["id"]))
		if ak != bk:
			return ak
		return int(a["born"]) < int(b["born"]))
	if heirs.is_empty():
		cl["leader"] = -1
		c._note("Il clan %s si estingue.", [cl["name"]])
		for t in c.towns:
			if int(t.get("clan", -1)) == int(cl["id"]):
				var rc := ruling_clan(c, t["f"])
				t["clan"] = int(rc.get("id", -1))
		return
	cl["leader"] = int(heirs[0]["id"])
	c._note("%s è il nuovo capo del clan %s.", [heirs[0]["name"], cl["name"]])
	if cl.get("ruling", false):
		c._note("%s ha un nuovo sovrano: %s.", [DB.FACTIONS[cl["f"]]["name"], heirs[0]["name"]])

static func _matchmaking(c: Campaign) -> void:
	var single := c.heroes.filter(func(h): return h["alive"] and int(h["spouse"]) < 0 and int(h["clan"]) != 0 and age_of(c, h) >= 18 and age_of(c, h) <= 45 and h["pris"] == "")
	for a in single:
		if int(a["spouse"]) >= 0 or a["female"] or c.rng.randf() > 0.08:
			continue
		for b in single:
			if b["female"] and int(b["spouse"]) < 0 and int(b["clan"]) != int(a["clan"]) and realm_of(c, a) == realm_of(c, b):
				marry(c, a, b)
				break

static func _defections(c: Campaign) -> void:
	for cl in c.clans:
		if int(cl["id"]) == 0 or cl.get("ruling", false) or members_of(c, int(cl["id"])).is_empty():
			continue
		var f: String = cl["f"]
		if c.fallen.has(f):
			continue
		var lead: Dictionary = c.heroes[maxi(0, int(cl["leader"]))]
		var unhappy := 0.0
		if fiefs_of_clan(c, int(cl["id"])).is_empty():
			unhappy += 0.03
		if lead.get("trait", "") == "ambizioso":
			unhappy += 0.02
		if c.towns.filter(func(t): return t["f"] == f).size() <= 2:
			unhappy += 0.04
		if c.rng.randf() >= unhappy:
			continue
		var options := DB.REALMS.filter(func(g): return g != f and not c.fallen.has(g) and c.at_war(g, f))
		if options.is_empty():
			continue
		options.sort_custom(func(a, b): return c.realm_power(a) > c.realm_power(b))
		move_clan(c, cl, options[0])
		c._note("Il clan %s abbandona %s e passa con %s.", [cl["name"], DB.FACTIONS[f]["name"], DB.FACTIONS[options[0]]["name"]])

## a whole clan changes realm: its lords and its castles go with it
static func move_clan(c: Campaign, cl: Dictionary, to: String) -> void:
	cl["f"] = to
	for h in members_of(c, int(cl["id"])):
		var p := c.party_by_id(int(h["party"]))
		if not p.is_empty():
			p["f"] = to
			p["goal"] = "patrol"
	for t in c.towns:
		if int(t.get("clan", -1)) == int(cl["id"]) and t["f"] != "player":
			t["f"] = to

# ---------------------------------------------------------------- battles and prisoners
## called when a lord's party is broken: the lord may be taken, wounded, or (rarely) killed
static func party_beaten(c: Campaign, p: Dictionary, by_player: bool) -> String:
	var h := hero_of(c, p)
	if h.is_empty():
		return ""
	h["party"] = -1
	var roll := c.rng.randf()
	if roll < 0.04:
		die(c, h, "in battaglia")
		return "dead"
	if by_player and roll < 0.55:
		h["pris"] = "player"
		if not c.lord_prisoners.has(int(h["id"])):
			c.lord_prisoners.append(int(h["id"]))
		c._note("%s è vostro prigioniero.", [h["name"]])
		return "taken"
	return "fled"

static func ransom(c: Campaign, h: Dictionary) -> int:
	var cl: Dictionary = c.clans[int(h["clan"])]
	return int((300 + int(cl["renown"]) * 0.6 + (800 if cl.get("ruling", false) and int(cl["leader"]) == int(h["id"]) else 0)) * (1.0 + Eroe.fx(c, "ransom")))

static func release(c: Campaign, hid: int) -> void:
	var h: Dictionary = c.heroes[hid]
	h["pris"] = ""
	c.lord_prisoners.erase(hid)
	h["rel"] = int(h["rel"]) + 10
	for m in members_of(c, int(h["clan"])):
		m["rel"] = int(m["rel"]) + 3
	Eroe.deed(c, "misericordia", 1)
	Eroe.deed(c, "onore", 1)
	c._note("Liberate %s senza riscatto: un gesto che si ricorderà.", [h["name"]])

static func take_ransom(c: Campaign, hid: int) -> int:
	var h: Dictionary = c.heroes[hid]
	var v := ransom(c, h)
	c.gold += v
	h["pris"] = ""
	c.lord_prisoners.erase(hid)
	Eroe.practice(c, "furfanteria", 8.0)
	c._note("Il riscatto di %s frutta %d fiorini.", [h["name"], v])
	return v

static func execute(c: Campaign, hid: int) -> void:
	var h: Dictionary = c.heroes[hid]
	for o in c.heroes:
		if o["alive"] and int(o["clan"]) != 0:
			o["rel"] = int(o["rel"]) - (40 if int(o["clan"]) == int(h["clan"]) else 8)
	Eroe.deed(c, "misericordia", -6)
	Eroe.deed(c, "onore", -3)
	die(c, h, "per ordine del capitano")

# ---------------------------------------------------------------- the player's family
static func _captain_house(c: Campaign) -> String:
	var parts: PackedStringArray = str(c.hero["name"]).split(" ")
	return "di " + parts[parts.size() - 1]

static func player_family(c: Campaign) -> Array:
	return members_of(c, 0)

static func heirs(c: Campaign) -> Array:
	return player_family(c).filter(func(h): return age_of(c, h) >= 18)

## the captain hands the company to an heir: same clan, gold, fiefs and troops; a new person
static func pass_to_heir(c: Campaign, hid: int) -> void:
	var h: Dictionary = c.heroes[hid]
	var old: String = c.hero["name"]
	c.hero["name"] = h["name"]
	c.hero["lvl"] = maxi(1, int(c.hero["lvl"]) / 2)
	# the heir learns his own way, with two points of his upbringing
	c.hero["tal"] = {}
	c.hero["sk"] = {}
	c.hero["bonus"] = 2
	c.hero["born"] = int(h["born"])
	h["alive"] = false
	h["became_captain"] = true
	c.spouse = ""
	c._note("%s lascia il comando: ora guida la compagnia %s.", [old, h["name"]])

# ---------------------------------------------------------------- persuasion
## goals: "sposa" (courtship), "clan" (join your realm), "pace" (peace with his realm), "esercito" (join your army)
const PERS_GOALS := {"sposa": {"need": 4, "name": "Corteggiamento"}, "clan": {"need": 5, "name": "Cambiare bandiera"},
	"pace": {"need": 4, "name": "Pace tra i regni"}, "esercito": {"need": 3, "name": "Unirsi al vostro esercito"}}
## arguments: [key, text, skill, trait the listener must like, risk 0 safe 1 bold 2 reckless]
const ARGS := [
	["onore", "Parlo da uomo di parola: quello che prometto, mantengo.", "fascino", "onorevole", 0],
	["oro", "Ci sarà di che arricchirsi, per voi e per i vostri.", "commercio", "avido", 1],
	["paura", "Chi mi sta contro, di solito, se ne pente.", "furfanteria", "crudele", 2],
	["prudenza", "Pensateci bene: è la scelta più saggia per la vostra casa.", "amministrare", "prudente", 0],
	["gloria", "Insieme faremo cose di cui si canterà per generazioni.", "comando", "ambizioso", 1],
	["fascino", "Lasciate che vi racconti chi sono davvero.", "fascino", "", 1],
	["tattica", "Guardate la mappa: la guerra dice che ho ragione io.", "tattica", "", 2],
]

static func persuade_start(c: Campaign, hid: int, goal: String) -> Dictionary:
	var h: Dictionary = c.heroes[hid]
	var need := int(PERS_GOALS[goal]["need"])
	if int(h["rel"]) >= 20:
		need -= 1
	if int(h["rel"]) < -10:
		need += 1
	return {"hid": hid, "goal": goal, "need": maxi(2, need), "got": 0, "left": 5, "log": [], "over": false, "won": false, "offer": _pick_args(c, 0)}

static func _pick_args(c: Campaign, salt: int) -> Array:
	var a: Array = []
	var idx := range(ARGS.size())
	for k in 3:
		var i: int = idx[(c.day() * 7 + salt * 3 + k * 5) % idx.size()]
		idx.erase(i)
		a.append(i)
	return a

static func arg_chance(c: Campaign, h: Dictionary, i: int) -> float:
	var a: Array = ARGS[i]
	var base: float = [0.72, 0.5, 0.32][int(a[4])]
	base += Eroe.sk(c, a[2]) / 700.0 + int(h["rel"]) / 250.0
	if a[3] != "" and a[3] == h["trait"]:
		base += 0.15
	elif a[3] != "":
		base -= 0.05
	base += Eroe.fx(c, "rel") * 0.03
	return clampf(base, 0.05, 0.95)

static func persuade_turn(c: Campaign, st: Dictionary, i: int) -> Dictionary:
	var h: Dictionary = c.heroes[int(st["hid"])]
	var a: Array = ARGS[i]
	var p := arg_chance(c, h, i)
	var roll := c.rng.randf()
	var gain := 0
	var txt := ""
	if roll < p * 0.25:
		gain = int(a[4]) + 2
		txt = "Colpo da maestro: lo avete convinto più del previsto."
	elif roll < p:
		gain = int(a[4]) + 1
		txt = "L'argomento fa breccia."
	elif roll > 1.0 - (1.0 - p) * 0.3:
		gain = -1
		txt = "Passo falso: si irrigidisce."
		h["rel"] = int(h["rel"]) - 1
	else:
		txt = "Non lo smuove."
	Eroe.practice(c, a[2], 4.0)
	Eroe.practice(c, "fascino", 3.0)
	st["got"] = maxi(0, int(st["got"]) + gain)
	st["left"] = int(st["left"]) - 1
	(st["log"] as Array).append(txt)
	if int(st["got"]) >= int(st["need"]):
		st["over"] = true
		st["won"] = true
	elif int(st["left"]) <= 0:
		st["over"] = true
		h["rel"] = int(h["rel"]) - 2
	st["offer"] = _pick_args(c, int(st["left"]) + i)
	return st

# ---------------------------------------------------------------- barter
## what the other side wants before agreeing, in florins
static func barter_need(c: Campaign, goal: String, hid: int) -> int:
	var h: Dictionary = c.heroes[hid]
	match goal:
		"sposa":
			var cl: Dictionary = c.clans[int(h["clan"])]
			return maxi(0, 400 + int(cl["renown"]) / 2 - c.renown - int(h["rel"]) * 10)
		"clan":
			return maxi(0, 1500 + fiefs_of_clan(c, int(h["clan"])).size() * 1500 - int(h["rel"]) * 20)
		"pace":
			return Cronache.peace_cost(c, realm_of(c, h))
		"liberta":
			return ransom(c, h)
	return 0

## offer: {"gold": n, "prisoners": [hids], "influence": n}
static func barter_value(c: Campaign, offer: Dictionary) -> int:
	var v := int(offer.get("gold", 0)) + int(offer.get("influence", 0)) * 8
	for hid in offer.get("prisoners", []):
		v += ransom(c, c.heroes[int(hid)])
	return v

static func barter_pay(c: Campaign, offer: Dictionary) -> void:
	c.gold -= int(offer.get("gold", 0))
	c.influence -= int(offer.get("influence", 0))
	for hid in offer.get("prisoners", []):
		var h: Dictionary = c.heroes[int(hid)]
		h["pris"] = ""
		c.lord_prisoners.erase(int(hid))

## the results of a persuasion + barter that went well
static func conclude(c: Campaign, goal: String, hid: int) -> String:
	var h: Dictionary = c.heroes[hid]
	match goal:
		"sposa":
			# the bride (or groom) joins your clan
			if int(h["party"]) >= 0:
				var p := c.party_by_id(int(h["party"]))
				if not p.is_empty():
					p["gone"] = true
				h["party"] = -1
			var old_clan := int(h["clan"])
			h["clan"] = 0
			h["spouse"] = -2
			c.spouse = h["name"]
			for m in members_of(c, old_clan):
				m["rel"] = int(m["rel"]) + 10
			c.renown += 25
			c._note("Il capitano sposa %s. Nozze in grande stile.", [h["name"]])
			return "Le nozze sono celebrate."
		"clan":
			var cl: Dictionary = c.clans[int(h["clan"])]
			var old: String = cl["f"]
			move_clan(c, cl, "player")
			c.rep[old] = int(c.rep.get(old, 0)) - 20
			c._note("Il clan %s lascia %s e giura fedeltà a voi.", [cl["name"], DB.FACTIONS[old]["name"]])
			return "Il clan è vostro."
		"pace":
			var f := realm_of(c, h)
			c.rep[f] = maxi(int(c.rep.get(f, 0)), 0)
			c.allies.erase(f)
			if c.vassal_of != "":
				c.wars[c._wk(c.vassal_of, f)] = false
			c._note("Pace con %s.", [DB.FACTIONS[f]["name"]])
			return "La pace è firmata."
		"esercito":
			var p := c.party_by_id(int(h["party"]))
			if not p.is_empty():
				p["follow"] = true
				if c.army.is_empty():
					c.army = {"lords": [], "cohesion": 100}
				c.army["lords"].append(int(p["id"]))
			return "Si unisce al vostro esercito."
	return ""

## who can be courted: unmarried adults of the other sex from a clan of standing
static func suitors(c: Campaign) -> Array:
	var male_captain := true
	return c.heroes.filter(func(h): return h["alive"] and int(h["clan"]) != 0 and int(h["spouse"]) < 0 and h["female"] == male_captain and age_of(c, h) >= 18 and age_of(c, h) <= 40 and h["pris"] == "")
