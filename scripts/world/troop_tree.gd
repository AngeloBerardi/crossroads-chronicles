class_name TroopTree
extends RefCounted
## The troop tree: one page per branch (foot, shooters, horse) with five grades across, a card with
## our own 3D figure for every type, brass lines showing what becomes what, and underneath the sheet
## of the chosen one with its promotions. A fourth page shows the glories of the nine realms.

## where each type sits on its branch: [grade 0..4, row]; chosen so that no two lines cross
const BRANCHES := {
	"fanti": {"recruit": [0, 1.5], "javelin": [1, 0.0], "militia": [1, 2.0],
		"marines": [2, 0.0], "swords": [2, 1.0], "macemen": [2, 2.0], "spears": [2, 3.0],
		"rotellieri": [3, 0.0], "twohanders": [3, 1.0], "halberds": [3, 2.0], "pikes": [3, 3.0]},
	"tiro": {"recruit": [0, 1.4], "javelin": [1, 0.0], "archers": [1, 2.4],
		"handgunners": [2, 0.0], "longbow": [2, 1.7], "xbows": [2, 3.0],
		"pavesari": [3, 2.4], "mcrossbow": [3, 3.6]},
	"cavalli": {"recruit": [0, 1.0], "militia": [1, 1.0], "lightcav": [2, 1.0],
		"knights": [3, 0.0], "stradiots": [3, 1.0], "mcrossbow": [3, 2.0],
		"gendarmi": [4, 0.0]},
}
## the far cultures, one page each: [grade 0..3, row] of every type but the glory (that one is on its own page)
const CULTURE_TREE := {
	"boreali": {"bor_levy": [0, 1.0], "bor_axes": [1, 0.0], "bor_hunters": [1, 2.0], "bor_shields": [2, 0.0], "bor_skiers": [2, 2.0],
		"bor_hearth": [3, 0.0], "bor_riders": [3, 1.5]},
	"steppa": {"ste_herder": [0, 1.0], "ste_fieldarch": [1, 0.0], "ste_lightlance": [1, 2.0], "ste_steppebow": [2, 0.0], "ste_horsearch": [2, 2.0],
		"ste_falcons": [3, 1.0], "ste_cataphract": [3, 2.5]},
	"monti": {"mon_levy": [0, 1.5], "mon_pikes": [1, 0.5], "mon_xbow": [1, 2.5], "mon_close": [2, 0.0], "mon_axes": [2, 1.0],
		"mon_riders": [3, 0.5], "mon_heavyxbow": [3, 2.5]},
	"deserto": {"des_levy": [0, 1.5], "des_dunes": [1, 0.5], "des_slings": [1, 2.5], "des_sabres": [2, 0.0], "des_camels": [2, 1.0],
		"des_veiled": [3, 0.5], "des_fire": [3, 2.5]},
	"savana": {"sav_levy": [0, 1.0], "sav_jav": [1, 0.0], "sav_runners": [1, 2.0], "sav_archers": [2, 0.0], "sav_shields": [2, 2.0],
		"sav_lions": [3, 1.0], "sav_elephants": [3, 2.5]},
	"foresta": {"for_levy": [0, 1.5], "for_blow": [1, 0.5], "for_bamboo": [1, 2.5], "for_vault": [2, 0.0], "for_ambush": [2, 1.5],
		"for_panther": [3, 0.5], "for_buffalo": [3, 2.5]},
	"isole": {"iso_levy": [0, 1.0], "iso_marines": [1, 0.0], "iso_harpoon": [1, 2.0], "iso_boarders": [2, 0.0], "iso_bowmen": [2, 2.0],
		"iso_corsairs": [3, 0.5], "iso_guns": [3, 2.5]},
}
## the names of those pages, in the order of the tabs
const CULTURE_NAMES := [["boreali", "Nord"], ["steppa", "Steppa"], ["monti", "Monti"], ["deserto", "Deserto"], ["savana", "Savana"], ["foresta", "Foresta"], ["isole", "Isole"]]
const GLORY_PAGE := 9
const BRANCH_NAMES := [["fanti", "Fanteria"], ["tiro", "Tiratori"], ["cavalli", "Cavalleria"], ["boreali", "Nord"], ["steppa", "Steppa"], ["monti", "Monti"],
	["deserto", "Deserto"], ["savana", "Savana"], ["foresta", "Foresta"], ["isole", "Isole"], ["glorie", "Glorie"]]
