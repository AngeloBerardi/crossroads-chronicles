class_name Armeria
extends RefCounted
## Arms, armour and horses: the captain's equipment slots, the company's stores (inventory),
## the armourers' shops in the towns, battle loot, the forge, and what the gear is worth in battle.
## Pure and static: state lives in Campaign.inv (id -> count) and Campaign.gear (slot -> id).

const SLOTS := ["arma1", "arma2", "arma3", "arma4", "testa", "mantello", "corpo", "mani", "gambe", "cavallo", "bardatura"]
const SLOT_NAME := {"arma1": "Arma", "arma2": "Arma", "arma3": "Arma", "arma4": "Arma", "testa": "Testa", "mantello": "Mantello",
	"corpo": "Corpo", "mani": "Mani", "gambe": "Gambe", "cavallo": "Cavallo", "bardatura": "Bardatura"}
const KIND_SLOT := {"elmo": "testa", "mantello": "mantello", "corazza": "corpo", "guanti": "mani", "gambali": "gambe", "cavallo": "cavallo", "bardatura": "bardatura"}
const WEAPONS := ["spada", "ascia", "mazza", "spadone", "lancia", "alabarda", "arco", "balestra", "giavellotto", "frecce", "dardi", "scudo"]
const CAT := {"armi": ["spada", "ascia", "mazza", "spadone", "lancia", "alabarda", "scudo"], "tiro": ["arco", "balestra", "giavellotto", "frecce", "dardi"],
	"armature": ["elmo", "mantello", "corazza", "guanti", "gambali"], "cavalli": ["cavallo", "bardatura"]}
## which skill a weapon trains
const SKILL_OF := {"spada": "una_mano", "ascia": "una_mano", "mazza": "una_mano", "scudo": "una_mano", "spadone": "due_mani", "lancia": "aste",
	"alabarda": "aste", "arco": "arco", "frecce": "arco", "balestra": "balestra", "dardi": "balestra", "giavellotto": "lancio"}

