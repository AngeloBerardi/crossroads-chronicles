class_name Commercio
extends RefCounted
## Trade on the large map. Pure and static (only the campaign's own rng).
## - every town makes some goods cheaply (spec) and lacks others (want); ports import luxuries;
## - the ledger remembers the prices you have seen, and the merchants' gossip brings more;
## - the best trade routes are worked out from the ledger;
## - the merchants' guild hands out commissions and ranks you (Garzone .. Console);
## - banks in the capitals take deposits and lend at interest; debts fall due;
## - ships sail between ports (a fare, days at sea, storms and pirates);
## - towns of other realms take a duty on what you sell;
## - warehouses keep goods in towns where you hold a workshop or a fief;
## - places of work (mines, quarries, salt pans, sawmills, mills) can be bought and pay every day.

const RANKS := ["Garzone", "Mercante", "Mercante di fiducia", "Console della gilda"]
const RANK_AT := [0, 10, 30, 60]
const LUXURY := ["spezie", "seta", "vetro", "tinture"]
const WORK := {
	"miniera": {"goods": ["ferro", "argento"], "rate": 3.0, "cost": 2600, "name": "Miniera"},
	"cava": {"goods": ["marmo"], "rate": 4.0, "cost": 1800, "name": "Cava di marmo"},
	"saline": {"goods": ["sale"], "rate": 5.0, "cost": 1600, "name": "Saline"},
	"segheria": {"goods": ["legno"], "rate": 6.0, "cost": 1200, "name": "Segheria"},
	"mulino": {"goods": ["grano"], "rate": 7.0, "cost": 1000, "name": "Mulino"},
}
const SITE_NAMES := {
	"miniera": ["Miniera del Corvo", "Vena d'Argento", "Pozzo Nero", "Miniera Vecchia", "Galleria del Monte", "Ferriera Alta"],
	"cava": ["Cava Bianca", "Cava del Sasso", "Pietraia", "Cava delle Rupi"],
	"saline": ["Saline del Golfo", "Saline Vecchie", "Piane del Sale", "Saline di Ponente"],
	"segheria": ["Segheria del Fosso", "Segheria dei Faggi", "Mulino delle Seghe", "Segheria Alta"],
	"mulino": ["Mulino del Ponte", "Mulino Grande", "Mulino della Chiusa", "Mulino Nuovo"],
}

# ---------------------------------------------------------------- setup

static func init(c: Campaign) -> void:
	for t in c.towns:
		specialize(c, t)
	for t in c.towns:
		if t.has("stock"):
			Borghi.restock(c, t)
	_place_works(c)
	Strade.build(c)       # the new places get their lanes
	for t in c.towns:
		if t.get("kind", "town") == "town" and (t.has("capital") or (t.get("port", false) and int(t["id"]) % 3 == 0)):
			t["bank"] = true
	c.bank = {"dep": 0, "loan": 0, "due": 0, "from": ""}
	for k in 3:
		_new_orders(c)

## saves: keep the ints ints, rebuild what is derived
static func load_fix(c: Campaign, d: Dictionary) -> void:
	c.ledger = d.get("ledger", {})
	var fixed := {}
	for k in c.ledger:
		fixed[int(k)] = c.ledger[k]
		fixed[int(k)]["d"] = int(c.ledger[k]["d"])
	c.ledger = fixed
	c.orders = d.get("orders", [])
	for o in c.orders:
		for k in ["id", "town", "to", "qty", "until", "reward"]:
			o[k] = int(o[k])
	c.guild = int(d.get("guild", 0))
	c.bank = d.get("bank", {"dep": 0, "loan": 0, "due": 0, "from": ""})
	for k in ["dep", "loan", "due"]:
		c.bank[k] = int(c.bank.get(k, 0))
	c.holdings = []
	for h in d.get("holdings", []):
		c.holdings.append(int(h))
	c.news = d.get("news", [])
	for n in c.news:
		for k in ["town", "until", "d"]:
			if n.has(k):
				n[k] = int(n[k])
	c.stored = d.get("stored", {})
	for k in c.stored:
		for g in c.stored[k]:
			c.stored[k][g] = int(c.stored[k][g])

## what a town makes and what it lacks, from its land, its coast and its culture
static func specialize(c: Campaign, t: Dictionary) -> void:
	var x := float(t["x"])
	var y := float(t["y"])
	var high := 0.0
	var wet := 0
	for k in 12:
		var a := TAU * k / 12.0
		for r in [20.0, 45.0]:
			var h := c.height(x + cos(a) * r, y + sin(a) * r)
			high = maxf(high, h)
			if h < 0.0:
				wet += 1
	var cul := Borghi._culture(t) if t.has("f") else "south"
	var spec: Array = []
	if wet >= 3:
		spec.append_array(["pesce", "sale"])
	if high > 0.45:
		spec.append_array(["ferro", "marmo"] if int(t["id"]) % 2 == 0 else ["ferro", "argento"])
	elif high > 0.32:
		spec.append_array(["legno", "lana"])
	match cul:
		"north":
			spec.append_array(["formaggio", "birra", "panno"])
		"coast":
			spec.append_array(["vetro", "olio"])
		_:
			spec.append_array(["vino", "olio", "miele"])
	if int(t["id"]) % 5 == 0:
		spec.append("carta")
	if int(t["id"]) % 7 == 3:
		spec.append("seta")
	var seen := {}
	var out: Array = []
	for g in spec:
		if not seen.has(g) and Borghi.GOODS.has(g):
			seen[g] = true
			out.append(g)
	t["spec"] = out.slice(0, 4)
	# what is lacking follows from the land: miners want bread, ports want timber, plains want salt
	var pool: Array
	if high > 0.45:
		pool = ["grano", "vino", "sale", "panno", "olio", "legno", "birra"]
	elif wet >= 3:
		pool = ["legno", "ferro", "lana", "grano", "attrezzi", "formaggio", "pelli"]
	elif cul == "north":
		pool = ["vino", "olio", "sale", "uva", "vetro", "miele", "pesce"]
	elif cul == "coast":
		pool = ["grano", "ferro", "legno", "attrezzi", "cuoio", "birra", "arredi"]
	else:
		pool = ["legno", "pelli", "ferro", "lana", "formaggio", "carta", "sale"]
	var r := RandomNumberGenerator.new()
	r.seed = c.seed * 13 + int(t["id"]) * 101
	var want: Array = []
	while want.size() < 3 and pool.size() > 0:
		var g: String = pool[r.randi() % pool.size()]
		pool.erase(g)
		if not (t["spec"] as Array).has(g):
			want.append(g)
	# great towns also hanker after one luxury
	if t.get("kind", "town") == "town":
		var fine: Array = ["spezie", "seta", "argento", "vetro", "tinture", "marmo"].filter(func(g): return not (t["spec"] as Array).has(g) and not want.has(g))
		if not fine.is_empty():
			want.append(fine[r.randi() % fine.size()])
	t["want"] = want

