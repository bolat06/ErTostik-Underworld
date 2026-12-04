extends RefCounted
## Big route monsters that stand between the hero and each chapter boss.
## - Қаңқа батыр (giant skeleton, KayKit CC0 rig): rises from the floor, flanks, two-hit axe combo
## - Үңгір өрмекшісі (giant spider, built from primitives): circles the hero, spits web (slow), leaps
## - Улы бақа (giant toad, built from primitives): hops, tongue lash that pulls, belly slam leaves poison
## - Мыстан кемпір (thrower): keeps her distance, blinks away, lobs poison that lands as a burning pool
## Shared brain: hero-motion prediction, at most two attackers at once, surround slots, leash home.

const MODELS = preload("res://scripts/models.gd")
const Vfx = preload("res://art/vfx/pack.gd")
const JUICE = preload("res://scripts/juice.gd")
const FEEDBACK = preload("res://scripts/combat_feedback.gd")
const MYSTAN := "res://art/characters/enemies/mystan_kempir_animated.glb"
const STYLES := ["mine", "lake", "shadow", "prison", "surface"]
## [plaza ambush pair, middle-floor lair pair, boss adds pair]
const MIX := {
	"mine": [["skeleton", "spider"], ["mystan", "skeleton"], ["skeleton", "skeleton"]],
	"lake": [["frog", "spider"], ["mystan", "frog"], ["frog", "spider"]],
	"shadow": [["spider", "skeleton"], ["mystan", "spider"], ["spider", "spider"]],
	"prison": [["skeleton", "spider"], ["mystan", "frog"], ["skeleton", "mystan"]],
	"surface": [["skeleton", "frog"], ["mystan", "spider"], ["skeleton", "spider"]],
}
const STATS := {
	# hp, move speed, hit damage, body radius
	"skeleton": [84, 2.15, 12, .46],
	"spider": [58, 3.3, 10, .55],
	"frog": [92, 0.0, 11, .6],
	"mystan": [52, 2.3, 8, .4],
	# common pack: only hp and body radius are used here; damage comes from the pack's tuning
	"tas_zhyn": [70, 0.0, 0, .4],
	"uly_ormekshi": [72, 0.0, 0, .45],
	"zhez_sakshy": [96, 0.0, 0, .45],
	"su_ruhy": [74, 0.0, 0, .4],
	"kolenke_bori": [84, 0.0, 0, .42],
	"ot_zhyn": [90, 0.0, 0, .42],
}
const POISON := Color("#9fe04a")
## Common Monsters Pack (from Expeditions V4): animated rigs with their own brain (common_monster.gd).
## Difficulty climbs with the chapter: stone golem -> poison spider -> copper guard -> water spirit
## -> shadow wolf -> fire imp. They hold the extra rooms so each floor takes real fighting.
const COMMON = preload("res://scripts/common_monster.gd")
const COMMON_KINDS := ["tas_zhyn", "uly_ormekshi", "zhez_sakshy", "su_ruhy", "kolenke_bori", "ot_zhyn"]
const EXTRA := {
	"mine": ["tas_zhyn", "zhez_sakshy", "tas_zhyn"],
	"lake": ["uly_ormekshi", "su_ruhy", "uly_ormekshi"],
	"shadow": ["uly_ormekshi", "kolenke_bori", "su_ruhy"],
	"prison": ["zhez_sakshy", "kolenke_bori", "kolenke_bori"],
	"surface": ["kolenke_bori", "ot_zhyn", "ot_zhyn"],
}


class Beast:
	var kind: String
	var key: String
	var actor: RefCounted
	var rig: Node3D
	var player: AnimationPlayer
	var home: Vector3
	var asleep := true
	var awake := false
	var state := "idle"
	var timer := 0.0
	var cooldown := 1.2
	var mark := Vector3.ZERO
	var start := Vector3.ZERO
	var slot := 0.0
	var gait := 0.0
	var legs: Array[Node3D] = []
	var prop: Node3D
	var max_hp := 1
	var power := 1.0
	var blink_cd := 0.0
	var combo := 0
	var fled := false
	var strafe := 1.0
	var brain: Node3D


var host: Node3D
var route: RefCounted
var style: String
var tier := 0
var beasts: Array[Beast] = []
var pools: Array[Dictionary] = []
var shots: Array[Dictionary] = []
var slain: Array[String] = []
var hero_last := Vector3.ZERO
var hero_vel := Vector3.ZERO
var slow_time := 0.0
var ambushed := false
var adds_called := false
var clock := 0.0


func _init(chapter: Node3D, owner: RefCounted, style_name: String) -> void:
	host = chapter
	route = owner
	style = style_name
	tier = maxi(0, STYLES.find(style))


# ------------------------------------------------------------------ lifecycle

func reset() -> void:
	for beast in beasts:
		if is_instance_valid(beast.brain):
			beast.brain.dispose()
		if is_instance_valid(beast.actor.body) and not beast.actor.body.is_queued_for_deletion():
			beast.actor.body.queue_free()
		host.foes.erase(beast.actor)
	beasts.clear()
	for pool in pools:
		if is_instance_valid(pool.node):
			pool.node.queue_free()
	pools.clear()
	for shot in shots:
		if is_instance_valid(shot.node):
			shot.node.queue_free()
	shots.clear()
	slow_time = 0.0
	ambushed = false
	adds_called = false
	if not MIX.has(style):
		return
	var plaza: Rect2 = route._rect(route.data.plaza)
	var pair: Array = MIX[style][0]
	# inward of the plaza corners: the trader's table stands near the east wall
	_place("ambush0", pair[0], Vector3(minf(-3.2, plaza.position.x + 3.6), 6.4, plaza.position.y + 2.6), true)
	_place("ambush1", pair[1], Vector3(maxf(3.2, plaza.end.x - 3.6), 6.4, plaza.position.y + 2.2), true)
	var lair := _lair_points()
	pair = MIX[style][1]
	for i in mini(2, lair.size()):
		_place("lair%d" % i, pair[i], lair[i], false)
	var extra: Array = EXTRA.get(style, [])
	var spots := _lair_points(2 + extra.size(), 5.0)
	for i in range(2, spots.size()):
		_place("extra%d" % (i - 2), extra[i - 2], spots[i], false)


