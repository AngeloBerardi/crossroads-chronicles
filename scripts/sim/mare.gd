class_name Mare
extends RefCounted
## The seas of the world: harbours, a passage paid on a merchant ship or a ship of your own, the
## routes over the water (round the back of the world when that is shorter), storms and pirates on
## the way, and what you have already set eyes on. Pure and static; state on c.voyage, c.ship, c.seen.

const CELL := 16.0                # the sea grid
const GW := 360                   # sea cells once round the world
const GH := 181
const SEEN := 80.0                # the grid of what has been seen
const SW := 72
const SH := 36
const KNOTS := 17.0               # map units an hour under a fair wind
const SIGHT := 230.0              # how far the eye reads the land from a march or a deck

const SHIPS := {
	"feluca": {"name": "Feluca", "cost": 900, "keep": 3, "hold": 60, "speed": 1.15, "hardy": 0.0},
	"cocca": {"name": "Cocca", "cost": 2400, "keep": 7, "hold": 160, "speed": 1.0, "hardy": 0.35},
	"caracca": {"name": "Caracca", "cost": 6000, "keep": 16, "hold": 600, "speed": 0.94, "hardy": 0.65},
}

static func init(c: Campaign) -> void:
	c.voyage = {}
	c.ship = {}
	c.seen = PackedByteArray()
	c.seen.resize(SW * SH)
	var m := c.me()
	reveal(c, Vector2(m["x"], m["y"]), 430.0)

static func load_fix(c: Campaign, d: Dictionary) -> void:
	c.voyage = d.get("voyage", {})
	if not c.voyage.is_empty():
		for k in ["to", "day", "from"]:
			c.voyage[k] = int(c.voyage.get(k, -1))
	c.ship = d.get("ship", {})
	c.seen = Marshalls.base64_to_raw(str(d.get("seen", "")))
	if c.seen.size() != SW * SH:
		c.seen = PackedByteArray()
		c.seen.resize(SW * SH)

# ---------------------------------------------------------------- what you have seen

static func reveal(c: Campaign, p: Vector2, radius: float) -> void:
	if c.seen.size() != SW * SH:
		return
	var i0 := int(floor((p.x - radius) / SEEN))
	var i1 := int(ceil((p.x + radius) / SEEN))
	for j in range(maxi(0, int((p.y - radius) / SEEN)), mini(SH - 1, int((p.y + radius) / SEEN)) + 1):
		for i in range(i0, i1 + 1):
			var centre := Vector2((i + 0.5) * SEEN, (j + 0.5) * SEEN)
			if centre.distance_to(p) <= radius:
				c.seen[j * SW + posmod(i, SW)] = 1

## a look around, from wherever you are (cheap: only when you have moved a little)
static func look(c: Campaign, p: Vector2, far := 1.0) -> void:
	if p.distance_squared_to(c.last_look) < 400.0:
		return
	c.last_look = p
	reveal(c, p, SIGHT * far * (1.0 + Eroe.fx(c, "sight")))

static func known(c: Campaign, p: Vector2) -> bool:
	if c.seen.size() != SW * SH:
		return true
	var i := posmod(int(floor(p.x / SEEN)), SW)
	var j := clampi(int(floor(p.y / SEEN)), 0, SH - 1)
	return c.seen[j * SW + i] == 1

## how much of a land is on your charts (0..1)
static func charted(c: Campaign, li: int) -> float:
	var all := 0
	var got := 0
	for t in c.towns:
		if int(t.get("land", 0)) == li:
			all += 1
			if known(c, Vector2(t["x"], t["y"])):
				got += 1
	return float(got) / maxf(1.0, all)

static func chart_cost(c: Campaign, li: int) -> int:
	return int((180 + int(Mappa.LANDS[li]["towns"]) * 14) * (1.0 - minf(0.5, Eroe.fx(c, "fare"))))

