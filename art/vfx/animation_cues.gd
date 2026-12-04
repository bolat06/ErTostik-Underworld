extends Node
## Manually driven by the active game animation clock. Times are clip seconds.
const PACK = preload("res://art/vfx/pack.gd")

signal cue_played(cue: Dictionary, effect: Node3D)

var current: Dictionary = {}
var previous := -0.0001
var effect_parent: Node3D
var resolve_anchor: Callable
var active_warnings: Array[Node3D] = []


func begin(actor_id: String, exact_clip_name: String, parent: Node3D, anchor_resolver: Callable) -> bool:
	cancel()
	current = PACK.binding(actor_id, exact_clip_name)
	effect_parent = parent
	resolve_anchor = anchor_resolver
	return not current.is_empty()


func sample(clip_time: float, wrapped := false, playback_rate := 1.0) -> void:
	if current.is_empty() or not resolve_anchor.is_valid():
		return
	var position_seconds := clampf(clip_time, 0.0, float(current.duration_seconds))
	if wrapped and bool(current.loop):
		fire_range(previous, float(current.duration_seconds), position_seconds, playback_rate, true)
		previous = -0.0001
	elif position_seconds < previous:
		# Backward seek. Re-enter through begin() for a fresh play.
		skip_to(position_seconds)
		return
	fire_range(previous, position_seconds, position_seconds, playback_rate, false)
	previous = position_seconds


func skip_to(clip_time: float) -> void:
	clear_warnings()
	previous = maxf(0.0, clip_time)


func cancel() -> void:
	clear_warnings()
	current = {}
	previous = -0.0001
	effect_parent = null
	resolve_anchor = Callable()


func clear_warnings() -> void:
	for effect in active_warnings:
		if is_instance_valid(effect):
			effect.hide()
			effect.queue_free()
	active_warnings.clear()


func fire_range(from: float, to: float, now: float, playback_rate: float, after_wrap: bool) -> void:
	for cue: Dictionary in current.cues:
		var at := float(cue.at)
		if at <= from or at > to:
			continue
		var options: Dictionary = cue.get("options", {}).duplicate()
		var warning := cue.has("until")
		if warning:
			var remaining := float(cue.until) - now
			if after_wrap or remaining <= 0.025:
				continue
			options["duration"] = remaining / maxf(0.01, playback_rate)
		var placement: Variant = resolve_anchor.call(cue.anchor)
		if placement is Transform3D:
			var effect := PACK.spawn(effect_parent, cue.effect, placement, options)
			if is_instance_valid(effect):
				if warning:
					active_warnings = active_warnings.filter(is_instance_valid)
					active_warnings.append(effect)
				cue_played.emit(cue, effect)
