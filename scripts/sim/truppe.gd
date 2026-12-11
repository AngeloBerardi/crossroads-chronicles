class_name Truppe
extends RefCounted
## The company's men and how they become soldiers.
##
## The company is a few stacks of men, one per type ({type, men, xp, px}): xp is how seasoned the
## stack is in battle (0..6), px the training it has piled up towards promotions. A promotion
## turns some men of a stack into the next type along a branch of the tree, one man for `need`
## points and a price for the new kit. The lower grades are open to everyone; the fourth and the
## fifth need the captain's talents (Addestramento). How many men follow you depends on the
## captain: his level, his Condotta talents, the clan's rank.
## Pure and static: only the campaign's data and its rng.

## the tree: from each type, what it can become
const TREE := {
	"recruit": ["militia", "javelin", "archers"],
	"militia": ["lightcav", "swords", "spears", "macemen"],
	"javelin": ["marines", "handgunners"],
	"archers": ["longbow", "xbows"],
	"lightcav": ["knights", "stradiots", "mcrossbow"],
	"swords": ["rotellieri", "twohanders"],
	"spears": ["pikes", "halberds"],
	"macemen": ["halberds", "twohanders"],
	"marines": ["rotellieri"],
	"xbows": ["pavesari", "mcrossbow"],
	"knights": ["gendarmi"],
	"bandits": ["militia"],
	"brigands": ["archers"],
	# the far cultures: a root, two lines, then the elite
	"bor_levy": ["bor_axes","bor_hunters"],
	"bor_axes": ["bor_shields"],
	"bor_hunters": ["bor_skiers"],
	"bor_shields": ["bor_hearth","bor_riders"],
	"bor_skiers": ["bor_riders"],
	"ste_herder": ["ste_fieldarch","ste_lightlance"],
	"ste_fieldarch": ["ste_steppebow"],
	"ste_lightlance": ["ste_horsearch"],
	"ste_horsearch": ["ste_cataphract","ste_falcons"],
	"ste_steppebow": ["ste_falcons"],
	"mon_levy": ["mon_pikes","mon_xbow"],
	"mon_pikes": ["mon_close","mon_axes"],
	"mon_xbow": ["mon_heavyxbow"],
	"mon_close": ["mon_riders"],
	"mon_axes": ["mon_riders"],
	"des_levy": ["des_dunes","des_slings"],
	"des_dunes": ["des_sabres","des_camels"],
	"des_slings": ["des_fire"],
	"des_sabres": ["des_veiled"],
	"des_camels": ["des_veiled"],
	"sav_levy": ["sav_jav","sav_runners"],
	"sav_jav": ["sav_archers"],
	"sav_runners": ["sav_shields"],
	"sav_shields": ["sav_lions","sav_elephants"],
	"sav_archers": ["sav_lions"],
	"for_levy": ["for_blow","for_bamboo"],
	"for_blow": ["for_ambush","for_vault"],
	"for_bamboo": ["for_ambush"],
	"for_ambush": ["for_panther","for_buffalo"],
	"for_vault": ["for_panther"],
	"iso_levy": ["iso_marines","iso_harpoon"],
	"iso_marines": ["iso_boarders"],
	"iso_harpoon": ["iso_bowmen"],
	"iso_boarders": ["iso_corsairs"],
	"iso_bowmen": ["iso_guns","iso_corsairs"],
}
## training points per man to leave a grade
const NEED := {1: 15, 2: 35, 3: 70, 4: 130}
const ROLE := {"foot": "Fanteria", "archer": "Tiratori", "cav": "Cavalleria"}

static func tier(t: String) -> int:
	return int(DB.unit(t).get("tier", 1))

static func role(t: String) -> String:
	return str(DB.unit(t)["kind"])

# ---------------------------------------------------------------- how many men follow you
static func men(c: Campaign) -> int:
	var n := 0
	for r in c.me()["regs"]:
		n += int(r["men"])
	return n

static func cap(c: Campaign) -> int:
	return 14 + 2 * int(c.hero.get("lvl", 1)) + int(Eroe.fx(c, "men")) + 8 * Politica.clan_tier(c) \
		+ 2 * Eroe.old_level(c, "comando")

static func room(c: Campaign) -> int:
	return maxi(0, cap(c) - men(c))

## men join a stack of their type (a new stack if there is none)
static func add(c: Campaign, type: String, n: int, xp := 0, px := 0) -> int:
	n = mini(n, room(c))
	if n <= 0:
		return 0
	var regs: Array = c.me()["regs"]
	for r in regs:
		if r["type"] == type:
			var tot := int(r["men"]) + n
			r["xp"] = int(round((float(r["xp"]) * int(r["men"]) + float(xp) * n) / float(tot)))
			r["px"] = int(r.get("px", 0)) + px * n
			r["men"] = tot
			return n
	regs.append({"type": type, "men": n, "xp": xp, "px": px * n})
	return n

## merge stacks of the same type, drop empty ones, keep the tree order (foot, shooters, horse)
static func normalize(c: Campaign) -> void:
	var m := c.me()
	var by := {}
	var order: Array = []
	for r in m["regs"]:
		var t := str(r["type"])
		if int(r["men"]) <= 0:
			continue
		if not by.has(t):
			by[t] = {"type": t, "men": 0, "xp": 0, "px": 0}
			order.append(t)
		var s: Dictionary = by[t]
		var tot := int(s["men"]) + int(r["men"])
		s["xp"] = int(round((float(s["xp"]) * int(s["men"]) + float(r.get("xp", 0)) * int(r["men"])) / float(tot)))
		s["px"] = int(s["px"]) + int(r.get("px", 0))
		s["men"] = tot
	order.sort_custom(func(a, b):
		var ka := ["foot", "archer", "cav"].find(role(a))
		var kb := ["foot", "archer", "cav"].find(role(b))
		return ka < kb if ka != kb else tier(a) < tier(b))
	var out: Array = []
	for t in order:
		out.append(by[t])
	m["regs"] = out

