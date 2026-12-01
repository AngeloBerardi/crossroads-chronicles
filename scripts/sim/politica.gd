class_name Politica
extends RefCounted
## Realm politics: influence, laws voted by the lords, armies gathered with influence,
## and the clan's rank. Pure and static; state in Campaign.influence, .policies, .army.

const POLICIES := {
	"leva": {"name": "Leva feudale", "desc": "Le guarnigioni crescono più svelte; i borghi sono meno contenti.", "like": ["ambizioso", "crudele"]},
	"mercato": {"name": "Tasse di mercato", "desc": "Rendite dei feudi +15%, lealtà in calo.", "like": ["avido"]},
	"borghi": {"name": "Diritti dei borghi", "desc": "Lealtà in crescita, rendite -5%.", "like": ["onorevole", "prudente"]},
	"pedaggi": {"name": "Pedaggi sulle strade", "desc": "Le carovane rendono di più; i mercanti si lamentano.", "like": ["avido"]},
	"consiglio": {"name": "Consiglio dei signori", "desc": "I signori guadagnano influenza ogni giorno.", "like": ["prudente", "onorevole"]},
	"corvee": {"name": "Corvée", "desc": "Gli edifici costano il 20% in meno, lealtà in calo.", "like": ["ambizioso"]},
	"bandi": {"name": "Bandi contro i briganti", "desc": "Meno briganti sulle terre del regno.", "like": ["onorevole", "crudele"]},
	"soldo": {"name": "Soldo della corona", "desc": "Le condotte pagano il 20% in più.", "like": ["ambizioso", "avido"]},
	"giustizia": {"name": "Giustizia del re", "desc": "Le taglie si dimenticano prima.", "like": ["onorevole"]},
	"milizie": {"name": "Milizie cittadine", "desc": "Le città si difendono meglio negli assedi.", "like": ["prudente"]},
}
const CLAN_TIERS := [0, 50, 150, 350, 900, 2000, 4000]

static func ensure(c: Campaign) -> void:
	if not c.policies.is_empty():
		return
	var ids := POLICIES.keys()
	for f in DB.REALMS + ["player"]:
		var r := RandomNumberGenerator.new()
		r.seed = c.seed + hash(f)
		var mine: Array = []
		for k in 3:
			var p: String = ids[r.randi_range(0, ids.size() - 1)]
			if not mine.has(p) and f != "player":
				mine.append(p)
		c.policies[f] = mine

static func has(c: Campaign, f: String, p: String) -> bool:
	return c.policies.get(f, []).has(p)

static func my_realm(c: Campaign) -> String:
	if c.vassal_of != "":
		return c.vassal_of
	if c.towns.filter(func(t): return t["f"] == "player").size() > 0:
		return "player"
	return ""

static func clan_tier(c: Campaign) -> int:
	var t := 0
	for k in CLAN_TIERS.size():
		if c.renown >= CLAN_TIERS[k]:
			t = k
	return t

static func next_tier_renown(c: Campaign) -> int:
	var t := clan_tier(c)
	return CLAN_TIERS[mini(t + 1, CLAN_TIERS.size() - 1)]

## daily influence: vassals and rulers earn by fiefs, rank and council
static func daily(c: Campaign) -> void:
	var f := my_realm(c)
	if f == "":
		return
	var fiefs := c.towns.filter(func(t): return t["f"] == "player").size()
	var gain := 0.4 + fiefs * 0.6 + clan_tier(c) * 0.3
	if has(c, f, "consiglio"):
		gain += 1.0
	gain *= 1.0 + Eroe.fx(c, "influence")
	c.influence_f += gain
	while c.influence_f >= 1.0:
		c.influence += 1
		c.influence_f -= 1.0
	# armies cost cohesion every day
	if not c.army.is_empty():
		c.army["cohesion"] = int(c.army["cohesion"]) - 4
		if int(c.army["cohesion"]) <= 0:
			disband(c)
			c._note("L'esercito si scioglie: i signori tornano alle loro terre.")

static func vote_support(c: Campaign, f: String, p: String, enact: bool) -> float:
	if f == "player":
		return 1.0
	var yes := 0.0
	var tot := 0.0
	var like: Array = POLICIES[p]["like"]
	for k in c.lords:
		var parts: PackedStringArray = str(k).split("|")
		if parts.size() < 2 or parts[1] != f:
			continue
		var L: Dictionary = c.lords[k]
		var w := 1.0
		var pro: bool = L["trait"] in like
		var v := 0.5 + (0.25 if pro else -0.1) + int(L["rel"]) * 0.01
		if not enact:
			v = 1.0 - v
		yes += clampf(v, 0.0, 1.0) * w
		tot += w
	# lords you never met vote by their own lights
	yes += 3.0 * (0.55 if enact else 0.45)
	tot += 3.0
	return yes / tot

