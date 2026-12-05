extends SceneTree

var game: Node
var app: Node
var stage: Node3D
var keys: Array[int] = []
var age := 0.0
var floor_hp := 100
var boss_hp := 100
var start_hp := 100
var fail := false
var checkpoints := 0
var escape_count := 0
var hit_count := 0
var shown: Array[String] = []
var saw_cart := false
var saw_spikes := false
var tide_cycles := 0
var last_damage := 0
var wait_deadline := 0.0
var in_boss := false
var capture_dir := ""
var learning := false

func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	physics_frame.connect(_record)
	call_deferred("_run")

func _record() -> void:
	age += 1.0 / 60.0
	if not is_instance_valid(stage):
		return
	if in_boss:
		if stage.hp < last_damage:
			hit_count += 1
		last_damage = stage.hp
		boss_hp = mini(boss_hp, stage.hp)
		var clip: String = stage.active_clip
		if clip != "" and not shown.has(clip):
			shown.append(clip)
	else:
		floor_hp = mini(floor_hp, stage.hp)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	Input.use_accumulated_input = false
	game = root.get_node("Game")
	game.save_path = "user://jury_input_run.json"
	game.data = game.defaults()
	game.data.lang = 1
	game.data.sound = false
	if "noknock" in OS.get_cmdline_user_args():
		game.data.knockback = false
	capture_dir = OS.get_environment("ER_BALANCE_SHOTS")
	learning = OS.has_environment("ER_BALANCE_LEARNER")
	app = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	await _wait(.12)
	var start: Button = app.menu.find_children("*", "Button", true, false)[0]
	var pointer := InputEventMouseMotion.new()
	pointer.position = start.get_global_rect().get_center()
	root.push_input(pointer, true)
	_click(pointer.position)
	await _wait(.20)
	stage = app.stage
	if not is_instance_valid(stage):
		_bad("menu click did not start campaign")
		return
	await _tutorial()
	for index in range(1, 7):
		if fail:
			return
		await _wait(.15)
		for _w in 80:  # chapters now fade to black before the next one opens
			if is_instance_valid(app.stage) and app.selection == index:
				break
			await _wait(.1)
		stage = app.stage
		if app.auction_active:
			await _auction()
			await _wait(.35)
			for _w in 80:
				if is_instance_valid(app.stage) and not app.auction_active:
					break
				await _wait(.1)
			stage = app.stage
		if not _require(is_instance_valid(stage) and app.selection == index, "next chapter opened: " + str(index + 1)):
			return
		floor_hp = stage.hp
		var chapter_start := age
		print("START CHAPTER %d" % (index + 1))
		if index == 1:
			await _cave_path()
		else:
			await _different_path(index)
		if not _require(stage.encounter_started and stage.hp > 0, "reached arena with live controls"):
			return
		var route_time := age - chapter_start
		await _boss(index)
		if fail:
			return
		print("ROUTE %d | %.1fs | minimum hp %d" % [index + 1, route_time, floor_hp])
		await _exit_boss(index)
		if fail:
			return
	await _wait(.2)
	for _w in 40:  # the finale fades to black before the victory menu
		if is_instance_valid(app.menu) and app.menu.visible:
			break
		await _wait(.1)
	if not _require(game.data.chapter == 7 and app.menu.visible, "victory menu and saved chapter 7"):
		return
	await _shot("victory")
	print("COMPLETE | %.1f simulated seconds | %d input checkpoints | allies %d | gold %d" % [age, checkpoints, game.data.freed.size(), game.data.gold])
	quit()