## mines in the mountains, quarries on the hills, salt pans on the coast, sawmills in the woods, mills by rivers
static func _place_works(c: Campaign) -> void:
	var id := 0
	for s in c.sites:
		id = maxi(id, int(s["id"]) + 1)
	var plan := {"miniera": 8, "cava": 6, "saline": 6, "segheria": 7, "mulino": 7}
	for kind in plan:
		var names: Array = SITE_NAMES[kind]
		var placed := 0
		for tries in 900:
			if placed >= int(plan[kind]):
				break
			var x := c.rng.randf_range(30, Campaign.SIZE - 30)
			var y := c.rng.randf_range(30, Campaign.SIZE - 30)
			var h := c.height(x, y)
			var ok := false
			match kind:
				"miniera":
					ok = h > 0.4 and h < 0.58
				"cava":
					ok = h > 0.26 and h < 0.45
				"saline":
					ok = h > 0.01 and h < 0.05 and _near_sea(c, x, y)
				"segheria":
					ok = h > 0.15 and h < 0.4
				"mulino":
					ok = h > 0.03 and h < 0.25 and _near_river(c, x, y) < 22.0
			if not ok or not Mappa.reachable(c, x, y) or Cronache._crowded(c, x, y, 30.0):
				continue
			var g: Array = WORK[kind]["goods"]
			c.sites.append({"id": id, "kind": kind, "name": names[placed % names.size()] + ("" if placed < names.size() else " " + ["di Sopra", "di Sotto", "di Levante", "di Mezzo"][placed % 4]),
				"x": x, "y": y, "used": -99, "comp": "", "prod": g[placed % g.size()], "owner": "", "guard": 0, "stock": 0.0})
			id += 1
			placed += 1

static func _near_sea(c: Campaign, x: float, y: float) -> bool:
	for k in 8:
		var a := TAU * k / 8.0
		if c.height(x + cos(a) * 12.0, y + sin(a) * 12.0) < -0.02:
			return true
	return false

static func _near_river(c: Campaign, x: float, y: float) -> float:
	var best := INF
	for rv in c.rivers:
		for p in (rv as PackedVector2Array):
			best = minf(best, p.distance_to(Vector2(x, y)))
	return best

# ---------------------------------------------------------------- daily life of the markets

static func new_day(c: Campaign) -> void:
	var day := c.day()
	for t in c.towns:
		if not t.has("stock"):
			continue
		_produce(c, t)
	_works_day(c)
	_bank_day(c, day)
	_orders_day(c, day)
	if day % 7 == 0:
		_new_orders(c)
	_gossip(c)

## the market settles back to what the town is: its trades heap up what it makes, its people eat
## into what it lacks, and what a merchant has changed fades in a couple of weeks
static func _produce(c: Campaign, t: Dictionary) -> void:
	var st: Dictionary = t["stock"]
	var closed: bool = t.get("port", false) and Eventi.sea_closed(c)
	for g in Borghi.GOODS:
		var e := Borghi.equilibrium(t, g)
		if closed and LUXURY.has(g):
			e *= 0.4
		var now := float(st.get(g, 0.0))
		st[g] = now + (e - now) * 0.07
	Borghi._prices(c, t)

static func duty(c: Campaign, t: Dictionary) -> float:
	return _duty(c, t) * (1.0 - minf(0.8, Eroe.fx(c, "duty")))

static func _duty(c: Campaign, t: Dictionary) -> float:
	var f: String = t["f"]
	if f == "player" or f == c.vassal_of or f == "bandits":
		return 0.0
	if Politica.has(c, f, "dogane"):
		return 0.12
	if int(c.rep.get(f, 0)) < -10:
		return 0.1
	return 0.05

## the guilds' esteem grows; a guild man makes more of every good deed
static func credit(c: Campaign, n: int) -> void:
	var f := float(c.bank.get("guild_f", 0.0)) + n * Eroe.fx(c, "guild")
	var extra := int(f)
	c.bank["guild_f"] = f - extra
	c.guild += n + extra

static func rank(c: Campaign) -> int:
	var r := 0
	for k in RANK_AT.size():
		if c.guild >= RANK_AT[k]:
			r = k
	return r

static func rank_name(c: Campaign) -> String:
	return RANKS[rank(c)]

## guild discount on what you buy
static func discount(c: Campaign) -> float:
	return 0.02 * rank(c)

# ---------------------------------------------------------------- the ledger

