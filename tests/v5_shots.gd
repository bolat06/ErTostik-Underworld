extends SceneTree
## Screenshots for the gameplay-polish pass: menu settings row and the new action bar.

func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "res://test_shots"
	root.size = Vector2i(1280, 720)
	var game := root.get_node("Game")
	game.save_path = "user://v5_shots.json"
	game.data = game.defaults()
	game.data.sound = false
	game.data.chapter = 3
	game.data.freed.assign(["zhelayak", "koltausar"])
	var app: Node = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	await create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("v5-menu.png"))
	app.open_chapter(2, false)
	await create_timer(3.5).timeout
	var stage = app.stage
	var key := InputEventKey.new()
	key.physical_keycode = KEY_2
	key.pressed = true
	root.push_input(key, true)
	await create_timer(.4).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("v5-bar.png"))
	quit()
