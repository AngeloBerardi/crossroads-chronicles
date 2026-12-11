class_name Assedi
extends RefCounted
## Sieges on the campaign map.
## Yours: a camp where engineers raise engines with timber and iron, machines that batter the walls
## day after day, hunger inside, sorties, relief armies, terms of surrender, and at last the assault.
## Theirs: lords who lay siege to towns (yours too, and you can hold the walls in person).

const GATE := BattleSim.SEG_SIDE                 # index of the gate among the wall stretches

const ENGINES := {
	"ladders":   {"name": "Scale", "gold": 30, "legno": 4, "ferro": 0, "work": 18, "max": 3,
		"desc": "Più scale alle mura: salgono più uomini insieme."},
	"ram":       {"name": "Ariete coperto", "gold": 80, "legno": 10, "ferro": 3, "work": 50, "max": 2,
		"desc": "Sfonda la porta al riparo del suo tetto."},
	"tower":     {"name": "Torre d'assedio", "gold": 160, "legno": 24, "ferro": 4, "work": 120, "max": 2,
		"desc": "Cala un ponte sulle mura: si sale in massa."},
	"ballista":  {"name": "Balista", "gold": 140, "legno": 8, "ferro": 6, "work": 70, "max": 2,
		"desc": "Tiro preciso su uomini e macchine: zittisce i difensori."},
	"catapult":  {"name": "Catapulta", "gold": 190, "legno": 14, "ferro": 5, "work": 90, "max": 3,
		"desc": "Massi sulle mura: le incrina giorno dopo giorno."},
	"trebuchet": {"name": "Trabucco", "gold": 340, "legno": 30, "ferro": 8, "work": 170, "max": 2,
		"desc": "Il contrappeso che apre le brecce."},
}
const AIMS := {"porta": "La porta", "sinistra": "Le mura a sinistra", "destra": "Le mura a destra", "sparso": "Tutta la cinta"}
const AIM_SEGS := {"porta": [7], "sinistra": [6, 5, 4], "destra": [8, 9, 10], "sparso": [7, 5, 9, 6, 8, 3, 11]}
const MARKUP := 2.2          # what engineers pay for timber and iron bought on the spot

# ---------------------------------------------------------------- the camp
static func camp(c: Campaign, tid: int) -> Dictionary:
	return c.siege_camp if int(c.siege_camp.get("town", -1)) == tid else {}

static func open(c: Campaign, tid: int) -> Dictionary:
	if camp(c, tid).is_empty():
		c.siege_camp = {"town": tid, "days": 0, "eng": {}, "queue": [], "wall": {}, "aim": "porta", "hunger": 0, "asked": -1}
		var m := c.me()
		m["tx"] = m["x"]
		m["ty"] = m["y"]
		c._note("La compagnia pianta il campo davanti a %s.", [c.towns[tid]["name"]])
	return c.siege_camp

static func lift(c: Campaign) -> void:
	c.siege_camp = {}

## marching away from the walls abandons the camp
static func check_camp(c: Campaign) -> void:
	if c.siege_camp.is_empty():
		return
	var tid := int(c.siege_camp.get("town", -1))
	var m := c.me()
	var t: Dictionary = c.towns[tid]
	if c.can_enter(t) or Vector2(m["x"], m["y"]).distance_to(Vector2(t["x"], t["y"])) > 28.0:
		lift(c)
		c._note("Il campo davanti a %s è abbandonato.", [t["name"]])

## work points a day: more hands and a captain who knows engines build faster
static func hands(c: Campaign) -> int:
	var base := clampi(int(c.men(c.me()) / 5.0), 8, 50)
	return int(round(base * (1.0 + Eroe.sk(c, "ingegneria") / 200.0 + Eroe.fx(c, "engines"))))

static func built(c: Campaign, k: String) -> int:
	return int(c.siege_camp.get("eng", {}).get(k, 0))

static func queued(c: Campaign, k: String) -> int:
	var n := 0
	for q in c.siege_camp.get("queue", []):
		if q["k"] == k:
			n += 1
	return n