## remember what this town's market asks today
static func record(c: Campaign, t: Dictionary) -> void:
	if not t.has("prices") or t.get("kind", "town") != "town":
		return
	var seen := {}
	for g in t["stock"]:
		seen[g] = int(float(t["stock"][g]))
	c.ledger[int(t["id"])] = {"d": c.day(), "p": (t["prices"] as Dictionary).duplicate(), "s": seen}

## merchants met on the road bring news of the prices elsewhere
static func _gossip(c: Campaign) -> void:
	var m := c.me()
	var chance := 0.25 + Eroe.fx(c, "gossip") + 0.08 * rank(c)
	if c.rng.randf() > chance:
		return
	var near: Array = []
	for t in c.towns:
		if t.has("prices") and t.get("kind", "town") == "town" and Vector2(t["x"], t["y"]).distance_to(Vector2(m["x"], m["y"])) < 320.0:
			near.append(t)
	if near.is_empty():
		return
	record(c, near[c.rng.randi() % near.size()])

static func age(c: Campaign, tid: int) -> int:
	if not c.ledger.has(tid):
		return 9999
	return c.day() - int(c.ledger[tid]["d"])

static func known_price(c: Campaign, tid: int, g: String) -> int:
	if not c.ledger.has(tid):
		return -1
	return int((c.ledger[tid]["p"] as Dictionary).get(g, -1))

## word of mouth about one good in one town (a shortage, a fair)
static func rumour(c: Campaign, t: Dictionary, g: String) -> void:
	var tid := int(t["id"])
	if not c.ledger.has(tid):
		c.ledger[tid] = {"d": c.day(), "p": {}, "s": {}}
	var e: Dictionary = c.ledger[tid]
	(e["p"] as Dictionary)[g] = Borghi.price(t, g)
	(e.get_or_add("s", {}) as Dictionary)[g] = int(float(t["stock"].get(g, 0.0)))

## what a load would earn between two markets as you remember them, unit by unit: every bale
## bought raises the price here, every bale sold lowers it there. Returns {n, cost, revenue}
static func load_plan(c: Campaign, a: int, b: int, g: String, room: int, purse: int) -> Dictionary:
	var ta: Dictionary = c.towns[a]
	var tb: Dictionary = c.towns[b]
	var sa := _seen_stock(c, a, g)
	var sb := _seen_stock(c, b, g)
	var f := Cronache.factors(c)
	var keep := 1.0 - duty(c, tb)
	var n := 0
	var cost := 0
	var revenue := 0
	while (n + 1) * Cronache.weight(g) <= room and sa >= 1.0:
		var buy := int(ceil(Borghi.price_at(ta, g, sa) * f.x))
		var sell := int(Borghi.price_at(tb, g, sb + 1.0) * f.y * keep)
		if sell <= buy or cost + buy > purse:
			break
		cost += buy
		revenue += sell
		sa -= 1.0
		sb += 1.0
		n += 1
	return {"n": n, "cost": cost, "revenue": revenue}

static func _seen_stock(c: Campaign, tid: int, g: String) -> float:
	var e: Dictionary = c.ledger.get(tid, {})
	if e.has("s"):
		return float((e["s"] as Dictionary).get(g, 0.0))
	return Borghi.equilibrium(c.towns[tid], g)

## days of march along the roads from one town to another
static func travel_days(c: Campaign, a: int, b: int) -> float:
	return Strade.road_length(c, a, b) / (Cronache.march_speed(c) * 24.0)

## the best loads to carry, from what you know, with the carts and money you have:
## [{good, from, to, n, cost, revenue, profit, buy, sell, unit, days, per_day, age}]
static func routes(c: Campaign, max_n := 10, from_only := -1, room := -1, purse := -1) -> Array:
	if room < 0:
		room = Cronache.capacity(c)
	if purse < 0:
		purse = maxi(300, c.gold)
	var found: Array = []
	var f := Cronache.factors(c)
	var ids: Array = c.ledger.keys()
	for a in ids:
		if from_only >= 0 and int(a) != from_only:
			continue
		var ta: Dictionary = c.towns[int(a)]
		if c.hostile_to_player(ta["f"]) and ta["f"] != "player":
			continue
		for b in ids:
			if a == b:
				continue
			var tb: Dictionary = c.towns[int(b)]
			if c.hostile_to_player(tb["f"]) and tb["f"] != "player":
				continue
			var dist := Vector2(ta["x"], ta["y"]).distance_to(Vector2(tb["x"], tb["y"]))
			var keep := 1.0 - duty(c, tb)
			for g in Borghi.GOODS:
				var pa := known_price(c, int(a), g)
				var pb := known_price(c, int(b), g)
				if pa <= 0 or pb <= 0:
					continue
				var unit := pb * f.y * keep - pa * f.x
				if unit <= 2.0:
					continue
				var rough := unit * minf(float(room) / Cronache.weight(g), _seen_stock(c, int(a), g) * 0.6)
				found.append([rough / (2.0 + dist / 160.0), g, int(a), int(b)])
	found.sort_custom(func(x, y): return x[0] > y[0])
	# only the most promising are worked out in full
	var out: Array = []
	var per := {}
	for k in mini(found.size(), 8 * max_n):
		var g: String = found[k][1]
		if int(per.get(g, 0)) >= 2:
			continue
		var a: int = found[k][2]
		var b: int = found[k][3]
		var p := load_plan(c, a, b, g, room, purse)
		var profit := int(p["revenue"]) - int(p["cost"])
		if int(p["n"]) <= 0 or profit < 10:
			continue
		per[g] = int(per.get(g, 0)) + 1
		var days := travel_days(c, a, b)
		var n := int(p["n"])
		out.append({"good": g, "from": a, "to": b, "n": n, "cost": int(p["cost"]), "revenue": int(p["revenue"]), "profit": profit,
			"buy": int(p["cost"]) / n, "sell": int(p["revenue"]) / n, "unit": profit / n, "days": days, "per_day": profit / (0.5 + days),
			"age": maxi(age(c, a), age(c, b))})
	out.sort_custom(func(x, y): return float(x["per_day"]) > float(y["per_day"]))
	return out.slice(0, max_n)

