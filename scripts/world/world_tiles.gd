class_name WorldTiles
extends Node3D
## The campaign land drawn in tiles that are built while you play, so a whole planet opens at once
## and stays light on a phone:
## - tiles of open sea are never made (the water plane is enough);
## - a tile first gets a far version (coarse ground), then near the point looked at its full
##   ground, woods, vineyards, farms and flocks; what is left far behind is thrown away;
## - towns and other places are built the same way, the nearest first;
## - the world is round: whatever lies past the cut of the map is moved to the near side.
## Worker threads only compute arrays; meshes and nodes are made on the main thread.

const TILE := 240.0
const NEAR_R := 420.0           # full detail within this distance of the camera
const NEAR_BUILD := 520.0       # tiles are given their detail this close to the point looked at
const NEAR_FREE := 840.0        # and lose it this far behind
const FAR_BUILD := 2600.0
const PLACE_BUILD := 760.0
const PLACE_FREE := 1350.0
const NEAR_STEP := 2.5
const FAR_STEP := 10.0
const MAX_JOBS := 2
const CHUNKS := 3               # the woods of a tile are cut in CHUNKS x CHUNKS lots, each culled on its own
const REACH_MIN := 460.0        # how far the woods are drawn from close by (low and medium quality)
const MID_AT := 120.0            # pulled back past this: one tree in three, each wider, one lot a tile
const WIDE_AT := 420.0           # the whole realm: one tree in nine, hamlets left to their names
const FARM_K := 0.72            # farmhouses are drawn at this scale (true to the men: about 3 m a unit)

var _fars: Array = []           # the distant woods, whose reach follows the zoom
var _reach := 0.0
var level := 0                   # how far the eye has drawn back: 0 among things, 1 high, 2 the realm
var c: Campaign
var relief: Relief
var land_mat: ShaderMaterial
var flora_mat: ShaderMaterial
var vc_mat: ShaderMaterial
var fauna_mat: ShaderMaterial
var arch_mat: ShaderMaterial
var looking := Vector2.ZERO     # the point of the land looked at last
var tiles: Array = []           # {ix, iy, far, near, state, task, out, centre, off, far_state ...}
var places: Array = []          # {node, build: Callable, state, task, out, near_mi, far_mi}
var extra: Array = []           # other work: {build: Callable, done: Callable, state, task, out}
var jobs := 0
var tree_r := {}   # crown radius of each species (from its model), for Flora.space_out
var near_meshes := {}
var far_meshes := {}
var vine_mesh: ArrayMesh
var life_meshes := {}
var dens := 1.0
var decks: Array = []           # bridges as walked over: [centre, direction, half length, height]
var _corner := {}               # heights at the corners of the near ground grid, kept for the walkers

const SPECIES := ["oak", "chestnut", "birch", "fir", "pine", "olive", "cypress", "poplar", "willow", "fruit",
	"larch", "palm", "cactus", "acacia", "baobab", "bamboo", "jungle", "broadleaf", "scrub", "heath"]
const FAR_OF := {"oak": "broad", "chestnut": "broad", "birch": "broad", "fruit": "broad", "olive": "broad", "willow": "broad",
	"fir": "fir", "cypress": "column", "poplar": "column", "pine": "umbrella", "larch": "fir", "palm": "palm", "cactus": "cactus",
	"acacia": "acacia", "baobab": "baobab", "bamboo": "column", "jungle": "jungle", "broadleaf": "scrub", "scrub": "scrub", "heath": "scrub"}
## what grows in every climate (Mappa.biome): how thick the woods are and, apart from them, how
## often a lone plant stands; the trees of the woods and of the open ground with their shares
const GROWTH := [
	{},   # temperate: the countryside of home, chosen by height and fields (below)
	{"woods": 0.62, "lone": 0.035, "wood": {"pine": 0.3, "olive": 0.2, "cypress": 0.18, "oak": 0.32}, "open": {"olive": 0.45, "scrub": 0.3, "cypress": 0.15, "pine": 0.1}},
	{"woods": 1.15, "lone": 0.06, "wood": {"fir": 0.6, "larch": 0.24, "birch": 0.16}, "open": {"birch": 0.35, "fir": 0.4, "heath": 0.25}},
	{"woods": 0.14, "lone": 0.075, "wood": {"fir": 0.45, "heath": 0.55}, "open": {"heath": 0.95, "birch": 0.05}},
	{"woods": 0.10, "lone": 0.06, "wood": {"scrub": 0.6, "birch": 0.2, "poplar": 0.2}, "open": {"scrub": 1.0}},
	{"woods": 0.03, "lone": 0.016, "wood": {"palm": 0.5, "scrub": 0.5}, "open": {"cactus": 0.5, "scrub": 0.5}},
	{"woods": 0.20, "lone": 0.04, "wood": {"acacia": 0.65, "baobab": 0.12, "scrub": 0.23}, "open": {"acacia": 0.4, "scrub": 0.52, "baobab": 0.08}},
	{"woods": 1.35, "lone": 0.2, "wood": {"jungle": 0.4, "palm": 0.18, "broadleaf": 0.27, "bamboo": 0.15}, "open": {"palm": 0.45, "broadleaf": 0.4, "bamboo": 0.15}},
]

## how often a cell of the map holds a herd, per climate, and the size of each beast on the map
const HERD_CHANCE := [0.16, 0.18, 0.2, 0.2, 0.3, 0.12, 0.34, 0.18]
const SCALE_OF := {"deer": 0.3, "boar": 0.3, "wolf": 0.3, "goat": 0.3, "elk": 0.31, "bear": 0.31, "reindeer": 0.3,
	"seal": 0.3, "wildhorse": 0.31, "bison": 0.31, "camel": 0.31, "vulture": 0.33, "gazelle": 0.3, "elephant": 0.32,
	"lion": 0.3, "parrot": 0.33, "monkey": 0.33, "tiger": 0.3}

