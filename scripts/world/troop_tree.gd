class_name TroopTree
extends RefCounted
## The troop tree page: five grades across, a card with our own 3D figure for every type, brass
## lines showing what becomes what, and underneath the sheet of the chosen one with its promotions.

## where each type sits: [grade 0..4, row 0..4]; chosen so that no two lines cross
const AT := {
	"recruit": [0, 2.25],
	"militia": [1, 1.0], "archers": [1, 4.0],
	"lightcav": [2, 0.0], "swords": [2, 1.0], "spears": [2, 2.5], "xbows": [2, 4.0],
	"knights": [3, 0.0], "rotellieri": [3, 1.0], "halberds": [3, 2.0], "pikes": [3, 3.0], "pavesari": [3, 4.0],
	"gendarmi": [4, 0.0],
}
const GRADE := ["Reclute", "Milizia", "Veterani", "Specialisti", "Scelti"]
const ABOUT := {
	"recruit": "Contadini e garzoni appena arruolati. Un bastone, un giacco e tutto da imparare.",
	"militia": "Uomini che hanno già tenuto la riga. Falcetto e cappello di paglia, ma non scappano al primo urlo.",
	"archers": "Tiro rapido a lunga gittata. Nel corpo a corpo vanno protetti.",
	"swords": "Scudo e spada in cotta di maglia: la fanteria che apre la mischia.",
	"spears": "Muro di lance e scudi: reggono la carica dei cavalli e tengono il terreno.",
	"xbows": "Il dardo passa le armature. Ricarica lenta: vogliono tempo e una buona posizione.",
	"lightcav": "Cavalli veloci per inseguire, aggirare e prendere i tiratori alle spalle.",
	"rotellieri": "Spada e rotella: entrano tra le picche e rompono le righe serrate.",
	"halberds": "Lama, punta e uncino: tirano giù i cavalieri e aprono le armature.",
	"pikes": "Picche lunghissime in quadrato: nessuna cavalleria li prende di fronte.",
	"pavesari": "Balestrieri dietro il grande pavese: tirano al coperto anche sotto le frecce.",
	"knights": "Cavalli bardati e lancia in resta: la carica che decide la giornata.",
	"gendarmi": "Il fiore della compagnia: piastra intera, destrieri corazzati, la carica più dura.",
}

class Lines extends Control:
	var cards := {}
	var open := {}
	var chosen := ""
	func _draw() -> void:
		var lit: Array = []
		for pass_lit in [false, true]:
			for from in cards:
				for to in Truppe.TREE.get(from, []):
					if not cards.has(to):
						continue
					var hot: bool = to == chosen or from == chosen
					if hot != pass_lit:
						continue
					var a: Control = cards[from]
					var b: Control = cards[to]
					var p0 := a.position + Vector2(a.size.x, a.size.y * 0.5)
					var p1 := b.position + Vector2(0, b.size.y * 0.5)
					var mx := (p0.x + p1.x) * 0.5
					var col := Ornate.LINE_H if hot else (Ornate.LINE if bool(open.get(to, true)) else Ornate.LINE_D)
					var w := 2.5 if hot else 1.5
					draw_polyline(PackedVector2Array([p0, Vector2(mx, p0.y), Vector2(mx, p1.y), p1 - Vector2(6, 0)]), col, w, true)
					draw_colored_polygon(PackedVector2Array([p1, p1 + Vector2(-8, -5), p1 + Vector2(-8, 5)]), col)

static func default_choice(c: Campaign) -> String:
	var first := ""
	for r in c.me()["regs"]:
		var t: String = r["type"]
		if not AT.has(t):
			continue
		if first == "":
			first = t
		if Truppe.ready(c, r) > 0:
			return t
	return first if first != "" else "recruit"

static func _stack(c: Campaign, t: String) -> Dictionary:
	for r in c.me()["regs"]:
		if r["type"] == t:
			return r
	return {}

