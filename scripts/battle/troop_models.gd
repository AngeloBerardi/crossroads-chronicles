class_name TroopModels
extends RefCounted
## The soldiers of the far cultures (frozen north, steppe, mountains, desert, savannah, jungle,
## islands) and the glory of every realm. One builder drives them all from a table
## (`TroopSpecs.SPECS`: helmet, armour, weapon, shield, mount, extras); the weapons, mounts and
## helmets that Figures does not have are made here, with the same soft shapes and the same markers
## (TEAM magenta, ACCENT cyan, HAIR yellow) so that the shader dyes each man.

const FUR := Color(0.44, 0.31, 0.20)
const FUR_PALE := Color(0.84, 0.82, 0.78)
const BONE := Color(0.86, 0.82, 0.68)
const BAMBOO := Color(0.74, 0.68, 0.34)
const CLAY := Color(0.62, 0.33, 0.20)
const ARM := Vector2(1, 0)
const LEG := Vector2(0, 1)

static func has(kind: String) -> bool:
	return TroopSpecs.SPECS.has(kind)

static func _col(v, fallback: Color) -> Color:
	if v is Color:
		return v
	if v is String and v == "team":
		return Figures.TEAM
	return fallback

## the model of one unit type, added to `st`
static func build(st: Sculpt, kind: String, pose: bool) -> void:
	var s: Dictionary = TroopSpecs.SPECS.get(kind, {})
	if s.is_empty():
		return
	if s.has("mount"):
		_rider(st, s, pose)
	else:
		_foot(st, s, pose)

# ---------------------------------------------------------------- men on foot

static func _foot(st: Sculpt, s: Dictionary, pose: bool) -> void:
	var armour := _col(s.get("armour"), Figures.MAIL)
	var coat := _col(s.get("coat"), Figures.TEAM)
	var heavy: bool = s.get("heavy", false)
	var tabard: bool = s.get("tabard", false)
	var extras: Array = s.get("extras", [])
	Figures.body(st, s.get("helm", "kettle"), armour, heavy, tabard, coat)
	var sleeve := coat if tabard else armour
	if "fur" in extras:
		Figures.lathe(st, Vector3(0, 1.4, 0.004), [Vector2(0.29, 0.0), Vector2(0.21, 0.07), Vector2(0.12, 0.13)], 12, FUR, Vector2.ZERO, 0.74)
	if "plume_foot" in extras:
		Figures.plume(st, Vector3(0, 1.88, 0.0), Figures.ACCENT)
	if "cloak_dark" in extras:
		Figures.cloak(st, Color(0.22, 0.2, 0.26), 1.42, 0.6)
	if "cloak_light" in extras:
		Figures.cloak(st, Color(0.9, 0.88, 0.8), 1.42, 0.7)
	if "bandolier" in extras:
		_bandolier(st)
	if "paint" in extras:
		_paint(st)
	_weapon(st, s.get("weapon", "spear"), pose, armour, sleeve)
	_shield(st, s.get("shield", "none"))
	if "quiver" in extras:
		Figures.quiver(st)
	if "skis" in extras:
		st.limb = 0
		for sx in [-0.12, 0.12]:
			Figures.prism(st, Vector3(sx, 0.03, 0.85), Vector3(sx, 0.06, -1.15), Vector2(0.05, 0.012), Vector2(0.045, 0.012), 5, Figures.WOOD.lightened(0.15))
			Figures.prism(st, Vector3(sx, 0.06, -1.15), Vector3(sx, 0.2, -1.4), Vector2(0.045, 0.012), Vector2(0.03, 0.01), 5, Figures.WOOD.lightened(0.15))
		Figures.prism(st, Vector3(0.4, 0.05, -0.3), Vector3(0.44, 1.5, -0.35), Vector2(0.014, 0.014), Vector2(0.014, 0.014), 4, Figures.WOOD)
		st.limb = 12
	if "rope" in extras:
		Figures.ellipsoid(st, Vector3(-0.22, 0.98, 0.1), Vector3(0.09, 0.05, 0.09), Color(0.75, 0.68, 0.5), Vector2.ZERO, 8, 4)
	if "net" in extras and Figures.lv() < 2:
		for k in 4:
			Figures.prism(st, Vector3(-0.34, 1.42, -0.1 + k * 0.07), Vector3(-0.42 - k * 0.02, 0.72, -0.2 + k * 0.1), Vector2(0.01, 0.01), Vector2(0.01, 0.01), 3, Color(0.72, 0.66, 0.5))
		for k in 4:
			Figures.prism(st, Vector3(-0.36 - k * 0.018, 1.28 - k * 0.15, -0.14), Vector3(-0.36 - k * 0.018, 1.2 - k * 0.15, 0.16), Vector2(0.009, 0.009), Vector2(0.009, 0.009), 3, Color(0.72, 0.66, 0.5))

static func _bandolier(st: Sculpt) -> void:
	Figures.prism(st, Vector3(-0.2, 1.42, -0.115), Vector3(0.18, 1.02, -0.15), Vector2(0.03, 0.02), Vector2(0.03, 0.02), 4, Figures.LEATHER.darkened(0.3))
	if Figures.lv() < 2:
		for k in 4:
			var p := Vector3(-0.16 + k * 0.09, 1.36 - k * 0.1, -0.15)
			Figures.box(st, p, Vector3(0.05, 0.07, 0.04), Figures.GOLD.darkened(0.2))

static func _paint(st: Sculpt) -> void:
	var white := Color(0.92, 0.92, 0.86)
	Figures.prism(st, Vector3(-0.17, 1.38, -0.147), Vector3(0.17, 1.12, -0.155), Vector2(0.016, 0.01), Vector2(0.016, 0.01), 4, white)
	Figures.prism(st, Vector3(0.17, 1.38, -0.147), Vector3(-0.17, 1.12, -0.155), Vector2(0.016, 0.01), Vector2(0.016, 0.01), 4, white)
	if Figures.lv() == 0:
		for sx in [-1.0, 1.0]:
			Figures.prism(st, Vector3(sx * 0.085, 1.66, -0.1), Vector3(sx * 0.04, 1.62, -0.112), Vector2(0.01, 0.006), Vector2(0.01, 0.006), 4, white)

