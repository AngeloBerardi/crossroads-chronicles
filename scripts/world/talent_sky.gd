class_name TalentSky
extends RefCounted
## The captain's talents as a constellation: one branch at a time against a night sky, its nine
## steps running from left to right, brass stars for what has been learned, dashed lines to what
## is still out of reach, a red tie between two talents that exclude each other. Tap a star to
## read it; spend the point from the panel underneath.

class NightSky extends Control:
	var nodes := {}          # id -> Vector2
	var links: Array = []    # [from, to]
	var forks: Array = []    # [a, b] that exclude each other
	var state := {}          # id -> 0 locked, 1 reachable, 2 learned, 3 shut out by a fork
	var chosen := ""
	var emblem: Texture2D
	var seed := 1
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _star(at: Vector2, r: float, col: Color, spin := 0.0) -> void:
		var pts := PackedVector2Array()
		for k in 16:
			var a := TAU * k / 16.0 + spin
			var rr := r if k % 4 == 0 else (r * 0.5 if k % 2 == 0 else r * 0.3)
			pts.append(at + Vector2(sin(a), -cos(a)) * rr)
		draw_colored_polygon(pts, col)

	func _draw() -> void:
		# night: a deep blue that pales towards the horizon, with a scatter of small stars
		var top := Color(0.035, 0.05, 0.105)
		var low := Color(0.09, 0.115, 0.19)
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), PackedColorArray([top, top, low, low]))
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		for k in 240:
			var p := Vector2(rng.randf() * size.x, rng.randf() * size.y)
			var a := rng.randf_range(0.12, 0.75) * (0.75 + 0.25 * sin(t * rng.randf_range(0.6, 2.2) + k))
			draw_circle(p, rng.randf_range(0.6, 1.7), Color(0.85, 0.88, 1.0, a))
		if emblem:
			var s := minf(size.x, size.y) * 0.62
			draw_texture_rect(emblem, Rect2(size * 0.5 - Vector2(s, s) * 0.5, Vector2(s, s)), false, Color(1, 1, 1, 0.055))
		for l in links:
			var a: Vector2 = nodes[l[0]]
			var b: Vector2 = nodes[l[1]]
			var d := (b - a).normalized() * 16.0
			if state[l[0]] == 2 and state[l[1]] == 2:
				draw_line(a + d, b - d, Color(1.0, 0.82, 0.45, 0.22), 7.0, true)
				draw_line(a + d, b - d, Color(1.0, 0.86, 0.55, 0.95), 2.0, true)
			elif state[l[0]] == 2 and state[l[1]] == 1:
				draw_line(a + d, b - d, Color(0.86, 0.74, 0.5, 0.6), 1.5, true)
			else:
				draw_dashed_line(a + d, b - d, Color(0.6, 0.65, 0.82, 0.38), 1.2, 7.0)
		for f in forks:
			var a: Vector2 = nodes[f[0]]
			var b: Vector2 = nodes[f[1]]
			var mid := (a + b) * 0.5
			var col := Color(0.92, 0.5, 0.38, 0.85)
			draw_dashed_line(a + Vector2(0, 40), b - Vector2(0, 22), col, 1.4, 5.0)
			draw_colored_polygon(PackedVector2Array([mid + Vector2(0, -6), mid + Vector2(6, 0), mid + Vector2(0, 6), mid + Vector2(-6, 0)]), col)
		for id in nodes:
			var p: Vector2 = nodes[id]
			var st: int = state[id]
			if id == chosen:
				draw_arc(p, 23.0, 0, TAU, 40, Color(1.0, 0.9, 0.65, 0.9), 1.6, true)
			if st == 2:
				for g in 4:
					draw_circle(p, 21.0 - g * 4.0, Color(1.0, 0.76, 0.35, 0.07 + g * 0.02))
				_star(p, 20.0, Color(1.0, 0.87, 0.55))
				_star(p, 10.0, Color(1.0, 0.97, 0.85), PI / 4.0)
			elif st == 1:
				draw_circle(p, 15.0 + 2.5 * sin(t * 3.0), Color(0.85, 0.8, 0.6, 0.1))
				_star(p, 16.0, Color(0.86, 0.83, 0.72))
			elif st == 3:
				_star(p, 13.0, Color(0.3, 0.3, 0.42))
				draw_line(p + Vector2(-8, -8), p + Vector2(8, 8), Color(0.75, 0.42, 0.36, 0.8), 2.0, true)
			else:
				_star(p, 13.0, Color(0.46, 0.5, 0.68))

