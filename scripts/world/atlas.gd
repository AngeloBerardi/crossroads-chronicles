class_name Atlas
extends Control
## The atlas: the whole round world. Spread out as a chart (east meets west), with the land
## coloured by climate and shaded from the heights, realms washed in their colours, towns and
## places, the armies near you and your own course; what you have never seen stays blank.
## Drawn right back it becomes a globe that turns under the finger. Drag to pan, pinch or wheel
## to zoom; tap a town or a place to travel there, tap the land to march, tap a far coast to sail.

const TEX_OFF := Vector2(4.0, 4.0)                  # the chart's pixels sit on the corners of the grid
const TEX_SIZE := Vector2(5760.0, 2888.0)
const BIOME_COL := [Color(0.58, 0.66, 0.40), Color(0.68, 0.67, 0.39), Color(0.34, 0.47, 0.35), Color(0.66, 0.68, 0.61),
	Color(0.74, 0.69, 0.43), Color(0.89, 0.76, 0.48), Color(0.75, 0.62, 0.33), Color(0.24, 0.45, 0.27)]

var c: Campaign
var ws: Node
var tex: Texture2D
var realm_tex: Texture2D
var fog_tex: Texture2D
var centre := Vector2.ZERO        # map point at the centre of the view
var zoom := 1.0                   # screen pixels per map unit
var globe := false
var turn := 0.0                   # globe: longitude (0..1) and latitude (radians) facing us
var tilt := 0.0
var show_armies := true
var show_realms := true
var touches := {}
var drag_from := Vector2.ZERO
var moved := false
var pinch0 := 0.0
var zoom0 := 1.0
var bar: HBoxContainer
var ball: ColorRect
var marks: Control
var stars: Array = []

static var land_cache: Texture2D
static var land_seed := -1

func setup(p_ws: Node) -> void:
	ws = p_ws
	c = Game.campaign

func _ready() -> void:
	theme = UI.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tex = land_texture(c)
	realm_tex = realm_texture(c)
	fog_tex = fog_texture(c)
	var m := c.me()
	centre = Vector2(m["x"], m["y"])
	zoom = maxf(0.75, _zoom_min() * 2.0)
	turn = float(m["x"]) / Mappa.W
	tilt = (0.5 - float(m["y"]) / Mappa.H) * PI * 0.7
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in 240:
		stars.append([Vector2(r.randf(), r.randf()), r.randf_range(0.4, 1.7)])
	ball = ColorRect.new()
	ball.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ball.visible = false
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/globe.gdshader")
	mat.set_shader_parameter("land", tex)
	mat.set_shader_parameter("realms", realm_tex)
	mat.set_shader_parameter("fog", fog_tex)
	ball.material = mat
	add_child(ball)
	marks = Control.new()
	marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.draw.connect(_draw_marks)
	add_child(marks)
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
	bar.add_child(UI.with_icon(UI.pill(L.t("Globo"), func():
		set_globe(not globe), globe, 0, 46), "map", 24))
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
		set_globe(false), false, 0, 46), "target", 24))
	bar.add_child(UI.icon_button("x", func(): queue_free(), 56, L.t("Chiudi")))

func _bar_refresh() -> void:
	bar.queue_free()
	_make_bar()
	queue_redraw()
	marks.queue_redraw()

func set_globe(on: bool) -> void:
	if on and not globe:
		turn = fposmod(centre.x / Mappa.W, 1.0)
		tilt = clampf((0.5 - centre.y / Mappa.H) * PI, -0.9, 0.9)
	globe = on
	ball.visible = on
	_bar_refresh()

# ---------------------------------------------------------------- the sheets