const GRADE := ["Reclute", "Milizia", "Veterani", "Specialisti", "Scelti"]
const ABOUT := {
	"recruit": "Contadini e garzoni appena arruolati. Un bastone, un giacco e tutto da imparare.",
	"militia": "Uomini che hanno già tenuto la riga. Falcetto e cappello di paglia, ma non scappano al primo urlo.",
	"archers": "Tiro rapido a lunga gittata. Nel corpo a corpo vanno protetti.",
	"javelin": "Scattano avanti, lanciano e si ritirano: tormentano chi è lento. Pochi giavellotti, poi di corsa.",
	"swords": "Scudo e spada in cotta di maglia: la fanteria che apre la mischia.",
	"spears": "Muro di lance e scudi: reggono la carica dei cavalli e tengono il terreno.",
	"macemen": "Mazze ferrate: la corazza non li ferma. Contro gli uomini di ferro non c'è di meglio.",
	"marines": "Gente di mare, svelta e senza paura: corrono, si buttano nella mischia e non si fermano.",
	"xbows": "Il dardo passa le armature. Ricarica lenta: vogliono tempo e una buona posizione.",
	"longbow": "L'arco più alto di un uomo: tirano più lontano di tutti e a raffica.",
	"handgunners": "Canne di ferro e polvere: gittata corta, ma una salva apre qualsiasi corazza e semina il terrore.",
	"lightcav": "Cavalli veloci per inseguire, aggirare e prendere i tiratori alle spalle.",
	"rotellieri": "Spada e rotella: entrano tra le picche e rompono le righe serrate.",
	"halberds": "Lama, punta e uncino: tirano giù i cavalieri e aprono le armature.",
	"pikes": "Picche lunghissime in quadrato: nessuna cavalleria li prende di fronte.",
	"twohanders": "Spadoni a due mani: spezzano le aste e falciano i fanti. Soffrono sotto i tiri.",
	"pavesari": "Balestrieri dietro il grande pavese: tirano al coperto anche sotto le frecce.",
	"mcrossbow": "Balestrieri a cavallo: tirano, si spostano, tirano ancora. Non fatevi prendere.",
	"stradiots": "Cavalleria leggera d'oltremare: giavellotti, finte fughe e ritorni improvvisi.",
	"knights": "Cavalli bardati e lancia in resta: la carica che decide la giornata.",
	"gendarmi": "Il fiore della compagnia: piastra intera, destrieri corazzati, la carica più dura.",
	"silverguard": "La guardia bianca di Valdora: scudo alto, alabarda e piastra. Non arretrano di un passo.",
	"brokenlances": "Uomini d'arme di Serrata scesi da cavallo: asce da guerra che stordiscono anche i giganti di ferro.",
	"arsenal": "Balestrieri dell'Arsenale delle Lagune: balestre d'acciaio e corazza da fante.",
	"thorns": "I carnefici dei Rovi: asce enormi e armature irte di spine. Dove passano resta il vuoto.",
	"aurati": "Gli schioppettieri dorati d'Aurelia: canne lunghe sulla forcella, la salva più dura che esista.",
	"ironpikes": "I quadrati di ferro di Monteferro: le picche più lunghe d'Italia, chiusi in nera piastra.",
	"brentacav": "Balestrieri a cavallo di Brentavalle, su destrieri gualdrappati: colpiscono da dove vogliono.",
	"foresters": "I cacciatori di Selvascura: archi di tasso, i più lontani e i più rapidi.",
	"reefmen": "Fiocinatori di Scogliera: lanciano il tridente, poi si avventano con la rete.",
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

## what a type is, in a sentence: the crossroads ones here, the far cultures in the data
static func about(t: String) -> String:
	return String(ABOUT.get(t, DB.UNIT_ABOUT.get(t, "")))

static func known(t: String) -> bool:
	return ABOUT.has(t) or DB.UNIT_ABOUT.has(t)

## the places of the types on a page (a branch of the crossroads or a far culture)
static func layout(key: String) -> Dictionary:
	if BRANCHES.has(key):
		return BRANCHES[key]
	return CULTURE_TREE.get(key, BRANCHES["fanti"])

static func default_choice(c: Campaign) -> String:
	var first := ""
	for r in c.me()["regs"]:
		var t: String = r["type"]
		if not known(t):
			continue
		if first == "":
			first = t
		if Truppe.ready(c, r) > 0:
			return t
	return first if first != "" else "recruit"

## the page a type lives on, keeping the one in view when it has it
static func branch_of(t: String, current: String) -> String:
	if DB.UNITS.get(t, {}).has("realm"):
		return "glorie"
	if CULTURE_TREE.has(current) and CULTURE_TREE[current].has(t):
		return current
	for cul in CULTURE_TREE:
		if CULTURE_TREE[cul].has(t):
			return cul
	if BRANCHES.has(current) and BRANCHES[current].has(t):
		return current
	var order := ["fanti", "tiro", "cavalli"]
	if DB.unit(t)["kind"] == "archer":
		order = ["tiro", "fanti", "cavalli"]
	elif DB.unit(t)["kind"] == "cav":
		order = ["cavalli", "tiro", "fanti"]
	for b in order:
		if BRANCHES[b].has(t):
			return b
	return "fanti"

static func _stack(c: Campaign, t: String) -> Dictionary:
	for r in c.me()["regs"]:
		if r["type"] == t:
			return r
	return {}

## a tab with less air at its sides, so that fourteen of them fit in a row
static func tight(b: Button, pad := 5.0) -> Button:
	for st in ["normal", "hover", "pressed"]:
		var sb := b.get_theme_stylebox(st).duplicate() as StyleBox
		sb.content_margin_left = pad
		sb.content_margin_right = pad
		b.add_theme_stylebox_override(st, sb)
	return b

static func build(book: Libro, body: Control) -> void:
	var c: Campaign = book.c
	if not known(book.sel_unit):
		book.sel_unit = default_choice(c)
	if book.tree_branch == "":
		book.tree_branch = branch_of(book.sel_unit, "")
	var branch: String = book.tree_branch
	var v := UI.vbox(8)
	body.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tabs := UI.hbox(4)
	for bn in BRANCH_NAMES:
		var key: String = bn[0]
		tabs.add_child(tight(UI.tab_button(L.t(bn[1]), func():
			book.tree_branch = key
			if key == "glorie":
				book.sel_unit = DB.UNIQUE[DB.REALMS[0]]
				book.glory_page = 0
			elif not layout(key).has(book.sel_unit):
				book.sel_unit = "recruit" if BRANCHES.has(key) else String(layout(key).keys()[0])
			book._refresh(), key == branch, "", 0, 44, 13)))
	book.troop_tabs(v, "albero", "", tabs)
	if branch == "glorie":
		_glories(book, v)
	else:
		_tree(book, v, layout(branch), 5 if BRANCHES.has(branch) else 4)
	_sheet(book, v)

static func _tree(book: Libro, v: VBoxContainer, at: Dictionary, cols: int) -> void:
	var c: Campaign = book.c
	# --- the five grades
	var heads := UI.hbox(0)
	v.add_child(heads)
	for g in cols:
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
	area.custom_minimum_size = Vector2(0, 300)
	v.add_child(area)
	var rows := 0.0
	for t in at:
		var unit: String = t
		rows = maxf(rows, float(at[unit][1]))
		area.open[unit] = Truppe.unlocked(c, unit)
		var card := _card(c, unit, unit == book.sel_unit)
		card.pressed.connect(func():
			Sfx.play("click")
			book.sel_unit = unit
			book._refresh())
		area.add_child(card)
		area.cards[unit] = card
	var place := func():
		var cw := area.size.x / float(cols)
		var lines := maxf(rows, 3.0)
		var ch := minf(76.0, (area.size.y - lines * 2.0) / (lines + 1.0))
		var step := (area.size.y - ch) / lines
		var shift := (lines - rows) * step * 0.5
		for unit in area.cards:
			var card: Control = area.cards[unit]
			card.position = Vector2(float(at[unit][0]) * cw + 3, shift + float(at[unit][1]) * step)
			card.size = Vector2(cw - 28, ch)
		area.queue_redraw()
	area.resized.connect(place)
	place.call_deferred()

## the realms and the soldiers only they raise (in pages)
static func _glories(book: Libro, v: VBoxContainer) -> void:
	var c: Campaign = book.c
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(grid)
	var pages := int(ceil(DB.REALMS.size() / float(GLORY_PAGE)))
	book.glory_page = clampi(book.glory_page, 0, pages - 1)
	# the page of the chosen one, when it was picked from elsewhere
	for k in DB.REALMS.size():
		if DB.UNIQUE[DB.REALMS[k]] == book.sel_unit and k / GLORY_PAGE != book.glory_page and not book.glory_turned:
			book.glory_page = k / GLORY_PAGE
	book.glory_turned = false
	for k in range(book.glory_page * GLORY_PAGE, mini(DB.REALMS.size(), (book.glory_page + 1) * GLORY_PAGE)):
		var f: String = DB.REALMS[k]
		var unit: String = DB.UNIQUE[f]
		var cap := _capital(c, f)
		var open: bool = not cap.is_empty() and Schiere.glory_open(c, cap)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.clip_contents = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 86)
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, Ornate.card("active" if unit == book.sel_unit else st, 0))
		UI.juice(b)
		b.pressed.connect(func():
			Sfx.play("click")
			book.sel_unit = unit
			book._refresh())
		grid.add_child(b)
		var row := UI.hbox(6)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 6; row.offset_right = -6; row.offset_top = 3; row.offset_bottom = -3
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(row)
		var pic := TextureRect.new()
		pic.texture = Portraits.unit(unit, 150, 160, DB.faction_color(f))
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(82, 0)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(pic)
		var tv := UI.vbox(1)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tv)
		var nl := UI.title(L.unit_name(unit), 15, UI.BRASS if unit == book.sel_unit else UI.PARCH)
		nl.clip_text = true
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tv.add_child(nl)
		var fl := UI.label(L.faction_name(f), 12, DB.faction_color(f).lightened(0.35))
		fl.clip_text = true
		tv.add_child(fl)
		var wl := UI.label(L.t("Capitale: %s") % (cap.get("name", "?")), 12, UI.MUTED)
		wl.clip_text = true
		tv.add_child(wl)
		var st := _stack(c, unit)
		var ol := UI.label((L.t("In compagnia: %d") % int(st["men"])) if not st.is_empty() else L.t("Vi seguirebbero" if open else "Serve un legame"), 12,
			UI.GREEN.lightened(0.3) if open else UI.RED.lightened(0.35))
		tv.add_child(ol)

	if pages > 1:
		var nav := UI.hbox(10)
		nav.alignment = BoxContainer.ALIGNMENT_CENTER
		nav.add_child(UI.icon_button("back", func():
			book.glory_page = (book.glory_page + pages - 1) % pages
			book.glory_turned = true
			book._refresh(), 40, L.t("Pagina precedente")))
		var pl := UI.label("%d / %d" % [book.glory_page + 1, pages], 15, UI.MUTED)
		pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		nav.add_child(pl)
		nav.add_child(UI.icon_button("play", func():
			book.glory_page = (book.glory_page + 1) % pages
			book.glory_turned = true
			book._refresh(), 40, L.t("Pagina seguente")))
		v.add_child(nav)