static func build(book: Libro, body: Control) -> void:
	var c: Campaign = book.c
	if not AT.has(book.sel_unit):
		book.sel_unit = default_choice(c)
	var v := UI.vbox(8)
	body.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	book.troop_tabs(v, "albero", L.t("Albero delle truppe"))
	# --- the five grades
	var heads := UI.hbox(0)
	v.add_child(heads)
	for g in 5:
		var cell := UI.vbox(1)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heads.add_child(cell)
		var pl := PanelContainer.new()
		pl.add_theme_stylebox_override("panel", Ornate.plaque(6))
		var ml := MarginContainer.new()
		ml.add_theme_constant_override("margin_left", 4)
		ml.add_theme_constant_override("margin_right", 14)
		ml.add_child(pl)
		cell.add_child(ml)
		var ht := UI.title(L.t("Grado %d") % (g + 1) + "  ·  " + L.t(GRADE[g]), 13, UI.PARCH)
		ht.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pl.add_child(ht)
		var note := ""
		var col := UI.MUTED
		if g >= 3:
			var open := Eroe.fx(c, "tier4" if g == 3 else "tier5") > 0.0
			note = L.t("Aperto dal talento") if open else L.t("Talento: %s") % L.t("Maestri d'armi" if g == 3 else "Le lance del condottiero")
			col = UI.GREEN.lightened(0.25) if open else UI.RED.lightened(0.35)
		elif Truppe.NEED.has(g + 1):
			note = L.t("%d punti per salire") % Truppe.NEED[g + 1]
		var nl := UI.label(note, 12, col)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.clip_text = true
		cell.add_child(nl)
	# --- the tree itself
	var area := Lines.new()
	area.chosen = book.sel_unit
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.custom_minimum_size = Vector2(0, 340)
	v.add_child(area)
	for t in AT:
		var unit: String = t
		area.open[unit] = Truppe.unlocked(c, unit)
		var card := _card(c, unit, unit == book.sel_unit)
		card.pressed.connect(func():
			Sfx.play("click")
			book.sel_unit = unit
			book._refresh())
		area.add_child(card)
		area.cards[unit] = card
	var place := func():
		var cw := area.size.x / 5.0
		var ch := minf(74.0, (area.size.y - 4 * 4.0) / 5.0)
		var step := (area.size.y - ch) / 4.0
		for unit in area.cards:
			var card: Control = area.cards[unit]
			card.position = Vector2(float(AT[unit][0]) * cw + 3, float(AT[unit][1]) * step)
			card.size = Vector2(cw - 28, ch)
		area.queue_redraw()
	area.resized.connect(place)
	place.call_deferred()
	_sheet(book, v)

