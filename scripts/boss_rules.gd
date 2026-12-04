extends RefCounted
## Campaign-specific arena mechanics. The shared arena runs the actual attack clips and contacts.

const MODELS = preload("res://scripts/models.gd")
const Vfx = preload("res://art/vfx/pack.gd")
const LEVER = preload("res://art/environment/ertostik/interactives/lever.tscn")
const ART := "res://art/environment/ertostik/common/"
const ROTATIONS := {
	"konayak": ["TailSweep", "Lunge", "TailGrab"],
	"kok_buka": ["Charge", "HornSweep", "Charge", "Stomp"],
	"su_perisi": ["WaterBolt", "SirenSong", "WaterBolt", "Charm"],
	"kuldirgish": ["Fade", "Lure", "Spin", "Scare"],
	"albasty": ["GroundPound", "Curse", "Summon", "Slam"],
	"duley_zhyn": ["FireWave", "Summon", "FireWave", "PhaseShift"],
}
const HEALTH := {
	"konayak": 148, "kok_buka": 184, "su_perisi": 218, "kuldirgish": 256, "albasty": 296, "duley_zhyn": 350,
}
const RECOVERY := {
	"konayak": 1.18, "kok_buka": 1.12, "su_perisi": 1.06, "kuldirgish": 1.00, "albasty": .94, "duley_zhyn": .88,
}
const DAMAGE := {
	"TailSweep": 9, "TailGrab": 12, "Lunge": 11, "Charge": 14, "HornSweep": 10, "Stomp": 13,
	"WaterBolt": 8, "SirenSong": 11, "Charm": 9, "Lure": 9, "Spin": 10, "Scare": 10,
	"GroundPound": 14, "Curse": 10, "Slam": 12, "Summon": 10, "FireWave": 13, "PhaseShift": 16,
}
const POST_SPOTS := [Vector3(-6.2, 0, 1.7), Vector3(6.2, 0, -1.1)]
const SLUICE_SPOTS := [Vector3(-5.65, 0, 3.65), Vector3(5.65, 0, 3.65)]
const ANCHOR_SPOTS := [Vector3(-5.6, 0, -1.45), Vector3(5.6, 0, 4.65)]
const LAMP_SPOTS := [Vector3(-5.6, 0, 3.65), Vector3(5.65, 0, 1.7)]
const FIRE_SPOTS := [Vector3(-5.9, 0, -1.1), Vector3(5.9, 0, -1.1), Vector3(4.8, 0, 4.4)]
const JUICE = preload("res://scripts/juice.gd")
const FEEDBACK = preload("res://scripts/combat_feedback.gd")
const RAGE_AT := .4
const ECHO_MODEL := "res://art/characters/enemies/kuldirgish_animated.glb"

var host: Node3D
var id: String
var nodes: Array[Node3D] = []
var lights: Array[OmniLight3D] = []
var decoys: Array[Node3D] = []
var cables: Array[MeshInstance3D] = []
var water: Node3D
var water_channels: Array[Node3D] = []
var labels: Array[Label3D] = []
var used: Array[bool] = []
var sites: Array = []
var opened := 0.0
var reflected := 0
var waypoint := Vector3.ZERO
var path_delay := 0.0
var tide_returned := false
var ward := false
var decoy_active := false
var illusion_cleared := false
var armor_broken := false
var trap_latched := false
var flash_delay := 0.0
var panel: PanelContainer
var title: Label
var detail: Label
var health: ProgressBar
var enraged := false
var rage_glow: Node3D

