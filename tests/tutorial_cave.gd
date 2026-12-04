extends SceneTree

var failures := 0
var main: Node
var cave: Node3D
var vfx: Array[String] = []


func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	run.call_deferred()


func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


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


func click(at: Vector3) -> void:
	cave.update_camera(1.0)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = cave.camera.unproject_position(at)
	event.pressed = true
	# Deliver local viewport coordinates, as Godot does after transforming a window event.
	root.push_input(event, true)


func walk(at: Vector3, sprint := false) -> void:
	var route: Array[Vector2i] = []
	route.assign(cave.path.get_id_path(cave.tile(cave.hero.position), cave.tile(at)))
	expect(not route.is_empty(), "Disconnected target on authored map: " + str(at))
	for index in range(1, route.size()):
		walk_segment(cave.center(route[index]), sprint)
	walk_segment(at, sprint)
	cave.update_camera(1.0)


func walk_segment(at: Vector3, sprint: bool) -> void:
	for i in 160:
		var offset: Vector3 = at - cave.hero.position
		if offset.length() < .095:
			return
		cave.step_player(0.015, offset.normalized(), sprint)
	expect(false, "Walk stalled at %s toward %s" % [cave.hero.position, at])


func screenshot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test_shots"))
	var result := root.get_texture().get_image().save_png("res://test_shots/chapter1_" + name + ".png")
	expect(result == OK, "Screenshot failed: " + name)


func run() -> void:
	var game := root.get_node("Game")
	game.save_path = "user://save_test_chapter1.json"
	var legacy: Dictionary = game.defaults()
	legacy.erase("chapter")
	legacy.lang = 1
	legacy.sound = false
	var save_file := FileAccess.open(game.save_path, FileAccess.WRITE)
	save_file.store_string(JSON.stringify(legacy))
	save_file.close()
	game.load_save()
	expect(game.data.chapter == 0, "Old save did not default to Chapter 1")
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	main.nick_edit.text = "Cave Tester"
	main.start_solo()
	cave = main.tutorial_cave
	expect(is_instance_valid(cave), "Fresh solo start did not open Chapter 1")
	if not is_instance_valid(cave):
		quit(1)
		return
	cave.effects.child_entered_tree.connect(func(node: Node):
		if node.has_meta("vfx_id"):
			vfx.append(str(node.get_meta("vfx_id"))))
	expect(cave.hero_player.has_animation("Attack_1"), "Er Tostik combat GLB missing")
	check_visual_facing(cave)
	expect(cave.marmot_player.has_animation("Talk"), "Marmot animation missing")
	expect(not cave.walkable(Vector3(1, 0, 1), .32), "Solid cave edge accepted motion")
	expect(cave.path.get_id_path(cave.tile(cave.SPAWN), cave.tile(cave.EXIT)).size() >= 30, "Cave route is disconnected")
	await wait(1.65)
	walk(Vector3(11.4, 0, 47.7))
	key(KEY_F)
	await process_frame
	expect(cave.reading and cave.marmot_player.current_animation == "Talk", "F did not start the marmot dialogue")
	expect(cave.dialogue_line != null and "Толағай" in cave.dialogue_line.text, "Russian Dialogue Manager cue missing")
	await screenshot("marmot")
	key(KEY_F)
	await process_frame
	key(KEY_F)
	await process_frame
	expect(cave.lesson == cave.Lesson.RUN, "Dialogue did not unlock movement lesson (lesson %s, reading %s)" % [cave.lesson, cave.reading])
	walk(cave.RUN_MARK)
	expect(cave.lesson == cave.Lesson.RUN, "Walking falsely completed sprint training")
	walk(cave.RUN_MARK + Vector3(.35, 0, 0), true)
	expect(cave.lesson == cave.Lesson.HIT_DUMMY, "Sprint did not unlock dummy")
	walk(Vector3(25.85, 0, 34.5))
	click(cave.DUMMY)
	await wait(.07)
	expect(cave.lesson == cave.Lesson.HIT_DUMMY and cave.hero_player.current_animation == "Attack_1",
		"Dummy took damage before the animation window, or LMB did not start the attack")
	await wait(.29)
	expect(cave.lesson == cave.Lesson.DODGE and "hero_sword" in vfx and "hit_sparks" in vfx,
		"Dummy hit did not synchronize sword and impact VFX")
	await screenshot("training_hit")
	await wait(.55)
	walk(cave.DODGE_MARK)
	for i in 60:
		if cave.practice_time > .30:
			break
		await physics_frame
	expect(cave.practice_time > 0.0 and "warn_disk" in vfx, "Dodge warning missing")
	key(KEY_SPACE)
	await wait(.78)
	expect(cave.lesson == cave.Lesson.FIGHT and "dodge_dust" in vfx and cave.foes.size() == 2,
		"Space did not dodge the training strike and start the fight")
	expect(cave.hp == cave.MAX_HP, "Practice dodge unexpectedly damaged the player")

	if cave.foes.size() == 2:
		await exercise_combat()
	expect(cave.lesson == cave.Lesson.OPEN_CHEST, "Defeating the cave guard did not unlock the chest")
	expect(cave.hp < cave.MAX_HP, "Guard did not reduce HP before healing test")
	walk(Vector3(8.15, 0, 15.5), true)
	key(KEY_F)
	expect(cave.chest.is_moving() and cave.lesson == cave.Lesson.OPEN_CHEST, "Chest did not animate before healing")
	await wait(.78)
	expect(cave.chest.is_active() and cave.lesson == cave.Lesson.EXIT_CAVE and cave.hp == cave.MAX_HP and "healing" in vfx,
		"F at chest did not heal and reveal the exit")
	walk(Vector3(8.35, 0, 6.1), true)
	key(KEY_F)
	await process_frame
	expect(main.current == "" and main.tutorial_cave == null and is_instance_valid(main.dark_cave),
		"Chapter 1 exit did not enter Chapter 2 directly")
	expect(game.data.chapter == 1 and not main.world.visible, "Chapter 2 checkpoint/scene setup missing")
	if is_instance_valid(main.dark_cave):
		await exercise_dark_cave(game)
	game.load_save()
	expect(game.data.chapter == 2, "Chapter 2 completion did not survive save reload")
	key(KEY_ESCAPE)
	await process_frame
	main.start_solo(false)
	expect(main.current == "lobby", "Developer lobby path was unavailable")
	main.open_tutorial_cave()
	expect(is_instance_valid(main.tutorial_cave), "Replay from solo lobby is unavailable")
	key(KEY_ESCAPE)
	await process_frame
	expect(main.current == "menu" and main.tutorial_cave == null, "Esc did not return to menu")
	print("CHAPTERS ONE AND TWO: %d failures; played effects = %s" % [failures, vfx])
	quit(0 if failures == 0 else 1)


