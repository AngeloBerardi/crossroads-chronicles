class_name BattleSim
extends RefCounted
## Field battle between two armies of platoons. Pure logic, fixed step (DT = 0.1 s), seeded:
## the same setup always plays out the same way. The view only reads it.
## Side 0 deploys at the bottom (high y) facing -y, side 1 at the top facing +y.

const DT := 0.1
const W := 240.0
const H := 240.0
const CELL := 4.0
const TIME_LIMIT := 9000          # ticks (15 minutes)

signal event(kind: String, data: Dictionary)

var rng := RandomNumberGenerator.new()
var terrain := BattleTerrain.new()
var tick := 0
var phase := "deploy"             # deploy | battle | over
var winner := -1
var regs: Array[Regiment] = []
var ai: Array = [null, null]      # AiGeneral per side (null = player)
var factions := ["player", "bandits"]
var captain_reg := [-1, -1]
var captain_dead := [false, false]
var direct := false               # side 0 captain under direct control
var direct_dir := Vector2.ZERO
var direct_charge := 0
var cry_cd := 0
var power0 := [0.0, 0.0]
var last_blood := 0
var arena := false
var weather := "Sereno"
var mods: Array = [{}, {}]
# sieges: side 1 holds a wall across the field at wall_y with a gate between gate0 and gate1
var siege := false
var wall_y := 0.0
var gate0 := 0.0
var gate1 := 0.0
var gate_hp := 0.0
var sclimb := PackedInt32Array()
const CLIMB := 45            # ticks on the ladders
var ally_ai: AiGeneral = null
var gate_mult := 1.0
var climb_need := 45
var cap_kills := [0, 0]
var cap_shots := [0, 0]

# soldiers (structure of arrays)
var n := 0
var sx := PackedFloat32Array()
var sy := PackedFloat32Array()
var hp := PackedFloat32Array()
var sreg := PackedInt32Array()
var sst := PackedByteArray()        # 0 alive, 1 dead, 2 fled
var scd := PackedInt32Array()
var stg := PackedInt32Array()
var sfx := PackedFloat32Array()     # heading
var sfy := PackedFloat32Array()
var satk := PackedInt32Array()      # tick of last blow (for the attack animation)
var smov := PackedByteArray()       # 1 if moving this tick
var sdie := PackedInt32Array()      # tick of death
var gx := PackedFloat32Array()
var gy := PackedFloat32Array()

# grid
var gcols := 0
var grows := 0
var ghead := PackedInt32Array()
var gnext := PackedInt32Array()

# missiles in flight: [land_tick, reg, dmg, hit(bool), x0, y0, x1, y1, t0]
var shots: Array = []

## cfg: {seed, max_per_side, armies:[{regs:[{type,men,xp}], captain:bool, faction, ai:int(-1 player)}], biome}
func setup(cfg: Dictionary) -> void:
	rng.seed = int(cfg.get("seed", 1))
	terrain.generate(int(cfg.get("seed", 1)), W, H, str(cfg.get("biome", "green")))
	gcols = int(ceil(W / CELL)) + 2
	grows = int(ceil(H / CELL)) + 2
	ghead.resize(gcols * grows)
	var maxps := int(cfg.get("max_per_side", 400))
	arena = bool(cfg.get("arena", false))
	weather = str(cfg.get("weather", "Sereno"))
	mods = cfg.get("mods", [{}, {}])
	siege = cfg.has("siege")
	if siege:
		wall_y = H * 0.42
		gate0 = W * 0.5 - 7.0
		gate1 = W * 0.5 + 7.0
		gate_hp = 450.0
		var eng: Dictionary = cfg.get("engines", {})
		var sfx_: Dictionary = cfg.get("siege_fx", {})
		gate_mult = float(sfx_.get("gate", 1.0)) * (2.6 if int(eng.get("ariete", 0)) > 0 else 1.0)
		climb_need = int(CLIMB / (float(sfx_.get("climb", 1.0)) * (1.0 + 0.8 * int(eng.get("torre", 0)))))
		gate_hp *= 0.8 + 0.2 * int(cfg.get("walls", 1))
		if int(eng.get("trabucco", 0)) > 0:
			gate_hp *= 0.6
	var armies: Array = cfg["armies"]
	for side in 2:
		var a: Dictionary = armies[side]
		factions[side] = str(a.get("faction", "bandits"))
		var total := 0
		for r in a["regs"]:
			total += int(r["men"])
		var ratio := maxf(1.0, float(total) / maxf(20.0, maxps))
		# troops gather by kind into a few blocks: infantry, shooters, horse (the army list keeps
		# its own entries; losses are shared back). A block too big for one formation splits.
		var order: Array = []
		var groups := {}
		var idx := 0
		var split := maxi(40, int(a.get("block_men", 120)))
		for r in a["regs"]:
			var t := str(r["type"])
			var key := str(DB.unit(t)["kind"]) if a.get("cluster", true) else t
			var part := 0
			while groups.has(key + str(part)) and int(groups[key + str(part)]["men"]) + int(r["men"]) > split and int(groups[key + str(part)]["men"]) > 0:
				part += 1
			key += str(part)
			if not groups.has(key):
				groups[key] = {"men": 0, "xpw": 0.0, "src": [], "mix": {}}
				order.append(key)
			var g: Dictionary = groups[key]
			g["men"] = int(g["men"]) + int(r["men"])
			g["xpw"] = float(g["xpw"]) + float(r.get("xp", 0)) * int(r["men"])
			g["src"].append([idx, int(r["men"])])
			g["mix"][t] = int(g["mix"].get(t, 0)) + int(r["men"])
			idx += 1
		for key in order:
			var g: Dictionary = groups[key]
			if int(g["men"]) <= 0:
				continue
			var main := ""
			for t in g["mix"]:
				if main == "" or int(g["mix"][t]) > int(g["mix"][main]):
					main = t
			var reg := _add_reg(side, main, int(g["men"]), ratio, -10 - order.find(key), int(round(float(g["xpw"]) / maxf(1.0, float(g["men"])))), g["mix"])
			reg.sources = g["src"]
		if a.get("captain", false):
			var guard_id := -1
			if a.get("guard", true):
				guard_id = _add_reg(side, "guard", int(a.get("guard_men", 4)), 1.0, -2, 2).id
			var cap := _add_reg(side, "captain", 1, 1.0, -1, 3)
			cap.captain = true
			cap.guard_of = guard_id
			captain_reg[side] = cap.id
		# allied lords' men gather by kind as well
		var amix := {}
		for al in a.get("allies", []):
			var kk := str(DB.unit(str(al["type"]))["kind"])
			if not amix.has(kk):
				amix[kk] = {}
			amix[kk][str(al["type"])] = int(amix[kk].get(str(al["type"]), 0)) + int(al["men"])
		for kk in amix:
			var mx: Dictionary = amix[kk]
			var tot := 0
			var main := ""
			for t in mx:
				tot += int(mx[t])
				if main == "" or int(mx[t]) > int(mx[main]):
					main = t
			var r2 := _add_reg(side, main, tot, ratio, -1, 1, mx)
			r2.ally = true
		var lvl := int(a.get("ai", -1))
		if lvl >= 0:
			ai[side] = AiGeneral.new(self, side, lvl)
	gnext.resize(n)
	sclimb.resize(n)
	var has_allies := false
	for r in regs:
		if r.side == 0 and r.ally:
			has_allies = true
	if has_allies and ai[0] == null:
		ally_ai = AiGeneral.new(self, 0, 2)
		ally_ai.only_allies = true
	gx.resize(n)
	gy.resize(n)
	for side in 2:
		auto_deploy(side)
		power0[side] = side_power(side)