static func _shield(st: Sculpt, token: String) -> void:
	match token:
		"buckler":
			Figures.rotella(st, Vector3(-0.38, 1.08, -0.18), 0.22)
		"round_big":
			Figures.rotella(st, Vector3(-0.42, 1.1, -0.18), 0.37)
		"tall":
			Figures.shield(st, Vector3(-0.44, 1.02, -0.16), 1.0, 0.56)
		"hide":
			Figures.shield(st, Vector3(-0.42, 1.08, -0.16), 0.9, 0.5, Color(0.55, 0.4, 0.26), Color(0.88, 0.82, 0.68))
		"hide_tall":
			Figures.shield(st, Vector3(-0.46, 1.0, -0.14), 1.3, 0.62, Color(0.56, 0.38, 0.24), Color(0.9, 0.86, 0.74))
		"pavise_back":
			Figures.cloth(st, [[Vector3(-0.30, 1.66, 0.21), Vector3(0, 1.68, 0.27), Vector3(0.30, 1.66, 0.21)], [Vector3(-0.30, 0.68, 0.22), Vector3(0, 0.66, 0.29), Vector3(0.30, 0.68, 0.22)]], Figures.TEAM)
			Figures.cloth(st, [[Vector3(-0.07, 1.62, 0.278), Vector3(0.07, 1.62, 0.278)], [Vector3(-0.07, 0.72, 0.298), Vector3(0.07, 0.72, 0.298)]], Figures.ACCENT)