func _place(key: String, kind: String, at: Vector3, buried: bool, power := 1.0) -> Beast:
	if slain.has(key):
		return null
	var stat: Array = STATS[kind]
	var beast := Beast.new()
	beast.kind = kind
	beast.key = key
	beast.home = at
	beast.power = power
	beast.max_hp = roundi(stat[0] * (1.0 + tier * .12) * power)
	beast.actor = host.spawn_beast(at, beast.max_hp)
	beast.slot = randf() * TAU
	beast.strafe = 1.0 if randf() < .5 else -1.0
	beast.cooldown = 1.0 + randf() * .8
	match kind:
		"skeleton":
			_build_skeleton(beast)
		"spider":
			_build_spider(beast)
		"frog":
			_build_frog(beast)
		"mystan":
			_build_mystan(beast)
		_:
			_build_common(beast)
	host.face(beast.actor.body, Vector3.BACK)
	if buried:
		beast.asleep = true
		beast.actor.body.hide()
		host.foes.erase(beast.actor)
	else:
		beast.asleep = false
	beasts.append(beast)
	return beast


func _lair_points(count := 2, spacing := 7.0) -> Array[Vector3]:
	var picks: Array[Vector3] = []
	var rooms: Array = route.data.rooms.duplicate()
	rooms.sort_custom(func(a: Array, b: Array): return a[2] * a[3] > b[2] * b[3])
	for row: Array in rooms:
		if minf(row[2], row[3]) < 3.0:
			continue
		var rect := Rect2(row[0], row[1], row[2], row[3])
		var c := rect.get_center()
		if c.y > 32.5 or c.y < 17.5 or absf(c.x) < 2.5:
			continue
		var clash := false
		for group: Dictionary in route.data.groups:
			if route._rect(group.area).grow(1.2).has_point(c):
				clash = true
		for control: Array in route.data.controls:
			if Vector2(control[0], control[1]).distance_to(c) < 2.6:
				clash = true
		for other in picks:
			if Vector2(other.x, other.z).distance_to(c) < spacing:
				clash = true
		var at := Vector3(c.x, 3.2, c.y)
		if clash or not host.walkable(at, .62):
			continue
		picks.append(at)
		if picks.size() == count:
			break
	return picks


## Boss phase two: two smaller monsters rise at the arena edges.
func call_adds() -> void:
	if adds_called or not MIX.has(style):
		return
	adds_called = true
	var pair: Array = MIX[style][2]
	var spots := [Vector3(-3.4, 0, 3.2), Vector3(3.4, 0, 3.2)]
	for i in 2:
		var at: Vector3 = spots[i]
		if not host.walkable(at, .6):
			at = Vector3(spots[i].x * .5, 0, 2.0)
		var beast := _place("add%d_%d" % [i, randi()], pair[i], at, true, .55)
		if beast:
			_emerge(beast)


func defeat(target: RefCounted) -> bool:
	for beast in beasts:
		if beast.actor != target:
			continue
		beasts.erase(beast)
		host.foes.erase(target)
		if not beast.key.begins_with("add"):
			slain.append(beast.key)
		_clear_prop(beast)
		var body: Node3D = target.body
		var tint := POISON if beast.kind in ["mystan", "frog"] else Color("#cfe6ff")
		JUICE.death(host.effects, body, tint, beast.kind in ["skeleton", "mystan"])
		JUICE.kick(host.camera, .18)
		Sfx.play("down")
		if is_instance_valid(beast.brain):
			beast.brain.die()
		elif beast.player:
			host.play(beast.player, "Death_A" if beast.kind == "skeleton" else "Death")
		elif is_instance_valid(beast.rig):
			var flip := beast.rig.create_tween()
			flip.tween_property(beast.rig, "rotation:z", PI * .92, .35).set_trans(Tween.TRANS_BACK)
			flip.parallel().tween_property(beast.rig, "position:y", .5, .35)
			flip.tween_interval(.4)
			flip.tween_property(beast.rig, "position:y", -1.4, .5)
		var bounty := 6 + tier
		Game.data.gold += bounty
		FEEDBACK.show_damage(host.effects, body.position + Vector3.UP * .6, "+%d ◆" % bounty, Color("#ffd56b"))
		# a fallen monster's spirit restores a little strength
		if host.hp > 0 and host.hp < host.MAX_HP:
			host.hp = mini(host.MAX_HP, host.hp + 8)
			Vfx.spawn(host.effects, "healing", host.hero.global_transform, {"radius": .9})
			FEEDBACK.show_damage(host.effects, host.hero.position + Vector3.UP * .9, "+8", Color("#8dffa8"))
		var timer := body.create_tween()
		timer.tween_interval(1.4)
		timer.tween_callback(body.queue_free)
		host.update_hud()
		return true
	return false


func alive_near(at: Vector3, radius: float) -> Array:
	var out: Array = []
	for beast in beasts:
		if beast.awake and beast.actor.hp > 0 and beast.actor.body.position.distance_to(at) < radius:
			out.append(beast.actor)
	return out


func speed_factor(at: Vector3) -> float:
	var factor := .62 if slow_time > 0.0 else 1.0
	for pool in pools:
		if _inside(at, pool):
			factor = minf(factor, pool.slow)
	return factor


func lead(seconds: float) -> Vector3:
	var v := hero_vel
	v.y = 0
	return v.limit_length(7.0) * seconds


# ------------------------------------------------------------------ per frame