## where, among the markets you know, a good sells best: {town, price, days, age} or {}
static func best_market(c: Campaign, g: String, from: int) -> Dictionary:
	var f := Cronache.factors(c)
	var best := {}
	var score := 0.0
	for k in c.ledger:
		var tid := int(k)
		var t: Dictionary = c.towns[tid]
		if tid == from or (c.hostile_to_player(t["f"]) and t["f"] != "player"):
			continue
		var p := int(known_price(c, tid, g) * f.y * (1.0 - duty(c, t)))
		var d := Vector2(t["x"], t["y"]).distance_to(Vector2(c.towns[from]["x"], c.towns[from]["y"])) if from >= 0 else 0.0
		var s := p / (1.0 + d / 1500.0)
		if p > 0 and s > score:
			score = s
			best = {"town": tid, "price": p, "age": age(c, tid)}
	if not best.is_empty() and from >= 0:
		best["days"] = travel_days(c, from, int(best["town"]))
	return best

# ---------------------------------------------------------------- beasts of burden
const BEASTS := {
	"mulo": {"name": "Mulo", "cost": 90, "room": 18, "keep": 1, "desc": "Porta 18 carichi, mangia poco."},
	"carro": {"name": "Carro", "cost": 380, "room": 60, "keep": 4, "desc": "Porta 60 carichi, ma rallenta la marcia."},
}

static func beasts(c: Campaign, kind: String) -> int:
	return c.mules if kind == "mulo" else c.wagons

static func beast_limit(c: Campaign, kind: String) -> int:
	return 12 + 4 * Regno.tier(c) if kind == "mulo" else 2 + 2 * Regno.tier(c)

static func buy_beast(c: Campaign, kind: String) -> String:
	if beasts(c, kind) >= beast_limit(c, kind):
		return "Il clan non può mantenerne altri."
	var cost := int(BEASTS[kind]["cost"])
	if c.gold < cost:
		return "Oro insufficiente."
	c.gold -= cost
	if kind == "mulo":
		c.mules += 1
	else:
		c.wagons += 1
	return ""

static func sell_beast(c: Campaign, kind: String) -> String:
	if beasts(c, kind) <= 0:
		return "Non ne avete."
	if Cronache.cargo_count(c) > Cronache.capacity(c) - int(BEASTS[kind]["room"]):
		return "Prima alleggerite il carico."
	c.gold += int(BEASTS[kind]["cost"]) / 2
	if kind == "mulo":
		c.mules -= 1
	else:
		c.wagons -= 1
	return ""

static func beasts_keep(c: Campaign) -> int:
	return c.mules * int(BEASTS["mulo"]["keep"]) + c.wagons * int(BEASTS["carro"]["keep"])

## remember what the loads cost, to say what a sale earns (call before adding them to the cargo)
static func note_cost(c: Campaign, g: String, n: int, gold: int) -> void:
	var had := int(c.cargo.get(g, 0))
	var before := float(c.paid.get(g, float(gold) / maxi(1, n)))
	c.paid[g] = (before * had + gold) / maxi(1, had + n)

## what beasts and caravans cost every day
static func transport_keep(c: Campaign) -> int:
	var tot := beasts_keep(c)
	for p in c.parties:
		if p["kind"] == "caravan" and p.get("own", false) and not p.get("gone", false):
			tot += 5 + 5 * int(p.get("guards", 0))
	return tot

## a rout: part of the load is left on the road, and now and then a wagon with it
static func rout(c: Campaign) -> void:
	var lost := 0
	for g in c.cargo.keys():
		var n := int(ceil(int(c.cargo[g]) / 3.0))
		c.cargo[g] = int(c.cargo[g]) - n
		lost += n
		if int(c.cargo[g]) <= 0:
			c.cargo.erase(g)
	if c.wagons > 0 and c.rng.randf() < 0.4:
		c.wagons -= 1
		lost += 1
	if lost > 0:
		c._note("Nella fuga avete abbandonato parte del carico.")

# ---------------------------------------------------------------- the guild's commissions

static func _new_orders(c: Campaign) -> void:
	var towns := c.towns.filter(func(t): return t.get("kind", "town") == "town")
	if towns.size() < 2:
		return
	var open := {}
	for o in c.orders:
		if not o.get("taken", false):
			open[int(o["town"])] = int(open.get(int(o["town"]), 0)) + 1
	for from in towns:
		if int(open.get(int(from["id"]), 0)) >= 2 or c.rng.randf() > 0.5:
			continue
		# the guild sends goods to a town not too far away
		var near := towns.filter(func(t): return t != from and Vector2(t["x"], t["y"]).distance_to(Vector2(from["x"], from["y"])) < 420.0)
		if near.is_empty():
			continue
		var to: Dictionary = near[c.rng.randi() % near.size()]
		var wants: Array = to.get("want", [])
		var g: String = wants[c.rng.randi() % wants.size()] if not wants.is_empty() else "panno"
		var dist := Vector2(from["x"], from["y"]).distance_to(Vector2(to["x"], to["y"]))
		var qty := clampi(int(Borghi.depth(to, g) * c.rng.randf_range(0.2, 0.45)) + 4 * rank(c), 6, 70)
		var base := float(Borghi.GOODS[g]["base"])
		var reward := int(base * qty * (1.5 + dist / 900.0) * (1.0 + 0.08 * rank(c)))
		c.next_id += 1
		c.orders.append({"id": c.next_id, "town": int(from["id"]), "to": int(to["id"]), "good": g, "qty": qty,
			"until": c.day() + 12 + int(dist / 40.0), "reward": reward, "taken": false})