func exercise_combat() -> void:
	# Advance the same movement, telegraph, and damage methods with fixed time in the real 3D scene.
	cave.set_physics_process(false)
	for i in 1200:
		cave.step_fight(.0167)
		cave.inv = maxf(0.0, cave.inv - .0167)
		if cave.hp == 0:
			break
	expect(cave.hp == 0, "Enemies failed to damage an idle player")
	key(KEY_F)
	expect(cave.hp == cave.MAX_HP and cave.foes.size() == 2 and cave.hero.position == cave.CHECKPOINT,
		"Retry did not restore the checkpoint and encounter")
	for i in 12:
		if cave.foes.is_empty() or cave.lesson != cave.Lesson.FIGHT:
			break
		var foe = cave.foes[0]
		var here: Vector3 = foe.body.position
		walk(here + Vector3(0, 0, .94), true)
		if foe.guard and not "tail_sweep" in vfx:
			if DisplayServer.get_name() != "headless":
				await wait(1.2)
			cave.step_fight(1.15)
			await screenshot("guard")
			cave.inv = 0.0
			cave.step_fight(.58)
			expect("warn_tail" in vfx and "tail_sweep" in vfx, "Konayak warning/tail VFX missing")
		click(here)
		for frame in 65:
			cave.step_player(1.0 / 60, Vector3.ZERO, false)
	expect("tail_sweep" in vfx, "Guard attack was never exercised")
	cave.set_physics_process(true)


