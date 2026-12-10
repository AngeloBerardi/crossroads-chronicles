class_name SiegePage
extends RefCounted
## The pages of a siege: your camp before enemy walls (engines, bombardment, hunger, terms, assault)
## and the defence of a town of yours. Built into the side menu of the place.

## the camp before an enemy town
static func build(w, v: VBoxContainer, tid: int) -> void:
	var c: Campaign = w.c
	var t: Dictionary = c.towns[tid]
	var s := Assedi.camp(c, tid)
	var men := 0
	for r in Cronache.garrison_army(c, t):
		men += int(r["men"])
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 6)
	chips.add_child(UI.ichip("helm", L.t("Difensori %d") % men, UI.PARCH))
	chips.add_child(UI.ichip("tower", L.t("Mura %d di 3") % Assedi.walls_of(t), UI.PARCH))
	var hungry := float(t.get("foodst", 0.0)) <= 0.0
	chips.add_child(UI.ichip("food", L.t("Affamati") if hungry else L.t("Scorte %d") % int(t.get("foodst", 0.0)), UI.RED if hungry else UI.GREEN))
	if not s.is_empty():
		chips.add_child(UI.ichip("hourglass", L.t("Giorno %d") % int(s["days"]), UI.BRASS))
	v.add_child(chips)
	if w.siege_report_tid == tid:
		for line in w.siege_report:
			v.add_child(UI.wrap(_line(line), 15, UI.BRASS))
	if s.is_empty():
		v.add_child(UI.wrap(L.t("Le porte restano chiuse. Si può assaltare subito con le sole scale, o piantare il campo: costruire macchine, battere le mura, aspettare la fame."), 17))
		(v.get_meta("outer") as VBoxContainer).add_child(UI.primary(L.t("Pianta il campo"), func():
			Assedi.open(c, tid)
			w.siege_report = []
			Game.save_campaign()
			w._open_town(tid)))
		v.add_child(UI.with_icon(UI.button(L.t("Assalta subito con le scale"), func(): _assault(w, tid)), "sword"))
		return
	# --- the walls and where the machines aim
	v.add_child(UI.section(L.t("Le mura (tocca per puntare)")))
	var wall := WallMap.new()
	wall.camp = s
	wall.aimed.connect(func(key: String):
		s["aim"] = key
		w._open_town(tid))
	v.add_child(wall)
	v.add_child(UI.label(L.t("Mira: ") + L.t(Assedi.AIMS[s["aim"]]) + "   ·   " + L.t("brecce: %d") % Assedi.breaches(c), 15, UI.MUTED))
	var aims := UI.hbox(4)
	for key in Assedi.AIMS:
		var k: String = key
		var pill := UI.pill(L.t({"porta": "Porta", "sinistra": "Sinistra", "destra": "Destra", "sparso": "Ovunque"}[k]), func():
			s["aim"] = k
			w._open_town(tid), s["aim"] == k, 0, 44)
		pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		aims.add_child(pill)
	v.add_child(aims)
	# --- the day and the assault
	v.set_meta("cols", 2)
	w._entry(v, "hourglass", L.t("Passa un giorno"), L.t("%d carpentieri al lavoro") % Assedi.hands(c), func(): _day(w, tid))
	var chance := int(round(Assedi.terms_chance(c, tid) * 100.0))
	w._entry(v, "scroll", L.t("Offri la resa"), L.t("Accettano al %d%%") % chance if chance > 0 else L.t("Non vi temono ancora"), func():
		w._toast(L.t(Assedi.offer_terms(c, tid)))
		Game.save_campaign()
		w._open_town(tid), chance > 0 and int(s["asked"]) != int(s["days"]))
	# the assault is always at hand, pinned above the way out
	(v.get_meta("outer") as VBoxContainer).add_child(UI.primary(L.t("Assalta le mura"), func(): _assault(w, tid)))
	# --- the engines
	var days := Assedi.queue_days(c)
	v.add_child(UI.section(L.t("Macchine d'assedio") + ("   ·   " + L.t("cantiere: %d giorni") % days if days > 0 else "")))
	for key in Assedi.ENGINES:
		_engine_row(w, v, tid, key)
	v.add_child(UI.with_icon(UI.button(L.t("Togli l'assedio"), func():
		Assedi.lift(c)
		w.siege_report = []
		Game.save_campaign()
		w._close()), "retreat"))

