extends SceneTree
## godot --headless --path . --script res://tests/test_runner.gd

var failed := 0
var passed := 0

func check(c: bool, msg: String) -> void:
	if c:
		passed += 1
		print("  OK   ", msg)
	else:
		failed += 1
		printerr("  FAIL ", msg)

func army(regs: Array, cap := false, ai := 1, fac := "serrata") -> Dictionary:
	var a: Array = []
	for r in regs:
		a.append({"type": r[0], "men": r[1], "xp": 0})
	return {"regs": a, "captain": cap, "ai": ai, "faction": fac}

func battle(a: Dictionary, b: Dictionary, seed: int, maxps := 300) -> BattleSim:
	var s := BattleSim.new()
	s.setup({"seed": seed, "max_per_side": maxps, "armies": [a, b]})
	s.run_to_end()
	return s

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var base := [["swords", 40], ["spears", 40], ["archers", 30], ["lightcav", 20]]
	# determinism
	var s1 := battle(army(base, true, 1), army(base, true, 1), 7)
	var s2 := battle(army(base, true, 1), army(base, true, 1), 7)
	check(s1.tick == s2.tick and s1.winner == s2.winner and s1.results()["kills"] == s2.results()["kills"], "same seed, same battle (%d ticks)" % s1.tick)
	check(s1.phase == "over", "battle ends")
	# a stronger army wins
	var wins := 0
	for k in 6:
		var s := battle(army([["swords", 80], ["spears", 80], ["archers", 40], ["knights", 30]], false, 1), army(base, false, 1), 100 + k)
		if s.winner == 0: wins += 1
	check(wins >= 5, "double army wins %d/6" % wins)
	# clever general beats a charging one at equal troops
	wins = 0
	var runs := 8
	for k in runs:
		var s := battle(army(base, false, 2), army(base, false, 0), 200 + k)
		if s.winner == 0: wins += 1
	check(wins >= 5, "level 2 beats level 0: %d/%d" % [wins, runs])
	# scaling: 2000 men on 300 figures, results in real men
	var big := battle(army([["militia", 600], ["spears", 600], ["archers", 400], ["knights", 400]], true, 1), army([["bandits", 900], ["brigands", 600]], false, 0, "bandits"), 9, 300)
	var lost := 0
	for v in big.results()["lost"][1].values(): lost += v
	check(big.n <= 640 and big.winner == 0 and lost > 100, "2600 men on %d figures, we win, enemy lost %d men" % [big.n, lost])
	# campaign: a month passes, save and load give the same world
	var c := Campaign.new()
	c.new_game(42)
	check(c.towns.size() >= 10 and c.parties.size() >= 8, "campaign: %d towns, %d armies" % [c.towns.size(), c.parties.size()])
	for k in 24 * 30:
		if c.advance(1.0):
			var pid := c.pending
			c.apply_battle(pid, c.autoresolve(pid))
	check(c.day() >= 30 and c.me()["regs"].size() > 0, "campaign: day %d, company alive" % c.day())
	var d: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	var c2 := Campaign.new()
	c2.from_dict(d)
	check(c2.gold == c.gold and c2.towns.size() == c.towns.size() and c2.parties.size() == c.parties.size(), "campaign: save and load")
	print("  time %d ms" % (Time.get_ticks_msec() - t0))
	print("RESULT: %d ok, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
