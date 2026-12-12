class_name Pager
extends Control
## Pages instead of scrolling. The content (one container, added as a child like in a scroll
## box) is cut into pages at the edges of its items, never through the middle of one; a page
## shows whole items only. Arrows and dots at the bottom, a swipe in any direction or the
## mouse wheel turn the page with a short slide. If everything fits, no controls at all.
## It is a drop-in replacement for ScrollContainer in the menus (same way of adding content).
##
## The menus are rebuilt from scratch after every action (buy, sell, hire...). A Pager given a
## `key` tells which menu it belongs to: when a new Pager takes the key of one that is still open,
## it opens on the same page instead of going back to the first. Closing a menu, or going to
## another one, loses nothing worth keeping: the key is only matched against Pagers still alive.

const FOOT := 46.0
var horizontal_scroll_mode := 0          # accepted for compatibility, unused
var vertical_scroll_mode := 0
var max_h := 0.0                         # > 0: grow with the content up to this height
var page := 0
var key := "": set = set_key              # which menu this is (see above); "" = no memory
var content: Control
var _breaks: Array = [0.0]
var _foot: HBoxContainer
var _dots: HBoxContainer
var _prev: Button
var _next: Button
var _press := Vector2.INF
var _dirty := true
var _content_h := 0.0
var _shield: Control             # stops taps on the hidden items that peek in at the bottom
var _want := 0                   # the page asked for: `page` is this, held within what exists now
static var _alive := {}          # key -> the open Pager that carries it

## the menus that are open right now, by key
func set_key(k: String) -> void:
	if key != "" and _alive.get(key) == self:
		_alive.erase(key)
	key = k
	if k == "":
		return
	var old = _alive.get(k)
	_want = 0
	if old != null and is_instance_valid(old) and old != self:
		_want = int(old._want)
	page = _want
	_alive[k] = self

## add a detail to the key of the Pager that holds `box` (a tab of the menu, say): another
## tab is another page of the menu and starts from the first
static func tag(box: Node, detail: String) -> void:
	var n: Node = box
	while n != null and not (n is Pager):
		n = n.get_parent()
	if n != null and (n as Pager).key != "":
		(n as Pager).key = (n as Pager).key + "|" + detail

func _exit_tree() -> void:
	if key != "" and _alive.get(key) == self:
		_alive.erase(key)

func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL

func _ready() -> void:
	_foot = HBoxContainer.new()
	_foot.set_meta("pager_ui", true)
	_foot.alignment = BoxContainer.ALIGNMENT_CENTER
	_foot.add_theme_constant_override("separation", 10)
	_foot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_foot.offset_top = -FOOT
	add_child(_foot)
	_prev = UI.icon_button("back", func(): turn(-1), 42, L.t("Pagina precedente"))
	_foot.add_child(_prev)
	_dots = HBoxContainer.new()
	_dots.add_theme_constant_override("separation", 6)
	_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_foot.add_child(_dots)
	_next = UI.icon_button("play", func(): turn(1), 42, L.t("Pagina seguente"))
	_foot.add_child(_next)
	_foot.visible = false
	_shield = Control.new()
	_shield.set_meta("pager_ui", true)
	_shield.mouse_filter = Control.MOUSE_FILTER_STOP
	_shield.visible = false
	add_child(_shield)
	resized.connect(_mark)

func _notification(what: int) -> void:
	if what == NOTIFICATION_CHILD_ORDER_CHANGED:
		_adopt()

func _adopt() -> void:
	for ch in get_children():
		if ch is Control and not ch.has_meta("pager_ui") and ch != content:
			content = ch
			content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if not content.minimum_size_changed.is_connected(_mark):
				content.minimum_size_changed.connect(_mark)
			_mark()
			break

var _settle := 0

func _mark() -> void:
	_dirty = true
	_settle = 4

## lay out again for a few frames after a change: nested boxes settle one level per frame
func _process(_d: float) -> void:
	if _dirty or _settle > 0:
		_dirty = false
		_settle = maxi(0, _settle - 1)
		_layout()
		if _settle == 0 and not _dirty:
			_want = page          # settled: if the content got shorter, the page that exists wins

## the items: every control stacked in a column, a grid or a flow (at any depth), with its top
## edge measured from the top of the content; leaves are items with no items inside
var _items: Array = []

func _collect() -> void:
	_items = []
	if content == null:
		return
	_walk(content, 0)

func _walk(n: Node, depth: int) -> bool:
	if depth > 6:
		return false
	# look inside columns, grids, flows and the frames around them; a row (HBox), a button or a
	# label is one item, hidden or shown as a whole
	var opens := n == content or n is VBoxContainer or n is GridContainer or n is FlowContainer \
		or n is PanelContainer or n is MarginContainer or n is CenterContainer
	if not opens:
		return false
	var stacked := n is VBoxContainer or n is GridContainer or n is FlowContainer
	var any := false
	for ch in n.get_children():
		if not (ch is Control) or not (ch as Control).visible or ch.has_meta("pager_ui"):
			continue
		var c: Control = ch
		var inner := _walk(c, depth + 1)
		if stacked or n == content:
			_items.append([c, _y_in_content(c), not inner])
			any = true
		any = any or inner
	return any

## the top of a control measured inside the content (positions only: a panel that is still
## springing open with a scale does not bend the numbers)
func _y_in_content(c: Control) -> float:
	var y := 0.0
	var n: Node = c
	while n != null and n != content:
		if n is Control:
			y += (n as Control).position.y
		n = n.get_parent()
	return y

