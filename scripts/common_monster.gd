extends Node3D
## A common monster uses the same clock for its pose and its gameplay events.

signal contact(clip: String, time: float)
signal released(clip: String, time: float, origin: Vector3)

const PACK := "res://art/characters/common_monsters/"
const FEEDBACK := preload("res://scripts/combat_feedback.gd")
const HERO_HIT_RADIUS := .31
const TUNING := {
	"tas_zhyn": {"specials": ["Ground_Slam"], "range": 1.12, "special_range": 1.43, "damage": 8, "special_damage": 11, "rest": .82, "color": "#ffb36a"},
	"uly_ormekshi": {"specials": ["Venom_Cast", "Leap"], "range": .95, "special_range": 2.75, "damage": 7, "special_damage": 8, "rest": 1.05, "hp": 27, "color": "#b8e85c"},
	"zhez_sakshy": {"specials": ["Thrust", "Guard"], "range": 1.12, "special_range": 1.38, "damage": 10, "special_damage": 12, "rest": .76, "hp": 34, "color": "#f8a673"},
	"su_ruhy": {"specials": ["Cast"], "range": 4.30, "special_range": 2.95, "damage": 9, "special_damage": 11, "rest": 1.04, "hp": 30, "color": "#58ddee"},
	"kolenke_bori": {"specials": ["Charge"], "range": 1.28, "special_range": 2.62, "damage": 9, "special_damage": 11, "rest": 1.12, "hp": 31, "color": "#d5a2ff"},
	"ot_zhyn": {"specials": ["Cast"], "range": 4.7, "special_range": 5.15, "damage": 10, "special_damage": 14, "rest": 1.27, "hp": 31, "color": "#ff8b4a"},
}
static var specifications: Dictionary

var id: String
var spec: Dictionary
var tuning: Dictionary
var body: Node3D
var visual: Node3D
var collision: CollisionShape3D
var animation: AnimationPlayer
var skeleton: Skeleton3D
var effects: Node3D
var home: Vector3
var hero: Node3D
var hero_height: float
var advance_body: Callable
var path_clear: Callable
var receive_hit: Callable
var home_limit: float
var move_radius: float
var recovery := .5
var technique := 0
var current := ""
var elapsed := 0.0
var interrupted := 0.0
var tagged := false
var warned := false
var aim := Vector3.FORWARD
var target_at := Vector3.ZERO
var tint: Color
var warning: Node3D
var flights: Array[Dictionary] = []
var dead := false

static func shape_for(data: Dictionary) -> Shape3D:
	if data.type == "capsule":
		var capsule := CapsuleShape3D.new()
		capsule.radius = data.radius_m
		capsule.height = data.height_m
		return capsule
	var box := BoxShape3D.new()
	box.size = vector(data.size_m)
	return box

static func vector(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])

static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

func setup(monster_id: String, target: Node3D, sfx_root: Node3D, move: Callable,
		line_clear: Callable, damage: Callable, leash: float, height: float) -> void:
	if specifications.is_empty():
		var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PACK + "manifest.json"))
		for record in manifest.monsters:
			specifications[record.id] = record
	id = monster_id
	spec = specifications[id]
	tuning = TUNING[id]
	body = get_parent() as Node3D
	home = body.global_position
	hero = target
	effects = sfx_root
	advance_body = move
	path_clear = line_clear
	receive_hit = damage
	home_limit = leash
	hero_height = height
	tint = Color(tuning.color)
	visual = (load(PACK + spec.model) as PackedScene).instantiate()
	body.add_child(visual)
	animation = visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	skeleton = visual.find_child("Skeleton3D", true, false) as Skeleton3D
	animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip in spec.clips:
		animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR if spec.clips[clip].loop else Animation.LOOP_NONE
	collision = CollisionShape3D.new()
	collision.name = "CommonMonsterShape"
	var shape: Dictionary = spec.suggested_body_shape
	collision.shape = shape_for(shape)
	collision.position = vector(shape.center_m)
	body.add_child(collision)
	move_radius = float(shape.radius_m) if shape.type == "capsule" else minf(shape.size_m[0], shape.size_m[2]) * .5
	play_clip("Idle")

