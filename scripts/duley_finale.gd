extends "res://scripts/story_encounter.gd"
## Финал кампании. Маяки и рикошеты разрушают огненный щит.

const STEPPE := "res://art/environment/ertostik/common/07_steppe_arena/"
const NPC_DIR := "res://art/characters/npc/"
const BOSS_HP := 150
const PHASE_HP := 75
const PHASE_RECOVER := .3
const RICOCHET_DAMAGE := 1
const SUN_GATE := Vector3(0, 0, -9.35)
const ALLY_SPOTS := {
	"zhelayak": Vector3(-3.05, 0, 3.05), "koltausar": Vector3(3.05, 0, 3.05),
	"sakkulak": Vector3(-3.05, 0, -3.05), "tolagay": Vector3(3.05, 0, -3.05),
}
const BRAZIERS := [Vector3(-3.15, 0, 0), Vector3(3.15, 0, 0)]

var phase_two := false
var victory := false
var ricochets := 0
var ricochet_time := 0.0
var allies: Dictionary = {}
## «Жын ақылы»: the demon's learning brain (boss_mind.gd) and its HUD.
var mind := BOSS_MIND.new()
var counter := ""
var think := 0.0
var mind_layer: CanvasLayer
var mind_panel: PanelContainer
var mind_bars := {}
var mind_values := {}
var mind_roll: Label
var mind_range: Label
var mind_answer: Label
var mind_tactic: Label
var mind_banner: Label
var shield_flash := 0.0


func _ready() -> void:
	setup_combat()
	build_ui()
	enemy_id = "duley_zhyn"
	for clip: String in ["FireWave", "Summon", "FireWave", "PhaseShift"]:
		attack_choices.append(clip)
	retry_fight()
	update_camera(1.0)


func retry_fight() -> void:
	counter = ""
	think = 1.0
	phase_two = false
	victory = false
	ricochets = 0
	ricochet_time = 0.0
	super.retry_fight()
	if not boss_rules:
		foe.hp = BOSS_HP
	for id: String in allies:
		play(allies[id].player, "Guard" if allies[id].player and allies[id].player.has_animation("Guard") else "Idle")
	tint(Color("#1b1012"), Color("#c98a70"), .5)
	update_hud()


func step_fight(delta: float) -> void:
	if ricochet_time > 0.0:
		ricochet_time = maxf(0.0, ricochet_time - delta)
		if ricochet_time == 0.0:
			update_hud()
	super.step_fight(delta)
	if foes.is_empty() or not foe or foe.hp <= 0:
		return
	shield_flash = maxf(0.0, shield_flash - delta)
	if encounter_started and expanded_story and hp > 0:
		think -= delta
		if think <= 0.0:
			think = 3.0
			rethink()
		# keeps-away habit: he closes the gap faster between attacks
		var gap := hero.position - foe.body.position
		gap.y = 0
		if mind.range_habit() == "far" and foe.attack_time < 0.0 and gap.length() > 3.2 and (not boss_rules or boss_rules.opened <= 0):
			move_body(foe.body, gap.normalized() * delta * 1.5, .38)
	if not phase_two and foe.hp <= (boss_rules.half_health() if boss_rules else PHASE_HP):
		enter_phase_two()
	if not boss_rules and phase_two and foe.attack_time < 0.0:
		foe.recover = minf(foe.recover, PHASE_RECOVER)


# ------------------------------------------------------------------ «Жын ақылы»

func learn(kind: String) -> void:
	if foe and is_instance_valid(foe.body) and foe.hp > 0 and encounter_started:
		mind.record_live(kind)
	else:
		BOSS_MIND.record(kind)


## Re-read the player's style; a new favourite attack gets a new counter and a banner.
func rethink() -> void:
	var next := mind.favourite()
	if next != counter:
		counter = next
		if not counter.is_empty():
			var share := roundi(mind.share(counter) * 100.0)
			announce(Game.T("mind_learned", [Game.T("mind_" + counter), share]) + "\n" + Game.T("mind_switch"))
			Sfx.play("roar", -6.0, 1.25)
			Vfx.spawn(effects, "dulei_rage", Transform3D(Basis.IDENTITY, foe.body.position), {"radius": 1.4})
	refresh_mind()