## the shipmasters sell a chart of a whole land
static func buy_chart(c: Campaign, li: int) -> String:
	if at_port(c).is_empty():
		return "Non siete in un porto."
	var cost := chart_cost(c, li)
	if c.gold < cost:
		return "La carta nautica costa %d fiorini." % cost
	c.gold -= cost
	for t in c.towns:
		if int(t.get("land", 0)) == li:
			reveal(c, Vector2(t["x"], t["y"]), 150.0)
	c._note("Ora avete le carte di una terra lontana: %s.", [Mappa.LANDS[li]["name"]])
	return ""

# ---------------------------------------------------------------- routes

## the open sea on the ship grid: the lakes inland are not part of it
static func _ocean(c: Campaign) -> PackedByteArray:
	var wet := PackedByteArray()
	wet.resize(GW * GH)
	for j in GH:
		var y := j * CELL
		if y < Mappa.ICE or y > Mappa.H - Mappa.ICE:
			continue
		for i in GW:
			wet[j * GW + i] = 1 if c.height(i * CELL, y) < -0.01 else 0
	# flood from every cell not yet visited and keep the largest sheet of water (value 2)
	var best := PackedInt32Array()
	var mark := PackedByteArray()
	mark.resize(GW * GH)
	for start in GW * GH:
		if wet[start] == 0 or mark[start] == 1:
			continue
		var todo := PackedInt32Array([start])
		mark[start] = 1
		var head := 0
		while head < todo.size():
			var k := todo[head]
			head += 1
			var i := k % GW
			var j := k / GW
			for n in [j * GW + (i + 1) % GW, j * GW + (i + GW - 1) % GW, k - GW, k + GW]:
				if n >= 0 and n < GW * GH and wet[n] == 1 and mark[n] == 0:
					mark[n] = 1
					todo.append(n)
		if todo.size() > best.size():
			best = todo
	var out := PackedByteArray()
	out.resize(GW * GH)
	for k in best:
		out[k] = 1
	return out

## how far the open sea lies from a point
static func sea_distance(c: Campaign, p: Vector2) -> float:
	var w := _water(c, p)
	return Mappa.world_dist(p, Vector2(w) * CELL) if w.x >= 0 else INF

## the grid the ships find their way on: two copies of the world side by side, so that a route
## can run off one edge of the map and come back on the other
static func grid(c: Campaign) -> AStarGrid2D:
	if c.sea != null:
		return c.sea
	var wet := _ocean(c)
	var a := AStarGrid2D.new()
	a.region = Rect2i(0, 0, GW * 2, GH)
	a.cell_size = Vector2(CELL, CELL)
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	a.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.update()
	a.fill_solid_region(a.region, true)
	for j in GH:
		for i in GW:
			if wet[j * GW + i] == 0:
				continue
			# ships keep off the rocks when they can
			var shore := wet[j * GW + (i + 1) % GW] == 0 or wet[j * GW + (i + GW - 1) % GW] == 0 \
				or wet[maxi(0, j - 1) * GW + i] == 0 or wet[mini(GH - 1, j + 1) * GW + i] == 0
			for copy in 2:
				var id := Vector2i(i + copy * GW, j)
				a.set_point_solid(id, false)
				if shore:
					a.set_point_weight_scale(id, 1.5)
	c.sea = a
	return a

## the sea cell nearest to a point ((-1,-1) if the sea is far)
static func _water(c: Campaign, p: Vector2) -> Vector2i:
	var a := grid(c)
	var id := Vector2i(posmod(int(round(p.x / CELL)), GW), clampi(int(round(p.y / CELL)), 0, GH - 1))
	for r in range(0, 30):
		var best := Vector2i(-1, -1)
		var bd := INF
		for o in range(-r, r + 1):
			for q in [Vector2i(o, -r), Vector2i(o, r), Vector2i(-r, o), Vector2i(r, o)]:
				var n: Vector2i = id + q
				if n.y < 0 or n.y >= GH:
					continue
				var w := Vector2i(posmod(n.x, GW), n.y)
				if a.is_point_solid(w):
					continue
				var d := Vector2(n - id).length_squared()
				if d < bd:
					bd = d
					best = w
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)

