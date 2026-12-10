class_name UI
extends RefCounted
## Charcoal-and-brass look, built in code so every screen shares it. No emoji: icons are drawn (Glyph).

const WOOD := Color(0.15, 0.137, 0.11)
const WOOD_L := Color(0.23, 0.205, 0.155)
const BRASS := Color(0.85, 0.72, 0.47)
const BRASS_D := Color(0.53, 0.43, 0.26)
const PARCH := Color(0.91, 0.855, 0.73)
const INK := Color(0.13, 0.095, 0.055)
const RED := Color(0.76, 0.27, 0.2)
const GREEN := Color(0.44, 0.64, 0.31)
# charcoal fields, thin brass rules
const BG := Color(0.106, 0.1, 0.082, 0.98)
const CARD := Color(0.14, 0.132, 0.108, 0.97)
const CARD_HI := Color(0.2, 0.182, 0.14, 0.98)
const LINE := Color(0.7, 0.595, 0.39, 0.5)
const MUTED := Color(0.91, 0.855, 0.73, 0.6)
const BLUE := Color(0.5, 0.68, 0.88)

static var _theme: Theme
static var BODY: Font
static var BOLD: Font
static var TITLE: Font

## the fonts: a humanist sans for reading (Alegreya Sans, OFL) and engraved capitals for titles
## (Cinzel, OFL), both in assets/fonts with their licences
static func fonts() -> void:
	if BODY:
		return
	BODY = _font("res://assets/fonts/AlegreyaSans-Medium.ttf")
	BOLD = _font("res://assets/fonts/AlegreyaSans-Bold.ttf")
	var cz := _font("res://assets/fonts/Cinzel.ttf")
	if cz:
		var fv := FontVariation.new()
		fv.base_font = cz
		fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 650}
		fv.spacing_glyph = 1
		TITLE = fv
	if BOLD == null:
		BOLD = BODY
	if TITLE == null:
		TITLE = BOLD

static func _font(path: String) -> Font:
	if not ResourceLoader.exists(path):
		return null
	var f = load(path)
	if f is FontFile:
		(f as FontFile).antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		(f as FontFile).hinting = TextServer.HINTING_LIGHT
		(f as FontFile).subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	return f