func filtered_foe_damage(target: Foe, amount: int) -> int:
	var damage := super.filtered_foe_damage(target, amount)
	if target != foe or damage <= 0 or not expanded_story:
		return damage
	var factor := mind.damage_factor(hit_source(), counter)
	if factor < 1.0:
		damage = maxi(1, roundi(damage * factor))
		if shield_flash <= 0.0:
			shield_flash = .7
			Vfx.spawn(effects, "block_spark", Transform3D(Basis.IDENTITY, foe.body.position + Vector3.UP * 1.1), {"radius": 1.0})
			CombatFeedback.show_damage(effects, foe.body.position + Vector3.UP * 1.6, Game.T("mind_shield") + " −40%", Color("#b99cff"))
	return damage


## Fire waves are aimed where the player habitually rolls.
func strike_target() -> Vector3:
	var side := mind.roll_side()
	if not expanded_story or side == 0 or active_clip != "FireWave":
		return hero.position
	var to := foe.body.position - hero.position
	to.y = 0
	if to.length() < .2:
		return hero.position
	var left := Vector3.UP.cross(to).normalized()
	var lead := hero.position + (left if side < 0 else -left) * 1.3
	return lead if walkable(lead, .3) else hero.position


## Hero who hugs the demon gets the close fire burst more often.
func next_clip() -> String:
	var clip := super.next_clip()
	if expanded_story and mind.range_habit() == "near" and (not boss_rules or not boss_rules.ward) \
			and hero.position.distance_to(foe.body.position) < 2.7:
		return "PhaseShift"
	return clip


func build_mind_hud() -> void:
	mind_layer = CanvasLayer.new()
	mind_layer.layer = 7
	add_child(mind_layer)
	mind_panel = PanelContainer.new()
	mind_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#140d18e8")
	style.border_color = Color("#9a6bd6")
	style.set_border_width_all(1)
	style.border_width_left = 3
	style.set_corner_radius_all(8)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	mind_panel.add_theme_stylebox_override("panel", style)
	mind_layer.add_child(mind_panel)
	# left column, between the chapter card and the hero's health panel
	mind_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	mind_panel.offset_left = 20
	mind_panel.offset_right = 262
	mind_panel.offset_top = 132
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	mind_panel.add_child(col)
	var head := Label.new()
	head.text = Game.T("mind_title")
	head.add_theme_font_size_override("font_size", 14)
	head.add_theme_color_override("font_color", Color("#d9b8ff"))
	col.add_child(head)
	var sub := Label.new()
	sub.text = Game.T("mind_sub")
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", Color("#9d8bb0"))
	col.add_child(sub)
	for kind in BOSS_MIND.KINDS:
		var row := HBoxContainer.new()
		col.add_child(row)
		var caption := Label.new()
		caption.text = Game.T("mind_" + kind)
		caption.custom_minimum_size.x = 86
		caption.add_theme_font_size_override("font_size", 12)
		caption.add_theme_color_override("font_color", Color("#d6cbe2"))
		row.add_child(caption)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = 100
		bar.custom_minimum_size = Vector2(90, 9)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var back := StyleBoxFlat.new()
		back.bg_color = Color("#2a2233")
		back.set_corner_radius_all(3)
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("#9a6bd6")
		fill.set_corner_radius_all(3)
		bar.add_theme_stylebox_override("background", back)
		bar.add_theme_stylebox_override("fill", fill)
		row.add_child(bar)
		var value := Label.new()
		value.custom_minimum_size.x = 40
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.add_theme_font_size_override("font_size", 12)
		value.add_theme_color_override("font_color", Color("#efe3ff"))
		row.add_child(value)
		mind_bars[kind] = bar
		mind_values[kind] = value
	mind_roll = _mind_line(col, 12, Color("#c8bcd6"))
	mind_range = _mind_line(col, 12, Color("#c8bcd6"))
	mind_answer = _mind_line(col, 12, Color("#ffcf7a"))
	mind_tactic = _mind_line(col, 11, Color("#ff9e7a"))
	mind_banner = Label.new()
	mind_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mind_banner.add_theme_font_size_override("font_size", 24)
	mind_banner.add_theme_color_override("font_color", Color("#e7cfff"))
	mind_banner.add_theme_color_override("font_outline_color", Color("#1a0d24"))
	mind_banner.add_theme_constant_override("outline_size", 9)
	if Game.font:
		mind_banner.add_theme_font_override("font", Game.font)
	mind_layer.add_child(mind_banner)
	mind_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	mind_banner.offset_left = -420
	mind_banner.offset_right = 420
	mind_banner.offset_top = 110
	mind_banner.modulate.a = 0.0
	mind_panel.hide()


