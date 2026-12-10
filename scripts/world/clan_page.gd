class_name ClanPage
extends RefCounted
## The clan's pages: the house at a glance (rank and banner, family, companions, fiefs, bands
## on the march, the day's ledger), then fiefs, bands and the standing of the company.

const PERK := {"ranged": "Tiro", "medic": "Cure", "scout": "Marcia", "trade": "Mercato", "charge": "Cariche", "diplomacy": "Paci", "morale": "Morale", "food": "Viveri"}
const GOOD := Color(0.55, 0.84, 0.46)
const BAD := Color(0.93, 0.47, 0.4)

static func build(book: Libro, body: Control) -> void:
	if book.sub == "":
		book.sub = "clan"
	var root := UI.vbox(10)
	body.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tabs := UI.hbox(6)
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	for t in [["clan", "Il clan"], ["feudi", "Feudi e rendite"], ["squadre", "Squadre e carovane"], ["condotta", "Rango e condotta"]]:
		var key: String = t[0]
		tabs.add_child(UI.tab_button(L.t(t[1]), func():
			book.sub = key
			book.note = ""
			book._refresh(), key == book.sub, "", 220, 46, 14))
	root.add_child(tabs)
	var area := Control.new()
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(area)
	match book.sub:
		"feudi": _fiefs_page(book, area)
		"squadre": _bands_page(book, area)
		"condotta": _standing_page(book, area)
		_: _overview(book, area)

# ---------------------------------------------------------------- the house at a glance
static func _overview(book: Libro, area: Control) -> void:
	var c: Campaign = book.c
	var cols: Array = book._columns(area, [590, 0])
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	# rank and banner
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", Ornate.panel(10))
	left.add_child(head)
	var hh := UI.hbox(14)
	head.add_child(hh)
	var hv := UI.vbox(5)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hh.add_child(hv)
	var tier := Politica.clan_tier(c)
	hv.add_child(UI.title(L.t("Clan di %s  ·  rango %d") % [str(c.hero["name"]), tier], 19, UI.PARCH))
	var nx := Politica.next_tier_renown(c)
	hv.add_child(UI.label(L.t("Fama: %d / %d") % [c.renown, nx], 15))
	hv.add_child(UI.bar(c.renown, nx, UI.BRASS, 12))
	var ih := UI.hbox(10)
	ih.add_child(UI.label(L.t("Influenza: %d") % c.influence, 15))
	var ib := UI.bar(c.influence, maxf(300.0, c.influence), UI.BRASS, 9, 130)
	ib.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ih.add_child(ib)
	hv.add_child(ih)
	var flag := TextureRect.new()
	flag.texture = Ornate.banner_tex(160.0)
	flag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flag.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	flag.custom_minimum_size = Vector2(92, 96)
	hh.add_child(flag)
	# family
	left.add_child(UI.section(L.t("Famiglia e capitani"), 15))
	var fam := HFlowContainer.new()
	fam.add_theme_constant_override("h_separation", 18)
	fam.add_theme_constant_override("v_separation", 8)
	left.add_child(fam)
	fam.add_child(_person(Portraits.bust("captain", str(c.hero["name"]), false, 144),
		L.t("%s (livello %d)") % [str(c.hero["name"]), int(c.hero["lvl"])], UI.chip(L.t("Capitano"), UI.BRASS, 13)))
	var heirs := Nobili.heirs(c)
	for h in Nobili.player_family(c):
		var spouse: bool = str(h["name"]) == c.spouse
		var role := L.t("Coniuge") if spouse else (L.t("Figlia") if h["female"] else L.t("Figlio"))
		var under: Control = UI.chip("%s  ·  %d %s" % [role, Nobili.age_of(c, h), L.t("anni")], UI.MUTED, 13)
		if not spouse and heirs.has(h):
			var hid: int = int(h["id"])
			var key := "heir:%d" % hid
			# the captain retires for good: ask twice
			under = UI.pill(L.t("Confermi?") if book.sel_comp == key else L.t("Cedi il comando"), func():
				if book.sel_comp == key:
					Nobili.pass_to_heir(c, hid)
					book.sel_comp = ""
				else:
					book.sel_comp = key
				book._refresh(), book.sel_comp == key, 0, 44)
		fam.add_child(_person(Portraits.bust("noble", str(h["name"]), bool(h["female"]), 144), str(h["name"]), under))
	if Nobili.player_family(c).is_empty():
		var none := UI.wrap(L.t("Nessun coniuge: ci si sposa corteggiando alle feste e nei castelli."), 13, UI.MUTED)
		none.custom_minimum_size = Vector2(260, 0)
		fam.add_child(none)
	# companions
	left.add_child(UI.section(L.t("Compagni e specialisti"), 15))
	if c.companions.is_empty():
		left.add_child(UI.wrap(L.t("Nessun compagno. Si trovano nelle locande e nelle taverne."), 15, UI.MUTED))
	var roles: Dictionary = c.hero.get("roles", {})
	for id in c.companions:
		_companion(book, left, id, roles)
	# fiefs, bands, ledger
	var mine := c.towns.filter(func(t): return t["f"] == "player")
	right.add_child(UI.section(L.t("Feudi e presidi") + ("  (%d)" % mine.size() if mine.size() > 2 else ""), 15))
	if mine.is_empty():
		right.add_child(_note(L.t("Nessun feudo. Si conquistano con l'assedio, o si ricevono servendo un regno."), "castle"))
	for k in mini(2, mine.size()):
		right.add_child(_fief(book, mine[k]))
	var groups := _groups(c)
	right.add_child(UI.section(L.t("Squadre e carovane in marcia") + ("  (%d)" % groups.size() if groups.size() > 2 else ""), 15))
	if groups.is_empty():
		right.add_child(_note(L.t("Nessuna in marcia. I compagni guidano squadre; le carovane si fondano al mercato."), "horse"))
	for k in mini(2, groups.size()):
		right.add_child(_group(c, groups[k]))
	right.add_child(UI.section(L.t("Bilancio del giorno"), 15))
	right.add_child(_ledger(c))
	right.add_child(UI.primary(L.t("Gestisci le squadre"), func():
		book.sub = "squadre"
		book._refresh(), 260, 50))
	(right.get_child(right.get_child_count() - 1) as Control).size_flags_horizontal = Control.SIZE_SHRINK_CENTER

