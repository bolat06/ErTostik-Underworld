extends SceneTree
## Renders the tutorial cave from several spots (needs a GPU). Usage: -- <out_dir>

func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	call_deferred("_run")

func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	var game := root.get_node("Game")
	game.save_path = "user://tutorial_shots.json"
	game.data = game.defaults()
	game.data.sound = false
	var stage: Node3D = (load("res://scenes/chapters/tutorial_cave.tscn") as PackedScene).instantiate()
	stage.expanded_story = true
	root.add_child(stage)
	await create_timer(3.0).timeout
	var spots := {"landing": stage.LANDING, "spawn": stage.SPAWN, "run": stage.RUN_MARK, "dummy": stage.DUMMY, "dodge": stage.DODGE_MARK, "chest": stage.CHEST, "exit": stage.EXIT}
	for key in spots:
		stage.hero.position = spots[key] + Vector3(0, 0, 1.5)
		stage.update_camera(1.0)
		await create_timer(.5).timeout
		root.get_texture().get_image().save_png(out.path_join("tut-" + key + ".png"))
	quit()
