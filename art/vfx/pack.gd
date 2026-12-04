extends RefCounted
## Public API for the pack. Preload this script in your controller.

const INSTANCE = preload("res://art/vfx/effect.tscn")
static var catalog: Dictionary = {}


static func data() -> Dictionary:
	if catalog.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/vfx/manifest.json"))
		if parsed is Dictionary:
			catalog = parsed
	return catalog


static func binding(actor: String, clip: String) -> Dictionary:
	return data().get("animations", {}).get(actor, {}).get(clip, {})


static func spawn(parent: Node3D, effect_id: String, world_transform: Transform3D,
		options: Dictionary = {}) -> Node3D:
	var preset: Dictionary = data().get("effects", {}).get(effect_id, {})
	if not is_instance_valid(parent) or not parent.is_inside_tree() or preset.is_empty():
		return null
	var effect := INSTANCE.instantiate() as Node3D
	effect.set_meta("vfx_id", effect_id)
	parent.add_child(effect)
	effect.top_level = not bool(options.get("follow_parent", false))
	effect.global_transform = Transform3D(world_transform.basis.orthonormalized(), world_transform.origin)
	effect.setup(preset, options)
	return effect