static func _line(line: Array) -> String:
	var args: Array = []
	for a in line[1]:
		args.append(L.t(a) if a is String else a)
	return L.t(line[0]) % args if not args.is_empty() else L.t(line[0])

static func _engine_row(w, v: VBoxContainer, tid: int, k: String) -> void:
	var c: Campaign = w.c
	var e: Dictionary = Assedi.ENGINES[k]
	var p := Assedi.cost(c, k)
	var have := Assedi.built(c, k)
	var coming := Assedi.queued(c, k)
	var card := UI.card(8)
	var h := UI.hbox(10)
	card.add_child(h)
	h.add_child(UI.medal(Glyph.for_unit(k) if k != "ladders" else "up", 46, UI.BRASS if have > 0 else UI.BRASS_D))
	var mid := UI.vbox(1)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(mid)
	var name_ := L.t(e["name"])
	if have > 0:
		name_ += "  x%d" % have
	if coming > 0:
		name_ += "  (+%d %s)" % [coming, L.t("in cantiere")]
	mid.add_child(UI.label(name_, 17, UI.PARCH))
	mid.add_child(UI.wrap(L.t(e["desc"]), 13, UI.MUTED))
	var bill := L.t("%d fiorini") % int(p["total"])
	bill += "  ·  " + L.t("legname %d (hai %d)") % [int(p["legno"]), int(c.cargo.get("legno", 0))]
	if int(p["ferro"]) > 0:
		bill += "  ·  " + L.t("ferro %d (hai %d)") % [int(p["ferro"]), int(c.cargo.get("ferro", 0))]
	mid.add_child(UI.wrap(bill, 13, UI.BRASS if int(p["extra"]) == 0 else UI.PARCH))
	var full := have + coming >= int(e["max"])
	var b := UI.button(L.t("Al completo") if full else L.t("Costruisci"), func():
		w._say(Assedi.order(c, tid, k))
		Game.save_campaign()
		w._open_town(tid), 112, 48)
	b.disabled = full or c.gold < int(p["total"])
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(b)
	v.add_child(card)

static func _assault(w, tid: int) -> void:
	w._close()
	Game.save_campaign()
	Game.start_battle(w.c.siege_cfg(tid, Settings.max_per_side), "campaign")

static func _day(w, tid: int) -> void:
	var c: Campaign = w.c
	var res := Assedi.day(c, tid)
	w.siege_report = res["lines"]
	w.siege_report_tid = tid
	Game.save_campaign()
	Sfx.play("boom" if Assedi.built(c, "catapult") + Assedi.built(c, "trebuchet") > 0 else "drum", 0.7)
	# a relief army may have fallen on the camp while the day passed
	if c.pending >= 0:
		return
	if res["sortie"]:
		_sortie(w, tid)
	else:
		w._open_town(tid)

static func _sortie(w, tid: int) -> void:
	var c: Campaign = w.c
	var v: VBoxContainer = w._modal(L.t("Sortita!"), 620.0, true)
	v.add_child(UI.wrap(L.t("Le porte si spalancano e la guarnigione si getta sul campo. Affrontateli all'aperto: ogni uomo che cade qui non sarà sulle mura."), 18))
	v.add_child(UI.primary(L.t("Affrontali"), func():
		w._close()
		Game.save_campaign()
		Game.start_battle(c.sortie_cfg(tid, Settings.max_per_side), "campaign")))
	v.add_child(UI.with_icon(UI.button(L.t("Resta dietro le palizzate"), func():
		w._toast(L.t(Assedi.ignore_sortie(c, tid)))
		Game.save_campaign()
		w._open_town(tid)), "shield"))

