class_name BattleSim
extends RefCounted
## Field battle and siege between two armies of platoons. Pure logic, fixed step (DT = 0.1 s),
## seeded: the same setup always plays out the same way. The view only reads it.
## Side 0 deploys at the bottom (high y) facing -y, side 1 at the top facing +y.
## In a siege `def_side` holds a wall across the field and `out` points from it to the besiegers.

const DT := 0.1
const W := 240.0
const H := 240.0
const CELL := 4.0
const TIME_LIMIT := 9000          # ticks (15 minutes)
const SIEGE_LIMIT := 15000
const CLIMB := 45                 # ticks on the ladders
const SEG_SIDE := 7               # wall stretches on each side of the gate
const ENGINE_KINDS := ["ram", "tower", "catapult", "trebuchet", "ballista"]

signal event(kind: String, data: Dictionary)

var rng := RandomNumberGenerator.new()
var terrain := BattleTerrain.new()
var tick := 0
var phase := "deploy"             # deploy | battle | over
var winner := -1
var regs: Array[Regiment] = []
var ai: Array = [null, null]      # AiGeneral per side (null = player)
var ally_ai: AiGeneral = null
var factions := ["player", "bandits"]
var captain_reg := [-1, -1]
var captain_dead := [false, false]
var power0 := [0.0, 0.0]
var last_blood := 0
var weather := "Sereno"
var mods: Array = [{}, {}]
var cry_cd := 0
var cap_kills := [0, 0]
var cap_shots := [0, 0]

# side 0 captain under direct control: the player moves him, strikes, blocks and dodges
var direct := false
var direct_dir := Vector2.ZERO
var direct_charge := 0
var stamina := 100.0
var blocking := false
var block_since := -99
var dodge_t := 0
var dodge_dir := Vector2.ZERO
var swing_t := 0                  # ticks to the impact of the blow in flight
var swing_heavy := false
var swing_cd := 0
var parries := 0

# sieges
var siege := false
var def_side := 1
var out := 1.0
var wall_y := 0.0
var gate0 := 0.0
var gate1 := 0.0
var gate_i := SEG_SIDE
var segs: Array = []              # [{x0, x1, hp, max, gate}]
var gate_open := false            # the defenders opened it for a sortie
var ladders: Array = []           # [{x, free}] raised against the wall
var ladders_left := 0
var oil := 0
var oil_cd := 0
var keep := Vector2.ZERO          # the square: who holds it takes the town
var keep_t := 0
var gate_mult := 1.0
var climb_need := CLIMB
var impacts: Array = []           # [tick, x, y, kind, number] for the view (stones, oil, smoke)
var impact_n := 0
var gate_hp: float:
	get:
		return float(segs[gate_i]["hp"]) if siege else 0.0
	set(v):
		if siege:
			segs[gate_i]["hp"] = v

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
var simp := PackedInt32Array()      # tick a rider last ran onto the spears
var sclimb := PackedInt32Array()
var gx := PackedFloat32Array()
var gy := PackedFloat32Array()

# grid
var gcols := 0
var grows := 0
var ghead := PackedInt32Array()
var gnext := PackedInt32Array()

# missiles in flight: [land_tick, reg, dmg, hit, x0, y0, x1, y1, t0, visible, kind, side, seg]
var shots: Array = []

## cfg: {seed, max_per_side, armies:[{regs:[{type,men,xp}], captain, faction, ai (-1 player),
## doctrine, allies}], biome, clima (Mappa.biome), weather, mods, siege (town id), walls 0..3, def_side, engines
## {ladders, ram, tower, catapult, trebuchet, ballista}, def_engines {ballista, catapult, oil},
## wall_damage {segment: share}}
func setup(cfg: Dictionary) -> void:
	rng.seed = int(cfg.get("seed", 1))
	terrain.generate(int(cfg.get("seed", 1)), W, H, str(cfg.get("biome", "green")), int(cfg.get("clima", 0)))
	gcols = int(ceil(W / CELL)) + 2
	grows = int(ceil(H / CELL)) + 2
	ghead.resize(gcols * grows)
	var maxps := int(cfg.get("max_per_side", 400))
	weather = str(cfg.get("weather", "Sereno"))
	mods = (cfg.get("mods", [{}, {}]) as Array).duplicate(true)
	while mods.size() < 2:
		mods.append({})
	# a good general is also obeyed better: his men stand longer and strike truer
	for side in 2:
		var lv := int(cfg["armies"][side].get("ai", -1))
		if lv >= 0:
			var m: Dictionary = mods[side]
			m["morale"] = float(m.get("morale", 0.0)) + AiGeneral.NERVE[clampi(lv, 0, 3)]
			m["hit"] = float(m.get("hit", 0.0)) + AiGeneral.EDGE[clampi(lv, 0, 3)]
	siege = cfg.has("siege")
	if siege:
		_setup_walls(cfg)
		# the ground before the walls was cleared long ago
		terrain.clear_band(minf(wall_y - out * 12.0, wall_y + out * 62.0), maxf(wall_y - out * 12.0, wall_y + out * 62.0))
	var armies: Array = cfg["armies"]
	for side in 2:
		var a: Dictionary = armies[side]
		factions[side] = str(a.get("faction", "bandits"))
		var total := 0
		for r in a["regs"]:
			total += int(r["men"])
		var ratio := maxf(1.0, float(total) / maxf(20.0, maxps))
		_muster(side, a["regs"], ratio, int(a.get("block_figs", 80)), false)
		if a.get("captain", false):
			var guard_id := -1
			if a.get("guard", true):
				guard_id = _add_reg(side, "guard", int(a.get("guard_men", 4)), 1.0, -2, 2).id
			var cap := _add_reg(side, "captain", 1, 1.0, -1, 3)
			cap.captain = true
			cap.guard_of = guard_id
			captain_reg[side] = cap.id
		_muster(side, a.get("allies", []), ratio, 60, true)
		if siege:
			var eng: Dictionary = cfg.get("engines", {}) if side != def_side else cfg.get("def_engines", {})
			_add_engines(side, eng)
		var lvl := int(a.get("ai", -1))
		if lvl >= 0:
			ai[side] = AiGeneral.new(self, side, lvl, str(a.get("doctrine", "")))
	gnext.resize(n)
	sclimb.resize(n)
	var has_allies := false
	for r in regs:
		if r.side == 0 and r.ally:
			has_allies = true
	if has_allies and ai[0] == null:
		ally_ai = AiGeneral.new(self, 0, 2, "martello")
		ally_ai.only_allies = true
	gx.resize(n)
	gy.resize(n)
	for side in 2:
		auto_deploy(side)
		power0[side] = side_power(side)

func _setup_walls(cfg: Dictionary) -> void:
	def_side = int(cfg.get("def_side", 1))
	out = 1.0 if def_side == 1 else -1.0
	wall_y = H * 0.42 if def_side == 1 else H * 0.58
	gate0 = W * 0.5 - 7.0
	gate1 = W * 0.5 + 7.0
	keep = Vector2(W * 0.5, wall_y - out * 52.0)
	var lv := clampi(int(cfg.get("walls", 1)), 0, 3)
	var stretch := gate0 / SEG_SIDE
	var dmg: Dictionary = cfg.get("wall_damage", {})
	segs.clear()
	for k in SEG_SIDE * 2 + 1:
		var x0 := k * stretch if k <= SEG_SIDE else gate1 + (k - SEG_SIDE - 1) * stretch
		var x1 := gate0 + 0.0 if k == SEG_SIDE - 1 else x0 + stretch
		var full := 1100.0 + 600.0 * lv
		if k == SEG_SIDE:
			x0 = gate0
			x1 = gate1
			full = 520.0 + 240.0 * lv
		var share := clampf(float(dmg.get(k, dmg.get(str(k), 0.0))), 0.0, 1.0)
		segs.append({"x0": x0, "x1": x1, "hp": full * (1.0 - share), "max": full, "gate": k == SEG_SIDE})
	var sfx_: Dictionary = cfg.get("siege_fx", {})
	var eng: Dictionary = cfg.get("engines", {})
	gate_mult = float(sfx_.get("gate", 1.0))
	climb_need = int(CLIMB / maxf(0.5, float(sfx_.get("climb", 1.0))))
	ladders_left = 3 + 3 * int(eng.get("ladders", 0))
	oil = int(cfg.get("def_engines", {}).get("oil", 1 + lv))