## k kind, t tier 1..5, p price, w weight (kg), c cultures that make it ("" = everywhere)
## weapons: dmg, atk, reach; ranged: mdmg, rng, reload; ammo: ammo; shield: def, shp; armour: arm; horse: spd, charge, hp
const ITEMS := {
	"spada_corta": {"n": "Spada corta", "k": "spada", "t": 1, "p": 60, "w": 1.2, "c": "", "dmg": 6, "atk": 1},
	"spada_arme": {"n": "Spada d'arme", "k": "spada", "t": 2, "p": 180, "w": 1.3, "c": "", "dmg": 8, "atk": 2},
	"spada_lunga": {"n": "Spada lunga", "k": "spada", "t": 3, "p": 420, "w": 1.5, "c": "north", "dmg": 10, "atk": 3},
	"spada_cavaliere": {"n": "Spada da cavaliere", "k": "spada", "t": 4, "p": 900, "w": 1.4, "c": "south", "dmg": 12, "atk": 4},
	"spada_maestro": {"n": "Spada del maestro", "k": "spada", "t": 5, "p": 2100, "w": 1.3, "c": "coast", "dmg": 14, "atk": 6},
	"accetta": {"n": "Accetta", "k": "ascia", "t": 1, "p": 45, "w": 1.4, "c": "north", "dmg": 7, "atk": 0},
	"ascia_guerra": {"n": "Ascia da guerra", "k": "ascia", "t": 3, "p": 380, "w": 2.0, "c": "north", "dmg": 11, "atk": 2},
	"mazza_ferrata": {"n": "Mazza ferrata", "k": "mazza", "t": 2, "p": 160, "w": 2.0, "c": "", "dmg": 8, "atk": 2},
	"mazza_arme": {"n": "Mazza d'arme", "k": "mazza", "t": 4, "p": 760, "w": 2.2, "c": "south", "dmg": 11, "atk": 4},
	"spadone": {"n": "Spadone", "k": "spadone", "t": 3, "p": 520, "w": 3.0, "c": "north", "dmg": 15, "atk": 2},
	"spadone_maestro": {"n": "Spadone da maestro", "k": "spadone", "t": 5, "p": 2300, "w": 3.1, "c": "north", "dmg": 19, "atk": 4},
	"lancia_fante": {"n": "Lancia da fante", "k": "lancia", "t": 1, "p": 50, "w": 2.2, "c": "", "dmg": 7, "atk": 1, "charge": 10},
	"lancia_cavaliere": {"n": "Lancia da cavaliere", "k": "lancia", "t": 3, "p": 440, "w": 3.5, "c": "south", "dmg": 10, "atk": 2, "charge": 30},
	"lancia_torneo": {"n": "Lancia da guerra", "k": "lancia", "t": 4, "p": 980, "w": 3.8, "c": "", "dmg": 12, "atk": 3, "charge": 45},
	"roncone": {"n": "Roncone", "k": "alabarda", "t": 2, "p": 210, "w": 3.2, "c": "coast", "dmg": 10, "atk": 1},
	"alabarda": {"n": "Alabarda", "k": "alabarda", "t": 4, "p": 820, "w": 3.4, "c": "north", "dmg": 14, "atk": 3},
	"arco_corto": {"n": "Arco corto", "k": "arco", "t": 1, "p": 70, "w": 0.8, "c": "", "mdmg": 6, "rng": 95.0, "reload": 34},
	"arco_caccia": {"n": "Arco da caccia", "k": "arco", "t": 2, "p": 220, "w": 0.9, "c": "south", "mdmg": 8, "rng": 110.0, "reload": 34},
	"arco_lungo": {"n": "Arco lungo", "k": "arco", "t": 4, "p": 880, "w": 1.1, "c": "south", "mdmg": 11, "rng": 140.0, "reload": 38},
	"balestra_leggera": {"n": "Balestra leggera", "k": "balestra", "t": 2, "p": 260, "w": 3.0, "c": "coast", "mdmg": 10, "rng": 95.0, "reload": 55, "pierce": 2},
	"balestra_pesante": {"n": "Balestra pesante", "k": "balestra", "t": 4, "p": 980, "w": 4.5, "c": "coast", "mdmg": 15, "rng": 115.0, "reload": 70, "pierce": 4},
	"giavellotti": {"n": "Giavellotti", "k": "giavellotto", "t": 2, "p": 120, "w": 2.4, "c": "", "mdmg": 9, "rng": 40.0, "reload": 25, "ammo": 4},
	"frecce": {"n": "Faretra di frecce", "k": "frecce", "t": 1, "p": 30, "w": 0.6, "c": "", "ammo": 24},
	"frecce_guerra": {"n": "Frecce da guerra", "k": "frecce", "t": 3, "p": 140, "w": 0.7, "c": "south", "ammo": 30, "mdmg": 2},
	"dardi": {"n": "Dardi", "k": "dardi", "t": 1, "p": 35, "w": 0.8, "c": "", "ammo": 18},
	"rotella": {"n": "Rotella", "k": "scudo", "t": 1, "p": 50, "w": 2.5, "c": "", "def": 2, "shp": 60},
	"scudo_goccia": {"n": "Scudo a goccia", "k": "scudo", "t": 2, "p": 170, "w": 3.5, "c": "north", "def": 3, "shp": 90},
	"pavese": {"n": "Pavese", "k": "scudo", "t": 3, "p": 360, "w": 6.0, "c": "coast", "def": 4, "shp": 140},
	"scudo_cavaliere": {"n": "Scudo del cavaliere", "k": "scudo", "t": 4, "p": 700, "w": 3.8, "c": "south", "def": 5, "shp": 120},
	"cappuccio": {"n": "Cappuccio imbottito", "k": "elmo", "t": 1, "p": 25, "w": 0.6, "c": "", "arm": 1},
	"cervelliera": {"n": "Cervelliera", "k": "elmo", "t": 2, "p": 140, "w": 1.6, "c": "", "arm": 3},
	"barbuta": {"n": "Barbuta", "k": "elmo", "t": 3, "p": 380, "w": 2.2, "c": "south", "arm": 5},
	"elmo_chiuso": {"n": "Elmo chiuso", "k": "elmo", "t": 4, "p": 820, "w": 2.8, "c": "north", "arm": 7},
	"grande_elmo": {"n": "Grande elmo crestato", "k": "elmo", "t": 5, "p": 1700, "w": 3.2, "c": "north", "arm": 9},
	"giaco": {"n": "Giaco imbottito", "k": "corazza", "t": 1, "p": 80, "w": 4.0, "c": "", "arm": 4},
	"cotta": {"n": "Cotta di maglia", "k": "corazza", "t": 2, "p": 360, "w": 11.0, "c": "", "arm": 12},
	"brigantina": {"n": "Brigantina", "k": "corazza", "t": 3, "p": 820, "w": 12.0, "c": "coast", "arm": 18},
	"corazza": {"n": "Corazza a lame", "k": "corazza", "t": 4, "p": 1600, "w": 15.0, "c": "south", "arm": 24},
	"piastre": {"n": "Armatura di piastre", "k": "corazza", "t": 5, "p": 3400, "w": 20.0, "c": "north", "arm": 32},
	"guanti_cuoio": {"n": "Guanti di cuoio", "k": "guanti", "t": 1, "p": 20, "w": 0.3, "c": "", "arm": 1},
	"guanti_maglia": {"n": "Guanti di maglia", "k": "guanti", "t": 2, "p": 110, "w": 0.8, "c": "", "arm": 2},
	"manopole": {"n": "Manopole", "k": "guanti", "t": 4, "p": 420, "w": 1.2, "c": "north", "arm": 4},
	"stivali": {"n": "Stivali", "k": "gambali", "t": 1, "p": 30, "w": 1.0, "c": "", "arm": 1},
	"calze_maglia": {"n": "Calze di maglia", "k": "gambali", "t": 2, "p": 150, "w": 3.0, "c": "", "arm": 3},
	"schinieri": {"n": "Schinieri", "k": "gambali", "t": 4, "p": 520, "w": 4.0, "c": "south", "arm": 5},
	"mantello_lana": {"n": "Mantello di lana", "k": "mantello", "t": 1, "p": 25, "w": 1.0, "c": "", "arm": 1},
	"mantello_foderato": {"n": "Mantello foderato", "k": "mantello", "t": 2, "p": 140, "w": 1.5, "c": "north", "arm": 2},
	"tabarro": {"n": "Tabarro del capitano", "k": "mantello", "t": 3, "p": 420, "w": 1.8, "c": "coast", "arm": 3},
	"ronzino": {"n": "Ronzino", "k": "cavallo", "t": 1, "p": 120, "w": 0.0, "c": "", "spd": 0.0, "charge": 0, "hp": 10},
	"palafreno": {"n": "Palafreno", "k": "cavallo", "t": 2, "p": 380, "w": 0.0, "c": "coast", "spd": 0.8, "charge": 10, "hp": 15},
	"corsiero": {"n": "Corsiero", "k": "cavallo", "t": 3, "p": 820, "w": 0.0, "c": "south", "spd": 0.6, "charge": 25, "hp": 25},
	"destriero": {"n": "Destriero", "k": "cavallo", "t": 5, "p": 2600, "w": 0.0, "c": "north", "spd": 0.4, "charge": 50, "hp": 60},
	"sella": {"n": "Sella da viaggio", "k": "bardatura", "t": 1, "p": 40, "w": 0.0, "c": "", "hp": 5},
	"gualdrappa": {"n": "Gualdrappa", "k": "bardatura", "t": 2, "p": 260, "w": 0.0, "c": "", "hp": 20},
	"barda": {"n": "Barda di maglia", "k": "bardatura", "t": 4, "p": 1100, "w": 0.0, "c": "north", "hp": 45, "spd": -0.2},
}