func _add_reg(side: int, type: String, men: int, ratio: float, army_idx: int, xp: int, mix := {}) -> Regiment:
	var r := Regiment.new()
	r.id = regs.size()
	r.side = side
	r.type = type
	r.u = DB.unit(type)
	if mix.size() > 1:
		r.u = mixed_unit(mix)
		r.mix = mix
	var md: Dictionary = mods[side] if side < mods.size() else {}
	if r.u["kind"] == "foot" and float(md.get("inf_def", 0.0)) > 0.0 and type != "captain":
		r.u = r.u.duplicate()
		r.u["def"] = float(r.u["def"]) + float(md["inf_def"])
		r.u["armor"] = float(r.u["armor"]) + float(md["inf_def"])
	if type == "captain" and md.has("cap"):
		r.u = r.u.duplicate()
		for k in md["cap"]:
			if r.u.has(k):
				r.u[k] = maxf(0.5, float(r.u[k]) + float(md["cap"][k])) if k in ["hp", "spd", "dmg"] else float(r.u[k]) + float(md["cap"][k])
			else:
				r.u[k] = float(md["cap"][k])
	elif r.u["kind"] == "cav" and float(md.get("charge", 1.0)) != 1.0:
		r.u = r.u.duplicate()
		r.u["charge"] = float(r.u["charge"]) * float(md["charge"])
	xp += int(md.get("xp", 0)) if type != "captain" else 0
	r.ratio = ratio
	r.army_idx = army_idx
	r.xp = xp
	var figs := maxi(1, int(round(men / ratio)))
	r.n0 = figs
	r.alive = figs
	r.morale = r.u["morale"] + xp * 4 + float(md.get("morale", 0.0))
	r.ammo = int(r.u.get("ammo", 0))
	r.width = r.default_width()
	r.face = Vector2(0, -1) if side == 0 else Vector2(0, 1)
	r.tface = r.face
	for k in figs:
		var i := n
		n += 1
		sx.append(0.0); sy.append(0.0)
		hp.append(float(r.u["hp"]) * (1.0 + xp * 0.06))
		sreg.append(r.id); sst.append(0); scd.append(rng.randi_range(0, 8)); stg.append(-1)
		sfx.append(r.face.x); sfy.append(r.face.y); satk.append(-999); smov.append(0); sdie.append(-1)
		r.members.append(i)
	regs.append(r)
	return r

## a block of several types: every number is the average weighted by the men; the look and the
## kind come from the largest share
static func mixed_unit(mix: Dictionary) -> Dictionary:
	var tot := 0
	var main := ""
	for t in mix:
		tot += int(mix[t])
		if main == "" or int(mix[t]) > int(mix[main]):
			main = t
	var out: Dictionary = DB.unit(main).duplicate()
	for k in out:
		if out[k] is String:
			continue
		var v := 0.0
		var w := 0
		for t in mix:
			var ut := DB.unit(t)
			if ut.has(k):
				v += float(ut[k]) * int(mix[t])
				w += int(mix[t])
		if w > 0:
			out[k] = v / float(w)
	if out.has("ammo"):
		out["ammo"] = int(round(float(out["ammo"])))
	if out.has("reload"):
		out["reload"] = int(round(float(out["reload"])))
	return out