func _add_engines(side: int, eng: Dictionary) -> void:
	for kind in ENGINE_KINDS:
		for k in clampi(int(eng.get(kind, 0)), 0, 3):
			var u := DB.unit(kind)
			var r := _add_reg(side, kind, int(u["men"]), 1.0, -3, 1)
			r.machine = kind
			r.mmax = float(u["mhp"])
			r.mhp = r.mmax
			r.width = r.default_width()

## an army list becomes platoons: one for each kind of soldier; a handful too small to stand
## alone joins the closest platoon of the same arm, a crowd splits in two
func _muster(side: int, list: Array, ratio: float, max_figs: int, ally: bool) -> void:
	var order: Array = []
	var stacks := {}
	var idx := 0
	for r in list:
		var t := str(r["type"])
		var men := int(r["men"])
		if men > 0:
			if not stacks.has(t):
				stacks[t] = {"men": 0, "xpw": 0.0, "src": [], "mix": {}}
				order.append(t)
			var g: Dictionary = stacks[t]
			g["men"] = int(g["men"]) + men
			g["xpw"] = float(g["xpw"]) + float(r.get("xp", 0)) * men
			g["src"].append([idx, men])
			g["mix"][t] = int(g["mix"].get(t, 0)) + men
		idx += 1
	# the small bands
	for t in order.duplicate():
		var g: Dictionary = stacks[t]
		if float(g["men"]) / ratio >= 2.5:
			continue
		var host := ""
		for o in order:
			if o != t and DB.unit(o)["kind"] == DB.unit(t)["kind"] and (host == "" or int(stacks[o]["men"]) > int(stacks[host]["men"])):
				host = o
		if host == "":
			continue
		var hg: Dictionary = stacks[host]
		hg["men"] = int(hg["men"]) + int(g["men"])
		hg["xpw"] = float(hg["xpw"]) + float(g["xpw"])
		hg["src"].append_array(g["src"])
		for m in g["mix"]:
			hg["mix"][m] = int(hg["mix"].get(m, 0)) + int(g["mix"][m])
		order.erase(t)
		stacks.erase(t)
	var k := 0
	for t in order:
		var g: Dictionary = stacks[t]
		var men := int(g["men"])
		var parts := maxi(1, int(ceil(men / ratio / float(maxi(8, max_figs)))))
		var main := ""
		for m in g["mix"]:
			if main == "" or int(g["mix"][m]) > int(g["mix"][main]):
				main = m
		var xp := int(round(float(g["xpw"]) / maxf(1.0, float(men))))
		var queue: Array = g["src"].duplicate(true)
		var left := men
		for p in parts:
			var take := int(ceil(float(left) / float(parts - p)))
			left -= take
			var srcs: Array = []
			var need := take
			while need > 0 and not queue.is_empty():
				var got := mini(need, int(queue[0][1]))
				srcs.append([int(queue[0][0]), got])
				queue[0][1] = int(queue[0][1]) - got
				need -= got
				if int(queue[0][1]) <= 0:
					queue.pop_front()
			var reg := _add_reg(side, main, take, ratio, -1 if ally else -10 - k, 1 if ally else xp, g["mix"])
			reg.ally = ally
			if not ally:
				reg.sources = srcs
			k += 1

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
		# a captain still nursing a wound does not take the field whole
		r.u["hp"] = float(r.u["hp"]) * float(md.get("cap_hurt", 1.0))
	if r.u["kind"] == "cav" and type != "captain" and (float(md.get("cav_def", 0.0)) > 0.0 or float(md.get("cav_speed", 0.0)) > 0.0):
		r.u = r.u.duplicate()
		r.u["def"] = float(r.u["def"]) + float(md.get("cav_def", 0.0))
		r.u["armor"] = float(r.u["armor"]) + float(md.get("cav_def", 0.0))
		r.u["spd"] = float(r.u["spd"]) * (1.0 + float(md.get("cav_speed", 0.0)))
	if r.u["kind"] == "cav" and type != "captain":
		xp += int(md.get("cav_xp", 0))
	if r.u["kind"] == "cav" and type != "captain" and float(md.get("charge", 1.0)) != 1.0:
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
	r.power = str(r.u.get("ab", ""))
	r.skirm = bool(r.u.get("skirm", false))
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
		simp.append(-999)
		r.members.append(i)
	regs.append(r)
	return r

## a block of several types: every number is the average weighted by the men; the look, the
## kind and the ability come from the largest share
static func mixed_unit(mix: Dictionary) -> Dictionary:
	var tot := 0
	var main := ""
	for t in mix:
		tot += int(mix[t])
		if main == "" or int(mix[t]) > int(mix[main]):
			main = t
	var out_: Dictionary = DB.unit(main).duplicate()
	for k in out_:
		if out_[k] is String or out_[k] is bool:
			continue
		var v := 0.0
		var w := 0
		for t in mix:
			var ut := DB.unit(t)
			if ut.has(k):
				v += float(ut[k]) * int(mix[t])
				w += int(mix[t])
		if w > 0:
			out_[k] = v / float(w)
	if out_.has("ammo"):
		out_["ammo"] = int(round(float(out_["ammo"])))
	if out_.has("reload"):
		out_["reload"] = int(round(float(out_["reload"])))
	return out_

# ---------------------------------------------------------------- walls
## is this point inside the town?
func inside(y: float) -> bool:
	return siege and (y - wall_y) * out < 0.0

func seg_at(x: float) -> int:
	for k in segs.size():
		if x < float(segs[k]["x1"]):
			return k
	return segs.size() - 1

func passable_at(x: float) -> bool:
	var k := seg_at(x)
	return float(segs[k]["hp"]) <= 0.0 or (k == gate_i and gate_open)

## the x of every way in: a broken stretch, the fallen or opened gate, a docked tower
func openings(towers := true) -> Array:
	var a: Array = []
	for k in segs.size():
		if float(segs[k]["hp"]) <= 0.0 or (k == gate_i and gate_open):
			a.append((float(segs[k]["x0"]) + float(segs[k]["x1"])) * 0.5)
	if towers:
		for r in regs:
			if r.docked and r.mhp > 0.0:
				a.append(r.pos.x)
	return a

func _tower_near(x: float, rad: float) -> float:
	for r in regs:
		if r.docked and r.mhp > 0.0 and absf(r.pos.x - x) < rad:
			return r.pos.x
	return -1.0

## the ladder a man at x runs to; the first men of a stretch raise a new one
func _ladder_for(x: float) -> int:
	var best := -1
	var bd := 14.0
	for k in ladders.size():
		var d := absf(float(ladders[k]["x"]) - x)
		if d < bd:
			bd = d
			best = k
	if best < 0 and ladders_left > 0 and not (x > gate0 - 6.0 and x < gate1 + 6.0):
		ladders_left -= 1
		ladders.append({"x": clampf(x, 4.0, W - 4.0), "free": tick + 20})
		best = ladders.size() - 1
		event.emit("ladder", {"x": x})
	return best

func _hit_seg(k: int, dmg: float) -> void:
	if float(segs[k]["hp"]) <= 0.0:
		return
	segs[k]["hp"] = float(segs[k]["hp"]) - dmg
	last_blood = tick
	if float(segs[k]["hp"]) > 0.0:
		return
	segs[k]["hp"] = 0.0
	# who stood on it falls with it
	for i in n:
		if sst[i] == 0 and sx[i] >= float(segs[k]["x0"]) and sx[i] <= float(segs[k]["x1"]) and absf(sy[i] - wall_y + out * 1.5) < 2.0:
			_killed(i, rng.randf_range(4.0, 16.0), -1)
	if k == gate_i:
		event.emit("gate", {})
	else:
		event.emit("breach", {"seg": k, "x": (float(segs[k]["x0"]) + float(segs[k]["x1"])) * 0.5})

## the defenders open or bar their gate (a sortie)
func open_gate(on: bool) -> void:
	if siege and gate_hp > 0.0:
		gate_open = on
		event.emit("sortie", {"open": on})

