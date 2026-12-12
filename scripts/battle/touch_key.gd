class_name TouchKey
extends Control
## A battle button that answers any finger, so it works while another one holds the stick: an
## engraved icon, a name, a count and a shade that empties as the order becomes ready again.

signal down
signal up

var glyph := "sword"
var caption := ""
var badge := ""
var keycap := ""                 # on a computer: the key that works it
var round_key := false
var lit := false                 # a state that stays on (skirmish, open gate)
var wait: Callable               # returns 0..1: how much of the cooldown is left
var enabled: Callable            # returns false when it cannot be used
var _held := {}

static func make(p_glyph: String, p_caption: String, p_size: Vector2, p_round := false) -> TouchKey:
	var k := TouchKey.new()
	k.glyph = p_glyph
	k.caption = p_caption
	k.round_key = p_round
	k.custom_minimum_size = p_size
	k.size = p_size
	k.mouse_filter = Control.MOUSE_FILTER_STOP
	return k

func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		_finger(e.index, e.pressed)
		accept_event()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		# touches already came as touches; this is the desktop mouse only
		if e.device != InputEvent.DEVICE_ID_EMULATION:
			_finger(-1, e.pressed)
		accept_event()

## the keyboard presses it like a finger (the same lit shade, the same order)
func press_key(on: bool) -> void:
	_finger(-77, on)

func _finger(finger: int, pressed: bool) -> void:
	if pressed:
		if _held.is_empty():
			Sfx.play("click")
			down.emit()
		_held[finger] = true
	elif _held.has(finger):
		_held.erase(finger)
		if _held.is_empty():
			up.emit()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree() and not _held.is_empty():
		_held.clear()
		up.emit()

func _process(_d: float) -> void:
	if is_visible_in_tree():
		queue_redraw()

func _draw() -> void:
	var on := not _held.is_empty() or lit
	var usable: bool = not enabled.is_valid() or bool(enabled.call())
	var bg := UI.BRASS_D if on else Color(0.13, 0.11, 0.085, 0.94)
	var line := UI.BRASS if usable else UI.BRASS_D.darkened(0.25)
	var left := 0.0
	if wait.is_valid():
		left = clampf(float(wait.call()), 0.0, 1.0)
	var f := get_theme_default_font()
	var ink := UI.PARCH if usable else UI.MUTED
	if round_key:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 2.0
		draw_circle(c, r, bg)
		draw_arc(c, r, 0, TAU, 40, line, 3.0, true)
		draw_arc(c, r - 5.0, 0, TAU, 40, Color(line, 0.35), 1.0, true)
		Glyph.paint(self, glyph, c - Vector2(r, r) * 0.55 - Vector2(0, 5 if caption != "" else 0), r * 1.1, ink)
		if left > 0.0:
			draw_arc(c, r - 3.0, -PI * 0.5, -PI * 0.5 + TAU * left, 32, Color(0, 0, 0, 0.75), 6.0, true)
		if caption != "":
			draw_string_outline(f, Vector2(0, size.y - 8), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, 5, Color(0, 0, 0, 0.8))
			draw_string(f, Vector2(0, size.y - 8), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, ink)
	else:
		var rect := Rect2(Vector2.ZERO, size)
		draw_style_box(UI.sb(bg, line, 2, 6, 0), rect)
		Glyph.paint(self, glyph, Vector2(8, (size.y - 30) * 0.5), 30.0, ink)
		draw_string(f, Vector2(44, size.y * 0.5 + 6), caption, HORIZONTAL_ALIGNMENT_LEFT, size.x - 50, 15, ink)
		if left > 0.0:
			draw_rect(Rect2(2, 2, (size.x - 4) * left, size.y - 4), Color(0, 0, 0, 0.55))
	if keycap != "":
		var kw := maxf(24.0, f.get_string_size(keycap, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 12.0)
		var kb := Rect2(Vector2(size.x * 0.5 - kw * 0.5, -9) if round_key else Vector2(4, -9), Vector2(kw, 22))
		draw_style_box(UI.sb(Color(0.1, 0.08, 0.06, 0.95), UI.BRASS, 2, 5, 0), kb)
		draw_string(f, kb.position + Vector2(0, 16), keycap, HORIZONTAL_ALIGNMENT_CENTER, kw, 14, UI.PARCH)
	if badge != "":
		var at := Vector2(size.x - 15, 13)
		draw_circle(at, 11, UI.WOOD.darkened(0.3))
		draw_arc(at, 11, 0, TAU, 20, line, 1.5, true)
		draw_string(f, at + Vector2(-11, 5), badge, HORIZONTAL_ALIGNMENT_CENTER, 22, 13, UI.PARCH)
