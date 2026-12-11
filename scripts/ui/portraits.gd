class_name Portraits
extends RefCounted
## Pictures of our own 3D figures, sat in a little studio: soldiers and riders for the troop
## tree, shoulders and heads for the captain, the companions and the lords. Each picture is taken
## once; the texture is handed out at once and fills in a frame or two later.

const TEAM := Color(0.2, 0.36, 0.78)
static var _cache := {}
static var _meshes := {}
static var _queue: Array = []
static var _running := false

## how each companion dresses, and whether she is a woman
const COMPANION_LOOK := {"bice": ["soldier", true], "tommaso": ["friar", false], "gualtiero": ["scout", false],
	"nanni": ["merchant", false], "orso": ["guard", false], "lucrezia": ["noble", true], "moro": ["soldier", false], "vanna": ["farmer", true]}

static func companion(id: String, size := 96) -> Texture2D:
	var l: Array = COMPANION_LOOK.get(id, ["soldier", false])
	return bust(l[0], id, l[1], size)

## a portrait cut round, in a brass ring
class Round extends Control:
	var tex: Texture2D

	func _draw() -> void:
		var mid := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 3.0
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		for k in 48:
			var d := Vector2(cos(TAU * k / 48.0), sin(TAU * k / 48.0))
			pts.append(mid + d * r)
			uvs.append(Vector2(0.5, 0.5) + d * 0.5)
		draw_colored_polygon(pts, Color(0.17, 0.2, 0.26))
		if tex:
			draw_polygon(pts, PackedColorArray([Color.WHITE]), uvs, tex)
		draw_arc(mid, r, 0, TAU, 64, Color(0.78, 0.63, 0.36), 2.0, true)
		draw_arc(mid, r + 2.5, 0, TAU, 64, Color(0.78, 0.63, 0.36, 0.4), 1.0, true)

static func round_of(texture: Texture2D, side: float) -> Round:
	var v := Round.new()
	v.tex = texture
	v.custom_minimum_size = Vector2(side, side)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v

## a soldier of a given type, standing at ease with his arms upright
static func unit(type: String, w: int, h: int, team := TEAM) -> Texture2D:
	if team == TEAM:
		team = DB.faction_color("player")
	var kind: String = "captain" if type == "captain" else String(DB.unit(type)["mesh"])
	var mounted := kind in ["cav", "knight", "gendarme", "captain", "mxbow", "stradiot", "brenta"] or kind in BattleView.MOUNTED
	var key := "u|%s|%d|%d|%s" % [type, w, h, team.to_html(false)]
	var job := {"mesh": "s|" + kind, "kind": kind, "team": team, "id": float(absi(hash(type)) % 97) / 97.0,
		"yaw": 0.95 if mounted else 0.5, "y": 1.62 if mounted else 1.44, "high": 2.65 if mounted else 1.46, "ink": 0.014 if mounted else 0.01}
	match String(TroopSpecs.SPECS.get(kind, {}).get("mount", "")):
		"elephant":
			job["y"] = 2.1 if not TroopSpecs.SPECS[kind].get("tower", false) else 2.25
			job["high"] = 4.3 if not TroopSpecs.SPECS[kind].get("tower", false) else 4.7
		"camel":
			job["y"] = 1.78
			job["high"] = 3.3
		"buffalo":
			job["y"] = 1.5
			job["high"] = 2.7
	return _request(key, w, h, job)

## the captain as the player made him
static func captain(look: Dictionary, size := 96) -> Texture2D:
	var k := Aspetto.key(look)
	var job := {"mesh": "h|" + k, "hero": look.duplicate(), "mode": "bust", "team": TEAM, "id": 0.3, "yaw": 0.38, "y": 1.55, "high": 0.8, "ink": 0.006}
	return _request("hb|%s|%d" % [k, size], size, size, job)

static func captain_riding(look: Dictionary, w: int, h: int) -> Texture2D:
	var k := Aspetto.key(look)
	var job := {"mesh": "r|" + k, "hero": look.duplicate(), "mode": "rider", "team": TEAM, "id": 0.3, "yaw": -0.85, "y": 1.5, "high": 3.1, "ink": 0.014}
	return _request("hr|%s|%d|%d" % [k, w, h], w, h, job)