## boiling oil and stones from the gatehouse on whoever is hammering at it
func pour_oil() -> bool:
	if not siege or oil <= 0 or oil_cd > 0 or phase != "battle" or gate_hp <= 0.0:
		return false
	oil -= 1
	oil_cd = 220
	var c := Vector2(W * 0.5, wall_y + out * 3.5)
	for i in n:
		if sst[i] == 0 and regs[sreg[i]].side != def_side and Vector2(sx[i], sy[i]).distance_to(c) < 8.0:
			if _killed(i, rng.randf_range(5.0, 14.0), -1):
				pass
			regs[sreg[i]].morale -= 0.6
	for r in regs:
		if r.machine != "" and r.side != def_side and r.mhp > 0.0 and r.pos.distance_to(c) < 10.0:
			_hit_engine(r, 220.0)
	_impact(c.x, c.y, "oil")
	event.emit("oil", {})
	return true

## something worth seeing happened here (the view reads these; they change nothing)
func _impact(x: float, y: float, kind: String) -> void:
	impact_n += 1
	impacts.append([tick, x, y, kind, impact_n])
	if impacts.size() > 120:
		impacts = impacts.slice(impacts.size() - 80)

func _hit_engine(r: Regiment, dmg: float) -> void:
	if r.mhp <= 0.0:
		return
	r.mhp -= dmg
	if r.mhp > 0.0:
		return
	r.mhp = 0.0
	r.docked = false
	_impact(r.pos.x, r.pos.y, "wreck")
	event.emit("engine_lost", {"reg": r.id, "side": r.side, "machine": r.machine})
	# the crew picks up what it can and fights on
	r.u = DB.unit("recruit")
	r.ammo = 0
	r.order = "hold"
	r.tpos = r.pos

# ---------------------------------------------------------------- deployment
func deploy_zone(side: int) -> Rect2:
	if siege and side == def_side:
		return Rect2(12, wall_y - 46, W - 24, 45) if out > 0.0 else Rect2(12, wall_y + 1, W - 24, 45)
	if side == 0:
		return Rect2(12, H - 75, W - 24, 62)
	return Rect2(12, 13, W - 24, 62)

func auto_deploy(side: int) -> void:
	var z := deploy_zone(side)
	var fwd := Vector2(0, -1) if side == 0 else Vector2(0, 1)
	var front_y := z.position.y + z.size.y - 22.0 if side == 0 else z.position.y + 22.0
	var inf: Array = []
	var arc: Array = []
	var cav: Array = []
	var eng: Array = []
	for r in regs:
		if r.side != side or r.captain or r.type == "guard":
			continue
		if r.machine != "":
			eng.append(r)
			continue
		match r.kind():
			"archer": arc.append(r)
			"cav": cav.append(r)
			_: inf.append(r)
	var cx := W * 0.5
	if siege and side == def_side:
		_deploy_defenders(inf, arc, cav, eng, fwd)
		return
	var half := _row(inf, cx, front_y, fwd, z.size.x - 70.0)
	_row(arc, cx, front_y + fwd.y * 9.0, fwd, z.size.x - 40.0)
	var left := cx - half - 8.0
	var right := cx + half + 8.0
	var k := 0
	for r in cav:
		if k % 2 == 0:
			_place(r, Vector2(left - r.front_width() * 0.5, front_y), fwd)
			left -= r.front_width() + 4.0
		else:
			_place(r, Vector2(right + r.front_width() * 0.5, front_y), fwd)
			right += r.front_width() + 4.0
		k += 1
	# the machines: rams and towers ahead of the gate, the throwers behind the line
	var towers := 0
	var throwers := 0
	for r in eng:
		if r.machine == "ram":
			_place(r, Vector2(cx, front_y + fwd.y * 20.0), fwd)
		elif r.machine == "tower":
			_place(r, Vector2(cx + (-1.0 if towers % 2 == 0 else 1.0) * (34.0 + towers * 8.0), front_y + fwd.y * 18.0), fwd)
			towers += 1
		else:
			var off := (-1.0 if throwers % 2 == 0 else 1.0) * (14.0 + int(throwers / 2.0) * 18.0)
			_place(r, Vector2(cx + off, front_y - fwd.y * 12.0), fwd)
			throwers += 1
	for r in regs:
		if r.side == side and r.type == "guard":
			_place(r, Vector2(cx, front_y - fwd.y * 20.0), fwd)
	if captain_reg[side] >= 0:
		_place(regs[captain_reg[side]], Vector2(cx, front_y - fwd.y * 26.0), fwd)

## a line of platoons centred on x; when it does not fit it makes a second line. Returns half width.
func _row(list: Array, cx: float, y: float, fwd: Vector2, room: float) -> float:
	var rows: Array = [[]]
	var w := 0.0
	for r in list:
		if w + r.front_width() + 4.0 > room and not rows[-1].is_empty():
			rows.append([])
			w = 0.0
		rows[-1].append(r)
		w += r.front_width() + 4.0
	var widest := 0.0
	for ri in rows.size():
		var lw := 0.0
		for r in rows[ri]:
			lw += r.front_width() + 4.0
		widest = maxf(widest, lw * 0.5)
		var x := cx - lw * 0.5
		for r in rows[ri]:
			_place(r, Vector2(x + r.front_width() * 0.5, y - fwd.y * ri * 10.0), fwd)
			x += r.front_width() + 4.0
	return widest

func _deploy_defenders(inf: Array, arc: Array, cav: Array, eng: Array, fwd: Vector2) -> void:
	var walk := wall_y - out * 1.3
	var spots := [-42.0, 42.0, -76.0, 76.0, -20.0, 20.0, -100.0, 100.0]
	var k := 0
	for r in arc:
		r.width = clampi(r.alive, 4, 22)
		_place(r, Vector2(W * 0.5 + spots[k % spots.size()], walk), fwd)
		k += 1
	_row(inf, W * 0.5, wall_y - out * 9.0, fwd, W - 90.0)
	k = 0
	for r in cav:
		_place(r, Vector2(W * 0.5 + (-1.0 if k % 2 == 0 else 1.0) * 16.0, wall_y - out * 28.0), fwd)
		k += 1
	k = 0
	for r in eng:
		var off := (-1.0 if k % 2 == 0 else 1.0) * (30.0 + int(k / 2.0) * 28.0)
		_place(r, Vector2(W * 0.5 + off, walk if r.machine == "ballista" else wall_y - out * 34.0), fwd)
		k += 1
	for r in regs:
		if r.side == def_side and r.type == "guard":
			_place(r, Vector2(W * 0.5, wall_y - out * 22.0), fwd)
	if captain_reg[def_side] >= 0:
		_place(regs[captain_reg[def_side]], Vector2(W * 0.5, wall_y - out * 30.0), fwd)

func _place(r: Regiment, p: Vector2, f: Vector2) -> void:
	var z := deploy_zone(r.side)
	var hw := minf(r.front_width() * 0.5, z.size.x * 0.5)
	p.x = clampf(p.x, z.position.x + hw, z.end.x - hw)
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
		event.emit("start", {})

# ---------------------------------------------------------------- orders (player)
func order_move(ri: int, p: Vector2, f: Vector2, run := false, width := -1) -> void:
	var r := regs[ri]
	if not r.is_active():
		return
	if phase == "deploy":
		deploy_move(ri, p, f, width)
		return
	if (r.machine == "trebuchet" and r.mhp > 0.0) or r.docked:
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
	if r.machine in ["catapult", "trebuchet", "ballista"]:
		r.aim = {"reg": ti}
		return
	r.order = "attack"
	r.target = ti
	r.run = run

## a throwing machine batters a stretch of wall
func order_bombard(ri: int, seg: int) -> void:
	var r := regs[ri]
	if siege and r.is_active() and r.machine in ["catapult", "trebuchet", "ballista"]:
		r.aim = {"seg": clampi(seg, 0, segs.size() - 1)}

