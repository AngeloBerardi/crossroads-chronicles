class_name Hud
extends Control
## The campaign HUD, laid out like the great map games on phones: the captain's crest and purse
## top left, the day dial with the time controls top centre, a round minimap with a compass top
## right, a dock of medallions at the bottom, notifications that slide in on the left, and the
## current destination with the march time. Everything animates: numbers roll, badges pulse,
## panels slide, the sun and the moon cross the dial.

const SEASON_ICON := {"Primavera": "spring", "Estate": "summer", "Autunno": "autumn", "Inverno": "winter"}
const WEATHER_ICON := {"Sereno": "sun", "Nuvoloso": "cloud", "Pioggia": "rain", "Nebbia": "fog", "Neve": "snow"}
const DOCK := [["portrait", "Personaggio", "personaggio"], ["bag", "Inventario", "inventario"], ["troops", "Truppe", "truppe"],
	["seal", "Missioni", "missioni"], ["scales", "Mercante", "mercante"], ["clan", "Clan", "clan"], ["castle", "Regno", "regno"], ["tome", "Enciclopedia", "enciclopedia"]]

var ws: Node
var c: Campaign
var crest: Medal
var name_lbl: Label
var role_lbl: Label
var res := {}                 # key -> {"lbl": Label, "shown": float, "bar": ProgressBar}
var dial: DayDial
var time_btns: Array = []
var camp_btn: Button
var eye_btn: Button
var pace_lbl: Label           # says when the clock runs slow because the eye is close
var minimap: MiniMap
var dock: HBoxContainer
var dock_medals := {}
var feed: VBoxContainer
var dest_card: PanelContainer
var dest_icon: Medal
var dest_lbl: Label
var dest_eta: Label
var float_layer: Control
var _dock_t := 0.0
var blockers: Array = []       # HUD pieces the map labels must not cover
var goal_card: Button
var goal_icon: Glyph
var goal_title: Label
var goal_sub: Label
var goal_bar: ProgressBar
var hurt_chip: PanelContainer
var hurt_lbl: Label
var _goal_key := ""

func setup(p_ws: Node) -> void:
	ws = p_ws
	c = Game.campaign

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_company()
	_goal()
	_time()
	_map()
	_dock()
	_feed()
	_dest()
	float_layer = Control.new()
	float_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	float_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(float_layer)
	refresh(0.0, true)

# ---------------------------------------------------------------- top left: the captain
func _company() -> void:
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", Ornate.plate(10))
	plate.position = Vector2(6, 4)
	add_child(plate)
	var h := UI.hbox(10)
	plate.add_child(h)
	crest = UI.medal("portrait", 82, UI.BRASS, Color(0.17, 0.22, 0.26)) as Medal
	crest.mouse_filter = Control.MOUSE_FILTER_STOP
	crest.tex = Portraits.captain(c.hero["look"], 128)
	crest.gui_input.connect(func(e: InputEvent):
		if _tap(e):
			ws.open_book("personaggio"))
	h.add_child(crest)
	var v := UI.vbox(2)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	var top := UI.hbox(8)
	name_lbl = UI.title(str(c.hero["name"]), 21, UI.BRASS)
	top.add_child(name_lbl)
	v.add_child(top)
	role_lbl = UI.label("", 14, UI.MUTED)
	v.add_child(role_lbl)
	var row := UI.hbox(6)
	v.add_child(row)
	_res(row, "gold", "coin", L.t("Fiorini"))
	_res(row, "inf", "crown", L.t("Influenza"))
	_res(row, "men", "men", L.t("Uomini"))
	_res(row, "food", "food", L.t("Viveri"), true)
	_res(row, "mor", "flag", L.t("Morale"), true)
	UI.slide_in(plate, Vector2(-60, 0), 0.05)
	blockers.append(plate)

