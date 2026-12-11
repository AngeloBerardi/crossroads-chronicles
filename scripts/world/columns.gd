class_name WorldColumns
extends Node3D
## The companies seen from near: every man at his true size, marching behind the captain along the
## way he has walked, closing up when they halt, pitching tents when they camp or lay siege.
## Far away they are the little tokens of the map; this takes their place when the eye comes close.
## Only a view: it reads the campaign and never changes it.

const SCALE := 0.31          # the map is drawn at about 3 metres a unit: a man stands 0.6 tall
const SHOW := 48.0           # the camera closer than this: men instead of tokens
const REACH := 80.0          # companies farther than this from the point looked at stay tokens
const PER_PARTY := [24, 44, 68]
const IN_ALL := [90, 220, 340]
const LOD_NEAR := 8.0
const LOD_MID := 22.0
const FOOT_GAP := 0.46       # between two ranks on foot
const SHORE := 0.28          # ground lower than this is the sea (drawn at 0.25)
const HORSE_GAP := 1.0

var ws                       # the world screen
var cols := {}               # party id -> record
var shown := {}              # party id -> true (their token is hidden)
var _models := {}
var _mats := {}
var _solid: ShaderMaterial
var _cloth: ShaderMaterial
var _tent: ArrayMesh
var _fire: ArrayMesh
var _flame_mat: StandardMaterial3D
var _glow_mat: StandardMaterial3D
var _t := 0.0

func setup(p_ws) -> void:
	ws = p_ws
	_solid = MeshKit.material(false, 0.0, 0.0, true)
	_cloth = MeshKit.material(false, 0.0, 0.35, true)
	_tent = _tent_mesh()
	_fire = _fire_mesh()
	_flame_mat = StandardMaterial3D.new()
	_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_mat.vertex_color_use_as_albedo = true
	_flame_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# the light of a camp fire on the ground: a warm round stain, stronger as the day fails
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	fade.colors = PackedColorArray([Color(1.0, 0.62, 0.2), Color(0.5, 0.24, 0.06), Color(0, 0, 0)])
	var disc := GradientTexture2D.new()
	disc.gradient = fade
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(1.0, 0.5)
	disc.width = 64
	disc.height = 64
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_mat.albedo_texture = disc
	_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD

## forget everything (the captain was made anew, or the graphics changed)
func clear() -> void:
	for id in cols.keys():
		_drop(id)
	_models.clear()
	_mats.clear()

func _drop(id: int) -> void:
	(cols[id]["node"] as Node3D).queue_free()
	cols.erase(id)
	shown.erase(id)

# ---------------------------------------------------------------- who marches

## the figures of a company, head first: [model, mounted]
func roster(p: Dictionary) -> Array:
	var c: Campaign = ws.c
	var kind: String = p["kind"]
	var cap: int = PER_PARTY[clampi(Settings.quality, 0, 2)]
	var men := maxi(1, c.men(p))
	var ratio := maxf(1.0, men / float(cap))
	var horse: Array = []
	var foot: Array = []
	for r in p["regs"]:
		var mesh: String = DB.unit(r["type"])["mesh"]
		var n := maxi(1, int(round(float(r["men"]) / ratio)))
		var mounted: bool = mesh in BattleView.MOUNTED
		for k in n:
			(horse if mounted else foot).append([mesh, mounted])
	var out: Array = []
	if kind == "player":
		out.append(["hero", true])
	elif kind == "lord" or kind == "clan":
		out.append(["captain", true])
	out.append_array(horse)
	out.append_array(foot)
	if out.size() > cap + 4:
		out.resize(cap + 4)
	var carts := 0
	if kind == "player":
		carts = mini(c.wagons, 3)
	elif kind == "caravan":
		carts = 3
	elif kind == "villagers":
		carts = 1
	for k in carts:
		out.append(["cart", true])
	if out.is_empty():
		out.append(["militia", false])
	return out

