extends SceneTree
## Chapter 6: Albasty fight, Tolagay rescue, story lines (secret words), Tolagay strike on E, exit.
## Run: godot --path . --max-fps 120 --script res://tests/tolagay_prison.gd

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
	expect(false, "Chapter 6 route blocked at %s toward %s" % [ch.hero.position, point])


func screenshot(name: String) -> void:
	await process_frame
	await process_frame
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test_shots"))
	var result := root.get_texture().get_image().save_png("res://test_shots/chapter6_" + name + ".png")
	expect(result == OK, "Screenshot failed: " + name)


func run() -> void:
	var game := root.get_node("Game")
	game.save_path = "user://save_test_chapter6.json"
	var legacy: Dictionary = game.defaults()
	legacy.freed = ["zhelayak", "koltausar", "sakkulak"]
	legacy.chapter = 5
	legacy.lang = 1
	legacy.sound = false
	var save_file := FileAccess.open(game.save_path, FileAccess.WRITE)
	save_file.store_string(JSON.stringify(legacy))
	save_file.close()
	game.load_save()
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	main.nick_edit.text = "Prison Six"
	main.start_solo()
	var ch: Node3D = main.tolagay_prison
	expect(is_instance_valid(ch), "Chapter-5 save did not open Chapter 6")
	if not is_instance_valid(ch):
		quit(1)
		return
	ch.set_physics_process(false)
	ch.effects.child_entered_tree.connect(func(node: Node):
		if node.has_meta("vfx_id"):
			vfx.append(str(node.get_meta("vfx_id"))))
	expect(ch.enemy_id == "albasty" and ch.foe.player and ch.foe.player.has_animation("GroundPound"),
		"Chapter 6 did not load Albasty")
	expect(ch.ally_player and ch.ally_player.has_animation("Freed"), "Tolagay model/animation missing")
	expect(not ch.walkable(ch.SOLID[0], .32), "Chain anchor was walkable")
	expect(ch.walkable(Vector3(0, 0, 6.3), .32), "Entry corridor blocked by the bull totem")
	expect(not ch.tolagay_strike(), "Tolagay strike worked before the rescue")
	await create_timer(2.0).timeout
	await screenshot("entry")
	walk(ch, Vector3(0, 0, 1.0))
	ch.step_fight(.02)
	expect(ch.encounter_started, "Entering the hall did not start the fight")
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
	await create_timer(.92).timeout
	expect(ch.foe.hp <= 0 and ch.gate_open, "Albasty was not defeated or the gate stayed shut")
	walk(ch, Vector3(0, 0, 0))
	walk(ch, ch.RESCUE_MARK)
	key(KEY_F)
	await create_timer(.88).timeout
	expect(ch.rescued and game.data.freed.has("tolagay") and ch.talk_index == 0, "F did not free Tolagay")
	var story := ""
	for line in ch.TALK_LINES:
		story += ch.hint.text + " | "
		key(KEY_F)
		await process_frame
	for word in ["жертва", "алиби", "свидетель", "наследник"]:
		expect(word in story.to_lower(), "Secret word missing from Tolagay's story: " + word)
	expect(main.tolagay_prison == ch and "E" in ch.hint.text, "Story did not end on the bonus line")
	await create_timer(2.2).timeout
	await screenshot("rescued")
	# Tolagay strike: once per fight, 4 damage, Smash visual.
	ch.retry_fight()
	ch.foe.recover = 9.0
	var before: int = ch.foe.hp
	expect(ch.tolagay_strike() and ch.foe.hp == before - ch.TOLAGAY_DAMAGE and "heavy_shock" in vfx,
		"Tolagay strike did not hit")
	expect(not ch.tolagay_strike(), "Tolagay strike fired twice in one fight")
	ch.retry_fight()
	expect(ch.tolagay_ready, "Retry did not recharge Tolagay's strike")
	ch.gate_open = true
	ch.hero.position = ch.RESCUE_MARK
	key(KEY_F)
	await process_frame
	expect(main.tolagay_prison == null and is_instance_valid(main.duley_finale) and game.data.chapter == 6,
		"Chapter 6 exit did not save completion and open Chapter 7")
	key(KEY_ESCAPE)
	await process_frame
	print("CHAPTER SIX: %d failures; effects = %s" % [failures, vfx])
	quit(0 if failures == 0 else 1)
