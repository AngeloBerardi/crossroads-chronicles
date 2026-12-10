class_name AiGeneral
extends RefCounted
## The enemy commander. Two things make him who he is: his DOCTRINE (how he likes to fight)
## and his SKILL (how well he does it). Eight doctrines times four skills.

const DOCTRINES := {
	"carica":   {"name": "L'Irruento", "desc": "Tutti avanti subito: cavalli a cuneo e fanti di corsa."},
	"muro":     {"name": "Il Muro", "desc": "Si pianta sull'altura, alza gli scudi e aspetta che tu salga."},
	"martello": {"name": "Il Martello", "desc": "I fanti ti inchiodano, i cavalli girano e colpiscono alle spalle."},
	"logorio":  {"name": "Il Logoratore", "desc": "Tira finché ha frecce e non si fa agganciare."},
	"riserva":  {"name": "Il Prudente", "desc": "Tiene forze indietro e le butta dove la tua linea cede."},
	"volpe":    {"name": "La Volpe", "desc": "Finge la fuga per tirarti fuori posto, poi si volta."},
	"obliquo":  {"name": "L'Obliquo", "desc": "Ammassa tutto su un'ala e rifiuta l'altra."},
	"caccia":   {"name": "Il Cacciatore", "desc": "Vuole la testa del capitano: manda i migliori a cercarla."},
}
const SKILLS := ["Inesperto", "Mediocre", "Veterano", "Maestro"]
const PACE := [24, 16, 10, 7]      # ticks between two decisions
const NERVE := [-7.0, 0.0, 4.0, 9.0]   # morale his men gain under him
const EDGE := [-0.03, 0.0, 0.015, 0.035]  # and how much truer they strike

var sim: BattleSim
var side := 1
var level := 1
var doctrine := "martello"
var reserve := {}          # reg id -> true: waiting behind the line
var flankers := {}         # reg id -> waypoint reached
var bait := {}             # reg id -> "out" | "back" (the fox)
var hill := Vector2.ZERO
var started_at := 0
var contact_at := -1       # tick of the first blows
var wing := 1.0            # the strong wing of the oblique order
var only_allies := false   # commands only the allied platoons on the player's side

func _init(p_sim: BattleSim, p_side: int, p_level: int, p_doctrine := "") -> void:
	sim = p_sim
	side = p_side
	level = clampi(p_level, 0, 3)
	var keys := DOCTRINES.keys()
	doctrine = p_doctrine if DOCTRINES.has(p_doctrine) else str(keys[sim.rng.randi_range(0, keys.size() - 1)])

func pace() -> int:
	return PACE[level]

func _mine() -> Array:
	var a: Array = []
	for r: Regiment in sim.regs:
		if r.side == side and r.is_active() and not r.captain and r.machine == "" and (not only_allies or r.ally or r.ai_ctrl):
			a.append(r)
	return a

func _theirs() -> Array:
	var a: Array = []
	for r: Regiment in sim.regs:
		if r.side != side and r.is_active():
			a.append(r)
	return a

func _fwd() -> Vector2:
	return Vector2(0, 1) if side == 1 else Vector2(0, -1)

func on_start() -> void:
	started_at = sim.tick
	var y0 := 30.0 if side == 1 else sim.H * 0.5
	var y1 := sim.H * 0.5 if side == 1 else sim.H - 30.0
	hill = sim.terrain.best_hill(y0, y1)
	wing = 1.0 if sim.rng.randf() < 0.5 else -1.0
	var mine := _mine()
	if sim.siege:
		return
	match doctrine:
		"muro":
			if level >= 1:
				for r: Regiment in mine:
					var off: float = r.pos.x - sim.W * 0.5
					if r.kind() == "foot":
						sim.order_move(r.id, Vector2(hill.x + off * 0.7, hill.y), _fwd(), false)
					elif r.kind() == "archer":
						sim.order_move(r.id, Vector2(hill.x + off * 0.7, hill.y + _fwd().y * 8.0), _fwd(), false)
		"riserva":
			_pick_reserve(mine, 0.2)
		"obliquo":
			for r: Regiment in mine:
				if r.kind() != "cav":
					var off: float = (r.pos.x - sim.W * 0.5) * 0.7 + wing * 18.0
					var back := 0.0 if off * wing > 0.0 else 10.0
					sim.order_move(r.id, Vector2(sim.W * 0.5 + off, r.pos.y - _fwd().y * back), _fwd(), false)
				else:
					sim.order_move(r.id, Vector2(sim.W * 0.5 + wing * (50.0 + (r.id % 3) * 9.0), r.pos.y), _fwd(), true)
		_:
			if level >= 2 and mine.size() >= 4:
				_pick_reserve(mine, 0.18)

