extends RefCounted

const ART := "res://art/environment/ertostik/common/"
const WILD := "res://art/environment/ertostik/tutorial/natural/"
const NPC := "res://art/characters/npc/"
const PROPS := "res://art/environment/ertostik/interactives/"
const PORTCULLIS = preload(PROPS + "portcullis.tscn")
const STONE_DOORS = preload(PROPS + "stone_doors.tscn")
const LEVER = preload(PROPS + "lever.tscn")
const CACHE = preload(PROPS + "sandyk.tscn")
const SPIKE = preload(PROPS + "spike_trap.tscn")
const Vfx = preload("res://art/vfx/pack.gd")
const SPACE = preload("res://scripts/dungeon_space.gd")
const MODELS = preload("res://scripts/models.gd")
const MAP_UI = preload("res://scripts/chapter_chart.gd")

const ENTRY := Vector3(0, 6.4, 52)
const NPC_AT := Vector3(-2.9, 6.4, 48.3)
const WEST_SEAL := Vector3(-13.9, 3.2, 20.8)
const EAST_SEAL := Vector3(13.7, 3.2, 20.8)
const SHRINE_AT := Vector3(-13.9, 3.2, 25.1)
const TRAP_AT := Vector3(9.8, 3.2, 27.75)
const TRAP_LEVER := Vector3(11.8, 3.2, 29.0)
const SUPPLY_AT := Vector3(15.2, 3.2, 23.9)
const VAULT_GATE := Vector3(13.1, 3.2, 32)
const VAULT_CACHE := Vector3(17.8, 3.2, 32)
const LOWER_GATE := Vector3(0, 3.2, 16.12)
const BOSS_GATE := Vector3(0, 0, 8.65)
const BOSS_CALL := Vector3(0, 0, 9.4)

const PLAZA := Rect2(-10, 40, 20, 14)
const UPPER_STAIRS := Rect2(-1.20, 34, 2.40, 6)
const FORK := Rect2(-13, 30, 26, 4)
const WEST_PATH := Rect2(-13, 26, 6, 4)
const EAST_PATH := Rect2(7, 26, 6, 4)
const WEST_ROOM := Rect2(-17, 19, 12, 7)
const EAST_ROOM := Rect2(5, 19, 12, 7)
const CROSS_LINK := Rect2(-5, 22, 10, 2)
const MERGE := Rect2(-13, 16, 26, 3)
const LOWER_STAIRS := Rect2(-1.16, 10, 2.32, 6)
const VAULT := Rect2(13, 30, 7, 4)
const ROOMS := [PLAZA, UPPER_STAIRS, FORK, WEST_PATH, EAST_PATH, WEST_ROOM, EAST_ROOM, CROSS_LINK, MERGE, LOWER_STAIRS, VAULT]

const THEMES := {
	"cave": ["marmot", "guide_kua", "01_caves/serpent_totem.glb", "01_caves/stalagmite_cluster.glb", "#6bb4ae",
		[["mystan_kempir", "StaffSlam", "mystan_staff"], ["zheztyrnak", "TripleSlash", "copper_combo"], ["zhalmauyz_kempir", "DoubleClaw", "double_claw"]]],
	"mine": ["marmot", "guide_kua", "03_copper_mines/mine_cart.glb", "03_copper_mines/copper_ore.glb", "#e9a466",
		[["zheztyrnak", "TripleSlash", "copper_combo"], ["zhalmauyz_kempir", "DoubleClaw", "double_claw"], ["mystan_kempir", "PoisonCloud", "mystan_poison"]]],
	"lake": ["zhelayak", "guide_zhelayak", "04_underground_lake/wave_totem.glb", "04_underground_lake/water_basin.glb", "#7bd0ed",
		[["ubbe", "WaterWave", "ubbe_wave"], ["su_perisi", "WaterBolt", "water_bolt"], ["mystan_kempir", "PoisonCloud", "mystan_poison"]]],
	"shadow": ["koltausar", "guide_koltausar", "05_shadow_realm/echo_stone.glb", "05_shadow_realm/shadow_obelisk.glb", "#b287ea",
		[["kuldirgish", "Spin", "ghost_spin"], ["mystan_kempir", "PoisonCloud", "mystan_poison"], ["zhalmauyz_kempir", "DoubleClaw", "double_claw"]]],
	"prison": ["sakkulak", "guide_sakkulak", "06_ancient_prison/chain_anchor.glb", "06_ancient_prison/broken_pillar.glb", "#df815f",
		[["zhalmauyz_kempir", "DoubleClaw", "double_claw"], ["zheztyrnak", "TripleSlash", "copper_combo"], ["albasty", "GroundPound", "albasty_pound"]]],
	"surface": ["tolagay", "guide_tolagay", "07_steppe_arena/steppe_menhir.glb", "07_steppe_arena/fire_brazier.glb", "#edbd74",
		[["zheztyrnak", "TripleSlash", "copper_combo"], ["kok_buka", "HornSweep", "bull_horn"], ["zhalmauyz_kempir", "DoubleClaw", "double_claw"]]],
}
const WING_SPAWNS := [
	[Vector3(-10.2, 3.2, 24.1), Vector3(-13.6, 3.2, 21.85)],
	[Vector3(8.0, 3.2, 24.1), Vector3(12.3, 3.2, 21.65), Vector3(14.9, 3.2, 24.6)],
]