func _candidates() -> Array:
	var out: Array = []
	for it in _items:
		out.append(float(it[1]))
	out.sort()
	return out

func _layout() -> void:
	if content == null or size.x <= 0.0:
		return
	var ms := content.get_combined_minimum_size()
	# something wider than the page must not leave the box waiting for ever, with no height at all
	var want_size := Vector2(maxf(size.x, ms.x), ms.y)
	if not content.size.is_equal_approx(want_size):
		content.position = Vector2.ZERO
		content.size = want_size
		_dirty = true             # let the containers lay out at this size first
		return
	_content_h = ms.y
	if max_h > 0.0:
		var want := minf(_content_h, max_h)
		if absf(custom_minimum_size.y - want) > 0.5:
			custom_minimum_size.y = want
		if size.y < want - 1.0:
			_dirty = true
			return
	var H := size.y
	if _content_h <= H + 1.0:
		_breaks = [0.0]
	else:
		H -= FOOT
		_collect()
		var cands := _candidates()
		_breaks = [0.0]
		var start := 0.0
		var guard := 0
		while start + H < _content_h - 1.0 and guard < 60:
			guard += 1
			var nxt := start + H
			var best := -1.0
			for y in cands:
				if y > start + 4.0 and y <= start + H:
					best = maxf(best, y)
			if best > 0.0:
				nxt = best
			_breaks.append(nxt)
			start = nxt
	page = clampi(_want, 0, _breaks.size() - 1)
	_foot.visible = _breaks.size() > 1
	move_child(_shield, get_child_count() - 1)
	move_child(_foot, get_child_count() - 1)
	_dots_refresh()
	content.position = Vector2(0, -float(_breaks[page]))
	_clip_items()

## items of the other pages are hidden (only whole items show)
func _clip_items() -> void:
	if content == null:
		return
	var top := float(_breaks[page])
	var bottom := float(_breaks[page + 1]) if page + 1 < _breaks.size() else top + 99999.0
	for it in _items:
		var c: Control = it[0]
		if not is_instance_valid(c):
			continue
		if not it[2]:
			c.modulate.a = 1.0
			continue
		var y: float = it[1]
		var h := c.size.y
		var on := (y >= top - 1.0 and y < bottom - 1.0) or (_breaks.size() == 1)
		if on and y + h > bottom + 2.0 and page + 1 < _breaks.size():
			on = y <= top + 1.0          # an item taller than a page shows where it starts
		c.modulate.a = 1.0 if on else 0.0
	if _breaks.size() > 1 and page + 1 < _breaks.size():
		var cut := float(_breaks[page + 1]) - top
		_shield.visible = true
		_shield.position = Vector2(0, cut)
		_shield.size = Vector2(size.x, maxf(0.0, size.y - FOOT - cut))
	else:
		_shield.visible = false

func _dots_refresh() -> void:
	for d in _dots.get_children():
		d.queue_free()
	if _breaks.size() <= 1:
		return
	# beyond a dozen, dots say nothing: write the page number
	if _breaks.size() > 12:
		var n := UI.label("%d / %d" % [page + 1, _breaks.size()], 18, UI.BRASS)
		n.custom_minimum_size = Vector2(90, 0)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_dots.add_child(n)
	for i in (_breaks.size() if _breaks.size() <= 12 else 0):
		var dot := Panel.new()
		var on := i == page
		dot.custom_minimum_size = Vector2(22 if on else 10, 10)
		dot.add_theme_stylebox_override("panel", UI.sb(UI.BRASS if on else Color(UI.BRASS, 0.3), Color(0, 0, 0, 0.6), 1, 5, 0))
		dot.mouse_filter = Control.MOUSE_FILTER_STOP
		var k := i
		dot.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed:
				turn(k - page))
		_dots.add_child(dot)
	_prev.disabled = page == 0
	_next.disabled = page >= _breaks.size() - 1
	_prev.modulate.a = 0.4 if page == 0 else 1.0
	_next.modulate.a = 0.4 if page >= _breaks.size() - 1 else 1.0

func turn(d: int) -> void:
	var np := clampi(page + d, 0, _breaks.size() - 1)
	if np == page or content == null:
		return
	var dir := signf(np - page)
	page = np
	_want = np
	Sfx.play("click", 0.6)
	_clip_items()
	var to := -float(_breaks[page])
	content.position.y = to + 40.0 * dir
	content.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(content, "position:y", to, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(content, "modulate:a", 1.0, 0.2)
	_dots_refresh()

## swipes: watched without stealing the touch from the buttons underneath
func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or _breaks.size() <= 1:
		return
	if e is InputEventMouseButton:
		var inside := get_global_rect().has_point(e.position)
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed and inside:
			turn(1)
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed and inside:
			turn(-1)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed and inside:
				_press = e.position
			elif not e.pressed and _press != Vector2.INF:
				var dv: Vector2 = e.position - _press
				_press = Vector2.INF
				if dv.length() > 70.0:
					# a swipe, not a tap: the button under the finger must not fire
					get_viewport().set_input_as_handled()
					var up := InputEventMouseButton.new()
					up.button_index = MOUSE_BUTTON_LEFT
					up.pressed = false
					up.position = Vector2(-5000, -5000)
					up.global_position = up.position
					Input.parse_input_event(up)
					if absf(dv.y) > absf(dv.x):
						turn(1 if dv.y < 0.0 else -1)
					else:
						turn(1 if dv.x < 0.0 else -1)
