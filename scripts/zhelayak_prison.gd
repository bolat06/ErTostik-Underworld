extends "res://scripts/rescue_chapter.gd"
## Chapter three: Kok Buka guards the cage of Zhelayak (speed bonus).
## Флюгер: the wind vane at the entry points north, to the prisoner.

const VANE := Vector3(-.8, 0, 6.2)


func ally() -> String:
	return "zhelayak"


func enemy() -> String:
	return "kok_buka"


func text_key() -> String:
	return "zhelayak"


func decorate() -> void:
	var vane := object_at(VANE, "res://art/environment/ertostik/common/01_caves/wind_vane.glb")
	vane.rotation.y = PI * .5
	var spin := vane.create_tween().set_loops()
	spin.tween_property(vane, "rotation:y", PI * .5 + .35, 1.6).set_trans(Tween.TRANS_SINE)
	spin.tween_property(vane, "rotation:y", PI * .5 - .35, 1.6).set_trans(Tween.TRANS_SINE)
	tint(Color("#101626"), Color("#8fa6d8"), .5)


func approach_style() -> String:
	return "mine"