func _init(chapter: Node3D, enemy: String) -> void:
	host = chapter
	id = enemy
	match id:
		"konayak":
			_label(host.spikes.position + Vector3.UP * .62, "boss_spikes")
		"kok_buka":
			sites = POST_SPOTS
			for pos: Vector3 in sites:
				_place_static(pos, "03_copper_mines/mine_cart.glb", 1.0, "boss_buffer")
		"su_perisi":
			sites = SLUICE_SPOTS
			water = Node3D.new()
			host.geometry.add_child(water)
			for side in [-1.0, 1.0]:
				var channel := Node3D.new()
				water.add_child(channel)
				water_channels.append(channel)
				for x in [4.0, 6.0]:
					for z in [2.8, 4.8]:
						host.load_model(channel, ART + "04_underground_lake/water_tile_2m.glb", Vector3(side * x, .035, z))
			water.hide()
			for i in sites.size():
				var valve: Node3D = host.place_prop(LEVER, sites[i], .85)
				nodes.append(valve)
				valve.activated.connect(_drained.bind(i))
				_label(sites[i] + Vector3.UP * 1.52, "boss_sluice")
		"kuldirgish":
			sites = LAMP_SPOTS
			for pos: Vector3 in sites:
				_place_static(pos, "05_shadow_realm/echo_stone.glb", .86, "boss_resonator")
				_lamp(pos, Color("#aad8ff"))
		"albasty":
			sites = ANCHOR_SPOTS
			for pos: Vector3 in sites:
				_place_static(pos, "06_ancient_prison/chain_anchor.glb", .86, "boss_anchor")
				_lamp(pos, Color("#e59568"))
				var cable: MeshInstance3D = MODELS.box(host.geometry, pos, Vector3(.055, .055, 1.0), Color("#bc8551"))
				cable.hide()
				cables.append(cable)
		"duley_zhyn":
			sites = FIRE_SPOTS
			for pos: Vector3 in sites:
				_place_static(pos, "07_steppe_arena/steppe_menhir.glb", .67, "boss_beacon")
				_lamp(pos, Color("#ffc668"))
	_build_hud()

func reset() -> void:
	opened = 0
	path_delay = 0.0
	armor_broken = false
	illusion_cleared = false
	reflected = 0
	tide_returned = false
	ward = false
	trap_latched = false
	flash_delay = 0
	decoy_active = false
	used.clear()
	for _site in sites:
		used.append(false)
	for label in labels:
		label.hide()
	for i in lights.size():
		lights[i].light_energy = .6 if id == "albasty" else .14
	if id == "su_perisi":
		water.hide()
		for node in nodes:
			node.reset_state(false)
	elif id == "albasty":
		for cable in cables:
			cable.hide()
		for node in nodes:
			node.rotation.z = 0.0
	_clear_decoys()
	panel.hide()
	enraged = false
	if is_instance_valid(rage_glow):
		rage_glow.queue_free()
	rage_glow = null

func clip(index: int) -> String:
	var attacks: Array = ROTATIONS[id]
	if id == "duley_zhyn" and ward:
		attacks = ["FireWave", "PhaseShift", "FireWave", "Summon"]
	return attacks[index % attacks.size()]

func choose_attack(index: int, distance: float) -> String:
	if index == 0:
		return "Fade" if id == "kuldirgish" else clip(0)
	var choice := clip(index)
	match id:
		"konayak":
			if distance > 3.25:
				choice = "Lunge"
		"kok_buka":
			if distance > 3.2:
				choice = "Charge"
			elif not armor_broken and index % 3 == 0:
				choice = "Charge"
			elif distance < 1.9:
				choice = "Stomp"
		"su_perisi":
			choice = "SirenSong" if distance < 2.5 else "WaterBolt"
		"kuldirgish":
			choice = "Spin" if distance < 2.3 else "Lure"
		"albasty":
			choice = "Curse" if distance > 3.0 else "GroundPound"
		"duley_zhyn":
			choice = "Summon" if ward and distance > 3.0 else ("PhaseShift" if distance < 2.0 else "FireWave")
	if choice == host.active_clip:
		choice = clip(index)
		if choice == host.active_clip:
			choice = clip(index+1)
	return choice

