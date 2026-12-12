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
	# the crash tools first: on a phone the bottom of this page is out of reach
	var top := UI.hbox(10)
	top.add_child(UI.button(L.t("Registro dell'ultima battaglia"), _show_log, 0, 52))
	top.add_child(UI.primary(L.t("Salva e torna"), back))
	v.add_child(top)
	_toggle(L.t("Battaglia essenziale: senza suoni, stendardi sopra i plotoni e mappa piccola"), Settings.lean_battle, func(x): Settings.lean_battle = x)
	var qh := UI.hbox(8)
	qh.add_child(UI.label(L.t("Qualità grafica"), 22))
	var qs := Control.new()
	qs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qh.add_child(qs)
	for k in 3:
		var kk: int = k
		qh.add_child(UI.pill(L.t(Settings.QUALITY[k]["name"]), func():
			Settings.apply_quality(kk)
			Game.goto("settings"), Settings.quality == k, 130, 48))
	v.add_child(qh)
	v.add_child(UI.label(L.t("Leggera: niente ombre, meno figure e alberi. Se il telefono si chiude in battaglia, la qualità scende da sola."), 16, UI.MUTED))
	var fh := UI.hbox(8)
	fh.add_child(UI.label(L.t("Fotogrammi al secondo"), 22))
	var fs := Control.new()
	fs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fh.add_child(fs)
	for cap: int in Settings.FPS_CAPS:
		var kc := cap
		fh.add_child(UI.pill(str(cap) if cap > 0 else L.t("Senza limite"), func():
			Settings.fps_cap = kc
			_apply(), Settings.fps_cap == cap, 130, 48))
	v.add_child(fh)
	var sh := UI.hbox(8)
	sh.add_child(UI.label(L.t("Risoluzione della scena 3D"), 22))
	var ss := Control.new()
	ss.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh.add_child(ss)
	for row in [[1.0, "Piena"], [0.75, "Ridotta"]]:
		var k: float = row[0]
		sh.add_child(UI.pill(L.t(row[1]), func():
			Settings.render_scale = k
			_apply(), is_equal_approx(Settings.render_scale, k), 130, 48))
	v.add_child(sh)
	v.add_child(UI.wrap(L.t("A 30 il telefono scalda e consuma molto meno. Con la risoluzione ridotta il mondo si disegna con meno punti: menu e scritte restano nitidi."), 16, UI.MUTED))
	_toggle(L.t("Contatore dei fotogrammi"), Settings.show_fps, func(x):
		Settings.show_fps = x
		Settings.apply_frame())
	if not OS.has_feature("web"):   # a browser has one renderer only
		var rh := UI.hbox(8)
		rh.add_child(UI.label(L.t("Motore grafico"), 22))
		var rs := Control.new()
		rs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rh.add_child(rs)
		for r in [["opengl", "OpenGL"], ["vulkan", "Vulkan"]]:
			var rk: String = r[0]
			rh.add_child(UI.pill(r[1], func():
				Settings.set_renderer(rk)
				Game.goto("settings"), Settings.renderer_wanted() == rk, 130, 48))
		v.add_child(rh)
		var note := L.t("In uso: %s.") % ("Vulkan" if Settings.renderer_now() == "vulkan" else "OpenGL")
		if Settings.renderer_wanted() != Settings.renderer_now():
			note += "  " + L.t("Chiudi del tutto l'app e riaprila per cambiare. Se con Vulkan non si avvia, dopo due tentativi torna da sola a OpenGL.")
		v.add_child(UI.wrap(note, 16, UI.BRASS if Settings.renderer_wanted() != Settings.renderer_now() else UI.MUTED))
	_slider(L.t("Soldati per schieramento"), 100, 1500, 50, Settings.max_per_side, func(x): Settings.max_per_side = int(x), L.t("Oltre questo numero ogni figura vale più uomini. Più basso = più fluido."))
	_slider(L.t("Dimensione dei pixel"), 1, 5, 1, Settings.pixel_scale, func(x): Settings.pixel_scale = int(x), L.t("Solo con lo stile pixel art. 1 = fini, 5 = grandi."))
	_toggle(L.t("Contorni"), Settings.outline, func(x): Settings.outline = x)
	_toggle(L.t("Stile pixel art"), Settings.pixel_art, func(x): Settings.pixel_art = x)
	_toggle(L.t("Ombre"), Settings.shadows, func(x): Settings.shadows = x)
	_slider(L.t("Effetti sonori"), 0, 1, 0.1, Settings.sfx_volume, func(x): Settings.sfx_volume = x)
	_slider(L.t("Musica"), 0, 1, 0.1, Settings.music_volume, func(x): Settings.music_volume = x)
	v.add_child(UI.label(L.t("Lingua"), 22))
	var lang := GridContainer.new()
	lang.columns = 3
	lang.add_theme_constant_override("h_separation", 10)
	lang.add_theme_constant_override("v_separation", 8)
	for code in L.NAMES:
		var lc: String = code
		var lb := UI.pill(L.NAMES[lc], func(): _lang(lc), Settings.lang == lc, 170, 48)
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lang.add_child(lb)
	v.add_child(lang)
	var sc := Pager.new()
	sc.key = "settings"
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

func _apply() -> void:
	Settings.apply_frame()
	Settings.save_cfg()
	Game.goto("settings")

func _show_log() -> void:
	UI.log_overlay(self)

func _lang(l: String) -> void:
	Settings.lang = l
	Settings.save_cfg()
	Game.goto("settings")

func back() -> void:
	Settings.save_cfg()
	Game.goto("menu")
