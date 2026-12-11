extends Control
## Every unit portrait and a few busts on one sheet (to judge the studio).
## xvfb-run godot --path . --rendering-driver opengl3 -- --portraits=/tmp/p [--only=hero]
## (`hero`: a sheet of captains as the player may make them)

var out := "/tmp/p"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.12, 0.1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var flow := GridContainer.new()
	flow.columns = 10
	flow.position = Vector2(10, 10)
	add_child(flow)
	if "--only=hero" in OS.get_cmdline_user_args():
		_heroes(flow)
		return
	if "--only=troops" in OS.get_cmdline_user_args():
		_troops(flow)
		return
	var all: Array = DB.UNITS.keys()
	all.append("captain")
	for t in all:
		flow.add_child(_pic(Portraits.unit(t, 114, 132)))
	for b in [["captain", "Il Capitano", false], ["soldier", "Berta", true], ["merchant", "Nino", false], ["scout", "Ghita", true], ["noble", "Ser Ruggero", false], ["noble", "Donna Filippa", true], ["friar", "Fra Anselmo", false]]:
		flow.add_child(_pic(Portraits.bust(b[0], b[1], b[2], 114)))
	await get_tree().create_timer(2.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/portraits.png")
	get_tree().quit()

## the soldiers of the far cultures, 24 to a sheet, with the realm's own colours for the glories
func _troops(flow: GridContainer) -> void:
	flow.columns = 8
	var ids: Array = TroopSpecs.SPECS.keys()
	var sheet := 0
	for k in ids.size():
		var t: String = ids[k]
		var col: Color = DB.faction_color(String(DB.unit(t).get("realm", "player")))
		flow.add_child(_pic(Portraits.unit(t, 140, 168, col)))
		if (k + 1) % 24 == 0 or k == ids.size() - 1:
			await get_tree().create_timer(3.5).timeout
			await _shot("troops%d" % sheet)
			sheet += 1
			for ch in flow.get_children():
				ch.queue_free()
	get_tree().quit()

func _heroes(flow: GridContainer) -> void:
	flow.columns = 6
	var looks: Array = [Aspetto.standard()]
	# every hair, beard, hat and emblem at least once
	for k in 17:
		var l := Aspetto.random(100 + k * 7, k % 3 == 2)
		l["hair"] = k % Aspetto.HAIRS.size()
		l["beard"] = (k % Aspetto.BEARDS.size()) if int(l["f"]) == 0 else 0
		l["hat"] = 0 if k < 8 else (k - 6) % Aspetto.HATS.size()
		l["armour"] = k % 4
		l["emblem"] = 1 + k % 9
		l["mark"] = k % 4 if k < 8 else 0
		looks.append(l)
	for i in looks.size():
		flow.add_child(_pic(Portraits.captain(looks[i], 200)))
	await get_tree().create_timer(3.0).timeout
	await _shot("busts")
	for ch in flow.get_children():
		ch.queue_free()
	flow.columns = 4
	for i in 8:
		var l: Dictionary = looks[i + 8].duplicate()
		l["horse"] = i % Aspetto.HORSES.size()
		l["bard"] = i % 3
		flow.add_child(_pic(Portraits.captain_riding(l, 300, 340)))
	await get_tree().create_timer(3.0).timeout
	await _shot("riders")
	get_tree().quit()

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
	print("shot ", n)

func _pic(tx: Texture2D) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ornate.card("normal", 2))
	var r := TextureRect.new()
	r.texture = tx
	p.add_child(r)
	return p
