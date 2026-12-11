class_name Cronache
extends RefCounted
## Everything the old Cronache del Crocevia had around the battles, rebuilt for the campaign:
## seasons and weather, provisions, goods and markets, the captain's kit, companions, sites to visit
## (villages, monasteries, inns, ruins), tournaments, sieges and fiefs, diplomacy, road encounters.
## Pure data and rules on a Campaign; texts are Italian keys translated by L.t() in the view.

const SEASONS := ["Primavera", "Estate", "Autunno", "Inverno"]
# march speed and upkeep per season
const SEASON_FX := {"Primavera": [1.0, 1.0], "Estate": [1.05, 1.0], "Autunno": [0.95, 1.05], "Inverno": [0.75, 1.25]}
const WEATHER := {"Sereno": 1.0, "Nuvoloso": 1.0, "Pioggia": 0.85, "Nebbia": 0.9, "Neve": 0.7}

# goods: base price; the cultures that make them cheap
const GOODS := Borghi.GOODS

const COMPANIONS := [
	{"id": "bice", "name": "Bice la Balestriera", "perk": "ranged", "desc": "Tiratori più precisi del 15%.", "cost": 150, "wage": 5,
		"join": "Dove si tira, io colpisco. Pagatemi e vedrete.", "win": "Visto? Nemmeno una freccia sprecata."},
	{"id": "tommaso", "name": "Fra' Tommaso", "perk": "medic", "desc": "Un terzo dei caduti si salva dopo ogni battaglia.", "cost": 120, "wage": 3,
		"join": "Benedirò le vostre ferite, e le cucirò pure.", "win": "Molti si rialzeranno, a Dio piacendo."},
	{"id": "gualtiero", "name": "Gualtiero l'Esploratore", "perk": "scout", "desc": "La compagnia marcia più svelta del 12%.", "cost": 110, "wage": 4,
		"join": "Conosco ogni sentiero da qui al mare.", "win": "Ve l'avevo detto che c'era una scorciatoia."},
	{"id": "nanni", "name": "Nanni il Mercante", "perk": "trade", "desc": "Compri e vendi a prezzi migliori del 15%.", "cost": 130, "wage": 4,
		"join": "Una compagnia che commercia non muore di fame.", "win": "Il bottino lo vendo io: fidatevi."},
	{"id": "orso", "name": "Ser Orso", "perk": "charge", "desc": "Le cariche dei cavalli colpiscono il 30% più forte.", "cost": 200, "wage": 7,
		"join": "Datemi un cavallo e un nemico davanti.", "win": "Li abbiamo travolti come grano maturo."},
	{"id": "lucrezia", "name": "Madonna Lucrezia", "perk": "diplomacy", "desc": "Paci e alleanze più facili e meno care.", "cost": 180, "wage": 6,
		"join": "Le guerre si vincono anche a tavola.", "win": "Ora tratteremo da una posizione di forza."},
	{"id": "moro", "name": "Il Moro", "perk": "morale", "desc": "Tutti i reparti hanno più morale (+8).", "cost": 160, "wage": 5,
		"join": "Gli uomini mi seguono. Seguiranno anche voi.", "win": "Cantate, ragazzi: stanotte si beve!"},
	{"id": "vanna", "name": "Vanna la Cuoca", "perk": "food", "desc": "La compagnia consuma un quarto di viveri in meno.", "cost": 90, "wage": 2,
		"join": "Con me nessuno marcia a pancia vuota.", "win": "Zuppa per tutti, anche per i feriti."},
	{"id": "baldo", "name": "Baldo il Sergente", "perk": "drill", "desc": "Le reclute arrivano già addestrate.", "cost": 140, "wage": 4,
		"join": "Ve li rendo soldati in una settimana.", "win": "Hanno tenuto la linea. Sono fiero di loro."},
	{"id": "ugolino", "name": "Ugolino il Genio", "perk": "siege", "desc": "Negli assedi la guarnigione nemica è più debole del 25%.", "cost": 170, "wage": 5,
		"join": "Ogni muro ha un punto debole. Io lo trovo.", "win": "La breccia era proprio dove dicevo."},
]

