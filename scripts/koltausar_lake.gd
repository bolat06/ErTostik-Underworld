extends "res://scripts/rescue_chapter.gd"
## Chapter four: Su Perisi guards Koltausar at the underground lake.
## New obstacle: deep water in the entry corridor slows Er Tostik down.

const LAKE := "res://art/environment/ertostik/common/04_underground_lake/"
const WATER_Z := Vector2(4.5, 6.9)  # deep water band in the south corridor
const SOLID := [Vector3(-3.0, 0, 0), Vector3(3.0, 0, 0), Vector3(-1.65, 0, -3.25), Vector3(1.65, 0, -3.25)]


func ally() -> String:
	return "koltausar"


func enemy() -> String:
	return "su_perisi"


func text_key() -> String:
	return "koltausar"


func in_water(at: Vector3) -> bool:
	return at.z > WATER_Z.x and at.z < WATER_Z.y


func speed_bonus() -> float:
	var speed := super.speed_bonus()
	return speed * .55 if hero and in_water(hero.position) else speed


func decorate() -> void:
	for z in [5.1, 6.3]:
		var water := object_at(Vector3(0, .06, z), LAKE + "water_tile_2m.glb")
		water.scale = Vector3(1.2, 1, .7)
	object_at(SOLID[0], LAKE + "water_basin.glb")
	object_at(SOLID[1], LAKE + "water_basin.glb")
	object_at(SOLID[2], LAKE + "wave_totem.glb")
	object_at(SOLID[3], LAKE + "wave_totem.glb")
	for point: Vector3 in [Vector3(0, 1.2, 5.7), Vector3(0, 2.2, 0)]:
		var shimmer := OmniLight3D.new()
		shimmer.position = point
		shimmer.light_color = Color("#5fd0e6")
		shimmer.light_energy = 1.3
		shimmer.omni_range = 4.6
		geometry.add_child(shimmer)
	tint(Color("#0b1a22"), Color("#7fc4d6"), .55)


func walkable(at: Vector3, radius: float) -> bool:
	for point: Vector3 in SOLID:
		if Vector2(at.x, at.z).distance_to(Vector2(point.x, point.z)) < radius + .55:
			return false
	return super.walkable(at, radius)


func approach_style() -> String:
	return "lake"
