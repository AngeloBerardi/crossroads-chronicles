class_name Mondo
extends RefCounted
## The living world, in the spirit of the great sandbox games of lords and mercenaries:
## caravans and villagers on the roads that move prices, lords with character and memory who talk,
## demand, bargain and swear fealty; prisoners and ransoms; troop promotions; quests from towns and
## lords; workshops; realms that gather their lords for war, swallow each other and fall.
## Pure rules on a Campaign. Texts are Italian keys (the view translates).

const TRAITS := ["onorevole", "avido", "crudele", "prudente", "ambizioso"]
const TRAIT_TXT := {"onorevole": "Uomo d'onore", "avido": "Avido di fiorini", "crudele": "Spietato", "prudente": "Prudente", "ambizioso": "Ambizioso"}

# promotion paths: type -> [next types], cost per man
const UPGRADE := {
	"militia": ["spears", "swords"], "spears": ["pikes", "halberds"], "swords": ["halberds"],
	"archers": ["xbows"], "lightcav": ["knights"], "bandits": ["swords"], "brigands": ["archers"],
}
const XP_TO_PROMOTE := 3

# ---------------------------------------------------------------- setup
static func init(c: Campaign) -> void:
	c.lords = {}
	for p in c.parties:
		if p["kind"] == "lord":
			meet(c, p)
	for k in 16:
		spawn_caravan(c)
	for k in 14:
		spawn_villagers(c)

## every lord gets a character and a standing with you, remembered by name
static func meet(c: Campaign, p: Dictionary) -> Dictionary:
	var h := Nobili.hero_of(c, p) if not c.heroes.is_empty() else {}
	if not h.is_empty():
		return h
	var n: String = p["name"] + "|" + str(p["f"])
	if not c.lords.has(n):
		c.lords[n] = {"trait": TRAITS[c.rng.randi_range(0, TRAITS.size() - 1)], "rel": c.rng.randi_range(-5, 5), "met": false}
		c.lords[n]["rel"] = int(c.lords[n]["rel"]) + Eroe.lord_liking(c, c.lords[n]["trait"])
	return c.lords[n]

static func lord_key(p: Dictionary) -> String:
	if p.has("hero"):
		return "h%d" % int(p["hero"])
	return p["name"] + "|" + str(p["f"])

# ---------------------------------------------------------------- roads
static func spawn_caravan(c: Campaign) -> void:
	# the roads you travel are the busy ones: most caravans set out on your own land
	var realms := c.realms_of(c.home_land()) if c.rng.randf() < 0.75 else c._realms()
	if realms.is_empty():
		realms = c._realms()
	var f: String = realms[c.rng.randi_range(0, realms.size() - 1)]
	var own := c.towns.filter(func(t): return t["f"] == f)
	if own.size() < 1:
		return
	var a: Dictionary = own[c.rng.randi_range(0, own.size() - 1)]
	# on a large map merchants go to towns within a few days' march, and by preference where their goods are wanted
	var dests := c.towns.filter(func(t): return t["id"] != a["id"] and t.get("land", 0) == a.get("land", 0) and not c.at_war(f, t["f"]) and t.get("kind", "town") == "town" \
		and Vector2(t["x"], t["y"]).distance_to(Vector2(a["x"], a["y"])) < 480.0)
	if dests.is_empty():
		return
	var b: Dictionary = dests[c.rng.randi_range(0, dests.size() - 1)]
	var goods := Cronache.GOODS.keys()
	var g: String = goods[c.rng.randi_range(0, goods.size() - 1)]
	# a caravan carries what is cheap at home, best of all what the other town lacks
	var spec: Array = a.get("spec", [])
	for d in dests:
		var wants: Array = d.get("want", [])
		for sg in spec:
			if wants.has(sg) and c.rng.randf() < 0.6:
				b = d
				g = sg
				break
	if not spec.has(g) and a.has("prices"):
		var best := 1e9
		for gg in goods:
			var ratio := float(a["prices"].get(gg, 10)) / float(Cronache.GOODS[gg]["base"])
			if ratio < best and c.rng.randf() < 0.7:
				best = ratio
				g = gg
	# the goods leave the home market
	if a.has("stock"):
		a["stock"][g] = maxf(0.0, float(a["stock"].get(g, 0.0)) - 10.0)
	var cv := c._party("caravan", f, "Carovana", a["x"] + 3.0, a["y"] + 3.0, [{"type": "spears", "men": c.rng.randi_range(5, 10), "xp": 1}, {"type": "lightcav", "men": 3, "xp": 0}], false, 0)
	cv["goal"] = "trade"
	cv["goal_id"] = int(b["id"])
	cv["good"] = g
	cv["tx"] = float(b["x"]) + 3.0
	cv["ty"] = float(b["y"]) + 3.0