func _tutorial() -> void:
	print("START CHAPTER 1")
	await _wait(1.75)
	await _site(stage.guide_position(), .95)
	for _line in 14:
		if not stage.reading:
			break
		_key(KEY_F)
		await _wait(.37)
	if not _require(stage.lesson == stage.Lesson.RUN, "tutorial dialogue advances with F"):
		return
	for at in [Vector3(15, 0, 58.1), Vector3(15, 0, 53.1)]:
		await _go(at, .20)
	await _go(stage.RUN_MARK, .80)
	if not _require(stage.lesson == stage.Lesson.HIT_DUMMY, "tutorial run with Shift"):
		return
	await _go(stage.DUMMY, 1.35)
	_sword(stage.DUMMY)
	await _wait(.73)
	if not _require(stage.lesson == stage.Lesson.DODGE, "tutorial dummy with LMB"):
		return
	await _go(stage.DODGE_MARK, 1.24)
	for _try in 4:
		for _frame in 100:
			if stage.practice_time > 0 and stage.practice_time < .42:
				break
			await physics_frame
		_aim(stage.hero.position + Vector3.BACK * 2)
		_key(KEY_SPACE)
		await _wait(.74)
		if stage.lesson == stage.Lesson.FIGHT:
			break
		await _go(stage.DODGE_MARK, .95)
	if not _require(stage.lesson == stage.Lesson.FIGHT, "tutorial dodge with Space"):
		return
	var start_at := age
	var guard_opened := false
	while stage.lesson == stage.Lesson.FIGHT and stage.hp > 0 and age - start_at < 50.0:
		var target = _nearest(stage.foes)
		if not target:
			await _wait(.06)
			continue
		if target.guard and target.exposed > 0:
			guard_opened = true
		var active: float = target.attack_time
		if target.guard and not guard_opened and active >= .37 and active <= .57 and stage.action.is_empty():
			var pos: Vector3 = stage.hero.position
			_aim(pos + Vector3.RIGHT * 3)
			_key(KEY_SPACE)
			await _wait(.63)
			continue
		if target.guard and not guard_opened and stage.hero.position.distance_to(target.body.position) < 1.9:
			await _wait(.05)
			continue
		await _attack(target)
	if not _require(stage.lesson == stage.Lesson.OPEN_CHEST and guard_opened, "tutorial guard beaten after a dodge"):
		return
	print("TUTORIAL | guard opening seen | fight %.1fs | hp %d" % [age - start_at, stage.hp])
	await _site(stage.CHEST, 1.26)
	await _wait(.95)
	if not _require(stage.lesson == stage.Lesson.EXIT_CAVE, "tutorial chest healed the hero"):
		return
	await _site(stage.EXIT, 1.30)
	await _wait(.15)

func _cave_path() -> void:
	var route = stage.approach
	await _guide(route.NPC_AT)
	await _go(Vector3(0, 0, 32), .45)
	await _go(Vector3(-9.6, 0, 25), .55)
	await _patrol(0)
	await _site(route.WEST_SEAL, 1.45)
	await _wait(1.42)
	if not _require(route.charged[0] and route.lower_gate.is_active(), "west seal unlocked the descent"):
		print(route.charged, route.cleared, stage.hero.position, route.WEST_SEAL)
		return
	for at in [Vector3(-9.1, 0, 20.25), Vector3(-9.1, 0, 17.1), Vector3(0, 0, 17.1), Vector3(0, 0, 12.95)]:
		await _go(at, .27)
	await _gate(route.BOSS_CALL)

