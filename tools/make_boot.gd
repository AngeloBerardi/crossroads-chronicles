extends SceneTree
## draws the start picture from the waiting page:
## xvfb-run godot --path . --rendering-driver opengl3 --resolution 1280x720 --script res://tools/make_boot.gd
var n := 0

func _process(_delta: float) -> bool:
	n += 1
	if n == 2:
		var page: Control = load("res://scripts/ui/loading.gd").new()
		page.still = true
		root.add_child(page)
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if n == 12:
		root.get_texture().get_image().save_png("res://assets/art/boot.png")
		return true
	return false
