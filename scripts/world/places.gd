class_name Places
extends RefCounted
## The places on the campaign map, built with Arch: walled towns, castles, villages, abbeys, inns,
## ruins and bandit lairs. Each comes in two versions: `lod` 0 with every detail, 1 for far away.
## `ground` (Callable x, z -> y, local units) lets houses sit on the slope instead of floating.

static var cart_arr: Array = []
const DECK := 0.22      # height of a bridge's deck over the banks

## call once on the main thread before building places in worker threads
static func prepare() -> void:
	if cart_arr.is_empty():
		cart_arr = MeshKit.tint(MeshKit.cart(), Color(0.55, 0.34, 0.22)).surface_get_arrays(0)

## arrays from the builders (made in worker threads) into a mesh, on the main thread
static func mesh(arr: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null or (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return m
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m

static func _y(ground: Callable, x: float, z: float) -> float:
	return ground.call(x, z)

static func _at(ground: Callable, x: float, z: float) -> Vector3:
	return Vector3(x, ground.call(x, z), z)

## a walled town: ring of walls with towers and gates, streets to a square with the town hall and a
## church (a domed cathedral in a capital), houses packed inside, a suburb outside the gates.
## On the map (`grand`) it is drawn true to the men: a wider ring, tall walls, many more houses and
## a gate wherever a road comes in (`roads`: the angles they come from).
static func town(seed: int, banner: Color, capital: bool, size: float, ground: Callable, lod := 0, grand := false, roads: Array = []) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st := Arch.begin()
	var R := (12.5 if grand else 7.6) * size
	var n := 22 if grand else 14
	var tall := 1.55 if grand else 1.0
	var ring: Array = []
	for k in n:
		var t := TAU * k / n
		var r := R * rng.randf_range(0.92, 1.06)
		ring.append(Vector2(cos(t) * r, sin(t) * r))
	var gates: Array = [0, n / 2] if not capital else [0, n / 3, 2 * n / 3]
	if grand:
		# the southern gate (where companies draw up), then one for every road, never side by side
		gates = [n / 4]
		for a in roads:
			var g := posmod(int(floor(float(a) / TAU * n)), n)
			var near := false
			for other in gates:
				var apart := absi(int(other) - g)
				if mini(apart, n - apart) < 3:
					near = true
			if not near:
				gates.append(g)
		if gates.size() < 2:
			gates.append(3 * n / 4)
	var wall_col := Arch.C_STONE.lerp(Color(0.8, 0.66, 0.5), rng.randf() * 0.5)
	for k in n:
		var a: Vector2 = ring[k]
		var b: Vector2 = ring[(k + 1) % n]
		if k in gates:
			# a gate between two towers, a gatehouse over the arch
			var mid := (a + b) * 0.5
			var dir := (b - a).normalized()
			var g0 := mid - dir * 0.9
			var g1 := mid + dir * 0.9
			Arch.wall(st, _at(ground, a.x, a.y), _at(ground, g0.x, g0.y), 1.6 * tall, 0.6, wall_col, true, lod == 0)
			Arch.wall(st, _at(ground, g1.x, g1.y), _at(ground, b.x, b.y), 1.6 * tall, 0.6, wall_col, true, lod == 0)
			var gp := _at(ground, mid.x, mid.y)
			var bs := Basis(Vector3.UP, atan2(-dir.y, dir.x))
			var gh := 3.2 * tall
			Arch.block(st, gp + Vector3(0, -0.4, 0), Vector3(2.6, gh, 1.3), bs, wall_col.darkened(0.04), Arch.STONE, Arch.STONE)
			Arch.block(st, gp + bs * Vector3(0, -0.4, -0.66), Vector3(1.0, 1.7 * tall, 0.04), bs, Color(0.08, 0.06, 0.05), Arch.DARK)
			Arch.block(st, gp + bs * Vector3(0, -0.4, 0.66), Vector3(1.0, 1.7 * tall, 0.04), bs, Color(0.08, 0.06, 0.05), Arch.DARK)
			if lod == 0:
				Arch.merlons(st, gp + bs * Vector3(-1.2, gh - 0.4, -0.55), gp + bs * Vector3(1.2, gh - 0.4, -0.55), 0.24, wall_col, true, 0.4)
				Arch.merlons(st, gp + bs * Vector3(-1.2, gh - 0.4, 0.55), gp + bs * Vector3(1.2, gh - 0.4, 0.55), 0.24, wall_col, true, 0.4)
		else:
			Arch.wall(st, _at(ground, a.x, a.y), _at(ground, b.x, b.y), 1.6 * tall, 0.6, wall_col, true, lod == 0)
		var tp := _at(ground, a.x, a.y) + Vector3(0, -0.4, 0)
		if k % 2 == 0:
			Arch.round_tower(st, tp, 0.75 * (1.2 if grand else 1.0), 2.6 * tall, wall_col, Arch.C_ROOF if (k % 4 == 0 or lod == 1) else Color(-1, 0, 0), 10 if lod == 0 else 6)
		else:
			Arch.square_tower(st, tp, 1.3, 2.8 * tall, wall_col, Color(-1, 0, 0) if lod == 0 else Arch.C_ROOF)
	# the square: cobbles, the town hall with its tower, a well, stalls
	var plaza := 2.6 * size
	var pts: Array = []
	for k in 10:
		var t := TAU * k / 10
		pts.append(_at(ground, cos(t) * plaza, sin(t) * plaza) + Vector3(0, 0.04, 0))
	for k in 10:
		var p0: Vector3 = pts[k]
		var p1: Vector3 = pts[(k + 1) % 10]
		var cc := _at(ground, 0, 0) + Vector3(0, 0.04, 0)
		Arch.tri3(st, cc, p0, p1, Color(0.66, 0.6, 0.5), Arch.COBBLE, Color(plaza, plaza, 1, 1), Color(p0.x + 9, p0.z + 9, 1, 1), Color(p1.x + 9, p1.z + 9, 1, 1))
	var hall_a := rng.randf() * TAU
	var hall := Vector2(cos(hall_a), sin(hall_a)) * (plaza + 1.4)
	var proud := 1.3 if grand else 1.0
	Arch.palazzo(st, _at(ground, hall.x, hall.y), -hall_a - PI * 0.5, 0.55 * size * proud, banner, lod == 1)
	var ch_a := hall_a + PI * rng.randf_range(0.7, 1.3)
	var chp := Vector2(cos(ch_a), sin(ch_a)) * (plaza + 2.2 * proud)
	Arch.church(st, _at(ground, chp.x, chp.y), -ch_a + PI * 0.5, 0.55 * size * (1.25 if capital else 1.0) * proud, capital)
	if lod == 0:
		Arch.well(st, _at(ground, 0.6, -0.4), 0.7)
		for k in 3:
			var t := hall_a + PI * 0.5 + k * 0.5
			Arch.stall(st, _at(ground, cos(t) * plaza * 0.7, sin(t) * plaza * 0.7), -t, [Color(0.75, 0.2, 0.15), Color(0.9, 0.85, 0.7), Color(0.25, 0.4, 0.6)][k])
	# houses in rings, leaving streets to the gates and room for the big buildings
	var gate_dirs: Array = []
	for g in gates:
		var gm: Vector2 = ((ring[g] as Vector2) + (ring[(g + 1) % n] as Vector2)) * 0.5
		gate_dirs.append(gm.angle())
	var rr := plaza + 1.3
	var apart := 2.35 if grand else 2.1
	while rr < R - 1.2:
		var circ := TAU * rr
		var count := int(circ / apart)
		for k in count:
			var t := TAU * (k + rng.randf_range(-0.15, 0.15)) / count + rr * 0.3
			var street := false
			for gd in gate_dirs:
				if absf(wrapf(t - gd, -PI, PI)) * rr < 0.9:
					street = true
			var p := Vector2(cos(t), sin(t)) * rr
			if street or p.distance_to(hall) < 2.6 * size * proud or p.distance_to(chp) < 3.4 * size * proud:
				continue
			var floors := 3 if rr < R * 0.55 else (2 if rng.randf() < 0.7 else 1)
			if lod == 0:
				Arch.house(st, _at(ground, p.x, p.y) + Vector3(0, -0.15, 0), -t + PI * 0.5 + rng.randf_range(-0.12, 0.12), rng.randf_range(1.5, 2.1) * (1.08 if grand else 1.0), rng.randf_range(1.2, 1.6), floors, rng)
			else:
				_simple_house(st, _at(ground, p.x, p.y), -t + PI * 0.5, floors, rng)
		rr += 2.1 if grand else 1.85
	# the suburb outside the main gate, and kitchen gardens
	for g in gates:
		var gm2: Vector2 = ((ring[g] as Vector2) + (ring[(g + 1) % n] as Vector2)) * 0.5
		var out := gm2.normalized()
		var side := out.orthogonal()
		for k in (4 if lod == 0 else 2):
			if grand and k > 1:
				break
			var p := gm2 + out * (2.4 + k * 1.9) + side * (2.4 if k % 2 == 0 else -2.4)
			if lod == 0:
				Arch.house(st, _at(ground, p.x, p.y) + Vector3(0, -0.15, 0), -out.angle() + PI * 0.5, rng.randf_range(1.4, 1.8), 1.3, 1 + rng.randi() % 2, rng)
			else:
				_simple_house(st, _at(ground, p.x, p.y), -out.angle() + PI * 0.5, 1, rng)
	# banners on two towers
	for k in [2, n / 2 + 2]:
		var bp: Vector2 = ring[k % n]
		Arch.flag(st, _at(ground, bp.x, bp.y) + Vector3(0, 3.0 * tall, 0), 0.6 * tall, banner)
	return st.commit_to_arrays()

static func _simple_house(st: SurfaceTool, c: Vector3, rot: float, floors: int, rng: RandomNumberGenerator) -> void:
	var b := Basis(Vector3.UP, rot)
	var wall: Color = Arch.PLASTERS[rng.randi() % Arch.PLASTERS.size()]
	var h := 0.4 + floors * 1.15
	Arch.block(st, c + Vector3(0, -0.5, 0), Vector3(1.8, h + 0.5, 1.4), b, wall, Arch.PLASTER, Arch.PLAIN)
	Arch.pyramid(st, c + Vector3(0, h, 0), 1.6, 0.5, Arch.ROOFS[rng.randi() % Arch.ROOFS.size()])

## a castle on its rise: curtain wall with corner towers, a tall keep, a gatehouse, the lord's hall,
## and a hamlet below the walls
static func castle(seed: int, banner: Color, ground: Callable, lod := 0, grand := false) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st := Arch.begin()
	var col := Arch.C_STONE.darkened(rng.randf_range(0.0, 0.1))
	var sides := 5 if rng.randf() < 0.5 else 4
	var R := 7.2 if grand else 5.6
	var tall := 1.4 if grand else 1.0
	if grand:
		sides += 2
	var ring: Array = []
	for k in sides:
		var t := TAU * k / sides + 0.3
		ring.append(Vector2(cos(t), sin(t)) * R * rng.randf_range(0.9, 1.08))
	var base := _y(ground, 0, 0)
	for k in sides:
		var a: Vector2 = ring[k]
		var b: Vector2 = ring[(k + 1) % sides]
		Arch.wall(st, Vector3(a.x, base, a.y), Vector3(b.x, base, b.y), 2.6 * tall, 0.8, col, true, lod == 0)
		Arch.round_tower(st, Vector3(a.x, _y(ground, a.x, a.y) - 0.6, a.y), 1.1, 4.2 * tall + (base - _y(ground, a.x, a.y)), col, Color(-1, 0, 0) if (k % 2 == 0 and lod == 0) else Arch.C_ROOF, 10 if lod == 0 else 6)
	# gatehouse on the first wall
	var g0: Vector2 = ring[0]
	var g1: Vector2 = ring[1]
	var gm := (g0 + g1) * 0.5
	var gd := (g1 - g0).normalized()
	var gb := Basis(Vector3.UP, atan2(-gd.y, gd.x))
	Arch.square_tower(st, Vector3(gm.x, base - 0.4, gm.y), 2.2, 4.4 * tall, col.darkened(0.04), Color(-1, 0, 0) if lod == 0 else Arch.C_ROOF)
	Arch.block(st, Vector3(gm.x, base - 0.4, gm.y) + gb * Vector3(0, 0, 1.12), Vector3(1.1, 1.9 * tall, 0.04), gb, Color(0.08, 0.06, 0.05), Arch.DARK)
	Arch.block(st, Vector3(gm.x, base - 0.4, gm.y) + gb * Vector3(0, 0, -1.12), Vector3(1.1, 1.9 * tall, 0.04), gb, Color(0.08, 0.06, 0.05), Arch.DARK)
	# the keep and the hall
	var kp := Vector3(-0.8, base - 0.3, 0.6)
	Arch.square_tower(st, kp, 3.4 if grand else 2.6, 7.6 * tall, col.lightened(0.03), Color(-1, 0, 0) if lod == 0 else Arch.C_ROOF.darkened(0.1))
	Arch.flag(st, kp + Vector3(0, 7.6 * tall + 0.6, 0), 0.9 * tall, banner)
	if lod == 0:
		Arch.house(st, Vector3(1.8, base - 0.2, -0.6), 0.4, 2.6, 1.8, 2, rng)
		if grand:
			Arch.house(st, Vector3(-1.0, base - 0.2, -3.2), -0.2, 3.4, 1.8, 2, rng)
			Arch.house(st, Vector3(2.8, base - 0.2, 2.6), 1.9, 2.4, 1.6, 1, rng)
			Arch.church(st, Vector3(-3.4, base - 0.2, -0.4), 0.6, 0.4, false)
		Arch.well(st, Vector3(1.4, base, 2.0), 0.7)
		# the hamlet below
		for k in 5:
			var t := atan2(gm.y, gm.x) + rng.randf_range(-0.9, 0.9)
			var d := R + rng.randf_range(2.6, 5.0)
			var p := Vector2(cos(t), sin(t)) * d
			Arch.house(st, _at(ground, p.x, p.y) + Vector3(0, -0.15, 0), -t + PI * 0.5, rng.randf_range(1.4, 1.8), 1.3, 1, rng)
	return st.commit_to_arrays()

## a village: farmhouses with dovecotes, barns, a small church, a well, fences, haystacks
## an angle moved aside until what stands at distance `d` leaves the roads free (`half` each side)
static func _beside(t: float, d: float, roads: Array, half: float) -> float:
	var need := atan(half / maxf(d, 0.1))
	for turn in 3:
		var moved := false
		for a: float in roads:
			var off := angle_difference(a, t)
			if absf(off) < need:
				t = a + (need + 0.04) * (1.0 if off >= 0.0 else -1.0)
				moved = true
		if not moved:
			break
	return t

## `roads` = the angles the roads come in from: nothing is built across them
static func village(seed: int, ground: Callable, lod := 0, grand := false, roads: Array = []) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st := Arch.begin()
	var ch_d := 1.5 if roads.is_empty() else 3.4
	var ch_a := _beside(rng.randf() * TAU, ch_d, roads, 2.6)
	Arch.church(st, _at(ground, cos(ch_a) * ch_d, sin(ch_a) * ch_d), -ch_a, 0.55 if grand else 0.42, false)
	var n := (11 if grand else 6) if lod == 0 else (7 if grand else 4)
	for k in n:
		var t := ch_a + TAU * (k + 1) / (n + 1) + rng.randf_range(-0.2, 0.2)
		var d := rng.randf_range(3.6, 5.6)
		if grand:
			# two circles of homes round the green
			d = rng.randf_range(4.0, 5.0) if k % 2 == 0 else rng.randf_range(7.0, 8.6)
		t = _beside(t, d, roads, 2.5)
		var p := Vector2(cos(t), sin(t)) * d
		if k % 3 == 0:
			Arch.barn(st, _at(ground, p.x, p.y) + Vector3(0, -0.1, 0), -t + rng.randf_range(-0.3, 0.3))
		elif lod == 0:
			Arch.farmhouse(st, _at(ground, p.x, p.y) + Vector3(0, -0.15, 0), -t + PI * 0.5 + rng.randf_range(-0.3, 0.3), rng)
		else:
			_simple_house(st, _at(ground, p.x, p.y), -t, 1, rng)
	if lod == 0:
		var well := Vector2(-0.8, 0.9)
		if not roads.is_empty():
			well = Vector2.from_angle(float(roads[0]) + PI * 0.5) * 2.1
		Arch.well(st, _at(ground, well.x, well.y), 0.6)
		var edge := 3.4 if grand else 0.0
		for k in 3:
			var t := _beside(ch_a + PI + k * 0.9, 6.4 + edge, roads, 4.2)
			var a := Vector2(cos(t), sin(t)) * (6.4 + edge)
			var b := Vector2(cos(t + 0.6), sin(t + 0.6)) * (6.8 + edge)
			Arch.fence(st, _at(ground, a.x, a.y), _at(ground, b.x, b.y))
		for k in 4:
			var t := _beside(ch_a + PI * 0.5 + k * 0.4, 7.4 + edge, roads, 2.0)
			var p := Vector2(cos(t), sin(t)) * (7.4 + edge)
			var c := _at(ground, p.x, p.y)
			Arch.cylinder(st, c, 0.55, 0.6, 8, Color(0.82, 0.7, 0.38), Arch.STRAW)
			Arch.cone(st, c + Vector3(0, 0.6, 0), 0.6, 0.8, 8, Color(0.84, 0.72, 0.4), Arch.STRAW)
	return st.commit_to_arrays()

## an abbey: church with bell tower, the cloister around a garden, the monks' wing, a walled orchard
static func abbey(seed: int, ground: Callable, lod := 0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st := Arch.begin()
	var y := _y(ground, 0, 0)
	Arch.church(st, Vector3(0, y - 0.2, -2.2), 0.0, 0.7, false)
	# cloister: four low wings with tiled lean-to roofs around a green square
	var wall := Color(0.9, 0.86, 0.78)
	for q in 4:
		var b := Basis(Vector3.UP, q * PI * 0.5)
		var c := Vector3(3.6, y - 0.2, 1.6) + b * Vector3(0, 0, 2.0)
		Arch.block(st, c, Vector3(4.2, 1.5, 0.9), b, wall, Arch.BLANK if lod == 1 else Arch.PLASTER, Arch.PLAIN)
		Arch.block(st, c + Vector3(0, 1.5, 0), Vector3(4.4, 0.12, 1.2), b, Arch.C_ROOF, Arch.TILES, Arch.TILES)
		if lod == 0:
			for k in 5:
				Arch.block(st, c + b * Vector3(-1.8 + k * 0.9, 0, -0.62), Vector3(0.14, 1.5, 0.14), b, wall.lightened(0.05), Arch.PLAIN, Arch.PLAIN)
	Arch.block(st, Vector3(3.6, y - 0.15, 1.6), Vector3(3.0, 0.2, 3.0), Basis.IDENTITY, Color(0.3, 0.44, 0.18), Arch.PLAIN, Arch.PLAIN)
	Arch.well(st, Vector3(3.6, y, 1.6), 0.5)
	# the monks' house with two floors
	Arch.block(st, Vector3(6.6, y - 0.3, 1.6), Vector3(1.8, 3.0, 4.4), Basis.IDENTITY, wall, Arch.PLASTER)
	Arch.gable(st, Vector3(6.6, y + 2.7, 1.6), 4.4, 1.8, 0.8, Basis(Vector3.UP, PI * 0.5), Arch.C_ROOF, wall)
	if lod == 0:
		# a walled orchard and a vegetable garden in rows
		var g := Vector3(-3.4, y, 3.0)
		for k in 4:
			var b2 := Basis(Vector3.UP, k * PI * 0.5)
			var a := g + b2 * Vector3(-2.2, 0, 2.2)
			var e := g + b2 * Vector3(2.2, 0, 2.2)
			Arch.block(st, (a + e) * 0.5 + Vector3(0, -0.3, 0), Vector3(4.4, 1.0, 0.3), b2, Arch.C_STONE_D, Arch.RUBBLE, Arch.RUBBLE)
		for k in 5:
			Arch.block(st, g + Vector3(-1.6 + k * 0.8, -0.1, 0), Vector3(0.4, 0.2, 3.4), Basis.IDENTITY, Color(0.36, 0.28, 0.18) if k % 2 == 0 else Color(0.3, 0.46, 0.18), Arch.PLAIN, Arch.PLAIN)
	return st.commit_to_arrays()

## a coaching inn: the inn with a sign, a stable, a walled yard with a cart, a well
static func inn(seed: int, ground: Callable, lod := 0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st := Arch.begin()
	var y := _y(ground, 0, 0)
	Arch.house(st, Vector3(0, y - 0.2, 0), 0.0, 3.4, 2.4, 2, rng)
	Arch.barn(st, Vector3(3.6, y - 0.1, 1.2), PI * 0.5)
	# the sign on its bracket
	Arch.block(st, Vector3(-1.8, y + 1.9, -1.3), Vector3(0.9, 0.06, 0.06), Basis.IDENTITY, Arch.C_WOOD, Arch.PLAIN)
	Arch.block(st, Vector3(-2.1, y + 1.4, -1.3), Vector3(0.6, 0.45, 0.06), Basis.IDENTITY, Color(0.82, 0.64, 0.28), Arch.PLAIN)
	if lod == 0:
		Arch.well(st, Vector3(1.6, y, -2.4), 0.6)
		for k in 3:
			var b := Basis(Vector3.UP, k * PI * 0.5 + PI)
			var a := Vector3(1.4, y, 0.4) + b * Vector3(-2.6, 0, 2.6)
			var e := Vector3(1.4, y, 0.4) + b * Vector3(2.6, 0, 2.6)
			Arch.block(st, (a + e) * 0.5 + Vector3(0, -0.3, 0), Vector3(5.2, 1.1, 0.3), b, Arch.C_STONE_D, Arch.RUBBLE, Arch.RUBBLE)
		Arch.append_arrays(st, cart_arr, Transform3D(Basis(Vector3.UP, 0.6).scaled(Vector3.ONE * 0.7), Vector3(2.6, y, -1.6)))
	return st.commit_to_arrays()

## a ruin: a broken tower, fallen walls in a ring, rubble, a toppled column
static func ruin(seed: int, ground: Callable, lair: bool, lod := 0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st := Arch.begin()
	var y := _y(ground, 0, 0)
	for k in 6:
		var a := TAU * k / 6.0
		var b := TAU * (k + 0.75) / 6.0
		Arch.ruin_wall(st, Vector3(cos(a) * 3.2, y - 0.3, sin(a) * 3.2), Vector3(cos(b) * 3.2, y - 0.3, sin(b) * 3.2), rng.randf_range(1.0, 3.0), 0.6, rng)
	Arch.cylinder(st, Vector3(0.4, y - 0.3, -0.4), 1.2, 4.4, 10 if lod == 0 else 6, Arch.C_STONE.darkened(0.08), Arch.RUBBLE, PI * 1.3, 0.4)
	if lod == 0:
		for k in 8:
			var p := Vector3(rng.randf_range(-4, 4), y - 0.1, rng.randf_range(-4, 4))
			Arch.block(st, p, Vector3(rng.randf_range(0.3, 0.7), rng.randf_range(0.2, 0.4), rng.randf_range(0.3, 0.6)), Basis(Vector3.UP, rng.randf() * TAU), Arch.C_STONE_D, Arch.RUBBLE, Arch.RUBBLE)
		Arch.block(st, Vector3(-2.0, y, 1.8), Vector3(2.4, 0.4, 0.4), Basis(Vector3.UP, 0.4), Color(0.86, 0.84, 0.78), Arch.PLAIN, Arch.PLAIN)
	if lair:
		# bandits camp in the ruin: tents, a palisade, a fire
		Arch.palisade(st, Vector3(0, y - 0.2, 0), 5.4, 0.0)
		Arch.tent(st, Vector3(-1.6, y - 0.1, 1.0), 0.5, Color(0.5, 0.42, 0.3))
		Arch.tent(st, Vector3(1.8, y - 0.1, 1.6), -0.7, Color(0.42, 0.38, 0.3))
		Arch.campfire(st, Vector3(0.2, y - 0.05, 1.6))
	return st.commit_to_arrays()

## places of work: a mine in the rock, a marble quarry, salt pans, a sawmill, a water mill
static func work(kind: String, seed: int, ground: Callable, lod := 0) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st := Arch.begin()
	var y := _y(ground, 0, 0)
	match kind:
		"miniera":
			# the mouth of the gallery in a rock face, timber frame, spoil heap, carts on rails, a shed
			Arch.block(st, Vector3(0, y - 0.5, -2.2), Vector3(5.0, 3.6, 2.4), Basis.IDENTITY, Color(0.5, 0.47, 0.42), Arch.RUBBLE, Arch.RUBBLE)
			Arch.block(st, Vector3(0, y - 0.2, -0.98), Vector3(1.4, 1.7, 0.05), Basis.IDENTITY, Color(0.05, 0.04, 0.04), Arch.DARK)
			for sx in [-0.75, 0.75]:
				Arch.block(st, Vector3(sx, y - 0.2, -0.9), Vector3(0.2, 1.9, 0.2), Basis.IDENTITY, Arch.C_WOOD, Arch.WOOD)
			Arch.block(st, Vector3(0, y + 1.6, -0.9), Vector3(1.9, 0.22, 0.24), Basis.IDENTITY, Arch.C_WOOD, Arch.WOOD)
			Arch.cone(st, Vector3(2.6, y - 0.3, 1.2), 1.8, 1.4, 8, Color(0.42, 0.38, 0.34), Arch.RUBBLE)
			if lod == 0:
				for k in 2:
					Arch.block(st, Vector3(-0.2 + k * 0.4, y - 0.05, 0.4 + k * 1.2), Vector3(0.06, 0.04, 1.3), Basis.IDENTITY, Color(0.3, 0.3, 0.32), Arch.PLAIN)
				Arch.block(st, Vector3(0, y + 0.1, 1.2), Vector3(0.7, 0.5, 0.9), Basis.IDENTITY, Arch.C_WOOD, Arch.WOOD, Arch.WOOD, Color(0.36, 0.3, 0.26))
			Arch.block(st, Vector3(-2.8, y - 0.1, 1.0), Vector3(2.2, 1.6, 1.8), Basis.IDENTITY, Arch.C_WOOD.lightened(0.05), Arch.WOOD)
			Arch.gable(st, Vector3(-2.8, y + 1.5, 1.0), 2.2, 1.8, 0.7, Basis.IDENTITY, Arch.C_ROOF.darkened(0.1), Arch.C_WOOD, Arch.WOOD)
		"cava":
			# white terraces cut into the hill, blocks waiting, a wooden crane
			for k in 4:
				Arch.block(st, Vector3(0, y - 0.6 + k * 0.9, -1.0 - k * 1.1), Vector3(6.0 - k * 0.8, 0.95, 2.4), Basis.IDENTITY, Color(0.9, 0.88, 0.84), Arch.STONE, Arch.STONE)
			for k in 5 if lod == 0 else 2:
				Arch.block(st, Vector3(rng.randf_range(-2.5, 2.5), y - 0.05, rng.randf_range(1.0, 3.0)), Vector3(0.8, 0.6, 0.6), Basis(Vector3.UP, rng.randf()), Color(0.92, 0.9, 0.86), Arch.STONE, Arch.STONE)
			Arch.block(st, Vector3(2.6, y - 0.1, 1.2), Vector3(0.22, 3.6, 0.22), Basis.IDENTITY, Arch.C_WOOD, Arch.WOOD)
			Arch.block(st, Vector3(1.8, y + 3.3, 1.2), Vector3(2.0, 0.16, 0.16), Basis.IDENTITY, Arch.C_WOOD, Arch.WOOD)
		"saline":
			# a grid of shallow pans, white heaps of salt, a low warehouse
			for i in 4:
				for j in 3:
					var p := Vector3(-3.0 + i * 2.0, y - 0.05, -2.0 + j * 2.0)
					Arch.block(st, p + Vector3(0, -0.1, 0), Vector3(1.9, 0.18, 1.9), Basis.IDENTITY, Color(0.55, 0.5, 0.42), Arch.PLAIN)
					Arch.block(st, p + Vector3(0, -0.02, 0), Vector3(1.6, 0.12, 1.6), Basis.IDENTITY, Color(0.62, 0.74, 0.78) if (i + j) % 2 == 0 else Color(0.86, 0.86, 0.84), Arch.PLAIN)
			for k in 3:
				Arch.cone(st, Vector3(-2.5 + k * 1.6, y - 0.05, 4.0), 0.7, 0.8, 8, Color(0.96, 0.96, 0.94), Arch.PLAIN)
			Arch.block(st, Vector3(4.6, y - 0.2, 0), Vector3(1.6, 1.6, 4.0), Basis.IDENTITY, Arch.PLASTERS[1], Arch.PLASTER)
			Arch.gable(st, Vector3(4.6, y + 1.4, 0), 4.0, 1.6, 0.6, Basis(Vector3.UP, PI * 0.5), Arch.C_ROOF, Arch.PLASTERS[1])
		"segheria":
			# a mill house by the stream with its wheel, stacks of logs and planks
			Arch.block(st, Vector3(0, y - 0.3, 0), Vector3(3.2, 2.4, 2.4), Basis.IDENTITY, Arch.C_WOOD, Arch.WOOD)
			Arch.gable(st, Vector3(0, y + 2.1, 0), 3.2, 2.4, 1.0, Basis.IDENTITY, Arch.C_ROOF.darkened(0.15), Arch.C_WOOD, Arch.WOOD)
			Arch.cylinder(st, Vector3(1.7, y + 0.8, 0), 1.0, 0.3, 10 if lod == 0 else 6, Arch.C_WOOD.darkened(0.2), Arch.WOOD)
			for k in 3 if lod == 0 else 1:
				for q in 3:
					Arch.cylinder(st, Vector3(-3.0 + q * 0.5, y + 0.25 + k * 0.45, 1.8), 0.22, 0.02, 6, Arch.C_WOOD, Arch.PLAIN)
					Arch.block(st, Vector3(-2.5, y + 0.25 + k * 0.45 - 0.22, 1.8), Vector3(1.8, 0.44, 0.05), Basis.IDENTITY, Arch.C_WOOD.darkened(0.1), Arch.WOOD)
		_:
			# a water mill: stone house, a big wheel, the millrace
			Arch.block(st, Vector3(0, y - 0.4, 0), Vector3(3.0, 3.0, 2.6), Basis.IDENTITY, Arch.C_STONE, Arch.STONE)
			Arch.hip(st, Vector3(0, y + 2.6, 0), 3.0, 2.6, 0.9, Basis.IDENTITY, Arch.C_ROOF)
			for k in (8 if lod == 0 else 4):
				var t := TAU * k / (8.0 if lod == 0 else 4.0)
				Arch.block(st, Vector3(1.75, y + 1.0 + sin(t) * 1.1, cos(t) * 1.1), Vector3(0.3, 0.12, 0.5), Basis(Vector3.RIGHT, -t), Arch.C_WOOD, Arch.WOOD)
			Arch.cylinder(st, Vector3(1.75, y + 1.0, 0), 0.18, 0.02, 6, Color(0.2, 0.18, 0.16), Arch.PLAIN)
			Arch.block(st, Vector3(2.4, y - 0.3, 0), Vector3(1.0, 0.3, 4.0), Basis.IDENTITY, Color(0.3, 0.45, 0.55), Arch.PLAIN)
			Arch.block(st, Vector3(-2.2, y - 0.2, 1.2), Vector3(1.4, 1.2, 1.4), Basis.IDENTITY, Arch.C_WOOD, Arch.WOOD)
	return st.commit_to_arrays()

## a merchant ship at the pier of a port: hull, deck, mast with a furled sail, a pier of planks
static func port(seed: int, banner: Color) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st := Arch.begin()
	for k in 6:
		Arch.block(st, Vector3(0, -0.6, -1.0 - k * 1.2), Vector3(1.4, 0.9, 1.15), Basis.IDENTITY, Arch.C_WOOD, Arch.WOOD, Arch.WOOD)
	for k in 3:
		Arch.block(st, Vector3(0.75, -1.4, -1.6 - k * 2.4), Vector3(0.18, 1.6, 0.18), Basis.IDENTITY, Arch.C_WOOD.darkened(0.2), Arch.WOOD)
	var hull := Color(0.4, 0.27, 0.18)
	var sx := 2.6
	Arch.block(st, Vector3(sx, -0.9, -4.0), Vector3(1.8, 1.2, 6.0), Basis.IDENTITY, hull, Arch.WOOD, Arch.WOOD, hull.lightened(0.1))
	Arch.block(st, Vector3(sx, -0.6, -7.4), Vector3(1.2, 0.9, 1.2), Basis(Vector3.UP, PI * 0.25), hull, Arch.WOOD, Arch.WOOD)
	Arch.block(st, Vector3(sx, 0.3, -1.6), Vector3(1.6, 0.8, 1.4), Basis.IDENTITY, hull.lightened(0.05), Arch.WOOD, Arch.WOOD)
	Arch.block(st, Vector3(sx, 0.3, -4.2), Vector3(0.16, 5.5, 0.16), Basis.IDENTITY, Arch.C_WOOD, Arch.PLAIN)
	Arch.block(st, Vector3(sx, 4.6, -4.2), Vector3(3.6, 0.12, 0.12), Basis.IDENTITY, Arch.C_WOOD, Arch.PLAIN)
	Arch.block(st, Vector3(sx, 4.1, -4.2), Vector3(3.2, 0.5, 0.3), Basis.IDENTITY, Color(0.9, 0.86, 0.74), Arch.PLAIN)
	Arch.flag(st, Vector3(sx, 5.8, -4.2), 0.6, banner)
	for k in 3:
		Arch.block(st, Vector3(-0.2 + rng.randf() * 0.4, 0.0, -1.5 - k * 0.9), Vector3(0.5, 0.45, 0.5), Basis(Vector3.UP, rng.randf()), Arch.C_WOOD.lightened(0.1), Arch.WOOD, Arch.WOOD)
	return st.commit_to_arrays()

## a ship under way, bow toward -z, riding at sea level: feluca with one slanting sail, cocca with
## a square one, carracks with three masts and raised castles; black sails for pirates
static func ship(kind: String, banner: Color, sail := Color(0.93, 0.89, 0.77)) -> Array:
	var st := Arch.begin()
	var hull := Color(0.42, 0.28, 0.18)
	var long := 7.0 if kind == "feluca" else (9.0 if kind == "cocca" else 11.5)
	var wide := 1.8 if kind == "feluca" else (2.6 if kind == "cocca" else 3.2)
	var deep := 1.0 if kind == "feluca" else (1.5 if kind == "cocca" else 1.9)
	# the hull in three steps, so that bow and stern draw in
	Arch.block(st, Vector3(0, -0.5, 0.0), Vector3(wide, deep, long * 0.6), Basis.IDENTITY, hull, Arch.WOOD, Arch.WOOD, hull.lightened(0.14))
	for end: float in [-1.0, 1.0]:
		Arch.block(st, Vector3(0, -0.35, end * long * 0.38), Vector3(wide * 0.74, deep * 0.9, long * 0.18), Basis.IDENTITY, hull, Arch.WOOD, Arch.WOOD, hull.lightened(0.1))
		Arch.block(st, Vector3(0, -0.2, end * long * 0.5), Vector3(wide * 0.34, deep * 0.8, long * 0.1), Basis(Vector3.UP, PI * 0.25), hull.darkened(0.08), Arch.WOOD, Arch.WOOD)
	for side: float in [-1.0, 1.0]:
		Arch.block(st, Vector3(side * wide * 0.52, deep - 0.55, 0.0), Vector3(0.14, 0.34, long * 0.62), Basis.IDENTITY, hull.darkened(0.2), Arch.WOOD)
	if kind != "feluca":
		Arch.block(st, Vector3(0, deep - 0.5, long * 0.3), Vector3(wide * 0.92, 0.9, long * 0.24), Basis.IDENTITY, hull.lightened(0.06), Arch.WOOD, Arch.WOOD, hull.lightened(0.16))
	if kind == "caracca":
		Arch.block(st, Vector3(0, deep - 0.5, -long * 0.33), Vector3(wide * 0.8, 0.8, long * 0.18), Basis.IDENTITY, hull.lightened(0.06), Arch.WOOD, Arch.WOOD, hull.lightened(0.16))
	var masts: Array = [0.0] if kind != "caracca" else [-long * 0.24, 0.02 * long, long * 0.26]
	for i in masts.size():
		var z: float = masts[i]
		var tall := (6.0 if kind == "feluca" else 7.4) * (1.0 if masts.size() == 1 or i == 1 else 0.8)
		Arch.block(st, Vector3(0, deep - 0.5, z), Vector3(0.18, tall, 0.18), Basis.IDENTITY, Arch.C_WOOD, Arch.PLAIN)
		if kind == "feluca" or (kind == "caracca" and i == 2):
			# a lateen sail: a slanting yard and its cloth stepping down along it
			var slant := Basis(Vector3.RIGHT, -0.7)
			Arch.block(st, Vector3(0, deep + tall * 0.42, z + tall * 0.24), Vector3(0.12, tall * 0.9, 0.12), slant, Arch.C_WOOD, Arch.PLAIN)
			for k in 5:
				var h := tall * 0.62 * (1.0 - k / 6.0)
				Arch.block(st, Vector3(0.06, deep + 0.3, z - tall * 0.2 + k * tall * 0.13), Vector3(0.1, h * (0.35 + k * 0.16), tall * 0.13), Basis.IDENTITY, sail, Arch.PLAIN)
		else:
			var wdt := wide * 1.55 * (1.0 if i == 1 or masts.size() == 1 else 0.82)
			Arch.block(st, Vector3(0, deep - 0.5 + tall * 0.88, z - 0.16), Vector3(wdt * 1.1, 0.14, 0.14), Basis.IDENTITY, Arch.C_WOOD, Arch.PLAIN)
			# the belly of the sail, in strips
			for k in 5:
				var f := k / 4.0
				var bulge := sin(f * PI) * 0.5
				Arch.block(st, Vector3(0, deep - 0.5 + tall * (0.34 + 0.52 * f), z - 0.22 - bulge), Vector3(wdt * (0.9 + 0.1 * f), tall * 0.115, 0.1), Basis.IDENTITY,
					sail if k != 2 else banner.lerp(sail, 0.15), Arch.PLAIN)
		if masts.size() == 1 or i == 1:
			Arch.flag(st, Vector3(0, deep - 0.5 + tall + 0.7, z), 0.8, banner)
	return st.commit_to_arrays()

## stone bridges where the roads cross the rivers (one mesh for all)
static func bridges(list: Array, ground: Callable) -> Array:
	var st := Arch.begin()
	for b in list:
		var p: Vector2 = b["p"]
		var d: Vector2 = b["dir"]
		var w := float(b["w"]) * 2.0 + 3.0
		var y := maxf(float(ground.call(p.x, p.y)), 0.0) + DECK
		var rot := atan2(-d.y, d.x)
		var bs := Basis(Vector3.UP, rot)
		Arch.block(st, Vector3(p.x, y - 0.4, p.y), Vector3(w, 0.4, 2.0), bs, Arch.C_STONE, Arch.STONE, Arch.COBBLE, Color(0.62, 0.58, 0.5))
		for sx in [-1.0, 1.0]:
			Arch.block(st, Vector3(p.x, y, p.y) + bs * Vector3(0, 0, sx * 0.92), Vector3(w, 0.22, 0.16), bs, Arch.C_STONE.darkened(0.05), Arch.STONE, Arch.STONE)
		Arch.block(st, Vector3(p.x, y - 1.6, p.y), Vector3(0.9, 1.3, 2.0), bs, Arch.C_STONE.darkened(0.1), Arch.STONE)
	return st.commit_to_arrays()

## a company on the march: a leader on horseback with his banner and men on foot behind him
static func party(kind: String, col: Color, look := {}) -> ArrayMesh:
	var st := Sculpt.new()
	var layout: Array = []
	match kind:
		"player", "clan":
			layout = [["captain", Vector3(0, 0, -0.6)], ["knight", Vector3(-1.2, 0, 0.4)], ["sword", Vector3(1.0, 0, 0.5)], ["spear", Vector3(-0.4, 0, 1.4)], ["archer", Vector3(0.8, 0, 1.6)]]
		"lord":
			layout = [["knight", Vector3(0, 0, -0.6)], ["knight", Vector3(-1.2, 0, 0.5)], ["halberd", Vector3(1.0, 0, 0.5)], ["pike", Vector3(-0.3, 0, 1.5)], ["xbow", Vector3(0.9, 0, 1.6)]]
		"villagers":
			layout = [["militia", Vector3(0, 0, -0.4)], ["militia", Vector3(-0.9, 0, 0.5)], ["militia", Vector3(0.8, 0, 0.6)]]
		"caravan":
			layout = [["cart", Vector3(0, 0, 0)], ["cav", Vector3(-1.4, 0, -1.4)], ["spear", Vector3(1.2, 0, 1.6)]]
		_:
			layout = [["sword", Vector3(0, 0, -0.5)], ["archer", Vector3(-0.9, 0, 0.5)], ["sword", Vector3(0.9, 0, 0.6)], ["militia", Vector3(0, 0, 1.4)]]
	for f in layout:
		var mesh: ArrayMesh = MeshKit.cart() if f[0] == "cart" else MeshKit.soldier(f[0])
		if f[0] == "captain" and not look.is_empty():
			mesh = HeroFigure.rider(look, false)
		st.append_mesh(mesh, Transform3D(Basis.IDENTITY, f[1]))
	if kind != "caravan":
		var banner: ArrayMesh = MeshKit.flag() if look.is_empty() else HeroFigure.flag(look)
		st.append_mesh(banner, Transform3D(Basis.IDENTITY.scaled(Vector3(0.75, 0.75, 0.75)), Vector3(0.6, 0, -0.2)))
	return MeshKit.tint(st.commit(), col)

# ---------------------------------------------------------------- fields (same layout as land.gdshader)

static func _fract(x: float) -> float:
	return x - floor(x)

## the same hash as hash12 in shaders/noise.gdshaderinc
static func hash12(p: Vector2) -> float:
	var a := _fract(p.x * 0.1031)
	var b := _fract(p.y * 0.1031)
	var c := _fract(p.x * 0.1031)
	var d := a * (b + 33.33) + b * (c + 33.33) + c * (a + 33.33)
	a += d; b += d; c += d
	return _fract((a + b) * c)

const FIELD := Vector2(7.0, 4.2)

## the plot under a point: [kind, region angle, cell] (kinds: wheat, young, plough, fallow, vines, orchard)
static func field_at(p: Vector2) -> Array:
	var ang := hash12(Vector2(floor(p.x / 60.0), floor(p.y / 60.0))) * PI
	var co := cos(ang)
	var si := sin(ang)
	var q := Vector2(co * p.x + si * p.y, -si * p.x + co * p.y)
	var cell := Vector2(floor(q.x / FIELD.x), floor(q.y / FIELD.y))
	var id := hash12(cell + Vector2(0.5, 0.5))
	var kind := "wheat" if id < 0.25 else ("young" if id < 0.45 else ("plough" if id < 0.62 else ("fallow" if id < 0.78 else ("vines" if id < 0.9 else "orchard"))))
	return [kind, ang, cell]

## a point of a plot, from plot coordinates (0..1 across, 0..1 along) back to the map
static func field_point(ang: float, cell: Vector2, fx: float, fy: float) -> Vector2:
	var q := Vector2((cell.x + fx) * FIELD.x, (cell.y + fy) * FIELD.y)
	var co := cos(ang)
	var si := sin(ang)
	return Vector2(co * q.x - si * q.y, si * q.x + co * q.y)
