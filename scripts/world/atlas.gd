class_name Atlas
extends Control
## The atlas: the whole (large) world on one parchment sheet. Land shaded from the heights,
## realms washed in their colours, roads, rivers, towns and castles, ports, places of work, the
## armies on the march, fairs and plague; your company and where it is going. Drag to pan, pinch
## or wheel to zoom; tap a town or a place to travel there, tap the land to march to that point.

var c: Campaign
var ws: Node
var tex: Texture2D
var realm_tex: Texture2D
var centre := Vector2.ZERO        # map point at the centre of the view
var zoom := 1.0                   # screen pixels per map unit
var show_armies := true
var show_realms := true
var touches := {}
var drag_from := Vector2.ZERO
var moved := false
var pinch0 := 0.0
var zoom0 := 1.0
var bar: HBoxContainer

static var land_cache: Texture2D
static var land_seed := -1

func setup(p_ws: Node) -> void:
	ws = p_ws
	c = Game.campaign

func _ready() -> void:
	theme = UI.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	tex = _land()
	realm_tex = _realms()
	var vs := get_viewport_rect().size
	zoom = minf(vs.x, vs.y - 80.0) / Campaign.SIZE
	var m := c.me()
	centre = Vector2(Campaign.SIZE * 0.5, Campaign.SIZE * 0.5)
	if zoom < 0.6:
		centre = Vector2(m["x"], m["y"]).lerp(centre, 0.5)
	_make_bar()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)

## the top bar: title, toggles, close
func _make_bar() -> void:
	bar = UI.hbox(8)
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 12; bar.offset_right = -12; bar.offset_top = 8; bar.offset_bottom = 64
	add_child(bar)
	var title := UI.label(L.t("Atlante del mondo"), 26, UI.BRASS)
	bar.add_child(title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)
	bar.add_child(UI.with_icon(UI.pill(L.t("Regni"), func():
		show_realms = not show_realms
		_bar_refresh(), show_realms, 0, 46), "banner", 24))
	bar.add_child(UI.with_icon(UI.pill(L.t("Eserciti"), func():
		show_armies = not show_armies
		_bar_refresh(), show_armies, 0, 46), "helm", 24))
	bar.add_child(UI.with_icon(UI.pill(L.t("Su di me"), func():
		var mm := c.me()
		centre = Vector2(mm["x"], mm["y"])
		zoom = maxf(zoom, 1.4)
		queue_redraw(), false, 0, 46), "target", 24))
	bar.add_child(UI.icon_button("x", func(): queue_free(), 56, L.t("Chiudi")))

func _bar_refresh() -> void:
	bar.queue_free()
	_make_bar()
	queue_redraw()

## the land, shaded from the heights (made once per world)
func _land() -> Texture2D:
	return land_texture(c)

static func land_texture(c: Campaign) -> Texture2D:
	if land_cache and land_seed == c.seed:
		return land_cache
	var N := Campaign.NG
	var img := Image.create(N, N, false, Image.FORMAT_RGB8)
	var sea_deep := Color(0.2, 0.32, 0.42)
	var sea_low := Color(0.4, 0.55, 0.6)
	var paper := Color(0.86, 0.8, 0.66)
	for j in N:
		for i in N:
			var h := c.heights[j * N + i]
			var col: Color
			if h < 0.0:
				col = sea_low.lerp(sea_deep, clampf(-h / 0.25, 0.0, 1.0))
			elif h < 0.04:
				col = Color(0.84, 0.78, 0.6)
			elif h < 0.32:
				col = Color(0.62, 0.66, 0.42).lerp(Color(0.56, 0.6, 0.38), h / 0.32)
			elif h < 0.5:
				col = Color(0.6, 0.56, 0.44).lerp(Color(0.56, 0.52, 0.46), (h - 0.32) / 0.18)
			else:
				col = Color(0.72, 0.7, 0.68).lerp(Color(0.95, 0.95, 0.96), clampf((h - 0.5) / 0.15, 0.0, 1.0))
			# hill shading from the north-west
			var hx := c.heights[j * N + mini(i + 1, N - 1)] - c.heights[j * N + maxi(i - 1, 0)]
			var hy := c.heights[mini(j + 1, N - 1) * N + i] - c.heights[maxi(j - 1, 0) * N + i]
			var shade := clampf(1.0 - (hx + hy) * 6.0, 0.7, 1.25) if h >= 0.0 else 1.0
			col = Color(col.r * shade, col.g * shade, col.b * shade).lerp(paper, 0.12)
			img.set_pixel(i, j, col)
	land_cache = ImageTexture.create_from_image(img)
	land_seed = c.seed
	return land_cache