func clear_lane(from: Vector3, to: Vector3) -> bool:
	var steps := ceili(from.distance_to(to)/.6)
	for i in range(1,steps):
		if not host.walkable(from.lerp(to,float(i)/steps),.39):
			return false
	return true

func chase_direction(delta: float, to: Vector3) -> Vector3:
	var from: Vector3 = host.foe.body.position
	if clear_lane(from,to):
		path_delay = 0.0
		return from.direction_to(to)
	path_delay -= delta
	if path_delay <= 0.0 or from.distance_to(waypoint) < .28:
		path_delay = .65
		waypoint = _next_step(from,to)
	return from.direction_to(waypoint)

func _next_step(from: Vector3, to: Vector3) -> Vector3:
	var first := Vector2i(roundi(from.x),roundi(from.z))
	var queue: Array[Vector2i] = [first]
	var parents := {first:first}
	var best := first
	var goal := Vector2(to.x,to.z)
	var cursor := 0
	while cursor < queue.size():
		var cell := queue[cursor]
		cursor += 1
		if Vector2(cell).distance_squared_to(goal) < Vector2(best).distance_squared_to(goal):
			best = cell
		if Vector2(cell).distance_to(goal) < 1.0:
			break
		for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.UP]:
			var n: Vector2i = cell+d
			if parents.has(n) or absi(n.x) > 16 or n.y < -9 or n.y > 8:
				continue
			if host.walkable(Vector3(n.x,0,n.y),.44):
				parents[n] = cell
				queue.append(n)
	if best == first:
		return from
	while parents[best] != first:
		best = parents[best]
	return Vector3(best.x,0,best.y)

func health_total() -> int:
	return HEALTH[id]

func half_health() -> int:
	return health_total() >> 1

func recovery_time() -> float:
	return (.72 if id == "duley_zhyn" and host.phase_two else RECOVERY[id]) * (.8 if enraged else 1.0)

func playback_rate() -> float:
	return (.94 if id == "duley_zhyn" and host.phase_two else .86) + (.07 if enraged else 0.0)

func damage_for(attack: String) -> int:
	var rank := ["konayak","kok_buka","su_perisi","kuldirgish","albasty","duley_zhyn"].find(id)
	return int(DAMAGE.get(attack,10)) + 1 + rank*2

func available() -> bool:
	return host.foe and host.foe.hp > 0 and is_instance_valid(host.foe.body) and host.foe.body.visible and host.encounter_started and host.hp > 0

func tick(delta: float) -> void:
	if not available():
		panel.hide()
		return
	opened = maxf(0, opened - delta)
	flash_delay = maxf(0, flash_delay - delta)
	if not enraged and host.foe.hp <= int(health_total() * RAGE_AT):
		_enrage()
	if id == "albasty":
		for i in cables.size():
			_update_cable(i)
	if id == "konayak":
		var trap: Node3D = host.spikes
		var touching: bool = trap.is_active() and _xz_distance(trap.position, host.foe.body.position) <= 1.60
		if touching and not trap_latched:
			trap_latched = true
			armor_broken = true
			_expose(4.4)
		elif _xz_distance(trap.position, host.foe.body.position) > 1.85:
			trap_latched = false
	if id == "su_perisi" and not tide_returned and not used.has(false) and host.foe.hp <= half_health():
		tide_returned = true
		for i in nodes.size():
			used[i] = false
			nodes[i].reset_state(false)
		opened = 0
		_pause_pressure(1.20)
		Vfx.spawn(host.effects, "npc_wave", host.foe.body.global_transform, {"radius": 4.8})
		Sfx.play("magic")
	refresh_hud()