# ---------------------------------------------------------------- promotions
static func need(c: Campaign, t: String) -> int:
	return maxi(5, int(NEED.get(tier(t), 999) * (1.0 - Eroe.fx(c, "pxneed"))))

## can the company make this type at all (the captain's talents open the high grades)
static func unlocked(c: Campaign, to: String) -> bool:
	var tr := tier(to)
	if tr >= 5:
		return Eroe.fx(c, "tier5") > 0.0
	if tr >= 4:
		return Eroe.fx(c, "tier4") > 0.0
	return true

static func lock_reason(to: String) -> String:
	return "Serve il talento «Le lance del condottiero»" if tier(to) >= 5 else "Serve il talento «Maestri d'armi»"

## men of a stack ready to move up
static func ready(c: Campaign, r: Dictionary) -> int:
	if not TREE.has(r["type"]):
		return 0
	return mini(int(r["men"]), int(r.get("px", 0)) / need(c, r["type"]))

static func cost_each(c: Campaign, from: String, to: String) -> int:
	var k := 1.0 - Eroe.fx(c, "promo")
	if role(to) == "cav":
		k -= Eroe.fx(c, "cavpromo")
	return maxi(1, int(maxf(0.0, float(DB.unit(to)["cost"]) - float(DB.unit(from)["cost"]) * 0.5) / 10.0 * maxf(0.3, k) * 1.0) + 2)

static func promote(c: Campaign, from: String, to: String, n: int) -> String:
	var r := {}
	for s in c.me()["regs"]:
		if s["type"] == from:
			r = s
	if r.is_empty() or not (to in TREE.get(from, [])):
		return "Il reparto non può diventare questo."
	if not unlocked(c, to):
		return lock_reason(to)
	n = mini(n, ready(c, r))
	if n <= 0:
		return "Non sono ancora pronti: servono più battaglie o più esercizio."
	var cost := cost_each(c, from, to) * n
	if c.gold < cost:
		return "Oro insufficiente."
	c.gold -= cost
	r["px"] = int(r["px"]) - need(c, from) * n
	r["men"] = int(r["men"]) - n
	# the promoted keep some of their battle sense
	var keep := maxi(0, int(r["xp"]) - 1)
	var regs: Array = c.me()["regs"]
	var placed := false
	for s in regs:
		if s["type"] == to:
			var tot := int(s["men"]) + n
			s["xp"] = int(round((float(s["xp"]) * int(s["men"]) + keep * n) / float(tot)))
			s["men"] = tot
			placed = true
	if not placed:
		regs.append({"type": to, "men": n, "xp": keep, "px": 0})
	normalize(c)
	Eroe.practice(c, "comando", 2.0 + n * 0.5)
	c._note("%d uomini promossi: ora sono %s.", [n, "unit_" + to])
	Ambizioni.count(c, "promoted", n)
	return ""

## how many promotions are waiting (for the badges)
static func waiting(c: Campaign) -> int:
	var k := 0
	for r in c.me()["regs"]:
		if ready(c, r) > 0:
			for to in TREE.get(r["type"], []):
				if unlocked(c, to):
					k += 1
					break
	return k

# ---------------------------------------------------------------- training
## a day: drill in camp (talent), a little practice on the road
static func day(c: Campaign) -> void:
	var drill := Eroe.fx(c, "train") + (1.0 if Cronache.has(c, "drill") else 0.0)
	for r in c.me()["regs"]:
		var gain := drill * int(r["men"])
		# without talents the men still learn something by marching together, slowly
		if c.day() % 3 == 0:
			gain += int(r["men"]) * 0.5
		r["px"] = int(r.get("px", 0)) + int(gain)

## after a battle: the survivors learn from what they faced
static func battle(c: Campaign, enemy_power: float, won: bool) -> void:
	var regs: Array = c.me()["regs"]
	var alive := maxi(1, men(c))
	var pool := enemy_power / 6.0 * (1.0 if won else 0.4) * (1.0 + Eroe.fx(c, "bxp"))
	for r in regs:
		var share := pool * float(r["men"]) / float(alive)
		# low grades learn faster from a fight than old hands
		share *= 1.3 - 0.15 * tier(r["type"])
		r["px"] = int(r.get("px", 0)) + int(share)
		if won and int(r["men"]) > 0:
			r["xp"] = mini(int(r["xp"]) + 1, 6)

## a report of the company by role: [[role name, men, [types]], ...]
static func by_role(c: Campaign) -> Array:
	var out: Array = []
	for k in ["foot", "archer", "cav"]:
		var n := 0
		var types: Array = []
		for r in c.me()["regs"]:
			if role(r["type"]) == k:
				n += int(r["men"])
				types.append(r["type"])
		if n > 0:
			out.append([ROLE[k], n, types])
	return out

## all the types reachable from one, by grade (for the tree page)
static func branches(from: String) -> Array:
	var out: Array = []
	var frontier: Array = [from]
	while not frontier.is_empty():
		var nxt: Array = []
		for t in frontier:
			for to in TREE.get(t, []):
				if not (to in out):
					out.append(to)
					nxt.append(to)
		frontier = nxt
	return out