static func _person(tex: Texture2D, who: String, under: Control) -> Control:
	var h := UI.hbox(10)
	h.add_child(Portraits.round_of(tex, 66))
	var v := UI.vbox(4)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(UI.label(who, 17, UI.PARCH))
	under.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(under)
	h.add_child(v)
	return h

## one companion: face, name, the post he holds and what he is good at; tap to give a post
static func _companion(book: Libro, v: VBoxContainer, id: String, roles: Dictionary) -> void:
	var c: Campaign = book.c
	var k := Cronache.companion(id)
	var role := ""
	for rk in roles:
		if roles[rk] == id:
			role = rk
	var open: bool = book.sel_comp == id
	var b := _row_button(50, func():
		book.sel_comp = "" if open else id
		book._refresh(), open)
	var row: HBoxContainer = b.get_child(0)
	row.add_child(Portraits.round_of(Portraits.companion(id, 96), 44))
	var nm := UI.label(L.t(k["name"]), 17, UI.PARCH)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(nm)
	for ch in [UI.chip(L.t(Eroe.ROLES[role]["name"]) if role != "" else L.t("Senza ruolo"), UI.BRASS if role != "" else UI.MUTED, 13),
			UI.chip(L.t(PERK.get(k["perk"], "Compagno")), UI.MUTED, 13)]:
		(ch as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		(ch as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ch)
	v.add_child(b)
	if not open:
		return
	v.add_child(UI.wrap(L.t(k["desc"]), 14, UI.MUTED))
	var rh := UI.hbox(4)
	var cid := id
	for rk in Eroe.ROLES:
		var rkk: String = rk
		var p := UI.pill(L.t(Eroe.ROLES[rk]["name"]), func():
			var rr: Dictionary = c.hero.get("roles", {})
			if rr.get(rkk, "") == cid:
				rr.erase(rkk)
			else:
				for q in rr.keys():
					if rr[q] == cid:
						rr.erase(q)
				rr[rkk] = cid
			c.hero["roles"] = rr
			book._refresh(), role == rk, 0, 44)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rh.add_child(p)
	v.add_child(rh)
	for rk in Eroe.ROLES:
		v.add_child(UI.wrap(L.t(Eroe.ROLES[rk]["name"]) + ": " + L.t(Eroe.ROLES[rk]["desc"]), 13, UI.BRASS if role == rk else UI.MUTED))

static func _row_button(h: float, cb: Callable, lit := false) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, Ornate.card("active" if lit else st, 0))
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	var row := UI.hbox(10)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10; row.offset_right = -10
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	return b

