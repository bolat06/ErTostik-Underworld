extends SceneTree
## Screenshots of the wayfinding arrows (needs a GPU): tutorial, chapter 2 fork, chapter 4 lake.

func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	call_deferred("_run")

func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	var game := root.get_node("Game")
	game.save_path = "user://way_shots.json"
	game.data = game.defaults()
	game.data.sound = false
	game.data.lang = 0
	game.data.chapter = 7
	var app: Node = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	await create_timer(.8).timeout
	for i in [0, 1, 3, 5]:
		app.open_chapter(i, false)
		await create_timer(3.5).timeout
		var stage = app.stage
		if stage.get("approach"):
			if "guide_seen" in stage.approach:
				stage.approach.guide_seen = true
			if "found_guide" in stage.approach:
				stage.approach.found_guide = true
			stage.hero.position += Vector3(0, 0, -6)
		await create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("way-%d.png" % i))
		print("SHOT ", i, " goal ", stage.wayfinding_goal().get("id", "-"))
		stage.closed.emit(false)
		await create_timer(1.0).timeout
	quit()
