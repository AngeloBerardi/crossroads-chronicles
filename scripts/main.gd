extends Control
## Root: holds the current screen. Screens are plain Controls built in code.

func _ready() -> void:
	Game.main = self
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang=") and L.NAMES.has(a.substr(7)):
			Settings.lang = a.substr(7)
		if a.begins_with("--audit="):
			var au: Node = load("res://scripts/tools/pseudo_audit.gd").new()
			au.out = a.substr(8)
			add_child(au)
	Game.goto("menu")
	if "--smoke" in OS.get_cmdline_user_args():
		smoke()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots(a.substr(8))
		if a.begins_with("--beauty="):
			var bt: Node = load("res://scripts/tools/beauty.gd").new()
			bt.out = a.substr(9)
			add_child(bt)
		if a.begins_with("--portraits="):
			var pt: Control = load("res://scripts/tools/look_portraits.gd").new()
			pt.out = a.substr(12)
			for ch in get_children():
				ch.queue_free()
			add_child(pt)
		if a.begins_with("--ui="):
			var lu: Node = load("res://scripts/tools/look_ui.gd").new()
			lu.out = a.substr(5)
			add_child(lu)
		if a.begins_with("--siege="):
			var ls: Node = load("res://scripts/tools/look_siege.gd").new()
			ls.out = a.substr(8)
			add_child(ls)
		if a.begins_with("--duel="):
			var ld: Node = load("res://scripts/tools/look_duel.gd").new()
			ld.dir = a.substr(7)
			add_child(ld)
		if a.begins_with("--lessons="):
			var le: Node = load("res://scripts/tools/look_lessons.gd").new()
			le.out = a.substr(10)
			add_child(le)
		if a.begins_with("--world="):
			var lw: Node = load("res://scripts/tools/look_world.gd").new()
			lw.out = a.substr(8)
			add_child(lw)
		if a.begins_with("--hud="):
			var lh: Node = load("res://scripts/tools/look_hud.gd").new()
			lh.out = a.substr(6)
			add_child(lh)
		if a.begins_with("--units="):
			var u: Node3D = load("res://scripts/tools/look_units.gd").new()
			u.out = a.substr(8)
			for ch in get_children():
				ch.queue_free()
			add_child(u)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if Game.screen and Game.screen.has_method("back"):
			Game.screen.back()
		else:
			Game.goto("menu")

func _key(k: int, down: bool) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = k as Key
	e.pressed = down
	return e

## a menu rebuilt after an action (a purchase) must open on the page it was on
func _pager_check(w: Node) -> void:
	var tree := get_tree()
	var host := Control.new()
	host.size = Vector2(420, 300)
	add_child(host)
	var make := func(n: int, k: String) -> Pager:
		var sc := Pager.new()
		sc.key = k
		sc.size = host.size
		host.add_child(sc)
		var v := UI.vbox(8)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for i in n:
			v.add_child(UI.button("riga %d" % i, func(): pass, 0, 50))
		sc.add_child(v)
		return sc
	var a: Pager = make.call(24, "smoke:menu")
	await tree.create_timer(0.3).timeout
	var pages := a._breaks.size()
	a.turn(1)
	a.turn(1)
	var was := a.page
	var b: Pager = make.call(24, "smoke:menu")         # rebuilt in the same frame, like after a purchase
	var other: Pager = make.call(24, "smoke:other")
	a.queue_free()
	await tree.create_timer(0.3).timeout
	var kept := b.page
	var fresh := other.page
	var shorter: Pager = make.call(3, "smoke:menu")      # the list got short: the last page that exists
	b.queue_free()
	await tree.create_timer(0.3).timeout
	var clamped := shorter.page
	shorter.queue_free()
	await tree.create_timer(0.2).timeout
	var later: Pager = make.call(24, "smoke:menu")       # closed and opened again: first page
	await tree.create_timer(0.3).timeout
	var reopened := later.page
	other.queue_free()
	later.queue_free()
	host.queue_free()
	var ok := pages >= 3 and was == 2 and kept == 2 and fresh == 0 and clamped == 0 and reopened == 0
	print("smoke: pager pages ", pages, " turned ", was, " rebuilt ", kept, " other ", fresh, " shorter ", clamped, " reopened ", reopened)
	if not ok:
		print("smoke: FAIL pager keeps the page")
	# the real market: second page, then a purchase rebuilds it
	TradeUI.show_all = true           # every good: a long list
	w._open_town(0, "mercato")
	await tree.create_timer(0.4).timeout
	var pg := _first_pager(w.modal)
	print("smoke: market pager ", pg != null, " pages ", pg._breaks.size() if pg != null else 0, " key ", pg.key if pg != null else "")
	if pg != null and pg._breaks.size() > 1:
		pg.turn(1)
		var mid := pg.page
		w._open_town(0, "mercato")
		await tree.create_timer(0.4).timeout
		var after := _first_pager(w.modal)
		print("smoke: market page ", mid, " after rebuild ", after.page if after != null else -1)
		if after == null or after.page != mid:
			print("smoke: FAIL market page lost")
	TradeUI.show_all = false
	w._close()

