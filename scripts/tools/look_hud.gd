extends Node
## The battle interface in its states: deployment, platoons chosen, the captain in person, a siege
## from both sides.  xvfb-run godot --path . --rendering-driver opengl3 -- --hud=/tmp/hud

var out := "/tmp/hud"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	Settings.quality = 2
	Settings.shadows = true
	Settings.pixel_art = false
	Settings.crashed = false
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _army(types: Array, fac: String, ai: int, men := 36) -> Dictionary:
	var regs: Array = []
	for t in types:
		regs.append({"type": t, "men": men, "xp": 2})
	return {"regs": regs, "captain": true, "faction": fac, "ai": ai, "doctrine": "martello"}

func _shot(name: String) -> void:
	await _frames(12)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	print("hud ", name)

func _until(b: Control, tick: int) -> void:
	while b.sim.tick < tick and b.sim.phase == "battle":
		b.view.snapshot()
		b.sim.step(mini(6, tick - b.sim.tick))
		b.view.update(1.0)
		if b.sim.tick % 60 < 6:
			await _frames(1)

func _open(cfg: Dictionary) -> Control:
	Game.start_battle(cfg, "quick")
	await _frames(10)
	var b: Control = Game.screen
	b.paused = true
	return b

func _run() -> void:
	await _frames(5)
	var mine := _army(["swords", "spears", "archers", "knights", "stradiots"], "player", -1)
	var foe := _army(["pikes", "halberds", "longbow", "lightcav"], "valdor", 2)
	var field := {"biome": "green", "seed": 5, "max_per_side": 220, "hour": 11.0, "armies": [mine, foe]}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look="):
			field["hero_look"] = Aspetto.random(int(a.substr(7)))
			DB.player_color = Aspetto.colour(field["hero_look"])
	var b := await _open(field)
	await _shot("1_schieramento")
	b.sim.start()
	await _until(b, 40)
	b._on_card(-1)
	var c: Regiment = b.sim.regs[b.sel[0]]
	b.pivot = Vector3(c.pos.x + 12.0, 0, c.pos.y - 12.0)
	b.dist = 70.0
	await _shot("2_abilita")
	for id in b.sel:
		b.sim.use_ability(id)
	await _shot("3_usate")
	b._set_direct(true)
	await _until(b, 120)
	b.sim.direct_block(true)
	await _shot("4_capitano")
	var cap: Regiment = b.sim.regs.filter(func(r): return r.side == 0 and r.type == "captain")[0]
	b.pivot = Vector3(cap.pos.x, 0, cap.pos.y)
	b.dist = 16.0
	b._cam_update()
	await _shot("4b_capitano_vicino")
	var eng := {"ladders": 2, "ram": 1, "catapult": 2, "trebuchet": 1}
	var siege := {"biome": "green", "seed": 33, "max_per_side": 220, "hour": 15.0, "siege": 1, "walls": 2, "def_side": 1,
		"engines": eng, "def_engines": {"ballista": 1, "oil": 3},
		"armies": [_army(["swords", "spears", "archers"], "player", -1), _army(["spears", "xbows", "archers"], "valdor", 2, 30)]}
	b = await _open(siege)
	b.sim.start()
	b.sel = b.sim.regs.filter(func(r): return r.side == 0 and r.machine in ["catapult", "trebuchet"]).map(func(r): return r.id)
	b.pivot = Vector3(b.sim.W * 0.5, 0, b.sim.wall_y + 40.0)
	b.dist = 110.0
	b._cam_update()
	await _frames(4)
	var seg: int = b.sim.gate_i + 3
	b._tap(b._wall_screen(seg))
	await _until(b, 500)
	await _shot("5_assedio_attacco")
	var m: Regiment = b.sim.regs[b.sel[0]]
	b.pivot = Vector3(m.pos.x, 0, m.pos.y - 4.0)
	b.dist = 46.0
	await _shot("5b_macchine")
	siege["def_side"] = 0
	siege["armies"] = [_army(["spears", "xbows", "silverguard"], "player", -1, 30), _army(["swords", "spears", "archers"], "serrata", 2, 45)]
	b = await _open(siege)
	await _shot("6_assedio_difesa_inizio")
	b.sim.start()
	await _until(b, 380)
	b._on_card(-1)
	await _shot("7_assedio_difesa")
	get_tree().quit()