func tick(delta: float) -> void:
	clock += delta
	var hero: Node3D = host.hero
	if delta > 0.0:
		var v := (hero.position - hero_last) / delta
		hero_vel = hero_vel.lerp(v if v.length() < 14.0 else Vector3.ZERO, minf(1.0, delta * 8.0))
	hero_last = hero.position
	slow_time = maxf(0.0, slow_time - delta)
	_tick_shots(delta)
	_tick_pools(delta)
	if host.hp <= 0 or host.finished:
		return
	if not ambushed and route.guide_seen and hero.position.y > 5.0 and hero.position.z < route.data.plaza[1] + 6.2:
		ambushed = true
		for beast in beasts:
			if beast.asleep and beast.key.begins_with("ambush"):
				_emerge(beast)
	for beast in beasts.duplicate():
		if beast.asleep or not is_instance_valid(beast.actor.body) or beast.actor.hp <= 0:
			continue
		var body: Node3D = beast.actor.body
		var to_hero: Vector3 = hero.position - body.position
		var same_floor := absf(to_hero.y) < 1.2
		to_hero.y = 0
		if is_instance_valid(beast.brain):
			# the pack's own brain: chase, telegraph, strike, leash home
			if not beast.awake and same_floor and to_hero.length() < 7.6 and not host.reading:
				_wake(beast)
			if beast.awake and same_floor and not host.reading:
				beast.brain.tick(delta)
			else:
				beast.brain.animation.advance(delta)
			continue
		if not beast.awake:
			if same_floor and to_hero.length() < 7.6 and not host.reading:
				_wake(beast)
			else:
				_idle_anim(beast, delta)
				continue
		if not same_floor or body.position.distance_to(beast.home) > 17.0:
			_go_home(beast, delta)
			continue
		if host.reading:
			_idle_anim(beast, delta)
			continue
		beast.cooldown = maxf(0.0, beast.cooldown - delta)
		beast.blink_cd = maxf(0.0, beast.blink_cd - delta)
		var attackers := 0
		for other in beasts:
			if other != beast and other.state in ["wind", "act"]:
				attackers += 1
		match beast.kind:
			"skeleton":
				_think_skeleton(beast, to_hero, attackers < 2, delta)
			"spider":
				_think_spider(beast, to_hero, attackers < 2, delta)
			"frog":
				_think_frog(beast, to_hero, attackers < 2, delta)
			"mystan":
				_think_mystan(beast, to_hero, attackers < 2, delta)
		_animate_legs(beast, delta)


func _wake(beast: Beast) -> void:
	beast.awake = true
	beast.state = "chase"
	beast.cooldown = .9 + randf() * .6
	var body: Node3D = beast.actor.body
	FEEDBACK.show_damage(host.effects, body.position + Vector3.UP * 1.6, "!", Color("#ff6a4a"), true)
	if beast.kind == "mystan":
		host.play(beast.player, "Laugh")
	Sfx.play("roar")


func _emerge(beast: Beast) -> void:
	beast.asleep = false
	var body: Node3D = beast.actor.body
	if not host.foes.has(beast.actor):
		host.foes.append(beast.actor)
	body.show()
	var rest := body.position
	body.position = rest - Vector3.UP * 1.7
	var rise := body.create_tween()
	rise.tween_property(body, "position", rest, .75).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise.tween_callback(func(): _wake(beast))
	Vfx.spawn(host.effects, "heavy_shock", Transform3D(Basis.IDENTITY, rest), {"radius": 1.6})
	Vfx.spawn(host.effects, "ghost_illusion", Transform3D(Basis.IDENTITY, rest), {"radius": 1.2})
	JUICE.kick(host.camera, .2)
	Sfx.play("quake")
	if beast.kind == "skeleton":
		host.play(beast.player, "Skeletons_Awaken_Floor")


func _go_home(beast: Beast, delta: float) -> void:
	_clear_prop(beast)
	beast.state = "chase"
	var body: Node3D = beast.actor.body
	var back := beast.home - body.position
	back.y = 0
	if back.length() < .3:
		beast.awake = false
		_idle_anim(beast, delta)
		return
	_walk(beast, back.normalized(), STATS[beast.kind][1] * 1.2, delta)
	beast.actor.hp = mini(beast.max_hp, beast.actor.hp + roundi(delta * 20.0))


# ------------------------------------------------------------------ brains

func _slot_point(beast: Beast, radius: float) -> Vector3:
	# Spread attackers around the hero instead of queuing behind each other.
	var count := 0
	var index := 0
	for other in beasts:
		if other.awake and other.kind != "mystan":
			if other == beast:
				index = count
			count += 1
	var angle := beast.slot + float(index) * TAU / maxf(1.0, count)
	return host.hero.position + Vector3(sin(angle), 0, cos(angle)) * radius


func _think_skeleton(beast: Beast, to_hero: Vector3, may_attack: bool, delta: float) -> void:
	var body: Node3D = beast.actor.body
	var dist := to_hero.length()
	match beast.state:
		"wind":
			beast.timer += delta
			if beast.timer >= .58:
				beast.state = "act"
				beast.timer = 0.0
				Vfx.spawn(host.effects, "heavy_shock", Transform3D(Basis.IDENTITY, beast.mark), {"radius": 1.55})
				Sfx.play("slash")
				_hurt_hero(beast.mark, 1.55, _damage(beast))
		"act":
			beast.timer += delta
			if beast.timer >= .42:
				var follow: bool = beast.combo == 0 and (randf() < .55 or beast.actor.hp < beast.max_hp * .6) and dist < 3.4
				if follow:
					beast.combo = 1
					_skeleton_swing(beast, to_hero)
				else:
					beast.combo = 0
					beast.state = "recover"
					beast.timer = 0.0
					host.play(beast.player, "Idle_Combat")
		"recover":
			beast.timer += delta
			if beast.timer >= 1.0:
				beast.state = "chase"
		_:
			if dist <= 2.45 and beast.cooldown <= 0.0 and may_attack:
				_skeleton_swing(beast, to_hero)
				return
			var goal: Vector3 = _slot_point(beast, 1.9) if dist < 4.5 else host.hero.position
			var dir: Vector3 = goal - body.position
			dir.y = 0
			if dir.length() > .35:
				_walk(beast, dir.normalized(), STATS.skeleton[1], delta)
			else:
				host.face(body, to_hero)
				host.play(beast.player, "Idle_Combat")


func _skeleton_swing(beast: Beast, to_hero: Vector3) -> void:
	var body: Node3D = beast.actor.body
	var aim: Vector3 = host.hero.position + lead(.4) - body.position
	aim.y = 0
	host.face(body, aim if aim.length() > .2 else to_hero)
	beast.mark = body.position + aim.limit_length(1.5)
	beast.mark.y = host.hero.position.y
	beast.state = "wind"
	beast.timer = 0.0
	beast.cooldown = 1.6
	if beast.player:
		beast.player.stop()
	host.play(beast.player, "2H_Melee_Attack_Chop" if beast.combo == 0 else "2H_Melee_Attack_Slice", 1.05)
	Vfx.spawn(host.effects, "warn_disk", Transform3D(Basis.IDENTITY, beast.mark), {"radius": 1.55, "duration": .58})