func _model(kind: String, lod: int, col: Color) -> ArrayMesh:
	var key := "%s/%d" % [kind, lod]
	if kind == "cart":
		key = "cart/" + col.to_html()
	if not _models.has(key):
		if kind == "cart":
			_models[key] = MeshKit.tint(MeshKit.cart(), col)
		else:
			Figures.lo = Settings.quality == 0
			Figures.level = lod
			_models[key] = HeroFigure.rider(ws.c.hero["look"], false) if kind == "hero" else MeshKit.soldier(kind)
			Figures.level = 0
			Figures.lo = false
	return _models[key]

func _mat(f: String) -> ShaderMaterial:
	if not _mats.has(f):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/soldier.gdshader")
		m.set_shader_parameter("team0", DB.faction_color(f))
		if f == "player":
			m.set_shader_parameter("accent0", Aspetto.accent(ws.c.hero["look"]))
		_mats[f] = m
	return _mats[f]

# ---------------------------------------------------------------- building one company

func _signature(p: Dictionary) -> String:
	var s := "%s/%s/%d" % [p["f"], p["kind"], ws.c.wagons if p["kind"] == "player" else 0]
	for r in p["regs"]:
		s += "/%s:%d" % [r["type"], int(r["men"])]
	return s

func _make(p: Dictionary, at: Vector2) -> Dictionary:
	var f: String = p["f"]
	var col := DB.faction_color(f)
	var list := roster(p)
	var node := Node3D.new()
	add_child(node)
	var groups := {}
	var goal := Vector2(p["tx"], p["ty"])
	var way: Array = p.get("way", [])
	if not way.is_empty():
		goal = Vector2(float(way[0][0]), float(way[0][1]))
	var head := (goal - at).normalized() if goal.distance_to(at) > 0.3 else Vector2(0, -1)
	var rec := {"node": node, "sig": _signature(p), "list": list, "f": f, "groups": groups,
		"trail": _behind(at, head, 24.0), "last": at, "speed": 0.0, "still": 9.0, "head": head, "off": Vector2.ZERO,
		"camp": null, "banner": null, "len": 1.0}
	for k in list.size():
		var kind: String = list[k][0]
		if not groups.has(kind):
			groups[kind] = {"idx": [], "mi": null, "shade": null, "lod": 2, "buf": PackedFloat32Array()}
		groups[kind]["idx"].append(k)
	for kind in groups:
		var g: Dictionary = groups[kind]
		var cart: bool = kind == "cart"
		g["mi"] = _swarm(node, _model(kind, 2, col), g["idx"].size(), _solid if cart else _mat(f), GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		if Settings.shadows and not cart:
			g["shade"] = _swarm(node, _model(kind, 2, col), g["idx"].size(), _mat(f), GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
			(g["shade"] as MultiMeshInstance3D).visible = false
		var b := PackedFloat32Array()
		b.resize(g["idx"].size() * 20)
		for q in g["idx"].size():
			for z in 4:
				b[q * 20 + 12 + z] = 1.0
		g["buf"] = b
	var march := _march_slots(list)
	var camp := _camp_slots(list)
	rec["march"] = march
	rec["halt"] = _halt_slots(list)
	rec["seats"] = camp[0]
	rec["eyes"] = camp[1]
	var pos := PackedVector2Array()
	var face := PackedVector2Array()
	var anim := PackedFloat32Array()
	pos.resize(list.size())
	face.resize(list.size())
	anim.resize(list.size())
	rec["len"] = march[list.size() - 1].x + 1.0
	if p["kind"] != "caravan" and p["kind"] != "villagers":
		var fl := MeshInstance3D.new()
		fl.mesh = HeroFigure.flag(ws.c.hero["look"]) if p["kind"] == "player" else MeshKit.tint(MeshKit.flag(), col)
		fl.material_override = _cloth
		fl.scale = Vector3.ONE * SCALE * 1.35
		node.add_child(fl)
		rec["banner"] = fl
	# they appear already in their places
	for k in list.size():
		pos[k] = at + Vector2(march[k].y, march[k].x)
		face[k] = Vector2(0, -1)
	rec["pos"] = pos
	rec["fwd"] = face
	rec["mv"] = anim
	return rec

func _swarm(parent: Node3D, mesh: Mesh, count: int, mat: Material, casts: GeometryInstance3D.ShadowCastingSetting) -> MultiMeshInstance3D:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.use_colors = true
	m.mesh = mesh
	m.instance_count = count
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = m
	mi.material_override = mat
	mi.cast_shadow = casts
	parent.add_child(mi)
	return mi

# ---------------------------------------------------------------- places in the ranks

## the places in the ranks, worked out once: x = how far behind the head, y = to the side
static func _march_slots(list: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(list.size())
	var back := 1.35
	var side := 1
	for q in range(1, list.size()):
		var cart: bool = list[q][0] == "cart"
		var gap := 1.5 if cart else (HORSE_GAP if list[q][1] else FOOT_GAP)
		# two abreast: a new rank every other figure, and always when the arm changes
		if q == 1 or cart or list[q][1] != list[q - 1][1] or side > 0:
			if q > 1:
				back += gap
			side = -1
		else:
			side = 1
		out[q] = Vector2(back, 0.0 if cart else side * (0.27 if list[q][1] else 0.2))
	return out

## at a halt: a block drawn up behind the captain
static func _halt_slots(list: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(list.size())
	var horse := 0
	for q in range(1, list.size()):
		if list[q][1] and list[q][0] != "cart":
			horse += 1
	var start := 1.1 + float((horse + 5) / 6) * 1.0
	var h := 0
	var f := 0
	var w := 0
	for q in range(1, list.size()):
		if list[q][0] == "cart":
			out[q] = Vector2(4.2 + w * 0.2, -2.4 - w * 1.1)
			w += 1
		elif list[q][1]:
			out[q] = Vector2(1.1 + float(h / 6) * 1.0, (h % 6 - 2.5) * 0.52)
			h += 1
		else:
			out[q] = Vector2(start + float(f / 10) * 0.46, (f % 10 - 4.5) * 0.36)
			f += 1
	return out

## in camp the men sit round the fire and the horses wait apart: [seats, what each looks at]
static func _camp_slots(list: Array) -> Array:
	var seats := PackedVector2Array()
	var eyes := PackedVector2Array()
	seats.resize(list.size())
	eyes.resize(list.size())
	var fire := Vector2(2.6, 0.0)
	var w := 0
	for k in list.size():
		var h := fmod(k * 0.6180339, 1.0)
		var j := fmod(k * 0.7548776, 1.0)
		if k == 0:
			seats[k] = Vector2(1.2, 0.0)
			eyes[k] = fire
		elif list[k][0] == "cart":
			seats[k] = Vector2(5.6, -2.6 + w * 1.1)
			eyes[k] = fire
			w += 1
		elif list[k][1]:
			seats[k] = Vector2(1.0 + h * 4.0, 3.0 + j * 1.2)
			eyes[k] = Vector2(1.0 + h * 4.0, 9.0)
		else:
			var a := h * TAU
			seats[k] = fire + Vector2(cos(a), sin(a)) * (0.75 + j * 1.15)
			eyes[k] = fire + Vector2(cos(a * 3.0), sin(a * 3.0)) * 0.2
	return [seats, eyes]

## where a halted company stands: [offset from where it is, the way it faces (zero: as it walked)]
func _stop(at: Vector2, head: Vector2) -> Array:
	var streams := _streams(at, 28.0)
	var place: Array = ws.place_at(at)
	if place.is_empty():
		# in open country they stay where they are, unless that would pitch the tents in the water
		if _wet(at, head, streams) == 0:
			return [Vector2.ZERO, Vector2.ZERO]
		var found := [Vector2.ZERO, head]
		var least := 999
		for r: float in [0.0, 2.0, 4.0, 6.0]:
			for d in (1 if r == 0.0 else 8):
				var step := Vector2.from_angle(d * TAU / 8.0) * r
				for turn in 8:
					var f := head.rotated(turn * PI / 4.0)
					var wet := _wet(at + step, f, streams)
					if wet == 0:
						return [step, f]
					if wet < least:
						least = wet
						found = [step, f]
		return found
	var centre: Vector2 = place[0]
	var radius: float = place[1]
	# on the southern side, where the walls do not hide them from the eye; at a gate if a road is there
	var best := PI * 0.5
	var near := 1.1
	for a: float in ws.roads_into(centre, radius):
		if absf(angle_difference(a, PI * 0.5)) < near:
			near = absf(angle_difference(a, PI * 0.5))
			best = a
	# a town on the shore may have the sea to the south: then round the walls to the first dry ground
	var pick := best
	var least := 999
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2, PI]:
		var way := Vector2.from_angle(best + turn)
		var wet := _wet(centre + way * (radius + 2.0), -way, streams)
		if wet < least:
			least = wet
			pick = best + turn
		if wet == 0:
			break
	var out := Vector2.from_angle(pick)
	return [centre + out * (radius + 2.0) - at, -out]

## the reaches of river within `reach` of a point: [from, to, half width as drawn]
func _streams(at: Vector2, reach: float) -> Array:
	var out := []
	for rv: PackedVector2Array in ws.c.rivers:
		for k in range(1, rv.size()):
			if Geometry2D.get_closest_point_to_segment(at, rv[k - 1], rv[k]).distance_to(at) < reach:
				out.append([rv[k - 1], rv[k], lerpf(1.0, 4.2, float(k) / rv.size())])
	return out

## how many points of the ground a halted company covers are under the sea or a river
func _wet(lead: Vector2, fwd: Vector2, streams: Array) -> int:
	var right := Vector2(-fwd.y, fwd.x)
	var wet := 0
	for back: float in [0.0, 2.0, 4.0, 5.8]:
		for side: float in [-3.0, 0.0, 2.0, 4.2]:
			var q := lead - fwd * back + right * side
			if ws.tiles.ground_y(q.x, q.y) < SHORE:
				wet += 1
				continue
			for s in streams:
				if Geometry2D.get_closest_point_to_segment(q, s[0], s[1]).distance_to(q) < float(s[2]):
					wet += 1
					break
	return wet

## the way a company has just come: back down the road it stands on, or straight behind it
func _behind(at: Vector2, head: Vector2, length: float) -> Array:
	var best := PackedVector2Array()
	var near := -1
	var dist := 1.6
	for rd in ws.c.roads:
		var pts: PackedVector2Array = rd["pts"]
		for k in pts.size():
			if absf(pts[k].x - at.x) < dist and absf(pts[k].y - at.y) < dist and pts[k].distance_to(at) < dist:
				dist = pts[k].distance_to(at)
				best = pts
				near = k
	if near < 0:
		return [at]
	# walk the road the way that leads away from where they are going
	var step := 1 if near + 1 < best.size() else -1
	var on := (best[near + step] - best[near]).normalized()
	if on.dot(head) > 0.0:
		step = -step
	var out: Array = [at]
	var from := at
	var k := near + step
	while k >= 0 and k < best.size() and length > 0.0:
		length -= from.distance_to(best[k])
		from = best[k]
		out.append(from)
		k += step
	out.reverse()
	return out

## the point `back` units behind the head, along the way walked, and the way it faces there
static func _along(trail: Array, head: Vector2, lead: Vector2, back: float) -> Array:
	var a := lead
	var left := back
	var dir := head
	for k in range(trail.size() - 1, -1, -1):
		var b: Vector2 = trail[k]
		var d := a.distance_to(b)
		if d < 0.001:
			continue
		dir = (a - b) / d
		if left <= d:
			return [a - dir * left, dir]
		left -= d
		a = b
	return [a - dir * left, dir]

# ---------------------------------------------------------------- every frame

## `delta` real seconds; `near` the camera is close enough
func update(delta: float, near: bool) -> void:
	_t += delta
	shown.clear()
	if not near:
		for id in cols.keys():
			(cols[id]["node"] as Node3D).visible = false
		return
	var c: Campaign = ws.c
	var look := Vector2(ws.pivot.x, ws.pivot.z)
	var order: Array = c.parties.filter(func(p): return not p.get("gone", false) and ws.where(p).distance_to(look) < REACH)
	order.sort_custom(func(a, b): return (0.0 if a["kind"] == "player" else ws.where(a).distance_to(look)) < (0.0 if b["kind"] == "player" else ws.where(b).distance_to(look)))
	var budget: int = IN_ALL[clampi(Settings.quality, 0, 2)]
	var keep := {}
	var built := false
	for p in order:
		if budget <= 0:
			break
		var id := int(p["id"])
		var at: Vector2 = ws.where(p)
		var rec: Dictionary = cols.get(id, {})
		if rec.is_empty() or rec["sig"] != _signature(p):
			# one company a frame, so a crowded crossroads does not stall the game
			if built and rec.is_empty():
				continue
			var old := rec
			rec = _make(p, at)
			if not old.is_empty():
				rec["trail"] = old["trail"]
				rec["head"] = old["head"]
				rec["off"] = old["off"]
				rec["still"] = old["still"]
				var pos: PackedVector2Array = rec["pos"]
				var face: PackedVector2Array = rec["fwd"]
				for k in mini((old["pos"] as PackedVector2Array).size(), pos.size()):
					pos[k] = old["pos"][k]
					face[k] = old["fwd"][k]
				rec["pos"] = pos
				rec["fwd"] = face
				(old["node"] as Node3D).queue_free()
			cols[id] = rec
			built = true
		budget -= rec["list"].size()
		keep[id] = true
		shown[id] = true
		(rec["node"] as Node3D).visible = true
		_step(p, rec, at, delta)
	for id in cols.keys():
		if not keep.has(id):
			if cols.size() > 14:
				_drop(id)
			else:
				(cols[id]["node"] as Node3D).visible = false

func _step(p: Dictionary, rec: Dictionary, at: Vector2, delta: float) -> void:
	var c: Campaign = ws.c
	var list: Array = rec["list"]
	var last: Vector2 = rec["last"]
	var moved := at.distance_to(last)
	rec["last"] = at
	if moved > 7.0:
		rec["trail"] = _behind(at, rec["head"], 24.0)
		moved = 0.0
		rec["off"] = Vector2.ZERO
		rec["still"] = 9.0
		rec["fresh"] = true
		rec.erase("park")
		var snap: PackedVector2Array = rec["pos"]
		for k in list.size():
			snap[k] = at + Vector2(0.0, (rec["march"] as PackedVector2Array)[k].x)
		rec["pos"] = snap
	var spd := moved / maxf(delta, 0.001)
	rec["speed"] = lerpf(rec["speed"], spd, 1.0 - exp(-6.0 * delta))
	rec["still"] = 0.0 if spd > 0.02 else float(rec["still"]) + delta
	var halted: bool = float(rec["still"]) > 0.7
	# a company that stops inside a town or a village draws up outside its southern gate
	var off: Vector2 = rec["off"]
	if halted:
		if not rec.has("park"):
			var stop := _stop(at, rec["head"])
			rec["park"] = stop[0]
			rec["facing"] = stop[1]
			if rec.get("fresh", true):
				off = stop[0]
		off = off.move_toward(rec["park"], delta * 3.0)
	else:
		rec.erase("park")
		if off != Vector2.ZERO:
			off = off.move_toward(Vector2.ZERO, moved * 1.2 + delta * 0.6)
	rec["fresh"] = false
	rec["off"] = off
	var lead := at + off
	var trail: Array = rec["trail"]
	var tip: Vector2 = trail[trail.size() - 1]
	if lead.distance_to(tip) > 0.18:
		var head: Vector2 = (lead - tip).normalized()
		rec["head"] = (rec["head"] as Vector2).lerp(head, 0.5).normalized()
		trail.append(lead)
		# only as much of the way as the column is long
		var total := 0.0
		var cut := 0
		for k in range(trail.size() - 1, 0, -1):
			total += (trail[k] as Vector2).distance_to(trail[k - 1])
			if total > float(rec["len"]) + 2.0:
				cut = k - 1
				break
		if cut > 0:
			rec["trail"] = trail.slice(cut)
			trail = rec["trail"]
	var fwd: Vector2 = rec["head"]
	if halted and rec["facing"] != Vector2.ZERO:
		fwd = rec["facing"]     # drawn up with their faces to the walls
	var right := Vector2(-fwd.y, fwd.x)
	var camp := false
	if halted and off.distance_to(rec["park"]) < 0.4:
		if p["kind"] == "player":
			camp = ws.camping or not c.siege_camp.is_empty()
		else:
			camp = p.get("goal", "") == "siege"
	var eye: Vector3 = ws.cam.position
	var vmax := maxf(0.6, float(rec["speed"]) * 1.35)
	var pos: PackedVector2Array = rec["pos"]
	var face: PackedVector2Array = rec["fwd"]
	var anim: PackedFloat32Array = rec["mv"]
	var march: PackedVector2Array = rec["march"]
	var halt: PackedVector2Array = rec["halt"]
	var seats: PackedVector2Array = rec["seats"]
	var eyes: PackedVector2Array = rec["eyes"]
	for kind in rec["groups"]:
		var g: Dictionary = rec["groups"][kind]
		var buf: PackedFloat32Array = g["buf"]
		var lo := Vector3(1e9, 1e9, 1e9)
		var hi := -lo
		var idx: Array = g["idx"]
		var s := SCALE * (1.15 if kind == "hero" or kind == "captain" else 1.0)
		for q in idx.size():
			var k: int = idx[q]
			var want: Vector2
			var look_to := fwd
			if camp:
				var seat := seats[k]
				var gaze := eyes[k]
				want = lead - fwd * seat.x + right * seat.y
				look_to = ((lead - fwd * gaze.x + right * gaze.y) - want).normalized()
			elif halted:
				var hs := halt[k]
				want = lead - fwd * hs.x + right * hs.y
			else:
				var ms := march[k]
				var al := _along(trail, fwd, lead, ms.x)
				var d: Vector2 = al[1]
				want = (al[0] as Vector2) + Vector2(-d.y, d.x) * ms.y
				look_to = d
			var cur := pos[k]
			var gap := cur.distance_to(want)
			var step := 0.0
			if gap > 6.0:
				cur = want
			elif gap > 0.002:
				step = minf(gap, vmax * delta * (1.0 if gap < 0.8 else 1.7))
				cur += (want - cur) / gap * step
			var v := step / maxf(delta, 0.001)
			var walk := 0.0 if v < 0.03 else (1.0 if v < 1.1 else 1.8)
			anim[k] = lerpf(anim[k], walk, 1.0 - exp(-8.0 * delta))
			var turn := look_to
			if v > 0.12 and gap > 0.12:
				turn = (cur - pos[k]).normalized()
			if turn != Vector2.ZERO:
				var a := face[k].angle()
				face[k] = Vector2.from_angle(lerp_angle(a, turn.angle(), 1.0 - exp(-7.0 * delta)))
			pos[k] = cur
			var f := face[k]
			var h: float = ws.tiles.walk_y(cur.x, cur.y)
			var zx := -f.x
			var zz := -f.y
			var o := q * 20
			buf[o] = zz * s; buf[o + 1] = 0.0; buf[o + 2] = zx * s; buf[o + 3] = cur.x
			buf[o + 4] = 0.0; buf[o + 5] = s; buf[o + 6] = 0.0; buf[o + 7] = h
			buf[o + 8] = -zx * s; buf[o + 9] = 0.0; buf[o + 10] = zz * s; buf[o + 11] = cur.y
			buf[o + 16] = fmod(k * 0.6180339 + 0.1, 1.0); buf[o + 17] = anim[k]; buf[o + 18] = 0.0; buf[o + 19] = 0.0
			var p3 := Vector3(cur.x, h, cur.y)
			lo = lo.min(p3)
			hi = hi.max(p3)
		var mi: MultiMeshInstance3D = g["mi"]
		var shade: MultiMeshInstance3D = g["shade"]
		var area := AABB(lo - Vector3(1.5, 0.5, 1.5), hi - lo + Vector3(3.0, 2.5, 3.0))
		mi.custom_aabb = area
		mi.multimesh.buffer = buf
		if shade:
			shade.custom_aabb = area
			shade.multimesh.buffer = buf
		if kind != "cart":
			var dd := eye.distance_to(eye.clamp(area.position, area.end))
			var lod := 0 if dd < LOD_NEAR else (1 if dd < LOD_MID else 2)
			if lod != int(g["lod"]):
				g["lod"] = lod
				mi.multimesh.mesh = _model(kind, lod, Color.WHITE)
				if shade:
					# near men throw the shadow of the light model: same shape, far fewer triangles
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if lod < 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
					shade.visible = lod < 2
	rec["pos"] = pos
	rec["fwd"] = face
	rec["mv"] = anim
	# the banner rides just behind the captain
	if rec["banner"] != null:
		var b: MeshInstance3D = rec["banner"]
		var al := _along(trail, fwd, lead, 0.75)
		var q: Vector2 = al[0] if not halted else lead - fwd * 0.55
		if camp:
			q = lead - fwd * 0.4 + right * 0.8
		b.position = Vector3(q.x, ws.tiles.walk_y(q.x, q.y), q.y)
		var bd: Vector2 = al[1] if not halted else fwd
		b.rotation.y = atan2(-bd.x, -bd.y)
	_camp(rec, camp, lead, fwd, right)

# ---------------------------------------------------------------- the camp

func _camp(rec: Dictionary, on: bool, lead: Vector2, fwd: Vector2, right: Vector2) -> void:
	var camp: Node3D = rec["camp"]
	if not on:
		if camp:
			camp.queue_free()
			rec["camp"] = null
		return
	if camp == null:
		camp = Node3D.new()
		(rec["node"] as Node3D).add_child(camp)
		rec["camp"] = camp
		var col := DB.faction_color(rec["f"])
		var tent := MeshKit.tint(_tent, col)
		var spots := [Vector2(4.8, -0.9), Vector2(4.9, 0.9), Vector2(3.4, -2.7), Vector2(1.6, -2.9), Vector2(4.6, 2.5), Vector2(0.2, -2.2)]
		var many := clampi(rec["list"].size() / 7 + 2, 2, spots.size())
		for k in many:
			var s: Vector2 = spots[k]
			var q := lead - fwd * s.x + right * s.y
			var mi := MeshInstance3D.new()
			mi.mesh = tent
			mi.material_override = _solid
			mi.position = Vector3(q.x, ws.tiles.walk_y(q.x, q.y), q.y)
			var to_fire := (lead - fwd * 2.6) - q
			mi.rotation.y = atan2(to_fire.x, to_fire.y)
			mi.scale = Vector3.ONE * SCALE * (1.25 if k == 0 else 1.0)
			camp.add_child(mi)
		var fq := lead - fwd * 2.6
		var base := Vector3(fq.x, ws.tiles.walk_y(fq.x, fq.y), fq.y)
		var logs := MeshInstance3D.new()
		logs.mesh = _fire
		logs.material_override = _solid
		logs.position = base
		logs.scale = Vector3.ONE * SCALE
		camp.add_child(logs)
		var flame := MeshInstance3D.new()
		flame.name = "flame"
		flame.mesh = _flames()
		flame.material_override = _flame_mat
		flame.position = base
		flame.scale = Vector3.ONE * SCALE
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		camp.add_child(flame)
		var glow := MeshInstance3D.new()
		var sheet := PlaneMesh.new()
		sheet.size = Vector2(3.6, 3.6)
		glow.mesh = sheet
		glow.material_override = _glow_mat
		glow.position = base + Vector3(0, 0.07, 0)
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		camp.add_child(glow)
		var smoke := WorldLife.plume(0.22, 7, 3.4, Vector3(0.25, 0.12, 0.1), 0.45)
		smoke.position = base + Vector3(0, 0.35, 0)
		camp.add_child(smoke)
	var hour := fmod(ws.c.hours, 24.0)
	var dusk := clampf(maxf((hour - 17.5) / 2.5, (6.5 - hour) / 2.0), 0.08, 1.0)
	_glow_mat.albedo_color = Color(dusk, dusk, dusk) * (1.0 + 0.1 * sin(_t * 9.0) + 0.06 * sin(_t * 21.0))
	var fl: Node3D = camp.get_node_or_null("flame")
	if fl:
		var k := 1.0 + 0.16 * sin(_t * 11.0) + 0.1 * sin(_t * 23.0 + 1.0)
		fl.scale = Vector3(SCALE * (2.0 - k), SCALE * k, SCALE * (2.0 - k))
		fl.rotation.y = _t * 1.7

## a ridge tent of cream canvas with a band in the company colour (magenta = team, see MeshKit.tint)
static func _tent_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var canvas := Color(0.8, 0.72, 0.56)
	var shade := Color(0.6, 0.52, 0.4)
	var team := Color(1.0, 0.0, 1.0)
	var dark := Color(0.16, 0.12, 0.08)
	var w := 1.45
	var h := 2.35
	var l := 1.7
	var A := Vector3(-w, 0, -l)
	var B := Vector3(w, 0, -l)
	var C := Vector3(w, 0, l)
	var D := Vector3(-w, 0, l)
	var R0 := Vector3(0, h, -l)
	var R1 := Vector3(0, h, l)
	var core := Vector3(0, h * 0.3, 0)
	var quad := func(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, col: Color) -> void:
		MeshKit.tri(st, p0, p1, p2, col, core)
		MeshKit.tri(st, p0, p2, p3, col, core)
	# the two slopes in strips: a coloured hem at the foot and a coloured band at the ridge
	for side in [[A, D, canvas], [B, C, shade]]:
		var f0: Vector3 = side[0]
		var f1: Vector3 = side[1]
		var cuts := [0.0, 0.13, 0.7, 1.0]
		for k in 3:
			var t0: float = cuts[k]
			var t1: float = cuts[k + 1]
			quad.call(f0.lerp(R0, t0), f1.lerp(R1, t0), f1.lerp(R1, t1), f0.lerp(R0, t1), side[2] if k == 1 else team)
	# the gables; the front one opens on a dark mouth
	MeshKit.tri(st, A, R0, B, shade, core)
	MeshKit.tri(st, D, C, R1, canvas, core)
	MeshKit.tri(st, Vector3(-0.55, 0, l + 0.02), Vector3(0.55, 0, l + 0.02), Vector3(0, h * 0.66, l + 0.02), dark, core)
	# the ridge pole sticks out at both ends
	MeshKit.box(st, Vector3(0, h + 0.02, 0), Vector3(0.1, 0.1, l * 2.0 + 0.5), dark)
	return st.commit()

## a ring of stones and crossed logs
static func _fire_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 8:
		var a := TAU * k / 8.0
		MeshKit.box(st, Vector3(cos(a) * 0.55, 0.08, sin(a) * 0.55), Vector3(0.24, 0.16, 0.24), Color(0.42, 0.4, 0.38))
	for k in 3:
		var a := PI * k / 3.0
		MeshKit.obox(st, Vector3(0, 0.14, 0), Vector3(0.9, 0.13, 0.13), Basis(Vector3.UP, a), Color(0.3, 0.19, 0.1))
	return st.commit()

static func _flames() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in [[0.34, 0.95, Color(1.0, 0.42, 0.06)], [0.2, 0.68, Color(1.0, 0.72, 0.15)], [0.1, 0.4, Color(1.0, 0.93, 0.6)]]:
		var r: float = row[0]
		for k in 5:
			var a := TAU * k / 5.0 + r * 7.0
			var b := a + TAU / 5.0
			for v in [Vector3(cos(a) * r, 0.1, sin(a) * r), Vector3(cos(b) * r, 0.1, sin(b) * r), Vector3(cos(a + 0.6) * r * 0.25, row[1], sin(a + 0.6) * r * 0.25)]:
				st.set_color(row[2])
				st.add_vertex(v)
	return st.commit()
