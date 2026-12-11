class_name Mappa
extends RefCounted
## The shape of the campaign world: a planet unrolled on a cylinder (east and west meet, north
## and south end in the ice), with its continents and great islands, their climates, every
## settlement reachable on foot within its own land, and the grid the parties find their way on.
## Pure: everything follows from the seed and is rebuilt on load (never saved).

const W := 5760.0                 # once round the world
const H := 2880.0                 # from the northern ice to the southern
const CELL := 8.0                 # map units between two grid points
const NX := 721                   # grid points west to east (the last column is the first again)
const NY := 361
const LOW := 0.0                  # passable land lies between LOW and HIGH
const HIGH := 0.62
const BIG := 40                   # a cut-off piece of a land this large is joined to it
const ICE := 90.0                 # closer than this to a pole there is only ice
const SEAM := 150.0               # no land this close to where the map is cut: only the sea crosses it

# ---------------------------------------------------------------- climates

enum { TEMPERATO, MEDITERRANEO, BOREALE, TUNDRA, STEPPA, DESERTO, SAVANA, GIUNGLA }
const BIOME_NAME := ["Campagne temperate", "Coste del mezzogiorno", "Foreste del nord", "Tundra", "Steppa", "Deserto", "Savana", "Foresta pluviale"]

# ---------------------------------------------------------------- the lands

## the continents and the great islands: where they lie (before the seed moves them), how large,
## how wet (north and south ends), how mountainous, how many towns and castles, which realms.
## "temp" [at the middle, how much latitude tells] softens or warms what the latitude would say
const LANDS := [
	{"id": "crocevia", "name": "Il Crocevia", "at": Vector2(1120, 920), "r": Vector2(600, 470), "wet": [0.66, 0.46], "rough": 1.0, "temp": [0.545, 0.45], "towns": 40, "castles": 24,
		"realms": ["valdor", "serrata", "lagune", "orsini", "aurelia", "ferro", "brenta", "selva", "scogli"]},
	{"id": "nord", "name": "Le Terre del Gelo", "at": Vector2(2420, 470), "r": Vector2(520, 300), "wet": [0.55, 0.62], "rough": 1.05, "towns": 15, "castles": 8,
		"realms": ["rovnholm", "orsmark", "varg"]},
	{"id": "oriente", "name": "Il Grande Oriente", "at": Vector2(3640, 900), "r": Vector2(700, 430), "wet": [0.22, 0.26], "rough": 0.9, "towns": 18, "castles": 11,
		"realms": ["tamerai", "qaraun", "pietralta"]},
	{"id": "mezzogiorno", "name": "Le Sabbie e le Savane", "at": Vector2(2460, 1790), "r": Vector2(600, 460), "wet": [0.10, 0.50], "rough": 0.85, "towns": 18, "castles": 10,
		"realms": ["sahrim", "azhara", "uzumbe", "zambari"]},
	{"id": "verde", "name": "La Selva Grande", "at": Vector2(4450, 1830), "r": Vector2(500, 370), "wet": [0.80, 0.88], "rough": 0.9, "towns": 13, "castles": 7,
		"realms": ["ixcala", "vantara"]},
	{"id": "maestrale", "name": "Le Isole del Maestrale", "at": Vector2(640, 2010), "r": Vector2(270, 190), "wet": [0.55, 0.6], "rough": 0.8, "towns": 4, "castles": 2,
		"realms": ["corsari"]},
	{"id": "perle", "name": "L'Arcipelago delle Perle", "at": Vector2(3500, 2190), "r": Vector2(260, 185), "wet": [0.62, 0.7], "rough": 0.7, "temp": [0.78, 0.4], "towns": 4, "castles": 2,
		"realms": ["madrepora"]},
	{"id": "levante", "name": "Le Isole di Levante", "at": Vector2(5150, 800), "r": Vector2(250, 180), "wet": [0.5, 0.56], "rough": 1.1, "towns": 4, "castles": 2,
		"realms": ["faraglioni"]},
]
const HOME := 0                   # the land the captain starts in

