extends SceneTree
## Chapter 5: spike traps, hidden Kuldirgish from the Incubator, rune puzzle (decoding/algorithm), Sakkulak rescue + danger alert.
## Run: godot --path . --max-fps 120 --script res://tests/sakkulak_secret.gd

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
	expect(false, "Chapter 5 route blocked at %s toward %s" % [ch.hero.position, point])


func screenshot(name: String) -> void:
	await process_frame
	await process_frame
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test_shots"))
	var result := root.get_texture().get_image().save_png("res://test_shots/chapter5_" + name + ".png")
	expect(result == OK, "Screenshot failed: " + name)


func run() -> void:
	var game := root.get_node("Game")
	game.save_path = "user://save_test_chapter5.json"
	var legacy: Dictionary = game.defaults()
	legacy.freed = ["zhelayak", "koltausar"]
	legacy.chapter = 4
	legacy.items = ["auction"]
	legacy.lang = 0
	legacy.sound = false
	var save_file := FileAccess.open(game.save_path, FileAccess.WRITE)
	save_file.store_string(JSON.stringify(legacy))
	save_file.close()
	game.load_save()
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	main.nick_edit.text = "Rune Tester"
	main.start_solo()
	var ch: Node3D = main.sakkulak_secret
	expect(is_instance_valid(ch), "Chapter-4 save did not open Chapter 5")
	if not is_instance_valid(ch):
		quit(1)
		return
	ch.set_physics_process(false)
	ch.effects.child_entered_tree.connect(func(node: Node):
		if node.has_meta("vfx_id"):
			vfx.append(str(node.get_meta("vfx_id"))))
	expect(ch.enemy_id == "kuldirgish" and ch.foe.player and ch.foe.player.has_animation("Spin"),
		"Chapter 5 did not load Kuldirgish")
	expect(ch.ally_player and ch.ally_player.has_animation("Freed"), "Sakkulak model/animation missing")
	expect(not ch.foe.body.visible, "The hidden guard was visible before the encounter")
	expect(not ch.walkable(ch.INCUBATOR, .32) and not ch.walkable(ch.DECODER, .32), "Incubator/decoder walkable")
	# Spike traps: hurt when raised, rolling passes safely.
	ch.hero.position = Vector3(0, 0, ch.TRAPS[0])
	ch.trap_time = ch.TRAP_PERIOD - ch.TRAP_UP - .01
	ch.tick_traps(.02)
	await create_timer(.45).timeout
	expect(ch.spike_props[0].is_active() and ch.hp == ch.MAX_HP - ch.TRAP_DAMAGE, "Raised spikes did not hurt")
	ch.hp = ch.MAX_HP
	ch.action = "Dodge_Roll"
	ch.trap_time = 2 * ch.TRAP_PERIOD - ch.TRAP_UP - .01
	ch.tick_traps(.02)
	expect(ch.hp == ch.MAX_HP, "Rolling over spikes still hurt")
	ch.action = ""
	ch.trap_time = 2 * ch.TRAP_PERIOD - .01
	ch.tick_traps(.02)
	await create_timer(.45).timeout
	expect(not ch.spike_props[0].is_active(), "Spikes did not retract")
	ch.hero.position = ch.ENTRY
	await create_timer(2.0).timeout
	await screenshot("entry")
	# Hidden guard appears from the Incubator.
	walk(ch, Vector3(0, 0, 1.0))
	ch.step_fight(.02)
	expect(ch.encounter_started and ch.foe.body.visible and "ghost_illusion" in vfx, "Guard did not emerge")
	# Sakkulak alert only after the rescue.
	var disks := vfx.count("warn_disk")
	ch.danger_alert()
	expect(vfx.count("warn_disk") == disks, "Danger alert fired before Sakkulak was freed")
	game.data.freed.append("sakkulak")
	ch.danger_alert()
	expect(vfx.count("warn_disk") == disks + 1, "Sakkulak danger alert missing")
	game.data.freed.erase("sakkulak")
	ch.start_enemy_strike(ch.foe)
	for frame in 40:
		ch._physics_process(1.0 / 120)
	await screenshot("fight")
	for attempt in 10:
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
	expect(ch.foe.hp <= 0 and ch.puzzle_active and not ch.gate_open, "Guard defeat did not start the rune lock")
	expect(not ch.walkable(Vector3(0, 0, -4.0), .32), "Rune-locked gate was traversable")
	# Decoding: a wrong first rune resets, the algorithm gold → blue → red opens the gate.
	walk(ch, Vector3(1.2, 0, .3))
	walk(ch, Vector3(1.8, 0, ch.rune_point(0).z))
	key(KEY_F)
	expect(ch.rune_input.is_empty() and ch.puzzle_active, "Wrong rune was accepted")
	for index: int in ch.RUNE_ORDER:
		walk(ch, Vector3(1.8, 0, ch.rune_point(index).z))
		key(KEY_F)
	await create_timer(.92).timeout
	expect(not ch.puzzle_active and ch.gate_open, "Correct rune order did not open the gate")
	await screenshot("runes")
	# Rescue and exit.
	walk(ch, Vector3(1.2, 0, .3))
	walk(ch, Vector3(0, 0, -1.0))
	walk(ch, ch.RESCUE_MARK)
	key(KEY_F)
	await create_timer(.88).timeout
	expect(ch.rescued and game.data.freed.has("sakkulak"), "F at the cage did not free Sakkulak")
	await create_timer(2.2).timeout
	await screenshot("rescued")
	key(KEY_F)
	await process_frame
	expect(main.sakkulak_secret == null and is_instance_valid(main.tolagay_prison) and game.data.chapter == 5,
		"Chapter 5 exit did not save completion and open Chapter 6")
	key(KEY_ESCAPE)
	await process_frame
	print("CHAPTER FIVE: %d failures; effects = %s" % [failures, vfx])
	quit(0 if failures == 0 else 1)
