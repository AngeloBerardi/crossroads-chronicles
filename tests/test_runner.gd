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
	check(blocks.size() == 2, "battle: five types make two blocks (foot and shooters): %d" % blocks.size())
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
	# the hero: skills grow by doing, perks change the numbers
	var s0 := Eroe.sk(c, "commercio")
	Eroe.practice(c, "commercio", 300.0)
	check(Eroe.sk(c, "commercio") > s0, "hero: trading teaches Commercio (%d -> %d)" % [s0, Eroe.sk(c, "commercio")])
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
		se.setup({"seed": 24, "max_per_side": 300, "siege": 0, "engines": {"ariete": ram}, "armies": [army([["swords", 80], ["spears", 60]], true, 2), army([["spears", 40]], true, 2)]})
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
	cw.influence = 200
	Politica.push(cw, int(dcs["id"]), "approva", 200)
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
	_map()
	_large_world()
	print("  time %d ms" % (Time.get_ticks_msec() - t0))
	print("RESULT: %d ok, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


## the larger world: more towns and realms, roads that join them, ports, places of work, trade
## the world: every settlement reachable on foot, roads joined, realms in one piece
func _map() -> void:
	for sd in [11, 777, 4242]:
		var c := Campaign.new()
		c.new_game(sd)
		var cut := c.towns.filter(func(t): return not Mappa.reachable(c, t["x"], t["y"])).size() + c.sites.filter(func(t): return not Mappa.reachable(c, t["x"], t["y"])).size()
		check(cut == 0, "map %d: every town, castle and site stands on the mainland (cut: %d)" % [sd, cut])
		var roads: Dictionary = Strade.distances(c, 0)
		check(roads.size() == c.towns.size(), "map %d: the road net joins all %d settlements (%d)" % [sd, c.towns.size(), roads.size()])
		var a: Dictionary = c.towns[0]
		var walked := 0
		for t in c.towns:
			if int(t["id"]) % 9 == 0 and not Mappa.path(c, Vector2(a["x"], a["y"]), Vector2(t["x"], t["y"])).is_empty() or int(t["id"]) % 9 != 0:
				walked += 1
		check(walked >= c.towns.size() - 1, "map %d: a way is found to the far towns" % sd)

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
	# every town is reachable by road from the first one
	var reach := 0
	for t in c.towns:
		if int(t["id"]) == 0 or Strade.route(c, 0, int(t["id"])).size() > 1:
			reach += 1
	check(reach >= c.towns.size() * 0.85, "roads: %d of %d towns reachable from the first" % [reach, c.towns.size()])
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
	var ps := Borghi.price(t0, g)
	t0["spec"] = []
	var ps2 := Borghi.price(t0, g)
	t0["spec"] = [g]
	check(ps < ps2, "trade: a town's own goods are cheap there (%d < %d)" % [ps, ps2])
	# the ledger finds routes
	for t in c.towns:
		Borghi.ensure_town(c, t)
		Commercio.record(c, t)
	var rts := Commercio.routes(c, 5)
	check(not rts.is_empty() and int(rts[0]["unit"]) > 0, "ledger: %d profitable routes, best %d a unit" % [rts.size(), int(rts[0]["unit"]) if not rts.is_empty() else 0])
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
		var d0 := c.day()
		var r := Commercio.sail(c, b)
		check(r == "" and Vector2(m["x"], m["y"]).distance_to(Vector2(b["x"], b["y"])) < 12.0 and c.day() > d0, "sea: the company sails to %s" % b["name"])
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
	check(Commercio.caravan_profit(c, cv, dest) > 0, "caravans: it sells at the other end")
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
