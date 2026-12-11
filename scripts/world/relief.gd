class_name Relief
extends RefCounted
## The shape of the campaign land as it is drawn: smooth heights with ridges on the mountains,
## and coarse masks (farmland, roads, towns, woods) baked once into grids. Read-only after
## build(), so the tile builders can read it from worker threads.

const VSCALE := 16.0
const CELL := 4.0                 # mask grid: one cell every 4 units, once round the world
const GX := 1440
const GY := 721

var c: Campaign
var ridge := FastNoiseLite.new()
var roll := FastNoiseLite.new()
var wood := FastNoiseLite.new()
var farm := PackedByteArray()     # 0..255 farmland around towns and villages
var road := PackedByteArray()     # 255 on a road, less beside it
var town := PackedByteArray()     # 255 inside a town's walls (no trees, no farms)
var owner := PackedInt32Array()   # nearest town per cell of the realm wash (-1: sea or wild)
var flat := PackedByteArray()     # how much the ground is levelled under a place
var floor_h := PackedFloat32Array()  # the height it is levelled to
const OWN_CELL := 16.0
const OWN_X := 360
const OWN_Y := 181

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
	x = fposmod(x, Mappa.W)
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
				v = lerpf(v, _floor_at(x, y), k * clampf((s - 0.02) * 25.0, 0.0, 1.0))
	return v

## the campaign height, smoothed (Catmull-Rom) between the grid points; east meets west
func smooth(x: float, y: float) -> float:
	var NX := Mappa.NX
	var round_n := NX - 1
	var fx := fposmod(x / Mappa.CELL, float(round_n))
	var fy := clampf(y / Mappa.CELL, 0.0, Mappa.NY - 1.001)
	var i := mini(int(fx), round_n - 1)
	var j := int(fy)
	var tx := fx - i
	var ty := fy - j
	var hs := c.heights
	var i0 := (i + round_n - 1) % round_n
	var i2 := i + 1
	var i3 := (i + 2) % round_n
	var r0 := 0.0
	var r1 := 0.0
	var r2 := 0.0
	var r3 := 0.0
	for k in 4:
		var jj := clampi(j - 1 + k, 0, Mappa.NY - 1) * NX
		var v := BattleTerrain._cr(hs[jj + i0], hs[jj + i], hs[jj + i2], hs[jj + i3], tx)
		match k:
			0: r0 = v
			1: r1 = v
			2: r2 = v
			_: r3 = v
	return BattleTerrain._cr(r0, r1, r2, r3, ty)

## the climate under a point: temperature and moisture, read between the grid points
func climate(x: float, y: float) -> Vector2:
	var round_n := Mappa.NX - 1
	var fx := fposmod(x / Mappa.CELL, float(round_n))
	var fy := clampf(y / Mappa.CELL, 0.0, Mappa.NY - 1.001)
	var i := mini(int(fx), round_n - 1)
	var j := int(fy)
	var tx := fx - i
	var ty := fy - j
	var a := j * Mappa.NX + i
	var b := a + Mappa.NX
	return Vector2(lerpf(lerpf(c.temp[a], c.temp[a + 1], tx), lerpf(c.temp[b], c.temp[b + 1], tx), ty),
		lerpf(lerpf(c.moist[a], c.moist[a + 1], tx), lerpf(c.moist[b], c.moist[b + 1], tx), ty))

func biome(x: float, y: float) -> int:
	var cl := climate(x, y)
	return Mappa.biome(cl.x, cl.y)

static func lift(s: float) -> float:
	if s <= 0.0:
		return s * 0.6 * VSCALE
	var m := maxf(0.0, s - 0.3)
	return s * VSCALE + m * m * 85.0

## a mask grid read with bilinear filtering (0..1)
func at(g: PackedByteArray, x: float, y: float) -> float:
	var fx := fposmod(x / CELL, float(GX))
	var fy := clampf(y / CELL, 0.0, GY - 1.001)
	var i := mini(int(fx), GX - 1)
	var j := int(fy)
	var tx := fx - i
	var ty := fy - j
	var i1 := (i + 1) % GX
	var r0 := j * GX
	var r1 := r0 + GX
	return lerpf(lerpf(g[r0 + i], g[r0 + i1], tx), lerpf(g[r1 + i], g[r1 + i1], tx), ty) / 255.0

