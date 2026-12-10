class_name Strade
extends RefCounted
## Roads, bridges and ports of the campaign map. Pure and rebuilt from the seed and the town list
## (never saved): every town joined to the network, villages and castles on short branches.
## Roads make marching quick; mountains slow it. Ports open the sea lanes.

const CELL := 6.0                 # road grid cell
const ROAD_SPEED := 1.35
const LINK := 240.0               # towns farther apart than this are not joined directly

static func build(c: Campaign) -> void:
	c.roads = []
	c.bridges = []
	var nodes: Array = []
	for t in c.towns:
		nodes.append(Vector2(t["x"], t["y"]))
	var n := nodes.size()
	if n == 0:
		return
	# a minimum spanning tree over the settlements (Prim), then links to the nearest neighbours
	var edges := {}
	var inside := PackedByteArray()
	inside.resize(n)
	inside[0] = 1
	var best := PackedFloat32Array()
	var from := PackedInt32Array()
	best.resize(n)
	from.resize(n)
	for i in n:
		best[i] = nodes[0].distance_to(nodes[i])
		from[i] = 0
	for step in n - 1:
		var pick := -1
		var bd := INF
		for i in n:
			if inside[i] == 0 and best[i] < bd:
				bd = best[i]
				pick = i
		if pick < 0:
			break
		inside[pick] = 1
		edges[_key(pick, from[pick])] = bd
		for i in n:
			if inside[i] == 0:
				var d: float = nodes[pick].distance_to(nodes[i])
				if d < best[i]:
					best[i] = d
					from[i] = pick
	for i in n:
		var near: Array = []
		for j in n:
			if j != i:
				near.append([nodes[i].distance_squared_to(nodes[j]), j])
		near.sort()
		for k in mini(2, near.size()):
			var j: int = near[k][1]
			if nodes[i].distance_to(nodes[j]) < LINK:
				edges[_key(i, j)] = nodes[i].distance_to(nodes[j])
	var grid := _builder(c)
	# long roads first: the later ones run into them and share the way
	var keys: Array = edges.keys()
	keys.sort_custom(func(x, y): return float(edges[x]) > float(edges[y]))
	for key in keys:
		var ab: PackedStringArray = (key as String).split("-")
		var a := int(ab[0])
		var b := int(ab[1])
		var pts := _lay(c, grid, nodes[a], nodes[b])
		if pts.size() > 1:
			c.roads.append({"a": a, "b": b, "pts": pts, "kind": "strada"})
	# lanes to the villages, abbeys, inns and the places of work
	for s in c.sites:
		var sp := Vector2(s["x"], s["y"])
		var bi := -1
		var bdist := INF
		for i in n:
			var d := sp.distance_to(nodes[i])
			if d < bdist:
				bdist = d
				bi = i
		if bi >= 0 and bdist < 200.0:
			var pts2 := _lay(c, grid, sp, nodes[bi])
			if pts2.size() > 1:
				c.roads.append({"a": bi, "b": -1 - int(s["id"]), "pts": pts2, "kind": "sentiero"})
	_grid(c)
	_bridges(c)
	_ports(c)
	if not c.land.is_empty():
		Mappa.build_nav(c)

static func _key(a: int, b: int) -> String:
	return "%d-%d" % [mini(a, b), maxi(a, b)]

## the surveyor's grid: slopes are dear, and the ground has its own little preferences
static func _builder(c: Campaign) -> AStarGrid2D:
	var g := AStarGrid2D.new()
	g.region = Rect2i(0, 0, Mappa.NG, Mappa.NG)
	g.cell_size = Vector2(Mappa.CELL, Mappa.CELL)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	g.update()
	var wob := FastNoiseLite.new()
	wob.seed = c.seed + 61
	wob.frequency = 0.03
	for k in Mappa.NG * Mappa.NG:
		var id := Vector2i(k % Mappa.NG, k / Mappa.NG)
		var h := c.heights[k]
		if h <= 0.0 or h >= Mappa.HIGH:
			g.set_point_solid(id, true)
			continue
		var w := 1.0 + maxf(0.0, h - 0.24) * 7.0 + maxf(0.0, wob.get_noise_2d(id.x * Mappa.CELL, id.y * Mappa.CELL)) * 1.3
		g.set_point_weight_scale(id, w)
	return g

## one road along the surveyor's best line, smoothed a little; later roads reuse it
static func _lay(c: Campaign, g: AStarGrid2D, a: Vector2, b: Vector2) -> PackedVector2Array:
	var from := Mappa.cell_of(a)
	var to := Mappa.cell_of(b)
	if g.is_point_solid(from):
		from = Mappa.cell_of(Mappa.snap(c, a))
	if g.is_point_solid(to):
		to = Mappa.cell_of(Mappa.snap(c, b))
	var raw: PackedVector2Array = g.get_point_path(from, to)
	if raw.size() < 2:
		return PackedVector2Array()
	for p in raw:
		var id := Mappa.cell_of(p)
		g.set_point_weight_scale(id, 0.62)
	var pts := raw.duplicate()
	for pass_ in 2:
		var prev := pts.duplicate()
		for k in range(1, pts.size() - 1):
			var q: Vector2 = prev[k] * 0.5 + (prev[k - 1] + prev[k + 1]) * 0.25
			if c.passable(q.x, q.y):
				pts[k] = q
	pts[0] = a
	pts[pts.size() - 1] = b
	return pts