## the land, coloured by climate and shaded from the heights (made once per world; thread-safe)
static func land_image(c: Campaign) -> Image:
	var NX := Mappa.NX
	var W := NX - 1
	var H := Mappa.NY
	var data := PackedByteArray()
	data.resize(W * H * 3)
	var sea_deep := Color(0.19, 0.31, 0.42)
	var sea_low := Color(0.40, 0.56, 0.61)
	var paper := Color(0.86, 0.8, 0.66)
	var ice := Color(0.86, 0.90, 0.93)
	for j in H:
		var pole := minf(j * Mappa.CELL, Mappa.H - j * Mappa.CELL)
		for i in W:
			var k := j * NX + i
			var h := c.heights[k]
			var col: Color
			if h < 0.0:
				col = sea_low.lerp(sea_deep, clampf(-h / 0.25, 0.0, 1.0))
				if pole < 150.0:
					col = col.lerp(ice, clampf((150.0 - pole) / 60.0, 0.0, 1.0))
			else:
				col = BIOME_COL[Mappa.biome(c.temp[k], c.moist[k])]
				if h < 0.035:
					col = col.lerp(Color(0.84, 0.78, 0.6), 0.7)
				elif h > 0.32:
					col = col.lerp(Color(0.57, 0.52, 0.45), clampf((h - 0.32) / 0.12, 0.0, 1.0))
				if h > 0.5:
					col = col.lerp(Color(0.95, 0.95, 0.96), clampf((h - 0.5) / 0.13, 0.0, 1.0))
				# hill shading from the north-west
				var hx := c.heights[k + 1] - c.heights[k - 1 if i > 0 else k + W - 1]
				var hy := c.heights[mini(j + 1, H - 1) * NX + i] - c.heights[maxi(j - 1, 0) * NX + i]
				var shade := clampf(1.0 - (hx + hy) * 6.0, 0.7, 1.25)
				col = Color(col.r * shade, col.g * shade, col.b * shade).lerp(paper, 0.1)
			var o := (j * W + i) * 3
			data[o] = clampi(int(col.r * 255.0), 0, 255)
			data[o + 1] = clampi(int(col.g * 255.0), 0, 255)
			data[o + 2] = clampi(int(col.b * 255.0), 0, 255)
	return Image.create_from_data(W, H, false, Image.FORMAT_RGB8, data)

static func land_ready(c: Campaign) -> bool:
	return land_cache != null and land_seed == c.seed

static func keep_land(world: int, img: Image) -> void:
	land_cache = ImageTexture.create_from_image(img)
	land_seed = world

static func land_texture(c: Campaign) -> Texture2D:
	if not land_ready(c):
		keep_land(c.seed, land_image(c))
	return land_cache

## the realms as a colour wash (each town colours the ground around it); remade when a town
## changes hands
static var realm_cache: Texture2D
static var realm_sig := 0

static func realm_texture(c: Campaign) -> Texture2D:
	var sig := c.seed
	for t in c.towns:
		sig = hash([sig, t["f"]])
	if realm_cache and realm_sig == sig:
		return realm_cache
	realm_sig = sig
	var GX := 360
	var GY := 180
	var cell := Mappa.W / GX
	var best := PackedFloat32Array()
	best.resize(GX * GY)
	best.fill(150.0 * 150.0)
	var own := PackedInt32Array()
	own.resize(GX * GY)
	own.fill(-1)
	var reach := int(150.0 / cell) + 1
	for k in c.towns.size():
		var t: Dictionary = c.towns[k]
		var ci := int(float(t["x"]) / cell)
		var cj := int(float(t["y"]) / cell)
		for j in range(maxi(0, cj - reach), mini(GY, cj + reach + 1)):
			var dy := (j + 0.5) * cell - float(t["y"])
			for i in range(ci - reach, ci + reach + 1):
				var dx := (i + 0.5) * cell - float(t["x"])
				var o := j * GX + posmod(i, GX)
				var d := dx * dx + dy * dy
				if d < best[o]:
					best[o] = d
					own[o] = k
	var img := Image.create(GX, GY, false, Image.FORMAT_RGBA8)
	for j in GY:
		for i in GX:
			var k := own[j * GX + i]
			if k < 0 or c.height((i + 0.5) * cell, (j + 0.5) * cell) <= 0.0:
				continue
			var col := DB.faction_color(c.towns[k]["f"])
			col.a = 0.34
			img.set_pixel(i, j, col)
	realm_cache = ImageTexture.create_from_image(img)
	return realm_cache

