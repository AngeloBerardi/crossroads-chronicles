extends Control
## New campaign: your captain's name, where he comes from, how hard the world is.

const ORIGINS := [
	["mercenario", "Mercenario", "Nato sotto le bandiere. Nessun vantaggio, nessun debito."],
	["veterano", "Veterano", "Un reparto di lancieri in più e un punto in Tattica."],
	["mercante", "Figlio di mercanti", "Più oro e viveri, un punto in Commercio."],
	["nobile", "Cadetto nobile", "Cavallo e cotta di maglia, i regni ti guardano con favore."],
]
const DIFFS := [
	["Recluta", "Nemici meno accorti, bottini più ricchi, paghe leggere."],
	["Condottiero", "Il gioco come è pensato."],
	["Leggenda", "Generali astuti, eserciti più grandi, ogni fiorino pesa."],
]
var origin := 0
var diff := 1
var name_edit: LineEdit
var origin_box: HBoxContainer
var diff_box: HBoxContainer

func _ready() -> void:
	theme = UI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UI.WOOD.darkened(0.35)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	var v := UI.vbox(14)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var mg := MarginContainer.new()
	mg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k in ["left", "right", "top", "bottom"]:
		mg.add_theme_constant_override("margin_" + k, 24)
	mg.add_child(v)
	sc.add_child(mg)
	var top := UI.hbox(12)
	top.add_child(UI.icon_button("back", back, 56))
	top.add_child(UI.label(L.t("Nuova campagna"), 34, UI.BRASS))
	v.add_child(top)
	var nh := UI.hbox(12)
	nh.add_child(UI.label(L.t("Nome del capitano"), 22))
	name_edit = LineEdit.new()
	name_edit.text = L.t("Il Capitano")
	name_edit.custom_minimum_size = Vector2(360, 52)
	name_edit.max_length = 24
	name_edit.add_theme_font_size_override("font_size", 22)
	nh.add_child(name_edit)
	v.add_child(nh)
	v.add_child(UI.label(L.t("Origine"), 26, UI.BRASS))
	origin_box = UI.hbox(10)
	v.add_child(origin_box)
	v.add_child(UI.label(L.t("Difficoltà"), 26, UI.BRASS))
	diff_box = UI.hbox(10)
	v.add_child(diff_box)
	var go := UI.hbox()
	go.alignment = BoxContainer.ALIGNMENT_CENTER
	go.add_child(UI.primary(L.t("Inizia la campagna"), _go, 360))
	v.add_child(go)
	_cards()

func _card(title: String, desc: String, on: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(280, 120)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_stylebox_override("normal", UI.sb(UI.WOOD_L if not on else UI.BRASS_D, UI.BRASS if on else UI.BRASS_D, 3 if on else 2))
	b.add_theme_stylebox_override("hover", UI.sb(UI.WOOD_L.lightened(0.06), UI.BRASS, 2))
	b.add_theme_stylebox_override("pressed", UI.sb(UI.BRASS_D, UI.BRASS, 3))
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	var v := UI.vbox(4)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 12; v.offset_top = 10; v.offset_right = -12; v.offset_bottom = -8
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := UI.label(L.t(title), 22, UI.BRASS if not on else UI.PARCH)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(t)
	var d := UI.label(L.t(desc), 16)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(d)
	b.add_child(v)
	return b

func _cards() -> void:
	for ch in origin_box.get_children():
		ch.queue_free()
	for ch in diff_box.get_children():
		ch.queue_free()
	for k in ORIGINS.size():
		var i := k
		origin_box.add_child(_card(ORIGINS[k][1], ORIGINS[k][2], origin == k, func():
			origin = i
			_cards()))
	for k in DIFFS.size():
		var i := k
		diff_box.add_child(_card(DIFFS[k][0], DIFFS[k][1], diff == k, func():
			diff = i
			_cards()))

func _go() -> void:
	var n := name_edit.text.strip_edges()
	Game.new_campaign({"name": n if n != "" else L.t("Il Capitano"), "origin": ORIGINS[origin][0], "diff": diff})

func back() -> void:
	Game.goto("menu")
