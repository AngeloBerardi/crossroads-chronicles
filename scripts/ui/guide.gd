class_name Guide
extends Control
## A lesson played inside the game itself: a card says what to do, a ring shows where, and the
## next step comes when the player has done it. It never takes the touch from the game below.
## A step is {"title", "text", "target": Callable -> Rect2, "done": Callable -> bool,
## "enter": Callable, "tick": Callable(delta), "place": "top" | "left" | "right"}.
## A step without "done" waits for the "Avanti" button.

signal over(finished: bool)

var steps: Array = []
var at := -1
var _card: PanelContainer
var _title: Label
var _text: Label
var _count: Label
var _next: Button
var _done_t := 0.0
var _time := 0.0

static func open(host: Control, p_steps: Array) -> Guide:
	var g := Guide.new()
	g.steps = p_steps
	host.add_child(g)
	return g

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", Ornate.panel(0))
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_card)
	var pad := MarginContainer.new()
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 16)
	for side in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 10)
	_card.add_child(pad)
	var v := UI.vbox(6)
	pad.add_child(v)
	var head := UI.hbox(10)
	v.add_child(head)
	head.add_child(UI.engraved("book", 24))
	_title = UI.title("", 19, UI.BRASS)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_count = UI.label("", 14, UI.MUTED)
	head.add_child(_count)
	_text = UI.wrap("", 17, UI.PARCH)
	v.add_child(_text)
	var row := UI.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(row)
	row.add_child(UI.button(L.t("Salta la lezione"), func(): _close(false), 190, 44))
	_next = UI.button(L.t("Avanti"), advance, 150, 44)
	row.add_child(_next)
	advance()

func advance() -> void:
	at += 1
	_done_t = 0.0
	if at >= steps.size():
		_close(true)
		return
	var s: Dictionary = steps[at]
	if s.has("enter"):
		(s["enter"] as Callable).call()
	_title.text = L.t(str(s["title"]))
	_text.text = L.t(str(s["text"]))
	_count.text = "%d / %d" % [at + 1, steps.size()]
	_next.visible = not s.has("done")
	_next.text = L.t("Ho capito") if at == steps.size() - 1 else L.t("Avanti")
	_place(str(s.get("place", "top")))
	_card.modulate.a = 0.0
	create_tween().tween_property(_card, "modulate:a", 1.0, 0.25)

func _close(finished: bool) -> void:
	set_process(false)
	over.emit(finished)
	queue_free()

func _place(where: String) -> void:
	var view := get_viewport_rect().size
	var w := 600.0 if where == "top" else 420.0
	_text.custom_minimum_size = Vector2(w - 40.0, 0)
	_card.size = Vector2(w, 0)
	_card.reset_size()
	var x := (view.x - w) * 0.5
	var y := 66.0
	if where == "left":
		x = 12.0
		y = 92.0
	elif where == "right":
		x = view.x - w - 12.0
		y = 214.0
	_card.position = Vector2(x, y)

func _process(delta: float) -> void:
	if at < 0 or at >= steps.size():
		return
	_time += delta
	# menus opened later must not bury the lesson
	if get_index() != get_parent().get_child_count() - 1:
		move_to_front()
	if _card.size.y > _card.get_combined_minimum_size().y + 1.0:
		_card.size = _card.get_combined_minimum_size()
	queue_redraw()
	var s: Dictionary = steps[at]
	if _done_t > 0.0:
		_done_t -= delta
		if _done_t <= 0.0:
			advance()
		return
	if s.has("tick"):
		(s["tick"] as Callable).call(delta)
	if s.has("done") and bool((s["done"] as Callable).call()):
		_title.text = L.t("Fatto!")
		_done_t = 1.0
		Sfx.play("order")

func _draw() -> void:
	if at < 0 or at >= steps.size() or _done_t > 0.0:
		return
	var s: Dictionary = steps[at]
	if not s.has("target"):
		return
	var r: Rect2 = (s["target"] as Callable).call()
	if r.size.x <= 0.0:
		return
	r.position -= global_position
	var beat := 0.5 + 0.5 * sin(_time * 5.0)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(1.0, 0.85, 0.4, 0.07 + 0.07 * beat)
	box.border_color = Color(1.0, 0.86, 0.45, 0.65 + 0.35 * beat)
	box.set_border_width_all(4)
	box.set_corner_radius_all(14)
	draw_style_box(box, r.grow(4.0 + 6.0 * beat))