static func propose_cost(c: Campaign) -> int:
	return 60 + clan_tier(c) * 10

static func propose(c: Campaign, p: String) -> String:
	var f := my_realm(c)
	if f == "":
		return "Dovete giurare fedeltà a un regno, o avere feudi vostri."
	var cost := propose_cost(c)
	if c.influence < cost:
		return "Influenza insufficiente."
	c.influence -= cost
	var enact := not has(c, f, p)
	var sup := vote_support(c, f, p, enact)
	if c.rng.randf() < sup:
		if enact:
			c.policies[f].append(p)
		else:
			c.policies[f].erase(p)
		c._note("Il consiglio approva: %s %s.", [POLICIES[p]["name"], "entra in vigore" if enact else "è abolita"])
		Eroe.practice(c, "fascino", 10.0)
		return "Il consiglio vota con voi."
	c._note("Il consiglio respinge la proposta su %s.", [POLICIES[p]["name"]])
	return "Il consiglio vi vota contro."

## gather the lords of your realm near you into an army that follows you
static func army_cost(c: Campaign, p: Dictionary) -> int:
	var d := Vector2(p["x"], p["y"]).distance_to(Vector2(c.me()["x"], c.me()["y"]))
	return 10 + int(d / 15.0) + int(c.men(p) / 30.0)

static func army_candidates(c: Campaign) -> Array:
	var f := my_realm(c)
	if f == "":
		return []
	var a: Array = []
	for p in c.parties:
		if p["kind"] == "lord" and p["f"] == f and not p.get("king", false) and not p.get("follow", false) and not p.get("gone", false):
			a.append(p)
	a.sort_custom(func(x, y): return army_cost(c, x) < army_cost(c, y))
	return a.slice(0, 8)

static func call_lord(c: Campaign, pid: int) -> String:
	var p := c.party_by_id(pid)
	if p.is_empty():
		return "Non si trova."
	var cost := army_cost(c, p)
	if c.influence < cost:
		return "Influenza insufficiente."
	c.influence -= cost
	p["follow"] = true
	if c.army.is_empty():
		c.army = {"lords": [], "cohesion": 100}
	c.army["lords"].append(pid)
	c._note("%s risponde alla chiamata e si unisce all'esercito.", [p["name"]])
	return ""

static func boost_cohesion(c: Campaign) -> String:
	if c.army.is_empty() or c.influence < 20:
		return "Influenza insufficiente."
	c.influence -= 20
	c.army["cohesion"] = mini(100, int(c.army["cohesion"]) + 30)
	return ""

static func disband(c: Campaign) -> void:
	for pid in c.army.get("lords", []):
		var p := c.party_by_id(int(pid))
		if not p.is_empty():
			p.erase("follow")
			p["goal"] = "patrol"
	c.army = {}

static func army_men(c: Campaign) -> int:
	var n := 0
	for pid in c.army.get("lords", []):
		var p := c.party_by_id(int(pid))
		if not p.is_empty():
			n += c.men(p)
	return n

## rough daily accounts of the clan, for the clan screen
static func accounts(c: Campaign) -> Array:
	var rows: Array = []
	var wages := 0
	for r in c.me()["regs"]:
		wages += int(ceil(DB.unit(r["type"])["upkeep"] * float(r["men"]) / 10.0))
	wages = int(wages * Cronache.upkeep_mult(c) * (1.0 - Eroe.fx(c, "wage")))
	rows.append(["Paga dei reparti", -wages])
	var cw := 0
	for id in c.companions:
		cw += int(Cronache.companion(id).get("wage", 0))
	if cw > 0:
		rows.append(["Paga dei compagni", -cw])
	var rent := 0
	for t in c.towns:
		if t["f"] == "player":
			rent += Regno.rent(c, t)
	if rent > 0:
		rows.append(["Rendite dei feudi", rent])
	var ws := 0
	for w in c.workshops:
		ws += Mondo.workshop_income(c.towns[int(w["town"])], w["good"])
	if ws > 0:
		rows.append(["Botteghe", int(ws * (1.0 + Eroe.fx(c, "workshop")))])
	if not c.contract.is_empty():
		rows.append(["Condotta", int(c.contract["pay"])])
	return rows