func _different_path(index: int) -> void:
	var route = stage.approach
	await _guide(route.GUIDE_AT)
	if index == 3 and not capture_dir.is_empty():
		_key(KEY_TAB)
		await _wait(.1)
		await _shot("atlas")
		_key(KEY_TAB)
	await _go(Vector3(0, 0, 45.0), .3)
	await _wait(1.0)
	await _shot("ambush-%d" % index)
	await _beasts(6.4)
	await _go(Vector3(0, 0, 41.4), .25)
	await _go(Vector3(0, 0, 37.0), .25)
	await _beasts(3.2)
	match index:
		2:
			await _patrol(0)
			await _route_site(0)
			await _wait(3.47)
		3, 5:
			for i in 2:
				await _patrol(i)
				await _route_site(i)
				await _wait(.78)
			await _wait(2.12)
		4:
			for i in 3:
				await _route_site(i)
			await _patrol(0)
			await _wait(1.5)
		6:
			for i in 3:
				if i == 2:
					await _go(Vector3(11,3.2,22),.32)
				await _route_site(i)
			for _wave in 2:
				await _patrol(0)
				await _wait(.94)
				for _w in 30:  # the next wave rises a moment later (hit-stop can stretch that)
					if not route.groups[0].is_empty() or route.objective_complete:
						break
					await _wait(.1)
	for _w in 40:  # the lower gate animates open after the objective
		if route.objective_complete and route.lower_gate.is_active():
			break
		await _wait(.1)
	if not _require(route.objective_complete and route.lower_gate.is_active(), "chapter objective opened the descent"):
		print(route.lit, route.cleared, stage.hero.position, route.lower_gate.is_active(), " wave ", route.wave_index, "/", route.data.get("waves", []).size(), " left ", route.groups[0].size(), " pending ", route.wave_pending)
		for patrol in route.groups[0]:
			print("  patrol hp ", patrol.actor.hp, " at ", patrol.actor.body.position, " visible ", patrol.actor.body.visible)
		return
	await _gate(route.BOSS_CALL)

func _guide(at: Vector3) -> void:
	await _site(at, 1.65)
	await _wait(.75)
	if stage.reading:
		_key(KEY_F)
		await _wait(.12)

func _route_site(i: int) -> void:
	await _site(stage.approach._point(stage.approach.data.controls[i]), 1.45)

func _gate(at: Vector3) -> void:
	await _site(at, 1.14)
	await _wait(.93)
	await _go(Vector3(0, 0, 2.20), .28)

func _beasts(level: float) -> void:
	var route = stage.approach
	if not route or route.get("pack") == null:
		return
	var stop := age + 60.0
	var count := 0
	var started := age
	var snapped := false
	while age < stop and stage.hp > 0 and not fail:
		var targets: Array = []
		for beast in route.pack.beasts:
			if not beast.asleep and beast.actor.hp > 0 and absf(beast.home.y - level) < .5:
				targets.append(beast.actor)
		var enemy = _nearest(targets)
		if enemy == null:
			break
		if await _dodge_pack():
			continue
		if not snapped and age - started > 3.5 and stage.hero.position.distance_to(enemy.body.position) < 5.0:
			snapped = true
			await _shot("monsters-%d-%d" % [app.selection, roundi(level)])
		if stage.hero.position.distance_to(enemy.body.position) > 3.0:
			await _go(enemy.body.position, 2.6, false)
		else:
			await _attack(enemy)
		count = route.pack.slain.size()
	print("MONSTERS | slain %d | %.1fs | hp %d" % [count, age - started, stage.hp])
	for beast in route.pack.beasts:
		if beast.actor.hp > 0 and absf(beast.home.y - level) < .5:
			print("  left ", beast.key, " ", beast.kind, " hp ", beast.actor.hp, " asleep ", beast.asleep, " at ", beast.actor.body.position, " hero ", stage.hero.position)
	_require(stage.hp > 0, "route monsters defeated")

## Roll sideways out of a telegraphed pack attack (built monsters and Common Pack brains).
func _dodge_pack() -> bool:
	var route = stage.approach
	if not route or route.get("pack") == null or stage.roll_cd > .0 or not stage.action.is_empty():
		return false
	var threat = null
	for beast in route.pack.beasts:
		if beast.actor.hp <= 0 or not is_instance_valid(beast.actor.body):
			continue
		var gap: float = beast.actor.body.position.distance_to(stage.hero.position)
		if beast.state == "wind" and (beast.mark.distance_to(stage.hero.position) < 2.1 or gap < 2.4):
			threat = beast
		elif is_instance_valid(beast.brain) and beast.awake and beast.brain.warned 				and gap < float(beast.brain.tuning.special_range) * beast.actor.body.scale.x + 1.0:
			threat = beast
	if threat == null:
		return false
	var away: Vector3 = (stage.hero.position - threat.actor.body.position).cross(Vector3.UP).normalized() * 2.2
	var roll_at: Vector3 = stage.hero.position + away if stage.walkable(stage.hero.position + away, .34) else stage.hero.position - away
	_aim(roll_at)
	_key(KEY_SPACE)
	escape_count += 1
	await _wait(.5)
	return true

