class_name Relief
extends RefCounted
## The shape of the campaign land as it is drawn: smooth heights with ridges on the mountains,
## and coarse masks (farmland, roads, towns, woods) baked once into grids. Read-only after
## build(), so the tile builders can read it from worker threads.

const VSCALE := 16.0
const GRID := 361                 # mask grid: one cell every 4 units

var c: Campaign
var ridge := FastNoiseLite.new()
var roll := FastNoiseLite.new()
var wood := FastNoiseLite.new()
var farm := PackedFloat32Array()  # 0..1 farmland around towns and villages
var road := PackedFloat32Array()  # 1 on a road, 0.3 beside it
var town := PackedFloat32Array()  # 1 inside a town's walls (no trees, no farms)
var owner := PackedInt32Array()   # nearest town per cell of the realm wash (-1: sea or wild)
var flat := PackedFloat32Array()  # 0..1 how much the ground is levelled under a place
var floor_h := PackedFloat32Array()  # the height it is levelled to
const OWN_G := 181

func build(p_c: Campaign) -> void:
	c = p_c
	ridge.seed = c.seed + 21
	ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ridge.frequency = 0.022
	ridge.fractal_octaves = 3
	roll.seed = c.seed + 22
	roll.frequency = 0.03
	wood.seed = c.seed + 5
	wood.frequency = 0.025
	flat.clear()
	_farm_grid()
	_road_grid()
	_flat_grid()

# ---------------------------------------------------------------- heights

## height on screen at a map point
func h(x: float, y: float) -> float:
	var s := smooth(x, y)
	var v := lift(s)
	if s > 0.02:
		var m := clampf((s - 0.22) / 0.3, 0.0, 1.0)
		var r := 1.0 - absf(ridge.get_noise_2d(x, y))
		var r2 := 1.0 - absf(ridge.get_noise_2d(x * 2.7 + 50.0, y * 2.7))
		# the mountains stand tall over men and towns: sharp crests, deep valleys
		var detail := (r * r * 26.0 - 9.0) * m + (r2 * r2 * 7.0 - 2.5) * m * m
		detail += roll.get_noise_2d(x, y) * 1.4 * clampf(s * 12.0, 0.0, 1.0) * (1.0 - m)
		# roads keep to the valleys and the passes: the rough detail fades where they run
		if not road.is_empty():
			detail *= 1.0 - 0.85 * clampf(at(road, x, y) * 1.6, 0.0, 1.0)
		v += detail
		# towns and villages stand on level ground, even in the mountains
		if not flat.is_empty():
			var k := at(flat, x, y)
			if k > 0.0:
				v = lerpf(v, at(floor_h, x, y), k * clampf((s - 0.02) * 25.0, 0.0, 1.0))
	return v

## the campaign height, smoothed (Catmull-Rom) between the grid points
func smooth(x: float, y: float) -> float:
	var NG := Campaign.NG
	var fx := clampf(x / Campaign.SIZE * (NG - 1), 0.0, NG - 1.001)
	var fy := clampf(y / Campaign.SIZE * (NG - 1), 0.0, NG - 1.001)
	var i := int(fx)
	var j := int(fy)
	var tx := fx - i
	var ty := fy - j
	var hs := c.heights
	var i0 := maxi(i - 1, 0)
	var i2 := mini(i + 1, NG - 1)
	var i3 := mini(i + 2, NG - 1)
	var r0 := 0.0
	var r1 := 0.0
	var r2 := 0.0
	var r3 := 0.0
	for k in 4:
		var jj := clampi(j - 1 + k, 0, NG - 1) * NG
		var v := BattleTerrain._cr(hs[jj + i0], hs[jj + i], hs[jj + i2], hs[jj + i3], tx)
		match k:
			0: r0 = v
			1: r1 = v
			2: r2 = v
			_: r3 = v
	return BattleTerrain._cr(r0, r1, r2, r3, ty)

static func lift(s: float) -> float:
	if s <= 0.0:
		return s * 0.6 * VSCALE
	var m := maxf(0.0, s - 0.3)
	return s * VSCALE + m * m * 85.0

## a mask grid read with bilinear filtering
func at(g: PackedFloat32Array, x: float, y: float) -> float:
	var fx := clampf(x / Campaign.SIZE * (GRID - 1), 0.0, GRID - 1.001)
	var fy := clampf(y / Campaign.SIZE * (GRID - 1), 0.0, GRID - 1.001)
	var i := int(fx)
	var j := int(fy)
	var tx := fx - i
	var ty := fy - j
	return lerpf(lerpf(g[j * GRID + i], g[j * GRID + i + 1], tx), lerpf(g[(j + 1) * GRID + i], g[(j + 1) * GRID + i + 1], tx), ty)

func woods(x: float, y: float) -> float:
	return wood.get_noise_2d(x, y)

# ---------------------------------------------------------------- level ground

