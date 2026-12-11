class_name WorldLife
extends RefCounted
## The small motions that make the map feel alive: companies that bob as they march and lean
## into turns, the player's ring turning, smoke from the chimneys
## of the towns, flocks of birds wheeling over the fields near the camera, flags in the wind.
## Visual only (the view), nothing here touches the campaign.

const FLOCKS := 4
const BIRDS := 7

static func setup(ws) -> void:
	var life: Dictionary = ws.life
	life["birds"] = _birds(ws)
	life["smoke"] = _smoke(ws)
	life["seed"] = ws.c.seed
	life["last"] = {}

## a V of wings: tips raised on y so that scaling y flaps them
static func _bird_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := Color(0.12, 0.1, 0.09)
	var pts := [Vector3(0, 0, -0.25), Vector3(-0.75, 0.45, 0.12), Vector3(0, 0, 0.2), Vector3(0, 0, -0.25), Vector3(0, 0, 0.2), Vector3(0.75, 0.45, 0.12)]
	for p in pts:
		st.set_color(col)
		st.add_vertex(p)
	return st.commit()

static func _birds(ws) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _bird_mesh()
	mm.instance_count = FLOCKS * BIRDS
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ws.world3d.add_child(mi)
	return mi

## a column of drifting smoke: how big a puff, how many, how long they last, drift and opacity
static func plume(size: float, amount: int, lasts: float, rise: Vector3, alpha: float) -> CPUParticles3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = _puff()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = mat
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	ramp.colors = PackedColorArray([Color(0.8, 0.78, 0.74, 0.0), Color(0.75, 0.73, 0.7, alpha), Color(0.85, 0.85, 0.85, 0.0)])
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 2.2))
	var p := CPUParticles3D.new()
	p.mesh = q
	p.amount = amount
	p.lifetime = lasts
	p.preprocess = lasts
	p.direction = Vector3(0.3, 1, 0)
	p.spread = 12.0
	p.gravity = Vector3(rise.x * 0.4, rise.y * 0.5, rise.z * 0.2)
	p.initial_velocity_min = rise.y * 1.0
	p.initial_velocity_max = rise.y * 1.9
	p.scale_amount_curve = grow
	p.color_ramp = ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

static func _smoke(ws) -> Array:
	var out: Array = []
	for t in ws.c.towns:
		var n: Node3D = ws.town_nodes.get(int(t["id"]))
		if n == null:
			continue
		var town: bool = t.get("kind", "town") == "town"
		var p := plume(1.4, 14 if town else 6, 5.0, Vector3(1.2, 0.7, 1.0), 0.4)
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(7, 0.3, 7) if town else Vector3(3, 0.3, 3)
		p.position = Vector3(0, 5.0, 0)
		p.visibility_range_end = 360.0
		n.add_child(p)
		out.append(p)
	return out

## a soft round puff (made once)
static var _puff_tex: Texture2D
static func _puff() -> Texture2D:
	if _puff_tex:
		return _puff_tex
	var N := 32
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var d := Vector2(x + 0.5 - N * 0.5, y + 0.5 - N * 0.5).length() / (N * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	_puff_tex = ImageTexture.create_from_image(img)
	return _puff_tex

static func update(ws, delta: float) -> void:
	var t: float = ws._anim_t
	var c: Campaign = ws.c
	var life: Dictionary = ws.life
	var last: Dictionary = life.get("last", {})
	# companies: march bob, lean into turns, the player's ring
	for id in ws.party_nodes:
		var n: Node3D = ws.party_nodes[id]
		var prev: Vector3 = last.get(id, n.position)
		var sp := Vector2(n.position.x - prev.x, n.position.z - prev.z).length() / maxf(delta, 0.001)
		last[id] = n.position
		var fig := n.get_child(0) as Node3D
		if fig == null:
			continue
		var walk := clampf(sp / 6.0, 0.0, 1.0)
		var ph := t * 9.0 + float(id) * 1.7
		fig.position.y = absf(sin(ph)) * 0.45 * walk
		fig.rotation.z = sin(ph) * 0.06 * walk
		fig.rotation.x = -0.05 * walk
		if n.get_child_count() > 1:
			var last_ch := n.get_child(n.get_child_count() - 1)
			if last_ch is MeshInstance3D and (last_ch as MeshInstance3D).mesh is TorusMesh:
				var ring := last_ch as MeshInstance3D
				ring.rotation.y += delta * 1.2
				var k := 1.0 + 0.08 * sin(t * 3.0)
				ring.scale = Vector3(k, 1.0, k)
	life["last"] = last
	# birds: a few flocks wheel around the camera's point of view when close to the ground
	var bm: MultiMeshInstance3D = life.get("birds")
	if bm:
		bm.visible = ws.dist < 320.0
		if bm.visible:
			var mm := bm.multimesh
			var piv: Vector3 = ws.pivot
			for f in FLOCKS:
				var fr := 30.0 + f * 16.0
				var fa := t * (0.12 + f * 0.03) * (1.0 if f % 2 == 0 else -1.0) + f * 1.9
				var fc := piv + Vector3(cos(fa) * fr, 12.0 + f * 3.0 + sin(t * 0.5 + f) * 2.0, sin(fa) * fr)
				var fwd := Vector3(-sin(fa), 0, cos(fa)) * (1.0 if f % 2 == 0 else -1.0)
				var right := fwd.cross(Vector3.UP).normalized()
				var basis_f := Basis.looking_at(fwd, Vector3.UP)
				for b in BIRDS:
					var row := (b + 1) / 2
					var side := 0.0 if b == 0 else (1.0 if b % 2 == 1 else -1.0)
					var pos := fc - fwd * row * 0.8 + right * side * row * 0.65 + Vector3(0, sin(t * 1.3 + b) * 0.3, 0)
					var flap := sin(t * 11.0 + b * 0.9 + f) * 0.9
					# a bird is a bird: its wings span less than a man is tall
					var bs := basis_f * Basis.from_scale(Vector3(0.36, 0.36 * flap, 0.36))
					mm.set_instance_transform(f * BIRDS + b, Transform3D(bs, pos))