const EQUIP := {
	"arma": [{"name": "Spada corta", "cost": 0}, {"name": "Spada lunga", "cost": 150, "atk": 2, "dmg": 3},
		{"name": "Spadone", "cost": 420, "atk": 4, "dmg": 6}, {"name": "Spada del maestro", "cost": 950, "atk": 6, "dmg": 9}],
	"armatura": [{"name": "Giaco imbottito", "cost": 0}, {"name": "Cotta di maglia", "cost": 180, "def": 2, "armor": 2, "hp": 25},
		{"name": "Corazza", "cost": 460, "def": 4, "armor": 4, "hp": 50}, {"name": "Armatura di piastre", "cost": 1050, "def": 6, "armor": 6, "hp": 90}],
	"cavallo": [{"name": "Ronzino", "cost": 0}, {"name": "Corsiero", "cost": 220, "spd": 0.6, "charge": 20},
		{"name": "Destriero", "cost": 560, "spd": 1.0, "charge": 45, "hp": 20}],
}

const SITE_KINDS := ["villaggio", "monastero", "locanda", "rovina"]
const SITE_NAMES := {
	"villaggio": ["Casale", "Borgo Basso", "Pievecchia", "Ca' de' Mori", "Molinella", "Campagnola", "Vallerotta", "Fontanile"],
	"monastero": ["Badia di San Lauro", "Eremo dei Faggi", "Certosa Bianca", "Abbazia del Monte"],
	"locanda": ["Locanda del Gallo", "Osteria della Croce", "Taverna del Crocevia", "Albergo del Ponte"],
	"rovina": ["Torre Mozza", "Rocca Bruciata", "Villa dei Corvi", "Castellaccio"],
}

# road encounters: text, choices [{t, fx | chance + ok + ko}]
const EVENTS := [
	{"id": "carovana", "t": "Una carovana di mercanti chiede la vostra scorta fino alla prossima città.",
		"c": [{"t": "Scortatela (mezza giornata)", "fx": {"gold": 120, "hours": 12, "renown": 1}},
			{"t": "Chiedete un pedaggio", "chance": 0.6, "ok": {"gold": 80}, "ko": {"rep_all": -2, "note": "I mercanti racconteranno della vostra avidità."}},
			{"t": "Lasciatela andare", "fx": {}}]},
	{"id": "disertori", "t": "Una banda di disertori affamati vi chiede di unirsi alla compagnia.",
		"c": [{"t": "Arruolateli", "fx": {"recruit": ["recruit", 6], "food": -10}},
			{"t": "Dategli del pane e mandateli via", "fx": {"food": -6, "renown": 1}},
			{"t": "Cacciateli", "fx": {}}]},
	{"id": "ferito", "t": "Un cavaliere ferito giace sul ciglio della strada. Porta i colori di un regno vicino.",
		"c": [{"t": "Curatelo e riportatelo ai suoi", "fx": {"food": -4, "rep_near": 6, "hours": 6}},
			{"t": "Chiedete un riscatto", "chance": 0.7, "ok": {"gold": 150, "rep_near": -4}, "ko": {"rep_near": -8}},
			{"t": "Tirate dritto", "fx": {}}]},
	{"id": "ponte", "t": "Il ponte è crollato. Si può guadare il fiume o fare il giro lungo.",
		"c": [{"t": "Guadate", "chance": 0.65, "ok": {"hours": 2}, "ko": {"men_pct": -4, "food": -8, "note": "La corrente si porta via uomini e viveri."}},
			{"t": "Fate il giro lungo", "fx": {"hours": 14}}]},
	{"id": "fiera", "t": "In un borgo c'è la fiera: musici, vino e giocatori di dadi.",
		"c": [{"t": "Lasciate che gli uomini festeggino", "fx": {"gold": -40, "morale": 1, "hours": 8}},
			{"t": "Giocate ai dadi col capitano", "chance": 0.45, "ok": {"gold": 120}, "ko": {"gold": -80}},
			{"t": "Proseguite", "fx": {}}]},
	{"id": "spia", "t": "Un uomo incappucciato vende una mappa: dice che porta a un tesoro tra le rovine.",
		"c": [{"t": "Compratela (60 fiorini)", "fx": {"gold": -60, "map": 1}},
			{"t": "Lasciatelo perdere", "fx": {}}]},
	{"id": "pestilenza", "t": "Un villaggio è chiuso per la febbre. Gli abitanti implorano aiuto.",
		"c": [{"t": "Lasciate viveri alle porte", "fx": {"food": -15, "renown": 3, "rep_near": 4}},
			{"t": "Girate al largo", "fx": {"hours": 6}}]},
	{"id": "duello", "t": "Un cavaliere errante sbarra la strada e sfida il capitano a duello.",
		"c": [{"t": "Accettate la sfida", "duel": true},
			{"t": "Rifiutate con cortesia", "fx": {"renown": -1}}]},
]

