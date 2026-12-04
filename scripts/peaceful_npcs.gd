extends Node3D

signal conversation_closed

const ASSETS := "res://art/characters/peaceful_npcs/"
const TALK_REACH := 1.56
const LABEL_REACH := 7.0

class Villager:
	var id: String
	var body: Node3D
	var animator: AnimationPlayer
	var marker: Label3D
	var info: Dictionary
	var animation: Dictionary
	var home_yaw: float
	var ambient_left: float

var villagers: Array[Villager] = []
var speaker: Villager
var page := 0
var lang := 1
var key := "F"
var panel: PanelContainer
var title_label: Label
var line_label: Label
var control_label: Label
var shown := true

func _ready() -> void:
	build_panel()

func populate(zone: String, language: int, interact_key: String) -> void:
	lang = clampi(language, 0, 2)
	key = interact_key
	var dialogue: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ASSETS + "dialogues.json"))
	var animation: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ASSETS + "animations.json"))
	for id in dialogue:
		var info: Dictionary = dialogue[id]
		if info.zone != zone:
			continue
		var member := Villager.new()
		member.id = id
		member.info = info
		member.animation = animation[id]
		member.body = (load(ASSETS + member.animation.model) as PackedScene).instantiate()
		member.body.name = id
		add_child(member.body, true)
		var p: Array = info.position
		member.body.global_position = Vector3(p[0], p[1], p[2])
		member.home_yaw = deg_to_rad(float(info.yaw))
		member.body.rotation.y = member.home_yaw
		member.animator = member.body.find_child("AnimationPlayer", true, false) as AnimationPlayer
		for clip in member.animation.clips:
			var mode := Animation.LOOP_LINEAR if member.animation.clips[clip].loop else Animation.LOOP_NONE
			member.animator.get_animation(clip).loop_mode = mode
		member.animator.play("Idle")
		member.ambient_left = 1.6 + float(villagers.size()) * 1.4
		member.marker = make_marker(member)
		villagers.append(member)

func make_marker(member: Villager) -> Label3D:
	var marker := Label3D.new()
	marker.text = localized(member.info.name) + " · " + key
	marker.font = Game.font
	marker.font_size = 33
	marker.outline_size = 9
	marker.pixel_size = .0065
	marker.modulate = Color(member.info.tint)
	marker.outline_modulate = Color("#141821")
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	member.body.add_child(marker)
	marker.position.y = float(member.animation.height_m) + .26
	marker.hide()
	return marker

func set_enabled(enabled: bool) -> void:
	if shown == enabled:
		return
	shown = enabled
	visible = enabled
	if not enabled:
		dismiss()

func _process(delta: float) -> void:
	if not shown:
		return
	for member in villagers:
		if member == speaker:
			continue
		member.ambient_left -= delta
		if member.ambient_left <= 0:
			member.animator.play(member.animation.ambient, .16)
			member.ambient_left = float(member.animation.clips[member.animation.ambient].duration_s) + 5.1
		elif member.ambient_left < 5.1 and member.animator.current_animation != "Idle":
			member.animator.play("Idle", .16)

func update_markers(at: Vector3) -> void:
	for member in villagers:
		member.marker.visible = shown and speaker == null and at.distance_squared_to(member.body.global_position) < LABEL_REACH * LABEL_REACH

func nearest(at: Vector3) -> Villager:
	if not shown:
		return null
	var closest: Villager
	var radius := TALK_REACH * TALK_REACH
	for member in villagers:
		var distance := at.distance_squared_to(member.body.global_position)
		if distance < radius:
			radius = distance
			closest = member
	return closest

func prompt(at: Vector3) -> String:
	var member := nearest(at)
	if not member:
		return ""
	return "%s · %s" % [key, localized([
		"Сөйлесу: %s", "Поговорить: %s", "Talk: %s"]) % localized(member.info.name)]

func interact(at: Vector3, permitted: bool) -> bool:
	if speaker != null:
		page += 1
		if page >= speaker.info.lines.size():
			dismiss()
		else:
			present()
		return true
	if not permitted:
		return false
	speaker = nearest(at)
	if speaker == null:
		return false
	var direction := at - speaker.body.global_position
	if Vector2(direction.x, direction.z).length_squared() > .03:
		speaker.body.rotation.y = atan2(-direction.x, -direction.z)
	page = 0
	present()
	return true

func active() -> bool:
	return speaker != null

func dismiss() -> bool:
	if speaker == null:
		return false
	speaker.animator.play("Idle", .14)
	speaker.ambient_left = 3.6
	speaker.body.rotation.y = speaker.home_yaw
	speaker = null
	panel.hide()
	conversation_closed.emit()
	return true

func present() -> void:
	title_label.text = localized(speaker.info.name)
	title_label.modulate = Color(speaker.info.tint)
	line_label.text = localized(speaker.info.lines[page])
	var end: bool = page + 1 == speaker.info.lines.size()
	var verb := localized(["Аяқтау", "Закончить", "Finish"] if end else ["Келесі", "Далее", "Next"])
	control_label.text = "%s · %s     Esc · %s" % [key, verb, localized(["Жабу", "Закрыть", "Close"])]
	for member in villagers:
		member.marker.hide()
	if page == 1:
		speaker.animator.play("Gesture", .10)
		speaker.animator.queue("Talk")
	else:
		speaker.animator.play("Talk", .12)
	panel.show()

func localized(values: Array) -> String:
	return str(values[lang])

func build_panel() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	panel = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -331
	panel.offset_right = 331
	panel.offset_top = -159
	panel.offset_bottom = -29
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#141e25f7")
	style.border_color = Color("#817761")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 23
	style.content_margin_right = 23
	style.content_margin_top = 12
	style.content_margin_bottom = 11
	panel.add_theme_stylebox_override("panel", style)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	panel.add_child(stack)
	title_label = line(22, Color("#eed4a2"))
	stack.add_child(title_label)
	line_label = line(19, Color("#eeeae0"))
	line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line_label.custom_minimum_size = Vector2(616, 52)
	stack.add_child(line_label)
	control_label = line(14, Color("#b4bfc1"))
	control_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stack.add_child(control_label)
	panel.hide()

func line(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