func setup(p_c: Campaign, p_relief: Relief, p_land: ShaderMaterial) -> void:
	c = p_c
	relief = p_relief
	land_mat = p_land
	dens = Settings.trees()
	flora_mat = Flora.material()
	flora_mat.set_shader_parameter("sway_k", 0.6)
	flora_mat.set_shader_parameter("clears", 1.0)   # woods open around the company
	vc_mat = MeshKit.material(true, 0.07)
	arch_mat = Arch.material()
	Places.prepare()
	near_meshes = {"oak": Flora.oak(c.seed, 1), "fir": Flora.fir(c.seed, 1), "pine": Flora.stone_pine(c.seed, 1), "olive": Flora.olive(c.seed, 1),
		"cypress": Flora.cypress(c.seed, 1), "poplar": Flora.poplar(c.seed, 1), "birch": Flora.birch(c.seed, 1),
		"chestnut": Flora.chestnut(c.seed, 1), "willow": Flora.willow(c.seed, 1), "fruit": Flora.fruit_tree(c.seed, 1),
		"larch": Flora.larch(c.seed, 1), "palm": Flora.palm(c.seed, 1), "cactus": Flora.cactus(c.seed, 1), "acacia": Flora.acacia(c.seed, 1),
		"baobab": Flora.baobab(c.seed, 1), "bamboo": Flora.bamboo(c.seed, 1), "jungle": Flora.jungle(c.seed, 1), "broadleaf": Flora.broadleaf(c.seed, 1),
		"scrub": Flora.scrub(c.seed, 1), "heath": Flora.scrub(c.seed + 3, 1, Color(0.38, 0.27, 0.14))}
	var low := Settings.quality < 2
	far_meshes = {}
	for k in ["broad", "fir", "column", "umbrella", "palm", "cactus", "acacia", "baobab", "jungle", "scrub"]:
		far_meshes[k] = Flora.far(k, low)
	vine_mesh = Flora.vine_row(c.seed)
	for k in near_meshes:
		var a: AABB = (near_meshes[k] as Mesh).get_aabb()
		tree_r[k] = maxf(a.size.x, a.size.z) * 0.5 * 1.05
	# the folk of the fields are many and small: the light models
	Figures.level = 2
	life_meshes = {"men": MeshKit.tint(Figures.soldier("peasant"), Color(0.55, 0.45, 0.3))}
	Figures.level = 1
	life_meshes["sheep"] = Figures.sheep()
	life_meshes["cow"] = Figures.cow()
	for k in Fauna.KINDS:
		if k != "sheep":
			life_meshes["w_" + k] = Fauna.model(k)
	fauna_mat = Fauna.material()
	Figures.level = 0
	for b in c.bridges:
		var at: Vector2 = b["p"]
		decks.append([at, (b["dir"] as Vector2).normalized(), float(b["w"]) + 1.5, maxf(relief.h(at.x, at.y), 0.0) + Places.DECK])
	for iy in int(Mappa.H / TILE):
		for ix in int(Mappa.W / TILE):
			if not _has_land(ix, iy):
				continue
			tiles.append({"ix": ix, "iy": iy, "far": null, "near": null, "state": 0, "task": -1, "out": {}, "off": 0.0,
				"far_state": 0, "far_task": -1, "far_out": {}, "centre": Vector2((ix + 0.5) * TILE, (iy + 0.5) * TILE)})

## any ground above the sea, or just under it, in this tile?
func _has_land(ix: int, iy: int) -> bool:
	var n := int(TILE / Mappa.CELL)
	for j in n + 1:
		var row := mini(iy * n + j, Mappa.NY - 1) * Mappa.NX
		for i in n + 1:
			if c.heights[row + (ix * n + i) % (Mappa.NX - 1)] > -0.07:
				return true
	return false

## how far a point of the map is, the short way round the world
static func far_from(a: Vector2, b: Vector2) -> float:
	return Vector2(Mappa.dx(a.x, b.x), b.y - a.y).length()

## the height of the near ground as it is drawn (the same triangles), for whoever stands on it
func ground_y(x: float, y: float) -> float:
	return grid_y(relief, _corner, x, y)

## the same, with the decks of the bridges
func walk_y(x: float, y: float) -> float:
	var h := ground_y(x, y)
	for d in decks:
		var at: Vector2 = d[0]
		if absf(x - at.x) > 9.0 or absf(y - at.y) > 9.0:
			continue
		var rel := Vector2(x, y) - at
		var dir: Vector2 = d[1]
		var half: float = d[2]
		var along := absf(rel.dot(dir))
		if absf(rel.dot(dir.orthogonal())) < 1.1 and along < half + 0.8:
			h = maxf(h, lerpf(h, float(d[3]), clampf((half + 0.8 - along) / 0.8, 0.0, 1.0)))
	return h

## height on the grid of the near tiles (static: the workers call it with a cache of their own)
static func grid_y(rel: Relief, cache: Dictionary, x: float, y: float) -> float:
	var fx := x / NEAR_STEP
	var fy := y / NEAR_STEP
	var i := int(floor(fx))
	var j := int(floor(fy))
	var tx := fx - i
	var ty := fy - j
	var h00 := _corner_h(rel, cache, i, j)
	var h11 := _corner_h(rel, cache, i + 1, j + 1)
	if tx >= ty:
		var h10 := _corner_h(rel, cache, i + 1, j)
		return h00 + (h10 - h00) * tx + (h11 - h10) * ty
	var h01 := _corner_h(rel, cache, i, j + 1)
	return h00 + (h11 - h01) * tx + (h01 - h00) * ty

static func _corner_h(rel: Relief, cache: Dictionary, i: int, j: int) -> float:
	var key := Vector2i(i, j)
	var v = cache.get(key)
	if v == null:
		v = rel.h(i * NEAR_STEP, j * NEAR_STEP)
		cache[key] = v
	return v

## the tiles around a point built right away (the first view must not be bare)
func warm(at: Vector2) -> void:
	looking = at
	_shift(at.x)
	for t in tiles:
		var d := far_from(t["centre"], at)
		if d < TILE * 1.6 and t["far_state"] == 0:
			t["far_out"] = {}
			_far_job(t["far_out"], int(t["ix"]), int(t["iy"]))
			_apply_far(t)
		if d < TILE * 0.95 and t["state"] == 0:
			var out := {}
			_tile_job(out, int(t["ix"]), int(t["iy"]))
			t["out"] = out
			_apply_tile(t)
	for p in places:
		if p["state"] == 0 and far_from(Vector2(p["x"], p["z"]), at) < 180.0:
			var out2 := {}
			_place_job(out2, _builder_of(p))
			p["out"] = out2
			_apply_place(p)