## the weakest infantry stands behind, up to a share of the army
func _pick_reserve(mine: Array, share: float) -> void:
	if level < 1 or mine.size() < 3:
		return
	var total := 0.0
	var foot: Array = []
	for r: Regiment in mine:
		total += DB.power(r.type, r.alive)
		if r.kind() == "foot" and r.type != "guard":
			foot.append(r)
	foot.sort_custom(func(a, b): return DB.power(a.type, a.alive) < DB.power(b.type, b.alive))
	var held := 0.0
	for r: Regiment in foot:
		var p := DB.power(r.type, r.alive)
		if held + p > total * share or reserve.size() >= foot.size() - 1:
			break
		held += p
		reserve[r.id] = true
		sim.order_move(r.id, r.pos - _fwd() * 20.0, _fwd(), false)

# ---------------------------------------------------------------- looking around
func _centroid(a: Array) -> Vector2:
	var c := Vector2.ZERO
	for r: Regiment in a:
		c += r.pos
	return c / maxf(1.0, a.size())

func _nearest(r: Regiment, a: Array, filter := "") -> Regiment:
	var best: Regiment = null
	var bd := 1e9
	for o: Regiment in a:
		if filter != "" and o.kind() != filter:
			continue
		var d := r.pos.distance_to(o.pos)
		if d < bd:
			bd = d
			best = o
	return best

## who this platoon should go for: the better the general, the better he matches weapons to men
func _best_target(r: Regiment, a: Array) -> Regiment:
	if level == 0:
		return _nearest(r, a)
	var best: Regiment = null
	var bs := -1e9
	var anti := float(r.u["anti_cav"])
	var ap := float(r.u.get("ap", 0.0))
	for o: Regiment in a:
		var s := -r.pos.distance_to(o.pos)
		if o.mstate == Regiment.M.SHAKEN:
			s += 25.0
		if o.engaged and level >= 2:
			s += 28.0
		if o.kind() == "archer" and r.kind() != "archer":
			s += 15.0
		if r.kind() == "cav" and o.kind() == "foot" and float(o.u["anti_cav"]) >= 0.25 and not o.engaged:
			s -= 70.0
		if o.kind() == "cav":
			s += anti * 60.0
		if level >= 2:
			if float(o.u["armor"]) >= 5.0:
				s += (ap - 0.25) * 55.0 if not r.is_ranged() else (float(r.u.get("pierce", 0)) - 3.0) * 5.0
			else:
				s += float(r.u.get("vs_foot", 0.0)) * 40.0
			if o.machine != "":
				s += 12.0
		if level >= 3 and o.alive < o.n0 * 0.45:
			s += 18.0
		if s > bs:
			bs = s
			best = o
	return best

func _friend_engaged_near(r: Regiment, mine: Array, rad: float) -> bool:
	for f: Regiment in mine:
		if f != r and f.fight_t > 0 and f.pos.distance_to(r.pos) < rad:
			return true
	return false

func _threat_to(mine: Array, theirs: Array, kind: String) -> Regiment:
	for e: Regiment in theirs:
		if e.kind() != kind:
			continue
		for f: Regiment in mine:
			if e.pos.distance_to(f.pos) < 55.0 and (e.target == f.id or e.pos.distance_to(f.pos) < 25.0):
				return e
	return null

func _behind_infantry(r: Regiment, mine: Array) -> Vector2:
	var fwd := _fwd()
	var best := r.pos - fwd * 25.0
	var bd := 1e9
	for f: Regiment in mine:
		if f.kind() == "foot" and f.type != "guard":
			var d := f.pos.distance_to(r.pos)
			if d < bd:
				bd = d
				best = f.pos - fwd * (f.depth() + 10.0)
	best.x = clampf(best.x, 6.0, sim.W - 6.0)
	best.y = clampf(best.y, 6.0, sim.H - 6.0)
	return best

