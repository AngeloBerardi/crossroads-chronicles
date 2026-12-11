extends Node
## Quick look at the 3D scenes from fixed viewpoints and hours, saved as PNGs.
## xvfb-run godot --path . --rendering-driver opengl3 -- --beauty=/tmp/b [--only=menu,battle,map,split]
## `--quality=0..2` picks the preset to measure (default 2). `split` says what each part costs.

var out := "/tmp/beauty"
var only := "menu,battle,map"

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	DirAccess.make_dir_recursive_absolute(out)
	Settings.quality = 2
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quality="):
			Settings.quality = int(a.substr(10))
	Settings.shadows = Settings.quality > 0
	Settings.max_per_side = int(Settings.QUALITY[Settings.quality]["figs"])
	Settings.pixel_art = false
	Settings.crashed = false
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

var lazy := false

## road events and other cards would hide the view
func _clear_cards() -> void:
	var ws: Control = Game.screen
	if Game.campaign != null and ws.get("modal") != null:
		Game.campaign.event = -1
		Game.campaign.pending = -1
		ws.call("_close")

## let the game run for a while
func _wait(sec: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < sec * 1000.0:
		await get_tree().process_frame

func _snap(name: String) -> void:
	if lazy:
		_clear_cards()
		await get_tree().process_frame
		_clear_cards()
		await get_tree().process_frame
		RenderingServer.force_draw()
	else:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	print("beauty ", name, "  triangoli=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		" disegni=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), "  t=", Time.get_ticks_msec())

func _army(types: Array, fac: String, ai: int) -> Dictionary:
	var regs: Array = []
	for t in types:
		regs.append({"type": t, "men": 40 if t != "knights" else 18})
	return {"regs": regs, "captain": true, "faction": fac, "ai": ai}

func _battle(hour: float, seed: int, weather := "", biome := "green") -> Control:
	var cfg := {"biome": biome, "seed": seed, "max_per_side": 220, "hour": hour,
		"armies": [_army(["swords", "spears", "archers", "knights"], "player", -1), _army(["pikes", "halberds", "xbows", "lightcav"], "serrata", 1)]}
	if weather != "":
		cfg["weather"] = weather
	Game.start_battle(cfg, "quick")
	await _frames(6)
	return Game.screen

func _view(b: Control, at: Vector3, dist: float, yaw: float) -> void:
	b.pivot = at
	b.dist = dist
	b.yaw = yaw
	await _frames(5)

func _count() -> String:
	await _frames(3)
	await RenderingServer.frame_post_draw
	return "%d tri, %d disegni" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]

## hide one part after another and see what each one costs on screen
func _split(b: Control, label: String) -> void:
	var view: BattleView = b.view
	print("split ", label, " tutto: ", await _count())
	view.sun.shadow_enabled = false
	print("split ", label, " senza ombre: ", await _count())
	var parts := {"soldati": [], "prato": [], "alberi e cose": []}
	for ch in view.get_children():
		if ch is Meadow:
			parts["prato"].append_array(ch.find_children("*", "GeometryInstance3D", true, false))
		elif ch is MultiMeshInstance3D:
			parts["soldati" if ch.material_override == view.soldier_mat else "alberi e cose"].append(ch)
	# by layers, because the view itself shows and hides platoons
	var hidden: Array = []
	for k in parts:
		for x: VisualInstance3D in parts[k]:
			hidden.append([x, x.layers])
			x.layers = 0
		print("split ", label, " senza anche ", k, ": ", await _count())
	for h in hidden:
		(h[0] as VisualInstance3D).layers = h[1]
	view.sun.shadow_enabled = Settings.shadows

## where the triangles of a scene come from
func _census(root: Node) -> void:
	var sums := {}
	var todo: Array = [root]
	while not todo.is_empty():
		var nd: Node = todo.pop_back()
		todo.append_array(nd.get_children())
		var m: Mesh = null
		var times := 1
		if nd is MultiMeshInstance3D:
			m = nd.multimesh.mesh
			times = nd.multimesh.instance_count
		elif nd is MeshInstance3D:
			m = nd.mesh
		if m == null or not m is ArrayMesh:
			continue
		var n := 0
		for s in m.get_surface_count():
			var il: int = (m as ArrayMesh).surface_get_array_index_len(s)
			n += (il if il > 0 else (m as ArrayMesh).surface_get_array_len(s)) / 3
		var key := "%s %d tri x" % [nd.get_parent().name.left(14), n]
		sums[key] = [sums.get(key, [0, 0])[0] + times, sums.get(key, [0, 0])[1] + n * times]
	var keys := sums.keys()
	keys.sort_custom(func(a, b): return sums[a][1] > sums[b][1])
	var tot := 0
	for k in keys:
		tot += sums[k][1]
	print("census total ", tot)
	for k in keys.slice(0, 16):
		print("census ", k, " ", sums[k][0], " = ", sums[k][1])