func _think_spider(beast: Beast, to_hero: Vector3, may_attack: bool, delta: float) -> void:
	var body: Node3D = beast.actor.body
	var dist := to_hero.length()
	match beast.state:
		"wind":
			beast.timer += delta
			beast.rig.rotation.x = lerpf(beast.rig.rotation.x, -.45, delta * 8.0)
			if beast.timer >= .5:
				beast.rig.rotation.x = 0.0
				if beast.combo == 1:
					_shoot(beast, "web")
					beast.state = "recover"
					beast.timer = 0.0
				else:
					beast.state = "act"
					beast.timer = 0.0
					beast.start = body.position
		"act":
			# leap along an arc onto the marked spot
			beast.timer += delta
			var t := minf(1.0, beast.timer / .46)
			var flat := beast.start.lerp(beast.mark, t)
			host.move_body(body, Vector3(flat.x - body.position.x, 0, flat.z - body.position.z), STATS.spider[3])
			beast.rig.position.y = sin(t * PI) * 1.6
			if t >= 1.0:
				beast.rig.position.y = 0.0
				Vfx.spawn(host.effects, "heavy_shock", Transform3D(Basis.IDENTITY, body.position), {"radius": 1.6})
				Sfx.play("boom")
				JUICE.kick(host.camera, .12)
				_hurt_hero(body.position, 1.6, _damage(beast))
				beast.state = "recover"
				beast.timer = 0.0
		"recover":
			beast.timer += delta
			if beast.timer >= .75:
				beast.state = "chase"
		"flee":
			beast.timer += delta
			_walk(beast, -to_hero.normalized(), STATS.spider[1] * 1.15, delta)
			if beast.timer >= 1.6:
				beast.state = "chase"
		_:
			if not beast.fled and beast.actor.hp < beast.max_hp * .35:
				beast.fled = true
				beast.state = "flee"
				beast.timer = 0.0
				Sfx.play("hurt")
				return
			if may_attack and beast.cooldown <= 0.0 and dist < 6.5:
				beast.cooldown = 2.3
				beast.state = "wind"
				beast.timer = 0.0
				host.face(body, to_hero)
				if dist > 3.2 and randf() < .5:
					beast.combo = 1
					beast.mark = host.hero.position + lead(.45)
				else:
					beast.combo = 0
					beast.mark = host.hero.position + lead(.5)
					beast.mark.y = host.hero.position.y
					Vfx.spawn(host.effects, "warn_disk", Transform3D(Basis.IDENTITY, beast.mark), {"radius": 1.6, "duration": .96})
				return
			# circle the hero at a menacing distance, closing in slowly
			var ring := 3.6 if beast.cooldown > .4 else 2.2
			var tangent := Vector3(-to_hero.z, 0, to_hero.x).normalized() * beast.strafe
			var radial := to_hero.normalized() * clampf((dist - ring) * .8, -1.0, 1.0)
			var dir: Vector3 = (tangent * .85 + radial).normalized()
			if not _walk(beast, dir, STATS.spider[1], delta):
				beast.strafe = -beast.strafe
			host.face(body, to_hero)


func _think_frog(beast: Beast, to_hero: Vector3, may_attack: bool, delta: float) -> void:
	var body: Node3D = beast.actor.body
	var dist := to_hero.length()
	match beast.state:
		"wind":
			beast.timer += delta
			if beast.timer >= .55:
				beast.state = "act"
				beast.timer = 0.0
				Sfx.play("shoot")
		"act":
			beast.timer += delta
			if beast.combo == 1:
				# tongue lash
				var reach := body.position.distance_to(beast.mark)
				var t := minf(1.0, beast.timer / .14)
				if beast.timer > .3:
					t = maxf(0.0, 1.0 - (beast.timer - .3) / .2)
				_tongue(beast, reach * t)
				if beast.timer - delta < .14 and beast.timer >= .14:
					if _near_segment(body.position, beast.mark, host.hero.position, .62) and _can_hurt():
						host.take_arena_damage(_damage(beast) - 3)
						var pull: Vector3 = (body.position - host.hero.position)
						pull.y = 0
						host.move_body(host.hero, pull.normalized() * minf(1.8, maxf(0.0, pull.length() - 1.4)), .34)
				if beast.timer >= .5:
					_clear_prop(beast)
					beast.state = "recover"
					beast.timer = 0.0
			else:
				# belly slam: jump up, crash down, leave poison
				var t := minf(1.0, beast.timer / .55)
				beast.rig.position.y = sin(t * PI) * 1.4
				if t >= 1.0:
					beast.rig.position.y = 0.0
					Vfx.spawn(host.effects, "heavy_shock", Transform3D(Basis.IDENTITY, body.position), {"radius": 2.0})
					Sfx.play("quake")
					JUICE.kick(host.camera, .16)
					_hurt_hero(body.position, 2.0, _damage(beast))
					_pool(body.position, 1.2, 1.8, POISON, .8, 2)
					beast.state = "recover"
					beast.timer = 0.0
		"recover":
			beast.timer += delta
			if beast.timer >= .8:
				beast.state = "chase"
		_:
			if may_attack and beast.cooldown <= 0.0:
				if dist < 2.3:
					beast.combo = 0
					beast.state = "wind"
					beast.timer = 0.0
					beast.cooldown = 2.4
					Vfx.spawn(host.effects, "warn_disk", Transform3D(Basis.IDENTITY, body.position), {"radius": 2.0, "duration": 1.1})
					return
				if dist < 5.6:
					beast.combo = 1
					beast.state = "wind"
					beast.timer = 0.0
					beast.cooldown = 2.1
					var aim: Vector3 = host.hero.position + lead(.35)
					var d: Vector3 = aim - body.position
					d.y = 0
					beast.mark = body.position + d.normalized() * minf(5.8, d.length() + .6)
					host.face(body, d)
					_warn_line(beast, body.position, beast.mark)
					return
			# hop toward a flanking spot
			beast.timer += delta
			var goal: Vector3 = _slot_point(beast, 3.0) if dist < 6.0 else host.hero.position
			var dir: Vector3 = goal - body.position
			dir.y = 0
			var phase := fmod(beast.timer, .75) / .75
			if phase < .45 and dir.length() > .4:
				host.face(body, dir)
				host.move_body(body, dir.normalized() * 4.2 * delta, STATS.frog[3])
				beast.rig.position.y = sin(phase / .45 * PI) * .55
			else:
				beast.rig.position.y = 0.0
				host.face(body, to_hero)