## price of one engine now: coin, timber and iron from your wagons, the missing ones at a markup
static func cost(c: Campaign, k: String) -> Dictionary:
	var e: Dictionary = ENGINES[k]
	var wood := int(e["legno"])
	var iron := int(e["ferro"])
	var own_wood := mini(wood, int(c.cargo.get("legno", 0)))
	var own_iron := mini(iron, int(c.cargo.get("ferro", 0)))
	var extra := int(round((wood - own_wood) * int(Borghi.GOODS["legno"]["base"]) * MARKUP + (iron - own_iron) * int(Borghi.GOODS["ferro"]["base"]) * MARKUP))
	var gold := int(round(int(e["gold"]) * (1.0 - Eroe.fx(c, "engines"))))
	return {"gold": gold, "legno": wood, "ferro": iron, "own_legno": own_wood, "own_ferro": own_iron, "extra": extra, "total": gold + extra}

static func order(c: Campaign, tid: int, k: String) -> String:
	open(c, tid)
	if built(c, k) + queued(c, k) >= int(ENGINES[k]["max"]):
		return "Ne avete già abbastanza."
	var p := cost(c, k)
	if c.gold < int(p["total"]):
		return "Oro insufficiente."
	c.gold -= int(p["total"])
	for g in ["legno", "ferro"]:
		if int(p["own_" + g]) > 0:
			c.cargo[g] = int(c.cargo[g]) - int(p["own_" + g])
	c.siege_camp["queue"].append({"k": k, "work": int(ENGINES[k]["work"])})
	return ""

## days the engineers need to finish what is queued
static func queue_days(c: Campaign) -> int:
	var work := 0
	for q in c.siege_camp.get("queue", []):
		work += int(q["work"])
	return 0 if work <= 0 else int(ceil(float(work) / float(maxi(1, hands(c)))))

static func walls_of(t: Dictionary) -> int:
	return clampi(int(t.get("build", {}).get("mura", 1)), 1, 3)

static func damage(c: Campaign, seg: int) -> float:
	return float(c.siege_camp.get("wall", {}).get(str(seg), 0.0))

static func breaches(c: Campaign) -> int:
	var n := 0
	for k in c.siege_camp.get("wall", {}):
		if float(c.siege_camp["wall"][k]) >= 1.0:
			n += 1
	return n

## one day of siege. Returns {"lines": [[template, args]], "sortie": bool}
static func day(c: Campaign, tid: int) -> Dictionary:
	open(c, tid)
	var t: Dictionary = c.towns[tid]
	var out := {"lines": [], "sortie": false}
	var m := c.me()
	m["tx"] = m["x"]
	m["ty"] = m["y"]
	c.advance(24.0)
	var s: Dictionary = c.siege_camp
	if s.is_empty():
		return out
	s["days"] = int(s["days"]) + 1
	_build(c, out)
	_bombard(c, t, out)
	_counterfire(c, t, out)
	# hunger: the granaries empty (Borghi stops the supplies), then the men
	if float(t.get("foodst", 0.0)) <= 0.0:
		var lose := int(int(t["garrison"]) * 0.07) + 2
		t["garrison"] = maxi(8, int(t["garrison"]) - lose)
		s["hunger"] = int(s["hunger"]) + 1
		out["lines"].append(["In città si muore di fame: %d difensori in meno.", [lose]])
	elif int(s["days"]) % 3 == 1:
		out["lines"].append(["Dalle mura arriva ancora odore di pane: hanno scorte.", []])
	if int(s["days"]) == 3:
		_call_relief(c, t, out)
	var bold := float(t["garrison"]) * 14.0 > c.power(m) * 0.6
	var chance := 0.06 + (0.12 if bold else 0.0) + (0.08 if int(s["hunger"]) > 1 else 0.0)
	if int(s["days"]) >= 2 and c.rng.randf() < chance and int(t["garrison"]) >= 30:
		out["sortie"] = true
		out["lines"].append(["La guarnigione esce all'improvviso: puntano alle macchine!", []])
	for line in out["lines"]:
		c._note(line[0], line[1])
	return out