func _go(r: Regiment, t: Regiment, run: bool) -> void:
	if r.order != "attack" or r.target != t.id:
		sim.order_attack(r.id, t.id, run)
	else:
		r.run = run

func _march(r: Regiment, p: Vector2, run := false) -> void:
	p.x = clampf(p.x, 6.0, sim.W - 6.0)
	p.y = clampf(p.y, 6.0, sim.H - 6.0)
	if r.pos.distance_to(p) < 4.0:
		return
	if r.order != "move" or r.tpos.distance_to(p) > 7.0:
		sim.order_move(r.id, p, (p - r.pos).normalized(), run)
	else:
		r.run = run

# ---------------------------------------------------------------- abilities and formations
func _abilities(mine: Array, theirs: Array) -> void:
	if level == 0:
		return
	for r: Regiment in sim.regs:
		if r.side != side or r.machine != "" or not r.can_use() or (only_allies and not (r.ally or r.ai_ctrl)):
			continue
		if level == 1 and sim.rng.randf() < 0.6:
			continue
		var near := _nearest(r, theirs)
		if near == null:
			continue
		var d := r.pos.distance_to(near.pos)
		var use := false
		match r.power:
			"rally":
				use = r.mstate != Regiment.M.OK or (r.fatigue > 70.0 and d > 15.0)
			"wall":
				use = (d < 14.0 and (r.order != "attack" or r.fight_t > 0)) or (r.order == "hold" and _under_fire(r, theirs))
			"brace":
				var horse := _nearest(r, theirs, "cav")
				use = horse != null and r.pos.distance_to(horse.pos) < 45.0 and r.order != "attack"
			"hook", "stun":
				use = r.fight_t > 0 and (float(near.u["armor"]) >= 4.0 or near.kind() == "cav" or level >= 3)
			"whirl":
				use = r.fight_t > 0 and d < 12.0
			"rush":
				use = r.order == "attack" and d < 32.0 and r.fight_t <= 0
			"lance":
				use = r.kind() == "cav" and r.order == "attack" and d < 45.0 and d > 10.0
			"volley":
				use = r.ammo > 6 and d < float(r.u["rng"]) * 0.9
			"aim":
				use = r.ammo > 0 and d < float(r.u["rng"]) * 0.9 and (float(near.u["armor"]) >= 3.0 or level >= 2)
			"salvo":
				use = r.ammo > 0 and d < float(r.u["rng"]) * 0.75
			"skirmish":
				# skirmishers stop dancing when there is nobody left to dance away from
				use = (r.skirm and r.ammo <= 0) or (not r.skirm and r.ammo > 3 and d > 25.0 and doctrine != "carica")
		if use:
			sim.use_ability(r.id)

func _under_fire(r: Regiment, theirs: Array) -> bool:
	for e: Regiment in theirs:
		if e.is_ranged() and e.ammo > 0 and e.pos.distance_to(r.pos) < float(e.u["rng"]) * 0.9 and e.pos.distance_to(r.pos) > 18.0:
			return r.fight_t > 0
	return false

## how close the platoon starts to run at the enemy: sooner when arrows are coming
func _dash(r: Regiment, theirs: Array) -> float:
	if level >= 1:
		for e: Regiment in theirs:
			if e.is_ranged() and e.ammo > 0 and e.pos.distance_to(r.pos) < float(e.u["rng"]):
				return 62.0
	return 32.0

func _formations(mine: Array, theirs: Array) -> void:
	if level < 2:
		return
	for r: Regiment in mine:
		if r.kind() == "cav":
			var want := "cuneo" if (r.order == "attack" and float(r.u["charge"]) >= 50.0) else "linea"
			if r.form != want and r.fight_t <= 0:
				sim.order_form(r.id, want)
		elif r.kind() == "foot" and float(r.u["anti_cav"]) >= 0.25:
			var horse := 0
			for e: Regiment in theirs:
				if e.kind() == "cav" and e.pos.distance_to(r.pos) < 35.0 and not e.is_ranged():
					horse += 1
			var want := "quadrato" if horse >= 2 else "linea"
			if r.form != want:
				sim.order_form(r.id, want)