## whatever lies the other side of the cut of the map is brought round to the side looked at
func _shift(x: float) -> void:
	for t in tiles:
		var off: float = round((x - (t["centre"] as Vector2).x) / Mappa.W) * Mappa.W
		if off != float(t["off"]):
			t["off"] = off
			for k in ["far", "near"]:
				if t[k] != null:
					(t[k] as Node3D).position.x = off
	for p in places:
		var off2: float = round((x - float(p["x"])) / Mappa.W) * Mappa.W
		var n: Node3D = p["node"]
		if is_instance_valid(n) and absf(n.position.x - float(p["x"]) - off2) > 1.0:
			n.position.x = float(p["x"]) + off2

## every frame: finish what the workers have done (one piece a frame) and give them more
func update(cam_ground: Vector2) -> void:
	looking = cam_ground
	_shift(cam_ground.x)
	var applied := false
	for t in tiles:
		for kind: String in ["far_", ""]:
			var st: int = t[kind + "state"]
			if st == 1 and WorkerThreadPool.is_task_completed(int(t[kind + "task"])):
				WorkerThreadPool.wait_for_task_completion(int(t[kind + "task"]))
				jobs -= 1
				t[kind + "state"] = 3   # done, waiting to be applied
				st = 3
			if st == 3 and not applied:
				if kind == "":
					_apply_tile(t)
				else:
					_apply_far(t)
				applied = true
	for e in extra:
		if e["state"] == 1 and WorkerThreadPool.is_task_completed(int(e["task"])):
			WorkerThreadPool.wait_for_task_completion(int(e["task"]))
			jobs -= 1
			e["state"] = 3
		if e["state"] == 3 and not applied:
			e["state"] = 2
			(e["done"] as Callable).call(e["out"].get("r"))
			applied = true
		if e["state"] == 0 and jobs < MAX_JOBS:
			e["out"] = {}
			e["task"] = WorkerThreadPool.add_task(_extra_job.bind(e["out"], e["build"]))
			e["state"] = 1
			jobs += 1
	for p in places:
		if p["state"] == 1 and WorkerThreadPool.is_task_completed(int(p["task"])):
			WorkerThreadPool.wait_for_task_completion(int(p["task"]))
			jobs -= 1
			p["state"] = 3
		if p["state"] == 3 and not applied:
			_apply_place(p)
			applied = true
	if Engine.get_process_frames() % 30 == 0:
		_release(cam_ground)
	if jobs >= MAX_JOBS:
		return
	# the next piece of work: the nearest tile or place still missing
	var best: Dictionary = {}
	var bd := INF
	var what := ""
	for t in tiles:
		if t["state"] != 0 and t["far_state"] != 0:
			continue
		var d := far_from(t["centre"], cam_ground)
		if t["far_state"] == 0 and d < FAR_BUILD and d - 150.0 < bd:
			bd = d - 150.0
			best = t
			what = "far"
		if t["state"] == 0 and d < NEAR_BUILD and d < bd:
			bd = d
			best = t
			what = "near"
	for p in places:
		if p["state"] == 0:
			var d2 := far_from(Vector2(p["x"], p["z"]), cam_ground)
			if d2 < PLACE_BUILD and d2 - 60.0 < bd:
				bd = d2 - 60.0
				best = p
				what = "place"
	if best.is_empty():
		return
	match what:
		"far":
			best["far_out"] = {}
			best["far_task"] = WorkerThreadPool.add_task(_far_job.bind(best["far_out"], int(best["ix"]), int(best["iy"])))
			best["far_state"] = 1
		"near":
			best["out"] = {}
			best["task"] = WorkerThreadPool.add_task(_tile_job.bind(best["out"], int(best["ix"]), int(best["iy"])))
			best["state"] = 1
		_:
			best["out"] = {}
			best["task"] = WorkerThreadPool.add_task(_place_job.bind(best["out"], _builder_of(best)))
			best["state"] = 1
	jobs += 1

## the detail left far behind is thrown away: the phone keeps only the country around you
func _release(at: Vector2) -> void:
	for t in tiles:
		if t["state"] == 2 and far_from(t["centre"], at) > NEAR_FREE:
			(t["near"] as Node).queue_free()
			t["near"] = null
			for k in ["fine", "mid", "wide"]:
				t.erase(k)
			t["state"] = 0
			if t["far"] != null:
				(t["far"] as MeshInstance3D).visibility_range_begin = 0.0
	for p in places:
		if p["state"] == 2 and far_from(Vector2(p["x"], p["z"]), at) > PLACE_FREE:
			_drop_meshes(p)
	_fars = _fars.filter(func(w): return is_instance_valid(w) and not w.is_queued_for_deletion())

## any other work for a worker: `build` runs in the thread, `done` gets its result on the main thread
func add_job(build: Callable, done: Callable) -> void:
	extra.append({"build": build, "done": done, "state": 0, "task": -1, "out": {}})

func _extra_job(out: Dictionary, build: Callable) -> void:
	out["r"] = build.call()

## what is still missing from the view around the point looked at
func busy() -> int:
	var n := 0
	for t in tiles:
		var d := far_from(t["centre"], looking)
		if d < NEAR_BUILD * 0.7 and t["state"] != 2:
			n += 1
		if d < NEAR_BUILD * 1.6 and t["far_state"] != 2:
			n += 1
	for p in places:
		if p["state"] != 2 and far_from(Vector2(p["x"], p["z"]), looking) < PLACE_BUILD * 0.5:
			n += 1
	for e in extra:
		if e["state"] != 2:
			n += 1
	return n