func _patrol(group: int) -> void:
	var route = stage.approach
	var stop := age + 36.0
	while not route.groups[group].is_empty() and age < stop and stage.hp > 0 and not fail:
		if await _dodge_pack():
			continue
		# pack monsters from the extra rooms can join a patrol fight: deal with them first
		var adds: Array = route.pack.alive_near(stage.hero.position, 3.6) if route.get("pack") else []
		if not adds.is_empty():
			await _attack(_nearest(adds))
			continue
		var targets: Array = []
		for patrol in route.groups[group]:
			targets.append(patrol.actor)
		var enemy = _nearest(targets)
		if enemy == null:
			break
		if stage.hero.position.distance_to(enemy.body.position) > 3.4:
			await _go(enemy.body.position, 2.8)
		else:
			await _attack(enemy)
	if not route.groups[group].is_empty() or stage.hp <= 0:
		print("PATROL LEFT hp ", stage.hp, " hero ", stage.hero.position)
		for patrol in route.groups[group]:
			print("  patrol hp ", patrol.actor.hp, " at ", patrol.actor.body.position)
		if route.get("pack"):
			for beast in route.pack.beasts:
				print("  pack ", beast.key, " ", beast.kind, " hp ", beast.actor.hp, " awake ", beast.awake, " at ", beast.actor.body.position)
	_require(route.groups[group].is_empty() and stage.hp > 0, "regular enemies cleared in group %d" % group)

func _boss(index: int) -> void:
	var rules = stage.boss_rules
	var started := age
	shown.clear()
	saw_cart = false
	saw_spikes = false
	tide_cycles = 0
	hit_count = 0
	escape_count = 0
	start_hp = stage.hp
	last_damage = start_hp
	boss_hp = start_hp
	in_boss = true
	await _wait(1.65 if learning else .90)
	await _shot("boss-%d" % index)
	if index == 1:
		var at: Vector3 = stage.spikes.position + Vector3.RIGHT * 1.65
		await _go(at, .34)
		for _i in 120:
			if rules.opened > 0 and rules.trap_latched:
				saw_spikes = true
				break
			await _wait(.12)
		print("SPIKES | %s | at %.1fs" % [saw_spikes, age - started])
		_require(saw_spikes, "everyday movement baited the spikes")
	if index == 2:
		await _shot("mine-arena")
		var at: Vector3 = rules.sites[1] + Vector3.RIGHT * .56
		await _go(at, .26)
		for _i in 112:
			var boss: Vector3 = stage.foe.body.position
			if rules.armor_broken:
				saw_cart = true
				break
			await _wait(.12)
		print("CART | %s | at %.1fs | boss %s" % [saw_cart, age - started, stage.foe.body.position])
		_require(saw_cart, "everyday movement baited a cart collision")
	if index == 3:
		await _drain()
	if index == 4:
		await _go(stage.foe.body.position, 1.44)
		for _i in 80:
			if rules.decoy_active:
				break
			await _wait(.10)
		if rules.decoy_active:
			await _shot("echo")
			await _site(_nearest_site(rules.sites), 1.50)
			await _wait(.12)
		_require(rules.opened > 0 and not rules.decoy_active, "Echo spirits dispelled via F")
	if index == 5:
		await _go(Vector3(0, 0, -2.62), .26)
		await _go(Vector3(-5.6, 0, -2.62), .26)
		for anchor in rules.sites:
			if anchor == rules.sites[1]:
				await _go(Vector3(-5.6, 0, 4.62), .33)
				await _go(Vector3(4.12, 0, 4.65), .33)
			await _go(anchor, 1.73)
			for _i in 180:
				if stage.action == "" and stage.heavy_cd <= 0 and stage.mana >= stage.HEAVY_COST:
					break
				await physics_frame
			_aim(anchor)
			_key(KEY_C)
			await _wait(.84)
		_require(rules.used.count(true) == 2, "Chain anchors broken with C")
	var cleared_ward := false
	while stage.foe.hp > 0 and stage.hp > 0 and age - started < 112.0 and not fail:
		if index == 3 and rules.tide_returned and tide_cycles == 1:
			await _drain()
		if index == 4 and rules.decoy_active:
			await _site(_nearest_site(rules.sites), 1.50)
			await _wait(.12)
		if index == 6 and rules.ward and not cleared_ward:
			await _shot("ward")
			for pos in rules.sites:
				await _site(pos, 1.50)
			cleared_ward = not rules.ward
			_require(cleared_ward, "final ward removed via all three beacons")
		if ((index == 1 and not saw_spikes) or (index == 2 and not saw_cart)) and rules.opened <= 0 and age - started < 23:
			# Wait for openings and bait the environmental stun a second time.
			var at: Vector3 = stage.spikes.position + Vector3.RIGHT * 1.62 if index == 1 else rules.sites[1] + Vector3.RIGHT * .54
			if stage.hero.position.distance_to(at) > .75:
				await _go(at, .45)
			else:
				await _wait(.12)
			continue
		var adds: Array = stage.approach.pack.alive_near(stage.hero.position, 3.2) if stage.approach and stage.approach.get("pack") else []
		if rules and rules.enraged and not shown.has("rage"):
			shown.append("rage")
			await _wait(1.2)
			await _shot("rage-%d" % index)
		if not adds.is_empty():
			if await _dodge_pack():
				continue
			await _attack(_nearest(adds))
			continue
		await _attack(stage.foe, true)
	in_boss = false
	print("BOSS %d | %.1fs | HP %d -> %d (min %d) | hits %d | dodges %d | %s" %
		[index + 1, age - started, start_hp, stage.hp, boss_hp, hit_count, escape_count, ",".join(shown)])
	_require(stage.foe.hp == 0 and stage.hp > 0, "boss defeated using live inputs; remaining boss HP: " + str(stage.foe.hp))
	if index == 3:
		_require(tide_cycles == 2, "both lake phases completed")
	if index == 6:
		_require(cleared_ward, "finale phase 2 played")

