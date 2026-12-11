extends SceneTree
## Turns the binary written by tools/make_horse.py into a Godot resource:
## godot --headless --path . --script res://tools/pack_models.gd -- IN.bin res://assets/models/horse.res

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("usage: -- IN.bin OUT.res")
		quit(1)
		return
	var f := FileAccess.open(args[0], FileAccess.READ)
	if f == null:
		push_error("cannot read " + args[0])
		quit(1)
		return
	var n := f.get_32()
	var head: Array = JSON.parse_string(f.get_buffer(n).get_string_from_utf8())
	var start := f.get_position()
	var pack: Resource = load("res://scripts/battle/model_pack.gd").new()
	var parts := {}
	for h in head:
		f.seek(start + int(h["at"]))
		var verts := f.get_32()
		var count := f.get_32()
		var pos := f.get_buffer(verts * 12).to_float32_array()
		var nrm := f.get_buffer(verts * 12).to_float32_array()
		var col := f.get_buffer(verts * 4)
		var uv := f.get_buffer(verts * 8).to_float32_array()
		var idx := f.get_buffer(count * 4).to_int32_array()
		var P := PackedVector3Array()
		var N := PackedVector3Array()
		var C := PackedColorArray()
		var U := PackedVector2Array()
		P.resize(verts)
		N.resize(verts)
		C.resize(verts)
		U.resize(verts)
		for i in verts:
			P[i] = Vector3(pos[i * 3], pos[i * 3 + 1], pos[i * 3 + 2])
			N[i] = Vector3(nrm[i * 3], nrm[i * 3 + 1], nrm[i * 3 + 2])
			C[i] = Color8(col[i * 4], col[i * 4 + 1], col[i * 4 + 2], col[i * 4 + 3])
			U[i] = Vector2(uv[i * 2], uv[i * 2 + 1])
		parts[h["name"]] = [P, N, C, U, idx]
	pack.parts = parts
	DirAccess.make_dir_recursive_absolute(args[1].get_base_dir())
	var err := ResourceSaver.save(pack, args[1], ResourceSaver.FLAG_COMPRESS)
	print("saved ", args[1], " ", error_string(err), " parts=", parts.size())
	quit(0 if err == OK else 1)
