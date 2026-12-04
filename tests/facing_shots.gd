extends SceneTree
## Every enemy model turned toward the hero with face(): they should all look at him (needs a GPU).
func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	call_deferred("_run")

func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	var game := root.get_node("Game")
	game.save_path = "user://facing_shots.json"
	game.data = game.defaults()
	game.data.sound = false
	game.data.chapter = 7
	var app: Node = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	await create_timer(.8).timeout
	app.open_chapter(2, false)
	await create_timer(3.0).timeout
	var stage = app.stage
	stage.set_physics_process(false)
	var centre := Vector3(0, 6.4, 46.5)
	stage.hero.position = centre
	stage.camera.position = centre + Vector3(0, 9.2, 10.4)
	stage.camera.look_at(centre + Vector3(0, .58, -.75))
	var ids := ["zheztyrnak", "zhalmauyz_kempir", "mystan_kempir", "ubbe", "kok_buka", "konayak"]
	for i in ids.size():
		var a := TAU * i / ids.size()
		var at := centre + Vector3(sin(a), 0, cos(a)) * 3.2
		var guard = stage.spawn_side_guard(ids[i], at)
		stage.face(guard.body, centre - at)
	var pack = stage.approach.pack
	for beast in pack.beasts:
		beast.actor.body.show()
	await create_timer(1.0).timeout
	_save(out, "facing")
	quit()

func _save(out: String, name: String) -> void:
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
