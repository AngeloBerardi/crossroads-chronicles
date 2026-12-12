class_name DuelRose
extends Control
## The thumb's compass: four sides, high, left, right and the point. A finger put down picks one,
## sliding moves to another (a guard that follows, or a feint), lifting lets go. Any finger works.

signal pressed(dir: int)
signal moved(dir: int)
signal released

var caption := ""
var glyph := "sword"
var tint := UI.BRASS
var held := -1.0          # seconds the finger has been down (-1: not touching)
var dir := -1
var keycaps: Array = []    # on a computer: the key of each side (alto, sinistra, destra, affondo)
var _finger := -99
var _keys: Array = []      # keys held; the last one pressed picks the side
const KEY_FINGER := -7

static func make(p_caption: String, p_glyph: String, p_tint: Color, side := 272.0) -> DuelRose:
	var r := DuelRose.new()
	r.caption = p_caption
	r.glyph = p_glyph
	r.tint = p_tint
	r.custom_minimum_size = Vector2(side, side)
	r.size = Vector2(side, side)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	return r

## only the round part answers: the corners stay free
func _has_point(p: Vector2) -> bool:
	return p.distance_to(size * 0.5) <= size.x * 0.5 + 6.0

func dir_at(p: Vector2) -> int:
	var d := p - size * 0.5
	if absf(d.x) > absf(d.y):
		return DuelSim.LEFT if d.x < 0.0 else DuelSim.RIGHT
	return DuelSim.HIGH if d.y < 0.0 else DuelSim.THRUST

func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		_touch(e.index, e.position, e.pressed)
		accept_event()
	elif e is InputEventScreenDrag:
		_drag(e.index, e.position)
		accept_event()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.device != InputEvent.DEVICE_ID_EMULATION:
			_touch(-1, e.position, e.pressed)
		accept_event()
	elif e is InputEventMouseMotion and _finger == -1:
		if e.device != InputEvent.DEVICE_ID_EMULATION:
			_drag(-1, e.position)
		accept_event()

func _touch(finger: int, at: Vector2, down: bool) -> void:
	if down and _finger == -99:
		_finger = finger
		dir = dir_at(at)
		held = 0.0
		pressed.emit(dir)
	elif not down and finger == _finger:
		let_go()
	queue_redraw()

func _drag(finger: int, at: Vector2) -> void:
	if finger != _finger or at.distance_to(size * 0.5) < size.x * 0.1:
		return
	var d := dir_at(at)
	if d != dir:
		dir = d
		held = 0.0
		moved.emit(d)
		queue_redraw()

## the keyboard works like a finger: a key put down picks a side, another key moves to its side
## (a guard that follows, a feint), the last key lifted lets go
func key_down(d: int) -> void:
	if _keys.has(d):
		return
	_keys.append(d)
	if _finger == -99:
		_finger = KEY_FINGER
		dir = d
		held = 0.0
		pressed.emit(d)
	elif _finger == KEY_FINGER and d != dir:
		dir = d
		held = 0.0
		moved.emit(d)
	queue_redraw()

func key_up(d: int) -> void:
	_keys.erase(d)
	if _finger != KEY_FINGER:
		return
	if _keys.is_empty():
		let_go()
	elif dir == d:
		dir = int(_keys[-1])          # the key still held takes over, with no new blow
	queue_redraw()

func let_go() -> void:
	_keys.clear()
	if _finger == -99:
		return
	_finger = -99
	held = -1.0
	dir = -1
	released.emit()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		let_go()

func _process(delta: float) -> void:
	if held >= 0.0:
		held += delta
	if is_visible_in_tree():
		queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	var r := size.x * 0.5 - 3.0
	draw_circle(c, r, Color(0.1, 0.09, 0.07, 0.72))
	var mids := [-PI * 0.5, PI, 0.0, PI * 0.5]
	for d in 4:
		var mid: float = mids[d]
		var on := dir == d
		if on:
			var pts := PackedVector2Array([c + Vector2.from_angle(mid) * 30.0])
			for k in 13:
				pts.append(c + Vector2.from_angle(mid - PI * 0.24 + PI * 0.48 * k / 12.0) * (r - 4.0))
			draw_colored_polygon(pts, Color(tint, 0.55))
		# an arrowhead pointing out, and the name of the side
		var tip := c + Vector2.from_angle(mid) * (r - 14.0)
		var back := c + Vector2.from_angle(mid) * (r - 38.0)
		var across := Vector2.from_angle(mid + PI * 0.5) * 17.0
		draw_colored_polygon(PackedVector2Array([tip, back + across, back - across]), UI.PARCH if on else Color(tint, 0.95))
		var f := get_theme_default_font()
		var at := c + Vector2.from_angle(mid) * (r - 56.0)
		draw_string_outline(f, at + Vector2(-45, 5), L.t(DuelSim.DIR_NAMES[d]), HORIZONTAL_ALIGNMENT_CENTER, 90, 14, 5, Color(0, 0, 0, 0.85))
		draw_string(f, at + Vector2(-45, 5), L.t(DuelSim.DIR_NAMES[d]), HORIZONTAL_ALIGNMENT_CENTER, 90, 14, UI.PARCH)
		if d < keycaps.size():
			var cap := c + Vector2.from_angle(mid) * (r - 92.0)
			var box := Rect2(cap - Vector2(14, 14), Vector2(28, 28))
			draw_style_box(UI.sb(Color(UI.BRASS, 0.9) if on else Color(0.1, 0.08, 0.06, 0.92), tint, 2, 5, 0), box)
			draw_string(f, cap + Vector2(-14, 7), str(keycaps[d]), HORIZONTAL_ALIGNMENT_CENTER, 28, 20, UI.WOOD.darkened(0.4) if on else UI.PARCH)
	for k in 4:
		draw_line(c + Vector2.from_angle(PI * 0.25 + PI * 0.5 * k) * 30.0, c + Vector2.from_angle(PI * 0.25 + PI * 0.5 * k) * r, Color(tint, 0.35), 1.5, true)
	draw_arc(c, r, 0, TAU, 64, tint, 3.0, true)
	draw_circle(c, 29.0, UI.WOOD.darkened(0.25))
	draw_arc(c, 29.0, 0, TAU, 32, tint, 2.0, true)
	Glyph.paint(self, glyph, c - Vector2(18, 18), 36.0, UI.PARCH)
	var f2 := get_theme_default_font()
	draw_string_outline(f2, Vector2(0, -8), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, 6, Color(0, 0, 0, 0.85))
	draw_string(f2, Vector2(0, -8), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, UI.PARCH)