const START := {"arma1": "spada_corta", "arma2": "rotella", "testa": "cappuccio", "corpo": "giaco", "gambe": "stivali", "cavallo": "ronzino", "bardatura": "sella"}

static func item(id: String) -> Dictionary:
	return ITEMS.get(id, {})

static func slot_for(id: String) -> String:
	var k: String = item(id).get("k", "")
	return KIND_SLOT.get(k, "arma")

static func is_weapon(id: String) -> bool:
	return item(id).get("k", "") in WEAPONS

static func ensure(c: Campaign) -> void:
	if not c.gear.is_empty():
		return
	for s in START:
		c.gear[s] = START[s]
	# old saves: the three tiers of the old armourer become real items
	var old := c.equip
	match int(old.get("arma", 0)):
		1: c.gear["arma1"] = "spada_arme"
		2: c.gear["arma1"] = "spadone"
		3: c.gear["arma1"] = "spada_maestro"
	match int(old.get("armatura", 0)):
		1: c.gear["corpo"] = "cotta"
		2: c.gear["corpo"] = "corazza"
		3: c.gear["corpo"] = "piastre"
	match int(old.get("cavallo", 0)):
		1: c.gear["cavallo"] = "corsiero"
		2: c.gear["cavallo"] = "destriero"

static func add(c: Campaign, id: String, n := 1) -> void:
	if not ITEMS.has(id):
		return
	c.inv[id] = int(c.inv.get(id, 0)) + n