static func _card(c: Campaign, t: String, chosen: bool) -> Button:
	var u := DB.unit(t)
	var open := Truppe.unlocked(c, t)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.clip_contents = true
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, Ornate.card("active" if chosen else st, 0))
	UI.juice(b)
	var row := UI.hbox(2)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 4; row.offset_right = -4; row.offset_top = 3; row.offset_bottom = -3
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var pic := TextureRect.new()
	pic.texture = Portraits.unit(t, 128, 136)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(68, 0)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not open:
		pic.modulate = Color(0.55, 0.55, 0.6)
	row.add_child(pic)
	var tv := UI.vbox(0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(tv)
	var name := L.unit_name(t)
	var nl := UI.title(name, 14 if name.length() <= 12 else 12, UI.BRASS if chosen else (UI.PARCH if open else UI.MUTED))
	nl.clip_text = true
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tv.add_child(nl)
	var rl := UI.label(L.t(Truppe.ROLE[Truppe.role(t)]), 11, UI.MUTED)
	tv.add_child(rl)
	var sl := UI.label(L.t("Vita %d · Att %d · Dif %d") % [int(u["hp"]), int(u["atk"]), int(u["def"])], 11, UI.MUTED)
	sl.clip_text = true
	tv.add_child(sl)
	var stars := UI.hbox(1)
	stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in 5:
		var sg := UI.engraved("star", 11, UI.BRASS if k < Truppe.tier(t) else Color(Ornate.LINE_D, 0.6))
		stars.add_child(sg)
	tv.add_child(stars)
	# how many of these march with you, and how many are ready to move up
	var st := _stack(c, t)
	var corner := UI.hbox(2)
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	corner.offset_right = -3; corner.offset_bottom = -2
	b.add_child(corner)
	if not st.is_empty():
		if Truppe.ready(c, st) > 0:
			corner.add_child(UI.chip("+%d" % Truppe.ready(c, st), UI.GREEN.lightened(0.25), 11))
		corner.add_child(UI.chip("×%d" % int(st["men"]), UI.BRASS, 11))
	if not open:
		corner.add_child(UI.engraved("lock", 16, UI.MUTED))
	return b

static func _sheet(book: Libro, v: VBoxContainer) -> void:
	var c: Campaign = book.c
	var t: String = book.sel_unit
	var u := DB.unit(t)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Ornate.panel(10))
	panel.custom_minimum_size = Vector2(0, 150)
	v.add_child(panel)
	var row := UI.hbox(14)
	panel.add_child(row)
	var pic := TextureRect.new()
	pic.texture = Portraits.unit(t, 280, 270)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(140, 134)
	row.add_child(pic)
	var mid := UI.vbox(4)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(mid)
	var head := UI.hbox(10)
	head.add_child(UI.title(L.unit_name(t), 20, UI.BRASS))
	var kind := UI.label(L.t("Grado %d") % Truppe.tier(t) + "  ·  " + L.t(Truppe.ROLE[Truppe.role(t)]), 14, UI.MUTED)
	kind.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(kind)
	mid.add_child(head)
	mid.add_child(UI.wrap(L.t(ABOUT.get(t, "")), 14, UI.PARCH))
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 4)
	var stats := [["heart", "Vita", int(u["hp"])], ["swords", "Attacco", int(u["atk"])], ["shield", "Difesa", int(u["def"])], ["axe", "Danno", int(u["dmg"])],
		["helm", "Armatura", int(u["armor"])], ["coin", "Paga", int(u["upkeep"])]]
	if u.has("mdmg"):
		stats.insert(4, ["bow", "Tiro", int(u["mdmg"])])
	for s in stats:
		chips.add_child(UI.ichip(s[0], L.t("Paga %d ogni 10") % s[2] if s[1] == "Paga" else "%s %d" % [L.t(s[1]), s[2]], UI.PARCH))
	mid.add_child(chips)
	# --- what it takes, and the promotions
	var right := UI.vbox(5)
	right.custom_minimum_size = Vector2(360, 0)
	row.add_child(right)
	var st := _stack(c, t)
	var have := 0 if st.is_empty() else int(st["men"])
	var ready := 0 if st.is_empty() else Truppe.ready(c, st)
	right.add_child(UI.section(L.t("Promozioni"), 14))
	if not Truppe.TREE.has(t):
		right.add_child(UI.wrap(L.t("È il grado più alto del suo ramo.") + "  " + L.t("In compagnia: %d") % have, 14, UI.MUTED))
		return
	right.add_child(UI.label(L.t("In compagnia: %d  ·  pronti: %d  ·  %d punti a uomo") % [have, ready, Truppe.need(c, t)], 13, UI.GREEN.lightened(0.3) if ready > 0 else UI.MUTED))
	var first := true
	for to in Truppe.TREE[t]:
		var tt: String = to
		var open := Truppe.unlocked(c, tt)
		var each := Truppe.cost_each(c, t, tt)
		var n := mini(ready, c.gold / maxi(1, each))
		var can := open and n > 0
		var text := L.t("%s  ·  bloccato") % L.unit_name(tt)
		if open:
			text = L.t("%s  ×%d  ·  %d fiorini") % [L.unit_name(tt), n, each * n] if n > 0 else L.t("%s  ·  %d fiorini a uomo") % [L.unit_name(tt), each]
		var go := func():
			book._say(Truppe.promote(c, t, tt, n))
			book._refresh()
		var pb: Button
		if can and first:
			pb = UI.primary(text, go, 0, 44)
			first = false
		else:
			pb = UI.button(text, go, 0, 44)
		pb.add_theme_font_size_override("font_size", 14)
		pb.disabled = not can
		right.add_child(pb)