## what has never been seen lies under blank parchment
static var fog_cache: Texture2D
static var fog_sig := ""

static func fog_texture(c: Campaign) -> Texture2D:
	var sig := "%d:%d" % [c.seed, c.seen.count(1)]
	if fog_cache and fog_sig == sig:
		return fog_cache
	fog_sig = sig
	var K := 4                          # pixels to a cell of the chart: enough for a ragged edge
	var W := Mare.SW * K
	var H := Mare.SH * K
	var noise := FastNoiseLite.new()
	noise.seed = c.seed
	noise.frequency = 0.09
	var all := c.seen.size() != Mare.SW * Mare.SH
	var data := PackedByteArray()
	data.resize(W * H * 4)
	for j in H:
		var fy := (j + 0.5) / K - 0.5
		var j0 := clampi(int(floor(fy)), 0, Mare.SH - 1)
		var j1 := mini(j0 + 1, Mare.SH - 1)
		var ty := clampf(fy - j0, 0.0, 1.0)
		for i in W:
			var fx := (i + 0.5) / K - 0.5
			var i0 := int(floor(fx))
			var tx := fx - i0
			var a := posmod(i0, Mare.SW)
			var b := posmod(i0 + 1, Mare.SW)
			var seen := 1.0
			if not all:
				seen = lerpf(lerpf(c.seen[j0 * Mare.SW + a], c.seen[j0 * Mare.SW + b], tx), lerpf(c.seen[j1 * Mare.SW + a], c.seen[j1 * Mare.SW + b], tx), ty)
			var n := noise.get_noise_2d(i, j)
			var cover := smoothstep(0.62, 0.38, seen + n * 0.45)
			var k := 1.0 + noise.get_noise_2d(i * 3.1 + 40.0, j * 3.1) * 0.12
			var o := (j * W + i) * 4
			data[o] = clampi(int(168.0 * k), 0, 255)
			data[o + 1] = clampi(int(145.0 * k), 0, 255)
			data[o + 2] = clampi(int(105.0 * k), 0, 255)
			data[o + 3] = int(cover * 247.0)
	fog_cache = ImageTexture.create_from_image(Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, data))
	return fog_cache

# ---------------------------------------------------------------- drawing

func _zoom_min() -> float:
	var vs := get_viewport_rect().size
	return minf(vs.x / Mappa.W, (vs.y - 70.0) / Mappa.H)

func _raw(p: Vector2) -> Vector2:
	return (p - centre) * zoom + size * 0.5 + Vector2(0, 30)

func _to_screen(p: Vector2) -> Vector2:
	return _raw(Vector2(Mappa.near_x(p.x, centre.x), p.y))

func _to_map(s: Vector2) -> Vector2:
	var p := (s - size * 0.5 - Vector2(0, 30)) / zoom + centre
	return Vector2(Mappa.wrap_x(p.x), p.y)

func _in_view(x: float, y: float, margin := 40.0) -> bool:
	return absf(Mappa.dx(centre.x, x)) < size.x * 0.5 / zoom + margin and absf(y - centre.y) < size.y * 0.5 / zoom + margin

## the sheet never leaves the frame: no empty margin above or below it
func _clamp_centre() -> void:
	var half := (size.y - 60.0) * 0.5 / zoom
	var y := Mappa.H * 0.5 if half * 2.0 >= Mappa.H else clampf(centre.y, half, Mappa.H - half)
	centre = Vector2(Mappa.wrap_x(centre.x), y)