# ---------------------------------------------------------------- deciding
func think() -> void:
	var mine := _mine()
	var theirs := _theirs()
	if theirs.is_empty():
		return
	_abilities(mine, theirs)
	if mine.is_empty():
		return
	if sim.siege:
		if side == sim.def_side:
			_hold_walls(mine, theirs)
		else:
			_storm(mine, theirs)
		return
	var ec := _centroid(theirs)
	var mc := _centroid(mine)
	var gap := mc.distance_to(ec)
	var waited := sim.tick - started_at
	if contact_at < 0:
		for f: Regiment in mine:
			if f.fight_t > 0 and f.engaged:
				contact_at = sim.tick
	for r: Regiment in mine:
		var near := _nearest(r, theirs)
		var dn: float = r.pos.distance_to(near.pos)
		if reserve.has(r.id):
			if _release_reserve(r, mine, theirs, dn, waited):
				reserve.erase(r.id)
			else:
				continue
		if r.type == "guard":
			# the captain and his guard follow the army forward, and fight when it comes to them
			if dn < 28.0:
				_go(r, near, true)
			elif mine.size() > 1:
				var front := _centroid(mine.filter(func(f): return f != r))
				var spot := front - _fwd() * 16.0
				if r.pos.distance_to(spot) > 14.0:
					_march(r, spot, false)
			continue
		if doctrine == "carica":
			_charge_all(r, theirs, near, dn)
			continue
		if r.is_ranged() and r.ammo > 0 and (r.kind() == "archer" or r.skirm):
			_shooter(r, theirs, mine, near, dn)
		elif r.kind() == "cav":
			if doctrine == "volpe" and _feint(r, near, dn, waited):
				continue
			_cavalry(r, theirs, mine, near, dn, waited)
		else:
			_infantry(r, theirs, mine, near, dn, gap, waited)
	_formations(mine, theirs)
	if level >= 3 or doctrine == "caccia":
		_hunt_captain(mine)

func _release_reserve(r: Regiment, mine: Array, theirs: Array, dn: float, waited: int) -> bool:
	if dn < 20.0 or mine.size() <= reserve.size() + 1:
		return true
	for f: Regiment in mine:
		if reserve.has(f.id):
			continue
		if f.mstate == Regiment.M.SHAKEN and f.pos.distance_to(r.pos) < 90.0:
			var e := _nearest(f, theirs)
			if e != null:
				_go(r, e, true)
			return true
	if contact_at >= 0 and sim.tick - contact_at > (90 if doctrine == "riserva" else 50):
		return true
	return waited > 2400

func _charge_all(r: Regiment, theirs: Array, near: Regiment, dn: float) -> void:
	if r.kind() == "cav" and r.form != "cuneo" and r.fight_t <= 0 and level >= 1:
		sim.order_form(r.id, "cuneo")
	if r.is_ranged() and r.ammo > 0 and r.kind() == "archer" and dn > 20.0:
		if dn > float(r.u["rng"]) * 0.7:
			_march(r, near.pos, false)
		return
	var t := near if (level == 0 or dn < 20.0) else _best_target(r, theirs)
	_go(r, t, r.pos.distance_to(t.pos) < 75.0)

func _shooter(r: Regiment, theirs: Array, mine: Array, near: Regiment, dn: float) -> void:
	r.fire_at_will = true
	var cav_close := false
	for e: Regiment in theirs:
		if e.kind() == "cav" and not e.is_ranged() and e.pos.distance_to(r.pos) < 55.0:
			cav_close = true
	if r.skirm and r.kind() != "archer":
		# mounted shooters ride the flanks and shoot into the backs
		var t := _best_target(r, theirs)
		if t != null and r.order != "attack":
			var sgn := 1.0 if r.pos.x >= t.pos.x else -1.0
			var p := t.pos + Vector2(sgn * float(r.u["rng"]) * 0.7, -_fwd().y * 8.0)
			if r.pos.distance_to(p) > 15.0:
				_march(r, p, true)
		return
	var screen := false
	for f: Regiment in mine:
		if f.kind() == "foot" and f.type != "guard":
			screen = true
	if screen and ((dn < 38.0 and near.kind() != "archer") or cav_close):
		var wp := _behind_infantry(r, mine)
		_march(r, wp, true)
		if dn < 6.0:
			sim.order_attack(r.id, near.id, false)
		return
	var t := _best_target(r, theirs)
	if t == null:
		return
	var rng_m := float(r.u["rng"])
	var d := r.pos.distance_to(t.pos)
	if d > rng_m * 0.85 and not (doctrine == "muro" and sim.tick - started_at < 900):
		var dir := (t.pos - r.pos).normalized()
		_march(r, t.pos - dir * rng_m * 0.75, false)

