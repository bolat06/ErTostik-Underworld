extends "res://scripts/rescue_chapter.gd"
## Chapter five: Саққұлақ құпиясы. Spike traps, a hidden ghost (Kuldirgish)
## that climbs out of the shadow Инкубатор, and a rune lock on the gate:
## Дешифровка — press the three rune stones in the right Алгоритм order.

const SHADOW := "res://art/environment/ertostik/common/05_shadow_realm/"
const TRAPS := [5.0, 6.6]          # z of the spike plates in the entry corridor
const TRAP_PERIOD := 2.4
const TRAP_UP := 1.0               # spikes stay up for the last second of a cycle
const TRAP_DAMAGE := 15
const INCUBATOR := Vector3(-2.95, 0, .3)
const DECODER := Vector3(2.75, 0, .3)
const RUNE_ORDER := [1, 0, 2]      # gold → blue → red
const RUNE_COLORS := [Color("#62a8ff"), Color("#ffc35a"), Color("#ff5d5d")]

var trap_time := 0.0
var trap_hit := false
const SPIKE_SCENE = preload("res://art/environment/ertostik/interactives/spike_trap.tscn")
var spike_props: Array[Props] = []
var rune_lights: Array[OmniLight3D] = []
var rune_input: Array[int] = []
var puzzle_active := false


func ally() -> String:
	return "sakkulak"


func enemy() -> String:
	return "kuldirgish"


func text_key() -> String:
	return "sakkulak"


# ------------------------------------------------------------ traps

func spikes_raised() -> bool:
	return fmod(trap_time, TRAP_PERIOD) >= TRAP_PERIOD - TRAP_UP


func on_trap(at: Vector3) -> bool:
	for z: float in TRAPS:
		if absf(at.z - z) < .9 and absf(at.x) < .95:
			return true
	return false


func tick_traps(delta: float) -> void:
	var was_up := spikes_raised()
	trap_time += delta
	var up := spikes_raised()
	if up != was_up:
		for prop in spike_props:
			prop.request_state(up)
		if up:
			trap_hit = false
			Sfx.play("hit", -8.0)
	if up and not trap_hit and hp > 0 and action != "Dodge_Roll" and on_trap(hero.position):
		trap_hit = true
		take_arena_damage(TRAP_DAMAGE)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	tick_traps(delta)


# ------------------------------------------------------------ hidden guard

func retry_fight() -> void:
	super.retry_fight()
	puzzle_active = false
	trap_time = 0.0
	trap_hit = false
	for prop in spike_props:
		prop.reset_state(false)
	rune_input.clear()
	light_runes()
	if foe and is_instance_valid(foe.body):
		foe.body.position = INCUBATOR + Vector3(.95, 0, 0)
		foe.body.visible = false


func step_fight(delta: float) -> void:
	var waiting := not encounter_started
	super.step_fight(delta)
	if waiting and encounter_started and foe and is_instance_valid(foe.body):
		foe.body.visible = true
		Vfx.spawn(effects, "ghost_illusion", Transform3D(Basis.IDENTITY, foe.body.position), {"radius": 1.0})
		Sfx.play("roar", -4.0)


func remove_foe(opponent: Foe) -> void:
	super.remove_foe(opponent)
	if expanded_story:
		return
	# The rune lock keeps the gate shut until the stones are decoded.
	gate_open = false
	gate.reset_state(false)
	exit_marker.hide()
	puzzle_active = true
	update_hud()


# ------------------------------------------------------------ rune puzzle

func rune_point(index: int) -> Vector3:
	return DECODER + Vector3(-.75, 0, (index - 1) * .55)


func nearest_rune() -> int:
	var best := -1
	var best_d := 1.15
	for i in 3:
		var d := Vector2(hero.position.x, hero.position.z).distance_to(Vector2(rune_point(i).x, rune_point(i).z))
		if d < best_d:
			best = i
			best_d = d
	return best


func press_rune(index: int) -> void:
	rune_input.append(index)
	var step := rune_input.size() - 1
	if rune_input[step] != RUNE_ORDER[step]:
		rune_input.clear()
		Sfx.play("down")
		hint.text = Game.T("sakkulak_wrong")
		light_runes()
		return
	Sfx.play("ping")
	light_runes()
	if rune_input.size() == RUNE_ORDER.size():
		puzzle_active = false
		open_gate()
		exit_marker.position = RESCUE_MARK + Vector3.UP * .075
		Vfx.spawn(effects, "npc_rescue", Transform3D(Basis.IDENTITY, GATE), {"radius": .8})
		Sfx.play("portal")
	update_hud()


func light_runes() -> void:
	for i in rune_lights.size():
		rune_lights[i].light_energy = 2.4 if rune_input.has(i) else .55


func interact() -> void:
	if puzzle_active and hp > 0:
		var index := nearest_rune()
		if index >= 0:
			press_rune(index)
		return
	super.interact()


# ------------------------------------------------------------ level

func decorate() -> void:
	for z: float in TRAPS:
		spike_props.append(place_prop(SPIKE_SCENE, Vector3(0, 0, z), .93))
	var incubator := object_at(INCUBATOR, SHADOW + "monster_incubator.glb")
	incubator.rotation.y = PI * .5
	var pulse := OmniLight3D.new()
	pulse.position = INCUBATOR + Vector3(.4, 1.2, 0)
	pulse.light_color = Color("#b06bff")
	pulse.omni_range = 3.2
	geometry.add_child(pulse)
	var beat := pulse.create_tween().set_loops()
	beat.tween_property(pulse, "light_energy", 2.2, .9).set_trans(Tween.TRANS_SINE)
	beat.tween_property(pulse, "light_energy", .5, .9).set_trans(Tween.TRANS_SINE)
	var decoder := object_at(DECODER, SHADOW + "rune_decoder.glb")
	decoder.rotation.y = -PI * .5
	for i in 3:
		var rune := OmniLight3D.new()
		rune.position = rune_point(i) + Vector3(.45, 1.15, 0)
		rune.light_color = RUNE_COLORS[i]
		rune.omni_range = 1.4
		geometry.add_child(rune)
		rune_lights.append(rune)
	light_runes()
	tint(Color("#120d1c"), Color("#a08cc8"), .48)


func walkable(at: Vector3, radius: float) -> bool:
	if Vector2(at.x, at.z).distance_to(Vector2(INCUBATOR.x, INCUBATOR.z)) < radius + .62:
		return false
	if absf(at.x - DECODER.x) < .56 + radius and absf(at.z - DECODER.z) < .84 + radius:
		return false
	return super.walkable(at, radius)


func update_hud() -> void:
	if puzzle_active and hp > 0:
		hint.text = Game.T("sakkulak_runes", [rune_input.size(), RUNE_ORDER.size()])
		hp_text.text = Game.T("cave_hp", [hp, MAX_HP])
		hp_bar.value = hp
		return
	super.update_hud()


func approach_style() -> String:
	return "shadow"
