extends SceneTree

const Models = preload("res://scripts/models.gd")

func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	call_deferred("_run")

func _run() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var world: Node3D = main.world
	world.set_process(false)
	var checks := 0
	var failed := 0
	for rank in 7:
		world.clear_level()
		world.rank = rank
		world.dg.generate(912580 + rank)
		world.build_map()
		var floors := 0
		for value in world.dg.grid:
			if value != 0:
				floors += 1
		var rendered: Dictionary = {}
		for child in world.map_root.get_children():
			if child is MultiMeshInstance3D:
				var mesh: Mesh = child.multimesh.mesh
				rendered[mesh] = child.multimesh.instance_count
		for category: Array in [["floor_2m", "floor_ornament_2m"], ["wall_block_2m", "wall_ornament_2m"]]:
			var count := 0
			for piece: String in category:
				var parts := Models.kit_meshes(piece)
				var present := not parts.is_empty()
				for component in parts:
					present = present and rendered.get(component[0], 0) > 0
				checks += 1
				if present:
					count += rendered[parts[0][0]]
				else:
					failed += 1
					printerr("Rank %d has no batch for every component of %s" % [rank, piece])
			checks += 1
			if (count != floors if category[0] == "floor_2m" else count <= 0):
				failed += 1
				printerr("Rank %d has incorrect rendered tile coverage for %s" % [rank, category[0]])
		await process_frame
	print("DUNGEON MAPS: %d checks, %d failures across seven ranks" % [checks, failed])
	main.queue_free()
	await process_frame
	quit(0 if failed == 0 else 1)