# ---------------------------------------------------------------- state
static func init(c: Campaign) -> void:
	c.food = 60
	c.weather = "Sereno"
	c.equip = {"arma": 0, "armatura": 0, "cavallo": 0}
	c.cargo = {}
	c.companions = []
	c.allies = []
	c.maps = 0
	_sites(c)
	for t in c.towns:
		_prices(c, t)
		t["tourney"] = 0
	_new_tourney(c)

static func ensure(c: Campaign) -> void:
	# old saves: fill the new fields
	if c.equip.is_empty():
		c.equip = {"arma": 0, "armatura": 0, "cavallo": 0}
	if c.sites.is_empty():
		_sites(c)
	for t in c.towns:
		if not t.has("prices"):
			_prices(c, t)
		if not t.has("tourney"):
			t["tourney"] = 0

static func season(c: Campaign) -> String:
	return SEASONS[int((c.day() - 1) / 30) % 4]

static func speed_mult(c: Campaign) -> float:
	var m: float = SEASON_FX[season(c)][0] * WEATHER.get(c.weather, 1.0)
	if has(c, "scout"):
		m *= 1.12
	return m

static func upkeep_mult(c: Campaign) -> float:
	return SEASON_FX[season(c)][1]

static func has(c: Campaign, perk: String) -> bool:
	for id in c.companions:
		for k in COMPANIONS:
			if k["id"] == id and k["perk"] == perk:
				return true
	return false

static func companion(id: String) -> Dictionary:
	for k in COMPANIONS:
		if k["id"] == id:
			return k
	return {}

static func food_per_day(c: Campaign) -> int:
	var f := float(c.men(c.me())) / 25.0 + 1.0
	if has(c, "food"):
		f *= 0.75
	f *= maxf(0.4, 1.0 - Eroe.fx(c, "food"))
	return int(ceil(f))

# ---------------------------------------------------------------- daily
static func new_day(c: Campaign) -> void:
	var rng := c.rng
	# weather follows the season
	var s := season(c)
	var roll := rng.randf()
	if s == "Inverno":
		c.weather = "Neve" if roll < 0.3 else ("Nebbia" if roll < 0.5 else ("Nuvoloso" if roll < 0.75 else "Sereno"))
	elif s == "Autunno":
		c.weather = "Pioggia" if roll < 0.3 else ("Nebbia" if roll < 0.45 else ("Nuvoloso" if roll < 0.7 else "Sereno"))
	elif s == "Primavera":
		c.weather = "Pioggia" if roll < 0.25 else ("Nuvoloso" if roll < 0.5 else "Sereno")
	else:
		c.weather = "Pioggia" if roll < 0.08 else "Sereno"
	if c.day() % 30 == 1 and c.day() > 1:
		c._note("Arriva la stagione: %s.", [s])
	# provisions
	c.food -= food_per_day(c)
	if c.food < 0:
		c.food = 0
		var m := c.me()
		for r in m["regs"]:
			r["men"] = int(r["men"] * 0.94)
		m["regs"] = m["regs"].filter(func(r): return r["men"] >= 3)
		c._note("Niente viveri: la fame spinge uomini a disertare.")
	# companions' wages
	for id in c.companions:
		c.gold -= int(companion(id).get("wage", 0))
	# your fiefs pay rent; their garrisons grow
	for t in c.towns:
		if t["f"] == "player":
			c.gold += Regno.rent(c, t)
	# markets drift, tournaments come and go, ruins refill slowly
	if c.day() % 3 == 0:
		for t in c.towns:
			_prices(c, t)
	if c.day() % 6 == 0:
		_new_tourney(c)

static func rent(t: Dictionary) -> int:
	return 25 + int(float(t["garrison"]) / 5.0)

static func _new_tourney(c: Campaign) -> void:
	var cands := c.towns.filter(func(t): return t["f"] != "player")
	if cands.is_empty():
		return
	var t: Dictionary = cands[c.rng.randi_range(0, cands.size() - 1)]
	t["tourney"] = c.day() + 8
	c._note("Si bandisce un torneo a %s.", [t["name"]])