func _res(row: HBoxContainer, key: String, glyph: String, tip: String, with_bar := false) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.grad_box(Color(0.03, 0.02, 0.015, 0.75), Color(0.1, 0.07, 0.05, 0.75), Color(UI.BRASS, 0.35), 6, 1, 6))
	p.tooltip_text = tip
	row.add_child(p)
	var v := UI.vbox(0)
	p.add_child(v)
	var h := UI.hbox(4)
	v.add_child(h)
	var g := Glyph.new()
	g.kind = glyph
	g.custom_minimum_size = Vector2(26, 26)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(g)
	var l := UI.num("0", 19)
	l.custom_minimum_size = Vector2(30, 0)
	h.add_child(l)
	var rec := {"lbl": l, "shown": -1.0, "box": p}
	if with_bar:
		var b := UI.bar(0, 100, UI.GREEN, 4)
		v.add_child(b)
		rec["bar"] = b
	res[key] = rec

## a number rolls to its new value, flashes, and a "+12" rises from it
func _set_res(key: String, value: float, text_fn: Callable, instant := false, warn := false) -> void:
	var r: Dictionary = res[key]
	var l: Label = r["lbl"]
	var old: float = r["shown"]
	if old < 0.0 or instant:
		r["shown"] = value
		l.text = text_fn.call(value)
	elif absf(value - old) >= 0.5:
		var diff := value - old
		r["shown"] = value
		var tw := l.create_tween()
		tw.tween_method(func(x: float): l.text = text_fn.call(x), old, value, clampf(absf(diff) / 60.0, 0.25, 0.8))
		var flash := UI.GREEN.lightened(0.4) if diff > 0 else UI.RED.lightened(0.35)
		l.add_theme_color_override("font_color", flash)
		var tw2 := l.create_tween()
		tw2.tween_interval(0.5)
		tw2.tween_callback(func(): l.add_theme_color_override("font_color", UI.RED.lightened(0.3) if warn else UI.PARCH))
		if key in ["gold", "inf", "men"] and absf(diff) >= 1.0:
			_floater(r["box"], ("+%d" if diff > 0 else "%d") % int(round(diff)), flash)
		return
	l.add_theme_color_override("font_color", UI.RED.lightened(0.3) if warn else UI.PARCH)

func _floater(at: Control, text: String, col: Color) -> void:
	var l := UI.num(text, 20, col)
	float_layer.add_child(l)
	l.position = at.global_position - global_position + Vector2(at.size.x * 0.5 - 12, at.size.y)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 34, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 1.1).set_delay(0.4)
	tw.chain().tween_callback(l.queue_free)

# ---------------------------------------------------------------- top centre: the day
func _time() -> void:
	var box := UI.vbox(2)
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.offset_left = -160; box.offset_right = 160; box.offset_top = 0
	box.alignment = BoxContainer.ALIGNMENT_BEGIN
	add_child(box)
	dial = DayDial.new()
	dial.custom_minimum_size = Vector2(320, 80)
	dial.c = c
	box.add_child(dial)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", Ornate.rail(4))
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(bar)
	var th := UI.hbox(4)
	bar.add_child(th)
	time_btns = []
	for k in [["pause", "Pausa"], ["play", "Avanti"], ["fast", "Veloce"]]:
		var key: String = k[0]
		var b := UI.icon_button(key, func(): ws._time(key), 50, L.t(k[1]))
		th.add_child(b)
		time_btns.append(b)
	camp_btn = UI.icon_button("camp", func():
		ws.camping = not ws.camping
		if ws.camping:
			ws.paused = false
		marks(), 50, L.t("Aspetta qui"))
	th.add_child(camp_btn)
	pace_lbl = UI.label("", 15, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER)
	pace_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	pace_lbl.add_theme_constant_override("outline_size", 5)
	pace_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(pace_lbl)
	UI.slide_in(box, Vector2(0, -50), 0.1)
	blockers.append(box)

## highlight the active time button
func marks() -> void:
	var act := 0 if ws.paused else (2 if ws.speed > 1.0 else 1)
	for k in time_btns.size():
		var b: Button = time_btns[k]
		b.modulate = Color(1.25, 1.1, 0.8) if k == act else Color(1, 1, 1, 0.7)
	camp_btn.modulate = Color(1.25, 1.1, 0.8) if ws.camping else Color(1, 1, 1, 0.7)
	dial.paused = ws.paused