# ---------------------------------------------------------------- deployment
func deploy_zone(side: int) -> Rect2:
	if siege and side == 1:
		return Rect2(12, wall_y - 46, W - 24, 44)
	if side == 0:
		return Rect2(12, H - 75, W - 24, 62)
	return Rect2(12, 13, W - 24, 62)

func auto_deploy(side: int) -> void:
	if arena:
		var cap := regs[captain_reg[side]]
		_place(cap, Vector2(W * 0.5, H * 0.5 + (9.0 if side == 0 else -9.0)), Vector2(0, -1) if side == 0 else Vector2(0, 1))
		return
	var z := deploy_zone(side)
	var fwd := Vector2(0, -1) if side == 0 else Vector2(0, 1)
	var front_y := z.position.y + (8.0 if side == 1 else z.size.y - 8.0)
	front_y = z.position.y + z.size.y - 22.0 if side == 0 else z.position.y + 22.0
	var arch_y := front_y + (-1.0 if side == 0 else 1.0) * 9.0
	if siege and side == 1:
		front_y = wall_y - 7.0
		arch_y = wall_y - 1.3
	var inf: Array = []
	var arc: Array = []
	var cav: Array = []
	for r in regs:
		if r.side != side or r.captain:
			continue
		if r.type == "guard":
			continue
		match r.kind():
			"archer": arc.append(r)
			"cav": cav.append(r)
			_: inf.append(r)
	var cx := W * 0.5
	var gap := 4.0
	# infantry line in the centre
	var line_w := 0.0
	for r in inf:
		line_w += r.front_width() + gap
	var x := cx - line_w * 0.5
	for r in inf:
		_place(r, Vector2(x + r.front_width() * 0.5, front_y), fwd)
		x += r.front_width() + gap
	# archers in front of the infantry (they fall back when the enemy closes)
	var aw := 0.0
	for r in arc:
		aw += r.front_width() + gap
	x = cx - aw * 0.5
	for r in arc:
		_place(r, Vector2(x + r.front_width() * 0.5, arch_y), fwd)
		x += r.front_width() + gap
	# cavalry on the wings
	var left := cx - line_w * 0.5 - 8.0
	var right := cx + line_w * 0.5 + 8.0
	var k := 0
	for r in cav:
		if k % 2 == 0:
			_place(r, Vector2(left - r.front_width() * 0.5, front_y), fwd)
			left -= r.front_width() + gap
		else:
			_place(r, Vector2(right + r.front_width() * 0.5, front_y), fwd)
			right += r.front_width() + gap
		k += 1
	# guard and captain behind the centre
	for r in regs:
		if r.side == side and (r.type == "guard"):
			_place(r, Vector2(cx, front_y - fwd.y * 16.0), fwd)
	if captain_reg[side] >= 0:
		var cap := regs[captain_reg[side]]
		_place(cap, Vector2(cx, front_y - fwd.y * 22.0), fwd)

func _place(r: Regiment, p: Vector2, f: Vector2) -> void:
	var z := deploy_zone(r.side) if not arena else Rect2(0, 0, W, H)
	p.x = clampf(p.x, z.position.x + r.front_width() * 0.5, z.end.x - r.front_width() * 0.5)
	p.y = clampf(p.y, z.position.y, z.end.y)
	r.pos = p
	r.tpos = p
	r.face = f.normalized()
	r.tface = r.face
	var k := 0
	for i in r.members:
		if sst[i] != 0:
			continue
		var s := r.slot(k, p, r.face)
		sx[i] = s.x
		sy[i] = s.y
		sfx[i] = r.face.x
		sfy[i] = r.face.y
		k += 1

## During deployment the player can drop a platoon anywhere in the zone.
func deploy_move(ri: int, p: Vector2, f: Vector2, width := -1) -> void:
	var r := regs[ri]
	if width > 0:
		r.width = clampi(width, 1, maxi(1, r.alive))
	_place(r, p, f)

func start() -> void:
	if phase == "deploy":
		phase = "battle"
		for side in 2:
			if ai[side] != null:
				ai[side].on_start()
		if ally_ai != null:
			ally_ai.on_start()
		if arena and captain_reg[1] >= 0 and captain_reg[0] >= 0:
			order_attack(captain_reg[1], captain_reg[0], true)
		event.emit("start", {})

# ---------------------------------------------------------------- orders (player)
func order_move(ri: int, p: Vector2, f: Vector2, run := false, width := -1) -> void:
	var r := regs[ri]
	if not r.is_active():
		return
	if phase == "deploy":
		deploy_move(ri, p, f, width)
		return
	r.order = "move"
	r.tpos = Vector2(clampf(p.x, 2, W - 2), clampf(p.y, 2, H - 2))
	r.tface = f.normalized() if f.length() > 0.01 else (p - r.pos).normalized()
	if width > 0:
		r.width = clampi(width, 1, maxi(1, r.alive))
	r.run = run
	r.target = -1

func order_attack(ri: int, ti: int, run := true) -> void:
	var r := regs[ri]
	if not r.is_active() or regs[ti].side == r.side:
		return
	r.order = "attack"
	r.target = ti
	r.run = run

func order_hold(ri: int) -> void:
	var r := regs[ri]
	r.order = "hold"
	r.tpos = r.pos
	r.target = -1
	r.run = false

