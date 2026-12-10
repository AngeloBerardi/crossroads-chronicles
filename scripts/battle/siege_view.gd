class_name SiegeView
extends Node3D
## What a siege adds to the field: the wall in stretches that crack and fall, the gate that swings
## or splinters, the ladders, and the war machines with their moving arms. It reads the sim and
## never changes it; dust, stones and smoke are asked to the BattleView.

const TALL := 4.4                 # the wall walk, as high as the sim's defenders stand
const THICK := 2.4
const WOOD := Color(0.5, 0.35, 0.22)
const WOOD_D := Color(0.33, 0.23, 0.15)
const IRON := Color(0.22, 0.22, 0.25)
const ROPE := Color(0.76, 0.66, 0.46)
const HIDE := Color(0.55, 0.42, 0.3)

var view: BattleView
var sim: BattleSim
var mat: ShaderMaterial
var team_def := Color.WHITE
var team_att := Color.WHITE
var wall_mid := 0.0               # the centre line of the wall
var stretches: Array = []         # one MeshInstance3D per sim segment (the gate's is empty)
var stage: Array = []             # damage drawn: 0 whole, 1 chipped, 2 cracked, 3 fallen
var leaves: Array = []            # the two halves of the gate, hinged
var gate_cracks: Array = []
var gate_wreck: MeshInstance3D
var swing := 0.0                  # how far the gate stands open (0..1)
var ladders: Array = []           # {node, up, down}
var machines := {}                # reg id -> {root, arm, wreck, whole, fired, reload, prev}

func build(p_view: BattleView, def_col: Color, att_col: Color) -> void:
	view = p_view
	sim = p_view.sim
	team_def = def_col
	team_att = att_col
	mat = Arch.material()
	wall_mid = sim.wall_y - sim.out * 0.8
	_static_works()
	for k in sim.segs.size():
		var mi := MeshInstance3D.new()
		mi.material_override = mat
		add_child(mi)
		stretches.append(mi)
		stage.append(-1)
	_gate()
	for r in sim.regs:
		if r.machine != "":
			_machine(r)
	update(1.0, 0.0)

func _gy(x: float, y: float) -> float:
	return view._ground_y(x, y)

