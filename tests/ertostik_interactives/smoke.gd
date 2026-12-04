extends SceneTree

const FOLDER := "res://art/environment/ertostik/interactives/"
const DOCS := "res://docs/ertostik/"
const STATIONS := ["sandyk", "prisoner_cage", "stone_doors", "portcullis", "spike_trap", "lever", "shanyrak_portal"]
const PLAYER := "res://art/characters/player/er_tostik_combat.glb"

var _world := Node3D.new()
var _issues: Array[String] = []
var _checks := 0
var _models := 0
var _clips := 0
var _events: Dictionary = {}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.add_child(_world)
	var expectations := _collect_manifest()
	_check(expectations.size() == 18, "17 enemies and NPCs plus the hero have animation manifests")
	_scan("res://addons", expectations)
	_scan("res://art", expectations)
	_scan("res://models", expectations)
	_check(_clips >= 195, "all documented character and hero animations have been played")
	print("ASSETS: %d GLB loaded and instantiated, %d animation clips played and advanced" % [_models, _clips])
	await _test_interactives()
	print("RESULT: %d passed, %d failed" % [_checks - _issues.size(), _issues.size()])
	quit(0 if _issues.is_empty() else 1)

func _collect_manifest() -> Dictionary:
	var expected := {}
	for file in ["enemies", "npc"]:
		var data = JSON.parse_string(FileAccess.get_file_as_string(DOCS + file + ".json"))
		for entry in data:
			expected["res://art/characters/%s/%s" % [file, entry.file]] = entry.animations
	var hero = JSON.parse_string(FileAccess.get_file_as_string(DOCS + "interactive-hero-clips.json"))
	expected[PLAYER] = hero
	return expected

func _scan(folder: String, expectations: Dictionary) -> void:
	for dir in DirAccess.get_directories_at(folder):
		_scan(folder.path_join(dir), expectations)
	for file in DirAccess.get_files_at(folder):
		if file.get_extension().to_lower() != "glb":
			continue
		var resource_path := folder.path_join(file)
		var packed := load(resource_path) as PackedScene
		_check(packed != null, "%s imports as PackedScene" % resource_path)
		if not packed:
			continue
		var model := packed.instantiate()
		_check(model is Node3D, "%s instantiates as Node3D" % resource_path)
		if not model:
			continue
		_models += 1
		if expectations.has(resource_path):
			_world.add_child(model)
			_verify_clips(model, resource_path, expectations[resource_path])
			_world.remove_child(model)
		model.free()

func _verify_clips(model: Node, resource_path: String, expected: Dictionary) -> void:
	var players := model.find_children("*", "AnimationPlayer", true, false)
	_check(not players.is_empty(), "%s has an animation player" % resource_path)
	if players.is_empty():
		return
	var player: AnimationPlayer = players[0]
	for clip in expected:
		_check(player.has_animation(clip), "%s imports clip %s" % [resource_path, clip])
		if not player.has_animation(clip):
			continue
		var motion := player.get_animation(clip)
		var info: Dictionary = expected[clip]
		var name := "%s / %s" % [resource_path.get_file(), clip]
		_check(absf(motion.length - float(info.seconds)) <= 0.013, "%s length matches manifest" % name)
		_check((motion.loop_mode != Animation.LOOP_NONE) == info.loop, "%s loop matches manifest" % name)
		_check(motion.get_track_count() > 0, "%s has animation tracks" % name)
		player.stop()
		player.play(clip)
		player.advance(0.0)
		player.advance(motion.length * 0.53)
		_check(player.is_playing() and player.current_animation == clip
			and is_equal_approx(player.current_animation_position, motion.length * 0.53), "%s plays and advances in Godot" % name)
		_clips += 1