# ---------------------------------------------------------------- top right: the minimap
func _map() -> void:
	minimap = MiniMap.new()
	minimap.ws = ws
	minimap.c = c
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.offset_left = -196; minimap.offset_right = -12; minimap.offset_top = 8; minimap.offset_bottom = 192
	add_child(minimap)
	var col := UI.vbox(6)
	col.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	col.offset_left = -258; col.offset_right = -202; col.offset_top = 14
	add_child(col)
	col.add_child(UI.icon_button("gear", ws._menu, 52, L.t("Menu")))
	col.add_child(UI.icon_button("map", ws.open_atlas, 52, L.t("Atlante")))
	col.add_child(UI.icon_button("target", func():
		ws.follow = true
		var m := c.me()
		ws.pivot = Vector3(m["x"], 0, m["y"]), 52, L.t("Centra")))
	eye_btn = UI.icon_button("eye", func(): ws.look_close(), 52, L.t("Guarda da vicino"))
	col.add_child(eye_btn)
	UI.slide_in(minimap, Vector2(60, 0), 0.12)
	blockers.append(minimap)
	blockers.append(col)
	UI.slide_in(col, Vector2(60, 0), 0.18)

# ---------------------------------------------------------------- bottom: the dock
func _dock() -> void:
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", Ornate.rail(4))
	plate.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	plate.offset_bottom = -2
	add_child(plate)
	dock = UI.hbox(4)
	plate.add_child(dock)
	for it in DOCK:
		var key: String = it[2]
		var b := Button.new()
		b.flat = true
		b.custom_minimum_size = Vector2(86, 84)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func():
			Sfx.play("click")
			ws.open_book(key))
		UI.juice(b)
		var v := UI.vbox(0)
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var md := UI.medal(it[0], 58, UI.BRASS, Color(0.2, 0.15, 0.1)) as Medal
		md.icon_scale = 0.72
		md.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(md)
		var l := UI.label(L.t(it[1]), 13, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER)
		l.add_theme_constant_override("outline_size", 3)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
		dock.add_child(b)
		dock_medals[key] = md
	UI.slide_in(plate, Vector2(0, 90), 0.15, 0.45)
	blockers.append(plate)

## badges on the dock: perks to spend, men to promote, quests, trade orders
func dock_badges() -> void:
	var perks := Eroe.open_perks(c) + int(c.hero.get("fp", 0)) + int(c.hero.get("ap", 0))
	var promo := Truppe.waiting(c)
	var want := {"personaggio": perks, "truppe": promo, "missioni": c.quests.size(), "mercante": Commercio.taken_orders(c).size()}
	for k in dock_medals:
		var md: Medal = dock_medals[k]
		var n := int(want.get(k, 0))
		var txt := str(n) if n > 0 else ""
		if md.badge != txt:
			md.badge = txt
			if txt != "" and not md.has_meta("pulse"):
				md.set_meta("pulse", true)
				UI.pulse(md, 0.07, 1.4)

# ---------------------------------------------------------------- left: notifications
func _feed() -> void:
	feed = UI.vbox(6)
	feed.position = Vector2(8, 186)
	feed.custom_minimum_size = Vector2(420, 0)
	feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(feed)

const NOTE_ICON := [["vittoria", "star", "g"], ["vince", "star", "g"], ["sconfitt", "skull", "r"], ["perso", "skull", "r"], ["battaglia", "sword", ""],
	["assedio", "siege", ""], ["fiorini", "coin", ""], ["peste", "plague", "r"], ["fiera", "fair", "g"], ["tempesta", "storm", "r"],
	["carovana", "cart", ""], ["nave", "ship", ""], ["matrimonio", "heart", "g"], ["guerra", "flag", "r"], ["pace", "banner", "g"],
	["prigion", "chain", ""], ["livello", "up", "g"], ["torneo", "shield", ""], ["festa", "cup", "g"], ["prezzi", "scales", ""],
	["taglia", "skull", "r"], ["feudo", "castle", ""], ["incarico", "scroll", ""], ["commessa", "scroll", ""], ["viveri", "food", ""],
	["fame", "food", "r"], ["neve", "snow", ""], ["pioggia", "rain", ""], ["sequestr", "lock", "r"], ["multa", "lock", "r"]]

