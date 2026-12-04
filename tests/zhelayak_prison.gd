extends SceneTree
## Chapter 3: Kok Buka fight, gate, Zhelayak rescue, speed bonus, save, exit.
## Run: godot --path . --max-fps 120 --script res://tests/zhelayak_prison.gd

var failures := 0
var main: Node
var vfx: Array[String] = []


func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	run.call_deferred()


func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func walk(ch: Node3D, point: Vector3) -> void:
	for frame in 420:
		var offset: Vector3 = point - ch.hero.position
		if offset.length() <= .1:
			ch.update_camera(1.0)
			return
		ch.step_player(1.0 / 100, offset.normalized(), true)
	expect(false, "Chapter 3 route blocked at %s toward %s" % [ch.hero.position, point])


func screenshot(name: String) -> void:
	await process_frame
	await process_frame
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test_shots"))
	var result := root.get_texture().get_image().save_png("res://test_shots/chapter3_" + name + ".png")
	expect(result == OK, "Screenshot failed: " + name)


func run() -> void:
	var game := root.get_node("Game")
	game.save_path = "user://save_test_chapter3.json"
	var legacy: Dictionary = game.defaults()
	legacy.erase("freed")
	legacy.chapter = 2
	legacy.lang = 0
	legacy.sound = false
	var save_file := FileAccess.open(game.save_path, FileAccess.WRITE)
	save_file.store_string(JSON.stringify(legacy))
	save_file.close()
	game.load_save()
	expect(game.data.freed is Array and game.data.freed.is_empty(), "Old save did not get an empty freed list")
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	main.nick_edit.text = "Prison Tester"
	main.start_solo()
	var ch: Node3D = main.zhelayak_prison
	expect(is_instance_valid(ch), "Chapter-2 save did not open Chapter 3")
	if not is_instance_valid(ch):
		quit(1)
		return
	ch.set_physics_process(false)
	ch.effects.child_entered_tree.connect(func(node: Node):
		if node.has_meta("vfx_id"):
			vfx.append(str(node.get_meta("vfx_id"))))
	expect(ch.enemy_id == "kok_buka" and ch.foe.player and ch.foe.player.has_animation("Charge"),
		"Chapter 3 did not load Kok Buka")
	expect(ch.ally_player and ch.ally_player.has_animation("Freed"), "Zhelayak model/animation missing")
	expect(not ch.cage_prop.is_active(), "Cage should start closed")
	expect(ch.speed_bonus() == 1.0, "Speed bonus active before rescue")
	expect(not ch.walkable(Vector3(0, 0, -4.0), .32), "Locked gate was traversable")
	expect(not ch.walkable(ch.CAGE, .32), "Cage was walkable")
	await create_timer(2.0).timeout
	await screenshot("entry")
	# Enter the hall and survive one telegraphed strike.
	walk(ch, Vector3(0, 0, 1.0))
	ch.step_fight(.02)
	expect(ch.encounter_started, "Entering the hall did not start the fight")
	ch.start_enemy_strike(ch.foe)
	for frame in 40:
		ch._physics_process(1.0 / 120)
	await screenshot("fight")
	# Defeat Kok Buka with heavy attacks (the same way the Chapter 2 test does).
	for attempt in 8:
		if ch.foe.hp <= 0:
			break
		ch.hp = ch.MAX_HP
		ch.foe.attack_time = -1.0
		ch.foe.recover = 9.0
		walk(ch, ch.foe.body.position + (ch.hero.position - ch.foe.body.position).normalized() * .9)
		ch.face(ch.hero, ch.foe.body.position - ch.hero.position)
		ch.begin_action("Heavy_Attack", 1.12)
		for frame in 165:
			ch.step_player(1.0 / 120, Vector3.ZERO, false)
	await create_timer(.92).timeout
	expect(ch.foe.hp <= 0 and ch.gate_open, "Kok Buka was not defeated or the gate stayed shut")
	expect(ch.walkable(Vector3(0, 0, -4.0), .32), "Opened gate was blocked")
	# Rescue.
	walk(ch, Vector3(0, 0, 0))
	walk(ch, ch.RESCUE_MARK)
	key(KEY_F)
	await create_timer(.88).timeout
	expect(ch.rescued and ch.cage_prop.is_active(), "F at the cage did not free Zhelayak")
	expect(game.data.freed.has("zhelayak"), "Freed hero not saved")
	expect(ch.speed_bonus() > 1.0, "Zhelayak speed bonus not applied")
	expect("npc_rescue" in vfx, "Rescue VFX missing")
	for frame in 120:
		ch.step_player(1.0 / 120, Vector3.ZERO, false)
	await create_timer(2.2).timeout
	await screenshot("rescued")
	# Exit.
	key(KEY_F)
	await process_frame
	expect(main.zhelayak_prison == null and is_instance_valid(main.koltausar_lake) and game.data.chapter == 3,
		"Chapter 3 exit did not save completion and open Chapter 4")
	key(KEY_ESCAPE)
	await process_frame
	game.load_save()
	expect(game.data.chapter == 3 and game.data.freed.has("zhelayak"), "Chapter 3 progress lost after reload")
	print("CHAPTER THREE: %d failures; effects = %s" % [failures, vfx])
	quit(0 if failures == 0 else 1)