# ---------------------------------------------------------------- sites
static func _sites(c: Campaign) -> void:
	c.sites = []
	var used := {}
	var id := 0
	# every town and castle has its villages around it
	var vn: Array = SITE_NAMES["villaggio"]
	for t in c.towns:
		var nv := 2 if t.get("kind", "town") == "town" else 1
		for k in nv:
			for tries in 40:
				var a := c.rng.randf() * TAU
				var r := c.rng.randf_range(16.0, 30.0)
				var x: float = t["x"] + cos(a) * r
				var y: float = t["y"] + sin(a) * r
				if not Mappa.reachable(c, x, y) or _crowded(c, x, y, 12.0):
					continue
				c.sites.append({"id": id, "kind": "villaggio", "name": "%s di %s" % [vn[id % vn.size()], t["name"]] if k > 0 else vn[id % vn.size()], "x": x, "y": y, "used": -99, "comp": "", "town": int(t["id"])})
				id += 1
				break
	# abbeys, inns and ruins on every land, the more towns the more of them
	var sh := Mappa.shapes(c.seed)
	var plan := {"monastero": 0.28, "locanda": 0.36, "rovina": 0.34}
	var seen := {}
	for li in Mappa.LANDS.size():
		var at: Vector2 = sh[li]["at"]
		var reach: Vector2 = sh[li]["r"] * 1.4
		for kind in plan:
			var names: Array = SITE_NAMES[kind]
			for k in maxi(1, int(round(float(Mappa.LANDS[li]["towns"]) * float(plan[kind])))):
				for tries in 80:
					var x := clampf(c.rng.randf_range(at.x - reach.x, at.x + reach.x), 20.0, Mappa.W - 20.0)
					var y := clampf(c.rng.randf_range(at.y - reach.y, at.y + reach.y), 20.0, Mappa.H - 20.0)
					if not Mappa.reachable(c, x, y, li) or _crowded(c, x, y, 24.0):
						continue
					var n := int(seen.get(kind, 0))
					seen[kind] = n + 1
					var site := {"id": id, "kind": kind, "name": names[n % names.size()] + ("" if n < names.size() else " " + ["di Sopra", "di Sotto", "di Levante", "di Mezzo"][int(n / names.size() - 1) % 4]), "x": x, "y": y, "used": -99, "comp": ""}
					if kind == "locanda":
						site["comp"] = _free_companion(c, used)
						used[site["comp"]] = true
					c.sites.append(site)
					id += 1
					break

static func _crowded(c: Campaign, x: float, y: float, r: float) -> bool:
	for t in c.towns:
		if Vector2(t["x"], t["y"]).distance_to(Vector2(x, y)) < maxf(r, 14.0):
			return true
	for s in c.sites:
		if Vector2(s["x"], s["y"]).distance_to(Vector2(x, y)) < r:
			return true
	return false

static func _free_companion(c: Campaign, used: Dictionary) -> String:
	var free: Array = []
	for k in COMPANIONS:
		if not used.has(k["id"]) and not c.companions.has(k["id"]):
			free.append(k["id"])
	if free.is_empty():
		return ""
	return free[c.rng.randi_range(0, free.size() - 1)]

static func site_near(c: Campaign, rad := 6.0) -> int:
	var m := c.me()
	for s in c.sites:
		if Vector2(s["x"], s["y"]).distance_to(Vector2(m["x"], m["y"])) < rad:
			return int(s["id"])
	return -1

static func hire(c: Campaign, site_id: int) -> String:
	var s: Dictionary = c.sites[site_id]
	var k := companion(s["comp"])
	if k.is_empty():
		return "Non c'è nessuno da ingaggiare."
	if c.gold < int(k["cost"]):
		return "Oro insufficiente."
	c.gold -= int(k["cost"])
	c.companions.append(k["id"])
	s["comp"] = ""
	c._note("%s si unisce alla compagnia.", [k["name"]])
	return ""

## village: buy cheap provisions, hire militia, or raid it
static func village_food_price(c: Campaign) -> int:
	return 1 if not has(c, "trade") else 1

static func buy_food(c: Campaign, qty: int, price_each: float) -> bool:
	var cost := int(ceil(qty * price_each))
	if c.gold < cost:
		return false
	c.gold -= cost
	c.food += qty
	return true

static func raid(c: Campaign, site_id: int) -> void:
	var s: Dictionary = c.sites[site_id]
	s["used"] = c.day()
	Eroe.deed(c, "misericordia", -2)
	Eroe.deed(c, "onore", -1)
	Eroe.practice(c, "furfanteria", 15.0)
	var gain := c.rng.randi_range(80, 180)
	c.gold += gain
	c.food += 30
	var f := nearest_realm(c, s["x"], s["y"])
	c.rep[f] = c.rep.get(f, 0) - 12
	Regno.add_crime(c, f, 30)
	c._note("Avete razziato %s: %d fiorini e viveri, ma %s non dimenticherà.", [s["name"], gain, DB.FACTIONS[f]["name"]])

