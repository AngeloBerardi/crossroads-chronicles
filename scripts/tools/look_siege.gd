extends Node
## A whole siege fought by both generals, photographed as it goes (walls, machines, breaches).
## xvfb-run godot --path . --rendering-driver opengl3 -- --siege=/tmp/siege [--defend]

var out := "/tmp/siege"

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

func _army(types: Array, fac: String, ai: int, men := 40) -> Dictionary:
	var regs: Array = []
	for t in types:
		regs.append({"type": t, "men": men, "xp": 2})
	return {"regs": regs, "captain": true, "faction": fac, "ai": ai, "doctrine": "martello"}

func _shot(b: Control, name: String, at: Vector2, dist: float, yaw: float, pitch := -1.0) -> void:
	b.pivot = Vector3(at.x, 2.0, at.y)
	b.dist = dist
	b.yaw = yaw
	if pitch > 0.0 and "pitch" in b:
		b.pitch = pitch
	await _frames(14)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	print("siege ", name, " tick=", b.sim.tick, " gate=", int(b.sim.gate_hp), " open=", b.sim.openings().size(),
		" disegni=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))

func _until(b: Control, tick: int) -> void:
	while b.sim.tick < tick and b.sim.phase == "battle":
		b.view.snapshot()
		b.sim.step(mini(6, tick - b.sim.tick))
		b.view.update(1.0)
		if b.sim.tick % 60 < 6:
			await _frames(1)

func _run() -> void:
	await _frames(5)
	var defend := "--defend" in OS.get_cmdline_user_args()
	var att := _army(["swords", "spears", "archers", "xbows", "halberds"], "player" if not defend else "serrata", 2, 45)
	var dfn := _army(["spears", "xbows", "silverguard", "archers"], "valdor" if not defend else "player", 2, 30)
	var cfg := {"biome": "green", "seed": 33, "max_per_side": 260, "hour": 15.5, "siege": 1, "walls": 2,
		"def_side": 0 if defend else 1,
		"engines": {"ladders": 2, "ram": 1, "tower": 1, "catapult": 2, "trebuchet": 1, "ballista": 1},
		"def_engines": {"ballista": 2, "catapult": 1, "oil": 3},
		"armies": [dfn, att] if defend else [att, dfn]}
	Game.start_battle(cfg, "quick")
	await _frames(10)
	var b: Control = Game.screen
	b.paused = true
	if b.sim.phase == "deploy":
		b.sim.start()
	var wy: float = b.sim.wall_y
	var o: float = b.sim.out
	var mid: float = b.sim.W * 0.5
	await _shot(b, "1_overview", Vector2(mid, wy + o * 30.0), 105.0, 0.0 if o > 0 else PI)
	await _until(b, 150)
	await _shot(b, "2_engines", Vector2(mid - 12.0, wy + o * 80.0), 42.0, 0.9)
	await _until(b, 420)
	await _shot(b, "3_walls", Vector2(mid, wy + o * 12.0), 52.0, 0.5 if o > 0 else PI - 0.5)
	await _until(b, 800)
	await _shot(b, "4_assault", Vector2(mid + 6.0, wy + o * 8.0), 34.0, -0.6 if o > 0 else PI + 0.6)
	await _until(b, 1300)
	await _shot(b, "5_breach", Vector2(mid, wy), 62.0, 0.2 if o > 0 else PI)
	await _until(b, 2200)
	await _shot(b, "6_inside", Vector2(mid, wy - o * 30.0), 70.0, 0.4 if o > 0 else PI)
	get_tree().quit()
