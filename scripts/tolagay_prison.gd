extends "res://scripts/rescue_chapter.gd"
## Chapter six: Толағайдың түрмесі. Albasty guards the sealed prison.
## After the rescue Tolagay tells his story (Жертва, Свидетель, Алиби, Наследник)
## and lends his strike: E once per fight (see combat_arena.tolagay_strike).

const PRISON := "res://art/environment/ertostik/common/06_ancient_prison/"
const TALK_LINES := 3
const SOLID := [Vector3(-3.05, 0, -1.2), Vector3(3.05, 0, -1.2), Vector3(-3.0, 0, 1.6), Vector3(3.0, 0, 1.6)]

var talk_index := -1


func ally() -> String:
	return "tolagay"


func enemy() -> String:
	return "albasty"


func text_key() -> String:
	return "tolagay"


func rescue() -> void:
	super.rescue()
	talk_index = 0
	update_hud()


func interact() -> void:
	if rescued and talk_index >= 0 and talk_index < TALK_LINES and hp > 0:
		talk_index += 1
		Sfx.play("click")
		update_hud()
		return
	super.interact()


func update_hud() -> void:
	if rescued and gate_open and talk_index >= 0 and talk_index < TALK_LINES:
		hint.text = Game.T("tolagay_talk_%d" % (talk_index + 1)) + "\n" + Game.T("cave_dialogue_next")
		hp_text.text = Game.T("cave_hp", [hp, MAX_HP])
		hp_bar.value = hp
		if bar:
			bar.say(Game.T("tolagay_talk_%d" % (talk_index + 1)))
		return
	if bar:
		bar.quiet()
	super.update_hud()


func decorate() -> void:
	object_at(CAGE + Vector3(0, .02, 0), PRISON + "prison_seal.glb")
	object_at(SOLID[0], PRISON + "chain_anchor.glb").rotation.y = PI * .5
	object_at(SOLID[1], PRISON + "chain_anchor.glb").rotation.y = -PI * .5
	object_at(SOLID[2], PRISON + "broken_pillar.glb")
	object_at(SOLID[3], PRISON + "broken_pillar.glb").rotation.y = PI
	var totem := object_at(Vector3(.85, 0, 6.3), PRISON + "bull_totem.glb")
	totem.scale = Vector3.ONE * .7
	totem.rotation.y = -PI * .5
	var seal_glow := OmniLight3D.new()
	seal_glow.position = CAGE + Vector3(0, .5, 1.3)
	seal_glow.light_color = Color("#ff6a4d")
	seal_glow.light_energy = 1.4
	seal_glow.omni_range = 3.0
	geometry.add_child(seal_glow)
	tint(Color("#0e1119"), Color("#8f9fc0"), .46)


func walkable(at: Vector3, radius: float) -> bool:
	for point: Vector3 in SOLID:
		if Vector2(at.x, at.z).distance_to(Vector2(point.x, point.z)) < radius + .6:
			return false
	if absf(at.x - .85) < .45 + radius and absf(at.z - 6.3) < .62 + radius:
		return false
	return super.walkable(at, radius)


func approach_style() -> String:
	return "prison"
