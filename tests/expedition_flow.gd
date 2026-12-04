extends SceneTree
## Expeditions end to end (headless): for chapters 2-7 the hero follows the chapter's own
## wayfinding goal, clears the marked patrols, uses each control with E (through the chapter's
## input path), waits for carts and gusts, opens the descent gate and checks the walk down
## to the chapter plaza. Every goal must be reachable on foot from where the hero stands.

var failures := 0
var checks := 0
var game: Node

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", what)

func _key(code: Key) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = code
		key.pressed = down
		root.push_input(key, true)
		await process_frame

func _reach(stage, to: Vector3, reach: float) -> bool:
	var from: Vector3 = stage.hero.position
	if Vector2(from.x - to.x, from.z - to.z).length() <= reach:
		return true
	var path: Array = stage.wayfinder.find_path(from, to, reach, stage.walkable, stage.ground_height)
	return not path.is_empty()

func _run() -> void:
	game = root.get_node("Game")
	game.save_path = "user://expedition_flow.json"
	game.data = game.defaults()
	game.data.sound = false
	game.data.chapter = 7
	var app: Node = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	await create_timer(.6).timeout
	for i in [1, 2, 3, 4, 5, 6]:
		app.open_chapter(i, false)
		await create_timer(3.0).timeout
		var stage = app.stage
		var trip = stage.expedition
		check(trip.active(), "ch%d starts in the expedition" % (i + 1))
		var steps := 0
		var started := Time.get_ticks_msec()
		while not trip.finished and steps < 60:
			steps += 1
			stage.hp = stage.MAX_HP
			var goal: Dictionary = trip.upper_goal()
			if goal.is_empty():
				await create_timer(.3).timeout
				continue
			var id: String = goal.id
			if id.begins_with("patrol_"):
				var room := id.trim_prefix("patrol_")
				check(_reach(stage, trip.center(room), 1.6), "ch%d reach patrol %s" % [i + 1, room])
				stage.hero.position = trip.center(room)
				await create_timer(.4).timeout
				for guard in trip.guards.duplicate():
					if guard.group == room:
						guard.actor.hp = 0
						check(stage.side_enemy_defeated(guard.actor), "ch%d patrol %s defeat" % [i + 1, room])
				await create_timer(.2).timeout
				check(trip.has_flag("guard_" + room), "ch%d patrol %s cleared" % [i + 1, room])
				continue
			if id.begins_with("rune") :
				for rune in trip.ECHO_WORD:
					stage.hero.position = trip.action_position(rune)
					await create_timer(.15).timeout
					await _key(KEY_E)
				await create_timer(.2).timeout
				continue
			if trip.style == "surface":
				var safety := 0
				while trip.wind_left > 0 or trip.wind_warn > 0:
					safety += 1
					if safety > 80:
						break
					await create_timer(.1).timeout
			check(_reach(stage, goal.at, 1.9), "ch%d reach %s" % [i + 1, id])
			stage.hero.position = goal.at
			await create_timer(.15).timeout
			# guards near a cage block the rescue: clear them like a player would
			for guard in trip.guards.duplicate():
				if guard.actor.body.position.distance_to(stage.hero.position) < 4.0:
					guard.actor.hp = 0
					stage.side_enemy_defeated(guard.actor)
			await _key(KEY_E)
			await create_timer(.3).timeout
			if is_instance_valid(trip.cart_tween):
				var wait := 0
				while trip.cart_tween.is_running() and wait < 120:
					wait += 1
					await create_timer(.1).timeout
		check(trip.finished, "ch%d expedition finished (%d steps)" % [i + 1, steps])
		print("CHAPTER %d %s finished %s in %d steps, %.1fs" % [i + 1, trip.style, trip.finished, steps, (Time.get_ticks_msec() - started) / 1000.0])
		await create_timer(1.6).timeout
		check(_reach(stage, Vector3(0, 6.4, 50.5), 1.4), "ch%d walk down to the plaza" % (i + 1))
		check(game.data.expeditions.get(trip.style, {}).get("done", false), "ch%d saved as done" % (i + 1))
		stage.closed.emit(false)
		await create_timer(1.0).timeout
	print("EXPEDITION FLOW: %d checks, %d failures" % [checks, failures])
	quit()