## road distance from a settlement to all the others: id -> map units
static func distances(c: Campaign, a: int) -> Dictionary:
	var adj := {}
	for r in c.roads:
		if int(r["b"]) < 0:
			continue
		var pts: PackedVector2Array = r["pts"]
		var w := 0.0
		for k in pts.size() - 1:
			w += pts[k].distance_to(pts[k + 1])
		adj.get_or_add(int(r["a"]), []).append([int(r["b"]), w])
		adj.get_or_add(int(r["b"]), []).append([int(r["a"]), w])
	var dist := {a: 0.0}
	var open: Array = [[0.0, a]]
	while not open.is_empty():
		var bi := 0
		for k in range(1, open.size()):
			if float(open[k][0]) < float(open[bi][0]):
				bi = k
		var cur: Array = open[bi]
		open.remove_at(bi)
		var u: int = cur[1]
		if float(cur[0]) > float(dist.get(u, INF)):
			continue
		for e in adj.get(u, []):
			var nd := float(cur[0]) + float(e[1])
			if nd < float(dist.get(e[0], INF)):
				dist[e[0]] = nd
				open.append([nd, e[0]])
	return dist

static func _grid(c: Campaign) -> void:
	var g := int(Campaign.SIZE / CELL) + 1
	c.road_grid = PackedByteArray()
	c.road_grid.resize(g * g)
	for r in c.roads:
		var pts: PackedVector2Array = r["pts"]
		for p in pts:
			var i := clampi(int(p.x / CELL), 0, g - 1)
			var j := clampi(int(p.y / CELL), 0, g - 1)
			c.road_grid[j * g + i] = 2 if r["kind"] == "strada" else 1

static func on_road(c: Campaign, x: float, y: float) -> int:
	if c.road_grid.is_empty():
		return 0
	var g := int(Campaign.SIZE / CELL) + 1
	var i := clampi(int(x / CELL), 0, g - 1)
	var j := clampi(int(y / CELL), 0, g - 1)
	return c.road_grid[j * g + i]

## how fast a party marches here: roads and lanes help, mountains and marsh hinder
static func speed_at(c: Campaign, x: float, y: float) -> float:
	var r := on_road(c, x, y)
	if r == 2:
		return ROAD_SPEED
	if r == 1:
		return 1.15
	var h := c.height(x, y)
	if h > 0.45:
		return 0.7
	if h > 0.32:
		return 0.85
	if h < 0.03:
		return 0.9
	return 1.0

## bridges where a road crosses a river
static func _bridges(c: Campaign) -> void:
	for r in c.roads:
		var pts: PackedVector2Array = r["pts"]
		for rv in c.rivers:
			var rp: PackedVector2Array = rv
			for k in range(0, pts.size() - 1):
				for q in range(0, rp.size() - 1):
					var x = Geometry2D.segment_intersects_segment(pts[k], pts[k + 1], rp[q], rp[q + 1])
					if x != null:
						var dir := (pts[k + 1] - pts[k]).normalized()
						c.bridges.append({"p": x, "dir": dir, "w": lerpf(1.0, 4.2, float(q) / rp.size())})

## a town by the sea (or a great lake) is a port: ships sail from it to the other ports
static func _ports(c: Campaign) -> void:
	for t in c.towns:
		if t.get("kind", "town") != "town":
			t["port"] = false
			continue
		var wet := 0
		for k in 16:
			var a := TAU * k / 16.0
			for r in [10.0, 18.0, 26.0]:
				if c.height(float(t["x"]) + cos(a) * r, float(t["y"]) + sin(a) * r) < -0.03:
					wet += 1
		t["port"] = wet >= 4

static func ports(c: Campaign) -> Array:
	return c.towns.filter(func(t): return t.get("port", false))

## the shortest way by road between two towns, as a polyline (for the AI and the travel advisor)
static func route(c: Campaign, a: int, b: int) -> PackedVector2Array:
	if a == b:
		return PackedVector2Array([Vector2(c.towns[a]["x"], c.towns[a]["y"])])
	var adj := {}
	for r in c.roads:
		if int(r["b"]) < 0:
			continue
		var w := float((r["pts"] as PackedVector2Array).size())
		adj.get_or_add(int(r["a"]), []).append([int(r["b"]), w, r])
		adj.get_or_add(int(r["b"]), []).append([int(r["a"]), w, r])
	var dist := {a: 0.0}
	var prev := {}
	var open: Array = [[0.0, a]]
	while not open.is_empty():
		open.sort()
		var cur: Array = open.pop_front()
		var u: int = cur[1]
		if u == b:
			break
		if float(cur[0]) > float(dist.get(u, INF)):
			continue
		for e in adj.get(u, []):
			var v: int = e[0]
			var nd := float(cur[0]) + float(e[1])
			if nd < float(dist.get(v, INF)):
				dist[v] = nd
				prev[v] = [u, e[2]]
				open.append([nd, v])
	if not prev.has(b):
		return PackedVector2Array()
	var out := PackedVector2Array()
	var v2 := b
	var legs: Array = []
	while v2 != a:
		var pr: Array = prev[v2]
		legs.push_front([pr[1], int(pr[0]) == int(pr[1]["a"])])
		v2 = pr[0]
	for leg in legs:
		var pts: PackedVector2Array = leg[0]["pts"]
		if not leg[1]:
			pts = pts.duplicate()
			pts.reverse()
		out.append_array(pts)
	return out

## road length between two towns in map units (or the straight distance times 1.4 if there is none)
static func road_length(c: Campaign, a: int, b: int) -> float:
	var r := route(c, a, b)
	if r.size() < 2:
		return Vector2(c.towns[a]["x"], c.towns[a]["y"]).distance_to(Vector2(c.towns[b]["x"], c.towns[b]["y"])) * 1.4
	var L := 0.0
	for k in r.size() - 1:
		L += r[k].distance_to(r[k + 1])
	return L