func _floor_at(x: float, y: float) -> float:
	var fx := fposmod(x / CELL, float(GX))
	var fy := clampf(y / CELL, 0.0, GY - 1.001)
	var i := mini(int(fx), GX - 1)
	var j := int(fy)
	var tx := fx - i
	var ty := fy - j
	var i1 := (i + 1) % GX
	var r0 := j * GX
	var r1 := r0 + GX
	return lerpf(lerpf(floor_h[r0 + i], floor_h[r0 + i1], tx), lerpf(floor_h[r1 + i], floor_h[r1 + i1], tx), ty)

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
	var k := PackedByteArray()
	var sum := PackedFloat32Array()
	var level := PackedFloat32Array()
	k.resize(GX * GY)
	sum.resize(GX * GY)
	level.resize(GX * GY)
	var used := PackedInt32Array()
	for sp in spots:
		var p: Vector2 = sp[0]
		var r0: float = sp[1]
		var r1: float = sp[2]
		# one cell further than needed, so the height read between cells stays that of the place
		var reach := r1 + CELL * 1.5
		for j in range(maxi(0, int((p.y - reach) / CELL)), mini(GY - 1, int((p.y + reach) / CELL) + 1) + 1):
			for i in range(int(floor((p.x - reach) / CELL)), int((p.x + reach) / CELL) + 2):
				var d := Vector2(i * CELL, j * CELL).distance_to(p)
				if d > reach:
					continue
				var w := 1.0 - smoothstep(r0, r1, d)
				var q := j * GX + posmod(i, GX)
				k[q] = maxi(k[q], int(round(w * 255.0)))
				var pull := maxf(w * w, 0.0001)
				if sum[q] == 0.0:
					used.append(q)
				sum[q] += pull
				level[q] += float(sp[3]) * pull
	for q in used:
		level[q] /= sum[q]
	floor_h = level
	flat = k

# ---------------------------------------------------------------- masks, stamped place by place (quick)

## how much of the country around a place is farmed, by climate
const TILLED := [1.0, 1.0, 0.7, 0.12, 0.45, 0.16, 0.55, 0.4]

func _farm_grid() -> void:
	farm = PackedByteArray()
	town = PackedByteArray()
	farm.resize(GX * GY)
	town.resize(GX * GY)
	var cn := FastNoiseLite.new()
	cn.seed = c.seed + 9
	cn.frequency = 0.04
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
		var tilled: float = TILLED[biome(p.x, p.y)]
		var j0 := maxi(0, int((p.y - reach) / CELL))
		var j1 := mini(GY - 1, int((p.y + reach) / CELL) + 1)
		for j in range(j0, j1 + 1):
			for i in range(int(floor((p.x - reach) / CELL)), int((p.x + reach) / CELL) + 2):
				var q := Vector2(i * CELL, j * CELL)
				var d := q.distance_to(p)
				var k := j * GX + posmod(i, GX)
				if r > 0.0 and d < r * 1.3:
					var v := (1.0 - smoothstep(r * 0.6, r * 1.3, d)) * clampf(0.75 + cn.get_noise_2d(q.x, q.y) * 1.2, 0.0, 1.0) * tilled
					farm[k] = maxi(farm[k], int(v * 255.0))
				if d < rt:
					town[k] = 255

func _road_grid() -> void:
	road = PackedByteArray()
	road.resize(GX * GY)
	for rd in c.roads:
		var main: bool = rd["kind"] == "strada"
		for p in (rd["pts"] as PackedVector2Array):
			var i := int(round(p.x / CELL))
			var j := int(round(p.y / CELL))
			for oy in [-1, 0, 1]:
				for ox in [-1, 0, 1]:
					var ii: int = posmod(i + ox, GX)
					var jj: int = clampi(j + oy, 0, GY - 1)
					var v := int((1.0 if (ox == 0 and oy == 0) else 0.3) * (1.0 if main else 0.7) * 255.0)
					road[jj * GX + ii] = maxi(road[jj * GX + ii], v)

## realm wash: the nearest town of every cell, among those of its own land (a worker thread
## does this at the start)
func build_owner() -> void:
	var own := PackedInt32Array()
	own.resize(OWN_X * OWN_Y)
	own.fill(-1)
	var by_land := {}
	for k in c.towns.size():
		var li := int(c.towns[k].get("land", 0))
		if not by_land.has(li):
			by_land[li] = []
		by_land[li].append([k, Vector2(c.towns[k]["x"], c.towns[k]["y"])])
	for j in OWN_Y:
		for i in OWN_X:
			var at_p := Vector2(i * OWN_CELL, minf(j * OWN_CELL, Mappa.H - 1.0))
			if c.height(at_p.x, at_p.y) <= 0.02:
				continue
			var li := Mappa.land_at(c, at_p)
			if li < 0 or not by_land.has(li):
				continue
			var best := -1
			var bd := 190.0 * 190.0
			for e in by_land[li]:
				var d: float = (e[1] as Vector2).distance_squared_to(at_p)
				if d < bd:
					bd = d
					best = e[0]
			own[j * OWN_X + i] = best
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
