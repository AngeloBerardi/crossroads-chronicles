class_name Politica
extends RefCounted
## Realm politics: influence, laws voted by the lords, armies gathered with influence,
## and the clan's rank. Pure and static; state in Campaign.influence, .policies, .army.

const POLICIES := {
	"leva": {"name": "Leva feudale", "desc": "Le guarnigioni crescono più svelte; i borghi sono meno contenti.", "like": ["ambizioso", "crudele"]},
	"mercato": {"name": "Tasse di mercato", "desc": "Rendite dei feudi +15%, lealtà in calo.", "like": ["avido"]},
	"borghi": {"name": "Diritti dei borghi", "desc": "Lealtà in crescita, rendite -5%.", "like": ["onorevole", "prudente"]},
	"pedaggi": {"name": "Pedaggi sulle strade", "desc": "Più tasse sui commerci, la prosperità cala un poco.", "like": ["avido"]},
	"consiglio": {"name": "Consiglio dei signori", "desc": "I signori guadagnano influenza ogni giorno.", "like": ["prudente", "onorevole"]},
	"corvee": {"name": "Corvée", "desc": "I cantieri vanno il 20% più svelti, lealtà in calo.", "like": ["ambizioso"]},
	"bandi": {"name": "Bandi contro i briganti", "desc": "Meno briganti sulle terre del regno.", "like": ["onorevole", "crudele"]},
	"soldo": {"name": "Soldo della corona", "desc": "Le condotte pagano il 20% in più.", "like": ["ambizioso", "avido"]},
	"giustizia": {"name": "Giustizia del re", "desc": "Le taglie si dimenticano prima.", "like": ["onorevole"]},
	"milizie": {"name": "Milizie cittadine", "desc": "Più milizia nelle città; si difendono meglio negli assedi.", "like": ["prudente"]},
	"tassa_terra": {"name": "Tassa sulla terra", "desc": "Il sovrano riceve una parte delle rendite dei villaggi.", "like": ["avido"], "ruler": true},
	"monopoli": {"name": "Monopoli di Stato", "desc": "Il sovrano incassa dalle città; le botteghe rendono il 10% in meno.", "like": ["avido"], "ruler": true},
	"maesta": {"name": "Sacra maestà", "desc": "Il sovrano guadagna 3 influenza al giorno, gli altri clan ne perdono.", "like": ["ambizioso"], "ruler": true},
	"magistrati": {"name": "Magistrati", "desc": "Sicurezza in crescita nelle città; tasse -5%.", "like": ["onorevole", "prudente"]},
	"moneta": {"name": "Svilimento della moneta", "desc": "Il sovrano incassa 100 fiorini al giorno per città; lealtà in forte calo.", "like": ["avido", "crudele"], "ruler": true},
	"commissioni": {"name": "Commissioni regie", "desc": "Gli eserciti del sovrano costano meno influenza.", "like": ["ambizioso"], "ruler": true},
	"guardia_reale": {"name": "Guardia reale", "desc": "Il sovrano guida più reparti e guadagna influenza.", "like": ["ambizioso"], "ruler": true},
	"tassa_guerra": {"name": "Tassa di guerra", "desc": "Il sovrano incassa da tutti i feudi; le città perdono prosperità.", "like": ["avido", "crudele"], "ruler": true},
	"senato": {"name": "Senato", "desc": "I clan di rango 3 e oltre guadagnano influenza ogni giorno.", "like": ["prudente", "onorevole"]},
	"coronae": {"name": "Corone militari", "desc": "Le vittorie danno il 20% di influenza in più; paghe +10%.", "like": ["ambizioso"]},
	"feudi_ereditari": {"name": "Feudi ereditari", "desc": "Ogni feudo dà un poco di influenza al suo signore.", "like": ["prudente"]},
	"servitu": {"name": "Servitù della gleba", "desc": "I villaggi danno influenza ai loro signori; le città perdono milizia.", "like": ["crudele", "avido"]},
	"seguiti": {"name": "Seguiti nobiliari", "desc": "I capi dei clan maggiori guidano più reparti, ma pagano in influenza.", "like": ["ambizioso"]},
	"caccia": {"name": "Diritti di caccia", "desc": "Più cibo nei castelli e nelle città; lealtà in lieve calo.", "like": ["avido"]},
	"commons": {"name": "Consiglio dei comuni", "desc": "I notabili danno influenza ai signori del luogo; tasse -5%.", "like": ["onorevole"]},
	"liberta": {"name": "Carta delle libertà", "desc": "Più milizia e migliore; rendite -5%.", "like": ["onorevole", "prudente"]},
	"condono": {"name": "Remissione dei debiti", "desc": "Lealtà in forte crescita; produzione -5%.", "like": ["onorevole"]},
	"tribuni": {"name": "Tribuni del popolo", "desc": "Lealtà in crescita nelle città; tasse al sovrano -5%.", "like": ["onorevole"]},
	"pascoli": {"name": "Diritti di pascolo", "desc": "Lealtà in lieve crescita; villaggi meno produttivi.", "like": ["prudente"]},
	"giurie": {"name": "Giudizio dei pari", "desc": "Lealtà in crescita, sicurezza in calo, i clan perdono influenza.", "like": ["onorevole"]},
	"cantoni": {"name": "Cantoni", "desc": "Più milizia e reclute più frequenti; tasse -10%.", "like": ["prudente"]},
	"balivi": {"name": "Balivi", "desc": "Sicurezza in crescita; le città sicure danno influenza.", "like": ["onorevole", "prudente"]},
	"oratori": {"name": "Oratori della legge", "desc": "I capi clan con molto fascino guadagnano influenza, gli altri ne perdono.", "like": ["onorevole"]},
}
const CLAN_TIERS := [0, 50, 150, 350, 900, 2000, 4000]
const MERCENARY_RENOWN := 20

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
	var mine := c.towns.filter(func(t): return t["f"] == "player")
	var fiefs := mine.size()
	var tier := clan_tier(c)
	var ruler := f == "player"
	var gain := 0.4 + fiefs * 0.6 + tier * 0.3
	if has(c, f, "consiglio"):
		gain += 1.0
	if has(c, f, "senato") and tier >= 3:
		gain += 0.5
	if has(c, f, "maesta"):
		gain += 3.0 if ruler else -0.5
	if has(c, f, "guardia_reale"):
		gain += 1.0 if ruler else -0.2
	if has(c, f, "seguiti") and tier >= 4:
		gain -= 1.0
	if has(c, f, "giurie"):
		gain -= 1.0
	if has(c, f, "feudi_ereditari"):
		gain += fiefs * 0.1
	if has(c, f, "oratori"):
		gain += 1.0 if Eroe.sk(c, "fascino") >= 100 else -1.0
	if has(c, f, "servitu") or has(c, f, "commons"):
		for t in mine:
			var nv := c.sites.filter(func(s): return s["kind"] == "villaggio" and int(s.get("town", -1)) == int(t["id"])).size()
			gain += nv * 0.2 if has(c, f, "servitu") else 0.0
			gain += Borghi.notables_at(c, "t%d" % int(t["id"])).size() * 0.25 if has(c, f, "commons") else 0.0
	if has(c, f, "balivi"):
		for t in mine:
			if float(t.get("sec", 0)) > 60.0:
				gain += 0.3
	# the sovereign's purse
	if ruler:
		var towns_n := mine.filter(func(t): return t["kind"] == "town").size()
		if has(c, f, "moneta"):
			c.gold += 100 * towns_n
		if has(c, f, "tassa_guerra") or has(c, f, "tassa_terra") or has(c, f, "monopoli"):
			c.gold += 20 * fiefs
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
	for cl in Nobili.clans_of(c, f):
		var L: Dictionary = c.heroes[int(cl["leader"])] if int(cl["leader"]) >= 0 else {}
		if L.is_empty():
			continue
		var w := 1.0 + Nobili.clan_tier(cl) * 0.5
		var pro: bool = L["trait"] in like
		var v := 0.5 + (0.25 if pro else -0.1) + int(L["rel"]) * 0.01
		if POLICIES[p].get("ruler", false):
			v += 0.35 if cl.get("ruling", false) else -0.25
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
		ws += Borghi.workshop_income(c, c.towns[int(w["town"])], Borghi._ws_kind(str(w["good"])))
	if ws > 0:
		rows.append(["Botteghe", ws])
	var gw := 0
	for t in c.towns:
		if t["f"] == "player":
			gw += Borghi.garrison_wage(t)
	if gw > 0:
		rows.append(["Paga delle guarnigioni", -gw])
	if not c.contract.is_empty():
		rows.append(["Condotta", int(c.contract["pay"])])
	return rows

