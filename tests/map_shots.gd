extends SceneTree
## Renders the chapter map: minimap at two facings and the Tab atlas (needs a GPU).
## Usage: godot --path . --script res://tests/map_shots.gd -- <out_dir>

func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	call_deferred("_run")

func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	var game := root.get_node("Game")
	game.save_path = "user://map_shots.json"
	game.data = game.defaults()
	game.data.lang = 0
	game.data.sound = false
	game.data.chapter = 7
	var app: Node = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	await create_timer(.8).timeout
	app.open_chapter(2, false)
	await create_timer(3.2).timeout
	var stage = app.stage
	var route = stage.approach
	route.guide_seen = true
	for spot in [Vector3(0, 6.4, 44), Vector3(0, 3.2, 31), Vector3(-8, 3.2, 21)]:
		stage.hero.position = spot
		await create_timer(.5).timeout
	stage.hero.rotation.y = 0.0
	await create_timer(1.0).timeout
	_save(out, "map-north")
	stage.hero.rotation.y = PI * .5
	await create_timer(1.0).timeout
	_save(out, "map-west")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_TAB
	key.keycode = KEY_TAB
	key.pressed = true
	Input.parse_input_event(key)
	await create_timer(.6).timeout
	_save(out, "map-atlas")
	quit()

func _save(out: String, name: String) -> void:
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
