class_name Sculpt
extends RefCounted
## An indexed mesh under construction for the figures (people, horses, arms): shared vertices, so
## the vertex shader works once per point, and each point carries its place in the rig
## (see shaders/soldier_anim.gdshaderinc). `commit()` gives the ArrayMesh.

var pos := PackedVector3Array()
var nrm := PackedVector3Array()
var col := PackedColorArray()
var uvs := PackedVector2Array()
var rig := PackedVector2Array()
var idx := PackedInt32Array()

## the part of the body being built: 0 still, 7 horse and rider, 8/9 left and right leg,
## 10 left arm, 11 weapon arm, 12 upper body (13, set by itself: a rider's weapon arm)
var limb := 0
var mounted := false
## heads are modelled life-size and swelled around the neck, so faces and helmets read from afar
var swell := 1.0
var swell_at := Vector3.ZERO
## everything added is moved by this (a rider is a standing man lifted into the saddle)
var shift := Vector3.ZERO

## packs limb and weights into UV2: x = limb + w1 / 2, y = int(w2 * 100) + w3 / 2
static func pack(l: int, w1: float, w2 := 0.0, w3 := 0.0) -> Vector2:
	return Vector2(l + clampf(w1, 0.0, 1.0) * 0.5, floorf(clampf(w2, 0.0, 1.0) * 100.0) + clampf(w3, 0.0, 1.0) * 0.5)

func _rig_for(p: Vector3, uv: Vector2) -> Vector2:
	var l := limb
	if uv.x > 0.5:
		l = 13 if mounted else 11
	elif uv.y > 0.5:
		return Vector2.ZERO          # the simple swing of animals' legs (UV.y)
	match l:
		8, 9:
			return pack(l, smoothstep(0.96, 0.76, p.y), smoothstep(0.585, 0.465, p.y))
		10:
			var up := (2.13 if mounted else 1.39)
			return pack(l, smoothstep(up + 0.02, up - 0.12, p.y), smoothstep(up - 0.2, up - 0.3, p.y))
		11, 13:
			var shoulder := Vector3(0.27, 2.13 if mounted else 1.39, 0.0)
			return pack(l, p.distance_to(shoulder) / 0.3)
		0:
			return Vector2.ZERO
	return pack(l, 0.0)

## a vertex; returns its index
func vert(p: Vector3, n: Vector3, c: Color, uv := Vector2.ZERO) -> int:
	if swell != 1.0:
		p = swell_at + (p - swell_at) * swell
	p += shift
	pos.append(p)
	nrm.append(n)
	col.append(c)
	uvs.append(uv)
	rig.append(_rig_for(p, uv))
	return pos.size() - 1

## indices of a triangle, wound so that it faces along its vertex normals
func face(a: int, b: int, c: int) -> void:
	var n := nrm[a] + nrm[b] + nrm[c]
	if (pos[b] - pos[a]).cross(pos[c] - pos[a]).dot(n) > 0.0:
		idx.append(a); idx.append(c); idx.append(b)
	else:
		idx.append(a); idx.append(b); idx.append(c)

## ready-made arrays (a part from a ModelPack), recoloured point by point by `paint`
func add_arrays(arr: Array, paint := Callable()) -> void:
	var P: PackedVector3Array = arr[0]
	var N: PackedVector3Array = arr[1]
	var C: PackedColorArray = arr[2]
	var U: PackedVector2Array = arr[3]
	var I: PackedInt32Array = arr[4]
	var base := pos.size()
	for i in P.size():
		pos.append(P[i] + shift)
		nrm.append(N[i])
		col.append(paint.call(C[i], P[i]) if paint.is_valid() else C[i])
		uvs.append(Vector2.ZERO)
		rig.append(U[i])
	for i in I.size():
		idx.append(base + I[i])

## another figure's mesh, moved by `xf` (indexed or not)
func append_mesh(src: ArrayMesh, xf := Transform3D.IDENTITY) -> void:
	for s in src.get_surface_count():
		var arr := src.surface_get_arrays(s)
		var P: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var N: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var C: Variant = arr[Mesh.ARRAY_COLOR]
		var U: Variant = arr[Mesh.ARRAY_TEX_UV]
		var U2: Variant = arr[Mesh.ARRAY_TEX_UV2]
		var I: Variant = arr[Mesh.ARRAY_INDEX]
		var base := pos.size()
		var nb := xf.basis.inverse().transposed()
		for i in P.size():
			pos.append(xf * P[i])
			nrm.append((nb * N[i]).normalized())
			col.append((C as PackedColorArray)[i] if C != null and (C as PackedColorArray).size() > i else Color.WHITE)
			uvs.append((U as PackedVector2Array)[i] if U != null and (U as PackedVector2Array).size() > i else Vector2.ZERO)
			rig.append((U2 as PackedVector2Array)[i] if U2 != null and (U2 as PackedVector2Array).size() > i else Vector2.ZERO)
		if I != null and (I as PackedInt32Array).size() > 0:
			for i in (I as PackedInt32Array):
				idx.append(base + i)
		else:
			for i in P.size():
				idx.append(base + i)

func triangles() -> int:
	return idx.size() / 3

func commit() -> ArrayMesh:
	var m := ArrayMesh.new()
	if pos.is_empty():
		return m
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_TEX_UV2] = rig
	arr[Mesh.ARRAY_INDEX] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
