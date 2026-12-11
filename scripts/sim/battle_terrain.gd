class_name BattleTerrain
extends RefCounted
## Battlefield height and cover, generated from a seed. Pure data: the sim reads it, the view draws it.

const N := 61  # grid points per side
var w := 240.0
var h := 240.0
var heights := PackedFloat32Array()
var forest := PackedByteArray()  # 1 = woods at that grid point
var seed := 0
var biome := "green"
var clima := 0            # Mappa.biome of the land the battle is fought on (0 = the temperate home)

## per climate: how readily woods grow (the noise must pass this), how high the hills roll
const WOOD_AT := [0.42, 0.5, 0.2, 0.8, 0.88, 0.97, 0.66, 0.08]
const HILLS := [1.0, 1.1, 1.0, 0.8, 0.65, 0.6, 0.7, 0.9]

## no woods between these two lines (the approach to a town)
func clear_band(y0: float, y1: float) -> void:
	for j in N:
		var y := j * h / (N - 1)
		if y >= y0 and y <= y1:
			for i in N:
				forest[j * N + i] = 0

func generate(p_seed: int, p_w: float, p_h: float, p_biome := "green", p_clima := 0) -> void:
	seed = p_seed
	w = p_w
	h = p_h
	biome = p_biome
	clima = clampi(p_clima, 0, WOOD_AT.size() - 1)
	var n := FastNoiseLite.new()
	n.seed = p_seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.009
	n.fractal_octaves = 3
	var f := FastNoiseLite.new()
	f.seed = p_seed * 7 + 3
	f.noise_type = FastNoiseLite.TYPE_SIMPLEX
	f.frequency = 0.02
	heights.resize(N * N)
	forest.resize(N * N)
	for j in N:
		for i in N:
			var x := i * w / (N - 1)
			var y := j * h / (N - 1)
			var hv := n.get_noise_2d(x, y) * 9.0 * float(HILLS[clima])
			# keep the two deployment zones fairly flat
			var edge := absf(y - h * 0.5) / (h * 0.5)
			hv *= 1.0 - 0.45 * clampf((edge - 0.55) * 3.0, 0.0, 1.0)
			heights[j * N + i] = hv
			var fv := f.get_noise_2d(x, y)
			var mid := 1.0 - clampf((edge - 0.65) * 4.0, 0.0, 1.0)
			forest[j * N + i] = 1 if (fv > float(WOOD_AT[clima]) and mid > 0.5) else 0

func height(x: float, y: float) -> float:
	var fx := clampf(x / w * (N - 1), 0.0, N - 1.001)
	var fy := clampf(y / h * (N - 1), 0.0, N - 1.001)
	var i := int(fx)
	var j := int(fy)
	var tx := fx - i
	var ty := fy - j
	var a := heights[j * N + i]
	var b := heights[j * N + i + 1]
	var c := heights[(j + 1) * N + i]
	var d := heights[(j + 1) * N + i + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)

## smooth (Catmull-Rom) height between the grid points, for drawing: round hills instead of facets
## (the rules keep the plain height above; the two differ by a few centimetres)
func height_view(x: float, y: float) -> float:
	var fx := clampf(x / w * (N - 1), 0.0, N - 1.001)
	var fy := clampf(y / h * (N - 1), 0.0, N - 1.001)
	var i := int(fx)
	var j := int(fy)
	var tx := fx - i
	var ty := fy - j
	var r0 := _row(i, j - 1, tx)
	var r1 := _row(i, j, tx)
	var r2 := _row(i, j + 1, tx)
	var r3 := _row(i, j + 2, tx)
	return _cr(r0, r1, r2, r3, ty)

func _at(i: int, j: int) -> float:
	return heights[clampi(j, 0, N - 1) * N + clampi(i, 0, N - 1)]

func _row(i: int, j: int, t: float) -> float:
	return _cr(_at(i - 1, j), _at(i, j), _at(i + 1, j), _at(i + 2, j), t)

static func _cr(p0: float, p1: float, p2: float, p3: float, t: float) -> float:
	return p1 + 0.5 * t * (p2 - p0 + t * (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3 + t * (3.0 * (p1 - p2) + p3 - p0)))

func is_forest(x: float, y: float) -> bool:
	var i := clampi(int(round(x / w * (N - 1))), 0, N - 1)
	var j := clampi(int(round(y / h * (N - 1))), 0, N - 1)
	return forest[j * N + i] == 1

## Highest point in a band of the field (used by clever generals to take the hill)
func best_hill(y0: float, y1: float) -> Vector2:
	var best := Vector2(w * 0.5, (y0 + y1) * 0.5)
	var bh := -999.0
	for j in N:
		var y := j * h / (N - 1)
		if y < y0 or y > y1:
			continue
		for i in range(6, N - 6):
			var hv := heights[j * N + i]
			if hv > bh and forest[j * N + i] == 0:
				bh = hv
				best = Vector2(i * w / (N - 1), y)
	return best