# ---------------------------------------------------------------- kingdom decisions
## The lords of a realm vote on war, peace, laws and who gets a conquered fief. When you belong to a realm
## you see its decisions and can spend influence to tip them. Votes close after three days.
static func decisions_of(c: Campaign, f: String) -> Array:
	return c.decisions.filter(func(d): return d["f"] == f)

static func _new_decision(c: Campaign, f: String, kind: String, target: String, opts: Array, title: String) -> Dictionary:
	for d in c.decisions:
		if d["f"] == f and d["kind"] == kind and d["target"] == target:
			return {}
	var d := {"id": c.next_id, "f": f, "kind": kind, "target": target, "opts": opts, "title": title, "until": c.day() + 3, "push": {}, "mine": ""}
	c.next_id += 1
	c.decisions.append(d)
	return d

## the clans' weight behind each option (0..1 share)
static func support(c: Campaign, d: Dictionary) -> Dictionary:
	var w := {}
	for o in d["opts"]:
		w[o] = 0.1
	for cl in Nobili.clans_of(c, d["f"]):
		if int(cl["leader"]) < 0:
			continue
		var L: Dictionary = c.heroes[int(cl["leader"])]
		var weight := 1.0 + Nobili.clan_tier(cl) * 0.5
		var best: String = d["opts"][0]
		var bv := -1e9
		for o in d["opts"]:
			var v := _opinion(c, d, o, cl, L)
			if v > bv:
				bv = v
				best = o
		w[best] = float(w[best]) + weight
	for o in d["push"]:
		w[o] = float(w.get(o, 0.0)) + float(d["push"][o]) / 25.0
	var tot := 0.0
	for o in w:
		tot += float(w[o])
	for o in w:
		w[o] = float(w[o]) / maxf(0.01, tot)
	return w

