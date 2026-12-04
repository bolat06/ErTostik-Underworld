extends SceneTree
## Common Monsters Pack in the routes (needs a GPU): lists each chapter's extra monsters, then
## stands the hero beside the first one, lets it attack and saves a frame.

func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	call_deferred("_run")

func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	var game := root.get_node("Game")
	game.save_path = "user://monster_shots.json"
	game.data = game.defaults()
	game.data.sound = false
	game.data.chapter = 7
	var app: Node = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	await create_timer(.8).timeout
	var failures := 0
	for i in [2, 3, 4, 5, 6]:
		app.open_chapter(i, false)
		await create_timer(3.5).timeout
		var stage = app.stage
		var pack = stage.approach.pack
		var kinds: Array = []
		var first = null
		for beast in pack.beasts:
			if beast.brain:
				kinds.append(beast.kind)
				if first == null:
					first = beast
		print("CHAPTER ", i + 1, " common ", kinds)
		if first == null:
			print("FAIL no common monsters in chapter ", i + 1)
			failures += 1
			stage.closed.emit(false)
			await create_timer(1.0).timeout
			continue
		stage.approach.guide_seen = true
		stage.hero.position = first.actor.body.position + Vector3(0, 0, 2.2)
		var hp_before: int = stage.hp
		await create_timer(3.0).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("monster-%d.png" % (i + 1)))
		print("  awake ", first.awake, " hero hp ", hp_before, " -> ", stage.hp)
		stage.closed.emit(false)
		await create_timer(1.0).timeout
	print("MONSTER SHOTS failures ", failures)
	quit()
