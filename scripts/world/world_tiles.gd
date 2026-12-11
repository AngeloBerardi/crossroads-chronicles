class_name WorldTiles
extends Node3D
## The campaign land drawn in tiles that are built while you play, so the large map opens at once
## and stays light on a phone:
## - every tile has a far version (coarse ground) made at the start;
## - near the camera a tile gets its full ground, woods, vineyards, farms and flocks, built in a
##   worker thread (WorkerThreadPool) and handed to the scene a little at a time;
## - towns and other places are built the same way, the nearest first.
## Worker threads only compute arrays; meshes and nodes are made on the main thread.

const TILE := 240.0
const NEAR_R := 420.0           # full detail within this distance of the camera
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
var arch_mat: ShaderMaterial
var n_tiles := 0
var tiles: Array = []           # {ix, iy, far, near, state, task, out, centre}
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

const SPECIES := ["oak", "chestnut", "birch", "fir", "pine", "olive", "cypress", "poplar", "willow", "fruit"]
const FAR_OF := {"oak": "broad", "chestnut": "broad", "birch": "broad", "fruit": "broad", "olive": "broad", "willow": "broad",
	"fir": "fir", "cypress": "column", "poplar": "column", "pine": "umbrella"}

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
		"chestnut": Flora.chestnut(c.seed, 1), "willow": Flora.willow(c.seed, 1), "fruit": Flora.fruit_tree(c.seed, 1)}
	var low := Settings.quality < 2
	far_meshes = {"broad": Flora.far("broad", low), "fir": Flora.far("fir", low), "column": Flora.far("column", low), "umbrella": Flora.far("umbrella", low)}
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
	Figures.level = 0
	for b in c.bridges:
		var at: Vector2 = b["p"]
		decks.append([at, (b["dir"] as Vector2).normalized(), float(b["w"]) + 1.5, maxf(relief.h(at.x, at.y), 0.0) + Places.DECK])
	n_tiles = int(ceil(Campaign.SIZE / TILE))
	for iy in n_tiles:
		for ix in n_tiles:
			var t := {"ix": ix, "iy": iy, "far": null, "near": null, "state": 0, "task": -1, "out": {},
				"centre": Vector2((ix + 0.5) * TILE, (iy + 0.5) * TILE)}
			tiles.append(t)
			_far_ground(t)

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
	for t in tiles:
		if (t["centre"] as Vector2).distance_to(at) < TILE * 0.95:
			var out := {}
			_tile_job(out, int(t["ix"]), int(t["iy"]))
			t["out"] = out
			_apply_tile(t)
	for p in places:
		var n: Node3D = p["node"]
		if Vector2(n.position.x, n.position.z).distance_to(at) < 180.0:
			var out2 := {}
			_place_job(out2, p["build"])
			p["out"] = out2
			_apply_place(p)

## every frame: finish what the workers have done (one piece a frame) and give them more
func update(cam_ground: Vector2) -> void:
	var applied := false
	for t in tiles:
		if t["state"] == 1 and WorkerThreadPool.is_task_completed(int(t["task"])):
			WorkerThreadPool.wait_for_task_completion(int(t["task"]))
			jobs -= 1
			if not applied:
				_apply_tile(t)
				applied = true
			else:
				t["state"] = 3   # done, waiting to be applied
		elif t["state"] == 3 and not applied:
			_apply_tile(t)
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
	if jobs >= MAX_JOBS:
		return
	# the next piece of work: the nearest tile or place still missing
	var best: Dictionary = {}
	var bd := INF
	var is_place := false
	for t in tiles:
		if t["state"] == 0:
			var d := (t["centre"] as Vector2).distance_to(cam_ground)
			if d < bd:
				bd = d
				best = t
				is_place = false
	for p in places:
		if p["state"] == 0:
			var n: Node3D = p["node"]
			var d2 := Vector2(n.position.x, n.position.z).distance_to(cam_ground) - 60.0
			if d2 < bd:
				bd = d2
				best = p
				is_place = true
	if best.is_empty():
		return
	best["out"] = {}
	if is_place:
		best["task"] = WorkerThreadPool.add_task(_place_job.bind(best["out"], best["build"]))
	else:
		best["task"] = WorkerThreadPool.add_task(_tile_job.bind(best["out"], int(best["ix"]), int(best["iy"])))
	best["state"] = 1
	jobs += 1

