class_name Eventi
extends RefCounted
## What happens in the world while the company marches: fairs, famines, good harvests, plague,
## storms that close the sea, pilgrims, new veins in the mines, fires, embargoes between realms
## at war. Pure and static. Every event has a town (or none), a span of days and an effect on the
## markets (t["ev"]: good -> price factor) or on the towns themselves; news reach the chronicle.

const KINDS := {
	"fiera": {"name": "Fiera", "days": 6, "w": [3.0, 4.0, 4.0, 1.0]},
	"carestia": {"name": "Carestia", "days": 14, "w": [1.0, 0.5, 1.5, 3.0]},
	"raccolto": {"name": "Raccolto abbondante", "days": 12, "w": [0.5, 3.0, 3.0, 0.0]},
	"peste": {"name": "Pestilenza", "days": 18, "w": [0.6, 1.0, 0.6, 0.6]},
	"tempesta": {"name": "Tempesta sul mare", "days": 4, "w": [1.0, 0.5, 2.0, 3.0]},
	"pellegrini": {"name": "Pellegrinaggio", "days": 8, "w": [2.0, 2.0, 1.0, 0.5]},
	"vena": {"name": "Nuova vena", "days": 20, "w": [1.0, 1.0, 1.0, 1.0]},
	"incendio": {"name": "Incendio", "days": 6, "w": [0.6, 1.4, 0.8, 0.6]},
	"embargo": {"name": "Embargo", "days": 15, "w": [1.0, 1.0, 1.0, 1.0]},
	"mercanti": {"name": "Mercanti stranieri", "days": 7, "w": [1.5, 2.0, 1.5, 0.5]},
	"penuria": {"name": "Penuria", "days": 12, "w": [4.0, 3.0, 4.0, 4.0]},
}
const FOOD := ["grano", "pesce", "formaggio", "olio", "vino", "birra", "miele"]
const CRAFT := ["panno", "cuoio", "attrezzi", "vasellame", "arredi", "vetro", "carta"]

static func new_day(c: Campaign) -> void:
	var day := c.day()
	# end what is over
	for n in c.news.duplicate():
		if day > int(n["until"]):
			_end(c, n)
			c.news.erase(n)
	# something new now and then (the larger world has more going on)
	if c.rng.randf() < 0.35:
		_start(c, _pick(c))
	if c.news.size() > 40:
		c.news = c.news.slice(c.news.size() - 40)

static func _pick(c: Campaign) -> String:
	var si := Cronache.SEASONS.find(Cronache.season(c))
	var tot := 0.0
	for k in KINDS:
		tot += float(KINDS[k]["w"][si])
	var r := c.rng.randf() * tot
	for k in KINDS:
		r -= float(KINDS[k]["w"][si])
		if r <= 0.0:
			return k
	return "fiera"

static func _town(c: Campaign, filter: Callable) -> Dictionary:
	var pool := c.towns.filter(func(t): return t.has("stock") and filter.call(t))
	if pool.is_empty():
		return {}
	return pool[c.rng.randi() % pool.size()]