func order_retreat(ri: int) -> void:
	var r := regs[ri]
	if not r.is_active():
		return
	r.order = "move"
	var back := Vector2(0, 1) if r.side == 0 else Vector2(0, -1)
	r.tpos = r.pos + back * 45.0
	r.tpos.y = clampf(r.tpos.y, 4, H - 4)
	r.tface = r.face
	r.run = true
	r.target = -1
	r.morale -= 2.0

func order_loose(ri: int, on: bool) -> void:
	regs[ri].loose = on
	regs[ri].form = "sparsa" if on else "linea"

func order_form(ri: int, f: String) -> void:
	var r := regs[ri]
	r.form = f
	r.loose = f == "sparsa"

## move the platoon some metres toward (or away from) the nearest enemy
func order_advance(ri: int, metres: float) -> void:
	var r := regs[ri]
	if not r.is_active():
		return
	var best := -1
	var bd := 1e9
	for o in regs:
		if o.side != r.side and o.is_active():
			var d := o.pos.distance_to(r.pos)
			if d < bd:
				bd = d
				best = o.id
	var dir := r.face
	if best >= 0:
		dir = (regs[best].pos - r.pos).normalized()
	order_move(ri, r.pos + dir * metres, dir if metres > 0 else r.face, false)

func order_follow(ri: int) -> void:
	var r := regs[ri]
	if r.is_active() and phase == "battle":
		r.order = "follow"
		r.target = -1

func order_face(ri: int, f: Vector2) -> void:
	var r := regs[ri]
	if r.is_active() and f.length() > 0.01:
		r.tface = f.normalized()
		if phase == "deploy":
			_place(r, r.pos, r.tface)

func delegate(ri: int, on: bool) -> void:
	regs[ri].ai_ctrl = on
	if on and ally_ai == null:
		ally_ai = AiGeneral.new(self, 0, 2)
		ally_ai.only_allies = true
		if phase == "battle":
			ally_ai.on_start()

## Captain's cry: rallies and steadies nearby platoons (cooldown 40 s)
func captain_cry(side: int) -> bool:
	var ci: int = captain_reg[side]
	if ci < 0 or captain_dead[side] or cry_cd > 0:
		return false
	var c := regs[ci]
	var cp := Vector2(sx[c.members[0]], sy[c.members[0]])
	for r in regs:
		if r.side == side and r.alive > 0 and r.mstate != Regiment.M.GONE and cp.distance_to(r.pos) < 45.0:
			r.morale = minf(r.morale + 22.0, float(r.u["morale"]) + 30.0)
			r.fatigue = maxf(0.0, r.fatigue - 15.0)
			if r.mstate == Regiment.M.ROUTING and r.alive > r.n0 * 0.2:
				r.mstate = Regiment.M.SHAKEN
				r.order = "hold"
				r.tpos = r.pos
	cry_cd = int(400 * float(mods[side].get("cry", 1.0)))
	event.emit("cry", {"side": side})
	return true

# ---------------------------------------------------------------- step
func step(ticks := 1) -> void:
	for _t in ticks:
		if phase != "battle":
			return
		_tick()

func _tick() -> void:
	tick += 1
	if cry_cd > 0:
		cry_cd -= 1
	_build_grid()
	for side in 2:
		if ai[side] != null and (tick + side * 5) % 10 == 0:
			ai[side].think()
	if ally_ai != null and tick % 10 == 3:
		ally_ai.think()
	for r in regs:
		_update_reg(r)
	_fire()
	_soldiers()
	_land_shots()
	_check_end()

func _build_grid() -> void:
	ghead.fill(-1)
	for i in n:
		if sst[i] != 0:
			continue
		var c := _cell(sx[i], sy[i])
		gnext[i] = ghead[c]
		ghead[c] = i

func _cell(x: float, y: float) -> int:
	var cx := clampi(int(x / CELL) + 1, 0, gcols - 1)
	var cy := clampi(int(y / CELL) + 1, 0, grows - 1)
	return cy * gcols + cx

## nearest living enemy soldier within radius (excludes fled)
func _nearest_enemy(x: float, y: float, side: int, radius: float) -> int:
	var best := -1
	var bd := radius * radius
	var c0 := clampi(int((x - radius) / CELL) + 1, 0, gcols - 1)
	var c1 := clampi(int((x + radius) / CELL) + 1, 0, gcols - 1)
	var r0 := clampi(int((y - radius) / CELL) + 1, 0, grows - 1)
	var r1 := clampi(int((y + radius) / CELL) + 1, 0, grows - 1)
	for cy in range(r0, r1 + 1):
		for cx in range(c0, c1 + 1):
			var i := ghead[cy * gcols + cx]
			while i >= 0:
				if regs[sreg[i]].side != side:
					var dx := sx[i] - x
					var dy := sy[i] - y
					var d := dx * dx + dy * dy
					if d < bd:
						bd = d
						best = i
				i = gnext[i]
	return best

func _speed(r: Regiment) -> float:
	var s := float(r.u["spd"]) * (1.6 if r.run else 1.0) * float(r.form_fx()["spd"])
	s *= 1.0 - r.fatigue * 0.004
	if weather == "Neve":
		s *= 0.9
	if r.kind() == "cav" and terrain.is_forest(r.pos.x, r.pos.y):
		s *= 0.55
	if r.mstate == Regiment.M.ROUTING:
		s = float(r.u["spd"]) * 1.7
	return s