static func _note(text: String, glyph: String) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ornate.inset(10))
	var h := UI.hbox(10)
	h.add_child(UI.engraved(glyph, 30, UI.MUTED))
	h.add_child(UI.wrap(text, 14, UI.MUTED))
	p.add_child(h)
	return p

static func _fief(book: Libro, t: Dictionary) -> Button:
	Regno.fief(t)
	var tid: int = int(t["id"])
	return UI.entry("castle", str(t["name"]), L.t("Rendita +%d al giorno  ·  guarnigione %d / %d  ·  lealtà %d") % [Regno.rent(book.c, t), int(t["garrison"]), Regno.garrison_cap(t), int(t["loyal"])],
		func(): book.ws.go_to_town(tid), true, 54)

static func _groups(c: Campaign) -> Array:
	return c.parties.filter(func(p): return p["kind"] == "clan" or (p["kind"] == "caravan" and p.get("own", false)))

static func _group(c: Campaign, p: Dictionary) -> Control:
	if p["kind"] == "caravan":
		return UI.entry("coin", L.t(p["name"]), L.t("%d uomini di scorta  ·  gira le città amiche") % c.men(p), func(): pass, true, 54)
	var b := _row_button(54, func(): pass)
	var row: HBoxContainer = b.get_child(0)
	row.add_child(Portraits.round_of(Portraits.companion(str(p.get("comp", "")), 96), 46))
	var v := UI.vbox(0)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(UI.title(L.t("Squadra di %s") % L.t(p["name"]), 16, UI.PARCH))
	v.add_child(UI.label(L.t("%d uomini  ·  a caccia di briganti") % c.men(p), 14, UI.MUTED))
	row.add_child(v)
	return b

## the day's money: what comes in on the left, what goes out on the right, the difference below
static func _ledger(c: Campaign) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ornate.inset(10))
	var v := UI.vbox(5)
	p.add_child(v)
	var two := UI.hbox(18)
	v.add_child(two)
	var rows := Politica.accounts(c)
	var tot := 0
	for side in [[true, "Entrate"], [false, "Spese"]]:
		var col := UI.vbox(1)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		two.add_child(col)
		var sum := 0
		var lines: Array = []
		for r in rows:
			var amount := int(r[1])
			if (amount >= 0) == bool(side[0]):
				sum += amount
				lines.append([r[0], amount])
		tot += sum
		var h := UI.hbox(8)
		var t := UI.title(L.t(side[1]), 14, UI.PARCH)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)
		h.add_child(UI.label("%+d" % sum if sum != 0 else "0", 16, GOOD if side[0] else BAD))
		col.add_child(h)
		for l in lines:
			col.add_child(UI.label("%s: %+d" % [L.t(l[0]), l[1]], 13, UI.MUTED))
	var nh := UI.hbox(8)
	var nl := UI.title(L.t("Bilancio netto"), 14, UI.PARCH)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nh.add_child(nl)
	nh.add_child(UI.title(L.t("%+d fiorini al giorno") % tot, 16, GOOD if tot >= 0 else BAD))
	v.add_child(nh)
	return p

# ---------------------------------------------------------------- fiefs and income
static func _fiefs_page(book: Libro, area: Control) -> void:
	var c: Campaign = book.c
	var cols: Array = book._columns(area, [0, 460])
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	var mine := c.towns.filter(func(t): return t["f"] == "player")
	left.add_child(UI.section(L.t("Feudi e presidi"), 15))
	if mine.is_empty():
		left.add_child(_note(L.t("Nessun feudo. Si conquistano con l'assedio, o si ricevono servendo un regno."), "castle"))
	else:
		left.add_child(UI.wrap(L.t("Toccate un feudo per mandarci la compagnia."), 14, UI.MUTED))
	for t in mine:
		left.add_child(_fief(book, t))
	right.add_child(UI.section(L.t("Bilancio del giorno"), 15))
	right.add_child(_ledger(c))