static func _build(c: Campaign, out: Dictionary) -> void:
	var s: Dictionary = c.siege_camp
	var points := hands(c)
	while points > 0 and not s["queue"].is_empty():
		var q: Dictionary = s["queue"][0]
		var step := mini(points, int(q["work"]))
		q["work"] = int(q["work"]) - step
		points -= step
		if int(q["work"]) <= 0:
			s["queue"].pop_front()
			var k := str(q["k"])
			s["eng"][k] = int(s["eng"].get(k, 0)) + 1
			Eroe.practice(c, "ingegneria", 12.0)
			out["lines"].append(["Gli ingegneri finiscono: %s.", [ENGINES[k]["name"]]])

static func _bombard(c: Campaign, t: Dictionary, out: Dictionary) -> void:
	var s: Dictionary = c.siege_camp
	var shots: Array = []
	for i in built(c, "trebuchet"):
		shots.append(0.24)
	for i in built(c, "catapult"):
		shots.append(0.11)
	if shots.is_empty():
		return
	var skill := (1.0 + Eroe.sk(c, "ingegneria") / 250.0 + Eroe.fx(c, "siege") * 0.5) / (1.0 + 0.3 * (walls_of(t) - 1))
	var list: Array = AIM_SEGS[str(s["aim"])]
	for power in shots:
		var seg := -1
		if str(s["aim"]) == "sparso":
			seg = int(list[c.rng.randi_range(0, list.size() - 1)])
		else:
			for k in list:
				if damage(c, int(k)) < 1.0:
					seg = int(k)
					break
		if seg < 0:
			continue
		var before := damage(c, seg)
		var now := minf(1.0, before + float(power) * skill * c.rng.randf_range(0.75, 1.25))
		s["wall"][str(seg)] = now
		if before < 1.0 and now >= 1.0:
			out["lines"].append(["La porta è a pezzi: si può entrare!", []] if seg == GATE else ["Un tratto di mura crolla: c'è una breccia!", []])
	# the masons inside patch what is not yet down
	var worst := -1
	for k in s["wall"]:
		var d := float(s["wall"][k])
		if d < 1.0 and (worst < 0 or d > damage(c, worst)):
			worst = int(k)
	if worst >= 0:
		s["wall"][str(worst)] = maxf(0.0, damage(c, worst) - 0.025 * walls_of(t))

static func _counterfire(c: Campaign, t: Dictionary, out: Dictionary) -> void:
	var s: Dictionary = c.siege_camp
	var risk := 0.07 * (walls_of(t) - 1) - 0.05 * built(c, "ballista")
	if risk <= 0.0 or c.rng.randf() >= risk:
		return
	for k in ["trebuchet", "catapult", "tower", "ram"]:
		if built(c, k) > 0:
			s["eng"][k] = built(c, k) - 1
			out["lines"].append(["I difensori incendiano una vostra macchina: %s.", [ENGINES[k]["name"]]])
			return

## the nearest friendly lord of the town marches to break the siege
static func _call_relief(c: Campaign, t: Dictionary, out: Dictionary) -> void:
	var at := Vector2(t["x"], t["y"])
	var best: Dictionary = {}
	var bd := 260.0
	for p in c.parties:
		if p.get("gone", false) or p["kind"] != "lord" or p["f"] != t["f"]:
			continue
		var d := at.distance_to(Vector2(p["x"], p["y"]))
		if d < bd and c.power(p) > c.power(c.me()) * 0.55:
			bd = d
			best = p
	if best.is_empty():
		out["lines"].append(["Nessuno viene in soccorso di %s.", [t["name"]]])
		return
	best["goal"] = "relieve"
	best["goal_id"] = int(t["id"])
	out["lines"].append(["%s marcia in soccorso di %s: arriverà tra %d giorni circa.", [best["name"], t["name"], maxi(1, int(ceil(bd / (c.speed(best) * 24.0))))]])