class Patrol:
	var actor: RefCounted
	var origin: Vector3
	var clip: String
	var effect: String
	var elapsed := -1.0
	var cooldown := .35
	var mark := Vector3.ZERO

var host: Node3D
var style_name: String
var theme: Array
var lower_gate: Node3D
var boss_gate: Node3D
var vault_gate: Node3D
var crossing_gate: Node3D
var supplies: Node3D
var bonus: Node3D
var trap: Node3D
var trap_switch: Node3D
var guide: Node3D
var map: Control
var seals: Array[Node3D] = []
var seal_lights: Array[OmniLight3D] = []
var groups: Array = [[], []]
var cleared := [false, false]
var charged := [false, false]
var reached_checkpoint := false
var checkpoint_label: Label3D
var boss_ready := false
var shrine_used := false
var reading_guide := false
var found_guide := false
var trap_disabled := false
var obstacle_cells: Array[Rect2] = []
var patrol_clock := 0.0
var trap_clock := 0.0
var note_time := 0.0
var last_prompt := ""

func _init(chapter: Node3D, style: String) -> void:
	host = chapter
	style_name = style
	theme = THEMES[style]
	_build_geometry()
	_build_props()
	_build_guide()

static func height(z: float) -> float:
	return clampf((z - 10.0) / 6.0, 0.0, 1.0) * 3.2 + clampf((z - 34.0) / 6.0, 0.0, 1.0) * 3.2

func _build_geometry() -> void:
	preload("res://scripts/chapter_arenas.gd").gallery_edges(host, ROOMS, style_name)
	for room: Rect2 in ROOMS:
		var mid := room.get_center()
		var grade := (height(room.end.y) - height(room.position.y)) / room.size.y
		SPACE.slabs(host.geometry, Vector3(mid.x, height(mid.y) - .019, mid.y), room.size, style_name, grade)
		var plinth := MODELS.box(host.geometry, Vector3(mid.x, height(mid.y) - .58, mid.y),
			Vector3(room.size.x, .91, room.size.y * sqrt(1.0 + grade * grade)), Color("#343e42"))
		plinth.rotation.x = -atan(grade)

	# The central void is a collapsed cavern with a lower ledge and stone ribs.
	SPACE.slabs(host.geometry, Vector3(0, -.76, 34), Vector2(39, 47), style_name, 0.0, true)
	for pair in [Vector2(-5.6, 28.0), Vector2(-1.8, 30.0), Vector2(3.25, 26.15), Vector2(5.15, 20.1)]:
		var at := Vector3(pair.x, .15, pair.y)
		host.load_model(host.geometry, ART + "00_common/crystal_cluster.glb", at)
		var glow := _light(at + Vector3.UP, Color(theme[4]), 4.3)
		glow.light_energy = .82
	for point: Vector2 in [Vector2(-4.4, 28.1), Vector2(-1.5, 27), Vector2(2.2, 29),
			Vector2(4.6, 27.4), Vector2(-3.4, 20.2), Vector2(2.1, 19.9), Vector2(0, 36.8)]:
		var stone: Node3D = host.load_model(host.geometry, WILD + "rock_boulder.glb", Vector3(point.x, .0, point.y))
		if stone:
			stone.scale = Vector3(2.6, 2.8, 2.4)
			stone.rotation.y = point.x * .52

	for side in [-1.0, 1.0]:
		for z in [20.9, 24.6, 31.7, 42.6, 49.2, 52.8]:
			var edge := 17.15 if z < 26 else (12.65 if z < 40 else 9.7)
			var p := Vector3(side * edge, height(z), z)
			var rock: Node3D = host.load_model(host.geometry, WILD + "rock_wall_2m.glb", p)
			if rock:
				rock.rotation.y = side * PI * .5
				rock.scale = Vector3(1.21, 1.42, 1.24)
		_decor(Vector3(side * 6.65, 6.4, 45.4), theme[2], 1.12, .83)
		_decor(Vector3(side * 7.55, 6.4, 51.5), "00_common/crystal_cluster.glb", .78, .78)
		_decor(Vector3(side * 15.6, 3.2, 25.95), theme[3], .76, .67)
		_decor(Vector3(side * 13.55, 3.2, 23.35), theme[2], .70, .37)
		_decor(Vector3(side * 6.3, 3.2, 20.1), "00_common/column_balbal.glb", .72, .40)
		_decor(Vector3(side * 11.75, 3.2, 17.05), "00_common/column_balbal.glb", .88, .36)
		_light(Vector3(side * 6.2, 8.45, 46), Color(theme[4]).lerp(Color("#ffd7a0"), .45), 9.0)
		_light(Vector3(side * 12.9, 5.5, 22.2), Color(theme[4]), 9.3)
		_light(Vector3(side * 7.5, 5.1, 31.8), Color("#f0ac75"), 7.2)
	_decor(Vector3(-6.7, 3.2, 32.75), "00_common/torch_stand.glb", .78, .22)
	_decor(Vector3(6.7, 3.2, 32.75), "00_common/torch_stand.glb", .78, .22)
	_decor(Vector3(18.8, 3.2, 33.45), "00_common/crystal_cluster.glb", .7, 0.0)
	_light(Vector3(17.8, 5.2, 32.5), Color("#c3a86e"), 6.4)
	_light(Vector3(0, 2.2, 9.4), Color("#ecac68"), 6.5)