## how fast the hours pass at each height, and that arriving at a town opens its gates
## (works headless: `-- --beauty=/tmp/b --only=pace`)
func _pace() -> void:
	seed(5)
	Game.new_campaign()
	await _frames(10)
	var ws: Control = Game.screen
	var c: Campaign = Game.campaign
	var m: Dictionary = c.me()
	for d in [6.0, 9.0, 15.0, 30.0, 60.0, 90.0, 400.0]:
		ws.dist = d
		print("pace dist=", d, " ore/s=", snappedf(ws.pace(), 0.0001), " unita/s=", snappedf(ws.pace() * c.speed(m), 0.01), " k=", snappedf(ws.pace_k(), 0.01))
	# march to a neighbouring town and see the gates open on arrival
	var tw: Dictionary = {}
	var best := 1e9
	for t in c.towns:
		var d: float = Vector2(t["x"] - m["x"], t["y"] - m["y"]).length()
		if d > 8.0 and d < best and not c.at_war("player", t["f"]):
			best = d
			tw = t
	print("meta ", tw["name"], " a ", snappedf(best, 0.1), " unita")
	ws.dist = 120.0
	c.move_to(tw["x"], tw["y"], true)
	ws.goal_town = int(tw["id"])
	ws.goal_site = -1
	ws.goal_party = -1
	ws.paused = false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000 and ws.goal_town >= 0:
		await get_tree().process_frame
		if ws.modal != null and ws.goal_town >= 0:
			ws._close()
			ws.paused = false
	for i in 10:
		await get_tree().process_frame
	print("arrivo: goal_town=", ws.goal_town, " distanza=", snappedf(Vector2(tw["x"] - m["x"], tw["y"] - m["y"]).length(), 0.1), " pannello=", ws.modal != null, " dopo ", (Time.get_ticks_msec() - t0) / 1000, " s")