func _infantry(r: Regiment, theirs: Array, mine: Array, near: Regiment, dn: float, gap: float, waited: int) -> void:
	var help := _friend_engaged_near(r, mine, 55.0)
	var engage := dn < 22.0 or help
	var advance := false
	match doctrine:
		"muro":
			# only counters what comes up the hill; after a long wait it moves
			engage = dn < 14.0 or (help and level >= 1)
			advance = waited > 1100
		"logorio":
			var arrows := 0.0
			var full := 0.0
			for f: Regiment in mine:
				if f.is_ranged():
					arrows += f.ammo
					full += float(f.u.get("ammo", 1))
			engage = dn < 28.0 or help
			advance = full <= 0.0 or arrows / full < 0.2 or waited > 2000
		"riserva":
			engage = dn < 36.0 or help
			advance = waited > 220
		"volpe":
			engage = dn < 26.0 or help
			advance = waited > 900
		"obliquo":
			var strong: bool = (r.pos.x - sim.W * 0.5) * wing > 0.0
			engage = dn < 36.0 or help
			advance = strong or waited > 160
		_:
			engage = dn < 40.0 or help or gap < 90.0
			advance = true
	# a good captain receives a charge standing, points and shields down
	if level >= 2 and near.run and near.order == "attack" and dn < 34.0 and dn > 7.0 and r.fight_t <= 0 and (float(r.u["anti_cav"]) >= 0.25 or r.power == "wall") and (near.kind() == "cav" or doctrine in ["muro", "riserva", "logorio"]):
		sim.order_hold(r.id)
		r.tface = (near.pos - r.pos).normalized()
		return
	if engage:
		var t := near if dn < 16.0 else _best_target(r, theirs)
		if t == null:
			t = near
		_go(r, t, r.pos.distance_to(t.pos) < _dash(r, theirs))
	elif advance:
		if gap < 90.0 or waited > 300:
			var t := _best_target(r, theirs)
			_go(r, t if t != null else near, r.pos.distance_to(near.pos) < _dash(r, theirs))
		elif r.order == "hold":
			_march(r, r.pos + _fwd() * 18.0, false)

## the fox: ride up, draw them out, turn back, and only then charge
func _feint(r: Regiment, near: Regiment, dn: float, waited: int) -> bool:
	if waited > 1100:
		return false
	var st := str(bait.get(r.id, "out"))
	if st == "out":
		if dn < 26.0:
			bait[r.id] = "back"
			_march(r, r.pos - _fwd() * 55.0 + Vector2((r.pos.x - sim.W * 0.5) * 0.3, 0), true)
		else:
			_march(r, near.pos + _fwd() * -22.0, true)
		return true
	if st == "back":
		if r.order != "move" or r.pos.distance_to(r.tpos) < 6.0 or r.fight_t > 0:
			bait[r.id] = "turn"
		return true
	return false