## the realms as a colour wash (from the nearest town, coarse); remade when a town changes hands
static var realm_cache: Texture2D
static var realm_sig := ""

func _realms() -> Texture2D:
	return realm_texture(c)

static func realm_texture(c: Campaign) -> Texture2D:
	var sig := str(c.seed)
	for t in c.towns:
		sig += str(t["f"]).substr(0, 2)
	if realm_cache and realm_sig == sig:
		return realm_cache
	realm_sig = sig
	var G := 120
	var img := Image.create(G, G, false, Image.FORMAT_RGBA8)
	var cell := Campaign.SIZE / G
	for j in G:
		for i in G:
			var p := Vector2((i + 0.5) * cell, (j + 0.5) * cell)
			if c.height(p.x, p.y) <= 0.0:
				img.set_pixel(i, j, Color(0, 0, 0, 0))
				continue
			var best: Dictionary = {}
			var bd := 140.0 * 140.0
			for t in c.towns:
				var d := p.distance_squared_to(Vector2(t["x"], t["y"]))
				if d < bd:
					bd = d
					best = t
			if best.is_empty():
				img.set_pixel(i, j, Color(0, 0, 0, 0))
			else:
				var col := DB.faction_color(best["f"])
				col.a = 0.32
				img.set_pixel(i, j, col)
	realm_cache = ImageTexture.create_from_image(img)
	return realm_cache

func _to_screen(p: Vector2) -> Vector2:
	return (p - centre) * zoom + size * 0.5 + Vector2(0, 30)

