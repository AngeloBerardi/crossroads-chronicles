extends Node
## Screenshots of the duel: the card before it, guards and blows from every side, a parry, the end.
## xvfb-run godot --path . --rendering-driver opengl3 -- --duel=/tmp/duel

var dir := "/tmp/duel"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await _wait(0.5)
	Game.campaign = Campaign.new()
	Game.campaign.new_game(7, {})
	var c := Game.campaign
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look="):
			c.hero["look"] = Aspetto.random(int(a.substr(7)))
			Game.dress_company()
	var cfg := Cronache.duel_cfg(c, 1, 4, "irruento")
	cfg["title"] = "Sfida sulla strada"
	await _open(cfg)
	await _shot("intro")
	var s: Control = Game.screen
	s._begin()
	s.sim.ai_on = [false, false]
	await _wait(0.6)
	await _shot("guardia_pronta")
	for d in 4:
		s.sim.f[1].wind = 100.0
		s.sim.f[1].state = DuelSim.S.IDLE
		s.sim.attack(1, d, d == 3)
		await _until(func(): return s.sim.f[1].t <= s.sim.f[1].length * 0.45)
		s.paused = true
		await _wait(0.25)
		await _shot("lui_%d" % d)
		s.paused = false
		s.sim.guard(0, d)
		await _wait(0.9)
		s.sim.lower(0)
		await _wait(0.5)
	for d in 4:
		s.sim.f[0].wind = 100.0
		s.sim.f[0].state = DuelSim.S.IDLE
		s.sim.f[1].state = DuelSim.S.IDLE
		s.sim.guard(1, d)
		s.sim.attack(0, d, d == 0)
		await _until(func(): return s.sim.f[0].t <= s.sim.f[0].length * 0.4)
		s.paused = true
		await _wait(0.2)
		await _shot("io_%d" % d)
		s.paused = false
		await _wait(1.0)
		s.sim.lower(1)
	s.sim.f[0].state = DuelSim.S.IDLE
	s.sim.f[1].state = DuelSim.S.IDLE
	s.sim.kick(0)
	await _until(func(): return s.sim.f[0].t <= 3)
	s.paused = true
	await _wait(0.2)
	await _shot("calcio")
	s.paused = false
	await _wait(0.7)
	s.sim.f[0].state = DuelSim.S.IDLE
	s.sim.f[1].state = DuelSim.S.IDLE
	s.sim.attack(0, DuelSim.RIGHT)
	await _until(func(): return s.sim.f[0].state == DuelSim.S.RECOVER)
	await _shot("colpo_a_segno")
	await _wait(0.8)
	s.sim.f[1].hp = 3.0
	s.sim.f[0].state = DuelSim.S.IDLE
	s.sim.attack(0, DuelSim.HIGH)
	await _wait(1.6)
	await _shot("a_terra")
	await _wait(3.0)
	await _shot("fine")
	# other champions and weapons
	for pair in [["colosso", "spadone"], ["maestro", "lancia"], ["volpe", "spada"]]:
		for k in 40:
			cfg = Cronache.duel_cfg(c, 3, k, pair[0])
			if cfg["fighters"][1]["weapon"] == pair[1]:
				break
		if pair[0] == "volpe":
			cfg["fighters"][0]["weapon"] = "ascia"
			cfg["fighters"][0]["armour"] = "plate"
			cfg["fighters"][0]["helm"] = "armet"
		cfg["hour"] = 17.5
		await _open(cfg)
		s = Game.screen
		s._begin()
		await _wait(2.2)
		await _shot("campione_%s" % pair[0])
	get_tree().quit()

func _open(cfg: Dictionary) -> void:
	Game.start_battle(cfg, "quick")
	await _wait(1.2)

func _until(done: Callable) -> void:
	for i in 600:
		if done.call():
			return
		await get_tree().process_frame

func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])