func _think_mystan(beast: Beast, to_hero: Vector3, may_attack: bool, delta: float) -> void:
	var body: Node3D = beast.actor.body
	var dist := to_hero.length()
	match beast.state:
		"wind":
			beast.timer += delta
			var release := .46 if beast.combo != 2 else .76
			if beast.timer >= release:
				beast.state = "act"
				beast.timer = 0.0
				if beast.combo == 2:
					Vfx.spawn(host.effects, "mystan_poison", Transform3D(Basis.IDENTITY, body.position), {"radius": 1.9})
					_hurt_hero(body.position, 1.9, _damage(beast) + 1)
					_pool(body.position, 1.6, 2.4, POISON, .75, 2)
				else:
					_shoot(beast, "orb")
					if beast.combo == 1:
						for side in [-1.0, 1.0]:
							var across: Vector3 = Vector3(-to_hero.z, 0, to_hero.x).normalized() * 2.1 * side
							_shoot(beast, "orb", beast.mark + across)
		"act":
			beast.timer += delta
			if beast.timer >= .6:
				beast.state = "chase"
				host.play(beast.player, "Combat_Idle")
		"blink":
			beast.timer += delta
			if beast.timer >= .45:
				beast.state = "chase"
		_:
			host.face(body, to_hero)
			# too close: back away, or vanish and reappear behind cover
			if dist < 3.4:
				if beast.cooldown <= 0.0 and may_attack and (beast.blink_cd > 0.0 or dist < 1.9):
					_mystan_cast(beast, 2)
					return
				var away := -to_hero.normalized()
				if not _walk(beast, away, STATS.mystan[1], delta, false) and beast.blink_cd <= 0.0:
					_blink(beast, to_hero)
				return
			if dist <= 9.5 and beast.cooldown <= 0.0 and may_attack:
				_mystan_cast(beast, 1 if beast.actor.hp < beast.max_hp * .5 else 0)
				return
			if dist > 7.0:
				_walk(beast, to_hero.normalized(), STATS.mystan[1], delta)
			else:
				# drift sideways so she is never a still target
				var tangent := Vector3(-to_hero.z, 0, to_hero.x).normalized() * beast.strafe
				if not _walk(beast, tangent, STATS.mystan[1] * .55, delta, false):
					beast.strafe = -beast.strafe
				host.face(body, to_hero)


func _mystan_cast(beast: Beast, kind: int) -> void:
	var body: Node3D = beast.actor.body
	beast.combo = kind
	beast.state = "wind"
	beast.timer = 0.0
	beast.cooldown = 2.2 if kind == 1 else 2.8
	if beast.player:
		beast.player.stop()
	if kind == 2:
		host.play(beast.player, "PoisonCloud")
		Vfx.spawn(host.effects, "warn_disk", Transform3D(Basis.IDENTITY, body.position), {"radius": 1.9, "duration": .76})
		return
	host.play(beast.player, "Throw")
	# aim where the hero will be when the orb lands
	beast.mark = host.hero.position + lead(.95)
	beast.mark.y = host.hero.position.y
	Vfx.spawn(host.effects, "warn_disk", Transform3D(Basis.IDENTITY, beast.mark), {"radius": 1.45, "duration": 1.3})


func _blink(beast: Beast, to_hero: Vector3) -> void:
	var body: Node3D = beast.actor.body
	beast.blink_cd = 6.0
	var side := Vector3(-to_hero.z, 0, to_hero.x).normalized()
	for candidate in [side * 4.5 - to_hero.normalized() * 2.0, -side * 4.5 - to_hero.normalized() * 2.0, -to_hero.normalized() * 5.0, side * 3.0, -side * 3.0]:
		var at: Vector3 = body.position + candidate
		at.y = host.ground_height(at)
		if _open_line(body.position, at, STATS.mystan[3]) and at.distance_to(beast.home) < 15.0:
			Vfx.spawn(host.effects, "ghost_illusion", body.global_transform, {"radius": 1.0})
			body.position = at
			Vfx.spawn(host.effects, "ghost_illusion", body.global_transform, {"radius": 1.0})
			host.play(beast.player, "Teleport")
			Sfx.play("magic")
			beast.state = "blink"
			beast.timer = 0.0
			beast.cooldown = minf(beast.cooldown, .5)
			return


# ------------------------------------------------------------------ shared moves

func _walk(beast: Beast, dir: Vector3, speed: float, delta: float, turn := true) -> bool:
	var body: Node3D = beast.actor.body
	# keep a little personal space from the other monsters
	for other in beasts:
		if other != beast and other.awake:
			var gap: Vector3 = body.position - other.actor.body.position
			gap.y = 0
			if gap.length() < 1.6 and gap.length() > .01:
				dir += gap.normalized() * (1.6 - gap.length()) * .8
	dir.y = 0
	if dir.length() < .01:
		return false
	dir = dir.normalized()
	if turn:
		host.face(body, dir)
	var moved: bool = host.move_body(body, dir * speed * delta, STATS[beast.kind][3])
	beast.gait += delta * speed * 2.6
	if beast.player:
		host.play(beast.player, "Walking_D_Skeletons" if beast.kind == "skeleton" else "Walk")
	return moved


func _build_common(beast: Beast) -> void:
	var body: Node3D = beast.actor.body
	var brain := COMMON.new()
	brain.name = "Brain"
	body.add_child(brain)
	brain.setup(beast.kind, host.hero, host.effects,
		func(offset: Vector3, radius: float) -> bool: return host.move_body(body, offset, radius),
		func(a: Vector3, b: Vector3) -> bool: return _open_line(a, b, .15),
		func(amount: int) -> bool:
			if not _can_hurt():
				return false
			host.take_arena_damage(amount + tier)
			return true,
		12.5, 1.6)
	beast.brain = brain
	# the pack is modelled small; enlarge so it reads at the iso camera distance
	body.scale = Vector3.ONE * {"uly_ormekshi": 1.6, "kolenke_bori": 1.45, "su_ruhy": 1.3}.get(beast.kind, 1.2)
	beast.actor.common = brain