func _to_map(s: Vector2) -> Vector2:
	return (s - size * 0.5 - Vector2(0, 30)) / zoom + centre

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.1, 0.08))
	var tl := _to_screen(Vector2.ZERO)
	var wh := Vector2(Campaign.SIZE, Campaign.SIZE) * zoom
	draw_texture_rect(tex, Rect2(tl, wh), false)
	if show_realms:
		draw_texture_rect(realm_tex, Rect2(tl, wh), false)
	draw_rect(Rect2(tl, wh), Color(0.35, 0.27, 0.18), false, 3.0)
	# rivers and roads
	for rv in c.rivers:
		var pts := PackedVector2Array()
		for p in (rv as PackedVector2Array):
			pts.append(_to_screen(p))
		if pts.size() > 1:
			draw_polyline(pts, Color(0.3, 0.5, 0.65), maxf(1.0, zoom * 2.0))
	for r in c.roads:
		var src: PackedVector2Array = r["pts"]
		var pts2 := PackedVector2Array()
		for k in range(0, src.size(), 3):
			pts2.append(_to_screen(src[k]))
		pts2.append(_to_screen(src[src.size() - 1]))
		var main: bool = r["kind"] == "strada"
		draw_polyline(pts2, Color(0.45, 0.32, 0.2, 0.9 if main else 0.55), maxf(1.0, zoom * (1.6 if main else 0.9)))
	for b in c.bridges:
		draw_circle(_to_screen(b["p"]), maxf(2.0, zoom * 1.6), Color(0.5, 0.48, 0.44))
	var f := get_theme_default_font()
	# places of work and other sites (when close enough to read)
	if zoom > 0.9:
		for s in c.sites:
			var sp := _to_screen(Vector2(s["x"], s["y"]))
			var col := Color(0.4, 0.3, 0.2)
			match s["kind"]:
				"villaggio": col = Color(0.55, 0.45, 0.25)
				"monastero": col = Color(0.85, 0.82, 0.74)
				"locanda": col = Color(0.75, 0.45, 0.2)
				"rovina": col = Color(0.4, 0.4, 0.4)
				_: col = Color(0.25, 0.25, 0.3) if s.get("owner", "") != "player" else UI.BRASS
			var ss := clampf(zoom * 7.0, 10.0, 20.0)
			draw_circle(sp, ss * 0.62, Color(0.08, 0.06, 0.05, 0.85))
			draw_arc(sp, ss * 0.62, 0, TAU, 16, col.lightened(0.2), 1.5, true)
			Glyph.paint(self, Hud.site_icon(str(s["kind"])), sp - Vector2(ss, ss) * 0.42, ss * 0.84, UI.PARCH)
			if zoom > 1.6:
				draw_string_outline(f, sp + Vector2(6, 4), L.t(s["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0, 0, 0, 0.6))
				draw_string(f, sp + Vector2(6, 4), L.t(s["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UI.PARCH)
	# towns and castles (towns first: their names win when labels would overlap)
	var taken: Array = []
	var order := c.towns.duplicate()
	order.sort_custom(func(x, y): return (0 if x.get("kind", "town") == "town" else 1) < (0 if y.get("kind", "town") == "town" else 1))
	for t in order:
		var p := _to_screen(Vector2(t["x"], t["y"]))
		var col2 := DB.faction_color(t["f"])
		var castle: bool = t.get("kind", "town") == "castle"
		var r := clampf(zoom * (7.0 if castle else 10.0), 6.0 if castle else 8.0, 16.0 if castle else 22.0)
		draw_circle(p + Vector2(0, 2), r + 2.5, Color(0, 0, 0, 0.45))
		draw_circle(p, r + 2.5, col2.darkened(0.45))
		draw_circle(p, r + 1.0, col2)
		draw_circle(p, r - 1.5, col2.darkened(0.55))
		var gs := r * 1.45
		Glyph.paint(self, "tower" if castle else "castle", p - Vector2(gs, gs) * 0.5, gs, UI.PARCH)
		if t.has("capital") and t["f"] == t["capital"]:
			var cs := r * 1.1
			Glyph.paint(self, "crown", p + Vector2(-cs * 0.5, -r - cs * 0.85), cs, UI.PARCH)
		if t.get("port", false):
			draw_arc(p + Vector2(0, r + 5), 4.0, 0.0, PI, 6, Color(0.2, 0.35, 0.5), 2.0)
		if Eventi.plague_at(c, t):
			draw_arc(p, r + 6.0, 0, TAU, 16, UI.RED, 2.0)
		for n in c.news:
			if int(n.get("town", -1)) == int(t["id"]) and n["kind"] == "fiera":
				draw_arc(p, r + 6.0, 0, TAU, 16, UI.BRASS, 2.0)
		if not castle or zoom > 0.8:
			var label: String = t["name"]
			var lf: Font = UI.BOLD if UI.BOLD else f
			var lfs := 15 if not castle else 13
			var lr := Rect2(p + Vector2(r + 6, 5 - lfs), Vector2(lf.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs).x, lfs + 4))
			var clash := false
			for q in taken:
				if (q as Rect2).intersects(lr):
					clash = true
					break
			if clash:
				continue
			taken.append(lr)
			draw_string_outline(lf, p + Vector2(r + 6, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15 if not castle else 13, 5, Color(0, 0, 0, 0.75))
			draw_string(lf, p + Vector2(r + 6, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15 if not castle else 13, UI.PARCH)
	# armies on the march
	if show_armies:
		for p in c.parties:
			if int(p["id"]) == 0 or p.get("gone", false):
				continue
			var q := _to_screen(Vector2(p["x"], p["y"]))
			var big: bool = p["kind"] == "lord"
			var col3 := DB.faction_color(p["f"])
			if p["kind"] == "bandit":
				col3 = Color(0.15, 0.12, 0.1)
			draw_circle(q, 4.0 if big else 2.5, col3)
			if big and p.get("king", false):
				draw_arc(q, 6.0, 0, TAU, 10, UI.BRASS, 1.5)
	# the company and where it is going
	var m := c.me()
	var mp := _to_screen(Vector2(m["x"], m["y"]))
	var tp := _to_screen(Vector2(m["tx"], m["ty"]))
	if mp.distance_to(tp) > 4.0:
		var way: Array = m.get("way", [])
		var line := PackedVector2Array([mp])
		for w in way:
			line.append(_to_screen(Vector2(float(w[0]), float(w[1]))))
		line.append(tp)
		draw_polyline(line, Color(UI.BRASS, 0.9), 2.5)
		draw_circle(tp, 5.0, UI.BRASS)
	var pk := fmod(Time.get_ticks_msec() / 1000.0, 1.4) / 1.4
	draw_arc(mp, 12.0 + pk * 16.0, 0, TAU, 28, Color(UI.BRASS, 1.0 - pk), 2.5, true)
	draw_circle(mp, 15.0, Color(0, 0, 0, 0.6))
	draw_circle(mp, 13.0, UI.BRASS)
	Glyph.paint(self, "captain", mp - Vector2(10, 10), 20.0, UI.PARCH)
	# scale bar: a day's march
	var day_len := 8.0 * 24.0 * 0.5
	var sb := Vector2(24, size.y - 30)
	draw_line(sb, sb + Vector2(day_len * zoom, 0), UI.PARCH, 3.0)
	draw_string(f, sb + Vector2(0, -8), L.t("mezza giornata di marcia"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UI.PARCH)

var _pulse_t := 0.0
func _process(delta: float) -> void:
	_pulse_t += delta
	if _pulse_t > 0.05:
		_pulse_t = 0.0
		queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(e.position, 1.15)
			return
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(e.position, 1.0 / 1.15)
			return
	if e is InputEventScreenTouch:
		if e.pressed:
			touches[e.index] = e.position
			if touches.size() == 1:
				drag_from = e.position
				moved = false
			elif touches.size() == 2:
				var ks := touches.keys()
				pinch0 = (touches[ks[0]] as Vector2).distance_to(touches[ks[1]])
				zoom0 = zoom
		else:
			if touches.size() == 1 and not moved:
				_tap(e.position)
			touches.erase(e.index)
	elif e is InputEventScreenDrag:
		var prev: Vector2 = touches.get(e.index, e.position)
		touches[e.index] = e.position
		if touches.size() == 1:
			if e.position.distance_to(drag_from) > 12.0:
				moved = true
			centre -= (e.position - prev) / zoom
			queue_redraw()
		elif touches.size() == 2:
			moved = true
			var ks2 := touches.keys()
			var d := (touches[ks2[0]] as Vector2).distance_to(touches[ks2[1]])
			if pinch0 > 10.0:
				zoom = clampf(zoom0 * d / pinch0, 0.3, 6.0)
				queue_redraw()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
		if e.pressed:
			drag_from = e.position
			moved = false
		elif not moved:
			_tap(e.position)
	elif e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) and not DisplayServer.is_touchscreen_available():
		if e.position.distance_to(drag_from) > 8.0:
			moved = true
		centre -= e.relative / zoom
		queue_redraw()

func _zoom_at(at: Vector2, k: float) -> void:
	var before := _to_map(at)
	zoom = clampf(zoom * k, 0.3, 6.0)
	centre += before - _to_map(at)
	queue_redraw()

## travel: a town or a place under the finger, else the land itself
func _tap(at: Vector2) -> void:
	var best := -1
	var bd := 22.0
	for t in c.towns:
		var d := _to_screen(Vector2(t["x"], t["y"])).distance_to(at)
		if d < bd:
			bd = d
			best = int(t["id"])
	if best >= 0:
		ws.go_to_town(best)
		queue_free()
		return
	for s in c.sites:
		if _to_screen(Vector2(s["x"], s["y"])).distance_to(at) < 14.0 and zoom > 0.9:
			ws.go_to_site(int(s["id"]))
			queue_free()
			return
	var p := _to_map(at)
	if Mappa.reachable(c, p.x, p.y):
		c.move_to(p.x, p.y)
		ws.follow = true
		ws.paused = false
		queue_free()