## what each part of the campaign map costs on screen, at three heights
func _map_cost() -> void:
	seed(5)
	Game.new_campaign()
	lazy = true
	RenderingServer.render_loop_enabled = false
	await _wait(0.5)
	var ws: Control = Game.screen
	var c: Campaign = Game.campaign
	var m := c.me()
	for rd in c.roads:
		var pts: PackedVector2Array = rd["pts"]
		if rd["kind"] == "strada" and pts.size() > 12 and c.height(pts[pts.size() / 2].x, pts[pts.size() / 2].y) < 0.24:
			m["x"] = pts[pts.size() / 2].x
			m["y"] = pts[pts.size() / 2].y
			break
	c.move_to(m["x"], m["y"])
	ws.pivot = Vector3(m["x"], 0, m["y"])
	await _warm(ws)
	var town: Dictionary = c.towns[0]
	for t in c.towns:
		if t.has("capital"):
			town = t
			break
	for d in [11.0, 70.0, 34.0]:
		if d == 34.0:
			m["x"] = town["x"]
			m["y"] = town["y"] + 4.0
			c.move_to(m["x"], m["y"])
			ws.pivot = Vector3(town["x"], 0, town["y"] + 12.0)
			await _warm(ws)
		ws.dist = d
		await _wait(2.0)
		await _snap("cost_%03d" % int(d))
		var parts := {}
		for x: GeometryInstance3D in ws.world3d.find_children("*", "GeometryInstance3D", true, false):
			var top: Node = x
			while top.get_parent() != ws.world3d:
				top = top.get_parent()
			var who := "altro"
			if top == ws.tiles:
				who = "terre"
			elif top == ws.grass:
				who = "prato"
			elif top == ws.columns:
				who = "colonne"
			elif top in ws.town_nodes.values():
				who = "borghi"
			elif top in ws.site_nodes.values():
				who = "luoghi"
			var mat: Material = x.material_override
			if mat is ShaderMaterial:
				who += " " + (mat as ShaderMaterial).shader.resource_path.get_file().get_basename()
			if x is MultiMeshInstance3D:
				who += " mm lontani" if x.visibility_range_begin > 0.0 else " mm"
			if not parts.has(who):
				parts[who] = []
			parts[who].append(x)
		var base := await _prims()
		print("cost %d tutto %d" % [int(d), base])
		ws.sun.shadow_enabled = false
		print("cost %d   ombre %d" % [int(d), base - await _prims()])
		for k in parts:
			var kept: Array = []
			for x: VisualInstance3D in parts[k]:
				kept.append(x.layers)
			var before := await _prims()
			for x: VisualInstance3D in parts[k]:
				x.layers = 0
			var gone := before - await _prims()
			for i in kept.size():
				(parts[k][i] as VisualInstance3D).layers = kept[i]
			if gone > 3000:
				print("cost %d   %s %d" % [int(d), k, gone])
		ws.sun.shadow_enabled = Settings.shadows
		# the biggest meshes that nobody above accounts for
		var big := {}
		for x: GeometryInstance3D in parts.get("altro", []):
			if not x.is_visible_in_tree():
				continue
			var ms: Mesh = x.mesh if x is MeshInstance3D else (x.multimesh.mesh if x is MultiMeshInstance3D else null)
			if ms == null or not ms is ArrayMesh:
				continue
			var n := 0
			for s in ms.get_surface_count():
				var il: int = (ms as ArrayMesh).surface_get_array_index_len(s)
				n += (il if il > 0 else (ms as ArrayMesh).surface_get_array_len(s)) / 3
			var key := "%s/%s %d tri" % [x.get_parent().name.left(18), x.get_class(), n]
			big[key] = big.get(key, 0) + (x.multimesh.instance_count if x is MultiMeshInstance3D else 1)
		for k in big:
			if int(k.split(" ")[-2]) * big[k] > 8000:
				print("cost %d     %s x%d" % [int(d), k, big[k]])

func _prims() -> int:
	_clear_cards()
	await get_tree().process_frame
	RenderingServer.force_draw()
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)

## the map from higher and higher up: what each height costs
func _far() -> void:
	seed(5)
	Game.new_campaign()
	lazy = true
	RenderingServer.render_loop_enabled = false
	await _wait(0.5)
	var ws: Control = Game.screen
	ws.paused = true
	await _warm(ws)
	for d in [40.0, 160.0, 300.0, 600.0, 1300.0]:
		ws.dist = d
		await _wait(2.5)
		await _snap("far_%04d" % int(d))