static func spawn_villagers(c: Campaign) -> void:
	var li := c.home_land()
	var near := c.rng.randf() < 0.8
	var vill := c.sites.filter(func(s): return s["kind"] == "villaggio" and (not near or c.towns[int(s.get("town", 0))].get("land", 0) == li))
	if vill.is_empty():
		return
	var s: Dictionary = vill[c.rng.randi_range(0, vill.size() - 1)]
	var best: Dictionary = c.towns[int(s.get("town", 0))]
	var f: String = best["f"] if best["f"] != "player" else "player"
	var vp := c._party("villagers", f, "Contadini", s["x"], s["y"], [{"type": "recruit", "men": c.rng.randi_range(4, 9), "xp": 0}], false, 0)
	vp["goal"] = "market"
	vp["goal_id"] = int(best["id"])
	vp["good"] = "grano"
	vp["tx"] = float(best["x"]) + 2.0
	vp["ty"] = float(best["y"]) + 2.0

## caravans and villagers arriving at their town: prices fall for what they bring, the town grows
static func arrivals(c: Campaign) -> void:
	for p in c.parties:
		if p.get("gone", false) or not (p["kind"] == "caravan" or p["kind"] == "villagers"):
			continue
		if Vector2(p["x"], p["y"]).distance_to(Vector2(p["tx"], p["ty"])) < 1.5:
			var t: Dictionary = c.towns[int(p["goal_id"])]
			var g: String = p.get("good", "grano")
			if t.has("stock"):
				t["stock"][g] = float(t["stock"].get(g, 0.0)) + (14.0 if p["kind"] == "caravan" else 8.0)
				t["prices"][g] = Borghi.price(t, g)
				t["pro"] = minf(10000.0, float(t.get("pro", 3000)) + 6.0)
			t["prosper"] = minf(2.0, float(t.get("prosper", 1.0)) + 0.03)
			if p.get("escort", false):
				progress(c, "arrived", int(p["id"]))
			if p.get("own", false):
				var had := int(p.get("qty", 0))
				var prof := Commercio.caravan_profit(c, p, t)
				c.gold = maxi(0, c.gold + prof)
				if prof > 0:
					Ambizioni.count(c, "caravan_gain", prof)
				if had > 0 and prof > 0:
					c._note("La carovana della compagnia vende %s a %s: %d fiorini di guadagno.", [Borghi.GOOD_NAME.get(g, g).to_lower(), t["name"], prof])
				elif had > 0:
					c._note("La carovana della compagnia svende %s a %s: il mercato è cambiato.", [Borghi.GOOD_NAME.get(g, g).to_lower(), t["name"]])
				Regno.next_leg(c, p)
				continue
			p["gone"] = true

## goods that never arrive make prices climb where they were expected
static func lost_on_road(c: Campaign, p: Dictionary) -> void:
	if p["kind"] != "caravan" and p["kind"] != "villagers":
		return
	if p.get("own", false):
		c._note("La vostra carovana è stata assalita: carico e capitale sono perduti.")
	var tid := int(p.get("goal_id", -1))
	if tid < 0 or tid >= c.towns.size():
		return
	var t: Dictionary = c.towns[tid]
	var g: String = p.get("good", "grano")
	if t.has("stock") and t["prices"].has(g):
		t["stock"][g] = float(t["stock"].get(g, 0.0)) * 0.8
		t["prices"][g] = Borghi.price(t, g)
	t["prosper"] = maxf(0.5, float(t.get("prosper", 1.0)) - 0.05)