## the weapon arm and what it holds
static func _weapon(st: Sculpt, w: String, pose: bool, armour: Color, sleeve: Color) -> void:
	match w:
		"crook":
			Figures.right_arm(st, Vector3(0.31, 1.0, -0.2), armour, sleeve)
			var at := Figures.pole(st, pose, 1.9)
			var top: Vector3 = at[0]
			var d: Vector3 = at[1]
			var side := Vector3(1, 0, 0) if pose else Vector3(0, 1, 0)
			Figures.prism(st, top, top + d * 0.1 + side * 0.1, Vector2(0.02, 0.02), Vector2(0.018, 0.018), 5, Figures.WOOD, ARM)
			Figures.prism(st, top + d * 0.1 + side * 0.1, top + d * 0.02 + side * 0.2, Vector2(0.018, 0.018), Vector2(0.012, 0.012), 5, Figures.WOOD, ARM)
			Figures.ellipsoid(st, Vector3(-0.2, 0.95, 0.12), Vector3(0.06, 0.07, 0.05), Figures.LEATHER.darkened(0.15), Vector2.ZERO, 6, 3)
		"spear_short":
			Figures.right_arm(st, Vector3(0.31, 1.02, -0.2), armour, sleeve)
			if pose:
				Figures.upright(st, 0.32, -0.23, 0.1, 2.05, 0.024)
			else:
				Figures.prism(st, Vector3(0.31, 0.95, 0.6), Vector3(0.31, 1.03, -1.2), Vector2(0.024, 0.024), Vector2(0.02, 0.02), 6, Figures.WOOD, ARM, false)
				Figures.spearhead(st, [Vector3(0.31, 1.03, -1.2), Vector3(0, 0, -1)], 0.22, 0.03)
		"spear":
			Figures.right_arm(st, Vector3(0.31, 1.0, -0.2), armour, sleeve)
			if pose:
				Figures.upright(st, 0.32, -0.23, 0.1, 2.45)
			else:
				Figures.prism(st, Vector3(0.31, 0.95, 0.9), Vector3(0.31, 1.05, -1.7), Vector2(0.022, 0.022), Vector2(0.02, 0.02), 6, Figures.WOOD, ARM, false)
				Figures.spearhead(st, [Vector3(0.31, 1.05, -1.7), Vector3(0, 0, -1)], 0.3, 0.045)
		"spear_long":
			Figures.right_arm(st, Vector3(0.31, 1.0, -0.2), armour, sleeve)
			if pose:
				Figures.upright(st, 0.32, -0.23, 0.1, 2.9, 0.024)
			else:
				Figures.prism(st, Vector3(0.31, 0.95, 1.1), Vector3(0.31, 1.07, -2.3), Vector2(0.024, 0.024), Vector2(0.02, 0.02), 6, Figures.WOOD, ARM, false)
				Figures.spearhead(st, [Vector3(0.31, 1.07, -2.3), Vector3(0, 0, -1)], 0.34, 0.05)
		"pike_short", "pike_long":
			Figures.right_arm(st, Vector3(0.26, 1.28, -0.22), armour, sleeve)
			var long := w == "pike_long"
			if pose:
				Figures.upright(st, 0.27, -0.24, 0.1, 3.9 if long else 3.2)
			else:
				var z := -3.7 if long else -3.0
				Figures.prism(st, Vector3(0.24, 1.25, 1.2), Vector3(0.24, 1.38, z), Vector2(0.022, 0.022), Vector2(0.018, 0.018), 6, Figures.WOOD, ARM, false)
				Figures.spearhead(st, [Vector3(0.24, 1.38, z), Vector3(0, 0, -1)], 0.28, 0.03)
		"halberd":
			Figures.right_arm(st, Vector3(0.3, 1.05, -0.2), armour, sleeve)
			var butt := Vector3(0.32, 0.1, -0.28) if pose else Vector3(0.3, 0.2, -0.5)
			var tip := Vector3(0.48, 2.0, -0.28) if pose else Vector3(0.3, 2.3, -0.55)
			Figures.prism(st, butt, tip, Vector2(0.024, 0.024), Vector2(0.022, 0.022), 7, Figures.WOOD, ARM, false)
			Figures.axe_head(st, [tip, (tip - butt).normalized()], 0.95)
		"axe", "axe_long":
			Figures.right_arm(st, Vector3(0.32, 1.0, -0.22), armour, sleeve)
			var long := w == "axe_long"
			var from := Vector3(0.32, 0.96, -0.2)
			var end: Vector3
			if long:
				from = Vector3(0.32, 0.5, -0.26) if pose else Vector3(0.3, 0.7, -0.1)
				end = Vector3(0.44, 2.1, -0.3) if pose else Vector3(0.3, 1.5, -1.2)
			else:
				end = Vector3(0.4, 1.72, -0.36) if pose else Vector3(0.32, 1.34, -0.72)
			var d := (end - from).normalized()
			Figures.prism(st, from, end, Vector2(0.024, 0.024), Vector2(0.032 if not long else 0.026, 0.032 if not long else 0.026), 6, Figures.WOOD.darkened(0.1), ARM)
			Figures.axe_head(st, [end + d * 0.1, d], 1.25 if long else 0.7, Figures.STEEL.darkened(0.3))
		"axe_throw":
			Figures.right_arm(st, Vector3(0.34, 1.62, -0.05), armour, sleeve)
			var a := Vector3(0.36, 1.55, 0.1) if not pose else Vector3(0.34, 1.5, -0.08)
			var b := Vector3(0.36, 1.82, -0.42) if not pose else Vector3(0.4, 2.0, -0.1)
			Figures.prism(st, a, b, Vector2(0.02, 0.02), Vector2(0.02, 0.02), 5, Figures.WOOD, ARM)
			var d := (b - a).normalized()
			Figures.axe_head(st, [b + d * 0.06, d], 0.55, Figures.STEEL.darkened(0.3))
			Figures.prism(st, Vector3(-0.3, 0.78, -0.16), Vector3(-0.3, 1.2, -0.16), Vector2(0.02, 0.02), Vector2(0.02, 0.02), 5, Figures.WOOD)
			Figures.axe_head(st, [Vector3(-0.3, 1.22, -0.16), Vector3.UP], 0.5, Figures.STEEL.darkened(0.3))
		"javelin":
			Figures.right_arm(st, Vector3(0.34, 1.62, -0.05), armour, sleeve)
			var a := Vector3(0.34, 1.55, 0.75) if not pose else Vector3(0.34, 0.55, -0.1)
			var b := Vector3(0.34, 1.75, -0.95) if not pose else Vector3(0.36, 2.35, -0.06)
			Figures.prism(st, a, b, Vector2(0.016, 0.016), Vector2(0.014, 0.014), 6, Figures.WOOD.lightened(0.12), ARM, false)
			Figures.spearhead(st, [b, (b - a).normalized()], 0.2, 0.03)
			for dx in [-0.05, 0.04]:
				Figures.prism(st, Vector3(-0.3 + dx, 0.45, -0.18), Vector3(-0.3 + dx * 2.0, 2.0, -0.2), Vector2(0.013, 0.013), Vector2(0.012, 0.012), 4, Figures.WOOD.lightened(0.12))
				Figures.spearhead(st, [Vector3(-0.3 + dx * 2.0, 2.0, -0.2), Vector3.UP], 0.14, 0.022)
		"harpoon":
			Figures.right_arm(st, Vector3(0.32, 1.2, -0.18), armour, sleeve)
			var at := Figures.pole(st, pose, 2.1, Vector3(0.32, 1.2, -0.18))
			var top: Vector3 = at[0]
			var d: Vector3 = at[1]
			var sdir := Vector3(1, 0, 0) if pose else Vector3(0, 1, 0)
			Figures.spearhead(st, at, 0.3, 0.03)
			Figures.prism(st, top + d * 0.04, top - d * 0.1 + sdir * 0.09, Vector2(0.012, 0.012), Vector2(0.004, 0.004), 4, Figures.STEEL.darkened(0.1), ARM)
			Figures.prism(st, top + d * 0.04, top - d * 0.1 - sdir * 0.09, Vector2(0.012, 0.012), Vector2(0.004, 0.004), 4, Figures.STEEL.darkened(0.1), ARM)
			Figures.ellipsoid(st, Vector3(-0.3, 1.08, -0.16), Vector3(0.1, 0.07, 0.1), Color(0.75, 0.68, 0.5), Vector2.ZERO, 8, 4)
		"sword":
			Figures.right_arm(st, Vector3(0.31, 1.0, -0.22), armour, sleeve)
			Figures.blade(st, pose, 0.82, 0.032)
		"machete":
			Figures.right_arm(st, Vector3(0.31, 1.0, -0.22), armour, sleeve)
			Figures.blade(st, pose, 0.64, 0.052, Vector3(0.31, 1.0, -0.22), Figures.WOOD)
		"scimitar":
			Figures.right_arm(st, Vector3(0.31, 1.0, -0.22), armour, sleeve)
			_scimitar(st, pose, Vector3(0.31, 1.0, -0.24), 1.0)
		"bow", "bow_long":
			Figures.right_arm(st, Vector3(0.12, 1.3, -0.15), armour, sleeve)
			if w == "bow":
				Figures.longbow(st, 0.22, 1.82)
			else:
				Figures.longbow(st, 0.06, 2.42, Figures.WOOD.lightened(0.2))
		"xbow":
			Figures.right_arm(st, Vector3(0.14, 1.22, -0.3), armour, sleeve)
			Figures.crossbow(st, 1.24)
		"xbow_heavy":
			Figures.right_arm(st, Vector3(0.14, 1.22, -0.3), armour, sleeve)
			Figures.crossbow(st, 1.22, true)
		"handgun":
			Figures.right_arm(st, Vector3(0.2, 1.14, -0.28) if not pose else Vector3(0.32, 1.1, -0.24), armour, sleeve)
			Figures.handgun(st, pose, 0.8)
		"sling":
			Figures.right_arm(st, Vector3(0.34, 1.62, -0.05), armour, sleeve)
			var h := Vector3(0.34, 1.66, -0.05)
			var end := Vector3(0.34, 1.95, -0.5) if not pose else Vector3(0.34, 1.0, -0.12)
			Figures.prism(st, h, end, Vector2(0.007, 0.007), Vector2(0.007, 0.007), 3, Figures.LEATHER.lightened(0.2), ARM, false)
			Figures.ellipsoid(st, end, Vector3(0.04, 0.025, 0.04), Figures.LEATHER, ARM, 6, 3)
			Figures.ellipsoid(st, Vector3(-0.22, 0.96, 0.1), Vector3(0.08, 0.1, 0.07), Figures.LEATHER.darkened(0.1), Vector2.ZERO, 7, 4)
		"firepot":
			Figures.right_arm(st, Vector3(0.34, 1.62, -0.05), armour, sleeve)
			_pot(st, Vector3(0.34, 1.78, -0.1), ARM)
			if Figures.lv() < 2:
				_pot(st, Vector3(-0.3, 1.14, -0.2), Vector2.ZERO)
		"blowpipe":
			Figures.right_arm(st, Vector3(0.13, 1.5, -0.2), armour, sleeve)
			var a := Vector3(0.1, 1.55, -0.12)
			var b := Vector3(0.12, 1.6, -1.0) if not pose else Vector3(0.14, 2.15, -0.5)
			Figures.prism(st, a, b, Vector2(0.016, 0.016), Vector2(0.012, 0.012), 5, BAMBOO, ARM, false)
			Figures.prism(st, Vector3(-0.2, 0.98, -0.12), Vector3(-0.14, 1.34, -0.12), Vector2(0.03, 0.03), Vector2(0.03, 0.03), 6, BAMBOO.darkened(0.2))
		"claws":
			Figures.right_arm(st, Vector3(0.31, 1.0, -0.22), armour, sleeve)
			for hand in [Vector3(0.31, 1.0, -0.24), Vector3(-0.3, 1.0, -0.2)]:
				for k in [-1, 0, 1]:
					var from: Vector3 = hand + Vector3(k * 0.03, 0.0, -0.05)
					var to: Vector3 = from + (Vector3(k * 0.02, 0.28, 0.0) if pose and hand.x > 0.0 else Vector3(k * 0.012, 0.0, -0.3))
					Figures.prism(st, from, to, Vector2(0.012, 0.006), Vector2(0.002, 0.002), 4, Figures.STEEL.lightened(0.15), ARM if hand.x > 0.0 else Vector2.ZERO, false)
		"club_obsidian":
			Figures.right_arm(st, Vector3(0.32, 1.06, -0.22), armour, sleeve)
			var head_at := Vector3(0.4, 1.78, -0.34) if pose else Vector3(0.32, 1.36, -0.66)
			Figures.prism(st, Vector3(0.32, 0.98, -0.2), head_at, Vector2(0.026, 0.026), Vector2(0.03, 0.03), 6, Figures.WOOD.darkened(0.2), ARM, false)
			Figures.ellipsoid(st, head_at, Vector3(0.06, 0.12, 0.06), Figures.WOOD.darkened(0.1), ARM, 8, 5)
			var d := (head_at - Vector3(0.32, 0.98, -0.2)).normalized()
			var cr := d.cross(Vector3.UP).normalized()
			if absf(d.y) > 0.9:
				cr = Vector3.RIGHT
			for k in 6:
				var ang := TAU * k / 6.0
				var out := cr * cos(ang) + d.cross(cr).normalized() * sin(ang)
				var base := head_at + d * (-0.04 + (k % 2) * 0.09) + out * 0.05
				Figures.prism(st, base, base + out * 0.1, Vector2(0.03, 0.012), Vector2(0.004, 0.004), 4, Color(0.08, 0.08, 0.12), ARM)

