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
	Sfx.play("shoot", -3.0, 1.25)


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