## Phase two: below 40% the boss gets faster, glows with fury and calls two route monsters.
func _enrage() -> void:
	enraged = true
	var body: Node3D = host.foe.body
	Sfx.play("roar")
	JUICE.kick(host.camera, .3)
	Vfx.spawn(host.effects, "heavy_shock", body.global_transform, {"radius": 3.2})
	FEEDBACK.show_damage(host.effects, body.position + Vector3.UP * 1.4, Game.T("boss_enraged"), Color("#ff5a3a"), true)
	rage_glow = Node3D.new()
	body.add_child(rage_glow)
	var light := OmniLight3D.new()
	light.light_color = Color("#ff3a1a")
	light.light_energy = 2.6
	light.omni_range = 4.2
	light.position.y = 1.4
	rage_glow.add_child(light)
	var embers := CPUParticles3D.new()
	embers.amount = 36
	embers.lifetime = 1.1
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	embers.emission_sphere_radius = .8
	embers.direction = Vector3.UP
	embers.initial_velocity_min = .8
	embers.initial_velocity_max = 2.0
	embers.gravity = Vector3(0, .6, 0)
	var mote := SphereMesh.new()
	mote.radius = .05
	mote.height = .1
	embers.mesh = mote
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("#ff6a2a")
	glow.emission_enabled = true
	glow.emission = Color("#ff6a2a")
	glow.emission_energy_multiplier = 4.0
	embers.material_override = glow
	embers.position.y = 1.0
	rage_glow.add_child(embers)
	var route = host.get("approach")
	# Дүлей жын already summons his own servants in phase two
	if id != "duley_zhyn" and route and route.get("pack"):
		route.pack.call_adds()

func movement_factor(at: Vector3) -> float:
	if id == "su_perisi" and available() and absf(at.x) >= 3.0 and at.z >= 1.8 and at.z <= 5.8:
		if not used[0 if at.x < 0 else 1]:
			return .78
	return 1.0

func _update_cable(i: int) -> void:
	var line := cables[i]
	line.visible = not used[i]
	if not line.visible:
		return
	var start: Vector3 = sites[i] + Vector3.UP * .46
	var finish: Vector3 = host.foe.body.position + Vector3.UP * 1.17
	line.global_position = start.lerp(finish, .5)
	line.look_at(finish)
	line.scale = Vector3(1, 1, start.distance_to(finish))

func attack_started(name: String) -> void:
	if id == "kuldirgish" and name == "Fade" and not illusion_cleared:
		_make_decoys()

func attack_finished(name: String) -> void:
	if id == "konayak" and name == "TailGrab":
		opened = maxf(opened, 1.20)
	if id == "kok_buka" and name == "Stomp":
		opened = maxf(opened, 1.05)

func after_charge(before: Vector3) -> bool:
	if id != "kok_buka" or host.active_clip != "Charge":
		return false
	var now: Vector3 = host.foe.body.position
	for stop: Vector3 in sites:
		if _xz_distance(now, stop) <= 1.52:
			armor_broken = true
			_expose(4.6)
			return true
	if before.distance_squared_to(now) < .0000001:
		_expose(1.6)
		return true
	return false

func filter_damage(amount: int) -> int:
	if opened > 0:
		return limit_phase_damage(amount)
	var factor := 1.0
	match id:
		"konayak": factor = 1.0 if armor_broken else .52
		"kok_buka": factor = 1.0 if armor_broken else .44
		"su_perisi": factor = .13 if used.has(false) else 1.0
		"kuldirgish": factor = 0.0 if decoy_active else 1.0
		"albasty": factor = .0 if used.count(true) == 0 else (.42 if used.has(false) else 1.0)
		"duley_zhyn": factor = .12 if ward else 1.0
	if factor < 1.0 and flash_delay <= 0:
		flash_delay = .55
		Vfx.spawn(host.effects, "block_spark", Transform3D(Basis.IDENTITY, host.foe.body.position + Vector3.UP), {"radius": .72})
	return limit_phase_damage(roundi(amount * factor))