## a curved sabre held at `hand`
static func _scimitar(st: Sculpt, pose: bool, hand: Vector3, scale: float) -> void:
	var gold := Figures.GOLD
	Figures.prism(st, hand + Vector3(-0.08, 0, -0.12), hand + Vector3(0.08, 0, -0.12), Vector2(0.018, 0.018), Vector2(0.018, 0.018), 5, gold, ARM)
	var m1 := hand + (Vector3(0.05, 0.45, -0.18) if pose else Vector3(0, 0.0, -0.5)) * scale
	var m2 := m1 + (Vector3(0.12, 0.3, 0.0) if pose else Vector3(0, 0.18, -0.3)) * scale
	var steel := Figures.STEEL.lightened(0.18)
	Figures.prism(st, hand + Vector3(0, 0.02, -0.12), m1, Vector2(0.035, 0.008), Vector2(0.045, 0.008), 4, steel, ARM, false)
	Figures.prism(st, m1, m2, Vector2(0.045, 0.008), Vector2(0.004, 0.003), 4, steel, ARM, false)

## a clay pot of fire, with its wick burning
static func _pot(st: Sculpt, at: Vector3, uv: Vector2) -> void:
	Figures.ellipsoid(st, at, Vector3(0.09, 0.1, 0.09), CLAY, uv, 8, 5)
	Figures.prism(st, at + Vector3(0, 0.08, 0), at + Vector3(0, 0.15, 0), Vector2(0.03, 0.03), Vector2(0.022, 0.022), 5, CLAY.darkened(0.2), uv)
	if Figures.lv() < 2:
		Figures.ellipsoid(st, at + Vector3(0, 0.19, 0), Vector3(0.03, 0.05, 0.03), Color(1.0, 0.55, 0.2), uv, 5, 3)

# ---------------------------------------------------------------- riders

static func _rider(st: Sculpt, s: Dictionary, pose: bool) -> void:
	var armour := _col(s.get("armour"), Figures.MAIL)
	var coat := _col(s.get("coat"), Figures.TEAM)
	var heavy: bool = s.get("heavy", false)
	var extras: Array = s.get("extras", [])
	var lift := Vector3.ZERO
	st.mounted = true
	st.limb = 7
	match s["mount"]:
		"horse":
			var h: Dictionary = s.get("horse", {})
			var o := {}
			if h.get("plate", false):
				o["plate"] = true
			if h.has("cloth"):
				o["cloth_col"] = h["cloth"]
			Figures.horse(st, Figures.herd(float(h.get("coat", 0.0))), bool(h.get("barded", false)), o)
		"camel":
			_camel(st, bool(s.get("barded", false)), coat)
			lift = Vector3(0, 0.36, 0.0)
		"elephant":
			_elephant(st, s)
			lift = Vector3(0, 1.0, -0.42) if not s.get("tower", false) else Vector3(0, 1.22, 0.0)
		"buffalo":
			_buffalo(st)
			lift = Vector3(0, 0.1, 0.0)
	st.shift = lift
	Figures.rider(st, s.get("helm", "sallet"), coat, heavy)
	Figures.rider_arm(st, coat, armour)
	if s.get("tower", false):
		_howdah(st)
	_rider_weapon(st, s.get("weapon", "lance"), pose)
	var shield: String = s.get("shield", "none")
	if shield == "buckler":
		Figures.rotella(st, Vector3(-0.42, 1.9, -0.06), 0.24)
	elif shield == "tall":
		Figures.shield(st, Vector3(-0.42, 1.93, -0.08), 0.8, 0.5)
	if "plume_rider" in extras:
		Figures.plume(st, Vector3(0, 2.68, 0.02), Figures.ACCENT)
	if "quiver_rider" in extras:
		Figures.quiver_at(st, Vector3(0.28, 1.35, 0.4))
	if "cloak_light" in extras:
		Figures.cloak(st, Color(0.9, 0.88, 0.8), 2.14, 1.42, 0.03, 0.4)
	st.shift = Vector3.ZERO

