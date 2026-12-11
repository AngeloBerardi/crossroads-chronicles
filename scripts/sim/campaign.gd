class_name Campaign
extends RefCounted
## The campaign map: realms, towns, lords, brigands and your company. Pure logic, seeded, saved as JSON.
## You are a condottiero: you sell your sword with contracts (condotte), and the realms rise and fall.

const VERSION := 5            # v5: a whole planet with its continents, climates and seas
signal encounter(pid: int)
signal note(text: String)   # template (Italian key); args in chron

var seed := 1
var hours := 8.0
var heights := PackedFloat32Array()
var towns: Array = []        # {id,name,x,y,f,garrison,pool:{type:men},prosper}
var parties: Array = []      # {id,kind,f,name,x,y,tx,ty,regs,captain,rank,goal,goal_id,wait}
var gold := 400
var rep := {}                # faction -> standing with you
var wars := {}               # "a|b" -> true
var contract := {}           # {f, until, pay, bounty}
var next_id := 1
var rng := RandomNumberGenerator.new()
var chron: Array = []   # [{d, t, a}] notes for the chronicle
var pending := -1            # party id of the encounter waiting for an answer
var renown := 0
var war_since := {}           # "a|b" -> day the war began
var rivers: Array = []        # PackedVector2Array per river (from the seed, not saved)
var roads: Array = []         # {a, b, pts, kind} (rebuilt from the seed, not saved: see Strade)
var bridges: Array = []
var road_grid := PackedByteArray()
var land := PackedByteArray()  # 1 + the land every walkable cell belongs to (Mappa, not saved)
var owner_grid := PackedByteArray()  # 1 + the land whose shores a cell is part of, walkable or not
var temp := PackedFloat32Array()     # how warm and how wet every cell is (Mappa.biome)
var moist := PackedFloat32Array()
var voyage := {}              # the crossing under way (see Mare)
var ship := {}                # your own ship: {kind, x, y} (see Mare)
var seen := PackedByteArray()  # the parts of the world you have set eyes on (see Mare)
var sea: AStarGrid2D           # the grid the ships find their way on (not saved)
var last_look := Vector2(-1e6, -1e6)
signal sea_event(kind: String)
var nav: AStarGrid2D            # the marching grid (not saved)
# trade and the wider world (Commercio, Eventi)
var ledger := {}              # town id -> {d: day seen, p: {good: price}}
var orders: Array = []        # guild commissions: {id, town, good, qty, to, until, reward, taken}
var guild := 0                # standing with the merchants' guilds
var bank := {}                # {dep, loan, due, from}
var holdings: Array = []      # places of work you own: site ids
var news: Array = []          # world events: {kind, town, good, until, d}
var stored := {}              # goods kept in your warehouses: "town" -> {good: qty}
# Cronache: provisions, weather, kit, goods, companions, sites, allies, road events
var food := 60
var weather := "Sereno"
var equip := {}
var cargo := {}
var mules := 0                 # beasts of burden (Commercio)
var wagons := 0
var paid := {}                 # good -> what a load on the carts cost on average
# goals and fortune (Ambizioni, Sorte)
var deeds := {}                # what the captain has done, counted
var ambitions := {}            # path -> steps reached
var follow := "passi"          # the path shown on the map
var victory := ""              # a road just walked to its end, waiting to be told
var wound := 0                 # days before the captain is whole again
var captive := {}              # {by, f, ransom, tries} while a prisoner
var companions: Array = []
var allies: Array = []
var maps := 0
var sites: Array = []
var event := -1               # road encounter waiting for a choice
signal road_event(ev: int)
# the condottiero
var hero := {"name": "Il Capitano", "lvl": 1, "xp": 0, "origin": "mercenario", "sk": {}}
# the living world (Mondo)
var lords := {}               # "name|realm" -> {trait, rel, met}
var prisoners := {}           # unit type -> men
var quests: Array = []
var workshops: Array = []
var targets := {}             # realm -> town id its marshal is aiming at
var fallen: Array = []
var vassal_of := ""
# lordship (Regno)
var feast := {}
var court := {}
var spouse := ""
var crime := {}
# the hero, the stores and the realm politics (Eroe, Armeria, Politica)
var inv := {}                 # item id -> count (the company's stores)
var gear := {}                # captain slot -> item id
var shops := {}               # "town|week" -> stock
var influence := 0
var influence_f := 0.0
var policies := {}            # realm -> [policy ids]
var army := {}                # {lords: [party ids], cohesion}
var morale := 60.0            # the company's mood (0..100)
# the people of the world (Nobili, Borghi)
var heroes: Array = []         # lords, ladies, children: index = id
var clans: Array = []          # index = id; 0 is the player's
var lord_prisoners: Array = [] # hero ids you hold
var notables: Array = []       # the people who matter in towns and villages
var decisions: Array = []      # votes open in your realm
var siege_camp := {}          # your camp: {town, days, eng, queue, wall, aim, hunger, asked} (see Assedi)
var alarm := -1               # a town of yours just came under siege (the map shows it)
var moved_today := false
var last_loot: Array = []      # items picked up in the last battle
var diff := 1                 # 0 Recluta, 1 Condottiero, 2 Leggenda
const DIFF_FX := [{"ai": -1, "loot": 1.25, "upkeep": 0.8, "lords": 0.85}, {"ai": 0, "loot": 1.0, "upkeep": 1.0, "lords": 1.0}, {"ai": 1, "loot": 0.85, "upkeep": 1.15, "lords": 1.2}]
const SKILLS := ["comando", "tattica", "commercio", "carisma", "forza", "cavalcare"]

func new_game(p_seed: int, opts := {}) -> void:
	seed = p_seed
	rng.seed = p_seed
	diff = int(opts.get("diff", 1))
	hero["name"] = str(opts.get("name", "Il Capitano"))
	hero["origin"] = str(opts.get("origin", "mercenario"))
	hero["look"] = Aspetto.fix(opts.get("look", Aspetto.standard()))
	_terrain()
	_towns()
	for f in _realms():
		rep[f] = 0
	# some wars to begin with, on every land with neighbours to quarrel with: nobody on two
	# fronts if it can be helped
	for li in Mappa.LANDS.size():
		var here: Array = Mappa.LANDS[li]["realms"]
		var want := 4 if li == Mappa.HOME else (1 if here.size() > 1 else 0)
		var made := 0
		for k in 80:
			if made >= want:
				break
			var fa: String = here[rng.randi_range(0, here.size() - 1)]
			var fb: String = here[rng.randi_range(0, here.size() - 1)]
			if fa != fb and neighbours(fa, fb) and not wars.get(_wk(fa, fb), false) and wars_of(fa) < (1 if k < 40 else 2) and wars_of(fb) < (1 if k < 40 else 2):
				wars[_wk(fa, fb)] = true
				war_since[_wk(fa, fb)] = 1
				made += 1
	# you start in a corner of the home land, by one of its outlying towns
	var t: Dictionary = _starting_town()
	var at := _land_near(float(t["x"]) + 6.0, float(t["y"]) + 6.0, 4.0)
	# a handful of men behind a banner: everything else has to be earned
	var me := _party("player", "player", "La Compagnia", at.x, at.y, [
		{"type": "recruit", "men": 8, "xp": 0, "px": 0}, {"type": "militia", "men": 4, "xp": 1, "px": 0},
		{"type": "archers", "men": 3, "xp": 0, "px": 0}], true, 1)
	me["id"] = 0
	Mare.init(self)
	var fs := _realms()
	for f in fs:
		_spawn_king(f)
		var owned := towns.filter(func(t): return t["f"] == f).size()
		for k in 2 + owned / 2:
			_spawn_lord(f)
	# castles go to the realm's lords
	for cs in towns:
		if cs["kind"] == "castle":
			var cf: String = cs["f"]
			var ls := parties.filter(func(p): return p["kind"] == "lord" and p["f"] == cf and not p.get("king", false))
			if not ls.is_empty():
				cs["owner"] = ls[rng.randi_range(0, ls.size() - 1)]["name"]
	for li in Mappa.LANDS.size():
		var n := 16 if li == Mappa.HOME else maxi(2, int(Mappa.LANDS[li]["towns"]) / 3)
		for k in n:
			_spawn_bandits(li)
	Cronache.init(self)
	Commercio.init(self)
	Mondo.init(self)
	Nobili.init(self)
	Borghi.init(self)
	Regno.init(self)
	Eroe.create(self, hero["origin"])
	Armeria.ensure(self)
	Politica.ensure(self)
	match hero["origin"]:
		"veterano":
			me()["regs"].append({"type": "spears", "men": 4, "xp": 2, "px": 0})
			hero["tal"] = {"disciplina": 1}
		"mercante":
			gold += 400
			food += 40
			mules = 3
			cargo["vino"] = 16
		"nobile":
			gear["cavallo"] = "corsiero"
			gear["corpo"] = "cotta"
			gear["arma1"] = "spada_arme"
			gear["arma2"] = "scudo_goccia"
			for f in _realms():
				rep[f] = 5
	_note("La compagnia è pronta. Cerca una condotta in città.")

func _realms() -> Array:
	return DB.REALMS

