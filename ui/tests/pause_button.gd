extends SceneTree
## On-screen pause button: hidden during the opening fall, opens the chapter's own pause
## menu, disappears while paused and returns after "Continue".
## godot --path . --script res://ui/tests/pause_button.gd [-- --screenshots=/absolute/dir]

var checks := 0
var failed := 0
var out := ""

func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
	print(("PASS " if ok else "FAIL ") + label)

func _shot(n: String) -> void:
	if out.is_empty() or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(out)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(n + ".png"))

func _is_menu(node: Node) -> bool:
	return node.get_script() != null and node.get_script().resource_path == "res://scripts/pause_menu.gd"

func _menu(stage: Node) -> Node:
	for child in stage.get_children():
		if _is_menu(child):
			return child
	return null

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshots="):
			out = arg.substr("--screenshots=".length())
	var game = root.get_node("Game")
	game.save_path = "user://save_test_pause_button.json"
	game.data = game.defaults()
	game.data.sound = false
	var app = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	await create_timer(.3).timeout
	app._continue()
	await create_timer(.2).timeout
	var button: Button = app.gameplay_skin.pause_button
	_check(app.stage.opening and not button.visible, "Hidden during the opening fall (Esc there leaves the chapter)")
	await create_timer(2.5).timeout
	_check(not app.stage.opening and button.visible, "Shown once the chapter is playable")
	await _shot("p1_button")
	button.pressed.emit()
	await create_timer(.5).timeout
	_check(paused and _menu(app.stage) != null, "Button opens the chapter's own pause menu")
	_check(not button.visible, "Button hides while the game is paused")
	await _shot("p2_paused")
	button.pressed.emit()
	await process_frame
	var count := 0
	for child in app.stage.get_children():
		if _is_menu(child):
			count += 1
	_check(count == 1, "A second press never stacks another menu")
	if _menu(app.stage) != null:
		_menu(app.stage).close()
	await create_timer(.3).timeout
	_check(not paused and button.visible, "Continue resumes the game and brings the button back")
	app.stage.hp = 0
	await create_timer(.3).timeout
	_check(not button.visible, "Hidden when the hero has fallen")
	paused = false
	app.stage.exit(false)
	await create_timer(.5).timeout
	_check(not button.visible, "Hidden on the main menu")
	_finish()

func _finish() -> void:
	print("PAUSE_BUTTON: %d checks, %d failures" % [checks, failed])
	quit(0 if failed == 0 else 1)
