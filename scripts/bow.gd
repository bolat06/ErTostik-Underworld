extends Node3D
## Er Tostik's bow (story chapters): X looses an arrow along the aim (arrows / mouse / facing).
## The arrow flies flat and fast, stops at walls, and hurts the first foe it meets —
## it lets you soften a ranged fire imp or a shielded copper guard before closing in.
## Costs a little mana and has a short draw time so the sword stays the main weapon.

const SPEED := 19.0
const RANGE := 10.5
const DAMAGE := 13
const COST := 8.0
const DRAW := .62

var chapter: Node3D
var arrows: Array[Dictionary] = []


## The bow Er Tostik holds in his left hand: a recurved wooden arc with gold grip and tips,
## and a string that draws back (draw 0..1) before the release.
static func held_bow() -> Node3D:
	var root := Node3D.new()
	root.name = "HeldBow"
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#7a4a26")
	wood.roughness = .55
	var horn := StandardMaterial3D.new()
	horn.albedo_color = Color("#f0c463")
	horn.metallic = .7
	horn.roughness = .3
	horn.emission_enabled = true
	horn.emission = Color("#ffcf6a")
	horn.emission_energy_multiplier = .35
	var limbs := Node3D.new()
	limbs.name = "Limbs"
	root.add_child(limbs)
	var steps := 9
	var half := .46
	var prev := _bow_point(-1.0, half)
	for i in range(1, steps + 1):
		var t := -1.0 + 2.0 * i / steps
		var next := _bow_point(t, half)
		var seg := MeshInstance3D.new()
		var box := BoxMesh.new()
		var thick := lerpf(.05, .028, absf(t))
		box.size = Vector3(thick, prev.distance_to(next) + .01, thick * 1.3)
		seg.mesh = box
		seg.material_override = wood
		seg.position = (prev + next) * .5
		seg.basis = Basis(Quaternion(Vector3.UP, (next - prev).normalized()))
		limbs.add_child(seg)
		prev = next
	var grip := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = .036
	cyl.bottom_radius = .036
	cyl.height = .15
	grip.mesh = cyl
	grip.material_override = horn
	grip.position = _bow_point(0.0, half)
	limbs.add_child(grip)
	for side in [-1.0, 1.0]:
		var tip := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = .028
		ball.height = .056
		tip.mesh = ball
		tip.material_override = horn
		tip.position = _bow_point(side, half)
		limbs.add_child(tip)
	var cord := StandardMaterial3D.new()
	cord.albedo_color = Color("#f4ead2")
	cord.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 2:
		var s := MeshInstance3D.new()
		s.name = "String%d" % i
		var line := BoxMesh.new()
		line.size = Vector3(.008, 1.0, .008)
		s.mesh = line
		s.material_override = cord
		root.add_child(s)
	var nock := arrow_mesh()
	nock.name = "Nocked"
	nock.scale = Vector3.ONE * .8
	nock.get_child(nock.get_child_count() - 1).queue_free()  # no light on the held arrow
	root.add_child(nock)
	set_draw(root, 0.0)
	return root


## Bow curve in the Y/Z plane: tips at +-half on Y, the belly bowed toward -Z (the shooting side).
static func _bow_point(t: float, half: float) -> Vector3:
	var recurve := .03 * sin(t * PI) * absf(t)
	return Vector3(0, t * half, -.13 * (1.0 - t * t) + recurve * signf(t) * 0.0 + .02 * pow(absf(t), 4.0))


static func set_draw(bow: Node3D, draw: float) -> void:
	var half := .46
	var top := _bow_point(1.0, half)
	var bottom := _bow_point(-1.0, half)
	var pull := Vector3(0, 0, .02 + draw * .32)
	for i in 2:
		var s: MeshInstance3D = bow.get_node("String%d" % i)
		var a: Vector3 = top if i == 0 else bottom
		var b := pull
		s.position = (a + b) * .5
		s.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized())).scaled(Vector3(1, a.distance_to(b), 1))
	var nock: Node3D = bow.get_node("Nocked")
	nock.visible = draw > .05
	# arrow rests on the grip and its nock sits on the string
	nock.position = Vector3(0, 0, pull.z - .30)
	nock.rotation = Vector3.ZERO