func _update_reg(r: Regiment) -> void:
	if r.alive <= 0 or r.mstate == Regiment.M.GONE:
		return
	if r.flank_t > 0: r.flank_t -= 1
	if r.rear_t > 0: r.rear_t -= 1
	if r.charge_t > 0: r.charge_t -= 1
	if r.fight_t > 0: r.fight_t -= 1
	if r.rally_cd > 0: r.rally_cd -= 1
	if r.reload > 0: r.reload -= 1
	# ---- morale
	var base := float(r.u["morale"]) + r.xp * 4
	var aura := _aura(r)
	if r.fight_t <= 0 and r.flank_t <= 0:
		r.morale = minf(base, r.morale + 0.12 + aura * 0.01)
	if r.flank_t > 0:
		r.morale -= 0.12
	if r.rear_t > 0:
		r.morale -= 0.25
	var eff := r.morale + aura - r.fatigue * 0.12
	var lost := 1.0 - float(r.alive) / r.n0
	if r.captain:
		eff = 100.0
	if r.mstate != Regiment.M.ROUTING:
		if eff < 10.0 or lost > 0.85:
			_rout(r)
		elif eff < 28.0:
			r.mstate = Regiment.M.SHAKEN
		else:
			r.mstate = Regiment.M.OK
	elif eff > 34.0 and lost < 0.6 and r.rally_cd <= 0 and _enemy_close(r, 18.0) < 0:
		r.mstate = Regiment.M.SHAKEN
		r.order = "hold"
		r.tpos = r.pos
		r.morale = maxf(r.morale, 30.0)
		event.emit("rally", {"reg": r.id})
	# ---- fatigue
	var moving := r.pos.distance_to(r.tpos) > 1.0 or r.order == "attack"
	if r.run and moving:
		r.fatigue = minf(100.0, r.fatigue + 0.22)
	elif r.fight_t > 0:
		r.fatigue = minf(100.0, r.fatigue + 0.12)
	else:
		r.fatigue = maxf(0.0, r.fatigue - 0.08)
	# ---- movement of the anchor
	if r.mstate == Regiment.M.ROUTING:
		var edge := H + 6.0 if r.side == 0 else -6.0
		r.tpos = Vector2(r.pos.x, edge)
		r.pos = r.pos.move_toward(r.tpos, _speed(r) * DT)
		r.face = Vector2(0, 1) if r.side == 0 else Vector2(0, -1)
		return
	if r.captain and r.guard_of >= 0 and not (direct and r.side == 0):
		var g := regs[r.guard_of]
		if g.alive > 0 and g.mstate != Regiment.M.ROUTING:
			r.tpos = g.pos - g.face * (g.depth() + 4.0)
			r.tface = g.face
			r.order = "move"
			r.run = g.run
	if r.order == "follow":
		var ci: int = captain_reg[r.side]
		if ci >= 0 and not captain_dead[r.side]:
			var cr := regs[ci]
			var cp := Vector2(sx[cr.members[0]], sy[cr.members[0]])
			var cf := Vector2(sfx[cr.members[0]], sfy[cr.members[0]])
			var want := cp - cf * (6.0 + (r.id % 3) * 7.0) + Vector2(-cf.y, cf.x) * ((r.id % 5) - 2) * 9.0
			r.tpos = Vector2(clampf(want.x, 2, W - 2), clampf(want.y, 2, H - 2))
			r.tface = cf if cf.length() > 0.1 else r.face
			r.run = cr.pos.distance_to(r.pos) > 25.0
		else:
			r.order = "hold"
	if r.order == "attack":
		var t: Regiment = null
		if r.target >= 0:
			t = regs[r.target]
		if t == null or not t.is_active():
			r.order = "hold"
			r.tpos = r.pos
			r.target = -1
			r.engaged = false
		else:
			var tp := t.pos
			var d := r.pos.distance_to(tp)
			var dir := (tp - r.pos).normalized() if d > 0.1 else r.face
			r.tface = dir
			if r.kind() == "archer" and d < float(r.u.get("rng", 0)) * 0.9 and r.ammo > 0:
				r.tpos = r.pos  # stand and shoot
				r.engaged = false
			else:
				var reach := 2.0 + t.depth() * 0.5
				if d > reach:
					r.tpos = tp - dir * reach
				else:
					r.tpos = r.pos
				var was := r.engaged
				r.engaged = d < reach + 6.0
				if r.engaged and not was and r.run and d < reach + 8.0:
					r.charge_t = 30
					event.emit("charge", {"reg": r.id})
	var stp := _speed(r) * DT
	if r.pos.distance_to(r.tpos) > 0.3:
		var dir2 := (r.tpos - r.pos).normalized()
		r.pos = r.pos.move_toward(r.tpos, stp)
		if r.order == "move" and r.pos.distance_to(r.tpos) > 6.0:
			r.face = r.face.slerp(dir2, 0.2).normalized()
		else:
			r.face = r.face.slerp(r.tface, 0.15).normalized()
	else:
		r.face = r.face.slerp(r.tface, 0.15).normalized()
		if r.order == "move":
			r.order = "hold"
			r.run = false
	# goals for the soldiers
	var k := 0
	for i in r.members:
		if sst[i] != 0:
			continue
		var s := r.slot(k, r.pos, r.face)
		gx[i] = s.x
		gy[i] = s.y
		k += 1

