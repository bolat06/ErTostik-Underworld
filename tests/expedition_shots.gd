extends SceneTree
## Expeditions (needs a GPU): opens chapters 2-7 in story mode, checks the hero starts in the
## upper expedition, frames it, then marks the puzzle solved, opens the descent and walks down.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	var game := root.get_node("Game")
	game.save_path = "user://expedition_shots.json"
	game.data = game.defaults()
	game.data.sound = false
	game.data.lang = 0
	game.data.chapter = 7
	var app: Node = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	await create_timer(.8).timeout
	var failures := 0
	for i in [1, 2, 3, 4, 5, 6]:
		app.open_chapter(i, false)
		await create_timer(4.0).timeout
		var stage = app.stage
		var trip = stage.get("expedition")
		if not is_instance_valid(trip):
			print("FAIL no expedition in chapter ", i + 1)
			failures += 1
			stage.closed.emit(false)
			await create_timer(1.0).timeout
			continue
		print("CHAPTER ", i + 1, " ", trip.style, " start ", stage.hero.position, " active ", trip.active(),
			" walkable ", stage.walkable(stage.hero.position, .3), " goal ", stage.wayfinder.goal.get("id", "-"))
		if not trip.active():
			print("FAIL hero not in expedition")
			failures += 1
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("exp-%d.png" % (i + 1)))
		# solve, open the gate, walk to the descent
		match trip.style:
			"cave": for k in ["Amber", "Ice"]: trip.flags[k] = true
			"mine": trip.flags["Engine"] = true
			"lake": trip.flags["Pressure"] = true
			"shadow": trip.flags["echo"] = true
			"prison": for k in ["FreeA", "FreeB"]: trip.flags[k] = true
			"surface": for k in ["FireA", "FireB", "FireC"]: trip.flags[k] = true
		if not trip.goal_ready():
			print("FAIL goal not ready")
			failures += 1
		stage.hero.position = trip.action_position("Exit")
		await create_timer(.2).timeout
		trip.interact()
		await create_timer(1.5).timeout
		if not trip.finished:
			print("FAIL exit did not open")
			failures += 1
		# from the gate down into the chapter's plaza
		var ok := true
		for z in range(int(trip.action_position("Exit").z), 50, -1):
			if not stage.walkable(Vector3(0, 6.4, z), .3):
				ok = false
				print("  blocked at z ", z)
				break
		if not ok:
			print("FAIL descent blocked")
			failures += 1
		stage.closed.emit(false)
		await create_timer(1.0).timeout
	print("EXPEDITIONS: failures ", failures)
	quit()
