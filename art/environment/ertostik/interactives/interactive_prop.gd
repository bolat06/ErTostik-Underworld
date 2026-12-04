extends Node3D
## Reusable two-state prop. Call interact(actor) or request_state(active, actor).
signal state_changed(active: bool)
signal activated(actor: Node3D)
signal deactivated(actor: Node3D)
signal first_opened(actor: Node3D)
signal interaction_blocked(actor: Node3D)
signal hazard_contact(body: Node3D)
signal portal_requested(actor: Node3D)

enum Behavior { TOGGLE, SPIKES, PORTAL }

@export var behavior: Behavior = Behavior.TOGGLE
@export var starts_active := false
@export var watch_clearance := false
@export var emit_first_opened := false
@export var hazard_threshold := 0.65
@export var interaction_distance := 2.15

@onready var _animation: AnimationPlayer = $AnimationPlayer
@onready var _clearance: Area3D = get_node_or_null("Clearance")
@onready var _contact: Area3D = get_node_or_null("Contact")

var _target := false
var _active := false
var _moving := false
var _used := false
var _position := 0.0
var _length := 0.0
var _actor: WeakRef
var _exposed: Dictionary = {}

func _ready() -> void:
	add_to_group(&"ertostik_interactives")
	_length = _animation.get_animation(&"motion").length
	reset_state(starts_active)

## Restore a checkpoint immediately, without emitting gameplay events.
func reset_state(active: bool) -> void:
	_target = active
	_active = active
	_moving = false
	_used = active
	_actor = null
	_exposed.clear()
	_position = _length if active else 0.0
	_animation.play(&"motion")
	_animation.pause()
	_animation.seek(_position, true)
	set_physics_process(behavior == Behavior.SPIKES)

func interact(actor: Node3D) -> bool:
	if not is_instance_valid(actor) or not can_interact(actor):
		return false
	if behavior == Behavior.PORTAL:
		if not _target:
			return request_state(true, actor)
		if _moving or not _contact.overlaps_body(actor):
			return false
		portal_requested.emit(actor)
		return true
	return request_state(not _target, actor)

func can_interact(actor: Node3D) -> bool:
	var offset := actor.global_position - global_position
	return Vector2(offset.x, offset.z).length() <= interaction_distance and absf(offset.y) <= 2.3

func is_active() -> bool:
	return _active

func is_moving() -> bool:
	return _moving

func request_state(active: bool, actor: Node3D = null) -> bool:
	if active == _target:
		return false
	if not active and _is_obstructed():
		interaction_blocked.emit(actor)
		return false
	_target = active
	_actor = weakref(actor) if is_instance_valid(actor) else null
	_moving = true
	set_physics_process(true)
	return true

func _is_obstructed() -> bool:
	return watch_clearance and not _clearance.get_overlapping_bodies().is_empty()

func _physics_process(delta: float) -> void:
	if _moving:
		if not _target and _is_obstructed():
			var requester := _get_actor()
			request_state(true)
			interaction_blocked.emit(requester)
		var endpoint := _length if _target else 0.0
		_position = move_toward(_position, endpoint, delta)
		_animation.seek(_position, true)
		if is_equal_approx(_position, endpoint):
			_finish_motion()
	if behavior == Behavior.SPIKES:
		_update_hazard()
	elif not _moving:
		set_physics_process(false)

func _finish_motion() -> void:
	_moving = false
	if _active == _target:
		return
	_active = _target
	var requester := _get_actor()
	var first := _active and emit_first_opened and not _used
	_used = _used or _active
	state_changed.emit(_active)
	if _active:
		activated.emit(requester)
		if first:
			first_opened.emit(requester)
	else:
		deactivated.emit(requester)

func _get_actor() -> Node3D:
	return _actor.get_ref() as Node3D if _actor else null

func _update_hazard() -> void:
	if _position < _length * hazard_threshold:
		_exposed.clear()
		return
	var current := {}
	for body in _contact.get_overlapping_bodies():
		var id := body.get_instance_id()
		current[id] = true
		if not _exposed.has(id):
			hazard_contact.emit(body)
	_exposed = current