func _aura(r: Regiment) -> float:
	var ci: int = captain_reg[r.side]
	if ci < 0 or captain_dead[r.side]:
		return 0.0
	var c := regs[ci]
	var i := c.members[0]
	var d := Vector2(sx[i], sy[i]).distance_to(r.pos)
	return 10.0 if d < 40.0 else 0.0

func _enemy_close(r: Regiment, rad: float) -> int:
	for o in regs:
		if o.side != r.side and o.is_active() and o.pos.distance_to(r.pos) < rad:
			return o.id
	return -1

func _rout(r: Regiment) -> void:
	r.mstate = Regiment.M.ROUTING
	r.engaged = false
	r.order = "hold"
	r.target = -1
	r.rally_cd = 120
	event.emit("rout", {"reg": r.id, "side": r.side})
	for o in regs:
		if o != r and o.side == r.side and o.alive > 0 and o.pos.distance_to(r.pos) < 35.0:
			o.morale -= 7.0
		elif o.side != r.side and o.alive > 0:
			o.morale += 3.0

# ---------------------------------------------------------------- missiles
func _fire() -> void:
	for r in regs:
		var cap_bow := r.captain and r.u.has("rng")
		if (r.kind() != "archer" and not cap_bow) or not r.is_active() or r.ammo <= 0 or r.reload > 0:
			continue
		if _enemy_close(r, 9.0 if not cap_bow else 5.0) >= 0:
			continue
		var rng_m := float(r.u["rng"]) * (0.65 if weather == "Nebbia" else 1.0)
		var t: Regiment = null
		if r.order == "attack" and r.target >= 0 and regs[r.target].is_active():
			t = regs[r.target]
			if t.pos.distance_to(r.pos) > rng_m:
				t = null
		elif r.fire_at_will and (r.order != "move" or cap_bow):
			var bd := rng_m
			for o in regs:
				if o.side != r.side and o.alive > 0 and o.mstate != Regiment.M.GONE:
					var d := o.pos.distance_to(r.pos)
					if d < bd and not _friends_near(o, r.side):
						bd = d
						t = o
		if t == null:
			continue
		r.tface = (t.pos - r.pos).normalized()
		var d := t.pos.distance_to(r.pos)
		var dens := 0.55 + 0.45 * float(t.alive) / t.n0
		var cover := 0.55 if terrain.is_forest(t.pos.x, t.pos.y) else 1.0
		var spread := (0.65 if t.loose else 1.0) * float(t.form_fx()["miss"])
		var armor := maxf(0.0, float(t.u["armor"]) - float(r.u.get("pierce", 0)))
		var wmul := 0.75 if weather == "Pioggia" else (0.85 if weather == "Neve" else 1.0)
		var p := 0.24 * wmul * float(mods[r.side].get("ranged", 1.0)) * dens * cover * spread * (1.0 - d / rng_m * 0.45) * (1.0 - armor * 0.06)
		if terrain.height(r.pos.x, r.pos.y) > terrain.height(t.pos.x, t.pos.y) + 1.5:
			p *= 1.15
		if cap_bow:
			cap_shots[r.side] += 1
			p = minf(0.9, p * 2.2)
		var ft := 8 + int(d / 14.0)
		var vis := 0
		for i in r.members:
			if sst[i] != 0:
				continue
			var hit := rng.randf() < p
			var tx := t.pos.x + rng.randf_range(-t.front_width() * 0.6 - 2, t.front_width() * 0.6 + 2)
			var ty := t.pos.y + rng.randf_range(-t.depth() - 2, 2)
			shots.append([tick + ft, t.id, float(r.u["mdmg"]), hit, sx[i], sy[i], tx, ty, tick, (vis % 2 == 0)])
			vis += 1
			satk[i] = tick
		r.ammo -= 1
		r.reload = int(r.u["reload"]) + rng.randi_range(0, 10)
		r.fight_t = 30
		event.emit("volley", {"reg": r.id})

func _friends_near(t: Regiment, side: int) -> bool:
	for o in regs:
		if o.side == side and o.alive > 0 and o.mstate != Regiment.M.ROUTING and o.pos.distance_to(t.pos) < 8.0:
			return true
	return false

func _land_shots() -> void:
	var keep: Array = []
	for s in shots:
		if int(s[0]) > tick:
			keep.append(s)
			continue
		if not s[3]:
			continue
		var t := regs[int(s[1])]
		if t.alive <= 0:
			continue
		var pick := rng.randi_range(0, t.alive - 1)
		var k := 0
		for i in t.members:
			if sst[i] != 0:
				continue
			if k == pick:
				var dmg := float(s[2]) * rng.randf_range(0.7, 1.3) - float(t.u["armor"]) * 0.4
				t.morale -= 0.25
				_hurt(i, maxf(1.0, dmg), -1)
				break
			k += 1
	shots = keep

