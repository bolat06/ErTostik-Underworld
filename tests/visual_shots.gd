extends SceneTree
## Renders the menu and the opening view of every chapter to PNGs (needs a GPU, not --headless).
## Usage: godot --path . --script res://tests/visual_shots.gd -- <out_dir> [wait_seconds]

func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://shots"
	var wait := float(args[1]) if args.size() > 1 else 2.5
	root.size = Vector2i(1280, 720)
	var game := root.get_node("Game")
	game.save_path = "user://visual_shots.json"
	game.data = game.defaults()
	game.data.lang = 0
	game.data.sound = false
	game.data.chapter = 7
	var app: Node = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	await create_timer(1.0).timeout
	_save(out, "00-menu")
	for i in app.LEVELS.size():
		app.open_chapter(i, false)
		await create_timer(1.6).timeout
		_save(out, "%02d-title" % (i + 1))
		await create_timer(maxf(.1, wait - 1.6)).timeout
		_save(out, "%02d-chapter" % (i + 1))
		app.stage.closed.emit(false)
		await create_timer(.4).timeout
	quit()

func _save(out: String, name: String) -> void:
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