func _cavalry(r: Regiment, theirs: Array, mine: Array, near: Regiment, dn: float, waited: int) -> void:
	if level == 0:
		_go(r, near, dn < 80.0)
		return
	# cycle charging: pull out of a long melee and come again
	var pinned := near.kind() != "cav" and _friend_engaged_near(r, mine, 25.0)
	if level >= 2 and pinned and r.fight_t > 0 and r.charge_t <= 0 and float(r.u["charge"]) >= 70.0 and (sim.tick + r.id * 13) % 120 < pace() and r.morale > 40.0:
		var away := (r.pos - near.pos).normalized()
		sim.order_move(r.id, r.pos + away * 28.0, -away, true)
		flankers[r.id] = true
		return
	if level >= 2 and r.order == "move" and r.run and r.pos.distance_to(r.tpos) > 6.0 and flankers.get(r.id, false):
		return
	# answer enemy horse that threatens us
	var tc := _threat_to(mine, theirs, "cav")
	if tc != null and r.pos.distance_to(tc.pos) < 80.0:
		_go(r, tc, true)
		return
	var t: Regiment = null
	if level >= 2 or doctrine == "martello" or doctrine == "muro":
		# hammer: ride beside the line until the two are about to meet, then take them in the side
		for e: Regiment in theirs:
			if e.kind() == "cav" or (t != null and e.pos.distance_to(r.pos) >= t.pos.distance_to(r.pos)):
				continue
			var meeting := e.fight_t > 0
			for f: Regiment in mine:
				if f.kind() == "foot" and f.pos.distance_to(e.pos) < 38.0:
					meeting = true
			if meeting:
				t = e
		if t == null:
			for e: Regiment in theirs:
				if e.kind() == "archer" and e.pos.distance_to(r.pos) < 75.0:
					t = e
		var pinners := false
		for f: Regiment in mine:
			if f.kind() != "cav":
				pinners = true
		if t == null and waited < 1600 and pinners:
			if r.order == "attack" and r.target >= 0 and sim.regs[r.target].is_active():
				return
			# ride level with the line, just outside it
			var lo := 1e9
			var hi := -1e9
			var ly := 0.0
			var cnt := 0
			for f: Regiment in mine:
				if f.kind() == "foot" and f.type != "guard" and not reserve.has(f.id):
					lo = minf(lo, f.pos.x - f.front_width() * 0.5)
					hi = maxf(hi, f.pos.x + f.front_width() * 0.5)
					ly += f.pos.y
					cnt += 1
			if cnt > 0:
				var wide := 22.0 if doctrine == "martello" else 10.0
				var spot := Vector2(lo - wide if r.pos.x < (lo + hi) * 0.5 else hi + wide, ly / cnt)
				if r.pos.distance_to(spot) > 10.0:
					_march(r, spot, false)
			return
	if t == null:
		t = _best_target(r, theirs)
	if t == null:
		return
	var staged: bool = flankers.get(r.id, false)
	if not staged and r.pos.distance_to(t.pos) > 25.0 and doctrine != "muro":
		var side_sign := 1.0 if r.pos.x > t.pos.x else -1.0
		var wp := t.pos + t.right() * side_sign * (t.front_width() * 0.5 + 18.0) - t.face * (t.depth() + 10.0)
		wp.x = clampf(wp.x, 6, sim.W - 6)
		wp.y = clampf(wp.y, 6, sim.H - 6)
		if r.pos.distance_to(wp) < 9.0:
			flankers[r.id] = true
		else:
			_march(r, wp, true)
		return
	flankers[r.id] = true
	_go(r, t, true)

func _hunt_captain(mine: Array) -> void:
	var ec: int = sim.captain_reg[1 - side]
	if ec < 0 or sim.captain_dead[1 - side]:
		return
	var cap := sim.regs[ec]
	var ci := cap.members[0]
	var cp := Vector2(sim.sx[ci], sim.sy[ci])
	var guarded := 0
	for o: Regiment in sim.regs:
		if o.side != side and o.id != ec and o.is_active() and o.pos.distance_to(cp) < 15.0:
			guarded += 1
	var hunter := doctrine == "caccia"
	if guarded > (1 if hunter else 0):
		return
	var sent := 0
	var need := 3 if hunter else 1
	for r: Regiment in mine:
		if r.kind() == "cav" and r.type != "guard" and r.pos.distance_to(cp) < (150.0 if hunter else 100.0):
			sim.order_attack(r.id, ec, true)
			sent += 1
			if sent >= need:
				return

