extends SceneTree
## Peaceful NPCs (needs a GPU): stands next to each villager, talks with E, saves a frame.

func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	call_deferred("_run")

func _key(code: Key) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = code
		key.pressed = down
		root.push_input(key, true)
		await process_frame

func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	var game := root.get_node("Game")
	game.save_path = "user://npc_shots.json"
	game.data = game.defaults()
	game.data.sound = false
	game.data.lang = 0
	game.data.chapter = 7
	var app: Node = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	await create_timer(.8).timeout
	var failures := 0
	for i in [0, 1, 2, 3]:
		app.open_chapter(i, false)
		await create_timer(3.5).timeout
		var stage = app.stage
		await create_timer(.3).timeout
		if not is_instance_valid(stage.villagers):
			print("FAIL no villagers in chapter ", i)
			failures += 1
			continue
		var n := 0
		for member in stage.villagers.villagers:
			var at: Vector3 = member.body.global_position
			print("NPC ", member.id, " walkable ", stage.walkable(at, .3))
			var spot := at + Vector3(0, 0, .9).rotated(Vector3.UP, member.home_yaw)
			stage.hero.position = spot
			await create_timer(.4).timeout
			await _key(KEY_E)
			await create_timer(.6).timeout
			if not stage.villagers.active() or not stage.reading:
				print("FAIL talk ", member.id)
				failures += 1
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out.path_join("npc-%d-%d.png" % [i, n]))
			for _page in 3:
				await _key(KEY_E)
				await create_timer(.2).timeout
			if stage.villagers.active() or stage.reading:
				print("FAIL close ", member.id)
				failures += 1
			n += 1
		stage.closed.emit(false)
		await create_timer(1.0).timeout
	print("NPC SHOTS failures ", failures)
	quit()