## the campaign map from the men's height to the realm: marching, camping, a town and a village
func _zoom() -> void:
	seed(5)
	Game.new_campaign()
	# the software renderer is slow: nothing is drawn while the world moves, only for the shots
	lazy = true
	RenderingServer.render_loop_enabled = false
	await _wait(0.5)
	var ws: Control = Game.screen
	var c: Campaign = Game.campaign
	var m := c.me()
	if not "peaks" in only:
		# on a road in open country, marching along it
		var road: PackedVector2Array
		for rd in c.roads:
			var pts: PackedVector2Array = rd["pts"]
			if rd["kind"] == "strada" and pts.size() > 12 and c.height(pts[pts.size() / 2].x, pts[pts.size() / 2].y) < 0.24:
				road = pts
				break
		var mid := road.size() / 2
		m["x"] = road[mid - 3].x
		m["y"] = road[mid - 3].y
		c.move_to(road[road.size() - 1].x, road[road.size() - 1].y, true)
		m["regs"] = [{"type": "knights", "men": 8, "xp": 0}, {"type": "spears", "men": 24, "xp": 0}, {"type": "swords", "men": 16, "xp": 0}, {"type": "archers", "men": 14, "xp": 0}]
		c.wagons = 2
		c.hours = floor(c.hours / 24.0) * 24.0 + 10.0
		ws.pivot = Vector3(m["x"], 0, m["y"])
		ws.follow = true
		ws.dist = 30.0
		ws.paused = false
		await _warm(ws)
		var shots_at: Array = [6.0, 11.0, 22.0, 42.0, 70.0, 180.0]
		if "places" in only:
			shots_at = []     # only the places, which come after
		for d in shots_at:
			ws.dist = d
			ws.paused = false
			var from := ws.where(m) as Vector2
			var t0 := Time.get_ticks_msec()
			var h0 := c.hours
			while Time.get_ticks_msec() - t0 < 2500:
				await get_tree().process_frame
			print("zoom ", d, " ore/s=", snappedf((c.hours - h0) / 2.5, 0.001), " unita/s=", snappedf(from.distance_to(ws.where(m)) / 2.5, 0.01), " colonne=", ws.columns.shown.size())
			ws.paused = true
			await _wait(0.2)
			await _snap("zoom_%03d" % int(d))
			m["x"] = road[mid - 3].x
			m["y"] = road[mid - 3].y
			c.move_to(road[road.size() - 1].x, road[road.size() - 1].y, true)
			ws.columns.clear()
			c.pending = -1
			c.event = -1
			ws._close()
		# turned, from the side
		ws.dist = 9.0
		ws.yaw = 1.3
		ws.paused = false
		await _wait(4.0)
		ws.paused = true
		await _snap("zoom_side")
		ws.yaw = 0.0
		# camp for the night
		c.move_to(m["x"], m["y"])
		ws.camping = true
		ws.paused = false
		ws.dist = 12.0
		await _wait(5.0)
		c.hours = floor(c.hours / 24.0) * 24.0 + 19.5
		await _wait(1.5)
		ws.paused = true
		await _snap("zoom_camp")
		ws.camping = false
		# at the gates of a town, then over it
		var tw: Dictionary = c.towns[0]
		for t in c.towns:
			if t.has("capital"):
				tw = t
				break
		c.hours = floor(c.hours / 24.0) * 24.0 + 10.0
		m["x"] = tw["x"]
		m["y"] = tw["y"] + 4.0
		c.move_to(m["x"], m["y"])
		ws.pivot = Vector3(tw["x"], 0, tw["y"] + 12.0)
		await _warm(ws)
		for d in [14.0, 34.0, 70.0]:
			ws.dist = d
			await _wait(3.0 if d == 14.0 else 1.0)
			await _snap("zoom_town_%02d" % int(d))
		# a village among its fields
		for st in c.sites:
			if st["kind"] == "villaggio":
				m["x"] = st["x"]
				m["y"] = st["y"] + 7.0
				c.move_to(m["x"], m["y"])
				break
		ws.pivot = Vector3(m["x"], 0, m["y"])
		await _warm(ws)
		ws.dist = 17.0
		await _wait(2.5)
		await _snap("zoom_village")
	# the mountains
	var best := Vector2.ZERO
	var top := 0.0
	for y in range(100, 1340, 24):
		for x in range(100, 1340, 24):
			if c.height(x, y) > top and c.height(x, y) < 0.75:
				top = c.height(x, y)
				best = Vector2(x, y)
	ws.follow = false
	ws.pivot = Vector3(best.x, 0, best.y + 30.0)
	await _warm(ws)
	for d in [45.0, 160.0]:
		ws.dist = d
		await _wait(1.5)
		await _snap("zoom_peaks_%03d" % int(d))
	lazy = false
	RenderingServer.render_loop_enabled = true

## wait for the land around to be built
func _warm(ws: Control) -> void:
	var t0 := Time.get_ticks_msec()
	await _wait(1.0)
	while ws.tiles.busy() > 0 and Time.get_ticks_msec() - t0 < 60000:
		await _wait(0.5)