static func new_day(c: Campaign) -> void:
	# a trip lasts a day or two: each morning many set out again, or the roads fall empty
	var cv := c.parties.filter(func(p): return p["kind"] == "caravan" and p.get("land", 0) == c.home_land()).size()
	for k in mini(10, 22 - cv):
		if c.rng.randf() < 0.85:
			spawn_caravan(c)
	var vl := c.parties.filter(func(p): return p["kind"] == "villagers" and p.get("land", 0) == c.home_land()).size()
	for k in mini(8, 18 - vl):
		if c.rng.randf() < 0.8:
			spawn_villagers(c)
	# workshops pay out
	Borghi.workshop_day(c)
	# quests run out
	for q in c.quests:
		if c.day() > int(q["until"]) and not q.get("done", false):
			q["failed"] = true
			c._note("Incarico fallito: %s.", [q["title"]])
			var tt: Dictionary = c.towns[int(q["town"])]
			c.rep[tt["f"]] = c.rep.get(tt["f"], 0) - 3
	c.quests = c.quests.filter(func(q): return not q.get("failed", false) and not q.get("done", false))
	# realms: a marshal calls the lords to one target each week
	if c.day() % 7 == 0:
		for f in c._realms():
			var enemy_towns := c.towns.filter(func(t): return c.at_war(f, t["f"]) and t["f"] != f)
			if enemy_towns.is_empty():
				c.targets.erase(f)
				continue
			var mine := c.towns.filter(func(t): return t["f"] == f)
			if mine.is_empty():
				continue
			var home := Vector2(mine[0]["x"], mine[0]["y"])
			enemy_towns.sort_custom(func(a, b): return Vector2(a["x"], a["y"]).distance_to(home) < Vector2(b["x"], b["y"]).distance_to(home))
			c.targets[f] = int(enemy_towns[0]["id"])
	# a realm without towns is gone; its lords look for a new master
	for f in c._realms():
		if c.towns.filter(func(t): return t["f"] == f).is_empty() and not c.fallen.has(f):
			c.fallen.append(f)
			c._note("%s non ha più città: il regno è caduto.", [DB.FACTIONS[f]["name"]])
			for p in c.parties:
				if p["f"] == f and p["kind"] == "lord":
					var heirs := c._realms().filter(func(g): return not c.fallen.has(g))
					if not heirs.is_empty():
						p["f"] = heirs[c.rng.randi_range(0, heirs.size() - 1)]
	# lords grow their armies at home in peace, as far as their lands can feed them;
	# a realm down to its last towns raises men in a hurry
	var held := {}
	for t in c.towns:
		held[t["f"]] = int(held.get(t["f"], 0)) + 1
	for p in c.parties:
		var cap := 70 + mini(50, c.day() / 4) + (40 if p.get("king", false) else 0)
		var urge := 0.3 if int(held.get(p["f"], 0)) <= 4 else 0.15
		if p["kind"] == "lord" and c.men(p) < cap and c.rng.randf() < urge:
			p["regs"].append(Schiere.squad(str(p["f"]), str(p.get("doctrine", "martello")), c.rng.randi_range(0, 5), c.rng, 0.7))

# ---------------------------------------------------------------- talking
## options the player can say to a party (key, text)
static func talk_options(c: Campaign, p: Dictionary) -> Array:
	var o: Array = []
	var hostile := c.at_war("player", p["f"])
	match p["kind"]:
		"lord":
			var L := meet(c, p)
			if hostile:
				o.append(["arrenditi", "Arrendetevi, e avrete salva la vita."])
				o.append(["tregua", "Lasciateci passare: pagheremo il disturbo."])
			else:
				o.append(["lavoro", "Avete un incarico per una compagnia fidata?"])
				o.append(["notizie", "Che notizie dal regno?"])
				if not c.vassal_of.is_empty():
					pass
				elif c.renown >= 30 and int(L["rel"]) >= 5 and not c.hostile_to_player(p["f"]):
					o.append(["fedelta", "Voglio giurare fedeltà al vostro sovrano."])
				if Regno.can_recruit_lord(c, p):
					o.append(["regno", "Lasciate il vostro sovrano. Nella mia signoria avrete terre e onore."])
				o.append(["sfida", "Si dice che siate un codardo. Scendete in campo e provate il contrario."])
			o.append(["congedo", "Vi lascio alle vostre faccende."])
		"bandit":
			o.append(["minaccia", "Gettate le armi o vi impiccheremo tutti."])
			if c.renown >= 15:
				o.append(["arruola", "Ci serve gente svelta di mano. Unitevi alla compagnia."])
			o.append(["congedo", "Andate per la vostra strada."])
		"caravan", "villagers":
			o.append(["commercia", "Cosa portate? Compriamo a buon prezzo."])
			o.append(["notizie", "Che si dice lungo la strada?"])
			o.append(["razzia", "Consegnate il carico, e nessuno si farà male."])
			o.append(["congedo", "Buon viaggio."])
		_:
			o.append(["congedo", "Addio."])
	return o

