extends SceneTree
## Renders every Qara Qaqpa screen for visual review (needs a display, not --headless):
## godot --path . --script res://ui/tests/design_preview.gd -- --screenshots=/absolute/dir
## Uses a separate preview save.

var out := ""
var app: Node
var game: Node

func _initialize() -> void:
	call_deferred("_run")

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image != null and not image.is_empty():
		image.save_png(out.path_join(n + ".png"))

func _wait(s: float) -> void:
	await create_timer(s).timeout

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshots="):
			out = arg.substr("--screenshots=".length())
	if out.is_empty() or DisplayServer.get_name() == "headless":
		print("DESIGN_PREVIEW: needs --screenshots=/dir and a display")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	game = root.get_node("Game")
	var original_path: String = game.save_path
	game.save_path = "user://save_design_preview.json"
	game.data = game.defaults()
	game.data.sound = false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--lang="):
			game.data.lang = int(arg.substr(7))
	game.data.chapter = 3
	game.data.gold = 140
	game.data.freed = ["zhelayak", "koltausar"]
	game.data.items = ["auction"]
	game.data.route_loot = ["mine:chapter"]
	app = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	await _wait(1.2)
	await _shot("01_splash")
	await _wait(2.4)
	await _shot("02_title")
	app.menu_view._buttons[0].pressed.emit()
	await _wait(2.6)
	await _shot("03_intro")
	app.menu_view._finish_intro()
	await _wait(1.3)
	await _shot("04_menu")
	app._show_map()
	await _wait(.3)
	await _shot("05_map")
	for page in ["quests", "achievements", "collection"]:
		app.call("_show_" + page)
		await _wait(.3)
		await _shot("06_" + page)
	app._show_settings("menu")
	await _wait(.3)
	await _shot("07_settings")
	app._show_controls()
	await _wait(.3)
	await _shot("08_controls")
	app._show_general()
	await _wait(.3)
	await _shot("09_general")
	app.show_menu()
	await _wait(.3)
	app._request_new_game()
	await _wait(.3)
	await _shot("10_confirm")
	app._close_modal()
	app.open_chapter(1, false)
	await _wait(6.0)
	await _shot("11_gameplay")
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.physical_keycode = KEY_ESCAPE
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(.8)
	await _shot("12_pause")
	paused = false
	for node in app.stage.get_children():
		if node.get_script() != null and node.get_script().resource_path == "res://scripts/pause_menu.gd":
			node.close()
	await _wait(.3)
	var death = load("res://scripts/pause_menu.gd").new()
	death.mode = "death"
	death.chapter = app.stage
	app.stage.add_child(death)
	await _wait(.8)
	await _shot("13_death")
	death.queue_free()
	await _wait(.2)
	app.stage.exit(false)
	await _wait(1.0)
	game.save_path = original_path
	print("DESIGN_PREVIEW: done")
	quit(0)
