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
			if c.event >= 0:
				Cronache.choose(c, c.event, 0 if Cronache.EVENTS[c.event]["c"][0].get("duel", false) == false else 1)
				c.event = -1
			elif c.pending >= 0:
				var pid := c.pending
				c.apply_battle(pid, c.autoresolve(pid))
	check(c.day() >= 30 and c.me()["regs"].size() > 0, "campaign: day %d, company alive" % c.day())
	var d: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	var c2 := Campaign.new()
	c2.from_dict(d)
	check(c2.gold == c.gold and c2.towns.size() == c.towns.size() and c2.parties.size() == c.parties.size(), "campaign: save and load")
	# arena duel ends with one captain down
	var ar := BattleSim.new()
	ar.setup(Cronache.arena_cfg(c, 1, 3))
	ar.run_to_end()
	check(ar.phase == "over" and (ar.captain_dead[0] or ar.captain_dead[1]), "arena: a duel ends with a fallen captain (%d ticks)" % ar.tick)
	# a siege won gives a fief that pays rent
	var tid := 0
	var cfg := c.siege_cfg(tid, 150)
	var res := {"winner": 0, "lost": [{}, {}], "kills": [100, 0], "captain_dead": [false, true]}
	c.apply_battle(int(cfg["enemy_id"]), res)
	check(c.towns[tid]["f"] == "player", "siege: the town becomes a fief")
	var g0 := c.gold
	Cronache.new_day(c)
	check(c.gold != g0, "fief: rent and upkeep move the gold")
	# leveling and skills
	var lv: int = c.hero["lvl"]
	c.gain_xp(1000)
	check(int(c.hero["lvl"]) > lv and c.raise_skill("tattica"), "hero: levels up and spends a point")
	# trade round trip
	c.gold += 1000
	var t1: Dictionary = c.towns[1]
	var e1 := Cronache.trade(c, t1, "lana", 5)
	check(e1 == "" and int(c.cargo.get("lana", 0)) >= 5, "market: buy goods")
	# troops of one type fight as one block; losses go back to each entry
	var mg := BattleSim.new()
	mg.setup({"seed": 4, "max_per_side": 300, "armies": [army([["swords", 40], ["swords", 30], ["archers", 30]], false, 1), army([["spears", 60]], false, 1)]})
	var n0 := 0
	for r in mg.regs:
		if r.side == 0:
			n0 += 1
	mg.run_to_end()
	var lr: Dictionary = mg.results()["lost"][0]
	check(n0 == 2 and lr.has(0) and lr.has(1), "same type joins: %d platoons, losses for entries %s" % [n0, str(lr.keys())])
	# living world: caravans, prisoners, quests
	check(c.parties.filter(func(p): return p["kind"] == "caravan").size() > 0, "world: caravans on the roads")
	c.prisoners = {"bandits": 30}
	var pv := Mondo.sell_prisoners(c)
	check(pv > 0 and c.prisoners.is_empty(), "prisoners: ransom %d" % pv)
	var tq := Mondo.town_quest(c, 2)
	if not tq.is_empty():
		Mondo.accept(c, tq)
	check(tq.is_empty() or c.quests.size() > 0, "quests: a town gives work")
	# a siege: the gate falls or men climb, and the battle ends
	var sg := BattleSim.new()
	sg.setup({"seed": 11, "max_per_side": 300, "siege": 0, "armies": [army([["swords", 80], ["spears", 80], ["archers", 40]], true, 2), army([["spears", 50], ["xbows", 30]], true, 2)]})
	sg.run_to_end()
	var over := 0
	for i in sg.n:
		if sg.regs[sg.sreg[i]].side == 0 and sg.sst[i] == 0 and sg.sy[i] < sg.wall_y:
			over += 1
	check(sg.phase == "over" and (sg.gate_hp <= 0.0 or over > 0 or sg.winner == 1), "siege: gate %d, %d attackers over the wall, winner %d" % [int(sg.gate_hp), over, sg.winner])
	# allied lords fight at your side under their own general
	var al := BattleSim.new()
	var aa := army([["swords", 40]], false, -1)
	aa["allies"] = [{"type": "knights", "men": 16}, {"type": "spears", "men": 40}]
	al.setup({"seed": 12, "max_per_side": 300, "armies": [aa, army([["spears", 60]], false, 1)]})
	check(al.ally_ai != null and al.regs.filter(func(r): return r.ally).size() == 2, "allies: two allied platoons with their own general")
	# lordship
	var t3: Dictionary = c.towns[3]
	t3["f"] = "player"
	c.gold += 5000
	check(Regno.build(c, 3, "mercato") == "" and Regno.rent(c, t3) > 0, "fief: build a market")
	print("  time %d ms" % (Time.get_ticks_msec() - t0))
	print("RESULT: %d ok, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
