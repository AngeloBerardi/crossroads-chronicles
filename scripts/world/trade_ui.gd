class_name TradeUI
extends RefCounted
## Town pages and site menus of trade on the campaign map: the market with specialities, duty and
## the best known price elsewhere, the merchants' guild, the bank, the port, the warehouse, and the
## places of work. `w` is the world screen (its _row, _entry, _say, _toast, _open_town, _close).

const PAGES := ["mercato", "gilda", "banco", "porto", "magazzino"]

static func handles(tab: String) -> bool:
	return PAGES.has(tab)

static func gname(g: String) -> String:
	return L.t(Borghi.GOOD_NAME.get(g, g.capitalize()))

## the trade entries in a town's menu
static func town_entries(w: Node, v: VBoxContainer, tid: int) -> void:
	var c: Campaign = w.c
	var t: Dictionary = c.towns[tid]
	if t.get("kind", "town") != "town":
		return
	Borghi.ensure_town(c, t)
	Commercio.record(c, t)
	var here := Commercio.orders_at(c, tid).size()
	var due := Commercio.taken_orders(c).filter(func(o): return int(o["to"]) == tid).size()
	w._entry(v, "scales", L.t("Gilda dei mercanti"), L.t("Commesse qui: %d  ·  da consegnare qui: %d  ·  rango: %s") % [here, due, L.t(Commercio.rank_name(c))], func(): w._open_town(tid, "gilda"))
	if t.get("bank", false):
		w._entry(v, "bank", L.t("Banco"), L.t("Conto %d  ·  debito %d") % [int(c.bank.get("dep", 0)), int(c.bank.get("loan", 0))], func(): w._open_town(tid, "banco"))
	if t.get("port", false):
		w._entry(v, "ship", L.t("Porto"), L.t("Il mare è chiuso dalla tempesta") if Eventi.sea_closed(c) else L.t("Navi per %d porti") % (Strade.ports(c).size() - 1), func(): w._open_town(tid, "porto"))
	if Commercio.can_store(c, t):
		var box: Dictionary = c.stored.get(str(tid), {})
		var n := 0
		for g in box:
			n += int(box[g])
		w._entry(v, "chest", L.t("Magazzino"), L.t("%d merci custodite") % n, func(): w._open_town(tid, "magazzino"))
	else:
		w._entry(v, "key", L.t("Apri un fondaco"), L.t("Un magazzino vostro in città: %d fiorini") % Commercio.FONDACO_COST, func():
			w._say(Commercio.buy_fondaco(c, t))
			w._open_town(tid), c.gold >= Commercio.FONDACO_COST)
	for n2 in c.news:
		if int(n2.get("town", -1)) == tid:
			v.add_child(UI.chip(L.t(Eventi.describe(c, n2)), UI.BRASS, 14))

static func page(w: Node, v: VBoxContainer, tid: int, tab: String) -> void:
	match tab:
		"mercato": _market(w, v, tid)
		"gilda": _guild(w, v, tid)
		"banco": _bank(w, v, tid)
		"porto": _port(w, v, tid)
		"magazzino": _store(w, v, tid)

# ---------------------------------------------------------------- market