## call the platoon's ability (shield wall, set pikes, volley...)
func use_ability(ri: int) -> bool:
	var r := regs[ri]
	if phase != "battle" or not r.can_use() or r.machine != "":
		return false
	var ab: Dictionary = DB.ABILITIES[r.power]
	r.cd = int(ab["cd"])
	match r.power:
		"skirmish":
			r.skirm = not r.skirm
		"rally":
			r.morale = minf(r.morale + 24.0, float(r.u["morale"]) + 25.0)
			r.fatigue = maxf(0.0, r.fatigue - 30.0)
			if r.mstate == Regiment.M.ROUTING and r.alive > r.n0 * 0.2:
				r.mstate = Regiment.M.SHAKEN
				r.order = "hold"
				r.tpos = r.pos
		_:
			r.boost = r.power
			r.boost_t = int(ab["dur"])
			if r.power == "rush" or r.power == "lance":
				r.run = true
				r.fatigue = maxf(0.0, r.fatigue - 10.0)
			elif r.power == "salvo":
				r.reload = 0
	event.emit("ability", {"reg": r.id, "ab": r.power, "side": r.side})
	return true

# ---- the captain's own blows
func direct_attack(heavy := false) -> bool:
	var ci: int = captain_reg[0]
	var cost := 30.0 if heavy else 11.0
	if not direct or ci < 0 or captain_dead[0] or swing_t > 0 or swing_cd > 0 or stamina < cost or phase != "battle":
		return false
	stamina -= cost
	blocking = false
	swing_heavy = heavy
	swing_t = 7 if heavy else 2
	swing_cd = 14 if heavy else 6
	satk[regs[ci].members[0]] = tick
	event.emit("swing", {"heavy": heavy})
	return true

func direct_block(on: bool) -> void:
	if on and not blocking:
		block_since = tick
	blocking = on and direct

func direct_dodge() -> bool:
	var ci: int = captain_reg[0]
	if not direct or ci < 0 or captain_dead[0] or dodge_t > 0 or stamina < 24.0 or phase != "battle":
		return false
	stamina -= 24.0
	var i := regs[ci].members[0]
	dodge_dir = direct_dir.normalized() if direct_dir.length() > 0.2 else -Vector2(sfx[i], sfy[i])
	dodge_t = 5
	blocking = false
	return true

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
	if oil_cd > 0:
		oil_cd -= 1
	_build_grid()
	# nobody always moves first: who thinks and who steps first changes at every turn
	var flip := (tick / 10) % 2 == 1
	for q in 2:
		var side := 1 - q if flip else q
		if ai[side] != null and tick % ai[side].pace() == 0:
			ai[side].think()
	if ally_ai != null and tick % 10 == 3:
		ally_ai.think()
	for q in regs.size():
		_update_reg(regs[regs.size() - 1 - q] if tick % 2 == 0 else regs[q])
	if direct:
		_captain_actions()
	if siege:
		_engines()
		_siege_tick()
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
func _nearest_enemy(x: float, y: float, side: int, radius: float, skip := -1) -> int:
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
				if i != skip and sst[i] == 0 and regs[sreg[i]].side != side:
					var dx := sx[i] - x
					var dy := sy[i] - y
					var d := dx * dx + dy * dy
					# equal distances are settled by position, never by who is listed first
					if d < bd or (d == bd and best >= 0 and sx[i] < sx[best]):
						bd = d
						best = i
				i = gnext[i]
	return best

func _speed(r: Regiment) -> float:
	var s := float(r.u["spd"]) * (1.6 if r.run else 1.0) * float(r.form_fx()["spd"])
	if r.machine != "" and r.mhp > 0.0:
		if r.docked:
			return 0.0
		return float(r.u["spd"]) * clampf(float(r.alive) / r.n0, 0.3, 1.0)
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
	if r.cd > 0: r.cd -= 1
	if r.shocked > 0: r.shocked -= 1
	if r.boost_t > 0:
		r.boost_t -= 1
		if r.boost_t == 0:
			r.boost = ""
	# ---- morale
	var base := float(r.u["morale"]) + r.xp * 4
	var aura := _aura(r)
	if r.fight_t <= 0 and r.flank_t <= 0:
		r.morale = minf(base, r.morale + 0.12 + aura * 0.01)
	# veterans keep their heads when taken from the side
	var nerve := clampf(1.4 - base / 100.0, 0.4, 1.1)
	if r.flank_t > 0:
		r.morale -= 0.08 * nerve
	if r.rear_t > 0:
		r.morale -= 0.17 * nerve
	var eff := r.morale + aura - r.fatigue * 0.12
	if siege and r.side == def_side:
		eff += 8.0                  # nowhere to run: the walls hold them together
	var lost := 1.0 - float(r.alive) / r.n0
	if r.captain:
		eff = 100.0
	if r.mstate != Regiment.M.ROUTING:
		# a crew under its own roof does not run while the machine stands, unless hands reach it
		var sheltered := r.machine != "" and r.mhp > 0.0 and r.alive >= 3 and r.fight_t <= 0
		if (eff < 10.0 or lost > 0.85) and not sheltered:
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
	# standing still with long weapons: the points come down
	if float(r.u.get("anti_cav", 0.0)) >= 0.25 and r.mstate == Regiment.M.OK and (r.boost == "brace" or (r.pos.distance_to(r.tpos) < 1.5 and not r.run)):
		r.braced = mini(99, r.braced + (5 if r.boost == "brace" else 1))
	else:
		r.braced = maxi(0, r.braced - 4)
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
	var shooter := r.is_ranged() and r.ammo > 0 and (r.skirm or r.kind() == "archer")
	var kiting := false
	if r.skirm and r.is_ranged() and r.ammo > 0 and r.order != "follow" and not r.captain:
		kiting = _kite(r)
	if r.order == "attack" and not kiting:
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
			if shooter and d < float(r.u.get("rng", 0)) * 0.9:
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
					_shock(r, t, dir)
					event.emit("charge", {"reg": r.id})
	elif r.order == "hold":
		r.engaged = r.fight_t > 0 and not shooter
		# struck from the side or behind, a platoon standing still turns to meet it
		if (r.flank_t > 0 or r.rear_t > 0) and (tick + r.id) % 15 == 0 and r.braced < 20 and r.boost != "wall":
			var e := _enemy_close(r, 16.0)
			if e >= 0 and not _enemy_ahead(r):
				r.tface = (regs[e].pos - r.pos).normalized()
	var goal := r.tpos
	if siege:
		goal = _way_in(r, goal)
	var stp := _speed(r) * DT
	if r.pos.distance_to(goal) > 0.3:
		var dir2 := (goal - r.pos).normalized()
		r.pos = r.pos.move_toward(goal, stp)
		if r.order == "move" and r.pos.distance_to(goal) > 6.0:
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

## skirmishers give ground before foot and horse, and turn to shoot again
func _kite(r: Regiment) -> bool:
	var keep_d := maxf(16.0, float(r.u["rng"]) * 0.28)
	var worst: Regiment = null
	var wd := keep_d
	for o in regs:
		if o.side != r.side and o.is_active() and o.machine == "" and (o.kind() != "archer" or o.ammo <= 0):
			var d := o.pos.distance_to(r.pos)
			if d < wd:
				wd = d
				worst = o
	if worst == null:
		return false
	var away := (r.pos - worst.pos).normalized()
	var want := r.pos + away * 14.0
	if want.x < 8.0 or want.x > W - 8.0 or want.y < 8.0 or want.y > H - 8.0:
		var side_step := Vector2(-away.y, away.x)
		if side_step.dot(Vector2(W * 0.5, H * 0.5) - r.pos) < 0.0:
			side_step = -side_step
		want = r.pos + side_step * 16.0
	r.tpos = Vector2(clampf(want.x, 6.0, W - 6.0), clampf(want.y, 6.0, H - 6.0))
	r.tface = -away
	r.run = true
	return true

func _enemy_ahead(r: Regiment) -> bool:
	for o in regs:
		if o.side != r.side and o.is_active():
			var rel := o.pos - r.pos
			if rel.length() < 12.0 and rel.normalized().dot(r.face) > 0.35:
				return true
	return false

## the crash of a charge: worse from the side, nothing against a hedge of points
func _shock(r: Regiment, t: Regiment, dir: Vector2) -> void:
	if t.shocked > 0:
		return
	var chg := float(r.u["charge"]) * float(r.form_fx()["chg"])
	if chg < 20.0:
		return
	var from_front := (-dir).dot(t.face) > 0.4
	if from_front and (t.braced >= 20 or t.boost == "wall" or t.boost == "brace"):
		return
	t.shocked = 80
	t.morale -= chg * 0.07 * (1.0 if from_front else 1.9)