static func _capital(c: Campaign, f: String) -> Dictionary:
	for t in c.towns:
		if t.get("capital", "") == f:
			return t
	return {}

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
	pic.texture = Portraits.unit(t, 280, 270, DB.faction_color(str(u["realm"]))) if u.has("realm") else Portraits.unit(t, 280, 270)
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
	mid.add_child(UI.wrap(L.t(about(t)), 14, UI.PARCH))
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 4)
	var ab: String = str(u.get("ab", ""))
	if ab != "":
		chips.add_child(UI.ichip(DB.ABILITIES[ab]["icon"], L.t(DB.ABILITIES[ab]["name"]), UI.BRASS))
	var stats := [["heart", "Vita", int(u["hp"])], ["swords", "Attacco", int(u["atk"])], ["shield", "Difesa", int(u["def"])], ["axe", "Danno", int(u["dmg"])],
		["helm", "Armatura", int(u["armor"])], ["coin", "Paga", int(u["upkeep"])]]
	if u.has("mdmg"):
		stats.insert(4, ["bow", "Tiro", int(u["mdmg"])])
	for s in stats:
		chips.add_child(UI.ichip(s[0], L.t("Paga %d ogni 10") % s[2] if s[1] == "Paga" else "%s %d" % [L.t(s[1]), s[2]], UI.PARCH))
	mid.add_child(chips)
	# --- what it takes, and the promotions
	var right := UI.vbox(5)
	right.custom_minimum_size = Vector2(430, 0)
	row.add_child(right)
	var st := _stack(c, t)
	var have := 0 if st.is_empty() else int(st["men"])
	var ready := 0 if st.is_empty() else Truppe.ready(c, st)
	if u.has("realm"):
		var cap := _capital(c, str(u["realm"]))
		right.add_child(UI.section(L.t("Come arruolarli"), 14))
		right.add_child(UI.wrap(L.t("Si arruolano a %s, la loro capitale, chiunque la tenga.") % cap.get("name", "?"), 14, UI.PARCH))
		right.add_child(UI.wrap(L.t(Schiere.GLORY_LOCK) + "  " + L.t("In compagnia: %d") % have, 13, UI.MUTED))
		return
	right.add_child(UI.section(L.t("Promozioni"), 14))
	if not Truppe.TREE.has(t):
		right.add_child(UI.wrap(L.t("È il grado più alto del suo ramo.") + "  " + L.t("In compagnia: %d") % have, 14, UI.MUTED))
		return
	right.add_child(UI.label(L.t("In compagnia: %d  ·  pronti: %d  ·  %d punti a uomo") % [have, ready, Truppe.need(c, t)], 13, UI.GREEN.lightened(0.3) if ready > 0 else UI.MUTED))
	var first := true
	var choices := GridContainer.new()
	choices.columns = 2
	choices.add_theme_constant_override("h_separation", 6)
	choices.add_theme_constant_override("v_separation", 4)
	right.add_child(choices)
	for to in Truppe.TREE[t]:
		var tt: String = to
		var open := Truppe.unlocked(c, tt)
		var each := Truppe.cost_each(c, t, tt)
		var n := mini(ready, c.gold / maxi(1, each))
		var can := open and n > 0
		var text := L.t("%s\nbloccato") % L.unit_name(tt)
		if open:
			text = L.t("%s ×%d\n%d fiorini") % [L.unit_name(tt), n, each * n] if n > 0 else L.t("%s\n%d fiorini a uomo") % [L.unit_name(tt), each]
		var go := func():
			book._say(Truppe.promote(c, t, tt, n))
			book._refresh()
		var pb: Button
		if can and first:
			pb = UI.primary(text, go, 0, 44)
			first = false
		else:
			pb = UI.button(text, go, 0, 44)
		pb.add_theme_font_size_override("font_size", 13)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.clip_text = true
		pb.disabled = not can
		choices.add_child(pb)