func _test_interactives() -> void:
	var props := {}
	for index in STATIONS.size():
		var file: String = STATIONS[index]
		var packed := load(FOLDER + file + ".tscn") as PackedScene
		_check(packed != null, "%s scene loads" % file)
		if not packed:
			continue
		var prop: Node3D = packed.instantiate()
		prop.position.x = index * 7.0
		_world.add_child(prop)
		props[file] = prop
		_listen(prop)
	if props.size() != STATIONS.size():
		return

	var pilot := CharacterBody3D.new()
	pilot.collision_layer = 2
	pilot.collision_mask = 1
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.22
	capsule.height = 1.63
	collider.shape = capsule
	collider.position.y = 0.815
	pilot.add_child(collider)
	pilot.position = Vector3(0, 0.25, 3.8)
	_world.add_child(pilot)
	await _frames(3)

	var chest: Node3D = props.sandyk
	_check(not chest.interact(pilot), "distant actor cannot use the chest")
	pilot.position.z = 1.35
	_check(chest.interact(pilot), "nearby actor opens the chest")
	await _frames(11)
	_check(chest.is_moving() and absf(chest.get_node("Lid").rotation.x) > 0.05, "lid shows intermediate animated pose")
	await _settle(chest)
	_check(chest.is_active() and _count(chest, "first_opened") == 1, "chest opens and emits first_opened")
	_check(_events[chest].actor == pilot, "chest signal sends the initiating actor")
	chest.interact(pilot)
	await _settle(chest)
	_check(not chest.is_active() and is_zero_approx(chest.get_node("Lid").rotation.x), "chest closes and resets its lid")
	chest.interact(pilot)
	await _settle(chest)
	_check(_count(chest, "first_opened") == 1, "reopening does not grant first-use reward again")

	var cage: Node3D = props.prisoner_cage
	var door: Node3D = props.stone_doors
	var gate: Node3D = props.portcullis
	for barrier in [cage, door, gate]:
		_check(_passage_hit(barrier) != null, "%s blocks the closed passage" % barrier.name)
		barrier.request_state(true, pilot)
		await _settle(barrier)
		_check(_passage_hit(barrier) == null, "%s collision clears an open passage" % barrier.name)
		pilot.position = barrier.position + Vector3(0, 0.25, 1.0 if barrier == cage else 0.42)
		await _frames(4)
		_check(not barrier.request_state(false, pilot), "%s refuses to close on a body" % barrier.name)
		_check(_count(barrier, "interaction_blocked") == 1, "%s reports occupied passage" % barrier.name)
		pilot.position = Vector3(0, 0.25, 5.0)
		await _frames(4)
		_check(barrier.request_state(false), "%s can close after clearing the passage" % barrier.name)
		await _frames(4)
		pilot.position = barrier.position + Vector3(0, 0.25, 1.0 if barrier == cage else 0.42)
		await _frames(8)
		await _settle(barrier)
		_check(barrier.is_active() and _count(barrier, "interaction_blocked") == 2,
			"%s reverses if an actor enters during closing" % barrier.name)
		pilot.position = Vector3(0, 0.25, 5.0)
		await _frames(4)
		barrier.request_state(false)
		await _settle(barrier)
		_check(_passage_hit(barrier) != null, "%s blocks again when closed" % barrier.name)
	_check(_count(cage, "first_opened") == 1, "cage emits the first rescue hook once")

	var lever: Node3D = props.lever
	lever.state_changed.connect(func(active: bool): gate.request_state(active))
	pilot.position = lever.position + Vector3(0, 0.25, 1.2)
	_check(lever.interact(pilot), "lever can be operated")
	await _settle(lever)
	await _settle(gate)
	_check(gate.is_active() and lever.get_node("Handle").rotation.x > 0.4, "lever animates and opens the linked gate")
	lever.interact(pilot)
	await _settle(lever)
	await _settle(gate)
	_check(not gate.is_active() and lever.get_node("Handle").rotation.x < -0.4, "lever resets linked gate")

	var spikes: Node3D = props.spike_trap
	pilot.position = spikes.position + Vector3(0, 0.25, 0)
	await _frames(5)
	_check(_count(spikes, "hazard_contact") == 0, "retracted spikes never report damage")
	spikes.request_state(true)
	await _settle(spikes)
	await _frames(30)
	_check(_count(spikes, "hazard_contact") == 1, "spikes hit an already overlapping actor once per exposure")
	pilot.position.z = 2.7
	await _frames(4)
	pilot.position.z = 0
	await _frames(5)
	_check(_count(spikes, "hazard_contact") == 2, "re-entering active spikes emits a new contact")
	spikes.request_state(false)
	await _settle(spikes)
	_check(_count(spikes, "hazard_contact") == 2 and spikes.get_node("Teeth").position.y < -0.6, "spikes retract without extra contacts")

	var portal: Node3D = props.shanyrak_portal
	pilot.position = portal.position + Vector3(0, 0.25, 1.6)
	_check(not portal.get_node("Aperture").visible and portal.interact(pilot), "inactive portal starts an activation animation")
	_check(not portal.interact(pilot), "portal refuses a travel request while still lighting")
	await _settle(portal)
	_check(not portal.interact(pilot) and portal.get_node("Aperture").visible, "lit portal requires the actor inside the aperture")
	pilot.position = portal.position + Vector3(0, 0.25, 0.45)
	await _frames(5)
	_check(_count(portal, "portal_requested") == 0, "portal overlap alone does not request travel")
	_check(portal.interact(pilot) and _count(portal, "portal_requested") == 1, "portal requests travel with the correct actor on interaction")
	portal.request_state(false)
	await _settle(portal)
	_check(not portal.get_node("Aperture").visible and is_zero_approx(portal.get_node("Glow").light_energy), "portal visually resets")

func _listen(prop: Node3D) -> void:
	_events[prop] = {"actor": null}
	prop.first_opened.connect(func(actor: Node3D): _record(prop, "first_opened", actor))
	prop.interaction_blocked.connect(func(actor: Node3D): _record(prop, "interaction_blocked", actor))
	prop.hazard_contact.connect(func(actor: Node3D): _record(prop, "hazard_contact", actor))
	prop.portal_requested.connect(func(actor: Node3D): _record(prop, "portal_requested", actor))

func _record(prop: Node3D, signal_name: String, actor: Node3D) -> void:
	_events[prop][signal_name] = _count(prop, signal_name) + 1
	_events[prop].actor = actor

func _count(prop: Node3D, signal_name: String) -> int:
	return _events[prop].get(signal_name, 0)

func _passage_hit(barrier: Node3D) -> Object:
	var origin := barrier.position + Vector3(0, 1.05, 2.7)
	var endpoint := barrier.position + Vector3(0, 1.05, -0.3)
	var ray := PhysicsRayQueryParameters3D.create(origin, endpoint, 1)
	return _world.get_world_3d().direct_space_state.intersect_ray(ray).get("collider")

func _settle(prop: Node3D) -> void:
	for i in 110:
		await physics_frame
		if not prop.is_moving():
			await _frames(3)
			return
	_check(false, "%s animation settles within 110 physics frames" % prop.name)

func _frames(count: int) -> void:
	for i in count:
		await physics_frame

func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_issues.append(message)
		push_error(message)