## leave the scene: wait for the workers so they do not write into freed memory
func _exit_tree() -> void:
	for t in tiles:
		if t["state"] == 1:
			WorkerThreadPool.wait_for_task_completion(int(t["task"]))
		if t["far_state"] == 1:
			WorkerThreadPool.wait_for_task_completion(int(t["far_task"]))
	for p in places:
		if p["state"] == 1:
			WorkerThreadPool.wait_for_task_completion(int(p["task"]))
	for e in extra:
		if e["state"] == 1:
			WorkerThreadPool.wait_for_task_completion(int(e["task"]))

# ---------------------------------------------------------------- ground

func _far_job(out: Dictionary, ix: int, iy: int) -> void:
	out["arr"] = _ground_arrays(ix, iy, FAR_STEP, -0.35)

func _apply_far(t: Dictionary) -> void:
	t["far_state"] = 2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t["far_out"]["arr"])
	t["far_out"] = {}
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = land_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.x = float(t["off"])
	if t["near"] != null:
		mi.visibility_range_begin = NEAR_R - 25.0
		mi.visibility_range_begin_margin = 20.0
	add_child(mi)
	t["far"] = mi

## the ground of a tile: heights, normals from the neighbours, masks in the colour (farm, wood, road),
## the raw height in UV.x, the climate in UV2; a skirt hangs from the edges so tiles of different
## detail never show a gap
func _ground_arrays(ix: int, iy: int, step: float, drop: float) -> Array:
	var n := int(round(TILE / step))
	var W := n + 1
	var x0 := ix * TILE
	var y0 := iy * TILE
	# heights with a one-cell border for the normals
	var B := W + 2
	var hh := PackedFloat32Array()
	hh.resize(B * B)
	for j in B:
		for i in B:
			hh[j * B + i] = relief.h(x0 + (i - 1) * step, y0 + (j - 1) * step)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var clim := PackedVector2Array()
	var count := W * W + 4 * W
	verts.resize(count)
	norms.resize(count)
	cols.resize(count)
	uvs.resize(count)
	clim.resize(count)
	for j in W:
		for i in W:
			var x := x0 + i * step
			var y := y0 + j * step
			var k := j * W + i
			var bi := (j + 1) * B + (i + 1)
			var nrm := Vector3(hh[bi - 1] - hh[bi + 1], 2.0 * step, hh[bi - B] - hh[bi + B]).normalized()
			var s := relief.smooth(x, y)
			var fm := relief.at(relief.farm, x, y) * clampf((0.3 - s) / 0.06, 0.0, 1.0) * clampf((nrm.y - 0.9) / 0.06, 0.0, 1.0)
			var wd := 0.0
			if s > 0.05 and s < 0.55:
				var nv := relief.woods(x, y)
				wd = clampf((nv + 0.05) * 5.0, 0.0, 1.0)
				if s > 0.3:
					wd = maxf(wd, clampf((nv + 0.35) * 5.0, 0.0, 0.8))
				wd *= 1.0 - fm
			verts[k] = Vector3(x, hh[bi] + drop, y)
			norms[k] = nrm
			cols[k] = Color(fm, wd, relief.at(relief.road, x, y), 1.0)
			uvs[k] = Vector2(s, 0.0)
			clim[k] = relief.climate(x, y)
	# the skirt: a copy of each edge row, 6 units lower
	var edges := [[0, 1, 0], [0, 1, n], [1, 0, 0], [1, 0, n]]
	var base := W * W
	for e in 4:
		for q in W:
			var i2: int = q if edges[e][0] == 0 else edges[e][2]
			var j2: int = q if edges[e][0] == 1 else edges[e][2]
			var src := j2 * W + i2
			var k2: int = base + e * W + q
			verts[k2] = verts[src] - Vector3(0, 6.0, 0)
			norms[k2] = norms[src]
			cols[k2] = cols[src]
			uvs[k2] = uvs[src]
			clim[k2] = clim[src]
	var idx := PackedInt32Array()
	idx.resize(n * n * 6 + 4 * n * 12)
	var w := 0
	for j in n:
		for i in n:
			var a := j * W + i
			idx[w] = a; idx[w + 1] = a + 1; idx[w + 2] = a + W + 1
			idx[w + 3] = a; idx[w + 4] = a + W + 1; idx[w + 5] = a + W
			w += 6
	for e in 4:
		for q in n:
			var top0: int
			var top1: int
			if edges[e][0] == 0:
				top0 = int(edges[e][2]) * W + q
				top1 = int(edges[e][2]) * W + q + 1
			else:
				top0 = q * W + int(edges[e][2])
				top1 = (q + 1) * W + int(edges[e][2])
			var b0: int = base + e * W + q
			var b1: int = b0 + 1
			idx[w] = top0; idx[w + 1] = top1; idx[w + 2] = b1
			idx[w + 3] = top0; idx[w + 4] = b1; idx[w + 5] = b0
			idx[w + 6] = top0; idx[w + 7] = b1; idx[w + 8] = top1
			idx[w + 9] = top0; idx[w + 10] = b0; idx[w + 11] = b1
			w += 12
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_TEX_UV2] = clim
	arr[Mesh.ARRAY_INDEX] = idx
	return arr

# ---------------------------------------------------------------- the work of a tile (worker thread)