static func _rider_weapon(st: Sculpt, w: String, pose: bool) -> void:
	match w:
		"lance":
			if pose:
				Figures.upright(st, 0.34, -0.22, 1.1, 3.8, 0.032)
			else:
				Figures.prism(st, Vector3(0.33, 1.92, 0.7), Vector3(0.33, 2.0, -2.9), Vector2(0.04, 0.04), Vector2(0.025, 0.025), 7, Figures.WOOD.lightened(0.1), ARM, false)
				Figures.spearhead(st, [Vector3(0.33, 2.0, -2.9), Vector3(0, 0, -1)], 0.2, 0.03)
				Figures.cloth(st, [[Vector3(0.33, 2.0, -2.6), Vector3(0.33, 2.2, -2.3)], [Vector3(0.33, 1.99, -2.45), Vector3(0.33, 2.1, -2.2)]], Figures.TEAM, ARM, Vector3.RIGHT)
			Figures.lathe(st, Vector3(0.33, 1.92, -0.32), [Vector2(0.0, -0.1), Vector2(0.12, 0.0), Vector2(0.045, 0.1)], 8, Figures.STEEL, ARM)
		"spear_rider":
			if pose:
				Figures.upright(st, 0.34, -0.22, 1.1, 3.3)
			else:
				Figures.prism(st, Vector3(0.33, 1.95, 0.6), Vector3(0.33, 2.05, -2.0), Vector2(0.022, 0.022), Vector2(0.02, 0.02), 6, Figures.WOOD, ARM, false)
				Figures.spearhead(st, [Vector3(0.33, 2.05, -2.0), Vector3(0, 0, -1)], 0.26, 0.04)
		"bow_rider":
			# a short bow held out to the left, the string drawn by the weapon arm
			var grip := Vector3(-0.32, 1.86, -0.34)
			for e in [2.3, 1.42]:
				var mid := Vector3(-0.32, lerpf(1.86, e, 0.55), -0.42)
				Figures.prism(st, grip, mid, Vector2(0.024, 0.024), Vector2(0.018, 0.018), 5, Figures.WOOD.lightened(0.1), Vector2.ZERO, false)
				Figures.prism(st, mid, Vector3(-0.32, e, -0.22), Vector2(0.018, 0.018), Vector2(0.008, 0.008), 5, Figures.WOOD.lightened(0.1), Vector2.ZERO, false)
			Figures.prism(st, Vector3(-0.32, 2.3, -0.22), Vector3(-0.32, 1.42, -0.22), Vector2(0.004, 0.004), Vector2(0.004, 0.004), 3, Color(0.9, 0.88, 0.8), Vector2.ZERO, false)
			if not pose:
				Figures.prism(st, Vector3(0.1, 1.9, -0.2), Vector3(-0.32, 1.86, -0.95), Vector2(0.008, 0.008), Vector2(0.008, 0.008), 3, Figures.WOOD, ARM, false)
		"scimitar_rider":
			_scimitar(st, pose, Vector3(0.32, 1.92, -0.22), 1.1)

# ---------------------------------------------------------------- mounts

static func _camel(st: Sculpt, barded: bool, coat: Color) -> void:
	st.limb = 7
	Beasts.quad_into(st, {"h": 1.7, "l": 0.8, "w": 0.32, "t": 0.38, "col": Color(0.74, 0.56, 0.32), "neck": 0.66, "up": 0.62, "head": 0.14, "leg": 0.08, "humps": 2})
	# a saddle cloth between the humps, and a long cloth for the armoured ones
	var cy := 1.7 - 0.38 * 0.55
	Figures.loft(st, [[Vector3(0, cy + 0.34, -0.2), 0.36, 0.22], [Vector3(0, cy + 0.38, 0.0), 0.37, 0.24], [Vector3(0, cy + 0.34, 0.2), 0.36, 0.22]], 8, coat)
	if barded:
		for sx in [-1.0, 1.0]:
			var x: float = sx * 0.35
			Figures.cloth(st, [[Vector3(x, cy + 0.15, -0.55), Vector3(x, cy + 0.15, 0.7)], [Vector3(x * 1.1, cy - 0.5, -0.55), Vector3(x * 1.1, cy - 0.5, 0.7)]], coat, Vector2.ZERO, Vector3(sx, 0, 0))
			Figures.cloth(st, [[Vector3(x * 1.1, cy - 0.5, -0.55), Vector3(x * 1.1, cy - 0.5, 0.7)], [Vector3(x * 1.12, cy - 0.66, -0.55), Vector3(x * 1.12, cy - 0.66, 0.7)]], Figures.ACCENT, Vector2.ZERO, Vector3(sx, 0, 0))

