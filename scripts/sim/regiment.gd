class_name Regiment
extends RefCounted
## A platoon: one block of soldiers with a front, ranks, morale and orders.

enum M { OK, SHAKEN, ROUTING, GONE }

var id := 0
var side := 0
var type := ""
var u: Dictionary
var members := PackedInt32Array()   # soldier indices (alive, dead and fled)
var alive := 0
var n0 := 0
var ratio := 1.0                    # men represented by one figure
var army_idx := -1                  # index in the source army list (for results)
var sources: Array = []             # [[army index, men]] when several entries were joined
var mix := {}                       # type -> men when the block mixes types (stats averaged)
var captain := false
var ally := false                    # an allied lord's troops: the AI commands them
var xp := 0

var pos := Vector2.ZERO             # formation anchor (centre of the front rank)
var face := Vector2(0, -1)
var tpos := Vector2.ZERO
var tface := Vector2(0, -1)
var width := 10                     # files
var loose := false
var form := "linea"                 # linea | serrata | sparsa | cerchio | quadrato | cuneo | colonna
var ai_ctrl := false                # the player handed this platoon to the AI

var order := "hold"                 # hold | move | attack | retreat
var run := false
var target := -1                    # regiment index for attack
var fire_at_will := true
var guard_of := -1                  # captain follows this regiment

var morale := 50.0
var mstate := M.OK
var fatigue := 0.0
var ammo := 0
var reload := 0
var engaged := false
var charge_t := 0
var flank_t := 0
var rear_t := 0
var fight_t := 0
var rally_cd := 0
var kills := 0

# abilities: `power` is the one the platoon can call, `boost` the one working now
var power := ""
var boost := ""
var boost_t := 0
var cd := 0
var skirm := false                  # skirmishers keep their distance by themselves
var braced := 0                     # ticks standing still with long weapons: they stop a charge
var shocked := 0                    # ticks before another charge can break its morale

# siege engines: the soldiers are the crew
var machine := ""                   # ram | tower | catapult | trebuchet | ballista
var mhp := 0.0
var mmax := 0.0
var aim := {}                       # {"reg": id} | {"seg": index} | {} (the crew picks)
var docked := false                 # a tower against the wall

func kind() -> String:
	return u["kind"]

func is_active() -> bool:
	return alive > 0 and mstate < M.ROUTING

func is_ranged() -> bool:
	return machine == "" and float(u.get("rng", 0.0)) > 0.0

func can_use() -> bool:
	return power != "" and alive > 0 and mstate != M.GONE and cd <= 0 and (mstate != M.ROUTING or power == "rally")

func spacing() -> Vector2:
	if u["kind"] == "engine":
		return Vector2(1.5, 1.5)
	if u["kind"] == "cav":
		return Vector2(1.9, 3.2)
	var s := Vector2(1.05, 1.3)
	if u["kind"] == "archer":
		s = Vector2(1.4, 1.5)
	if loose or form == "sparsa":
		s *= 1.7
	elif form == "serrata":
		s *= 0.78
	return s

## combat effects of the formation and of the ability working now
func form_fx() -> Dictionary:
	var fx := _form_only()
	if boost == "wall":
		fx["def"] = float(fx["def"]) + 0.14
		fx["spd"] = float(fx["spd"]) * 0.55
		fx["miss"] = float(fx["miss"]) * 0.55
	elif boost == "brace":
		fx["def"] = float(fx["def"]) + 0.06
		fx["spd"] = float(fx["spd"]) * 0.3
	elif boost == "rush":
		fx["spd"] = float(fx["spd"]) * 1.6
		fx["chg"] = float(fx["chg"]) * 1.5
	elif boost == "lance":
		fx["spd"] = float(fx["spd"]) * 1.15
		fx["chg"] = float(fx["chg"]) * 1.6
	return fx