func _tile_job(out: Dictionary, ix: int, iy: int) -> void:
	out["ground"] = _ground_arrays(ix, iy, NEAR_STEP, 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = c.seed * 7919 + ix * 131 + iy * 977
	var x0 := ix * TILE
	var y0 := iy * TILE
	var lists := {}
	for k in SPECIES:
		lists[k] = []
	# woods, hedgerow trees, coastal pines, alpine firs
	var step := 1.8
	var n := int(TILE / step)
	for j in n:
		for i in n:
			var x := x0 + (i + rng.randf()) * step
			var y := y0 + (j + rng.randf()) * step
			var hgt := relief.smooth(x, y)
			if hgt < 0.03 or hgt > 0.6:
				continue
			if relief.at(relief.road, x, y) > 0.55 or relief.at(relief.town, x, y) > 0.4:
				continue
			var fm := relief.at(relief.farm, x, y)
			var nv := relief.woods(x, y)
			var wood := nv > 0.0 or (hgt > 0.3 and nv > -0.3)
			var cl := relief.climate(x, y)
			var biome := Mappa.biome(cl.x, cl.y)
			var grow: Dictionary = GROWTH[biome]
			var pt := 0.02 * dens
			if wood and fm < 0.45:
				pt = minf(1.0, 1.3 * dens) * (1.0 if hgt < 0.48 else 0.45) * (1.0 - fm * 0.8) * float(grow.get("woods", 1.0))
			elif fm > 0.3:
				pt = 0.05 * dens
			else:
				pt = float(grow.get("lone", 0.02)) * dens
			if rng.randf() > pt:
				continue
			var r := rng.randf()
			var sp := "oak"
			if not grow.is_empty():
				if fm > 0.3 and biome == Mappa.MEDITERRANEO:
					sp = "cypress" if r < 0.5 else "olive"
				else:
					var table: Dictionary = grow["wood"] if wood else grow["open"]
					for k in table:
						sp = k
						r -= float(table[k])
						if r <= 0.0:
							break
					# high on the slopes only the hardy ones
					if hgt > 0.42 and biome != Mappa.DESERTO:
						sp = "fir"
				lists[sp].append(Vector3(x, relief.h(x, y) - 0.15, y))
				continue
			if hgt > 0.4:
				sp = "fir"
			elif hgt > 0.3:
				sp = "fir" if r < 0.5 else "oak"
			elif hgt < 0.1 and not wood:
				sp = "pine" if r < 0.55 else "olive"
			elif fm > 0.3:
				sp = "cypress" if r < 0.45 else ("oak" if r < 0.75 else "fruit")
			elif hgt > 0.18:
				sp = "chestnut" if r < 0.45 else ("oak" if r < 0.85 else "birch")
			elif hgt < 0.1:
				sp = "pine" if r < 0.45 else "oak"
			else:
				sp = "oak" if r < 0.7 else ("chestnut" if r < 0.9 else "birch")
			lists[sp].append(Vector3(x, relief.h(x, y) - 0.15, y))
	# orchards and vineyards on the plots whose centre lies in this tile
	var vines: Array = []
	var seen := {}
	var fstep := 2.0
	var fn := int(TILE / fstep)
	for j in fn:
		for i in fn:
			var x := x0 + i * fstep
			var y := y0 + j * fstep
			if relief.at(relief.farm, x, y) < 0.55:
				continue
			var fa := Places.field_at(Vector2(x, y))
			if fa[0] != "orchard" and fa[0] != "vines":
				continue
			var cen := Places.field_point(fa[1], fa[2], 0.5, 0.5)
			if cen.x < x0 or cen.y < y0 or cen.x >= x0 + TILE or cen.y >= y0 + TILE:
				continue
			var key := "%d_%d_%d" % [int(fa[1] * 1000), int(fa[2].x), int(fa[2].y)]
			if seen.has(key):
				continue
			seen[key] = true
			if fa[0] == "orchard":
				var olive := Places.hash12(fa[2] + Vector2(7.0, 3.0)) < 0.6
				for a in 3:
					for b in 2:
						var q := Places.field_point(fa[1], fa[2], (a + 0.5) / 3.0, (b + 0.5) / 2.0)
						var sq := relief.smooth(q.x, q.y)
						if sq > 0.04 and sq < 0.3 and not relief.near_town(q):
							lists["olive" if olive else "fruit"].append(Vector3(q.x, relief.h(q.x, q.y) - 0.1, q.y))
			else:
				for k in 9:
					var a2 := Places.field_point(fa[1], fa[2], (k + 0.5) / 9.0, 0.08)
					var b2 := Places.field_point(fa[1], fa[2], (k + 0.5) / 9.0, 0.92)
					var m := (a2 + b2) * 0.5
					var sm := relief.smooth(m.x, m.y)
					if sm < 0.04 or sm > 0.3 or relief.near_town(m):
						continue
					vines.append([Vector3(m.x, relief.h(m.x, m.y) - 0.05, m.y), a2.distance_to(b2), atan2(b2.x - a2.x, b2.y - a2.y)])
	# trees along the rivers in this tile
	for rv in c.rivers:
		var path: PackedVector2Array = rv
		for k in range(2, path.size() - 2, 2):
			var a3 := path[k]
			if a3.x < x0 or a3.y < y0 or a3.x >= x0 + TILE or a3.y >= y0 + TILE:
				continue
			if rng.randf() > 0.55 * dens:
				continue
			var side := (path[k + 1] - a3).normalized().orthogonal() * (5.5 + rng.randf() * 2.0) * (1.0 if rng.randf() < 0.5 else -1.0)
			var q2 := a3 + side
			if relief.smooth(q2.x, q2.y) > 0.03:
				var cr := relief.climate(q2.x, q2.y)
				var warm: bool = Mappa.biome(cr.x, cr.y) in [Mappa.DESERTO, Mappa.SAVANA, Mappa.GIUNGLA]
				var bank := "palm" if warm else ("poplar" if rng.randf() < 0.6 else "willow")
				lists[bank].append(Vector3(q2.x, relief.h(q2.x, q2.y) - 0.15, q2.y))
	# crowns touch, they do not grow into each other: orchard rows first, then the woods
	var groups: Array = []
	for k in ["olive", "fruit", "cypress", "poplar", "birch", "fir", "pine", "chestnut", "oak", "willow",
			"baobab", "jungle", "acacia", "palm", "larch", "bamboo", "cactus", "broadleaf", "scrub", "heath"]:
		if lists.has(k):
			groups.append([lists[k], float(tree_r.get(k, 2.0))])
	Flora.space_out(groups, 0.46)
	# the buffers for the MultiMeshes, lot by lot: near (each species) and far (a sparse subset)
	var near: Array = []      # [species, buffer]
	var far: Array = []       # [group, buffer]
	var thin := 2 if Settings.quality >= 2 else 3
	var lot := TILE / CHUNKS
	for cy in CHUNKS:
		for cx in CHUNKS:
			var lots := {}
			for k in SPECIES:
				var l: Array = (lists[k] as Array).filter(func(q: Vector3):
					return clampi(int((q.x - x0) / lot), 0, CHUNKS - 1) == cx and clampi(int((q.z - y0) / lot), 0, CHUNKS - 1) == cy)
				if l.is_empty():
					continue
				var small: bool = k in ["olive", "fruit"]
				near.append([k, _buffer(l, rng, 0.42 if small else 0.56, 0.58 if small else 0.92)])
				var fg: String = FAR_OF[k]
				var sub: Array = lots.get(fg, [])
				# far off one clump stands for two or three trees
				for q in range(0, l.size(), thin):
					sub.append(l[q])
				lots[fg] = sub
			for g in lots:
				far.append([g, _buffer(lots[g], rng, 0.75 if thin == 2 else 0.9, 1.12 if thin == 2 else 1.32)])
	out["near"] = near
	out["far"] = far
	out["vines"] = _vine_buffer(vines, rng)
	out["farms"] = _farms(x0, y0, rng)
	out["life"] = _life(x0, y0, rng)

## MultiMesh data: 12 floats of transform, 4 of colour (white), 4 of custom (tint, light, phase)
func _buffer(pts: Array, rng: RandomNumberGenerator, s0: float, s1: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(pts.size() * 20)
	for k in pts.size():
		var p: Vector3 = pts[k]
		var s := rng.randf_range(s0, s1)
		var sy := s * rng.randf_range(0.9, 1.12)
		var a := rng.randf() * TAU
		var co := cos(a)
		var si := sin(a)
		var o := k * 20
		b[o] = co * s; b[o + 1] = 0.0; b[o + 2] = si * s; b[o + 3] = p.x
		b[o + 4] = 0.0; b[o + 5] = sy; b[o + 6] = 0.0; b[o + 7] = p.y
		b[o + 8] = -si * s; b[o + 9] = 0.0; b[o + 10] = co * s; b[o + 11] = p.z
		b[o + 12] = 1.0; b[o + 13] = 1.0; b[o + 14] = 1.0; b[o + 15] = 1.0
		b[o + 16] = rng.randf() * rng.randf(); b[o + 17] = rng.randf(); b[o + 18] = rng.randf(); b[o + 19] = 1.0
	return b

func _vine_buffer(rows: Array, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(rows.size() * 20)
	for k in rows.size():
		var r: Array = rows[k]
		var p: Vector3 = r[0]
		var bs := Basis(Vector3.UP, float(r[2])).scaled(Vector3(0.9, 0.7, float(r[1])))
		var o := k * 20
		b[o] = bs.x.x; b[o + 1] = bs.y.x; b[o + 2] = bs.z.x; b[o + 3] = p.x
		b[o + 4] = bs.x.y; b[o + 5] = bs.y.y; b[o + 6] = bs.z.y; b[o + 7] = p.y
		b[o + 8] = bs.x.z; b[o + 9] = bs.y.z; b[o + 10] = bs.z.z; b[o + 11] = p.z
		b[o + 12] = 1.0; b[o + 13] = 1.0; b[o + 14] = 1.0; b[o + 15] = 1.0
		b[o + 16] = rng.randf() * 0.3; b[o + 17] = rng.randf(); b[o + 18] = rng.randf(); b[o + 19] = 1.0
	return b

## farmhouses, barns and haystacks in the fields of this tile (built at 1/FARM_K scale)
func _farms(x0: float, y0: float, rng: RandomNumberGenerator) -> Array:
	var K := 1.0 / FARM_K
	var st := Arch.begin()
	var any := false
	for k in 250:
		var x := x0 + rng.randf() * TILE
		var y := y0 + rng.randf() * TILE
		var fm := relief.at(relief.farm, x, y)
		if fm < 0.45 or relief.at(relief.town, x, y) > 0.3 or relief.smooth(x, y) < 0.04:
			continue
		var r := rng.randf()
		if r < 0.05:
			Arch.farmhouse(st, Vector3(x, relief.h(x, y), y) * K + Vector3(0, -0.3, 0), rng.randf() * TAU, rng)
			if rng.randf() < 0.5:
				var bx := x + rng.randf_range(2.4, 3.0)
				var bz := y + rng.randf_range(-1.8, 1.8)
				Arch.barn(st, Vector3(bx, relief.h(bx, bz), bz) * K + Vector3(0, -0.2, 0), rng.randf() * TAU)
			any = true
		elif r < 0.11:
			var q := Vector3(x, relief.h(x, y), y) * K
			Arch.cylinder(st, q, 0.7, 0.8, 7, Color(0.82, 0.7, 0.38), Arch.STRAW)
			Arch.cone(st, q + Vector3(0, 0.8, 0), 0.75, 1.0, 7, Color(0.84, 0.72, 0.4), Arch.STRAW)
			any = true
	return st.commit_to_arrays() if any else []

## peasants in the plots, flocks with their shepherds, cows by the farms (around places in this tile)
func _life(x0: float, y0: float, rng: RandomNumberGenerator) -> Dictionary:
	var men: Array = []
	var sheep: Array = []
	var cows: Array = []
	var homes: Array = []
	for s in c.sites:
		if s["kind"] == "villaggio":
			homes.append(Vector2(s["x"], s["y"]))
	for t in c.towns:
		homes.append(Vector2(t["x"], t["y"]))
	for hp in homes:
		if hp.x < x0 or hp.y < y0 or hp.x >= x0 + TILE or hp.y >= y0 + TILE:
			continue
		for k in 12:
			var p: Vector2 = hp + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(12.0, 28.0)
			var fa := Places.field_at(p)
			if relief.at(relief.farm, p.x, p.y) > 0.5 and fa[0] in ["wheat", "plough", "young"] and relief.smooth(p.x, p.y) > 0.04:
				men.append([p, rng.randf() * TAU])
		if rng.randf() < 0.7:
			var fp: Vector2 = hp + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(26.0, 40.0)
			var fh := relief.smooth(fp.x, fp.y)
			if fh > 0.05 and fh < 0.4:
				for k in rng.randi_range(14, 26):
					sheep.append([fp + Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0)), rng.randf() * TAU])
				men.append([fp + Vector2(3.4, 0.0), rng.randf() * TAU])
		if rng.randf() < 0.6:
			var cp: Vector2 = hp + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(14.0, 22.0)
			if relief.smooth(cp.x, cp.y) > 0.05:
				for k in rng.randi_range(3, 7):
					cows.append([cp + Vector2(rng.randf_range(-2.5, 2.5), rng.randf_range(-2.5, 2.5)), rng.randf() * TAU])
	var out := {}
	var heights := {}
	var herds := {}
	_wild(x0, y0, herds)
	for k in herds:
		if k == "sheep":
			sheep.append_array(herds[k])
		else:
			out["w_" + k] = herds[k]
	for pair in [["men", men, 0.31], ["sheep", sheep, 0.3], ["cow", cows, 0.32]]:
		var list: Array = pair[1]
		if list.is_empty():
			continue
		var b := PackedFloat32Array()
		b.resize(list.size() * 12)
		for k in list.size():
			var p: Vector2 = list[k][0]
			var s: float = pair[2] * rng.randf_range(0.9, 1.1)
			var a: float = list[k][1]
			var o := k * 12
			b[o] = cos(a) * s; b[o + 1] = 0.0; b[o + 2] = sin(a) * s; b[o + 3] = p.x
			b[o + 4] = 0.0; b[o + 5] = s; b[o + 6] = 0.0; b[o + 7] = grid_y(relief, heights, p.x, p.y)
			b[o + 8] = -sin(a) * s; b[o + 9] = 0.0; b[o + 10] = cos(a) * s; b[o + 11] = p.y
		out[pair[0]] = b
	for k in out.keys():
		if (k as String).begins_with("w_") and out[k] is Array:
			var list2: Array = out[k]
			var kind := (k as String).substr(2)
			var sc: float = SCALE_OF.get(kind, 0.3)
			var b2 := PackedFloat32Array()
			b2.resize(list2.size() * 12)
			for j in list2.size():
				var p2: Vector2 = list2[j][0]
				var s2: float = sc * rng.randf_range(0.9, 1.12)
				var a2: float = list2[j][1]
				var o2 := j * 12
				b2[o2] = cos(a2) * s2; b2[o2 + 1] = 0.0; b2[o2 + 2] = sin(a2) * s2; b2[o2 + 3] = p2.x
				b2[o2 + 4] = 0.0; b2[o2 + 5] = s2; b2[o2 + 6] = 0.0; b2[o2 + 7] = grid_y(relief, heights, p2.x, p2.y)
				b2[o2 + 8] = -sin(a2) * s2; b2[o2 + 9] = 0.0; b2[o2 + 10] = cos(a2) * s2; b2[o2 + 11] = p2.y
			out[k] = b2
	return out

## herds of the climate's wild beasts, on open ground away from towns and fields: kind -> [[point, yaw]]
func _wild(x0: float, y0: float, herds: Dictionary) -> void:
	var wr := RandomNumberGenerator.new()
	wr.seed = int(x0 * 131.0 + y0 * 7.0) + c.seed * 17 + 909
	var cell := 48.0
	var n := int(TILE / cell)
	for j in n:
		for i in n:
			var p := Vector2(x0 + (i + wr.randf()) * cell, y0 + (j + wr.randf()) * cell)
			var chance := wr.randf()
			var pick := wr.randf()
			var s := relief.smooth(p.x, p.y)
			if s < 0.04 or s > 0.6 or relief.near_town(p) or relief.at(relief.farm, p.x, p.y) > 0.3:
				continue
			var cl := relief.climate(p.x, p.y)
			var biome := Mappa.biome(cl.x, cl.y)
			if chance > HERD_CHANCE[clampi(biome, 0, HERD_CHANCE.size() - 1)] * dens:
				continue
			var row := Fauna.pick(biome, pick)
			var kind: String = row[0]
			if kind == "seal" and s > 0.1:
				kind = "reindeer"
			var count := wr.randi_range(int(row[1]), int(row[2]))
			var list: Array = herds.get(kind, [])
			var face := wr.randf() * TAU
			for k in count:
				var q := p + Vector2(wr.randf_range(-1.0, 1.0), wr.randf_range(-1.0, 1.0)) * (1.2 + sqrt(count) * 0.8)
				if relief.smooth(q.x, q.y) < 0.035:
					continue
				list.append([q, face + wr.randf_range(-0.7, 0.7)])
			herds[kind] = list

# ---------------------------------------------------------------- handing a finished tile to the scene

func _apply_tile(t: Dictionary) -> void:
	var out: Dictionary = t["out"]
	t["state"] = 2
	var node := Node3D.new()
	node.position.x = float(t["off"])
	add_child(node)
	t["near"] = node
	var gm := ArrayMesh.new()
	gm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out["ground"])
	var g := MeshInstance3D.new()
	g.mesh = gm
	g.material_override = land_mat
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.visibility_range_end = NEAR_R
	g.visibility_range_end_margin = 20.0
	node.add_child(g)
	# the coarse ground takes over beyond the near range (and sits a little lower)
	if t["far"] != null:
		var far: MeshInstance3D = t["far"]
		far.visibility_range_begin = NEAR_R - 25.0
		far.visibility_range_begin_margin = 20.0
	# modelled trees only close by, on a phone closer still; beyond them one clump each
	var crown := 150.0 if Settings.quality >= 2 else 92.0
	# everything small hangs from `fine`, put away when the eye draws back
	var fine := Node3D.new()
	node.add_child(fine)
	t["fine"] = fine
	for lot in out["near"]:
		_mm(fine, near_meshes[lot[0]], lot[1], true, flora_mat, 0.0, crown)
	for lot in out["far"]:
		var woods := _mm(fine, far_meshes[lot[0]], lot[1], true, flora_mat, crown - 14.0, 0.0)
		if woods and Settings.quality < 2:
			woods.visibility_range_end = maxf(REACH_MIN, _reach)
			woods.visibility_range_end_margin = 20.0
			_fars.append(woods)
	if (out["vines"] as PackedFloat32Array).size() > 0:
		_mm(fine, vine_mesh, out["vines"], true, flora_mat, 0.0, 170.0)
	var fa: Array = out["farms"]
	if not fa.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = Places.mesh(fa)
		mi.material_override = arch_mat
		mi.scale = Vector3.ONE * FARM_K
		mi.visibility_range_end = 320.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
	for k in out["life"]:
		var wild: bool = (k as String).begins_with("w_")
		_mm(fine, life_meshes[k], out["life"][k], false, fauna_mat if wild else vc_mat, 0.0, 110.0 if Settings.quality >= 2 else 80.0)
	for step: Array in [["mid", 3, 1.7, 1.25], ["wide", 9, 2.9, 1.6]]:
		var group := Node3D.new()
		node.add_child(group)
		t[step[0]] = group
		var thin := _thin(out["far"], step[1], step[2], step[3])
		for k in thin:
			var clumps := _mm(group, far_meshes[k], thin[k], true, flora_mat, 0.0, 0.0)
			if clumps and step[0] == "mid" and Settings.quality < 2:
				clumps.visibility_range_end = maxf(REACH_MIN, _reach)
				_fars.append(clumps)
	_show_level(t)
	t["out"] = {}