static func nearest_realm(c: Campaign, x: float, y: float) -> String:
	var best := "valdor"
	var bd := 1e9
	for t in c.towns:
		var d := Vector2(t["x"], t["y"]).distance_to(Vector2(x, y))
		if d < bd and t["f"] != "player":
			bd = d
			best = t["f"]
	return best

## monastery: once a week the monks tend the wounded (platoons regain a quarter of their missing men)
static func monastery_heal(c: Campaign, site_id: int) -> bool:
	var s: Dictionary = c.sites[site_id]
	if c.day() - int(s["used"]) < 7:
		return false
	s["used"] = c.day()
	for r in c.me()["regs"]:
		var full: int = DB.unit(r["type"])["men"]
		if r["men"] < full:
			r["men"] = int(r["men"]) + int((full - int(r["men"])) * 0.25 + 0.5)
	c.hours += 12.0
	return true

## ruins: treasure or an ambush (returns {"gold":n} or {"fight": party_id})
static func explore(c: Campaign, site_id: int) -> Dictionary:
	var s: Dictionary = c.sites[site_id]
	if c.day() - int(s["used"]) < 20 and not s.get("lair", false):
		return {"empty": true}
	s["used"] = c.day()
	if s.get("lair", false):
		return {"fight": Regno.lair_fight(c, site_id)}
	var luck := 0.6 + 0.25 * mini(c.maps, 1)
	if c.maps > 0:
		c.maps -= 1
	if c.rng.randf() < luck:
		var g := c.rng.randi_range(120, 380)
		c.gold += g
		c._note("Tra le rovine di %s trovate un tesoro: %d fiorini.", [s["name"], g])
		return {"gold": g}
	var b := c._party("bandit", "bandits", "Briganti", s["x"] + 2.0, s["y"] + 2.0, [{"type": "bandits", "men": 12, "xp": 1}, {"type": "brigands", "men": 6, "xp": 0}], false, 1)
	b["goal"] = "roam"
	return {"fight": int(b["id"])}

# ---------------------------------------------------------------- market
static func _prices(c: Campaign, t: Dictionary) -> void:
	Borghi.ensure_town(c, t)
	Borghi._prices(c, t)

## what the company can carry: the men's packs, the captain's knack, mules and wagons
static func capacity(c: Campaign) -> int:
	return 20 + c.men(c.me()) / 2 + int(Eroe.fx(c, "cargo")) \
		+ c.mules * int(Commercio.BEASTS["mulo"]["room"]) + c.wagons * int(Commercio.BEASTS["carro"]["room"])

## how much room one load of a good takes
static func weight(g: String) -> int:
	return int((Borghi.GOODS.get(g, {}) as Dictionary).get("w", 1))

## room taken by the goods carried
static func cargo_count(c: Campaign) -> int:
	var n := 0
	for g in c.cargo:
		n += int(c.cargo[g]) * weight(g)
	return n

static func room_for(c: Campaign, g: String) -> int:
	return maxi(0, (capacity(c) - cargo_count(c)) / weight(g))

## what the company pays (x) and gets (y) as a share of the market price, before duty;
## selling never beats buying in the same square
static func factors(c: Campaign) -> Vector2:
	var buy := (0.88 if has(c, "trade") else 1.0) * (1.0 - 0.02 * Eroe.old_level(c, "commercio")) \
		* (1.0 - Eroe.fx(c, "price")) * (1.0 - Commercio.discount(c))
	var sell := (0.9 if has(c, "trade") else 0.82) * (1.0 + 0.02 * Eroe.old_level(c, "commercio") + Eroe.fx(c, "price"))
	return Vector2(buy, minf(sell, buy * 0.95))

## the company's pace on a made road, for reckoning journeys (map units an hour)
static func march_speed(c: Campaign) -> float:
	var m := c.me()
	return maxf(2.0, c.speed(m) / maxf(0.1, Strade.speed_at(c, float(m["x"]), float(m["y"]))) * 1.25)

## the price of the next load bought, and of the next load sold
static func buy_price(c: Campaign, t: Dictionary, g: String) -> int:
	return int(ceil(Borghi.price_at(t, g, float(t["stock"].get(g, 0.0))) * factors(c).x))