func exercise_dark_cave(game: Node) -> void:
	var dark: Node3D = main.dark_cave
	expect(dark.foe.player.has_animation("TailSweep") and dark.enemy_id == "konayak",
		"Chapter 2 did not load the arena Konayak model")
	expect(dark.attack_choices[0] == "TailSweep" and dark.foe.hp == dark.OPPONENT_HP,
		"Chapter 2 started with the wrong arena encounter")
	key(KEY_ESCAPE)
	await process_frame
	game.load_save()
	expect(game.data.chapter == 1 and main.current == "menu",
		"Leaving Chapter 2 should keep its entry checkpoint")
	main.start_solo()
	dark = main.dark_cave
	expect(is_instance_valid(dark) and dark.hero.position == dark.ENTRY, "Solo did not resume Chapter 2")
	if not is_instance_valid(dark):
		return
	dark.set_physics_process(false)
	check_visual_facing(dark)
	expect(not dark.walkable(Vector3(0, 0, -4.0), .32), "Locked exit was traversable")
	expect(dark.walkable(Vector3(0, 0, 4.0), .32), "The visible entry corridor was blocked")
	dark_walk(dark, Vector3(0, 0, 2.4))
	dark.step_fight(.02)
	expect(dark.encounter_started, "Crossing into the hall did not start the encounter")
	for frame in 2300:
		dark._physics_process(1.0 / 120)
		if dark.hp == 0:
			break
	expect(dark.hp == 0, "Chapter 2 enemy attack did not kill an idle player")
	key(KEY_F)
	expect(dark.hp == dark.MAX_HP and dark.foe.hp == dark.OPPONENT_HP and dark.hero.position == dark.ENTRY,
		"Retry did not restore both combatants at the chapter checkpoint")
	dark.effects.child_entered_tree.connect(func(node: Node):
		if node.has_meta("vfx_id"):
			vfx.append(str(node.get_meta("vfx_id"))))
	dark_walk(dark, Vector3(0, 0, .93))
	dark.step_fight(.03)
	dark.start_enemy_strike(dark.foe)
	for frame in 35:
		dark._physics_process(1.0 / 120)
	expect(vfx.count("warn_tail") >= 2, "No TailSweep telegraph in Chapter 2")
	await screenshot("chapter2_tail")
	dark.face(dark.hero, Vector3.RIGHT)
	key(KEY_SPACE)
	for frame in 123:
		dark._physics_process(1.0 / 120)
	expect(dark.hp == dark.MAX_HP, "Dodge did not evade Konayak's first sweep in Chapter 2")
	expect(vfx.count("tail_sweep") >= 2, "No TailSweep VFX in Chapter 2")
	dark_walk(dark, Vector3(0, 0, .82))
	dark.face(dark.hero, Vector3.FORWARD)
	for beat in 5:
		dark.begin_action("Heavy_Attack", 1.12)
		for frame in 165:
			dark.step_player(1.0 / 120, Vector3.ZERO, false)
	expect(dark.foe.hp == 0 and dark.gate.is_moving() and "heavy_shock" in vfx,
		"Defeating Konayak did not start the animated stone doors")
	await wait(.91)
	expect(dark.gate_open and dark.walkable(dark.GATE, .32), "Opened stone doors still blocked the corridor")
	expect(not dark.walkable(dark.GRILLE_POS, .32) and not dark.portal.is_active(),
		"The portcullis or portal started unlocked")
	dark_walk(dark, dark.SPIKES_POS)
	dark.trap_timer.stop()
	dark.spikes.reset_state(false)
	dark.inv = 0.0
	var health: int = dark.hp
	dark.spikes.request_state(true)
	await wait(.85)
	expect(dark.hp == health - 12, "Raised spikes did not damage the hero exactly once")
	dark.spikes.request_state(false)
	await wait(.5)
	dark_walk(dark, Vector3(-1.26, 0, 1.53))
	key(KEY_F)
	await wait(.90)
	expect(dark.rescued and dark.cage.is_active() and not dark.captive.visible and "npc_rescue" in vfx,
		"F did not animate the cage and free the prisoner")
	dark_walk(dark, Vector3(.95, 0, -.40))
	dark_walk(dark, Vector3(1.57, 0, -.74))
	key(KEY_F)
	await wait(2.05)
	expect(dark.grille.is_active() and dark.portal.is_active() and dark.walkable(dark.GRILLE_POS, .32),
		"Lever did not lift the portcullis and light the portal")
	dark_walk(dark, Vector3(0, 0, -2.4))
	dark_walk(dark, dark.EXIT_MARK)
	await wait(.1)
	key(KEY_F)
	await process_frame
	expect(is_instance_valid(main.zhelayak_prison) and main.dark_cave == null and game.data.chapter == 2,
		"Chapter 2 exit did not save completion and enter Chapter 3")


func dark_walk(dark: Node3D, point: Vector3) -> void:
	for frame in 390:
		var offset: Vector3 = point - dark.hero.position
		if offset.length() <= .1:
			dark.update_camera(1.0)
			return
		dark.step_player(1.0 / 100, offset.normalized(), true)
	expect(false, "Chapter 2 route blocked at %s toward %s" % [dark.hero.position, point])


func check_visual_facing(chapter: Node3D) -> void:
	var model_front := chapter.hero.find_child("Chest_Medallion", true, false) as MeshInstance3D
	expect(is_instance_valid(model_front), "Er Tostik is missing the visual front marker")
	if not model_front:
		return
	# The medallion is model geometry on the chest, so it catches an inverted GLB.
	for heading: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var before: Vector3 = chapter.hero.position
		for i in 6:  # the hero now turns smoothly instead of snapping
			chapter.step_player(.035, heading, false)
		var movement: Vector3 = chapter.hero.position - before
		var front: Vector3 = model_front.to_global(model_front.get_aabb().get_center()) - chapter.hero.global_position
		front.y = 0.0
		expect(movement.dot(heading) > 0 and front.normalized().dot(heading) > .85,
			"Er Tostik mesh faces away from movement %s (front %s)" % [heading, front])
	chapter.face(chapter.hero, Vector3.FORWARD)