static func take(c: Campaign, id: String, n := 1) -> bool:
	if int(c.inv.get(id, 0)) < n:
		return false
	c.inv[id] = int(c.inv[id]) - n
	if int(c.inv[id]) <= 0:
		c.inv.erase(id)
	return true

## put on an item from the stores; weapons go in the first free weapon slot (or the given one)
static func equip(c: Campaign, id: String, want_slot := "") -> String:
	if int(c.inv.get(id, 0)) <= 0:
		return "Non c'è nelle salmerie."
	var s := slot_for(id)
	if s == "arma":
		s = want_slot if want_slot.begins_with("arma") else ""
		if s == "":
			for k in ["arma1", "arma2", "arma3", "arma4"]:
				if str(c.gear.get(k, "")) == "":
					s = k
					break
		if s == "":
			s = "arma1"
	take(c, id)
	var old := str(c.gear.get(s, ""))
	if old != "":
		add(c, old)
	c.gear[s] = id
	return ""

static func unequip(c: Campaign, slot: String) -> void:
	var old := str(c.gear.get(slot, ""))
	if old == "":
		return
	add(c, old)
	c.gear.erase(slot)

## total weight carried by the captain
static func gear_weight(c: Campaign) -> float:
	var w := 0.0
	for s in c.gear:
		w += float(item(str(c.gear[s])).get("w", 0.0))
	return w

static func stores_weight(c: Campaign) -> float:
	var w := 0.0
	for id in c.inv:
		w += float(item(id).get("w", 0.0)) * int(c.inv[id])
	return w

## pack animals and carts: how much the company carries before it slows down
static func carry(c: Campaign) -> float:
	return 60.0 + c.men(c.me()) * 1.5

static func load_mult(c: Campaign) -> float:
	var over := stores_weight(c) - carry(c)
	return 1.0 if over <= 0.0 else clampf(1.0 - over / carry(c) * 0.5, 0.6, 1.0)

static func armour(c: Campaign) -> Dictionary:
	var a := {"testa": 0, "corpo": 0, "mani": 0, "gambe": 0}
	for s in ["testa", "corpo", "mani", "gambe", "mantello"]:
		var it := item(str(c.gear.get(s, "")))
		var key: String = "corpo" if s == "mantello" else s
		a[key] = int(a[key]) + int(it.get("arm", 0))
	return a