## a card that slides in, stays a few seconds, then fades
func notify(text: String) -> void:
	if text.strip_edges() == "":
		return
	var low := text.to_lower()
	var glyph := "scroll"
	var tone := ""
	for k in NOTE_ICON:
		if low.contains(k[0]):
			glyph = k[1]
			tone = k[2]
			break
	var accent := UI.GREEN if tone == "g" else (UI.RED if tone == "r" else UI.BRASS)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Ornate.scroll(14))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var h := UI.hbox(10)
	card.add_child(h)
	var seal := Control.new()
	seal.custom_minimum_size = Vector2(44, 44)
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sg := glyph
	var sc := accent
	seal.draw.connect(func():
		# a wax seal pressed with the sign of the news
		seal.draw_circle(Vector2(22, 24), 20, Color(0, 0, 0, 0.25))
		Glyph.paint(seal, "seal", Vector2(0, 0), 44, UI.PARCH)
		seal.draw_circle(Vector2(22, 19.5), 10.5, sc.darkened(0.55) if sc != UI.BRASS else Color(0.45, 0.08, 0.06))
		Glyph.paint(seal, sg, Vector2(13, 10.5), 18, Color(1, 0.85, 0.75)))
	h.add_child(seal)
	var l := UI.wrap(text, 17, UI.INK)
	l.add_theme_constant_override("outline_size", 0)
	l.custom_minimum_size = Vector2(360, 0)
	h.add_child(l)
	feed.add_child(card)
	feed.move_child(card, 0)
	while feed.get_child_count() > 4:
		var old := feed.get_child(feed.get_child_count() - 1)
		feed.remove_child(old)
		old.queue_free()
	card.gui_input.connect(func(e: InputEvent):
		if _tap(e):
			_dismiss(card))
	card.modulate.a = 0.0
	var tw := card.create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.25)
	tw.tween_interval(5.5)
	tw.tween_property(card, "modulate:a", 0.0, 0.6)
	tw.tween_callback(card.queue_free)
	# grows out from the left edge (scale does not fight the column's layout)
	card.draw.connect(func():
		card.pivot_offset = Vector2(0, card.size.y * 0.5)
		card.scale = Vector2(0.6, 0.9)
		var tw2 := card.create_tween()
		tw2.tween_property(card, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT), CONNECT_ONE_SHOT)

func _dismiss(card: Control) -> void:
	var tw := card.create_tween().set_parallel(true)
	tw.tween_property(card, "modulate:a", 0.0, 0.2)
	tw.tween_property(card, "scale", Vector2(0.7, 0.9), 0.2)
	tw.chain().tween_callback(card.queue_free)

# ---------------------------------------------------------------- bottom: where we are going
func _dest() -> void:
	dest_card = PanelContainer.new()
	dest_card.add_theme_stylebox_override("panel", Ornate.rail(2))
	dest_card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dest_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dest_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dest_card.offset_bottom = -100
	add_child(dest_card)
	var h := UI.hbox(8)
	dest_card.add_child(h)
	dest_icon = UI.medal("castle", 38) as Medal
	h.add_child(dest_icon)
	var v := UI.vbox(-2)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	dest_lbl = UI.title("", 17, UI.PARCH)
	v.add_child(dest_lbl)
	dest_eta = UI.label("", 13, UI.MUTED)
	v.add_child(dest_eta)
	h.add_child(UI.icon_button("x", func():
		var m := c.me()
		c.move_to(m["x"], m["y"])
		ws.goal_town = -1
		ws.goal_site = -1
		ws.goal_party = -1, 40, L.t("Fermati")))
	dest_card.visible = false

