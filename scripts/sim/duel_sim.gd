class_name DuelSim
extends RefCounted
## A fight between two, man against man. Blows come from four sides and are announced by the
## raising of the weapon: guard the right side to stop them, raise the guard at the last moment to
## throw the other off balance and answer at once. Heavy blows break guards, feints cheat them, a
## kick opens a man who only shelters, a step out of the way saves what nothing else would.
## Pure rules, 30 turns a second, seeded: same fighters and same orders = same fight.

signal event(kind: String, data: Dictionary)

const DT := 1.0 / 30.0
const RADIUS := 6.0                  # the ring
enum S { IDLE, WINDUP, RECOVER, BLOCK, STAGGER, DODGE, KICK, DOWN }
const HIGH := 0
const LEFT := 1
const RIGHT := 2
const THRUST := 3
const DIR_NAMES := ["Alto", "Sinistra", "Destra", "Affondo"]
const PARRY_WINDOW := 7              # turns: a guard raised this late turns into a parry

## reach in metres, times in turns, `crack` = chance a heavy blow splits a guard, `pierce` = armour ignored
const WEAPONS := {
	"spada":   {"name": "Spada", "reach": 1.9, "windup": 21, "recover": 13, "dmg": 12.0, "heavy": 1.8, "crack": 0.05, "thrust": 1.0, "pierce": 0.1},
	"ascia":   {"name": "Ascia", "reach": 1.8, "windup": 25, "recover": 17, "dmg": 15.0, "heavy": 1.9, "crack": 0.55, "thrust": 0.65, "pierce": 0.25},
	"mazza":   {"name": "Mazza", "reach": 1.7, "windup": 24, "recover": 16, "dmg": 12.0, "heavy": 1.8, "crack": 0.65, "thrust": 0.7, "pierce": 0.6},
	"spadone": {"name": "Spadone", "reach": 2.4, "windup": 28, "recover": 20, "dmg": 18.0, "heavy": 1.7, "crack": 0.35, "thrust": 0.9, "pierce": 0.2},
	"lancia":  {"name": "Lancia", "reach": 2.8, "windup": 22, "recover": 15, "dmg": 11.0, "heavy": 1.7, "crack": 0.0, "thrust": 1.45, "pierce": 0.3},
}

## how an opponent likes to fight
const STYLES := {
	"irruento": {"name": "L'Irruento", "desc": "Attacca senza tregua: aspetta il colpo e rispondi.", "press": 1.0, "heavy": 0.22, "feint": 0.04, "kick": 0.12},
	"paziente": {"name": "Il Paziente", "desc": "Si copre e punisce gli errori: finte e calci lo aprono.", "press": 0.5, "heavy": 0.12, "feint": 0.1, "kick": 0.08},
	"volpe":    {"name": "La Volpe", "desc": "Finta spesso: non alzare la guardia troppo presto.", "press": 0.7, "heavy": 0.15, "feint": 0.45, "kick": 0.15},
	"colosso":  {"name": "Il Colosso", "desc": "Pochi colpi enormi che spaccano la guardia: schivali.", "press": 0.55, "heavy": 0.65, "feint": 0.06, "kick": 0.35},
	"maestro":  {"name": "Il Maestro d'armi", "desc": "Sa fare tutto, e legge chi si ripete.", "press": 0.7, "heavy": 0.25, "feint": 0.3, "kick": 0.22},
}
const REACT := [19, 15, 12, 9]            # turns before the opponent sees what you raise
const READ := [0.5, 0.52, 0.66, 0.78]     # chance he guards the right side
const PARRY := [0.07, 0.1, 0.22, 0.36]   # chance he waits to parry
const PAUSE := [54, 54, 42, 31]          # turns between his attacks