## one far tree in `every`, wider and taller, gathered in a single lot per shape for the whole tile
static func _thin(lots: Array, every: int, wide: float, tall: float) -> Dictionary:
	var out := {}
	var n := 0
	for lot in lots:
		var buf: PackedFloat32Array = lot[1]
		var kept: PackedFloat32Array = out.get(lot[0], PackedFloat32Array())
		for i in buf.size() / 20:
			n += 1
			if n % every != 0:
				continue
			var one := buf.slice(i * 20, i * 20 + 20)
			for k: int in [0, 2, 4, 6, 8, 10]:
				one[k] *= wide
			for k: int in [1, 5, 9]:
				one[k] *= tall
			kept.append_array(one)
		out[lot[0]] = kept
	return out

func _show_level(t: Dictionary) -> void:
	if not t.has("fine"):
		return
	(t["fine"] as Node3D).visible = level == 0
	(t["mid"] as Node3D).visible = level == 1
	(t["wide"] as Node3D).visible = level == 2

## a place from high up: the plain model only, and the smallest ones not at all from the realm's height
func _place_level(p: Dictionary) -> void:
	if not p.has("a") or not is_instance_valid(p["a"]) or not is_instance_valid(p["b"]):
		return
	(p["a"] as MeshInstance3D).visible = level == 0
	var b: MeshInstance3D = p["b"]
	b.visibility_range_begin = float(p["r"]) - 15.0 if level == 0 else 0.0
	b.visible = not (level == 2 and p.get("small", false))