## what a talent does, in the player's language
static func effects_text(id: String) -> String:
	var parts: PackedStringArray = []
	for e in Capitano.describe(id):
		parts.append(L.t(e[0]) if e[1] == null else L.t(e[0]) % int(e[1]))
	return "  ·  ".join(parts)

static func build(book: Libro, body: Control) -> void:
	var c: Campaign = book.c
	var h := c.hero
	if not (book.sel_branch in Capitano.BRANCHES):
		book.sel_branch = Capitano.BRANCHES[0]
	var br: String = book.sel_branch
	var row := UI.hbox(10)
	body.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# --- the captain
	var side := PanelContainer.new()
	side.add_theme_stylebox_override("panel", Ornate.panel(12))
	side.custom_minimum_size = Vector2(232, 0)
	row.add_child(side)
	var v := UI.vbox(4)
	side.add_child(v)
	var face := TextureRect.new()
	face.texture = Portraits.captain(h["look"], 220)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.custom_minimum_size = Vector2(0, 118)
	v.add_child(face)
	var change := UI.pill(L.t("Aspetto"), book.edit_look, false, 0, 44)
	face.add_child(change)
	change.position = Vector2(0, 0)
	var nm := UI.title(str(h["name"]), 19, UI.BRASS)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.clip_text = true
	v.add_child(nm)
	v.add_child(UI.label(L.t("Livello %d") % int(h["lvl"]), 14, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.bar(int(h["xp"]), c.xp_next(), UI.BRASS, 8))
	v.add_child(UI.label(L.t("Esperienza %d / %d") % [int(h["xp"]), c.xp_next()], 12, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var pts := Capitano.points(c)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Ornate.card("active" if pts > 0 else "normal", 6))
	var pl := UI.title(L.t("Punti talento: %d") % pts, 16, UI.PARCH if pts > 0 else UI.MUTED)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pc.add_child(pl)
	v.add_child(pc)
	v.add_child(UI.section(L.t("Cosa vale adesso"), 13))
	for ln in [L.t("Uomini al seguito: %d") % Truppe.cap(c), L.t("Reparti al seguito: %d") % c.max_regs(),
			L.t("Gradi aperti: fino al %d") % (5 if Eroe.fx(c, "tier5") > 0 else (4 if Eroe.fx(c, "tier4") > 0 else 3))]:
		v.add_child(UI.label(ln, 13, UI.PARCH))
	v.add_child(UI.section(L.t("Tratti"), 13))
	for t in Eroe.TRAITS:
		var tv := Eroe.trait_val(c, t)
		var lv: String = Eroe.TRAIT_LEVELS[tv + 2]
		v.add_child(UI.label(L.t(Eroe.TRAIT_NAME[t]) + ": " + L.t(lv if lv != "" else "nella media"), 12, UI.GREEN.lightened(0.3) if tv > 0 else (UI.RED.lightened(0.3) if tv < 0 else UI.MUTED)))
	# --- the sky
	var right := UI.vbox(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	var bh := UI.hbox(6)
	for b in Capitano.BRANCHES:
		var key: String = b
		var tb := UI.tab_button("%s  ·  %d" % [L.t(Capitano.BRANCH_NAME[b]), Capitano.spent(c, b)], func():
			book.sel_branch = key
			book.sel_talent = ""
			book._refresh(), key == br, "", 0, 46, 14)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bh.add_child(tb)
	right.add_child(bh)
	var sky := NightSky.new()
	sky.clip_contents = true
	sky.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sky.emblem = Icons.mono(Capitano.BRANCH_ICON[br], 256, Color(1, 1, 1))
	sky.seed = hash(br)
	right.add_child(sky)
	var rows := Capitano.rows(br)
	if not Capitano.TAL.has(book.sel_talent) or Capitano.TAL[book.sel_talent][0] != br:
		book.sel_talent = rows[0][0]
		var found := false
		for r in rows:
			for id in r:
				if not found and Capitano.can_take(c, id):
					book.sel_talent = id
					found = true
	sky.chosen = book.sel_talent
	var buttons := {}
	var labels := {}
	var headers: Array = []
	for ri in rows.size():
		var open := Capitano.row_open(c, br, ri)
		var head := UI.label(str(Capitano.ROW_AT[ri]), 12, UI.BRASS if open else Color(0.5, 0.54, 0.72), HORIZONTAL_ALIGNMENT_CENTER)
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sky.add_child(head)
		headers.append(head)
		var in_fork := {}
		for id in rows[ri]:
			var tid: String = id
			var d: Array = Capitano.TAL[tid]
			var rk := Capitano.rank(c, tid)
			sky.state[tid] = 2 if rk > 0 else (3 if Capitano.rival(c, tid) != "" else (1 if open else 0))
			var fork: String = d[4]
			if fork != "":
				if in_fork.has(fork):
					sky.forks.append([in_fork[fork], tid])
				in_fork[fork] = tid
			var hit := Button.new()
			hit.focus_mode = Control.FOCUS_NONE
			for sn in ["normal", "hover", "pressed", "focus"]:
				hit.add_theme_stylebox_override(sn, StyleBoxEmpty.new())
			hit.pressed.connect(func():
				Sfx.play("click")
				book.sel_talent = tid
				book._refresh())
			sky.add_child(hit)
			buttons[tid] = hit
			var l := UI.label(L.t(d[2]), 12, UI.BRASS.lightened(0.3) if rk > 0 else (UI.PARCH if sky.state[tid] == 1 else Color(0.62, 0.66, 0.8)), HORIZONTAL_ALIGNMENT_CENTER)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.add_theme_constant_override("outline_size", 4)
			l.add_theme_constant_override("line_spacing", -2)
			l.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.9))
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sky.add_child(l)
			labels[tid] = l
	# each lane runs on to the next step; the last three meet in the crown talent
	for ri in range(1, rows.size()):
		for j in rows[ri].size():
			if rows[ri].size() == 1:
				for prev in rows[ri - 1]:
					sky.links.append([prev, rows[ri][0]])
			else:
				sky.links.append([rows[ri - 1][mini(j, rows[ri - 1].size() - 1)], rows[ri][j]])
	for r in rows:
		for id in r:
			sky.nodes[id] = Vector2.ZERO
	var place := func():
		var w := sky.size.x
		var h2 := sky.size.y
		var col := w / rows.size()
		for ri in rows.size():
			var n: int = rows[ri].size()
			var x := col * (ri + 0.5)
			(headers[ri] as Control).position = Vector2(x - 20, 4)
			(headers[ri] as Control).size = Vector2(40, 16)
			for k in n:
				var id: String = rows[ri][k]
				var y := 22.0 + (h2 - 22.0) * (float(k) + 0.5) / n - 20.0
				if n == 1:
					y = h2 * 0.46
				sky.nodes[id] = Vector2(x, y)
				(buttons[id] as Control).position = Vector2(x - col * 0.5 + 2, y - 26)
				(buttons[id] as Control).size = Vector2(col - 4, 78)
				(labels[id] as Control).position = Vector2(x - col * 0.5 + 2, y + 21)
				(labels[id] as Control).size = Vector2(col - 4, 44)
		sky.queue_redraw()
	sky.resized.connect(place)
	place.call_deferred()
	# --- the chosen star
	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", Ornate.panel(10))
	info.custom_minimum_size = Vector2(0, 104)
	right.add_child(info)
	var ih := UI.hbox(14)
	info.add_child(ih)
	var iv := UI.vbox(2)
	iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	iv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ih.add_child(iv)
	var sid: String = book.sel_talent
	var d: Array = Capitano.TAL[sid]
	var rk := Capitano.rank(c, sid)
	iv.add_child(UI.title(L.t(d[2]), 18, UI.BRASS))
	iv.add_child(UI.wrap(effects_text(sid), 14, UI.PARCH))
	var why := L.t(Capitano.BRANCH_DESC[br])
	var rival := Capitano.rival(c, sid)
	if rival != "":
		why = L.t("Avete scelto «%s»: questa strada è chiusa.") % L.t(Capitano.TAL[rival][2])
	elif rk == 0 and not Capitano.row_open(c, br, int(d[1])):
		why = L.t("Si apre dopo %d punti nel ramo %s.") % [Capitano.ROW_AT[int(d[1])], L.t(Capitano.BRANCH_NAME[br])]
	elif rk == 0 and str(d[4]) != "":
		for other in Capitano.TAL:
			if other != sid and str(Capitano.TAL[other][4]) == str(d[4]):
				why = L.t("Un bivio: sceglierlo esclude «%s».") % L.t(Capitano.TAL[other][2])
	iv.add_child(UI.wrap(why, 13, UI.MUTED))
	var can := Capitano.can_take(c, sid)
	var go := UI.primary(L.t("Imparato") if rk > 0 else L.t("Investi un punto"), func():
		if Capitano.take(c, sid):
			Sfx.play("horn", 0.6)
		book._refresh(), 220, 58)
	go.disabled = not can
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ih.add_child(go)
