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

func _snap(name: String) -> void:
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