static func orders_at(c: Campaign, tid: int) -> Array:
	return c.orders.filter(func(o): return int(o["town"]) == tid and not o.get("taken", false))

static func take_order(c: Campaign, oid: int) -> String:
	for o in c.orders:
		if int(o["id"]) == oid:
			if o.get("taken", false):
				return "Già presa."
			if c.orders.filter(func(q): return q.get("taken", false)).size() >= 3 + rank(c):
				return "La gilda non vi affida altre commesse finché non consegnate quelle in corso."
			o["taken"] = true
			return ""
	return "Commessa sparita."

## deliver at the destination town: the goods leave your carts, the reward is paid
static func deliver(c: Campaign, oid: int, tid: int) -> String:
	for o in c.orders:
		if int(o["id"]) != oid or not o.get("taken", false):
			continue
		if int(o["to"]) != tid:
			return "La consegna va fatta a %s." % c.towns[int(o["to"])]["name"]
		var have := int(c.cargo.get(o["good"], 0))
		if have < int(o["qty"]):
			return "Vi mancano %d %s." % [int(o["qty"]) - have, Borghi.GOOD_NAME[o["good"]].to_lower()]
		c.cargo[o["good"]] = have - int(o["qty"])
		if int(c.cargo[o["good"]]) <= 0:
			c.cargo.erase(o["good"])
		c.gold += int(o["reward"])
		Ambizioni.count(c, "trade", maxi(0, int(o["reward"]) - int(round(float(c.paid.get(o["good"], 0.0)) * int(o["qty"])))))
		credit(c, 3)
		Eroe.learn(c, 6.0)
		c._note("Commessa consegnata a %s: %d fiorini dalla gilda.", [c.towns[tid]["name"], int(o["reward"])])
		c.orders.erase(o)
		return ""
	return "Commessa sconosciuta."

static func _orders_day(c: Campaign, day: int) -> void:
	for o in c.orders.duplicate():
		if day > int(o["until"]):
			if o.get("taken", false):
				c.guild = maxi(0, c.guild - 4)
				c._note("Commessa mancata: la gilda se ne ricorderà.")
			c.orders.erase(o)

static func taken_orders(c: Campaign) -> Array:
	return c.orders.filter(func(o): return o.get("taken", false))

# ---------------------------------------------------------------- banks

static func banks(c: Campaign) -> Array:
	return c.towns.filter(func(t): return t.get("bank", false))

static func loan_limit(c: Campaign) -> int:
	return 400 + c.renown * 4 + c.guild * 25 + rank(c) * 600

static func deposit(c: Campaign, amount: int) -> String:
	if amount <= 0 or c.gold < amount:
		return "Oro insufficiente."
	c.gold -= amount
	c.bank["dep"] = int(c.bank["dep"]) + amount
	return ""

static func withdraw(c: Campaign, amount: int) -> String:
	amount = mini(amount, int(c.bank["dep"]))
	if amount <= 0:
		return "Il conto è vuoto."
	c.bank["dep"] = int(c.bank["dep"]) - amount
	c.gold += amount
	return ""

static func borrow(c: Campaign, amount: int, t: Dictionary) -> String:
	if int(c.bank["loan"]) + amount > loan_limit(c):
		return "Il banco non vi presta tanto: il limite è %d." % loan_limit(c)
	if amount <= 0:
		return ""
	c.bank["loan"] = int(c.bank["loan"]) + amount
	c.bank["due"] = c.day() + 60
	c.bank["from"] = t["f"]
	c.gold += amount
	return ""

static func repay(c: Campaign, amount: int) -> String:
	amount = mini(amount, mini(c.gold, int(c.bank["loan"])))
	if amount <= 0:
		return "Niente da rendere, o niente con cui farlo."
	c.gold -= amount
	c.bank["loan"] = int(c.bank["loan"]) - amount
	if int(c.bank["loan"]) <= 0:
		c.bank["due"] = 0
		credit(c, 1)
	return ""

static func _bank_day(c: Campaign, day: int) -> void:
	if day % 7 != 0:
		return
	var dep := int(c.bank.get("dep", 0))
	if dep > 0:
		c.bank["dep"] = dep + int(minf(dep * 0.01, 200.0) * (1.0 + Eroe.fx(c, "bank")))
	var loan := int(c.bank.get("loan", 0))
	if loan > 0:
		c.bank["loan"] = loan + maxi(1, int(loan * 0.03 * (1.0 - minf(0.7, Eroe.fx(c, "bank")))))
		if day > int(c.bank.get("due", 0)):
			var f := str(c.bank.get("from", ""))
			if f != "":
				c.rep[f] = int(c.rep.get(f, 0)) - 3
			c.guild = maxi(0, c.guild - 2)
			c._note("Il banco reclama il prestito scaduto: la vostra fama di pagatori ne soffre.")
			if day > int(c.bank["due"]) + 30 and dep > 0:
				var seize := mini(dep, int(c.bank["loan"]))
				c.bank["dep"] = dep - seize
				c.bank["loan"] = int(c.bank["loan"]) - seize
				c._note("Il banco trattiene %d fiorini dal vostro conto per il debito.", [seize])

# ---------------------------------------------------------------- ships

static func at_port(c: Campaign) -> Dictionary:
	var m := c.me()
	for t in c.towns:
		if t.get("port", false) and Vector2(t["x"], t["y"]).distance_to(Vector2(m["x"], m["y"])) < 14.0:
			return t
	return {}