# ---------------------------------------------------------------- bands and caravans
static func _bands_page(book: Libro, area: Control) -> void:
	var c: Campaign = book.c
	var cols: Array = book._columns(area, [0, 460])
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	var groups := _groups(c)
	left.add_child(UI.section(L.t("Squadre e carovane in marcia"), 15))
	if groups.is_empty():
		left.add_child(_note(L.t("Nessuna in marcia. I compagni guidano squadre; le carovane si fondano al mercato."), "horse"))
	for p in groups:
		left.add_child(_group(c, p))
	right.add_child(UI.section(L.t("Ordini"), 15))
	var bands := c.parties.filter(func(p): return p["kind"] == "clan").size()
	right.add_child(UI.label(L.t("Squadre in giro: %d di %d") % [bands, Regno.max_bands(c)], 16))
	right.add_child(UI.wrap(L.t("Una squadra parte con il reparto più numeroso e dà la caccia ai briganti, restando vicina a voi."), 14, UI.MUTED))
	if book.note != "":
		right.add_child(UI.wrap(book.note, 15, BAD))
	var go := UI.primary(L.t("Affida una squadra"), func():
		var why := ""
		for id in c.companions:
			why = Regno.send_band(c, id)
			if why == "":
				break
		book.note = L.t(why) if why != "" else ""
		book._refresh(), 0, 54)
	go.disabled = c.companions.is_empty()
	right.add_child(go)
	var back := UI.button(L.t("Richiama le squadre"), func():
		Regno.recall_bands(c)
		book.note = ""
		book._refresh(), 0, 50)
	back.disabled = bands == 0
	right.add_child(back)
	if c.companions.is_empty():
		right.add_child(UI.wrap(L.t("Serve un compagno: si trovano nelle locande e nelle taverne."), 14, UI.MUTED))

# ---------------------------------------------------------------- rank and service
static func _standing_page(book: Libro, area: Control) -> void:
	var c: Campaign = book.c
	var cols: Array = book._columns(area, [0, 460])
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	left.add_child(UI.section(L.t("La condotta"), 15))
	var now := L.t("Compagnia libera, senza padroni.")
	if c.vassal_of != "":
		now = L.t("Siete vassallo di %s.") % L.faction_name(c.vassal_of)
	elif Politica.my_realm(c) == "player":
		now = L.t(Regno.realm_name(c)) + "  ·  " + L.t("regno vostro")
	elif not c.contract.is_empty():
		now = L.t("Mercenari al soldo di %s fino al giorno %d.") % [L.faction_name(c.contract["f"]), int(c.contract["until"])]
	left.add_child(UI.title(now, 18, UI.BRASS))
	if not c.contract.is_empty():
		left.add_child(UI.label(L.t("Soldo: %d fiorini al giorno") % int(c.contract["pay"]), 16))
	left.add_child(UI.wrap(L.t("Firmate una condotta in città per servire un regno da mercenari, giurate fedeltà parlando con un signore, o conquistate un castello per fondare un regno vostro."), 15, UI.MUTED))
	right.add_child(UI.section(L.t("Il rango"), 15))
	right.add_child(UI.label(L.t("Rango %d  ·  fama %d / %d") % [Politica.clan_tier(c), c.renown, Politica.next_tier_renown(c)], 17))
	right.add_child(UI.bar(c.renown, Politica.next_tier_renown(c), UI.BRASS, 10))
	right.add_child(UI.wrap(L.t("Il rango del clan porta più reparti al seguito, più squadre guidate dai compagni e il rispetto dei signori. Si sale con la fama: battaglie, tornei, incarichi."), 15, UI.MUTED))
	right.add_child(UI.wrap(L.t("Rango 1: condotte da mercenario. Rango 2: giurare fedeltà a un regno. Rango 3: fondare un regno vostro. Ogni rango: una bottega e un reparto in più."), 15, UI.MUTED))