func tick(delta: float) -> void:
	if dead:
		return
	tick_flights(delta)
	var offset := flat(hero.global_position - body.global_position)
	var returning := flat(hero.global_position - home).length() > home_limit
	if returning and not current.is_empty():
		cancel_attack()
		recovery = .4
	if not current.is_empty():
		step_attack(delta)
		return
	if interrupted > 0:
		interrupted = maxf(0, interrupted - delta)
		animation.advance(delta)
		return
	recovery = maxf(0, recovery - delta)
	var choice := next_attack()
	var reach: float = tuning.range if choice == "Attack" else tuning.special_range
	# The ranged monsters move closer when a scheduled fan or pool needs a shorter range.
	var direct: bool = path_clear.call(body.global_position, hero.global_position)
	if not returning and offset.length() <= reach and recovery <= 0.0 and direct:
		start_attack(choice, offset)
		technique += 1
		return
	var direction := flat(home - body.global_position) if returning else offset
	if direction.length() > (.24 if returning else reach * .90) or (not returning and not direct):
		move_toward_target(direction, delta)
	else:
		face(offset)
		play_clip("Idle")
	animation.advance(delta)

func next_attack() -> String:
	var options: Array = tuning.specials
	var pick := posmod(technique, options.size() + 1)
	return "Attack" if pick == 0 else options[pick - 1]

func move_toward_target(direction: Vector3, delta: float) -> void:
	if direction.length_squared() < .001:
		play_clip("Idle")
		return
	var stride := direction.normalized() * minf(direction.length(), float(spec.suggested_move_speed_m_s) * delta)
	var start := body.global_position
	for turn in [0.0, .70, -.70, 1.18, -1.18]:
		var step := stride.rotated(Vector3.UP, turn)
		# Keep the opponent's body out of the hero's horizontal core.
		var now := flat(hero.global_position - start).length()
		var next := flat(hero.global_position - (start + step)).length()
		if next < move_radius + HERO_HIT_RADIUS and next < now:
			continue
		if advance_body.call(step, move_radius):
			face(step)
			play_clip("Move")
			return
	play_clip("Idle")

func face(direction: Vector3) -> void:
	if direction.length_squared() > .0001:
		body.rotation.y = atan2(-direction.x, -direction.z)

func play_clip(clip: String, fresh := false) -> void:
	if fresh:
		animation.stop()
	if fresh or animation.current_animation != clip:
		animation.play(clip, 0.0 if fresh else .08)
		animation.advance(0.0)

func start_attack(clip: String, direction: Vector3) -> void:
	current = clip
	elapsed = 0.0
	tagged = false
	warned = true
	aim = flat(direction).normalized() if direction.length_squared() > .0001 else -body.global_basis.z
	face(aim)
	var params: Dictionary = spec.attack_shapes.get(clip, {})
	target_at = body.global_position + direction.limit_length(float(params.get("target_range_m", direction.length())))
	var meta: Dictionary = spec.clips[clip]
	make_warning(params, meta)
	play_clip(clip, true)

func step_attack(delta: float) -> void:
	var clip := current
	var meta: Dictionary = spec.clips[clip]
	var shape: Dictionary = spec.attack_shapes.get(clip, {})
	var before := elapsed
	var after := minf(elapsed + delta, float(meta.frames) / 30.0)
	var motion: Dictionary = meta.get("scripted_motion", {})
	if not motion.is_empty():
		var band: Array = motion.frames
		var distance := float(motion.suggested_distance_m) * interval(before, after, band) * 30.0 / (float(band[1]) - float(band[0]))
		if distance > 0:
			advance_body.call(aim * distance, move_radius)
	var cue: Array = meta.get("telegraph_frames", [])
	if warned and not cue.is_empty() and after >= float(cue[1]) / 30.0 - .000001:
		warned = false
		drop_warning()
	if meta.has("release_frame"):
		var release_at := float(meta.release_frame) / 30.0
		if before + .000001 < release_at and after + .000001 >= release_at:
			animation.seek(release_at, true)
			release_effect(str(meta.event), shape, clip, release_at)
	var active: Array = meta.get("active_frames", [])
	if not active.is_empty() and before + .000001 < float(active[0]) / 30.0 \
			and after + .000001 >= float(active[0]) / 30.0:
		flash_contact(shape)
		attack_sound("strike_stone" if shape.has("radius_m") or meta.has("scripted_motion") else "slash")
	if not tagged and not active.is_empty() and after + .000001 >= float(active[0]) / 30.0 \
			and before + .000001 < float(active[1]) / 30.0:
		if attack_overlaps(shape) and path_clear.call(body.global_position, hero.global_position):
			tagged = receive_hit.call(damage_for(clip))
			if tagged:
				contact.emit(clip, maxf(before, float(active[0]) / 30.0))
	animation.seek(after, true)
	elapsed = after
	if after + .000001 >= float(meta.frames) / 30.0:
		cancel_attack()
		recovery = float(tuning.rest)

