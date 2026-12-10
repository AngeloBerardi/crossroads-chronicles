class_name LibroMercante
extends RefCounted
## The merchant's book (a tab of the captain's book): the best routes from the prices you know,
## the price list of a good in every town you have seen, your guild commissions, the bank, the
## places of work you own and the world's news. `lib` is the Libro (its _columns, _row, _sub_tabs).

const SUBS := [["rotte", "Rotte"], ["prezzi", "Prezzi"], ["merci", "Merci"], ["commesse", "Commesse"], ["banco", "Banco"], ["possedimenti", "Possedimenti"], ["notizie", "Notizie"]]

static func build(lib: Libro, body: Control) -> void:
	var c: Campaign = lib.c
	var sub: String = lib.sub if lib.sub != "" else "rotte"
	var cols := lib._columns(body, [300, 0])
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	# left: the merchant at a glance
	left.add_child(UI.label(L.t("Il mercante"), 24, UI.BRASS))
	left.add_child(UI.label(L.t("Rango: %s") % L.t(Commercio.rank_name(c)), 18))
	left.add_child(UI.label(L.t("Credito con la gilda: %d") % c.guild, 16, UI.MUTED))
	left.add_child(UI.label(L.t("Carico: %d / %d") % [Cronache.cargo_count(c), Cronache.capacity(c)], 16, UI.MUTED))
	left.add_child(UI.label(L.t("Muli: %d  ·  carri: %d") % [c.mules, c.wagons], 16, UI.MUTED))
	left.add_child(UI.label(L.t("Conto al banco: %d") % int(c.bank.get("dep", 0)), 16, UI.MUTED))
	if int(c.bank.get("loan", 0)) > 0:
		left.add_child(UI.label(L.t("Debito: %d  ·  scade il giorno %d") % [int(c.bank["loan"]), int(c.bank["due"])], 16, UI.RED))
	left.add_child(UI.label(L.t("Prezzi noti in %d città") % c.ledger.size(), 16, UI.MUTED))
	left.add_child(UI.label(L.t("Rendita dei possedimenti: circa %d al giorno") % Commercio.holdings_income(c), 16, UI.MUTED))
	left.add_child(UI.section(L.t("Sui carri")))
	if c.cargo.is_empty():
		left.add_child(UI.label(L.t("Niente."), 16, UI.MUTED))
	for g in c.cargo:
		left.add_child(UI.label("%s  %d" % [TradeUI.gname(g), int(c.cargo[g])], 16))
	lib._sub_tabs(right, SUBS, sub, func(k):
		lib.sub = k
		lib._refresh())
	match sub:
		"rotte": _routes(lib, right)
		"prezzi": _prices(lib, right)
		"merci": _goods(lib, right)
		"commesse": _orders(lib, right)
		"banco": _bank(lib, right)
		"possedimenti": _holdings(lib, right)
		"notizie": _news(lib, right)

static func _routes(lib: Libro, v: VBoxContainer) -> void:
	var c: Campaign = lib.c
	v.add_child(UI.wrap(L.t("Le rotte migliori secondo i prezzi che conoscete: comprate dove costa poco, vendete dove manca. I prezzi cambiano: i più vecchi sono meno sicuri. Entrate nelle città e ascoltate i mercanti per saperne di più."), 16, UI.MUTED))
	var rts := Commercio.routes(c, 14)
	if rts.is_empty():
		v.add_child(UI.label(L.t("Ancora troppo pochi prezzi noti: visitate qualche mercato."), 18, UI.MUTED))
		return
	for r in rts:
		var a: Dictionary = c.towns[int(r["from"])]
		var b: Dictionary = c.towns[int(r["to"])]
		var detail := L.t("%d carichi: spesa %d, incasso %d  ·  %.1f giorni di marcia  ·  rende %d al giorno  ·  prezzi visti %s") % [int(r["n"]), int(r["cost"]), int(r["revenue"]), float(r["days"]), int(r["per_day"]),
			TradeUI._age(c, int(r["from"]) if Commercio.age(c, int(r["from"])) > Commercio.age(c, int(r["to"])) else int(r["to"]))]
		var tid := int(r["from"])
		lib._row(v, "coin", "+%d  ·  %s: %s → %s" % [int(r["profit"]), TradeUI.gname(r["good"]), a["name"], b["name"]], detail, L.t("Vai"), func():
			lib.ws.close_book()
			lib.ws.go_to_town(tid), true, 90)