func _dest_update() -> void:
	var m := c.me()
	var pos := Vector2(m["x"], m["y"])
	var tgt := Vector2(m["tx"], m["ty"])
	var moving := pos.distance_to(tgt) > 0.6
	if not moving:
		if dest_card.visible:
			var tw := dest_card.create_tween()
			tw.tween_property(dest_card, "modulate:a", 0.0, 0.2)
			tw.tween_callback(func(): dest_card.visible = false)
		return
	var nm := L.t("Un punto della mappa")
	var icon := "flag"
	if ws.goal_town >= 0:
		var t: Dictionary = c.towns[ws.goal_town]
		nm = str(t["name"])
		icon = "tower" if t.get("kind", "town") == "castle" else "castle"
	elif ws.goal_site >= 0:
		var st: Dictionary = c.sites[ws.goal_site]
		nm = L.t(st["name"])
		icon = site_icon(str(st["kind"]))
	elif ws.goal_party >= 0:
		var gp := c.party_by_id(ws.goal_party)
		if not gp.is_empty():
			nm = L.t(gp["name"])
			icon = "helm"
	var d := 0.0
	var prev := pos
	for wpt in m.get("way", []):
		var q := Vector2(float(wpt[0]), float(wpt[1]))
		d += prev.distance_to(q)
		prev = q
	d += prev.distance_to(tgt)
	var hours := d / maxf(0.1, c.speed(m))
	var eta := L.t("%d ore") % maxi(1, int(ceil(hours))) if hours < 24.0 else L.t("%.1f giorni") % (hours / 24.0)
	dest_lbl.text = L.t("Verso ") + nm
	dest_eta.text = eta + ("  ·  " + L.t("per la strada") if m.get("road", false) else "") + ("  ·  " + L.t("in pausa") if ws.paused else "")
	dest_icon.kind = icon
	if not dest_card.visible:
		dest_card.visible = true
		dest_card.modulate.a = 0.0
		var tw := dest_card.create_tween()
		tw.tween_property(dest_card, "modulate:a", 1.0, 0.25)

static func site_icon(kind: String) -> String:
	match kind:
		"villaggio": return "village"
		"monastero": return "church"
		"locanda": return "cup"
		"rovina": return "ruin"
		"covo": return "skull"
		"miniera": return "pick"
		"cava": return "pick"
		"saline": return "wave"
		"segheria": return "axe"
		"mulino": return "mill"
	return "flag"