static func _elephant(st: Sculpt, s: Dictionary) -> void:
	st.limb = 7
	Beasts.quad_into(st, {"h": 2.25, "l": 1.2, "w": 0.7, "t": 0.78, "col": Color(0.46, 0.42, 0.4), "neck": 0.28, "up": 0.28, "head": 0.52, "leg": 0.24, "trunk": true, "tusks": true, "ears": 0.55})
	var cy := 2.25 - 0.78 * 0.55
	# rings of iron on the tusks
	for sx in [-1.0, 1.0]:
		var a := Vector3(sx * 0.234, cy + 0.234 + 0.28 - 0.52 * 0.7, -1.2 - 0.28 - 0.52 * 0.7)
		Figures.lathe(st, a + Vector3(sx * 0.03, -0.08, -0.12), [Vector2(0.06, 0.0), Vector2(0.065, 0.05)], 8, Figures.STEEL.darkened(0.3), Vector2.ZERO)
	var cloth_col := Figures.TEAM
	var armoured: bool = s.get("armoured", false)
	for sx in [-1.0, 1.0]:
		var x: float = sx * 0.74
		Figures.cloth(st, [[Vector3(x, cy + 0.45, -0.85), Vector3(x, cy + 0.45, 1.0)], [Vector3(x * 1.08, cy - 0.45, -0.85), Vector3(x * 1.08, cy - 0.45, 1.0)]], cloth_col, Vector2.ZERO, Vector3(sx, 0, 0))
		Figures.cloth(st, [[Vector3(x * 1.08, cy - 0.45, -0.85), Vector3(x * 1.08, cy - 0.45, 1.0)], [Vector3(x * 1.1, cy - 0.65, -0.85), Vector3(x * 1.1, cy - 0.65, 1.0)]], Figures.ACCENT, Vector2.ZERO, Vector3(sx, 0, 0))
	Figures.loft(st, [[Vector3(0, cy + 0.68, -0.8), 0.6, 0.18], [Vector3(0, cy + 0.74, 0.1), 0.64, 0.26], [Vector3(0, cy + 0.68, 0.9), 0.6, 0.2]], 8, cloth_col)
	if armoured:
		# plates on the forehead and the trunk root
		var head := Vector3(0, cy + 0.78 * 0.3 + 0.28, -1.2 - 0.28)
		Figures.ellipsoid(st, head + Vector3(0, 0.18, -0.2), Vector3(0.33, 0.3, 0.22), Figures.STEEL.darkened(0.12), Vector2(0.5, 0), 8, 5)
		for k in 3:
			Figures.ellipsoid(st, Vector3(0, cy + 0.9, -0.5 + k * 0.5), Vector3(0.5, 0.06, 0.2), Figures.STEEL.darkened(0.2), Vector2.ZERO, 7, 3)

## the wooden turret of the living towers, over the armoured elephant's back
static func _howdah(st: Sculpt) -> void:
	var y := 1.2
	Figures.box(st, Vector3(0, y + 0.06, 0.02), Vector3(1.0, 0.1, 1.5), Figures.WOOD.darkened(0.1))
	for sx in [-1.0, 1.0]:
		Figures.cloth(st, [[Vector3(sx * 0.5, y + 0.1, -0.74), Vector3(sx * 0.5, y + 0.1, 0.78)], [Vector3(sx * 0.5, y + 0.62, -0.74), Vector3(sx * 0.5, y + 0.62, 0.78)]], Figures.TEAM, Vector2.ZERO, Vector3(sx, 0, 0))
	for sz in [-1.0, 1.0]:
		Figures.cloth(st, [[Vector3(-0.5, y + 0.1, sz * 0.76 + 0.02), Vector3(0.5, y + 0.1, sz * 0.76 + 0.02)], [Vector3(-0.5, y + 0.55, sz * 0.76 + 0.02), Vector3(0.5, y + 0.55, sz * 0.76 + 0.02)]], Figures.ACCENT, Vector2.ZERO, Vector3(0, 0, sz))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Figures.prism(st, Vector3(sx * 0.5, y + 0.05, sz * 0.74 + 0.02), Vector3(sx * 0.5, y + 0.72, sz * 0.74 + 0.02), Vector2(0.03, 0.03), Vector2(0.026, 0.026), 5, Figures.WOOD.darkened(0.15))

static func _buffalo(st: Sculpt) -> void:
	st.limb = 7
	var l := 0.9
	var t := 0.5
	var cy := 1.42 - t * 0.55
	Beasts.quad_into(st, {"h": 1.42, "l": l, "w": 0.38, "t": t, "col": Color(0.24, 0.2, 0.17), "neck": 0.22, "up": -0.1, "head": 0.26, "leg": 0.1, "hump": 0.2})
	var head := Vector3(0, cy + t * 0.3 - 0.1, -l - 0.22)
	for sx in [-1.0, 1.0]:
		Figures.loft(st, [[head + Vector3(sx * 0.2, 0.2, 0.1), 0.05, 0.05], [head + Vector3(sx * 0.44, 0.22, 0.0), 0.04, 0.04], [head + Vector3(sx * 0.6, 0.38, -0.08), 0.03, 0.03],
			[head + Vector3(sx * 0.56, 0.56, -0.18), 0.012, 0.012]], 6, Color(0.82, 0.78, 0.62), Vector2(0.5, 0))
	Figures.loft(st, [[Vector3(0, cy + 0.34, -0.15), 0.4, 0.24], [Vector3(0, cy + 0.38, 0.12), 0.42, 0.26]], 8, Figures.TEAM)

# ---------------------------------------------------------------- headgear