## the water off a point on the shore
static func quay(c: Campaign, p: Vector2) -> Vector2:
	var w := _water(c, p)
	return Vector2(w) * CELL if w.x >= 0 else p

## the way by sea from near a to near b. The points run on past the edges of the map when the
## route goes round the back of the world (take their x modulo Mappa.W to place them).
static func route(c: Campaign, a: Vector2, b: Vector2) -> PackedVector2Array:
	var from := _water(c, a)
	var to := _water(c, b)
	if from.x < 0 or to.x < 0:
		return PackedVector2Array()
	var d := posmod(to.x - from.x + GW / 2, GW) - GW / 2
	var start := from
	if start.x + d < 0:
		start.x += GW
	var goal := Vector2i(clampi(start.x + d, 0, GW * 2 - 1), to.y)
	var pts: PackedVector2Array = grid(c).get_point_path(start, goal)
	if pts.is_empty():
		return PackedVector2Array()
	var off: float = round((pts[0].x - a.x) / Mappa.W) * Mappa.W
	for k in pts.size():
		pts[k].x -= off
	if pts.size() == 1:
		pts.append(pts[0])
	return pts

static func length(pts: PackedVector2Array) -> float:
	var d := 0.0
	for k in pts.size() - 1:
		d += pts[k].distance_to(pts[k + 1])
	return d

## map units an hour with this ship (a hired one if none is given)
static func speed(c: Campaign, kind := "") -> float:
	var s := KNOTS * (1.0 + Eroe.fx(c, "sea_speed"))
	if kind != "":
		s *= float(SHIPS[kind]["speed"])
	if Cronache.season(c) == "Inverno":
		s *= 0.85
	return s

static func days_for(c: Campaign, dist: float, kind := "") -> int:
	return maxi(1, int(ceil(dist / (speed(c, kind) * 24.0))))

# ---------------------------------------------------------------- harbours and passages

static func at_port(c: Campaign) -> Dictionary:
	if not c.voyage.is_empty():
		return {}
	var m := c.me()
	for t in c.towns:
		if t.get("port", false) and absf(t["x"] - m["x"]) < 16.0 and Vector2(t["x"], t["y"]).distance_to(Vector2(m["x"], m["y"])) < 16.0:
			return t
	return {}

## the harbours a shipmaster offers from here: the ones on your charts, the nearest first, and one
## for every land you have not seen yet
static func destinations(c: Campaign, most := 14) -> Array:
	var a := at_port(c)
	if a.is_empty():
		return []
	var here := Vector2(a["x"], a["y"])
	var ports := Strade.ports(c).filter(func(t): return t != a)
	ports.sort_custom(func(x, y): return Mappa.world_dist(here, Vector2(x["x"], x["y"])) < Mappa.world_dist(here, Vector2(y["x"], y["y"])))
	var out: Array = []
	var unknown := {}
	var per_land := {}
	for t in ports:
		var li := int(t.get("land", 0))
		if known(c, Vector2(t["x"], t["y"])):
			if int(per_land.get(li, 0)) < (6 if li == int(a.get("land", 0)) else 3):
				per_land[li] = int(per_land.get(li, 0)) + 1
				out.append(t)
		elif not unknown.has(li):
			unknown[li] = t
	if out.size() > most:
		out = out.slice(0, most)
	for li in unknown:
		if not per_land.has(li):
			out.append(unknown[li])
	return out

static func fare(c: Campaign, dist: float) -> int:
	var cost := dist * 0.22 + c.men(c.me()) * 0.6 + Cronache.cargo_count(c) * 0.5
	return int(cost * (1.0 - minf(0.6, Eroe.fx(c, "fare"))))

## why no merchant takes you to this harbour ("" if one does)
static func refusal(c: Campaign, b: Dictionary) -> String:
	var a := at_port(c)
	if a.is_empty():
		return "Non siete in un porto."
	if not b.get("port", false) or a == b:
		return "Là non si arriva per mare."
	if Eventi.sea_closed(c):
		return "Il mare è in tempesta: nessuna nave lascia il porto."
	if b["f"] != "player" and c.hostile_to_player(b["f"]):
		return "Nessun capitano vi porta in un porto nemico."
	return ""