class Fighter extends RefCounted:
	var name := ""
	var weapon := "spada"
	var w: Dictionary
	var shield := true
	var hp := 100.0
	var hp_max := 100.0
	var wind := 100.0              # breath
	var armor := 4.0
	var skill := 0.0               # 0..1: harder blows, quicker hands
	var power := 1.0               # how good the steel is
	var pos := Vector2.ZERO
	var face := Vector2(0, -1)
	var move := Vector2.ZERO       # wanted step, world axes
	var state := 0
	var t := 0                     # turns left in the state
	var length := 1                # turns the state started with
	var dir := 0
	var heavy := false
	var raised := -999             # turn the guard went up
	var riposte := 0               # turns left to answer a parry
	var serial := 0                # a new blow (or a changed one) each time it grows
	var hits := 0
	var parries := 0
	var dealt := 0.0

var rng := RandomNumberGenerator.new()
var f: Array = []
var tick := 0
var over := false
var winner := -1
var style := "irruento"
var level := 1
var ai_on := [false, true]
var _seen := -1
var _react_at := -1
var _plan := {}              # what the opponent means to do about the incoming blow
var _next_attack := 40
var _feint_at := -1
var _guard_since := 0
var _habit := [0, 0, 0, 0]   # which sides you attack from (the master reads it)

func setup(cfg: Dictionary) -> void:
	rng.seed = int(cfg.get("seed", 1))
	style = str(cfg.get("style", "irruento"))
	if not STYLES.has(style):
		style = "irruento"
	level = clampi(int(cfg.get("level", 1)), 0, 3)
	f.clear()
	var list: Array = cfg["fighters"]
	for i in 2:
		var d: Dictionary = list[i]
		var m := Fighter.new()
		m.name = str(d.get("name", ""))
		m.weapon = str(d.get("weapon", "spada"))
		if not WEAPONS.has(m.weapon):
			m.weapon = "spada"
		m.w = WEAPONS[m.weapon]
		m.shield = bool(d.get("shield", true)) and not m.weapon in ["spadone", "lancia"]
		m.hp_max = float(d.get("hp", 100.0))
		m.hp = m.hp_max
		m.armor = float(d.get("armor", 4.0))
		m.skill = clampf(float(d.get("skill", 0.0)), 0.0, 1.0)
		m.power = float(d.get("power", 1.0))
		m.pos = Vector2(0, 2.2) if i == 0 else Vector2(0, -2.2)
		m.face = Vector2(0, -1) if i == 0 else Vector2(0, 1)
		f.append(m)
	tick = 0
	over = false
	winner = -1
	_next_attack = 45

# ---------------------------------------------------------------- orders
func can_act(i: int) -> bool:
	return not over and (f[i].state == S.IDLE or f[i].state == S.BLOCK)

static func cost(heavy: bool) -> float:
	return 28.0 if heavy else 13.0

## raise the weapon on one side. While it is still going up, another side is a feint
func attack(i: int, dir: int, heavy := false) -> bool:
	var m: Fighter = f[i]
	if over:
		return false
	if m.state == S.WINDUP:
		return _change(i, dir, heavy)
	if not can_act(i) or m.wind < 6.0:
		return false
	m.state = S.WINDUP
	m.dir = clampi(dir, 0, 3)
	m.heavy = heavy and m.wind >= cost(true) * 0.7
	var time := float(m.w["windup"]) * (1.45 if m.heavy else 1.0) * (1.0 - 0.18 * m.skill)
	if m.riposte > 0:
		time *= 0.55
	if m.wind < cost(m.heavy):
		time *= 1.45                      # out of breath, the arm is slow
	m.wind = maxf(0.0, m.wind - cost(m.heavy))
	m.t = maxi(6, int(round(time)))
	m.length = m.t
	m.serial += 1
	if i == 0:
		_habit[m.dir] += 1
	event.emit("windup", {"i": i, "dir": m.dir, "heavy": m.heavy})
	return true

func _change(i: int, dir: int, heavy: bool) -> bool:
	var m: Fighter = f[i]
	var gone := m.length - m.t
	if dir != m.dir and gone <= int(m.length * 0.65) and m.wind >= 6.0:
		m.wind -= 6.0
		m.dir = clampi(dir, 0, 3)
		m.t += 5
		m.length += 5
		m.serial += 1
		event.emit("feint", {"i": i, "dir": m.dir})
		return true
	# holding the same side a moment longer loads a heavy blow
	if dir == m.dir and heavy and not m.heavy and gone <= int(m.length * 0.7) and m.wind >= cost(true) - cost(false):
		m.wind -= cost(true) - cost(false)
		m.heavy = true
		var extra := int(round(float(m.w["windup"]) * 0.55))
		m.t += extra
		m.length += extra
		m.serial += 1
		event.emit("windup", {"i": i, "dir": m.dir, "heavy": true})
		return true
	return false