func _drain() -> void:
	var rules = stage.boss_rules
	for pos in rules.sites:
		await _site(pos, 1.50)
		await _wait(.49)
	if _require(rules.used.count(true) == 2, "arena sluices opened with F"):
		tide_cycles += 1

func _nearest_site(sites: Array) -> Vector3:
	var best: Vector3 = sites[0]
	for pos: Vector3 in sites:
		if stage.hero.position.distance_squared_to(pos) < stage.hero.position.distance_squared_to(best):
			best = pos
	return best

func _exit_boss(index: int) -> void:
	await _wait(.97)
	if index == 1:
		await _site(stage.captive_site(), 1.38)
		await _wait(.90)
		if not _require(stage.rescued, "freed the cave prisoner"):
			print(stage.hero.position, stage.captive_site(), stage.cage.is_active())
			return
		await _site(stage.winch_site(), 1.03)
		await _wait(2.00)
		if not _require(stage.portal.is_active(), "opened the exit portal"):
			print(stage.hero.position, stage.winch_site(), stage.lever.is_active())
			return
		await _site(stage.portal_site(), .75)
		await _wait(.32)
	elif index == 6:
		await _site(stage.EXIT_MARK, 1.13)
	else:
		await _site(stage.RESCUE_MARK, 1.21)
		await _wait(1.10)
		for _press in (10 if index == 5 else 1):
			if not is_instance_valid(app.stage) or app.selection != index:
				break
			_key(KEY_F)
			await _wait(.34)

func _auction() -> void:
	await _site(stage.BAI, 1.46)
	_require(stage.shopping(), "auction dialogue opens using F")
	_key(KEY_ESCAPE)
	await _wait(.40)
	await _site(stage.EXIT_MARK, 1.24)