## take passage on a merchant ship ("" when the crossing begins)
static func sail(c: Campaign, tid: int) -> String:
	var b: Dictionary = c.towns[tid]
	var why := refusal(c, b)
	if why != "":
		return why
	var a := at_port(c)
	var pts := route(c, Vector2(a["x"], a["y"]), Vector2(b["x"], b["y"]))
	if pts.size() < 2:
		return "Nessuna rotta arriva fin là."
	var cost := fare(c, length(pts))
	if c.gold < cost:
		return "Il nolo costa %d fiorini." % cost
	c.gold -= cost
	_embark(c, pts, tid, Mappa.snap(c, Vector2(float(b["x"]) + 6.0, float(b["y"]) + 6.0), int(b.get("land", 0))), "")
	c._note("La compagnia si imbarca per %s.", [b["name"]])
	return ""

# ---------------------------------------------------------------- your own ship

static func price(c: Campaign, kind: String) -> int:
	return int(int(SHIPS[kind]["cost"]) * (1.0 - minf(0.3, Eroe.fx(c, "fare") * 0.5)))

static func buy(c: Campaign, kind: String) -> String:
	var a := at_port(c)
	if a.is_empty():
		return "Non siete in un porto."
	if not c.ship.is_empty():
		return "Avete già una nave."
	var cost := price(c, kind)
	if c.gold < cost:
		return "La nave costa %d fiorini." % cost
	c.gold -= cost
	var q := quay(c, Vector2(a["x"], a["y"]))
	c.ship = {"kind": kind, "x": q.x, "y": q.y}
	c._note("La compagnia ha ora una nave: %s.", [SHIPS[kind]["name"]])
	return ""

static func sell(c: Campaign) -> String:
	if at_port(c).is_empty() or not near_ship(c):
		return "La nave si vende dove è ormeggiata, in un porto."
	c.gold += price(c, str(c.ship["kind"])) / 2
	c.ship = {}
	return ""

static func near_ship(c: Campaign) -> bool:
	if c.ship.is_empty() or not c.voyage.is_empty():
		return false
	var m := c.me()
	return Mappa.world_dist(Vector2(m["x"], m["y"]), Vector2(c.ship["x"], c.ship["y"])) < 48.0

static func fetch_cost(c: Campaign) -> int:
	var m := c.me()
	return int(40.0 + Mappa.world_dist(Vector2(m["x"], m["y"]), Vector2(c.ship["x"], c.ship["y"])) * 0.06)

## a crew brings your ship round to the harbour you are in
static func fetch(c: Campaign) -> String:
	var a := at_port(c)
	if a.is_empty() or c.ship.is_empty():
		return "Non siete in un porto."
	var cost := fetch_cost(c)
	if c.gold < cost:
		return "L'equipaggio chiede %d fiorini." % cost
	c.gold -= cost
	var q := quay(c, Vector2(a["x"], a["y"]))
	c.ship["x"] = q.x
	c.ship["y"] = q.y
	c._note("La nave vi raggiunge a %s.", [a["name"]])
	return ""

## where your ship would put you ashore near a point: {at, route, land} or {why}
static func landfall(c: Campaign, to: Vector2) -> Dictionary:
	if c.ship.is_empty():
		return {"why": "Non avete una nave."}
	if not near_ship(c):
		return {"why": "La nave non è qui."}
	if c.men(c.me()) > int(SHIPS[str(c.ship["kind"])]["hold"]):
		return {"why": "La compagnia è troppo grande per la vostra nave."}
	var at := Mappa.snap(c, to)
	var li := Mappa.land_at(c, at)
	if li < 0:
		return {"why": "Là non c'è approdo."}
	var pts := route(c, Vector2(c.ship["x"], c.ship["y"]), at)
	if pts.size() < 2:
		return {"why": "Nessuna rotta arriva fin là."}
	var last := pts[pts.size() - 1]
	var landing := Mappa.snap(c, Vector2(Mappa.wrap_x(last.x), last.y).lerp(at, 0.35), li)
	if Mappa.world_dist(landing, at) > 220.0:
		return {"why": "Troppo lontano dal mare per sbarcare."}
	return {"at": landing, "route": pts, "land": li}