## the party's first words
static func greeting(c: Campaign, p: Dictionary) -> String:
	match p["kind"]:
		"lord":
			var L := meet(c, p)
			var first: bool = not L["met"]
			L["met"] = true
			if c.at_war("player", p["f"]):
				return "Siete sulle terre del mio signore, mercenario. Avete un minuto per spiegarvi." if L["trait"] != "crudele" else "Altri mercenari da appendere ai rami. Parlate in fretta."
			if first:
				return "Non vi conosco, capitano. Ma la vostra compagnia ha l'aria di chi sa combattere."
			return "Ancora voi, capitano. Che vi porta da queste parti?" if int(L["rel"]) >= 0 else "Voi. Spero abbiate un buon motivo per fermarmi."
		"bandit":
			return "La borsa o la vita, forestieri! Il pedaggio di questa strada lo decidiamo noi."
		"caravan":
			return "Siamo mercanti pacifici, capitano. Le nostre lance difendono solo il carico."
		"villagers":
			return "Portiamo il grano al mercato, signore. Non abbiamo niente che valga la pena."
	return "..."

## result: {"say": reply, "battle": bool, "end": bool, "trade": bool}
static func talk(c: Campaign, p: Dictionary, key: String) -> Dictionary:
	Eroe.practice(c, "fascino", 1.5)
	var ratio := c.power(c.me()) / maxf(1.0, c.power(p))
	match key:
		"congedo":
			return {"say": "Andate con Dio.", "end": true}
		"arrenditi":
			var L := meet(c, p)
			var need := (1.6 if L["trait"] == "prudente" else (2.6 if L["trait"] == "onorevole" else 2.0)) - 0.12 * Eroe.old_level(c, "carisma")
			if ratio >= need:
				# he yields: his men scatter, you take prisoners and a ransom
				var n := int(c.men(p) * 0.4)
				add_prisoners(c, p["regs"], 0.4)
				c.gold += 200
				L["rel"] = int(L["rel"]) - 10
				c.renown += 6
				p["gone"] = true
				c._note("%s si arrende senza combattere: %d prigionieri e un riscatto.", [p["name"], n])
				return {"say": "Maledetti... Va bene. Teniamo la pelle, voi tenete l'oro.", "end": true}
			return {"say": "Arrendermi? A una banda di prezzolati? Alle armi!", "battle": true}
		"tregua":
			var L := meet(c, p)
			var price := int((80 + int(c.power(c.me()) / 60.0)) * (1.0 - 0.07 * Eroe.old_level(c, "carisma")))
			if L["trait"] == "avido" and c.gold >= price:
				c.gold -= price
				return {"say": "L'oro parla meglio di voi. Passate, e in fretta.", "end": true, "flee": true}
			if L["trait"] == "crudele" or ratio < 0.6:
				return {"say": "Il vostro oro sarà mio comunque, dopo la battaglia.", "battle": true}
			if c.gold >= price:
				c.gold -= price
				return {"say": "Prendo il vostro denaro. Non fatevi rivedere.", "end": true, "flee": true}
			return {"say": "Non avete abbastanza per comprare la mia pazienza.", "battle": true}
		"lavoro":
			var q := new_lord_quest(c, p)
			if q.is_empty():
				return {"say": "Per ora non mi serve nulla. Tornate più avanti."}
			return {"say": q["pitch"]}
		"notizie":
			return {"say": rumour(c)}
		"fedelta":
			var L := meet(c, p)
			c.vassal_of = str(p["f"])
			if not c.allies.has(p["f"]):
				c.allies.append(p["f"])
			c.rep[p["f"]] = int(c.rep.get(p["f"], 0)) + 15
			L["rel"] = int(L["rel"]) + 10
			c.contract = {}
			c._note("Giurate fedeltà a %s: ora siete un vassallo, con una rendita di 60 fiorini al giorno.", [DB.FACTIONS[p["f"]]["name"]])
			return {"say": "Inginocchiatevi, capitano. Da oggi la vostra spada serve il regno, e il regno non dimentica i suoi.", "end": true}
		"regno":
			var err := Regno.recruit_lord(c, p)
			if err != "":
				return {"say": err}
			return {"say": "Il mio vecchio signore non mi ha mai dato ciò che merito. Sono vostro, capitano.", "end": true}
		"sfida":
			var L := meet(c, p)
			L["rel"] = int(L["rel"]) - 15
			if L["trait"] == "prudente":
				c.renown += 2
				return {"say": "Le provocazioni non mi smuovono. Ma me ne ricorderò.", "end": true}
			return {"say": "Lo avete voluto. Preparate i vostri uomini!", "battle": true, "war": true}
		"minaccia":
			if ratio >= 2.5:
				add_prisoners(c, p["regs"], 0.6)
				p["gone"] = true
				c.renown += 2
				return {"say": "Pietà! Ci arrendiamo, ci arrendiamo!", "end": true}
			return {"say": "Siete in troppo pochi per fare la voce grossa!", "battle": true}
		"arruola":
			if ratio >= 1.5 and Truppe.room(c) > 0:
				var n := c.men(p)
				Truppe.add(c, "bandits", n)
				p["gone"] = true
				return {"say": "Paga sicura e bottino? Ci stiamo, capitano!", "end": true}
			return {"say": "Seguire voi? Ci guadagniamo di più con le nostre mani.", "battle": true}
		"commercia":
			return {"say": "Guardate pure la merce, ma non fateci perdere tempo.", "trade": true}
		"razzia":
			var f: String = p["f"]
			c.rep[f] = int(c.rep.get(f, 0)) - 15
			Regno.add_crime(c, f, 25)
			if ratio >= 3.0:
				var loot := 150 + c.rng.randi_range(0, 150)
				c.gold += loot
				c.cargo[p.get("good", "grano")] = int(c.cargo.get(p.get("good", "grano"), 0)) + 5
				lost_on_road(c, p)
				p["gone"] = true
				c._note("Avete depredato una carovana: %d fiorini, e il regno se ne ricorderà.", [loot])
				return {"say": "Prendete tutto, ma lasciateci andare!", "end": true}
			return {"say": "Lance in resta, ragazzi! Difendete il carico!", "battle": true, "war": true}
	return {"say": "..."}