static func sell_price(c: Campaign, t: Dictionary, g: String) -> int:
	return int(Borghi.price_at(t, g, float(t["stock"].get(g, 0.0)) + 1.0) * factors(c).y * (1.0 - Commercio.duty(c, t)))

## buying (qty > 0) or selling (qty < 0) load by load: every one moves the price.
## Returns {n, gold}: how many would change hands and for how much
static func quote(c: Campaign, t: Dictionary, g: String, qty: int) -> Dictionary:
	var f := factors(c)
	var stock := float(t["stock"].get(g, 0.0))
	var n := 0
	var gold := 0
	if qty > 0:
		var want := mini(qty, room_for(c, g))
		while n < want and stock >= 1.0:
			var p := int(ceil(Borghi.price_at(t, g, stock) * f.x))
			if gold + p > c.gold:
				break
			gold += p
			stock -= 1.0
			n += 1
	else:
		var keep := 1.0 - Commercio.duty(c, t)
		var want2 := mini(-qty, int(c.cargo.get(g, 0)))
		while n < want2:
			gold += int(Borghi.price_at(t, g, stock + 1.0) * f.y * keep)
			stock += 1.0
			n += 1
	return {"n": n, "gold": gold}

static func trade(c: Campaign, t: Dictionary, g: String, qty: int) -> String:
	Borghi.ensure_town(c, t)
	var q := quote(c, t, g, qty)
	var n := int(q["n"])
	if n <= 0:
		if qty < 0:
			return "Non ne avete."
		if room_for(c, g) <= 0:
			return "I carri sono pieni."
		if float(t["stock"].get(g, 0.0)) < 1.0:
			return "In piazza non ce n'è."
		return "Oro insufficiente."
	if qty > 0:
		c.gold -= int(q["gold"])
		Commercio.note_cost(c, g, n, int(q["gold"]))
		c.cargo[g] = int(c.cargo.get(g, 0)) + n
		t["stock"][g] = maxf(0.0, float(t["stock"].get(g, 0.0)) - n)
	else:
		c.gold += int(q["gold"])
		var earned := int(q["gold"]) - int(round(float(c.paid.get(g, 0.0)) * n))
		if c.paid.has(g) and earned > 0:
			Ambizioni.count(c, "trade", earned)
		c.cargo[g] = int(c.cargo[g]) - n
		if int(c.cargo[g]) <= 0:
			c.cargo.erase(g)
		t["stock"][g] = float(t["stock"].get(g, 0.0)) + n
		Eroe.practice(c, "commercio", n * Borghi.GOODS[g]["base"] / 60.0)
	t["prices"][g] = Borghi.price(t, g)
	Commercio.record(c, t)
	return ""

static func food_price(c: Campaign, t: Dictionary) -> float:
	return t["prices"].get("grano", 10) * 0.2 * (0.85 if has(c, "trade") else 1.0)

# ---------------------------------------------------------------- captain's kit
static func buy_equip(c: Campaign, slot: String, tier: int) -> String:
	var it: Dictionary = EQUIP[slot][tier]
	if int(c.equip[slot]) >= tier:
		return "Ce l'avete già, o di migliore."
	if c.gold < int(it["cost"]):
		return "Oro insufficiente."
	c.gold -= int(it["cost"])
	c.equip[slot] = tier
	return ""

static func captain_mods(c: Campaign) -> Dictionary:
	var m := Armeria.captain_mods(c)
	m["hp"] = float(m["hp"]) + minf(c.renown * 0.2, 80.0)
	return m

## battle modifiers for the player's side
static func battle_mods(c: Campaign) -> Dictionary:
	return {"morale": 8.0 if has(c, "morale") else 0.0, "ranged": 1.15 if has(c, "ranged") else 1.0,
		"charge": 1.3 if has(c, "charge") else 1.0, "cap": captain_mods(c), "xp": 1 if has(c, "drill") else 0}

## the look of the day for a fight: the weather, the season's mood ("snow", "autumn", "green") and the
## climate of the land under the company (the sun-lands never see snow, the frozen ones keep it long)
static func weather_cfg(c: Campaign) -> Dictionary:
	var m := c.me()
	var clima := Mappa.biome_at(c, float(m["x"]), float(m["y"]))
	var sea := season(c)
	var mood := "snow" if sea == "Inverno" else ("autumn" if sea == "Autunno" else "green")
	if clima in [Mappa.DESERTO, Mappa.SAVANA, Mappa.GIUNGLA]:
		mood = "green"
	elif clima == Mappa.MEDITERRANEO and mood == "snow":
		mood = "autumn"
	elif clima == Mappa.TUNDRA and sea in ["Autunno", "Primavera"]:
		mood = "snow"
	return {"weather": c.weather, "biome": mood, "clima": clima}