## set sail in your own ship for a point of any coast
static func sail_own(c: Campaign, to: Vector2) -> String:
	var plan := landfall(c, to)
	if plan.has("why"):
		return plan["why"]
	if Eventi.sea_closed(c):
		return "Il mare è in tempesta: nessuna nave lascia il porto."
	_embark(c, plan["route"], -1, plan["at"], str(c.ship["kind"]))
	c._note("La compagnia salpa sulla propria nave.")
	return ""

# ---------------------------------------------------------------- the crossing

static func _embark(c: Campaign, pts: PackedVector2Array, tid: int, landing: Vector2, kind: String) -> void:
	var list: Array = []
	for p in pts:
		list.append([p.x, p.y])
	Politica.disband(c)      # the lords of your army do not follow you over the water
	Assedi.lift(c)
	c.pending = -1
	c.voyage = {"pts": list, "done": 0.0, "len": length(pts), "to": tid, "lx": landing.x, "ly": landing.y,
		"ship": kind, "day": c.day(), "from": c.home_land()}
	var m := c.me()
	m.erase("way")
	m.erase("way_to")
	m["x"] = Mappa.wrap_x(pts[0].x)
	m["y"] = pts[0].y
	m["tx"] = m["x"]
	m["ty"] = m["y"]

## the ship's place a given way along its route (x not wrapped), and which way it heads
static func along(v: Dictionary, done: float) -> Array:
	var pts: Array = v["pts"]
	var left := clampf(done, 0.0, float(v["len"]))
	for k in pts.size() - 1:
		var a := Vector2(float(pts[k][0]), float(pts[k][1]))
		var b := Vector2(float(pts[k + 1][0]), float(pts[k + 1][1]))
		var d := a.distance_to(b)
		if left <= d and d > 0.0:
			return [a.lerp(b, left / d), (b - a) / d]
		left -= d
	var z := Vector2(float(pts[-1][0]), float(pts[-1][1]))
	return [z, Vector2.RIGHT]

## the hours of a crossing; true when something needs the captain (pirates, or land ho)
static func advance(c: Campaign, dh: float) -> bool:
	var v: Dictionary = c.voyage
	if v.has("fight"):
		return true
	v["done"] = float(v["done"]) + speed(c, str(v["ship"])) * dh
	var now := along(v, float(v["done"]))
	var p: Vector2 = now[0]
	var m := c.me()
	m["x"] = Mappa.wrap_x(p.x)
	m["y"] = p.y
	m["tx"] = m["x"]
	m["ty"] = m["y"]
	look(c, Vector2(m["x"], m["y"]), 1.3)
	if float(v["done"]) >= float(v["len"]):
		_land(c)
		return true
	if c.day() != int(v["day"]):
		v["day"] = c.day()
		if _day_at_sea(c):
			c.sea_event.emit("pirati")
			return true
	return false

## one day on the water: stores, storms, pirates. True if pirates close in.
static func _day_at_sea(c: Campaign) -> bool:
	var v: Dictionary = c.voyage
	var kind := str(v["ship"])
	var hardy := float(SHIPS[kind]["hardy"]) if kind != "" else 0.3
	# a well kept hold wastes less
	c.food += int(Cronache.food_per_day(c) * minf(0.6, Eroe.fx(c, "sea_food")))
	var winter := Cronache.season(c) == "Inverno"
	var storm := (0.16 if winter else 0.06) * (1.0 - minf(0.85, Eroe.fx(c, "storm"))) * (1.0 - hardy)
	if c.rng.randf() < storm:
		v["done"] = maxf(0.0, float(v["done"]) - speed(c, kind) * 9.0)
		Commercio._lose_cargo(c, 0.1)
		if hardy < 0.3:
			for r in c.me()["regs"]:
				r["men"] = maxi(1, int(r["men"]) - int(ceil(int(r["men"]) * 0.03)))
		c._note("Una burrasca allunga la traversata e guasta parte del carico.")
	var raid := 0.07 * (1.0 - minf(0.85, Eroe.fx(c, "pirate"))) * (1.0 - hardy * 0.4) * (0.5 if c.men(c.me()) > 250 else 1.0)
	if c.rng.randf() < raid:
		v["fight"] = {"strength": c.rng.randf_range(0.5, 1.05)}
		return true
	return false