func _idle_anim(beast: Beast, delta: float) -> void:
	if beast.player and beast.state != "wind":
		host.play(beast.player, "Idle")
	if beast.kind == "spider" or beast.kind == "frog":
		beast.gait += delta * .6
		_animate_legs(beast, delta)


func _damage(beast: Beast) -> int:
	return maxi(3, roundi((STATS[beast.kind][2] + tier * .5) * lerpf(.6, 1.0, beast.power)))


func _can_hurt() -> bool:
	return host.hp > 0 and not host.evading() and host.inv <= 0


func _hurt_hero(at: Vector3, radius: float, amount: int) -> bool:
	var offset: Vector3 = host.hero.position - at
	if absf(offset.y) > 1.2:
		return false
	offset.y = 0
	if offset.length() <= radius and _can_hurt():
		host.take_arena_damage(amount)
		return true
	return false


## Every step between two points is floor: no blinking through walls into closed rooms.
func _open_line(from: Vector3, to: Vector3, radius: float) -> bool:
	var steps := maxi(1, ceili(from.distance_to(to) / .3))
	for i in range(1, steps + 1):
		var at := from.lerp(to, float(i) / steps)
		at.y = host.ground_height(at)
		if not host.walkable(at, radius):
			return false
	return true


static func _near_segment(a: Vector3, b: Vector3, p: Vector3, width: float) -> bool:
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var ap := Vector2(p.x - a.x, p.z - a.z)
	var t := clampf(ap.dot(ab) / maxf(.001, ab.length_squared()), 0.0, 1.0)
	return (ap - ab * t).length() <= width


func _inside(at: Vector3, pool: Dictionary) -> bool:
	var p: Vector3 = pool.at
	return absf(at.y - p.y) < 1.0 and Vector2(at.x - p.x, at.z - p.z).length() <= pool.radius


# ------------------------------------------------------------------ projectiles and poison

func _shoot(beast: Beast, kind: String, target := Vector3.INF) -> void:
	var body: Node3D = beast.actor.body
	var to: Vector3 = beast.mark if target == Vector3.INF else target
	to.y = host.ground_height(to)
	var from: Vector3 = body.position + Vector3.UP * (1.7 if kind == "orb" else .7) + (-body.basis.z) * .5
	var node := Node3D.new()
	host.effects.add_child(node)
	node.position = from
	var tint := POISON if kind == "orb" else Color("#eef3f6")
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = .22 if kind == "orb" else .16
	sphere.height = sphere.radius * 2.0
	ball.mesh = sphere
	ball.material_override = _glow(tint, 5.0 if kind == "orb" else 1.5)
	node.add_child(ball)
	var light := OmniLight3D.new()
	light.light_color = tint
	light.light_energy = 2.4 if kind == "orb" else .8
	light.omni_range = 3.0
	node.add_child(light)
	var trail := _bubbles(node, tint, .18, 24, Vector3(0, .2, 0), .6)
	trail.local_coords = false
	var flight: float = clampf(from.distance_to(to) / 8.5, .45, 1.1)
	if kind == "orb":
		Sfx.play("magic")
	else:
		Sfx.play("shoot")
	shots.append({"node": node, "from": from, "to": to, "t": 0.0, "dur": flight, "kind": kind, "power": _damage(beast)})


func _tick_shots(delta: float) -> void:
	for shot in shots.duplicate():
		var node: Node3D = shot.node
		if not is_instance_valid(node):
			shots.erase(shot)
			continue
		shot.t += delta
		var t: float = minf(1.0, shot.t / shot.dur)
		var arc: float = (2.2 if shot.kind == "orb" else .7) * sin(t * PI)
		node.position = (shot.from as Vector3).lerp(shot.to, t) + Vector3.UP * arc
		if t < 1.0:
			continue
		shots.erase(shot)
		var at: Vector3 = shot.to
		if shot.kind == "orb":
			Vfx.spawn(host.effects, "mystan_poison", Transform3D(Basis.IDENTITY, at), {"radius": 1.45})
			Sfx.play("hit")
			_hurt_hero(at, 1.45, shot.power)
			_pool(at, 1.55, 5.0)
		else:
			if _hurt_hero(at, 1.0, maxi(3, shot.power - 5)):
				slow_time = 2.4
			_pool(at, 1.1, 3.0, Color("#dfe8ee"), .55, 0)
		node.queue_free()


