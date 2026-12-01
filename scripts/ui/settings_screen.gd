extends Control
## Settings: soldiers per side, pixel size, outline, shadows, language, volumes.

var rows: VBoxContainer

func _ready() -> void:
	theme = UI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UI.WOOD.darkened(0.3)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var p := UI.panel(Vector2(760, 0))
	var v := UI.vbox(14)
	p.add_child(v)
	v.add_child(UI.label(L.t("Impostazioni"), 38, UI.BRASS, HORIZONTAL_ALIGNMENT_CENTER))
	rows = v
	_slider(L.t("Soldati per schieramento"), 100, 1500, 50, Settings.max_per_side, func(x): Settings.max_per_side = int(x), L.t("Oltre questo numero ogni figura vale più uomini. Più basso = più fluido."))
	_slider(L.t("Dimensione dei pixel"), 1, 5, 1, Settings.pixel_scale, func(x): Settings.pixel_scale = int(x), L.t("1 = nitido, 5 = pixel grandi."))
	_toggle(L.t("Contorni"), Settings.outline, func(x): Settings.outline = x)
	_toggle(L.t("Ombre"), Settings.shadows, func(x): Settings.shadows = x)
	_slider(L.t("Effetti sonori"), 0, 1, 0.1, Settings.sfx_volume, func(x): Settings.sfx_volume = x)
	_slider(L.t("Musica"), 0, 1, 0.1, Settings.music_volume, func(x): Settings.music_volume = x)
	var lang := UI.hbox(10)
	lang.add_child(UI.label(L.t("Lingua"), 22))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lang.add_child(sp)
	lang.add_child(UI.button("Italiano", func(): _lang("it"), 140, 48))
	lang.add_child(UI.button("English", func(): _lang("en"), 140, 48))
	v.add_child(lang)
	v.add_child(UI.primary(L.t("Salva e torna"), back))
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	var cc := CenterContainer.new()
	cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cc.custom_minimum_size = get_viewport_rect().size
	sc.add_child(cc)
	cc.add_child(p)

func _slider(name: String, a: float, b: float, step: float, val: float, cb: Callable, help := "") -> void:
	var h := UI.hbox(12)
	var l := UI.label(name, 22)
	l.custom_minimum_size = Vector2(300, 0)
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = a
	s.max_value = b
	s.step = step
	s.value = val
	s.custom_minimum_size = Vector2(280, 40)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(s)
	var vl := UI.label(str(val), 22, UI.BRASS)
	vl.custom_minimum_size = Vector2(70, 0)
	h.add_child(vl)
	s.value_changed.connect(func(x):
		cb.call(x)
		vl.text = str(int(x)) if step >= 1 else "%d%%" % int(x * 100))
	vl.text = str(int(val)) if step >= 1 else "%d%%" % int(val * 100)
	rows.add_child(h)
	if help != "":
		rows.add_child(UI.label(help, 16, Color(UI.PARCH, 0.7)))

func _toggle(name: String, val: bool, cb: Callable) -> void:
	var c := CheckButton.new()
	c.text = name
	c.button_pressed = val
	c.add_theme_font_size_override("font_size", 22)
	c.toggled.connect(func(x): cb.call(x))
	rows.add_child(c)

func _lang(l: String) -> void:
	Settings.lang = l
	Settings.save_cfg()
	Game.goto("settings")

func back() -> void:
	Settings.save_cfg()
	Game.goto("menu")