static func sail_days(a: Dictionary, b: Dictionary) -> int:
	return maxi(1, int(ceil(Vector2(a["x"], a["y"]).distance_to(Vector2(b["x"], b["y"])) / 110.0)))

static func sail_cost(c: Campaign, a: Dictionary, b: Dictionary) -> int:
	var d := Vector2(a["x"], a["y"]).distance_to(Vector2(b["x"], b["y"]))
	return int(d * 0.35 + c.men(c.me()) * 0.6 + Cronache.cargo_count(c) * 0.5)

## board a ship: pay, spend the days at sea, land in the other port (storms and pirates on the way)
static func sail(c: Campaign, b: Dictionary) -> String:
	var a := at_port(c)
	if a.is_empty():
		return "Non siete in un porto."
	if not b.get("port", false) or a == b:
		return "Là non si arriva per mare."
	if Eventi.sea_closed(c):
		return "Il mare è in tempesta: nessuna nave lascia il porto."
	if c.hostile_to_player(b["f"]) and b["f"] != "player":
		return "Nessun capitano vi porta in un porto nemico."
	var cost := sail_cost(c, a, b)
	if c.gold < cost:
		return "Il nolo costa %d fiorini." % cost
	c.gold -= cost
	var days := sail_days(a, b)
	var winter := Cronache.season(c) == "Inverno"
	if c.rng.randf() < (0.18 if winter else 0.06):
		days += 1
		_lose_cargo(c, 0.1)
		c._note("Una burrasca allunga la traversata e guasta parte del carico.")
	if c.rng.randf() < 0.07:
		if c.men(c.me()) >= 80:
			c.gain_renown(2)
			c._note("I pirati abbordano la nave, ma la compagnia li ricaccia in mare.")
		else:
			_lose_cargo(c, 0.3)
			c.gold = int(c.gold * 0.9)
			c._note("I pirati abbordano la nave e si portano via parte del carico e della cassa.")
	for k in days:
		c.hours += 24.0
		c._new_day()
	var m := c.me()
	m["x"] = float(b["x"]) + 6.0
	m["y"] = float(b["y"]) + 6.0
	m["tx"] = m["x"]
	m["ty"] = m["y"]
	c._note("La compagnia sbarca a %s dopo %d giorni di mare.", [b["name"], days])
	return ""

static func _lose_cargo(c: Campaign, frac: float) -> void:
	for g in c.cargo.keys():
		c.cargo[g] = int(c.cargo[g] * (1.0 - frac))
		if int(c.cargo[g]) <= 0:
			c.cargo.erase(g)

# ---------------------------------------------------------------- warehouses

static func can_store(c: Campaign, t: Dictionary) -> bool:
	if t["f"] == "player" or t.get("fondaco", false):
		return true
	for w in c.workshops:
		if int(w["town"]) == int(t["id"]):
			return true
	return false

static func store(c: Campaign, t: Dictionary, g: String, qty: int) -> String:
	if not can_store(c, t):
		return "Vi serve una bottega o un feudo in città per tenere un magazzino."
	var key := str(t["id"])
	var box: Dictionary = c.stored.get_or_add(key, {})
	if qty > 0:
		var n := mini(qty, int(c.cargo.get(g, 0)))
		if n <= 0:
			return "Non ne avete sui carri."
		c.cargo[g] = int(c.cargo[g]) - n
		if int(c.cargo[g]) <= 0:
			c.cargo.erase(g)
		box[g] = int(box.get(g, 0)) + n
	else:
		var n2 := mini(-qty, int(box.get(g, 0)))
		if n2 <= 0:
			return "Nel magazzino non ce n'è."
		n2 = mini(n2, Cronache.room_for(c, g))
		if n2 <= 0:
			return "I carri sono pieni."
		box[g] = int(box[g]) - n2
		if int(box[g]) <= 0:
			box.erase(g)
		c.cargo[g] = int(c.cargo.get(g, 0)) + n2
	return ""

# ---------------------------------------------------------------- places of work

static func is_work(s: Dictionary) -> bool:
	return WORK.has(s.get("kind", ""))

static func nearest_town(c: Campaign, x: float, y: float) -> Dictionary:
	var best: Dictionary = c.towns[0]
	var bd := INF
	for t in c.towns:
		var d := Vector2(t["x"], t["y"]).distance_to(Vector2(x, y))
		if d < bd and t.get("kind", "town") == "town":
			bd = d
			best = t
	return best

## goods bought at the source: cheaper than any market
static func source_price(c: Campaign, s: Dictionary) -> int:
	var t := nearest_town(c, s["x"], s["y"])
	Borghi.ensure_town(c, t)
	return maxi(1, int(Borghi.price(t, s["prod"]) * (0.45 if s.get("owner", "") == "player" else 0.65)))

static func buy_at_source(c: Campaign, s: Dictionary, qty: int) -> String:
	var have := int(float(s.get("stock", 0.0)))
	qty = mini(qty, have)
	if qty <= 0:
		return "Non c'è nulla di pronto da vendere."
	qty = mini(qty, Cronache.room_for(c, s["prod"]))
	if qty <= 0:
		return "I carri sono pieni."
	var cost := source_price(c, s) * qty
	if c.gold < cost:
		return "Oro insufficiente."
	c.gold -= cost
	s["stock"] = float(s["stock"]) - qty
	note_cost(c, s["prod"], qty, cost)
	c.cargo[s["prod"]] = int(c.cargo.get(s["prod"], 0)) + qty
	return ""

static func work_cost(s: Dictionary) -> int:
	return int(WORK[s["kind"]]["cost"])

static func buy_work(c: Campaign, s: Dictionary) -> String:
	if s.get("owner", "") == "player":
		return "È già vostra."
	var cost := work_cost(s)
	if c.gold < cost:
		return "Costa %d fiorini." % cost
	c.gold -= cost
	s["owner"] = "player"
	c.holdings.append(int(s["id"]))
	c.gain_renown(1)
	c._note("Avete comprato %s.", [s["name"]])
	return ""

