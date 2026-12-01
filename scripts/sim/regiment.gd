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
var sources: Array = []             # [[army index, men]] when several entries of one type were joined
var captain := false
var ally := false                    # an allied lord's troops: the AI commands them
var xp := 0

var pos := Vector2.ZERO             # formation anchor (centre of the front rank)
var face := Vector2(0, -1)
var tpos := Vector2.ZERO
var tface := Vector2(0, -1)
var width := 10                     # files
var loose := false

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

func kind() -> String:
	return u["kind"]

func is_active() -> bool:
	return alive > 0 and mstate < M.ROUTING

func spacing() -> Vector2:
	if u["kind"] == "cav":
		return Vector2(1.9, 3.2)
	var s := Vector2(1.05, 1.3)
	if u["kind"] == "archer":
		s = Vector2(1.4, 1.5)
	if loose:
		s *= 1.7
	return s

func default_width() -> int:
	var n := maxi(alive, 1)
	match u["kind"]:
		"cav":
			return clampi(int(ceil(n / 2.0)), 1, 20)
		"archer":
			return clampi(int(ceil(n / 2.0)), 1, 30)
	if captain:
		return 1
	return clampi(int(ceil(n / 4.0)), 1, 40)

func front_width() -> float:
	return (mini(width, maxi(alive, 1)) - 1) * spacing().x

func depth() -> float:
	var ranks := int(ceil(float(maxi(alive, 1)) / maxi(1, mini(width, maxi(alive, 1)))))
	return (ranks - 1) * spacing().y

func right() -> Vector2:
	return Vector2(-face.y, face.x)

## Slot of the k-th living soldier, in field coordinates, for a formation at p facing f.
func slot(k: int, p: Vector2, f: Vector2) -> Vector2:
	var cols := maxi(1, mini(width, maxi(alive, 1)))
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