static func _prices(lib: Libro, v: VBoxContainer) -> void:
	var c: Campaign = lib.c
	var goods: Array = Borghi.GOODS.keys()
	var cur: String = lib.sel_item if Borghi.GOODS.has(lib.sel_item) else str(goods[0])
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	for g in goods:
		var gg: String = g
		flow.add_child(UI.pill(TradeUI.gname(g), func():
			lib.sel_item = gg
			lib._refresh(), g == cur, 0, 40))
	v.add_child(flow)
	var rows: Array = []
	for k in c.ledger:
		var p := Commercio.known_price(c, int(k), cur)
		if p > 0:
			rows.append([p, int(k)])
	rows.sort()
	if rows.is_empty():
		v.add_child(UI.label(L.t("Nessun prezzo noto."), 18, UI.MUTED))
		return
	var lo: int = rows[0][0]
	var hi: int = rows[-1][0]
	for r in rows:
		var t: Dictionary = c.towns[int(r[1])]
		var tags := ""
		if (t.get("spec", []) as Array).has(cur):
			tags = "  ·  " + L.t("specialità")
		elif (t.get("want", []) as Array).has(cur):
			tags = "  ·  " + L.t("ricercato")
		var col := UI.GREEN if int(r[0]) == lo else (UI.RED if int(r[0]) == hi else UI.PARCH)
		var tid := int(r[1])
		lib._row(v, "", "%s  ·  %d" % [t["name"], int(r[0])], L.faction_name(t["f"]) + "  ·  " + TradeUI._age(c, tid) + tags, L.t("Vai"), func():
			lib.ws.close_book()
			lib.ws.go_to_town(tid), true, 90, col)

## the goods of the world: price, where they are made, where they are wanted
static func _goods(lib: Libro, v: VBoxContainer) -> void:
	var c: Campaign = lib.c
	for g in Borghi.GOODS:
		var inf := Commercio.good_info(c, g)
		var made: Array = inf["made"]
		var wanted: Array = inf["wanted"]
		var works: Array = inf["works"]
		var lines: Array = []
		if not made.is_empty():
			lines.append(L.t("si fa a: ") + ", ".join(made.slice(0, 5)) + ("…" if made.size() > 5 else ""))
		if not works.is_empty():
			lines.append(L.t("si estrae a: ") + ", ".join(works.slice(0, 3)))
		if not wanted.is_empty():
			lines.append(L.t("manca a: ") + ", ".join(wanted.slice(0, 5)) + ("…" if wanted.size() > 5 else ""))
		var price := L.t("prezzo di base %d") % int(Borghi.GOODS[g]["base"])
		if int(inf["lo"]) > 0:
			price += "  ·  " + L.t("noto da %d a %d") % [int(inf["lo"]), int(inf["hi"])]
		var gg: String = g
		lib._row(v, "bag", TradeUI.gname(g) + "  ·  " + price, "  ·  ".join(lines), L.t("Prezzi"), func():
			lib.sel_item = gg
			lib.sub = "prezzi"
			lib._refresh(), true, 100)

static func _orders(lib: Libro, v: VBoxContainer) -> void:
	var c: Campaign = lib.c
	var mine := Commercio.taken_orders(c)
	v.add_child(UI.wrap(L.t("Le commesse si prendono alla gilda di ogni città. Consegnate in tempo: ogni consegna alza il rango, ogni mancanza lo abbassa."), 16, UI.MUTED))
	if mine.is_empty():
		v.add_child(UI.label(L.t("Nessuna commessa in corso."), 18, UI.MUTED))
	for o in mine:
		var to: Dictionary = c.towns[int(o["to"])]
		var have := int(c.cargo.get(o["good"], 0))
		var left := int(o["until"]) - c.day()
		var tid := int(o["to"])
		lib._row(v, "scroll", L.t("%d %s per %s") % [int(o["qty"]), TradeUI.gname(o["good"]).to_lower(), to["name"]],
			L.t("premio %d  ·  restano %d giorni  ·  sui carri %d") % [int(o["reward"]), left, have], L.t("Vai"), func():
				lib.ws.close_book()
				lib.ws.go_to_town(tid), true, 90, UI.RED if left < 3 else UI.PARCH)
	var open := c.orders.filter(func(o): return not o.get("taken", false))
	if not open.is_empty():
		v.add_child(UI.section(L.t("Commesse offerte nelle gilde (si accettano sul posto)")))
		for o in open.slice(0, 10):
			var a: Dictionary = c.towns[int(o["town"])]
			var b: Dictionary = c.towns[int(o["to"])]
			var tid2 := int(o["town"])
			lib._row(v, "scroll", L.t("A %s: %d %s per %s") % [a["name"], int(o["qty"]), TradeUI.gname(o["good"]).to_lower(), b["name"]],
				L.t("premio %d  ·  entro il giorno %d") % [int(o["reward"]), int(o["until"])], L.t("Vai"), func():
					lib.ws.close_book()
					lib.ws.go_to_town(tid2), true, 90)

