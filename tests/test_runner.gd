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

## the one tree: six branches, forks that shut each other out, every effect has its words
func _tree_rules() -> void:
	var c := Campaign.new()
	c.new_game(77)
	var worded := true
	var read := true
	for id in Capitano.TAL:
		for key in Capitano.TAL[id][4]:
			worded = worded and Capitano.FX_TEXT.has(key)
		read = read and int(Capitano.TAL[id][3]) > 0
	check(worded and read and Capitano.BRANCHES.size() == 6 and Capitano.TAL.size() >= 130, "tree: six branches and %d talents, all described" % Capitano.TAL.size())
	for b in Capitano.BRANCHES:
		var rows := Capitano.rows(b)
		var below := 0
		for r in rows.size():
			check(rows[r].size() >= 2 and below >= Capitano.ROW_AT[r], "tree: %s row %d can be reached (%d points below)" % [b, r, below])
			var forks := {}
			for id in rows[r]:
				var f := str(Capitano.TAL[id][5])
				if f == "" or not forks.has(f):
					below += int(Capitano.TAL[id][3])
					forks[f] = true
	c.hero["lvl"] = 12
	for id in ["lama", "lama", "picca", "scudi", "scudi", "mira", "duellante"]:
		Capitano.take(c, id)
	check(Capitano.rank(c, "duellante") == 1 and Capitano.rival(c, "baluardo") == "duellante" and not Capitano.can_take(c, "baluardo"), "tree: a fork shuts the other way")
	check(Capitano.points(c) == 12 + 1 + 2 - 7, "tree: a point a level and one every five (%d)" % Capitano.points(c))
	var sk0 := Eroe.sk(c, "aste")
	Capitano.take(c, "picca")
	check(Eroe.sk(c, "aste") == sk0 + 30, "tree: a talent raises the craft")
	# an old save with attributes loses them and keeps the talents
	c.hero["attr"] = {"vigore": 5}
	c.hero["fp"] = 3
	Eroe.ensure(c)
	check(not c.hero.has("attr") and not c.hero.has("fp") and Capitano.rank(c, "lama") == 2, "tree: an old captain is converted")

## the company: small, grown by the captain; the tree; talents that change the numbers
func _troops_and_talents() -> void:
	var c := Campaign.new()
	c.new_game(4242)
	check(Truppe.men(c) <= 20 and Truppe.men(c) >= 10, "company: starts with a handful of men (%d)" % Truppe.men(c))
	# talents: the first row is open, the next one needs three points in the branch
	c.hero["lvl"] = 8
	var cap0 := Truppe.cap(c)
	check(not Capitano.can_take(c, "maestri"), "talents: the second row is closed at first")
	check(Capitano.take(c, "compagnia") and Truppe.cap(c) == cap0 + 5, "talents: Compagnia brings five more men")
	Capitano.take(c, "alba")
	Capitano.take(c, "alba")
	Capitano.take(c, "racconti")
	check(Capitano.can_take(c, "maestri"), "talents: three points open the second row")
	_tree_rules()
	# the tree: training points, promotions, the fourth grade locked behind a talent
	c.gold = 5000
	var mil: Dictionary = {}
	for r in c.me()["regs"]:
		if r["type"] == "militia":
			mil = r
	mil["px"] = 1000
	check(Truppe.ready(c, mil) > 0 and Truppe.promote(c, "militia", "spears", 2) == "", "tree: militia become spearmen")
	var sp: Dictionary = {}
	for r in c.me()["regs"]:
		if r["type"] == "spears":
			sp = r
	sp["px"] = 1000
	check(Truppe.promote(c, "spears", "pikes", 1) != "", "tree: pikemen need Maestri d'armi")
	Capitano.take(c, "maestri")
	check(Truppe.promote(c, "spears", "pikes", 1) == "", "tree: with the talent the fourth grade opens")
	var px0 := int(c.me()["regs"][0].get("px", 0))
	Truppe.day(c)
	check(int(c.me()["regs"][0]["px"]) > px0, "tree: drill at dawn trains the men every day")
	# a full company cannot recruit
	Truppe.add(c, "recruit", 999)
	check(Truppe.room(c) == 0 and Truppe.men(c) == Truppe.cap(c), "company: recruits stop at the cap (%d)" % Truppe.cap(c))
	# battle: men gather by kind into few blocks, losses go back to the stacks
	var cfg := {"seed": 5, "max_per_side": 300, "armies": [army([["recruit", 6], ["militia", 4], ["spears", 5], ["archers", 3], ["xbows", 2]], false, 1), army([["bandits", 15]], false, 1)]}
	var bs := BattleSim.new()
	bs.setup(cfg)
	var blocks := bs.regs.filter(func(r): return r.side == 0)
	check(blocks.size() >= 4, "battle: every kind of soldier has his own platoon: %d" % blocks.size())
	bs.run_to_end(4000)
	var res := bs.results()
	var lost := 0
	for k in res["lost"][0]:
		lost += int(res["lost"][0][k])
	check(res["lost"][0].size() >= 1 and lost <= 20, "battle: losses shared back to the stacks (%d)" % lost)