func _run() -> void:
	await _frames(4)
	if "menu" in only:
		await _frames(30)
		await _snap("menu")
	if "census" in only:
		var cb: Control = await _battle(9.0, 4217)
		_census(cb.view)
	if "split" in only:
		var sb: Control = await _battle(9.0, 4217)
		var first: Regiment = sb.sim.regs[1]
		var fc := Vector3(first.pos.x, 0, first.pos.y)
		for v in [["lontano", 105.0, 0.0], ["schiere", 22.0, 0.35], ["media", 46.0, -0.7]]:
			await _view(sb, fc, v[1], v[2])
			await _split(sb, v[0])
	if "battle" in only:
		var b: Control = await _battle(9.0, 4217)
		var mine: Regiment = b.sim.regs[1]
		var c := Vector3(mine.pos.x, 0, mine.pos.y)
		await _view(b, c, 105.0, 0.0)
		await _snap("battle_deploy")
		await _view(b, c, 22.0, 0.35)
		await _snap("battle_ranks")
		await _view(b, c + Vector3(0, 0, -6), 46.0, -0.7)
		await _snap("battle_mid")
		b._start()
		b.speed = 4.0
		var t0 := Time.get_ticks_msec()
		while b.sim.tick < 380 and Time.get_ticks_msec() - t0 < 150000:
			await _frames(1)
		b.speed = 0.5
		var mid := Vector3(b.sim.W * 0.5, 0, b.sim.H * 0.5)
		var best := 1e9
		for i in range(0, b.sim.n, 3):
			if b.sim.sst[i] != 0 or b.sim.regs[b.sim.sreg[i]].side != 1:
				continue
			for j in range(0, b.sim.n, 3):
				if b.sim.sst[j] == 0 and b.sim.regs[b.sim.sreg[j]].side == 0:
					var d: float = (b.sim.sx[i] - b.sim.sx[j]) ** 2 + (b.sim.sy[i] - b.sim.sy[j]) ** 2
					if d < best:
						best = d
						mid = Vector3(b.sim.sx[i], 0, b.sim.sy[i])
		await _view(b, mid, 40.0, 0.6)
		await _snap("battle_clash")
		var g: Control = await _battle(18.6, 911)
		await _view(g, Vector3(g.sim.W * 0.5, 0, g.sim.H - 40), 30.0, -0.9)
		await _snap("battle_golden")
		var nt: Control = await _battle(22.5, 55)
		await _view(nt, Vector3(nt.sim.W * 0.5, 0, nt.sim.H - 40), 40.0, 0.2)
		await _snap("battle_night")
	if "extra" in only:
		seed(5)
		Game.new_campaign()
		await _frames(6)
		var c: Campaign = Game.campaign
		var town := -1
		for t in c.towns:
			if t["f"] != "player":
				town = int(t["id"])
				break
		Game.start_battle(c.siege_cfg(town, 220), "campaign")
		await _frames(6)
		var sg: Control = Game.screen
		await _view(sg, Vector3(sg.sim.W * 0.5, 0, sg.sim.wall_y + 30.0), 62.0, 0.25)
		await _snap("siege")
		await _view(sg, Vector3(sg.sim.gate0, 0, sg.sim.wall_y + 8.0), 24.0, -0.5)
		await _snap("siege_gate")
		var rain: Control = await _battle(15.0, 77, "Pioggia")
		await _view(rain, Vector3(rain.sim.W * 0.5, 0, rain.sim.H - 40), 40.0, 0.4)
		await _snap("battle_rain")
		var snw: Control = await _battle(11.0, 303, "Neve", "snow")
		await _view(snw, Vector3(snw.sim.W * 0.5, 0, snw.sim.H - 40), 34.0, -0.4)
		await _snap("battle_snow")
		var fog: Control = await _battle(7.0, 12, "Nebbia")
		await _view(fog, Vector3(fog.sim.W * 0.5, 0, fog.sim.H - 40), 34.0, 0.2)
		await _snap("battle_fog")
		var aut: Control = await _battle(16.5, 640, "", "autumn")
		await _view(aut, Vector3(aut.sim.W * 0.5, 0, aut.sim.H - 40), 30.0, 0.7)
		await _snap("battle_autumn")
	if "pace" in only:
		await _pace()
	if "far" in only:
		await _far()
	if "costs" in only:
		await _map_cost()
	if "zoom" in only:
		await _zoom()
	if "map" in only:
		seed(5)
		Game.new_campaign()
		await _frames(10)
		var ws: Control = Game.screen
		var tw: Dictionary = Game.campaign.towns[3]
		Game.campaign.move_to(tw["x"], tw["y"], true)
		ws.paused = true
		var t0 := Time.get_ticks_msec()
		while ws.tiles.busy() > 0 and Time.get_ticks_msec() - t0 < 40000:
			await _frames(2)
		await _frames(10)
		await _snap("map_default")
		ws.dist = 48.0
		await _frames(8)
		await _snap("map_close")
		ws.dist = 190.0
		await _frames(30)
		await _snap("map_wide")
		Game.campaign.hours = 18.7
		ws.dist = 70.0
		ws.yaw = -1.2
		await _frames(20)
		await _snap("map_evening")
	Settings.mark_battle(false)
	get_tree().quit()