## the best melee weapon and the ranged kit in the slots
static func loadout(c: Campaign) -> Dictionary:
	var melee := {}
	var ranged := {}
	var ammo := 0
	var shield := {}
	for s in ["arma1", "arma2", "arma3", "arma4"]:
		var id := str(c.gear.get(s, ""))
		var it := item(id)
		if it.is_empty():
			continue
		match it["k"]:
			"arco", "balestra", "giavellotto":
				if ranged.is_empty() or int(it["t"]) > int(ranged["t"]):
					ranged = it
				if it["k"] == "giavellotto":
					ammo += int(it.get("ammo", 0))
			"frecce", "dardi":
				ammo += int(it.get("ammo", 0))
			"scudo":
				shield = it
			_:
				if melee.is_empty() or int(it.get("dmg", 0)) > int(melee.get("dmg", 0)):
					melee = it
	# arrows only fit bows, bolts only crossbows
	if not ranged.is_empty() and ranged["k"] != "giavellotto":
		var need := "frecce" if ranged["k"] == "arco" else "dardi"
		ammo = 0
		for s in ["arma1", "arma2", "arma3", "arma4"]:
			var it := item(str(c.gear.get(s, "")))
			if it.get("k", "") == need:
				ammo += int(it.get("ammo", 0))
	return {"melee": melee, "ranged": ranged, "ammo": ammo, "shield": shield}

## what the gear and the skills give the captain on the field (added to DB.CAPTAIN)
static func captain_mods(c: Campaign) -> Dictionary:
	var m := {"hp": 0.0, "atk": 0.0, "def": 0.0, "dmg": 0.0, "armor": 0.0, "spd": 0.0, "charge": 0.0}
	var lo := loadout(c)
	var arm := armour(c)
	var total := float(int(arm["testa"]) + int(arm["corpo"]) + int(arm["mani"]) + int(arm["gambe"]))
	# the base captain already wears the equivalent of a padded jack
	m["armor"] = total / 8.0 - 1.5
	m["hp"] = total * 1.5
	var mel: Dictionary = lo["melee"]
	if not mel.is_empty():
		m["dmg"] = float(mel.get("dmg", 6)) - 8.0
		m["atk"] = float(mel.get("atk", 0))
		m["charge"] = float(mel.get("charge", 0))
		var sk: String = SKILL_OF.get(mel["k"], "una_mano")
		m["atk"] += Eroe.sk(c, sk) / 40.0
		m["dmg"] += Eroe.sk(c, sk) / 60.0
	else:
		m["dmg"] = -6.0
	var sh: Dictionary = lo["shield"]
	if not sh.is_empty():
		m["def"] = float(sh.get("def", 0)) + Eroe.sk(c, "una_mano") / 80.0
	var horse := item(str(c.gear.get("cavallo", "")))
	var barding := item(str(c.gear.get("bardatura", "")))
	if horse.is_empty():
		m["spd"] = -2.6
		m["charge"] = -50.0
	else:
		m["spd"] = float(horse.get("spd", 0.0)) + float(barding.get("spd", 0.0)) + Eroe.sk(c, "cavalcare") / 150.0
		m["charge"] += float(horse.get("charge", 0)) + Eroe.sk(c, "cavalcare") / 10.0
		m["hp"] += float(horse.get("hp", 0)) + float(barding.get("hp", 0))
	m["spd"] -= maxf(0.0, gear_weight(c) - 18.0) * 0.03
	var rg: Dictionary = lo["ranged"]
	if not rg.is_empty() and int(lo["ammo"]) > 0:
		var rsk: String = SKILL_OF.get(rg["k"], "arco")
		var am := item("frecce_guerra")
		var bonus := 0.0
		for s in ["arma1", "arma2", "arma3", "arma4"]:
			if str(c.gear.get(s, "")) == "frecce_guerra" and rg["k"] == "arco":
				bonus = float(am.get("mdmg", 0))
		m["rng"] = float(rg["rng"]) + Eroe.fx(c, "cap_rng")
		m["ammo"] = float(lo["ammo"])
		m["reload"] = maxf(12.0, float(rg["reload"]) + Eroe.fx(c, "cap_reload") - Eroe.sk(c, rsk) / 12.0)
		m["mdmg"] = float(rg["mdmg"]) + bonus + Eroe.sk(c, rsk) / 30.0 + Eroe.fx(c, "cap_mdmg")
		m["pierce"] = float(rg.get("pierce", 0))
	# perks
	for k in ["hp", "atk", "def", "dmg", "armor", "spd", "charge"]:
		m[k] = float(m[k]) + Eroe.fx(c, "cap_" + k)
	return m

