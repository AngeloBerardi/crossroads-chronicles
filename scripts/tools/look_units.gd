extends Node3D
## Close-up of every soldier model and every tree in a row, saved as PNGs (to judge the look).
## xvfb-run godot --path . --rendering-driver opengl3 -- --units=/tmp/units

var out := "/tmp/units"
var frame := 0
var cam: Camera3D
var root3: Node3D

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	root3 = self
	root3.add_child(Look.environment("Sereno"))
	root3.add_child(Look.sun(80.0))
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.3, 0.42, 0.16)
	g.material_override = gm
	root3.add_child(g)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/soldier.gdshader")
	if "--only=troops" in OS.get_cmdline_user_args():
		_troops(mat)
		return
	var kinds := BattleView.MESHES
	for k in kinds.size():
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_custom_data = true
		m.use_colors = true
		m.mesh = MeshKit.soldier(kinds[k])
		m.instance_count = 2
		for q in 2:
			m.set_instance_transform(q, Transform3D(Basis(Vector3.UP, PI * 0.8 if q == 0 else PI * 1.15), Vector3(k * 2.2 - 10.0, 0, q * 3.0)))
			m.set_instance_color(q, Color.WHITE)
			m.set_instance_custom_data(q, Color(0.13 * k + q * 0.5, 0, 0, float(q)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = m
		mi.material_override = mat
		root3.add_child(mi)
	var fm := Flora.material()
	var trees := [Flora.oak(1), Flora.fir(2), Flora.cypress(3), Flora.stone_pine(4), Flora.olive(5), Flora.birch(6), Flora.poplar(7), Flora.bush(8), Flora.stone(9), Flora.tuft(1, true)]
	var rng := RandomNumberGenerator.new()
	for k in trees.size():
		Flora.scatter(root3, trees[k], [Vector3(k * 9.0 - 40.0, 0, -40.0)], rng, 1.0, 1.0, fm)
	# the places of the campaign map, side by side on flat ground at z = 60
	var am := Arch.material()
	var flat := func(_x: float, _z: float) -> float: return 0.0
	Places.prepare()
	var places := [Places.town(3, Color(0.2, 0.35, 0.8), true, 1.15, flat), Places.town(4, Color(0.7, 0.2, 0.15), false, 1.0, flat),
		Places.castle(5, Color(0.2, 0.5, 0.3), flat), Places.village(6, flat), Places.abbey(7, flat), Places.inn(8, flat), Places.ruin(9, flat, true),
		Places.work("miniera", 1, flat), Places.work("cava", 2, flat), Places.work("saline", 3, flat), Places.work("segheria", 4, flat), Places.work("mulino", 5, flat), Places.port(6, Color(0.7, 0.2, 0.15))]
	for k in places.size():
		var mi := MeshInstance3D.new()
		mi.mesh = Places.mesh(places[k])
		mi.material_override = am
		mi.position = Vector3(-60.0 + k * 22.0, 0, 60.0) if k < 7 else Vector3(-60.0 + (k - 7) * 14.0, 0, 120.0)
		add_child(mi)
	var pmat := MeshKit.material(false)
	var pkinds := ["player", "lord", "villagers", "caravan", "bandits"]
	for k in pkinds.size():
		var mi := MeshInstance3D.new()
		mi.mesh = Places.party(pkinds[k], Color(0.6, 0.2, 0.5))
		mi.material_override = pmat
		mi.position = Vector3(-8.0 + k * 4.5, 0, 90.0)
		add_child(mi)
	cam = Camera3D.new()
	cam.fov = 40
	root3.add_child(cam)
	cam.position = Vector3(0, 3.2, 9.5)
	cam.look_at(Vector3(0, 1.1, 0))

## the soldiers of the far cultures, one row each, in a 3/4 view (--only=troops)
var rows_at: Array = []
func _troops(mat: ShaderMaterial) -> void:
	var cults := ["boreali", "steppa", "monti", "deserto", "savana", "foresta", "isole"]
	var k := 0
	for ci in cults.size():
		var kinds: Array = []
		for t in DB.CULTURES[cults[ci]]:
			kinds.append(String(DB.unit(t)["mesh"]))
		kinds.append_array(GLORIES[cults[ci]])
		rows_at.append(kinds.size())
		for i in kinds.size():
			var m := MultiMesh.new()
			m.transform_format = MultiMesh.TRANSFORM_3D
			m.use_custom_data = true
			m.use_colors = true
			m.mesh = MeshKit.soldier(kinds[i])
			m.instance_count = 1
			m.set_instance_transform(0, Transform3D(Basis(Vector3.UP, PI * 0.82), Vector3(i * 3.6, 0, ci * 24.0)))
			m.set_instance_color(0, Color.WHITE)
			m.set_instance_custom_data(0, Color(0.13 * (k + 1), 0, 0, 0.0))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = m
			mi.material_override = mat
			root3.add_child(mi)
			k += 1
	cam = Camera3D.new()
	cam.fov = 40
	root3.add_child(cam)
	cam.position = Vector3(0, 3.2, 9.5)
	cam.look_at(Vector3(0, 1.1, 0))
	troop_mode = true

const GLORIES := {"boreali": ["jarlguard", "bearskins", "greywolves"], "steppa": ["hordeguard", "khaneagles"], "monti": ["ironsquare"],
	"deserto": ["sapphirelances", "sultanbows"], "savana": ["livingtowers", "hidewall"], "foresta": ["templeguard", "poisonmasters"],
	"isole": ["admiralguard", "pearldivers", "hoplites"]}

var troop_mode := false
var troop_shot := 0
func _process(_d: float) -> void:
	frame += 1
	if troop_mode:
		if frame % 12 == 0:
			var ci := troop_shot / 2
			if ci >= rows_at.size():
				get_tree().quit()
				return
			var half := troop_shot % 2
			var n: int = rows_at[ci]
			var x0 := (0.0 if half == 0 else 4.0) * 3.6
			cam.position = Vector3(x0 + 9.0, 3.4, ci * 24.0 + 13.0)
			cam.look_at(Vector3(x0 + 9.0, 1.5, ci * 24.0))
			if troop_shot > 0 or frame > 12:
				pass
			troop_shot += 1
		if frame % 12 == 6 and troop_shot > 0:
			get_viewport().get_texture().get_image().save_png(out + "/troops_%d_%d.png" % [(troop_shot - 1) / 2, (troop_shot - 1) % 2])
		return
	if frame == 20:
		get_viewport().get_texture().get_image().save_png(out + "/units.png")
		cam.position = Vector3(0, 9, 8)
		cam.look_at(Vector3(0, 4, -40))
	if frame == 40:
		get_viewport().get_texture().get_image().save_png(out + "/trees.png")
		cam.position = Vector3(8.0, 3.0, 7.5)
		cam.look_at(Vector3(7.0, 1.4, 0))
	if frame == 60:
		get_viewport().get_texture().get_image().save_png(out + "/horses.png")
		cam.position = Vector3(-49, 14, 76)
		cam.look_at(Vector3(-49, 1, 60))
	if frame == 80:
		get_viewport().get_texture().get_image().save_png(out + "/town.png")
		cam.position = Vector3(-38, 16, 80)
		cam.look_at(Vector3(-20, 1, 60))
	if frame == 100:
		get_viewport().get_texture().get_image().save_png(out + "/towns.png")
		cam.position = Vector3(38, 13, 74)
		cam.look_at(Vector3(40, 0, 60))
	if frame == 120:
		get_viewport().get_texture().get_image().save_png(out + "/sites.png")
		cam.position = Vector3(1, 6, 100)
		cam.look_at(Vector3(1, 1, 90))
	if frame == 140:
		get_viewport().get_texture().get_image().save_png(out + "/parties.png")
		cam.position = Vector3(-22, 14, 140)
		cam.look_at(Vector3(-24, 0, 120))
	if frame == 160:
		get_viewport().get_texture().get_image().save_png(out + "/works.png")
		get_tree().quit()