func _first_pager(n: Node) -> Pager:
	if n == null or n.is_queued_for_deletion():
		return null
	if n is Pager:
		return n
	for ch in n.get_children():
		var f := _first_pager(ch)
		if f != null:
			return f
	return null

## `godot --headless --path . -- --smoke`: walks through every screen (used by CI)
func smoke() -> void:
	var tree := get_tree()
	print("smoke: quick")
	Game.goto("quick")
	await tree.create_timer(0.3).timeout
	Game.screen._go()
	await tree.create_timer(0.3).timeout
	print("smoke: battle deploy")
	var b = Game.screen
	b._on_card(-1)
	b._form("quadrato")
	b._start()
	b._toggle_fan()
	for cat in ["muovi", "fronte", "schiera", "tiro"]:
		b.order_cat = cat
		b._fill_orders()
	b._form("cuneo")
	b._o_step(10.0)
	b._o_face_enemy()
	b._o_follow()
	b._o_ai(true)
	b.speed = 4.0
	await tree.create_timer(3.0).timeout
	b._on_card(-1)
	b.cmd_bar.refresh()
	for id in b.sel:
		b.sim.use_ability(id)
	b._set_direct(true)
	b.joy_vec = Vector2(0, -1)
	b.sim.direct_attack(false)
	b.sim.direct_block(true)
	await tree.create_timer(1.0).timeout
	b.sim.direct_dodge()
	b.sim.direct_attack(true)
	await tree.create_timer(0.6).timeout
	b._set_direct(false)
	print("smoke: battle ticks ", b.sim.tick)
	b._show_end()
	Game.battle_finished(b.sim.results())
	await tree.create_timer(0.3).timeout
	print("smoke: climates")
	for clima in range(1, 8):
		var mine2 := {"regs": [{"type": "swords", "men": 20, "xp": 1}, {"type": "archers", "men": 20, "xp": 1}], "captain": true, "faction": "player", "ai": -1}
		var theirs2 := {"regs": [{"type": "spears", "men": 20, "xp": 1}], "captain": true, "faction": "valdor", "ai": 1}
		Game.start_battle({"biome": "snow" if clima in [Mappa.BOREALE, Mappa.TUNDRA] else "green", "clima": clima, "seed": 20 + clima, "armies": [mine2, theirs2]}, "quick")
		await tree.create_timer(0.3).timeout
		var cb = Game.screen
		cb._start()
		await tree.create_timer(0.4).timeout
		print("smoke: clima ", clima, " woods ", cb.sim.terrain.forest.count(1))
	print("smoke: troop models")
	var bad_models := 0
	for k in TroopSpecs.SPECS.keys():
		for pose in [false, true]:
			for lvl in 3:
				Figures.level = lvl
				var mm: ArrayMesh = Figures.soldier(k, pose)
				if mm.get_surface_count() == 0 or (mm.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() < 50:
					bad_models += 1
					print("smoke: EMPTY model ", k, " ", pose, " ", lvl)
	Figures.level = 0
	print("smoke: models ", TroopSpecs.SPECS.size(), " bad ", bad_models)
	print("smoke: cultures")
	for cul in ["boreali", "steppa", "monti", "deserto", "savana", "foresta", "isole"]:
		var regs: Array = []
		for t in DB.CULTURES[cul]:
			regs.append({"type": t, "men": 16, "xp": 1})
		var mine3 := {"regs": regs, "captain": true, "faction": "player", "ai": -1}
		var theirs3 := {"regs": [{"type": "spears", "men": 20, "xp": 1}, {"type": "archers", "men": 16, "xp": 1}], "captain": true, "faction": "valdor", "ai": 1}
		Game.start_battle({"biome": "green", "clima": Mappa.BOREALE, "seed": 40, "armies": [mine3, theirs3]}, "quick")
		await tree.create_timer(0.3).timeout
		var kb = Game.screen
		kb._start()
		await tree.create_timer(0.5).timeout
		print("smoke: culture ", cul, " regiments ", kb.sim.regs.size(), " tick ", kb.sim.tick)
	print("smoke: sieges")
	for def_side in [1, 0]:
		var mine := {"regs": [{"type": "swords", "men": 30, "xp": 1}, {"type": "archers", "men": 30, "xp": 1}], "captain": true, "faction": "player", "ai": -1}
		var theirs := {"regs": [{"type": "spears", "men": 30, "xp": 1}], "captain": true, "faction": "valdor", "ai": 1, "doctrine": "muro"}
		Game.start_battle({"biome": "green", "seed": 9, "siege": 1, "walls": 2, "def_side": def_side,
			"engines": {"ladders": 1, "ram": 1, "tower": 1, "catapult": 1, "trebuchet": 1, "ballista": 1},
			"def_engines": {"ballista": 1, "catapult": 1, "oil": 2}, "armies": [mine, theirs]}, "quick")
		await tree.create_timer(0.3).timeout
		var s = Game.screen
		s._start()
		s.sel = s.sim.regs.filter(func(r): return r.side == 0 and not r.captain).map(func(r): return r.id)
		s.speed = 4.0
		await tree.create_timer(1.0).timeout
		s.cmd_bar.refresh()
		s._tap(s._wall_screen(s.sim.gate_i + 2))
		s.sim.open_gate(true)
		s.sim.pour_oil()
		await tree.create_timer(2.0).timeout
		s._set_direct(true)
		await tree.create_timer(0.5).timeout
		print("smoke: siege ticks ", s.sim.tick, " gate ", int(s.sim.gate_hp))
	print("smoke: captain")
	Game.goto("newgame")
	await tree.create_timer(0.5).timeout
	var ed: LookEditor = Game.screen.editor
	for t in ["viso", "capelli", "abiti", "stemma", "destriero", "storia"]:
		ed.tab = t
		ed._rebuild()
		await tree.process_frame
	ed._random()
	ed._set_part("f", 1)
	await tree.process_frame
	print("smoke: campaign")
	Game.new_campaign({"name": "Lucrezia", "look": ed.look})
	await tree.create_timer(0.5).timeout
	var w = Game.screen
	var c: Campaign = Game.campaign
	w.open_book("personaggio")
	w.modal.edit_look()
	await tree.create_timer(0.3).timeout
	w.relook()
	w.close_book()
	await _pager_check(w)
	for tab in ["reclute", "mercato", "bottega", "condotta"]:
		w._open_town(0, tab)
	c.towns[0]["tourney"] = c.day() + 5
	w._open_town(0, "torneo")
	for st in c.sites:
		w._open_site(int(st["id"]))
	w._on_road_event(0)
	Cronache.choose(c, 0, 0)
	c.event = -1
	for tab in ["reparti", "capitano", "compagni"]:
		w._company(tab)
	w._chronicle("cronaca")
	w._chronicle("regni")
	for p in c.parties:
		if p["kind"] in ["lord", "caravan", "bandit", "villagers"]:
			w._talk(int(p["id"]))
			for o in Mondo.talk_options(c, p):
				if o[0] in ["notizie", "lavoro", "commercia"]:
					print("smoke: talk ", p["kind"], " ", Mondo.talk(c, p, o[0]).get("say", "").substr(0, 30))
	c.prisoners = {"bandits": 20}
	w._open_town(0, "prigionieri")
	w._open_town(0, "incarichi")
	w._chronicle("incarichi")
	w._chronicle("signori")
	c.me()["regs"][0]["xp"] = 3
	w._company("reparti")
	c.towns[0]["f"] = "player"
	c.renown = 600
	Regno.new_feast(c)
	c.feast["town"] = 0
	w._open_town(0, "feudo")
	w._open_town(0, "festa")
	Regno.attend(c)
	Regno.woo(c)
	c.gold += 6000
	c.cargo["vino"] = 6
	Commercio.buy_beast(c, "mulo")
	Commercio.buy_beast(c, "carro")
	Regno.own_caravan(c, 0, 1500, 2)
	for m in TradeUI.MARKET_TABS:
		TradeUI.sub = m[0]
		w._open_town(0, "mercato")
		await get_tree().process_frame
	TradeUI.sub = "compra"
	for p in Regno.own_caravans(c):
		Regno.dismiss_caravan(c, int(p["id"]))
	Regno.own_caravan(c, 0)
	if not c.companions.is_empty():
		Regno.send_band(c, c.companions[0])
	w._company("compagni")
	w._chronicle("regni")
	Regno.add_crime(c, c.towns[1]["f"], 60)
	w._open_town(1)
	for k in 15:
		c.advance(2.0)
		c.event = -1
		c.pending = -1
	print("smoke: lordship")
	w._close()
	print("smoke: book")
	c.gold += 5000
	c.influence += 300
	Eroe.practice(c, "comando", 400.0)
	Armeria.add(c, "spada_lunga")
	Armeria.add(c, "arco_lungo")
	Armeria.add(c, "frecce")
	Armeria.equip(c, "arco_lungo")
	Armeria.equip(c, "frecce")
	c.vassal_of = c.towns[2]["f"]
	for tab in ["personaggio", "inventario", "truppe", "missioni", "mercante", "clan", "regno", "enciclopedia"]:
		w.open_book(tab)
		await tree.process_frame
	for sb in ["politiche", "esercito", "regni"]:
		w.open_book("regno", sb)
		await tree.process_frame
	for sb in ["signori", "truppe", "oggetti"]:
		w.open_book("enciclopedia", sb)
		await tree.process_frame
	for sb in ["bottega", "salmerie", "fucina"]:
		w.open_book("inventario", sb, 0)
		await tree.process_frame
	Politica.propose(c, "mercato")
	var cands := Politica.army_candidates(c)
	if not cands.is_empty():
		Politica.call_lord(c, int(cands[0]["id"]))
	for k in 4:
		c.advance(6.0)
		c.event = -1
		c.pending = -1
	c.vassal_of = ""
	w.close_book()
	for tab in ["menu", "taverna", "rocca", "torneo"]:
		w._open_town(2, tab)
	print("smoke: people")
	w._open_town(2, "notabili")
	var nid := -1
	for n in c.notables:
		if n["home"] == "t2":
			nid = int(n["id"])
	if nid >= 0:
		c.notables[nid]["rel"] = 50
		Borghi.recruit(c, nid, 0)
		c.notables[nid]["issue"] = Borghi._new_issue(c, c.notables[nid])
		Borghi.take_issue(c, nid)
		w._open_town(2, "notabili")
	w._open_town(2, "signori")
	w._open_town(2, "bottega")
	print("smoke: trade")
	var tt := c.towns.filter(func(t): return t["kind"] == "town")
	for t in tt:
		Borghi.ensure_town(c, t)
		Commercio.record(c, t)
	var port_t := Strade.ports(c)
	var bank_t := Commercio.banks(c)
	for tab in ["mercato", "gilda"]:
		w._open_town(int(tt[0]["id"]), tab)
	if not c.orders.is_empty():
		Commercio.take_order(c, int(c.orders[0]["id"]))
		w._open_town(int(c.orders[0]["town"]), "gilda")
	if not bank_t.is_empty():
		Commercio.deposit(c, 100)
		w._open_town(int(bank_t[0]["id"]), "banco")
	if not port_t.is_empty():
		var pm := c.me()
		pm["x"] = float(port_t[0]["x"]) + 3.0
		pm["y"] = float(port_t[0]["y"]) + 3.0
		w._open_town(int(port_t[0]["id"]), "porto")
	c.towns[int(tt[1]["id"])]["f"] = "player"
	c.cargo["vino"] = 12
	Commercio.store(c, tt[1], "vino", 5)
	w._open_town(int(tt[1]["id"]), "magazzino")
	w._open_town(int(tt[0]["id"]), "menu")
	for st in c.sites:
		if Commercio.is_work(st):
			Commercio.buy_work(c, st)
			w._open_site(int(st["id"]))
			break
	Eventi._start(c, "fiera")
	Eventi._start(c, "tempesta")
	Commercio.buy_fondaco(c, tt[2])
	Commercio.smuggle(c, tt[0], "vino", 2)
	Commercio.hear_prices(c, tt[0])
	Regno.own_caravan(c, int(tt[0]["id"]))
	w._open_town(int(tt[0]["id"]), "taverna")
	for sb in ["rotte", "prezzi", "merci", "commesse", "banco", "possedimenti", "notizie"]:
		w.open_book("mercante", sb)
		await tree.process_frame
	w.close_book()
	w.open_atlas()
	await tree.process_frame
	await tree.process_frame
	for ch in w.get_children():
		if ch is Atlas:
			ch.set_globe(true)
			await tree.process_frame
			ch._tap(Vector2(640, 390))
			ch._zoom_at(Vector2(400, 300), 0.01)
			ch._zoom_at(Vector2(400, 300), 0.5)
			await tree.process_frame
			ch.set_globe(false)
			ch._tap(Vector2(400, 300))
			ch.queue_free()
	print("smoke: sea")
	if not port_t.is_empty():
		var pid := int(port_t[0]["id"])
		c.gold += 20000
		c.news = c.news.filter(func(n): return n["kind"] != "tempesta")
		for tab in ["nave", "carte", "passaggio"]:
			TradeUI.port_tab = tab
			w._open_town(pid, "porto")
			await tree.process_frame
		TradeUI.port_tab = "nave"
		Mare.buy(c, "caracca")
		w._open_town(pid, "porto")
		Mare.buy_chart(c, 1)
		TradeUI.port_tab = "passaggio"
		w._open_town(pid, "porto")
		w._close()
		var far_ports := Strade.ports(c).filter(func(p): return int(p.get("land", 0)) != int(port_t[0].get("land", 0)))
		if not far_ports.is_empty():
			w._offer_passage(Vector2(far_ports[0]["x"], far_ports[0]["y"]), int(far_ports[0]["land"]))
			w._close()
			var why := Mare.sail_own(c, Vector2(far_ports[0]["x"], far_ports[0]["y"]))
			print("smoke: sail '%s'" % why)
			if why == "":
				w.set_sail()
				for k in 20:
					await tree.process_frame
				c.voyage["fight"] = {"strength": 1.0}
				w._on_sea_event("pirati")
				await tree.process_frame
				w._close()
				Mare.pay(c)
				c.voyage.erase("fight")
				w.open_atlas()
				await tree.process_frame
				for ch in w.get_children():
					if ch is Atlas:
						ch.queue_free()
				var guard := 0
				while not c.voyage.is_empty() and guard < 600:
					c.advance(2.0)
					c.voyage.erase("fight")
					c.pending = -1
					c.event = -1
					guard += 1
				print("smoke: landed on %s" % Mappa.LANDS[c.home_land()]["id"])
				w.pivot = Vector3(c.me()["x"], 0, c.me()["y"])
				w.follow = true
				for k in 90:
					await tree.process_frame
	c.towns[3]["f"] = "player"
	w._open_town(3, "feudo")
	Borghi.queue(c, 3, "mercato")
	w._open_town(3, "feudo")
	for st in c.sites:
		if st["kind"] == "villaggio":
			w._open_site(int(st["id"]))
			break
	var hh: Dictionary = Nobili.suitors(c)[0]
	w._hero_talk(int(hh["id"]), func(): w._close())
	w._persuade(int(hh["id"]), "sposa", func(): w._close())
	var stp := Nobili.persuade_start(c, int(hh["id"]), "sposa")
	stp["got"] = 9
	stp["over"] = true
	stp["won"] = true
	w._persuade(int(hh["id"]), "sposa", func(): w._close(), stp)
	w._barter(int(hh["id"]), "sposa", {"gold": 0, "prisoners": [], "influence": 0}, func(): w._close())
	c.gold += 9000
	Nobili.barter_pay(c, {"gold": Nobili.barter_need(c, "sposa", int(hh["id"]))})
	Nobili.conclude(c, "sposa", int(hh["id"]))
	c.vassal_of = c.towns[2]["f"]
	Politica._new_decision(c, c.vassal_of, "guerra", "ferro" if c.vassal_of != "ferro" else "valdor", ["si", "no"], "Guerra?")
	for sb in ["clan", "decisioni"]:
		w.open_book("regno", sb)
		await tree.process_frame
	w.open_book("clan")
	w.open_book("enciclopedia", "clan")
	w.open_book("enciclopedia", "signori")
	var lordp := c.parties.filter(func(p): return p["kind"] == "lord")
	if not lordp.is_empty():
		Nobili.party_beaten(c, lordp[0], true)
		w.open_book("truppe")
	c.vassal_of = ""
	w.close_book()
	for k in 3:
		c.advance(24.0)
		c.event = -1
		c.pending = -1
	print("smoke: siege camp")
	var foe := -1
	for t in c.towns:
		if c.hostile_to_player(t["f"]) and foe < 0:
			foe = int(t["id"])
	if foe >= 0:
		w._open_town(foe)
		w._open_town(foe)
		Assedi.open(c, foe)
		c.gold += 3000
		for k in Assedi.ENGINES:
			Assedi.order(c, foe, k)
		Assedi.day(c, foe)
		w._open_town(foe)
		Assedi.offer_terms(c, foe)
		w._open_town(foe)
		c.event = -1
		c.pending = -1
	w._close()
	print("smoke: fortune")
	w.open_book("missioni", "ambizioni")
	await get_tree().process_frame
	w.close_book()
	c._spawn_band("ventura")
	w._open_town(0, "incarichi")
	await get_tree().process_frame
	w._close()
	c.gold += 3000
	Sorte.capture(c, {"name": "Briganti", "f": "bandits", "kind": "bandit"})
	w._fate()
	await get_tree().process_frame
	Sorte.escape(c)
	if not c.captive.is_empty():
		w._captivity("...")
		await get_tree().process_frame
		Sorte.pay(c)
	w._after_fate()
	c.victory = "banco"
	w._fate()
	await get_tree().process_frame
	c.victory = ""
	w._close()
	c.pending = -1
	c.event = -1
	print("smoke: panels")
	c.gold += 5000
	Capitano.take(c, "lama")
	Cronache.buy_equip(c, "arma", 2)
	Cronache.trade(c, c.towns[0], "vino", 5)
	print("smoke: duel")
	Game.tourney_round = 1
	Game.tourney_town = 0
	Game.start_battle(Game.tourney_cfg(), "tourney")
	await tree.create_timer(0.5).timeout
	var ar = Game.screen
	# the keyboard: Enter opens the fight, WASD guard, arrows blow, Q E move, Esc pauses
	var got: Array = []
	ar._input(_key(KEY_ENTER, true))
	got.append(ar.started)
	ar._input(_key(KEY_W, true))
	got.append(ar.guard.dir == DuelSim.HIGH)
	ar._input(_key(KEY_D, true))
	got.append(ar.guard.dir == DuelSim.RIGHT)
	ar._input(_key(KEY_D, false))
	got.append(ar.guard.dir == DuelSim.HIGH)
	ar._input(_key(KEY_W, false))
	got.append(ar.guard.dir == -1)
	ar._input(_key(KEY_LEFT, true))
	got.append(ar.atk.dir == DuelSim.LEFT)
	ar._input(_key(KEY_LEFT, false))
	got.append(ar.atk.dir == -1)
	ar._input(_key(KEY_E, true))
	got.append(ar.fwd)
	ar._input(_key(KEY_E, false))
	got.append(not ar.fwd)
	ar._input(_key(KEY_ESCAPE, true))
	got.append(ar.paused)
	ar._input(_key(KEY_ESCAPE, true))
	got.append(not ar.paused)
	print("smoke: duel keys ", got)
	if got.has(false):
		print("smoke: FAIL duel keys")
	ar.sim.ai_on = [true, true]
	ar._pause()
	ar.paused = false
	ar._close_card()
	ar._dodge()
	ar.sim.kick(0)
	await tree.create_timer(0.5).timeout
	ar.sim.step(6000)
	await tree.create_timer(2.8).timeout
	print("smoke: duel ticks ", ar.sim.tick, " winner ", ar.sim.winner)
	Game.battle_from = "duel"
	Game.battle_finished(ar.sim.results())
	await tree.create_timer(0.5).timeout
	print("smoke: siege")
	var hostile := -1
	for t in c.towns:
		if c.hostile_to_player(t["f"]) or true:
			hostile = int(t["id"])
	Game.start_battle(c.siege_cfg(hostile, 150), "campaign")
	await tree.create_timer(0.5).timeout
	Game.screen._start()
	await tree.create_timer(1.0).timeout
	Game.battle_finished(Game.screen.sim.results())
	await tree.create_timer(0.5).timeout
	w = Game.screen
	c.move_to(c.towns[1]["x"], c.towns[1]["y"])
	for k in 60:
		c.advance(1.0)
	var enemy := -1
	for p in c.parties:
		if p["kind"] == "bandit":
			enemy = p["id"]
	if enemy >= 0:
		w._on_encounter(enemy)
		await tree.create_timer(0.2).timeout
		Game.start_battle(c.battle_cfg(enemy, 200), "campaign")
		await tree.create_timer(0.5).timeout
		var bs = Game.screen
		bs._start()
		bs.speed = 4.0
		await tree.create_timer(2.0).timeout
		Game.battle_finished(bs.sim.results())
		await tree.create_timer(0.5).timeout
	Game.goto("newgame")
	await tree.create_timer(0.3).timeout
	Game.goto("settings")
	await tree.create_timer(0.3).timeout
	Game.goto("menu")
	await tree.create_timer(0.5).timeout
	print("smoke: lessons")
	Lessons.start("battle")
	await tree.create_timer(0.8).timeout
	var lb = Game.screen
	await _play_battle_lesson(lb, _guide_of(lb))
	Lessons.start("duel")
	await tree.create_timer(0.8).timeout
	var ld = Game.screen
	await _play_duel_lesson(ld, _guide_of(ld))
	Game.new_campaign()
	await tree.create_timer(0.8).timeout
	var wg := Lessons.world(Game.screen)
	for k in 8:
		await tree.process_frame
		if not is_instance_valid(wg):
			break
		_poke(wg)
		wg.advance()
	Game.goto("menu")
	await tree.create_timer(0.5).timeout
	Game.screen._lessons()
	await tree.create_timer(0.3).timeout
	print("smoke: done")
	tree.quit()

## `-- --shots=DIR`: screenshots of the main screens (for reviewing the look)
func shots(dir: String) -> void:
	var tree := get_tree()
	var snap := func(n: String):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir + "/" + n + ".png")
		print("shot ", n, "  triangoli=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " disegni=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	await tree.create_timer(2.5).timeout
	await snap.call("menu")
	Game.goto("quick")
	await tree.create_timer(0.5).timeout
	Game.screen._go()
	await tree.create_timer(1.5).timeout
	var b = Game.screen
	b._on_card(-1)
	await snap.call("deploy")
	b._start()
	b.speed = 2.0
	await tree.create_timer(9.0).timeout
	b.dist = 45.0
	b.pivot = Vector3(120, 0, 130)
	await tree.create_timer(6.0).timeout
	await snap.call("battle")
	b.dist = 22.0
	b._toggle_fan()
	b.order_cat = "schiera"
	b._fill_orders()
	await tree.create_timer(1.0).timeout
	await snap.call("battle_close")
	var t0 := Time.get_ticks_msec()
	Game.new_campaign()
	print("world built in ", Time.get_ticks_msec() - t0, " ms")
	await tree.create_timer(1.0).timeout
	Game.screen._toast("Fiera a Borgoforte: i mercanti arrivano da tutto il regno.")
	Game.screen._toast("La carovana della compagnia vende panno a Ripalta: 140 fiorini di guadagno.")
	Game.campaign.gold += 140
	var tw0: Dictionary = Game.campaign.towns[3]
	Game.campaign.move_to(tw0["x"], tw0["y"], true)
	Game.screen.goal_town = 3
	Game.screen.paused = true
	await tree.create_timer(1.5).timeout
	await snap.call("world")
	Game.screen.paused = false
	Game.screen.dist = 560.0
	Game.screen.follow = false
	Game.screen.pivot = Vector3(360, 0, 380)
	await tree.create_timer(1.0).timeout
	await snap.call("world_far")
	Game.screen.dist = 95.0
	Game.screen.follow = true
	await tree.create_timer(1.0).timeout
	Game.screen._open_town(0)
	await tree.create_timer(0.5).timeout
	await snap.call("town")
	var cc: Campaign = Game.campaign
	Armeria.add(cc, "spada_lunga")
	Armeria.add(cc, "cotta")
	Armeria.add(cc, "arco_caccia")
	cc.hero["sk"]["comando"] = 95
	cc.hero["lvl"] = 6
	Capitano.take(cc, "compagnia")
	Capitano.take(cc, "alba")
	Capitano.take(cc, "terreno")
	for r in cc.me()["regs"]:
		r["px"] = 200
	for tab in ["personaggio", "inventario", "truppe", "clan", "regno", "enciclopedia"]:
		Game.screen.open_book(tab, "", 0 if tab == "inventario" else -1)
		await tree.create_timer(0.4).timeout
		await snap.call("book_" + tab)
	Game.screen.open_book("truppe", "albero", -1)
	await tree.create_timer(0.4).timeout
	await snap.call("book_albero")
	Game.screen.close_book()
	var ws = Game.screen
	ws._open_town(0, "notabili")
	await tree.create_timer(0.4).timeout
	await snap.call("notables")
	cc.towns[0]["f"] = "player"
	ws._open_town(0, "feudo")
	await tree.create_timer(0.4).timeout
	await snap.call("fief")
	for st in cc.sites:
		if st["kind"] == "villaggio":
			ws._open_site(int(st["id"]))
			break
	await tree.create_timer(0.4).timeout
	await snap.call("village")
	var su: Array = Nobili.suitors(cc)
	ws._persuade(int(su[0]["id"]), "sposa", func(): ws._close())
	await tree.create_timer(0.4).timeout
	await snap.call("persuade")
	ws.open_book("enciclopedia", "signori")
	await tree.create_timer(0.4).timeout
	await snap.call("heroes")
	ws.close_book()
	# trade
	for t in cc.towns:
		Borghi.ensure_town(cc, t)
		Commercio.record(cc, t)
	var t1: Dictionary = cc.towns.filter(func(t): return t["kind"] == "town" and t["f"] != "player")[0]
	cc.cargo["vino"] = 10
	ws._open_town(int(t1["id"]), "mercato")
	await tree.create_timer(0.4).timeout
	await snap.call("market")
	ws._open_town(int(t1["id"]), "gilda")
	await tree.create_timer(0.4).timeout
	await snap.call("guild")
	ws.open_book("mercante", "rotte")
	await tree.create_timer(0.4).timeout
	await snap.call("book_mercante")
	ws.close_book()
	ws.open_atlas()
	await tree.create_timer(0.5).timeout
	await snap.call("atlas")
	for ch in ws.get_children():
		if ch is Atlas:
			ch.queue_free()
	for st in cc.sites:
		if Commercio.is_work(st):
			ws._open_site(int(st["id"]))
			break
	await tree.create_timer(0.4).timeout
	await snap.call("work")
	for p in cc.parties:
		if p["kind"] == "lord":
			ws._on_encounter(int(p["id"]))
			break
	await tree.create_timer(0.5).timeout
	await snap.call("encounter")
	ws._close()
	Game.start_battle(Game.campaign.siege_cfg(1, 400), "campaign")
	await tree.create_timer(1.0).timeout
	var sb = Game.screen
	sb._start()
	sb.speed = 4.0
	sb.pivot = Vector3(120, 0, 112)
	sb.dist = 70.0
	await tree.create_timer(12.0).timeout
	await snap.call("siege")
	tree.quit()

## every question a lesson asks of the screen, asked once
func _poke(g: Guide) -> void:
	if g.at < 0 or g.at >= g.steps.size():
		return
	var s: Dictionary = g.steps[g.at]
	if s.has("tick"):
		s["tick"].call(0.1)
	if s.has("target"):
		s["target"].call()
	if s.has("done"):
		s["done"].call()

func _guide_of(screen: Node) -> Guide:
	for ch in screen.get_children():
		if ch is Guide:
			return ch
	return null

## a pupil who does what each card says: every step of the lessons must be reachable by playing
func _play_battle_lesson(b: Control, g: Guide) -> void:
	var sim: BattleSim = b.sim
	var mine := func(type: String) -> int:
		for r in sim.regs:
			if r.side == 0 and r.type == type:
				return r.id
		return -1
	var spears: int = mine.call("spears")
	var horse: int = mine.call("lightcav")
	var last := -1
	var waited := 0
	while is_instance_valid(g) and g.at < g.steps.size() - 1 and waited < 600:
		await get_tree().create_timer(0.05).timeout
		waited += 1
		if not is_instance_valid(g):
			break
		var step := g.at
		var first := step != last
		last = step
		match step:
			0: b.pivot += Vector3(0.6, 0, 0)
			1: b._on_card(spears) if first else null
			2: sim.order_move(spears, sim.regs[spears].pos + Vector2(8, 0), Vector2(0, -1)) if first else null
			3: b._start() if first else null
			4:
				if first:
					b._on_card(-1)
					for id in b.sel:
						sim.order_move(id, sim.regs[id].pos + Vector2(0, -20), Vector2(0, -1), true)
			5: sim.order_attack(horse, b._nearest_enemy(sim.regs[horse].pos), true) if first else null
			6: sim.use_ability(spears)
			7: b._set_direct(true) if first else null
			8: sim.direct_attack(false)
			9: b._set_direct(false) if first else null
	print("smoke: battle lesson reached step ", g.at + 1 if is_instance_valid(g) else -1, " of 11 after ", waited, " turns")

func _play_duel_lesson(screen: Control, g: Guide) -> void:
	var sim: DuelSim = screen.sim
	var waited := 0
	while is_instance_valid(g) and g.at < g.steps.size() - 1 and waited < 900:
		await get_tree().create_timer(0.05).timeout
		waited += 1
		if not is_instance_valid(g):
			break
		var me: DuelSim.Fighter = sim.f[0]
		var him: DuelSim.Fighter = sim.f[1]
		if me.pos.distance_to(him.pos) > 1.8:
			me.move = (him.pos - me.pos).normalized()
		var coming := him.state == DuelSim.S.WINDUP
		match g.at:
			0, 1:
				if coming and him.t <= 5:
					sim.guard(0, him.dir)
				elif not coming:
					sim.lower(0)
			2:
				if sim.can_act(0):
					sim.attack(0, DuelSim.THRUST)
			3:
				if sim.can_act(0):
					sim.attack(0, DuelSim.HIGH, true)
			4:
				if sim.can_act(0):
					sim.attack(0, DuelSim.HIGH)
				elif me.state == DuelSim.S.WINDUP:
					sim.attack(0, DuelSim.LEFT)
			5:
				sim.kick(0)
			6:
				sim.dodge(0)
		sim.step(2)
	print("smoke: duel lesson reached step ", g.at + 1 if is_instance_valid(g) else -1, " of 8 after ", waited, " turns")