static func _opinion(c: Campaign, d: Dictionary, o: String, cl: Dictionary, L: Dictionary) -> float:
	var h := hash(str(d["id"]) + o + str(cl["id"])) % 100 / 100.0
	match d["kind"]:
		"guerra", "pace":
			var yes := o == "si"
			var pw := c.realm_power(d["f"]) / maxf(1.0, c.realm_power(d["target"]))
			var v := (pw - 1.0) if d["kind"] == "guerra" else (1.0 - pw) * 0.5 + c.wars_of(d["f"]) * 0.3
			if L["trait"] == "ambizioso" or L["trait"] == "crudele":
				v += 0.3 if d["kind"] == "guerra" else -0.3
			if L["trait"] == "prudente":
				v -= 0.3 if d["kind"] == "guerra" else -0.3
			return (v if yes else -v) + h * 0.4
		"feudo":
			# every clan wants the fief for itself; the others back the strongest or the one they like
			if o == str(cl["id"]):
				return 2.0 + h
			if o == "0":
				return int(L["rel"]) / 20.0 + h
			var oc: Dictionary = c.clans[int(o)]
			return Nobili.clan_tier(oc) * 0.3 - Nobili.fiefs_of_clan(c, int(o)).size() * 0.4 + h
		"legge":
			var like: Array = POLICIES[d["target"]]["like"]
			var v2 := 0.4 if L["trait"] in like else -0.2
			if POLICIES[d["target"]].get("ruler", false):
				v2 += 0.5 if cl.get("ruling", false) else -0.4
			if d["opts"][0] == "abolisci":
				v2 = -v2
			return (v2 if o == d["opts"][0] else -v2) + h * 0.3
	return h

static func push(c: Campaign, did: int, o: String, amount: int) -> String:
	for d in c.decisions:
		if int(d["id"]) == did:
			if c.influence < amount:
				return "Influenza insufficiente."
			c.influence -= amount
			d["push"][o] = int(d["push"].get(o, 0)) + amount
			d["mine"] = o
			Eroe.practice(c, "fascino", 3.0)
			return ""
	return "Decisione chiusa."

## a realm took a town: its clans vote for the new lord (straight to the conqueror if not your realm)
static func new_fief(c: Campaign, t: Dictionary, conqueror: Dictionary) -> void:
	var f: String = t["f"]
	var h := Nobili.hero_of(c, conqueror)
	if f != c.vassal_of or f == "":
		t["clan"] = int(h.get("clan", Nobili.ruling_clan(c, f).get("id", -1)))
		t["owner"] = Nobili.name_of(c, int(c.clans[int(t["clan"])]["leader"])) if int(t["clan"]) >= 0 else ""
		return
	var opts: Array = []
	if not h.is_empty():
		opts.append(str(h["clan"]))
	var cls := Nobili.clans_of(c, f)
	cls.sort_custom(func(a, b): return Nobili.fiefs_of_clan(c, int(a["id"])).size() < Nobili.fiefs_of_clan(c, int(b["id"])).size())
	for cl in cls:
		if opts.size() >= 3:
			break
		if not opts.has(str(cl["id"])):
			opts.append(str(cl["id"]))
	opts.append("0")
	_new_decision(c, f, "feudo", str(t["id"]), opts, "A chi va %s?" % t["name"])

