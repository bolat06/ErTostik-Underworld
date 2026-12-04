extends Node3D

const NAMES := [
	["Сандық", "Тұтқын торы", "Тас есік", "Көтермелі тор", "Тікендер", "Тетік", "Шаңырақ порталы"],
	["Сандық", "Клетка", "Каменные двери", "Решётка", "Шипы", "Рычаг", "Портал шаңырақ"],
	["Sandyk", "Prisoner cage", "Stone doors", "Portcullis", "Spikes", "Lever", "Shanyrak portal"],
]
const COPY := [
	["Сынақ залы", "WASD / ← ↑ ↓ → Жүру    E Әрекет    1 / 2 / 3 Тіл", "Әрекет: %s", "Затқа жақындаңыз.", "Тікендер тиді.", "Портал бастапқы жерге қайтарды.", "Өткел бос емес."],
	["Зал испытаний", "WASD / ← ↑ ↓ → Движение    E Действие    1 / 2 / 3 Язык", "Действие: %s", "Подойдите к объекту.", "Шипы сработали.", "Портал вернул вас к входу.", "Проход занят."],
	["Trial hall", "WASD / ← ↑ ↓ → Move    E Use    1 / 2 / 3 Language", "Use: %s", "Approach an object.", "Spikes triggered.", "The portal returned you to the entrance.", "Passage is occupied."],
]

@onready var _walker: CharacterBody3D = $Walker
@onready var _stations: Array[Node3D] = [$Sandyk, $PrisonerCage, $StoneDoors, $Portcullis, $SpikeTrap, $Lever, $ShanyrakPortal]
@onready var _spawn: Vector3 = _walker.global_position
@onready var _rig: Node3D = $Walker/Hero
@onready var _hero_animation: AnimationPlayer = _rig.find_children("*", "AnimationPlayer", true, false)[0]
var _language := 0
var _nearest: Node3D
var _notice_left := 0.0

func _ready() -> void:
	for prop in _stations:
		prop.interaction_blocked.connect(func(_actor): _show_notice(6))
	$SpikeTrap.hazard_contact.connect(func(_body): _show_notice(4))
	$ShanyrakPortal.portal_requested.connect(_return_to_entrance)
	$Lever.state_changed.connect(func(active: bool): $Portcullis.request_state(active))
	var marmot_anim: AnimationPlayer = $PrisonerCage/Marmot.find_children("*", "AnimationPlayer", true, false)[0]
	marmot_anim.play(&"Idle")
	_language = maxi(0, ["kk", "ru", "en"].find(TranslationServer.get_locale().left(2)))
	_localize()

func _localize() -> void:
	$HUD/Panel/Text/Title.text = COPY[_language][0]
	$HUD/Panel/Text/Controls.text = COPY[_language][1]
	for i in _stations.size():
		($Signs.get_child(i) as Label3D).text = NAMES[_language][i]
	$HUD/Notice.hide()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_E:
			if is_instance_valid(_nearest):
				_nearest.interact(_walker)
		KEY_1, KEY_2, KEY_3:
			_language = event.physical_keycode - KEY_1
			_localize()

func _physics_process(delta: float) -> void:
	var motion := Vector2(
		float(_pressed(KEY_D, KEY_RIGHT)) - float(_pressed(KEY_A, KEY_LEFT)),
		float(_pressed(KEY_S, KEY_DOWN)) - float(_pressed(KEY_W, KEY_UP))
	).limit_length()
	_walker.velocity.x = motion.x * 4.4
	_walker.velocity.z = motion.y * 4.4
	_walker.velocity.y = maxf(-14.0, _walker.velocity.y - delta * 19.0)
	_walker.move_and_slide()
	var clip := &"Idle" if motion.is_zero_approx() else &"Run"
	if _hero_animation.current_animation != clip:
		_hero_animation.play(clip, 0.15)
	if not motion.is_zero_approx():
		_rig.rotation.y = atan2(motion.x, motion.y)
	_nearest = null
	var nearest_distance := INF
	for prop in _stations:
		var distance := _walker.global_position.distance_squared_to(prop.global_position)
		if distance < nearest_distance and prop.can_interact(_walker):
			_nearest = prop
			nearest_distance = distance
	$HUD/Panel/Text/Hint.text = COPY[_language][3] if not _nearest else COPY[_language][2] % NAMES[_language][_stations.find(_nearest)]
	_notice_left -= delta
	if _notice_left <= 0.0:
		$HUD/Notice.hide()

func _pressed(primary: Key, alternate: Key) -> bool:
	return Input.is_physical_key_pressed(primary) or Input.is_physical_key_pressed(alternate)

func _show_notice(index: int) -> void:
	$HUD/Notice.text = COPY[_language][index]
	$HUD/Notice.show()
	_notice_left = 2.0

func _return_to_entrance(actor: Node3D) -> void:
	actor.global_position = _spawn
	_show_notice(5)