func guard(i: int, dir: int) -> bool:
	var m: Fighter = f[i]
	if not can_act(i):
		return false
	if m.state != S.BLOCK or m.dir != dir:
		# a guard just moved is not yet a parry: no waving the arm about
		m.raised = tick if tick - m.raised > 9 else tick - PARRY_WINDOW - 1
		event.emit("guard", {"i": i, "dir": dir})
	m.state = S.BLOCK
	m.dir = clampi(dir, 0, 3)
	return true

func lower(i: int) -> void:
	if f[i].state == S.BLOCK:
		f[i].state = S.IDLE

func dodge(i: int, toward := Vector2.ZERO) -> bool:
	var m: Fighter = f[i]
	if not can_act(i) or m.wind < 20.0:
		return false
	m.wind -= 22.0
	m.state = S.DODGE
	m.t = 10
	m.length = 10
	var d := toward if toward.length() > 0.2 else -m.face
	m.move = d.normalized()
	event.emit("dodge", {"i": i})
	return true

func kick(i: int) -> bool:
	var m: Fighter = f[i]
	if not can_act(i) or m.wind < 12.0:
		return false
	m.wind -= 14.0
	m.state = S.KICK
	m.t = 9
	m.length = 9
	event.emit("kick", {"i": i})
	return true

func step_toward(i: int, dir: Vector2) -> void:
	if f[i].state != S.DODGE:
		f[i].move = dir.limit_length(1.0)

# ---------------------------------------------------------------- time
func step(n := 1) -> void:
	for k in n:
		if over:
			return
		_tick()

func _tick() -> void:
	tick += 1
	for i in 2:
		if ai_on[i]:
			_think(i)
	for i in 2:
		_advance(i)
		if over:
			return

func _advance(i: int) -> void:
	var m: Fighter = f[i]
	var o: Fighter = f[1 - i]
	if m.riposte > 0:
		m.riposte -= 1
	# feet
	var speed := 3.0
	match m.state:
		S.BLOCK:
			speed = 1.6
		S.WINDUP:
			speed = 1.1
		S.RECOVER, S.KICK:
			speed = 0.5
		S.STAGGER, S.DOWN:
			speed = 0.0
		S.DODGE:
			speed = 7.0 if m.t > 4 else 1.5
	m.pos += m.move * speed * DT
	if m.pos.length() > RADIUS:
		m.pos = m.pos.normalized() * RADIUS
	var gap := o.pos - m.pos
	if gap.length() < 0.95:
		var push := (0.95 - gap.length()) * 0.5
		var away := gap.normalized() if gap.length() > 0.01 else Vector2(0, 1)
		m.pos -= away * push
		o.pos += away * push
		gap = o.pos - m.pos
	if m.state != S.DOWN and gap.length() > 0.05:
		m.face = gap.normalized()
	# breath
	if m.state == S.IDLE:
		m.wind = minf(100.0, m.wind + 22.0 * DT)
	elif m.state == S.BLOCK:
		m.wind = minf(100.0, m.wind + 7.0 * DT)
	# the state's clock
	if m.state == S.IDLE or m.state == S.BLOCK or m.state == S.DOWN:
		return
	m.t -= 1
	if m.t > 0:
		return
	match m.state:
		S.WINDUP:
			_strike(i)
		S.KICK:
			_land_kick(i)
		_:
			m.state = S.IDLE
			if m.move != Vector2.ZERO and not ai_on[i]:
				m.move = Vector2.ZERO

func _recover(m: Fighter, turns: int) -> void:
	m.state = S.RECOVER
	m.t = turns
	m.length = turns

