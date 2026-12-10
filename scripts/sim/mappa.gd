class_name Mappa
extends RefCounted
## The shape of the campaign world: one great land with its ranges, lakes and islets off the
## coast, every settlement reachable on foot, and the grid the parties find their way on.
## Pure: everything follows from the seed and is rebuilt on load (never saved).

const NG := 361
const CELL := 4.0                 # map units between two grid points (1440 / 360)
const LOW := 0.0                  # passable land lies between LOW and HIGH
const HIGH := 0.62
const BIG := 160                  # a cut-off piece of land this large is joined to the mainland

# ---------------------------------------------------------------- heights

static func heights(seed: int) -> PackedFloat32Array:
	var warp := _noise(seed + 3, 0.0036, 3)
	var coast := _noise(seed + 31, 0.0105, 4)
	var hills := _noise(seed, 0.0072, 4)
	var ridge := _noise(seed + 17, 0.0040, 3)
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	var lake := _noise(seed + 47, 0.0095, 2)
	var out := PackedFloat32Array()
	out.resize(NG * NG)
	for j in NG:
		for i in NG:
			var x := i * CELL
			var y := j * CELL
			var dx := x / (Campaign.SIZE * 0.5) - 1.0
			var dy := y / (Campaign.SIZE * 0.5) - 1.0
			var wx := dx + warp.get_noise_2d(x, y) * 0.24
			var wy := dy + warp.get_noise_2d(x + 700.0, y + 1300.0) * 0.24
			var d := sqrt(wx * wx + wy * wy) + coast.get_noise_2d(x, y) * 0.17
			# one continent: solid inside, a ragged coast, open sea around
			var land := 1.0 - smoothstep(0.78, 1.04, d)
			var h := lerpf(-0.24, 0.17, land) + hills.get_noise_2d(x, y) * 0.17 * land
			var inland := smoothstep(0.55, 0.95, land)
			var r := ridge.get_noise_2d(x, y)
			h += maxf(0.0, r - 0.42) * 1.15 * inland
			var l := lake.get_noise_2d(x, y)
			if l < -0.5 and inland > 0.8 and h < 0.3:
				h -= (-0.5 - l) * 1.1
			# the very edge of the map is always sea
			var rim := maxf(absf(dx), absf(dy))
			if rim > 0.93:
				h = minf(h, lerpf(h, -0.2, (rim - 0.93) / 0.05))
			out[j * NG + i] = h
	return out

static func _noise(s: int, freq: float, oct: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = s
	n.frequency = freq
	n.fractal_octaves = oct
	return n

# ---------------------------------------------------------------- connectivity

static func _walk(h: float) -> bool:
	return h > LOW and h < HIGH

## pieces of walkable land: [labels per cell, size of each label]
static func components(h: PackedFloat32Array) -> Array:
	var lab := PackedInt32Array()
	lab.resize(NG * NG)
	lab.fill(-1)
	var sizes: Array = []
	var stack := PackedInt32Array()
	for start in NG * NG:
		if lab[start] >= 0 or not _walk(h[start]):
			continue
		var id := sizes.size()
		var n := 0
		stack.clear()
		stack.append(start)
		lab[start] = id
		while not stack.is_empty():
			var k := stack[stack.size() - 1]
			stack.remove_at(stack.size() - 1)
			n += 1
			var i := k % NG
			var j := k / NG
			# straight neighbours only: a diagonal gap between two seas is not a way through
			if i > 0 and lab[k - 1] < 0 and _walk(h[k - 1]):
				lab[k - 1] = id
				stack.append(k - 1)
			if i < NG - 1 and lab[k + 1] < 0 and _walk(h[k + 1]):
				lab[k + 1] = id
				stack.append(k + 1)
			if j > 0 and lab[k - NG] < 0 and _walk(h[k - NG]):
				lab[k - NG] = id
				stack.append(k - NG)
			if j < NG - 1 and lab[k + NG] < 0 and _walk(h[k + NG]):
				lab[k + NG] = id
				stack.append(k + NG)
		sizes.append(n)
	return [lab, sizes]

## joins every sizeable piece of land to the mainland: an isthmus across water, a pass through
## the mountains
static func connect_land(h: PackedFloat32Array) -> PackedFloat32Array:
	var comp := components(h)
	var lab: PackedInt32Array = comp[0]
	var sizes: Array = comp[1]
	if sizes.is_empty():
		return h
	var main := 0
	for i in sizes.size():
		if sizes[i] > sizes[main]:
			main = i
	var shore := PackedInt32Array()      # mainland cells on its edge
	var edges := {}                      # label -> edge cells
	for k in NG * NG:
		var l := lab[k]
		if l < 0 or (l != main and sizes[l] < BIG):
			continue
		var i := k % NG
		var j := k / NG
		if i == 0 or j == 0 or i == NG - 1 or j == NG - 1:
			continue
		if lab[k - 1] != l or lab[k + 1] != l or lab[k - NG] != l or lab[k + NG] != l:
			if l == main:
				shore.append(k)
			else:
				if not edges.has(l):
					edges[l] = PackedInt32Array()
				edges[l].append(k)
	var a := AStarGrid2D.new()
	a.region = Rect2i(0, 0, NG, NG)
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	a.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	a.update()
	for k in NG * NG:
		var v := h[k]
		var w := 1.0
		if v <= LOW:
			w = 6.0 + minf(14.0, -v * 80.0)
		elif v >= HIGH:
			w = 5.0 + (v - HIGH) * 30.0
		a.set_point_weight_scale(Vector2i(k % NG, k / NG), w)
	for l in edges:
		var best_a := -1
		var best_b := -1
		var bd := 1 << 30
		var el: PackedInt32Array = edges[l]
		for p in range(0, el.size(), 3):
			var pk := el[p]
			var pi := pk % NG
			var pj := pk / NG
			for q in range(0, shore.size(), 3):
				var sk := shore[q]
				var d := (pi - sk % NG) * (pi - sk % NG) + (pj - sk / NG) * (pj - sk / NG)
				if d < bd:
					bd = d
					best_a = pk
					best_b = sk
		if best_a < 0:
			continue
		var path := a.get_id_path(Vector2i(best_a % NG, best_a / NG), Vector2i(best_b % NG, best_b / NG))
		for c in path:
			for oy in range(-2, 3):
				for ox in range(-2, 3):
					if ox * ox + oy * oy > 5:
						continue
					var i := clampi(c.x + ox, 1, NG - 2)
					var j := clampi(c.y + oy, 1, NG - 2)
					var k := j * NG + i
					var core := ox * ox + oy * oy <= 2
					if h[k] <= LOW:
						h[k] = 0.05 if core else maxf(h[k], 0.015)
					elif h[k] >= HIGH:
						h[k] = 0.54 if core else minf(h[k], 0.6)
	return h

# ---------------------------------------------------------------- finding the way

## the walkable mainland mask and the marching grid (rebuilt after the roads are laid)
static func build_nav(c: Campaign) -> void:
	var comp := components(c.heights)
	var lab: PackedInt32Array = comp[0]
	var sizes: Array = comp[1]
	var main := 0
	for i in sizes.size():
		if sizes[i] > sizes[main]:
			main = i
	c.land = PackedByteArray()
	c.land.resize(NG * NG)
	for k in NG * NG:
		c.land[k] = 1 if lab[k] == main else 0
	var a := AStarGrid2D.new()
	a.region = Rect2i(0, 0, NG, NG)
	a.cell_size = Vector2(CELL, CELL)
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	a.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.update()
	for k in NG * NG:
		var id := Vector2i(k % NG, k / NG)
		if c.land[k] == 0:
			a.set_point_solid(id, true)
			continue
		var h := c.heights[k]
		var w := 1.0
		if h > 0.45:
			w = 1.45
		elif h > 0.32:
			w = 1.2
		var r := Strade.on_road(c, id.x * CELL, id.y * CELL)
		if r == 2:
			w = 0.74
		elif r == 1:
			w = 0.87
		if w != 1.0:
			a.set_point_weight_scale(id, w)
	c.nav = a

static func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int(round(p.x / CELL)), 0, NG - 1), clampi(int(round(p.y / CELL)), 0, NG - 1))