## any other work for a worker: `build` runs in the thread, `done` gets its result on the main thread
func add_job(build: Callable, done: Callable) -> void:
	extra.append({"build": build, "done": done, "state": 0, "task": -1, "out": {}})

func _extra_job(out: Dictionary, build: Callable) -> void:
	out["r"] = build.call()

func busy() -> int:
	var n := 0
	for t in tiles:
		if t["state"] != 2:
			n += 1
	for p in places:
		if p["state"] != 2:
			n += 1
	return n

## leave the scene: wait for the workers so they do not write into freed memory
func _exit_tree() -> void:
	for t in tiles:
		if t["state"] == 1:
			WorkerThreadPool.wait_for_task_completion(int(t["task"]))
	for p in places:
		if p["state"] == 1:
			WorkerThreadPool.wait_for_task_completion(int(p["task"]))
	for e in extra:
		if e["state"] == 1:
			WorkerThreadPool.wait_for_task_completion(int(e["task"]))

# ---------------------------------------------------------------- ground

func _far_ground(t: Dictionary) -> void:
	var arr := _ground_arrays(int(t["ix"]), int(t["iy"]), FAR_STEP, -0.35)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = land_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	t["far"] = mi

## the ground of a tile: heights, normals from the neighbours, masks in the colour (farm, wood, road),
## the raw height in UV.x; a skirt hangs from the edges so tiles of different detail never show a gap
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
	var count := W * W + 4 * W
	verts.resize(count)
	norms.resize(count)
	cols.resize(count)
	uvs.resize(count)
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
			var pt := 0.02 * dens
			if wood and fm < 0.45:
				pt = minf(1.0, 1.3 * dens) * (1.0 if hgt < 0.48 else 0.45) * (1.0 - fm * 0.8)
			elif fm > 0.3:
				pt = 0.05 * dens
			if rng.randf() > pt:
				continue
			var r := rng.randf()
			var sp := "oak"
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
				lists["poplar" if rng.randf() < 0.6 else "willow"].append(Vector3(q2.x, relief.h(q2.x, q2.y) - 0.15, q2.y))
	# crowns touch, they do not grow into each other: orchard rows first, then the woods
	var groups: Array = []
	for k in ["olive", "fruit", "cypress", "poplar", "birch", "fir", "pine", "chestnut", "oak", "willow"]:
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
	return out

# ---------------------------------------------------------------- handing a finished tile to the scene

func _apply_tile(t: Dictionary) -> void:
	var out: Dictionary = t["out"]
	t["state"] = 2
	var node := Node3D.new()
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
		_mm(fine, life_meshes[k], out["life"][k], false, vc_mat, 0.0, 110.0 if Settings.quality >= 2 else 80.0)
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
	for woods: MultiMeshInstance3D in _fars:
		woods.visibility_range_end = want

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

## a place to be built: `build` returns [near arrays, far arrays] (run in a worker thread)
func add_place(node: Node3D, build: Callable) -> Dictionary:
	var p := {"node": node, "build": build, "state": 0, "task": -1, "out": {}}
	places.append(p)
	return p

## rebuild a place (a town changed hands): drop the old meshes, queue it again
func rebuild(p: Dictionary, build: Callable) -> void:
	if p["state"] == 1:
		WorkerThreadPool.wait_for_task_completion(int(p["task"]))
		jobs -= 1
	for ch in (p["node"] as Node3D).get_children():
		if ch is MeshInstance3D:
			ch.queue_free()
	p["build"] = build
	p["state"] = 0
	p["out"] = {}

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