static func _start(c: Campaign, kind: String) -> void:
	var day := c.day()
	var until := day + int(KINDS[kind]["days"])
	var ev := {"kind": kind, "town": -1, "good": "", "until": until, "d": day}
	match kind:
		"penuria":
			var t8 := _town(c, func(t): return t.get("kind", "town") == "town" and not _busy(c, t) and not (t.get("want", []) as Array).is_empty())
			if t8.is_empty():
				return
			var wants: Array = t8["want"]
			var short: String = wants[c.rng.randi() % wants.size()]
			ev["town"] = int(t8["id"])
			ev["good"] = short
			_mult(t8, short, 1.8)
			t8["stock"][short] = float(t8["stock"].get(short, 0.0)) * 0.3
			t8["prices"][short] = Borghi.price(t8, short)
			Commercio.rumour(c, t8, short)
			c._note("A %s c'è penuria di %s: per %d giorni chi ne porta fa affari d'oro.", [t8["name"], Borghi.GOOD_NAME[short].to_lower(), int(KINDS[kind]["days"])])
		"fiera":
			var t := _town(c, func(t): return t.get("kind", "town") == "town" and not _busy(c, t))
			if t.is_empty():
				return
			ev["town"] = int(t["id"])
			for g in CRAFT:
				_mult(t, g, 0.85)
			for g in Commercio.LUXURY:
				_mult(t, g, 1.25)
			c._note("Fiera a %s: botteghe e mercanti da tutto il paese per %d giorni.", [t["name"], int(KINDS[kind]["days"])])
		"carestia":
			var t2 := _town(c, func(t): return not _busy(c, t))
			if t2.is_empty():
				return
			ev["town"] = int(t2["id"])
			for t in c.towns:
				if t.has("stock") and Vector2(t["x"], t["y"]).distance_to(Vector2(t2["x"], t2["y"])) < 220.0:
					for g in FOOD:
						_mult(t, g, 1.7)
			c._note("Carestia nelle terre di %s: il pane costa caro.", [t2["name"]])
		"raccolto":
			var t3 := _town(c, func(t): return not _busy(c, t))
			if t3.is_empty():
				return
			ev["town"] = int(t3["id"])
			for t in c.towns:
				if t.has("stock") and Vector2(t["x"], t["y"]).distance_to(Vector2(t3["x"], t3["y"])) < 200.0:
					for g in ["grano", "uva", "olive", "vino", "olio"]:
						_mult(t, g, 0.7)
			c._note("Raccolto abbondante attorno a %s: granai pieni e prezzi bassi.", [t3["name"]])
		"peste":
			var t4 := _town(c, func(t): return t.get("kind", "town") == "town" and not _busy(c, t))
			if t4.is_empty():
				return
			ev["town"] = int(t4["id"])
			t4["plague"] = until
			c._note("Pestilenza a %s: meglio starne lontani.", [t4["name"]])
		"tempesta":
			c._note("Tempesta sul mare: le navi restano in porto.")
		"pellegrini":
			var t5 := _town(c, func(t): return t.get("kind", "town") == "town")
			if t5.is_empty():
				return
			ev["town"] = int(t5["id"])
			for g in ["vino", "birra", "formaggio"]:
				_mult(t5, g, 1.2)
			c._note("Pellegrini in cammino verso %s: osterie piene e affari per chi vende da mangiare.", [t5["name"]])
		"vena":
			var mines := c.sites.filter(func(s): return s.get("kind", "") == "miniera" or s.get("kind", "") == "cava")
			if mines.is_empty():
				return
			var s: Dictionary = mines[c.rng.randi() % mines.size()]
			ev["site"] = int(s["id"])
			c._note("A %s hanno trovato una vena nuova: la produzione raddoppia.", [s["name"]])
		"incendio":
			var t6 := _town(c, func(t): return not _busy(c, t))
			if t6.is_empty():
				return
			ev["town"] = int(t6["id"])
			t6["pro"] = maxf(200.0, float(t6.get("pro", 1000.0)) - 300.0)
			for g in ["legno", "arredi", "panno"]:
				_mult(t6, g, 1.3)
			c._note("Un incendio ha distrutto un quartiere di %s.", [t6["name"]])
		"embargo":
			var pairs: Array = c.wars.keys()
			if pairs.is_empty():
				return
			var key: String = pairs[c.rng.randi() % pairs.size()]
			var ab := key.split("|")
			ev["realms"] = key
			for t in c.towns:
				if t.has("stock") and (t["f"] == ab[0] or t["f"] == ab[1]):
					for g in Commercio.LUXURY:
						_mult(t, g, 1.35)
			c._note("Embargo tra %s e %s: le merci di lusso scarseggiano.", [DB.FACTIONS.get(ab[0], DB.FACTIONS["valdor"])["name"], DB.FACTIONS.get(ab[1], DB.FACTIONS["valdor"])["name"]])
		"mercanti":
			var t7 := _town(c, func(t): return t.get("port", false))
			if t7.is_empty():
				return
			ev["town"] = int(t7["id"])
			for g in Commercio.LUXURY:
				_mult(t7, g, 0.7)
				t7["stock"][g] = float(t7["stock"].get(g, 0.0)) + 25.0
			c._note("Navi di mercanti stranieri a %s: spezie e sete a buon prezzo.", [t7["name"]])
	c.news.append(ev)

static func _busy(c: Campaign, t: Dictionary) -> bool:
	for n in c.news:
		if int(n.get("town", -1)) == int(t["id"]):
			return true
	return false

static func _mult(t: Dictionary, g: String, k: float) -> void:
	if not Borghi.GOODS.has(g):
		return
	var ev: Dictionary = t.get_or_add("ev", {})
	ev[g] = float(ev.get(g, 1.0)) * k