# ---------------------------------------------------------------- sieges and fiefs
static func garrison_army(c: Campaign, t: Dictionary) -> Array:
	var men := int((float(t["garrison"]) * (0.75 if has(c, "siege") else 1.0) + 40.0) * 0.35)
	var regs := Schiere.garrison(str(t["f"]), t, men)
	# the town militia mans the walls too
	var mil := int(float(t.get("mil", 0)) * 0.2)
	if mil >= 3:
		regs.append({"type": "militia", "men": mil, "xp": 0})
	return regs

static func take_town(c: Campaign, t: Dictionary) -> void:
	var old: String = t["f"]
	t["f"] = "player"
	t["garrison"] = 50
	c.rep[old] = c.rep.get(old, 0) - 40
	c.renown += 20
	c._note("%s è vostra! La compagnia ha un feudo.", [t["name"]])

## The player's realm's lords can be attacked by realms at war with you (handled by sieges in Campaign._new_day).

# ---------------------------------------------------------------- diplomacy
static func peace_cost(c: Campaign, f: String) -> int:
	var base := 300 + maxi(0, -int(c.rep.get(f, 0))) * 12
	return int(base * (0.6 if has(c, "diplomacy") else 1.0) * (1.0 - Eroe.fx(c, "peace")))

static func propose_peace(c: Campaign, f: String) -> String:
	var cost := peace_cost(c, f)
	if c.gold < cost:
		return "Oro insufficiente."
	c.gold -= cost
	c.rep[f] = maxi(int(c.rep.get(f, 0)), 0)
	c.allies.erase(f)
	c._note("Pace firmata con %s.", [DB.FACTIONS[f]["name"]])
	return ""

static func alliance_ok(c: Campaign, f: String) -> bool:
	var need := 15 if has(c, "diplomacy") else 25
	return int(c.rep.get(f, 0)) >= need and c.renown >= 20 and not c.hostile_to_player(f)

static func propose_alliance(c: Campaign, f: String) -> String:
	if not alliance_ok(c, f):
		return "Non si fidano ancora abbastanza di voi."
	if not c.allies.has(f):
		c.allies.append(f)
	c._note("Alleanza con %s: i loro nemici sono i vostri.", [DB.FACTIONS[f]["name"]])
	return ""

# ---------------------------------------------------------------- road events
static func roll_event(c: Campaign) -> int:
	return c.rng.randi_range(0, EVENTS.size() - 1)

## apply a choice; returns {"duel": true} when the captain must fight
static func choose(c: Campaign, ev: int, ci: int) -> Dictionary:
	var ch: Dictionary = EVENTS[ev]["c"][ci]
	if ch.get("duel", false):
		return {"duel": true}
	var fx: Dictionary = ch.get("fx", {})
	var out := {}
	if ch.has("chance"):
		var ok := c.rng.randf() < float(ch["chance"])
		fx = ch["ok"] if ok else ch["ko"]
		out["ok"] = ok
	apply_fx(c, fx)
	return out

static func apply_fx(c: Campaign, fx: Dictionary) -> void:
	var m := c.me()
	c.gold += int(fx.get("gold", 0))
	c.food = maxi(0, c.food + int(fx.get("food", 0)))
	c.hours += float(fx.get("hours", 0))
	c.renown = maxi(0, c.renown + int(fx.get("renown", 0)))
	c.maps += int(fx.get("map", 0))
	if fx.has("recruit"):
		Truppe.add(c, str(fx["recruit"][0]), int(fx["recruit"][1]))
		Truppe.normalize(c)
	if fx.has("men_pct"):
		for r in m["regs"]:
			r["men"] = int(r["men"] * (1.0 + float(fx["men_pct"]) / 100.0))
	if fx.has("rep_all"):
		for f in c._realms():
			c.rep[f] = c.rep.get(f, 0) + int(fx["rep_all"])
	if fx.has("rep_near"):
		var f := nearest_realm(c, m["x"], m["y"])
		c.rep[f] = c.rep.get(f, 0) + int(fx["rep_near"])
	if fx.has("note"):
		c._note(fx["note"])

