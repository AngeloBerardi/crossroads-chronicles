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
	t.default_font_size = 22
	t.set_stylebox("normal", "Button", sb(CARD_HI, LINE, 1, 8))
	t.set_stylebox("hover", "Button", sb(CARD_HI.lightened(0.06), BRASS, 1, 8))
	t.set_stylebox("pressed", "Button", sb(BRASS_D, BRASS, 1, 8))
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
	return b

## The one bright button of a screen (brass)
static func primary(text: String, cb: Callable, min_w := 220.0, h := 64.0) -> Button:
	var b := button(text, cb, min_w, h)
	b.add_theme_stylebox_override("normal", sb(BRASS, Color(1, 0.9, 0.6), 1, 10))
	b.add_theme_stylebox_override("hover", sb(BRASS.lightened(0.1), Color(1, 0.95, 0.7), 1, 10))
	b.add_theme_stylebox_override("pressed", sb(BRASS_D, BRASS, 1, 10))
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_font_size_override("font_size", 26)
	return b

static func icon_button(glyph: String, cb: Callable, size := 56.0, tip := "") -> Button:
	var b := button("", cb, size, size)
	b.tooltip_text = tip
	var g := Glyph.new()
	g.kind = glyph
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.offset_left = 8; g.offset_top = 8; g.offset_right = -8; g.offset_bottom = -8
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
	var l := label(text.to_upper(), 15, BRASS)
	v.add_child(l)
	var line := ColorRect.new()
	line.color = LINE
	line.custom_minimum_size = Vector2(0, 1)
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
