class_name TopBar
extends RefCounted
## The strip across the top of the town screen and of the captain's book: who you are (with your
## own face in 3D), the purse and the day, the chapters, the way out.

const H := 66.0

static func captain(c: Campaign, w := 230.0) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ornate.card("normal", 5))
	p.custom_minimum_size = Vector2(w, 54)
	var row := UI.hbox(8)
	p.add_child(row)
	var face := TextureRect.new()
	face.texture = Portraits.bust("captain", str(c.hero.get("name", "Capitano")), false, 96)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.custom_minimum_size = Vector2(46, 46)
	row.add_child(face)
	var v := UI.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(v)
	var nm := UI.title(str(c.hero.get("name", "")), 15, UI.PARCH)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(nm)
	var sub := UI.hbox(4)
	sub.add_child(UI.engraved("coin", 15))
	sub.add_child(UI.label("%d" % c.gold, 14, UI.BRASS))
	sub.add_child(UI.label("·  " + L.t("Giorno %d") % c.day(), 13, UI.MUTED))
	v.add_child(sub)
	return p

static func close_button(cb: Callable) -> Button:
	return UI.icon_button("x", cb, 52, L.t("Chiudi"))
