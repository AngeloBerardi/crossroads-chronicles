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
	w._entry(v, "scales", L.t("Gilda"), L.t("Commesse: %d  ·  da consegnare: %d") % [here, due], func(): w._open_town(tid, "gilda"))
	if t.get("bank", false):
		w._entry(v, "bank", L.t("Banco"), L.t("Conto %d  ·  debito %d") % [int(c.bank.get("dep", 0)), int(c.bank.get("loan", 0))], func(): w._open_town(tid, "banco"))
	if t.get("port", false):
		w._entry(v, "ship", L.t("Porto"), L.t("Mare chiuso") if Eventi.sea_closed(c) else L.t("Navi per %d porti") % (Strade.ports(c).size() - 1), func(): w._open_town(tid, "porto"))
	if Commercio.can_store(c, t):
		var box: Dictionary = c.stored.get(str(tid), {})
		var n := 0
		for g in box:
			n += int(box[g])
		w._entry(v, "chest", L.t("Magazzino"), L.t("%d merci custodite") % n, func(): w._open_town(tid, "magazzino"))
	else:
		w._entry(v, "key", L.t("Fondaco"), L.t("Magazzino: %d fiorini") % Commercio.FONDACO_COST, func():
			w._say(Commercio.buy_fondaco(c, t))
			w._open_town(tid), c.gold >= Commercio.FONDACO_COST)
	for n2 in c.news:
		if int(n2.get("town", -1)) == tid:
			v.add_child(UI.chip(Eventi.describe(c, n2, L.t), UI.BRASS, 14))

static func page(w: Node, v: VBoxContainer, tid: int, tab: String) -> void:
	match tab:
		"mercato": _market(w, v, tid)
		"gilda": _guild(w, v, tid)
		"banco": _bank(w, v, tid)
		"porto": _port(w, v, tid)
		"magazzino": _store(w, v, tid)

# ---------------------------------------------------------------- market

const MARKET_TABS := [["compra", "Compra"], ["vendi", "Vendi"], ["viveri", "Viveri"], ["trasporto", "Trasporto"], ["carovane", "Carovane"]]
static var sub := "compra"          # the open tab of the market
static var show_all := false        # every good, or only the ones worth a look
static var capital := 1             # the caravan being planned
static var escort := 0
static var route_pick := -1

static func _market(w: Node, v: VBoxContainer, tid: int) -> void:
	var c: Campaign = w.c
	var t: Dictionary = c.towns[tid]
	Borghi.ensure_town(c, t)
	Commercio.record(c, t)
	Pager.tag(v, sub)                # buying and selling are not the same page of the market
	var tabs := UI.hbox(6)
	for m in MARKET_TABS:
		var key: String = m[0]
		tabs.add_child(UI.pill(L.t(m[1]), func():
			sub = key
			w._open_town(tid, "mercato"), sub == key, 112, 46))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(gap)
	var used := Cronache.cargo_count(c)
	var room := Cronache.capacity(c)
	tabs.add_child(UI.ichip("bag", "%d / %d" % [used, room], UI.RED if used >= room else UI.PARCH, L.t("Carico"), 17))
	tabs.add_child(UI.ichip("coin", "%d" % c.gold, UI.PARCH, L.t("Fiorini"), 17))
	var duty := Commercio.duty(c, t)
	if duty > 0.0:
		tabs.add_child(UI.ichip("scales", "%d%%" % int(round(duty * 100.0)), UI.PARCH, L.t("Dazio sulle vendite"), 17))
	v.add_child(tabs)
	match sub:
		"vendi": _sell_tab(w, v, tid)
		"viveri": _food_tab(w, v, tid)
		"trasporto": _carry_tab(w, v, tid)
		"carovane": _caravan_tab(w, v, tid)
		_: _buy_tab(w, v, tid)

## cheap, fair or dear against the good's usual worth
static func _verdict(price: int, g: String) -> Array:
	var k := float(price) / float(Borghi.GOODS[g]["base"])
	if k <= 0.78:
		return ["a buon prezzo", UI.GREEN]
	if k >= 1.3:
		return ["caro", UI.RED]
	return ["nella norma", UI.MUTED]