func _nearest(targets: Array):
	var best = null
	var best_distance := INF
	for target in targets:
		var d: float = stage.hero.position.distance_squared_to(target.body.position)
		if d < best_distance and target.hp > 0:
			best = target
			best_distance = d
	return best

func _attack(target, boss := false) -> void:
	var pos: Vector3 = target.body.position
	var distance: float = stage.hero.position.distance_to(pos)
	if stage.hp < 62 and stage.dressings > 0:
		_key(KEY_V)
	if boss and distance < 3.8 and stage.has_method("summon_ally"):
		for i in 4:
			if stage.ally_state(stage.SUMMON_IDS[i]) == "ready":
				_key(KEY_1+i)
				_key(KEY_Q)
	_aim(pos)
	if stage.action.is_empty():
		if boss and stage.foe.attack_time >= .0 and stage.roll_cd <= .0 and _expect_hit() and distance < 3.5:
			var d: Vector3 = stage.hero.position - pos
			var side: Vector3 = d.cross(Vector3.UP).normalized()
			var left: Vector3 = stage.hero.position + side * 2.2
			var right: Vector3 = stage.hero.position - side * 2.2
			var roll_at: Vector3 = left if stage.walkable(left, .34) else right
			_aim(roll_at)
			_key(KEY_SPACE)
			escape_count += 1
			await _wait(.53)
			return
		if distance <= 3.65 and stage.magic_cd <= 0 and stage.mana >= stage.MAGIC_COST and stage.lesson == stage.Lesson.FIGHT and (distance > 2.2 or not boss):
			_mouse(MOUSE_BUTTON_RIGHT, stage.camera.unproject_position(pos))
			await _wait(.22)
			return
		if distance <= 2.18 and stage.heavy_cd <= 0 and stage.mana >= stage.HEAVY_COST and (not learning or not boss):
			_key(KEY_C)
			await _wait(.16)
			return
		if distance <= 1.92:
			_sword(pos)
			await _wait(.47 if learning and boss else .20)
			return
	if distance > 1.70 and stage.action != "Dodge_Roll":
		_drive(pos - stage.hero.position, false)
		await _wait(.12)
		_drive(Vector3.ZERO)
	else:
		await _wait(.077)

func _expect_hit() -> bool:
	for w in stage.active_track.get("windows", []):
		var t: float = float(w.from) - stage.foe.attack_time
		if t > .09 and t < .35:
			return true
	return false

func _site(at: Vector3, reach: float) -> void:
	await _go(at, reach)
	if not fail:
		_key(KEY_F)
		await _wait(.10)

func _go(at: Vector3, reach: float, strict := true) -> void:
	if fail or not is_instance_valid(stage):
		return
	var goal := Vector2(at.x, at.z)
	var found := false
	for _retry in 3:
		var current := Vector2(stage.hero.position.x, stage.hero.position.z)
		if current.distance_to(goal) <= reach + .045:
			found = true
			break
		var points := _path(current, goal, maxf(.17, reach - .05))
		if points.is_empty():
			break
		for point in points:
			if not await _move(point):
				break
			if not is_instance_valid(stage):
				return
		if stage.hp <= 0:
			break
	_drive(Vector3.ZERO)
	var reached: bool = is_instance_valid(stage) and Vector2(stage.hero.position.x, stage.hero.position.z).distance_to(goal) <= reach + .13
	if not strict and stage.hp > 0:
		return
	_require((found or reached) and stage.hp > 0, "walk %s from %s (range %.2f)" % [at, stage.hero.position, reach])