## besiegers going in head for a breach, the gate or a tower; defenders going out use the gate
func _way_in(r: Regiment, goal: Vector2) -> Vector2:
	if r.side == def_side:
		if gate_open and not inside(goal.y) and inside(r.pos.y):
			var door := Vector2(W * 0.5, wall_y - out * 2.0)
			if r.pos.distance_to(door) > 5.0:
				return door
		elif gate_open and inside(goal.y) and not inside(r.pos.y):
			var back := Vector2(W * 0.5, wall_y + out * 2.0)
			if r.pos.distance_to(back) > 5.0:
				return back
		return goal
	if not inside(goal.y) or inside(r.pos.y) or r.machine != "":
		return goal
	var ways := openings(r.kind() != "cav")
	if ways.is_empty():
		if r.kind() == "cav":
			return Vector2(goal.x, wall_y + out * 8.0)
		return goal
	var best := float(ways[0])
	var bd := 1e9
	for x in ways:
		var d := absf(float(x) - r.pos.x) + absf(float(x) - goal.x) * 0.5
		if d < bd:
			bd = d
			best = float(x)
	var wp := Vector2(best, wall_y + out * 3.0)
	if absf(r.pos.x - best) > 4.0 or (r.pos.y - wp.y) * out > 3.0:
		return wp
	return Vector2(best, wall_y - out * 10.0)

func _aura(r: Regiment) -> float:
	var ci: int = captain_reg[r.side]
	if ci < 0 or captain_dead[r.side]:
		return 0.0
	var c := regs[ci]
	var i := c.members[0]
	var d := Vector2(sx[i], sy[i]).distance_to(r.pos)
	return 10.0 if d < 40.0 else 0.0

func _enemy_close(r: Regiment, rad: float) -> int:
	var best := -1
	var bd := rad
	for o in regs:
		if o.side != r.side and o.is_active():
			var d := o.pos.distance_to(r.pos)
			if d < bd:
				bd = d
				best = o.id
	return best

func _rout(r: Regiment) -> void:
	r.mstate = Regiment.M.ROUTING
	r.engaged = false
	r.order = "hold"
	r.target = -1
	r.rally_cd = 120
	r.boost = ""
	event.emit("rout", {"reg": r.id, "side": r.side})
	var weight := clampf(r.n0 / 18.0, 0.35, 1.2)
	for o in regs:
		if o != r and o.side == r.side and o.alive > 0 and o.pos.distance_to(r.pos) < 35.0:
			o.morale -= 6.0 * weight
		elif o.side != r.side and o.alive > 0:
			o.morale += 2.5 * weight

# ---------------------------------------------------------------- the captain's own blows
func _captain_actions() -> void:
	var ci: int = captain_reg[0]
	if ci < 0 or captain_dead[0]:
		return
	if swing_cd > 0:
		swing_cd -= 1
	stamina = minf(100.0, stamina + (0.35 if blocking else 0.8))
	if blocking:
		stamina = maxf(0.0, stamina - 0.55)
		if stamina <= 0.0:
			blocking = false
	if swing_t > 0:
		swing_t -= 1
		if swing_t == 0:
			_land_swing(ci)

func _land_swing(ci: int) -> void:
	var r := regs[ci]
	var i := r.members[0]
	var p := Vector2(sx[i], sy[i])
	var f := Vector2(sfx[i], sfy[i]).normalized()
	var reach := float(r.u["reach"]) + (1.6 if swing_heavy else 1.2)
	var found: Array = []
	for j in n:
		if sst[j] != 0 or regs[sreg[j]].side == 0:
			continue
		var rel := Vector2(sx[j], sy[j]) - p
		var d := rel.length()
		if d <= reach and (d < 0.8 or rel.normalized().dot(f) > (0.0 if swing_heavy else 0.3)):
			found.append([d, j])
	found.sort_custom(func(a, b): return a[0] < b[0])
	var hits := 0
	for e in found.slice(0, 4 if swing_heavy else 2):
		var j: int = e[1]
		var t := regs[sreg[j]]
		var dmg := float(r.u["dmg"]) * (2.4 if swing_heavy else 1.1) * rng.randf_range(0.8, 1.25) - float(t.u["armor"]) * (1.0 - float(r.u.get("ap", 0.0))) * (0.3 if swing_heavy else 0.55)
		hits += 1
		if _killed(j, maxf(1.0, dmg), i):
			r.kills += 1
			cap_kills[0] += 1
		else:
			scd[j] += 18 if swing_heavy else 6
			if swing_heavy:
				var push := (Vector2(sx[j], sy[j]) - p).normalized() * 1.3
				sx[j] += push.x
				sy[j] += push.y
		t.morale -= 1.2 if swing_heavy else 0.4
		r.fight_t = 30
		t.fight_t = 30
	event.emit("swing_hit", {"hits": hits, "heavy": swing_heavy})

# ---------------------------------------------------------------- missiles
func _fire() -> void:
	for q in regs.size():
		var r: Regiment = regs[regs.size() - 1 - q] if tick % 2 == 0 else regs[q]
		var cap_bow := r.captain and r.u.has("rng")
		if (not r.is_ranged() and not cap_bow) or not r.is_active() or r.ammo <= 0 or r.reload > 0:
			continue
		if _enemy_close(r, 5.0 if (cap_bow or r.skirm) else 9.0) >= 0:
			continue
		var on_wall := siege and r.side == def_side and absf(r.pos.y - wall_y) < 4.0
		var rng_m := float(r.u["rng"]) * (0.65 if weather == "Nebbia" else 1.0) * (1.15 if on_wall else 1.0)
		var t: Regiment = null
		if r.order == "attack" and r.target >= 0 and regs[r.target].is_active():
			t = regs[r.target]
			if t.pos.distance_to(r.pos) > rng_m:
				t = null
		if t == null and r.fire_at_will and (r.order != "move" or cap_bow or r.skirm):
			var bd := rng_m
			for o in regs:
				if o.side != r.side and o.alive > 0 and o.mstate != Regiment.M.GONE:
					var d := o.pos.distance_to(r.pos)
					if d < bd and not _friends_near(o, r.side):
						bd = d
						t = o
		if t == null:
			continue
		if not r.skirm:
			r.tface = (t.pos - r.pos).normalized()
		var d := t.pos.distance_to(r.pos)
		var aimed := r.boost == "aim"
		var salvo := r.boost == "salvo"
		var shot: String = r.u.get("shot", "")
		var gun: bool = r.u["mesh"] in ["handgun", "aurato"] or shot == "ball"
		var pierce := float(r.u.get("pierce", 0)) + (4.0 if aimed else 0.0)
		var dens := 0.55 + 0.45 * float(t.alive) / t.n0
		var cover := 0.55 if terrain.is_forest(t.pos.x, t.pos.y) else 1.0
		if siege and t.side == def_side and absf(t.pos.y - wall_y) < 4.0:
			cover *= 0.45
		if t.u.has("cover") and (r.pos - t.pos).normalized().dot(t.face) > 0.3:
			cover *= float(t.u["cover"])
		if (t.machine == "ram" or t.machine == "tower") and t.mhp > 0.0:
			cover *= 0.1
		var spread := (0.65 if t.loose else 1.0) * float(t.form_fx()["miss"])
		var armor := maxf(0.0, float(t.u["armor"]) - pierce)
		var wmul := 1.0
		if weather == "Pioggia":
			wmul = 0.55 if gun else 0.75
		elif weather == "Neve":
			wmul = 0.85
		var p := 0.24 * wmul * float(mods[r.side].get("ranged", 1.0)) * dens * cover * spread * (1.0 - d / rng_m * 0.45) * (1.0 - armor * 0.06)
		if terrain.height(r.pos.x, r.pos.y) > terrain.height(t.pos.x, t.pos.y) + 1.5 or on_wall:
			p *= 1.15
		if aimed:
			p *= 1.6
		elif salvo:
			p *= 1.5
		if cap_bow:
			cap_shots[r.side] += 1
			p = minf(0.9, p * 2.2)
		var kind := "arrow"
		if gun:
			kind = "ball"
		elif shot != "":
			kind = shot
		elif r.u["mesh"] in ["javelin", "stradiot", "reefman"]:
			kind = "javelin"
		elif r.u["mesh"] in ["xbow", "pavise", "mxbow", "arsenal", "brenta"]:
			kind = "bolt"
		var ft := (3 if gun else 8) + int(d / (40.0 if gun else 14.0))
		var dmg := float(r.u["mdmg"]) * (1.4 if salvo else 1.0)
		var vis := 0
		for i in r.members:
			if sst[i] != 0:
				continue
			var hit := rng.randf() < p
			var tx := t.pos.x + rng.randf_range(-t.front_width() * 0.6 - 2, t.front_width() * 0.6 + 2)
			var ty := t.pos.y + rng.randf_range(-t.depth() - 2, 2)
			shots.append([tick + ft, t.id, dmg, hit, sx[i], sy[i], tx, ty, tick, (vis % 2 == 0), kind, r.side, -1, pierce])
			if gun and vis % 3 == 0:
				_impact(sx[i], sy[i], "smoke")
			vis += 1
			satk[i] = tick
		if salvo:
			t.morale -= 7.0
			r.boost = ""
			r.boost_t = 0
		r.ammo -= 1
		r.reload = int(float(r.u["reload"]) * (0.5 if r.boost == "volley" else 1.0)) + rng.randi_range(0, 10)
		r.fight_t = 30
		event.emit("volley", {"reg": r.id, "kind": kind})