static func guard_cost(s: Dictionary) -> int:
	return 300 + 300 * int(s.get("guard", 0))

static func hire_guards(c: Campaign, s: Dictionary) -> String:
	if int(s.get("guard", 0)) >= 3:
		return "Le guardie bastano."
	var cost := guard_cost(s)
	if c.gold < cost:
		return "Oro insufficiente."
	c.gold -= cost
	s["guard"] = int(s.get("guard", 0)) + 1
	return ""

## daily: every place of work makes its goods; yours sell them to the nearest town (or fill your warehouse there)
static func _works_day(c: Campaign) -> void:
	var income := 0
	for s in c.sites:
		if not is_work(s):
			continue
		var rate := float(WORK[s["kind"]]["rate"]) * Eventi.work_mult(c, s)
		if s.get("raided", 0) > c.day():
			continue
		s["stock"] = minf(float(s.get("stock", 0.0)) + rate, 60.0)
		if s.get("owner", "") != "player":
			continue
		# bandits come for unguarded works
		if c.rng.randf() < 0.012 * (3 - int(s.get("guard", 0))):
			s["raided"] = c.day() + 5
			s["stock"] = 0.0
			c._note("I briganti hanno razziato %s: il lavoro è fermo per qualche giorno.", [s["name"]])
			continue
		var t := nearest_town(c, s["x"], s["y"])
		Borghi.ensure_town(c, t)
		var n := int(float(s["stock"]) * 0.8)
		if n <= 0:
			continue
		s["stock"] = float(s["stock"]) - n
		if s.get("keep", false) and can_store(c, t):
			var box: Dictionary = c.stored.get_or_add(str(t["id"]), {})
			box[s["prod"]] = int(box.get(s["prod"], 0)) + n
		else:
			income += int(Borghi.price(t, s["prod"]) * 0.7 * n * (1.0 + Eroe.fx(c, "holdings")))
			t["stock"][s["prod"]] = float(t["stock"].get(s["prod"], 0.0)) + n
	if income > 0:
		c.gold += income
	c.set_meta("works_income", income)

static func holdings_income(c: Campaign) -> int:
	var tot := 0
	for s in c.sites:
		if is_work(s) and s.get("owner", "") == "player":
			var t := nearest_town(c, s["x"], s["y"])
			Borghi.ensure_town(c, t)
			tot += int(Borghi.price(t, s["prod"]) * 0.7 * float(WORK[s["kind"]]["rate"]) * 0.8 * (1.0 + Eroe.fx(c, "holdings")))
	return tot

# ---------------------------------------------------------------- your caravans

const CARAVAN_REACH := 700.0

## room on the caravan's mules
static func caravan_room(c: Campaign) -> int:
	return 60 + 20 * Regno.tier(c) + int(Eroe.fx(c, "caravan"))

## the next leg of one of your caravans. With a fixed route it goes back and forth carrying that
## good (and whatever pays on the way home); without one it buys where it stands what sells best
## within a few days' march, from the prices you know. It only buys what will earn.
static func caravan_leg(c: Campaign, cv: Dictionary) -> void:
	var here := c._nearest_town_id(Vector2(cv["x"], cv["y"]), 40.0)
	var room := caravan_room(c)
	var capital := int(cv.get("capital", 600))
	var route: Dictionary = cv.get("route", {})
	var to := -1
	var good := ""
	if here >= 0:
		var t: Dictionary = c.towns[here]
		Borghi.ensure_town(c, t)
		record(c, t)
		if not route.is_empty():
			if here == int(route["a"]):
				to = int(route["b"])
				good = str(route["good"])
			else:
				to = int(route["a"])
				good = _best_load(c, here, to, room, capital)
		else:
			for r in routes(c, 8, here, room, capital):
				var b: Dictionary = c.towns[int(r["to"])]
				if Vector2(b["x"], b["y"]).distance_to(Vector2(t["x"], t["y"])) < CARAVAN_REACH:
					to = int(r["to"])
					good = r["good"]
					break
			if to < 0:
				# no known route: carry a speciality to a town that lacks it
				for g in t.get("spec", []):
					for b2 in c.towns:
						if b2.get("kind", "town") == "town" and (b2.get("want", []) as Array).has(g) and not c.hostile_to_player(b2["f"]) \
							and Vector2(b2["x"], b2["y"]).distance_to(Vector2(t["x"], t["y"])) < CARAVAN_REACH:
							to = int(b2["id"])
							good = g
							break
					if to >= 0:
						break
	elif not route.is_empty():
		to = int(route["a"])
	if to < 0 or to == here:
		var ok := c.towns.filter(func(o): return o.get("kind", "town") == "town" and int(o["id"]) != here and not c.hostile_to_player(o["f"]) \
			and Vector2(o["x"], o["y"]).distance_to(Vector2(cv["x"], cv["y"])) < CARAVAN_REACH)
		if ok.is_empty():
			ok = c.towns.filter(func(o): return o.get("kind", "town") == "town" and int(o["id"]) != here)
		to = int(ok[c.rng.randi_range(0, ok.size() - 1)]["id"])
		good = ""
	var dest: Dictionary = c.towns[to]
	Borghi.ensure_town(c, dest)
	var qty := 0
	var cost := 0
	if here >= 0 and good != "":
		var src: Dictionary = c.towns[here]
		var stock := float(src["stock"].get(good, 0.0))
		var sink := float(dest["stock"].get(good, 0.0))
		var keep := 1.0 - duty(c, dest)
		while (qty + 1) * Cronache.weight(good) <= room and stock >= 1.0:
			var buy := Borghi.price_at(src, good, stock)
			if cost + buy > capital or Borghi.price_at(dest, good, sink + 1.0) * 0.92 * keep <= buy:
				break
			cost += buy
			stock -= 1.0
			sink += 1.0
			qty += 1
		src["stock"][good] = stock
		src["prices"][good] = Borghi.price(src, good)
	cv["goal"] = "trade"
	cv["goal_id"] = to
	cv["good"] = good if good != "" else "grano"
	cv["qty"] = qty
	cv["cost"] = cost
	cv["from"] = here
	cv["tx"] = float(dest["x"]) + 3.0
	cv["ty"] = float(dest["y"]) + 3.0