func limit_phase_damage(amount: int) -> int:
	if id in ["konayak","kok_buka"] and not armor_broken:
		return mini(amount,maxi(0,host.foe.hp-half_health()))
	if id == "duley_zhyn" and ward:
		return mini(amount,maxi(0,host.foe.hp-ceili(health_total()*.30)))
	if id == "su_perisi" and not tide_returned:
		var next_phase := half_health() + (10 if used.has(false) else 0)
		return mini(amount, maxi(0, host.foe.hp - next_phase))
	if id == "duley_zhyn" and not host.phase_two:
		return mini(amount, maxi(0, host.foe.hp - half_health()))
	return amount

func interact(actor: Node3D) -> bool:
	if not available():
		return false
	if id not in ["su_perisi", "kuldirgish", "duley_zhyn"]:
		return false
	for i in sites.size():
		if _xz_distance(actor.global_position, sites[i]) > 2.05:
			continue
		match id:
			"su_perisi":
				if not used[i] and not nodes[i].is_moving():
					nodes[i].request_state(true, actor)
			"kuldirgish":
				if decoy_active:
					decoy_active = false
					illusion_cleared = true
					_clear_decoys()
					_expose(4.0)
			"duley_zhyn":
				if ward and not used[i]:
					used[i] = true
					lights[i].light_energy = 4.4
					Vfx.spawn(host.effects, "dulei_rage", Transform3D(Basis.IDENTITY, sites[i]), {"radius": .9})
					if not used.has(false):
						_release_final_ward()
		refresh_hud()
		return true
	return false

func hit_anchors() -> void:
	if id != "albasty" or not available() or host.action != "Heavy_Attack":
		return
	for i in sites.size():
		if used[i] or not host.within_swing(sites[i]):
			continue
		used[i] = true
		nodes[i].rotation.z = -.33 if i == 0 else .33
		lights[i].light_energy = .05
		cables[i].hide()
		Vfx.spawn(host.effects, "heavy_shock", Transform3D(Basis.IDENTITY, sites[i]), {"radius": 1.0})
		Sfx.play("quake")
		if not used.has(false):
			_expose(4.0)
		refresh_hud()

func start_final_ward() -> void:
	ward = true
	reflected = 0
	opened = 0
	_pause_pressure(1.45)
	refresh_hud()

func reflect() -> void:
	if not ward:
		return
	reflected += 1
	if reflected >= 2:
		_release_final_ward()
	refresh_hud()

func _release_final_ward() -> void:
	ward = false
	_expose(4.1)
	Vfx.spawn(host.effects, "block_spark", host.foe.body.global_transform, {"radius": 2.1})

func _drained(_actor: Node3D, i: int) -> void:
	used[i] = true
	Vfx.spawn(host.effects, "npc_water", Transform3D(Basis.IDENTITY, sites[i]), {"radius": 1.2})
	if not used.has(false):
		_expose(3.9)
	refresh_hud()

func _pause_pressure(seconds: float) -> void:
	host.foe.attack_time = -1.0
	host.foe.recover = seconds
	host.charge_remaining = 0
	host.contact_checks.clear()
	host.enemy_cues.cancel()
	host.play(host.foe.player, "Idle")

func _expose(seconds: float) -> void:
	opened = maxf(opened, seconds)
	_pause_pressure(opened + recovery_time())
	if host.foe.player and host.foe.player.has_animation("Stunned"):
		host.play(host.foe.player, "Stunned")
	Vfx.spawn(host.effects, "block_spark", Transform3D(Basis.IDENTITY, host.foe.body.position + Vector3.UP), {"radius": 1.35})
	Sfx.play("crit")
	refresh_hud()

func _make_decoys() -> void:
	if decoy_active:
		return
	decoy_active = true
	for pos: Vector3 in [Vector3(-3.2, 0, 1.3), Vector3(3.2, 0, .6)]:
		var echo: Node3D = host.load_model(host.geometry, ECHO_MODEL, pos)
		if echo:
			decoys.append(echo)
			echo.scale *= .9
			host.face(echo, host.hero.position - pos)
			host.play(host.animation_player(echo), "Spin")
		Vfx.spawn(host.effects, "ghost_illusion", Transform3D(Basis.IDENTITY, pos), {"radius": 1.1})