static func rumour(c: Campaign) -> String:
	var r := c.rng.randi_range(0, 3)
	match r:
		0:
			for t in c.towns:
				if int(t.get("tourney", 0)) >= c.day():
					return "A %s si prepara un torneo. Dicono che il premio sia ricco." % t["name"]
		1:
			for k in c.wars:
				if c.wars[k]:
					var ab: PackedStringArray = k.split("|")
					return "%s e %s sono in guerra. Chi vende spade fa affari d'oro." % [DB.FACTIONS[ab[0]]["name"], DB.FACTIONS[ab[1]]["name"]]
		2:
			var best := ""
			var bp := 0
			for t in c.towns:
				if t.has("prices") and int(t["prices"].get("spezie", 0)) > bp:
					bp = int(t["prices"]["spezie"])
					best = t["name"]
			if best != "":
				return "A %s pagano le spezie a peso d'oro." % best
	var b := c.parties.filter(func(p): return p["kind"] == "bandit")
	if not b.is_empty():
		return "Briganti battono le strade: %d bande, a sentire i mercanti." % b.size()
	return "Le strade sono tranquille, per una volta."

# ---------------------------------------------------------------- prisoners and ransoms
static func add_prisoners(c: Campaign, regs: Array, frac: float) -> void:
	for r in regs:
		var n := int(float(r["men"]) * frac)
		if n > 0:
			c.prisoners[r["type"]] = int(c.prisoners.get(r["type"], 0)) + n

static func prisoner_count(c: Campaign) -> int:
	var n := 0
	for k in c.prisoners:
		n += int(c.prisoners[k])
	return n

static func ransom_value(c: Campaign) -> int:
	var v := 0
	for k in c.prisoners:
		v += int(float(DB.unit(k)["cost"]) * 0.06 * int(c.prisoners[k])) + 2 * int(c.prisoners[k])
	return int(v * (1.0 + 0.05 * Eroe.old_level(c, "commercio") + Eroe.fx(c, "ransom")))