static func sb(bg: Color, border: Color, bw := 1, radius := 3, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(mini(radius, 4))
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	return s

static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	fonts()
	if BODY:
		t.default_font = BODY
		ThemeDB.fallback_font = BODY
	t.default_font_size = 22
	for st in ["normal", "hover", "pressed", "disabled"]:
		t.set_stylebox(st, "Button", Ornate.button(st))
	if BOLD:
		t.set_font("font", "Button", BOLD)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", PARCH)
	t.set_color("font_hover_color", "Button", Color(1, 0.96, 0.84))
	t.set_color("font_pressed_color", "Button", Color(1, 0.97, 0.88))
	t.set_color("font_disabled_color", "Button", Color(0.52, 0.485, 0.4))
	t.set_stylebox("panel", "Panel", sb(BG, LINE, 1, 4))
	t.set_stylebox("panel", "PanelContainer", sb(BG, LINE, 1, 4, 16))
	t.set_color("font_color", "Label", PARCH)
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.55))
	t.set_constant("outline_size", "Label", 3)
	t.set_stylebox("background", "ProgressBar", sb(Color(0.04, 0.035, 0.025, 0.9), Color(BRASS_D, 0.7), 1, 2, 0))
	t.set_stylebox("fill", "ProgressBar", sb(BRASS, BRASS, 0, 2, 0))
	t.set_stylebox("slider", "HSlider", sb(Color(0, 0, 0, 0.5), BRASS_D, 1, 2, 4))
	t.set_stylebox("grabber_area", "HSlider", sb(BRASS_D, BRASS_D, 0, 2, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", sb(BRASS, BRASS, 0, 2, 4))
	t.set_stylebox("panel", "TooltipPanel", Ornate.chip(BRASS, 10))
	t.set_stylebox("normal", "LineEdit", Ornate.chip(LINE, 12))
	t.set_stylebox("focus", "LineEdit", Ornate.chip(BRASS, 12))
	t.set_stylebox("grabber", "VScrollBar", sb(Color(BRASS, 0.5), Color(0, 0, 0, 0), 0, 4, 2))
	t.set_stylebox("grabber_highlight", "VScrollBar", sb(BRASS, Color(0, 0, 0, 0), 0, 4, 2))
	t.set_stylebox("scroll", "VScrollBar", sb(Color(0, 0, 0, 0.25), Color(0, 0, 0, 0), 0, 4, 2))
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	_theme = t
	return t

static func label(text: String, size := 22, col := PARCH, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	fonts()
	if size >= 26 and TITLE:
		l.add_theme_font_override("font", TITLE)
		l.add_theme_constant_override("outline_size", 4)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = align
	return l

static func button(text: String, cb: Callable, min_w := 160.0, h := 56.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, h)
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	juice(b)
	return b

## The one bright button of a screen (brass)
static func primary(text: String, cb: Callable, min_w := 220.0, h := 60.0) -> Button:
	var b := button(text, cb, min_w, h)
	_dress(b, "brass", INK)
	fonts()
	if TITLE:
		b.add_theme_font_override("font", TITLE)
	b.add_theme_font_size_override("font_size", 23)
	return b

## the way out (of a town, of a page): dark red, with the brass corners
static func leave(text: String, cb: Callable, min_w := 220.0, h := 54.0) -> Button:
	var b := button(text, cb, min_w, h)
	_dress(b, "rust", PARCH)
	fonts()
	if TITLE:
		b.add_theme_font_override("font", TITLE)
	b.add_theme_font_size_override("font_size", 20)
	return b

static func _dress(b: Button, kind: String, ink: Color) -> void:
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, Ornate.brass(st) if kind == "brass" else Ornate.rust(st))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, ink)
	if kind == "brass":
		b.add_theme_constant_override("outline_size", 0)

## a small square button with an engraved icon
static func icon_button(glyph: String, cb: Callable, size := 56.0, tip := "") -> Button:
	var b := button("", cb, size, size)
	b.tooltip_text = tip
	var g := Glyph.new()
	g.kind = glyph
	g.mono = true
	g.col = BRASS
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	var m := size * 0.22
	g.offset_left = m; g.offset_top = m; g.offset_right = -m; g.offset_bottom = -m
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(g)
	b.mouse_entered.connect(func(): g.col = BRASS.lightened(0.3))
	b.mouse_exited.connect(func(): g.col = BRASS)
	return b

static func panel(min_size := Vector2.ZERO) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = min_size
	p.add_theme_stylebox_override("panel", Ornate.panel(26))
	return p

static func vbox(sep := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func hbox(sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func center(c: Control) -> CenterContainer:
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.add_child(c)
	return cc

static func dim() -> ColorRect:
	var d := ColorRect.new()
	d.color = Color(0, 0, 0, 0.55)
	d.set_anchors_preset(Control.PRESET_FULL_RECT)
	return d

# ---------------------------------------------------------------- modern helpers
## a framed card for grouping content
static func card(pad := 12, col := CARD, border := LINE) -> PanelContainer:
	var p := PanelContainer.new()
	if col == CARD and border == LINE:
		p.add_theme_stylebox_override("panel", Ornate.card("normal", pad))
	elif col.a < 0.5:
		p.add_theme_stylebox_override("panel", Ornate.inset(pad))
	else:
		p.add_theme_stylebox_override("panel", sb(col, border, 1, 4, pad))
	return p

## small coloured tag
static func chip(text: String, col := BRASS, size := 16) -> PanelContainer:
	var p := PanelContainer.new()
	var st := Ornate.chip(Color(col, 0.7))
	st.bg_color = Color(col.darkened(0.78), 0.85)
	st.content_margin_top = 1
	st.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", st)
	p.add_child(label(text, size, col.lerp(PARCH, 0.4)))
	return p

## thin progress bar
static func bar(value: float, max_v: float, col := BRASS, h := 10.0, w := 0.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = maxf(1.0, max_v)
	b.value = clampf(value, 0.0, b.max_value)
	b.show_percentage = false
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_stylebox_override("fill", sb(col, col.lightened(0.2), 1, 2, 0))
	b.add_theme_stylebox_override("background", sb(Color(0.04, 0.035, 0.025, 0.9), Color(BRASS_D, 0.6), 1, 2, 0))
	return b

## a heading inside a column: engraved capitals over a brass rule
static func section(text: String, size := 17) -> VBoxContainer:
	var v := vbox(3)
	v.add_child(title(text, size, PARCH))
	var line := TextureRect.new()
	line.texture = fade_line()
	line.stretch_mode = TextureRect.STRETCH_SCALE
	line.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	line.custom_minimum_size = Vector2(0, 2)
	v.add_child(line)
	return v

## a toggle-like button for sub-pages and filters
static func pill(text: String, cb: Callable, active := false, min_w := 0.0, h := 46.0) -> Button:
	var b := button(text, cb, min_w, h)
	b.add_theme_stylebox_override("normal", Ornate.tab(active))
	b.add_theme_stylebox_override("hover", Ornate.tab(active, true))
	b.add_theme_stylebox_override("pressed", Ornate.tab(true))
	b.add_theme_color_override("font_color", Color(1, 0.95, 0.8) if active else Color(PARCH, 0.82))
	b.add_theme_font_size_override("font_size", 17)
	return b

## the tabs along the top of a screen: engraved capitals in a frame
static func tab_button(text: String, cb: Callable, active := false, badge := "", min_w := 0.0, h := 50.0, size := 14) -> Button:
	var b := pill(text, cb, active, min_w, h)
	fonts()
	if TITLE:
		b.add_theme_font_override("font", TITLE)
	b.add_theme_font_size_override("font_size", size)
	if badge != "":
		var bd := chip(badge, RED, 12)
		bd.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		bd.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		bd.offset_right = 2; bd.offset_top = -4
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(bd)
	return b

## one line of a menu: an engraved icon, a title in capitals, a few words under it
static func entry(glyph: String, head: String, detail: String, cb: Callable, enabled := true, h := 66.0) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = not enabled
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, Ornate.card(st, 0))
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	juice(b)
	var row := hbox(10)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 14; row.offset_right = -10
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	if glyph != "":
		var g := engraved(glyph, minf(36.0, h * 0.52))
		g.modulate = Color(1, 1, 1, 1.0 if enabled else 0.45)
		row.add_child(g)
	var v := vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(v)
	var tl := title(head, 17, PARCH if enabled else MUTED)
	tl.clip_text = true
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tl)
	if detail != "":
		var dl := label(detail, 14, MUTED)
		dl.clip_text = true
		dl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(dl)
	b.tooltip_text = detail
	return b

## an engraved icon of a given size, to put in a row
static func engraved(glyph: String, size := 24.0, col := BRASS) -> Glyph:
	var g := Glyph.new()
	g.kind = glyph
	g.mono = true
	g.col = col
	g.custom_minimum_size = Vector2(size, size)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g

## icon over a caption, for bars of commands
static func tile(glyph: String, text: String, cb: Callable, w := 104.0, h := 84.0, badge := "") -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(w, h)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, Ornate.card(st, 0))
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	juice(b)
	var g := Glyph.new()
	g.kind = glyph
	g.mono = true
	g.col = BRASS
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.offset_left = w * 0.32; g.offset_right = -w * 0.32; g.offset_top = 11; g.offset_bottom = -31
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(g)
	var l := title(text, 12, PARCH, HORIZONTAL_ALIGNMENT_CENTER)
	l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -28; l.offset_bottom = -8
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	if badge != "":
		var bd := chip(badge, RED, 14)
		bd.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		bd.offset_left = -30; bd.offset_top = 2; bd.offset_right = -2
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(bd)
	return b

## a small stat: icon + value (+ caption under)
static func stat(glyph: String, value: String, caption := "", col := PARCH) -> HBoxContainer:
	var h := hbox(8)
	h.add_child(engraved(glyph, 26))
	var v := vbox(0)
	v.add_child(label(value, 20, col))
	if caption != "":
		v.add_child(label(caption, 13, MUTED))
	h.add_child(v)
	return h

static func wrap(text: String, size := 19, col := PARCH) -> Label:
	var l := label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

## full-screen panel with the crash report (last step first), readable without scrolling
static func log_overlay(parent: Control) -> void:
	var box := Control.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(box)
	box.add_child(dim())
	var vs := parent.get_viewport_rect().size
	var p := panel(Vector2(minf(1180.0, vs.x - 40.0), 0))
	var v := vbox(8)
	p.add_child(v)
	v.add_child(label(L.t("Registro: fai uno screenshot di questa schermata"), 20, BRASS))
	var t := TextEdit.new()
	t.text = Settings.report()
	t.editable = false
	t.custom_minimum_size = Vector2(minf(1140.0, vs.x - 80.0), maxf(240.0, vs.y - 170.0))
	t.add_theme_font_size_override("font_size", 14)
	v.add_child(t)
	v.add_child(button(L.t("Chiudi"), func(): box.queue_free(), 0, 48))
	box.add_child(center(p))

# ---------------------------------------------------------------- polish: gradients, round boxes, motion
## a box lit from above: two colours top to bottom (drawn as a gradient texture)
static func grad_box(top: Color, bottom: Color, border: Color, radius := 10, bw := 1, pad := 10) -> StyleBoxTexture:
	var key := "%s|%s|%s|%d|%d" % [top.to_html(), bottom.to_html(), border.to_html(), radius, bw]
	var tx: Texture2D = _grad_cache.get(key)
	if tx == null:
		tx = _rounded_tex(top, bottom, border, radius, bw)
		_grad_cache[key] = tx
	var s := StyleBoxTexture.new()
	s.texture = tx
	var m := radius + bw + 1
	s.texture_margin_left = m; s.texture_margin_right = m; s.texture_margin_top = m; s.texture_margin_bottom = m
	s.content_margin_left = pad; s.content_margin_right = pad
	s.content_margin_top = pad * 0.6; s.content_margin_bottom = pad * 0.6
	return s

static var _grad_cache := {}

## a rounded rectangle painted once: gradient fill, a thin highlight on the top edge, a border
static func _rounded_tex(top: Color, bottom: Color, border: Color, radius: int, bw: int) -> Texture2D:
	var W := radius * 2 + 24
	var H := radius * 2 + 40
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var r := float(radius)
	for y in H:
		var t := float(y) / float(H - 1)
		var fill := top.lerp(bottom, t)
		for x in W:
			# signed distance to the rounded rectangle
			var px := clampf(float(x) + 0.5, r, W - r)
			var py := clampf(float(y) + 0.5, r, H - r)
			var d := Vector2(float(x) + 0.5 - px, float(y) + 0.5 - py).length() - r
			if r <= 0.0:
				d = -minf(minf(x + 0.5, W - x - 0.5), minf(y + 0.5, H - y - 0.5))
			var a := clampf(0.5 - d, 0.0, 1.0)
			if a <= 0.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var col := fill
			if d > -float(bw):
				col = border
			elif y <= bw + 1:
				col = fill.lerp(Color(1, 1, 1, fill.a), 0.18)
			col.a *= a
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

## a fully round box (pills, medallions)
static func round_box(top: Color, bottom: Color, border: Color, radius: int, bw := 2) -> StyleBoxTexture:
	return grad_box(top, bottom, border, radius, bw, 6)

## a thin brass line fading at both ends
static var _fade: Texture2D
static func fade_line() -> Texture2D:
	if _fade:
		return _fade
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.15, 0.85, 1.0])
	g.colors = PackedColorArray([Color(BRASS, 0.0), Color(BRASS, 0.55), Color(BRASS, 0.55), Color(BRASS, 0.0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	gt.width = 256
	_fade = gt
	return _fade

## press feedback: shrink on touch, spring back on release
static func juice(b: BaseButton) -> void:
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	b.button_down.connect(func():
		if not b.is_inside_tree():
			return
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(0.93, 0.93), 0.06))
	b.button_up.connect(func():
		if not b.is_inside_tree():
			return
		var tw := b.create_tween()
		tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2.ONE, 0.24))

## a panel that opens with a small spring (fade + scale)
static func pop_in(c: Control, delay := 0.0) -> void:
	c.modulate.a = 0.0
	var go := func():
		c.pivot_offset = c.size * 0.5
		c.scale = Vector2(0.9, 0.9)
		var tw := c.create_tween().set_parallel(true)
		tw.tween_property(c, "modulate:a", 1.0, 0.18).set_delay(delay)
		tw.tween_property(c, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(delay)
	c.draw.connect(go, CONNECT_ONE_SHOT)

## slide in from an offset (for side panels, bars, notifications)
static func slide_in(c: Control, from: Vector2, delay := 0.0, time := 0.32) -> void:
	c.modulate.a = 0.0
	var go := func():
		var to := c.position
		c.position = to + from
		var tw := c.create_tween().set_parallel(true)
		tw.tween_property(c, "position", to, time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(delay)
		tw.tween_property(c, "modulate:a", 1.0, time * 0.7).set_delay(delay)
	c.draw.connect(go, CONNECT_ONE_SHOT)

## children of a container appear one after the other
static func stagger(box: Control, step := 0.035, from := Vector2(0, 14)) -> void:
	var k := 0
	for ch in box.get_children():
		if ch is Control:
			var cc: Control = ch
			cc.modulate.a = 0.0
			var tw := cc.create_tween()
			tw.tween_interval(k * step)
			tw.tween_property(cc, "modulate:a", 1.0, 0.2)
			k += 1

## a gentle pulse that never ends (badges, things that want attention)
static func pulse(c: Control, amount := 0.12, period := 1.1) -> void:
	c.resized.connect(func(): c.pivot_offset = c.size * 0.5)
	var tw := c.create_tween().set_loops()
	tw.tween_property(c, "scale", Vector2.ONE * (1.0 + amount), period * 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(c, "scale", Vector2.ONE, period * 0.5).set_trans(Tween.TRANS_SINE)

## a painted icon in a coin-like medallion (menus, lists)
static func medal(glyph: String, size := 48.0, ring := BRASS, fill := Color(0.12, 0.112, 0.092)) -> Control:
	var m := Medal.new()
	m.kind = glyph
	m.ring = ring
	m.fill = fill
	m.custom_minimum_size = Vector2(size, size)
	m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return m

## a number in bold
static func num(text: String, size := 20, col := PARCH) -> Label:
	var l := label(text, size, col)
	fonts()
	if BOLD:
		l.add_theme_font_override("font", BOLD)
	return l

## a label in the engraved title font at any size
static func title(text: String, size := 22, col := BRASS, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := label(text, size, col, align)
	fonts()
	if TITLE:
		l.add_theme_font_override("font", TITLE)
	return l

## a small tag with an icon in front (stats of a town, a unit, an item); the caption goes to the tooltip
static func ichip(glyph: String, text: String, col := PARCH, tip := "", size := 16) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ornate.chip(Color(BRASS if col == PARCH or col == MUTED else col, 0.55)))
	p.tooltip_text = tip
	var h := hbox(6)
	p.add_child(h)
	h.add_child(engraved(glyph, size + 5, BRASS if col == PARCH else col))
	var l := label(text, size, PARCH if col == BRASS or col == PARCH else col.lerp(PARCH, 0.45))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(l)
	return p

## put an engraved icon in front of a button's text
static func with_icon(b: Button, glyph: String, size := 30) -> Button:
	var tx := Icons.mono(glyph, size, INK if b.get_theme_color("font_color") == INK else BRASS)
	if tx:
		b.icon = tx
		b.add_theme_constant_override("icon_max_width", size)
		b.add_theme_constant_override("h_separation", 10)
	return b