static func _market(w: Node, v: VBoxContainer, tid: int) -> void:
	var c: Campaign = w.c
	var t: Dictionary = c.towns[tid]
	Borghi.ensure_town(c, t)
	Commercio.record(c, t)
	var fp := Cronache.food_price(c, t)
	v.add_child(UI.label(L.t("Viveri: %d (bastano %d giorni)") % [c.food, c.food / maxi(1, Cronache.food_per_day(c))], 20))
	var fh := UI.hbox(8)
	for q in [20, 60]:
		var qq: int = q
		fh.add_child(UI.button(L.t("Compra %d viveri") % q + "  (%d)" % int(ceil(q * fp)), func():
			if not Cronache.buy_food(c, qq, fp):
				w._toast(L.t("Oro insufficiente."))
			w._open_town(tid, "mercato"), 230, 46))
	v.add_child(fh)
	w._row(v, "horse", L.t("Fonda una carovana della compagnia (gira le città e porta guadagni)"), "1000", func():
		w._say(Regno.own_caravan(c, tid))
		w._open_town(tid, "mercato"), c.gold >= 1000, 110)
	var duty := Commercio.duty(c, t)
	if duty > 0.0 and not c.cargo.is_empty():
		var h2 := UI.hbox(8)
		var l2 := UI.wrap(L.t("Il contrabbandiere compra senza dazio e paga meglio; se vi colgono, merce sequestrata e multa."), 15, UI.MUTED)
		l2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h2.add_child(l2)
		var g0: String = c.cargo.keys()[0]
		h2.add_child(UI.button(L.t("Contrabbanda 5 %s") % gname(g0).to_lower(), func():
			w._say(Commercio.smuggle(c, t, g0, 5))
			w._open_town(tid, "mercato"), 250, 46))
		v.add_child(h2)
	var info := L.t("Carri %d / %d") % [Cronache.cargo_count(c), Cronache.capacity(c)]
	if duty > 0.0:
		info += "  ·  " + L.t("dazio sulle vendite %d%%") % int(round(duty * 100.0))
	if Commercio.discount(c) > 0.0:
		info += "  ·  " + L.t("sconto della gilda %d%%") % int(round(Commercio.discount(c) * 100.0))
	v.add_child(UI.label(info, 18, UI.BRASS))
	var spec := (t.get("spec", []) as Array).map(func(g): return gname(g))
	var want := (t.get("want", []) as Array).map(func(g): return gname(g))
	v.add_child(UI.wrap(L.t("Qui si fa: %s.  Qui manca: %s.") % [", ".join(spec), ", ".join(want)], 16, UI.MUTED))
	# goods: yours first, then what the town makes, then the rest
	var goods: Array = Borghi.GOODS.keys()
	goods.sort_custom(func(a, b): return _order(c, t, a) < _order(c, t, b))
	for g in goods:
		var gg: String = g
		var buy := Cronache.buy_price(c, t, g)
		var sell := Cronache.sell_price(c, t, g)
		var have := int(c.cargo.get(g, 0))
		var tag := ""
		if (t.get("spec", []) as Array).has(g):
			tag = "  ·  " + L.t("specialità")
		elif (t.get("want", []) as Array).has(g):
			tag = "  ·  " + L.t("ricercato")
		var ev := float((t.get("ev", {}) as Dictionary).get(g, 1.0))
		if ev > 1.05:
			tag += "  ·  " + L.t("rincaro")
		elif ev < 0.95:
			tag += "  ·  " + L.t("ribasso")
		var best := _best_elsewhere(c, tid, g)
		var sub := L.t("compra %d  ·  vendi %d  ·  sui carri %d") % [buy, sell, have]
		if not best.is_empty():
			sub += "  ·  " + L.t("a %s si vende a %d (%s)") % [c.towns[int(best["t"])]["name"], int(best["p"]), _age(c, int(best["t"]))]
		var h := UI.hbox(8)
		var tv := UI.vbox(0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UI.label(gname(g) + tag, 19, UI.PARCH if have == 0 else UI.BRASS))
		tv.add_child(UI.label(sub, 14, UI.MUTED))
		h.add_child(tv)
		for q in [1, 5]:
			var qq: int = q
			h.add_child(UI.button("+%d" % q, func():
				w._say(Cronache.trade(c, t, gg, qq))
				w._open_town(tid, "mercato"), 58, 46))
		for q in [1, 5]:
			var qq2: int = q
			var b := UI.button("-%d" % q, func():
				w._say(Cronache.trade(c, t, gg, -qq2))
				w._open_town(tid, "mercato"), 58, 46)
			b.disabled = have <= 0
			h.add_child(b)
		v.add_child(h)

static func _order(c: Campaign, t: Dictionary, g: String) -> int:
	if int(c.cargo.get(g, 0)) > 0:
		return 0
	if (t.get("spec", []) as Array).has(g):
		return 1
	if (t.get("want", []) as Array).has(g):
		return 2
	return 3