static func sell_prisoners(c: Campaign) -> int:
	var v := ransom_value(c)
	c.gold += v
	Eroe.practice(c, "furfanteria", 4.0 + v / 60.0)
	c.prisoners = {}
	return v

## prisoners who change sides: the best group becomes a platoon (low morale, no experience)
static func recruit_prisoners(c: Campaign) -> String:
	if c.prisoners.is_empty():
		return "Non avete prigionieri."
	if Truppe.room(c) <= 0:
		return "La compagnia è al completo."
	var best := ""
	for k in c.prisoners:
		if best == "" or int(c.prisoners[k]) > int(c.prisoners[best]):
			best = k
	var n := int(int(c.prisoners[best]) * minf(1.0, 0.5 + 0.08 * Eroe.old_level(c, "carisma") + Eroe.fx(c, "turn")))
	c.prisoners.erase(best)
	if n < 1:
		return "Nessuno di loro vuole servirvi."
	Truppe.add(c, best if best != "guard" else "swords", n)
	Truppe.normalize(c)
	return ""

# ---------------------------------------------------------------- promotions
static func can_promote(r: Dictionary) -> bool:
	return UPGRADE.has(r["type"]) and int(r["xp"]) >= XP_TO_PROMOTE

static func promote_cost(r: Dictionary, to: String) -> int:
	return int(max(0.0, float(DB.unit(to)["cost"]) - float(DB.unit(r["type"])["cost"]) * 0.5) * float(r["men"]) / 10.0) + 20

static func promote(c: Campaign, idx: int, to: String) -> String:
	var r: Dictionary = c.me()["regs"][idx]
	if not can_promote(r) or not (to in UPGRADE[r["type"]]):
		return "Il reparto non è ancora pronto."
	var cost := promote_cost(r, to)
	if c.gold < cost:
		return "Oro insufficiente."
	c.gold -= cost
	r["type"] = to
	r["xp"] = 1
	c._note("Un reparto è promosso: ora sono %s.", ["unit_" + to])
	return ""

# ---------------------------------------------------------------- quests
static func town_quest(c: Campaign, tid: int) -> Dictionary:
	# one offer per town per week, decided by the day
	var t: Dictionary = c.towns[tid]
	for q in c.quests:
		if int(q["town"]) == tid:
			return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = c.seed * 31 + tid * 977 + int(c.day() / 7)
	var kind := rng.randi_range(0, 2)
	var others := c.towns.filter(func(o): return o["id"] != tid and o.get("land", 0) == t.get("land", 0) and not c.hostile_to_player(o["f"]))
	if kind == 0 and not others.is_empty():
		var d: Dictionary = others[rng.randi_range(0, others.size() - 1)]
		var goods := Cronache.GOODS.keys()
		var g: String = goods[rng.randi_range(0, goods.size() - 1)]
		return {"kind": "consegna", "town": tid, "dest": int(d["id"]), "good": g, "qty": 10, "reward": 220 + int(Vector2(t["x"], t["y"]).distance_to(Vector2(d["x"], d["y"]))),
			"days": 14, "title": "Porta 10 %s a %s" % [g, d["name"]]}
	if kind == 1:
		return {"kind": "briganti", "town": tid, "reward": 300, "days": 10, "title": "Sgomina i briganti vicino a %s" % t["name"]}
	return {"kind": "scorta", "town": tid, "dest": int(others[0]["id"]) if not others.is_empty() else tid, "reward": 260, "days": 12,
		"title": "Scorta un convoglio da %s a %s" % [t["name"], others[0]["name"] if not others.is_empty() else t["name"]]}

static func accept(c: Campaign, q: Dictionary) -> void:
	q["until"] = c.day() + int(q["days"])
	match q["kind"]:
		"briganti":
			var t: Dictionary = c.towns[int(q["town"])]
			var p := c._land_near(t["x"], t["y"], 30.0)
			var b := c._party("bandit", "bandits", "Briganti", p.x, p.y, [{"type": "bandits", "men": 14, "xp": 1}, {"type": "brigands", "men": 7, "xp": 1}], false, 1)
			b["goal"] = "roam"
			b["quest"] = true
			q["target"] = int(b["id"])
		"scorta":
			var t: Dictionary = c.towns[int(q["town"])]
			var d: Dictionary = c.towns[int(q["dest"])]
			var cv := c._party("caravan", t["f"], "Convoglio", t["x"] + 3.0, t["y"] + 3.0, [{"type": "militia", "men": 5, "xp": 0}], false, 0)
			cv["goal"] = "trade"
			cv["goal_id"] = int(d["id"])
			cv["good"] = "vino"
			cv["tx"] = float(d["x"]) + 3.0
			cv["ty"] = float(d["y"]) + 3.0
			cv["escort"] = true
			q["target"] = int(cv["id"])
	c.quests.append(q)
	c._note("Nuovo incarico: %s.", [q["title"]])