func _path(start_at: Vector2, goal: Vector2, reach: float) -> Array[Vector2]:
	if _straight(start_at, goal):
		return [start_at.move_toward(goal, maxf(.0, start_at.distance_to(goal) - reach + .08))]
	var start := Vector2i(roundi(start_at.x * 2), roundi(start_at.y * 2))
	var queue: Array[Vector2i] = [start]
	var parents: Dictionary = {start: start}
	var finish := start
	var found := false
	var cursor := 0
	while cursor < queue.size():
		var cell := queue[cursor]
		cursor += 1
		if (Vector2(cell) * .5).distance_to(goal) <= reach + .08:
			finish = cell
			found = true
			break
		for offset in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = cell + offset
			if parents.has(next) or abs(next.x) > 82 or next.y < -27 or next.y > 142:
				continue
			if not _floor(Vector2(next) * .5):
				continue
			parents[next] = cell
			queue.append(next)
	if not found:
		return []
	var route: Array[Vector2] = []
	while finish != start:
		route.push_front(Vector2(finish) * .5)
		finish = parents[finish]
	var trimmed: Array[Vector2] = []
	var previous := start_at
	while not route.is_empty():
		var last := 0
		for i in range(route.size() - 1, 0, -1):
			if _straight(previous, route[i]):
				last = i
				break
		previous = route[last]
		trimmed.append(previous)
		route = route.slice(last + 1)
	return trimmed

func _straight(a: Vector2, b: Vector2) -> bool:
	var segments := maxi(1, ceili(a.distance_to(b) / .21))
	for i in range(1, segments + 1):
		if not _floor(a.lerp(b, float(i) / segments)):
			return false
	return true

func _floor(at: Vector2) -> bool:
	var point := Vector3(at.x, 0, at.y)
	point.y = stage.ground_height(point)
	return stage.walkable(point, .383)

func _move(goal: Vector2) -> bool:
	var started := age
	while is_instance_valid(stage) and stage.hp > 0 and age - started < 9.5:
		var p: Vector3 = stage.hero.position
		var d := Vector3(goal.x - p.x, 0, goal.y - p.z)
		if d.length() < .115:
			_drive(Vector3.ZERO)
			return true
		_drive(d, d.length() > 1.10 or stage.lesson == stage.Lesson.RUN)
		await physics_frame
	_drive(Vector3.ZERO)
	if stage.hp > 0:
		print("WALK STUCK goal ", goal, " pos ", stage.hero.position)
	return false

func _drive(dir: Vector3, sprint := false) -> void:
	var wanted: Array[int] = []
	if dir.x > .067:
		wanted.append(KEY_D)
	elif dir.x < -.067:
		wanted.append(KEY_A)
	if dir.z > .067:
		wanted.append(KEY_S)
	elif dir.z < -.067:
		wanted.append(KEY_W)
	if sprint and not wanted.is_empty():
		wanted.append(KEY_SHIFT)
	for k in keys:
		if not wanted.has(k):
			_send_key(k, false)
	for k in wanted:
		if not keys.has(k):
			_send_key(k, true)
	keys = wanted

func _key(k: int) -> void:
	_send_key(k, true)
	_send_key(k, false)

func _send_key(k: int, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = k
	event.keycode = k
	event.pressed = pressed
	Input.parse_input_event(event)

func _aim(at: Vector3) -> void:
	var event := InputEventMouseMotion.new()
	at.y = stage.hero.position.y
	event.position = stage.camera.unproject_position(at)
	event.global_position = event.position
	root.push_input(event, true)

func _sword(at: Vector3) -> void:
	at.y = stage.hero.position.y
	_mouse(MOUSE_BUTTON_LEFT, stage.camera.unproject_position(at))

func _click(pos: Vector2) -> void:
	_mouse(MOUSE_BUTTON_LEFT, pos)

func _mouse(button: int, pos: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.button_mask = (MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT) if pressed else 0
		event.position = pos
		event.global_position = pos
		root.push_input(event, true)

func _wait(seconds: float) -> void:
	for _i in maxi(1, roundi(seconds * 60)):
		await physics_frame

func _shot(name: String) -> void:
	if capture_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(capture_dir.path_join("balance-" + name + ".png"))

func _require(ok: bool, title: String) -> bool:
	if fail:
		return false
	if not ok:
		_bad(title)
		return false
	checkpoints += 1
	return true

func _bad(title: String) -> void:
	fail = true
	_drive(Vector3.ZERO)
	printerr("FAILED %.2fs | %s" % [age, title])
	quit(1)