static func _best_elsewhere(c: Campaign, tid: int, g: String) -> Dictionary:
	var best := {}
	for k in c.ledger:
		if int(k) == tid:
			continue
		var p := Commercio.known_price(c, int(k), g)
		if p > 0 and (best.is_empty() or p > int(best["p"])):
			best = {"t": int(k), "p": int(p * 0.82)}
	return best

static func _age(c: Campaign, tid: int) -> String:
	var a := Commercio.age(c, tid)
	if a <= 0:
		return L.t("oggi")
	if a == 1:
		return L.t("ieri")
	return L.t("%d giorni fa") % a

# ---------------------------------------------------------------- guild

static func _guild(w: Node, v: VBoxContainer, tid: int) -> void:
	var c: Campaign = w.c
	var r := Commercio.rank(c)
	var nxt := (L.t("prossimo rango a %d") % Commercio.RANK_AT[r + 1]) if r + 1 < Commercio.RANKS.size() else L.t("rango più alto")
	v.add_child(UI.label(L.t("Rango: %s  ·  credito con la gilda %d  ·  %s") % [L.t(Commercio.rank_name(c)), c.guild, nxt], 19, UI.BRASS))
	v.add_child(UI.wrap(L.t("Ogni rango porta sconti sugli acquisti, commesse più ricche e più credito al banco. Le commesse mancate costano credito."), 16, UI.MUTED))
	var mine := Commercio.taken_orders(c)
	if not mine.is_empty():
		v.add_child(UI.section(L.t("Le vostre commesse")))
		for o in mine:
			var oid := int(o["id"])
			var to: Dictionary = c.towns[int(o["to"])]
			var here: bool = int(o["to"]) == tid
			var have := int(c.cargo.get(o["good"], 0))
			w._row(v, "scroll", L.t("%d %s a %s entro il giorno %d  ·  premio %d  ·  sui carri %d") % [int(o["qty"]), gname(o["good"]).to_lower(), to["name"], int(o["until"]), int(o["reward"]), have],
				L.t("Consegna") if here else "", func():
					w._say(Commercio.deliver(c, oid, tid))
					w._open_town(tid, "gilda"), here and have >= int(o["qty"]), 130)
	v.add_child(UI.section(L.t("Commesse offerte qui")))
	var offers := Commercio.orders_at(c, tid)
	if offers.is_empty():
		v.add_child(UI.label(L.t("Nessuna commessa, per ora. Tornate fra qualche giorno."), 17, UI.MUTED))
	for o in offers:
		var oid2 := int(o["id"])
		var to2: Dictionary = c.towns[int(o["to"])]
		var days := int(o["until"]) - c.day()
		var road := int(Strade.road_length(c, tid, int(o["to"])))
		w._row(v, "scroll", L.t("Portate %d %s a %s  ·  %d giorni  ·  strada %d  ·  premio %d") % [int(o["qty"]), gname(o["good"]).to_lower(), to2["name"], days, road, int(o["reward"])],
			L.t("Accetta"), func():
				w._say(Commercio.take_order(c, oid2))
				w._open_town(tid, "gilda"), true, 120)

# ---------------------------------------------------------------- bank