## the helmets and hats of the far cultures (Figures.helmet sends here what it does not know)
static func helmet(st: Sculpt, kind: String, c: Vector3) -> void:
	match kind:
		"fur":
			Figures.lathe(st, c, [Vector2(0.15, 0.0), Vector2(0.162, 0.045), Vector2(0.145, 0.105), Vector2(0.085, 0.155), Vector2(0.0, 0.165)], 12, FUR)
			Figures.lathe(st, c, [Vector2(0.165, -0.005), Vector2(0.165, 0.045)], 12, FUR.lightened(0.15))
			for sx in [-1.0, 1.0]:
				Figures.ellipsoid(st, c + Vector3(sx * 0.14, -0.06, 0.03), Vector3(0.04, 0.08, 0.06), FUR.darkened(0.1), Vector2.ZERO, 6, 4)
		"coif":
			Figures.lathe(st, c + Vector3(0, -0.01, 0.01), [Vector2(0.124, -0.1), Vector2(0.142, 0.02), Vector2(0.13, 0.095), Vector2(0.07, 0.15), Vector2(0.0, 0.158)], 14, Figures.MAIL.darkened(0.04), Vector2.ZERO, 1.05, -PI * 0.5 + 0.62, TAU - 1.24)
		"horned":
			Figures.lathe(st, c, [Vector2(0.134, 0.0), Vector2(0.138, 0.05), Vector2(0.114, 0.115), Vector2(0.06, 0.155), Vector2(0.0, 0.165)], 14, Figures.STEEL)
			Figures.lathe(st, c, [Vector2(0.14, 0.012), Vector2(0.14, 0.036)], 14, Figures.GOLD.darkened(0.2))
			Figures.prism(st, c + Vector3(0, 0.1, -0.13), c + Vector3(0, -0.04, -0.128), Vector2(0.012, 0.008), Vector2(0.012, 0.006), 4, Figures.STEEL.darkened(0.1))
			for sx in [-1.0, 1.0]:
				Figures.loft(st, [[c + Vector3(sx * 0.13, 0.08, 0.0), 0.024, 0.024], [c + Vector3(sx * 0.21, 0.12, 0.0), 0.022, 0.022], [c + Vector3(sx * 0.27, 0.22, 0.0), 0.014, 0.014],
					[c + Vector3(sx * 0.26, 0.31, 0.0), 0.004, 0.004]], 6, BONE)
		"bear":
			var fur := Color(0.28, 0.19, 0.13)
			Figures.lathe(st, c + Vector3(0, -0.02, 0.01), [Vector2(0.15, -0.05), Vector2(0.17, 0.04), Vector2(0.15, 0.115), Vector2(0.085, 0.17), Vector2(0.0, 0.18)], 12, fur, Vector2.ZERO, 1.08)
			Figures.ellipsoid(st, c + Vector3(0, 0.1, -0.16), Vector3(0.07, 0.05, 0.1), fur.lightened(0.05), Vector2.ZERO, 7, 4)
			Figures.ellipsoid(st, c + Vector3(0, 0.1, -0.25), Vector3(0.03, 0.025, 0.02), Color(0.06, 0.05, 0.05), Vector2.ZERO, 5, 3)
			for sx in [-1.0, 1.0]:
				Figures.ellipsoid(st, c + Vector3(sx * 0.11, 0.18, 0.02), Vector3(0.045, 0.045, 0.03), fur.darkened(0.1), Vector2.ZERO, 6, 4)
			Figures.cloak(st, fur, 1.44, 0.8, 0.0, 0.3)
		"wolf":
			var fur := Color(0.5, 0.5, 0.52)
			Figures.lathe(st, c + Vector3(0, -0.02, 0.01), [Vector2(0.15, -0.05), Vector2(0.165, 0.04), Vector2(0.145, 0.115), Vector2(0.08, 0.165), Vector2(0.0, 0.172)], 12, fur, Vector2.ZERO, 1.08)
			Figures.prism(st, c + Vector3(0, 0.13, -0.1), c + Vector3(0, 0.08, -0.27), Vector2(0.05, 0.04), Vector2(0.025, 0.02), 6, fur.lightened(0.06))
			for sx in [-1.0, 1.0]:
				Figures.prism(st, c + Vector3(sx * 0.1, 0.15, 0.03), c + Vector3(sx * 0.12, 0.3, 0.05), Vector2(0.04, 0.02), Vector2(0.004, 0.004), 4, fur.darkened(0.15))
		"conical":
			Figures.lathe(st, c, [Vector2(0.14, 0.0), Vector2(0.132, 0.08), Vector2(0.095, 0.18), Vector2(0.04, 0.27), Vector2(0.0, 0.31)], 12, Figures.STEEL.darkened(0.12))
			Figures.lathe(st, c, [Vector2(0.15, -0.012), Vector2(0.15, 0.048)], 12, FUR)
			Figures.prism(st, c + Vector3(0, 0.3, 0), c + Vector3(0, 0.37, 0), Vector2(0.012, 0.012), Vector2(0.003, 0.003), 4, Figures.GOLD)
		"felt":
			Figures.lathe(st, c, [Vector2(0.13, 0.0), Vector2(0.142, 0.05), Vector2(0.118, 0.115), Vector2(0.07, 0.15), Vector2(0.0, 0.152)], 12, Color(0.52, 0.5, 0.44))
			Figures.lathe(st, c, [Vector2(0.15, -0.005), Vector2(0.14, 0.03)], 12, Color(0.52, 0.5, 0.44).darkened(0.15))
		"turban":
			_turban(st, c)
		"veil":
			_turban(st, c)
			Figures.lathe(st, c + Vector3(0, -0.01, 0.0), [Vector2(0.15, -0.115), Vector2(0.152, -0.03)], 10, Color(0.9, 0.87, 0.78), Vector2.ZERO, 1.0, -PI * 0.5 - 1.25, 2.5)
		"headband":
			Figures.lathe(st, c, [Vector2(0.136, 0.05), Vector2(0.136, 0.085)], 12, Figures.ACCENT)
		"feather":
			Figures.lathe(st, c, [Vector2(0.136, 0.05), Vector2(0.136, 0.085)], 12, Figures.ACCENT)
			Figures.loft(st, [[c + Vector3(0.1, 0.08, 0.04), 0.012, 0.02], [c + Vector3(0.14, 0.2, 0.06), 0.02, 0.03], [c + Vector3(0.16, 0.32, 0.08), 0.004, 0.006]], 5, Color(0.78, 0.16, 0.1))
		"mane":
			var mane := Color(0.46, 0.25, 0.1)
			Figures.lathe(st, c + Vector3(0, -0.02, 0.02), [Vector2(0.19, -0.09), Vector2(0.23, 0.0), Vector2(0.2, 0.11), Vector2(0.12, 0.18), Vector2(0.0, 0.2)], 12, mane, Vector2.ZERO, 1.05, -PI * 0.5 + 0.8, TAU - 1.6)
			Figures.lathe(st, c + Vector3(0, -0.02, 0.02), [Vector2(0.13, 0.09), Vector2(0.1, 0.17), Vector2(0.0, 0.19)], 10, mane.darkened(0.1))
		"leaf":
			var green := Color(0.28, 0.46, 0.2)
			Figures.lathe(st, c, [Vector2(0.138, 0.04), Vector2(0.14, 0.09), Vector2(0.09, 0.14), Vector2(0.0, 0.15)], 10, green)
			for k in 7:
				var a := TAU * k / 7.0
				Figures.prism(st, c + Vector3(cos(a) * 0.12, 0.1, sin(a) * 0.12), c + Vector3(cos(a) * 0.19, 0.2, sin(a) * 0.19), Vector2(0.03, 0.005), Vector2(0.004, 0.003), 4, green.lightened(0.1 * (k % 2)))
		"panther":
			var fur := Color(0.12, 0.12, 0.14)
			Figures.lathe(st, c + Vector3(0, -0.01, 0.01), [Vector2(0.14, -0.04), Vector2(0.155, 0.04), Vector2(0.14, 0.11), Vector2(0.08, 0.16), Vector2(0.0, 0.17)], 12, fur, Vector2.ZERO, 1.06)
			Figures.prism(st, c + Vector3(0, 0.12, -0.1), c + Vector3(0, 0.07, -0.25), Vector2(0.05, 0.04), Vector2(0.03, 0.025), 6, fur.lightened(0.05))
			for sx in [-1.0, 1.0]:
				Figures.ellipsoid(st, c + Vector3(sx * 0.1, 0.17, 0.0), Vector3(0.035, 0.04, 0.025), fur, Vector2.ZERO, 5, 3)
				Figures.ellipsoid(st, c + Vector3(sx * 0.055, 0.1, -0.22), Vector3(0.012, 0.008, 0.006), Color(0.9, 0.8, 0.2), Vector2.ZERO, 4, 3)
		"jade":
			var jade := Color(0.2, 0.62, 0.5)
			Figures.lathe(st, c, [Vector2(0.136, 0.0), Vector2(0.14, 0.06), Vector2(0.12, 0.12), Vector2(0.07, 0.16), Vector2(0.0, 0.17)], 12, jade.darkened(0.2))
			Figures.box(st, c + Vector3(0, -0.03, -0.12), Vector3(0.2, 0.22, 0.04), jade)
			for sx in [-1.0, 1.0]:
				Figures.box(st, c + Vector3(sx * 0.045, 0.0, -0.142), Vector3(0.05, 0.02, 0.01), Figures.SLIT)
			Figures.box(st, c + Vector3(0, -0.07, -0.142), Vector3(0.06, 0.03, 0.01), Figures.SLIT)
			Figures.loft(st, [[c + Vector3(0, 0.12, 0.0), 0.05, 0.05], [c + Vector3(0, 0.3, 0.05), 0.09, 0.06], [c + Vector3(0, 0.4, 0.14), 0.07, 0.05], [c + Vector3(0, 0.3, 0.25), 0.02, 0.02]], 7, Figures.ACCENT)
		"shell":
			var shell := Color(0.92, 0.85, 0.8)
			Figures.lathe(st, c, [Vector2(0.138, 0.02), Vector2(0.142, 0.07), Vector2(0.11, 0.13), Vector2(0.0, 0.15)], 12, shell)
			for k in 5:
				var a := -PI * 0.5 + (k - 2) * 0.32
				Figures.prism(st, c + Vector3(cos(a) * 0.05, 0.15, sin(a) * 0.05), c + Vector3(cos(a) * 0.14, 0.04, sin(a) * 0.14), Vector2(0.012, 0.012), Vector2(0.01, 0.01), 4, shell.darkened(0.2))
		"tricorn":
			var felt := Color(0.16, 0.13, 0.13)
			Figures.lathe(st, c, [Vector2(0.222, -0.01), Vector2(0.21, 0.02), Vector2(0.132, 0.034), Vector2(0.122, 0.1), Vector2(0.07, 0.124), Vector2(0.0, 0.124)], 14, felt)
			for k in 3:
				var a := -PI * 0.5 + TAU * k / 3.0
				Figures.ellipsoid(st, c + Vector3(cos(a) * 0.2, 0.03, sin(a) * 0.2), Vector3(0.075, 0.03, 0.075), felt.lightened(0.03), Vector2.ZERO, 6, 3)
			Figures.lathe(st, c, [Vector2(0.128, 0.034), Vector2(0.124, 0.06)], 14, Figures.ACCENT)
			Figures.plume(st, c + Vector3(0.1, 0.05, -0.02), Color(0.9, 0.88, 0.8))
		"crest":
			Figures.lathe(st, c, [Vector2(0.136, 0.0), Vector2(0.138, 0.06), Vector2(0.112, 0.13), Vector2(0.06, 0.17), Vector2(0.0, 0.18)], 14, Figures.GOLD.darkened(0.15))
			Figures.lathe(st, c + Vector3(0, -0.005, 0), [Vector2(0.118, -0.12), Vector2(0.134, -0.05), Vector2(0.138, 0.016)], 12, Figures.GOLD.darkened(0.2), Vector2.ZERO, 1.0, -PI * 0.5 + 0.52, TAU - 1.04)
			Figures.prism(st, c + Vector3(0, 0.15, -0.05), c + Vector3(0, 0.22, 0.06), Vector2(0.02, 0.02), Vector2(0.03, 0.03), 5, Figures.GOLD)
			Figures.loft(st, [[c + Vector3(0, 0.2, 0.0), 0.012, 0.03], [c + Vector3(0, 0.3, 0.06), 0.014, 0.06], [c + Vector3(0, 0.26, 0.2), 0.012, 0.07], [c + Vector3(0, 0.1, 0.3), 0.006, 0.03]], 6, Figures.ACCENT)
		_:
			pass

static func _turban(st: Sculpt, c: Vector3) -> void:
	var cream := Color(0.9, 0.87, 0.78)
	Figures.lathe(st, c, [Vector2(0.14, -0.005), Vector2(0.172, 0.05), Vector2(0.162, 0.125), Vector2(0.1, 0.18), Vector2(0.0, 0.2)], 12, cream)
	Figures.lathe(st, c, [Vector2(0.176, 0.045), Vector2(0.176, 0.082)], 12, Figures.ACCENT)