# ---------------------------------------------------------------- terms
static func terms_chance(c: Campaign, tid: int) -> float:
	var t: Dictionary = c.towns[tid]
	var s := camp(c, tid)
	if s.is_empty():
		return 0.0
	var ratio := c.power(c.me()) / maxf(1.0, float(t["garrison"]) * 14.0)
	if ratio < 0.8:
		return 0.0
	var k := 0.14 * (ratio - 1.0) + 0.13 * int(s["hunger"]) + 0.22 * mini(breaches(c), 3) + 0.015 * int(s["days"]) + Eroe.sk(c, "fascino") / 1200.0
	return clampf(k, 0.0, 0.95)

static func offer_terms(c: Campaign, tid: int) -> String:
	var s := camp(c, tid)
	if s.is_empty():
		return "Prima piantate il campo."
	if int(s["asked"]) == int(s["days"]):
		return "Avete già parlamentato oggi."
	s["asked"] = int(s["days"])
	if c.rng.randf() >= terms_chance(c, tid):
		return "La guarnigione rifiuta e vi lancia insulti dalle mura."
	var t: Dictionary = c.towns[tid]
	var old: String = t["f"]
	Cronache.take_town(c, t)
	# a town that opens its gates is remembered less bitterly than a stormed one
	c.rep[old] = int(c.rep.get(old, 0)) + 20
	t["fresh"] = c.day()
	Eroe.practice(c, "fascino", 20.0)
	lift(c)
	return "La città apre le porte: la guarnigione se ne va con le sue armi."

## let the men loose in a town just taken: coin and cheer now, ruin and hatred after
static func sack_value(t: Dictionary) -> int:
	return 250 + int(float(t.get("pro", 1000.0)) * 0.35)

static func sack(c: Campaign, tid: int) -> String:
	var t: Dictionary = c.towns[tid]
	if int(t.get("fresh", -1)) != c.day() or t["f"] != "player":
		return "È passato il momento."
	var coin := sack_value(t)
	c.gold += coin
	c.morale = minf(100.0, c.morale + 15.0)
	t["pro"] = float(t.get("pro", 1000.0)) * 0.55
	if t.has("loy"):
		t["loy"] = maxf(0.0, float(t["loy"]) - 40.0)
	for f in c._realms():
		c.rep[f] = int(c.rep.get(f, 0)) - 6
	t.erase("fresh")
	Eroe.practice(c, "furfanteria", 20.0)
	c._note("%s è saccheggiata: %d fiorini, e un nome che farà paura.", [t["name"], coin])
	return ""

# ---------------------------------------------------------------- battles
## engines and damage for an assault from your camp
static func assault_extras(c: Campaign, tid: int) -> Dictionary:
	var t: Dictionary = c.towns[tid]
	var s := camp(c, tid)
	var walls := walls_of(t)
	var eng := {}
	var dmg := {}
	if not s.is_empty():
		eng = s["eng"].duplicate()
		for k in s["wall"]:
			dmg[int(k)] = float(s["wall"][k])
	return {"walls": walls, "engines": eng, "wall_damage": dmg, "def_engines": defences(walls, int(s.get("hunger", 0)))}

static func defences(walls: int, hunger := 0) -> Dictionary:
	return {"ballista": maxi(0, walls - 1 - hunger / 4), "catapult": 1 if walls >= 3 else 0, "oil": maxi(0, 1 + walls - hunger / 3)}

## what the assault left behind when it failed: breaches stay, burnt engines are gone
static func after_assault(c: Campaign, tid: int, res: Dictionary) -> void:
	var s := camp(c, tid)
	if s.is_empty():
		return
	for k in res.get("wall_damage", {}):
		s["wall"][str(k)] = maxf(damage(c, int(k)), float(res["wall_damage"][k]))
	var lost: Dictionary = res.get("engines_lost", {})
	for k in lost:
		s["eng"][k] = maxi(0, int(s["eng"].get(k, 0)) - int(lost[k]))