func _friends_near(t: Regiment, side: int) -> bool:
	for o in regs:
		if o.side == side and o.alive > 0 and o.mstate != Regiment.M.ROUTING and o.machine == "" and o.pos.distance_to(t.pos) < 8.0:
			return true
	return false

func _land_shots() -> void:
	var keep_: Array = []
	for s in shots:
		if int(s[0]) > tick:
			keep_.append(s)
			continue
		if s[10] == "stone" or s[10] == "bigbolt":
			_land_engine_shot(s)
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
				var dmg := float(s[2]) * rng.randf_range(0.7, 1.3) - maxf(0.0, float(t.u["armor"]) - float(s[13]) * 0.7) * 0.5
				t.morale -= 0.7 if s[10] == "ball" else 0.25
				if t.captain and t.side == 0 and direct:
					if dodge_t > 0:
						break
					if blocking:
						dmg *= 0.35
				_hurt(i, maxf(1.0, dmg), -1)
				break
			k += 1
	shots = keep_

# ---------------------------------------------------------------- siege engines
func _engines() -> void:
	var gate_c := Vector2(W * 0.5, wall_y)
	for r in regs:
		if r.machine == "" or r.mhp <= 0.0 or r.alive <= 0 or r.mstate >= Regiment.M.ROUTING:
			continue
		var crew := clampf(float(r.alive) / r.n0, 0.25, 1.0)
		match r.machine:
			"ram":
				var door := Vector2(gate_c.x, wall_y + out * 3.0)
				if gate_hp > 0.0 and not gate_open and r.pos.distance_to(door) < 6.0:
					if r.reload <= 0:
						r.reload = int(26 / crew)
						_hit_seg(gate_i, 62.0 * gate_mult * rng.randf_range(0.85, 1.15))
						_impact(gate_c.x, wall_y, "ram")
						for i in r.members:
							satk[i] = tick
						event.emit("ram", {})
				elif r.order == "hold" and ai[r.side] != null and gate_hp > 0.0:
					r.order = "move"
					r.tpos = door
					r.tface = Vector2(0, -out)
			"tower":
				if not r.docked and (r.pos.y - wall_y) * out < 4.6 and not passable_at(r.pos.x):
					r.docked = true
					r.pos.y = wall_y + out * 4.2
					r.tpos = r.pos
					r.order = "hold"
					last_blood = tick
					event.emit("tower", {"x": r.pos.x})
			_:
				if r.reload <= 0 and r.ammo > 0 and r.pos.distance_to(r.tpos) < 1.0 and _enemy_close(r, 9.0) < 0:
					if _engine_fire(r):
						r.reload = int(float(r.u["reload"]) / crew) + rng.randi_range(0, 15)
						r.ammo -= 1
						for i in r.members:
							satk[i] = tick

func _engine_fire(r: Regiment) -> bool:
	var rng_m := float(r.u["rng"]) * (0.7 if weather == "Nebbia" else 1.0)
	var at := Vector2.ZERO
	var seg := -1
	var target := -1
	if r.aim.has("seg") and float(segs[int(r.aim["seg"])]["hp"]) > 0.0 and r.side != def_side:
		seg = int(r.aim["seg"])
	elif r.aim.has("reg") and regs[int(r.aim["reg"])].alive > 0 and regs[int(r.aim["reg"])].mstate < Regiment.M.ROUTING:
		target = int(r.aim["reg"])
	if seg < 0 and target < 0:
		if r.side == def_side or r.machine == "ballista":
			target = _engine_mark(r, rng_m)
		else:
			# focus on the weakest stretch near the gate until it falls
			var worst := 2.0
			for k in range(gate_i - 3, gate_i + 4):
				var h := float(segs[k]["hp"]) / float(segs[k]["max"])
				var c := (float(segs[k]["x0"]) + float(segs[k]["x1"])) * 0.5
				if h > 0.0 and Vector2(c, wall_y).distance_to(r.pos) < rng_m:
					var score := h + absf(c - r.pos.x) * 0.002 + (0.3 if k == gate_i else 0.0)
					if score < worst:
						worst = score
						seg = k
			if seg < 0:
				target = _engine_mark(r, rng_m)
	if seg >= 0:
		at = Vector2((float(segs[seg]["x0"]) + float(segs[seg]["x1"])) * 0.5, wall_y)
	elif target >= 0:
		at = regs[target].pos
	else:
		return false
	var d := r.pos.distance_to(at)
	if d > rng_m or d < 12.0:
		return false
	var spread := (1.5 + d * 0.025) if r.machine != "ballista" else (0.5 + d * 0.01)
	at += Vector2(rng.randf_range(-spread, spread), rng.randf_range(-spread, spread) if seg < 0 else rng.randf_range(-1.0, 1.0))
	var big := r.machine == "trebuchet"
	var kind := "bigbolt" if r.machine == "ballista" else "stone"
	var ft := int(d / (45.0 if kind == "bigbolt" else (18.0 if big else 26.0)) * 10.0) + 4
	var dmg := 330.0 if big else (150.0 if r.machine == "catapult" else 95.0)
	shots.append([tick + ft, target, dmg, true, r.pos.x, r.pos.y, at.x, at.y, tick, true, kind, r.side, seg, 12.0 if big else 8.0])
	r.tface = (at - r.pos).normalized()
	event.emit("engine_fire", {"reg": r.id, "machine": r.machine})
	return true

## what a machine aims at when nobody tells it: enemy machines first, then the thickest crowd
func _engine_mark(r: Regiment, rng_m: float) -> int:
	var best := -1
	var bs := -1e9
	for o in regs:
		if o.side == r.side or not o.is_active():
			continue
		var d := o.pos.distance_to(r.pos)
		if d > rng_m or d < 12.0 or _friends_near(o, r.side):
			continue
		var score := float(o.alive) - d * 0.05
		if o.machine != "" and o.mhp > 0.0:
			score += 40.0 + (30.0 if o.machine == "tower" else (20.0 if o.machine == "ram" else 0.0))
		if score > bs:
			bs = score
			best = o.id
	return best

