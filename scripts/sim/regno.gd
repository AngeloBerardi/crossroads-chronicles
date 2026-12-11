class_name Regno
extends RefCounted
## Lordship: running your fiefs (buildings, taxes, loyalty, governor, revolts), your own realm (lords who
## join you, war declared in your name), clan rank and the companions' war bands, your own caravans,
## feasts, courtship and marriage, crime and bounties, lords raiding villages, brigand lairs.

const BUILDINGS := {
	"mura": {"name": "Mura", "desc": "Guarnigione più grande e difficile da prendere.", "cost": 450},
	"mercato": {"name": "Mercato", "desc": "Rendita più alta del 20% per livello.", "cost": 400},
	"caserma": {"name": "Caserma", "desc": "Più reclute ogni settimana, già addestrate.", "cost": 380},
	"granaio": {"name": "Granaio", "desc": "Viveri per la compagnia ogni giorno.", "cost": 300},
}
const TAX := ["Basse", "Giuste", "Alte"]
const TIERS := [0, 50, 150, 300, 500, 800]
const LADIES := {
	"valdor": ["Madonna Isotta", "Madonna Gemma"], "serrata": ["Madonna Fiammetta", "Madonna Costanza"],
	"lagune": ["Madonna Ginevra", "Madonna Oretta"], "orsini": ["Madonna Bianca", "Madonna Alda"],
}

# ---------------------------------------------------------------- fiefs
static func fief(t: Dictionary) -> void:
	if not t.has("build"):
		t["build"] = {"mura": 0, "mercato": 0, "caserma": 0, "granaio": 0}
		t["tax"] = 1
		t["loyal"] = 55.0
		t["gov"] = ""

static func rent(c: Campaign, t: Dictionary) -> int:
	return Borghi.rent(c, t)

static func _old_rent(c: Campaign, t: Dictionary) -> int:
	fief(t)
	var r := 25.0 + float(t["garrison"]) / 5.0
	r *= float([0.7, 1.0, 1.45][int(t["tax"])])
	r *= 1.0 + 0.2 * int(t["build"]["mercato"])
	if str(t["gov"]) != "":
		r *= 1.2
	r *= 1.0 + Eroe.fx(c, "tax") + Eroe.sk(c, "amministrare") / 1000.0
	var f := Politica.my_realm(c)
	if Politica.has(c, f, "mercato"):
		r *= 1.15
	if Politica.has(c, f, "borghi"):
		r *= 0.95
	return int(r)

static func garrison_cap(t: Dictionary) -> int:
	return Borghi.garrison_cap(t)

static func build_cost(t: Dictionary, b: String) -> int:
	fief(t)
	return int(BUILDINGS[b]["cost"]) * (int(t["build"][b]) + 1)

static func build(c: Campaign, tid: int, b: String) -> String:
	var t: Dictionary = c.towns[tid]
	fief(t)
	if int(t["build"][b]) >= 3:
		return "Già al massimo."
	var cost := build_cost(t, b)
	if c.gold < cost:
		return "Oro insufficiente."
	c.gold -= cost
	t["build"][b] = int(t["build"][b]) + 1
	c._note("A %s si completa: %s, livello %d.", [t["name"], BUILDINGS[b]["name"], int(t["build"][b])])
	return ""

static func set_governor(c: Campaign, tid: int, comp: String) -> void:
	for t in c.towns:
		if t.get("gov", "") == comp:
			t["gov"] = ""
	c.towns[tid]["gov"] = comp

static func fief_day(c: Campaign) -> void:
	for t in c.towns:
		if t["f"] != "player":
			continue
		fief(t)
		# loyalty, food, revolts and buildings live in Borghi; here the garrison and its wages
		t["garrison"] = mini(int(t["garrison"]), garrison_cap(t))
		c.gold -= Borghi.garrison_wage(t)
		if c.day() % 7 == 0 and int(t["build"].get("caserma", 0)) > 0:
			for u in t["pool"]:
				t["pool"][u] = int(t["pool"][u]) + 8 * int(t["build"]["caserma"])

# ---------------------------------------------------------------- your realm
static func realm_name(c: Campaign) -> String:
	return "Signoria di " + str(c.hero["name"])