# ---------------------------------------------------------------- under the captain: the goal
func _goal() -> void:
	goal_card = Button.new()
	goal_card.position = Vector2(8, 120)
	goal_card.custom_minimum_size = Vector2(344, 58)
	goal_card.size = Vector2(344, 58)
	goal_card.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed"]:
		goal_card.add_theme_stylebox_override(st, UI.grad_box(Color(0.06, 0.04, 0.025, 0.86), Color(0.11, 0.08, 0.05, 0.86), Color(UI.BRASS, 0.4), 8, 1, 6))
	goal_card.pressed.connect(func(): ws.open_book("missioni", "ambizioni"))
	add_child(goal_card)
	var h := UI.hbox(8)
	h.position = Vector2(8, 5)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal_card.add_child(h)
	goal_icon = Glyph.new()
	goal_icon.custom_minimum_size = Vector2(32, 32)
	goal_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(goal_icon)
	var v := UI.vbox(1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	goal_title = UI.label("", 16, UI.PARCH)
	goal_title.custom_minimum_size = Vector2(288, 0)
	goal_title.clip_text = true
	v.add_child(goal_title)
	goal_sub = UI.label("", 13, UI.MUTED)
	v.add_child(goal_sub)
	goal_bar = UI.bar(0, 100, UI.BRASS, 4, 288)
	v.add_child(goal_bar)
	blockers.append(goal_card)
	hurt_chip = PanelContainer.new()
	hurt_chip.add_theme_stylebox_override("panel", Ornate.chip(Color(UI.RED, 0.8)))
	hurt_chip.position = Vector2(360, 120)
	hurt_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hh := UI.hbox(5)
	hurt_chip.add_child(hh)
	var g := Glyph.new()
	g.kind = "heart"
	g.custom_minimum_size = Vector2(20, 20)
	hh.add_child(g)
	hurt_lbl = UI.label("", 14, UI.PARCH)
	hh.add_child(hurt_lbl)
	add_child(hurt_chip)

func _goal_update() -> void:
	hurt_chip.visible = c.wound > 0
	if c.wound > 0:
		hurt_lbl.text = L.t("Ferito: %d giorni") % c.wound
	var path: String = c.follow
	var s := Ambizioni.current(c, path) if Ambizioni.PATHS.has(path) else {}
	goal_card.visible = not s.is_empty()
	if s.is_empty():
		return
	var key := "%s|%s|%d" % [path, s["title"], int(s["value"])]
	if key == _goal_key:
		return
	_goal_key = key
	goal_icon.kind = Ambizioni.PATHS[path]["icon"]
	goal_icon.queue_redraw()
	goal_title.text = L.t(s["title"])
	goal_sub.text = "%s  ·  %d / %d" % [L.t(Ambizioni.PATHS[path]["name"]), int(s["value"]), int(s["goal"])]
	goal_bar.max_value = maxf(1.0, float(s["goal"]))
	goal_bar.value = float(s["value"])

# ---------------------------------------------------------------- every frame
func refresh(delta: float, instant := false) -> void:
	var m := c.me()
	_goal_update()
	_set_res("gold", float(c.gold), func(x: float) -> String: return _short(int(round(x))), instant)
	_set_res("inf", float(c.influence), func(x: float) -> String: return str(int(round(x))), instant)
	_set_res("men", float(c.men(m)), func(x: float) -> String: return str(int(round(x))), instant)
	var days_food := c.food / maxi(1, Cronache.food_per_day(c))
	_set_res("food", float(days_food), func(x: float) -> String: return str(int(round(x))) + L.t("g"), instant, days_food < 3)
	_set_res("mor", c.morale, func(x: float) -> String: return str(int(round(x))), instant, c.morale < 30)
	(res["food"]["bar"] as ProgressBar).value = clampf(days_food * 10.0, 0, 100)
	(res["mor"]["bar"] as ProgressBar).value = c.morale
	(res["mor"]["bar"] as ProgressBar).add_theme_stylebox_override("fill", UI.sb(UI.GREEN if c.morale >= 50 else (UI.BRASS if c.morale >= 30 else UI.RED), Color(0, 0, 0, 0), 0, 2, 0))
	(res["food"]["bar"] as ProgressBar).add_theme_stylebox_override("fill", UI.sb(UI.GREEN if days_food >= 5 else (UI.BRASS if days_food >= 3 else UI.RED), Color(0, 0, 0, 0), 0, 2, 0))
	var lvl := int(c.hero["lvl"])
	crest.badge = str(lvl)
	crest.progress = float(c.hero["xp"]) / maxf(1.0, float(c.xp_next()))
	if not c.army.is_empty():
		role_lbl.text = L.t("Esercito: %d signori  ·  coesione %d") % [c.army["lords"].size(), int(c.army["cohesion"])]
	elif c.vassal_of != "":
		role_lbl.text = L.t("Vassallo di %s") % L.faction_name(c.vassal_of)
	elif c.contract.is_empty():
		role_lbl.text = L.t("Compagnia libera")
	else:
		role_lbl.text = L.t("Condotta: %s, fino al giorno %d") % [L.faction_name(c.contract["f"]), int(c.contract["until"])]
	var k: float = ws.pace_k()
	var slow := "" if (k > 0.97 or ws.paused) else (L.t("Passo d'uomo") if k < 0.08 else L.t("Il tempo rallenta"))
	if pace_lbl.text != slow:
		pace_lbl.text = slow
	eye_btn.modulate = Color(1.25, 1.1, 0.8) if ws.dist < 16.0 else Color(1, 1, 1, 1)
	dial.queue_redraw()
	minimap.queue_redraw()
	_dest_update()
	_dock_t -= delta
	if _dock_t <= 0.0:
		_dock_t = 1.5
		dock_badges()

static func _short(n: int) -> String:
	if n >= 100000:
		return "%dk" % (n / 1000)
	if n >= 10000:
		return "%.1fk" % (n / 1000.0)
	return str(n)

static func _tap(e: InputEvent) -> bool:
	return e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT

## screen rectangles covered by the HUD (for the name plates on the map)
func covered() -> Array:
	var out: Array = []
	for b in blockers:
		var ctl: Control = b
		if ctl.visible:
			out.append(ctl.get_global_rect())
	if dest_card.visible:
		out.append(dest_card.get_global_rect())
	for ch in feed.get_children():
		out.append((ch as Control).get_global_rect())
	return out
