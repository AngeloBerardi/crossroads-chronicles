class_name Libro
extends Control
## The captain's book: character, inventory, troops, quests, clan, realm and encyclopedia,
## full screen over the campaign map with a tab bar on top. Built in code, rebuilt after every action.

const TABS := [["personaggio", "person", "Personaggio"], ["inventario", "bag", "Inventario"], ["truppe", "people", "Truppe"],
	["missioni", "scroll", "Missioni"], ["mercante", "coin", "Mercante"], ["clan", "flag", "Clan"], ["regno", "castle", "Regno"], ["enciclopedia", "book", "Enciclopedia"]]

var c: Campaign
var ws: Node
var tab := "personaggio"
var sub := ""
var town := -1              # armourer / forge of this town when opened from a town
var sel_skill := "comando"
var sel_item := ""
var filter := "tutto"
var search := ""
var scroll_keep := {}

func setup(p_ws: Node, p_tab: String, p_sub := "", p_town := -1) -> void:
	ws = p_ws
	c = Game.campaign
	tab = p_tab
	sub = p_sub
	town = p_town

func _ready() -> void:
	theme = UI.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_refresh()
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.18)

func _refresh() -> void:
	for ch in get_children():
		ch.queue_free()
	var bg := Panel.new()
	bg.add_theme_stylebox_override("panel", Ornate.panel(0))
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := UI.vbox(10)
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 30; root.offset_right = -30; root.offset_top = 22; root.offset_bottom = -20
	# --- top bar: tabs, purse, close
	var top := UI.hbox(6)
	root.add_child(top)
	for t in TABS:
		var key: String = t[0]
		var badge := ""
		if key == "personaggio" and (Eroe.open_perks(c) > 0 or int(c.hero.get("fp", 0)) > 0 or int(c.hero.get("ap", 0)) > 0):
			badge = "!"
		if key == "truppe" and _promotable() > 0:
			badge = str(_promotable())
		var b := _tab_button(t[1], L.t(t[2]), key == tab, badge, func():
			tab = key
			sub = ""
			_refresh())
		top.add_child(b)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	top.add_child(UI.stat("coin", str(c.gold)))
	var x := UI.icon_button("x", func(): ws.close_book(), 56, L.t("Chiudi"))
	top.add_child(x)
	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	match tab:
		"personaggio": _personaggio(body)
		"inventario": _inventario(body)
		"truppe": _truppe(body)
		"missioni": _missioni(body)
		"mercante": LibroMercante.build(self, body)
		"clan": _clan(body)
		"regno": _regno(body)
		"enciclopedia": _enciclopedia(body)