static func _bank(lib: Libro, v: VBoxContainer) -> void:
	var c: Campaign = lib.c
	v.add_child(UI.label(L.t("Conto: %d  ·  Debito: %d  ·  Credito massimo: %d") % [int(c.bank.get("dep", 0)), int(c.bank.get("loan", 0)), Commercio.loan_limit(c)], 19, UI.BRASS))
	v.add_child(UI.wrap(L.t("I depositi rendono l'1% a settimana; i prestiti costano il 3% e vanno resi entro sessanta giorni. Un debito scaduto costa stima e credito con la gilda, e dopo un mese il banco si rifà sul conto."), 16, UI.MUTED))
	v.add_child(UI.section(L.t("Banchi")))
	for t in Commercio.banks(c):
		var tid := int(t["id"])
		lib._row(v, "coin", t["name"], L.faction_name(t["f"]), L.t("Vai"), func():
			lib.ws.close_book()
			lib.ws.go_to_town(tid), true, 90)

static func _holdings(lib: Libro, v: VBoxContainer) -> void:
	var c: Campaign = lib.c
	var any := false
	for s in c.sites:
		if not Commercio.is_work(s) or s.get("owner", "") != "player":
			continue
		any = true
		var t := Commercio.nearest_town(c, s["x"], s["y"])
		var st := L.t("razziata") if int(s.get("raided", 0)) > c.day() else L.t("al lavoro")
		lib._row(v, "anvil", s["name"], L.t("%s  ·  %s  ·  guardie %d  ·  vende a %s%s") % [TradeUI.gname(s["prod"]), st, int(s.get("guard", 0)), t["name"], ("  ·  " + L.t("raccolto in magazzino")) if s.get("keep", false) else ""], "", func(): pass)
	for p in c.parties:
		if p["kind"] == "caravan" and p.get("own", false):
			any = true
			var to: Dictionary = c.towns[int(p.get("goal_id", 0))]
			var from_t: String = (c.towns[int(p["from"])]["name"] + " → ") if int(p.get("from", -1)) >= 0 else ""
			lib._row(v, "horse", L.t("Carovana della compagnia"), L.t("%s%s  ·  porta %d %s  ·  %d viaggi, guadagno %d") % [from_t, to["name"], int(p.get("qty", 0)), TradeUI.gname(p.get("good", "grano")).to_lower(), int(p.get("trips", 0)), int(p.get("earned", 0))], "", func(): pass)
	for w in c.workshops:
		any = true
		var tw: Dictionary = c.towns[int(w["town"])]
		var kind := Borghi._ws_kind(str(w["good"]))
		lib._row(v, "anvil", L.t(Borghi.WORKSHOP_NAME[kind]) + " · " + tw["name"], L.t("circa %d al giorno") % Borghi.workshop_income(c, tw, kind), "", func(): pass)
	for key in c.stored:
		var box: Dictionary = c.stored[key]
		if box.is_empty():
			continue
		any = true
		var parts: Array = []
		for g in box:
			parts.append("%s %d" % [TradeUI.gname(g), int(box[g])])
		lib._row(v, "bag", L.t("Magazzino di %s") % c.towns[int(key)]["name"], ", ".join(parts), "", func(): pass)
	if not any:
		v.add_child(UI.wrap(L.t("Non possedete ancora nulla. Miniere, cave, saline, segherie e mulini si comprano sul posto; le botteghe in città."), 18, UI.MUTED))
	v.add_child(UI.section(L.t("Luoghi di lavoro del mondo")))
	for s in c.sites:
		if Commercio.is_work(s) and s.get("owner", "") != "player":
			var sid := int(s["id"])
			lib._row(v, "anvil", s["name"], L.t("%s  ·  costa %d") % [TradeUI.gname(s["prod"]), Commercio.work_cost(s)], L.t("Vai"), func():
				lib.ws.close_book()
				lib.ws.go_to_site(sid), true, 90)

static func _news(lib: Libro, v: VBoxContainer) -> void:
	var c: Campaign = lib.c
	if c.news.is_empty():
		v.add_child(UI.label(L.t("Nessuna notizia."), 18, UI.MUTED))
	var list := c.news.duplicate()
	list.reverse()
	for n in list:
		var tid := int(n.get("town", -1))
		lib._row(v, "scroll", Eventi.describe(c, n, L.t), "", L.t("Vai") if tid >= 0 else "", func():
			lib.ws.close_book()
			lib.ws.go_to_town(tid), tid >= 0, 90)