static func _bank(w: Node, v: VBoxContainer, tid: int) -> void:
	var c: Campaign = w.c
	var t: Dictionary = c.towns[tid]
	var dep := int(c.bank.get("dep", 0))
	var loan := int(c.bank.get("loan", 0))
	v.add_child(UI.label(L.t("Conto: %d fiorini (1%% a settimana)  ·  Debito: %d (3%% a settimana)") % [dep, loan], 19, UI.BRASS))
	if loan > 0:
		var left := int(c.bank.get("due", 0)) - c.day()
		v.add_child(UI.label(L.t("Il debito scade fra %d giorni.") % left if left >= 0 else L.t("Il debito è scaduto da %d giorni!") % -left, 17, UI.RED if left < 7 else UI.MUTED))
	v.add_child(UI.wrap(L.t("Il conto è lo stesso in ogni banco. Il banco presta fino a %d fiorini, secondo la vostra fama e il rango nella gilda.") % Commercio.loan_limit(c), 16, UI.MUTED))
	var h := UI.hbox(8)
	for a in [100, 500, 2000]:
		var aa: int = a
		var b := UI.button(L.t("Deposita %d") % a, func():
			w._say(Commercio.deposit(c, aa))
			w._open_town(tid, "banco"), 170, 46)
		b.disabled = c.gold < a
		h.add_child(b)
	v.add_child(h)
	var h2 := UI.hbox(8)
	for a in [100, 500, 2000]:
		var aa2: int = a
		var b2 := UI.button(L.t("Preleva %d") % a, func():
			w._say(Commercio.withdraw(c, aa2))
			w._open_town(tid, "banco"), 170, 46)
		b2.disabled = dep <= 0
		h2.add_child(b2)
	v.add_child(h2)
	var h3 := UI.hbox(8)
	for a in [250, 1000]:
		var aa3: int = a
		var b3 := UI.button(L.t("Prendi in prestito %d") % a, func():
			w._say(Commercio.borrow(c, aa3, t))
			w._open_town(tid, "banco"), 250, 46)
		b3.disabled = loan + a > Commercio.loan_limit(c)
		h3.add_child(b3)
	var b4 := UI.button(L.t("Rendi il prestito"), func():
		w._say(Commercio.repay(c, int(c.bank.get("loan", 0))))
		w._open_town(tid, "banco"), 230, 46)
	b4.disabled = loan <= 0 or c.gold <= 0
	h3.add_child(b4)
	v.add_child(h3)

# ---------------------------------------------------------------- port

static func _port(w: Node, v: VBoxContainer, tid: int) -> void:
	var c: Campaign = w.c
	var t: Dictionary = c.towns[tid]
	if Eventi.sea_closed(c):
		v.add_child(UI.wrap(L.t("La tempesta tiene le navi in porto. Si salperà quando il mare si calma."), 19, UI.RED.lightened(0.3)))
		return
	v.add_child(UI.wrap(L.t("Un capitano porta la compagnia, i cavalli e i carri in un altro porto. In inverno le burrasche allungano il viaggio; i pirati preferiscono le compagnie piccole."), 17, UI.MUTED))
	var dest := Strade.ports(c).filter(func(p): return p != t)
	dest.sort_custom(func(a, b): return Vector2(a["x"], a["y"]).distance_to(Vector2(t["x"], t["y"])) < Vector2(b["x"], b["y"]).distance_to(Vector2(t["x"], t["y"])))
	for b in dest:
		var bb: Dictionary = b
		var hostile: bool = c.hostile_to_player(b["f"]) and b["f"] != "player"
		var cost := Commercio.sail_cost(c, t, b)
		var days := Commercio.sail_days(t, b)
		w._row(v, "flag", "%s  ·  %s  ·  %s" % [b["name"], L.faction_name(b["f"]) if b["f"] != "player" else L.t("vostro"), L.t("%d giorni di mare") % days] + ("  ·  " + L.t("porto nemico") if hostile else ""),
			"%d" % cost, func():
				var me := c.me()
				me["x"] = float(t["x"]) + 3.0
				me["y"] = float(t["y"]) + 3.0
				var r := Commercio.sail(c, bb)
				w._say(r)
				if r == "":
					w._close()
					w.pivot = Vector3(c.me()["x"], 0, c.me()["y"])
					Game.save_campaign(), not hostile and c.gold >= cost, 110)

# ---------------------------------------------------------------- warehouse

