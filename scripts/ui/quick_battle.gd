extends Control
## Quick battle: pick platoons for both sides, the enemy general's skill, and fight.

const TYPES := ["militia", "swords", "spears", "pikes", "halberds", "archers", "xbows", "lightcav", "knights"]
const LEVELS := ["Recluta", "Capitano", "Veterano", "Maestro di guerra"]
var counts := [{}, {}]
var level := 2
var enemy_f := 1
var labels := [{}, {}]
var lvl_btn: Button
var fac_btn: Button
var total_lbl: Array = [null, null]
static var saved: Array = []

func _ready() -> void:
	theme = UI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if saved.is_empty():
		counts = [{"militia": 1, "swords": 2, "spears": 1, "archers": 2, "lightcav": 1, "knights": 1},
			{"spears": 2, "pikes": 1, "halberds": 1, "xbows": 2, "lightcav": 1, "knights": 1}]
	else:
		counts = saved
	var bg := ColorRect.new()
	bg.color = UI.WOOD.darkened(0.35)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := UI.vbox(10)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 20; root.offset_right = -20; root.offset_top = 14; root.offset_bottom = -14
	add_child(root)
	var top := UI.hbox(12)
	top.add_child(UI.icon_button("back", back, 56))
	top.add_child(UI.label(L.t("Battaglia rapida"), 34, UI.BRASS))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	fac_btn = UI.button("", _cycle_fac, 300, 56)
	top.add_child(fac_btn)
	lvl_btn = UI.button("", _cycle_lvl, 300, 56)
	top.add_child(lvl_btn)
	root.add_child(top)
	var cols := UI.hbox(16)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(cols)
	for side in 2:
		var p := UI.panel()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		p.add_child(sc)
		var v := UI.vbox(4)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(v)
		var head := UI.label(L.t("La tua compagnia") if side == 0 else L.t("Il nemico"), 26, UI.BRASS)
		v.add_child(head)
		total_lbl[side] = UI.label("", 18)
		v.add_child(total_lbl[side])
		for t in TYPES:
			var h := UI.hbox(8)
			var g := Glyph.new()
			g.kind = Glyph.for_unit(t)
			g.custom_minimum_size = Vector2(36, 36)
			h.add_child(g)
			var l := UI.label(L.unit_name(t), 21)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(l)
			h.add_child(UI.button("-", func(): _add(side, t, -1), 52, 46))
			var n := UI.label("0", 24, UI.BRASS, HORIZONTAL_ALIGNMENT_CENTER)
			n.custom_minimum_size = Vector2(40, 0)
			labels[side][t] = n
			h.add_child(n)
			h.add_child(UI.button("+", func(): _add(side, t, 1), 52, 46))
			v.add_child(h)
		cols.add_child(p)
	var go := UI.primary(L.t("Alla battaglia!"), _go, 320)
	var bot := UI.hbox()
	bot.alignment = BoxContainer.ALIGNMENT_CENTER
	bot.add_child(go)
	root.add_child(bot)
	_refresh()

func _add(side: int, t: String, d: int) -> void:
	counts[side][t] = clampi(int(counts[side].get(t, 0)) + d, 0, 8)
	_refresh()

func _cycle_lvl() -> void:
	level = (level + 1) % LEVELS.size()
	_refresh()

func _cycle_fac() -> void:
	enemy_f = enemy_f % 4 + 1
	_refresh()

func _fac() -> String:
	return ["player", "serrata", "valdor", "lagune", "orsini"][enemy_f]

func _refresh() -> void:
	for side in 2:
		var men := 0
		for t in TYPES:
			labels[side][t].text = str(counts[side].get(t, 0))
			men += int(counts[side].get(t, 0)) * int(DB.UNITS[t]["men"])
		var figs := mini(men, Settings.max_per_side)
		total_lbl[side].text = L.t("%d uomini  ·  %d figure in campo") % [men, figs]
	lvl_btn.text = L.t("Generale: ") + L.t(LEVELS[level])
	fac_btn.text = L.faction_name(_fac())

func _army(side: int) -> Array:
	var a: Array = []
	for t in TYPES:
		for k in int(counts[side].get(t, 0)):
			a.append({"type": t, "men": int(DB.UNITS[t]["men"]), "xp": 1})
	return a

func _go() -> void:
	var a := _army(0)
	var b := _army(1)
	if a.is_empty() or b.is_empty():
		return
	saved = counts
	Game.start_battle({"seed": randi() % 100000, "max_per_side": Settings.max_per_side,
		"armies": [{"regs": a, "captain": true, "faction": "player", "ai": -1},
			{"regs": b, "captain": true, "faction": _fac(), "ai": level}]}, "quick")

func back() -> void:
	Game.goto("menu")