static func sell_price(c: Campaign, id: String) -> int:
	var k := 0.42 * (1.0 + Eroe.fx(c, "price") + Eroe.sk(c, "commercio") / 600.0)
	return maxi(1, int(float(item(id).get("p", 10)) * k))

static func buy_price(c: Campaign, t: Dictionary, id: String) -> int:
	var cul: String = DB.FORGE[DB.FACTIONS.get(t["f"], DB.FACTIONS["valdor"])["culture"]]
	var it := item(id)
	var k := 0.9 if str(it.get("c", "")) == cul else 1.08
	k *= 1.0 - Eroe.fx(c, "price") - Eroe.sk(c, "commercio") / 800.0
	return maxi(1, int(float(it.get("p", 10)) * k))

## the armourer's stock: changes every week, better in rich and big towns
static func shop(c: Campaign, tid: int) -> Dictionary:
	var t: Dictionary = c.towns[tid]
	var week := c.day() / 7
	var key := "%d|%d" % [tid, week]
	if c.shops.has(key):
		return c.shops[key]
	# drop old weeks
	for k in c.shops.keys():
		if not str(k).ends_with("|%d" % week):
			c.shops.erase(k)
	var r := RandomNumberGenerator.new()
	r.seed = c.seed * 31 + tid * 977 + week * 13
	var cul: String = DB.FORGE[DB.FACTIONS.get(t["f"], DB.FACTIONS["valdor"])["culture"]]
	var castle: bool = t.get("kind", "town") == "castle"
	var max_t := 3 + (1 if int(t.get("garrison", 0)) > 120 else 0) + (1 if t.has("capital") else 0)
	var stock := {}
	for id in ITEMS:
		var it: Dictionary = ITEMS[id]
		if int(it["t"]) > max_t:
			continue
		var ch := 0.55 if (it["c"] == "" or it["c"] == cul) else 0.18
		if castle:
			ch *= 0.5
		ch *= 1.2 - int(it["t"]) * 0.15
		if r.randf() < ch:
			stock[id] = 1 + (r.randi_range(0, 3) if int(it["t"]) <= 2 else 0)
	c.shops[key] = stock
	return stock

static func buy(c: Campaign, tid: int, id: String) -> String:
	var st := shop(c, tid)
	if int(st.get(id, 0)) <= 0:
		return "L'armaiolo non ne ha più."
	var p := buy_price(c, c.towns[tid], id)
	if c.gold < p:
		return "Oro insufficiente."
	c.gold -= p
	st[id] = int(st[id]) - 1
	if int(st[id]) <= 0:
		st.erase(id)
	add(c, id)
	Eroe.practice(c, "commercio", 1.0 + p / 400.0)
	return ""

static func sell(c: Campaign, tid: int, id: String) -> String:
	if not take(c, id):
		return "Non c'è nelle salmerie."
	var p := sell_price(c, id)
	c.gold += p
	var st := shop(c, tid)
	st[id] = int(st.get(id, 0)) + 1
	Eroe.practice(c, "commercio", 1.0 + p / 300.0)
	return ""