## where each land lies in the world of this seed: [{at, r, lobes: [[centre, radii]]}]
static func shapes(seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 613 + 41
	var mirror := rng.randf() < 0.5      # half the worlds are turned the other way round
	var out: Array = []
	for L in LANDS:
		var at: Vector2 = L["at"]
		var r: Vector2 = (L["r"] as Vector2) * rng.randf_range(0.93, 1.06)
		at += Vector2(rng.randf_range(-70.0, 70.0), rng.randf_range(-50.0, 50.0))
		if mirror:
			at.x = W - at.x
		var lobes: Array = [[at, r]]
		var turn := rng.randf() * TAU
		var n := 3 + rng.randi_range(0, 2)
		for k in n:
			var a := turn + TAU * k / n + rng.randf_range(-0.35, 0.35)
			var off := Vector2(cos(a) * r.x, sin(a) * r.y) * rng.randf_range(0.62, 0.86)
			var small := r * rng.randf_range(0.34, 0.5)
			lobes.append([at + off, small])
		out.append({"at": at, "r": r, "lobes": lobes})
	return out

# ---------------------------------------------------------------- the grid of the world

static func _noise(s: int, freq: float, oct: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = s
	n.frequency = freq
	n.fractal_octaves = oct
	return n

## heights, the land every point belongs to (-1: open sea), temperature and moisture
## -> {h, owner, temp, moist}
static func build(seed: int) -> Dictionary:
	var sh := shapes(seed)
	var warp := _noise(seed + 3, 0.0036, 3)
	var coast := _noise(seed + 31, 0.0105, 4)
	var hills := _noise(seed, 0.0072, 4)
	var ridge := _noise(seed + 17, 0.0040, 3)
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	var lake := _noise(seed + 47, 0.0095, 2)
	var islet := _noise(seed + 53, 0.014, 2)
	var tn := _noise(seed + 71, 0.0021, 2)
	var mn := _noise(seed + 73, 0.0034, 3)
	var count := NX * NY
	var wx := PackedFloat32Array()
	var wy := PackedFloat32Array()
	var d1 := PackedFloat32Array()      # distance to the nearest land, in its own radii
	var d2 := PackedFloat32Array()      # to the second nearest
	var own := PackedByteArray()        # 1 + index of the nearest land
	wx.resize(count)
	wy.resize(count)
	d1.resize(count)
	d2.resize(count)
	own.resize(count)
	d1.fill(9.0)
	d2.fill(9.0)
	for li in sh.size():
		var lobes: Array = sh[li]["lobes"]
		var at: Vector2 = sh[li]["at"]
		var r: Vector2 = sh[li]["r"]
		var i0 := maxi(0, int((at.x - r.x * 1.9) / CELL))
		var i1 := mini(NX - 1, int((at.x + r.x * 1.9) / CELL))
		var j0 := maxi(0, int((at.y - r.y * 1.9) / CELL))
		var j1 := mini(NY - 1, int((at.y + r.y * 1.9) / CELL))
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var k := j * NX + i
				if wx[k] == 0.0:
					var x := i * CELL
					var y := j * CELL
					wx[k] = x + warp.get_noise_2d(x, y) * 130.0 + 0.001
					wy[k] = y + warp.get_noise_2d(x + 700.0, y + 1300.0) * 130.0
				var best := 9.0
				for lb in lobes:
					var c: Vector2 = lb[0]
					var rr: Vector2 = lb[1]
					var dx := (wx[k] - c.x) / rr.x
					var dy := (wy[k] - c.y) / rr.y
					var d := dx * dx + dy * dy
					if d < best:
						best = d
				best = sqrt(best)
				if best < d1[k]:
					d2[k] = d1[k]
					d1[k] = best
					own[k] = li + 1
				elif best < d2[k]:
					d2[k] = best
	var h := PackedFloat32Array()
	var temp := PackedFloat32Array()
	var moist := PackedFloat32Array()
	var owner := PackedByteArray()
	h.resize(count)
	temp.resize(count)
	moist.resize(count)
	owner.resize(count)
	for j in NY:
		var y := j * CELL
		var lat := 1.0 - absf(y / H * 2.0 - 1.0)      # 0 at the poles, 1 on the equator
		for i in NX - 1:
			var k := j * NX + i
			var x := i * CELL
			var li := int(own[k]) - 1
			var v := -0.24
			var land := 0.0
			if d1[k] < 1.35:
				var d := d1[k] + coast.get_noise_2d(x, y) * 0.17
				land = 1.0 - smoothstep(0.8, 1.06, d)
				# two lands never grow into one: a channel stays between them
				if d2[k] < 1.25 and d2[k] - d1[k] < 0.2:
					land *= smoothstep(0.04, 0.2, d2[k] - d1[k])
				if land > 0.0:
					var L: Dictionary = LANDS[li]
					var rough: float = L["rough"]
					if L["id"] == "oriente":
						# the far side of the East is one great mass of mountains
						var s: Dictionary = sh[li]
						rough += 0.9 * smoothstep(0.05, 0.55, (x - (s["at"] as Vector2).x) / (s["r"] as Vector2).x)
					v = lerpf(-0.24, 0.17, land) + hills.get_noise_2d(x, y) * 0.17 * land
					var inland := smoothstep(0.55, 0.95, land)
					var rd := ridge.get_noise_2d(x, y)
					v += maxf(0.0, rd - 0.42 + (rough - 1.0) * 0.3) * 1.15 * inland * minf(rough, 1.15)
					var l := lake.get_noise_2d(x, y)
					if l < -0.5 and inland > 0.8 and v < 0.3:
						v -= (-0.5 - l) * 1.1
			if land <= 0.0:
				# open sea, with islets here and there
				var isl := islet.get_noise_2d(x, y)
				if isl > 0.62 and d1[k] < 2.2:
					v = maxf(v, -0.24 + (isl - 0.62) * 2.4)
			# the ice of the poles and the cut of the map are always sea
			var pole := minf(y, H - y)
			if pole < ICE * 1.6:
				v = minf(v, lerpf(-0.2, v, clampf((pole - ICE) / (ICE * 0.6), 0.0, 1.0)))
			var cut := minf(x, W - x)
			if cut < SEAM * 1.5:
				v = minf(v, lerpf(-0.22, v, clampf((cut - SEAM) / (SEAM * 0.5), 0.0, 1.0)))
			h[k] = v
			owner[k] = own[k] if d1[k] < 1.6 else 0
			# climate: the latitude, the height, and how far the land lets the rain in
			var t := lat
			var m := 0.55
			if li >= 0 and d1[k] < 1.6:
				var s2: Dictionary = sh[li]
				if LANDS[li].has("temp"):
					var tv: Array = LANDS[li]["temp"]
					var mid := 1.0 - absf((s2["at"] as Vector2).y / H * 2.0 - 1.0)
					t = lerpf(lat, float(tv[0]) + (lat - mid) * float(tv[1]), 1.0 - smoothstep(1.15, 1.55, d1[k]))
				var wet: Array = LANDS[li]["wet"]
				var south := smoothstep(-0.4, 0.45, (y - (s2["at"] as Vector2).y) / (s2["r"] as Vector2).y)
				m = lerpf(float(wet[0]), float(wet[1]), south)
			t += tn.get_noise_2d(x, y) * 0.07 - maxf(0.0, v - 0.22) * 0.45
			temp[k] = clampf(t, 0.0, 1.0)
			moist[k] = clampf(m + mn.get_noise_2d(x, y) * 0.2, 0.0, 1.0)
		var first := j * NX
		var last := first + NX - 1
		h[last] = h[first]
		owner[last] = owner[first]
		temp[last] = temp[first]
		moist[last] = moist[first]
	return {"h": h, "owner": owner, "temp": temp, "moist": moist}

## the climate of a spot, from how warm and how wet it is
static func biome(t: float, m: float) -> int:
	if t < 0.17:
		return TUNDRA
	if t < 0.40:
		return TUNDRA if m < 0.2 else BOREALE
	if t < 0.68:
		if m < 0.34:
			return STEPPA
		return MEDITERRANEO if m < 0.52 and t > 0.55 else TEMPERATO
	if m < 0.28:
		return DESERTO
	if m < 0.56:
		return SAVANA
	return GIUNGLA if t > 0.72 else MEDITERRANEO

static func biome_at(c: Campaign, x: float, y: float) -> int:
	var id := cell_of(Vector2(x, y))
	var k := id.y * NX + id.x
	return biome(c.temp[k], c.moist[k])

# ---------------------------------------------------------------- round the world

static func wrap_x(x: float) -> float:
	return fposmod(x, W)

## the shortest way east or west from a to b
static func dx(a: float, b: float) -> float:
	return fposmod(b - a + W * 0.5, W) - W * 0.5

## x written as close as possible to ref (for drawing what lies across the cut of the map)
static func near_x(x: float, ref: float) -> float:
	return ref + dx(ref, x)

static func world_dist(a: Vector2, b: Vector2) -> float:
	return Vector2(dx(a.x, b.x), b.y - a.y).length()

# ---------------------------------------------------------------- connectivity

static func _walk(h: float) -> bool:
	return h > LOW and h < HIGH

## pieces of walkable land: [labels per cell, size of each label]
static func components(h: PackedFloat32Array) -> Array:
	var lab := PackedInt32Array()
	lab.resize(NX * NY)
	lab.fill(-1)
	var sizes: Array = []
	var stack := PackedInt32Array()
	for start in NX * NY:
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
			var i := k % NX
			# straight neighbours only: a diagonal gap between two seas is not a way through
			if i > 0 and lab[k - 1] < 0 and _walk(h[k - 1]):
				lab[k - 1] = id
				stack.append(k - 1)
			if i < NX - 1 and lab[k + 1] < 0 and _walk(h[k + 1]):
				lab[k + 1] = id
				stack.append(k + 1)
			if k >= NX and lab[k - NX] < 0 and _walk(h[k - NX]):
				lab[k - NX] = id
				stack.append(k - NX)
			if k < NX * (NY - 1) and lab[k + NX] < 0 and _walk(h[k + NX]):
				lab[k + NX] = id
				stack.append(k + NX)
		sizes.append(n)
	return [lab, sizes]

## the largest piece of walkable ground of every land: label -> land index
static func _mains(lab: PackedInt32Array, sizes: Array, owner: PackedByteArray) -> Array:
	var votes := {}      # label -> land it belongs to (by its cells, sampled)
	for k in range(0, lab.size(), 3):
		var l := lab[k]
		if l < 0 or owner[k] == 0 or sizes[l] < BIG:
			continue
		if not votes.has(l):
			votes[l] = {}
		var o := int(owner[k]) - 1
		votes[l][o] = int(votes[l].get(o, 0)) + 1
	var of := {}
	for l in votes:
		var best := -1
		var n := 0
		for o in votes[l]:
			if int(votes[l][o]) > n:
				n = votes[l][o]
				best = o
		of[l] = best
	var mains: Array = []
	for li in LANDS.size():
		var best := -1
		for l in of:
			if of[l] == li and (best < 0 or sizes[l] > sizes[best]):
				best = l
		mains.append(best)
	return [mains, of]

## joins every sizeable piece of a land to its main body: an isthmus across water, a pass through
## the mountains. Islands far off the shore stay islands.
static func connect_land(h: PackedFloat32Array, owner: PackedByteArray) -> PackedFloat32Array:
	var comp := components(h)
	var lab: PackedInt32Array = comp[0]
	var sizes: Array = comp[1]
	var mm := _mains(lab, sizes, owner)
	var mains: Array = mm[0]
	var of: Dictionary = mm[1]
	var shore := {}      # land -> edge cells of its main body
	var edges := {}      # other label -> its edge cells
	for k in range(NX + 1, NX * (NY - 1) - 1):
		var l := lab[k]
		if l < 0 or not of.has(l):
			continue
		if lab[k - 1] == l and lab[k + 1] == l and lab[k - NX] == l and lab[k + NX] == l:
			continue
		var li: int = of[l]
		if mains[li] == l:
			if not shore.has(li):
				shore[li] = PackedInt32Array()
			shore[li].append(k)
		else:
			if not edges.has(l):
				edges[l] = PackedInt32Array()
			edges[l].append(k)
	for l in edges:
		var li: int = of[l]
		if not shore.has(li):
			continue
		var best_a := -1
		var best_b := -1
		var bd := 1 << 30
		var el: PackedInt32Array = edges[l]
		var sl: PackedInt32Array = shore[li]
		for p in range(0, el.size(), 3):
			var pk := el[p]
			var pi := pk % NX
			var pj := pk / NX
			for q in range(0, sl.size(), 4):
				var sk := sl[q]
				var d := (pi - sk % NX) * (pi - sk % NX) + (pj - sk / NX) * (pj - sk / NX)
				if d < bd:
					bd = d
					best_a = pk
					best_b = sk
		if best_a < 0 or bd > 40 * 40:
			continue
		_carve(h, Vector2i(best_a % NX, best_a / NX), Vector2i(best_b % NX, best_b / NX))
	return h

static func _carve(h: PackedFloat32Array, from: Vector2i, to: Vector2i) -> void:
	var box := Rect2i(from, Vector2i.ONE).expand(to).grow(6).intersection(Rect2i(1, 1, NX - 2, NY - 2))
	var a := AStarGrid2D.new()
	a.region = box
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	a.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	a.update()
	for j in range(box.position.y, box.end.y):
		for i in range(box.position.x, box.end.x):
			var v := h[j * NX + i]
			var w := 1.0
			if v <= LOW:
				w = 6.0 + minf(14.0, -v * 80.0)
			elif v >= HIGH:
				w = 5.0 + (v - HIGH) * 30.0
			a.set_point_weight_scale(Vector2i(i, j), w)
	if not box.has_point(from) or not box.has_point(to):
		return
	for c in a.get_id_path(from, to):
		for oy in range(-1, 2):
			for ox in range(-1, 2):
				var i := clampi(c.x + ox, 1, NX - 2)
				var j := clampi(c.y + oy, 1, NY - 2)
				var k := j * NX + i
				var core := ox * ox + oy * oy <= 1
				if h[k] <= LOW:
					h[k] = 0.05 if core else maxf(h[k], 0.015)
				elif h[k] >= HIGH:
					h[k] = 0.54 if core else minf(h[k], 0.6)

# ---------------------------------------------------------------- finding the way

## which land every walkable cell belongs to (0: sea, peak or islet; otherwise 1 + index)
static func label_lands(c: Campaign) -> void:
	var comp := components(c.heights)
	var lab: PackedInt32Array = comp[0]
	var sizes: Array = comp[1]
	var mains: Array = _mains(lab, sizes, c.owner_grid)[0]
	var of := PackedByteArray()
	of.resize(sizes.size())
	for li in mains.size():
		if mains[li] >= 0:
			of[mains[li]] = li + 1
	c.land = PackedByteArray()
	c.land.resize(NX * NY)
	for k in NX * NY:
		if lab[k] >= 0:
			c.land[k] = of[lab[k]]

## the marching grid (rebuilt after the roads are laid)
static func build_nav(c: Campaign) -> void:
	if c.land.is_empty():
		label_lands(c)
	var a := AStarGrid2D.new()
	a.region = Rect2i(0, 0, NX, NY)
	a.cell_size = Vector2(CELL, CELL)
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	a.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.update()
	a.fill_solid_region(a.region, true)
	for k in NX * NY:
		if c.land[k] == 0:
			continue
		var id := Vector2i(k % NX, k / NX)
		a.set_point_solid(id, false)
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
	return Vector2i(clampi(int(round(p.x / CELL)), 0, NX - 1), clampi(int(round(p.y / CELL)), 0, NY - 1))

## the land under a point, or -1 (sea, peak, islet)
static func land_at(c: Campaign, p: Vector2) -> int:
	if c.land.is_empty():
		return -1
	var id := cell_of(p)
	return int(c.land[id.y * NX + id.x]) - 1

## the land whose shores a point is closest to belong to, walkable or not (-1: open sea)
static func region_at(c: Campaign, p: Vector2) -> int:
	var id := cell_of(p)
	return int(c.owner_grid[id.y * NX + id.x]) - 1

## can somebody stand here (on that land, if one is given)
static func reachable(c: Campaign, x: float, y: float, li := -1) -> bool:
	if c.land.is_empty():
		return c.passable(x, y)
	var l := land_at(c, Vector2(x, y))
	return l >= 0 and (li < 0 or l == li) and c.passable(x, y)

## the nearest point of a land (of any land, if none is given) to p
static func snap(c: Campaign, p: Vector2, li := -1) -> Vector2:
	if reachable(c, p.x, p.y, li):
		return p
	var id := cell_of(p)
	for r in range(1, 90):
		var best := Vector2(-1, -1)
		var bd := INF
		for o in range(-r, r + 1):
			for q in [Vector2i(o, -r), Vector2i(o, r), Vector2i(-r, o), Vector2i(r, o)]:
				var n: Vector2i = id + q
				if n.x < 1 or n.y < 1 or n.x >= NX - 1 or n.y >= NY - 1:
					continue
				var l := int(c.land[n.y * NX + n.x]) - 1
				if l < 0 or (li >= 0 and l != li):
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
	var n := int(d / 4.0) + 1
	for k in range(1, n + 1):
		var q := a.lerp(b, float(k) / n)
		if not c.passable(q.x, q.y):
			return false
	return true

## the way from a to b round seas and peaks, as waypoints (empty if none). Never over the sea:
## a goal on another land is reached as far as the nearest shore.
static func path(c: Campaign, a: Vector2, b: Vector2) -> Array:
	if c.nav == null:
		return []
	var start := snap(c, a)
	var li := land_at(c, start)
	var from := cell_of(start)
	var to := cell_of(snap(c, b, li))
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
