extends SceneTree
## Close-up of the hero: blade sheathed while exploring, drawn while attacking (needs a GPU).
func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	call_deferred("_run")

func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	var game := root.get_node("Game")
	game.save_path = "user://sword_shots.json"
	game.data = game.defaults()
	game.data.sound = false
	game.data.chapter = 7
	var app: Node = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	await create_timer(.8).timeout
	app.open_chapter(2, false)
	await create_timer(5.0).timeout
	var stage = app.stage
	stage.camera.size = 4.0
	await create_timer(.4).timeout
	_save(out, "sword-sheathed")
	stage.begin_action("Attack_1", 1.0)
	await create_timer(.25).timeout
	stage.camera.size = 4.0
	_save(out, "sword-drawn")
	quit()

func _save(out: String, name: String) -> void:
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
