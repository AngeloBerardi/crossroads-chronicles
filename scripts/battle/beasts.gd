class_name Beasts
extends RefCounted
## The body of a four-legged beast (deer, camel, elephant, buffalo...) built with the soft shapes of
## Figures. It lives apart from Fauna (which needs the settings of the game) so that the models of
## the mounted troops can be built anywhere, tests included.

const LEG := Vector2(0, 1)
const HEAD := Vector2(0.5, 0)

## a four-legged beast from its measures (shoulder height h, half length l, half width w, half depth t) added to a model
static func quad_into(st: Sculpt, o: Dictionary) -> void:
	var h: float = o["h"]
	var l: float = o["l"]
	var w: float = o["w"]
	var t: float = o["t"]
	var col: Color = o["col"]
	var dark := col.darkened(0.28)
	var hump: float = o.get("hump", 0.0)
	var cy := h - t * 0.55
	Figures.loft(st, [[Vector3(0, cy, l * 1.05), w * 0.45, t * 0.6], [Vector3(0, cy, l * 0.7), w * 0.95, t * 0.98],
		[Vector3(0, cy - t * 0.06, 0.0), w, t * 0.95], [Vector3(0, cy + hump * 0.5, -l * 0.55), w * 1.05, t * 1.05 + hump * 0.5],
		[Vector3(0, cy + hump * 0.2, -l * 0.98), w * 0.62, t * 0.72]], 9, col)
	if o.has("rump"):
		Figures.ellipsoid(st, Vector3(0, cy + t * 0.1, l * 0.94), Vector3(w * 0.62, t * 0.55, l * 0.13), o["rump"], Vector2.ZERO, 7, 4)
	if o.has("flank"):
		for sx in [-1.0, 1.0]:
			Figures.ellipsoid(st, Vector3(sx * w * 0.9, cy - t * 0.2, 0), Vector3(w * 0.16, t * 0.14, l * 0.72), o["flank"], Vector2.ZERO, 6, 4)
	if o.has("stripes"):
		for k in 6:
			var z := lerpf(l * 0.78, -l * 0.7, k / 5.0)
			Figures.loft(st, [[Vector3(0, cy, z + 0.03), w * 1.03, t * 1.03], [Vector3(0, cy, z - 0.03), w * 1.03, t * 1.03]], 9, Color(0.07, 0.04, 0.03))
	for k in int(o.get("humps", 0)):
		Figures.ellipsoid(st, Vector3(0, cy + t * 0.85, l * (0.34 - k * 0.72)), Vector3(w * 0.7, t * 0.8, l * 0.3), col.lightened(0.05), Vector2.ZERO, 8, 5)
	# legs
	var lr: float = o["leg"]
	for sx in [-1.0, 1.0]:
		for z in [-l * 0.68, l * 0.74]:
			var top := Vector3(sx * w * 0.62, cy - t * 0.25, z)
			var knee := Vector3(sx * w * 0.64, h * 0.3, z + (0.03 if z > 0.0 else -0.01))
			var foot := Vector3(sx * w * 0.64, 0.0, z)
			Figures.prism(st, top, knee, Vector2(lr * 1.5, lr * 1.7), Vector2(lr, lr), 6, col.darkened(0.08), LEG)
			Figures.prism(st, knee, foot, Vector2(lr, lr), Vector2(lr * 0.8, lr * 0.85), 6, dark, LEG)
	# neck and head
	var hs: float = o["head"]
	var root := Vector3(0, cy + t * 0.28 + hump * 0.2, -l * 0.86)
	var head := Vector3(0, cy + t * 0.3 + float(o["up"]), -l - float(o["neck"]))
	Figures.loft(st, [[root + Vector3(0, -t * 0.1, 0.06), w * 0.6, t * 0.68], [root.lerp(head, 0.55), hs * 0.8, hs * 0.95], [head, hs * 0.72, hs * 0.8]], 8, col, HEAD)
	if o.has("ruff"):
		Figures.ellipsoid(st, root.lerp(head, 0.55) + Vector3(0, -0.02, 0), Vector3(hs * 1.25, hs * 1.45, hs * 1.1), o["ruff"], HEAD, 8, 5)
	Figures.ellipsoid(st, head, Vector3(hs * 0.85, hs * 0.85, hs), col, HEAD, 8, 5)
	var nose := head + Vector3(0, -hs * 0.35, -hs * 1.35)
	Figures.prism(st, head + Vector3(0, -hs * 0.1, -hs * 0.4), nose, Vector2(hs * 0.55, hs * 0.55), Vector2(hs * 0.36, hs * 0.32), 7, col.lightened(0.06), HEAD)
	Figures.ellipsoid(st, nose, Vector3(hs * 0.34, hs * 0.3, hs * 0.22), Color(0.12, 0.08, 0.07), HEAD, 6, 4)
	for sx in [-1.0, 1.0]:
		Figures.ellipsoid(st, head + Vector3(sx * hs * 0.72, hs * 0.18, -hs * 0.45), Vector3.ONE * hs * 0.13, Color(0.04, 0.03, 0.02), HEAD, 5, 3)
		var er: float = o.get("ears", hs * 0.42)
		if o.has("trunk"):
			Figures.ellipsoid(st, head + Vector3(sx * (hs * 0.8 + er * 0.62), -0.05, hs * 0.28), Vector3(er * 0.78, er, 0.07), col.darkened(0.08), HEAD, 9, 5)
		else:
			Figures.prism(st, head + Vector3(sx * hs * 0.5, hs * 0.55, hs * 0.2), head + Vector3(sx * (hs * 0.5 + er * 0.5), hs * 0.55 + er, hs * 0.25), Vector2(er * 0.35, er * 0.18), Vector2(0.008, 0.008), 5, col.darkened(0.12), HEAD)
		var crown := head + Vector3(sx * hs * 0.35, hs * 0.7, 0.0)
		var bone := Color(0.76, 0.66, 0.48)
		match str(o.get("horns", "")):
			"antlers":
				var mid := crown + Vector3(sx * 0.14, 0.24, 0.06)
				var tip := mid + Vector3(sx * 0.1, 0.2, -0.04)
				Figures.prism(st, crown, mid, Vector2(0.025, 0.025), Vector2(0.018, 0.018), 4, bone, HEAD)
				Figures.prism(st, mid, tip, Vector2(0.018, 0.018), Vector2(0.006, 0.006), 4, bone, HEAD)
				Figures.prism(st, crown.lerp(mid, 0.5), crown.lerp(mid, 0.5) + Vector3(sx * 0.02, 0.07, -0.16), Vector2(0.015, 0.015), Vector2(0.005, 0.005), 4, bone, HEAD)
				Figures.prism(st, mid, mid + Vector3(sx * 0.17, 0.08, 0.05), Vector2(0.014, 0.014), Vector2(0.005, 0.005), 4, bone, HEAD)
			"palmate":
				var base := crown + Vector3(sx * 0.22, 0.12, 0.02)
				Figures.prism(st, crown, base, Vector2(0.035, 0.035), Vector2(0.03, 0.03), 4, bone, HEAD)
				Figures.ellipsoid(st, base + Vector3(sx * 0.24, 0.1, 0.02), Vector3(0.28, 0.045, 0.17), bone, HEAD, 8, 3)
				for k in 4:
					var from := base + Vector3(sx * (0.14 + k * 0.12), 0.12, -0.06 + k * 0.02)
					Figures.prism(st, from, from + Vector3(sx * 0.05, 0.17, -0.05), Vector2(0.018, 0.018), Vector2(0.005, 0.005), 4, bone, HEAD)
			"curved":
				var back := crown + Vector3(sx * 0.07, 0.16, 0.08)
				Figures.prism(st, crown, back, Vector2(0.025, 0.025), Vector2(0.017, 0.017), 5, bone.darkened(0.3), HEAD)
				Figures.prism(st, back, back + Vector3(sx * 0.05, 0.02, 0.15), Vector2(0.017, 0.017), Vector2(0.004, 0.004), 5, bone.darkened(0.3), HEAD)
			"lyre":
				var m2 := crown + Vector3(sx * 0.07, 0.2, 0.04)
				Figures.prism(st, crown, m2, Vector2(0.018, 0.018), Vector2(0.012, 0.012), 5, Color(0.2, 0.15, 0.1), HEAD)
				Figures.prism(st, m2, m2 + Vector3(-sx * 0.02, 0.16, -0.02), Vector2(0.012, 0.012), Vector2(0.003, 0.003), 5, Color(0.2, 0.15, 0.1), HEAD)
			"short":
				var out := crown + Vector3(sx * 0.2, 0.04, -0.02)
				Figures.prism(st, crown, out, Vector2(0.045, 0.045), Vector2(0.03, 0.03), 5, bone.darkened(0.45), HEAD)
				Figures.prism(st, out, out + Vector3(sx * 0.02, 0.14, -0.05), Vector2(0.03, 0.03), Vector2(0.004, 0.004), 5, bone.darkened(0.3), HEAD)
		if o.has("tusks"):
			var big: float = 1.0 if o.has("trunk") else 0.2
			var a := head + Vector3(sx * hs * 0.45, -hs * 0.7, -hs * 0.7)
			var b := a + Vector3(sx * 0.1 * big, -0.28 * big, -0.5 * big)
			Figures.prism(st, a, b, Vector2.ONE * maxf(0.018, 0.075 * big), Vector2.ONE * 0.012, 5, Color(0.93, 0.9, 0.78), HEAD)
			if o.has("trunk"):
				Figures.prism(st, b, b + Vector3(0.0, 0.14, -0.28), Vector2(0.045, 0.045), Vector2(0.008, 0.008), 5, Color(0.93, 0.9, 0.78), HEAD)
	if o.has("trunk"):
		Figures.loft(st, [[head + Vector3(0, -hs * 0.2, -hs * 0.8), hs * 0.34, hs * 0.34], [head + Vector3(0, -hs * 1.2, -hs * 1.25), hs * 0.22, hs * 0.22],
			[head + Vector3(0, -hs * 2.4, -hs * 1.15), hs * 0.15, hs * 0.15], [head + Vector3(0, -hs * 2.9, -hs * 1.45), hs * 0.09, hs * 0.09]], 7, col, HEAD)
	if o.has("mane"):
		for k in 5:
			var p := root.lerp(head, k / 4.0) + Vector3(0, hs * 0.75 + hump * 0.12, 0.05)
			Figures.ellipsoid(st, p, Vector3(w * 0.22, hs * 0.5, l * 0.14), o["mane"], HEAD, 6, 4)
	# tail
	var tail := Vector3(0, cy + t * 0.35, l * 1.04)
	if o.has("brush"):
		Figures.loft(st, [[tail, 0.04, 0.04], [tail + Vector3(0, -h * 0.16, l * 0.32), w * 0.36, w * 0.4], [tail + Vector3(0, -h * 0.42, l * 0.42), 0.02, 0.02]], 6, o.get("mane", col.darkened(0.1)))
	else:
		var end := tail + Vector3(0, -h * (0.5 if o.has("tuft") or o.has("trunk") else 0.2), l * 0.2)
		Figures.prism(st, tail, end, Vector2(0.03, 0.03) * (1.0 + hs), Vector2(0.015, 0.015), 5, col.darkened(0.12))
		if o.has("tuft"):
			Figures.ellipsoid(st, end, Vector3(0.05, 0.09, 0.05), o.get("mane", Color(0.1, 0.06, 0.04)), Vector2.ZERO, 6, 4)

