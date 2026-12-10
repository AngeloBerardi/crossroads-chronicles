extends Control
## Every unit portrait and a few busts on one sheet (to judge the studio).
## xvfb-run godot --path . --rendering-driver opengl3 -- --portraits=/tmp/p

var out := "/tmp/p"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.12, 0.1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var flow := GridContainer.new()
	flow.columns = 7
	flow.position = Vector2(10, 10)
	add_child(flow)
	for t in ["recruit", "militia", "archers", "swords", "spears", "xbows", "lightcav", "pikes", "halberds", "rotellieri", "pavesari", "knights", "gendarmi", "captain"]:
		flow.add_child(_pic(Portraits.unit(t, 170, 190)))
	for b in [["captain", "Il Capitano", false], ["soldier", "Berta", true], ["merchant", "Nino", false], ["scout", "Ghita", true], ["noble", "Ser Ruggero", false], ["noble", "Donna Filippa", true], ["friar", "Fra Anselmo", false]]:
		flow.add_child(_pic(Portraits.bust(b[0], b[1], b[2], 170)))
	await get_tree().create_timer(2.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/portraits.png")
	get_tree().quit()

func _pic(tx: Texture2D) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ornate.card("normal", 2))
	var r := TextureRect.new()
	r.texture = tx
	p.add_child(r)
	return p