## undo the event's effect on the markets
static func _end(c: Campaign, n: Dictionary) -> void:
	var kind: String = n["kind"]
	var tid := int(n.get("town", -1))
	match kind:
		"fiera":
			if tid >= 0:
				var t: Dictionary = c.towns[tid]
				for g in CRAFT:
					_mult(t, g, 1.0 / 0.85)
				for g in Commercio.LUXURY:
					_mult(t, g, 1.0 / 1.25)
		"carestia", "raccolto":
			if tid >= 0:
				var t2: Dictionary = c.towns[tid]
				var k := 1.7 if kind == "carestia" else 0.7
				var goods: Array = FOOD if kind == "carestia" else ["grano", "uva", "olive", "vino", "olio"]
				for t in c.towns:
					if t.has("stock") and Vector2(t["x"], t["y"]).distance_to(Vector2(t2["x"], t2["y"])) < (220.0 if kind == "carestia" else 200.0):
						for g in goods:
							_mult(t, g, 1.0 / k)
		"pellegrini":
			if tid >= 0:
				for g in ["vino", "birra", "formaggio"]:
					_mult(c.towns[tid], g, 1.0 / 1.2)
		"incendio":
			if tid >= 0:
				for g in ["legno", "arredi", "panno"]:
					_mult(c.towns[tid], g, 1.0 / 1.3)
		"embargo":
			var ab := str(n.get("realms", "|")).split("|")
			for t in c.towns:
				if t.has("stock") and (t["f"] == ab[0] or t["f"] == ab[1]):
					for g in Commercio.LUXURY:
						_mult(t, g, 1.0 / 1.35)
		"mercanti":
			if tid >= 0:
				for g in Commercio.LUXURY:
					_mult(c.towns[tid], g, 1.0 / 0.7)
		"penuria":
			if tid >= 0:
				_mult(c.towns[tid], str(n.get("good", "")), 1.0 / 1.8)
	# tidy the factors back to exactly 1.0 when they are close
	if tid >= 0:
		var ev: Dictionary = c.towns[tid].get("ev", {})
		for g in ev.keys():
			if absf(float(ev[g]) - 1.0) < 0.01:
				ev.erase(g)

static func sea_closed(c: Campaign) -> bool:
	for n in c.news:
		if n["kind"] == "tempesta":
			return true
	return false

static func work_mult(c: Campaign, s: Dictionary) -> float:
	for n in c.news:
		if n["kind"] == "vena" and int(n.get("site", -1)) == int(s["id"]):
			return 2.0
	return 1.0

static func plague_at(c: Campaign, t: Dictionary) -> bool:
	return int(t.get("plague", -1)) >= c.day()

## entering a town with the plague: some men fall sick
static func on_enter(c: Campaign, t: Dictionary) -> String:
	if not plague_at(c, t):
		return ""
	var m := c.me()
	var lost := 0
	for r in m["regs"]:
		var n := int(r["men"] * 0.06)
		r["men"] = int(r["men"]) - n
		lost += n
	m["regs"] = m["regs"].filter(func(r): return int(r["men"]) >= 3)
	return "La pestilenza a %s si porta via %d uomini." % [t["name"], lost]

## a line of news for the merchant's book; `say` translates the pieces (the engine stays pure)
static func describe(c: Campaign, n: Dictionary, say := Callable()) -> String:
	var tr := func(k: String) -> String: return str(say.call(k)) if say.is_valid() else k
	var where := ""
	if int(n.get("town", -1)) >= 0:
		where = c.towns[int(n["town"])]["name"]
	elif n.has("site"):
		for s in c.sites:
			if int(s["id"]) == int(n["site"]):
				where = s["name"]
	elif n.has("realms"):
		var ab := str(n["realms"]).split("|")
		where = "%s / %s" % [DB.FACTIONS.get(ab[0], DB.FACTIONS["valdor"])["name"], DB.FACTIONS.get(ab[1], DB.FACTIONS["valdor"])["name"]]
	var left := int(n["until"]) - c.day()
	var what: String = tr.call(" di %s") % str(tr.call(Borghi.GOOD_NAME[n["good"]])).to_lower() if Borghi.GOOD_NAME.has(n.get("good", "")) else ""
	var at: String = tr.call(" a %s") % where if where != "" else ""
	return "%s%s%s  ·  %s" % [tr.call(KINDS[n["kind"]]["name"]), what, at, tr.call("ancora %d giorni") % maxi(0, left)]