func _land_engine_shot(s: Array) -> void:
	var at := Vector2(s[6], s[7])
	var stone: bool = s[10] == "stone"
	var radius := (4.2 if float(s[13]) > 10.0 else 3.0) if stone else 1.8
	var seg := int(s[12])
	_impact(at.x, at.y, "stone" if stone else "bolt")
	if seg >= 0 and absf(at.y - wall_y) < 3.0:
		_hit_seg(seg_at(at.x), float(s[2]) * rng.randf_range(0.8, 1.2))
		radius *= 0.8
	for o in regs:
		if o.side != int(s[11]) and o.machine != "" and o.mhp > 0.0 and o.pos.distance_to(at) < radius + 2.5:
			_hit_engine(o, float(s[2]) * rng.randf_range(0.8, 1.2))
	var left := 7 if stone else 3
	for i in n:
		if left <= 0:
			break
		if sst[i] != 0 or Vector2(sx[i], sy[i]).distance_to(at) > radius:
			continue
		var t := regs[sreg[i]]
		if (t.machine == "ram" or t.machine == "tower") and t.mhp > 0.0:
			continue
		var dmg := rng.randf_range(9.0, 26.0) if stone else rng.randf_range(14.0, 26.0)
		t.morale -= 1.6 if stone else 0.8
		_killed(i, maxf(1.0, dmg - float(t.u["armor"]) * 0.3), -1)
		left -= 1
	if stone:
		last_blood = tick

func _siege_tick() -> void:
	# the defenders push the ladders down
	if tick % 20 == 7:
		for k in ladders.size():
			var lx := float(ladders[k]["x"])
			var foot := Vector2(lx, wall_y - out * 1.4)
			var men := 0
			for i in n:
				if sst[i] == 0 and regs[sreg[i]].side == def_side and regs[sreg[i]].mstate < Regiment.M.ROUTING and Vector2(sx[i], sy[i]).distance_to(foot) < 2.6:
					men += 1
			if men > 0 and rng.randf() < minf(0.4, 0.09 * men):
				var fell := false
				for i in n:
					if sst[i] == 0 and sclimb[i] > 0 and regs[sreg[i]].side != def_side and absf(sx[i] - lx) < 2.0:
						sclimb[i] = 0
						_killed(i, rng.randf_range(3.0, 11.0), -1)
						fell = true
				if fell:
					ladders[k]["free"] = tick + 60
					event.emit("ladder_down", {"x": lx})
	# the oil: the AI pours it by itself when there is a crowd at the gate
	if oil > 0 and oil_cd <= 0 and ai[def_side] != null and tick % 10 == 4 and gate_hp > 0.0:
		var c := Vector2(W * 0.5, wall_y + out * 3.5)
		var crowd := 0
		for i in n:
			if sst[i] == 0 and regs[sreg[i]].side != def_side and Vector2(sx[i], sy[i]).distance_to(c) < 7.0:
				crowd += 1
		if crowd >= 5:
			pour_oil()
	# the square: held long enough, the town is taken
	if tick % 10 == 0:
		var theirs := 0
		var ours := 0
		for r in regs:
			if r.is_active() and r.machine == "" and r.pos.distance_to(keep) < 20.0:
				if r.side == def_side:
					ours += r.alive
				else:
					theirs += r.alive
		if theirs >= 6 and ours < theirs / 3:
			keep_t += 10
		else:
			keep_t = maxi(0, keep_t - 20)

# ---------------------------------------------------------------- soldiers
func _soldiers() -> void:
	var rev := tick % 2 == 1
	if dodge_t > 0:
		dodge_t -= 1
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
		var direct_cap := r.captain and direct and r.side == 0
		if routing:
			gyy = H + 10.0 if r.side == 0 else -10.0
			gxx = x
			spd *= 1.05
		else:
			var tight := r.form in ["quadrato", "cerchio"] or r.boost == "wall" or r.boost == "brace"
			var chase := 2.6
			if r.order == "attack":
				chase = 9.0
			elif r.fight_t > 0:
				chase = 3.4 if tight else 7.0
			if r.kind() == "archer" and r.order != "attack" and r.ammo > 0:
				chase = 2.0
			if r.machine != "" and r.mhp > 0.0:
				chase = 2.0
			if direct_cap:
				chase = 3.4
			if (i + tick) % 3 == 0 or stg[i] < 0 or sst[stg[i]] != 0:
				stg[i] = _nearest_enemy(x, y, r.side, chase)
			foe = stg[i]
			if foe >= 0 and sst[foe] != 0:
				foe = -1
			if direct_cap:
				gxx = x + direct_dir.x * 6.0
				gyy = y + direct_dir.y * 6.0
				spd = float(r.u["spd"]) * (0.55 if blocking else (0.8 if swing_t > 0 else 1.4))
				if dodge_t > 0:
					gxx = x + dodge_dir.x * 8.0
					gyy = y + dodge_dir.y * 8.0
					spd = 15.0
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
				if not direct_cap:
					if d > reach * 0.85:
						gxx = ex - dx / maxf(d, 0.01) * reach * 0.8
						gyy = ey - dy / maxf(d, 0.01) * reach * 0.8
					else:
						gxx = x
						gyy = y
				if d > 0.01:
					sfx[i] = dx / d
					sfy[i] = dy / d
				if d <= reach + 0.35 and not (direct_cap and (blocking or dodge_t > 0 or swing_t > 0)):
					if scd[i] > 0:
						scd[i] -= 1
					else:
						_strike(i, foe, r)
						if direct_cap:
							scd[i] *= 2      # on his own the captain only parries and pokes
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
		# light separation from everyone close: the same for both sides
		var c := _cell(x, y)
		var j := ghead[c]
		var rad := 0.75 if r.kind() != "cav" else 1.3
		var px := 0.0
		var py := 0.0
		while j >= 0:
			if j != i and sst[j] == 0:
				var ox := x - sx[j]
				var oy := y - sy[j]
				var od := ox * ox + oy * oy
				if od < rad * rad and od > 0.0001:
					var odd := sqrt(od)
					var push := (rad - odd) * 0.22
					px += ox / odd * push
					py += oy / odd * push
			j = gnext[j]
		x += clampf(px, -0.4, 0.4)
		y += clampf(py, -0.4, 0.4)
		if siege and not routing:
			var np := _wall_step(i, r, x, y)
			x = np.x
			y = np.y
		sx[i] = x
		sy[i] = y
		if routing and (y > H + 4.0 or y < -4.0):
			sst[i] = 2
			r.alive -= 1
			if r.alive <= 0:
				r.mstate = Regiment.M.GONE

## the wall in the way of one man: he gets through a breach, climbs, or stops at its foot
func _wall_step(i: int, r: Regiment, x: float, y: float) -> Vector2:
	var was := (sy[i] - wall_y) * out        # > 0 outside
	var now := (y - wall_y) * out
	if r.side == def_side:
		if was <= -0.8 and now > -0.8 and not passable_at(x):
			y = wall_y - out * 0.8
		elif was > 0.0 and now <= 0.0 and not passable_at(x):
			y = wall_y + out * 0.5
		return Vector2(x, y)
	if was < 0.0 and now >= -0.6 and not passable_at(x):
		return Vector2(x, wall_y - out * 0.6)
	if not (was >= 0.9 and now < 1.0) or passable_at(x):
		return Vector2(x, y)
	var foot := wall_y + out * 1.0
	# the gate: bare hands and axes, slowly
	var k := seg_at(x)
	if k == gate_i and r.machine == "":
		if (tick + i) % 8 == 0:
			_hit_seg(gate_i, (0.2 + float(r.u["dmg"]) * 0.035) * gate_mult)
			satk[i] = tick
		return Vector2(x, foot)
	if r.kind() == "cav" or r.machine != "":
		return Vector2(x, foot)
	var up := Vector2(x, wall_y - out * 1.3)
	var tx := _tower_near(x, 16.0)
	if tx >= 0.0:
		if absf(x - tx) < 2.6:
			sclimb[i] += 3
			if sclimb[i] >= climb_need:
				sclimb[i] = 0
				return up
			return Vector2(x, foot)
		return Vector2(move_toward(x, tx, 0.25), foot)
	var l := _ladder_for(x)
	if l < 0:
		return Vector2(x, foot)
	var lx := float(ladders[l]["x"])
	if absf(x - lx) < 1.7 and (sclimb[i] > 0 or tick >= int(ladders[l]["free"])):
		if sclimb[i] == 0:
			ladders[l]["free"] = tick + 9
		sclimb[i] += 1
		if sclimb[i] >= climb_need:
			sclimb[i] = 0
			last_blood = tick
			return up
		return Vector2(lx, foot)
	return Vector2(move_toward(x, lx, 0.22), foot)

