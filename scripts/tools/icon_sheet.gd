extends SceneTree
func _init():
	var keys: Array = Icons.ICONS.keys() + Icons.DOTS.keys()
	var cols := 12
	var cell := 96
	var rows := int(ceil(keys.size() / float(cols)))
	var img := Image.create(cols * cell, rows * cell, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.12, 0.1, 0.08))
	for i in keys.size():
		var ii := Image.new()
		var e := ii.load_svg_from_string(Icons.svg(keys[i]), 72 / 64.0)
		if e != OK:
			print("FAIL ", keys[i])
			continue
		ii.convert(Image.FORMAT_RGBA8)
		img.blend_rect(ii, Rect2i(0, 0, 72, 72), Vector2i((i % cols) * cell + 12, (i / cols) * cell + 6))
	img.save_png("/tmp/ic/sheet.png")
	print(keys.size(), " icons")
	quit()
