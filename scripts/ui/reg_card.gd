class_name RegCard
extends Control
## Platoon card in the battle bar: icon, men, morale and (for shooters) arrows. Tap = select.

signal tapped(id: int)

var sim: BattleSim
var reg_id := -1     # -1 = "all"
var selected := false

func _init() -> void:
	custom_minimum_size = Vector2(86, 104)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
		tapped.emit(reg_id)
		accept_event()

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	var r: Regiment = sim.regs[reg_id] if reg_id >= 0 else null
	if r == null:
		custom_minimum_size = Vector2(74, 104)
	var bg := UI.WOOD_L
	var border := UI.BRASS if selected else UI.BRASS_D
	if r != null:
		if r.mstate == Regiment.M.ROUTING:
			border = UI.RED if (Time.get_ticks_msec() / 300) % 2 == 0 else UI.BRASS_D
		elif r.alive <= 0 or r.mstate == Regiment.M.GONE:
			bg = UI.WOOD.darkened(0.3)
	draw_style_box(UI.sb(bg, border, 3 if selected else 2, 4, 0), Rect2(Vector2.ZERO, size))
	var f := get_theme_default_font()
	if r == null:
		var g: String = {-1: "flag", -2: "spear", -3: "bow", -4: "horse"}.get(reg_id, "flag")
		var tx: String = {-1: "Tutti", -2: "Fanti", -3: "Tiratori", -4: "Cavalli"}.get(reg_id, "")
		_glyph(g, Rect2(18, 14, 50, 50))
		draw_string(f, Vector2(0, 88), L.t(tx), HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, UI.PARCH)
		return
	var team := DB.faction_color(sim.factions[r.side])
	draw_rect(Rect2(6, 6, size.x - 12, 6), team)
	_glyph(Glyph.for_unit(r.type), Rect2(20, 16, 46, 46))
	# machines are counted by how much of them is still standing, men by heads
	var men := "%d%%" % int(round(100.0 * clampf(r.mhp / maxf(1.0, r.mmax), 0.0, 1.0))) if r.machine != "" else str(int(round(r.alive * r.ratio)))
	draw_string(f, Vector2(0, 80), men, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, UI.PARCH)
	# morale
	var m := clampf(r.morale / maxf(1.0, float(r.u["morale"]) + r.xp * 4), 0.0, 1.0)
	var mc := UI.GREEN if r.mstate == Regiment.M.OK else (UI.BRASS if r.mstate == Regiment.M.SHAKEN else UI.RED)
	draw_rect(Rect2(8, size.y - 16, size.x - 16, 6), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(8, size.y - 16, (size.x - 16) * m, 6), mc)
	if r.kind() == "archer":
		var a := float(r.ammo) / maxf(1.0, float(r.u["ammo"]))
		draw_rect(Rect2(8, size.y - 8, (size.x - 16) * a, 3), UI.PARCH)
	if r.power != "" and r.can_use() and sim.phase == "battle" and DB.ABILITIES.has(r.power):
		Glyph.paint(self, DB.ABILITIES[r.power]["icon"], Vector2(6, 15), 17.0, UI.BRASS)
	if r.order == "attack":
		_glyph("charge", Rect2(size.x - 26, 14, 18, 18))
	elif r.order == "hold" and r.mstate != Regiment.M.ROUTING:
		pass

func _glyph(kind: String, rect: Rect2) -> void:
	Glyph.paint(self, kind, rect.position, minf(rect.size.x, rect.size.y), UI.PARCH)
