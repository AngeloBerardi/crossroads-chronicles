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
	t.set_stylebox("normal", "Button", sb(WOOD_L, BRASS_D))
	t.set_stylebox("hover", "Button", sb(WOOD_L.lightened(0.08), BRASS))
	t.set_stylebox("pressed", "Button", sb(BRASS_D, BRASS))
	t.set_stylebox("disabled", "Button", sb(WOOD.darkened(0.2), Color(0.3, 0.25, 0.2)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", PARCH)
	t.set_color("font_hover_color", "Button", Color(1, 0.95, 0.8))
	t.set_color("font_pressed_color", "Button", Color(1, 0.97, 0.88))
	t.set_color("font_disabled_color", "Button", Color(0.55, 0.5, 0.42))
	t.set_stylebox("panel", "Panel", sb(Color(WOOD, 0.94), BRASS_D))
	t.set_stylebox("panel", "PanelContainer", sb(Color(WOOD, 0.94), BRASS_D, 2, 3, 14))
	t.set_color("font_color", "Label", PARCH)
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.8))
	t.set_constant("outline_size", "Label", 4)
	t.set_stylebox("background", "ProgressBar", sb(Color(0, 0, 0, 0.5), Color(0, 0, 0, 0.6), 1, 2, 0))
	t.set_stylebox("fill", "ProgressBar", sb(BRASS, BRASS, 0, 2, 0))
	t.set_stylebox("slider", "HSlider", sb(Color(0, 0, 0, 0.45), BRASS_D, 1, 2, 4))
	t.set_stylebox("grabber_area", "HSlider", sb(BRASS_D, BRASS_D, 0, 2, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", sb(BRASS, BRASS, 0, 2, 4))
	t.set_stylebox("panel", "TooltipPanel", sb(WOOD, BRASS))
	t.set_stylebox("normal", "LineEdit", sb(Color(0, 0, 0, 0.4), BRASS_D))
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
	b.add_theme_stylebox_override("normal", sb(BRASS, Color(1, 0.9, 0.6), 2))
	b.add_theme_stylebox_override("hover", sb(BRASS.lightened(0.1), Color(1, 0.95, 0.7), 2))
	b.add_theme_stylebox_override("pressed", sb(BRASS_D, BRASS, 2))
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