func _clear_decoys() -> void:
	for item in decoys:
		if is_instance_valid(item):
			item.hide()
			item.queue_free()
	decoys.clear()

func finish() -> void:
	_clear_decoys()
	for label in labels:
		label.hide()
	if water:
		water.hide()
	for cable in cables:
		cable.hide()
	panel.hide()

func _xz_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))

func _place_static(at: Vector3, asset: String, size: float, key: String) -> void:
	var prop: Node3D = host.load_model(host.geometry, ART + asset, at)
	if not prop:
		prop = MODELS.box(host.geometry, at + Vector3.UP * .55, Vector3(.70, 1.1, .74), Color("#887555"))
	prop.scale *= size
	nodes.append(prop)
	_label(at + Vector3.UP * 1.59, key)

func _lamp(at: Vector3, color: Color) -> void:
	var light := OmniLight3D.new()
	light.position = at + Vector3.UP * 1.55
	light.light_color = color
	light.omni_range = 4.7
	light.light_energy = .5
	host.geometry.add_child(light)
	lights.append(light)

func _label(at: Vector3, key: String) -> void:
	var label := Label3D.new()
	label.position = at
	label.text = Game.T(key)
	label.font_size = 31
	label.outline_size = 10
	label.pixel_size = .008
	label.modulate = Color("#f8dba9")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	host.geometry.add_child(label)
	labels.append(label)

func _build_hud() -> void:
	panel = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := StyleBoxFlat.new()
	theme.bg_color = Color("#19212bed")
	theme.border_color = Color("#a98b5f")
	theme.set_border_width_all(1)
	theme.set_corner_radius_all(7)
	theme.content_margin_left = 14
	theme.content_margin_right = 14
	theme.content_margin_top = 9
	theme.content_margin_bottom = 9
	panel.add_theme_stylebox_override("panel", theme)
	host.bar.box.get_parent().add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = -560
	panel.offset_right = -20
	panel.offset_bottom = -18
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	panel.add_child(col)
	title = Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#ffe2b1"))
	col.add_child(title)
	health = ProgressBar.new()
	health.show_percentage = false
	health.custom_minimum_size.y = 7
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#c66c63")
	fill.set_corner_radius_all(3)
	health.add_theme_stylebox_override("fill", fill)
	col.add_child(health)
	detail = Label.new()
	detail.custom_minimum_size.x = 435
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.add_theme_font_size_override("font_size", 14)
	col.add_child(detail)
	panel.hide()

func refresh_hud() -> void:
	if not available():
		panel.hide()
		return
	for i in labels.size():
		labels[i].visible = id != "duley_zhyn" or ward
		labels[i].modulate.a = .36 if i < used.size() and used[i] else 1.0
	if water:
		water.visible = used.has(false)
		for i in water_channels.size():
			water_channels[i].visible = not used[i]
	title.text = "%s · %d / %d" % [Game.T("boss_name_" + id), host.foe.hp, health_total()]
	health.max_value = health_total()
	health.value = host.foe.hp
	var key := "boss_hint_" + id
	var args: Array = []
	if opened > 0.0:
		key = "boss_open"
		args = [opened]
	elif armor_broken or illusion_cleared or (id in ["su_perisi", "albasty"] and not used.has(false)):
		key = "boss_breakthrough"
	elif id in ["su_perisi", "albasty"]:
		if id == "su_perisi" and tide_returned:
			key = "boss_tide_again"
		args = [used.count(true)]
	elif id == "duley_zhyn" and ward:
		key = "boss_final_ward"
		args = [used.count(true), reflected]
	elif id == "kuldirgish" and decoy_active:
		key = "boss_echo_now"
	detail.text = Game.T(key, args)
	panel.show()
