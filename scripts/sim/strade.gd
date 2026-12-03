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
	# minimum spanning tree over the towns (Prim), then a second link to the nearest neighbour
	var edges := {}
	var inside := PackedByteArray()
	inside.resize(n)
	inside[0] = 1
	var best := PackedFloat32Array()
	var from := PackedInt32Array()
	best.resize(n)
	from.resize(n)
	for i in n:
		best[i] = _cost(c, nodes[0], nodes[i])
		from[i] = 0
	for step in n - 1:
		var pick := -1
		var bd := INF
		for i in n:
			if inside[i] == 0 and best[i] < bd:
				bd = best[i]
				pick = i
		if pick < 0 or bd == INF:
			break
		inside[pick] = 1
		edges[_key(pick, from[pick])] = true
		for i in n:
			if inside[i] == 0:
				var cst := _cost(c, nodes[pick], nodes[i])
				if cst < best[i]:
					best[i] = cst
					from[i] = pick
	for i in n:
		var near: Array = []
		for j in n:
			if j != i:
				near.append([nodes[i].distance_squared_to(nodes[j]), j])
		near.sort()
		for k in mini(2, near.size()):
			var j: int = near[k][1]
			if nodes[i].distance_to(nodes[j]) < LINK and _cost(c, nodes[i], nodes[j]) < INF:
				edges[_key(i, j)] = true
	for key in edges:
		var ab: PackedStringArray = (key as String).split("-")
		var a := int(ab[0])
		var b := int(ab[1])
		var pts := path(c, nodes[a], nodes[b], a * 31 + b)
		if pts.size() > 1:
			c.roads.append({"a": a, "b": b, "pts": pts, "kind": "strada"})
	# lanes to the villages, abbeys, inns and the new places of work
	for s in c.sites:
		var sp := Vector2(s["x"], s["y"])
		var bi := -1
		var bdist := INF
		for i in n:
			var d := sp.distance_to(nodes[i])
			if d < bdist:
				bdist = d
				bi = i
		if bi >= 0 and bdist < 160.0:
			var pts2 := path(c, sp, nodes[bi], int(s["id"]) * 7 + 3)
			if pts2.size() > 1:
				c.roads.append({"a": bi, "b": -1 - int(s["id"]), "pts": pts2, "kind": "sentiero"})
	_grid(c)
	_bridges(c)
	_ports(c)

static func _key(a: int, b: int) -> String:
	return "%d-%d" % [mini(a, b), maxi(a, b)]

## straight-line cost between two places: INF if the way crosses the sea or the high peaks
static func _cost(c: Campaign, a: Vector2, b: Vector2) -> float:
	var d := a.distance_to(b)
	if d > LINK * 1.8:
		return INF
	var steps := maxi(2, int(d / 10.0))
	var climb := 0.0
	for k in range(1, steps):
		var p := a.lerp(b, float(k) / steps)
		var h := c.height(p.x, p.y)
		if h < 0.0:
			return INF
		climb += maxf(0.0, h - 0.3) * 30.0
	return d + climb

## a winding road from a to b that keeps to dry land below the peaks
static func path(c: Campaign, a: Vector2, b: Vector2, salt: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var d := a.distance_to(b)
	var n := maxi(3, int(d / 4.0))
	var side := (b - a).normalized().orthogonal()
	var ph := float(salt % 97)
	for k in n + 1:
		var t := float(k) / n
		var w := sin(t * PI) * (sin(t * 7.0 + ph) * 5.0 + sin(t * 19.0 + ph * 1.7) * 1.6)
		var p := a.lerp(b, t) + side * w
		if not _dry(c, p):
			var fixed := false
			for off in [6.0, -6.0, 12.0, -12.0, 20.0, -20.0]:
				var q: Vector2 = p + side * off
				if _dry(c, q):
					p = q
					fixed = true
					break
			if not fixed:
				return PackedVector2Array()
		pts.append(p)
	return pts

static func _dry(c: Campaign, p: Vector2) -> bool:
	var h := c.height(p.x, p.y)
	return h > 0.005 and h < 0.62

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