static func can_recruit_lord(c: Campaign, p: Dictionary) -> bool:
	if c.towns.filter(func(t): return t["f"] == "player").is_empty() or c.vassal_of != "":
		return false
	var L := Mondo.meet(c, p)
	var need := 30 if L["trait"] == "onorevole" else 15
	return int(L["rel"]) >= need and c.renown >= 60

static func recruit_lord(c: Campaign, p: Dictionary) -> String:
	if not can_recruit_lord(c, p):
		return "Non vi stima ancora abbastanza."
	var old: String = p["f"]
	p["f"] = "player"
	p["goal"] = "patrol"
	c.rep[old] = int(c.rep.get(old, 0)) - 20
	c._note("%s lascia %s e giura fedeltà alla vostra signoria.", [p["name"], DB.FACTIONS[old]["name"]])
	return ""

static func declare_war(c: Campaign, f: String) -> void:
	c.rep[f] = mini(int(c.rep.get(f, 0)), -40)
	c.allies.erase(f)
	if c.contract.get("f", "") == f:
		c.contract = {}
	c._note("Dichiarate guerra a %s.", [DB.FACTIONS[f]["name"]])

# ---------------------------------------------------------------- clan
static func tier(c: Campaign) -> int:
	var t := 0
	for k in TIERS.size():
		if c.renown >= TIERS[k]:
			t = k
	return t

static func max_bands(c: Campaign) -> int:
	return tier(c) / 2 + (1 if tier(c) >= 1 else 0)

static func send_band(c: Campaign, comp: String) -> String:
	var bands := c.parties.filter(func(p): return p["kind"] == "clan")
	if bands.size() >= max_bands(c):
		return "Il clan non è ancora abbastanza famoso per un'altra squadra."
	var m := c.me()
	if m["regs"].size() < 2:
		return "Servono almeno due reparti."
	for b in bands:
		if b["name"] == Cronache.companion(comp)["name"]:
			return "Guida già una squadra."
	var big := 0
	for k in m["regs"].size():
		if int(m["regs"][k]["men"]) > int(m["regs"][big]["men"]):
			big = k
	var reg: Dictionary = m["regs"][big]
	m["regs"].remove_at(big)
	var b := c._party("clan", "player", Cronache.companion(comp)["name"], m["x"] + 3.0, m["y"] + 3.0, [reg], true, 1)
	b["goal"] = "hunt"
	b["comp"] = comp
	c._note("%s parte con una squadra a caccia di briganti.", [Cronache.companion(comp)["name"]])
	return ""

static func recall_bands(c: Campaign) -> void:
	for b in c.parties:
		if b["kind"] == "clan":
			for r in b["regs"]:
				Truppe.add(c, str(r["type"]), int(r["men"]), int(r.get("xp", 0)))
			Truppe.normalize(c)
			b["gone"] = true
	c.parties = c.parties.filter(func(p): return not p.get("gone", false))

## the companions' bands hunt the nearest brigands, or stay close to you
static func band_think(c: Campaign, p: Dictionary) -> void:
	var pos := Vector2(p["x"], p["y"])
	var best: Dictionary = {}
	var bd := 70.0
	for o in c.parties:
		if o["kind"] == "bandit" and not o.get("gone", false) and o.get("land", 0) == p.get("land", 0):
			var d := pos.distance_to(Vector2(o["x"], o["y"]))
			if d < bd and c.power(o) < c.power(p) * 1.1:
				bd = d
				best = o
	if not best.is_empty():
		p["tx"] = best["x"]
		p["ty"] = best["y"]
	else:
		var m := c.me()
		p["tx"] = float(m["x"]) + 8.0
		p["ty"] = float(m["y"]) + 8.0

## your own caravans: they go round friendly towns and bring home their profit
const CARAVAN_FEE := 400                    # mules, carts and drivers
const CARAVAN_CAPITAL := [600, 1500, 3500]  # what it can spend on a load
const CARAVAN_GUARDS := [0, 250, 600]       # what a stronger escort costs

static func own_caravans(c: Campaign) -> Array:
	return c.parties.filter(func(p): return p["kind"] == "caravan" and p.get("own", false) and not p.get("gone", false))

static func caravan_limit(c: Campaign) -> int:
	return 1 + tier(c) / 2