# ---------------------------------------------------------------- soldiers
func _soldiers() -> void:
	var rev := tick % 2 == 1
	for q in n:
		var i := n - 1 - q if rev else q
		if sst[i] != 0:
			continue
		var r := regs[sreg[i]]
		var x := sx[i]
		var y := sy[i]
		var spd := _speed(r)
		var routing := r.mstate == Regiment.M.ROUTING
		var gxx := gx[i]
		var gyy := gy[i]
		var foe := -1
		if routing:
			gyy = H + 10.0 if r.side == 0 else -10.0
			gxx = x
			spd *= 1.05
		else:
			var direct_cap := r.captain and direct and r.side == 0
			var chase := 2.6
			if r.engaged or r.order == "attack":
				chase = 9.0
			if direct_cap:
				chase = 3.0
			if r.kind() == "archer" and r.order != "attack":
				chase = 2.0
			if (i + tick) % 3 == 0 or stg[i] < 0 or sst[stg[i]] != 0:
				stg[i] = _nearest_enemy(x, y, r.side, chase)
			foe = stg[i]
			if foe >= 0 and sst[foe] != 0:
				foe = -1
			if direct_cap:
				gxx = x + direct_dir.x * 6.0
				gyy = y + direct_dir.y * 6.0
				spd = float(r.u["spd"]) * 1.4
				if direct_charge > 0:
					direct_charge -= 1
					r.charge_t = maxi(r.charge_t, 2)
			if foe >= 0:
				var ex := sx[foe]
				var ey := sy[foe]
				var dx := ex - x
				var dy := ey - y
				var d := sqrt(dx * dx + dy * dy)
				var reach := float(r.u["reach"])
				if not direct_cap or direct_dir.length() < 0.1:
					if d > reach * 0.85:
						gxx = ex - dx / maxf(d, 0.01) * reach * 0.8
						gyy = ey - dy / maxf(d, 0.01) * reach * 0.8
					else:
						gxx = x
						gyy = y
				if d > 0.01:
					sfx[i] = dx / d
					sfy[i] = dy / d
				if d <= reach + 0.35:
					if scd[i] > 0:
						scd[i] -= 1
					else:
						_strike(i, foe, r)
		# move toward goal
		var mx := gxx - x
		var my := gyy - y
		var md := sqrt(mx * mx + my * my)
		var catch := 1.35 if md > 2.5 else 1.0
		var st := spd * catch * DT
		if md > 0.05:
			var f := minf(1.0, st / md)
			x += mx * f
			y += my * f
			smov[i] = 1 if md > 0.25 else 0
			if foe < 0 and md > 0.4:
				sfx[i] = mx / md
				sfy[i] = my / md
		else:
			smov[i] = 0
			if foe < 0 and not routing:
				sfx[i] = lerpf(sfx[i], r.face.x, 0.2)
				sfy[i] = lerpf(sfy[i], r.face.y, 0.2)
		# light separation from the nearest soldier in the same cell
		var c := _cell(x, y)
		var j := ghead[c]
		var tries := 0
		var rad := 0.75 if r.kind() != "cav" else 1.3
		while j >= 0 and tries < 6:
			if j != i:
				var ox := x - sx[j]
				var oy := y - sy[j]
				var od := ox * ox + oy * oy
				if od < rad * rad and od > 0.0001:
					var odd := sqrt(od)
					var push := (rad - odd) * 0.35
					x += ox / odd * push
					y += oy / odd * push
			j = gnext[j]
			tries += 1
		if siege and not routing:
			var in_gate := gate_hp <= 0.0 and x > gate0 and x < gate1
			if r.side == 0 and y < wall_y + 1.0 and sy[i] >= wall_y + 1.0 and not in_gate:
				# at the foot of the wall: hit the gate or climb a ladder
				if x > gate0 - 2.0 and x < gate1 + 2.0 and gate_hp > 0.0 and r.kind() == "foot":
					if (tick + i) % 8 == 0:
						gate_hp -= (1.0 + float(r.u["dmg"]) * 0.15) * gate_mult
						satk[i] = tick
						if gate_hp <= 0.0:
							event.emit("gate", {})
					y = wall_y + 1.0
				elif r.kind() != "cav":
					sclimb[i] += 1
					if sclimb[i] >= climb_need:
						y = wall_y - 1.3
						sclimb[i] = 0
					else:
						y = wall_y + 1.0
				else:
					y = wall_y + 1.0
			elif r.side == 1 and y > wall_y - 0.8 and sy[i] <= wall_y - 0.8 and not in_gate:
				y = wall_y - 0.8
		sx[i] = x
		sy[i] = y
		if routing and (y > H + 4.0 or y < -4.0):
			sst[i] = 2
			r.alive -= 1
			if r.alive <= 0:
				r.mstate = Regiment.M.GONE

