extends Node
## Screenshots of the round world: the map near and far, the other lands, a ship at sea, the atlas,
## the globe and the harbour.
## xvfb-run godot --path . --rendering-driver opengl3 -- --world=/tmp/world [--only=near,high,lands,sea,atlas,porto] [--seed=11]

var out := "/tmp/world"
var only: Array = []
var world_seed := 11

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang=") and L.NAMES.has(a.substr(7)):
			Settings.lang = a.substr(7)
		if a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
		if a.begins_with("--seed="):
			world_seed = int(a.substr(7))
	run()

func _want(n: String) -> bool:
	return only.is_empty() or n in only

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _snap(n: String, wait := 1.0) -> void:
	await _wait(wait)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
	print("shot ", n)

## wait for the land around to be built
func _warm(ws: Control) -> void:
	var t0 := Time.get_ticks_msec()
	await _wait(1.5)
	while ws.tiles.busy() > 0 and Time.get_ticks_msec() - t0 < 90000:
		await _wait(0.5)
	await _wait(1.5)

func _at(ws: Control, c: Campaign, p: Vector2, d: float) -> void:
	var m := c.me()
	m["x"] = p.x
	m["y"] = p.y
	m["tx"] = p.x
	m["ty"] = p.y
	m["land"] = maxi(0, Mappa.land_at(c, p))
	c.last_look = Vector2(-1e6, -1e6)
	Mare.look(c, p, 1.6)
	ws.follow = false
	ws.pivot = Vector3(p.x, 0, p.y)
	ws.dist = d
	ws.dist_goal = -1.0

func run() -> void:
	await _wait(0.5)
	var c := Campaign.new()
	c.new_game(world_seed)
	Game.campaign = c
	Game.fresh = false
	Game.dress_company()
	Game.goto("world")
	await _wait(1.0)
	var ws = Game.screen
	ws.paused = true
	c.gold = 9000
	var start := Vector2(c.me()["x"], c.me()["y"])
	if _want("near"):
		for d in [18.0, 70.0, 190.0]:
			_at(ws, c, start, d)
			await _warm(ws)
			await _snap("near_%03d" % int(d))
	if _want("high"):
		for d in [420.0, 820.0]:
			_at(ws, c, start, d)
			await _warm(ws)
			await _snap("high_%03d" % int(d))
	if _want("lands"):
		for li in [1, 2, 3, 4]:
			var towns := c.towns.filter(func(t): return int(t.get("land", 0)) == li and t["kind"] == "town")
			var t: Dictionary = towns[0]
			_at(ws, c, Vector2(t["x"], t["y"] + 8.0), 110.0)
			await _warm(ws)
			await _snap("land_%s" % Mappa.LANDS[li]["id"])
	if _want("sea"):
		var ports := Strade.ports(c)
		var home := ports.filter(func(p): return int(p.get("land", 0)) == 0)
		var away := ports.filter(func(p): return int(p.get("land", 0)) == 1)
		var a: Dictionary = home[0]
		_at(ws, c, Vector2(a["x"] + 3.0, a["y"] + 3.0), 60.0)
		Mare.buy(c, "cocca")
		await _warm(ws)
		await _snap("sea_anchor")
		var why := Mare.sail_own(c, Vector2(away[0]["x"], away[0]["y"]))
		print("sail: ", why)
		if why == "":
			c.voyage["done"] = float(c.voyage["len"]) * 0.18
			c.advance(0.2)
			c.voyage.erase("fight")
			ws.pivot = Vector3(c.me()["x"], 0, c.me()["y"])
			ws.follow = true
			for d in [45.0, 260.0]:
				ws.dist = d
				await _warm(ws)
				await _snap("sea_%03d" % int(d))
			c.voyage["fight"] = {"strength": 1.0}
			ws._on_sea_event("pirati")
			await _snap("sea_pirati")
			ws._close()
			c.voyage = {}
		_at(ws, c, start, 82.0)
	if _want("atlas"):
		_at(ws, c, start, 82.0)
		Mare.reveal(c, start + Vector2(900, 0), 500.0)
		ws.open_atlas()
		await _wait(1.0)
		var atlas: Atlas = null
		for ch in ws.get_children():
			if ch is Atlas:
				atlas = ch
		await _snap("atlas")
		atlas.zoom = atlas._zoom_min()
		atlas.queue_redraw()
		await _snap("atlas_mondo")
		atlas.set_globe(true)
		await _snap("atlas_globo")
		for li in Mappa.LANDS.size():
			Mare.reveal(c, Mappa.shapes(c.seed)[li]["at"], 800.0)
		Atlas.fog_texture(c)
		atlas.queue_free()
		await _wait(0.3)
		ws.open_atlas()
		await _wait(0.5)
		for ch in ws.get_children():
			if ch is Atlas and not ch.is_queued_for_deletion():
				atlas = ch
		atlas.zoom = atlas._zoom_min()
		atlas.queue_redraw()
		await _snap("atlas_scoperto")
		atlas.set_globe(true)
		await _snap("globo_scoperto")
		atlas.queue_free()
	if _want("porto"):
		var pt: Dictionary = Strade.ports(c).filter(func(p): return int(p.get("land", 0)) == 0)[0]
		_at(ws, c, Vector2(pt["x"] + 3.0, pt["y"] + 3.0), 82.0)
		c.ship = {}
		await _warm(ws)
		for tab in ["passaggio", "nave", "carte"]:
			TradeUI.port_tab = tab
			ws._open_town(int(pt["id"]), "porto")
			await _snap("porto_" + tab)
		ws._close()
	get_tree().quit()