static func _land(c: Campaign) -> void:
	var v: Dictionary = c.voyage
	var at := Vector2(float(v["lx"]), float(v["ly"]))
	var li := maxi(0, Mappa.land_at(c, at))
	var m := c.me()
	var last := along(v, float(v["len"]))[0] as Vector2
	if str(v["ship"]) != "" and not c.ship.is_empty():
		c.ship["x"] = Mappa.wrap_x(last.x)
		c.ship["y"] = last.y
	m["x"] = at.x
	m["y"] = at.y
	m["tx"] = at.x
	m["ty"] = at.y
	m["land"] = li
	# your companions' squads sailed with you
	for p in c.parties:
		if p["kind"] == "clan":
			p["land"] = li
			p["x"] = at.x + 8.0
			p["y"] = at.y + 8.0
			p["tx"] = p["x"]
			p["ty"] = p["y"]
	var tid := int(v["to"])
	var from := int(v["from"])
	c.voyage = {}
	c.last_look = Vector2(-1e6, -1e6)
	look(c, at, 1.2)
	if tid >= 0:
		c._note("La compagnia sbarca a %s.", [c.towns[tid]["name"]])
	else:
		c._note("La compagnia sbarca sulle coste: %s.", [Mappa.LANDS[li]["name"]])
	if li != from and not c.deeds.has("terra_%d" % li):
		Ambizioni.count(c, "terra_%d" % li)
		if li != Mappa.HOME:
			c.gain_renown(8)

# ---------------------------------------------------------------- pirates

## the pirates alongside, as a party the battle can be fought against
static func pirates(c: Campaign) -> Dictionary:
	var k := float(c.voyage.get("fight", {}).get("strength", 0.8))
	var men := maxi(14, int(c.men(c.me()) * k))
	var regs: Array = []
	for row in [["marines", 0.45], ["javelin", 0.25], ["xbows", 0.18], ["handgunners", 0.12]]:
		regs.append({"type": row[0], "men": maxi(3, int(round(men * float(row[1])))), "xp": 1})
	var p := c._party("bandit", "bandits", "Pirati", c.me()["x"], c.me()["y"], regs, false, 1)
	p["goal"] = "board"
	p["pirate"] = true
	return p

static func toll(c: Campaign) -> int:
	return int(80 + c.men(c.me()) * 1.4 + Cronache.cargo_count(c) * 1.0)

## buy them off
static func pay(c: Campaign) -> bool:
	var sum := toll(c)
	if c.gold < sum or c.voyage.is_empty():
		return false
	c.gold -= sum
	c.voyage.erase("fight")
	c._note("Pagate il pedaggio ai pirati: %d fiorini.", [sum])
	return true

static func flee_chance(c: Campaign) -> float:
	var kind := str(c.voyage.get("ship", ""))
	var quick := (float(SHIPS[kind]["speed"]) - 1.0) * 1.5 if kind != "" else 0.0
	return clampf(0.4 + quick + Eroe.fx(c, "escape") + Eroe.fx(c, "sea_speed"), 0.1, 0.9)

## crowd on sail; true if you shake them off
static func flee(c: Campaign) -> bool:
	if c.voyage.is_empty():
		return false
	if c.rng.randf() < flee_chance(c):
		c.voyage.erase("fight")
		c._note("A vele spiegate vi lasciate i pirati di poppa.")
		return true
	return false