## daily: realms where you sit in council propose and close decisions
static func decisions_day(c: Campaign) -> void:
	var f := c.vassal_of
	if f != "" and c.rng.randf() < 0.12:
		var roll := c.rng.randf()
		if roll < 0.35:
			var foes := DB.REALMS.filter(func(g): return g != f and not c.fallen.has(g) and not c.at_war(f, g) and c.neighbours(f, g))
			if not foes.is_empty():
				var g: String = foes[c.rng.randi_range(0, foes.size() - 1)]
				_new_decision(c, f, "guerra", g, ["si", "no"], "Dichiarare guerra a %s?" % DB.FACTIONS[g]["name"])
		elif roll < 0.6:
			var wars := DB.REALMS.filter(func(g): return g != f and c.at_war(f, g))
			if not wars.is_empty():
				var g2: String = wars[c.rng.randi_range(0, wars.size() - 1)]
				_new_decision(c, f, "pace", g2, ["si", "no"], "Fare pace con %s?" % DB.FACTIONS[g2]["name"])
		else:
			var ids := POLICIES.keys()
			var p: String = ids[c.rng.randi_range(0, ids.size() - 1)]
			var on := has(c, f, p)
			_new_decision(c, f, "legge", p, ["abolisci" if on else "approva", "lascia"], ("Abolire «%s»?" if on else "Approvare «%s»?") % POLICIES[p]["name"])
	for d in c.decisions.duplicate():
		if c.day() < int(d["until"]):
			continue
		var sup := support(c, d)
		var win: String = d["opts"][0]
		for o in sup:
			if float(sup[o]) > float(sup[win]):
				win = o
		_apply(c, d, win)
		c.decisions.erase(d)

static func _apply(c: Campaign, d: Dictionary, win: String) -> void:
	var f: String = d["f"]
	var fname: String = DB.FACTIONS.get(f, DB.FACTIONS["valdor"])["name"]
	if d["mine"] != "":
		if d["mine"] == win:
			c._note("Il consiglio di %s vota come voi.", [fname])
		else:
			c._note("Il consiglio di %s vota contro di voi.", [fname])
	match d["kind"]:
		"guerra":
			if win == "si":
				c.wars[c._wk(f, d["target"])] = true
				c.war_since[c._wk(f, d["target"])] = c.day()
				c._note("%s dichiara guerra a %s.", [fname, DB.FACTIONS[d["target"]]["name"]])
		"pace":
			if win == "si":
				c.wars[c._wk(f, d["target"])] = false
				c._note("Pace tra %s e %s.", [fname, DB.FACTIONS[d["target"]]["name"]])
		"legge":
			if win != "lascia":
				if win == "approva" and not has(c, f, d["target"]):
					c.policies[f].append(d["target"])
				elif win == "abolisci":
					c.policies[f].erase(d["target"])
				c._note("%s: %s %s.", [fname, POLICIES[d["target"]]["name"], "entra in vigore" if win == "approva" else "è abolita"])
		"feudo":
			var t: Dictionary = c.towns[int(d["target"])]
			if t["f"] != f:
				return
			if win == "0":
				t["f"] = "player"
				t["clan"] = 0
				t["owner"] = str(c.hero["name"])
				c._note("Il consiglio vi assegna %s: è il vostro feudo.", [t["name"]])
			else:
				t["clan"] = int(win)
				t["owner"] = Nobili.name_of(c, int(c.clans[int(win)]["leader"]))
				c._note("%s va al clan %s.", [t["name"], c.clans[int(win)]["name"]])

## clan rank opens the doors: mercenary from 1, vassal from 2, a realm of your own from 3
## a company with a few deeds behind it can already sell its swords
static func can_mercenary(c: Campaign) -> bool:
	return c.renown >= MERCENARY_RENOWN

static func can_vassal(c: Campaign) -> bool:
	return clan_tier(c) >= 2