static func interval(before: float, after: float, band: Array) -> float:
	return maxf(0, minf(after, float(band[1]) / 30.0) - maxf(before, float(band[0]) / 30.0))

func damage_for(clip: String) -> int:
	return int(tuning.damage if clip == "Attack" else tuning.special_damage)

func attack_overlaps(shape: Dictionary) -> bool:
	var foot := hero.global_position
	var local := body.to_local(foot)
	if shape.has("radius_m"):
		var center := Vector3(0, 0, -float(shape.forward_offset_m))
		return flat(local - center).length() <= float(shape.radius_m) + HERO_HIT_RADIUS \
			and local.y <= float(shape.height_m) and local.y + hero_height >= 0.0
	var center := vector(shape.center_m)
	var half := vector(shape.size_m) * .5
	var difference := local - center
	var nearest := Vector2(maxf(0, absf(difference.x) - half.x), maxf(0, absf(difference.z) - half.z))
	return nearest.length_squared() <= HERO_HIT_RADIUS * HERO_HIT_RADIUS \
		and local.y <= center.y + half.y and local.y + hero_height >= center.y - half.y

func closest_to_attack(origin: Vector3) -> Vector3:
	var local := body.to_local(origin) - collision.position
	if collision.shape is CapsuleShape3D:
		var r: float = collision.shape.radius
		local = flat(local).limit_length(r)
	else:
		var half: Vector3 = collision.shape.size * .5
		local = Vector3(clampf(local.x, -half.x, half.x), 0, clampf(local.z, -half.z, half.z))
	return body.to_global(local + Vector3(collision.position.x, 0, collision.position.z))

func blocks(attacker: Vector3) -> bool:
	return current == "Guard" and elapsed >= float(spec.clips.Guard.block_frames[0]) / 30.0 \
		and elapsed < float(spec.clips.Guard.block_frames[1]) / 30.0 \
		and aim.dot(flat(attacker - body.global_position).normalized()) >= .45

func hurt() -> void:
	if dead:
		return
	cancel_attack()
	interrupted = float(spec.clips.Hurt.frames) / 30.0
	recovery = .31
	play_clip("Hurt", true)

func die() -> void:
	dead = true
	cancel_attack()
	clear_flights()
	collision.set_deferred("disabled", true)
	animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	play_clip("Death", true)

func dispose() -> void:
	cancel_attack()
	clear_flights()

func cancel_attack() -> void:
	drop_warning()
	current = ""
	elapsed = 0.0

func drop_warning() -> void:
	if is_instance_valid(warning):
		warning.hide()
		warning.queue_free()
	warning = null

func make_warning(shape: Dictionary, meta: Dictionary) -> void:
	var origin := body.global_position
	var orientation := body.global_basis
	match str(meta.get("event", "")):
		"block_pose":
			return
		"ground_aoe":
			warning = disk(float(shape.radius_m), PI)
			origin += aim * float(shape.forward_offset_m)
		"poison_pool":
			warning = disk(float(shape.pool_radius_m), PI)
			origin = target_at
		"water_fan":
			warning = disk(float(shape.range_m), deg_to_rad(float(shape.full_angle_deg)) * .5)
		"water_projectile", "fire_projectile", "heavy_fire_projectile":
			warning = stripe(Vector3(float(shape.projectile_radius_m) * 2.0, .013, float(shape.range_m)))
			origin += aim * float(shape.range_m) * .5
		_:
			if not shape.has("size_m"):
				return
			var size := vector(shape.size_m)
			var offset := vector(shape.center_m)
			var travel := float(meta.get("scripted_motion", {}).get("suggested_distance_m", 0))
			warning = stripe(Vector3(size.x, .013, size.z + travel))
			origin += orientation * Vector3(offset.x, 0, offset.z - travel * .5)
	effects.add_child(warning)
	warning.global_transform = Transform3D(orientation, Vector3(origin.x, home.y + .026, origin.z))
	warning.show()

func flash_contact(shape: Dictionary) -> void:
	var patch: Node3D
	var origin := body.global_position
	if shape.has("radius_m"):
		patch = disk(float(shape.radius_m), PI, true)
		origin += aim * float(shape.forward_offset_m)
	else:
		var size := vector(shape.size_m)
		var offset := vector(shape.center_m)
		patch = stripe(Vector3(size.x, .02, size.z))
		origin += body.global_basis * Vector3(offset.x, 0, offset.z)
	effects.add_child(patch)
	patch.global_transform = Transform3D(body.global_basis, origin + Vector3.UP * .035)
	patch.show()
	patch.create_tween().tween_interval(.14).finished.connect(patch.queue_free)