func _mind_line(col: VBoxContainer, size: int, color: Color) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 230
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	col.add_child(label)
	return label


func refresh_mind() -> void:
	if not is_instance_valid(mind_panel):
		return
	var fighting := expanded_story and encounter_started and not victory and foe and foe.hp > 0
	mind_panel.visible = fighting
	if not fighting:
		return
	for kind in BOSS_MIND.KINDS:
		var pct := roundi(mind.share(kind) * 100.0)
		mind_bars[kind].value = pct
		mind_values[kind].text = "%d%%" % pct
		mind_bars[kind].modulate = Color(1.4, 1.1, .7) if kind == counter else Color.WHITE
	var side := mind.roll_side()
	mind_roll.text = "%s: %s" % [Game.T("mind_roll"), Game.T("mind_none") if side == 0 else "%s %d%%" % [Game.T("mind_left" if side < 0 else "mind_right"), roundi(mind.side_share() * 100.0)]]
	var habit := mind.range_habit()
	mind_range.text = "%s: %s" % [Game.T("mind_range"), Game.T("mind_none") if habit.is_empty() else "%s %d%%" % [Game.T("mind_" + habit), roundi(mind.range_share() * 100.0)]]
	mind_answer.text = Game.T("mind_watching") if counter.is_empty() else Game.T("mind_answer_" + counter)
	var tactics: Array[String] = []
	if side != 0:
		tactics.append(Game.T("mind_lead", [Game.T("mind_left" if side < 0 else "mind_right")]))
	if habit == "far":
		tactics.append(Game.T("mind_chase"))
	elif habit == "near":
		tactics.append(Game.T("mind_burst"))
	mind_tactic.text = "\n".join(tactics)
	mind_tactic.visible = not tactics.is_empty()


func announce(text: String) -> void:
	if not is_instance_valid(mind_banner):
		return
	mind_banner.text = text
	var t := mind_banner.create_tween()
	t.tween_property(mind_banner, "modulate:a", 1.0, .25)
	t.tween_interval(2.8)
	t.tween_property(mind_banner, "modulate:a", 0.0, .6)


## Second phase: Duley Zhyn rages, the hall turns red and Tolagay strikes once on his own.
func enter_phase_two() -> void:
	phase_two = true
	Vfx.spawn(effects, "dulei_rage", Transform3D(Basis.IDENTITY, foe.body.position), {"radius": 2.4})
	Sfx.play("roar")
	tint(Color("#2a0c0c"), Color("#ff7058"), .62)
	if not expanded_story and tolagay_strike():
		tolagay_ready = true
	if boss_rules and foe.hp > 0:
		boss_rules.start_final_ward()
	update_hud()


## «Рикошет»: rolling through an attack sends it back to the boss.
func tick_contacts(delta: float) -> void:
	if evading() and hp > 0 and not foes.is_empty() and foe and foe.hp > 0:
		for contact in contact_checks:
			var elapsed := float(contact.elapsed)
			if not contact.hit and overlaps(contact, elapsed, elapsed + delta):
				contact.hit = true
				ricochet()
				break
	super.tick_contacts(delta)


func ricochet() -> void:
	ricochets += 1
	ricochet_time = 1.4
	Vfx.spawn(effects, "block_spark", Transform3D(Basis.IDENTITY, hero.position + Vector3.UP), {})
	Sfx.play("crit")
	# Auction item «Желбағар»: +1 ricochet damage.
	var damage := 7 if boss_rules else RICOCHET_DAMAGE
	if boss_rules:
		boss_rules.reflect()
	if Game.data.items.has("weathervane"):
		damage += 1
	if boss_rules:
		damage = boss_rules.limit_phase_damage(damage)
	foe.hp = maxi(0, foe.hp - damage)
	impact(foe.body.position)
	if foe.hp == 0:
		remove_foe(foe)
	update_hud()


func remove_foe(opponent: Foe) -> void:
	super.remove_foe(opponent)
	celebrate()