static func _event_tag(t: Dictionary, g: String) -> String:
	var ev := float((t.get("ev", {}) as Dictionary).get(g, 1.0))
	if ev > 1.05:
		return "  ·  " + L.t("rincaro")
	if ev < 0.95:
		return "  ·  " + L.t("ribasso")
	return ""

static func _cell(width: float, top: String, bottom: String, col := UI.PARCH, bcol := UI.MUTED, size := 19) -> VBoxContainer:
	var box := UI.vbox(0)
	box.custom_minimum_size = Vector2(width, 0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var a := UI.label(top, size, col)
	a.clip_text = true
	box.add_child(a)
	var b := UI.label(bottom, 13, bcol)
	b.clip_text = true
	box.add_child(b)
	return box

static func _line(v: VBoxContainer) -> HBoxContainer:
	var card := UI.card(6)
	var h := UI.hbox(8)
	card.add_child(h)
	v.add_child(card)
	return h

static func _buy_tab(w: Node, v: VBoxContainer, tid: int) -> void:
	var c: Campaign = w.c
	var t: Dictionary = c.towns[tid]
	var rows: Array = []
	var free := Cronache.capacity(c) - Cronache.cargo_count(c)
	for g in Borghi.GOODS:
		var best := Commercio.best_market(c, g, tid)
		var plan := {"n": 0, "cost": 0, "revenue": 0}
		if not best.is_empty():
			plan = Commercio.load_plan(c, tid, int(best["town"]), g, free, c.gold)
		var gain := int(plan["revenue"]) - int(plan["cost"])
		var spec: bool = (t.get("spec", []) as Array).has(g)
		if show_all or gain > 0 or spec:
			rows.append({"g": g, "best": best, "n": int(plan["n"]), "gain": gain, "spec": spec})
	rows.sort_custom(func(a, b): return a["gain"] > b["gain"] if a["gain"] != b["gain"] else a["spec"] and not b["spec"])
	var h0 := UI.hbox(8)
	var hint := UI.wrap(L.t("Comprate dove la merce abbonda, rivendete dove manca: ogni carico comprato alza il prezzo, ogni carico venduto lo abbassa."), 15, UI.MUTED)
	h0.add_child(hint)
	h0.add_child(UI.pill(L.t("Tutte le merci"), func():
		show_all = not show_all
		w._open_town(tid, "mercato"), show_all, 170, 44))
	v.add_child(h0)
	if rows.is_empty():
		v.add_child(UI.wrap(L.t("Qui non c'è nulla che convenga portare altrove, per quanto ne sapete. Visitate altri mercati e ascoltate i mercanti."), 18, UI.MUTED))
	for r in rows:
		var g: String = r["g"]
		var h := _line(v)
		var stock := int(float(t["stock"].get(g, 0.0)))
		var note := L.t("specialità del luogo") if r["spec"] else (L.t("qui manca") if (t.get("want", []) as Array).has(g) else "")
		if Cronache.weight(g) > 1:
			note += ("  ·  " if note != "" else "") + L.t("ingombro %d") % Cronache.weight(g)
		h.add_child(_cell(235, gname(g), note + _event_tag(t, g)))
		var price := Cronache.buy_price(c, t, g)
		var ver := _verdict(price, g)
		h.add_child(_cell(105, "%d" % price, L.t(ver[0]), ver[1], ver[1], 22))
		h.add_child(_cell(90, "%d" % stock, L.t("in piazza"), UI.PARCH, UI.MUTED, 18))
		var best: Dictionary = r["best"]
		if best.is_empty():
			h.add_child(_cell(300, L.t("nessun mercato noto"), "", UI.MUTED, UI.MUTED, 16))
		else:
			var to: String = c.towns[int(best["town"])]["name"]
			var bottom := L.t("%.1f giorni  ·  visto %s") % [float(best.get("days", 0.0)), _age(c, int(best["town"]))]
			if int(r["gain"]) > 0:
				h.add_child(_cell(300, L.t("a %s: +%d con %d carichi") % [to, int(r["gain"]), int(r["n"])], bottom, UI.GREEN, UI.MUTED, 17))
			else:
				h.add_child(_cell(300, L.t("a %s si vende a %d") % [to, int(best["price"])], bottom, UI.MUTED, UI.MUTED, 16))
		var gg := g
		for q in [1, 10]:
			var qq: int = q
			var b := UI.button("+%d" % q, func():
				w._say(Cronache.trade(c, t, gg, qq))
				w._open_town(tid, "mercato"), 66, 46)
			b.disabled = stock < 1 or Cronache.room_for(c, g) < 1 or c.gold < price
			h.add_child(b)
		var n := int(r["n"])
		var all := UI.button("+%d" % n if n > 0 else "+0", func():
			w._say(Cronache.trade(c, t, gg, n))
			w._open_town(tid, "mercato"), 76, 46)
		all.disabled = n <= 0
		all.tooltip_text = L.t("Il carico che conviene portare")
		h.add_child(all)

static func _sell_tab(w: Node, v: VBoxContainer, tid: int) -> void:
	var c: Campaign = w.c
	var t: Dictionary = c.towns[tid]
	var duty := Commercio.duty(c, t)
	if c.cargo.is_empty():
		v.add_child(UI.wrap(L.t("I carri sono vuoti."), 19, UI.MUTED))
		return
	if duty > 0.0:
		v.add_child(UI.wrap(L.t("Di nascosto: il contrabbandiere compra senza dazio e paga meglio; se vi colgono, merce sequestrata e multa."), 15, UI.MUTED))
	for g in c.cargo.keys():
		var gg: String = g
		var have := int(c.cargo[g])
		var h := _line(v)
		var cost := float(c.paid.get(g, 0.0))
		h.add_child(_cell(220, "%s  x %d" % [gname(g), have], (L.t("pagato %d a carico") % int(round(cost))) if cost > 0.0 else "", UI.BRASS))
		var price := Cronache.sell_price(c, t, g)
		var margin := price - int(round(cost))
		var col := UI.PARCH if cost <= 0.0 else (UI.GREEN if margin > 0 else UI.RED)
		var all := Cronache.quote(c, t, g, -have)
		h.add_child(_cell(150, "%d" % price, L.t("tutto: %d") % int(all["gold"]), col, UI.MUTED, 22))
		var best := Commercio.best_market(c, g, tid)
		if best.is_empty():
			h.add_child(_cell(260, "", "", UI.MUTED))
		else:
			var better := int(best["price"]) > price
			h.add_child(_cell(260, L.t("a %s: %d") % [c.towns[int(best["town"])]["name"], int(best["price"])],
				L.t("%.1f giorni  ·  visto %s") % [float(best.get("days", 0.0)), _age(c, int(best["town"]))], UI.GREEN if better else UI.MUTED, UI.MUTED, 17))
		for q in [1, 10]:
			var qq: int = q
			h.add_child(UI.button("-%d" % q, func():
				w._say(Cronache.trade(c, t, gg, -qq))
				w._open_town(tid, "mercato"), 64, 46))
		h.add_child(UI.button(L.t("Tutto"), func():
			w._say(Cronache.trade(c, t, gg, -have))
			w._open_town(tid, "mercato"), 82, 46))
		if duty > 0.0:
			var s := UI.button(L.t("Di nascosto"), func():
				w._say(Commercio.smuggle(c, t, gg, mini(10, have)))
				w._open_town(tid, "mercato"), 130, 46)
			s.tooltip_text = L.t("Fino a dieci carichi senza dazio")
			h.add_child(s)

static func _food_tab(w: Node, v: VBoxContainer, tid: int) -> void:
	var c: Campaign = w.c
	var t: Dictionary = c.towns[tid]
	var fp := Cronache.food_price(c, t)
	v.add_child(UI.label(L.t("Viveri: %d (bastano %d giorni)") % [c.food, c.food / maxi(1, Cronache.food_per_day(c))], 22, UI.BRASS))
	v.add_child(UI.wrap(L.t("Il pane segue il prezzo del grano: nelle pianure costa poco, in carestia moltissimo."), 16, UI.MUTED))
	for q in [20, 60, 200]:
		var qq: int = q
		w._row(v, "food", L.t("Compra %d viveri") % q, "%d" % int(ceil(q * fp)), func():
			if not Cronache.buy_food(c, qq, fp):
				w._toast(L.t("Oro insufficiente."))
			w._open_town(tid, "mercato"), c.gold >= int(ceil(q * fp)), 130)

static func _carry_tab(w: Node, v: VBoxContainer, tid: int) -> void:
	var c: Campaign = w.c
	var packs := Cronache.capacity(c) - c.mules * int(Commercio.BEASTS["mulo"]["room"]) - c.wagons * int(Commercio.BEASTS["carro"]["room"])
	v.add_child(UI.label(L.t("Potete portare %d carichi: %d a spalla, %d sui muli, %d sui carri.") % [Cronache.capacity(c), packs,
		c.mules * int(Commercio.BEASTS["mulo"]["room"]), c.wagons * int(Commercio.BEASTS["carro"]["room"])], 20, UI.BRASS))
	v.add_child(UI.label(L.t("Bestie e carovane costano %d fiorini al giorno.  ·  I carri rallentano la marcia del %d%%.") % [Commercio.transport_keep(c), int(round(minf(0.24, c.wagons * 0.03) * 100.0))], 17, UI.MUTED))
	for kind in Commercio.BEASTS:
		var k: String = kind
		var b: Dictionary = Commercio.BEASTS[k]
		var h := _line(v)
		h.add_child(_cell(230, "%s  x %d" % [L.t(b["name"]), Commercio.beasts(c, k)], L.t("al massimo %d") % Commercio.beast_limit(c, k), UI.BRASS, UI.MUTED, 21))
		var d := _cell(420, L.t(b["desc"]), L.t("costa %d, mantenerlo %d al giorno") % [int(b["cost"]), int(b["keep"])], UI.PARCH, UI.MUTED, 17)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(d)
		var buy := UI.button(L.t("Compra") + "  %d" % int(b["cost"]), func():
			w._say(Commercio.buy_beast(c, k))
			w._open_town(tid, "mercato"), 170, 48)
		buy.disabled = c.gold < int(b["cost"]) or Commercio.beasts(c, k) >= Commercio.beast_limit(c, k)
		h.add_child(buy)
		var sell := UI.button(L.t("Vendi") + "  %d" % (int(b["cost"]) / 2), func():
			w._say(Commercio.sell_beast(c, k))
			w._open_town(tid, "mercato"), 150, 48)
		sell.disabled = Commercio.beasts(c, k) <= 0
		h.add_child(sell)

static func _caravan_tab(w: Node, v: VBoxContainer, tid: int) -> void:
	var c: Campaign = w.c
	var mine := Regno.own_caravans(c)
	v.add_child(UI.label(L.t("Carovane del clan: %d di %d") % [mine.size(), Regno.caravan_limit(c)], 20, UI.BRASS))
	for p in mine:
		var pid := int(p["id"])
		var h := _line(v)
		var to: String = c.towns[int(p.get("goal_id", 0))]["name"]
		var load := (L.t("Porta %d carichi di %s a %s") % [int(p.get("qty", 0)), gname(p.get("good", "grano")).to_lower(), to]) if int(p.get("qty", 0)) > 0 else (L.t("Viaggia scarica verso %s") % to)
		var left := _cell(520, load, L.t("%d viaggi  ·  guadagno %d  ·  capitale %d") % [int(p.get("trips", 0)), int(p.get("earned", 0)), int(p.get("capital", 600))], UI.PARCH, UI.MUTED, 18)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(left)
		h.add_child(UI.button(L.t("Richiama"), func():
			w._say(Regno.dismiss_caravan(c, pid))
			w._open_town(tid, "mercato"), 150, 46))
	if mine.size() >= Regno.caravan_limit(c):
		v.add_child(UI.wrap(L.t("Per mantenerne altre deve crescere il rango del clan."), 16, UI.MUTED))
		return
	v.add_child(UI.section(L.t("Una nuova carovana")))
	var cr := UI.hbox(6)
	cr.add_child(_cell(110, L.t("Capitale"), L.t("per le merci")))
	for k in Regno.CARAVAN_CAPITAL.size():
		var kk: int = k
		cr.add_child(UI.pill("%d" % Regno.CARAVAN_CAPITAL[k], func():
			capital = kk
			w._open_town(tid, "mercato"), capital == k, 110, 46))
	v.add_child(cr)
	var er := UI.hbox(6)
	er.add_child(_cell(110, L.t("Scorta"), L.t("contro i briganti")))
	for k in 3:
		var kk2: int = k
		var name: String = ["9 uomini", "19 uomini", "33 uomini"][k]
		er.add_child(UI.pill(L.t(name) + ("  +%d" % Regno.CARAVAN_GUARDS[k] if k > 0 else ""), func():
			escort = kk2
			w._open_town(tid, "mercato"), escort == k, 160, 46))
	v.add_child(er)
	var known := Commercio.routes(c, 3, tid, Commercio.caravan_room(c), Regno.CARAVAN_CAPITAL[capital])
	if route_pick >= known.size():
		route_pick = -1
	var rr := HFlowContainer.new()
	rr.add_theme_constant_override("h_separation", 6)
	rr.add_theme_constant_override("v_separation", 6)
	rr.add_child(UI.pill(L.t("Decide il capocarovana"), func():
		route_pick = -1
		w._open_town(tid, "mercato"), route_pick < 0, 230, 46))
	for k in known.size():
		var kk3: int = k
		var r: Dictionary = known[k]
		rr.add_child(UI.pill(L.t("%s a %s  +%d") % [gname(r["good"]), c.towns[int(r["to"])]["name"], int(r["profit"])], func():
			route_pick = kk3
			w._open_town(tid, "mercato"), route_pick == k, 0, 46))
	v.add_child(rr)
	var cost := Regno.caravan_cost(Regno.CARAVAN_CAPITAL[capital], escort)
	var go := UI.primary(L.t("Fonda la carovana") + "  %d" % cost, func():
		var route := {}
		if route_pick >= 0:
			var r: Dictionary = known[route_pick]
			route = {"a": tid, "b": int(r["to"]), "good": r["good"]}
		w._say(Regno.own_caravan(c, tid, Regno.CARAVAN_CAPITAL[capital], escort, route))
		w._open_town(tid, "mercato"), 360, 54)
	go.disabled = c.gold < cost
	v.add_child(go)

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

const PORT_TABS := [["passaggio", "Passaggio"], ["nave", "La vostra nave"], ["carte", "Carte nautiche"]]
static var port_tab := "passaggio"

static func _port(w: Node, v: VBoxContainer, tid: int) -> void:
	var c: Campaign = w.c
	var t: Dictionary = c.towns[tid]
	# the menu of a town is open: the company is on its quays
	var me := c.me()
	if Mare.at_port(c) != t:
		me["x"] = float(t["x"]) + 3.0
		me["y"] = float(t["y"]) + 3.0
		me["tx"] = me["x"]
		me["ty"] = me["y"]
	w._tabs(v, PORT_TABS, port_tab, func(k: String):
		port_tab = k
		w._open_town(tid, "porto"))
	match port_tab:
		"nave": _own_ship(w, v, tid)
		"carte": _charts(w, v, tid)
		_: _passage(w, v, tid)

static func _passage(w: Node, v: VBoxContainer, tid: int) -> void:
	var c: Campaign = w.c
	var t: Dictionary = c.towns[tid]
	if Eventi.sea_closed(c):
		v.add_child(UI.wrap(L.t("La tempesta tiene le navi in porto. Si salperà quando il mare si calma."), 19, UI.RED.lightened(0.3)))
		return
	var own := Mare.near_ship(c)
	if own:
		v.add_child(UI.wrap(L.t("La vostra nave è all'ancora: si salpa senza nolo, verso questi porti o toccando una costa sull'atlante."), 17, UI.MUTED))
	else:
		v.add_child(UI.wrap(L.t("Un capitano porta la compagnia, i cavalli e i carri in un altro porto. In inverno le burrasche allungano il viaggio; i pirati preferiscono le compagnie piccole."), 17, UI.MUTED))
	var here := Vector2(t["x"], t["y"])
	for b in Mare.destinations(c):
		var bb: Dictionary = b
		var li := int(b.get("land", 0))
		var seen := Mare.known(c, Vector2(b["x"], b["y"]))
		var hostile: bool = c.hostile_to_player(b["f"]) and b["f"] != "player"
		var length := Mare.length(Mare.route(c, here, Vector2(b["x"], b["y"])))
		var days := L.t("%d giorni di mare") % Mare.days_for(c, length, str(c.ship["kind"]) if own else "")
		var label := ""
		if seen:
			label = "%s  ·  %s  ·  %s" % [b["name"], L.faction_name(b["f"]) if b["f"] != "player" else L.t("vostro"), days]
			if li != int(t.get("land", 0)):
				label += "  ·  " + L.t(Mappa.LANDS[li]["name"])
		else:
			label = "%s  ·  %s" % [L.t("Un porto di terre sconosciute"), days]
		if hostile:
			label += "  ·  " + L.t("porto nemico")
		var cost := Mare.fare(c, length)
		var ready: bool = length > 0.0 and (own or (not hostile and c.gold >= cost))
		w._row(v, "ship" if li != int(t.get("land", 0)) else "flag", label, L.t("Salpa") if own else "%d" % cost, func():
			var why := Mare.sail_own(c, Vector2(bb["x"], bb["y"])) if own else Mare.sail(c, int(bb["id"]))
			if why != "":
				w._say(why)
				return
			w._close()
			w.set_sail(), ready, 120)

static func _own_ship(w: Node, v: VBoxContainer, tid: int) -> void:
	var c: Campaign = w.c
	if c.ship.is_empty():
		v.add_child(UI.wrap(L.t("Con una nave vostra salpate quando volete, verso qualsiasi costa, senza chiedere nolo né permesso. Costa la paga dell'equipaggio ogni giorno."), 17, UI.MUTED))
		for k in Mare.SHIPS:
			var kind: String = k
			var sd: Dictionary = Mare.SHIPS[k]
			var cost := Mare.price(c, kind)
			w._row(v, "ship", "%s  ·  %s  ·  %s" % [L.t(sd["name"]), L.t("fino a %d uomini") % int(sd["hold"]), L.t("%d fiorini al giorno") % int(sd["keep"])], "%d" % cost, func():
				w._say(Mare.buy(c, kind))
				Game.save_campaign()
				w._open_town(tid, "porto"), c.gold >= cost, 120)
		return
	var sd2: Dictionary = Mare.SHIPS[str(c.ship["kind"])]
	v.add_child(UI.label("%s  ·  %s  ·  %s" % [L.t(sd2["name"]), L.t("fino a %d uomini") % int(sd2["hold"]), L.t("%d fiorini al giorno") % int(sd2["keep"])], 19, UI.PARCH))
	if c.men(c.me()) > int(sd2["hold"]):
		v.add_child(UI.wrap(L.t("La compagnia è troppo grande per la vostra nave."), 17, UI.RED.lightened(0.3)))
	if Mare.near_ship(c):
		w._row(v, "coin", L.t("Vendi la nave"), "%d" % (Mare.price(c, str(c.ship["kind"])) / 2), func():
			w._say(Mare.sell(c))
			Game.save_campaign()
			w._open_town(tid, "porto"), true, 120)
	else:
		var fee := Mare.fetch_cost(c)
		w._row(v, "ship", L.t("La nave è ormeggiata altrove: un equipaggio può portarvela qui."), "%d" % fee, func():
			w._say(Mare.fetch(c))
			Game.save_campaign()
			w._open_town(tid, "porto"), c.gold >= fee, 120)

static func _charts(w: Node, v: VBoxContainer, tid: int) -> void:
	var c: Campaign = w.c
	v.add_child(UI.wrap(L.t("I piloti vendono le carte delle terre che non avete visto: città, porti e regni compaiono sull'atlante."), 17, UI.MUTED))
	for li in Mappa.LANDS.size():
		var land: int = li
		var have := Mare.charted(c, li)
		var name := L.t(Mappa.LANDS[li]["name"])
		if have >= 0.95:
			w._row(v, "scroll", name, L.t("Nota"), func(): pass, false, 120)
			continue
		var cost := Mare.chart_cost(c, li)
		w._row(v, "scroll", "%s  ·  %s" % [name, L.t("nota al %d%%") % int(have * 100.0)], "%d" % cost, func():
			w._say(Mare.buy_chart(c, land))
			Game.save_campaign()
			w._open_town(tid, "porto"), c.gold >= cost, 120)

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