static func _best_load(c: Campaign, a: int, b: int, room: int, purse: int) -> String:
	var best := ""
	var gain := 0
	for g in Borghi.GOODS:
		if known_price(c, a, g) <= 0 or known_price(c, b, g) <= 0:
			continue
		var p := load_plan(c, a, b, g, room, purse)
		if int(p["revenue"]) - int(p["cost"]) > gain:
			gain = int(p["revenue"]) - int(p["cost"])
			best = g
	return best

## what one of your caravans earns when it arrives: the load sold at the market, less the duty
## and what it cost
static func caravan_profit(c: Campaign, cv: Dictionary, t: Dictionary) -> int:
	var g: String = cv.get("good", "grano")
	var qty := int(cv.get("qty", 0))
	cv["trips"] = int(cv.get("trips", 0)) + 1
	if qty <= 0:
		record(c, t)
		return 0
	var stock := float(t["stock"].get(g, 0.0))
	var keep := 1.0 - duty(c, t)
	var revenue := 0
	for k in qty:
		revenue += int(Borghi.price_at(t, g, stock + k + 1.0) * 0.92 * keep)
	var prof := revenue - int(cv.get("cost", 0))
	t["stock"][g] = stock + qty
	t["prices"][g] = Borghi.price(t, g)
	cv["earned"] = int(cv.get("earned", 0)) + prof
	cv["qty"] = 0
	record(c, t)
	return prof

# ---------------------------------------------------------------- trading posts and smuggling

const FONDACO_COST := 800

## a trading post: a warehouse of your own in a town where you have nothing else
static func buy_fondaco(c: Campaign, t: Dictionary) -> String:
	if t.get("fondaco", false):
		return "Il fondaco è già vostro."
	if c.gold < FONDACO_COST:
		return "Un fondaco costa %d fiorini." % FONDACO_COST
	c.gold -= FONDACO_COST
	t["fondaco"] = true
	credit(c, 1)
	c._note("La compagnia apre un fondaco a %s.", [t["name"]])
	return ""

## selling out of sight of the customs men: no duty and a better price, but if you are caught the
## goods are seized, you pay a fine and the realm thinks less of you
static func smuggle(c: Campaign, t: Dictionary, g: String, qty: int) -> String:
	var have := mini(qty, int(c.cargo.get(g, 0)))
	if have <= 0:
		return "Non ne avete."
	var risk := 0.12 + 0.05 * float(have) / 10.0 - Eroe.fx(c, "duty") * 0.12 - Eroe.fx(c, "gossip") * 0.1
	if Politica.has(c, t["f"], "dogane"):
		risk += 0.1
	c.cargo[g] = int(c.cargo[g]) - have
	if int(c.cargo[g]) <= 0:
		c.cargo.erase(g)
	if c.rng.randf() < clampf(risk, 0.05, 0.6):
		var fine := 30 + have * 6
		c.gold = maxi(0, c.gold - fine)
		c.rep[t["f"]] = int(c.rep.get(t["f"], 0)) - 4
		c._note("I gabellieri di %s vi colgono a contrabbandare: merce sequestrata e %d fiorini di multa.", [t["name"], fine])
		return "Presi! Merce sequestrata e multa di %d." % fine
	var stock := float(t["stock"].get(g, 0.0))
	var f := Cronache.factors(c)
	for k in have:
		c.gold += int(Borghi.price_at(t, g, stock + k + 1.0) * minf(1.05, f.y * 1.15))
	t["stock"][g] = stock + have
	t["prices"][g] = Borghi.price(t, g)
	Eroe.learn(c, have * 0.3)
	return ""

## the merchants in the tavern talk: prices of a few towns within reach
static func hear_prices(c: Campaign, t: Dictionary, n := 3) -> Array:
	var near := c.towns.filter(func(o): return o != t and o.get("kind", "town") == "town" \
		and Vector2(o["x"], o["y"]).distance_to(Vector2(t["x"], t["y"])) < 420.0)
	var heard: Array = []
	for k in mini(n, near.size()):
		var o: Dictionary = near[c.rng.randi() % near.size()]
		near.erase(o)
		Borghi.ensure_town(c, o)
		record(c, o)
		heard.append(o["name"])
	return heard

## the goods of the world: where they are made and where they are wanted (for the merchant's book)
static func good_info(c: Campaign, g: String) -> Dictionary:
	var made: Array = []
	var wanted: Array = []
	for t in c.towns:
		if (t.get("spec", []) as Array).has(g):
			made.append(t["name"])
		if (t.get("want", []) as Array).has(g):
			wanted.append(t["name"])
	var works: Array = []
	for s in c.sites:
		if is_work(s) and s.get("prod", "") == g:
			works.append(s["name"])
	var lo := INF
	var hi := 0.0
	for k in c.ledger:
		var p := known_price(c, int(k), g)
		if p > 0:
			lo = minf(lo, p)
			hi = maxf(hi, p)
	return {"made": made, "wanted": wanted, "works": works, "lo": -1 if lo == INF else int(lo), "hi": int(hi)}
