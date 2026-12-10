extends Node
## The lessons as the player sees them: a few steps of each.
## xvfb-run godot --path . --rendering-driver opengl3 -- --lessons=/tmp/lessons

var out := "/tmp/lessons"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()

func _snap(n: String, wait := 1.2) -> void:
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
	print("lesson ", n)

func _guide() -> Guide:
	for ch in Game.screen.get_children():
		if ch is Guide:
			return ch
	return null

func _run() -> void:
	await get_tree().create_timer(0.5).timeout
	Game.screen._lessons()
	await _snap("0_scelta")
	Lessons.start("battle")
	await _snap("1_visuale", 3.0)
	_guide().advance()
	await _snap("2_carta")
	for k in 5:
		_guide().advance()
	Game.screen._start()
	Game.screen.sel = [Game.screen._mine()[0]]
	await _snap("3_mosse", 2.0)
	_guide().advance()
	await _snap("4_ritratto")
	Game.screen._set_direct(true)
	await _snap("5_braccio", 2.0)
	Lessons.start("duel")
	await _snap("6_guardia", 3.0)
	for k in 5:
		_guide().advance()
	await _snap("7_calcio", 2.0)
	Game.new_campaign()
	await get_tree().create_timer(1.0).timeout
	Game.screen._offer_tour()
	await _snap("8_invito")
	Game.screen._close()
	Lessons.world(Game.screen)
	await _snap("9_mappa")
	Game.screen._open_town(0)
	_guide().advance()
	_guide().advance()
	await _snap("10_citta", 2.0)
	get_tree().quit()