func _wk(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a

func at_war(a: String, b: String) -> bool:
	if a == b:
		return false
	if a == "bandits" or b == "bandits":
		return true
	if a == "player":
		return hostile_to_player(b)
	if b == "player":
		return hostile_to_player(a)
	return wars.get(_wk(a, b), false)

func hostile_to_player(f: String) -> bool:
	if f == "bandits":
		return true
	if f == "player":
		return false
	if allies.has(f) or f == vassal_of:
		return false
	for a in allies:
		if wars.get(_wk(a, f), false):
			return true
	if not contract.is_empty():
		if contract["f"] == f:
			return false
		if wars.get(_wk(contract["f"], f), false):
			return true
	return rep.get(f, 0) < -15

func day() -> int:
	return int(hours / 24.0) + 1

func me() -> Dictionary:
	return parties[0]

# ---------------------------------------------------------------- map
## the grid of the world, then the rivers that carve it, then every sizeable piece of each land
## joined up (the marching grid is laid with the roads)
func _terrain() -> void:
	var g := Mappa.build(seed)
	heights = g["h"]
	owner_grid = g["owner"]
	temp = g["temp"]
	moist = g["moist"]
	_rivers()
	heights = Mappa.connect_land(heights, owner_grid)
	land = PackedByteArray()
	Mappa.label_lands(self)

## rivers run downhill from the high ground to the sea (drawn on the map; fords everywhere)
func _rivers() -> void:
	rivers = []
	var NX := Mappa.NX
	var NY := Mappa.NY
	var sh := Mappa.shapes(seed)
	var srcs: Array = []
	for j in range(4, NY - 4, 3):
		for i in range(4, NX - 4, 3):
			var h := heights[j * NX + i]
			if h > 0.4 and h < 0.6 and owner_grid[j * NX + i] > 0:
				srcs.append(Vector2i(i, j))
	srcs.sort_custom(func(a, b): return heights[a.y * NX + a.x] > heights[b.y * NX + b.x])
	var used := {}
	var count := {}
	for p: Vector2i in srcs:
		var li := int(owner_grid[p.y * NX + p.x]) - 1
		var most := int(Mappa.LANDS[li]["towns"]) / 3 + 1
		if int(count.get(li, 0)) >= most or used.has(p / 8):
			continue
		var centre: Vector2 = sh[li]["at"] / Mappa.CELL
		var path := PackedVector2Array()
		var cur := p
		for stp in 300:
			path.append(Vector2(cur) * Mappa.CELL)
			if heights[cur.y * NX + cur.x] < -0.01:
				break
			var best := cur
			var bh := heights[cur.y * NX + cur.x]
			for oy in [-1, 0, 1]:
				for ox in [-1, 0, 1]:
					var q := Vector2i(clampi(cur.x + ox, 0, NX - 1), clampi(cur.y + oy, 0, NY - 1))
					var hq := heights[q.y * NX + q.x]
					if hq < bh:
						bh = hq
						best = q
			if best == cur:
				# a hollow: dig through it, away from the heart of the land, so the river goes on
				heights[cur.y * NX + cur.x] -= 0.02
				var nxt := cur + Vector2i(1 if cur.x > centre.x else -1, 1 if cur.y > centre.y else -1)
				best = Vector2i(clampi(nxt.x, 0, NX - 1), clampi(nxt.y, 0, NY - 1))
			cur = best
		if path.size() > 6 and heights[cur.y * NX + cur.x] < 0.0:
			rivers.append(path)
			used[p / 8] = true
			count[li] = int(count.get(li, 0)) + 1
			# the valley the river carves
			for v in path:
				var id := Mappa.cell_of(v)
				if heights[id.y * NX + id.x] > 0.03:
					heights[id.y * NX + id.x] -= 0.015

func neighbours(a: String, b: String) -> bool:
	for t in towns:
		if t["f"] != a:
			continue
		for u in towns:
			if u["f"] == b and u.get("land", 0) == t.get("land", 0) and Vector2(t["x"], t["y"]).distance_to(Vector2(u["x"], u["y"])) < 170.0:
				return true
	return false

func height(x: float, y: float) -> float:
	var fx := clampf(x / Mappa.CELL, 0.0, Mappa.NX - 1.001)
	var fy := clampf(y / Mappa.CELL, 0.0, Mappa.NY - 1.001)
	var i := int(fx)
	var j := int(fy)
	var tx := fx - i
	var ty := fy - j
	var k := j * Mappa.NX + i
	return lerpf(lerpf(heights[k], heights[k + 1], tx), lerpf(heights[k + Mappa.NX], heights[k + Mappa.NX + 1], tx), ty)

func passable(x: float, y: float) -> bool:
	if x < 2.0 or y < 2.0 or x > Mappa.W - 2.0 or y > Mappa.H - 2.0:
		return false
	var h := height(x, y)
	return h > 0.0 and h < Mappa.HIGH

## towns and castles on every land, their capitals far apart, each settlement to the capital
## nearest by road so that the realms hold together
func _towns() -> void:
	var sh := Mappa.shapes(seed)
	for li in Mappa.LANDS.size():
		var L: Dictionary = Mappa.LANDS[li]
		var book: Dictionary = DB.PLACE_NAMES.get(L["id"], {"towns": DB.TOWN_NAMES, "castles": DB.CASTLE_NAMES})
		var at: Vector2 = sh[li]["at"]
		var r: Vector2 = sh[li]["r"] * 1.5
		var apart := 100.0 if int(L["towns"]) > 8 else 66.0
		for kind in ["town", "castle"]:
			var want := int(L["towns" if kind == "town" else "castles"])
			var names: Array = book["towns" if kind == "town" else "castles"]
			var made := 0
			for tries in 12000:
				if made >= want:
					break
				var x := rng.randf_range(maxf(30.0, at.x - r.x), minf(Mappa.W - 30.0, at.x + r.x))
				var y := rng.randf_range(maxf(30.0, at.y - r.y), minf(Mappa.H - 30.0, at.y + r.y))
				var h := height(x, y)
				if h < (0.05 if kind == "town" else 0.1) or h > (0.4 if kind == "town" else 0.5) or not Mappa.reachable(self, x, y, li):
					continue
				var gap := apart if kind == "town" else apart * 0.6
				# a land too crowded for the rule gets its places a little closer together
				if tries > 6000:
					gap *= 0.7
				var ok := true
				for t in towns:
					if Vector2(t["x"], t["y"]).distance_to(Vector2(x, y)) < gap:
						ok = false
						break
				if ok:
					var rec := {"id": towns.size(), "kind": kind, "name": names[made % names.size()], "x": x, "y": y, "f": "", "land": li,
						"garrison": 90 if kind == "town" else 60, "pool": {}, "prosper": 1.0 if kind == "town" else 0.8, "owner": ""}
					towns.append(rec)
					made += 1
		var fs: Array = L["realms"]
		var only := towns.filter(func(t): return t["land"] == li and t["kind"] == "town")
		if only.is_empty():
			continue
		var caps: Array = [only[0]]
		while caps.size() < mini(fs.size(), only.size()):
			var best: Dictionary = only[0]
			var bd := -1.0
			for t in only:
				var md := 1e9
				for cp in caps:
					md = minf(md, Vector2(t["x"], t["y"]).distance_to(Vector2(cp["x"], cp["y"])))
				if md > bd:
					bd = md
					best = t
			caps.append(best)
		for k in caps.size():
			caps[k]["capital"] = fs[k]
	Strade.build(self)
	var reach := {}
	for t in towns:
		if t.has("capital"):
			reach[t["capital"]] = Strade.distances(self, int(t["id"]))
	for li in Mappa.LANDS.size():
		_share_out(li, reach)
	for t in towns:
		_refill(t)

## each town goes to the capital nearest by road, then the borders are pushed until no realm of
## the land is born much larger than the others
func _share_out(li: int, reach: Dictionary) -> void:
	var fs: Array = (Mappa.LANDS[li]["realms"] as Array).filter(func(f): return reach.has(f))
	var mine := towns.filter(func(t): return t["land"] == li)
	if fs.is_empty() or mine.is_empty():
		return
	var pull := {}
	for f in fs:
		pull[f] = 1.0
	var fair := float(mine.size()) / fs.size()
	for turn in 14:
		var count := {}
		for t in mine:
			var best: String = fs[0]
			var bd := INF
			for f in fs:
				var d: float = float(reach[f].get(int(t["id"]), 1e8)) * float(pull[f])
				if d < bd:
					bd = d
					best = f
			t["f"] = best
			count[best] = int(count.get(best, 0)) + 1
		for f in fs:
			pull[f] = float(pull[f]) * (1.0 + clampf((int(count.get(f, 0)) - fair) / fair, -1.0, 1.0) * 0.16)

## one of the outlying towns of the home land: the corner your story starts from
func _starting_town() -> Dictionary:
	var sh := Mappa.shapes(seed)
	var centre: Vector2 = sh[Mappa.HOME]["at"]
	var list := towns.filter(func(t): return t["land"] == Mappa.HOME and t["kind"] == "town")
	list.sort_custom(func(a, b): return Vector2(a["x"], a["y"]).distance_squared_to(centre) > Vector2(b["x"], b["y"]).distance_squared_to(centre))
	return list[rng.randi_range(0, mini(5, list.size() - 1))]

func _spawn_king(f: String) -> void:
	var cap: Dictionary = {}
	for t in towns:
		if t.get("capital", "") == f:
			cap = t
	if cap.is_empty():
		return
	var doctrine := Schiere.doctrine_for(DB.KINGS[f])
	var regs := Schiere.host(f, doctrine, 8, rng, 1.3, 3, 3, 2)
	var p := _land_near(cap["x"], cap["y"], 8.0)
	var king := _party("lord", f, DB.KINGS[f], p.x, p.y, regs, true, 3)
	king["doctrine"] = doctrine
	king["king"] = true
	king["goal"] = "patrol"

func _refill(t: Dictionary) -> void:
	var cul: String = DB.FACTIONS.get(t["f"], DB.FACTIONS["player"])["culture"]
	var pool := {}
	var castle: bool = t.get("kind", "town") == "castle"
	for u in DB.RECRUITS[cul]["castle" if castle else "town"]:
		if rng.randf() < (0.55 if castle else 0.85):
			pool[u] = int(pool.get(u, 0)) + int(DB.UNITS[u]["men"] * rng.randf_range(0.4, 0.8) * (0.6 if castle else 1.0)) + 1
	# a capital also has the soldiers of glory of its old realm
	var g := Schiere.glory_of(t)
	if g != "":
		pool[g] = rng.randi_range(3, int(DB.UNITS[g]["men"]))
	t["pool"] = pool

# ---------------------------------------------------------------- parties
func _party(kind: String, f: String, name: String, x: float, y: float, regs: Array, captain: bool, rank: int) -> Dictionary:
	var p := {"id": next_id, "kind": kind, "f": f, "name": name, "x": x, "y": y, "tx": x, "ty": y,
		"regs": regs, "captain": captain, "rank": rank, "goal": "idle", "goal_id": -1, "wait": 0.0}
	next_id += 1
	p["land"] = maxi(0, Mappa.land_at(self, Vector2(x, y)) if Mappa.land_at(self, Vector2(x, y)) >= 0 else Mappa.region_at(self, Vector2(x, y)))
	parties.append(p)
	return p

## a random walkable point near here, on the same land
func _land_near(x: float, y: float, r: float) -> Vector2:
	var li := Mappa.land_at(self, Vector2(x, y))
	for k in 40:
		var p := Vector2(x + rng.randf_range(-r, r), y + rng.randf_range(-r, r))
		if Mappa.reachable(self, p.x, p.y, li):
			return p
	return Mappa.snap(self, Vector2(x, y), li)

func _spawn_lord(f: String) -> void:
	var mine := towns.filter(func(t): return t["f"] == f)
	if mine.is_empty():
		return
	var t: Dictionary = mine[rng.randi_range(0, mine.size() - 1)]
	var name: String = DB.LORD_NAMES[rng.randi_range(0, DB.LORD_NAMES.size() - 1)]
	var doctrine := Schiere.doctrine_for(name)
	var nr := int(rng.randi_range(3, 5) * float(DIFF_FX[diff]["lords"])) + mini(5, day() / 20)
	var rank := clampi(rng.randi_range(1, 3) + int(DIFF_FX[diff]["ai"]) + (1 if day() > 60 and rng.randf() < 0.4 else 0), 0, 3)
	var regs := Schiere.host(f, doctrine, nr, rng, 1.0, 0, 2, 1 if rng.randf() < 0.12 * rank else 0)
	var p := _land_near(t["x"], t["y"], 8.0)
	var lord := _party("lord", f, name, p.x, p.y, regs, true, rank)
	lord["doctrine"] = doctrine
	lord["goal"] = "patrol"
	if not clans.is_empty():
		var h := Nobili.free_lord(self, f)
		if not h.is_empty():
			Nobili.link(self, lord, h)
			lords["h%d" % int(h["id"])] = h
	Mondo.meet(self, lord)

## a spot out in the open country of a land, away from the towns (Vector2.INF if none is found)
func _wilds(li: int, away := 25.0) -> Vector2:
	var sh := Mappa.shapes(seed)
	var at: Vector2 = sh[li]["at"]
	var r: Vector2 = sh[li]["r"] * 1.3
	for k in 40:
		var x := clampf(rng.randf_range(at.x - r.x, at.x + r.x), 20.0, Mappa.W - 20.0)
		var y := clampf(rng.randf_range(at.y - r.y, at.y + r.y), 20.0, Mappa.H - 20.0)
		if not Mappa.reachable(self, x, y, li):
			continue
		var far := true
		for t in towns:
			if absf(t["x"] - x) < away and absf(t["y"] - y) < away:
				far = false
				break
		if far:
			return Vector2(x, y)
	return Vector2.INF

func _spawn_bandits(li := -1) -> void:
	var at := _wilds(li if li >= 0 else home_land())
	if at == Vector2.INF:
		return
	var regs: Array = [{"type": "bandits", "men": rng.randi_range(5, 14), "xp": 0}]
	if rng.randf() < 0.7:
		regs.append({"type": "brigands", "men": rng.randi_range(2, 7), "xp": 0})
	if rng.randf() < 0.4:
		regs.append({"type": "bandits", "men": rng.randi_range(5, 10), "xp": 1})
	var b := _party("bandit", "bandits", "Briganti", at.x, at.y, regs, false, 0)
	b["goal"] = "roam"

## the land the captain is on (while at sea, the one just left)
func home_land() -> int:
	return int(me().get("land", Mappa.HOME)) if not parties.is_empty() else Mappa.HOME

## who else roams the roads, between a handful of cut-throats and a lord's host
const BANDS := {
	"disertori": {"day": 3, "most": 4, "rank": 1, "captain": false},
	"predoni": {"day": 6, "most": 3, "rank": 1, "captain": false},
	"ventura": {"day": 10, "most": 3, "rank": 2, "captain": true},
}
const FREE_COMPANIES := ["Compagnia del Corvo", "Compagnia della Rosa Nera", "Compagnia del Cinghiale", "Compagnia dei Senza Terra",
	"Compagnia della Luna", "Compagnia del Cane Rosso", "Compagnia dei Fratelli del Passo"]

func _spawn_band(kind: String) -> Dictionary:
	var m := me()
	var li := home_land()
	for k in 4:
		var at := _wilds(li)
		if at == Vector2.INF or at.distance_to(Vector2(m["x"], m["y"])) < 70.0:
			continue
		var x := at.x
		var y := at.y
		# they grow as the months pass
		var g := 1.0 + minf(0.8, day() / 150.0)
		var regs: Array = []
		var name := ""
		match kind:
			"disertori":
				name = "Disertori"
				regs = [{"type": "militia", "men": int(rng.randi_range(10, 18) * g), "xp": 1}, {"type": "spears", "men": int(rng.randi_range(6, 12) * g), "xp": 1},
					{"type": "archers", "men": int(rng.randi_range(5, 10) * g), "xp": 1}]
			"predoni":
				name = "Predoni a cavallo"
				regs = [{"type": "lightcav", "men": int(rng.randi_range(8, 14) * g), "xp": 1}, {"type": "stradiots", "men": int(rng.randi_range(3, 8) * g), "xp": 1},
					{"type": "javelin", "men": int(rng.randi_range(8, 14) * g), "xp": 0}]
			"ventura":
				var taken := parties.map(func(p): return p["name"])
				var free_names := FREE_COMPANIES.filter(func(n): return not taken.has(n))
				if free_names.is_empty():
					return {}
				name = free_names[rng.randi_range(0, free_names.size() - 1)]
				regs = [{"type": "swords", "men": int(rng.randi_range(12, 22) * g), "xp": 2}, {"type": "spears", "men": int(rng.randi_range(12, 20) * g), "xp": 2},
					{"type": "xbows", "men": int(rng.randi_range(10, 16) * g), "xp": 1}, {"type": "lightcav", "men": int(rng.randi_range(5, 10) * g), "xp": 2}]
				if day() > 40:
					regs.append({"type": "halberds", "men": int(rng.randi_range(8, 14) * g), "xp": 2})
		var b := _party("bandit", "bandits", name, x, y, regs, BANDS[kind]["captain"], int(BANDS[kind]["rank"]))
		b["goal"] = "roam"
		b["band"] = kind
		b["bounty"] = 40 + men(b) * (6 if kind == "ventura" else 4)
		return b
	return {}

func _bands_day() -> void:
	for kind in BANDS:
		var d: Dictionary = BANDS[kind]
		if day() < int(d["day"]):
			continue
		var n := parties.filter(func(p): return p.get("band", "") == kind and not p.get("gone", false) and p.get("land", 0) == home_land()).size()
		if n < int(d["most"]) and rng.randf() < 0.35:
			_spawn_band(kind)

func men(p: Dictionary) -> int:
	var m := 0
	for r in p["regs"]:
		m += int(r["men"])
	return m

func power(p: Dictionary) -> float:
	return DB.army_power(p["regs"]) * (1.15 if p["captain"] else 1.0)

func speed(p: Dictionary) -> float:
	var s := 12.0
	for r in p["regs"]:
		var u: Dictionary = DB.unit(r["type"])
		s = minf(s, 10.5 if u["kind"] == "cav" else 7.5)
	# roads are quick, woods and mountains slow (the world is large: roads matter)
	s *= Strade.speed_at(self, float(p["x"]), float(p["y"]))
	if p["kind"] == "player":
		s *= 1.05 * Cronache.speed_mult(self) * (1.0 + 0.03 * Eroe.old_level(self, "cavalcare")) * (1.0 + Eroe.fx(self, "speed")) * Armeria.load_mult(self) * (1.0 - minf(0.24, wagons * 0.03))
		s *= 1.0 + minf(0.06, Eroe.sk(self, "atletica") / 3000.0)
		if wound > 0:
			s *= Sorte.HURT_PACE
		# a good scout finds the way through woods and hills
		var rough := Strade.speed_at(self, float(p["x"]), float(p["y"]))
		if rough < 1.0:
			s *= 1.0 + (1.0 / rough - 1.0) * minf(0.6, Eroe.sk(self, "esplorare") / 350.0)
	else:
		s *= Cronache.SEASON_FX[Cronache.season(self)][0]
	return s

# ---------------------------------------------------------------- time
## who is simulated step by step: the parties on the captain's land, and your own wherever they
## are. The others move a day at a time (see _far_day).
func live(p: Dictionary) -> bool:
	if p["kind"] == "player" or p.get("own", false) or p["kind"] == "clan" or p.get("follow", false):
		return true
	return voyage.is_empty() and p.get("land", 0) == home_land()

## advance time; returns true if something needs the player (encounter)
func advance(dh: float) -> bool:
	var prev_day := day()
	hours += dh
	if day() != prev_day:
		_new_day()
	if not voyage.is_empty():
		return Mare.advance(self, dh)
	var near := parties.filter(live)
	for p in near:
		_think(p, near)
		_move(p, dh)
	_ai_clashes(near, 4.0)
	Mondo.arrivals(self)
	Assedi.check_camp(self)
	var mm := me()
	Mare.look(self, Vector2(mm["x"], mm["y"]))
	if Vector2(mm["x"], mm["y"]).distance_to(Vector2(mm["tx"], mm["ty"])) > 1.0 and rng.randf() < dh * 0.012:
		event = Cronache.roll_event(self)
		road_event.emit(event)
		return true
	# encounters with the player
	var m := me()
	for p in near:
		if p["id"] == 0 or p.get("gone", false):
			continue
		if at_war("player", p["f"]) and Vector2(p["x"], p["y"]).distance_to(Vector2(m["x"], m["y"])) < 5.0:
			pending = p["id"]
			encounter.emit(p["id"])
			return true
	_sweep()
	return false

## the beaten and the vanished leave the map
func _sweep() -> void:
	for p in parties:
		if p.get("gone", false) and p.has("hero") and int(p["hero"]) < heroes.size():
			var h: Dictionary = heroes[int(p["hero"])]
			if int(h["party"]) == int(p["id"]):
				h["party"] = -1
	parties = parties.filter(func(p): return not p.get("gone", false))

## the lands far from the captain live a day at a time: everyone covers a day's march in one
## stride, and enemies that end up side by side settle it
func _far_day() -> void:
	var far := parties.filter(func(p): return not live(p) and not p.get("gone", false))
	for p in far:
		_think(p, far)
		var pos := Vector2(p["x"], p["y"])
		var tgt := Vector2(p["tx"], p["ty"])
		var d := pos.distance_to(tgt)
		if d < 0.5:
			continue
		var stride := speed(p) * 24.0
		if d <= stride:
			if passable(tgt.x, tgt.y):
				p["x"] = tgt.x
				p["y"] = tgt.y
		else:
			var q := Mappa.snap(self, pos + (tgt - pos) / d * stride, int(p.get("land", 0)))
			p["x"] = q.x
			p["y"] = q.y
		p.erase("way")
	_ai_clashes(far, 14.0)

## the next point to march to: straight when the way is open, otherwise round seas and peaks
## along the marching grid, which prefers the roads
func _way(p: Dictionary) -> Vector2:
	var tgt := Vector2(p["tx"], p["ty"])
	var pos := Vector2(p["x"], p["y"])
	var d := pos.distance_to(tgt)
	var by_road: bool = p["kind"] != "player" or p.get("road", false)
	# a long march by road never needs the straight line looked at
	if d < 1.0 or ((not by_road or d < 80.0) and Mappa.clear_line(self, pos, tgt)):
		p.erase("way")
		p.erase("way_to")
		return tgt
	var way: Array = p.get("way", [])
	var old: Array = p.get("way_to", [])
	if way.is_empty() or old.is_empty() or tgt.distance_to(Vector2(old[0], old[1])) > 6.0:
		way = Mappa.path(self, pos, tgt)
		p["way"] = way
		p["way_to"] = [tgt.x, tgt.y]
	while not way.is_empty() and pos.distance_to(Vector2(float(way[0][0]), float(way[0][1]))) < 1.5:
		way.pop_front()
	if way.is_empty():
		return tgt
	return Vector2(float(way[0][0]), float(way[0][1]))

func _move(p: Dictionary, dh: float) -> void:
	var left := speed(p) * dh
	# several waypoints can be passed in one step (long waits move in hours)
	for hop in 6:
		var pos := Vector2(p["x"], p["y"])
		var tgt := _way(p)
		var d := pos.distance_to(tgt)
		if d < 0.5 or left <= 0.05:
			return
		if p["kind"] == "player":
			moved_today = true
		var stp := minf(d, left)
		var dir := (tgt - pos) / d
		var done := false
		for a in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:
			var nd := dir.rotated(a)
			var np := pos + nd * stp
			if passable(np.x, np.y):
				p["x"] = np.x
				p["y"] = np.y
				done = true
				break
		if not done:
			# wedged against a shore: find the way afresh next time
			p.erase("way")
			return
		left -= stp

func _nearest_town_id(p: Vector2, rad: float) -> int:
	var best := -1
	var bd := rad
	for t in towns:
		var d := p.distance_to(Vector2(t["x"], t["y"]))
		if d < bd:
			bd = d
			best = int(t["id"])
	return best

func _think(p: Dictionary, around: Array = []) -> void:
	if p["kind"] == "player":
		return
	if around.is_empty():
		around = parties
	var pos := Vector2(p["x"], p["y"])
	# nobody walks over the sea: a goal on another land is dropped
	var li := int(p.get("land", 0))
	var there := Mappa.land_at(self, Vector2(p["tx"], p["ty"]))
	if there >= 0 and there != li and not p.get("follow", false):
		p["tx"] = p["x"]
		p["ty"] = p["y"]
		if p["goal"] in ["siege", "chase", "relieve"]:
			p["goal"] = "patrol"
	if p["kind"] == "clan":
		Regno.band_think(self, p)
		return
	if p.get("follow", false):
		# a lord in your army keeps close behind you
		var m := me()
		var off := Vector2(cos(p["id"] * 1.7), sin(p["id"] * 1.7)) * 4.0
		p["tx"] = float(m["x"]) + off.x
		p["ty"] = float(m["y"]) + off.y
		p["goal"] = "army"
		return
	if p["kind"] == "caravan" or p["kind"] == "villagers":
		for o in around:
			# the distance first: it is far cheaper than asking who is at war with whom
			var d := pos.distance_to(Vector2(o["x"], o["y"]))
			if d < 25.0 and o["id"] != p["id"] and not o.get("gone", false) and o["kind"] != "caravan" and o["kind"] != "villagers" and at_war(p["f"], o["f"]):
					var away := (pos - Vector2(o["x"], o["y"])).normalized() * 12.0
					var tt: Dictionary = towns[int(p["goal_id"])]
					var home := (Vector2(tt["x"], tt["y"]) - pos).normalized() * 8.0
					p["tx"] = pos.x + away.x + home.x
					p["ty"] = pos.y + away.y + home.y
					return
		var dest: Dictionary = towns[int(p["goal_id"])]
		p["tx"] = float(dest["x"]) + 3.0
		p["ty"] = float(dest["y"]) + 3.0
		return
	if p["goal"] == "siege":
		var tt: Dictionary = towns[int(p["goal_id"])]
		if at_war(p["f"], tt["f"]) and pos.distance_to(Vector2(tt["x"], tt["y"])) < 9.0:
			p["tx"] = p["x"]
			p["ty"] = p["y"]
			return
	elif p["goal"] == "relieve":
		if int(siege_camp.get("town", -1)) == int(p["goal_id"]):
			p["tx"] = me()["x"]
			p["ty"] = me()["y"]
			return
		p["goal"] = "patrol"
	# chase or flee nearby enemies
	var best: Dictionary = {}
	var bd := 45.0
	for o in around:
		var d := pos.distance_to(Vector2(o["x"], o["y"]))
		if d >= bd or o["id"] == p["id"] or o.get("gone", false) or not at_war(p["f"], o["f"]):
			continue
		if d < bd:
			bd = d
			best = o
	if not best.is_empty():
		var ratio := power(p) / maxf(1.0, power(best))
		if ratio > 1.15:
			p["tx"] = best["x"]
			p["ty"] = best["y"]
			p["goal"] = "chase"
			return
		elif ratio < 0.7:
			var away := (pos - Vector2(best["x"], best["y"])).normalized() * 30.0
			p["tx"] = pos.x + away.x
			p["ty"] = pos.y + away.y
			p["goal"] = "flee"
			return
	if pos.distance_to(Vector2(p["tx"], p["ty"])) > 2.0 and p["goal"] != "chase":
		return
	match p["kind"]:
		"lord":
			# go to an enemy town to besiege it if strong, otherwise patrol own lands
			var target: Dictionary = {}
			if targets.has(p["f"]) and towns[int(targets[p["f"]])].get("land", 0) == li and power(p) > 1500.0 and rng.randf() < 0.6:
				target = towns[int(targets[p["f"]])]
			elif power(p) > 2600.0 and rng.randf() < 0.35:
				for t in towns:
					if t.get("land", 0) == li and at_war(p["f"], t["f"]):
						if target.is_empty() or pos.distance_to(Vector2(t["x"], t["y"])) < pos.distance_to(Vector2(target["x"], target["y"])):
							target = t
			if not target.is_empty():
				p["goal"] = "siege"
				p["goal_id"] = target["id"]
			else:
				var own := towns.filter(func(t): return t["f"] == p["f"] and t.get("land", 0) == li)
				if own.is_empty():
					own = towns.filter(func(t): return t.get("land", 0) == li)
				target = own[rng.randi_range(0, own.size() - 1)]
				p["goal"] = "patrol"
			var q := _land_near(target["x"], target["y"], 5.0)
			p["tx"] = q.x
			p["ty"] = q.y
		_:
			var q := _land_near(p["x"], p["y"], 40.0)
			p["tx"] = q.x
			p["ty"] = q.y

## AI armies that meet fight it out with a quick resolution (no field battle needed)
func _ai_clashes(list: Array, reach: float) -> void:
	var at := PackedVector2Array()
	for p in list:
		at.append(Vector2(p["x"], p["y"]))
	var n := at.size()
	var near2 := reach * reach
	for i in n:
		var a: Dictionary = list[i]
		if a["kind"] == "player" or a.get("gone", false):
			continue
		for j in n:
			# only the few that are near are looked at more closely
			if at[i].distance_squared_to(at[j]) > near2:
				continue
			var b: Dictionary = list[j]
			if b["id"] <= a["id"] or b["kind"] == "player" or b.get("gone", false) or not at_war(a["f"], b["f"]):
				continue
			var pa := power(a) * rng.randf_range(0.8, 1.2)
			var pb := power(b) * rng.randf_range(0.8, 1.2)
			var win: Dictionary = a if pa >= pb else b
			var lose: Dictionary = b if pa >= pb else a
			_bleed(win, 0.15 + 0.3 * minf(pa, pb) / maxf(pa, pb))
			lose["gone"] = true
			Mondo.lost_on_road(self, lose)
			if lose["kind"] == "lord":
				Nobili.party_beaten(self, lose, false)
			if win["kind"] == "clan":
				gold += 60 + int(power(lose) / 80.0)
				renown += 1
				_note("La squadra di %s sconfigge %s.", [win["name"], lose["name"]])
			# news from the far side of the world travels slowly: only what happens on your land is told
			if (lose["kind"] == "lord" or win["kind"] == "lord") and win.get("land", 0) == home_land():
				_note("%s (%s) sconfigge %s", [win["name"], DB.FACTIONS[win["f"]]["name"], lose["name"]])

func _bleed(p: Dictionary, frac: float) -> void:
	for r in p["regs"]:
		r["men"] = int(r["men"] * (1.0 - frac))
	p["regs"] = p["regs"].filter(func(r): return r["men"] >= 3)

func _new_day() -> void:
	var m := me()
	# upkeep
	var cost := 0
	for r in m["regs"]:
		cost += int(ceil(DB.unit(r["type"])["upkeep"] * float(r["men"]) / 10.0))
	gold -= int(cost * Cronache.upkeep_mult(self) * float(DIFF_FX[diff]["upkeep"]) * (1.0 - Eroe.fx(self, "wage")))
	gold -= Commercio.transport_keep(self)
	if not ship.is_empty():
		gold -= int(Mare.SHIPS[str(ship["kind"])]["keep"])
	Sorte.new_day(self)
	Truppe.day(self)
	Cronache.new_day(self)
	Mondo.new_day(self)
	Regno.new_day(self)
	Eroe.daily(self, moved_today)
	moved_today = false
	Politica.daily(self)
	Nobili.new_day(self)
	Borghi.new_day(self)
	Commercio.new_day(self)
	Eventi.new_day(self)
	Politica.decisions_day(self)
	_mood()
	if vassal_of != "":
		gold += 60
	if not contract.is_empty():
		gold += int(contract["pay"])
		if day() >= int(contract["until"]):
			_note("La condotta con %s è terminata.", [DB.FACTIONS[contract["f"]]["name"]])
			rep[contract["f"]] = rep.get(contract["f"], 0) + 5
			contract = {}
	if gold < 0:
		# unpaid men desert
		for r in m["regs"]:
			r["men"] = int(r["men"] * 0.9)
		m["regs"] = m["regs"].filter(func(r): return r["men"] >= 3)
		_note("Paghe arretrate: alcuni uomini disertano.")
	_far_day()
	Assedi.ai_day(self)
	_sweep()
	Ambizioni.check(self)
	# towns recover
	for t in towns:
		t["garrison"] = mini(int(t["garrison"]) + (6 if t["f"] == "player" else 4), Borghi.garrison_cap(t) if t["f"] == "player" else int(Borghi.garrison_cap(t) * 0.75))
		if day() % 7 == 0:
			_refill(t)
	# realms: new lords, peace and war
	for f in _realms():
		var n := parties.filter(func(p): return p["f"] == f and p["kind"] == "lord" and not p.get("gone", false)).size()
		var owned := towns.filter(func(t): return t["f"] == f).size()
		if owned > 0 and n < 1 + owned / 2 and rng.randf() < 0.25:
			_spawn_lord(f)
	var here := home_land()
	var most := 10 if here == Mappa.HOME else maxi(3, int(Mappa.LANDS[here]["towns"]) / 3)
	if parties.filter(func(p): return p["kind"] == "bandit" and not p.has("band") and p.get("land", 0) == here).size() < most and rng.randf() < 0.5:
		_spawn_bandits(here)
	_bands_day()
	if day() % 5 == 0:
		# every land has its own quarrels and its own giants to fear
		for li in Mappa.LANDS.size():
			_politics(li)
			_balance(li)

## how much of its own land a realm holds
func share(f: String) -> float:
	var li := land_of_realm(f)
	var all := 0
	var mine := 0
	for t in towns:
		if t.get("land", 0) == li:
			all += 1
			if t["f"] == f:
				mine += 1
	return float(mine) / maxf(1.0, all)

## the land a realm was born on
func land_of_realm(f: String) -> int:
	for li in Mappa.LANDS.size():
		if (Mappa.LANDS[li]["realms"] as Array).has(f):
			return li
	for t in towns:
		if t["f"] == f:
			return int(t.get("land", 0))
	return Mappa.HOME

## the realms still standing on a land
func realms_of(li: int) -> Array:
	return (Mappa.LANDS[li]["realms"] as Array).filter(func(f): return not fallen.has(f))

func active_wars() -> int:
	var n := 0
	for k in wars:
		if wars[k]:
			n += 1
	return n

func _declare(a: String, b: String) -> void:
	var k := _wk(a, b)
	wars[k] = true
	war_since[k] = day()
	_note("%s dichiara guerra a %s!", [DB.FACTIONS[a]["name"], DB.FACTIONS[b]["name"]])

## the great ones make the others nervous, and a world all at peace does not last
func _balance(li := 0) -> void:
	var fs := realms_of(li)
	if fs.size() < 2:
		return
	fs.sort_custom(func(a, b): return share(a) > share(b))
	var top: String = fs[0]
	# on a land of few realms the giant has to be larger to frighten the rest
	if share(top) > maxf(0.24, 1.35 / (Mappa.LANDS[li]["realms"] as Array).size()):
		var close := fs.filter(func(f): return f != top and neighbours(f, top) and not wars.get(_wk(f, top), false))
		if not close.is_empty() and rng.randf() < 0.6:
			var ally: String = close[rng.randi_range(0, close.size() - 1)]
			# it makes peace elsewhere to face the giant
			for g in fs:
				if g != top and wars.get(_wk(ally, g), false):
					wars[_wk(ally, g)] = false
					_note("Pace tra %s e %s.", [DB.FACTIONS[ally]["name"], DB.FACTIONS[g]["name"]])
			_declare(ally, top)
			return
	var wanted := 3 if li == Mappa.HOME else 1
	var burning := 0
	for k in wars:
		if wars[k] and fs.has((k as String).split("|")[0]):
			burning += 1
	if burning < wanted:
		for k in 12:
			var a: String = fs[rng.randi_range(0, fs.size() - 1)]
			var b: String = fs[rng.randi_range(0, fs.size() - 1)]
			if a != b and neighbours(a, b) and not wars.get(_wk(a, b), false) and wars_of(a) < 2 and wars_of(b) < 2:
				_declare(a, b)
				return

## Realms decide war and peace: neighbours go to war when they feel stronger, tired wars end.
func realm_power(f: String) -> float:
	var pw := 0.0
	for p in parties:
		if p["f"] == f and p["kind"] == "lord" and not p.get("gone", false):
			pw += power(p)
	for t in towns:
		if t["f"] == f:
			pw += float(t["garrison"]) * 8.0
	return pw

func wars_of(f: String) -> int:
	var n := 0
	for g in _realms():
		if wars.get(_wk(f, g), false):
			n += 1
	return n

func _politics(li := 0) -> void:
	var fs := realms_of(li)
	if fs.size() < 2:
		return
	var a: String = fs[rng.randi_range(0, fs.size() - 1)]
	var b: String = fs[rng.randi_range(0, fs.size() - 1)]
	if a == b:
		return
	var k := _wk(a, b)
	if wars.get(k, false):
		var long := day() - int(war_since.get(k, 0))
		var ratio := realm_power(a) / maxf(1.0, realm_power(b))
		if long > 25 and (rng.randf() < 0.35 or ratio > 2.5 or ratio < 0.4):
			wars[k] = false
			_note("Pace tra %s e %s.", [DB.FACTIONS[a]["name"], DB.FACTIONS[b]["name"]])
	elif neighbours(a, b) and wars_of(a) < 2 and wars_of(b) < 2:
		var ratio2 := realm_power(a) / maxf(1.0, realm_power(b))
		if ratio2 > 1.15 and rng.randf() < 0.45:
			wars[k] = true
			war_since[k] = day()
			_note("%s dichiara guerra a %s!", [DB.FACTIONS[a]["name"], DB.FACTIONS[b]["name"]])

func _note(t: String, a: Array = []) -> void:
	chron.append({"d": day(), "t": t, "a": a})
	if chron.size() > 40:
		chron.pop_front()
	note.emit(t)

# ---------------------------------------------------------------- player actions
func move_to(x: float, y: float, by_road := false) -> void:
	var m := me()
	m["tx"] = clampf(x, 3, Mappa.W - 3)
	m["ty"] = clampf(y, 3, Mappa.H - 3)
	m["road"] = by_road

func town_near(rad := 6.0) -> int:
	var m := me()
	for t in towns:
		if Vector2(t["x"], t["y"]).distance_to(Vector2(m["x"], m["y"])) < rad:
			return t["id"]
	return -1

func can_enter(t: Dictionary) -> bool:
	return not hostile_to_player(t["f"]) and not Regno.wanted(self, t["f"])

func recruit(town_id: int, type: String) -> String:
	var t: Dictionary = towns[town_id]
	if not t["pool"].has(type):
		return "Nessuna recluta di questo tipo."
	if DB.UNITS[type].has("realm") and not Schiere.glory_open(self, t):
		return Schiere.GLORY_LOCK
	if Truppe.room(self) <= 0:
		return "La compagnia è al completo: servono livelli e talenti di Condotta per guidare più uomini."
	var n: int = mini(int(t["pool"][type]), Truppe.room(self))
	var cost := int(DB.UNITS[type]["cost"] * n / 10.0 * (1.0 - 0.04 * Eroe.old_level(self, "carisma") - Eroe.fx(self, "recruit")))
	if gold < cost:
		return "Oro insufficiente."
	gold -= cost
	t["pool"][type] = int(t["pool"][type]) - n
	if int(t["pool"][type]) <= 0:
		t["pool"].erase(type)
	Truppe.add(self, type, n, 1 if Cronache.has(self, "drill") else 0, int(Eroe.fx(self, "recruit_px")))
	Truppe.normalize(self)
	return ""

func max_regs() -> int:
	return mini(16, 6 + Eroe.old_level(self, "comando") + int(Eroe.fx(self, "party")) + Politica.clan_tier(self) / 2)

func talent(sk: String, lvl: int) -> bool:
	return Eroe.old_level(self, sk) >= lvl

const TALENTS := {
	"comando": ["Voce di ferro: il grido torna pronto in metà tempo", "Condottiero nato: due reparti in più"],
	"tattica": ["Occhio per il terreno: +2% a colpire", "Martello e incudine: fianchi e spalle fanno più male"],
	"commercio": ["Naso per gli affari: prezzi migliori del 5%", "Rete di botteghe: le botteghe rendono il 30% in più"],
	"carisma": ["Parola d'onore: reclute meno care del 10%", "Bandiera che attira: tutti i prigionieri accettano di passare con voi"],
	"forza": ["Pelle dura: +40 vita al capitano", "Colpo da maestro: +5 danno al capitano"],
	"cavalcare": ["Marcia forzata: la compagnia è più svelta del 5%", "Cariche travolgenti: tutte le cariche +20%"],
}

func recruit_cost(town_id: int, type: String) -> int:
	var n: int = mini(int(towns[town_id]["pool"].get(type, 0)), maxi(1, Truppe.room(self)))
	return int(DB.UNITS[type]["cost"] * n / 10.0 * (1.0 - 0.04 * Eroe.old_level(self, "carisma") - Eroe.fx(self, "recruit")))

## Top up the platoons that lost men (cost per man = unit cost / 10 * 1.2)
## (the old squads had a full size; men are now recruited one by one: nothing to top up)
func refit_cost() -> int:
	return 0

func refit() -> bool:
	var c := refit_cost()
	if c <= 0 or gold < c:
		return false
	gold -= c
	for r in me()["regs"]:
		r["men"] = maxi(int(r["men"]), int(DB.unit(r["type"])["men"]))
	hours += 12.0
	return true

func dismiss(idx: int) -> void:
	me()["regs"].remove_at(idx)

## contracts offered by the realm that owns the town
func contract_offer(town_id: int) -> Dictionary:
	var f: String = towns[town_id]["f"]
	var enemies: Array = []
	for g in _realms():
		if wars.get(_wk(f, g), false):
			enemies.append(g)
	var pw := power(me())
	var k := 1.0 + Eroe.fx(self, "contract")
	return {"f": f, "days": 20, "pay": int((8 + pw / 120.0) * k), "bounty": int((50 + pw / 50.0) * k), "enemies": enemies}

func sign_contract(town_id: int) -> void:
	var o := contract_offer(town_id)
	contract = {"f": o["f"], "until": day() + int(o["days"]), "pay": o["pay"], "bounty": o["bounty"]}
	rep[o["f"]] = rep.get(o["f"], 0) + 3
	_note("Condotta firmata con %s per %d giorni.", [DB.FACTIONS[o["f"]]["name"], o["days"]])
	Ambizioni.count(self, "contracts")

# ---------------------------------------------------------------- battles
func battle_cfg(pid: int, max_per_side: int) -> Dictionary:
	var e := party_by_id(pid)
	var m := me()
	var w := Cronache.weather_cfg(self)
	var mods := Cronache.battle_mods(self)
	mods["morale"] = float(mods["morale"]) + 2.0 * Eroe.old_level(self, "comando")
	mods["hit"] = 0.012 * Eroe.old_level(self, "tattica")
	var cap: Dictionary = mods["cap"]
	cap["hp"] = float(cap["hp"]) + 15.0 * Eroe.old_level(self, "forza")
	cap["dmg"] = float(cap["dmg"]) + 1.0 * Eroe.old_level(self, "forza")
	cap["spd"] = float(cap["spd"]) + 0.15 * Eroe.old_level(self, "cavalcare")
	# perks, the company's mood, the realm
	mods["hit"] = float(mods["hit"]) + Eroe.fx(self, "hit")
	mods["flank"] = Eroe.fx(self, "flank")
	mods["charge"] = float(mods["charge"]) * (1.0 + Eroe.fx(self, "charge"))
	mods["ranged"] = float(mods["ranged"]) * (1.0 + Eroe.fx(self, "ranged"))
	mods["morale"] = float(mods["morale"]) + Eroe.fx(self, "morale") + (morale - 50.0) / 5.0
	mods["cry"] = maxf(0.3, 1.0 - Eroe.fx(self, "cry"))
	mods["xp"] = int(mods.get("xp", 0)) + int(Eroe.fx(self, "xp"))
	mods["inf_def"] = Eroe.fx(self, "inf_def")
	# the captain grows with his level: a small company feels it
	cap["hp"] = float(cap["hp"]) + 4.0 * int(hero.get("lvl", 1))
	cap["atk"] = float(cap.get("atk", 0.0)) + 0.15 * int(hero.get("lvl", 1))
	cap["hp"] = float(cap["hp"]) + Eroe.sk(self, "atletica") / 5.0 + Eroe.fx(self, "cap_hp")
	cap["dmg"] = float(cap["dmg"]) + Eroe.fx(self, "cap_dmg")
	cap["spd"] = float(cap["spd"]) + Eroe.fx(self, "cap_spd")
	if wound > 0:
		mods["cap_hurt"] = Sorte.HURT_HP
	# lords close by join in: friends at your side, the enemy's friends at his
	var allies_regs: Array = []
	var enemy_regs: Array = e["regs"].duplicate()
	var helpers: Array = []
	for o in parties:
		if o["id"] == pid or o["id"] == 0 or o.get("gone", false) or not (o["kind"] == "lord" or o["kind"] == "clan"):
			continue
		var d := Vector2(o["x"], o["y"]).distance_to(Vector2(m["x"], m["y"]))
		if d > 18.0:
			continue
		if o.get("follow", false) and at_war(o["f"], e["f"]):
			for r in o["regs"]:
				allies_regs.append(r)
			helpers.append(int(o["id"]))
		elif not at_war("player", o["f"]) and at_war(o["f"], e["f"]) and helpers.size() < 2:
			for r in o["regs"]:
				allies_regs.append(r)
			helpers.append(int(o["id"]))
		elif at_war("player", o["f"]) and not at_war(o["f"], e["f"]) and o["kind"] == "lord":
			for r in o["regs"]:
				enemy_regs.append(r)
	var theirs := {"morale": -Eroe.fx(self, "enemy_morale")}
	# scouts who know their trade catch the enemy off guard
	var ambush := false
	var roll := absi(hash([seed, pid, int(hours)])) % 1000
	if roll < int(minf(500.0, Eroe.sk(self, "esplorare") * 2.0)):
		ambush = true
		theirs["morale"] = float(theirs["morale"]) - 12.0
	return {"seed": int(hours * 13.0) + pid * 101 + seed, "max_per_side": max_per_side, "biome": w["biome"], "clima": w["clima"], "weather": w["weather"], "ambush": ambush,
		"armies": [{"regs": m["regs"], "captain": true, "faction": "player", "ai": -1, "allies": allies_regs, "guard_men": 3 + int(Eroe.fx(self, "guard"))},
			{"regs": enemy_regs, "captain": e["captain"], "faction": e["f"], "ai": int(e["rank"]), "doctrine": str(e.get("doctrine", ""))}],
		"mods": [mods, theirs], "enemy_id": pid, "helpers": helpers, "hero_look": hero["look"]}

## siege of a town: the garrison defends with a castellan
func siege_cfg(town_id: int, max_per_side: int) -> Dictionary:
	var t: Dictionary = towns[town_id]
	var fake := _garrison_party(t, "garrison", Cronache.garrison_army(self, t))
	var cfg := battle_cfg(fake["id"], max_per_side)
	var hunger := int(Assedi.camp(self, town_id).get("hunger", 0))
	cfg["mods"][1] = {"morale": 12.0 + (6.0 if Politica.has(self, t["f"], "milizie") else 0.0) - 5.0 * mini(hunger, 5)}
	cfg["siege"] = town_id
	cfg["def_side"] = 1
	cfg.merge(Assedi.assault_extras(self, town_id), true)
	cfg["siege_fx"] = _siege_fx()
	if int((cfg["engines"] as Dictionary).get("trebuchet", 0)) > 0:
		cfg["mods"][1]["morale"] = float(cfg["mods"][1]["morale"]) - 8.0
	return cfg

## the garrison comes out against your camp: a fight in the open
func sortie_cfg(town_id: int, max_per_side: int) -> Dictionary:
	var t: Dictionary = towns[town_id]
	var army: Array = []
	for r in Cronache.garrison_army(self, t):
		var n := int(int(r["men"]) * 0.55)
		if n >= 3:
			army.append({"type": r["type"], "men": n, "xp": int(r.get("xp", 0))})
	var fake := _garrison_party(t, "sortie", army)
	var cfg := battle_cfg(fake["id"], max_per_side)
	cfg["sortie"] = town_id
	return cfg

func _garrison_party(t: Dictionary, kind: String, army: Array) -> Dictionary:
	var fake := {"id": -1000 - int(t["id"]), "kind": kind, "f": t["f"], "name": t["name"], "x": t["x"], "y": t["y"], "tx": t["x"], "ty": t["y"],
		"regs": army, "captain": true, "rank": clampi(2 + int(DIFF_FX[diff]["ai"]), 0, 3), "goal": "idle", "goal_id": -1, "wait": 0.0, "doctrine": "muro"}
	parties = parties.filter(func(p): return p["id"] != fake["id"])
	parties.append(fake)
	return fake

func _siege_fx() -> Dictionary:
	return {"gate": 1.0 + Eroe.fx(self, "siege") + Eroe.sk(self, "ingegneria") / 300.0, "climb": 1.0 + Eroe.fx(self, "climb")}

## your town is besieged and you are there: hold the walls with the garrison at your orders
func defence_cfg(town_id: int, max_per_side: int) -> Dictionary:
	var t: Dictionary = towns[town_id]
	var sg: Dictionary = t["siege"]
	var cfg := battle_cfg(int(sg["by"]), max_per_side)
	var mine: Dictionary = cfg["armies"][0]
	var regs: Array = (mine["regs"] as Array).duplicate()
	var own := regs.size()
	# garrison entries go after yours, so their losses are counted apart
	regs.append_array(Cronache.garrison_army(self, t))
	mine["regs"] = regs
	var walls := Assedi.walls_of(t)
	var dmg := {}
	var batter := clampf((int(sg["day"]) - 2) * 0.16, 0.0, 0.85)
	if batter > 0.0:
		dmg[Assedi.GATE - 2] = batter
		dmg[Assedi.GATE] = batter * 0.5
	cfg["siege"] = town_id
	cfg["def_side"] = 0
	cfg["walls"] = walls
	cfg["wall_damage"] = dmg
	cfg["engines"] = Assedi.their_engines(int(sg["day"]))
	cfg["def_engines"] = Assedi.defences(walls)
	cfg["mods"][0] = (cfg["mods"][0] as Dictionary).duplicate()
	cfg["mods"][0]["morale"] = float(cfg["mods"][0].get("morale", 0.0)) + 8.0
	cfg["defence"] = town_id
	cfg["own_regs"] = own
	return cfg

# ---------------------------------------------------------------- the condottiero
func gain_xp(n: int) -> bool:
	hero["xp"] = int(hero["xp"]) + n
	var up := false
	while int(hero["xp"]) >= xp_next():
		hero["xp"] = int(hero["xp"]) - xp_next()
		hero["lvl"] = int(hero["lvl"]) + 1
		Eroe.on_level(self)
		up = true
		_note("Il capitano sale al livello %d.", [hero["lvl"]])
	return up

func xp_next() -> int:
	return 80 + 60 * int(hero["lvl"])

func party_by_id(pid: int) -> Dictionary:
	for p in parties:
		if p["id"] == pid:
			return p
	return {}

## apply a field battle's results; returns a short report
func apply_battle(pid: int, res: Dictionary) -> String:
	var m := me()
	var e := party_by_id(pid)
	pending = -1
	var lost0: Dictionary = res["lost"][0]
	var lost1: Dictionary = res["lost"][1]
	var medic := (0.67 if Cronache.has(self, "medic") else 1.0) * clampf(1.0 - Eroe.fx(self, "heal") - Eroe.sk(self, "medicina") / 1000.0, 0.3, 1.0)
	_battle_practice(e, res)
	for k in lost0:
		var i := int(k)
		if i >= 0 and i < m["regs"].size():
			m["regs"][i]["men"] = maxi(0, int(m["regs"][i]["men"]) - int(int(lost0[k]) * medic))
	if not e.is_empty():
		for k in lost1:
			var i := int(k)
			if i >= 0 and i < e["regs"].size():
				e["regs"][i]["men"] = maxi(0, int(e["regs"][i]["men"]) - int(lost1[k]))
	var won: bool = res["winner"] == 0
	var rep_txt := ""
	var rep_a: Array = []
	var kind := "" if e.is_empty() else str(e["kind"])
	if res.has("defence"):
		_after_defence(int(res["defence"]), int(res.get("own_regs", m["regs"].size())), lost0, e, won)
	elif res.has("sortie"):
		var st: Dictionary = towns[int(res["sortie"])]
		var fallen := 0
		for k in lost1:
			fallen += int(lost1[k])
		st["garrison"] = maxi(8, int(st["garrison"]) - int(fallen * 1.6))
		if not won:
			_note(Assedi.ignore_sortie(self, int(res["sortie"])))
	Truppe.battle(self, power(e) if not e.is_empty() else 200.0, won)
	Truppe.normalize(self)
	if won:
		var loot := int(power(e) / 60.0) + 40 if not e.is_empty() else 50
		if not e.is_empty():
			loot += int(DB.army_power(e["regs"]) / 80.0)
			if e["kind"] == "lord":
				loot += 250
				renown += 10
			else:
				renown += 3
			if not contract.is_empty() and wars.get(_wk(contract["f"], e["f"]), false):
				loot += int(contract["bounty"])
				rep[contract["f"]] = rep.get(contract["f"], 0) + 4
			if e.has("band"):
				loot += int(e.get("bounty", 0))
				renown += 3 if e["band"] != "ventura" else 8
			if e["f"] != "bandits":
				rep[e["f"]] = rep.get(e["f"], 0) - 6
			else:
				for f in _realms():
					rep[f] = rep.get(f, 0) + 1
			e["gone"] = true
		if kind == "sortie":
			loot = 30
		loot = int(loot * float(DIFF_FX[diff]["loot"]) * (1.0 + Eroe.fx(self, "loot")))
		morale = minf(100.0, morale + 8.0)
		if not e.is_empty():
			var beaten := 0
			for k in lost1:
				beaten += int(lost1[k])
			last_loot = Armeria.loot(self, e["regs"], beaten)
			if power(e) > power(m) * 1.2:
				Eroe.deed(self, "valore", 2)
		gold += loot
		if not e.is_empty() and e.has("lair"):
			var ls: Dictionary = sites[int(e["lair"])]
			ls["lair"] = false
			gold += 300
			renown += 5
			_note("Il covo di %s è distrutto: le strade sono più sicure.", [ls["name"]])
		if not e.is_empty():
			var caught: Array = []
			for k in lost1:
				var i := int(k)
				if i >= 0 and i < e["regs"].size():
					caught.append({"type": e["regs"][i]["type"], "men": int(lost1[k])})
			Mondo.add_prisoners(self, caught, 0.35 + Eroe.fx(self, "prisoners"))
			Mondo.progress(self, "won", int(e["id"]))
			Borghi.on_party_beaten(self, int(e["id"]))
			if e["kind"] == "lord":
				Nobili.party_beaten(self, e, true)
			Mondo.lost_on_road(self, e)
			if e["kind"] == "lord" and lords.has(Mondo.lord_key(e)):
				lords[Mondo.lord_key(e)]["rel"] = int(lords[Mondo.lord_key(e)]["rel"]) - 8
		gain_xp(40 + int(res["kills"][0]) / 4 + (60 if not e.is_empty() and e["kind"] == "lord" else 0))
		if kind == "garrison":
			var taken: Dictionary = towns[-1000 - int(e["id"])]
			Cronache.take_town(self, taken)
			taken["fresh"] = day()
			Assedi.lift(self)
		rep_txt = "Vittoria! Bottino: %d fiorini."
		rep_a = [loot]
		if not e.is_empty() and not (kind in ["sortie"]):
			Ambizioni.count(self, "wins")
			if e["kind"] == "bandit":
				Ambizioni.count(self, "bandit_wins")
			elif e["kind"] == "lord":
				Ambizioni.count(self, "lords_beaten")
				if e.get("king", false):
					Ambizioni.count(self, "kings_beaten")
	else:
		gain_xp(15)
		morale = maxf(0.0, morale - 12.0)
		last_loot = []
		var take := int(gold * 0.3)
		gold -= take
		rep_txt = "Sconfitta. Persi %d fiorini nella fuga."
		rep_a = [take]
		Commercio.rout(self)
		if kind == "garrison":
			# the assault failed: the camp stands, with what the battle changed
			Assedi.after_assault(self, -1000 - int(e["id"]), res)
		elif kind != "sortie" and not res.has("defence") and voyage.is_empty():
			# the company escapes a little away
			var q := _land_near(m["x"], m["y"], 20.0)
			m["x"] = q.x
			m["y"] = q.y
			m["tx"] = q.x
			m["ty"] = q.y
			if not e.is_empty():
				e["wait"] = 0.0
				var away := _land_near(e["x"], e["y"], 25.0)
				e["tx"] = away.x
				e["ty"] = away.y
	if not voyage.is_empty():
		# the boarders are beaten off or sail away with what they took: the voyage goes on
		voyage.erase("fight")
		if not e.is_empty() and e.get("pirate", false):
			e["gone"] = true
	parties = parties.filter(func(p): return p["kind"] != "garrison" and p["kind"] != "sortie")
	m["regs"] = m["regs"].filter(func(r): return r["men"] >= 3)
	if m["regs"].is_empty():
		m["regs"] = [{"type": "recruit", "men": 6, "xp": 0, "px": 0}]
		_note("Pochi superstiti si raccolgono attorno a te.")
	if not e.is_empty():
		e["regs"] = e["regs"].filter(func(r): return r["men"] >= 3)
		if e["regs"].is_empty():
			e["gone"] = true
	parties = parties.filter(func(p): return not p.get("gone", false))
	_note(rep_txt, rep_a)
	Sorte.after_battle(self, e, won, res)
	Ambizioni.check(self)
	return rep_txt

## the garrison's dead come off the town; a lost wall means a lost town, a held one ends the siege
func _after_defence(tid: int, own: int, lost0: Dictionary, e: Dictionary, won: bool) -> void:
	var t: Dictionary = towns[tid]
	var fallen := 0
	for k in lost0:
		if int(k) >= own:
			fallen += int(lost0[k])
	t["garrison"] = maxi(8, int(t["garrison"]) - int(fallen * 1.8))
	if won:
		t.erase("siege")
		renown += 15
		_note("%s è salva: l'assalto si è infranto sulle mura.", [t["name"]])
	elif not e.is_empty():
		Assedi.fall(self, t, e)

## avoid the fight: pay or lose some men
func flee(pid: int) -> String:
	pending = -1
	var m := me()
	_bleed(m, 0.08)
	if m["regs"].is_empty():
		m["regs"] = [{"type": "recruit", "men": 5, "xp": 0, "px": 0}]
	var e := party_by_id(pid)
	var q := _land_near(m["x"], m["y"], 18.0)
	if not e.is_empty():
		var away := (Vector2(m["x"], m["y"]) - Vector2(e["x"], e["y"])).normalized() * 20.0
		q = Vector2(m["x"], m["y"]) + away
		if not passable(q.x, q.y):
			q = _land_near(m["x"], m["y"], 18.0)
		e["wait"] = 0.0
	m["x"] = q.x; m["y"] = q.y; m["tx"] = q.x; m["ty"] = q.y
	hours += 2.0
	return "La compagnia ripiega, perdendo qualche uomo."

func autoresolve(pid: int) -> Dictionary:
	var sim := BattleSim.new()
	var cfg := battle_cfg(pid, 160)
	cfg["armies"][0]["ai"] = 2
	sim.setup(cfg)
	sim.run_to_end()
	return sim.results()

# ---------------------------------------------------------------- save
func to_dict() -> Dictionary:
	return {"v": VERSION, "seed": seed, "hours": hours, "towns": towns, "parties": parties, "gold": gold, "rep": rep,
		"wars": wars, "contract": contract, "next_id": next_id, "log": chron, "renown": renown, "rng": rng.state,
		"food": food, "weather": weather, "equip": equip, "cargo": cargo, "mules": mules, "wagons": wagons, "paid": paid,
		"deeds": deeds, "ambitions": ambitions, "follow": follow, "victory": victory, "wound": wound, "captive": captive, "companions": companions, "allies": allies, "maps": maps,
		"sites": sites, "hero": hero, "diff": diff, "war_since": war_since,
		"prisoners": prisoners, "quests": quests, "workshops": workshops, "targets": targets, "fallen": fallen, "vassal_of": vassal_of,
		"feast": feast, "court": court, "spouse": spouse, "crime": crime,
		"inv": inv, "gear": gear, "influence": influence, "influence_f": influence_f, "policies": policies, "army": army,
		"morale": morale, "siege_camp": siege_camp,
		"heroes": heroes, "clans": clans, "lord_prisoners": lord_prisoners, "notables": notables, "decisions": decisions,
		"ledger": ledger, "orders": orders, "guild": guild, "bank": bank, "holdings": holdings, "news": news, "stored": stored,
		"voyage": voyage, "ship": ship, "seen": Marshalls.raw_to_base64(seen)}

func from_dict(d: Dictionary) -> void:
	seed = int(d["seed"])
	rng.seed = seed
	_terrain()
	hours = float(d["hours"])
	towns = d["towns"]
	parties = d["parties"]
	gold = int(d["gold"])
	rep = d["rep"]
	wars = d["wars"]
	contract = d["contract"]
	next_id = int(d["next_id"])
	chron = d.get("log", [])
	renown = int(d.get("renown", 0))
	rng.state = int(d.get("rng", seed))
	food = int(d.get("food", 60))
	weather = str(d.get("weather", "Sereno"))
	equip = d.get("equip", {})
	for k in equip:
		equip[k] = int(equip[k])
	cargo = d.get("cargo", {})
	for k in cargo:
		cargo[k] = int(cargo[k])
	mules = int(d.get("mules", 0))
	wagons = int(d.get("wagons", 0))
	paid = d.get("paid", {})
	deeds = d.get("deeds", {})
	for k in deeds:
		deeds[k] = int(deeds[k])
	ambitions = d.get("ambitions", {})
	for k in ambitions:
		ambitions[k] = int(ambitions[k])
	follow = str(d.get("follow", "passi"))
	victory = str(d.get("victory", ""))
	wound = int(d.get("wound", 0))
	captive = d.get("captive", {})
	if not captive.is_empty():
		captive["ransom"] = int(captive["ransom"])
		captive["tries"] = int(captive.get("tries", 0))
	companions = d.get("companions", [])
	allies = d.get("allies", [])
	maps = int(d.get("maps", 0))
	sites = d.get("sites", [])
	for st in sites:
		st["id"] = int(st["id"])
		st["used"] = int(st["used"])
	Strade.build(self)
	Mare.load_fix(self, d)
	Commercio.load_fix(self, d)
	diff = int(d.get("diff", 1))
	if d.has("hero"):
		hero = d["hero"]
		hero["look"] = Aspetto.fix(hero.get("look", {}))
		for k in ["lvl", "xp", "bonus"]:
			if hero.has(k):
				hero[k] = int(hero[k])
		for k in hero.get("sk", {}):
			hero["sk"][k] = int(hero["sk"][k])
		for k in ["traits"]:
			if hero.has(k):
				for q in hero[k]:
					hero[k][q] = int(hero[k][q])
		if hero.has("perks"):
			for q in hero["perks"]:
				hero["perks"][q] = int(hero["perks"][q])
	lords = d.get("lords", {})
	for k in lords:
		lords[k]["rel"] = int(lords[k]["rel"])
	prisoners = d.get("prisoners", {})
	for k in prisoners:
		prisoners[k] = int(prisoners[k])
	quests = d.get("quests", [])
	for q in quests:
		for k in ["town", "dest", "until", "reward", "days", "qty", "target"]:
			if q.has(k):
				q[k] = int(q[k])
	workshops = d.get("workshops", [])
	for w in workshops:
		w["town"] = int(w["town"])
	targets = d.get("targets", {})
	for k in targets:
		targets[k] = int(targets[k])
	fallen = d.get("fallen", [])
	vassal_of = str(d.get("vassal_of", ""))
	war_since = d.get("war_since", {})
	for k in war_since:
		war_since[k] = int(war_since[k])
	feast = d.get("feast", {})
	for k in ["town", "until"]:
		if feast.has(k):
			feast[k] = int(feast[k])
	court = d.get("court", {})
	if court.has("prog"):
		court["prog"] = int(court["prog"])
	spouse = str(d.get("spouse", ""))
	crime = d.get("crime", {})
	for k in crime:
		crime[k] = int(crime[k])
	for t in towns:
		if t.has("build"):
			for k in t["build"]:
				t["build"][k] = int(t["build"][k])
			t["tax"] = int(t["tax"])
	for p in parties:
		if p.has("goal_id"):
			p["goal_id"] = int(p["goal_id"])
	inv = d.get("inv", {})
	for k in inv:
		inv[k] = int(inv[k])
	gear = d.get("gear", {})
	influence = int(d.get("influence", 0))
	influence_f = float(d.get("influence_f", 0.0))
	policies = d.get("policies", {})
	army = d.get("army", {})
	if army.has("cohesion"):
		army["cohesion"] = int(army["cohesion"])
		var ids: Array = []
		for x in army["lords"]:
			ids.append(int(x))
		army["lords"] = ids
	morale = float(d.get("morale", 60.0))
	siege_camp = d.get("siege_camp", {})
	if not siege_camp.is_empty():
		for k in ["town", "days", "hunger", "asked"]:
			siege_camp[k] = int(siege_camp.get(k, 0))
		for k in siege_camp.get("eng", {}):
			siege_camp["eng"][k] = int(siege_camp["eng"][k])
		for q in siege_camp.get("queue", []):
			q["work"] = int(q["work"])
	heroes = d.get("heroes", [])
	for h in heroes:
		for k in ["id", "born", "clan", "rel", "spouse", "party"]:
			h[k] = int(h[k])
		var ks: Array = []
		for x in h["kids"]:
			ks.append(int(x))
		h["kids"] = ks
		var ps: Array = []
		for x in h.get("par", []):
			ps.append(int(x))
		h["par"] = ps
	clans = d.get("clans", [])
	for cl in clans:
		for k in ["id", "renown", "leader", "gold"]:
			cl[k] = int(cl[k])
	lord_prisoners = []
	for x in d.get("lord_prisoners", []):
		lord_prisoners.append(int(x))
	notables = d.get("notables", [])
	for n in notables:
		for k in ["id", "power", "rel"]:
			n[k] = int(n[k])
	decisions = d.get("decisions", [])
	for p in parties:
		if p.has("hero"):
			p["hero"] = int(p["hero"])
	for t in towns:
		if t.has("clan"):
			t["clan"] = int(t["clan"])
	if heroes.is_empty():
		# an older save: the nobility and the settlements come to life now
		Nobili.init(self)
		Borghi.init(self)
	else:
		Nobili.refresh_index(self)
	Cronache.ensure(self)
	Eroe.ensure(self)
	Armeria.ensure(self)
	Politica.ensure(self)
	# JSON turns ints into floats: tidy the numbers we compare
	for t in towns:
		t["id"] = int(t["id"])
		t["land"] = int(t.get("land", 0))
		t["tourney"] = int(t.get("tourney", 0))
		if t.has("siege"):
			for k in t["siege"]:
				t["siege"][k] = int(t["siege"][k])
		if t.has("fresh"):
			t["fresh"] = int(t["fresh"])
		if t.has("prices"):
			for k in t["prices"]:
				t["prices"][k] = int(t["prices"][k])
		for k in t["pool"]:
			t["pool"][k] = int(t["pool"][k])
	for p in parties:
		p["id"] = int(p["id"])
		p["land"] = int(p.get("land", 0))
		p["rank"] = int(p["rank"])
		p["goal_id"] = int(p["goal_id"])
		for r in p["regs"]:
			r["men"] = int(r["men"])
			r["xp"] = int(r["xp"])

## what a battle teaches the captain
func _battle_practice(e: Dictionary, res: Dictionary) -> void:
	var won: bool = res["winner"] == 0
	var foes := 0
	for k in res["lost"][1]:
		foes += int(res["lost"][1][k])
	Eroe.practice(self, "tattica", (12.0 if won else 4.0) + foes / 6.0)
	Eroe.practice(self, "comando", 6.0 + men(me()) / 25.0)
	var kills := int(res.get("cap_kills", 0))
	var lo := Armeria.loadout(self)
	if kills > 0:
		var mel: Dictionary = lo["melee"]
		Eroe.practice(self, Armeria.SKILL_OF.get(mel.get("k", "spada"), "una_mano"), kills * 6.0)
	var shots := int(res.get("cap_shots", 0))
	if shots > 0 and not (lo["ranged"] as Dictionary).is_empty():
		Eroe.practice(self, Armeria.SKILL_OF.get(lo["ranged"]["k"], "arco"), shots * 2.0)
	Eroe.practice(self, "cavalcare" if str(gear.get("cavallo", "")) != "" else "atletica", 5.0)
	var lost := 0
	for k in res["lost"][0]:
		lost += int(res["lost"][0][k])
	if lost > 0:
		Eroe.practice(self, "medicina", lost * 0.6)
	if res.has("siege") or (not e.is_empty() and e["kind"] == "garrison"):
		Eroe.practice(self, "ingegneria", 25.0)
	if not e.is_empty() and e["f"] == "bandits":
		Eroe.practice(self, "furfanteria", 6.0)

## the company's mood drifts toward what it is owed: food, pay, victories, a captain they trust
func _mood() -> void:
	var target := 55.0 + Eroe.fx(self, "morale") * 2.0 + Eroe.old_level(self, "comando") * 3.0
	var kinds := 0
	for g in ["grano", "vino", "sale", "spezie"]:
		if int(cargo.get(g, 0)) > 0:
			kinds += 1
	target += kinds * 3.0
	if food <= 0:
		target -= 30.0
	if gold < 0:
		target -= 25.0
	morale = clampf(morale + (target - morale) * 0.15, 0.0, 100.0)
	if morale < 18.0 and men(me()) > 30:
		var m := me()
		for r in m["regs"]:
			r["men"] = int(r["men"] * 0.95)
		m["regs"] = m["regs"].filter(func(r): return r["men"] >= 3)
		_note("Il morale è a terra: qualcuno se ne va nella notte.")