func _mesh(st: SurfaceTool, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	(parent if parent else self).add_child(mi)
	return mi

# ---------------------------------------------------------------- the walls
## towers, the gatehouse and the wall running on beyond the field
func _static_works() -> void:
	var st := Arch.begin()
	var stone := Arch.C_STONE
	var o := sim.out
	for x in [-60.0, -40.0, -20.0, BattleSim.W, BattleSim.W + 20.0, BattleSim.W + 40.0]:
		var a := Vector3(x, _gy(x, wall_mid), wall_mid)
		var b := Vector3(x + 20.0, _gy(x + 20.0, wall_mid), wall_mid)
		Arch.wall(st, a, b, TALL, THICK, stone.darkened(0.02), true, false)
		Arch.merlons(st, a + Vector3(0, TALL, o * 1.08), b + Vector3(0, TALL, o * 1.08), 0.24, stone, true, 0.55)
	var k := 0
	for x in [0.0, float(sim.segs[1]["x0"]), float(sim.segs[4]["x0"]), float(sim.segs[10]["x1"]), float(sim.segs[13]["x1"]), BattleSim.W]:
		var z := wall_mid + o * 1.1
		Arch.square_tower(st, Vector3(x, _gy(x, z) - 0.6, z), 4.4, 8.4, stone.darkened(0.07), Arch.C_ROOF if k % 2 == 0 else Color(-1, 0, 0))
		k += 1
	for gx in [sim.gate0 - 2.4, sim.gate1 + 2.4]:
		var z := wall_mid + o * 1.0
		Arch.square_tower(st, Vector3(gx, _gy(gx, z) - 0.6, z), 4.8, 10.2, stone.darkened(0.11))
		Arch.flag(st, Vector3(gx, _gy(gx, z) + 11.2, z), 1.7, team_def)
	# the stone bridge over the gate, with its slits and the lip the oil pours from
	var gm := (sim.gate0 + sim.gate1) * 0.5
	var gy := _gy(gm, sim.wall_y)
	var span := sim.gate1 - sim.gate0
	Arch.block(st, Vector3(gm, gy + 5.4, wall_mid + o * 0.5), Vector3(span + 0.4, 3.2, 3.2), Basis.IDENTITY, stone.darkened(0.04), Arch.STONE, Arch.STONE)
	Arch.block(st, Vector3(gm, gy + 5.3, wall_mid + o * 2.2), Vector3(span * 0.8, 0.35, 0.6), Basis.IDENTITY, stone.darkened(0.2), Arch.STONE, Arch.DARK)
	for q in 5:
		Arch.block(st, Vector3(gm - span * 0.32 + q * span * 0.16, gy + 6.4, wall_mid + o * 2.12), Vector3(0.28, 1.1, 0.08), Basis.IDENTITY, Color(0.07, 0.06, 0.05), Arch.PLAIN, Arch.PLAIN)
	Arch.merlons(st, Vector3(sim.gate0, gy + 8.6, wall_mid + o * 2.0), Vector3(sim.gate1, gy + 8.6, wall_mid + o * 2.0), 0.3, stone, true, 0.6)
	_mesh(st)

func _stage_of(k: int) -> int:
	var h := float(sim.segs[k]["hp"]) / float(sim.segs[k]["max"])
	if h <= 0.0:
		return 3
	return 0 if h > 0.7 else (1 if h > 0.4 else 2)

## one stretch of wall as it is now: whole, chipped, cracked, or a heap of stones to walk over
func _stretch(k: int, s: int) -> ArrayMesh:
	var st := Arch.begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = sim.terrain.seed * 31 + k
	var stone := Arch.C_STONE.darkened(rng.randf_range(0.0, 0.05))
	var x0 := float(sim.segs[k]["x0"])
	var x1 := float(sim.segs[k]["x1"])
	var o := sim.out
	if s < 3:
		var a := Vector3(x0, _gy(x0, wall_mid), wall_mid)
		var b := Vector3(x1, _gy(x1, wall_mid), wall_mid)
		Arch.wall(st, a, b, TALL, THICK, stone, true, false)
		var n := int((x1 - x0) / 1.1)
		for q in n:
			var u := float(q) / n
			var u1 := float(q + 1) / n
			if rng.randf() < [0.0, 0.18, 0.55][s]:
				continue
			Arch.merlons(st, a.lerp(b, u) + Vector3(0, TALL, o * 1.08), a.lerp(b, u1) + Vector3(0, TALL, o * 1.08), 0.24, stone, true, 0.55)
		# cracks running down the outer face, and what fell from it at the foot
		for q in [0, 3, 6][s]:
			var cx := rng.randf_range(x0 + 1.0, x1 - 1.0)
			var y := _gy(cx, wall_mid) + TALL - rng.randf_range(0.0, 0.8)
			var x := cx
			for j in rng.randi_range(3, 6):
				var len := rng.randf_range(0.4, 0.9)
				var lean := rng.randf_range(-0.8, 0.8)
				Arch.block(st, Vector3(x, y - len, wall_mid + o * (THICK * 0.5 + 0.02)), Vector3(0.14 + 0.05 * s, len + 0.1, 0.06),
					Basis(Vector3(0, 0, 1), lean * 0.5), Color(0.12, 0.1, 0.08), Arch.PLAIN, Arch.PLAIN)
				y -= len * 0.9
				x += lean * 0.35
		for q in [0, 8, 22][s]:
			var rx := rng.randf_range(x0, x1)
			var rz := wall_mid + o * rng.randf_range(1.4, 3.2)
			_rock(st, Vector3(rx, _gy(rx, rz) - 0.1, rz), rng.randf_range(0.2, 0.55), stone, rng)
	else:
		# two jagged stumps and the heap between them
		for e in [[x0, 1.0], [x1, -1.0]]:
			var base: float = e[0]
			var dir: float = e[1]
			var h := TALL * 0.95
			for j in 4:
				var x: float = base + dir * (j * 0.8 + 0.4)
				h *= rng.randf_range(0.6, 0.86)
				Arch.block(st, Vector3(x, _gy(x, wall_mid) - 0.4, wall_mid), Vector3(0.85, h + 0.4, THICK * rng.randf_range(0.85, 1.0)), Basis.IDENTITY, stone.darkened(0.08), Arch.RUBBLE, Arch.RUBBLE)
		for q in 90:
			var rx := rng.randf_range(x0 + 1.0, x1 - 1.0)
			var spread := rng.randf_range(-1.0, 1.0)
			var rz := wall_mid + spread * 3.4
			var heap := (1.0 - absf(spread)) * rng.randf_range(0.0, 0.9)
			_rock(st, Vector3(rx, _gy(rx, rz) - 0.25 + heap * 0.5, rz), rng.randf_range(0.22, 0.75), stone.darkened(rng.randf_range(0.0, 0.2)), rng)
	return st.commit()

func _rock(st: SurfaceTool, c: Vector3, s: float, col: Color, rng: RandomNumberGenerator) -> void:
	var b := Basis(Vector3(rng.randf() - 0.5, 1.0, rng.randf() - 0.5).normalized(), rng.randf() * TAU)
	Arch.block(st, c, Vector3(s * rng.randf_range(0.8, 1.6), s * rng.randf_range(0.5, 1.0), s * rng.randf_range(0.8, 1.4)), b, col, Arch.RUBBLE, Arch.RUBBLE)

# ---------------------------------------------------------------- the gate
func _gate() -> void:
	var half := (sim.gate1 - sim.gate0) * 0.5
	var gm := (sim.gate0 + sim.gate1) * 0.5
	var gz := sim.wall_y + sim.out * 0.2
	var gy := _gy(gm, sim.wall_y)
	for side in [0, 1]:
		var pivot := Node3D.new()
		pivot.position = Vector3(sim.gate0 if side == 0 else sim.gate1, gy, gz)
		add_child(pivot)
		var dir := 1.0 if side == 0 else -1.0
		var st := Arch.begin()
		Arch.block(st, Vector3(dir * half * 0.5, -0.2, 0), Vector3(half, 5.6, 0.45), Basis.IDENTITY, WOOD, Arch.WOOD, Arch.WOOD)
		for k in 3:
			Arch.block(st, Vector3(dir * half * 0.5, 0.7 + k * 1.8, sim.out * 0.25), Vector3(half - 0.2, 0.22, 0.08), Basis.IDENTITY, IRON, Arch.PLAIN, Arch.PLAIN)
			for q in 5:
				Arch.block(st, Vector3(dir * (0.6 + q * (half - 1.0) / 4.0), 0.74 + k * 1.8, sim.out * 0.31), Vector3(0.14, 0.14, 0.08), Basis.IDENTITY, IRON.lightened(0.3), Arch.PLAIN, Arch.PLAIN)
		_mesh(st, pivot)
		var cr := Arch.begin()
		var rng := RandomNumberGenerator.new()
		rng.seed = sim.terrain.seed + 77 + side
		for q in 9:
			var x := dir * rng.randf_range(0.8, half - 0.6)
			Arch.block(cr, Vector3(x, rng.randf_range(0.4, 3.6), sim.out * 0.28), Vector3(rng.randf_range(0.12, 0.35), rng.randf_range(0.5, 1.6), 0.06),
				Basis(Vector3(0, 0, 1), rng.randf_range(-0.7, 0.7)), Color(0.06, 0.04, 0.02), Arch.PLAIN, Arch.PLAIN)
		var cracks := _mesh(cr, pivot)
		cracks.visible = false
		gate_cracks.append(cracks)
		leaves.append(pivot)
	var w := Arch.begin()
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = sim.terrain.seed + 79
	for q in 26:
		var x := gm + rng2.randf_range(-half, half)
		var z := gz - sim.out * rng2.randf_range(-0.8, 3.0)
		Arch.block(w, Vector3(x, _gy(x, z) + rng2.randf_range(0.0, 0.35), z), Vector3(rng2.randf_range(0.2, 0.45), 0.16, rng2.randf_range(1.0, 3.0)),
			Basis(Vector3.UP, rng2.randf() * TAU), WOOD.darkened(rng2.randf_range(0.0, 0.3)), Arch.WOOD, Arch.WOOD)
	gate_wreck = _mesh(w)
	gate_wreck.visible = false

# ---------------------------------------------------------------- ladders
func _ladder_node() -> Node3D:
	var st := Arch.begin()
	var len := 5.9
	for sx in [-0.45, 0.45]:
		_rod(st, Vector3(sx, 0, 0), Vector3(sx, len, 0), 0.07, WOOD)
	var y := 0.35
	while y < len:
		_rod(st, Vector3(-0.45, y, 0), Vector3(0.45, y, 0), 0.045, WOOD.lightened(0.1))
		y += 0.45
	var root := Node3D.new()
	add_child(root)
	_mesh(st, root)
	return root

## a six-sided beam from a to b
func _rod(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col: Color, seg := 6, kind := Arch.WOOD) -> void:
	var d := (b - a).normalized()
	var u := d.cross(Vector3.FORWARD if absf(d.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var v := d.cross(u)
	for k in seg:
		var a0 := TAU * k / seg
		var a1 := TAU * (k + 1) / seg
		var p0 := u * cos(a0) * r + v * sin(a0) * r
		var p1 := u * cos(a1) * r + v * sin(a1) * r
		var shade := col.darkened(0.18 * (0.5 - 0.5 * cos(a0)))
		Arch.quad(st, a + p1, a + p0, b + p0, b + p1, shade, kind)
		Arch.tri3(st, b, b + p1, b + p0, col.darkened(0.1), Arch.PLAIN, Color(), Color(), Color())
		Arch.tri3(st, a, a + p0, a + p1, col.darkened(0.2), Arch.PLAIN, Color(), Color(), Color())

func _wheel(st: SurfaceTool, c: Vector3, r: float) -> void:
	_rod(st, c - Vector3(0.12, 0, 0), c + Vector3(0.12, 0, 0), r, WOOD_D, 10)
	_rod(st, c - Vector3(0.18, 0, 0), c + Vector3(0.18, 0, 0), r * 0.2, IRON, 6, Arch.PLAIN)

# ---------------------------------------------------------------- the machines
func _machine(r: Regiment) -> void:
	var root := Node3D.new()
	add_child(root)
	var col := team_def if r.side == sim.def_side else team_att
	var whole := Node3D.new()
	root.add_child(whole)
	var arm := Node3D.new()
	whole.add_child(arm)
	var st := Arch.begin()
	var a := Arch.begin()
	match r.machine:
		"ram":
			for sx in [-1.5, 1.5]:
				for z in [-2.4, 2.4]:
					_wheel(st, Vector3(sx * 1.15, 0.55, z * 0.85), 0.55)
					_rod(st, Vector3(sx, 0.5, z), Vector3(sx, 2.7, z), 0.16, WOOD_D)
				_rod(st, Vector3(sx, 0.7, -2.8), Vector3(sx, 0.7, 2.8), 0.18, WOOD)
				_rod(st, Vector3(sx, 2.7, -2.8), Vector3(sx, 2.7, 2.8), 0.16, WOOD)
			Arch.gable(st, Vector3(0, 2.7, 0), 5.6, 3.6, 1.5, Basis(Vector3.UP, PI * 0.5), HIDE, HIDE.darkened(0.2), Arch.WOOD)
			Arch.flag(st, Vector3(0, 4.1, 1.6), 0.8, col)
			# the beam with its iron head, slung under the roof
			_rod(a, Vector3(0, 1.5, 2.4), Vector3(0, 1.5, -3.0), 0.36, WOOD.darkened(0.1), 8)
			_rod(a, Vector3(0, 1.5, -3.0), Vector3(0, 1.5, -3.6), 0.45, IRON, 8, Arch.PLAIN)
			for z in [-1.8, 1.4]:
				_rod(a, Vector3(0, 1.7, z), Vector3(0, 2.7, z), 0.05, ROPE)
		"tower":
			for sx in [-2.0, 2.0]:
				for z in [-1.9, 1.9]:
					_wheel(st, Vector3(sx * 1.12, 0.65, z), 0.65)
					_rod(st, Vector3(sx, 0.6, z), Vector3(sx * 0.86, 7.4, z * 0.86), 0.2, WOOD_D)
			for y in [0.9, 3.0, 5.0]:
				Arch.block(st, Vector3(0, y, 0), Vector3(4.0 - y * 0.08, 0.22, 3.9 - y * 0.08), Basis.IDENTITY, WOOD, Arch.WOOD, Arch.WOOD)
			Arch.block(st, Vector3(0, 0.9, -1.8), Vector3(3.7, 3.8, 0.16), Basis(Vector3(1, 0, 0), 0.04), HIDE, Arch.WOOD, Arch.WOOD)
			for sx in [-1.8, 1.8]:
				Arch.block(st, Vector3(sx, 0.9, 0.0), Vector3(0.16, 5.6, 3.2), Basis(Vector3(0, 0, 1), signf(sx) * 0.035), WOOD.darkened(0.05), Arch.WOOD, Arch.WOOD)
			for q in 9:
				_rod(st, Vector3(-0.7, 1.0 + q * 0.5, 1.9 - q * 0.03), Vector3(0.7, 1.0 + q * 0.5, 1.9 - q * 0.03), 0.05, WOOD)
			Arch.merlons(st, Vector3(-1.7, 7.4, -1.6), Vector3(1.7, 7.4, -1.6), 0.15, WOOD, false, 0.45)
			Arch.merlons(st, Vector3(-1.7, 7.4, 1.6), Vector3(1.7, 7.4, 1.6), 0.15, WOOD, false, 0.45)
			Arch.block(st, Vector3(0, 7.25, 0), Vector3(3.7, 0.2, 3.5), Basis.IDENTITY, WOOD, Arch.WOOD, Arch.WOOD)
			Arch.flag(st, Vector3(1.4, 7.4, 1.4), 1.2, col)
			# the drawbridge: upright on the march, down on the wall
			Arch.block(a, Vector3(0, 0, -0.1), Vector3(2.8, 2.6, 0.2), Basis.IDENTITY, WOOD.darkened(0.12), Arch.WOOD, Arch.WOOD)
			arm.position = Vector3(0, 4.9, -1.85)
		"catapult":
			for sx in [-1.3, 1.3]:
				_rod(st, Vector3(sx, 0.55, -2.0), Vector3(sx, 0.55, 2.0), 0.2, WOOD)
				for z in [-1.5, 1.5]:
					_wheel(st, Vector3(sx * 1.2, 0.45, z), 0.45)
				_rod(st, Vector3(sx, 0.55, -0.7), Vector3(sx, 2.3, -0.4), 0.17, WOOD_D)
				_rod(st, Vector3(sx, 0.55, 0.7), Vector3(sx, 2.3, -0.4), 0.13, WOOD_D)
			_rod(st, Vector3(-1.4, 2.3, -0.4), Vector3(1.4, 2.3, -0.4), 0.16, WOOD_D)
			_rod(st, Vector3(-1.4, 0.7, -0.3), Vector3(1.4, 0.7, -0.3), 0.3, ROPE, 8)
			Arch.flag(st, Vector3(1.4, 0.6, 1.9), 0.9, col)
			_rod(a, Vector3(0, 0, 0), Vector3(0, 0.2, 2.7), 0.16, WOOD)
			Arch.block(a, Vector3(0, 0.0, 2.8), Vector3(0.9, 0.3, 0.8), Basis.IDENTITY, WOOD_D, Arch.WOOD, Arch.WOOD)
			Arch.block(a, Vector3(0, 0.28, 2.8), Vector3(0.45, 0.4, 0.45), Basis(Vector3(0.3, 1, 0.2).normalized(), 0.7), Arch.C_STONE_D, Arch.RUBBLE, Arch.RUBBLE)
			arm.position = Vector3(0, 0.75, -0.3)
		"trebuchet":
			for sx in [-1.7, 1.7]:
				_rod(st, Vector3(sx, 0.3, -2.6), Vector3(sx, 0.3, 2.6), 0.24, WOOD)
				_rod(st, Vector3(sx, 0.3, -2.0), Vector3(sx * 0.65, 5.6, 0), 0.2, WOOD_D)
				_rod(st, Vector3(sx, 0.3, 2.0), Vector3(sx * 0.65, 5.6, 0), 0.2, WOOD_D)
				_rod(st, Vector3(sx * 0.86, 2.6, -1.1), Vector3(sx * 0.86, 2.6, 1.1), 0.12, WOOD)
			_rod(st, Vector3(-1.4, 5.6, 0), Vector3(1.4, 5.6, 0), 0.16, IRON, 8, Arch.PLAIN)
			_rod(st, Vector3(-1.7, 0.3, -2.4), Vector3(1.7, 0.3, -2.4), 0.2, WOOD)
			_rod(st, Vector3(-1.7, 0.3, 2.4), Vector3(1.7, 0.3, 2.4), 0.2, WOOD)
			Arch.flag(st, Vector3(1.7, 0.4, 2.6), 1.0, col)
			# the long arm with its sling behind, the box of stones in front
			_rod(a, Vector3(0, 0, -2.0), Vector3(0, 0, 5.6), 0.2, WOOD)
			Arch.block(a, Vector3(0, -1.6, -2.0), Vector3(1.7, 1.5, 1.5), Basis.IDENTITY, WOOD.darkened(0.15), Arch.WOOD, Arch.RUBBLE)
			for sx in [-0.6, 0.6]:
				_rod(a, Vector3(sx, -0.1, -2.0), Vector3(0, 0, -2.0), 0.05, IRON, 4, Arch.PLAIN)
			_rod(a, Vector3(0, 0, 5.6), Vector3(0, -1.5, 5.9), 0.04, ROPE, 4)
			Arch.block(a, Vector3(0, -1.85, 5.9), Vector3(0.6, 0.5, 0.6), Basis(Vector3(0.3, 1, 0.2).normalized(), 0.7), Arch.C_STONE_D, Arch.RUBBLE, Arch.RUBBLE)
			arm.position = Vector3(0, 5.6, 0)
		"ballista":
			for k in 3:
				var ang := TAU * k / 3.0 + PI / 3.0
				_rod(st, Vector3(sin(ang) * 1.1, 0, cos(ang) * 1.1), Vector3(0, 1.3, 0), 0.12, WOOD_D)
			Arch.flag(st, Vector3(1.2, 0, 1.0), 0.7, col)
			_rod(a, Vector3(0, 0, 1.4), Vector3(0, 0, -1.6), 0.17, WOOD)
			for sx in [-1.0, 1.0]:
				_rod(a, Vector3(0, 0.05, -1.2), Vector3(sx * 1.0, 0.05, -1.05), 0.11, WOOD_D)
				_rod(a, Vector3(sx * 1.0, 0.05, -1.05), Vector3(sx * 1.65, 0.05, -0.45), 0.08, WOOD_D)
				_rod(a, Vector3(sx * 1.65, 0.05, -0.45), Vector3(0, 0.1, 0.6), 0.025, ROPE, 3)
			_rod(a, Vector3(0, 0.22, 0.6), Vector3(0, 0.22, -2.1), 0.05, WOOD.lightened(0.2))
			_rod(a, Vector3(0, 0.22, -2.1), Vector3(0, 0.22, -2.45), 0.11, IRON, 4, Arch.PLAIN)
			arm.position = Vector3(0, 1.4, 0)
	_mesh(st, whole)
	_mesh(a, arm)
	var w := Arch.begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = sim.terrain.seed + r.id * 7
	for q in 34:
		var p := Vector3(rng.randf_range(-2.4, 2.4), rng.randf_range(0.0, 0.9), rng.randf_range(-2.6, 2.6))
		var dir := Vector3(rng.randf() - 0.5, rng.randf_range(-0.25, 0.4), rng.randf() - 0.5).normalized()
		_rod(w, p, p + dir * rng.randf_range(0.8, 2.6), rng.randf_range(0.07, 0.17), WOOD.darkened(rng.randf_range(0.0, 0.5)), 5)
	_wheel(w, Vector3(2.4, 0.3, 1.0), 0.55)
	var wreck := _mesh(w, root)
	wreck.visible = false
	machines[r.id] = {"root": root, "arm": arm, "wreck": wreck, "whole": whole, "fired": -999, "reload": r.reload, "prev": r.pos, "now": r.pos, "bridge": 0.0}
	var yaw := atan2(-r.face.x, -r.face.y)
	root.rotation.y = yaw

func snapshot() -> void:
	for id in machines:
		var m: Dictionary = machines[id]
		m["prev"] = sim.regs[id].pos

# ---------------------------------------------------------------- every frame
func update(alpha: float, dt: float) -> void:
	for k in sim.segs.size():
		if k == sim.gate_i:
			continue
		var s := _stage_of(k)
		if s != stage[k]:
			var first: bool = stage[k] < 0
			stage[k] = s
			(stretches[k] as MeshInstance3D).mesh = _stretch(k, s)
			if not first:
				var cx := (float(sim.segs[k]["x0"]) + float(sim.segs[k]["x1"])) * 0.5
				view.burst("collapse" if s == 3 else "stone", Vector3(cx, _gy(cx, wall_mid) + (1.0 if s == 3 else 3.0), wall_mid + sim.out * 1.0))
	_update_gate(dt)
	_update_ladders(dt)
	_update_machines(alpha, dt)

func _update_gate(dt: float) -> void:
	var broken := sim.gate_hp <= 0.0
	swing = move_toward(swing, 1.0 if sim.gate_open else 0.0, dt * 1.2)
	for side in 2:
		var p: Node3D = leaves[side]
		p.visible = not broken
		# the leaves open inwards, towards the town
		p.rotation.y = swing * 1.45 * (1.0 if side == 0 else -1.0) * sim.out
		(gate_cracks[side] as Node3D).visible = sim.gate_hp < float(sim.segs[sim.gate_i]["max"]) * 0.55
	if broken and not gate_wreck.visible:
		gate_wreck.visible = true
		var gm := (sim.gate0 + sim.gate1) * 0.5
		if sim.tick > 0:
			view.burst("wreck", Vector3(gm, _gy(gm, sim.wall_y) + 1.5, sim.wall_y))

func _update_ladders(dt: float) -> void:
	while ladders.size() < sim.ladders.size():
		ladders.append({"node": _ladder_node(), "up": 0.0})
	for k in ladders.size():
		var l: Dictionary = ladders[k]
		var data: Dictionary = sim.ladders[k]
		var fallen := int(data["free"]) - sim.tick > 24
		l["up"] = move_toward(float(l["up"]), 0.0 if fallen else 1.0, dt * (2.6 if fallen else 0.9))
		var x := float(data["x"])
		var zf := sim.wall_y + sim.out * 3.0
		var foot := Vector3(x, _gy(x, zf), zf)
		var up := float(l["up"])
		# the angle from the ground: flat and away from the wall at 0, leaning on it at 1
		var ang := lerpf(0.08, atan2(TALL + 0.9, 2.8), up) if up < 1.0 else atan2(TALL + 0.9, 2.8)
		var dir := Vector3(0, sin(ang), -sim.out * cos(ang)) if not fallen else Vector3(0, sin(ang), sim.out * cos(ang) * (1.0 - up) - sim.out * cos(ang) * up).normalized()
		var n: Node3D = l["node"]
		var right := Vector3.RIGHT
		n.transform = Transform3D(Basis(right, dir, right.cross(dir).normalized()), foot)

func _update_machines(alpha: float, dt: float) -> void:
	for r in sim.regs:
		if r.machine == "":
			continue
		if not machines.has(r.id):
			_machine(r)
		var m: Dictionary = machines[r.id]
		var root: Node3D = m["root"]
		var p: Vector2 = (m["prev"] as Vector2).lerp(r.pos, alpha)
		var deep := (sim.wall_y - p.y) * sim.out
		var up := TALL if (deep > 0.0 and deep < 2.4 and not sim.passable_at(p.x)) else 0.0
		root.position = Vector3(p.x, _gy(p.x, p.y) + up, p.y)
		var dead := r.mhp <= 0.0
		(m["whole"] as Node3D).visible = not dead
		(m["wreck"] as Node3D).visible = dead
		if dead:
			continue
		var f := r.tface if r.tface.length() > 0.1 else r.face
		if r.machine == "ram" or r.machine == "tower":
			f = Vector2(0, -sim.out)
		root.rotation.y = lerp_angle(root.rotation.y, atan2(-f.x, -f.y), minf(1.0, dt * 3.0))
		if r.reload > int(m["reload"]) + 3:
			m["fired"] = sim.tick
		m["reload"] = r.reload
		var since := float(sim.tick - int(m["fired"])) + alpha
		var arm: Node3D = m["arm"]
		match r.machine:
			"ram":
				var pull := 0.0
				if since < 26.0:
					pull = -0.7 * maxf(0.0, 1.0 - since / 3.0) if since < 3.0 else 0.9 * sin(clampf((since - 3.0) / 23.0, 0.0, 1.0) * PI)
				arm.position = Vector3(0, 0, pull)
			"tower":
				m["bridge"] = move_toward(float(m["bridge"]), 1.0 if r.docked else 0.0, dt * 0.9)
				arm.rotation.x = -float(m["bridge"]) * PI * 0.5
			"catapult":
				# loosed in a moment, wound back slowly
				var k := clampf(since / 3.0, 0.0, 1.0) if since < 14.0 else clampf(1.0 - (since - 14.0) / 60.0, 0.0, 1.0)
				if r.ammo <= 0 and since >= 14.0:
					k = 1.0
				arm.rotation.x = lerpf(0.12, -1.45, k)
			"trebuchet":
				var k := clampf(since / 9.0, 0.0, 1.0) if since < 30.0 else clampf(1.0 - (since - 30.0) / 120.0, 0.0, 1.0)
				arm.rotation.x = lerpf(0.55, -1.7, ease(k, 0.7))
			"ballista":
				arm.position = Vector3(0, 1.4, 0.35 * maxf(0.0, 1.0 - since / 8.0))
		# a battered machine smokes
		if r.mhp < r.mmax * 0.45 and sim.phase == "battle" and randf() < dt * 2.0:
			view.burst("burning", root.position + Vector3(randf_range(-1.0, 1.0), 2.0, randf_range(-1.0, 1.0)))