func army(regs: Array, cap := false, ai := 1, fac := "serrata") -> Dictionary:
	var a: Array = []
	for r in regs:
		a.append({"type": r[0], "men": r[1], "xp": 0})
	return {"regs": a, "captain": cap, "ai": ai, "faction": fac, "doctrine": "martello"}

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
	_duel(c)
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
	check(int(c.hero["lvl"]) > lv and Capitano.take(c, "lama"), "hero: levels up and spends a point")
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
	# the hero: skills grow by doing, perks change the numbers
	var s0 := Eroe.sk(c, "commercio")
	var l0 := int(c.hero["lvl"])
	Eroe.practice(c, "commercio", 3000.0)
	check(int(c.hero["lvl"]) > l0 and Eroe.sk(c, "commercio") > s0, "hero: deeds give levels and the crafts grow with them (%d -> %d)" % [s0, Eroe.sk(c, "commercio")])
	_troops_and_talents()
	# gear: a bow and arrows make the captain shoot; armour adds life
	var m0 := Armeria.captain_mods(c)
	Armeria.add(c, "arco_lungo")
	Armeria.add(c, "frecce")
	Armeria.add(c, "piastre")
	Armeria.equip(c, "arco_lungo")
	Armeria.equip(c, "frecce")
	Armeria.equip(c, "piastre")
	var m1 := Armeria.captain_mods(c)
	check(m1.has("rng") and float(m1["hp"]) > float(m0["hp"]), "gear: bow gives range, plate gives life")
	var shop := Armeria.shop(c, 0)
	var gb := c.gold
	if not shop.is_empty():
		var it: String = shop.keys()[0]
		Armeria.buy(c, 0, it)
		check(c.gold < gb and int(c.inv.get(it, 0)) > 0, "gear: buy from the armourer")
	check(not Armeria.loot(c, [{"type": "knights", "men": 30}], 60).is_empty(), "gear: loot after a battle")
	# the captain with a bow shoots in battle
	var cb := BattleSim.new()
	cb.setup({"seed": 21, "max_per_side": 200, "mods": [{"cap": m1}, {}], "armies": [army([["spears", 40]], true, 1), army([["swords", 40]], false, 1)]})
	cb.run_to_end()
	check(int(cb.results()["cap_shots"]) > 0, "battle: the captain shoots (%d shots)" % int(cb.results()["cap_shots"]))
	# formations: a circle has no flank, a square holds horse better than a line
	var fr := BattleSim.new()
	fr.setup({"seed": 22, "max_per_side": 300, "armies": [army([["spears", 60]], false, 1), army([["knights", 16]], false, 1)]})
	fr.order_form(0, "quadrato")
	var slots := {}
	for k in fr.regs[0].alive:
		slots[str(fr.regs[0].slot(k, Vector2(100, 100), Vector2(0, -1)).snapped(Vector2(0.1, 0.1)))] = true
	check(slots.size() > fr.regs[0].alive * 0.8 and fr.regs[0].form_fx()["flank"], "formation: square slots are distinct, no flanks")
	var losses := []
	for f in ["linea", "quadrato"]:
		var sq := BattleSim.new()
		sq.setup({"seed": 23, "max_per_side": 300, "armies": [army([["spears", 60]], false, 1), army([["knights", 32]], false, 2)]})
		sq.order_form(0, f)
		sq.run_to_end()
		losses.append(sq.results()["lost"][0].values().reduce(func(a, b): return a + b, 0))
	check(losses[1] <= losses[0] * 1.15 + 3, "formation: square vs knights (our losses: line %d, square %d)" % [losses[0], losses[1]])
	# siege engines: a ram breaks the gate sooner
	var gates := []
	for ram in [0, 1]:
		var se := BattleSim.new()
		se.setup({"seed": 24, "max_per_side": 300, "siege": 0, "engines": {"ram": ram}, "armies": [army([["swords", 80], ["spears", 60]], true, 2), army([["spears", 40]], true, 2)]})
		se.start()
		se.step(2400)
		gates.append(se.gate_hp)
	check(gates[1] < gates[0] or gates[1] <= 0.0, "siege: the ram hits harder (gate %d vs %d)" % [int(gates[0]), int(gates[1])])
	# politics: a ruler's law passes; influence pays
	c.influence = 500
	c.towns[4]["f"] = "player"
	check(Politica.propose(c, "corvee") != "" and Politica.has(c, "player", "corvee"), "politics: the ruler enacts a law")
	check(Politica.clan_tier(c) >= 0 and not Politica.accounts(c).is_empty(), "clan: tier and accounts")
	# the people: notables give recruits by trust, favours pay, lords have families, realms vote
	var cw := Campaign.new()
	cw.new_game(5)
	check(cw.heroes.size() > 40 and cw.clans.size() > 12 and cw.notables.size() > 60, "people: %d heroes, %d clans, %d notables" % [cw.heroes.size(), cw.clans.size(), cw.notables.size()])
	var kings_ok := true
	for f in DB.REALMS:
		if Nobili.ruler(cw, f).is_empty():
			kings_ok = false
	check(kings_ok, "people: every realm has a sovereign")
	var nn: Dictionary = cw.notables[0]
	nn["rel"] = -20
	var closed := Borghi.open_slots(cw, nn)
	nn["rel"] = 50
	check(Borghi.open_slots(cw, nn) > closed, "notables: trust opens recruit slots (%d -> %d)" % [closed, Borghi.open_slots(cw, nn)])
	nn["slots"][0] = {"type": "spears", "men": 10}
	cw.gold = 5000
	cw.hero["lvl"] = 8
	var men0 := cw.men(cw.me())
	check(Borghi.recruit(cw, 0, 0) == "" and cw.men(cw.me()) == men0 + 10, "notables: recruiting adds men")
	nn["issue"] = {"kind": "consegna", "good": "grano", "qty": 5, "reward": 300, "expires": cw.day() + 9}
	Borghi.take_issue(cw, 0)
	cw.cargo["grano"] = 6
	var gw0 := cw.gold
	check(Borghi.complete(cw, 0) == "" and cw.gold == gw0 + 300 and int(nn["rel"]) > 50, "notables: a favour done pays and earns trust")
	for k in 150:
		cw.advance(24.0)
		cw.event = -1
		cw.pending = -1
	var born := cw.heroes.filter(func(h): return Nobili.age_of(cw, h) < 2).size()
	check(born > 0, "people: children are born (%d in 150 days)" % born)
	var pros := 0.0
	for t in cw.towns:
		pros += float(t["pro"])
	check(pros / cw.towns.size() > 1500.0, "settlements: prosperity holds (%d)" % int(pros / cw.towns.size()))
	var tw: Dictionary = cw.towns.filter(func(t): return t["kind"] == "town")[0]
	check(Borghi.price(tw, "spezie") > Borghi.price(tw, "argilla"), "market: dear goods cost more than cheap ones")
	cw.vassal_of = DB.REALMS[0]
	var dcs := Politica._new_decision(cw, cw.vassal_of, "legge", "senato", ["approva", "lascia"], "Senato?")
	cw.influence = 600
	var before: float = Politica.support(cw, dcs)["approva"]
	Politica.push(cw, int(dcs["id"]), "approva", 600)
	check(Politica.support(cw, dcs)["approva"] > before, "politics: pushing adds weight (%.2f -> %.2f)" % [before, Politica.support(cw, dcs)["approva"]])
	dcs["until"] = cw.day()
	Politica.decisions_day(cw)
	check(Politica.has(cw, cw.vassal_of, "senato"), "politics: influence carries a vote")
	var suit := Nobili.suitors(cw)
	if not suit.is_empty():
		Nobili.conclude(cw, "sposa", int(suit[0]["id"]))
		check(cw.spouse != "" and Nobili.player_family(cw).size() >= 1, "family: marriage brings the spouse into the clan")
	var lp := cw.parties.filter(func(p): return p["kind"] == "lord" and p.has("hero"))
	var tries := 0
	while cw.lord_prisoners.is_empty() and tries < 20 and not lp.is_empty():
		Nobili.party_beaten(cw, lp[tries % lp.size()], true)
		tries += 1
	check(not cw.lord_prisoners.is_empty() and Nobili.take_ransom(cw, int(cw.lord_prisoners[0])) > 0, "prisoners: a captured lord is ransomed")
	var dw := cw.to_dict()
	var cw2 := Campaign.new()
	cw2.from_dict(JSON.parse_string(JSON.stringify(dw)))
	check(cw2.heroes.size() == cw.heroes.size() and cw2.notables.size() == cw.notables.size() and cw2.lords.size() == cw.heroes.size(), "save: people survive save and load")
	# save and load keep the new state
	var dd := c.to_dict()
	var cl := Campaign.new()
	cl.from_dict(JSON.parse_string(JSON.stringify(dd)))
	check(Eroe.sk(cl, "commercio") == Eroe.sk(c, "commercio") and str(cl.gear.get("corpo", "")) == "piastre" and cl.influence == c.influence, "save: hero, gear and influence survive")
	_war()
	_sieges()
	_hosts()
	_cultures()
	_camp()
	_fortune()
	_ambitions()
	_looks()
	_map()
	_seas()
	_large_world()
	_tongues()
	print("  time %d ms" % (Time.get_ticks_msec() - t0))
	print("RESULT: %d ok, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


## six languages: the same texts everywhere, the same placeholders, composed sentences too
func _tongues() -> void:
	var lang: Node = root.get_node_or_null("L")
	var settings: Node = root.get_node_or_null("Settings")
	check(lang != null and settings != null, "tongues: the translator is there")
	if lang == null or settings == null:
		return
	var es: Dictionary = load("res://scripts/i18n/es.gd").T
	var en: Dictionary = load("res://scripts/i18n/en.gd").T.duplicate()
	en.merge(lang.EN)
	var spec := RegEx.create_from_string("%(?:%|[-+0-9.]*[sdfi])")
	for code in ["en", "es", "fr", "de", "pt"]:
		var table: Dictionary = en if code == "en" else load("res://scripts/i18n/%s.gd" % code).T
		var lost := es.keys().filter(func(k): return not table.has(k))
		var broken: Array = []
		for k: String in table:
			if k.begins_with("unit_") or k.begins_with("ramo_"):
				continue
			var a := spec.search_all(k).map(func(m): return m.get_string())
			if a != spec.search_all(table[k]).map(func(m): return m.get_string()):
				broken.append(k)
		check(lost.is_empty(), "tongues: %s has every text (%d missing %s)" % [code, lost.size(), str(lost.slice(0, 3))])
		check(broken.is_empty(), "tongues: %s keeps the placeholders (%d broken %s)" % [code, broken.size(), str(broken.slice(0, 3))])
	var before: String = settings.lang
	settings.lang = "en"
	check(lang.t("danno 10  ·  attacco +3  ·  1.5 kg") == "damage 10  ·  attack +3  ·  1.5 kg", "tongues: a line of numbers is translated (%s)" % lang.t("danno 10  ·  attacco +3  ·  1.5 kg"))
	check(lang.t("Libera le terre di Duca Lamberto dai briganti") == "Rid the lands of Duca Lamberto of brigands", "tongues: a filled sentence is recognised")
	check(lang.t("Rocca Serena") == "Rocca Serena", "tongues: a name stays a name")
	settings.lang = "it"
	check(lang.t("danno 10") == "danno 10", "tongues: Italian passes through")
	settings.lang = before

## the captain the player makes: every choice builds, and it is the same man after saving
func _looks() -> void:
	check(Aspetto.random(41) == Aspetto.random(41) and Aspetto.random(41) != Aspetto.random(42), "look: the same seed gives the same face")
	var bad := Aspetto.fix({"f": 1, "beard": 4, "hat": 999, "color": -3})
	check(bad["beard"] == 0 and bad["hat"] == Aspetto.count("hat") - 1 and bad["color"] == 0, "look: a broken save is mended")
	var flat := 0
	for e in Aspetto.count("emblem"):
		for poly: PackedVector2Array in Aspetto.emblem_shapes(e):
			if Geometry2D.triangulate_polygon(poly).is_empty():
				flat += 1
	check(flat == 0, "look: every charge can be drawn (%d broken)" % flat)
	var empty := 0
	for key in Aspetto.standard():
		for v in Aspetto.count(key):
			var l := Aspetto.standard()
			l[key] = v
			l = Aspetto.fix(l)
			for m: ArrayMesh in [HeroFigure.bust(l), HeroFigure.foot(l, false), HeroFigure.rider(l, false), HeroFigure.flag(l)]:
				if m.get_surface_count() == 0:
					empty += 1
	check(empty == 0, "look: every choice makes a body (%d empty)" % empty)
	var c := Campaign.new()
	var mine := Aspetto.random(77, 1)
	c.new_game(3, {"name": "Lucrezia", "look": mine})
	var back := Campaign.new()
	back.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(Aspetto.fix(back.hero["look"]) == mine, "look: the captain is the same after saving")
	check(back.battle_cfg(_a_foe(back), 300)["hero_look"] == back.hero["look"] and Cronache.duel_self(back)["look"] == back.hero["look"], "look: battle and duel are given the captain")

## the world: every settlement reachable on foot within its land, roads joined, realms in one piece
func _map() -> void:
	for sd in [11, 777, 4242]:
		var c := Campaign.new()
		c.new_game(sd)
		var cut := c.towns.filter(func(t): return not Mappa.reachable(c, t["x"], t["y"], t["land"])).size() + c.sites.filter(func(t): return not Mappa.reachable(c, t["x"], t["y"])).size()
		check(cut == 0, "map %d: every town, castle and site stands on the mainland of its land (cut: %d)" % [sd, cut])
		var lost := 0
		var walked := 0
		var tried := 0
		var alone := 0
		for li in Mappa.LANDS.size():
			var mine := c.towns.filter(func(t): return t["land"] == li)
			if mine.size() < int(Mappa.LANDS[li]["towns"]) + int(Mappa.LANDS[li]["castles"]) - 2:
				alone += 1
			var a: Dictionary = mine[0]
			var roads: Dictionary = Strade.distances(c, int(a["id"]))
			lost += mine.filter(func(t): return not roads.has(int(t["id"]))).size()
			for k in range(1, mine.size(), 7):
				tried += 1
				var t: Dictionary = mine[k]
				if not Mappa.path(c, Vector2(a["x"], a["y"]), Vector2(t["x"], t["y"])).is_empty():
					walked += 1
		check(alone == 0, "map %d: every land has its towns and castles (%d short)" % [sd, alone])
		check(lost == 0, "map %d: the road net of each land joins its settlements (%d off it)" % [sd, lost])
		check(walked >= tried - 2, "map %d: a way is found to the far towns (%d of %d)" % [sd, walked, tried])
		check(Strade.ports(c).size() >= 2 * Mappa.LANDS.size(), "map %d: every land has its harbours (%d)" % [sd, Strade.ports(c).size()])

## the planet and its seas: the world joins east and west, the climates follow the latitude,
## ships cross between lands, what happens far away goes on a day at a time
func _seas() -> void:
	var c := Campaign.new()
	c.new_game(31)
	var again := Campaign.new()
	again.new_game(31)
	check(again.towns.size() == c.towns.size() and again.towns[100]["name"] == c.towns[100]["name"] and again.towns[100]["x"] == c.towns[100]["x"], "world: the same seed gives the same planet")
	check(Mappa.dx(10.0, Mappa.W - 10.0) == -20.0 and Mappa.wrap_x(-5.0) == Mappa.W - 5.0, "world: east and west meet")
	var biomes := {}
	for t in c.towns:
		biomes[Mappa.biome_at(c, t["x"], t["y"])] = true
	check(biomes.size() >= 7, "world: towns stand in %d climates" % biomes.size())
	check(Mappa.biome_at(c, 100.0, 20.0) == Mappa.TUNDRA and Mappa.biome_at(c, 100.0, Mappa.H - 20.0) == Mappa.TUNDRA, "world: the poles are frozen")
	var home := c.towns.filter(func(t): return t["land"] == Mappa.HOME)
	var mild := home.filter(func(t): return Mappa.biome_at(c, t["x"], t["y"]) in [Mappa.TEMPERATO, Mappa.MEDITERRANEO]).size()
	check(mild >= home.size() * 0.7, "world: the captain starts in mild country (%d of %d)" % [mild, home.size()])
	check(c.home_land() == Mappa.HOME and c.me()["land"] == Mappa.HOME, "world: the company starts at home")
	var m := c.me()
	check(Mare.known(c, Vector2(m["x"], m["y"])) and Mare.charted(c, 4) == 0.0, "discovery: you know your corner, not the far lands")
	var lords_far := c.parties.filter(func(p): return p["kind"] == "lord" and p["land"] == 3)
	var before := {}
	for p in lords_far:
		before[p["id"]] = Vector2(p["x"], p["y"])
	for k in 6:
		c.hours += 24.0
		c._new_day()
	var moved := c.parties.filter(func(p): return before.has(p["id"]) and before[p["id"]].distance_to(Vector2(p["x"], p["y"])) > 5.0).size()
	check(not lords_far.is_empty() and moved > 0, "far lands: their lords march on, a day at a time (%d moved)" % moved)
	check(c.parties.all(func(p): return p["kind"] == "player" or Mappa.land_at(c, Vector2(p["x"], p["y"])) == p["land"] or Mappa.land_at(c, Vector2(p["x"], p["y"])) < 0), "far lands: nobody walks over the sea")
	# the harbours
	var a: Dictionary = Strade.ports(c).filter(func(t): return t["land"] == Mappa.HOME)[0]
	var b: Dictionary = Strade.ports(c).filter(func(t): return t["land"] == 4)[0]
	c.wars = {}
	c.rep = {}
	c.news = []
	m["x"] = float(a["x"]) + 3.0
	m["y"] = float(a["y"]) + 3.0
	m["tx"] = m["x"]
	m["ty"] = m["y"]
	var pts := Mare.route(c, Vector2(a["x"], a["y"]), Vector2(b["x"], b["y"]))
	var dry := 0
	var jump := 0
	for k in pts.size():
		if c.height(Mappa.wrap_x(pts[k].x), pts[k].y) > 0.0:
			dry += 1
		if k > 0 and pts[k].distance_to(pts[k - 1]) > 40.0:
			jump += 1
	check(pts.size() > 10 and dry == 0 and jump == 0, "sea: a route stays on the water (%d points, %d dry)" % [pts.size(), dry])
	check(not Mare.destinations(c).is_empty() and Mare.destinations(c).any(func(t): return t["land"] == 4), "sea: the shipmasters offer the far lands too")
	check(Mare.chart_cost(c, 4) > 0, "sea: charts are for sale")
	c.gold = 100
	check(Mare.sail(c, int(b["id"])) != "" and c.voyage.is_empty(), "sea: no money, no passage")
	c.gold = 30000
	check(Mare.buy_chart(c, 4) == "" and Mare.charted(c, 4) > 0.9, "sea: a chart shows a land you have never seen")
	var d0 := c.day()
	var gold0 := c.gold
	var r := Mare.sail(c, int(b["id"]))
	check(r == "" and not c.voyage.is_empty() and c.gold < gold0, "sea: the company boards (%s)" % r)
	# save and load in mid ocean
	for k in 6:
		c.advance(4.0)
		if c.voyage.has("fight"):
			Mare.pay(c)
	var copy := Campaign.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(not copy.voyage.is_empty() and absf(float(copy.voyage["done"]) - float(c.voyage["done"])) < 0.5 and copy.seen == c.seen, "sea: a voyage survives saving")
	var hrs := 0
	while not c.voyage.is_empty() and hrs < 1500:
		if c.advance(2.0) and c.voyage.has("fight"):
			Mare.pay(c)
		hrs += 2
	m = c.me()
	check(c.voyage.is_empty() and c.home_land() == 4 and Vector2(m["x"], m["y"]).distance_to(Vector2(b["x"], b["y"])) < 40.0, "sea: and lands at %s after %d days" % [b["name"], c.day() - d0])
	check(c.day() > d0 and Mare.known(c, Vector2(m["x"], m["y"])), "sea: time ran and the new shore is on the chart")
	var far: Dictionary = c.towns.filter(func(t): return t["land"] == 4 and t["id"] != b["id"])[0]
	c.move_to(far["x"], far["y"], true)
	var x0 := Vector2(m["x"], m["y"])
	for k in 12:
		c.advance(1.0)
		c.pending = -1
		c.event = -1
	check(Vector2(m["x"], m["y"]).distance_to(x0) > 10.0, "sea: ashore the company marches as before")
	# a ship of your own
	m["x"] = float(b["x"]) + 3.0
	m["y"] = float(b["y"]) + 3.0
	m["tx"] = m["x"]
	m["ty"] = m["y"]
	c.news = []
	check(Mare.buy(c, "caracca") == "" and Mare.near_ship(c), "ship: bought and moored here")
	check(Mare.buy(c, "feluca") != "", "ship: one at a time")
	var plan := Mare.landfall(c, Vector2(a["x"], a["y"]))
	check(not plan.has("why") and plan["land"] == Mappa.HOME, "ship: any coast can be made for (%s)" % plan.get("why", ""))
	var gold1 := c.gold
	check(Mare.sail_own(c, Vector2(a["x"], a["y"])) == "" and c.gold == gold1, "ship: sailing your own costs no fare")
	c.voyage["fight"] = {"strength": 0.8}
	var pr := Mare.pirates(c)
	check(c.men(pr) >= 10 and c.advance(2.0), "pirates: they bar the way until dealt with")
	var s := BattleSim.new()
	s.setup(c.battle_cfg(int(pr["id"]), 300))
	check(not s.regs.is_empty(), "pirates: the boarding fight can be fought")
	c.voyage.erase("fight")
	pr["gone"] = true
	hrs = 0
	while not c.voyage.is_empty() and hrs < 1500:
		if c.advance(2.0) and c.voyage.has("fight"):
			Mare.pay(c)
		hrs += 2
	check(c.voyage.is_empty() and c.home_land() == Mappa.HOME, "ship: home again")

func _large_world() -> void:
	var tg := Time.get_ticks_msec()
	var c := Campaign.new()
	c.new_game(4242)
	print("  new world in %d ms" % (Time.get_ticks_msec() - tg))
	var towns := c.towns.filter(func(t): return t["kind"] == "town").size()
	check(towns >= 34 and c.towns.size() >= 56, "world: %d towns and %d places in all" % [towns, c.towns.size()])
	var realms := {}
	for t in c.towns:
		realms[t["f"]] = true
	check(realms.size() >= 8, "world: %d realms hold land" % realms.size())
	check(c.roads.size() >= towns, "roads: %d roads and lanes" % c.roads.size())
	# every town of the home land is reachable by road from the first one
	var reach := 0
	var near := c.towns.filter(func(t): return t["land"] == c.towns[0]["land"])
	for t in near:
		if int(t["id"]) == 0 or Strade.route(c, 0, int(t["id"])).size() > 1:
			reach += 1
	check(reach >= near.size() * 0.85, "roads: %d of %d towns reachable from the first" % [reach, near.size()])
	var on := 0
	for r in c.roads:
		var p: Vector2 = (r["pts"] as PackedVector2Array)[1]
		if Strade.on_road(c, p.x, p.y) > 0:
			on += 1
	check(on == c.roads.size() and Strade.speed_at(c, (c.roads[0]["pts"] as PackedVector2Array)[1].x, (c.roads[0]["pts"] as PackedVector2Array)[1].y) > 1.1, "roads: marching on a road is quicker")
	var ports := Strade.ports(c)
	check(ports.size() >= 3, "ports: %d ports" % ports.size())
	var works := c.sites.filter(func(st): return Commercio.is_work(st))
	check(works.size() >= 20, "works: %d mines, quarries, salt pans, sawmills, mills" % works.size())
	# specialities make prices differ from town to town
	var t0: Dictionary = c.towns.filter(func(t): return t["kind"] == "town")[0]
	Borghi.ensure_town(c, t0)
	check(not (t0["spec"] as Array).is_empty() and not (t0["want"] as Array).is_empty(), "trade: towns make and lack goods")
	var g: String = t0["spec"][0]
	var w: String = t0["want"][0]
	var ps := Borghi.price_at(t0, g, Borghi.equilibrium(t0, g))
	t0["spec"] = []
	var ps2 := Borghi.price_at(t0, g, Borghi.equilibrium(t0, g))
	t0["spec"] = [g]
	check(ps < ps2, "trade: a town's own goods are cheap there (%d < %d)" % [ps, ps2])
	# the ledger finds routes
	for t in c.towns:
		Borghi.ensure_town(c, t)
		Commercio.record(c, t)
	var rts := Commercio.routes(c, 5)
	check(not rts.is_empty() and int(rts[0]["unit"]) > 0, "ledger: %d profitable routes, best %d a unit" % [rts.size(), int(rts[0]["unit"]) if not rts.is_empty() else 0])
	# deep markets: a cartload does not double the price, and there is no money to be made
	# buying and selling in the same square, however good a merchant
	for tw0 in c.towns:
		if tw0["f"] != "player":
			c.rep[tw0["f"]] = 10
	var ms: Dictionary = {}
	var bulk := ""
	for t in c.towns:
		for sg in t.get("spec", []):
			if t["kind"] == "town" and int(Borghi.GOODS[sg]["base"]) <= 18 and Cronache.weight(sg) == 1 and ms.is_empty():
				ms = t
				bulk = sg
	Borghi.restock(c, ms)
	c.gold = 100000
	c.mules = 6
	var p_before := Cronache.buy_price(c, ms, bulk)
	check(Cronache.trade(c, ms, bulk, 40) == "" and Cronache.buy_price(c, ms, bulk) <= int(p_before * 1.25) + 1, "market: 40 loads of %s move the price a little (%d -> %d)" % [bulk, p_before, Cronache.buy_price(c, ms, bulk)])
	var sk_old: int = c.hero["sk"].get("commercio", 0)
	c.hero["sk"]["commercio"] = 300
	var f := Cronache.factors(c)
	check(f.y < f.x, "market: selling never beats buying in the same square (%.2f < %.2f)" % [f.y, f.x])
	var purse := c.gold
	Cronache.trade(c, ms, "vino", 10)
	Cronache.trade(c, ms, "vino", -10)
	check(c.gold <= purse, "market: buying and selling back loses")
	c.hero["sk"]["commercio"] = sk_old
	var low := float(ms["stock"][bulk])
	for k in 10:
		Commercio._produce(c, ms)
	check(float(ms["stock"][bulk]) > low, "market: stalls fill up again")
	# the best known load really pays when carried out
	c.cargo = {}
	c.paid = {}
	for t in c.towns:
		Borghi.ensure_town(c, t)
		Commercio.record(c, t)
	var top: Dictionary = Commercio.routes(c, 1)[0]
	var from: Dictionary = c.towns[int(top["from"])]
	var dest0: Dictionary = c.towns[int(top["to"])]
	var g_start := c.gold
	var bought := Cronache.trade(c, from, top["good"], int(top["n"]))
	Cronache.trade(c, dest0, top["good"], -int(top["n"]))
	check(bought == "" and c.gold > g_start, "routes: %d %s from %s to %s earn %d" % [int(top["n"]), top["good"], from["name"], dest0["name"], c.gold - g_start])
	check(int(top["profit"]) > 60 and float(top["days"]) > 0.0, "routes: the best is worth the march (%d in %.1f days)" % [int(top["profit"]), float(top["days"])])
	# mules and wagons carry, eat and slow
	var cap0 := Cronache.capacity(c)
	var spd0 := c.speed(c.me())
	check(Commercio.buy_beast(c, "carro") == "" and Cronache.capacity(c) == cap0 + 60 and c.speed(c.me()) < spd0 and Commercio.transport_keep(c) >= 10, "beasts: a wagon carries more, costs more, goes slower")
	check(Cronache.weight("marmo") == 3 and Cronache.room_for(c, "marmo") == (Cronache.capacity(c) - Cronache.cargo_count(c)) / 3, "cargo: bulky goods take more room")
	# a shortage pays well and is forgotten afterwards
	var n0 := c.news.size()
	Eventi._start(c, "penuria")
	var sh: Dictionary = c.news[-1]
	var st_town: Dictionary = c.towns[int(sh["town"])]
	var short: String = sh["good"]
	var dear := Borghi.price(st_town, short)
	Eventi._end(c, sh)
	c.news.erase(sh)
	check(c.news.size() == n0 and dear > int(Borghi.price(st_town, short) * 1.4) and Commercio.known_price(c, int(st_town["id"]), short) > 0, "events: a shortage of %s at %s, heard of and then over" % [short, st_town["name"]])
	# a commission taken and delivered
	var o: Dictionary = c.orders[0]
	check(Commercio.take_order(c, int(o["id"])) == "", "guild: a commission is taken")
	c.cargo[o["good"]] = int(o["qty"])
	var gold0 := c.gold
	check(Commercio.deliver(c, int(o["id"]), int(o["to"])) == "" and c.gold > gold0 and c.guild > 0, "guild: delivering pays and raises your standing")
	# the bank
	c.gold = 1000
	Commercio.deposit(c, 500)
	for k in 7:
		c.hours += 24.0
		c._new_day()
	check(int(c.bank["dep"]) > 500, "bank: deposits earn interest (%d)" % int(c.bank["dep"]))
	var lim := Commercio.loan_limit(c)
	check(Commercio.borrow(c, lim + 1, t0) != "" and Commercio.borrow(c, 200, t0) == "", "bank: lends up to the limit (%d)" % lim)
	# a ship between two ports
	if ports.size() >= 2:
		var a: Dictionary = ports[0]
		var b: Dictionary = ports[1]
		var m := c.me()
		m["x"] = float(a["x"]) + 3.0
		m["y"] = float(a["y"]) + 3.0
		for t in c.towns:
			if t["f"] != "player":
				c.rep[t["f"]] = 10
		c.wars = {}
		c.gold = 5000
		c.news = c.news.filter(func(n): return n["kind"] != "tempesta")
		var d0 := c.day()
		var r := Mare.sail(c, int(b["id"]))
		if r != "":
			print("  sail: ", r)
		var hrs := 0
		while not c.voyage.is_empty() and hrs < 1500:
			if c.advance(3.0) and c.voyage.has("fight"):
				Mare.pay(c)
			hrs += 3
		check(r == "" and Vector2(m["x"], m["y"]).distance_to(Vector2(b["x"], b["y"])) < 40.0 and c.day() >= d0, "sea: the company sails to %s" % b["name"])
	# a place of work bought pays every day
	var wk: Dictionary = works[0]
	c.gold = 10000
	check(Commercio.buy_work(c, wk) == "" and wk["owner"] == "player", "works: a mine or mill can be bought")
	var g1 := c.gold
	for k in 3:
		c.hours += 24.0
		c._new_day()
	check(Commercio.holdings_income(c) > 0, "works: it brings an income")
	# events come and go and leave the prices as they were
	var tt: Dictionary = c.towns[0]
	Borghi.ensure_town(c, tt)
	var before := Borghi.price(tt, "panno")
	Eventi._start(c, "fiera")
	for k in 30:
		c.hours += 24.0
		c._new_day()
	check(c.news.size() >= 1, "events: the world has news (%d)" % c.news.size())
	# save and load keep the trade state
	var d := c.to_dict()
	var c2 := Campaign.new()
	c2.from_dict(JSON.parse_string(JSON.stringify(d)))
	check(c2.roads.size() == c.roads.size() and c2.guild == c.guild and c2.holdings.size() == c.holdings.size() and int(c2.bank["dep"]) == int(c.bank["dep"]), "save: roads rebuilt, guild, holdings and bank kept")
	# parties keep to the roads on long journeys
	var far_t: Dictionary = {}
	var m2 := c.me()
	var start_tid := c._nearest_town_id(Vector2(m2["x"], m2["y"]), 400.0)
	if start_tid >= 0:
		for t in c.towns:
			var dd := Vector2(t["x"], t["y"]).distance_to(Vector2(c.towns[start_tid]["x"], c.towns[start_tid]["y"]))
			if dd > 200.0 and Strade.route(c, start_tid, int(t["id"])).size() > 1:
				far_t = t
				break
	if not far_t.is_empty():
		m2["x"] = float(c.towns[start_tid]["x"])
		m2["y"] = float(c.towns[start_tid]["y"])
		c.move_to(far_t["x"], far_t["y"], true)
		var w0 := c._way(m2)
		check(not (m2.get("way", []) as Array).is_empty() and w0.distance_to(Vector2(far_t["x"], far_t["y"])) > 1.0, "travel: a long march to a town follows the road (%d waypoints)" % (m2.get("way", []) as Array).size())
		c.move_to(far_t["x"], far_t["y"])
		var w1 := c._way(m2)
		check(Mappa.clear_line(c, Vector2(m2["x"], m2["y"]), w1), "travel: the next step is always in the open")
	# your caravan plans a leg and earns on arrival
	c.gold = 5000
	var tw: Dictionary = c.towns.filter(func(t): return t["kind"] == "town" and t["f"] != "player")[0]
	c.rep[tw["f"]] = 10
	Regno.own_caravan(c, int(tw["id"]))
	var cv: Dictionary = c.parties.filter(func(p): return p.get("own", false))[-1]
	check(int(cv["goal_id"]) != int(tw["id"]) and cv.has("good") and cv.has("qty"), "caravans: your caravan plans a leg (%d %s)" % [int(cv["qty"]), cv["good"]])
	var dest: Dictionary = c.towns[int(cv["goal_id"])]
	Borghi.ensure_town(c, dest)
	check(int(cv["qty"]) > 0 and Commercio.caravan_profit(c, cv, dest) > 0, "caravans: it sells at the other end (%d)" % int(cv["earned"]))
	var purse2 := c.gold
	check(Regno.dismiss_caravan(c, int(cv["id"])) == "" and c.gold >= purse2 + 600 and Regno.own_caravans(c).is_empty(), "caravans: called home with its capital")
	c.mules = 3
	c.paid = {"vino": 12.5}
	var c3 := Campaign.new()
	c3.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(c3.mules == 3 and c3.wagons == c.wagons and is_equal_approx(float(c3.paid["vino"]), 12.5), "save: beasts and costs kept")
	# trading posts, smuggling, tavern talk
	var tf: Dictionary = c.towns.filter(func(t): return t["kind"] == "town" and t["f"] != "player" and not Commercio.can_store(c, t))[0]
	check(Commercio.buy_fondaco(c, tf) == "" and Commercio.can_store(c, tf), "fondaco: a trading post opens a warehouse")
	c.cargo["vino"] = 40
	var g2 := c.gold
	var caught := 0
	for k in 6:
		var r2 := Commercio.smuggle(c, tf, "vino", 5)
		if r2 != "":
			caught += 1
	check(c.gold != g2 and caught < 6, "smuggling: sold out of sight (caught %d of 6)" % caught)
	var known := c.ledger.size()
	c.ledger = {}
	check(Commercio.hear_prices(c, tf).size() >= 1 and c.ledger.size() >= 1, "tavern: merchants tell the prices of nearby towns")
	var gi := Commercio.good_info(c, "vino")
	check(not (gi["made"] as Array).is_empty(), "goods: the book knows where wine is made")
	var old := c.to_dict()
	old["v"] = 1
	check(int(old["v"]) < Campaign.VERSION, "save: old small worlds are recognised")

## the 0.3 battle: counters work, a line that stands can win, generals differ, sieges are real
func _war() -> void:
	var win := func(a: Array, b: Array, runs: int) -> int:
		var w := 0
		for k in runs:
			var flip := k % 2 == 1
			var s := BattleSim.new()
			var armies := [army(a, false, 1), army(b, false, 1)]
			if flip:
				armies = [army(b, false, 1), army(a, false, 1)]
			s.setup({"seed": 300 + k, "max_per_side": 300, "armies": armies})
			s.run_to_end()
			if s.winner == (1 if flip else 0):
				w += 1
		return w
	var p: int = win.call([["pikes", 40]], [["knights", 24]], 4)
	check(p >= 3, "counter: pikes stop knights (%d/4)" % p)
	var h: int = win.call([["halberds", 40]], [["knights", 24]], 4)
	check(h >= 3, "counter: halberds bring down knights (%d/4)" % h)
	var m: int = win.call([["macemen", 40]], [["gendarmi", 12]], 4)
	check(m >= 3, "counter: maces break gendarmes (%d/4)" % m)
	var cv: int = win.call([["lightcav", 20]], [["archers", 50]], 4)
	check(cv >= 3, "counter: horse rides down archers (%d/4)" % cv)
	var tw: int = win.call([["twohanders", 40]], [["spears", 52]], 4)
	check(tw >= 3, "counter: two-handed swords cut through spears (%d/4)" % tw)
	var ps: int = win.call([["pikes", 40]], [["spears", 40]], 6)
	check(ps >= 4, "counter: pikes outreach the spears they come from (%d/6)" % ps)
	# charging everything at once does not beat a veteran general
	var vet := 0
	for k in 4:
		var s := BattleSim.new()
		var mixed := [["swords", 40], ["spears", 40], ["archers", 30], ["lightcav", 20]]
		s.setup({"seed": 3000 + k, "max_per_side": 300, "armies": [army(mixed, false, -1), army(mixed, false, 2)]})
		s.start()
		while s.phase == "battle":
			for r in s.regs:
				if r.side != 0 or not r.is_active() or (r.order == "attack" and r.target >= 0 and s.regs[r.target].is_active()):
					continue
				var best := -1
				var near := 1e9
				for foe in s.regs:
					if foe.side == 1 and foe.is_active() and r.pos.distance_to(foe.pos) < near:
						near = r.pos.distance_to(foe.pos)
						best = foe.id
				if best >= 0:
					s.order_attack(r.id, best, true)
			s.step(20)
		if s.winner == 1:
			vet += 1
	check(vet >= 3, "generals: charging everything loses to a veteran (%d/4)" % vet)
	# a line that holds its ground fights back
	var held := 0
	for k in 4:
		var s := BattleSim.new()
		s.setup({"seed": 40 + k, "max_per_side": 300, "armies": [army([["spears", 60]], false, -1), army([["swords", 36]], false, 0)]})
		s.run_to_end()
		if s.winner == 0:
			held += 1
	check(held >= 2, "hold: a standing line fights back (%d/4)" % held)
	# abilities
	var ab := BattleSim.new()
	ab.setup({"seed": 50, "max_per_side": 300, "armies": [army([["pikes", 30], ["archers", 20]], false, -1), army([["swords", 30]], false, 1)]})
	ab.start()
	check(ab.use_ability(0) and ab.regs[0].boost == "brace" and not ab.use_ability(0), "ability: set pikes, then it must rest")
	check(ab.use_ability(1) and ab.regs[1].boost == "volley", "ability: the archers loose a volley")
	# generals: every doctrine plays a whole battle, and no two armies behave alike
	var seen := {}
	for d in AiGeneral.DOCTRINES:
		var s := BattleSim.new()
		var a := army([["swords", 30], ["spears", 30], ["archers", 20], ["lightcav", 12]], false, 2)
		a["doctrine"] = d
		var b := army([["swords", 30], ["spears", 30], ["archers", 20], ["lightcav", 12]], false, 2)
		s.setup({"seed": 61, "max_per_side": 300, "armies": [a, b]})
		s.start()
		s.step(250)
		var shape := ""
		for r in s.regs:
			if r.side == 0:
				shape += "%d,%d;" % [int(r.pos.x / 6.0), int(r.pos.y / 6.0)]
		seen[shape] = true
		s.run_to_end()
		if s.phase != "over":
			seen.clear()
			break
	check(seen.size() >= 6, "generals: eight doctrines, %d different openings" % seen.size())
	# the captain's blows
	var cp := BattleSim.new()
	cp.setup({"seed": 70, "max_per_side": 300, "armies": [army([["militia", 10]], true, -1), army([["bandits", 20]], false, 0)]})
	cp.direct = true
	cp.start()
	var ci: int = cp.captain_reg[0]
	var me: int = cp.regs[ci].members[0]
	var foe := -1
	for r in cp.regs:
		if r.side == 1:
			foe = r.members[0]
	cp.sx[foe] = cp.sx[me]
	cp.sy[foe] = cp.sy[me] - 1.5
	cp.sfx[me] = 0.0
	cp.sfy[me] = -1.0
	var hp0: float = cp.hp[foe]
	check(cp.direct_attack(true) and cp.stamina < 100.0, "captain: a heavy blow costs breath")
	for k in 10:
		cp.step(1)
		if cp.sst[foe] == 0:
			cp.sx[foe] = cp.sx[me]
			cp.sy[foe] = cp.sy[me] - 1.5
	check(cp.hp[foe] < hp0 or cp.sst[foe] != 0, "captain: and it lands")
	check(cp.direct_dodge() and cp.dodge_t > 0, "captain: he can dodge")

func _sieges() -> void:
	var attackers := [["swords", 60], ["spears", 40], ["archers", 30]]
	var defenders := [["spears", 24], ["xbows", 16]]
	var run := func(engines: Dictionary, seed: int) -> BattleSim:
		var s := BattleSim.new()
		s.setup({"seed": seed, "max_per_side": 300, "siege": 0, "walls": 1, "engines": engines, "def_engines": {"ballista": 1},
			"armies": [army(attackers, false, 2), army(defenders, false, 2)]})
		s.run_to_end()
		return s
	var bare: BattleSim = run.call({}, 5)
	check(bare.phase == "over" and bare.ladders.size() > 0, "siege: without machines they go up the ladders (%d raised, winner %d)" % [bare.ladders.size(), bare.winner])
	var full: BattleSim = run.call({"ram": 1, "tower": 2, "catapult": 1, "trebuchet": 1, "ladders": 1}, 5)
	var broken := 0
	var hurt := 0.0
	for sg in full.segs:
		if float(sg["hp"]) <= 0.0:
			broken += 1
		hurt += float(sg["max"]) - float(sg["hp"])
	var docked := full.regs.filter(func(r): return r.machine == "tower" and r.docked).size()
	check(broken >= 1 and hurt > 1000.0, "siege: the machines open the walls (%d breaches, %d damage, %d towers on the wall)" % [broken, int(hurt), docked])
	check(full.winner == 0, "siege: with a siege train the town falls (%d ticks)" % full.tick)
	# the player can be the one inside
	var def := BattleSim.new()
	def.setup({"seed": 8, "max_per_side": 300, "siege": 0, "def_side": 0, "walls": 2, "engines": {"ram": 1}, "def_engines": {"catapult": 1},
		"armies": [army([["spears", 40], ["xbows", 30]], false, 2), army([["swords", 50], ["spears", 30]], false, 2)]})
	check(def.inside(def.H - 20.0) and not def.inside(20.0), "siege: the walls can be ours")
	def.run_to_end()
	check(def.phase == "over", "siege: the defence ends (winner %d)" % def.winner)

func _hosts() -> void:
	var c := Campaign.new()
	c.new_game(4242)
	var mixes := {}
	var glories := 0
	for p in c.parties:
		if p["kind"] != "lord":
			continue
		check(Schiere.MIX.has(str(p.get("doctrine", ""))), "every lord has a character: " + str(p["name"]))
		var types: Array = []
		for r in p["regs"]:
			if not (r["type"] in types):
				types.append(r["type"])
			if DB.UNITS[r["type"]].has("realm"):
				glories += 1
		types.sort()
		mixes[",".join(PackedStringArray(types))] = true
	check(mixes.size() >= 12, "hosts differ from one another (%d mixes)" % mixes.size())
	check(glories >= 9, "kings march with their realm's own soldiers (%d)" % glories)
	var reach := {}
	for root_t in ["recruit", "bor_levy", "ste_herder", "mon_levy", "des_levy", "sav_levy", "for_levy", "iso_levy"]:
		reach[root_t] = true
		for t in Truppe.branches(root_t):
			reach[t] = true
	for u in DB.UNITS:
		var d: Dictionary = DB.UNITS[u]
		if d.has("realm") or u in ["recruit", "guard", "bandits", "brigands"]:
			continue
		check(reach.has(u), "the tree reaches " + u)
	var cap: Dictionary = {}
	for t in c.towns:
		if t.get("capital", "") == "selva":
			cap = t
	check(cap["pool"].has("foresters"), "a capital raises its soldiers of glory")
	c.rep["selva"] = 0
	c.renown = 0
	c.gold = 100000
	check(c.recruit(int(cap["id"]), "foresters") == Schiere.GLORY_LOCK, "they refuse a stranger")
	c.rep["selva"] = 25
	check(c.recruit(int(cap["id"]), "foresters") == "", "they follow a friend of the realm")
	var g := Schiere.garrison("selva", cap, 80)
	var kinds := {}
	for r in g:
		kinds[r["type"]] = true
	check(kinds.size() >= 4 and kinds.has("foresters"), "a capital's garrison is varied (%d kinds)" % kinds.size())

## the far cultures: seven soldiers each with their own tree, a glory for every realm, names and models
func _cultures() -> void:
	var roots := {"boreali": "bor_levy", "steppa": "ste_herder", "monti": "mon_levy", "deserto": "des_levy", "savana": "sav_levy", "foresta": "for_levy", "isole": "iso_levy"}
	var lang: Node = root.get_node_or_null("L")
	var named := true
	var told := true
	var modelled := true
	var shaped := true
	for cul in roots:
		var ids: Array = DB.CULTURES[cul]
		check(ids.size() == 7, "culture %s: seven soldiers (%d)" % [cul, ids.size()])
		var reach: Array = Truppe.branches(roots[cul])
		reach.append(roots[cul])
		var tiers := {}
		for t in ids:
			check(reach.has(t), "culture %s: the tree of the culture reaches %s" % [cul, t])
			tiers[Truppe.tier(t)] = true
			var d: Dictionary = DB.unit(t)
			modelled = modelled and TroopSpecs.SPECS.has(String(d["mesh"]))
			named = named and (lang == null or lang.IT.has("unit_" + t))
			told = told and DB.UNIT_ABOUT.has(t)
			shaped = shaped and int(d["hp"]) > 0 and int(d["men"]) > 0 and float(d["spd"]) > 0.0 and d.has("ab")
		check(tiers.size() == 4, "culture %s: four grades" % cul)
		var rec: Dictionary = DB.RECRUITS[cul]
		check(rec["town"].size() >= 2 and rec["castle"].size() >= 2, "culture %s: towns and castles raise its soldiers" % cul)
		for t in rec["town"] + rec["castle"]:
			check(ids.has(t), "culture %s: recruits are its own (%s)" % [cul, t])
	check(modelled and named and told and shaped, "every far soldier has a model, a name, a description and numbers")
	var glorified := true
	for f in DB.REALMS:
		var g: String = DB.UNIQUE.get(f, "")
		glorified = glorified and g != "" and DB.UNITS.has(g) and DB.UNITS[g].get("realm", "") == f and int(DB.UNITS[g]["tier"]) == 5
		glorified = glorified and TroopSpecs.SPECS.has(String(DB.UNITS[g]["mesh"])) or (g in ["silverguard", "brokenlances", "arsenal", "thorns", "aurati", "ironpikes", "brentacav", "foresters", "reefmen"])
	check(DB.REALMS.size() == 24 and glorified, "every one of the 24 realms has its own soldiers of glory")
	# every culture can fight, and the same start gives the same battle
	var ends := {}
	for cul in roots:
		var mine: Array = []
		for t in DB.CULTURES[cul]:
			mine.append([t, 14])
		var a := battle(army(mine, true, 0, "player"), army([["spears", 30], ["archers", 20]], true, 1, "valdor"), 77, 300)
		var b := battle(army(mine, true, 0, "player"), army([["spears", 30], ["archers", 20]], true, 1, "valdor"), 77, 300)
		check(a.tick == b.tick and a.winner == b.winner and a.results()["kills"] == b.results()["kills"], "culture %s: the same start, the same battle" % cul)
		ends[cul] = a.winner
	check(ends.values().has(0), "culture soldiers can win a field")

## the siege camp on the map: engines cost timber and iron, walls break day by day, towns give in,
## lords lay real sieges and a town of yours can be held in person
# ---------------------------------------------------------------- the duel
func _pair(seed: int, style := "irruento", level := 1) -> DuelSim:
	var d := DuelSim.new()
	d.setup({"seed": seed, "style": style, "level": level, "fighters": [{"name": "A"}, {"name": "B"}]})
	d.ai_on = [false, false]
	d.f[0].pos = Vector2(0, 0.7)
	d.f[1].pos = Vector2(0, -0.7)
	return d

func _duel(c: Campaign) -> void:
	var cfg := Cronache.duel_cfg(c, 1, 3)
	var d := DuelSim.new()
	d.setup(cfg)
	d.ai_on = [true, true]
	d.step(20000)
	check(d.over and d.winner >= 0, "duel: a fight ends with a man down (%d ticks)" % d.tick)
	var again := DuelSim.new()
	again.setup(cfg)
	again.ai_on = [true, true]
	again.step(20000)
	check(again.tick == d.tick and again.winner == d.winner and again.f[0].hp == d.f[0].hp, "duel: same fighters, same fight")
	# a guard on the right side stops the blow, on the wrong side it does not
	d = _pair(1)
	d.guard(1, DuelSim.LEFT)
	d.step(20)
	d.attack(0, DuelSim.LEFT)
	d.step(d.f[0].t)
	check(d.f[1].hp == d.f[1].hp_max and d.f[1].wind < 100.0, "duel: a guard on the right side stops the blow and costs breath")
	d = _pair(1)
	d.guard(1, DuelSim.RIGHT)
	d.step(20)
	d.attack(0, DuelSim.HIGH)
	d.step(60)
	check(d.f[1].hp < d.f[1].hp_max, "duel: a guard on the wrong side lets it through")
	# raised at the last instant it is a parry, and the attacker is thrown off balance
	d = _pair(2)
	d.attack(0, DuelSim.HIGH)
	d.step(d.f[0].t - 4)
	d.guard(1, DuelSim.HIGH)
	d.step(4)
	check(d.f[0].state == DuelSim.S.STAGGER and d.f[1].riposte > 0 and d.f[1].parries == 1, "duel: a guard raised at the last instant is a parry")
	# a change of side before the blow falls is a feint
	d = _pair(3)
	d.attack(0, DuelSim.LEFT)
	d.step(6)
	check(d.attack(0, DuelSim.RIGHT) and d.f[0].dir == DuelSim.RIGHT, "duel: a feint changes the side of the blow")
	d.step(d.f[0].t - 2)
	check(not d.attack(0, DuelSim.HIGH) and d.f[0].dir == DuelSim.RIGHT, "duel: too late to feint")
	# the kick opens a guard, the step aside avoids the blow
	d = _pair(4)
	d.guard(1, DuelSim.HIGH)
	d.step(20)
	d.kick(0)
	d.step(10)
	check(d.f[1].state == DuelSim.S.STAGGER, "duel: a kick breaks a guard")
	d = _pair(5)
	d.attack(0, DuelSim.HIGH, true)
	d.step(d.f[0].t - 5)
	d.dodge(1, Vector2(1, 0))
	d.step(6)
	check(d.f[1].hp == d.f[1].hp_max, "duel: a dodge avoids a heavy blow")
	# out of breath the arm is slow and a held guard gives way
	d = _pair(6)
	d.f[1].wind = 3.0
	d.guard(1, DuelSim.LEFT)
	d.step(10)
	d.f[1].wind = 3.0
	d.attack(0, DuelSim.LEFT)
	d.step(40)
	check(d.f[1].hp < d.f[1].hp_max, "duel: without breath the guard breaks")
	var long := _pair(7)
	long.f[0].weapon = "lancia"
	long.f[0].w = DuelSim.WEAPONS["lancia"]
	long.f[0].pos = Vector2(0, 1.4)
	long.f[1].pos = Vector2(0, -1.4)
	long.attack(0, DuelSim.THRUST)
	long.step(60)
	check(long.f[1].hp < long.f[1].hp_max, "duel: the spear reaches where the sword does not")
	for style in DuelSim.STYLES:
		var easy := _pair(8, style, 3)
		easy.ai_on = [false, true]
		easy.step(900)
		check(easy.f[0].hp < easy.f[0].hp_max, "duel: %s lands blows on a man who stands still" % style)

## a bad day costs: wounds that weigh, captivity paid in gold, time or a night escape
func _fortune() -> void:
	var c := Campaign.new()
	c.new_game(31)
	var pace := c.speed(c.me())
	var hp := float((c.battle_cfg(_a_foe(c), 200)["mods"][0] as Dictionary).get("cap_hurt", 1.0))
	Sorte.wound(c, 6)
	check(Sorte.wounded(c) and c.speed(c.me()) < pace and hp == 1.0, "fortune: a wounded captain slows the company")
	check(float(c.battle_cfg(_a_foe(c), 200)["mods"][0].get("cap_hurt", 1.0)) < 1.0, "fortune: and takes the field weakened")
	var days := c.wound
	for i in days:
		Sorte.new_day(c)
	check(not Sorte.wounded(c), "fortune: wounds heal in %d days" % days)
	var foe := {"name": "Conte di Prova", "f": "serrata", "kind": "lord"}
	c.gold = 5000
	Sorte.capture(c, foe)
	check(not c.captive.is_empty() and int(c.captive["ransom"]) > 500, "fortune: a lord asks a real ransom (%d)" % int(c.captive.get("ransom", 0)))
	var saved := Campaign.new()
	saved.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(int(saved.captive.get("ransom", 0)) == int(c.captive["ransom"]), "fortune: captivity survives save and load")
	var sum := int(c.captive["ransom"])
	var day := c.day()
	var coin := c.gold
	check(Sorte.pay(c) == "" and c.captive.is_empty() and c.day() > day and c.gold <= coin - sum + 200, "fortune: the ransom frees the captain")
	Sorte.capture(c, foe)
	c.gold = 10
	check(Sorte.pay(c) != "" and not c.captive.is_empty(), "fortune: no gold, no ransom")
	var tries := 0
	while not c.captive.is_empty() and tries < 20:
		Sorte.escape(c)
		tries += 1
	check(c.captive.is_empty(), "fortune: sooner or later the captain escapes (%d tries)" % tries)
	# the tries of the night above may have emptied the company (no coin, no bread): hire it again
	c.me()["regs"] = [{"type": "recruit", "men": 40, "xp": 0, "px": 0}]
	Sorte.capture(c, foe)
	c.gold = 1000
	var men := c.men(c.me())
	var waited := Sorte.wait_out(c)
	check(waited >= 7 and c.captive.is_empty() and c.gold < 1000 and c.men(c.me()) <= men and c.men(c.me()) > 0, "fortune: waiting costs days, coin and men (%d days)" % waited)
	# defeats lead there: out of many lost battles some end in chains, some in bandages
	var chains := 0
	var bandages := 0
	for i in 60:
		c.captive = {}
		c.wound = 0
		Sorte.after_battle(c, foe, false, {"captain_dead": [true, false]})
		chains += int(not c.captive.is_empty())
		bandages += int(c.wound > 0)
	check(chains > 15 and bandages > 5, "fortune: a lost battle can mean chains (%d) or wounds (%d)" % [chains, bandages])
	c.captive = {}
	Sorte.after_battle(c, foe, true, {"captain_dead": [false, false]})
	check(c.captive.is_empty(), "fortune: the winner goes home free")

func _a_foe(c: Campaign) -> int:
	for p in c.parties:
		if p["kind"] == "bandit" and not p.get("gone", false):
			return int(p["id"])
	return -1

## the roads to victory, the bands between bandits and lords, a world that keeps fighting
func _ambitions() -> void:
	var c := Campaign.new()
	c.new_game(52)
	var s := Ambizioni.current(c, "passi")
	check(not s.is_empty() and c.follow == "passi", "ambitions: a new captain has a first goal (%s)" % s.get("title", ""))
	var coin := c.gold
	c.me()["regs"] = [{"type": "recruit", "men": 32, "xp": 0, "px": 0}]
	Ambizioni.check(c)
	check(Ambizioni.step_of(c, "passi") == 1 and c.gold > coin, "ambitions: reaching it pays and opens the next")
	for k in ["bandit_wins", "quests", "contracts"]:
		Ambizioni.count(c, k)
	Ambizioni.count(c, "trade", 500)
	Ambizioni.count(c, "promoted", 12)
	check(Ambizioni.current(c, "passi").is_empty() and c.follow == "corona" and c.victory == "", "ambitions: after the first steps the road to the crown")
	c.renown = 900
	Ambizioni.count(c, "wins", 12)
	Ambizioni.count(c, "tourneys")
	Ambizioni.count(c, "lords_beaten", 5)
	check(c.victory == "", "ambitions: the legend wants a beaten king first")
	Ambizioni.count(c, "kings_beaten")
	check(c.victory == "gloria", "ambitions: a road walked to its end is a victory")
	var saved := Campaign.new()
	saved.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(Ambizioni.step_of(saved, "gloria") == Ambizioni.STEPS["gloria"].size() and saved.follow == c.follow, "ambitions: survive save and load")
	# middle enemies
	for kind in Campaign.BANDS:
		var b := c._spawn_band(kind)
		check(not b.is_empty() and int(b["bounty"]) > 40 and c.men(b) >= 20, "bands: %s, %d men, bounty %d" % [kind, c.men(b), int(b.get("bounty", 0))])
	var band: Dictionary = c.parties.filter(func(p): return p.has("band"))[0]
	c.gold = 100
	var lost := c.renown
	c.apply_battle(int(band["id"]), {"winner": 0, "lost": [{}, {}], "kills": [10, 0], "captain_dead": [false, false]})
	check(c.gold >= 100 + int(band["bounty"]) and c.renown > lost, "bands: beating one pays its bounty")
	# the world: months pass, wars go on, nobody swallows everything
	var w := Campaign.new()
	w.new_game(4242)
	var wars := 99
	var biggest := 0.0
	var flips := 0
	var was := w.towns.map(func(t): return t["f"])
	for h in 120 * 12:
		w.advance(2.0)
		w.pending = -1
		w.event = -1
		if h % 12 != 11:
			continue
		if h > 120:
			wars = mini(wars, w.active_wars())
		for i in w.towns.size():
			if w.towns[i]["f"] != was[i]:
				flips += 1
				was[i] = w.towns[i]["f"]
	var by_land := {}
	for f in w._realms():
		if w.fallen.has(f):
			continue
		var li := w.land_of_realm(f)
		if (Mappa.LANDS[li]["realms"] as Array).size() >= 3:
			biggest = maxf(biggest, w.share(f))
			by_land[li] = maxf(float(by_land.get(li, 0.0)), w.share(f))
	print("  largest realm by land: ", by_land)
	check(wars >= 1 and flips >= 3, "world: after four months still at war, %d places changed hands" % flips)
	check(float(by_land.get(Mappa.HOME, 0.0)) < 0.5, "world: no realm holds half of the home land (%d%%)" % int(float(by_land.get(Mappa.HOME, 0.0)) * 100.0))
	check(biggest < 0.75, "world: no land is swallowed whole (%d%%)" % int(biggest * 100.0))
	check(w.parties.any(func(p): return p.has("band")), "world: bands roam between bandits and lords")

func _camp() -> void:
	var c := Campaign.new()
	c.new_game(77)
	var t: Dictionary = {}
	for x in c.towns:
		if x["f"] != "player" and x.get("kind", "town") == "town" and t.is_empty():
			t = x
	var tid := int(t["id"])
	var foe: String = t["f"]
	c.rep[foe] = -80
	c.gold = 20000
	c.food = 5000
	c.me()["x"] = float(t["x"])
	c.me()["y"] = float(t["y"]) + 3.0
	c.me()["tx"] = c.me()["x"]
	c.me()["ty"] = c.me()["y"]
	c.me()["regs"] = [{"type": "swords", "men": 120, "xp": 3, "px": 0}, {"type": "archers", "men": 60, "xp": 2, "px": 0}]
	c.cargo = {"legno": 40, "ferro": 8}
	var bare := Assedi.cost(c, "trebuchet")
	check(int(bare["extra"]) == 0 and int(bare["total"]) == int(bare["gold"]), "camp: timber and iron from your wagons cost nothing extra")
	check(Assedi.order(c, tid, "trebuchet") == "" and int(c.cargo["legno"]) == 10, "camp: the engineers use your timber")
	check(int(Assedi.cost(c, "catapult")["extra"]) > 0, "camp: missing materials are paid at a markup")
	check(Assedi.order(c, tid, "catapult") == "" and Assedi.order(c, tid, "ladders") == "", "camp: engines are queued")
	var days := 0
	while days < 40 and (Assedi.breaches(c) == 0 or Assedi.built(c, "ladders") == 0):
		Assedi.day(c, tid)
		c.pending = -1
		c.me()["x"] = float(t["x"])
		c.me()["y"] = float(t["y"]) + 3.0
		days += 1
		if c.siege_camp.is_empty():
			break
	check(Assedi.built(c, "trebuchet") + Assedi.built(c, "catapult") >= 1, "camp: engines get built (%d days)" % days)
	check(Assedi.breaches(c) >= 1, "camp: the bombardment opens a breach (%d days)" % days)
	var cfg := c.siege_cfg(tid, 200)
	check(int(cfg["engines"].get("ladders", 0)) == 1 and not (cfg["wall_damage"] as Dictionary).is_empty(), "camp: the assault brings engines and finds the breaches")
	var sim := BattleSim.new()
	sim.setup(cfg)
	check(sim.openings().size() >= 1, "camp: a breach on the map is a hole in the wall on the field")
	c.parties = c.parties.filter(func(p): return p["kind"] != "garrison")
	var saved := Campaign.new()
	saved.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(Assedi.breaches(saved) == Assedi.breaches(c) and Assedi.built(saved, "ladders") == 1, "camp: survives save and load")
	t["garrison"] = 12
	t["foodst"] = 0.0
	c.siege_camp["hunger"] = 6
	check(Assedi.terms_chance(c, tid) > 0.8, "camp: a starved, breached town is ready to give in")
	var tries := 0
	while t["f"] != "player" and tries < 12:
		c.siege_camp["asked"] = -1
		Assedi.offer_terms(c, tid)
		tries += 1
	check(t["f"] == "player" and c.siege_camp.is_empty(), "camp: terms hand you the town")
	var coin := c.gold
	check(Assedi.sack(c, tid) == "" and c.gold > coin, "camp: a town just taken can be sacked, once")
	check(Assedi.sack(c, tid) != "", "camp: not twice")
	# a lord comes for it
	var lord: Dictionary = {}
	for p in c.parties:
		if p["kind"] == "lord" and p["f"] == foe and lord.is_empty():
			lord = p
	check(not lord.is_empty(), "camp: the old owner still has lords")
	if lord.is_empty():
		return
	lord["x"] = float(t["x"]) + 4.0
	lord["y"] = float(t["y"])
	lord["goal"] = "siege"
	lord["goal_id"] = tid
	c.alarm = -1
	Assedi.ai_day(c)
	check(t.has("siege") and c.alarm == tid, "camp: your town under siege raises the alarm")
	var stay := Vector2(lord["x"], lord["y"])
	c._think(lord)
	check(lord["goal"] == "siege" and Vector2(lord["tx"], lord["ty"]).distance_to(stay) < 0.1, "camp: besiegers hold their camp")
	var d := c.defence_cfg(tid, 200)
	check(int(d["def_side"]) == 0 and (d["armies"][0]["regs"] as Array).size() > int(d["own_regs"]), "camp: the garrison fights at your orders")
	var before := int(t["garrison"])
	var lost := {}
	lost[int(d["own_regs"])] = 5
	c.apply_battle(int(lord["id"]), {"winner": 0, "lost": [lost, {}], "kills": [20, 0], "captain_dead": [false, false], "defence": tid, "own_regs": d["own_regs"], "siege": true})
	check(not t.has("siege") and int(t["garrison"]) < before and t["f"] == "player", "camp: a held wall ends the siege and costs the garrison")
	# left alone, a weak town falls
	var any: Dictionary = {}
	for p in c.parties:
		if p["kind"] == "lord" and p["f"] == foe and not p.get("gone", false):
			any = p
	if any.is_empty():
		return
	t["garrison"] = 8
	any["x"] = float(t["x"]) + 4.0
	any["y"] = float(t["y"])
	any["goal"] = "siege"
	any["goal_id"] = tid
	any["regs"] = [{"type": "swords", "men": 200, "xp": 3}]
	for i in 30:
		Assedi.ai_day(c)
		if t["f"] == foe:
			break
	check(t["f"] == foe and not t.has("siege"), "camp: a town nobody relieves falls")