## on a phone the distant woods stop in the haze; pulled back, the eye reaches further
func zoomed(dist: float) -> void:
	var k := 1.6 if Settings.quality >= 2 else 1.0
	var lv := level
	if lv == 0 and dist > MID_AT * k * 1.05:
		lv = 1
	if lv == 1 and dist > WIDE_AT * k * 1.05:
		lv = 2
	if lv == 2 and dist < WIDE_AT * k * 0.95:
		lv = 1
	if lv == 1 and dist < MID_AT * k * 0.95:
		lv = 0
	if lv != level:
		level = lv
		for t in tiles:
			_show_level(t)
		for p in places:
			_place_level(p)
	var want := maxf(REACH_MIN, dist * 5.0)
	if absf(want - _reach) < _reach * 0.12:
		return
	_reach = want
	for woods in _fars:
		if is_instance_valid(woods):
			(woods as MultiMeshInstance3D).visibility_range_end = want

func _mm(parent: Node3D, mesh: Mesh, buf: PackedFloat32Array, extra: bool, mat: Material, vis_begin: float, vis_end: float) -> MultiMeshInstance3D:
	var stride := 20 if extra else 12
	if buf.size() < stride:
		return null
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = extra
	m.use_custom_data = extra
	m.mesh = mesh
	m.instance_count = buf.size() / stride
	m.buffer = buf
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_begin > 0.0:
		mi.visibility_range_begin = vis_begin
		mi.visibility_range_begin_margin = 15.0
	if vis_end > 0.0:
		mi.visibility_range_end = vis_end
		mi.visibility_range_end_margin = 15.0
	parent.add_child(mi)
	return mi

