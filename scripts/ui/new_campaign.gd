extends Control
## New campaign: the captain is made (face, clothes, arms, horse), then his name, where he comes
## from and how hard the world is.

const ORIGINS := [
	["mercenario", "Mercenario", "Nato sotto le bandiere. Parti con Polso fermo e Compagnia."],
	["veterano", "Veterano", "Un reparto di lancieri in più, Occhio per il terreno e Muro serrato."],
	["mercante", "Figlio di mercanti", "Più oro e viveri, tre muli carichi, Naso per gli affari e Muli buoni."],
	["nobile", "Cadetto nobile", "Cavallo e cotta di maglia, il favore dei regni, Parola data e Maniere di corte."],
]
const DIFFS := [
	["Recluta", "Nemici meno accorti, bottini più ricchi, paghe leggere."],
	["Condottiero", "Il gioco come è pensato."],
	["Leggenda", "Generali astuti, eserciti più grandi, ogni fiorino pesa."],
]
var origin := 0
var diff := 1
var captain_name := ""
var editor: LookEditor
var _suggested := ""
var _dice := 0

func _ready() -> void:
	theme = UI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Vista.behind(self, 22, 0.66)
	var mg := MarginContainer.new()
	for k in ["left", "right", "top", "bottom"]:
		mg.add_theme_constant_override("margin_" + k, 18)
	add_child(mg)
	mg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := UI.vbox(12)
	mg.add_child(v)
	var top := UI.hbox(12)
	top.add_child(UI.icon_button("back", back, 56))
	var title := UI.label(L.t("Il vostro capitano"), 32, UI.BRASS)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(UI.primary(L.t("Inizia la campagna"), _go, 320, 56))
	v.add_child(top)
	captain_name = Aspetto.name_for(false, int(Time.get_unix_time_from_system()))
	_suggested = captain_name
	editor = LookEditor.new()
	editor.setup(Aspetto.standard(), [["storia", "Storia", _story]])
	editor.changed.connect(_follow_name)
	v.add_child(editor)

## a name nobody typed follows the face (man or woman)
func _follow_name() -> void:
	if captain_name != _suggested:
		return
	var female := int(editor.look["f"]) == 1
	var firsts: Array = Aspetto.NAMES_F if female else Aspetto.NAMES_M
	if not captain_name.get_slice(" ", 0) in firsts:
		captain_name = Aspetto.name_for(female, _dice + 41)
		_suggested = captain_name

func _story(body: VBoxContainer) -> void:
	var nh := UI.hbox(8)
	body.add_child(nh)
	nh.add_child(UI.label(L.t("Nome"), 20, UI.BRASS))
	var edit := LineEdit.new()
	edit.text = captain_name
	edit.custom_minimum_size = Vector2(380, 50)
	edit.max_length = 26
	edit.add_theme_font_size_override("font_size", 22)
	edit.text_changed.connect(func(t: String): captain_name = t)
	nh.add_child(edit)
	nh.add_child(UI.icon_button("dice", func():
		_dice += 1
		captain_name = Aspetto.name_for(int(editor.look["f"]) == 1, int(Time.get_ticks_usec() % 100000) + _dice)
		_suggested = captain_name
		edit.text = captain_name, 52.0, L.t("A caso")))
	body.add_child(UI.label(L.t("Origine"), 18, UI.BRASS))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for k in ORIGINS.size():
		var i := k
		grid.add_child(_card(ORIGINS[k][1], ORIGINS[k][2], origin == k, func():
			origin = i
			editor._rebuild()))
	body.add_child(UI.label(L.t("Difficoltà"), 18, UI.BRASS))
	var dh := UI.hbox(8)
	body.add_child(dh)
	for k in DIFFS.size():
		var i := k
		var b := UI.pill(L.t(DIFFS[k][0]), func():
			diff = i
			editor._rebuild(), diff == k, 0, 48)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dh.add_child(b)
	body.add_child(UI.wrap(L.t(DIFFS[diff][1]), 17, UI.MUTED))

func _card(title: String, desc: String, on: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(360, 96)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_stylebox_override("normal", Ornate.card("active" if on else "normal", 8))
	b.add_theme_stylebox_override("hover", Ornate.card("active" if on else "hover", 8))
	b.add_theme_stylebox_override("pressed", Ornate.card("active", 8))
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	var v := UI.vbox(2)
	b.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 12; v.offset_top = 8; v.offset_right = -10; v.offset_bottom = -6
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := UI.title(L.t(title), 17, UI.PARCH if on else UI.BRASS)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(t)
	var d := UI.label(L.t(desc), 15)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(d)
	return b

func _go() -> void:
	var n := captain_name.strip_edges()
	Game.new_campaign({"name": n if n != "" else L.t("Il Capitano"), "origin": ORIGINS[origin][0], "diff": diff, "look": editor.look})

func back() -> void:
	Game.goto("menu")
