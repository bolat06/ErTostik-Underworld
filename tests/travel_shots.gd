extends SceneTree
## Screenshots: arrival portal at chapter start, the travel screen, and a boss hall (needs a GPU).

func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	var out: String = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	var game := root.get_node("Game")
	game.save_path = "user://travel_shots.json"
	game.data = game.defaults()
	game.data.lang = 0
	game.data.sound = false
	game.data.chapter = 3
	var app: Node = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	await create_timer(.8).timeout
	app.open_chapter(2, false)
	await create_timer(.75).timeout
	await _save(out, "arrival-a")
	await create_timer(.6).timeout
	await _save(out, "arrival-b")
	await create_timer(1.5).timeout
	var stage = app.stage
	stage.approach.boss_ready = true
	stage.hero.position = Vector3(0, 0, 4)
	await create_timer(1.0).timeout
	await _save(out, "boss-hall")
	stage.hp = 22
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc, true)
	await create_timer(.4).timeout
	await _save(out, "pause")
	esc = esc.duplicate()
	root.push_input(esc, true)
	await create_timer(.3).timeout
	stage.closed.emit(true)
	await create_timer(1.6).timeout
	await _save(out, "travel-a")
	await create_timer(1.6).timeout
	await _save(out, "travel-b")
	quit()

func _save(out: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