static func reachable(c: Campaign, x: float, y: float) -> bool:
	if c.land.is_empty():
		return c.passable(x, y)
	var id := cell_of(Vector2(x, y))
	return c.land[id.y * NG + id.x] == 1 and c.passable(x, y)

## the nearest point of the mainland to p
static func snap(c: Campaign, p: Vector2) -> Vector2:
	if reachable(c, p.x, p.y):
		return p
	var id := cell_of(p)
	for r in range(1, 80):
		var best := Vector2(-1, -1)
		var bd := INF
		for o in range(-r, r + 1):
			for q in [Vector2i(o, -r), Vector2i(o, r), Vector2i(-r, o), Vector2i(r, o)]:
				var n: Vector2i = id + q
				if n.x < 1 or n.y < 1 or n.x >= NG - 1 or n.y >= NG - 1 or c.land[n.y * NG + n.x] == 0:
					continue
				var w := Vector2(n) * CELL
				var d := w.distance_squared_to(p)
				if d < bd and c.passable(w.x, w.y):
					bd = d
					best = w
		if best.x >= 0.0:
			return best
	return p

## can you walk from a to b in a straight line
static func clear_line(c: Campaign, a: Vector2, b: Vector2) -> bool:
	var d := a.distance_to(b)
	var n := int(d / 2.5) + 1
	for k in range(1, n + 1):
		var q := a.lerp(b, float(k) / n)
		if not c.passable(q.x, q.y):
			return false
	return true

## the way from a to b round seas and peaks, as waypoints (empty if none)
static func path(c: Campaign, a: Vector2, b: Vector2) -> Array:
	if c.nav == null:
		return []
	var from := cell_of(snap(c, a))
	var to := cell_of(snap(c, b))
	var pts: PackedVector2Array = c.nav.get_point_path(from, to, true)
	if pts.size() < 2:
		return []
	# pull the string: keep only the corners
	var out: Array = []
	var k := 0
	while k < pts.size() - 1:
		var far := k + 1
		var step := mini(pts.size() - 1, k + 8)
		for q in range(step, k + 1, -1):
			if clear_line(c, pts[k], pts[q]):
				far = q
				break
		out.append([pts[far].x, pts[far].y])
		k = far
	return out

## marching distance between two points, in map units
static func distance(c: Campaign, a: Vector2, b: Vector2) -> float:
	if clear_line(c, a, b):
		return a.distance_to(b)
	var p := path(c, a, b)
	if p.is_empty():
		return a.distance_to(b) * 1.5
	var prev := a
	var d := 0.0
	for q in p:
		var v := Vector2(q[0], q[1])
		d += prev.distance_to(v)
		prev = v
	return d