func _strike(i: int, foe: int, r: Regiment) -> void:
	var t := regs[sreg[foe]]
	var cd := 12 if r.kind() != "cav" else 14
	scd[i] = cd + rng.randi_range(0, 6)
	satk[i] = tick
	r.fight_t = 30
	t.fight_t = 30
	var p := 0.42 + (float(r.u["atk"]) + r.xp * 0.5 - float(t.u["def"]) - t.xp * 0.5) * 0.025
	# where am I relative to the enemy front?
	var rel := Vector2(sx[i] - t.pos.x, sy[i] - t.pos.y)
	var front := true
	var tf := t.form_fx()
	p -= float(tf["def"])
	if rel.length() > 0.5 and not tf["flank"]:
		var dd := rel.normalized().dot(t.face)
		var fl: float = float(mods[r.side].get("flank", 0.0)) if r.side < mods.size() else 0.0
		if dd < -0.3:
			p += 0.25 + fl
			t.rear_t = 20
			front = false
		elif dd < 0.3 and t.front_width() > 3.0:
			p += 0.12 + fl
			t.flank_t = 20
			front = false
	var chg := 0.0
	if r.charge_t > 0:
		chg = float(r.u["charge"]) * 0.01 * float(r.form_fx()["chg"])
		if r.kind() == "cav" and tf.has("anti_cav"):
			chg *= 0.5
		if t.kind() == "foot" and front:
			chg *= maxf(0.0, 1.0 - float(t.u["anti_cav"]) * 2.5) if r.kind() == "cav" else 1.0
		p += chg * 0.3
	if t.kind() == "cav":
		p += float(r.u["anti_cav"])
		if r.kind() == "foot" and float(r.u["anti_cav"]) > 0.2 and front:
			p += 0.05
	var dh := terrain.height(sx[i], sy[i]) - terrain.height(sx[foe], sy[foe])
	if dh > 0.8:
		p += 0.07
	elif dh < -0.8:
		p -= 0.07
	if r.mstate == Regiment.M.SHAKEN:
		p -= 0.1
	if t.mstate == Regiment.M.ROUTING:
		p += 0.3
	p -= r.fatigue * 0.0015
	if siege:
		if r.side == 1 and sy[i] > wall_y - 3.0 and sclimb[foe] > 0:
			p += 0.22
		elif r.side == 0 and sclimb[i] > 0:
			p -= 0.15
	p += float(mods[r.side].get("hit", 0.0)) if r.side < mods.size() else 0.0
	p = clampf(p, 0.05, 0.92)
	if rng.randf() < p:
		var dmg := float(r.u["dmg"]) * (1.0 + chg * 0.6) * rng.randf_range(0.7, 1.3) - float(t.u["armor"]) * 0.6
		if _killed(foe, maxf(1.0, dmg), i):
			r.kills += 1
			if r.captain:
				cap_kills[r.side] += 1
	# a strong charge throws enemies back
	if chg > 0.4:
		var push := Vector2(sx[foe] - sx[i], sy[foe] - sy[i]).normalized() * 0.6
		sx[foe] += push.x
		sy[foe] += push.y

func _hurt(i: int, dmg: float, by: int) -> void:
	_killed(i, dmg, by)

func _killed(i: int, dmg: float, _by: int) -> bool:
	if sst[i] != 0:
		return false
	hp[i] -= dmg
	if hp[i] > 0.0:
		return false
	sst[i] = 1
	sdie[i] = tick
	last_blood = tick
	var r := regs[sreg[i]]
	r.alive -= 1
	r.morale -= 34.0 / r.n0 * (1.0 + 0.6 * (1.0 - float(r.alive) / r.n0))
	if r.captain:
		var side := r.side
		captain_dead[side] = true
		r.mstate = Regiment.M.GONE
		event.emit("captain_down", {"side": side})
		for o in regs:
			if o.side == side and o.alive > 0:
				o.morale -= 18.0
			elif o.alive > 0:
				o.morale += 6.0
	elif r.alive <= 0:
		r.mstate = Regiment.M.GONE
	return true

# ---------------------------------------------------------------- end
func side_power(side: int) -> float:
	var p := 0.0
	for r in regs:
		if r.side == side and r.alive > 0 and r.mstate < Regiment.M.ROUTING:
			p += DB.power(r.type, r.alive) * (0.6 if r.mstate == Regiment.M.SHAKEN else 1.0)
	return p

func _check_end() -> void:
	var act := [0, 0]
	for r in regs:
		if r.is_active() and (not r.captain or arena):
			act[r.side] += 1
	var stall := tick > 1500 and tick - last_blood > 700
	if act[0] == 0 or act[1] == 0 or tick >= TIME_LIMIT or stall:
		phase = "over"
		if act[0] == 0 and act[1] == 0:
			winner = 1
		elif act[0] == 0:
			winner = 1
		elif act[1] == 0:
			winner = 0
		else:
			winner = 0 if side_power(0) / maxf(1.0, power0[0]) > side_power(1) / maxf(1.0, power0[1]) else 1
		event.emit("over", {"winner": winner})

## Losses in real men per army regiment: {side: {army_idx: men_lost}}, plus kills
func results() -> Dictionary:
	var out := {"winner": winner, "lost": [{}, {}], "kills": [0, 0], "captain_dead": captain_dead.duplicate(), "ticks": tick,
		"cap_kills": cap_kills[0], "cap_shots": cap_shots[0], "per_reg": []}
	if siege:
		out["siege"] = true
	for r in regs:
		if r.side == 0 and not r.captain:
			out["per_reg"].append([r.type, int(round(r.n0 * r.ratio)), int(round(r.alive * r.ratio)), int(round(r.kills * r.ratio)), r.ally])
	for r in regs:
		var dead := 0
		var fled := 0
		for i in r.members:
			if sst[i] == 1:
				dead += 1
			elif sst[i] == 2:
				fled += 1
		var lost := dead + (int(fled * 0.3) if r.side != winner else 0)
		var men_lost := int(round(lost * r.ratio))
		if not r.sources.is_empty():
			# share the losses among the army entries that formed this platoon
			var total := 0
			for sr in r.sources:
				total += int(sr[1])
			for sr in r.sources:
				out["lost"][r.side][int(sr[0])] = int(round(float(men_lost) * float(sr[1]) / maxf(1.0, float(total))))
		elif r.army_idx >= 0:
			out["lost"][r.side][r.army_idx] = men_lost
		out["kills"][r.side] += int(round(r.kills * r.ratio))
	return out

func run_to_end(max_ticks := TIME_LIMIT) -> void:
	start()
	while phase == "battle" and tick < max_ticks:
		_tick()
