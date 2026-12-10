class_name CaptainPad
extends Control
## Fighting in person: cut, heavy blow, parry (held), dodge, spur and war cry, with the breath
## that all of them spend. The left thumb keeps the stick, the right one works here.

var screen: Control
var sim: BattleSim

func setup(p_screen: Control) -> void:
	screen = p_screen
	sim = p_screen.sim
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cut := _key("sword", L.t("Fendente"), 116.0, Vector2(-268, -150))
	cut.down.connect(func(): sim.direct_attack(false))
	cut.enabled = func() -> bool: return sim.stamina >= 11.0
	var heavy := _key("hammer", L.t("Pesante"), 92.0, Vector2(-376, -112))
	heavy.down.connect(func(): sim.direct_attack(true))
	heavy.enabled = func() -> bool: return sim.stamina >= 30.0
	var guard := _key("shield", L.t("Parata"), 92.0, Vector2(-240, -258))
	guard.down.connect(func(): sim.direct_block(true))
	guard.up.connect(func(): sim.direct_block(false))
	var roll := _key("dodge", L.t("Schiva"), 84.0, Vector2(-356, -218))
	roll.down.connect(func(): sim.direct_dodge())
	roll.enabled = func() -> bool: return sim.stamina >= 24.0
	var spur := _key("charge", L.t("Carica"), 72.0, Vector2(-130, -228))
	spur.down.connect(func():
		sim.direct_charge = 25
		Sfx.play("horn", 0.8))
	var cry := _key("cry", L.t("Grido"), 72.0, Vector2(-130, -308))
	cry.down.connect(func():
		if not sim.captain_cry(0):
			screen._toast(L.t("Il grido non è pronto")))
	cry.wait = func() -> float: return clampf(float(sim.cry_cd) / 400.0, 0.0, 1.0)

func _key(glyph: String, caption: String, side: float, from_corner: Vector2) -> TouchKey:
	var k := TouchKey.make(glyph, caption, Vector2(side, side), true)
	k.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	k.offset_left = from_corner.x
	k.offset_top = from_corner.y
	k.offset_right = from_corner.x + side
	k.offset_bottom = from_corner.y + side
	add_child(k)
	return k

func _process(_d: float) -> void:
	if visible:
		queue_redraw()

## breath and life of the captain, under the thumb
func _draw() -> void:
	var ci: int = sim.captain_reg[0]
	if ci < 0:
		return
	var f := get_theme_default_font()
	var x := size.x * 0.5 - 150.0
	var y := size.y - 44.0
	var i: int = sim.regs[ci].members[0]
	var life := clampf(sim.hp[i] / maxf(1.0, float(sim.regs[ci].u["hp"])), 0.0, 1.0) if not sim.captain_dead[0] else 0.0
	for row in [[life, UI.RED.lightened(0.1), L.t("Vita")], [sim.stamina / 100.0, UI.GREEN.lightened(0.15), L.t("Fiato")]]:
		draw_rect(Rect2(x - 2, y - 2, 304, 15), Color(0, 0, 0, 0.65))
		draw_rect(Rect2(x, y, 300.0 * float(row[0]), 11), row[1])
		draw_rect(Rect2(x - 2, y - 2, 304, 15), UI.BRASS_D, false, 1.5)
		draw_string_outline(f, Vector2(x - 64, y + 11), row[2], HORIZONTAL_ALIGNMENT_RIGHT, 56, 14, 5, Color(0, 0, 0, 0.8))
		draw_string(f, Vector2(x - 64, y + 11), row[2], HORIZONTAL_ALIGNMENT_RIGHT, 56, 14, UI.PARCH)
		y += 19.0