## a line of the map as a line of the screen (no land lies across the cut, so it never breaks)
func _line(src: PackedVector2Array, step: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var off := Mappa.near_x(src[0].x, centre.x) - src[0].x
	for k in range(0, src.size(), step):
		out.append(_raw(src[k] + Vector2(off, 0)))
	out.append(_raw(src[src.size() - 1] + Vector2(off, 0)))
	return out

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.06, 0.11) if globe else Color(0.12, 0.1, 0.08))
	if globe:
		for s in stars:
			draw_circle((s[0] as Vector2) * size, float(s[1]), Color(1, 0.96, 0.9, 0.35 + float(s[1]) * 0.25))
		return
	_clamp_centre()
	# the sheet, repeated east and west
	var wh := Vector2(Mappa.W, Mappa.H) * zoom
	var x0 := _raw(Vector2.ZERO).x
	var top := _raw(Vector2.ZERO).y
	var sheets: Array = []
	for k in range(-2, 3):
		var tl := Vector2(x0 + k * wh.x, top)
		if tl.x <= size.x and tl.x + wh.x >= 0.0:
			sheets.append(tl)
	for tl: Vector2 in sheets:
		draw_texture_rect(tex, Rect2(tl - TEX_OFF * zoom, TEX_SIZE * zoom), false)
	for tl: Vector2 in sheets:
		if show_realms:
			draw_texture_rect(realm_tex, Rect2(tl, wh), false)
		draw_texture_rect(fog_tex, Rect2(tl, wh), false)
	draw_line(Vector2(0, top), Vector2(size.x, top), Color(0.35, 0.27, 0.18), 3.0)
	draw_line(Vector2(0, top + wh.y), Vector2(size.x, top + wh.y), Color(0.35, 0.27, 0.18), 3.0)
	var f := get_theme_default_font()
	# rivers and roads
	if zoom > 0.45:
		for rv in c.rivers:
			var line: PackedVector2Array = rv
			if line.size() > 1 and (_in_view(line[0].x, line[0].y, 220.0)) and Mare.known(c, line[line.size() / 2]):
				draw_polyline(_line(line, 1), Color(0.3, 0.5, 0.65), maxf(1.0, zoom * 2.0))
		for r in c.roads:
			var src: PackedVector2Array = r["pts"]
			var main: bool = r["kind"] == "strada"
			if src.size() < 2 or (not main and zoom < 0.8) or not _in_view(src[0].x, src[0].y, 260.0) or not Mare.known(c, src[src.size() / 2]):
				continue
			draw_polyline(_line(src, 3), Color(0.45, 0.32, 0.2, 0.9 if main else 0.55), maxf(1.0, zoom * (1.6 if main else 0.9)))
		for b in c.bridges:
			if _in_view(b["p"].x, b["p"].y) and Mare.known(c, b["p"]):
				draw_circle(_to_screen(b["p"]), maxf(2.0, zoom * 1.6), Color(0.5, 0.48, 0.44))
	# places of work and other sites (when close enough to read)
	if zoom > 0.9:
		for s in c.sites:
			if not _in_view(s["x"], s["y"]) or not Mare.known(c, Vector2(s["x"], s["y"])):
				continue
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
	var order := c.towns.filter(func(t): return _in_view(t["x"], t["y"]) and Mare.known(c, Vector2(t["x"], t["y"])))
	order.sort_custom(func(x, y): return (0 if x.get("kind", "town") == "town" else 1) < (0 if y.get("kind", "town") == "town" else 1))
	for t in order:
		var p := _to_screen(Vector2(t["x"], t["y"]))
		var col2 := DB.faction_color(t["f"])
		var castle: bool = t.get("kind", "town") == "castle"
		if zoom < 0.45:
			# from this far: gems of the realm's colour
			draw_circle(p, 2.4 if castle else 3.8, Color(0.06, 0.04, 0.03))
			draw_circle(p, 1.6 if castle else 2.8, col2.lightened(0.15))
			continue
		var r := clampf(zoom * (7.0 if castle else 10.0), 5.0 if castle else 7.0, 16.0 if castle else 22.0)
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
		if zoom > (0.9 if castle else 0.65):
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
			draw_string_outline(lf, p + Vector2(r + 6, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs, 5, Color(0, 0, 0, 0.75))
			draw_string(lf, p + Vector2(r + 6, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, lfs, UI.PARCH)
	# the names of the lands, from far off
	if zoom < 0.7:
		var sh := Mappa.shapes(c.seed)
		for li in sh.size():
			_title(self, _to_screen(sh[li]["at"]), _land_name(li), 20 if li < 5 else 15)
	# armies on the march, as far as word of them reaches you
	if show_armies and zoom > 0.35:
		var here := c.home_land()
		for p in c.parties:
			if int(p["id"]) == 0 or p.get("gone", false) or int(p.get("land", 0)) != here:
				continue
			if not _in_view(p["x"], p["y"]) or not Mare.known(c, Vector2(p["x"], p["y"])):
				continue
			var q := _to_screen(Vector2(p["x"], p["y"]))
			var big: bool = p["kind"] == "lord"
			var col3 := DB.faction_color(p["f"])
			if p["kind"] == "bandit":
				col3 = Color(0.15, 0.12, 0.1)
			draw_circle(q, 4.0 if big else 2.5, col3)
			if big and p.get("king", false):
				draw_arc(q, 6.0, 0, TAU, 10, UI.BRASS, 1.5)
	# your ship at anchor
	if not c.ship.is_empty() and c.voyage.is_empty():
		var sp2 := _to_screen(Vector2(c.ship["x"], c.ship["y"]))
		draw_circle(sp2, 12.0, Color(0, 0, 0, 0.6))
		Glyph.paint(self, "ship", sp2 - Vector2(10, 10), 20.0, UI.PARCH)
	# the company and where it is going
	var m := c.me()
	var mp := _to_screen(Vector2(m["x"], m["y"]))
	var line2 := PackedVector2Array([mp])
	if not c.voyage.is_empty():
		var d := float(c.voyage["done"])
		var all := float(c.voyage["len"])
		var prev := Vector2(m["x"], m["y"])
		var at := mp
		while d < all:
			d = minf(all, d + 40.0)
			var q: Vector2 = Mare.along(c.voyage, d)[0]
			at += Vector2(Mappa.dx(prev.x, q.x), q.y - prev.y) * zoom
			prev = q
			line2.append(at)
	elif Vector2(m["x"], m["y"]).distance_to(Vector2(m["tx"], m["ty"])) > 4.0 / zoom:
		for w in m.get("way", []):
			line2.append(_to_screen(Vector2(float(w[0]), float(w[1]))))
		line2.append(_to_screen(Vector2(m["tx"], m["ty"])))
	if line2.size() > 1:
		draw_polyline(line2, Color(UI.BRASS, 0.9), 2.5)
		draw_circle(line2[line2.size() - 1], 5.0, UI.BRASS)
	# scale bar and what a tap does
	if zoom > 0.5:
		var day_len := 8.0 * 24.0 * 0.5
		var sb := Vector2(24, size.y - 30)
		draw_line(sb, sb + Vector2(day_len * zoom, 0), UI.PARCH, 3.0)
		draw_string_outline(f, sb + Vector2(0, -8), L.t("mezza giornata di marcia"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.7))
		draw_string(f, sb + Vector2(0, -8), L.t("mezza giornata di marcia"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UI.PARCH)

func _land_name(li: int) -> String:
	return L.t(Mappa.LANDS[li]["name"]) if Mare.charted(c, li) > 0.0 else L.t("Terre sconosciute")

func _title(on: CanvasItem, at: Vector2, text: String, fs: int) -> void:
	var f: Font = UI.TITLE if UI.TITLE else get_theme_default_font()
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	on.draw_string_outline(f, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0.05, 0.03, 0.02, 0.8))
	on.draw_string(f, at - Vector2(w * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.PARCH)

# ---------------------------------------------------------------- the globe

func _ball_radius() -> float:
	return minf(size.x, size.y - 90.0) * 0.5 * 0.9

## where a map point falls on the globe; z of the result is above zero on the side facing us
func _on_ball(p: Vector2) -> Vector3:
	var lon := (p.x / Mappa.W - turn) * TAU
	var lat := (0.5 - p.y / Mappa.H) * PI
	var w := Vector3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon))
	var n := Vector3(w.x, w.y * cos(tilt) - w.z * sin(tilt), w.y * sin(tilt) + w.z * cos(tilt))
	var at := size * 0.5 + Vector2(0, 30) + Vector2(n.x, -n.y) * _ball_radius()
	return Vector3(at.x, at.y, n.z)

## the map point under a finger on the globe, or (-1,-1) off the ball
func _from_ball(s: Vector2) -> Vector2:
	var q := (s - size * 0.5 - Vector2(0, 30)) / _ball_radius()
	q.y = -q.y
	if q.length() > 1.0:
		return Vector2(-1, -1)
	var z := sqrt(1.0 - q.length_squared())
	var wy := q.y * cos(tilt) + z * sin(tilt)
	var wz := -q.y * sin(tilt) + z * cos(tilt)
	var lat := asin(clampf(wy, -1.0, 1.0))
	var lon := atan2(q.x, wz)
	return Vector2(fposmod(turn + lon / TAU, 1.0) * Mappa.W, (0.5 - lat / PI) * Mappa.H)

func _place_ball() -> void:
	var d := _ball_radius() * 2.0 / 0.9
	ball.size = Vector2(d, d)
	ball.position = size * 0.5 + Vector2(0, 30) - ball.size * 0.5
	var mat := ball.material as ShaderMaterial
	mat.set_shader_parameter("turn", turn)
	mat.set_shader_parameter("tilt", tilt)
	mat.set_shader_parameter("show_realms", 1.0 if show_realms else 0.0)

## what moves: the pulse on your company (and, on the globe, the names that turn with it)
func _draw_marks() -> void:
	var m := c.me()
	var me := Vector2(m["x"], m["y"])
	var pk := fmod(Time.get_ticks_msec() / 1000.0, 1.4) / 1.4
	var mp := _to_screen(me)
	var front := true
	if globe:
		var sh := Mappa.shapes(c.seed)
		for li in sh.size():
			var at := _on_ball(sh[li]["at"])
			if at.z > 0.35:
				_title(marks, Vector2(at.x, at.y), _land_name(li), 20 if li < 5 else 15)
		var b := _on_ball(me)
		mp = Vector2(b.x, b.y)
		front = b.z > 0.0
		var f := get_theme_default_font()
		var hint := L.t("Trascinate per far girare il mondo, toccate un punto per aprire la carta.")
		marks.draw_string(f, Vector2(24, size.y - 18), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UI.MUTED)
	if front:
		marks.draw_arc(mp, 12.0 + pk * 16.0, 0, TAU, 28, Color(UI.BRASS, 1.0 - pk), 2.5, true)
		marks.draw_circle(mp, 15.0, Color(0, 0, 0, 0.6))
		marks.draw_circle(mp, 13.0, UI.BRASS)
		Glyph.paint(marks, "ship" if not c.voyage.is_empty() else "captain", mp - Vector2(10, 10), 20.0, UI.PARCH)

var _pulse_t := 0.0
var _slow_t := 0.0
func _process(delta: float) -> void:
	_pulse_t += delta
	_slow_t += delta
	if globe:
		if touches.is_empty():
			turn = fposmod(turn + delta * 0.008, 1.0)
		_place_ball()
	if _pulse_t > 0.05:
		_pulse_t = 0.0
		marks.queue_redraw()
	if _slow_t > 1.0:
		_slow_t = 0.0
		queue_redraw()

# ---------------------------------------------------------------- the finger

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
			var was := touches.size()
			touches.erase(e.index)
			if was == 1 and not moved:
				_tap(e.position)
	elif e is InputEventScreenDrag:
		var prev: Vector2 = touches.get(e.index, e.position)
		touches[e.index] = e.position
		if touches.size() == 1:
			if e.position.distance_to(drag_from) > 12.0:
				moved = true
			_drag(e.position - prev)
		elif touches.size() == 2:
			moved = true
			var ks2 := touches.keys()
			var d := (touches[ks2[0]] as Vector2).distance_to(touches[ks2[1]])
			if pinch0 > 10.0 and d > 10.0:
				if globe:
					if d > pinch0 * 1.25:
						_leave_globe(size * 0.5 + Vector2(0, 30))
						zoom0 = zoom
						pinch0 = d
				elif zoom0 * d / pinch0 < _zoom_min() * 0.85:
					set_globe(true)
					pinch0 = d
				else:
					zoom = clampf(zoom0 * d / pinch0, _zoom_min(), 6.0)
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
		_drag(e.relative)

func _drag(by: Vector2) -> void:
	if globe:
		var r := _ball_radius()
		turn = fposmod(turn - by.x / (r * TAU), 1.0)
		tilt = clampf(tilt + by.y / r, -1.35, 1.35)
	else:
		centre -= by / zoom
		_clamp_centre()
		queue_redraw()

func _leave_globe(at: Vector2) -> void:
	var p := _from_ball(at)
	if p.x < 0.0:
		p = Vector2(turn * Mappa.W, (0.5 - tilt / PI) * Mappa.H)
	centre = p
	zoom = _zoom_min() * 2.4
	set_globe(false)

func _zoom_at(at: Vector2, k: float) -> void:
	if globe:
		if k > 1.0:
			_leave_globe(at)
		return
	if k < 1.0 and zoom <= _zoom_min() * 1.001:
		set_globe(true)
		return
	var before := _to_map(at)
	zoom = clampf(zoom * k, _zoom_min(), 6.0)
	var after := _to_map(at)
	centre += Vector2(Mappa.dx(after.x, before.x), before.y - after.y)
	_clamp_centre()
	queue_redraw()

## travel: a town or a place under the finger, else the land itself (or a coast beyond the sea)
func _tap(at: Vector2) -> void:
	if globe:
		var g := _from_ball(at)
		if g.x >= 0.0:
			Sfx.play("click")
			_leave_globe(at)
		return
	var best := -1
	var bd := 22.0
	if zoom >= 0.45:
		for t in c.towns:
			if not Mare.known(c, Vector2(t["x"], t["y"])):
				continue
			var d := _to_screen(Vector2(t["x"], t["y"])).distance_to(at)
			if d < bd:
				bd = d
				best = int(t["id"])
	if best >= 0:
		queue_free()
		ws.go_to_town(best)
		return
	if zoom > 0.9:
		for s in c.sites:
			if _to_screen(Vector2(s["x"], s["y"])).distance_to(at) < 14.0 and Mare.known(c, Vector2(s["x"], s["y"])):
				queue_free()
				ws.go_to_site(int(s["id"]))
				return
	var p := _to_map(at)
	if p.y < 0.0 or p.y > Mappa.H:
		return
	if zoom < 0.45:
		# from far off a tap only brings that part of the world closer
		centre = p
		zoom = 0.9
		queue_redraw()
		return
	if not c.voyage.is_empty():
		queue_free()
		ws.go_to_point(p)
		return
	var li := Mappa.land_at(c, p)
	if (li >= 0 and li != c.home_land()) or (li < 0 and Mare.near_ship(c)):
		queue_free()
		ws.go_to_point(p)
	elif Mappa.reachable(c, p.x, p.y):
		queue_free()
		ws.go_to_point(p)