## a sortie the player does not meet in the field costs engines and men
static func ignore_sortie(c: Campaign, tid: int) -> String:
	var s := camp(c, tid)
	if s.is_empty():
		return ""
	c._bleed(c.me(), 0.04)
	for k in ["trebuchet", "catapult", "tower", "ram", "ballista", "ladders"]:
		if int(s["eng"].get(k, 0)) > 0:
			s["eng"][k] = int(s["eng"][k]) - 1
			return "La sortita brucia una macchina e torna dentro."
	s["queue"] = []
	return "La sortita disperde i carpentieri: il lavoro va rifatto."

# ---------------------------------------------------------------- sieges laid by lords
static func besieged(t: Dictionary) -> bool:
	return t.has("siege")

## days a town holds before the besiegers storm it
static func holds_for(t: Dictionary) -> int:
	var b: Dictionary = t.get("build", {})
	return 3 + 2 * walls_of(t) + int(b.get("granaio", 0)) + int(float(t.get("foodst", 0.0)) / 90.0)

static func ai_day(c: Campaign) -> void:
	for p in c.parties:
		if p.get("gone", false) or p["goal"] != "siege":
			continue
		var t: Dictionary = c.towns[int(p["goal_id"])]
		if not c.at_war(p["f"], t["f"]):
			p["goal"] = "patrol"
			continue
		if Vector2(p["x"], p["y"]).distance_to(Vector2(t["x"], t["y"])) > 9.0:
			continue
		if not t.has("siege"):
			t["siege"] = {"by": int(p["id"]), "day": 0, "need": holds_for(t)}
			if t["f"] == "player":
				c._note("%s assedia la vostra %s: avete %d giorni per soccorrerla.", [p["name"], t["name"], t["siege"]["need"]])
				c.alarm = int(t["id"])
			else:
				c._note("%s pone l'assedio a %s.", [p["name"], t["name"]])
			continue
		if int(t["siege"]["by"]) != int(p["id"]):
			continue
		t["siege"]["day"] = int(t["siege"]["day"]) + 1
		if int(t["siege"]["day"]) >= int(t["siege"]["need"]):
			_storm(c, p, t)
	for t in c.towns:
		if t.has("siege"):
			var p := c.party_by_id(int(t["siege"]["by"]))
			if p.is_empty() or p.get("gone", false) or p["goal"] != "siege" or int(p["goal_id"]) != int(t["id"]):
				t.erase("siege")
				c._note("L'assedio di %s è tolto.", [t["name"]])

static func _storm(c: Campaign, p: Dictionary, t: Dictionary) -> void:
	var att := c.power(p) * c.rng.randf_range(0.85, 1.15)
	var def := float(t["garrison"]) * (9.0 + 4.0 * walls_of(t))
	t.erase("siege")
	p["goal"] = "patrol"
	if att > def:
		fall(c, t, p)
	else:
		c._bleed(p, 0.22)
		c._note("L'assalto a %s fallisce: %s si ritira con gravi perdite.", [t["name"], p["name"]])

static func fall(c: Campaign, t: Dictionary, p: Dictionary) -> void:
	if t["f"] == "player":
		c._note("Avete perso %s: l'ha presa %s.", [t["name"], DB.FACTIONS[p["f"]]["name"]])
	else:
		c._note("%s cade in mano a %s!", [t["name"], DB.FACTIONS[p["f"]]["name"]])
	t["f"] = p["f"]
	t["garrison"] = 60
	t["queue"] = []
	t.erase("siege")
	Politica.new_fief(c, t, p)
	c._bleed(p, 0.15)

## what the besiegers of your town have built by the day you meet them
static func their_engines(day_n: int) -> Dictionary:
	return {"ladders": 2, "ram": 1 if day_n >= 1 else 0, "catapult": clampi(day_n / 3, 0, 2),
		"tower": 1 if day_n >= 4 else 0, "trebuchet": 1 if day_n >= 6 else 0}