static func caravan_cost(capital: int, guards: int) -> int:
	return CARAVAN_FEE + capital + int(CARAVAN_GUARDS[guards])

## found a caravan in a town. route: {} to let the caravan master choose, or {a, b, good}
static func own_caravan(c: Campaign, tid: int, capital := 600, guards := 0, route := {}) -> String:
	if own_caravans(c).size() >= caravan_limit(c):
		return "Il clan non può mantenere altre carovane."
	var cost := caravan_cost(capital, guards)
	if c.gold < cost:
		return "Oro insufficiente."
	var t: Dictionary = c.towns[tid]
	if not route.is_empty() and (c.towns[int(route["a"])].get("land", 0) != t.get("land", 0) or c.towns[int(route["b"])].get("land", 0) != t.get("land", 0)):
		return "Le carovane non attraversano il mare."
	c.gold -= cost
	var regs: Array = [{"type": "spears", "men": 6, "xp": 1}, {"type": "lightcav", "men": 3, "xp": 1}]
	if guards >= 1:
		regs.append({"type": "crossbows", "men": 10, "xp": 1})
	if guards >= 2:
		regs.append({"type": "swords", "men": 14, "xp": 2})
	var cv := c._party("caravan", "player", "Carovana della compagnia", t["x"] + 3.0, t["y"] + 3.0, regs, false, 0)
	cv["own"] = true
	cv["capital"] = capital
	cv["guards"] = guards
	cv["route"] = route.duplicate()
	cv["earned"] = 0
	cv["trips"] = 0
	next_leg(c, cv)
	c._note("Una carovana della compagnia parte da %s.", [t["name"]])
	return ""

## call a caravan home: the capital comes back, and half the cost of the beasts
static func dismiss_caravan(c: Campaign, pid: int) -> String:
	for p in own_caravans(c):
		if int(p["id"]) == pid:
			c.gold += int(p.get("capital", 600)) + CARAVAN_FEE / 2
			p["gone"] = true
			c.parties.erase(p)
			return ""
	return "Carovana sconosciuta."

static func next_leg(c: Campaign, cv: Dictionary) -> void:
	Commercio.caravan_leg(c, cv)

# ---------------------------------------------------------------- feasts and marriage
static func new_feast(c: Campaign) -> void:
	var realms := c._realms().filter(func(f): return not c.fallen.has(f))
	if realms.is_empty():
		return
	var f: String = realms[c.rng.randi_range(0, realms.size() - 1)]
	var own := c.towns.filter(func(t): return t["f"] == f)
	if own.is_empty():
		return
	var t: Dictionary = own[c.rng.randi_range(0, own.size() - 1)]
	c.feast = {"f": f, "town": int(t["id"]), "until": c.day() + 4}
	c._note("%s dà una festa a %s.", [DB.FACTIONS[f]["name"], t["name"]])

static func feast_here(c: Campaign, tid: int) -> bool:
	return not c.feast.is_empty() and int(c.feast["town"]) == tid and c.day() <= int(c.feast["until"])

static func attend(c: Campaign) -> String:
	if c.feast.get("went", false):
		return "Ci siete già stati."
	c.feast["went"] = true
	var f: String = c.feast["f"]
	for k in c.lords:
		if k.ends_with("|" + f):
			c.lords[k]["rel"] = int(c.lords[k]["rel"]) + 4
			c.lords[k]["met"] = true
	c.rep[f] = int(c.rep.get(f, 0)) + 4
	c.renown += 3
	c.gain_xp(30)
	if c.court.is_empty() and c.spouse == "":
		var ladies: Array = LADIES.get(f, ["Madonna Lucia"])
		c.court = {"lady": ladies[c.rng.randi_range(0, ladies.size() - 1)], "f": f, "prog": 0}
	return ""

static func woo(c: Campaign) -> Dictionary:
	if c.court.is_empty():
		return {"say": "Nessuna dama vi aspetta."}
	if c.feast.get("wooed", false):
		return {"say": "Avete già parlato con lei a questa festa."}
	c.feast["wooed"] = true
	var chance := 0.45 + 0.08 * Eroe.old_level(c, "carisma") + 0.002 * c.renown
	if c.rng.randf() < chance:
		c.court["prog"] = int(c.court["prog"]) + 1
		return {"say": "Sorride, e vi concede un ballo. «Tornate alla prossima festa, capitano.»", "ok": true}
	return {"say": "Vi ascolta per cortesia, ma il suo sguardo va altrove.", "ok": false}

