extends SceneTree
## Renders chapter exits/portals after the boss falls (needs a GPU).
func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	call_deferred("_run")

func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	var game := root.get_node("Game")
	game.save_path = "user://portal_shots.json"
	game.data = game.defaults()
	game.data.lang = 1
	game.data.sound = false
	game.data.chapter = 7
	var app: Node = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	await create_timer(.8).timeout
	for i in [1, 2]:
		app.open_chapter(i, false)
		await create_timer(2.5).timeout
		var stage = app.stage
		if stage.get("approach"):
			stage.approach.boss_ready = true
		stage.hero.position = Vector3(0, 0, 1.5)
		await create_timer(.3).timeout
		stage.foe.hp = 0
		stage.remove_foe(stage.foe)
		await create_timer(1.5).timeout
		if i == 1:
			stage.portal.request_state(true)
			await create_timer(1.2).timeout
			stage.hero.position = stage.portal_site() + Vector3(0, 0, 2.2)
		else:
			stage.rescue()
			await create_timer(2.0).timeout
			stage.hero.position = stage.RESCUE_MARK + Vector3(1.2, 0, 2.6)
		await create_timer(3.0).timeout
		_save(out, "portal-%d" % i)
		stage.closed.emit(false)
		await create_timer(.5).timeout
	quit()

func _save(out: String, name: String) -> void:
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