# ---------------------------------------------------------------- sieges
## the besieger: batter, wait for a way in, then all through it
func _storm(mine: Array, theirs: Array) -> void:
	var waited := sim.tick - started_at
	var ways := sim.openings()
	var wall := sim.wall_y
	var out_ := sim.out
	var machines := 0
	for m: Regiment in sim.regs:
		if m.side == side and m.mhp > 0.0 and m.is_active():
			machines += 1
			if m.machine == "tower" and not m.docked and m.order == "hold":
				var x := clampf(m.pos.x, 30.0, sim.W - 30.0)
				sim.order_move(m.id, Vector2(x, wall + out_ * 3.5), Vector2(0, -out_), false)
	var patience := 150 if level == 0 else (500 if machines == 0 else 1400 + level * 300)
	var go := not ways.is_empty() or waited > patience
	var k := 0
	for r: Regiment in mine:
		var near := _nearest(r, theirs)
		var dn: float = r.pos.distance_to(near.pos)
		var inside_r := sim.inside(r.pos.y)
		if r.is_ranged() and r.ammo > 0 and r.kind() == "archer" and not (inside_r and dn < 25.0):
			var d := float(r.u["rng"]) * 0.7
			var spot := Vector2(clampf(r.pos.x, 24.0, sim.W - 24.0), wall + out_ * d)
			if (r.pos.y - wall) * out_ > d + 4.0:
				_march(r, spot, false)
			continue
		if inside_r:
			if dn < 22.0:
				_go(r, near, true)
			else:
				_march(r, sim.keep + Vector2((r.id % 5 - 2) * 8.0, 0), true)
			continue
		if not go:
			var line := wall + out_ * (62.0 if r.kind() != "cav" else 90.0)
			if (r.pos.y - line) * out_ > 4.0:
				_march(r, Vector2(r.pos.x, line), false)
			continue
		if r.kind() == "cav" and sim.openings(false).is_empty():
			continue
		if dn < 8.0:
			_go(r, near, true)
			continue
		var x := r.pos.x
		if not ways.is_empty():
			x = float(ways[k % ways.size()])
		else:
			x = sim.W * 0.5 + (-1.0 if k % 2 == 0 else 1.0) * (18.0 + int(k / 2.0) * 22.0)
		k += 1
		_march(r, Vector2(x, wall - out_ * 14.0), (r.pos.y - wall) * out_ < 45.0)

## the besieged: shooters on the walls, foot wherever someone is getting in
func _hold_walls(mine: Array, theirs: Array) -> void:
	var wall := sim.wall_y
	var out_ := sim.out
	var threats: Array = []
	for x in sim.openings():
		threats.append(Vector2(float(x), wall - out_ * 4.0))
	for l in sim.ladders:
		threats.append(Vector2(float(l["x"]), wall - out_ * 3.0))
	var intruders: Array = []
	for e: Regiment in theirs:
		if sim.inside(e.pos.y):
			intruders.append(e)
		else:
			for i in e.members:
				if sim.sst[i] == 0 and sim.inside(sim.sy[i]):
					intruders.append(e)
					break
	var taken := {}
	for r: Regiment in mine:
		if r.is_ranged() and r.kind() == "archer" and r.ammo > 0:
			r.fire_at_will = true
			var near := _nearest(r, intruders)
			if near != null and r.pos.distance_to(near.pos) < 14.0:
				_march(r, sim.keep, true)
			continue
		var t := _nearest(r, intruders)
		if t != null and (r.pos.distance_to(t.pos) < 70.0 or intruders.size() > 1):
			_go(r, t, true)
			continue
		var best := -1
		var bd := 1e9
		for ti in threats.size():
			if taken.get(ti, 0) < 1:
				var d := r.pos.distance_to(threats[ti])
				if d < bd:
					bd = d
					best = ti
		if best >= 0 and level >= 1:
			taken[best] = int(taken.get(best, 0)) + 1
			_march(r, threats[best], true)
		elif r.order == "attack":
			sim.order_hold(r.id)
	# a bold master sallies out against the machines
	if level >= 2 and not sim.gate_open and sim.gate_hp > 0.0 and sim.tick > 600 and intruders.is_empty():
		var machine: Regiment = null
		for e: Regiment in theirs:
			if e.mhp > 0.0 and e.pos.distance_to(Vector2(sim.W * 0.5, wall)) < 60.0:
				machine = e
		var horse := _nearest_cav(mine)
		if machine != null and horse != null and doctrine in ["carica", "volpe", "caccia", "martello"]:
			sim.open_gate(true)
			sim.order_attack(horse.id, machine.id, true)
	elif sim.gate_open and sim.tick % 100 < pace():
		var outside := false
		for r: Regiment in mine:
			if not sim.inside(r.pos.y):
				outside = true
		if not outside:
			sim.open_gate(false)

func _nearest_cav(mine: Array) -> Regiment:
	for r: Regiment in mine:
		if r.kind() == "cav" and r.type != "guard":
			return r
	return null
