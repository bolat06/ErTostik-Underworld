extends SceneTree
## Renders main-menu button states (focus, hover, disabled) and the title/exit screens.
## godot --path . --script res://ui/tests/menu_states_preview.gd -- --screenshots=/absolute/dir
var out := ""
func _initialize() -> void:
	call_deferred("_run")
func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))
func _move(p: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = p
	ev.global_position = p
	Input.parse_input_event(ev)
func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshots="):
			out = arg.substr("--screenshots=".length())
	DirAccess.make_dir_recursive_absolute(out)
	var game = root.get_node("Game")
	game.save_path = "user://save_menu_states.json"
	game.data = game.defaults()
	game.data.sound = false
	var app = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	await create_timer(.3).timeout
	app.menu_view.show_menu()
	await create_timer(.3).timeout
	await _shot("m1_focus_start_disabled_continue")
	var settings: Button = app.menu_view._buttons[2]
	_move(settings.get_global_rect().get_center())
	await create_timer(.3).timeout
	await _shot("m2_hover_settings")
	app.menu_view.show_title()
	await create_timer(.3).timeout
	await _shot("m3_title")
	app.menu_view.show_exit()
	await create_timer(.3).timeout
	await _shot("m4_exit")
	quit()