static func new_lord_quest(c: Campaign, p: Dictionary) -> Dictionary:
	for q in c.quests:
		if q.get("lord", "") == lord_key(p):
			return {"pitch": "Avete già un mio incarico. Portatelo a termine, prima."}
	var enemies: Array = []
	for o in c.parties:
		if o["kind"] == "lord" and c.at_war(p["f"], o["f"]) and o["f"] != "player":
			enemies.append(o)
	var home := c.towns.filter(func(t): return t["f"] == p["f"])
	if home.is_empty():
		return {}
	var q := {"kind": "briganti", "town": int(home[0]["id"]), "reward": 350, "days": 12, "lord": lord_key(p),
		"title": "Libera le terre di %s dai briganti" % p["name"], "pitch": "Briganti saccheggiano le mie terre. Sgominateli e sarete ben pagato."}
	if not enemies.is_empty() and c.rng.randf() < 0.5:
		var e: Dictionary = enemies[c.rng.randi_range(0, enemies.size() - 1)]
		q = {"kind": "sconfiggi", "town": int(home[0]["id"]), "reward": 600, "days": 20, "lord": lord_key(p), "target": int(e["id"]),
			"title": "Sconfiggi %s" % e["name"], "pitch": "%s mi ha offeso troppe volte. Portatemi la notizia della sua sconfitta." % e["name"]}
	accept(c, q)
	return q

## check quests after something happens (battle won against pid, entering a town)
static func progress(c: Campaign, event: String, arg: int) -> void:
	for q in c.quests:
		if q.get("done", false):
			continue
		var ok := false
		match q["kind"]:
			"briganti", "sconfiggi":
				ok = event == "won" and int(q.get("target", -9)) == arg
				if q["kind"] == "briganti" and event == "won" and not q.has("target"):
					ok = true
			"consegna":
				if event == "town" and arg == int(q["dest"]) and int(c.cargo.get(q["good"], 0)) >= int(q["qty"]):
					c.cargo[q["good"]] = int(c.cargo[q["good"]]) - int(q["qty"])
					ok = true
			"scorta":
				ok = event == "arrived" and arg == int(q.get("target", -9))
		if ok:
			q["done"] = true
			c.gold += int(q["reward"])
			c.gain_xp(60)
			Eroe.deed(c, "onore", 1)
			Eroe.practice(c, "fascino", 10.0)
			c.renown += 3
			var t: Dictionary = c.towns[int(q["town"])]
			c.rep[t["f"]] = c.rep.get(t["f"], 0) + 6
			if q.has("lord"):
				if c.lords.has(q["lord"]):
					c.lords[q["lord"]]["rel"] = int(c.lords[q["lord"]]["rel"]) + 12
			c._note("Incarico compiuto: %s. Ricompensa: %d fiorini.", [q["title"], int(q["reward"])])
			Ambizioni.count(c, "quests")

# ---------------------------------------------------------------- workshops
const WORKSHOP_COST := 900

static func workshop_income(t: Dictionary, g: String) -> int:
	var p: int = t["prices"].get(g, 20) if t.has("prices") else 20
	return int(12 + p * 0.6 * float(t.get("prosper", 1.0)))

static func workshop_mult(c: Campaign) -> float:
	return 1.0 + Eroe.fx(c, "workshop")

static func buy_workshop(c: Campaign, tid: int, g: String) -> String:
	for w in c.workshops:
		if int(w["town"]) == tid:
			return "Avete già una bottega in questa città."
	if c.gold < WORKSHOP_COST:
		return "Oro insufficiente."
	c.gold -= WORKSHOP_COST
	c.workshops.append({"town": tid, "good": g})
	c._note("Aprite una bottega di %s a %s.", [g, c.towns[tid]["name"]])
	return ""