func _decor(at: Vector3, asset: String, scale: float, radius: float) -> void:
	var item: Node3D = host.load_model(host.geometry, ART + asset, at)
	if item:
		item.scale *= scale
		if radius > 0:
			obstacle_cells.append(Rect2(Vector2(at.x - radius, at.z - radius), Vector2.ONE * radius * 2.0))

func _light(at: Vector3, color: Color, range_to: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = 2.45
	lamp.omni_range = range_to
	host.geometry.add_child(lamp)
	return lamp

func _build_props() -> void:
	lower_gate = host.place_prop(PORTCULLIS, LOWER_GATE, .84)
	boss_gate = host.place_prop(PORTCULLIS, BOSS_GATE, .86)
	vault_gate = host.place_prop(STONE_DOORS, VAULT_GATE, .88)
	vault_gate.rotation.y = PI * .5
	if style_name == "shadow":
		crossing_gate = host.place_prop(PORTCULLIS, Vector3(0, 3.2, 23), .69)
		crossing_gate.rotation.y = PI * .5
		_label(Vector3(0, 5.65, 23), Game.T("fork_shadow_crossing"))
	if style_name == "lake":
		for x in [7.9, 9.9, 11.9]:
			for z in [27.0, 29.0]:
				host.load_model(host.geometry, ART + "04_underground_lake/water_tile_2m.glb", Vector3(x, 3.22, z))
	trap = host.place_prop(SPIKE, TRAP_AT, 1.18)
	trap_switch = host.place_prop(LEVER, TRAP_LEVER, .8)
	trap_switch.activated.connect(func(_actor: Node3D):
		trap_disabled = true
		trap.request_state(false))
	trap.hazard_contact.connect(_on_trap)
	supplies = host.place_prop(CACHE, SUPPLY_AT, .80)
	bonus = host.place_prop(CACHE, VAULT_CACHE, .95)
	for at in [WEST_SEAL, EAST_SEAL]:
		var switch: Node3D = host.place_prop(LEVER, at, .87)
		var index := seals.size()
		seals.append(switch)
		seal_lights.append(_light(at + Vector3.UP * 1.34, Color("#f0a155"), 2.65))
		seal_lights[index].light_energy = .48
		switch.activated.connect(_charge_seal.bind(index))
		_label(at + Vector3.UP * 1.42, Game.T("fork_seal"))
	supplies.first_opened.connect(func(_actor: Node3D): _give_reward(":supplies", 15, 14))
	bonus.first_opened.connect(func(_actor: Node3D):
		_give_reward(":vault", 35, 28)
		note_time = 7.5
		update_prompt())
	for chest in [[supplies, ":supplies"], [bonus, ":vault"]]:
		if Game.data.route_loot.has(style_name + chest[1]):
			chest[0].reset_state(true)
	_decor(SHRINE_AT, "00_common/altar_tumar.glb", .92, .4)
	_label(SHRINE_AT + Vector3.UP * 1.42, Game.T("fork_shrine"))
	_label(TRAP_LEVER + Vector3.UP * 1.25, Game.T("fork_trap_switch"))
	_label(Vector3(-9.55, 4.35, 29.4), Game.T("fork_left"))
	_label(Vector3(9.55, 4.35, 29.4), Game.T("fork_right"))
	_label(VAULT_GATE + Vector3.UP * 2.85, Game.T("fork_vault"))
	checkpoint_label = _label(BOSS_CALL + Vector3.UP * 1.55, Game.T("fork_boss_call"))

func _build_guide() -> void:
	guide = host.actor_at(NPC_AT)
	var model: Node3D = host.load_model(guide, NPC + theme[0] + "_animated.glb", Vector3.ZERO)
	if not model and theme[0] != "marmot":
		model = host.load_model(guide, NPC + "marmot_animated.glb", Vector3.ZERO)
	host.face(guide, Vector3.BACK)
	host.play(host.animation_player(model), "Idle" if model else "")
	_label(NPC_AT + Vector3.UP * (2.5 if theme[0] == "tolagay" else 1.56), Game.T(theme[1]) + " · E")
	_light(NPC_AT + Vector3.UP * 1.5, Color("#94dbc1"), 5.2)
	_decor(Vector3(-5.3, 6.4, 49.61), "00_common/altar_tumar.glb", .69, .42)

func _label(at: Vector3, caption: String) -> Label3D:
	var tag := Label3D.new()
	tag.position = at
	tag.text = caption
	tag.font_size = 32
	tag.outline_size = 10
	tag.pixel_size = .008
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = Color("#ffe1b5")
	host.geometry.add_child(tag)
	return tag

func _is_floor(point: Vector2) -> bool:
	for room: Rect2 in ROOMS:
		if room.grow(.015).has_point(point):
			return true
	return point.y >= 8.0 and point.y <= 10.0 and absf(point.x) <= 1.05

func walkable(at: Vector3, radius: float) -> bool:
	if at.z < 16.43 and not (charged[0] or charged[1]):
		return false
	if at.x > 12.97 and at.z >= 29.97 and at.z <= 34.02 and not (charged[0] and charged[1] and vault_gate.is_active()):
		return false
	for dx in [-radius, radius]:
		for dz in [-radius, radius]:
			var point := Vector2(at.x + dx, at.z + dz)
			if not _is_floor(point):
				return false
			for cell in obstacle_cells:
				if cell.has_point(point):
					return false
	return not host.blocked_by_prop(at, radius)

func _near(actor: Node3D, point: Vector3, range_to: float) -> bool:
	return actor.global_position.distance_squared_to(point) <= range_to * range_to

func interact(actor: Node3D) -> bool:
	if reading_guide:
		reading_guide = false
		host.reading = false
		host.bar.quiet()
		update_prompt()
		return true
	if _near(actor, NPC_AT, 2.05):
		reading_guide = true
		found_guide = true
		host.reading = true
		host.motion_velocity = Vector3.ZERO
		host.face(host.hero, NPC_AT - host.hero.position)
		host.face(guide, actor.global_position - NPC_AT)
		host.bar.say(Game.T("fork_guide_line"), Game.T(theme[1]))
		return true
	for index in 2:
		var lever := seals[index]
		if _near(actor, lever.position, 1.95):
			if cleared[index] and not charged[index] and not lever.is_moving():
				lever.interact(actor)
			elif not cleared[index]:
				Sfx.play("down")
			return true
	if _near(actor, SHRINE_AT, 1.9):
		if not shrine_used:
			shrine_used = true
			host.hp = mini(host.MAX_HP, host.hp + 36)
			host.mana = minf(host.MAX_MANA, host.mana + 30.0)
			_healing()
		return true
	for prop in [trap_switch, supplies, bonus]:
		if _near(actor, prop.position, 1.95):
			if not prop.is_active() and not prop.is_moving():
				prop.interact(actor)
			return true
	if _near(actor, BOSS_CALL, 1.55) and lower_gate.is_active():
		if not boss_ready:
			boss_ready = true
			reached_checkpoint = true
			checkpoint_label.hide()
			boss_gate.request_state(true, actor)
			host.rest_for_arena()
			Sfx.play("portal")
		return true
	return false

func _give_reward(suffix: String, amount: int, health: int) -> void:
	var id := style_name + suffix
	if Game.data.route_loot.has(id):
		return
	host.dressings = mini(2, host.dressings + 1)
	Game.data.route_loot.append(id)
	Game.data.gold += amount
	Game.save()
	host.hp = mini(host.MAX_HP, host.hp + health)
	_healing()
	Sfx.play("coin")

func _healing() -> void:
	Vfx.spawn(host.effects, "healing", host.hero.global_transform, {"radius": 1.15})
	host.update_hud()
	host.refresh_bar()

func _charge_seal(_actor: Node3D, index: int) -> void:
	if charged[index]:
		return
	charged[index] = true
	seal_lights[index].light_color = Color("#94e5bb")
	seal_lights[index].light_energy = 2.65
	lower_gate.request_state(true, host.hero_contact)
	if crossing_gate:
		crossing_gate.request_state(true, host.hero_contact)
	if charged[0] and charged[1]:
		vault_gate.request_state(true, host.hero_contact)
	Sfx.play("ping")
	update_prompt()

func reset_guard() -> void:
	groups = [[], []]
	last_prompt = ""
	if not is_instance_valid(map):
		map = MAP_UI.new()
		map.route = self
		host.bar.box.get_parent().add_child(map)
	for side in 2:
		if cleared[side]:
			continue
		var points: Array = WING_SPAWNS[side]
		for i in points.size():
			var info: Array = theme[5][(i + side) % 3]
			var patrol := Patrol.new()
			patrol.origin = points[i]
			patrol.clip = info[1]
			patrol.effect = info[2]
			patrol.cooldown = .35 + i * .24
			patrol.actor = host.spawn_side_guard(info[0], points[i])
			patrol.actor.hp = (36 if side == 0 else 26) + i * 3
			patrol.actor.body.scale *= .88 if side == 0 else .80
			groups[side].append(patrol)

func defeat_guard(target: RefCounted) -> bool:
	for side in 2:
		for patrol: Patrol in groups[side]:
			if patrol.actor != target:
				continue
			groups[side].erase(patrol)
			host.foes.erase(target)
			host.play(target.player, "Death")
			var fade: Tween = target.body.create_tween()
			fade.tween_interval(1.03)
			fade.tween_callback(target.body.queue_free)
			if groups[side].is_empty():
				cleared[side] = true
				seal_lights[side].light_energy = 1.65
				Sfx.play("ping")
			update_prompt()
			return true
	return false

func tick(delta: float) -> void:
	note_time = maxf(0.0, note_time - delta)
	if host.finished or host.hp <= 0:
		return
	patrol_clock += delta
	var player: Vector3 = host.hero.position
	var side := branch_at(player) if absf(player.y - 3.2) < .75 else -1
	for wing in 2:
		for patrol: Patrol in groups[wing]:
			if side == wing:
				_tick_patrol(patrol, delta)
			elif patrol.elapsed >= 0.0:
				patrol.elapsed = -1.0
				patrol.cooldown = .55
			else:
				preload("res://scripts/chapter_arenas.gd").patrol_step(host,patrol.actor,patrol.origin,patrol_clock,delta)
	if absf(player.y - 3.2) < .75 and not trap_disabled:
		var was_raised := trap_clock >= 1.15
		trap_clock = fmod(trap_clock + delta, 2.35)
		var raised := trap_clock >= 1.15
		if raised != was_raised:
			trap.request_state(raised)
	update_prompt()
	if is_instance_valid(map):
		map.visible = (map.large or player.z > 8.6) and not reading_guide
		map.queue_redraw()

func speed_factor(at: Vector3) -> float:
	if style_name == "lake" and EAST_PATH.has_point(Vector2(at.x, at.z)) and host.action != "Dodge_Roll":
		return .64
	return 1.0

func branch_at(at: Vector3) -> int:
	if at.z >= 18.0 and at.z <= 29.7 and absf(at.x) >= 4.45:
		return 0 if at.x < 0 else 1
	return -1

func _on_trap(body: Node3D) -> void:
	if body == host.hero_contact and not trap_disabled and host.hp > 0 and host.inv <= 0 and not host.evading():
		host.take_arena_damage(12)

func _tick_patrol(patrol: Patrol, delta: float) -> void:
	var guard = patrol.actor
	var toward: Vector3 = host.hero.position - guard.body.position
	toward.y = 0
	if patrol.elapsed >= 0.0:
		var last := patrol.elapsed
		patrol.elapsed += delta
		if last < .61 and patrol.elapsed >= .61:
			Vfx.spawn(host.effects, patrol.effect, Transform3D(Basis.IDENTITY, patrol.mark), {"radius": 1.51})
			if host.hero.position.distance_to(patrol.mark) <= 1.54 and not host.evading() and host.inv <= 0:
				host.take_arena_damage(8)
		if patrol.elapsed >= 1.14:
			patrol.elapsed = -1.0
			patrol.cooldown = .84
		return
	patrol.cooldown = maxf(0.0, patrol.cooldown - delta)
	host.face(guard.body, toward)
	if toward.length() > 2.25:
		if Vector2(toward.x, toward.z).length_squared() < 100:
			host.move_body(guard.body, toward.normalized() * 2.38 * delta, .32)
			host.play(guard.player, "Walk")
	elif patrol.cooldown <= 0.0:
		patrol.mark = host.hero.position
		patrol.elapsed = 0.0
		host.play(guard.player, patrol.clip)
		Vfx.spawn(host.effects, "warn_disk", Transform3D(Basis.IDENTITY, patrol.mark), {"radius": 1.51, "duration": .61})
	else:
		host.play(guard.player, "Idle")

func next_goal() -> Dictionary:
	if reading_guide:
		return {}
	var at: Vector3 = host.hero.position
	if not found_guide and at.z > 40.0:
		return {"id": "guide", "at": NPC_AT, "label": Game.T("way_talk"), "key": "E"}
	if charged[0] or charged[1]:
		return {"id": "boss", "at": BOSS_CALL, "label": Game.T("way_boss"), "key": "E"}
	var goals: Array = []
	for side in 2:
		if not cleared[side]:
			goals.append(_foe_goal(side))
		else:
			goals.append({"id": "seal%d" % side, "at": seals[side].position, "label": Game.T("way_seal"), "key": "E"})
	return _closest(at, goals)


## nearest living guard of a group, as a wayfinding goal
func _foe_goal(group: int) -> Dictionary:
	var at: Vector3 = host.hero.position
	var best := Vector3.INF
	for patrol in groups[group]:
		var body: Node3D = patrol.actor.body
		if is_instance_valid(body) and body.visible and body.position.distance_squared_to(at) < best.distance_squared_to(at):
			best = body.position
	if best == Vector3.INF:
		return {}
	return {"id": "foes%d" % group, "at": best, "label": Game.T("way_foes"), "reach": 2.4, "marker": false}

static func _closest(at: Vector3, goals: Array) -> Dictionary:
	var pick: Dictionary = {}
	for goal: Dictionary in goals:
		if goal.is_empty():
			continue
		if pick.is_empty() or Vector3(goal.at).distance_squared_to(at) < Vector3(pick.at).distance_squared_to(at):
			pick = goal
	return pick


## Expeditions V4 calls this when its descent gate opens. Here the lower route keeps its own puzzle.
func unlock_from_expedition() -> void:
	pass


func update_prompt() -> void:
	if reading_guide or host.hp <= 0 or host.finished:
		last_prompt = ""
		return
	var at: Vector3 = host.hero.position
	if at.z < 8.6 and boss_ready:
		if not last_prompt.is_empty():
			last_prompt = ""
			host.update_hud()
		return
	var note := Game.T("fork_guide") if at.z > 43 and not found_guide else Game.T("fork_choice")
	if note_time > 0 and at.x > 13.0:
		note = Game.T("fork_note_" + style_name)
	elif at.z < 12:
		note = Game.T("fork_boss_ready") if not boss_ready else Game.T("fork_enter")
	elif charged[0] and charged[1] and at.z >= 29:
		note = Game.T("fork_vault_open")
	else:
		var side := branch_at(at)
		if side >= 0:
			if not cleared[side]:
				note = Game.T("fork_patrol", [groups[side].size()])
			elif not charged[side]:
				note = Game.T("fork_activate")
			else:
				note = Game.T("fork_return")
		elif charged[0] or charged[1]:
			note = Game.T("fork_return")
	var level := 1 if at.z >= 38.0 else (2 if at.z >= 16.0 else 3)
	var shown := Game.T("floor_progress", [level]) + "\n" + note
	if shown != last_prompt or host.hint.text != shown:
		last_prompt = shown
		host.hint.text = shown
