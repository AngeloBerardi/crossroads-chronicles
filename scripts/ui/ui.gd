class_name UI
extends RefCounted
## Wood-and-brass look, built in code so every screen shares it. No emoji: icons are drawn (Glyph).

const WOOD := Color(0.23, 0.16, 0.11)
const WOOD_L := Color(0.33, 0.23, 0.15)
const BRASS := Color(0.86, 0.68, 0.3)
const BRASS_D := Color(0.55, 0.42, 0.18)
const PARCH := Color(0.93, 0.87, 0.72)
const INK := Color(0.16, 0.11, 0.08)
const RED := Color(0.72, 0.2, 0.16)
const GREEN := Color(0.36, 0.6, 0.28)
# modern layer: dark glass panels, thin brass lines
const BG := Color(0.07, 0.06, 0.05, 0.96)
const CARD := Color(0.13, 0.11, 0.09, 0.94)
const CARD_HI := Color(0.2, 0.16, 0.12, 0.96)
const LINE := Color(0.86, 0.68, 0.3, 0.32)
const MUTED := Color(0.93, 0.87, 0.72, 0.62)
const BLUE := Color(0.42, 0.62, 0.9)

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

static func sb(bg: Color, border: Color, bw := 2, radius := 3, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 3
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
	t.set_stylebox("normal", "Button", grad_box(CARD_HI.lightened(0.04), CARD_HI.darkened(0.25), LINE, 10))
	t.set_stylebox("hover", "Button", grad_box(CARD_HI.lightened(0.12), CARD_HI, BRASS, 10))
	t.set_stylebox("pressed", "Button", grad_box(BRASS_D.darkened(0.1), BRASS_D, BRASS, 10))
	if BOLD:
		t.set_font("font", "Button", BOLD)
	t.set_stylebox("disabled", "Button", sb(Color(0.1, 0.09, 0.08, 0.9), Color(0.3, 0.25, 0.2, 0.4), 1, 8))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", PARCH)
	t.set_color("font_hover_color", "Button", Color(1, 0.95, 0.8))
	t.set_color("font_pressed_color", "Button", Color(1, 0.97, 0.88))
	t.set_color("font_disabled_color", "Button", Color(0.55, 0.5, 0.42))
	t.set_stylebox("panel", "Panel", sb(BG, LINE, 1, 12))
	t.set_stylebox("panel", "PanelContainer", sb(BG, LINE, 1, 12, 16))
	t.set_color("font_color", "Label", PARCH)
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.8))
	t.set_constant("outline_size", "Label", 4)
	t.set_stylebox("background", "ProgressBar", sb(Color(0, 0, 0, 0.5), Color(0, 0, 0, 0.6), 1, 2, 0))
	t.set_stylebox("fill", "ProgressBar", sb(BRASS, BRASS, 0, 2, 0))
	t.set_stylebox("slider", "HSlider", sb(Color(0, 0, 0, 0.45), BRASS_D, 1, 2, 4))
	t.set_stylebox("grabber_area", "HSlider", sb(BRASS_D, BRASS_D, 0, 2, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", sb(BRASS, BRASS, 0, 2, 4))
	t.set_stylebox("panel", "TooltipPanel", sb(WOOD, BRASS))
	t.set_stylebox("normal", "LineEdit", sb(Color(0, 0, 0, 0.4), LINE, 1, 8))
	t.set_stylebox("focus", "LineEdit", sb(Color(0, 0, 0, 0.5), BRASS, 1, 8))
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
		l.add_theme_constant_override("outline_size", 6)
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
static func primary(text: String, cb: Callable, min_w := 220.0, h := 64.0) -> Button:
	var b := button(text, cb, min_w, h)
	b.add_theme_stylebox_override("normal", grad_box(Color(1.0, 0.86, 0.48), BRASS_D, Color(1, 0.93, 0.7), 12, 2))
	b.add_theme_stylebox_override("hover", grad_box(Color(1.0, 0.9, 0.58), BRASS, Color(1, 0.95, 0.75), 12, 2))
	b.add_theme_stylebox_override("pressed", grad_box(BRASS_D, BRASS_D.darkened(0.2), BRASS, 12, 2))
	if TITLE:
		b.add_theme_font_override("font", TITLE)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_font_size_override("font_size", 26)
	return b

## a round medallion button: dark glass, brass rim, a painted icon
static func icon_button(glyph: String, cb: Callable, size := 56.0, tip := "") -> Button:
	var b := button("", cb, size, size)
	b.tooltip_text = tip
	var r := int(size * 0.5)
	b.add_theme_stylebox_override("normal", round_box(Color(0.16, 0.13, 0.1, 0.92), Color(0.05, 0.04, 0.03, 0.92), Color(BRASS, 0.75), r))
	b.add_theme_stylebox_override("hover", round_box(Color(0.24, 0.19, 0.13, 0.95), Color(0.08, 0.06, 0.05, 0.95), BRASS, r))
	b.add_theme_stylebox_override("pressed", round_box(BRASS_D, Color(0.2, 0.14, 0.06), BRASS, r))
	var g := Glyph.new()
	g.kind = glyph
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	var m := size * 0.2
	g.offset_left = m; g.offset_top = m; g.offset_right = -m; g.offset_bottom = -m
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(g)
	return b

static func panel(min_size := Vector2.ZERO) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = min_size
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
## a soft card for grouping content
static func card(pad := 12, col := CARD, border := LINE) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb(col, border, 1, 10, pad))
	return p

## small coloured tag
static func chip(text: String, col := BRASS, size := 16) -> PanelContainer:
	var p := PanelContainer.new()
	var s := sb(Color(col, 0.18), Color(col, 0.6), 1, 12, 8)
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	s.shadow_size = 0
	p.add_theme_stylebox_override("panel", s)
	var l := label(text, size, col.lerp(PARCH, 0.35))
	p.add_child(l)
	return p

## thin progress bar
static func bar(value: float, max_v: float, col := BRASS, h := 10.0, w := 0.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = maxf(1.0, max_v)
	b.value = clampf(value, 0.0, b.max_value)
	b.show_percentage = false
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_stylebox_override("fill", sb(col, col, 0, 4, 0))
	b.add_theme_stylebox_override("background", sb(Color(0, 0, 0, 0.45), Color(0, 0, 0, 0), 0, 4, 0))
	return b

static func section(text: String) -> VBoxContainer:
	var v := vbox(4)
	var h := hbox(8)
	var dot := Glyph.new()
	dot.kind = "spark"
	dot.custom_minimum_size = Vector2(14, 14)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(dot)
	var l := label(text.to_upper(), 16, BRASS)
	fonts()
	if TITLE:
		l.add_theme_font_override("font", TITLE)
	h.add_child(l)
	v.add_child(h)
	var line := TextureRect.new()
	line.texture = fade_line()
	line.stretch_mode = TextureRect.STRETCH_SCALE
	line.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	line.custom_minimum_size = Vector2(0, 2)
	v.add_child(line)
	return v

## a toggle-like button for tabs and filters
static func pill(text: String, cb: Callable, active := false, min_w := 0.0, h := 48.0) -> Button:
	var b := button(text, cb, min_w, h)
	if active:
		b.add_theme_stylebox_override("normal", sb(Color(BRASS, 0.85), BRASS, 1, 24))
		b.add_theme_color_override("font_color", INK)
		b.add_theme_color_override("font_hover_color", INK)
	else:
		b.add_theme_stylebox_override("normal", sb(Color(0, 0, 0, 0.3), LINE, 1, 24))
		b.add_theme_stylebox_override("hover", sb(Color(BRASS, 0.2), BRASS, 1, 24))
	b.add_theme_font_size_override("font_size", 19)
	return b

## icon over a caption, for bars of commands
static func tile(glyph: String, text: String, cb: Callable, w := 104.0, h := 84.0, badge := "") -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_stylebox_override("normal", sb(Color(0.08, 0.07, 0.06, 0.82), LINE, 1, 10, 0))
	b.add_theme_stylebox_override("hover", sb(Color(0.16, 0.13, 0.1, 0.9), BRASS, 1, 10, 0))
	b.add_theme_stylebox_override("pressed", sb(BRASS_D, BRASS, 1, 10, 0))
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	juice(b)
	var g := Glyph.new()
	g.kind = glyph
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.offset_left = w * 0.32; g.offset_right = -w * 0.32; g.offset_top = 10; g.offset_bottom = -30
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(g)
	var l := label(text, 15, PARCH, HORIZONTAL_ALIGNMENT_CENTER)
	l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -28; l.offset_bottom = -6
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
	var h := hbox(6)
	var g := Glyph.new()
	g.kind = glyph
	g.custom_minimum_size = Vector2(26, 26)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(g)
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
static func medal(glyph: String, size := 48.0, ring := BRASS, fill := Color(0.12, 0.1, 0.08)) -> Control:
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
	p.add_theme_stylebox_override("panel", round_box(Color(col.darkened(0.6), 0.75), Color(0, 0, 0, 0.55), Color(col, 0.55), 13, 1))
	p.tooltip_text = tip
	var h := hbox(4)
	p.add_child(h)
	var g := Glyph.new()
	g.kind = glyph
	g.custom_minimum_size = Vector2(size + 6, size + 6)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(g)
	var l := num(text, size, col.lerp(PARCH, 0.55))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(l)
	return p

## put a painted icon in front of a button's text
static func with_icon(b: Button, glyph: String, size := 30) -> Button:
	var tx := Icons.tex(glyph, size, PARCH)
	if tx:
		b.icon = tx
		b.add_theme_constant_override("icon_max_width", size)
		b.add_theme_constant_override("h_separation", 10)
	return b
