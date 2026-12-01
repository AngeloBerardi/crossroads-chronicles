class_name AiGeneral
extends RefCounted
## The enemy commander. Level 0 charges; 1 keeps a line, uses archers and sends horse to the flanks;
## 2 takes the high ground, keeps a reserve and strikes engaged or wavering platoons in the flank;
## 3 also hunts the enemy captain when he is exposed.

var sim: BattleSim
var side := 1
var level := 1
var reserve := -1
var flankers := {}     # reg id -> waypoint reached (bool)
var hill := Vector2.ZERO
var started_at := 0
var only_allies := false      # commands only the allied platoons on the player's side

func _init(p_sim: BattleSim, p_side: int, p_level: int) -> void:
	sim = p_sim
	side = p_side
	level = p_level

func _mine() -> Array:
	var a: Array = []
	for r: Regiment in sim.regs:
		if r.side == side and r.is_active() and not r.captain and (not only_allies or r.ally or r.ai_ctrl):
			a.append(r)
	return a

func _theirs() -> Array:
	var a: Array = []
	for r: Regiment in sim.regs:
		if r.side != side and r.is_active():
			a.append(r)
	return a

func on_start() -> void:
	started_at = sim.tick
	var fwd := 1.0 if side == 1 else -1.0
	if level >= 2:
		var y0 := 30.0 if side == 1 else sim.H * 0.5
		var y1 := sim.H * 0.5 if side == 1 else sim.H - 30.0
		hill = sim.terrain.best_hill(y0, y1)
		# reserve: the weakest infantry platoon
		var weakest := 1e9
		for r: Regiment in _mine():
			if r.kind() == "foot" and r.type != "guard":
				var p := DB.power(r.type, r.alive)
				if p < weakest:
					weakest = p
					reserve = r.id
		if _mine().size() < 4:
			reserve = -1
	for r: Regiment in _mine():
		if r.kind() == "archer" or r.kind() == "cav":
			continue
		if level >= 2 and hill != Vector2.ZERO and r.id != reserve:
			var off: float = r.pos.x - sim.W * 0.5
			sim.order_move(r.id, Vector2(hill.x + off * 0.8, hill.y), Vector2(0, fwd), false)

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

## score of a target for a platoon: closer, wavering, already busy and exposed targets are preferred
func _best_target(r: Regiment, a: Array) -> Regiment:
	if level <= 1:
		return _nearest(r, a)
	var best: Regiment = null
	var bs := -1e9
	for o: Regiment in a:
		var d := r.pos.distance_to(o.pos)
		var s := -d
		if o.mstate == Regiment.M.SHAKEN:
			s += 25.0
		if o.engaged and level >= 2:
			s += 30.0
		if o.kind() == "archer":
			s += 15.0 if r.kind() != "archer" else 0.0
		if r.kind() == "cav" and o.kind() == "foot" and float(o.u["anti_cav"]) > 0.2 and not o.engaged:
			s -= 60.0
		if r.kind() == "foot" and float(r.u["anti_cav"]) > 0.2 and o.kind() == "cav":
			s += 20.0
		if s > bs:
			bs = s
			best = o
	return best

func think() -> void:
	var mine := _mine()
	var theirs := _theirs()
	if mine.is_empty() or theirs.is_empty():
		return
	if sim.siege and side == 1:
		_hold_walls(mine, theirs)
		return
	var ec := _centroid(theirs)
	var mc := _centroid(mine)
	var gap := mc.distance_to(ec)
	var waited := sim.tick - started_at
	for r: Regiment in mine:
		var near := _nearest(r, theirs)
		var dn: float = r.pos.distance_to(near.pos)
		if level == 0:
			if r.order != "attack" or r.target < 0 or not sim.regs[r.target].is_active():
				sim.order_attack(r.id, near.id, dn < 70.0)
			else:
				r.run = dn < 70.0
			continue
		# reserve waits until a friend wavers or the line is engaged for a while
		if r.id == reserve:
			var go := false
			for f: Regiment in mine:
				if f.mstate == Regiment.M.SHAKEN or (f.engaged and f.fight_t > 0 and waited > 600):
					go = true
			if not go and dn > 25.0:
				continue
			reserve = -1
		match r.kind():
			"archer":
				_archer(r, theirs, near, dn)
			"cav":
				_cavalry(r, theirs, near, dn)
			_:
				_infantry(r, theirs, near, dn, gap, waited)
	if level >= 3:
		_hunt_captain(mine)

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

func _behind_infantry(r: Regiment) -> Vector2:
	var fwd := Vector2(0, 1) if side == 1 else Vector2(0, -1)
	var best := r.pos - fwd * 25.0
	var bd := 1e9
	for f: Regiment in _mine():
		if f.kind() == "foot" and f.type != "guard":
			var d := f.pos.distance_to(r.pos)
			if d < bd:
				bd = d
				best = f.pos - fwd * (f.depth() + 10.0)
	return best