func _strike(i: int, foe: int, r: Regiment) -> void:
	var t := regs[sreg[foe]]
	var cd := 12 if r.kind() != "cav" else 14
	scd[i] = cd + rng.randi_range(0, 6)
	satk[i] = tick
	r.fight_t = 30
	t.fight_t = 30
	var anti := float(r.u["anti_cav"])
	var p := 0.42 + (float(r.u["atk"]) + r.xp * 0.5 - float(t.u["def"]) - t.xp * 0.5) * 0.025
	# where am I relative to the enemy front?
	var rel := Vector2(sx[i] - t.pos.x, sy[i] - t.pos.y)
	var front := true
	var tf := t.form_fx()
	var longer := float(r.u["reach"]) - float(t.u["reach"])
	if r.boost != "whirl":
		p -= float(tf["def"])
		if t.boost == "wall" and longer >= 0.8:
			p += 0.09               # long points come over the shields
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
	var chg_stopped := false
	# a hedge of pikes: with a shorter weapon it is hard to get at them from the front
	if front and longer <= -0.8 and float(t.u["anti_cav"]) >= 0.5 and r.kind() == "foot" and r.boost != "whirl":
		p -= 0.12
		chg_stopped = true
	var chg := 0.0
	if r.charge_t > 0 and not chg_stopped:
		chg = float(r.u["charge"]) * 0.01 * float(r.form_fx()["chg"])
		if r.kind() == "cav":
			if tf.has("anti_cav"):
				chg *= 0.5
			if front:
				var wall_t := float(t.u["anti_cav"])
				if wall_t >= 0.25 and (t.braced >= 20 or t.boost == "brace"):
					chg = 0.0
					if tick - simp[i] > 50 and _impale(i, foe, r, t):
						return
				else:
					chg *= maxf(0.15, 1.0 - wall_t * 1.4)
		if t.boost == "wall" and front:
			chg *= 0.35
		p += chg * 0.3
	if t.kind() == "cav":
		p += anti * 0.45 + float(r.form_fx().get("anti_cav", 0.0))
	if r.kind() == "cav":
		p -= float(tf.get("anti_cav", 0.0))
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
		if r.side == def_side and sclimb[foe] > 0:
			p += 0.22
		elif r.side != def_side and sclimb[i] > 0:
			p -= 0.15
	p += float(mods[r.side].get("hit", 0.0)) if r.side < mods.size() else 0.0
	p = clampf(p, 0.05, 0.92)
	if t.captain and t.side == 0 and direct:
		if dodge_t > 0:
			return
		if blocking and Vector2(sx[i] - sx[foe], sy[i] - sy[foe]).normalized().dot(Vector2(sfx[foe], sfy[foe])) > -0.2:
			if tick - block_since <= 5:
				scd[i] = 34              # parried on time: he reels
				parries += 1
				stamina = minf(100.0, stamina + 12.0)
				event.emit("parry", {})
				return
			stamina = maxf(0.0, stamina - 5.0)
			p *= 0.25
	if rng.randf() < p:
		var ap := float(r.u.get("ap", 0.0)) + (0.35 if r.boost == "hook" else 0.0)
		var dmg := float(r.u["dmg"]) * (1.0 + chg * 0.6) * rng.randf_range(0.7, 1.3)
		if t.kind() == "cav":
			dmg *= 1.0 + anti * 0.8 + (0.4 if r.boost == "hook" else 0.0)
		else:
			dmg *= 1.0 + float(r.u.get("vs_foot", 0.0))
		dmg -= float(t.u["armor"]) * (1.0 - clampf(ap, 0.0, 1.0)) * 0.7
		if t.machine != "" and t.mhp > 0.0:
			_hit_engine(t, dmg * 0.5)
		if _killed(foe, maxf(1.0, dmg), i):
			r.kills += 1
			if r.captain:
				cap_kills[r.side] += 1
		elif r.boost == "stun" or r.boost == "hook":
			scd[foe] += 14
			t.morale -= 0.2
		if r.boost == "whirl":
			var other := _nearest_enemy(sx[i], sy[i], r.side, float(r.u["reach"]) + 1.0, foe)
			if other >= 0 and _killed(other, maxf(1.0, dmg * 0.7), i):
				r.kills += 1
	# a strong charge throws enemies back
	if chg > 0.4:
		var push := Vector2(sx[foe] - sx[i], sy[foe] - sy[i]).normalized() * 0.6
		sx[foe] += push.x
		sy[foe] += push.y

## a rider who charges into set spears or pikes runs himself onto them
func _impale(i: int, foe: int, r: Regiment, t: Regiment) -> bool:
	simp[i] = tick
	var d := float(t.u["dmg"]) * (1.2 + float(t.u["anti_cav"]) * 2.2) * (1.6 if t.boost == "brace" else 1.0) * rng.randf_range(0.7, 1.3) - float(r.u["armor"]) * 0.35
	scd[i] += 8
	r.morale -= 0.8
	if _killed(i, maxf(1.0, d), foe):
		t.kills += 1
		return true
	return false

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
		if r.side == side and r.alive > 0 and r.mstate < Regiment.M.ROUTING and r.machine == "":
			p += DB.power(r.type, r.alive) * (0.6 if r.mstate == Regiment.M.SHAKEN else 1.0)
	return p

func _check_end() -> void:
	var act := [0, 0]
	for r in regs:
		if r.is_active() and not r.captain and r.machine == "":
			act[r.side] += 1
	var limit := SIEGE_LIMIT if siege else TIME_LIMIT
	var stall := tick > (3500 if siege else 2400) and tick - last_blood > (1500 if siege else 1100)
	var taken := siege and keep_t >= 250
	if act[0] == 0 or act[1] == 0 or tick >= limit or stall or taken:
		phase = "over"
		if taken:
			winner = 1 - def_side
		elif act[0] == 0 and act[1] == 0:
			winner = def_side if siege else (0 if power0[0] >= power0[1] else 1)
		elif act[0] == 0:
			winner = 1
		elif act[1] == 0:
			winner = 0
		elif siege:
			winner = def_side
		else:
			winner = 0 if side_power(0) / maxf(1.0, power0[0]) > side_power(1) / maxf(1.0, power0[1]) else 1
		event.emit("over", {"winner": winner})

## Losses in real men per army regiment: {side: {army_idx: men_lost}}, plus kills
func results() -> Dictionary:
	var out_ := {"winner": winner, "lost": [{}, {}], "kills": [0, 0], "captain_dead": captain_dead.duplicate(), "ticks": tick,
		"cap_kills": cap_kills[0], "cap_shots": cap_shots[0], "parries": parries, "per_reg": []}
	if siege:
		out_["siege"] = true
		var hurt := {}
		for k in segs.size():
			var share := 1.0 - float(segs[k]["hp"]) / float(segs[k]["max"])
			if share > 0.01:
				hurt[k] = share
		out_["wall_damage"] = hurt
		var burnt := {}
		for r in regs:
			if r.side == 0 and r.machine != "" and r.mhp <= 0.0:
				burnt[r.machine] = int(burnt.get(r.machine, 0)) + 1
		out_["engines_lost"] = burnt
	for r in regs:
		if r.side == 0 and not r.captain and r.machine == "":
			out_["per_reg"].append([r.type, int(round(r.n0 * r.ratio)), int(round(r.alive * r.ratio)), int(round(r.kills * r.ratio)), r.ally])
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
		var book: Dictionary = out_["lost"][r.side]
		if not r.sources.is_empty():
			# share the losses among the army entries that formed this platoon
			var total := 0
			for sr in r.sources:
				total += int(sr[1])
			for sr in r.sources:
				book[int(sr[0])] = int(book.get(int(sr[0]), 0)) + int(round(float(men_lost) * float(sr[1]) / maxf(1.0, float(total))))
		elif r.army_idx >= 0:
			book[r.army_idx] = int(book.get(r.army_idx, 0)) + men_lost
		out_["kills"][r.side] += int(round(r.kills * r.ratio))
	return out_

func run_to_end(max_ticks := -1) -> void:
	start()
	var limit := max_ticks if max_ticks > 0 else (SIEGE_LIMIT if siege else TIME_LIMIT)
	while phase == "battle" and tick < limit:
		_tick()