func _pool(at: Vector3, radius: float, life: float, tint := POISON, slow := .72, damage := 3) -> void:
	at.y = host.ground_height(at)
	var node := Node3D.new()
	host.effects.add_child(node)
	node.position = at + Vector3.UP * .04
	var disk := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = .03
	mesh.radial_segments = 28
	disk.mesh = mesh
	var mat := _glow(tint, 1.6)
	mat.albedo_color = Color(tint, .55)
	disk.material_override = mat
	node.add_child(disk)
	disk.scale = Vector3(.2, 1, .2)
	var grow := disk.create_tween()
	grow.tween_property(disk, "scale", Vector3.ONE, .25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if damage > 0:
		_bubbles(node, tint, radius * .8, 26, Vector3(0, .9, 0), 1.2)
		var light := OmniLight3D.new()
		light.light_color = tint
		light.light_energy = 1.4
		light.omni_range = radius * 2.4
		light.position.y = .5
		node.add_child(light)
	pools.append({"node": node, "at": at, "radius": radius, "life": life, "full": life, "tick": .2, "slow": slow, "damage": damage, "mat": mat})


func _tick_pools(delta: float) -> void:
	for pool in pools.duplicate():
		pool.life -= delta
		var node: Node3D = pool.node
		if pool.life <= 0.0 or not is_instance_valid(node):
			pools.erase(pool)
			if is_instance_valid(node):
				node.queue_free()
			continue
		if pool.life < .6:
			(pool.mat as StandardMaterial3D).albedo_color.a = .55 * pool.life / .6
		if pool.damage > 0 and _inside(host.hero.position, pool) and host.hp > 0:
			pool.tick -= delta
			if pool.tick <= 0.0:
				pool.tick = .6
				if host.inv <= 0 and not host.evading():
					host.hp = maxi(1, host.hp - pool.damage)
					FEEDBACK.show_damage(host.effects, host.hero.position, str(pool.damage), POISON)
					host.update_hud()


static func _glow(tint: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = tint
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = energy
	return mat


static func _bubbles(parent: Node3D, tint: Color, spread: float, amount: int, rise: Vector3, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = spread
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = rise.length() * .5
	p.initial_velocity_max = rise.length() * 1.2
	p.gravity = Vector3.ZERO
	var mesh := SphereMesh.new()
	mesh.radius = .05
	mesh.height = .1
	mesh.radial_segments = 6
	mesh.rings = 3
	p.mesh = mesh
	p.material_override = _glow(tint, 3.0)
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	parent.add_child(p)
	p.emitting = true
	return p


# ------------------------------------------------------------------ telegraphs for frog tongue

func _warn_line(beast: Beast, from: Vector3, to: Vector3) -> void:
	_clear_prop(beast)
	var strip := MeshInstance3D.new()
	var box := BoxMesh.new()
	var length := from.distance_to(to)
	box.size = Vector3(1.1, .02, length)
	strip.mesh = box
	strip.material_override = _glow(Color("#ff7a4a"), 1.4)
	(strip.material_override as StandardMaterial3D).albedo_color.a = .35
	host.effects.add_child(strip)
	strip.position = (from + to) * .5 + Vector3.UP * .06
	strip.look_at(to + Vector3.UP * .06, Vector3.UP)
	beast.prop = strip


func _tongue(beast: Beast, reach: float) -> void:
	var body: Node3D = beast.actor.body
	if not is_instance_valid(beast.prop) or beast.prop.get_meta("tongue", false) == false:
		_clear_prop(beast)
		var tongue := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = .12
		cyl.bottom_radius = .16
		cyl.height = 1.0
		tongue.mesh = cyl
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#e0577a")
		mat.roughness = .3
		mat.emission_enabled = true
		mat.emission = Color("#e0577a")
		mat.emission_energy_multiplier = .4
		tongue.material_override = mat
		tongue.set_meta("tongue", true)
		host.effects.add_child(tongue)
		beast.prop = tongue
	var tongue: MeshInstance3D = beast.prop
	var dir: Vector3 = beast.mark - body.position
	dir.y = 0
	dir = dir.normalized()
	var mouth := body.position + Vector3.UP * .75 + dir * .7
	tongue.visible = reach > .05
	tongue.position = mouth + dir * reach * .5
	tongue.basis = Basis(Quaternion(Vector3.UP, dir)) * Basis.from_scale(Vector3(1, maxf(.05, reach), 1))


func _clear_prop(beast: Beast) -> void:
	if is_instance_valid(beast.prop):
		beast.prop.queue_free()
	beast.prop = null


# ------------------------------------------------------------------ bodies

func _build_skeleton(beast: Beast) -> void:
	var tints := {"mine": Color("#f3d9b0"), "lake": Color("#cfe9f2"), "shadow": Color("#d4c2ff"), "prison": Color("#ffc9b5"), "surface": Color("#f6e3bd")}
	var info := MODELS.rig(beast.actor.body, {"file": "Skeleton_Warrior", "s": 1.55 * lerpf(.82, 1.0, beast.power),
		"props": ["Skeleton_Axe"], "tint": tints.get(style, Color.WHITE)})
	# KayKit models look down +Z; the game's actors look down -Z
	(beast.actor.body.get_child(0) as Node3D).rotation.y = PI
	beast.player = info.get("ap")
	beast.actor.player = beast.player
	if beast.player:
		for clip in ["Walking_D_Skeletons", "Idle_Combat"]:
			if beast.player.has_animation(clip):
				beast.player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	# burning eye sockets
	var eye := OmniLight3D.new()
	eye.light_color = Color("#7ff0ff") if style != "shadow" else Color("#c58bff")
	eye.light_energy = 1.6
	eye.omni_range = 2.4
	eye.position = Vector3(0, 2.7 * lerpf(.82, 1.0, beast.power), -.3)
	beast.actor.body.add_child(eye)


func _build_mystan(beast: Beast) -> void:
	var visual: Node3D = host.load_model(beast.actor.body, MYSTAN, Vector3.ZERO)
	if visual:
		visual.scale *= 1.15 * lerpf(.85, 1.0, beast.power)
	beast.player = host.animation_player(visual)
	beast.actor.player = beast.player
	if beast.player:
		for clip in ["Idle", "Walk", "Combat_Idle"]:
			if beast.player.has_animation(clip):
				beast.player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	var aura := OmniLight3D.new()
	aura.light_color = POISON
	aura.light_energy = 1.3
	aura.omni_range = 3.2
	aura.position = Vector3(0, 1.6, 0)
	beast.actor.body.add_child(aura)
	_bubbles(beast.actor.body, POISON, .45, 10, Vector3(0, .6, 0), 1.4).position = Vector3(0, .3, 0)


func _build_spider(beast: Beast) -> void:
	var size := 1.25 * lerpf(.75, 1.0, beast.power)
	var rig := Node3D.new()
	beast.actor.body.add_child(rig)
	beast.rig = rig
	var palette := {"mine": [Color("#3a2419"), Color("#ff8a3a")], "lake": [Color("#18303a"), Color("#6ff2ff")],
		"shadow": [Color("#221836"), Color("#c37bff")], "prison": [Color("#3a1d1a"), Color("#ff5a3a")], "surface": [Color("#33281a"), Color("#ffd04a")]}
	var colours: Array = palette.get(style, palette.mine)
	var shell := _skin(colours[0], .45)
	var mark := _glow(colours[1], 3.2)
	var core := Node3D.new()
	core.scale = Vector3.ONE * size
	rig.add_child(core)
	_ball(core, Vector3(0, .78, .55), Vector3(.62, .5, .78), shell)          # abdomen
	_ball(core, Vector3(0, .95, .62), Vector3(.28, .12, .36), mark)          # glowing back sigil
	_ball(core, Vector3(0, .62, -.25), Vector3(.38, .3, .42), shell)         # head-chest
	for k in 4:
		var ex := -.12 + (k % 2) * .24
		_ball(core, Vector3(ex * (1.0 if k < 2 else .55), .72 + (.06 if k >= 2 else 0.0), -.6 - (.04 if k >= 2 else 0.0)), Vector3(.06, .06, .06), _glow(Color("#ff3030"), 6.0))
	for side in [-1.0, 1.0]:
		_ball(core, Vector3(side * .1, .48, -.62), Vector3(.05, .14, .05), _skin(Color("#120c0a"), .3))  # fangs
	for i in 8:
		var side := -1.0 if i < 4 else 1.0
		var row := i % 4
		var hip := Node3D.new()
		hip.position = Vector3(side * .28, .66, -.42 + row * .2)
		core.add_child(hip)
		hip.rotation.y = side * (-PI * .5 + (1.5 - row) * .38)
		hip.rotate_object_local(Vector3.RIGHT, .55)
		_limb(hip, .75, .07, shell)
		var knee := Node3D.new()
		knee.position = Vector3(0, 0, -.75)
		hip.add_child(knee)
		knee.rotate_object_local(Vector3.RIGHT, -1.75)
		_limb(knee, 1.05, .05, shell)
		hip.set_meta("side", side)
		hip.set_meta("row", row)
		hip.set_meta("rest", hip.transform)
		beast.legs.append(hip)
	var glow := OmniLight3D.new()
	glow.light_color = colours[1]
	glow.light_energy = 1.2
	glow.omni_range = 2.6
	glow.position = Vector3(0, 1.4, 0)
	rig.add_child(glow)


func _build_frog(beast: Beast) -> void:
	var size := 1.35 * lerpf(.75, 1.0, beast.power)
	var rig := Node3D.new()
	beast.actor.body.add_child(rig)
	beast.rig = rig
	var core := Node3D.new()
	core.scale = Vector3.ONE * size
	rig.add_child(core)
	var palette := {"lake": [Color("#2f6b5a"), Color("#c9e86a")], "prison": [Color("#5a3d2a"), Color("#ff9e4a")],
		"surface": [Color("#56622a"), Color("#ffd75a")], "mine": [Color("#4a5a2a"), Color("#e6ff6a")], "shadow": [Color("#3a2f5a"), Color("#c9a0ff")]}
	var colours: Array = palette.get(style, palette.lake)
	var skin := _skin(colours[0], .25)
	var belly := _skin(Color(colours[1]).lerp(Color("#f3edd0"), .55), .5)
	_ball(core, Vector3(0, .62, .1), Vector3(.78, .52, .86), skin)
	_ball(core, Vector3(0, .5, -.05), Vector3(.66, .36, .72), belly)
	_ball(core, Vector3(0, .82, -.42), Vector3(.62, .32, .5), skin)          # head
	for spot in [Vector3(.3, 1.02, .2), Vector3(-.35, .98, .35), Vector3(.05, 1.1, .45), Vector3(-.1, 1.05, -.05)]:
		_ball(core, spot, Vector3(.13, .05, .13), _glow(colours[1], 2.4))    # toxic warts
	for side in [-1.0, 1.0]:
		_ball(core, Vector3(side * .34, 1.08, -.55), Vector3(.17, .17, .17), skin)
		_ball(core, Vector3(side * .38, 1.12, -.68), Vector3(.09, .1, .06), _glow(Color("#ffe14a"), 5.0))
		_ball(core, Vector3(side * .38, 1.12, -.74), Vector3(.03, .08, .02), _skin(Color("#060606"), .2))
		var front := Node3D.new()
		front.position = Vector3(side * .55, .35, -.45)
		core.add_child(front)
		_ball(front, Vector3(0, -.12, 0), Vector3(.13, .28, .13), skin)
		_ball(front, Vector3(side * .06, -.38, -.1), Vector3(.18, .05, .2), skin)
		var back := Node3D.new()
		back.position = Vector3(side * .72, .3, .45)
		core.add_child(back)
		_ball(back, Vector3(0, .05, 0), Vector3(.28, .26, .42), skin)
		_ball(back, Vector3(side * .1, -.22, -.3), Vector3(.22, .05, .3), skin)
		back.set_meta("side", side)
		beast.legs.append(back)
	var mouth := MeshInstance3D.new()
	var lip := BoxMesh.new()
	lip.size = Vector3(.9, .03, .05)
	mouth.mesh = lip
	mouth.material_override = _skin(Color("#1a0d0d"), .3)
	mouth.position = Vector3(0, .72, -.9)
	core.add_child(mouth)
	var glow := OmniLight3D.new()
	glow.light_color = colours[1]
	glow.light_energy = 1.0
	glow.omni_range = 2.8
	glow.position = Vector3(0, 1.6, 0)
	rig.add_child(glow)


func _animate_legs(beast: Beast, _delta: float) -> void:
	if beast.legs.is_empty():
		return
	if beast.kind == "spider":
		for leg in beast.legs:
			var row: int = leg.get_meta("row")
			var side: float = leg.get_meta("side")
			var phase := beast.gait * 3.2 + row * PI * .5 + (PI if side > 0 else 0.0)
			var rest: Transform3D = leg.get_meta("rest")
			leg.transform = rest
			leg.rotate_object_local(Vector3.UP, sin(phase) * .28)
			leg.rotate_object_local(Vector3.RIGHT, maxf(0.0, cos(phase)) * .25)
		if is_instance_valid(beast.rig) and beast.state != "act":
			beast.rig.position.y = absf(sin(beast.gait * 6.4)) * .05
	elif beast.kind == "frog":
		var lift := clampf(beast.rig.position.y / .55, 0.0, 1.0)
		for leg in beast.legs:
			leg.rotation.x = lerpf(0.0, .9, lift)
		beast.rig.scale = Vector3(1.1, .84, 1.1) if beast.state == "wind" else Vector3.ONE * (1.0 + sin(clock * 2.2) * .02)


static func _skin(tint: Color, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = rough
	mat.metallic_specular = .6
	mat.rim_enabled = true
	mat.rim = .35
	mat.rim_tint = .4
	return mat


static func _ball(parent: Node3D, at: Vector3, radii: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 18
	sphere.rings = 10
	mesh.mesh = sphere
	mesh.material_override = mat
	mesh.position = at
	mesh.scale = radii
	parent.add_child(mesh)
	return mesh


static func _limb(parent: Node3D, length: float, radius: float, mat: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius * .7
	cyl.bottom_radius = radius
	cyl.height = length
	cyl.radial_segments = 8
	mesh.mesh = cyl
	mesh.material_override = mat
	mesh.rotation.x = PI * .5
	mesh.position = Vector3(0, 0, -length * .5)
	parent.add_child(mesh)
	return mesh