func _form_only() -> Dictionary:
	match form:
		"serrata": return {"def": 0.07, "chg": 0.9, "spd": 0.85, "miss": 1.15, "flank": false}
		"sparsa": return {"def": -0.06, "chg": 0.8, "spd": 1.0, "miss": 0.6, "flank": false}
		"cerchio": return {"def": 0.03, "chg": 0.5, "spd": 0.5, "miss": 1.1, "flank": true}
		"quadrato": return {"def": 0.05, "chg": 0.6, "spd": 0.45, "miss": 1.1, "flank": true, "anti_cav": 0.15}
		"cuneo": return {"def": -0.04, "chg": 1.35, "spd": 1.0, "miss": 1.0, "flank": false}
		"colonna": return {"def": -0.08, "chg": 0.8, "spd": 1.15, "miss": 1.0, "flank": false}
	return {"def": 0.0, "chg": 1.0, "spd": 1.0, "miss": 1.0, "flank": false}

func default_width() -> int:
	var n := maxi(alive, 1)
	if machine != "":
		return clampi(int(ceil(n / 2.0)), 2, 6)
	match u["kind"]:
		"cav":
			return clampi(int(ceil(n / 2.0)), 1, 20)
		"archer":
			return clampi(int(ceil(n / 2.0)), 1, 30)
	if captain:
		return 1
	return clampi(int(ceil(n / 4.0)), 1, 40)

func front_width() -> float:
	if form == "cerchio" or form == "quadrato":
		return ring_radius() * 2.0
	if form == "cuneo":
		return sqrt(float(maxi(alive, 1))) * 2.0 * spacing().x
	return (mini(_files(), maxi(alive, 1)) - 1) * spacing().x

func _files() -> int:
	if form == "colonna":
		return 2 if u["kind"] == "cav" else 4
	return width

func ring_radius() -> float:
	return maxf(2.0, sqrt(float(maxi(alive, 1))) * spacing().x * 0.75)

func depth() -> float:
	if form == "cerchio" or form == "quadrato":
		return ring_radius() * 2.0
	var ranks := int(ceil(float(maxi(alive, 1)) / maxi(1, mini(_files(), maxi(alive, 1)))))
	return (ranks - 1) * spacing().y

func right() -> Vector2:
	return Vector2(-face.y, face.x)

## Slot of the k-th living soldier, in field coordinates, for a formation at p facing f.
func slot(k: int, p: Vector2, f: Vector2) -> Vector2:
	var sp0 := spacing()
	var rt0 := Vector2(-f.y, f.x)
	if form == "cerchio" or form == "quadrato":
		# rings around a centre behind the anchor, the outer ring first
		var R := ring_radius()
		var cen := p - f * R
		var left := k
		var rr := R
		while rr >= sp0.y * 0.5:
			var cap := maxi(4, int(TAU * rr / sp0.x))
			if left < cap:
				if form == "quadrato":
					var side := 2.0 * rr
					var d := 4.0 * side * float(left) / float(cap)
					var q := Vector2.ZERO
					if d < side: q = Vector2(-rr + d, -rr)
					elif d < 2.0 * side: q = Vector2(rr, -rr + d - side)
					elif d < 3.0 * side: q = Vector2(rr - (d - 2.0 * side), rr)
					else: q = Vector2(-rr, rr - (d - 3.0 * side))
					return cen + rt0 * q.x + f * q.y
				var a := TAU * float(left) / float(cap)
				return cen + rt0 * (cos(a) * rr) + f * (sin(a) * rr)
			left -= cap
			rr -= sp0.y
		return cen
	if form == "cuneo":
		# rank r holds 2r+1 men, apex at the front
		var rk := 0
		var lf := k
		while lf >= 2 * rk + 1:
			lf -= 2 * rk + 1
			rk += 1
		return p + rt0 * ((lf - rk) * sp0.x) - f * (rk * sp0.y)
	var cols := maxi(1, mini(_files(), maxi(alive, 1)))
	var r := k / cols
	var c := k % cols
	var in_rank := cols
	var rem := alive - r * cols
	if rem < cols:
		in_rank = rem
	var sp := spacing()
	var x := (c - (in_rank - 1) * 0.5) * sp.x
	var stagger := (0.5 if (r % 2 == 1 and u["kind"] != "cav") else 0.0) * sp.x * 0.4
	var rt := Vector2(-f.y, f.x)
	return p + rt * (x + stagger) - f * (r * sp.y)