func _stagger(m: Fighter, turns: int) -> void:
	m.state = S.STAGGER
	m.t = turns
	m.length = turns

func _strike(i: int) -> void:
	var a: Fighter = f[i]
	var d: Fighter = f[1 - i]
	var back := int(a.w["recover"]) + (5 if a.heavy else 0)
	var reach := float(a.w["reach"]) + (0.25 if a.dir == THRUST else 0.0)
	var dealt := float(a.w["dmg"]) * a.power * (float(a.w["heavy"]) if a.heavy else 1.0) * (1.0 + 0.4 * a.skill) * rng.randf_range(0.87, 1.13)
	if a.dir == THRUST:
		dealt *= float(a.w["thrust"])
	if a.riposte > 0:
		dealt *= 1.3
		a.riposte = 0
	event.emit("strike", {"i": i, "dir": a.dir, "heavy": a.heavy})
	if a.pos.distance_to(d.pos) > reach + 0.2:
		_recover(a, back + 4)
		event.emit("miss", {"i": i})
		return
	if d.state == S.DODGE and d.t > 2:
		_recover(a, back + 5)
		event.emit("evade", {"i": 1 - i})
		return
	var covered := d.state == S.BLOCK and d.dir == a.dir
	if covered:
		if tick - d.raised <= PARRY_WINDOW:
			d.parries += 1
			d.riposte = 40
			d.wind = minf(100.0, d.wind + 16.0)
			d.state = S.IDLE
			_stagger(a, 24)
			event.emit("parry", {"i": 1 - i, "dir": a.dir})
			return
		var weight := dealt * (2.1 if a.heavy else 1.15) * (0.7 if d.shield else 1.0)
		d.wind -= weight
		if d.wind <= 0.0 or (a.heavy and rng.randf() < float(a.w["crack"])):
			d.wind = maxf(0.0, d.wind)
			_hurt(i, dealt * 0.3, false)
			if not over:
				_stagger(d, 22)
				_recover(a, back - 3)
				event.emit("break", {"i": 1 - i})
			return
		_recover(a, back + 5)
		event.emit("block", {"i": 1 - i, "dir": a.dir})
		return
	# a shield still catches part of a cut guarded on the wrong side
	if d.state == S.BLOCK and d.shield and a.dir != THRUST:
		dealt *= 0.5
	_hurt(i, dealt - d.armor * 0.55 * (1.0 - float(a.w["pierce"])), true)
	if not over:
		_recover(a, back)

func _hurt(i: int, amount: float, flinch: bool) -> void:
	var a: Fighter = f[i]
	var d: Fighter = f[1 - i]
	var dmg := maxf(2.0, amount)
	d.hp -= dmg
	a.hits += 1
	a.dealt += dmg
	event.emit("hit", {"i": 1 - i, "by": i, "dmg": int(round(dmg)), "heavy": a.heavy, "dir": a.dir})
	if d.hp <= 0.0:
		d.hp = 0.0
		d.state = S.DOWN
		over = true
		winner = i
		event.emit("over", {"winner": i})
	elif flinch:
		# a blow while the arm is still going up spoils it; a heavy one always staggers
		if a.heavy or (d.state == S.WINDUP and d.t > d.length / 3):
			_stagger(d, 15 if a.heavy else 10)
		elif d.state != S.WINDUP:
			_stagger(d, 6)

func _land_kick(i: int) -> void:
	var a: Fighter = f[i]
	var d: Fighter = f[1 - i]
	if a.pos.distance_to(d.pos) > 1.7 or (d.state == S.DODGE and d.t > 2):
		_recover(a, 16)
		event.emit("miss", {"i": i})
		return
	if d.state == S.BLOCK:
		_stagger(d, 24)
		_hurt(i, 4.0, false)
		event.emit("break", {"i": 1 - i})
	else:
		_hurt(i, 4.0, false)
		if not over and d.state != S.WINDUP:
			_stagger(d, 9)
	d.pos += a.face * 0.5
	if not over:
		_recover(a, 8)