static func arrow_mesh() -> Node3D:
	var root := Node3D.new()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#b88a52")
	var shaft := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(.035, .035, .78)
	shaft.mesh = box
	shaft.material_override = wood
	root.add_child(shaft)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("#e8eef2")
	steel.metallic = .8
	steel.emission_enabled = true
	steel.emission = Color("#ffd98a")
	steel.emission_energy_multiplier = .8
	var tip := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = .06
	cone.height = .16
	tip.mesh = cone
	tip.material_override = steel
	tip.rotation.x = -PI * .5
	tip.position.z = -.46
	root.add_child(tip)
	var feather := StandardMaterial3D.new()
	feather.albedo_color = Color("#d84a3a")
	for side in [-1.0, 1.0]:
		var fin := MeshInstance3D.new()
		var plate := BoxMesh.new()
		plate.size = Vector3(.12, .012, .16)
		fin.mesh = plate
		fin.material_override = feather
		fin.position = Vector3(0, 0, .34)
		fin.rotation.z = side * .7
		root.add_child(fin)
	# faint golden streak so the shot reads at the iso camera distance
	var glow := OmniLight3D.new()
	glow.light_color = Color("#ffd98a")
	glow.light_energy = .8
	glow.omni_range = 1.6
	root.add_child(glow)
	return root


func shoot(from: Vector3, direction: Vector3) -> void:
	direction.y = 0
	if direction.length_squared() < .0001:
		return
	direction = direction.normalized()
	var arrow := arrow_mesh()
	add_child(arrow)
	arrow.global_position = from + Vector3.UP * 1.05 + direction * .5
	arrow.look_at(arrow.global_position + direction, Vector3.UP)
	arrows.append({"node": arrow, "dir": direction, "left": RANGE})
	Sfx.play("bow", -1.0, randf_range(.96, 1.05))


func _physics_process(delta: float) -> void:
	for shot in arrows.duplicate():
		var node: Node3D = shot.node
		if not is_instance_valid(node):
			arrows.erase(shot)
			continue
		var step: float = SPEED * delta
		var hit := false
		# sub-steps so a fast arrow never skips past a small monster
		for _i in 3:
			node.global_position += shot.dir * step / 3.0
			var floor_at := Vector3(node.global_position.x, node.global_position.y - 1.05, node.global_position.z)
			if not chapter.walkable(floor_at, .05):
				_spark(node.global_position, false)
				hit = true
				break
			var target = _foe_at(node.global_position)
			if target:
				chapter.bow_hit(target, node.global_position)
				_spark(node.global_position, true)
				hit = true
				break
		shot.left -= step
		if hit or shot.left <= 0.0:
			arrows.erase(shot)
			node.queue_free()


func _foe_at(at: Vector3):
	for foe in chapter.foes:
		if foe.hp <= 0 or not is_instance_valid(foe.body) or not foe.body.is_visible_in_tree():
			continue
		var offset: Vector3 = foe.body.global_position - at
		if absf(offset.y + 1.05) > 1.6:
			continue
		offset.y = 0
		var reach := 1.15 if foe == chapter.get("foe") else .72
		if offset.length() < reach:
			return foe
	return null


func _spark(at: Vector3, flesh: bool) -> void:
	var burst := CPUParticles3D.new()
	burst.one_shot = true
	burst.amount = 10
	burst.lifetime = .35
	burst.explosiveness = 1.0
	burst.spread = 180.0
	burst.initial_velocity_min = 1.2
	burst.initial_velocity_max = 2.6
	burst.gravity = Vector3(0, -6, 0)
	var dot := SphereMesh.new()
	dot.radius = .03
	dot.height = .06
	burst.mesh = dot
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#ffcf6a") if flesh else Color("#c9c2b4")
	burst.material_override = mat
	add_child(burst)
	burst.global_position = at
	burst.emitting = true
	get_tree().create_timer(.6).timeout.connect(burst.queue_free)
	if not flesh:
		Sfx.play("click", -10.0, 1.4)