## head and shoulders of somebody with a name; the same name always has the same face
static func bust(look: String, who: String, female := false, size := 96, team := TEAM) -> Texture2D:
	var key := "b|%s|%s|%s|%d|%s" % [look, who, female, size, team.to_html(false)]
	var job := {"mesh": "b|%s|%s" % [look, female], "look": look, "female": female, "team": team,
		"id": float(absi(hash(who)) % 997) / 997.0, "yaw": 0.38, "y": 1.585, "high": 0.7, "ink": 0.006}
	return _request(key, size, size, job)

static func _request(key: String, w: int, h: int, job: Dictionary) -> Texture2D:
	if _cache.has(key):
		return _cache[key]
	var blank := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var tex := ImageTexture.create_from_image(blank)
	_cache[key] = tex
	if DisplayServer.get_name() == "headless":
		return tex
	job["tex"] = tex
	job["w"] = w
	job["h"] = h
	_queue.append(job)
	if not _running:
		_pump()
	return tex

static func _pump() -> void:
	_running = true
	var tree := Engine.get_main_loop() as SceneTree
	while not _queue.is_empty():
		await tree.process_frame
		var batch: Array = []
		for k in mini(4, _queue.size()):
			var job: Dictionary = _queue.pop_front()
			var vp := _studio(job)
			tree.root.add_child(vp)
			batch.append([vp, job])
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		for b in batch:
			var vp: SubViewport = b[0]
			var img := vp.get_texture().get_image()
			if img and not img.is_empty():
				img.convert(Image.FORMAT_RGBA8)
				img.resize(int(b[1]["w"]), int(b[1]["h"]), Image.INTERPOLATE_LANCZOS)
				(b[1]["tex"] as ImageTexture).set_image(img)
			vp.queue_free()
	_running = false

static func _mesh(job: Dictionary) -> ArrayMesh:
	var key: String = job["mesh"]
	if not _meshes.has(key):
		var lo := Figures.lo
		Figures.lo = false
		Figures.fine = 2 if job.has("hero") else 3
		if job.has("hero"):
			_meshes[key] = HeroFigure.bust(job["hero"]) if job["mode"] == "bust" else HeroFigure.rider(job["hero"])
		else:
			_meshes[key] = Figures.soldier(job["kind"], true) if job.has("kind") else Figures.bust(job["look"], job["female"])
		Figures.fine = 1
		Figures.lo = lo
	return _meshes[key]

static func _studio(job: Dictionary) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(int(job["w"]) * 2, int(job["h"]) * 2)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(job)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/portrait.gdshader")
	mat.set_shader_parameter("team", job["team"])
	mat.set_shader_parameter("man_id", job["id"])
	var ink := ShaderMaterial.new()
	ink.shader = load("res://shaders/ink.gdshader")
	ink.set_shader_parameter("width", job["ink"])
	mat.next_pass = ink
	mi.material_override = mat
	var turn := Basis(Vector3.UP, PI + float(job["yaw"]))
	mi.basis = turn
	vp.add_child(mi)
	# centre on the body, not on whatever sticks out of the frame
	var cx := 0.0
	if float(job["high"]) > 2.0:
		cx = (turn * Vector3(0, 0, -0.34)).x
	var cam := Camera3D.new()
	cam.fov = 16.0
	var high: float = job["high"]
	var dist := high * 0.5 / tan(deg_to_rad(cam.fov * 0.5))
	# a wide figure in a narrow frame: step back
	var aspect := float(job["w"]) / float(job["h"])
	var mounted := float(job["high"]) > 2.0
	if mounted and aspect < 1.0:
		dist *= 1.0 / aspect
	cam.position = Vector3(cx, float(job["y"]) + dist * 0.09, dist)
	cam.basis = Basis(Vector3.RIGHT, -atan(0.09))
	vp.add_child(cam)
	return vp