# ---------------------------------------------------------------- places (towns, castles, villages ...)

## a place to be built when the eye comes near. `maker` is called then, on the main thread, and
## returns the Callable a worker runs, which yields [near arrays, far arrays]
func add_place(node: Node3D, maker: Callable) -> Dictionary:
	var p := {"node": node, "maker": maker, "state": 0, "task": -1, "out": {}, "x": node.position.x, "z": node.position.z}
	places.append(p)
	return p

func _builder_of(p: Dictionary) -> Callable:
	return (p["maker"] as Callable).call()

func _drop_meshes(p: Dictionary) -> void:
	if is_instance_valid(p["node"]):
		for k in ["a", "b"]:
			if p.has(k) and is_instance_valid(p[k]):
				(p[k] as Node).queue_free()
	p.erase("a")
	p.erase("b")
	p["state"] = 0
	p["out"] = {}

## rebuild a place (a town changed hands): drop the old meshes, queue it again
func rebuild(p: Dictionary, maker: Callable) -> void:
	if p["state"] == 1:
		WorkerThreadPool.wait_for_task_completion(int(p["task"]))
		jobs -= 1
	_drop_meshes(p)
	p["maker"] = maker

func _place_job(out: Dictionary, build: Callable) -> void:
	out["lods"] = build.call()

func _apply_place(p: Dictionary) -> void:
	p["state"] = 2
	var lods: Array = (p["out"] as Dictionary).get("lods", [[], []])
	var node: Node3D = p["node"]
	if not is_instance_valid(node):
		return
	var r := 120.0 if Settings.quality == 0 else 200.0
	var a := MeshInstance3D.new()
	a.mesh = Places.mesh(lods[0])
	a.material_override = arch_mat
	a.visibility_range_end = r
	a.visibility_range_end_margin = 15.0
	node.add_child(a)
	var b := MeshInstance3D.new()
	b.mesh = Places.mesh(lods[1])
	b.material_override = arch_mat
	b.visibility_range_begin = r - 15.0
	b.visibility_range_begin_margin = 15.0
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(b)
	p["a"] = a
	p["b"] = b
	p["r"] = r
	_place_level(p)
	p["out"] = {}