static func _store(w: Node, v: VBoxContainer, tid: int) -> void:
	var c: Campaign = w.c
	var t: Dictionary = c.towns[tid]
	var box: Dictionary = c.stored.get(str(tid), {})
	v.add_child(UI.wrap(L.t("Il magazzino custodisce le merci finché non tornate: comprate quando costano poco, vendete quando rincarano. I luoghi di lavoro che possedete possono mandarci il raccolto."), 17, UI.MUTED))
	var goods: Array = []
	for g in Borghi.GOODS:
		if int(box.get(g, 0)) > 0 or int(c.cargo.get(g, 0)) > 0:
			goods.append(g)
	if goods.is_empty():
		v.add_child(UI.label(L.t("Né il magazzino né i carri hanno merci."), 17, UI.MUTED))
	for g in goods:
		var gg: String = g
		var h := UI.hbox(8)
		var l := UI.label(L.t("%s  ·  in magazzino %d  ·  sui carri %d") % [gname(g), int(box.get(g, 0)), int(c.cargo.get(g, 0))], 18)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(UI.button(L.t("Deposita 5"), func():
			w._say(Commercio.store(c, t, gg, 5))
			w._open_town(tid, "magazzino"), 150, 46))
		h.add_child(UI.button(L.t("Prendi 5"), func():
			w._say(Commercio.store(c, t, gg, -5))
			w._open_town(tid, "magazzino"), 130, 46))
		v.add_child(h)

# ---------------------------------------------------------------- places of work

static func site(w: Node, v: VBoxContainer, sid: int) -> void:
	var c: Campaign = w.c
	var s: Dictionary = c.sites[sid]
	var spec: Dictionary = Commercio.WORK[s["kind"]]
	var t := Commercio.nearest_town(c, s["x"], s["y"])
	var mine: bool = s.get("owner", "") == "player"
	v.add_child(UI.label(L.t("%s  ·  produce %s  ·  %d al giorno  ·  pronto: %d") % [L.t(spec["name"]), gname(s["prod"]).to_lower(), int(float(spec["rate"]) * Eventi.work_mult(c, s)), int(float(s.get("stock", 0.0)))], 18, UI.MUTED))
	if int(s.get("raided", 0)) > c.day():
		v.add_child(UI.wrap(L.t("I briganti l'hanno razziata: il lavoro riprende fra %d giorni.") % (int(s["raided"]) - c.day()), 18, UI.RED.lightened(0.3)))
	var pr := Commercio.source_price(c, s)
	for q in [5, 15]:
		var qq: int = q
		w._row(v, "bag", L.t("Compra %d %s sul posto (a %s costa %d)") % [q, gname(s["prod"]).to_lower(), t["name"], Borghi.price(t, s["prod"])], "%d" % (pr * q), func():
			w._say(Commercio.buy_at_source(c, s, qq))
			w._open_site(sid), c.gold >= pr * q, 110)
	if mine:
		v.add_child(UI.section(L.t("È vostra")))
		v.add_child(UI.label(L.t("Rende circa %d fiorini al giorno vendendo a %s.") % [int(Borghi.price(t, s["prod"]) * 0.7 * float(spec["rate"]) * 0.8), t["name"]], 18, UI.BRASS))
		w._row(v, "shield", L.t("Guardie: %d / 3 (meno razzie)") % int(s.get("guard", 0)), "%d" % Commercio.guard_cost(s), func():
			w._say(Commercio.hire_guards(c, s))
			w._open_site(sid), int(s.get("guard", 0)) < 3 and c.gold >= Commercio.guard_cost(s), 110)
		var keep: bool = s.get("keep", false)
		w._row(v, "bag", L.t("Il raccolto va nel vostro magazzino di %s invece che al mercato") % t["name"] if not keep else L.t("Il raccolto va al magazzino di %s: rimandalo al mercato") % t["name"],
			L.t("Cambia"), func():
				s["keep"] = not keep
				w._open_site(sid), Commercio.can_store(c, t), 110)
	else:
		var cost := Commercio.work_cost(s)
		w._row(v, "coin", L.t("Comprala: il raccolto è vostro e si vende da solo al mercato più vicino"), "%d" % cost, func():
			w._say(Commercio.buy_work(c, s))
			w._open_site(sid), c.gold >= cost, 110)