## the champions who take on a captain: name, how they like to fight, what they carry and wear
const CHAMPIONS := [
	{"name": "Ruggero il Rosso", "style": "irruento", "weapon": "ascia", "helm": "bandana", "armour": "cloth"},
	{"name": "Bastiano Cuordiferro", "style": "paziente", "weapon": "spada", "helm": "kettle", "armour": "mail"},
	{"name": "Gisa la Lupa", "style": "volpe", "weapon": "spada", "helm": "", "armour": "cloth", "female": true},
	{"name": "Corrado Mezzaspada", "style": "volpe", "weapon": "spada", "helm": "plumedhat", "armour": "cloth"},
	{"name": "Fosco il Guercio", "style": "irruento", "weapon": "mazza", "helm": "cap", "armour": "mail"},
	{"name": "Orlando della Torre", "style": "paziente", "weapon": "lancia", "helm": "sallet", "armour": "mail"},
	{"name": "Ugo Mastrofabbro", "style": "colosso", "weapon": "mazza", "helm": "great", "armour": "plate"},
	{"name": "Ettore di Valfonda", "style": "colosso", "weapon": "spadone", "helm": "barbute", "armour": "plate"},
	{"name": "Messer Tancredi", "style": "maestro", "weapon": "spada", "helm": "armet", "armour": "plate"},
	{"name": "Madonna Isotta", "style": "maestro", "weapon": "lancia", "helm": "", "armour": "mail", "female": true},
]
const WEAPON_BASE := {"spada": 8.0, "ascia": 9.0, "mazza": 9.0, "spadone": 16.0, "lancia": 9.0}

## the captain as he enters the lists: his own weapon, shield, armour and practice
static func duel_self(c: Campaign) -> Dictionary:
	var lo := Armeria.loadout(c)
	var mel: Dictionary = lo["melee"]
	var weapon := str(mel.get("k", "spada"))
	if not DuelSim.WEAPONS.has(weapon):
		weapon = "spada"
	var m := captain_mods(c)
	var worn := 0
	for v in Armeria.armour(c).values():
		worn += int(v)
	var skill := clampf(Eroe.sk(c, str(Armeria.SKILL_OF.get(weapon, "una_mano"))) / 200.0, 0.0, 1.0)
	var power := clampf(1.0 + (float(mel.get("dmg", 6)) - float(WEAPON_BASE[weapon])) * 0.05 + float(m["atk"]) * 0.012, 0.75, 1.5)
	var helms := ["", "cap", "kettle", "sallet", "armet", "armet"]
	var helm: String = helms[clampi(int(Armeria.item(str(c.gear.get("testa", ""))).get("t", 0)), 0, 5)]
	return {"name": str(c.hero["name"]), "weapon": weapon, "shield": not (lo["shield"] as Dictionary).is_empty(),
		"hp": clampf(100.0 + float(m["hp"]) * 0.5 + Eroe.sk(c, "atletica") / 6.0 + Eroe.fx(c, "cap_hp") * 0.5, 90.0, 200.0) * (Sorte.HURT_HP + 0.05 if c.wound > 0 else 1.0), "armor": clampf(3.0 + float(m["armor"]) * 1.1, 2.0, 11.0),
		"skill": skill, "power": power, "helm": helm,
		"armour": "cloth" if worn < 18 else ("mail" if worn < 40 else "plate"), "look": c.hero["look"]}

## a duel in person. `level` 0..3 is how good the other is; `style` picks the kind of champion
static func duel_cfg(c: Campaign, level: int, seed: int, style := "") -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pool := CHAMPIONS.filter(func(x): return style == "" or x["style"] == style)
	var who: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
	level = clampi(level - (1 if c.diff == 0 else 0), 0, 3)
	var big: bool = who["style"] == "colosso"
	var him := {"name": who["name"], "weapon": who["weapon"], "shield": who["weapon"] in ["spada", "ascia", "mazza"],
		"hp": 90.0 + level * 12.0 + (28.0 if big else 0.0), "armor": 2.0 + level * 1.4 + (2.0 if big else 0.0),
		"skill": level * 0.2, "power": 1.0 + 0.04 * level, "helm": who["helm"], "armour": who["armour"],
		"female": who.get("female", false), "size": 1.1 if big else 1.0}
	return {"duel": true, "seed": seed, "style": who["style"], "level": level, "weather": c.weather,
		"biome": weather_cfg(c)["biome"], "fighters": [duel_self(c), him]}