## Victory scene: Er Tostik raises his sword, the batyrs thank him, dawn light.
func celebrate() -> void:
	victory = true
	cues.cancel()
	action = "Victory"
	action_rate = 1.0
	action_time = 0.0
	action_length = 2.4
	damage_from = -1.0
	damage_to = -1.0
	play(hero_player, "Victory")
	if expanded_story:
		var rank := 0
		for id: String in SUMMON_IDS:
			if not Game.data.freed.has(id):
				continue
			var runner := actor_at(Vector3(-.37 if rank%2 == 0 else .37,0,3.8+rank*1.2))
			face(runner,Vector3.FORWARD)
			var model := load_model(runner,NPC_DIR+id+"_animated.glb",Vector3.ZERO)
			var ap := animation_player(model)
			play(ap,"Run" if ap and ap.has_animation("Run") else "Walk")
			var walk := runner.create_tween()
			walk.tween_property(runner,"position:z",-9.3,4.1+rank*.35)
			walk.tween_callback(runner.queue_free)
			rank += 1
	for id: String in allies:
		var body: Node3D = allies[id].body
		face(body, hero.position - body.position)
		if allies[id].player:
			play(allies[id].player, "Thank")
			allies[id].player.queue("Idle")
	Vfx.spawn(effects, "npc_rescue", Transform3D(Basis.IDENTITY, SUN_GATE), {"radius": 1.6})
	Sfx.play("levelup")
	tint(Color("#f2b98a"), Color("#fff0d0"), .9)
	update_hud()


func interact() -> void:
	if boss_rules and boss_rules.interact(hero_contact):
		return
	if hp > 0 and approach and approach.interact(hero_contact):
		return
	if hp <= 0:
		retry_fight()
	elif victory and near(EXIT_MARK, 1.45):
		exit(true)


func build_floor() -> void:
	super.build_floor()
	var sun := object_at(SUN_GATE, STEPPE + "final_sun_gate.glb")
	if sun:
		sun.scale = Vector3.ONE * .8
	for point: Vector3 in BRAZIERS:
		object_at(point, STEPPE + "fire_brazier.glb").scale = Vector3.ONE * .7
		var fire := OmniLight3D.new()
		fire.position = point + Vector3.UP * 1.6
		fire.light_color = Color("#ff8a3d")
		fire.light_energy = 1.5
		fire.omni_range = 4.2
		geometry.add_child(fire)
	for point: Vector3 in [Vector3(-2.3, 0, 6.4), Vector3(2.3, 0, 7.6)]:
		object_at(point, STEPPE + "steppe_menhir.glb").rotation.y = point.x
	for id: String in ALLY_SPOTS:
		if expanded_story:
			break
		if not Game.data.freed.has(id):
			continue
		var body := actor_at(ALLY_SPOTS[id])
		face(body, -body.position)
		var model := load_model(body, NPC_DIR + id + "_animated.glb", Vector3.ZERO)
		if not model:
			Models.box(body, Vector3.UP * .9, Vector3(.45, 1.8, .4), Color("#6fb5c9"))
		allies[id] = {"body": body, "player": animation_player(model)}


## Copy of the camera environment, recoloured per phase.
func tint(background: Color, ambient: Color, energy: float) -> void:
	var environment := camera.environment.duplicate() as Environment
	environment.background_color = background
	environment.ambient_light_color = ambient
	environment.ambient_light_energy = energy
	camera.environment = environment


func walkable(at: Vector3, radius: float) -> bool:
	for point: Vector3 in BRAZIERS:
		if Vector2(at.x, at.z).distance_to(Vector2(point.x, point.z)) < radius + .38:
			return false
	for id: String in allies:
		var spot: Vector3 = ALLY_SPOTS[id]
		if Vector2(at.x, at.z).distance_to(Vector2(spot.x, spot.z)) < radius + .3:
			return false
	return super.walkable(at, radius)


func build_ui() -> void:
	build_chapter_hud("duley_title")
	build_mind_hud()


func update_hud() -> void:
	if hp <= 0:
		hint.text = Game.T("dark_cave_retry")
	elif victory:
		hint.text = Game.T("duley_victory")
	elif encounter_started:
		var text := Game.T("duley_phase2" if phase_two else "duley_combat", [foe.hp, BOSS_HP])
		hint.text = text
		if boss_rules:
			hint.text = Game.T("boss_final_rage") if phase_two else text.get_slice("\n", 1)
		if ricochet_time > 0.0:
			hint.text = Game.T("duley_ricochet") + "\n" + hint.text
	else:
		hint.text = Game.T("duley_entry")
	hp_text.text = hp_line()
	hp_bar.value = hp
	refresh_mind()


func approach_style() -> String:
	return "surface"