## what the enemy leaves on the field: a few pieces by the quality of the troops beaten
static func loot(c: Campaign, regs: Array, men_beaten: int) -> Array:
	var best_tier := 1
	for r in regs:
		best_tier = maxi(best_tier, int(DB.unit(r["type"]).get("tier", 1)))
	var n := clampi(men_beaten / 25 + 1, 1, 6)
	n += int(Eroe.fx(c, "loot") * 4.0)
	var out: Array = []
	var ids := ITEMS.keys()
	for k in n:
		for tries in 12:
			var id: String = ids[c.rng.randi_range(0, ids.size() - 1)]
			var it: Dictionary = ITEMS[id]
			if int(it["t"]) <= best_tier and it["k"] != "cavallo" or (it["k"] == "cavallo" and best_tier >= 4 and c.rng.randf() < 0.2):
				add(c, id)
				out.append(id)
				break
	return out

## the forge: turn iron (goods) and coin into a weapon; skill lowers the cost
static func forge_cost(c: Campaign, id: String) -> Dictionary:
	var it := item(id)
	var k := 1.0 - Eroe.fx(c, "forge") - Eroe.sk(c, "forgiare") / 900.0
	return {"gold": int(float(it.get("p", 100)) * 0.35 * k), "ferro": maxi(1, int(it.get("t", 1)) * 2 - int(Eroe.sk(c, "forgiare") / 120))}

static func forgeable(c: Campaign) -> Array:
	var a: Array = []
	for id in ITEMS:
		var it: Dictionary = ITEMS[id]
		if it["k"] in ["spada", "ascia", "mazza", "spadone", "lancia", "alabarda"] and int(it["t"]) <= 2 + Eroe.sk(c, "forgiare") / 60:
			a.append(id)
	return a

static func forge(c: Campaign, id: String) -> String:
	var fc := forge_cost(c, id)
	if c.gold < int(fc["gold"]):
		return "Oro insufficiente."
	if int(c.cargo.get("ferro", 0)) < int(fc["ferro"]):
		return "Serve ferro: compralo al mercato."
	c.gold -= int(fc["gold"])
	c.cargo["ferro"] = int(c.cargo["ferro"]) - int(fc["ferro"])
	if int(c.cargo["ferro"]) <= 0:
		c.cargo.erase("ferro")
	add(c, id)
	Eroe.practice(c, "forgiare", 6.0 + int(item(id)["t"]) * 4.0)
	return ""

## melt a piece back into iron
static func smelt(c: Campaign, id: String) -> String:
	if not is_weapon(id) or not take(c, id):
		return "Non si può fondere."
	c.cargo["ferro"] = int(c.cargo.get("ferro", 0)) + maxi(1, int(item(id)["t"]))
	Eroe.practice(c, "forgiare", 3.0)
	return ""

static func stat_line(id: String) -> String:
	var it := item(id)
	if it.is_empty():
		return ""
	var s: Array = []
	if it.has("dmg"): s.append("danno %d" % int(it["dmg"]))
	if it.has("atk") and int(it["atk"]) > 0: s.append("attacco +%d" % int(it["atk"]))
	if it.has("mdmg"): s.append("tiro %d" % int(it["mdmg"]))
	if it.has("rng"): s.append("gittata %d" % int(it["rng"]))
	if it.has("ammo"): s.append("colpi %d" % int(it["ammo"]))
	if it.has("def"): s.append("difesa +%d" % int(it["def"]))
	if it.has("arm"): s.append("armatura %d" % int(it["arm"]))
	if it.has("charge") and int(it["charge"]) > 0: s.append("carica +%d" % int(it["charge"]))
	if it.has("spd") and float(it["spd"]) != 0.0: s.append("velocità %+.1f" % float(it["spd"]))
	if it.has("hp"): s.append("vita +%d" % int(it["hp"]))
	if float(it.get("w", 0.0)) > 0.0: s.append("%.1f kg" % float(it["w"]))
	return "  ·  ".join(s)
