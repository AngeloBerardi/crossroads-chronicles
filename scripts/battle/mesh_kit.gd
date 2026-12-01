class_name MeshKit
extends RefCounted
## Low-poly models built from boxes (no imported assets): soldiers, horses, trees, houses.
## Soldiers face -Z. Magenta = team colour; UV.x = 1 weapon arm, UV.y = 1 legs (see soldier.gdshader).

const TEAM := Color(1, 0, 1)
const SKIN := Color(0.86, 0.68, 0.52)
const STEEL := Color(0.62, 0.64, 0.68)
const DARK := Color(0.25, 0.22, 0.2)
const WOOD := Color(0.48, 0.33, 0.2)
const LEATHER := Color(0.42, 0.3, 0.2)
const HORSE := Color(0.42, 0.28, 0.18)
const GOLD := Color(0.92, 0.75, 0.3)

static func box(st: SurfaceTool, c: Vector3, s: Vector3, col: Color, uvf := Vector2.ZERO) -> void:
	var h := s * 0.5
	var p := [
		Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	var faces := [[0, 3, 2, 1, Vector3(0, 0, -1)], [4, 5, 6, 7, Vector3(0, 0, 1)], [0, 4, 7, 3, Vector3(-1, 0, 0)],
		[1, 2, 6, 5, Vector3(1, 0, 0)], [3, 7, 6, 2, Vector3(0, 1, 0)], [0, 1, 5, 4, Vector3(0, -1, 0)]]
	for f in faces:
		var nrm: Vector3 = f[4]
		var shade := 1.0 if nrm.y > 0.5 else (0.78 if nrm.y < -0.5 else (0.9 if absf(nrm.x) > 0.5 else 0.84))
		var cc := col if col == TEAM else Color(col.r * shade, col.g * shade, col.b * shade)
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(cc)
			st.set_uv(uvf)
			st.set_normal(nrm)
			st.add_vertex(c + p[f[k]])

static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func _foot(st: SurfaceTool, helmet := STEEL) -> void:
	var legs := Vector2(0, 1)
	box(st, Vector3(-0.12, 0.42, 0), Vector3(0.17, 0.84, 0.2), DARK, legs)
	box(st, Vector3(0.12, 0.42, 0), Vector3(0.17, 0.84, 0.2), DARK, legs)
	box(st, Vector3(0, 1.12, 0), Vector3(0.5, 0.62, 0.3), TEAM)
	box(st, Vector3(0, 0.86, 0), Vector3(0.52, 0.1, 0.32), LEATHER)
	box(st, Vector3(0, 1.58, 0), Vector3(0.25, 0.27, 0.25), SKIN)
	box(st, Vector3(0, 1.75, 0), Vector3(0.3, 0.13, 0.3), helmet)
	box(st, Vector3(-0.32, 1.12, -0.05), Vector3(0.14, 0.52, 0.16), TEAM)

static func soldier(kind: String) -> ArrayMesh:
	var st := _begin()
	var arm := Vector2(1, 0)
	match kind:
		"sword":
			_foot(st)
			box(st, Vector3(0.32, 1.14, -0.12), Vector3(0.14, 0.5, 0.16), TEAM, arm)
			box(st, Vector3(0.34, 1.0, -0.55), Vector3(0.07, 0.07, 0.75), STEEL, arm)
			box(st, Vector3(-0.42, 1.08, -0.15), Vector3(0.08, 0.62, 0.5), TEAM)
			box(st, Vector3(-0.465, 1.08, -0.15), Vector3(0.02, 0.4, 0.3), GOLD)
		"spear":
			_foot(st)
			box(st, Vector3(0.32, 1.14, -0.1), Vector3(0.14, 0.5, 0.16), TEAM, arm)
			box(st, Vector3(0.32, 1.32, -0.55), Vector3(0.06, 0.06, 2.4), WOOD, arm)
			box(st, Vector3(0.32, 1.32, -1.82), Vector3(0.09, 0.09, 0.22), STEEL, arm)
			box(st, Vector3(-0.42, 1.08, -0.12), Vector3(0.08, 0.5, 0.42), TEAM)
		"pike":
			_foot(st, DARK)
			box(st, Vector3(0.3, 1.14, -0.1), Vector3(0.14, 0.5, 0.16), TEAM, arm)
			box(st, Vector3(0.22, 1.38, -1.5), Vector3(0.06, 0.06, 4.2), WOOD, arm)
			box(st, Vector3(0.22, 1.38, -3.65), Vector3(0.08, 0.08, 0.25), STEEL, arm)
		"archer":
			_foot(st, LEATHER)
			box(st, Vector3(0.32, 1.18, -0.12), Vector3(0.14, 0.48, 0.16), TEAM, arm)
			box(st, Vector3(-0.38, 1.25, -0.25), Vector3(0.05, 1.15, 0.07), WOOD)
			box(st, Vector3(0.12, 1.25, 0.2), Vector3(0.14, 0.45, 0.12), LEATHER)
		"cav", "knight", "captain":
			var legs := Vector2(0, 1)
			var hc := HORSE if kind != "knight" else Color(0.32, 0.3, 0.3)
			if kind == "captain":
				hc = Color(0.9, 0.88, 0.84)
			for lx in [-0.2, 0.2]:
				for lz in [-0.62, 0.62]:
					box(st, Vector3(lx, 0.45, lz), Vector3(0.15, 0.9, 0.15), hc, legs)
			box(st, Vector3(0, 1.18, 0), Vector3(0.52, 0.56, 1.6), hc)
			box(st, Vector3(0, 1.08, 0.05), Vector3(0.58, 0.36, 1.25), TEAM)
			box(st, Vector3(0, 1.6, -0.86), Vector3(0.3, 0.62, 0.36), hc)
			box(st, Vector3(0, 1.86, -1.12), Vector3(0.24, 0.26, 0.55), hc)
			box(st, Vector3(0, 1.2, 0.86), Vector3(0.1, 0.5, 0.12), DARK)
			# rider
			box(st, Vector3(-0.27, 1.55, -0.05), Vector3(0.14, 0.42, 0.2), DARK)
			box(st, Vector3(0.27, 1.55, -0.05), Vector3(0.14, 0.42, 0.2), DARK)
			box(st, Vector3(0, 1.95, -0.05), Vector3(0.46, 0.58, 0.3), TEAM if kind != "captain" else GOLD)
			box(st, Vector3(0, 2.4, -0.05), Vector3(0.25, 0.27, 0.25), SKIN)
			box(st, Vector3(0, 2.57, -0.05), Vector3(0.3, 0.14, 0.3), STEEL if kind != "captain" else GOLD)
			box(st, Vector3(-0.3, 1.98, -0.1), Vector3(0.13, 0.48, 0.15), TEAM)
			box(st, Vector3(0.3, 1.98, -0.15), Vector3(0.13, 0.48, 0.15), TEAM, arm)
			if kind == "knight":
				box(st, Vector3(0.32, 2.0, -1.2), Vector3(0.08, 0.08, 3.0), WOOD, arm)
				box(st, Vector3(0.32, 2.0, -2.75), Vector3(0.11, 0.11, 0.2), STEEL, arm)
			else:
				box(st, Vector3(0.34, 1.9, -0.6), Vector3(0.07, 0.07, 0.85), STEEL, arm)
			if kind == "captain":
				box(st, Vector3(0, 2.85, 0.05), Vector3(0.08, 0.4, 0.3), Color(0.75, 0.12, 0.1))
				box(st, Vector3(0, 2.0, 0.3), Vector3(0.5, 0.75, 0.08), Color(0.7, 0.12, 0.1))
	return st.commit()

static func tree(dark := false) -> ArrayMesh:
	var st := _begin()
	var g1 := Color(0.2, 0.38, 0.18) if not dark else Color(0.16, 0.3, 0.2)
	var g2 := Color(0.27, 0.47, 0.22) if not dark else Color(0.2, 0.36, 0.24)
	box(st, Vector3(0, 1.0, 0), Vector3(0.45, 2.0, 0.45), Color(0.36, 0.25, 0.16))
	box(st, Vector3(0, 2.5, 0), Vector3(2.6, 1.5, 2.6), g1)
	box(st, Vector3(0, 3.6, 0), Vector3(1.8, 1.1, 1.8), g2)
	box(st, Vector3(0, 4.4, 0), Vector3(0.9, 0.7, 0.9), g2)
	return st.commit()

static func rock() -> ArrayMesh:
	var st := _begin()
	box(st, Vector3(0, 0.35, 0), Vector3(1.3, 0.7, 1.0), Color(0.5, 0.5, 0.48))
	box(st, Vector3(0.25, 0.75, 0.1), Vector3(0.7, 0.4, 0.6), Color(0.58, 0.58, 0.55))
	return st.commit()

static func house(roof: Color) -> ArrayMesh:
	var st := _begin()
	box(st, Vector3(0, 1.2, 0), Vector3(3.0, 2.4, 2.4), Color(0.85, 0.78, 0.62))
	box(st, Vector3(0, 2.75, 0), Vector3(3.3, 0.7, 2.7), roof)
	box(st, Vector3(0, 3.3, 0), Vector3(3.3, 0.4, 1.4), roof)
	box(st, Vector3(0.6, 0.6, -1.21), Vector3(0.6, 1.2, 0.04), Color(0.35, 0.24, 0.15))
	return st.commit()

static func tower(col: Color) -> ArrayMesh:
	var st := _begin()
	box(st, Vector3(0, 3.0, 0), Vector3(2.6, 6.0, 2.6), Color(0.72, 0.68, 0.6))
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			box(st, Vector3(x, 6.4, z), Vector3(0.6, 0.8, 0.6), Color(0.72, 0.68, 0.6))
	box(st, Vector3(0, 7.6, 0), Vector3(0.12, 2.4, 0.12), DARK)
	box(st, Vector3(0.7, 8.3, 0), Vector3(1.3, 0.8, 0.06), col)
	return st.commit()

static func flag() -> ArrayMesh:
	var st := _begin()
	box(st, Vector3(0, 3.0, 0), Vector3(0.1, 6.0, 0.1), WOOD)
	box(st, Vector3(0.75, 5.3, 0), Vector3(1.4, 1.1, 0.06), TEAM)
	box(st, Vector3(0, 6.05, 0), Vector3(0.22, 0.22, 0.22), GOLD)
	return st.commit()

static func arrow() -> ArrayMesh:
	var st := _begin()
	box(st, Vector3(0, 0, 0), Vector3(0.05, 0.05, 0.9), Color(0.3, 0.22, 0.14))
	return st.commit()
