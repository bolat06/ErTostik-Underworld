extends RefCounted
## Characters built from simple meshes (placeholder art until real 3D models).
## Every model faces +Z. Returns {"arm": Node3D (attack pivot), "h": height}.

static var _mats := {}

static func mat(c: Color, glow: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f" % [c.to_html(), glow]
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[key] = m
	return m

static func box(p: Node3D, pos: Vector3, size: Vector3, c: Color, glow: float = 0.0, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = mat(c, glow)
	mi.position = pos
	mi.rotation_degrees = rot
	p.add_child(mi)
	return mi

static func ball(p: Node3D, pos: Vector3, size: Vector3, c: Color, glow: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	m.radial_segments = 16
	m.rings = 8
	mi.mesh = m
	mi.material_override = mat(c, glow)
	mi.position = pos
	mi.scale = size
	p.add_child(mi)
	return mi

static func eyes(p: Node3D, y: float, z: float, dx: float, c: Color, s: Vector3 = Vector3(.08, .05, .03)) -> void:
	for sx in [-dx, dx]:
		box(p, Vector3(sx, y, z), s, c, 5.0)

static func pivot(p: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	p.add_child(n)
	return n

# ------------------------------------------------------------ playable heroes (parametric)
static func torus(p: Node3D, c: Color, radius: float, thick: float, glow: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := TorusMesh.new()
	m.inner_radius = radius - thick
	m.outer_radius = radius
	m.rings = 40
	m.ring_segments = 6
	mi.mesh = m
	mi.material_override = mat(c, glow)
	p.add_child(mi)
	return mi

static func hero(root: Node3D, lk: Dictionary) -> Dictionary:
	if lk.has("rig") and rig_ok(lk.rig.file): return rig(root, lk.rig)
	var coat: Color = lk.coat
	var cape: Color = lk.cape
	var hair: Color = lk.hair
	var skin: Color = lk.skin
	var wc: Color = lk.wcol
	var boot := coat.darkened(.55)
	for sx in [-.15, .15]: box(root, Vector3(sx, .35, 0), Vector3(.21, .7, .23), boot)
	box(root, Vector3(0, 1.0, 0), Vector3(.62, .75, .38), coat)
	box(root, Vector3(0, .7, 0), Vector3(.64, .09, .4), Color(.3, .22, .12))
	box(root, Vector3(0, 1.05, -.23), Vector3(.68, 1.05, .05), cape)
	box(root, Vector3(0, 1.36, 0), Vector3(.7, .1, .44), cape)
	box(root, Vector3(0, 1.0, .2), Vector3(.06, .6, .02), wc, 2.0)
	ball(root, Vector3(0, 1.62, 0), Vector3(.42, .44, .42), skin)
	box(root, Vector3(0, 1.8, -.03), Vector3(.47, .2, .47), hair)
	box(root, Vector3(0, 1.66, -.2), Vector3(.44, .4, .1), hair)
	box(root, Vector3(.12, 1.78, .2), Vector3(.2, .1, .06), hair, 0.0, Vector3(0, 0, -20))
	eyes(root, 1.64, .2, .09, lk.eye)
	match lk.extra:
		"hood":
			box(root, Vector3(0, 1.72, -.02), Vector3(.52, .44, .52), cape)
			box(root, Vector3(0, 1.95, -.05), Vector3(.4, .1, .4), cape)
		"horns":
			for sx in [-1, 1]: box(root, Vector3(sx * .26, 1.92, 0), Vector3(.08, .32, .08), Color(.9, .85, .75), 0.0, Vector3(0, 0, -sx * 35))
		"crown":
			for k in 5: box(root, Vector3(-.16 + k * .08, 1.95, .05), Vector3(.05, .16, .05), wc, 4.0)
		"halo":
			var hl := torus(root, Color(1, .92, .55), .26, .03, 5.0)
			hl.position = Vector3(0, 2.08, 0)
		"ears":
			for sx in [-1, 1]: box(root, Vector3(sx * .15, 1.98, 0), Vector3(.1, .22, .08), hair, 0.0, Vector3(0, 0, -sx * 15))
		"crest":
			box(root, Vector3(0, 1.92, 0), Vector3(.06, .22, .5), Color(.8, .15, .15))
		"wings":
			for sx in [-1, 1]:
				var w := box(root, Vector3(sx * .55, 1.35, -.35), Vector3(.9, .7, .04), Color(1, .75, .35, .7), 3.0, Vector3(0, sx * 25, sx * 20))
				w.name = "wing"
	box(root, Vector3(-.4, .98, 0), Vector3(.16, .58, .18), coat)
	var arm := pivot(root, Vector3(.4, 1.2, 0))
	box(arm, Vector3(0, -.22, 0), Vector3(.16, .58, .18), coat)
	match lk.weapon:
		"sword":
			box(arm, Vector3(0, -.48, .62), Vector3(.08, .06, 1.2), wc, 3.0)
			box(arm, Vector3(0, -.48, .02), Vector3(.26, .07, .09), Color(.75, .6, .25))
		"bow":
			box(root, Vector3(-.5, 1.0, .3), Vector3(.05, 1.3, .05), Color(.45, .3, .15))
			box(root, Vector3(-.5, 1.6, .2), Vector3(.05, .3, .05), Color(.45, .3, .15), 0.0, Vector3(30, 0, 0))
			box(root, Vector3(-.5, .4, .2), Vector3(.05, .3, .05), Color(.45, .3, .15), 0.0, Vector3(-30, 0, 0))
			box(root, Vector3(-.5, 1.0, .12), Vector3(.015, 1.5, .015), wc, 3.0)
			box(arm, Vector3(0, -.48, .4), Vector3(.03, .03, .8), wc, 2.0)
		"shield":
			box(arm, Vector3(0, -.48, .55), Vector3(.08, .06, 1.0), wc, 1.5)
			box(root, Vector3(-.48, 1.0, .25), Vector3(.1, .9, .7), Color(.4, .35, .3))
			box(root, Vector3(-.54, 1.0, .25), Vector3(.03, .4, .3), Color(1, .8, .4), 3.0)
		"staff":
			box(arm, Vector3(0, -.2, .15), Vector3(.07, 2.0, .07), Color(.4, .3, .2))
			ball(arm, Vector3(0, .85, .15), Vector3(.26, .26, .26), wc, 5.0)
		"orb":
			ball(arm, Vector3(0, -.3, .45), Vector3(.32, .32, .32), wc, 6.0)
			ball(root, Vector3(-.45, .75, .3), Vector3(.2, .2, .2), wc, 5.0)
		"daggers":
			box(arm, Vector3(0, -.5, .35), Vector3(.05, .04, .6), wc, 3.0)
			box(root, Vector3(-.4, .7, .3), Vector3(.05, .04, .6), wc, 3.0)
		"spear":
			box(arm, Vector3(0, -.45, .5), Vector3(.06, .06, 2.4), Color(.4, .3, .2))
			box(arm, Vector3(0, -.45, 1.8), Vector3(.1, .1, .4), wc, 4.0)
		"axe":
			box(arm, Vector3(0, -.45, .5), Vector3(.08, .08, 1.2), Color(.4, .28, .15))
			box(arm, Vector3(0, -.3, 1.0), Vector3(.06, .55, .4), wc, 1.0)
		"claws":
			for k in [-.06, 0.0, .06]:
				box(arm, Vector3(k, -.55, .25), Vector3(.03, .03, .4), wc, 4.0)
				box(root, Vector3(-.4 + k, .65, .25), Vector3(.03, .03, .4), wc, 4.0)
		"star":
			box(arm, Vector3(0, -.45, .5), Vector3(.06, .06, 1.8), Color(.9, .85, .7))
			ball(arm, Vector3(0, -.45, 1.45), Vector3(.3, .3, .3), wc, 6.0)
	return {"arm": arm, "h": 2.0}

static func kael(root: Node3D) -> Dictionary:
	return hero(root, preload("res://scripts/heroes.gd").H.kael.look)

# ------------------------------------------------------------ treasure chest
static func chest(root: Node3D, c: Color) -> Node3D:
	var wood := Color(.35, .2, .1)
	box(root, Vector3(0, .45, 0), Vector3(1.6, .9, 1.0), wood)
	for sx in [-.8, .8]: box(root, Vector3(sx, .45, 0), Vector3(.08, .94, 1.04), c, 2.5)
	box(root, Vector3(0, .9, 0), Vector3(1.64, .08, 1.04), c, 2.5)
	var lid := pivot(root, Vector3(0, .92, -.5))
	box(lid, Vector3(0, .2, .5), Vector3(1.6, .4, 1.0), wood)
	box(lid, Vector3(0, .42, .5), Vector3(1.64, .06, 1.04), c, 2.5)
	box(lid, Vector3(0, .1, 1.02), Vector3(.25, .3, .06), c, 4.0)
	return lid

# ------------------------------------------------------------ E-rank enemies
static func albra(root: Node3D) -> Dictionary:     # pale long-haired wraith
	var robe := Color(.72, .71, .67)
	var skin := Color(.84, .82, .78)
	var hair := Color(.02, .02, .03)
	box(root, Vector3(0, .8, 0), Vector3(.55, 1.3, .4), robe)
	box(root, Vector3(0, .2, 0), Vector3(.7, .4, .55), Color(.6, .6, .57))
	ball(root, Vector3(0, 1.62, 0), Vector3(.38, .44, .38), skin)
	box(root, Vector3(0, 1.25, -.2), Vector3(.52, 1.3, .12), hair)
	box(root, Vector3(0, 1.82, 0), Vector3(.44, .14, .44), hair)
	for sx in [-.15, .15]: box(root, Vector3(sx, 1.45, .17), Vector3(.08, .45, .04), hair)
	eyes(root, 1.64, .19, .08, Color(1, .12, .15))
	box(root, Vector3(-.34, .85, .1), Vector3(.1, .85, .1), skin)
	var arm := pivot(root, Vector3(.34, 1.25, 0))
	box(arm, Vector3(0, -.4, .1), Vector3(.1, .85, .1), skin)
	box(arm, Vector3(0, -.85, .2), Vector3(.14, .06, .25), Color(1, .3, .3), 2.0)
	return {"arm": arm, "h": 2.0}

static func vorgal(root: Node3D) -> Dictionary:    # shadow wolf
	var fur := Color(.1, .09, .14)
	var dark := Color(.05, .04, .07)
	box(root, Vector3(0, .62, 0), Vector3(.5, .5, 1.15), fur)
	box(root, Vector3(0, .8, .3), Vector3(.56, .58, .5), fur)
	box(root, Vector3(0, .85, .72), Vector3(.42, .4, .45), fur)
	box(root, Vector3(0, .76, 1.0), Vector3(.24, .2, .32), dark)
	for sx in [-.13, .13]: box(root, Vector3(sx, 1.1, .62), Vector3(.1, .2, .08), dark)
	for sx in [-.17, .17]:
		for sz in [-.38, .38]: box(root, Vector3(sx, .2, sz), Vector3(.13, .42, .13), dark)
	box(root, Vector3(0, .78, -.72), Vector3(.12, .12, .55), fur, 0.0, Vector3(25, 0, 0))
	for k in 3: box(root, Vector3(0, 1.0, .1 - k * .25), Vector3(.06, .2, .06), Color(.6, .3, 1), 2.0)
	eyes(root, .9, .93, .11, Color(.8, .3, 1), Vector3(.07, .05, .03))
	return {"arm": pivot(root, Vector3.ZERO), "h": 1.3}

static func lumora(root: Node3D) -> Dictionary:    # floating fire spirit
	var core := pivot(root, Vector3(0, 1.3, 0))
	ball(core, Vector3.ZERO, Vector3(.55, .6, .55), Color(1, .55, .15), 4.0)
	ball(core, Vector3.ZERO, Vector3(.9, 1.0, .9), Color(1, .4, .1, .25), 1.5)
	ball(core, Vector3(0, .45, 0), Vector3(.3, .5, .3), Color(1, .75, .3), 3.0)
	for sx in [-.1, .1]: box(core, Vector3(sx, .05, .27), Vector3(.08, .1, .03), Color(.05, .02, .0))
	return {"arm": core, "h": 2.0}

# ------------------------------------------------------------ E-rank boss: Zhalmora, the old hag
static func zhalmora(root: Node3D) -> Dictionary:
	var robe := Color(.25, .1, .32)
	var dark := Color(.1, .05, .14)
	var skin := Color(.5, .56, .45)
	var hair := Color(.78, .78, .74)
	box(root, Vector3(0, 1.0, 0), Vector3(2.4, 2.0, 1.7), dark)
	box(root, Vector3(0, 2.4, -.1), Vector3(2.0, 1.6, 1.4), robe, 0.0, Vector3(18, 0, 0))
	box(root, Vector3(0, 3.0, -.5), Vector3(1.6, 1.4, .8), robe, 0.0, Vector3(30, 0, 0))
	ball(root, Vector3(0, 3.35, .65), Vector3(1.05, 1.15, 1.05), skin)
	box(root, Vector3(0, 3.55, .25), Vector3(1.35, 1.0, 1.0), hair)
	for sx in [-.5, -.25, .25, .5]: box(root, Vector3(sx, 2.7, .75), Vector3(.14, 1.2, .1), hair)
	box(root, Vector3(0, 3.2, 1.25), Vector3(.16, .16, .5), skin, 0.0, Vector3(-25, 0, 0))
	eyes(root, 3.48, 1.15, .24, Color(1, .2, .3), Vector3(.2, .12, .05))
	box(root, Vector3(0, 2.92, 1.12), Vector3(.5, .07, .05), Color(.9, .85, .6))
	for k in 7: box(root, Vector3(-.6 + k * .2, 2.6 - absf(k - 3) * .06, .8), Vector3(.1, .18, .08), Color(.9, .88, .8))
	box(root, Vector3(-1.35, 2.0, .4), Vector3(.35, 1.8, .35), skin, 0.0, Vector3(0, 0, -10))
	for k in [-.12, 0.0, .12]: box(root, Vector3(-1.5 + k, 1.0, .6), Vector3(.06, .06, .6), Color(.8, .3, 1), 3.0)
	var arm := pivot(root, Vector3(1.35, 2.9, .2))
	box(arm, Vector3(0, -.85, .2), Vector3(.38, 1.7, .38), skin)
	for k in [-.12, 0.0, .12]: box(arm, Vector3(k, -1.75, .55), Vector3(.07, .07, .75), Color(.8, .3, 1), 3.0)
	# staff with a skull
	box(root, Vector3(-1.7, 1.8, .7), Vector3(.12, 3.6, .12), Color(.3, .2, .1))
	ball(root, Vector3(-1.7, 3.7, .7), Vector3(.45, .45, .45), Color(.9, .88, .8))
	ball(root, Vector3(-1.7, 3.7, .7), Vector3(.8, .8, .8), Color(.7, .2, 1, .3), 2.0)
	return {"arm": arm, "h": 4.6}


# ------------------------------------------------------------ parametric enemy builders (ranks D..S+)
static func _c(p: Dictionary, k: String, def: Color) -> Color:
	return p[k] if p.has(k) else def

static func humanoid(root: Node3D, p: Dictionary) -> Dictionary:
	var c1 := _c(p, "c1", Color(.3, .3, .3))
	var c2 := _c(p, "c2", Color(.5, .5, .5))
	var sk := _c(p, "sk", Color(.7, .6, .5))
	var eye := _c(p, "eye", Color(1, .2, .2))
	var g := 2.0 if p.get("glow", false) else 0.0
	var body := pivot(root, Vector3.ZERO)
	if p.get("float", false):
		box(body, Vector3(0, .55, 0), Vector3(.4, .6, .3), c2, 3.0)
		box(body, Vector3(0, .2, 0), Vector3(.2, .4, .2), c2, 4.0)
	else:
		for sx in [-.16, .16]: box(body, Vector3(sx, .38, 0), Vector3(.22, .76, .25), c1.darkened(.3))
	box(body, Vector3(0, 1.05, 0), Vector3(.66, .8, .4), c1, g)
	box(body, Vector3(0, .75, 0), Vector3(.68, .1, .42), c2, 1.0 if p.get("cracks", false) else g)
	if p.get("cracks", false):
		for k in 4: box(body, Vector3(randf_range(-.25, .25), randf_range(.8, 1.35), .21), Vector3(.06, .25, .02), c2, 4.0, Vector3(0, 0, randf_range(-40, 40)))
	if p.get("cape", false): box(body, Vector3(0, 1.0, -.24), Vector3(.72, 1.1, .05), c2)
	if p.get("skull", false):
		ball(body, Vector3(0, 1.68, 0), Vector3(.4, .44, .42), sk)
		box(body, Vector3(0, 1.52, .12), Vector3(.26, .1, .2), sk)
		for k in 3: box(body, Vector3(0, 1.0 + k * .16, .21), Vector3(.5, .05, .03), sk)
	else:
		ball(body, Vector3(0, 1.68, 0), Vector3(.44, .46, .44), sk, g)
	if p.has("hair"): box(body, Vector3(0, 1.4, -.2), Vector3(.5, 1.0, .12), p.hair)
	if p.get("horns", false):
		for sx in [-1, 1]: box(body, Vector3(sx * .24, 1.98, 0), Vector3(.09, .38, .09), Color(.85, .8, .7), 0.0, Vector3(0, 0, -sx * 30))
	if p.get("hat", false):
		box(body, Vector3(0, 1.88, 0), Vector3(.75, .05, .75), c2)
		box(body, Vector3(0, 2.15, -.05), Vector3(.32, .55, .32), c2, 0.0, Vector3(-12, 0, 0))
	if p.get("spikes", false):
		for k in 4: box(body, Vector3(-.24 + k * .16, 1.55, -.18), Vector3(.1, .4, .1), c2, 1.5, Vector3(-20, 0, 0))
	if p.get("one_eye", false): box(body, Vector3(0, 1.72, .22), Vector3(.18, .14, .04), eye, 5.0)
	else: eyes(body, 1.7, .22, .09, eye)
	box(body, Vector3(-.43, 1.0, 0), Vector3(.17, .65, .2), sk if p.get("skull", false) else c1)
	var arm := pivot(body, Vector3(.43, 1.32, 0))
	box(arm, Vector3(0, -.3, 0), Vector3(.17, .65, .2), sk if p.get("skull", false) else c1)
	if p.has("claws"):
		for k in [-.05, 0.0, .05]: box(arm, Vector3(k, -.66, .2), Vector3(.03, .03, .35), p.claws, 4.0)
	var wc := _c(p, "wcol", Color(.4, .3, .2))
	match p.get("weapon", ""):
		"club":
			box(arm, Vector3(0, -.6, .45), Vector3(.22, .22, 1.0), Color(.35, .25, .15))
			box(arm, Vector3(0, -.6, .95), Vector3(.32, .32, .3), Color(.3, .22, .12))
		"staff":
			box(arm, Vector3(0, -.3, .15), Vector3(.07, 1.9, .07), Color(.3, .2, .12))
			ball(arm, Vector3(0, .7, .15), Vector3(.25, .25, .25), wc, 5.0)
		"sword":
			box(arm, Vector3(0, -.6, .55), Vector3(.08, .06, 1.1), wc, 2.0)
	var s: float = p.get("s", 1.0)
	body.scale = Vector3.ONE * s
	return {"arm": arm, "h": 2.1 * s}

static func beast(root: Node3D, p: Dictionary) -> Dictionary:
	var c1 := _c(p, "c1", Color(.3, .3, .3))
	var c2 := _c(p, "c2", Color(.5, .5, .5))
	var eye := _c(p, "eye", Color(1, .2, .2))
	var head := pivot(root, Vector3.ZERO)
	if p.get("snake", false):
		for k in 6:
			var w := .42 - k * .05
			box(root, Vector3(sin(k * 1.1) * .25, .25, .4 - k * .38), Vector3(w, w * .8, .42), c1 if k % 2 else c2, 1.5 if k % 2 == 0 else 0.0)
		box(root, Vector3(0, .45, .85), Vector3(.42, .35, .5), c1)
		box(root, Vector3(0, .45, 1.15), Vector3(.3, .2, .25), c2, 2.0)
		eyes(root, .6, 1.05, .13, eye)
		return {"arm": head, "h": 1.0}
	if p.get("squat", false):
		ball(root, Vector3(0, .5, 0), Vector3(1.0, .75, 1.0), c1)
		ball(root, Vector3(0, .4, .2), Vector3(.8, .5, .8), c2)
		for sx in [-1, 1]:
			ball(root, Vector3(sx * .28, .9, .3), Vector3(.25, .25, .25), c1)
			box(root, Vector3(sx * .28, .93, .42), Vector3(.1, .1, .04), eye, 5.0)
			box(root, Vector3(sx * .45, .15, -.2), Vector3(.25, .25, .6), c1)
		for k in 5: ball(root, Vector3(randf_range(-.35, .35), .8, randf_range(-.3, .2)), Vector3.ONE * .12, c2, 2.0)
		return {"arm": head, "h": 1.3}
	var low: bool = p.get("low", false)
	var y := .45 if low else .62
	box(root, Vector3(0, y, 0), Vector3(.55, .45 if low else .5, 1.3 if low else 1.15), c1)
	box(root, Vector3(0, y + .15, .75), Vector3(.42, .38, .45), c1)
	box(root, Vector3(0, y + .05, 1.05), Vector3(.26, .2, .34), c1.darkened(.3))
	if not low:
		for sx in [-.13, .13]: box(root, Vector3(sx, y + .45, .65), Vector3(.1, .2, .08), c1.darkened(.3))
	for sx in [-.2, .2]:
		for sz in [-.4, .4]: box(root, Vector3(sx, y / 2 - .05, sz), Vector3(.14, y, .14), c1.darkened(.3))
	box(root, Vector3(0, y + .1, -.8), Vector3(.12, .12, .65 if low else .55), c1, 0.0, Vector3(15, 0, 0))
	if p.get("spikes", false):
		for k in 5: box(root, Vector3(0, y + .3, .45 - k * .25), Vector3(.08, .25, .12), c2, 1.0)
	eyes(root, y + .22, .98, .12, eye, Vector3(.07, .05, .03))
	return {"arm": head, "h": 1.3}

static func flyer(root: Node3D, p: Dictionary) -> Dictionary:
	var c1 := _c(p, "c1", Color(.3, .3, .3))
	var c2 := _c(p, "c2", Color(.5, .5, .5))
	var eye := _c(p, "eye", Color(1, .2, .2))
	var g := 3.0 if p.get("glow", false) else 0.0
	var core := pivot(root, Vector3(0, 1.4, 0))
	ball(core, Vector3.ZERO, Vector3(.55, .5, .8), c1, g)
	ball(core, Vector3(0, .15, .45), Vector3(.38, .36, .38), c1, g)
	if p.get("glow", false): ball(core, Vector3.ZERO, Vector3(1.0, .9, 1.2), Color(c2, .25), 1.5)
	box(core, Vector3(0, .1, .66), Vector3(.12, .1, .2), c2, 1.0)
	eyes(core, .2, .62, .09, eye)
	if p.get("wings", false):
		for sx in [-1, 1]:
			var w := box(core, Vector3(sx * .65, .05, 0), Vector3(1.0, .05, .55), c2 if not p.get("glow", false) else Color(c2, .7), g * .6)
			w.name = "wing"
	box(core, Vector3(0, -.05, -.5), Vector3(.3, .05, .4), c2, g * .5)
	return {"arm": core, "h": 2.2}

static func boss(root: Node3D, p: Dictionary) -> Dictionary:
	var q := p.duplicate()
	var info := humanoid(root, q)
	var body: Node3D = root.get_child(0)
	body.scale = Vector3.ONE * 2.3
	var c2 := _c(p, "c2", Color(.5, .5, .5))
	if p.get("crown", false):
		for k in 5: box(body, Vector3(-.16 + k * .08, 1.98, .05), Vector3(.05, .18, .05), Color(1, .8, .25), 4.0)
	if p.get("big_horns", false):
		for sx in [-1, 1]:
			box(body, Vector3(sx * .28, 2.0, 0), Vector3(.1, .5, .1), Color(.2, .1, .25), 0.0, Vector3(0, 0, -sx * 45))
			box(body, Vector3(sx * .48, 2.28, 0), Vector3(.08, .35, .08), Color(.8, .3, 1), 3.0, Vector3(0, 0, -sx * 10))
	box(body, Vector3(0, 1.38, 0), Vector3(.9, .18, .5), c2, 1.0)
	for sx in [-1, 1]: box(body, Vector3(sx * .45, 1.45, 0), Vector3(.28, .22, .5), c2)
	if p.get("aura", false):
		var a := torus(root, Color(.8, .3, 1), 2.2, .08, 4.0)
		a.position.y = .1
	return {"arm": info.arm, "h": 2.1 * 2.3}

static func dragon(root: Node3D, p: Dictionary) -> Dictionary:
	var c1 := _c(p, "c1", Color(.5, .1, .1))
	var c2 := _c(p, "c2", Color(1, .5, .1))
	var eye := _c(p, "eye", Color(1, .9, .2))
	box(root, Vector3(0, 1.6, 0), Vector3(1.8, 1.5, 3.2), c1)
	box(root, Vector3(0, 1.2, 0), Vector3(1.4, .5, 2.8), c2, 1.0)
	box(root, Vector3(0, 2.4, 1.9), Vector3(.8, .8, 1.4), c1, 0.0, Vector3(-30, 0, 0))
	var head := pivot(root, Vector3(0, 3.0, 2.6))
	box(head, Vector3(0, 0, .3), Vector3(1.0, .8, 1.3), c1)
	box(head, Vector3(0, -.3, .9), Vector3(.8, .3, .9), c1.darkened(.2))
	for sx in [-1, 1]:
		box(head, Vector3(sx * .3, .55, -.1), Vector3(.12, .6, .12), Color(.9, .85, .7), 0.0, Vector3(-40, 0, sx * -15))
		box(head, Vector3(sx * .3, .2, .8), Vector3(.14, .1, .05), eye, 6.0)
	for sx in [-1, 1]:
		for sz in [-1, 1]: box(root, Vector3(sx * .75, .55, sz * 1.0), Vector3(.45, 1.1, .45), c1.darkened(.3))
		var w := box(root, Vector3(sx * 2.1, 2.6, -.2), Vector3(3.0, .08, 2.0), Color(c1.darkened(.2), .9), 0.0, Vector3(0, 0, sx * 20))
		w.name = "wing"
	for k in 5: box(root, Vector3(0, 1.5 - k * .1, -1.9 - k * .5), Vector3(.6 - k * .09, .5 - k * .07, .55), c1)
	for k in 6: box(root, Vector3(0, 2.45, 1.2 - k * .5), Vector3(.12, .4, .2), c2, 2.0)
	return {"arm": head, "h": 4.5}

static func build_from(m: Dictionary, root: Node3D) -> Dictionary:
	if m.has("mon") and mon_ok(m.mon.file): return monster(root, m.mon)
	if m.has("rig") and rig_ok(m.rig.file): return rig(root, m.rig)
	match m.b:
		"albra": return albra(root)
		"vorgal": return vorgal(root)
		"lumora": return lumora(root)
		"zhalmora": return zhalmora(root)
		"zhez": return zhez_witch(root)
		"humanoid": return humanoid(root, m)
		"beast": return beast(root, m)
		"flyer": return flyer(root, m)
		"boss": return boss(root, m)
		"dragon": return dragon(root, m)
	return humanoid(root, m)

static func zhez_witch(root: Node3D) -> Dictionary:
	var robe := Color(.14, .24, .17)
	var skin := Color(.72, .62, .5)
	var hair := Color(.62, .62, .6)
	var copper := Color(1, .55, .18)
	box(root, Vector3(0, .8, 0), Vector3(.5, 1.3, .36), robe)
	ball(root, Vector3(0, 1.6, 0), Vector3(.36, .4, .36), skin)
	box(root, Vector3(0, 1.68, -.08), Vector3(.42, .32, .42), hair)
	box(root, Vector3(0, 1.2, -.18), Vector3(.4, .8, .08), hair)
	eyes(root, 1.62, .17, .075, Color(.7, 1, .2))
	box(root, Vector3(-.32, .9, .1), Vector3(.09, .8, .09), skin)
	for k in [-.05, 0.0, .05]: box(root, Vector3(-.32 + k, .45, .3), Vector3(.03, .03, .4), copper, 4.0)
	var arm := pivot(root, Vector3(.32, 1.25, 0))
	box(arm, Vector3(0, -.4, .1), Vector3(.09, .8, .09), skin)
	for k in [-.05, 0.0, .05]: box(arm, Vector3(k, -.82, .35), Vector3(.03, .03, .45), copper, 4.0)
	return {"arm": arm, "h": 2.0}

# ------------------------------------------------------------ rigged, animated KayKit characters (CC0, Kay Lousberg)
const RIG_DIR := "res://models/kaykit/"
const PROP_NAMES := ["1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield", "Round_Shield", "Spike_Shield", "1H_Sword", "2H_Sword",
	"1H_Axe_Offhand", "Barbarian_Round_Shield", "1H_Axe", "2H_Axe", "Mug", "Spellbook", "Spellbook_open", "1H_Wand", "2H_Staff",
	"Knife_Offhand", "1H_Crossbow", "2H_Crossbow", "Knife", "Throwable"]
const LOOPS := ["Idle", "Running_A", "Walking_A", "2H_Melee_Idle", "Spellcasting", "Lie_Idle", "Idle_Combat"]
static var _scenes := {}
static var _tinted := {}
static var _looped := {}

static func rig_ok(file: String) -> bool:
	return ResourceLoader.exists(RIG_DIR + file + ".glb")

static func _tint_mat(m: Material, tint: Color) -> Material:
	if m == null or not (m is BaseMaterial3D): return m
	var key := "%d|%s" % [m.get_instance_id(), tint.to_html()]
	if not _tinted.has(key):
		var m2: BaseMaterial3D = m.duplicate()
		m2.albedo_color = tint
		_tinted[key] = m2
	return _tinted[key]

static func rig(root: Node3D, r: Dictionary) -> Dictionary:
	var file: String = r.file
	if not _scenes.has(file): _scenes[file] = load(RIG_DIR + file + ".glb")
	var inst: Node3D = _scenes[file].instantiate()
	var s: float = r.get("s", 1.0) * .85
	inst.scale = Vector3.ONE * s
	root.add_child(inst)
	var props: Array = r.get("props", [])
	var tint: Color = r.get("tint", Color.WHITE)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		if PROP_NAMES.has(String(mi.name)): mi.visible = props.has(String(mi.name))
		if tint != Color.WHITE and mi.mesh:
			for si in mi.mesh.get_surface_count():
				mi.set_surface_override_material(si, _tint_mat(mi.mesh.surface_get_material(si), tint))
	var skels := inst.find_children("*", "Skeleton3D", true, false)
	var skel: Skeleton3D = skels[0] if skels.size() > 0 else null
	if skel:
		for p in props:
			if String(p).begins_with("Skeleton_"):
				var ba := BoneAttachment3D.new()
				ba.bone_name = "handslot.l" if String(p).contains("Shield") else "handslot.r"
				skel.add_child(ba)
				var path: String = RIG_DIR + p + ".gltf"
				if not _scenes.has(path): _scenes[path] = load(path)
				ba.add_child(_scenes[path].instantiate())
		if r.has("extra") and r.extra != "":
			var hb := BoneAttachment3D.new()
			hb.bone_name = "head"
			skel.add_child(hb)
			rig_extra(hb, r.extra, r.get("ecol", Color(1, .85, .4)))
	var aps := inst.find_children("*", "AnimationPlayer", true, false)
	var ap: AnimationPlayer = aps[0] if aps.size() > 0 else null
	if ap:
		if not _looped.has(file):
			_looped[file] = true
			for a in LOOPS:
				if ap.has_animation(a): ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		ap.play("Idle")
		ap.seek(randf() * 1.5, true)
	return {"arm": pivot(root, Vector3.ZERO), "h": 2.35 * s, "ap": ap}

static func rig_extra(p: Node3D, extra: String, c: Color) -> void:
	match extra:
		"halo":
			var hl := torus(p, Color(1, .92, .55), .38, .04, 5.0)
			hl.position = Vector3(0, 1.25, 0)
		"crown":
			for k in 5: box(p, Vector3(-.2 + k * .1, 1.0, .1), Vector3(.07, .22, .07), c, 4.0)
		"ears":
			for sx in [-1, 1]: box(p, Vector3(sx * .3, 1.05, 0), Vector3(.14, .32, .1), Color(.75, .8, .88), 0.0, Vector3(0, 0, -sx * 15))
		"horns":
			for sx in [-1, 1]: box(p, Vector3(sx * .45, 1.0, 0), Vector3(.12, .5, .12), Color(.9, .85, .75), 0.0, Vector3(0, 0, -sx * 35))
		"big_horns":
			for sx in [-1, 1]:
				box(p, Vector3(sx * .5, 1.05, 0), Vector3(.14, .7, .14), Color(.2, .1, .25), 0.0, Vector3(0, 0, -sx * 45))
				box(p, Vector3(sx * .85, 1.45, 0), Vector3(.1, .45, .1), Color(.8, .3, 1), 3.0, Vector3(0, 0, -sx * 10))
		"wings":
			for sx in [-1, 1]:
				var w := box(p, Vector3(sx * .75, -.2, -.45), Vector3(1.3, .9, .05), Color(1, .75, .35, .7), 3.0, Vector3(0, sx * 25, sx * 20))
				w.name = "wing"


# ------------------------------------------------------------ animated monsters (Quaternius, CC0)
const MON_DIR := "res://models/monsters/"
const QM := {"idle": "MonsterArmature|Idle", "run": "MonsterArmature|Walk", "atk": "MonsterArmature|Bite_Front", "death": "MonsterArmature|Death"}
const QF := {"idle": "MonsterArmature|Flying", "run": "MonsterArmature|Flying", "atk": "MonsterArmature|Bite_Front", "death": "MonsterArmature|Death"}
const QDRAGON := {"idle": "DragonArmature|Dragon_Flying", "run": "DragonArmature|Dragon_Flying", "atk": "DragonArmature|Dragon_Attack", "death": "DragonArmature|Dragon_Death"}
const QSLIME := {"idle": "Armature|Slime_Idle", "run": "Armature|Slime_Walk", "atk": "Armature|Slime_Attack", "death": "Armature|Slime_Death"}

static func mon_ok(file: String) -> bool:
	return ResourceLoader.exists(MON_DIR + file + ".fbx")

static func monster(root: Node3D, m: Dictionary) -> Dictionary:
	var file: String = m.file
	var path := MON_DIR + file + ".fbx"
	if not _scenes.has(path): _scenes[path] = load(path)
	var holder := pivot(root, Vector3.ZERO)
	var inst: Node3D = _scenes[path].instantiate()
	holder.add_child(inst)
	inst.rotation_degrees.y = m.get("rot", 0.0)
	# normalise size: measure in world space, then scale to the wanted height
	var aabb := AABB()
	var first := true
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (holder.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		aabb = b if first else aabb.merge(b)
		first = false
	var want_h: float = m.get("h", 1.5)
	var sc := want_h / maxf(aabb.size.y, .0001)
	holder.scale = Vector3.ONE * sc
	holder.position.y = -aabb.position.y * sc + (m.get("hover", 0.0) as float)
	var tint: Color = m.get("tint", Color.WHITE)
	var glow: float = m.get("glow", 0.0)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		for si in mi.mesh.get_surface_count():
			var base: Material = mi.get_active_material(si)
			var key := "mon|%d|%s|%.1f" % [base.get_instance_id() if base else 0, tint.to_html(), glow]
			if not _tinted.has(key):
				var nm: StandardMaterial3D = base.duplicate() if base is StandardMaterial3D else StandardMaterial3D.new()
				nm.albedo_color = nm.albedo_color * tint
				if glow > 0:
					nm.emission_enabled = true
					nm.emission = tint
					nm.emission_energy_multiplier = glow
				_tinted[key] = nm
			mi.set_surface_override_material(si, _tinted[key])
	var anims: Dictionary = m.get("anims", QM)
	var aps := inst.find_children("*", "AnimationPlayer", true, false)
	var ap: AnimationPlayer = aps[0] if aps.size() > 0 else null
	if ap:
		if not _looped.has(path):
			_looped[path] = true
			for k in ["idle", "run"]:
				if ap.has_animation(anims[k]): ap.get_animation(anims[k]).loop_mode = Animation.LOOP_LINEAR
		if ap.has_animation(anims.idle):
			ap.play(anims.idle)
			ap.seek(randf(), true)
	return {"arm": pivot(root, Vector3.ZERO), "h": want_h + (m.get("hover", 0.0) as float), "ap": ap, "anims": anims}

# ------------------------------------------------------------ Er Tostik dungeon kit
const KIT_DIR := "res://art/environment/ertostik/common/00_common/"
static var _kit_mesh := {}

static func kit_ok() -> bool:
	for piece in ["floor_2m", "floor_ornament_2m", "wall_block_2m", "wall_ornament_2m"]:
		if not kit_scene(piece):
			return false
	return true

static func kit_scene(name: String) -> PackedScene:
	var p := KIT_DIR + name + ".glb"
	if not _scenes.has(p): _scenes[p] = load(p) if ResourceLoader.exists(p) else null
	return _scenes[p]

## Keep all mesh components so stone, trim and ornaments survive batching.
static func kit_meshes(name: String) -> Array:
	if _kit_mesh.has(name):
		return _kit_mesh[name]
	var scene := kit_scene(name)
	var components := []
	if scene:
		var model := scene.instantiate() as Node3D
		for mesh_node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var transform := mesh_node.transform
			var parent := mesh_node.get_parent()
			while parent and parent != model:
				if parent is Node3D:
					transform = parent.transform * transform
				parent = parent.get_parent()
			components.append([mesh_node.mesh, transform])
		model.free()
	_kit_mesh[name] = components
	return components

static func kit_prop(parent: Node3D, name: String, pos: Vector3, rot_y: float, s: float) -> Node3D:
	var ps := kit_scene(name)
	if ps == null: return null
	var n: Node3D = ps.instantiate()
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * s
	parent.add_child(n)
	return n