func _archer(r: Regiment, theirs: Array, near: Regiment, dn: float) -> void:
	r.fire_at_will = true
	var cav_close := false
	for e: Regiment in theirs:
		if e.kind() == "cav" and e.pos.distance_to(r.pos) < 60.0:
			cav_close = true
	if (dn < 40.0 and near.kind() != "archer") or cav_close:
		var wp := _behind_infantry(r)
		if r.pos.distance_to(wp) > 6.0 and (r.order != "move" or r.tpos.distance_to(wp) > 8.0):
			var fwd := Vector2(0, 1) if side == 1 else Vector2(0, -1)
			sim.order_move(r.id, wp, fwd, true)
		if dn < 6.0:
			sim.order_attack(r.id, near.id, false)
		return
	if r.ammo <= 0:
		if dn < 30.0:
			sim.order_attack(r.id, near.id, false)
		return
	var t := _best_target(r, theirs)
	if t != null and r.pos.distance_to(t.pos) > float(r.u["rng"]) * 0.85 and r.order != "move":
		var dir := (t.pos - r.pos).normalized()
		sim.order_move(r.id, t.pos - dir * float(r.u["rng"]) * 0.75, dir, false)

func _infantry(r: Regiment, theirs: Array, near: Regiment, dn: float, gap: float, waited: int) -> void:
	var mine := _mine()
	var defensive := level >= 2 and hill != Vector2.ZERO and gap > 60.0 and waited < 900
	var help := _friend_engaged_near(r, mine, 60.0)
	if dn < 50.0 or help or (not defensive and (gap < 100.0 or waited > 300)):
		var t := near if dn < 18.0 else _best_target(r, theirs)
		if t == null:
			t = near
		if r.order != "attack" or r.target != t.id:
			sim.order_attack(r.id, t.id, r.pos.distance_to(t.pos) < 35.0)
		else:
			r.run = r.pos.distance_to(t.pos) < 35.0
	elif not defensive and r.order == "hold":
		var fwd := Vector2(0, 1) if side == 1 else Vector2(0, -1)
		sim.order_move(r.id, r.pos + fwd * 18.0, fwd, false)

func _cavalry(r: Regiment, theirs: Array, near: Regiment, dn: float) -> void:
	var mine := _mine()
	if r.type == "guard":
		if dn < 30.0 or level == 0:
			if r.order != "attack":
				sim.order_attack(r.id, near.id, true)
		return
	# answer enemy horse that threatens us
	var tc := _threat_to(mine, theirs, "cav")
	if tc != null and r.pos.distance_to(tc.pos) < 90.0:
		if r.order != "attack" or r.target != tc.id:
			sim.order_attack(r.id, tc.id, true)
		return
	var t: Regiment = null
	if level >= 2:
		# hammer: wait on the wing until their infantry is pinned, then hit it in the flank or rear
		for e: Regiment in theirs:
			if e.fight_t > 0 and e.kind() != "cav" and (t == null or e.pos.distance_to(r.pos) < t.pos.distance_to(r.pos)):
				t = e
		if t == null:
			for e: Regiment in theirs:
				if e.kind() == "archer" and e.pos.distance_to(r.pos) < 80.0:
					t = e
		if t == null:
			if r.order == "attack" and r.target >= 0 and sim.regs[r.target].is_active():
				return
			if r.order != "hold" and r.order != "move":
				sim.order_hold(r.id)
			return
	else:
		t = _best_target(r, theirs)
	if t == null:
		return
	var stage: bool = flankers.get(r.id, false)
	if not stage and r.pos.distance_to(t.pos) > 25.0:
		var side_sign := 1.0 if r.pos.x > t.pos.x else -1.0
		var wp := t.pos + t.right() * side_sign * (t.front_width() * 0.5 + 18.0) - t.face * (t.depth() + 10.0)
		wp.x = clampf(wp.x, 6, sim.W - 6)
		wp.y = clampf(wp.y, 6, sim.H - 6)
		if r.pos.distance_to(wp) < 9.0:
			flankers[r.id] = true
		elif r.order != "move" or r.tpos.distance_to(wp) > 10.0:
			sim.order_move(r.id, wp, (t.pos - wp).normalized(), true)
		return
	flankers[r.id] = true
	if r.order != "attack" or r.target != t.id:
		sim.order_attack(r.id, t.id, true)

func _hold_walls(mine: Array, theirs: Array) -> void:
	for r: Regiment in mine:
		if r.kind() == "archer":
			r.fire_at_will = true
			continue
		var inside: Regiment = null
		for e: Regiment in theirs:
			for i in e.members:
				if sim.sst[i] == 0 and sim.sy[i] < sim.wall_y - 1.0:
					inside = e
					break
			if inside != null and inside.pos.distance_to(r.pos) < 60.0:
				break
			inside = null
		if inside != null:
			if r.order != "attack":
				sim.order_attack(r.id, inside.id, true)
		elif r.order == "attack":
			sim.order_hold(r.id)

func _hunt_captain(mine: Array) -> void:
	var ec: int = sim.captain_reg[1 - side]
	if ec < 0 or sim.captain_dead[1 - side]:
		return
	var cap := sim.regs[ec]
	var ci := cap.members[0]
	var cp := Vector2(sim.sx[ci], sim.sy[ci])
	for o: Regiment in sim.regs:
		if o.side != side and o.id != ec and o.is_active() and o.pos.distance_to(cp) < 15.0:
			return
	for r: Regiment in mine:
		if r.kind() == "cav" and r.type != "guard" and r.pos.distance_to(cp) < 110.0:
			sim.order_attack(r.id, ec, true)
			return