func disk(radius: float, half_angle: float, active := false) -> Node3D:
	var zone := FEEDBACK.new(radius, half_angle)
	zone.tint(tint, active)
	return zone

func stripe(size: Vector3) -> Node3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return emissive(mesh, Color(tint, .38))

func emissive(mesh: Mesh, color: Color) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	view.material_override = mat
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return view

func attack_sound(effect: String) -> void:
	var distance := hero.global_position.distance_to(body.global_position)
	if distance < 15.0:
		# map the pack's cue names onto this game's synth sounds
		var cue: String = {"strike_stone": "quake", "cast_water": "magic", "cast_fire": "boom", "cast_spirit": "shoot"}.get(effect, effect)
		Sfx.play(cue, -4.0 - distance * .9)

func release_effect(event: String, shape: Dictionary, clip: String, at: float) -> void:
	attack_sound("cast_water" if event.begins_with("water") else ("cast_fire" if event.contains("fire") else "cast_spirit"))
	var bone := skeleton.find_bone(shape.spawn_bone)
	skeleton.force_update_all_bone_transforms()
	var socket := skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
	released.emit(clip, at, socket)
	var damage := damage_for(clip)
	match event:
		"poison_pool":
			var radius: float = shape.pool_radius_m
			var pool := disk(radius, PI, true)
			effects.add_child(pool)
			pool.global_position = Vector3(target_at.x, home.y + .025, target_at.z)
			pool.show()
			flights.append({"node": pool, "kind": "pool", "left": 2.25, "radius": radius, "damage": damage, "tagged": false})
		"water_fan":
			var half_angle := deg_to_rad(float(shape.full_angle_deg)) * .5
			var fan := disk(float(shape.range_m), half_angle, true)
			effects.add_child(fan)
			fan.global_transform = Transform3D(body.global_basis, body.global_position + Vector3.UP * .032)
			fan.show()
			fan.create_tween().tween_interval(.22).finished.connect(fan.queue_free)
			var rel := hero.global_position - body.global_position
			var off := flat(rel)
			if absf(rel.y) < .78 and off.length() <= float(shape.range_m) + HERO_HIT_RADIUS \
					and (off.length() < HERO_HIT_RADIUS or aim.dot(off.normalized()) >= cos(half_angle)) \
					and path_clear.call(body.global_position, hero.global_position) and receive_hit.call(damage):
				contact.emit(clip, at)
		_:
			var radius: float = shape.projectile_radius_m
			var sphere := SphereMesh.new()
			sphere.radius = radius
			sphere.height = radius * 2.0
			var bolt := emissive(sphere, tint)
			effects.add_child(bolt)
			bolt.global_position = socket
			flights.append({"node": bolt, "kind": "bolt", "speed": 6.3 if event == "heavy_fire_projectile" else 8.0,
				"remaining": shape.range_m, "radius": radius, "aim": flat(target_at - socket).normalized(), "damage": damage})

func tick_flights(delta: float) -> void:
	for i in range(flights.size() - 1, -1, -1):
		var item := flights[i]
		var view: Node3D = item.node
		var from := view.global_position
		var foot := hero.global_position
		var remove := false
		if item.kind == "pool":
			item.left -= delta
			if not item.tagged and absf(foot.y - from.y) < .6 \
					and flat(foot - from).length() <= float(item.radius) + HERO_HIT_RADIUS:
				item.tagged = receive_hit.call(int(item.damage))
			remove = item.left <= 0
		else:
			var step := minf(float(item.remaining), float(item.speed) * delta)
			var to: Vector3 = from + item.aim * step
			item.remaining -= step
			remove = not path_clear.call(from, to)
			var line := flat(to - from)
			var progress := clampf(flat(foot - from).dot(line) / maxf(.000001, line.length_squared()), 0, 1)
			var collision_at := from.lerp(to, progress)
			var r := float(item.radius)
			if not remove and foot.y - r <= collision_at.y and foot.y + hero_height + r >= collision_at.y \
					and flat(foot - collision_at).length() <= r + HERO_HIT_RADIUS \
					and path_clear.call(from, foot) and receive_hit.call(int(item.damage)):
				remove = true
			view.global_position = to
			remove = remove or item.remaining <= .0001
		if remove:
			view.hide()
			view.queue_free()
			flights.remove_at(i)

func clear_flights() -> void:
	for flight in flights:
		if is_instance_valid(flight.node):
			flight.node.hide()
			flight.node.queue_free()
	flights.clear()