static func propose(c: Campaign) -> String:
	if int(c.court.get("prog", 0)) < 3:
		return "Non è ancora il momento."
	if c.renown < 60:
		return "La famiglia vuole un capitano più famoso."
	c.spouse = str(c.court["lady"])
	var f: String = c.court["f"]
	c.rep[f] = int(c.rep.get(f, 0)) + 20
	c.gold += 600
	c.court = {}
	c._note("Nozze! %s diventa la vostra sposa, con una dote di 600 fiorini.", [c.spouse])
	return ""

# ---------------------------------------------------------------- crime
static func add_crime(c: Campaign, f: String, n: int) -> void:
	c.crime[f] = int(c.crime.get(f, 0)) + n

static func wanted(c: Campaign, f: String) -> bool:
	return int(c.crime.get(f, 0)) >= 40

static func bounty(c: Campaign, f: String) -> int:
	return int(c.crime.get(f, 0)) * 10

static func pay_bounty(c: Campaign, f: String) -> String:
	var b := bounty(c, f)
	if c.gold < b:
		return "Oro insufficiente."
	c.gold -= b
	c.crime[f] = 0
	return ""

# ---------------------------------------------------------------- daily
static func new_day(c: Campaign) -> void:
	fief_day(c)
	for f in c.crime.keys():
		c.crime[f] = maxi(0, int(c.crime[f]) - 1)
	if c.day() % 10 == 0 or c.feast.is_empty() or c.day() > int(c.feast.get("until", 0)) + 6:
		if c.day() % 10 == 0:
			new_feast(c)
	# lords at war raid the villages of their enemies
	var villages := c.sites.filter(func(s): return s["kind"] == "villaggio")
	var here := c.home_land()
	for p in c.parties:
		if p["kind"] != "lord" or p.get("gone", false):
			continue
		var px := float(p["x"])
		for s in villages:
			if absf(float(s["x"]) - px) > 18.0 or c.day() - int(s["used"]) < 8:
				continue
			if Vector2(s["x"], s["y"]).distance_to(Vector2(p["x"], p["y"])) > 18.0:
				continue
			var owner := Cronache.nearest_realm(c, s["x"], s["y"])
			if c.at_war(p["f"], owner) and c.rng.randf() < 0.25:
				s["used"] = c.day()
				for t in c.towns:
					if t["f"] == owner:
						t["prosper"] = maxf(0.5, float(t.get("prosper", 1.0)) - 0.04)
				if p.get("land", 0) == here:
					c._note("%s saccheggia %s.", [p["name"], s["name"]])
				break
	# brigand lairs breed bands
	if c.day() % 5 == 0:
		for s in c.sites:
			var land := Mappa.land_at(c, Vector2(s["x"], s["y"])) if s.get("lair", false) else -1
			if land >= 0 and c.parties.filter(func(p): return p["kind"] == "bandit" and p.get("land", 0) == land).size() < 18:
				var q := c._land_near(s["x"], s["y"], 15.0)
				var b := c._party("bandit", "bandits", "Briganti", q.x, q.y, [{"type": "bandits", "men": c.rng.randi_range(6, 12), "xp": 0}, {"type": "brigands", "men": c.rng.randi_range(3, 7), "xp": 0}], false, 0)
				b["goal"] = "roam"

static func init(c: Campaign) -> void:
	var ruins := c.sites.filter(func(s): return s["kind"] == "rovina")
	for k in mini(2, ruins.size()):
		ruins[k]["lair"] = true
		ruins[k]["name"] = "Covo di " + str(ruins[k]["name"])

## assault on a lair: a big band defends it
static func lair_fight(c: Campaign, sid: int) -> int:
	var s: Dictionary = c.sites[sid]
	var b := c._party("bandit", "bandits", "Briganti del covo", s["x"] + 1.5, s["y"] + 1.5, [{"type": "bandits", "men": 18, "xp": 2}, {"type": "brigands", "men": 9, "xp": 1}, {"type": "swords", "men": 6, "xp": 1}], true, 1)
	b["lair"] = sid
	return int(b["id"])