func _tab_button(glyph: String, text: String, active: bool, badge: String, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(126, 56)
	b.add_theme_stylebox_override("normal", UI.grad_box(Color(1.0, 0.86, 0.5), UI.BRASS_D, Color(1, 0.93, 0.7), 12, 1, 0) if active else UI.grad_box(Color(0.16, 0.13, 0.1, 0.9), Color(0.05, 0.04, 0.035, 0.9), UI.LINE, 12, 1, 0))
	b.add_theme_stylebox_override("hover", UI.grad_box(Color(0.3, 0.24, 0.16, 0.95), Color(0.1, 0.08, 0.06, 0.95), UI.BRASS, 12, 1, 0))
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	UI.juice(b)
	var h := UI.hbox(6)
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8; h.offset_right = -6
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(h)
	var g := Glyph.new()
	g.kind = glyph
	g.col = UI.PARCH
	g.custom_minimum_size = Vector2(30, 30)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(g)
	var l := UI.label(text, 14, UI.INK if active else UI.PARCH)
	if active:
		l.add_theme_constant_override("outline_size", 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(l)
	if badge != "":
		var bd := UI.chip(badge, UI.RED, 13)
		bd.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		bd.offset_left = -30; bd.offset_top = 3; bd.offset_right = -3
		UI.pulse(bd, 0.12, 1.2)
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(bd)
	return b

## columns that share the body; widths in px (0 = fill)
func _columns(body: Control, widths: Array) -> Array:
	var h := UI.hbox(12)
	body.add_child(h)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var out: Array = []
	for w in widths:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", Ornate.inset(16))
		if float(w) > 0.0:
			card.custom_minimum_size = Vector2(w, 0)
		else:
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(card)
		var sc := Pager.new()
		card.add_child(sc)
		var v := UI.vbox(8)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(v)
		out.append(v)
	return out

func _row(v: VBoxContainer, glyph: String, title: String, detail: String, btn: String, cb: Callable, enabled := true, bw := 150.0, title_col := UI.PARCH) -> HBoxContainer:
	var h := UI.hbox(10)
	if glyph != "":
		h.add_child(UI.medal(glyph, 42))
	var tv := UI.vbox(0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tl := UI.label(title, 19, title_col)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(tl)
	if detail != "":
		tv.add_child(UI.wrap(detail, 15, UI.MUTED))
	h.add_child(tv)
	if btn != "":
		var b := UI.button(btn, cb, bw, 46)
		b.disabled = not enabled
		b.add_theme_font_size_override("font_size", 17)
		h.add_child(b)
	v.add_child(h)
	return h

func _say(t: String) -> void:
	if t != "":
		ws.say(L.t(t))
	else:
		Sfx.play("drum", 0.4)

func _sub_tabs(v: Control, tabs: Array, cur: String, cb: Callable) -> void:
	var h := UI.hbox(6)
	for t in tabs:
		var key: String = t[0]
		h.add_child(UI.pill(L.t(t[1]), func(): cb.call(key), key == cur, 0, 42))
	v.add_child(h)

func _promotable() -> int:
	var n := 0
	for r in c.me()["regs"]:
		if Mondo.can_promote(r):
			n += 1
	return n

# ================================================================ character
func _personaggio(body: Control) -> void:
	if sub != "abilita":
		_talenti(body)
		return
	var cols := _columns(body, [400, 0])
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	var h := c.hero
	_sub_tabs(left, [["talenti", "Talenti"], ["abilita", "Abilità"]], "abilita", func(k):
		sub = k
		_refresh())
	left.add_child(UI.label(str(h["name"]), 30, UI.BRASS))
	left.add_child(UI.label(L.t("Livello %d") % int(h["lvl"]) + "  ·  " + L.t(str(h.get("origin", "")).capitalize()), 19, UI.MUTED))
	left.add_child(UI.bar(int(h["xp"]), c.xp_next(), UI.BRASS, 10))
	left.add_child(UI.label(L.t("Esperienza %d / %d") % [int(h["xp"]), c.xp_next()], 15, UI.MUTED))
	var pts := UI.hbox(8)
	pts.add_child(UI.chip(L.t("Punti attributo: %d") % int(h.get("ap", 0)), UI.BRASS if int(h.get("ap", 0)) > 0 else UI.MUTED))
	pts.add_child(UI.chip(L.t("Punti focus: %d") % int(h.get("fp", 0)), UI.BRASS if int(h.get("fp", 0)) > 0 else UI.MUTED))
	left.add_child(pts)
	left.add_child(UI.wrap(L.t("Le abilità crescono facendo: combattere, viaggiare, commerciare, governare. Il focus alza il limite e la velocità di apprendimento; ogni tre livelli arriva un punto attributo."), 15, UI.MUTED))
	left.add_child(UI.section(L.t("Tratti")))
	for t in Eroe.TRAITS:
		var tv := Eroe.trait_val(c, t)
		left.add_child(UI.label(L.t(Eroe.trait_label(c, t)), 17, UI.GREEN.lightened(0.3) if tv > 0 else (UI.RED.lightened(0.3) if tv < 0 else UI.MUTED)))
	# selected skill: description and perks
	var sk := sel_skill
	left.add_child(UI.section(L.t(Eroe.SKILL_NAME[sk])))
	left.add_child(UI.wrap(L.t(Eroe.SKILL_DESC[sk]), 16, UI.PARCH))
	left.add_child(UI.label(L.t("Livello %d  ·  limite di apprendimento %d  ·  ritmo x%.1f") % [Eroe.sk(c, sk), Eroe.limit(c, sk), Eroe.rate(c, sk)], 15, UI.MUTED))
	# attributes and skills
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(grid)
	for at in Eroe.ATTR:
		var a: String = at
		var card := UI.card(10, Color(0, 0, 0, 0.25))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var v := UI.vbox(6)
		card.add_child(v)
		var hh := UI.hbox(8)
		hh.add_child(UI.label(L.t(Eroe.ATTR_NAME[a]), 21, UI.BRASS))
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hh.add_child(sp)
		hh.add_child(UI.label(str(Eroe.attr(c, a)), 24, UI.PARCH))
		if int(h.get("ap", 0)) > 0 and Eroe.attr(c, a) < 10:
			hh.add_child(UI.icon_button("plus", func():
				Eroe.add_attr(c, a)
				_refresh(), 40))
		v.add_child(hh)
		for s in Eroe.ATTR[a]:
			var sn: String = s
			var row := UI.hbox(6)
			var nb := UI.button(L.t(Eroe.SKILL_NAME[s]), func():
				sel_skill = sn
				_refresh(), 150, 40)
			nb.add_theme_font_size_override("font_size", 16)
			if sn == sel_skill:
				nb.add_theme_stylebox_override("normal", UI.sb(Color(UI.BRASS, 0.3), UI.BRASS, 1, 8))
			row.add_child(nb)
			var bv := UI.vbox(2)
			bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			bv.add_child(UI.bar(Eroe.sk(c, s), 300, UI.BRASS, 8))
			var fd := ""
			for k in 5:
				fd += "|" if k < Eroe.focus(c, s) else "."
			bv.add_child(UI.label("%d   focus %s" % [Eroe.sk(c, s), fd], 14, UI.MUTED))
			row.add_child(bv)
			if int(h.get("fp", 0)) > 0 and Eroe.focus(c, s) < mini(5, Eroe.attr(c, a) + 1):
				row.add_child(UI.icon_button("plus", func():
					Eroe.add_focus(c, sn)
					_refresh(), 38))
			v.add_child(row)

## the four branches of talents, one column each; a level buys one point
func _talenti(body: Control) -> void:
	var cols := _columns(body, [300, 0, 0, 0, 0])
	var left: VBoxContainer = cols[0]
	var h := c.hero
	_sub_tabs(left, [["talenti", "Talenti"], ["abilita", "Abilità"]], "talenti", func(k):
		sub = k
		_refresh())
	var top := UI.hbox(10)
	top.add_child(UI.medal("portrait", 64, UI.BRASS, Color(0.17, 0.22, 0.26)))
	var tv := UI.vbox(0)
	tv.add_child(UI.title(str(h["name"]), 22, UI.BRASS))
	tv.add_child(UI.label(L.t("Livello %d") % int(h["lvl"]), 16, UI.MUTED))
	top.add_child(tv)
	left.add_child(top)
	left.add_child(UI.bar(int(h["xp"]), c.xp_next(), UI.BRASS, 8))
	left.add_child(UI.label(L.t("Esperienza %d / %d") % [int(h["xp"]), c.xp_next()], 14, UI.MUTED))
	var pts := Capitano.points(c)
	left.add_child(UI.ichip("star", L.t("Punti talento: %d") % pts, UI.BRASS if pts > 0 else UI.MUTED))
	left.add_child(UI.wrap(L.t("Ogni livello porta un punto. Una riga si apre con i punti già spesi nello stesso ramo (3, 6 e 10 per l'ultima). Si sale di livello vincendo battaglie, compiendo incarichi e facendo crescere le abilità."), 14, UI.MUTED))
	left.add_child(UI.section(L.t("Cosa vale adesso")))
	var lines := [["men", "Uomini al seguito: %d" % Truppe.cap(c)], ["train", "Addestramento al giorno: +%d a testa" % int(Eroe.fx(c, "train"))],
		["tier", "Gradi aperti: fino al %d" % (5 if Eroe.fx(c, "tier5") > 0 else (4 if Eroe.fx(c, "tier4") > 0 else 3))]]
	for ln in lines:
		left.add_child(UI.label(L.t(ln[1]), 15, UI.PARCH))
	for bi in Capitano.BRANCHES.size():
		var br: String = Capitano.BRANCHES[bi]
		var col: VBoxContainer = cols[bi + 1]
		var bh := UI.hbox(8)
		bh.add_child(UI.medal(Capitano.BRANCH_ICON[br], 44))
		var bv := UI.vbox(0)
		bv.add_child(UI.title(L.t(Capitano.BRANCH_NAME[br]), 16, UI.BRASS))
		bv.add_child(UI.label(L.t("%d punti") % Capitano.spent(c, br), 13, UI.MUTED))
		bh.add_child(bv)
		col.add_child(bh)
		col.add_child(UI.wrap(L.t(Capitano.BRANCH_DESC[br]), 13, UI.MUTED))
		var rows := Capitano.rows(br)
		for ri in rows.size():
			var open := Capitano.row_open(c, br, ri)
			if ri > 0:
				col.add_child(UI.label(L.t("dopo %d punti") % Capitano.ROW_AT[ri], 12, UI.BRASS if open else UI.MUTED))
			for id in rows[ri]:
				var tid: String = id
				var d: Array = Capitano.TAL[tid]
				var rk := Capitano.rank(c, tid)
				var b := Button.new()
				b.focus_mode = Control.FOCUS_NONE
				b.custom_minimum_size = Vector2(0, 76)
				var st := "active" if rk > 0 else ("hover" if Capitano.can_take(c, tid) else "disabled")
				b.add_theme_stylebox_override("normal", Ornate.card(st, 6))
				b.add_theme_stylebox_override("hover", Ornate.card("hover", 6))
				b.add_theme_stylebox_override("pressed", Ornate.card("pressed", 6))
				b.add_theme_stylebox_override("disabled", Ornate.card(st, 6))
				b.disabled = not Capitano.can_take(c, tid)
				b.pressed.connect(func():
					if Capitano.take(c, tid):
						Sfx.play("horn", 0.6)
					_refresh())
				UI.juice(b)
				var inner := UI.vbox(0)
				inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				inner.offset_left = 10; inner.offset_right = -8; inner.offset_top = 6; inner.offset_bottom = -4
				inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var nl := UI.label("%s  %d/%d" % [L.t(d[2]), rk, int(d[4])], 15, UI.BRASS.lightened(0.35) if rk > 0 else (UI.PARCH if open else UI.MUTED))
				if UI.BOLD:
					nl.add_theme_font_override("font", UI.BOLD)
				nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				inner.add_child(nl)
				var dl := UI.wrap(L.t(d[3]), 12, UI.MUTED)
				dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				inner.add_child(dl)
				b.add_child(inner)
				col.add_child(b)

# ================================================================ inventory
func _inventario(body: Control) -> void:
	if sub == "":
		sub = "bottega" if town >= 0 else "salmerie"
	var cols := _columns(body, [470, 360, 0])
	var left: VBoxContainer = cols[0]
	var mid: VBoxContainer = cols[1]
	var right: VBoxContainer = cols[2]
	var tabs := [["salmerie", "Salmerie"]]
	if town >= 0:
		tabs = [["bottega", "Armaiolo"], ["salmerie", "Salmerie"], ["fucina", "Fucina"]]
	_sub_tabs(left, tabs, sub, func(k):
		sub = k
		_refresh())
	var fh := UI.hbox(4)
	for f in [["tutto", "Tutto"], ["armi", "Mischia"], ["tiro", "Tiro"], ["armature", "Armature"], ["cavalli", "Cavalli"]]:
		var fk: String = f[0]
		fh.add_child(UI.pill(L.t(f[1]), func():
			filter = fk
			_refresh(), filter == fk, 0, 36))
	left.add_child(fh)
	match sub:
		"bottega":
			var t: Dictionary = c.towns[town]
			var st := Armeria.shop(c, town)
			left.add_child(UI.label(L.t("Armaiolo di %s  ·  merce nuova ogni settimana") % t["name"], 15, UI.MUTED))
			var ids := st.keys()
			ids.sort_custom(func(a, b): return int(Armeria.item(a)["p"]) < int(Armeria.item(b)["p"]))
			for id in ids:
				if not _pass_filter(id):
					continue
				var iid: String = id
				var pr := Armeria.buy_price(c, t, id)
				var hrow := _row(left, _item_glyph(id), _item_title(id) + ("  x%d" % int(st[id]) if int(st[id]) > 1 else ""), Armeria.stat_line(id), L.t("Compra") + " %d" % pr, func():
					_say(Armeria.buy(c, town, iid))
					sel_item = iid
					_refresh(), c.gold >= pr, 140)
				_selectable(hrow, iid)
			if ids.is_empty():
				left.add_child(UI.label(L.t("Bottega vuota."), 18, UI.MUTED))
		"fucina":
			left.add_child(UI.wrap(L.t("Con ferro (dal mercato) e fiorini il capitano forgia armi. Più sale Forgiare, meno costa e più si può fare. Le armi vecchie si fondono in ferro."), 15, UI.MUTED))
			left.add_child(UI.label(L.t("Ferro nei carri: %d  ·  Forgiare %d") % [int(c.cargo.get("ferro", 0)), Eroe.sk(c, "forgiare")], 17, UI.BRASS))
			for id in Armeria.forgeable(c):
				var iid: String = id
				var fc := Armeria.forge_cost(c, id)
				_row(left, "anvil", _item_title(id), Armeria.stat_line(id) + "\n" + L.t("Costo: %d fiorini e %d ferro") % [int(fc["gold"]), int(fc["ferro"])], L.t("Forgia"), func():
					_say(Armeria.forge(c, iid))
					_refresh(), c.gold >= int(fc["gold"]) and int(c.cargo.get("ferro", 0)) >= int(fc["ferro"]), 120)
			left.add_child(UI.section(L.t("Fondi")))
			for id in c.inv.keys():
				if Armeria.is_weapon(id):
					var iid: String = id
					_row(left, "anvil", _item_title(id) + "  x%d" % int(c.inv[id]), L.t("Rende %d ferro") % maxi(1, int(Armeria.item(id)["t"])), L.t("Fondi"), func():
						_say(Armeria.smelt(c, iid))
						_refresh(), true, 110)
		_:
			left.add_child(UI.label(L.t("Peso %.0f / %.0f kg") % [Armeria.stores_weight(c), Armeria.carry(c)], 16, UI.RED.lightened(0.3) if Armeria.load_mult(c) < 1.0 else UI.MUTED))
			if c.inv.is_empty():
				left.add_child(UI.wrap(L.t("Le salmerie sono vuote. Il bottino delle battaglie e gli acquisti dall'armaiolo finiscono qui."), 17, UI.MUTED))
			var ids := c.inv.keys()
			ids.sort_custom(func(a, b): return int(Armeria.item(a).get("p", 0)) > int(Armeria.item(b).get("p", 0)))
			for id in ids:
				if not _pass_filter(id):
					continue
				var iid: String = id
				var hrow := _row(left, _item_glyph(id), _item_title(id) + "  x%d" % int(c.inv[id]), Armeria.stat_line(id), L.t("Indossa"), func():
					_say(Armeria.equip(c, iid))
					sel_item = iid
					_refresh(), true, 110)
				if town >= 0:
					var sp := Armeria.sell_price(c, id)
					var sb := UI.button(L.t("Vendi") + " %d" % sp, func():
						_say(Armeria.sell(c, town, iid))
						_refresh(), 110, 46)
					sb.add_theme_font_size_override("font_size", 17)
					hrow.add_child(sb)
				_selectable(hrow, iid)
	# --- paper doll
	mid.add_child(UI.label(L.t("Equipaggiamento"), 22, UI.BRASS))
	mid.add_child(UI.label(L.t("Tocca uno slot per togliere il pezzo."), 14, UI.MUTED))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	mid.add_child(g)
	for s in Armeria.SLOTS:
		var sl: String = s
		var id := str(c.gear.get(s, ""))
		var it := Armeria.item(id)
		var b := Button.new()
		b.custom_minimum_size = Vector2(166, 62)
		b.clip_text = true
		b.text = (L.t(Armeria.SLOT_NAME[s]) + "\n" + (L.t(it["n"]) if not it.is_empty() else "—"))
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_stylebox_override("normal", UI.sb(Color(0, 0, 0, 0.35) if it.is_empty() else Color(UI.BRASS, 0.15 + 0.05 * int(it["t"])), UI.LINE, 1, 8, 6))
		b.pressed.connect(func():
			Sfx.play("click")
			Armeria.unequip(c, sl)
			_refresh())
		g.add_child(b)
	# --- stats
	var m := Armeria.captain_mods(c)
	var cap: Dictionary = DB.CAPTAIN
	var arm := Armeria.armour(c)
	right.add_child(UI.label(L.t("Il capitano in battaglia"), 22, UI.BRASS))
	var sg := GridContainer.new()
	sg.columns = 2
	sg.add_theme_constant_override("h_separation", 18)
	right.add_child(sg)
	var stats := [["Vita", int(float(cap["hp"]) + float(m["hp"]))], ["Armatura", "%.1f" % (float(cap["armor"]) + float(m["armor"]))],
		["Attacco", "%.1f" % (float(cap["atk"]) + float(m["atk"]))], ["Difesa", "%.1f" % (float(cap["def"]) + float(m["def"]))],
		["Danno", "%.1f" % (float(cap["dmg"]) + float(m["dmg"]))], ["Velocità", "%.1f" % (float(cap["spd"]) + float(m["spd"]))],
		["Carica", int(float(cap["charge"]) + float(m["charge"]))], ["Tiro", ("%d  ·  %d m" % [int(m["mdmg"]), int(m["rng"])]) if m.has("rng") else "—"],
		["Testa", arm["testa"]], ["Corpo", arm["corpo"]], ["Mani", arm["mani"]], ["Gambe", arm["gambe"]],
		["Peso addosso", "%.1f kg" % Armeria.gear_weight(c)]]
	for st in stats:
		sg.add_child(UI.label(L.t(st[0]), 17, UI.MUTED))
		sg.add_child(UI.label(str(st[1]), 18, UI.PARCH))
	if sel_item != "" and Armeria.ITEMS.has(sel_item):
		right.add_child(UI.section(L.t("Pezzo scelto")))
		right.add_child(UI.label(_item_title(sel_item), 20, UI.BRASS))
		right.add_child(UI.wrap(Armeria.stat_line(sel_item), 16))
		var slot := Armeria.slot_for(sel_item)
		var cur := str(c.gear.get(slot if slot != "arma" else "arma1", ""))
		if cur != "" and cur != sel_item:
			right.add_child(UI.wrap(L.t("Ora indossi: ") + _item_title(cur) + "\n" + Armeria.stat_line(cur), 15, UI.MUTED))
	right.add_child(UI.section(L.t("Carri")))
	right.add_child(UI.label(L.t("Viveri: %d (bastano %d giorni)") % [c.food, c.food / maxi(1, Cronache.food_per_day(c))], 16))
	var goods := ""
	for gk in c.cargo:
		goods += "%s %d   " % [L.t(str(gk).capitalize()), int(c.cargo[gk])]
	right.add_child(UI.wrap(L.t("Merci: ") + (goods if goods != "" else L.t("nessuna")) + "  (%d / %d)" % [Cronache.cargo_count(c), Cronache.capacity(c)], 16))

func _pass_filter(id: String) -> bool:
	if filter == "tutto":
		return true
	return Armeria.item(id).get("k", "") in Armeria.CAT.get(filter, [])

func _item_title(id: String) -> String:
	var it := Armeria.item(id)
	var stars := ""
	for k in int(it.get("t", 1)):
		stars += "*"
	return L.t(it.get("n", id)) + "  " + stars

func _item_glyph(id: String) -> String:
	match Armeria.item(id).get("k", ""):
		"spada", "ascia", "mazza", "spadone": return "sword"
		"lancia", "alabarda": return "spear"
		"arco", "balestra", "frecce", "dardi", "giavellotto": return "bow"
		"scudo": return "shield"
		"elmo": return "helm"
		"cavallo", "bardatura": return "horse"
	return "hold"

func _selectable(row: Control, id: String) -> void:
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.gui_input.connect(func(e: InputEvent):
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
			sel_item = id
			_refresh())

# ================================================================ troops
func _truppe(body: Control) -> void:
	Truppe.normalize(c)
	if sub == "albero":
		_albero(body)
		return
	var cols := _columns(body, [0, 400])
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	var m := c.me()
	_sub_tabs(left, [["", "La compagnia"], ["albero", "Albero delle truppe"]], sub, func(k):
		sub = k
		_refresh())
	var head := UI.hbox(10)
	head.add_child(UI.title(L.t("Uomini %d / %d") % [Truppe.men(c), Truppe.cap(c)], 22, UI.BRASS))
	var capb := UI.bar(Truppe.men(c), Truppe.cap(c), UI.BRASS, 8)
	capb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	capb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(capb)
	left.add_child(head)
	left.add_child(UI.label(L.t("Livello del capitano, talenti di Condotta e rango del clan portano più uomini."), 13, UI.MUTED))
	for k in m["regs"].size():
		var r: Dictionary = m["regs"][k]
		var idx: int = k
		var t: String = r["type"]
		var u := DB.unit(t)
		var card := UI.card(10)
		left.add_child(card)
		var v := UI.vbox(4)
		card.add_child(v)
		var hh := UI.hbox(10)
		hh.add_child(UI.medal(Glyph.for_unit(t), 46))
		var tv := UI.vbox(1)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nh := UI.hbox(6)
		nh.add_child(UI.label("%s  ×%d" % [L.unit_name(t), int(r["men"])], 20))
		for st in Truppe.tier(t):
			var sg := Glyph.new()
			sg.kind = "star"
			sg.custom_minimum_size = Vector2(16, 16)
			sg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			nh.add_child(sg)
		tv.add_child(nh)
		tv.add_child(UI.label(L.t("%s  ·  paga %d al giorno  ·  vita %d  att %d  dif %d  danno %d  ·  esperienza %d") % [L.t(Truppe.ROLE[Truppe.role(t)]), int(ceil(u["upkeep"] * float(r["men"]) / 10.0)), int(u["hp"]), int(u["atk"]), int(u["def"]), int(u["dmg"]), int(r["xp"])], 13, UI.MUTED))
		if Truppe.TREE.has(t):
			var nd := Truppe.need(c, t)
			var rd := Truppe.ready(c, r)
			var pr := UI.hbox(6)
			var pb := UI.bar(int(r.get("px", 0)) % nd if rd < int(r["men"]) else nd, nd, UI.GREEN, 6)
			pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pr.add_child(pb)
			pr.add_child(UI.label(L.t("pronti: %d") % rd, 14, UI.GREEN.lightened(0.3) if rd > 0 else UI.MUTED))
			tv.add_child(pr)
		hh.add_child(tv)
		var db := UI.icon_button("x", func():
			c.dismiss(idx)
			_refresh(), 40, L.t("Congeda"))
		hh.add_child(db)
		v.add_child(hh)
		if Truppe.TREE.has(t):
			var uh := UI.hbox(6)
			var rd2 := Truppe.ready(c, r)
			for to in Truppe.TREE[t]:
				var tt: String = to
				var open := Truppe.unlocked(c, tt)
				var each := Truppe.cost_each(c, t, tt)
				var label := L.t("%s  ×%d  ·  %d") % [L.unit_name(tt), rd2, each * rd2] if open else L.t("%s  ·  bloccato") % L.unit_name(tt)
				var ub := UI.with_icon(UI.button(label, func():
					_say(Truppe.promote(c, t, tt, 999))
					_refresh(), 0, 42), Glyph.for_unit(tt), 24)
				ub.add_theme_font_size_override("font_size", 15)
				ub.disabled = not open or rd2 <= 0 or c.gold < each * maxi(1, rd2)
				ub.tooltip_text = "" if open else L.t(Truppe.lock_reason(tt))
				ub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				uh.add_child(ub)
			v.add_child(uh)
	# summary
	right.add_child(UI.label(L.t("La compagnia"), 22, UI.BRASS))
	var roles := HFlowContainer.new()
	roles.add_theme_constant_override("h_separation", 6)
	for rr in Truppe.by_role(c):
		roles.add_child(UI.ichip({"Fanteria": "spear", "Tiratori": "bow", "Cavalleria": "horse"}[rr[0]], "%s %d" % [L.t(rr[0]), int(rr[1])], UI.PARCH))
	right.add_child(roles)
	right.add_child(UI.label(L.t("In battaglia ogni gruppo combatte come un blocco solo."), 13, UI.MUTED))
	var wages := 0
	for row in Politica.accounts(c):
		if str(row[0]).begins_with("Paga"):
			wages -= int(row[1])
	var info := [["men", "%d" % c.men(m), "Uomini"], ["coin", "%d" % wages, "Paga al giorno"], ["food", "%d g" % (c.food / maxi(1, Cronache.food_per_day(c))), "Viveri"],
		["run", "%.1f" % c.speed(m), "Velocità"]]
	var ig := GridContainer.new()
	ig.columns = 2
	ig.add_theme_constant_override("h_separation", 22)
	ig.add_theme_constant_override("v_separation", 8)
	for i in info:
		ig.add_child(UI.stat(i[0], i[1], L.t(i[2])))
	right.add_child(ig)
	right.add_child(UI.label(L.t("Morale %d") % int(c.morale), 18, UI.PARCH))
	right.add_child(UI.bar(c.morale, 100, UI.GREEN if c.morale >= 50 else (UI.BRASS if c.morale >= 25 else UI.RED), 10))
	right.add_child(UI.wrap(L.t("Il morale sale con le vittorie, i viveri vari (grano, vino, sale, spezie nei carri), la paga puntuale e un capitano che sa comandare. Sotto 18 gli uomini disertano. In battaglia vale come coraggio dei reparti."), 14, UI.MUTED))
	if not c.lord_prisoners.is_empty():
		right.add_child(UI.section(L.t("Signori prigionieri")))
		for pid in c.lord_prisoners.duplicate():
			var hid: int = int(pid)
			var h: Dictionary = c.heroes[hid]
			right.add_child(UI.label("%s  ·  %s" % [h["name"], L.faction_name(Nobili.realm_of(c, h))], 17, UI.BRASS))
			var ph := UI.hbox(6)
			ph.add_child(UI.button(L.t("Riscatto %d") % Nobili.ransom(c, h), func():
				Nobili.take_ransom(c, hid)
				_refresh(), 0, 42))
			ph.add_child(UI.button(L.t("Libera"), func():
				Nobili.release(c, hid)
				_refresh(), 0, 42))
			ph.add_child(UI.button(L.t("Giustizia"), func():
				Nobili.execute(c, hid)
				_refresh(), 0, 42))
			right.add_child(ph)
		right.add_child(UI.label(L.t("Liberare porta stima; il riscatto porta oro; giustiziare scatena l'odio di tutti i nobili."), 13, UI.MUTED))
	right.add_child(UI.section(L.t("Prigionieri")))
	if c.prisoners.is_empty():
		right.add_child(UI.label(L.t("Nessuno."), 16, UI.MUTED))
	for k in c.prisoners:
		right.add_child(UI.label("%s  %d" % [L.unit_name(k), int(c.prisoners[k])], 17))
	if not c.prisoners.is_empty():
		right.add_child(UI.button(L.t("Offri di passare con voi"), func():
			_say(Mondo.recruit_prisoners(c))
			Eroe.practice(c, "comando", 4.0)
			_refresh(), 0, 46))
		right.add_child(UI.button(L.t("Liberali (misericordia)"), func():
			c.prisoners = {}
			Eroe.deed(c, "misericordia", 2)
			Eroe.deed(c, "generosita", 1)
			ws.say(L.t("I prigionieri tornano a casa e raccontano di voi."))
			_refresh(), 0, 46))
		right.add_child(UI.label(L.t("I riscatti si vendono nelle taverne delle città."), 14, UI.MUTED))

## the tree: five grades, what each type becomes, which grades the captain has opened
func _albero(body: Control) -> void:
	var cols := _columns(body, [0, 0, 0, 0, 0])
	for g in 5:
		var col: VBoxContainer = cols[g]
		col.add_child(_tab_title(g))
		_sub_tabs_once(col, g)
		for t in DB.UNITS:
			if Truppe.tier(t) != g + 1 or t in ["guard", "bandits", "brigands"]:
				continue
			var u := DB.unit(t)
			var open := Truppe.unlocked(c, t)
			var card := UI.card(8)
			col.add_child(card)
			var v := UI.vbox(2)
			card.add_child(v)
			var hh := UI.hbox(8)
			var md := UI.medal(Glyph.for_unit(t), 40)
			if not open:
				md.modulate = Color(1, 1, 1, 0.45)
			hh.add_child(md)
			var nv := UI.vbox(0)
			nv.add_child(UI.label(L.unit_name(t), 17, UI.PARCH if open else UI.MUTED))
			nv.add_child(UI.label(L.t(Truppe.ROLE[Truppe.role(t)]), 12, UI.MUTED))
			hh.add_child(nv)
			v.add_child(hh)
			v.add_child(UI.label(L.t("vita %d  att %d  dif %d  danno %d") % [int(u["hp"]), int(u["atk"]), int(u["def"]), int(u["dmg"])], 12, UI.MUTED))
			if Truppe.TREE.has(t):
				var nx: Array = []
				for to in Truppe.TREE[t]:
					nx.append(L.unit_name(to))
				v.add_child(UI.label(L.t("diventa: ") + ", ".join(nx), 13, UI.BRASS))
			if not open:
				v.add_child(UI.wrap(L.t(Truppe.lock_reason(t)), 12, UI.RED.lightened(0.3)))

func _tab_title(g: int) -> Control:
	var need := ""
	if Truppe.NEED.has(g + 1):
		need = L.t("  ·  %d punti per salire") % Truppe.NEED[g + 1]
	var l := UI.title(L.t("Grado %d") % (g + 1), 20, UI.BRASS)
	l.tooltip_text = need
	return l

func _sub_tabs_once(col: VBoxContainer, g: int) -> void:
	if g == 0:
		_sub_tabs(col, [["", "Compagnia"], ["albero", "Albero"]], sub, func(k):
			sub = k
			_refresh())

# ================================================================ quests and diary
func _missioni(body: Control) -> void:
	var cols := _columns(body, [0, 0])
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	left.add_child(UI.label(L.t("Incarichi in corso"), 22, UI.BRASS))
	if c.quests.is_empty():
		left.add_child(UI.wrap(L.t("Nessun incarico. I notabili li danno nelle città (Rocca e Taverna), i signori quando ci parlate."), 17, UI.MUTED))
	for q in c.quests:
		var town_n := ""
		if q.has("town") and int(q["town"]) >= 0 and int(q["town"]) < c.towns.size():
			town_n = c.towns[int(q["town"])]["name"]
		var left_days := int(q["until"]) - c.day()
		var card := UI.card(10, Color(0, 0, 0, 0.25))
		left.add_child(card)
		var v := UI.vbox(4)
		card.add_child(v)
		v.add_child(UI.label(L.t(q["title"]), 19, UI.PARCH))
		v.add_child(UI.label(L.t("Da %s  ·  ricompensa %d  ·  restano %d giorni") % [town_n, int(q["reward"]), left_days], 15, UI.RED.lightened(0.3) if left_days < 3 else UI.MUTED))
		if q.has("dest") and int(q["dest"]) >= 0 and int(q["dest"]) < c.towns.size():
			var dt: int = int(q["dest"])
			v.add_child(UI.button(L.t("Traccia la rotta per %s") % c.towns[dt]["name"], func(): ws.go_to_town(dt), 0, 42))
	right.add_child(UI.label(L.t("Diario"), 22, UI.BRASS))
	var notes: Array = c.chron.duplicate()
	notes.reverse()
	for k in mini(notes.size(), 80):
		var n: Dictionary = notes[k]
		right.add_child(UI.wrap(L.t("Giorno") + " %d  ·  %s" % [int(n["d"]), Game.note_text(n)], 16))

# ================================================================ clan
func _clan(body: Control) -> void:
	var cols := _columns(body, [440, 0])
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	var tier := Politica.clan_tier(c)
	left.add_child(UI.label(L.t("Clan del capitano"), 24, UI.BRASS))
	left.add_child(UI.label(L.t("Rango %d  ·  fama %d / %d") % [tier, c.renown, Politica.next_tier_renown(c)], 18))
	left.add_child(UI.bar(c.renown, Politica.next_tier_renown(c), UI.BRASS, 10))
	left.add_child(UI.wrap(L.t("Il rango del clan porta più reparti al seguito, più squadre guidate dai compagni e il rispetto dei signori. Si sale con la fama: battaglie, tornei, incarichi."), 14, UI.MUTED))
	left.add_child(UI.label(L.t("Influenza: %d") % c.influence, 18, UI.BLUE.lerp(UI.PARCH, 0.4)))
	left.add_child(UI.wrap(L.t("Rango 1: condotte da mercenario. Rango 2: giurare fedeltà a un regno. Rango 3: fondare un regno vostro. Ogni rango: una bottega e un reparto in più."), 14, UI.MUTED))
	left.add_child(UI.section(L.t("Famiglia")))
	var fam := Nobili.player_family(c)
	if fam.is_empty():
		left.add_child(UI.wrap(L.t("Nessuno. Ci si sposa corteggiando dame e signori, alle feste o nei castelli."), 15, UI.MUTED))
	for h in fam:
		var role := L.t("coniuge") if str(h["name"]) == c.spouse else (L.t("figlia") if h["female"] else L.t("figlio"))
		left.add_child(UI.label("%s  ·  %s  ·  %d %s" % [str(h["name"]), role, Nobili.age_of(c, h), L.t("anni")], 17))
	for h in Nobili.heirs(c):
		if str(h["name"]) == c.spouse:
			continue
		var hid: int = int(h["id"])
		_row(left, "crown", L.t("Passa il comando a %s") % h["name"], L.t("Il capitano si ritira: l'erede prende compagnia, oro e feudi, con abilità tutte da costruire."), L.t("Erede"), func():
			Nobili.pass_to_heir(c, hid)
			_refresh(), true, 110)
	left.add_child(UI.section(L.t("Compagni e ruoli")))
	if c.companions.is_empty():
		left.add_child(UI.wrap(L.t("Nessun compagno. Si trovano nelle locande e nelle taverne."), 16, UI.MUTED))
	var roles: Dictionary = c.hero.get("roles", {})
	for id in c.companions:
		var cid: String = id
		var k := Cronache.companion(id)
		var card := UI.card(8, Color(0, 0, 0, 0.25))
		left.add_child(card)
		var v := UI.vbox(4)
		card.add_child(v)
		var role := ""
		for rk in roles:
			if roles[rk] == id:
				role = rk
		v.add_child(UI.label(L.t(k["name"]) + ("  ·  " + L.t(Eroe.ROLES[role]["name"]) if role != "" else ""), 18, UI.PARCH))
		v.add_child(UI.wrap(L.t(k["desc"]), 14, UI.MUTED))
		var rh := HFlowContainer.new()
		rh.add_theme_constant_override("h_separation", 4)
		for rk in Eroe.ROLES:
			var rkk: String = rk
			rh.add_child(UI.pill(L.t(Eroe.ROLES[rk]["name"]), func():
				var rr: Dictionary = c.hero.get("roles", {})
				if rr.get(rkk, "") == cid:
					rr.erase(rkk)
				else:
					for q in rr.keys():
						if rr[q] == cid:
							rr.erase(q)
					rr[rkk] = cid
				c.hero["roles"] = rr
				_refresh(), role == rk, 0, 34))
		v.add_child(rh)
	left.add_child(UI.section(L.t("Ruoli")))
	for rk in Eroe.ROLES:
		left.add_child(UI.wrap(L.t(Eroe.ROLES[rk]["name"]) + ": " + L.t(Eroe.ROLES[rk]["desc"]), 14, UI.MUTED))
	# fiefs, parties, accounts
	right.add_child(UI.label(L.t("Feudi"), 22, UI.BRASS))
	var mine := c.towns.filter(func(t): return t["f"] == "player")
	if mine.is_empty():
		right.add_child(UI.wrap(L.t("Nessun feudo. Si conquistano assediando città e castelli, o si ricevono servendo un regno."), 16, UI.MUTED))
	for t in mine:
		Regno.fief(t)
		var tid: int = int(t["id"])
		_row(right, "castle", t["name"], L.t("Rendita %d al giorno  ·  lealtà %d  ·  guarnigione %d / %d") % [Regno.rent(c, t), int(t["loyal"]), int(t["garrison"]), Regno.garrison_cap(t)], L.t("Vai"), func(): ws.go_to_town(tid), true, 90)
	right.add_child(UI.section(L.t("Squadre e carovane")))
	var groups := c.parties.filter(func(p): return p["kind"] == "clan" or (p["kind"] == "caravan" and p.get("own", false)))
	if groups.is_empty():
		right.add_child(UI.label(L.t("Nessuna. I compagni possono guidare squadre (Truppe dei compagni) e le carovane si fondano al mercato."), 15, UI.MUTED))
	for p in groups:
		_row(right, "horse" if p["kind"] == "caravan" else "people", L.t(p["name"]), "%d %s" % [c.men(p), L.t("uomini")], "", func(): pass)
	if c.companions.size() > 0:
		var bh := UI.hbox(6)
		bh.add_child(UI.button(L.t("Affida una squadra"), func():
			for id in c.companions:
				var r := Regno.send_band(c, id)
				if r == "":
					break
			_refresh(), 0, 44))
		bh.add_child(UI.button(L.t("Richiama le squadre"), func():
			Regno.recall_bands(c)
			_refresh(), 0, 44))
		right.add_child(bh)
	right.add_child(UI.section(L.t("Conti del giorno")))
	var tot := 0
	for row in Politica.accounts(c):
		var amount := int(row[1])
		tot += amount
		var h := UI.hbox(8)
		var l := UI.label(L.t(row[0]), 17)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(UI.label("%+d" % amount, 17, UI.GREEN.lightened(0.3) if amount >= 0 else UI.RED.lightened(0.3)))
		right.add_child(h)
	var th := UI.hbox(8)
	var tl := UI.label(L.t("Saldo"), 19, UI.BRASS)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(tl)
	th.add_child(UI.label("%+d" % tot, 19, UI.GREEN.lightened(0.3) if tot >= 0 else UI.RED.lightened(0.3)))
	right.add_child(th)

# ================================================================ realm
func _regno(body: Control) -> void:
	if sub == "":
		sub = "regni"
	var cols := _columns(body, [0])
	var v: VBoxContainer = cols[0]
	_sub_tabs(v, [["regni", "Regni e diplomazia"], ["clan", "Clan del regno"], ["decisioni", "Decisioni"], ["politiche", "Politiche"], ["esercito", "Esercito"]], sub, func(k):
		sub = k
		_refresh())
	var mine := Politica.my_realm(c)
	match sub:
		"regni":
			if c.vassal_of != "":
				v.add_child(UI.label(L.t("Siete vassallo di %s.") % L.faction_name(c.vassal_of), 20, UI.BRASS))
			elif mine == "player":
				v.add_child(UI.label(L.t(Regno.realm_name(c)) + "  ·  " + L.t("regno vostro"), 20, UI.BRASS))
			elif not c.contract.is_empty():
				v.add_child(UI.label(L.t("Mercenari al soldo di %s fino al giorno %d.") % [L.faction_name(c.contract["f"]), int(c.contract["until"])], 20, UI.BRASS))
			else:
				v.add_child(UI.wrap(L.t("Compagnia libera. Firmate una condotta in città per servire un regno da mercenari, giurate fedeltà parlando con un signore, o conquistate un castello per fondare un regno vostro."), 16, UI.MUTED))
			for f in DB.REALMS:
				var ff: String = f
				var card := UI.card(10, Color(DB.faction_color(f), 0.12), Color(DB.faction_color(f), 0.5))
				v.add_child(card)
				var cv := UI.vbox(4)
				card.add_child(cv)
				if c.fallen.has(f):
					cv.add_child(UI.label(L.faction_name(f) + "  ·  " + L.t("caduto"), 19, UI.MUTED))
					continue
				var kings := c.parties.filter(func(p): return p.get("king", false) and p["f"] == ff)
				var nl := c.parties.filter(func(p): return p["kind"] == "lord" and p["f"] == ff).size()
				var cap := c.towns.filter(func(t): return t.get("capital", "") == ff and t["f"] == ff)
				var n := c.towns.filter(func(t): return t["f"] == ff).size()
				var foes: Array = []
				for g in DB.REALMS:
					if c.wars.get(c._wk(f, g), false):
						foes.append(L.faction_name(g))
				var hh := UI.hbox(8)
				hh.add_child(UI.label(L.faction_name(f), 21, DB.faction_color(f).lerp(UI.PARCH, 0.5)))
				var st := L.t("alleato") if c.allies.has(f) else (L.t("in guerra con voi") if c.hostile_to_player(f) else L.t("in pace"))
				hh.add_child(UI.chip(st, UI.GREEN if c.allies.has(f) else (UI.RED if c.hostile_to_player(f) else UI.MUTED), 14))
				var sp := Control.new()
				sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				hh.add_child(sp)
				if c.hostile_to_player(f) and not (not c.contract.is_empty() and c.wars.get(c._wk(c.contract["f"], f), false)):
					var cost := Cronache.peace_cost(c, f)
					hh.add_child(UI.button(L.t("Pace") + " %d" % cost, func():
						_say(Cronache.propose_peace(c, ff))
						_refresh(), 140, 42))
				elif not c.allies.has(f) and not c.hostile_to_player(f):
					if Cronache.alliance_ok(c, f):
						hh.add_child(UI.button(L.t("Alleanza"), func():
							_say(Cronache.propose_alliance(c, ff))
							_refresh(), 140, 42))
					elif mine == "player":
						hh.add_child(UI.button(L.t("Dichiara guerra"), func():
							Regno.declare_war(c, ff)
							_refresh(), 160, 42))
				cv.add_child(hh)
				cv.add_child(UI.label(L.t("%s  ·  capitale %s  ·  %d città e castelli  ·  %d signori  ·  forza %d  ·  stima %d") % [(kings[0]["name"] if not kings.is_empty() else L.t("trono vacante")), (cap[0]["name"] if not cap.is_empty() else L.t("perduta")), n, nl, int(c.realm_power(f) / 100.0), int(c.rep.get(f, 0))], 15, UI.MUTED))
				if not foes.is_empty():
					cv.add_child(UI.label(L.t("In guerra con: ") + ", ".join(foes), 15, UI.RED.lightened(0.35)))
				var pol: Array = c.policies.get(f, [])
				if not pol.is_empty():
					var pn: Array = []
					for p in pol:
						pn.append(L.t(Politica.POLICIES[p]["name"]))
					cv.add_child(UI.label(L.t("Leggi: ") + ", ".join(pn), 14, UI.MUTED))
		"politiche":
			if mine == "":
				v.add_child(UI.wrap(L.t("Solo i vassalli e chi regna votano le leggi. Giurate fedeltà a un regno o conquistate un feudo."), 17, UI.MUTED))
				return
			v.add_child(UI.label(L.t("Leggi di %s  ·  proporre costa %d influenza (ne avete %d)") % [L.faction_name(mine) if mine != "player" else L.t(Regno.realm_name(c)), Politica.propose_cost(c), c.influence], 18, UI.BRASS))
			for p in Politica.POLICIES:
				var pp: String = p
				var on := Politica.has(c, mine, p)
				var sup := Politica.vote_support(c, mine, p, not on)
				_row(v, "check" if on else "scroll", L.t(Politica.POLICIES[p]["name"]) + ("  ·  " + L.t("in vigore") if on else ""), L.t(Politica.POLICIES[p]["desc"]) + "  " + L.t("Consenso stimato: %d%%") % int(sup * 100.0),
					L.t("Abolisci") if on else L.t("Proponi"), func():
						_say(Politica.propose(c, pp))
						_refresh(), c.influence >= Politica.propose_cost(c), 130, UI.GREEN.lightened(0.3) if on else UI.PARCH)
		"clan":
			if mine == "" or mine == "player" and Nobili.clans_of(c, "player").is_empty():
				v.add_child(UI.wrap(L.t("Nessun clan sotto la vostra bandiera. Da vassallo vedete i clan del regno; da sovrano, convincete i capi clan a passare con voi (Parla, nei castelli o sul campo)."), 17, UI.MUTED))
			var realm := mine if mine != "" else ""
			var rul := Nobili.ruler(c, realm) if realm != "" and realm != "player" else {}
			if not rul.is_empty():
				v.add_child(UI.label(L.t("Sovrano: %s") % rul["name"], 20, UI.BRASS))
			for cl in Nobili.clans_of(c, realm):
				var lead: Dictionary = c.heroes[int(cl["leader"])] if int(cl["leader"]) >= 0 else {}
				var fiefs := Nobili.fiefs_of_clan(c, int(cl["id"])).map(func(t): return str(t["name"]))
				_row(v, "flag", "%s  ·  %s %d" % [str(cl["name"]), L.t("rango"), Nobili.clan_tier(cl)], "%s %s  ·  %s %d  ·  %s %s" % [L.t("capo"), lead.get("name", "—"), L.t("rapporto"), int(lead.get("rel", 0)), L.t("feudi:"), ", ".join(fiefs) if not fiefs.is_empty() else L.t("nessuno")], "", func(): pass)
		"decisioni":
			if c.vassal_of == "":
				v.add_child(UI.wrap(L.t("Le decisioni del consiglio si vedono da vassalli: guerra, pace, leggi e a chi va un feudo conquistato. Spendendo influenza si sposta il voto."), 17, UI.MUTED))
				return
			var ds := Politica.decisions_of(c, c.vassal_of)
			if ds.is_empty():
				v.add_child(UI.label(L.t("Nessuna votazione aperta."), 18, UI.MUTED))
			for d in ds:
				var did: int = int(d["id"])
				var card := UI.card(10, Color(0, 0, 0, 0.25))
				v.add_child(card)
				var cv := UI.vbox(6)
				card.add_child(cv)
				cv.add_child(UI.label(L.t(d["title"]) + "  ·  " + L.t("si chiude il giorno %d") % int(d["until"]), 19, UI.BRASS))
				var sup := Politica.support(c, d)
				for o in d["opts"]:
					var oo: String = o
					var lbl := oo
					if d["kind"] == "feudo":
						lbl = L.t("a voi") if oo == "0" else L.t("al clan") + " " + str(c.clans[int(oo)]["name"])
					else:
						lbl = {"si": L.t("Sì"), "no": L.t("No"), "approva": L.t("Approva"), "abolisci": L.t("Abolisci"), "lascia": L.t("Lascia com'è")}.get(oo, oo)
					var row := UI.hbox(8)
					var l := UI.label("%s  ·  %d%%" % [lbl, int(float(sup.get(o, 0.0)) * 100.0)], 17)
					l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					row.add_child(l)
					var bb := UI.button(L.t("Sostieni (25 influenza)"), func():
						_say(Politica.push(c, did, oo, 25))
						_refresh(), 0, 40)
					bb.add_theme_font_size_override("font_size", 15)
					bb.disabled = c.influence < 25
					row.add_child(bb)
					cv.add_child(row)
		"esercito":
			if mine == "":
				v.add_child(UI.wrap(L.t("Per radunare un esercito serve un regno: da vassallo o da sovrano, i signori del regno rispondono alla vostra chiamata in cambio di influenza."), 17, UI.MUTED))
				return
			if not c.army.is_empty():
				v.add_child(UI.label(L.t("Il vostro esercito: %d signori, %d uomini oltre ai vostri") % [c.army["lords"].size(), Politica.army_men(c)], 20, UI.BRASS))
				v.add_child(UI.label(L.t("Coesione %d") % int(c.army["cohesion"]), 16))
				v.add_child(UI.bar(int(c.army["cohesion"]), 100, UI.BLUE, 10))
				var ah := UI.hbox(8)
				ah.add_child(UI.button(L.t("Rinsalda (20 influenza)"), func():
					_say(Politica.boost_cohesion(c))
					_refresh(), 0, 44))
				ah.add_child(UI.button(L.t("Sciogli l'esercito"), func():
					Politica.disband(c)
					_refresh(), 0, 44))
				v.add_child(ah)
				for pid in c.army["lords"]:
					var p := c.party_by_id(int(pid))
					if not p.is_empty():
						_row(v, "knight", L.t(p["name"]), "%d %s" % [c.men(p), L.t("uomini")], "", func(): pass)
			v.add_child(UI.section(L.t("Chiama i signori del regno (in battaglia combattono al vostro fianco)")))
			var cands := Politica.army_candidates(c)
			if cands.is_empty():
				v.add_child(UI.label(L.t("Nessun signore disponibile."), 16, UI.MUTED))
			for p in cands:
				var pid: int = int(p["id"])
				var cost := Politica.army_cost(c, p)
				_row(v, "knight", L.t(p["name"]), "%d %s  ·  %d m" % [c.men(p), L.t("uomini"), int(Vector2(p["x"], p["y"]).distance_to(Vector2(c.me()["x"], c.me()["y"])))],
					L.t("Chiama") + " %d" % cost, func():
						_say(Politica.call_lord(c, pid))
						_refresh(), c.influence >= cost, 130)

# ================================================================ encyclopedia
func _enciclopedia(body: Control) -> void:
	if sub == "":
		sub = "insediamenti"
	var cols := _columns(body, [0])
	var v: VBoxContainer = cols[0]
	var top := UI.hbox(8)
	v.add_child(top)
	for t in [["insediamenti", "Insediamenti"], ["signori", "Signori"], ["clan", "Clan"], ["truppe", "Truppe"], ["oggetti", "Oggetti"]]:
		var key: String = t[0]
		top.add_child(UI.pill(L.t(t[1]), func():
			sub = key
			_refresh(), key == sub, 0, 42))
	var le := LineEdit.new()
	le.placeholder_text = L.t("Cerca...")
	le.text = search
	le.custom_minimum_size = Vector2(260, 42)
	le.text_submitted.connect(func(tx):
		search = tx
		_refresh())
	le.focus_exited.connect(func():
		if le.text != search:
			search = le.text
			_refresh())
	top.add_child(le)
	var q := search.to_lower()
	var me := Vector2(c.me()["x"], c.me()["y"])
	match sub:
		"insediamenti":
			var list := c.towns.duplicate()
			list.sort_custom(func(a, b): return me.distance_to(Vector2(a["x"], a["y"])) < me.distance_to(Vector2(b["x"], b["y"])))
			for t in list:
				if q != "" and not str(t["name"]).to_lower().contains(q) and not L.faction_name(t["f"]).to_lower().contains(q):
					continue
				var tid: int = int(t["id"])
				var kind := L.t("Castello") if t.get("kind", "town") == "castle" else L.t("Città")
				var extra := ""
				if t.has("capital") and t["f"] == t["capital"]:
					extra = "  ·  " + L.t("capitale")
				if str(t.get("owner", "")) != "":
					extra += "  ·  " + L.t("signore: ") + str(t["owner"])
				_row(v, "castle", "%s  ·  %s" % [t["name"], kind], "%s%s  ·  %s %d  ·  %d m" % [L.faction_name(t["f"]) if t["f"] != "player" else L.t("vostro"), extra, L.t("guarnigione"), int(t["garrison"]), int(me.distance_to(Vector2(t["x"], t["y"])))],
					L.t("Vai"), func(): ws.go_to_town(tid), true, 90, DB.faction_color(t["f"]).lerp(UI.PARCH, 0.55))
			for st in c.sites:
				if q != "" and not str(st["name"]).to_lower().contains(q):
					continue
				_row(v, "tent", L.t(st["name"]), L.t(str(st["kind"]).capitalize()) + "  ·  %d m" % int(me.distance_to(Vector2(st["x"], st["y"]))), "", func(): pass)
		"signori":
			var list := c.heroes.filter(func(h): return h["alive"] and int(h["clan"]) != 0 and Nobili.age_of(c, h) >= 16)
			list.sort_custom(func(a, b): return int(a["clan"]) < int(b["clan"]))
			for h in list.slice(0, 160):
				var f := Nobili.realm_of(c, h)
				if q != "" and not str(h["name"]).to_lower().contains(q) and not L.faction_name(f).to_lower().contains(q):
					continue
				var cl: Dictionary = c.clans[int(h["clan"])]
				var lead := int(cl["leader"]) == int(h["id"])
				var title := str(h["name"])
				if lead and cl.get("ruling", false):
					title += "  ·  " + L.t("sovrano")
				elif lead:
					title += "  ·  " + L.t("capo del clan")
				var where := L.t("prigioniero") if h["pris"] != "" else (L.t("in campo con %d uomini") % c.men(c.party_by_id(int(h["party"]))) if int(h["party"]) >= 0 else L.t("a casa"))
				var ltrait := L.t(Mondo.TRAIT_TXT.get(h["trait"], "")) if h.get("met", false) else L.t("non conosciuto")
				var fam := ""
				if int(h["spouse"]) >= 0:
					fam = "  ·  " + L.t("coniuge") + " " + Nobili.name_of(c, int(h["spouse"]))
				if not (h["kids"] as Array).is_empty():
					fam += "  ·  " + L.t("%d figli") % (h["kids"] as Array).size()
				_row(v, "crown" if lead and cl.get("ruling", false) else ("person" if h["female"] else "knight"), title, "%s  ·  %s  ·  %d %s  ·  %s  ·  %s %d  ·  %s%s" % [L.faction_name(f), str(cl["name"]), Nobili.age_of(c, h), L.t("anni"), ltrait, L.t("rapporto"), int(h["rel"]), where, fam], "", func(): pass, true, 0, DB.faction_color(f).lerp(UI.PARCH, 0.55))
		"clan":
			for cl in c.clans:
				if int(cl["id"]) == 0 or Nobili.members_of(c, int(cl["id"])).is_empty():
					continue
				if q != "" and not str(cl["name"]).to_lower().contains(q) and not L.faction_name(cl["f"]).to_lower().contains(q):
					continue
				var fiefs := Nobili.fiefs_of_clan(c, int(cl["id"])).map(func(t): return str(t["name"]))
				_row(v, "flag", "%s  ·  %s %d%s" % [str(cl["name"]), L.t("rango"), Nobili.clan_tier(cl), ("  ·  " + L.t("casa regnante")) if cl.get("ruling", false) else ""], "%s  ·  %s %s  ·  %d %s  ·  %s %s" % [L.faction_name(cl["f"]), L.t("capo"), Nobili.name_of(c, int(cl["leader"])), Nobili.members_of(c, int(cl["id"])).size(), L.t("membri"), L.t("feudi:"), ", ".join(fiefs) if not fiefs.is_empty() else L.t("nessuno")], "", func(): pass, true, 0, DB.faction_color(cl["f"]).lerp(UI.PARCH, 0.55))
		"truppe":
			for t in DB.UNITS:
				if t == "guard":
					continue
				if q != "" and not L.unit_name(t).to_lower().contains(q):
					continue
				var u: Dictionary = DB.UNITS[t]
				var up := ""
				if Mondo.UPGRADE.has(t):
					var names: Array = []
					for x in Mondo.UPGRADE[t]:
						names.append(L.unit_name(x))
					up = "  ·  " + L.t("diventa: ") + ", ".join(names)
				var cults: Array = []
				for cu in DB.CULTURES:
					if t in DB.CULTURES[cu]:
						cults.append(cu)
				var stars := ""
				for k in int(u.get("tier", 1)):
					stars += "*"
				var line := L.t("vita %d  att %d  dif %d  danno %d  armatura %d  vel %.1f  carica %d  morale %d") % [int(u["hp"]), int(u["atk"]), int(u["def"]), int(u["dmg"]), int(u["armor"]), float(u["spd"]), int(u["charge"]), int(u["morale"])]
				if u.has("rng"):
					line += "  ·  " + L.t("tiro %d a %d m") % [int(u["mdmg"]), int(u["rng"])]
				_row(v, Glyph.for_unit(t), "%s  %s" % [L.unit_name(t), stars], line + up + "\n" + L.t("costo %d  ·  paga %d per 10 uomini") % [int(u["cost"]), int(u["upkeep"])], "", func(): pass)
		"oggetti":
			var ids := Armeria.ITEMS.keys()
			ids.sort_custom(func(a, b): return int(Armeria.ITEMS[a]["p"]) < int(Armeria.ITEMS[b]["p"]))
			for id in ids:
				if q != "" and not L.t(Armeria.ITEMS[id]["n"]).to_lower().contains(q):
					continue
				_row(v, _item_glyph(id), _item_title(id), Armeria.stat_line(id) + "  ·  " + L.t("prezzo %d") % int(Armeria.ITEMS[id]["p"]), "", func(): pass)