# ---------------------------------------------------------------- the opponent
func _think(i: int) -> void:
	var m: Fighter = f[i]
	var o: Fighter = f[1 - i]
	var st: Dictionary = STYLES[style]
	var gap := m.pos.distance_to(o.pos)
	var reach := float(m.w["reach"])
	if o.state == S.BLOCK:
		_guard_since += 1
	else:
		_guard_since = 0
	# feet: close to his own reach, back off when winded, circle in between
	var to := (o.pos - m.pos).normalized() if gap > 0.05 else m.face
	var side := Vector2(-to.y, to.x) * (1.0 if (tick / 70) % 2 == 0 else -1.0)
	if m.state != S.DODGE:
		if m.wind < 22.0 and gap < reach + 0.8:
			m.move = -to
		elif gap > reach * 0.92:
			m.move = to
		elif gap < 1.15:
			m.move = (-to * 0.6 + side * 0.4).normalized()
		else:
			m.move = side * 0.35
	# a feint planned while raising the weapon
	if m.state == S.WINDUP:
		if _feint_at >= 0 and tick >= _feint_at:
			_feint_at = -1
			_change(i, (m.dir + rng.randi_range(1, 3)) % 4, false)
		return
	# answer the blow coming in
	if o.state == S.WINDUP:
		if o.serial != _seen:
			_seen = o.serial
			_react_at = tick + REACT[level] + rng.randi_range(0, 3)
			_plan = {}
		if _react_at >= 0 and tick >= _react_at:
			_react_at = -1
			var r := rng.randf()
			if r < (0.28 if o.heavy else 0.08) and level > 0:
				_plan = {"do": "dodge"}
			elif r < READ[level] + (0.1 if style == "paziente" else 0.0):
				_plan = {"do": "guard", "dir": o.dir, "late": rng.randf() < PARRY[level]}
			else:
				_plan = {"do": "guard", "dir": (o.dir + rng.randi_range(1, 3)) % 4, "late": false}
		if not _plan.is_empty() and can_act(i):
			if _plan["do"] == "dodge":
				if o.t <= 7:
					dodge(i, -to + side)
					_plan = {}
			elif not _plan["late"] or o.t <= PARRY_WINDOW - 2:
				guard(i, int(_plan["dir"]))
				if not _plan["late"]:
					m.raised = tick - PARRY_WINDOW - 1      # a plain guard, however late he saw it
		return
	if m.state == S.BLOCK and o.state != S.WINDUP:
		lower(i)
	if not can_act(i):
		return
	# his turn to strike: at once after a parry or when you are off balance
	var opening := m.riposte > 0 or o.state == S.STAGGER
	_next_attack -= 1
	if gap > reach + 0.15:
		return
	if _guard_since > 34 - 4 * level and gap < 1.7 and rng.randf() < float(st["kick"]) * 0.12:
		kick(i)
		_guard_since = 0
		return
	if _next_attack > 0 and not (opening and rng.randf() < 0.25 + 0.2 * level):
		return
	if m.wind < 18.0:
		return
	var dir := rng.randi_range(0, 3)
	if o.state == S.BLOCK and dir == o.dir and rng.randf() < 0.75:
		dir = (dir + rng.randi_range(1, 3)) % 4
	if m.weapon == "lancia" and rng.randf() < 0.45:
		dir = THRUST
	var heavy := rng.randf() < float(st["heavy"]) or (o.state == S.STAGGER and o.t > 16 and rng.randf() < 0.25 * level)
	if m.riposte > 0:
		heavy = false
	if attack(i, dir, heavy):
		_next_attack = int(PAUSE[level] * (1.7 - float(st["press"])) * rng.randf_range(0.7, 1.4))
		_feint_at = tick + int(m.length * 0.45) if rng.randf() < float(st["feint"]) * (0.4 + 0.2 * level) else -1

# ---------------------------------------------------------------- end
func results() -> Dictionary:
	return {"winner": winner, "hits": [f[0].hits, f[1].hits], "parries": [f[0].parries, f[1].parries], "ticks": tick,
		"dealt": [int(f[0].dealt), int(f[1].dealt)], "left": [int(f[0].hp), int(f[1].hp)]}