func _flat_grid() -> void:
	var spots: Array = []     # [point, level radius, radius where the slope is its own again, height]
	for t in c.towns:
		var town_k: bool = t.get("kind", "town") == "town"
		var p := Vector2(t["x"], t["y"])
		spots.append([p, 12.0 if town_k else 7.0, 30.0 if town_k else 18.0, h(p.x, p.y)])
	for s in c.sites:
		if s["kind"] in ["villaggio", "monastero", "locanda"]:
			var p := Vector2(s["x"], s["y"])
			spots.append([p, 7.0 if s["kind"] == "villaggio" else 5.0, 18.0 if s["kind"] == "villaggio" else 13.0, h(p.x, p.y)])
	var k := PackedFloat32Array()
	var sum := PackedFloat32Array()
	var level := PackedFloat32Array()
	k.resize(GRID * GRID)
	sum.resize(GRID * GRID)
	level.resize(GRID * GRID)
	var cell := Campaign.SIZE / (GRID - 1)
	for sp in spots:
		var p: Vector2 = sp[0]
		var r0: float = sp[1]
		var r1: float = sp[2]
		# one cell further than needed, so the height read between cells stays that of the place
		var reach := r1 + cell * 1.5
		for j in range(maxi(0, int((p.y - reach) / cell)), mini(GRID - 1, int((p.y + reach) / cell) + 1) + 1):
			for i in range(maxi(0, int((p.x - reach) / cell)), mini(GRID - 1, int((p.x + reach) / cell) + 1) + 1):
				var d := Vector2(i * cell, j * cell).distance_to(p)
				if d > reach:
					continue
				var w := 1.0 - smoothstep(r0, r1, d)
				var q := j * GRID + i
				k[q] = maxf(k[q], w)
				var pull := maxf(w * w, 0.0001)
				sum[q] += pull
				level[q] += float(sp[3]) * pull
	for q in level.size():
		if sum[q] > 0.0:
			level[q] /= sum[q]
	floor_h = level
	flat = k

# ---------------------------------------------------------------- masks, stamped place by place (quick)

func _farm_grid() -> void:
	farm.resize(GRID * GRID)
	town.resize(GRID * GRID)
	var cn := FastNoiseLite.new()
	cn.seed = c.seed + 9
	cn.frequency = 0.04
	var cell := Campaign.SIZE / (GRID - 1)
	var places: Array = []
	for t in c.towns:
		places.append([Vector2(t["x"], t["y"]), 36.0 if t.get("kind", "town") == "town" else 16.0, 12.5 if t.get("kind", "town") == "town" else 9.0])
	for s in c.sites:
		if s["kind"] == "villaggio":
			places.append([Vector2(s["x"], s["y"]), 24.0, 6.0])
		elif s["kind"] in ["monastero", "locanda"]:
			places.append([Vector2(s["x"], s["y"]), 10.0, 6.0])
		else:
			places.append([Vector2(s["x"], s["y"]), 0.0, 6.0])
	for pl in places:
		var p: Vector2 = pl[0]
		var r: float = pl[1]
		var rt: float = pl[2]
		var reach := maxf(r * 1.3, rt)
		var i0 := maxi(0, int((p.x - reach) / cell))
		var i1 := mini(GRID - 1, int((p.x + reach) / cell) + 1)
		var j0 := maxi(0, int((p.y - reach) / cell))
		var j1 := mini(GRID - 1, int((p.y + reach) / cell) + 1)
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var q := Vector2(i * cell, j * cell)
				var d := q.distance_to(p)
				var k := j * GRID + i
				if r > 0.0 and d < r * 1.3:
					farm[k] = maxf(farm[k], 1.0 - smoothstep(r * 0.6, r * 1.3, d))
				if d < rt:
					town[k] = 1.0
	for k in farm.size():
		if farm[k] > 0.0:
			var q2 := Vector2((k % GRID) * cell, (k / GRID) * cell)
			farm[k] *= clampf(0.75 + cn.get_noise_2d(q2.x, q2.y) * 1.2, 0.0, 1.0)

func _road_grid() -> void:
	road.resize(GRID * GRID)
	var cell := Campaign.SIZE / (GRID - 1)
	for rd in c.roads:
		var main: bool = rd["kind"] == "strada"
		for p in (rd["pts"] as PackedVector2Array):
			var i := int(round(p.x / cell))
			var j := int(round(p.y / cell))
			for oy in [-1, 0, 1]:
				for ox in [-1, 0, 1]:
					var ii: int = clampi(i + ox, 0, GRID - 1)
					var jj: int = clampi(j + oy, 0, GRID - 1)
					var v := (1.0 if (ox == 0 and oy == 0) else 0.3) * (1.0 if main else 0.7)
					road[jj * GRID + ii] = maxf(road[jj * GRID + ii], v)

## realm wash: the nearest town of every cell (a worker thread can do this at the start)
func build_owner() -> void:
	var cell := Campaign.SIZE / (OWN_G - 1)
	var own := PackedInt32Array()
	own.resize(OWN_G * OWN_G)
	var tp: Array = []
	for t in c.towns:
		tp.append(Vector2(t["x"], t["y"]))
	for j in OWN_G:
		for i in OWN_G:
			var x := i * cell
			var y := j * cell
			if c.height(x, y) <= 0.02:
				own[j * OWN_G + i] = -1
				continue
			var best := -1
			var bd := 130.0 * 130.0
			for k in tp.size():
				var d: float = (tp[k] as Vector2).distance_squared_to(Vector2(x, y))
				if d < bd:
					bd = d
					best = k
			own[j * OWN_G + i] = best
	owner = own

# ---------------------------------------------------------------- roads and rivers as drawn

static func chaikin(src: PackedVector2Array, it: int) -> PackedVector2Array:
	var p := src
	for k in it:
		var q := PackedVector2Array()
		q.append(p[0])
		for i in p.size() - 1:
			q.append(p[i].lerp(p[i + 1], 0.25))
			q.append(p[i].lerp(p[i + 1], 0.75))
		q.append(p[p.size() - 1])
		p = q
	return p

func near_town(p: Vector2) -> bool:
	return at(town, p.x, p.y) > 0.5