## a town of yours with an army at the gates
static func defence(w, v: VBoxContainer, tid: int) -> void:
	var c: Campaign = w.c
	var t: Dictionary = c.towns[tid]
	var sg: Dictionary = t["siege"]
	var p := c.party_by_id(int(sg["by"]))
	if p.is_empty():
		return
	var left := maxi(0, int(sg["need"]) - int(sg["day"]))
	v.add_child(UI.section(L.t("Sotto assedio")))
	v.add_child(UI.wrap(L.t("%s, con %d uomini, assedia %s. Tra %d giorni darà l'assalto.") % [L.t(p["name"]), c.men(p), t["name"], left], 17, UI.RED.lightened(0.35)))
	v.add_child(UI.primary(L.t("Difendi le mura"), func():
		w._close()
		Game.save_campaign()
		Game.start_battle(c.defence_cfg(tid, Settings.max_per_side), "campaign")))
	v.add_child(UI.with_icon(UI.button(L.t("Esci e attaccali in campo"), func():
		w._close()
		Game.save_campaign()
		Game.start_battle(c.battle_cfg(int(sg["by"]), Settings.max_per_side), "campaign")), "charge"))

## the wall seen from the camp: fifteen stretches, the gate in the middle; tap to aim
class WallMap extends Control:
	signal aimed(key: String)
	var camp: Dictionary

	func _init() -> void:
		custom_minimum_size = Vector2(0, 66)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			var k := clampi(int(e.position.x / maxf(1.0, size.x) * 15.0), 0, 14)
			Sfx.play("order")
			aimed.emit("porta" if k == Assedi.GATE else ("sinistra" if k < Assedi.GATE else "destra"))
			accept_event()

	func _draw() -> void:
		var w := size.x / 15.0
		var aim_list: Array = Assedi.AIM_SEGS[str(camp.get("aim", "porta"))]
		draw_rect(Rect2(0, 56, size.x, 6), Color(0.25, 0.33, 0.14))
		for k in 15:
			var hurt := float(camp.get("wall", {}).get(str(k), 0.0))
			var gate := k == Assedi.GATE
			var x := k * w
			var top := 8.0 if gate else 18.0
			if hurt >= 1.0:
				# a heap of rubble where the wall was
				for i in 5:
					var px := x + 3.0 + (i * 13) % int(maxf(8.0, w - 8.0))
					draw_circle(Vector2(px, 52.0 - (i % 3) * 3.0), 4.0, Color(0.55, 0.5, 0.42))
			else:
				var stone := Color(0.62, 0.57, 0.47).lerp(Color(0.42, 0.33, 0.26), hurt)
				draw_rect(Rect2(x + 1, top, w - 2, 56 - top), stone)
				for m in 3:
					draw_rect(Rect2(x + 2 + m * (w - 4) / 3.0, top - 6, (w - 4) / 3.0 - 3, 7), stone)
				for row in range(int(top) + 10, 56, 11):
					draw_line(Vector2(x + 1, row), Vector2(x + w - 1, row), Color(0, 0, 0, 0.28), 1.0)
				if gate:
					draw_rect(Rect2(x + w * 0.22, 28, w * 0.56, 28), Color(0.36, 0.23, 0.12).darkened(hurt * 0.6))
					draw_circle(Vector2(x + w * 0.5, 28), w * 0.28, Color(0.36, 0.23, 0.12).darkened(hurt * 0.6))
				if hurt > 0.15:
					var cx := x + w * 0.5
					draw_polyline(PackedVector2Array([Vector2(cx - 5, top), Vector2(cx + 3, top + 12), Vector2(cx - 2, top + 24), Vector2(cx + 5, 52)]), Color(0.1, 0.07, 0.05), 1.0 + hurt * 2.5)
			if aim_list.has(k):
				draw_rect(Rect2(x + 1, 63, w - 2, 3), UI.BRASS)
