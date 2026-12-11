class_name Sorte
extends RefCounted
## What a bad day costs the captain: wounds that weigh for days, and captivity, which is paid in
## gold, in time or with a night escape.

const HURT_HP := 0.6          # a wounded captain fights with this share of his health
const HURT_PACE := 0.92       # and the company marches slower

static func heal_days(c: Campaign, base: int) -> int:
	var help := minf(0.5, Eroe.sk(c, "medicina") / 500.0 + Eroe.sk(c, "atletica") / 600.0)
	if Cronache.has(c, "medic"):
		help += 0.2
	return maxi(1, int(round(base * (1.0 - help))))

static func wounded(c: Campaign) -> bool:
	return c.wound > 0

static func wound(c: Campaign, base: int) -> void:
	c.wound = maxi(c.wound, heal_days(c, base))
	c._note("Il capitano è ferito: gli servono %d giorni.", [c.wound])

static func new_day(c: Campaign) -> void:
	if c.wound > 0:
		c.wound -= 1
		if c.wound == 0:
			c._note("Il capitano è guarito.")

## called once a field battle or an assault is over
static func after_battle(c: Campaign, foe: Dictionary, won: bool, res: Dictionary) -> void:
	var down: bool = (res.get("captain_dead", [false, false]) as Array)[0]
	if won or foe.is_empty() or str(foe.get("kind", "")) in ["garrison", "sortie"]:
		if down:
			wound(c, c.rng.randi_range(3, 6))
		return
	var chance := 0.4 if foe.get("kind", "") == "lord" else 0.16
	if down:
		chance += 0.3
	chance -= Eroe.sk(c, "cavalcare") / 1000.0
	chance *= [0.4, 1.0, 1.25, 1.4][clampi(c.diff, 0, 3)]
	if c.rng.randf() < chance:
		capture(c, foe)
	elif down or c.rng.randf() < 0.4:
		wound(c, c.rng.randi_range(4, 9))

static func ransom_for(c: Campaign, foe: Dictionary) -> int:
	var k := 1.4 if foe.get("kind", "") == "lord" else 1.0
	return int((120.0 + c.renown * 2.0 + maxi(0, c.gold) * 0.12) * k)

static func capture(c: Campaign, foe: Dictionary) -> void:
	c.captive = {"by": str(foe.get("name", "Briganti")), "f": str(foe.get("f", "bandits")), "ransom": ransom_for(c, foe), "tries": 0}
	c._note("Il capitano è stato catturato (%s).", [c.captive["by"]])

static func escape_chance(c: Campaign) -> float:
	var k := 0.25 + Eroe.sk(c, "atletica") / 400.0 + Eroe.sk(c, "furfanteria") / 400.0 - 0.08 * int(c.captive.get("tries", 0))
	return clampf(k, 0.1, 0.8)

static func pay(c: Campaign) -> String:
	if c.captive.is_empty():
		return ""
	var sum := int(c.captive["ransom"])
	if c.gold < sum:
		return "Oro insufficiente."
	c.gold -= sum
	c._note("Riscatto pagato: %d fiorini.", [sum])
	_free(c, 1)
	return ""

## a try in the night: true if the captain gets away
static func escape(c: Campaign) -> bool:
	if c.rng.randf() < escape_chance(c):
		Eroe.practice(c, "atletica", 25.0)
		Eroe.practice(c, "furfanteria", 25.0)
		c._note("Il capitano fugge nella notte e ritrova i suoi.")
		_free(c, 1)
		return true
	c.captive["tries"] = int(c.captive.get("tries", 0)) + 1
	c.captive["ransom"] = int(int(c.captive["ransom"]) * 1.1)
	_pass(c, 2)
	wound(c, 4)
	return false

## wait to be let go: it takes days, and the company thins out and the chest empties meanwhile
static func wait_out(c: Campaign) -> int:
	var days := c.rng.randi_range(7, 14)
	c.gold = int(maxi(0, c.gold) * 0.7)
	c._bleed(c.me(), 0.25)
	if c.me()["regs"].is_empty():
		c.me()["regs"] = [{"type": "recruit", "men": 5, "xp": 0, "px": 0}]
	Commercio.rout(c)
	c._note("Dopo %d giorni di prigionia il capitano è libero.", [days])
	_free(c, days)
	return days

static func _pass(c: Campaign, days: int) -> void:
	for k in days:
		c.hours += 24.0
		c._new_day()

static func _free(c: Campaign, days: int) -> void:
	c.captive = {}
	_pass(c, days)
	# back among friends
	var m := c.me()
	var here := Vector2(m["x"], m["y"])
	var best := -1
	var bd := INF
	for t in c.towns:
		if t.get("kind", "town") != "town" or (c.hostile_to_player(t["f"]) and t["f"] != "player"):
			continue
		var d := Vector2(t["x"], t["y"]).distance_to(here)
		if d < bd:
			bd = d
			best = int(t["id"])
	if best >= 0:
		var q := c._land_near(c.towns[best]["x"], c.towns[best]["y"], 8.0)
		m["x"] = q.x
		m["y"] = q.y
		m["tx"] = q.x
		m["ty"] = q.y
