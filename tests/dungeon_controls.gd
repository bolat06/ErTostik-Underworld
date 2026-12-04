extends SceneTree

var failures := 0
var count := 0

func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	call_deferred("_run")

func _run() -> void:
	var game := root.get_node("Game")
	game.save_path = "user://test_dungeon_controls.json"
	game.data = game.defaults()
	game.data.lang = 1
	game.data.sound = false
	var app = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(app)
	await process_frame
	app.open_chapter(6,false)
	await process_frame
	var stage: Node3D = app.stage
	var route = stage.approach
	var trader: Vector3 = route.camp_trader.position
	for i in 35:
		await physics_frame
	check(trader.distance_to(route.camp_trader.position)>.12,"Trader walks between the stalls")
	stage.hero.position = route.camp_trader.position+Vector3.LEFT
	game.data.gold=24
	key(KEY_F)
	check(stage.reading and game.data.gold==24,"A conversation alone never spends gold")
	key(KEY_B)
	check(stage.dressings==2 and game.data.gold==12,"B buys exactly one dressing")
	key(KEY_B)
	check(game.data.gold==12,"Full pouch keeps the payment")
	key(KEY_F)
	stage.hp=48
	key(KEY_V)
	check(stage.hp==80 and stage.dressings==1,"V consumes one dressing and heals 32 HP")
	key(KEY_TAB)
	check(route.chart.large and route.chart.visible,"Tab opens the full floorplan")
	key(KEY_TAB)
	check(not route.chart.large,"Tab returns to the minimap")
	check(stage.allies.is_empty(),"No stationary party around the final boss")
	key(KEY_1)
	key(KEY_Q)
	check(stage.wind_time==0,"Unrescued ally is locked")
	game.data.freed.assign(stage.SUMMON_IDS)
	stage.hero.position=Vector3(0,0,2)
	route.boss_ready=true
	stage.step_fight(.02)
	stage.update_camera(1.0)
	stage.refresh_bar()
	check(stage.foe.body.visible,"Final guardian active for the input checks")
	var p: Vector3 = stage.hero.position
	var mouse := InputEventMouseMotion.new()
	mouse.position=stage.camera.unproject_position(p+Vector3.RIGHT*4)
	root.push_input(mouse,true)
	var move := InputEventKey.new()
	move.physical_keycode=KEY_W
	move.keycode=KEY_W
	move.pressed=true
	Input.parse_input_event(move)
	for i in 8:
		await physics_frame
	move.pressed=false
	Input.parse_input_event(move)
	check(stage.hero.position.z<p.z-.10 and -stage.hero.basis.z.x>.92,"W moves north while the sword faces the mouse to the east")
	stage.clear_player_action()
	var arrow := InputEventKey.new()
	arrow.physical_keycode=KEY_LEFT
	arrow.keycode=KEY_LEFT
	arrow.pressed=true
	Input.parse_input_event(arrow)
	for i in 3:
		await physics_frame
	arrow.pressed=false
	Input.parse_input_event(arrow)
	check(stage.action.begins_with("Attack") and -stage.hero.basis.z.x < -.5,"Left arrow swings the sword to the west")
	stage.clear_player_action()
	var button: Button=stage.bar.slots["zhelayak"].trigger
	for down in [true,false]:
		var click:=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.position=button.get_global_rect().get_center()
		click.global_position=click.position
		click.pressed=down
		root.push_input(click,true)
	check(stage.wind_time>0 and stage.summon_cd[0]>0,"Clicking the HUD calls Zhelayak")
	var before: int=stage.foe.hp
	stage.hero.position=stage.foe.body.position+Vector3.BACK*1.2
	key(KEY_2)
	key(KEY_Q)
	check(stage.foe.hp<before and stage.summon_cd[1]>0,"Key 2 + Q casts the allied wave")
	before=stage.foe.hp
	key(KEY_2)
	key(KEY_Q)
	check(stage.foe.hp==before,"Wave cannot be cast twice during cooldown")
	key(KEY_3)
	key(KEY_Q)
	before=stage.hp
	stage.take_arena_damage(22)
	check(stage.hp==before and stage.echo_guard==0 and stage.summon_cd[2]>0,"Key 3 + Q protects against one hit")
	before=stage.foe.hp
	key(KEY_4)
	key(KEY_Q)
	check(stage.foe.hp<before and stage.summon_cd[3]>0,"Key 4 + Q calls Tolagay")
	var rules=stage.boss_rules
	check(rules.choose_attack(1,1.1)!=rules.choose_attack(1,4.5),"Boss chooses different attacks at different distances")
	check(not rules.clear_lane(Vector3(-7,0,2),Vector3(5,0,2)),"Final arena breaks line of sight over the chasm")
	print("CONTROLS: %d checks, %d failures"%[count,failures])
	quit(1 if failures else 0)

func key(code: Key) -> void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.physical_keycode=code
		e.keycode=code
		e.pressed=down
		root.push_input(e,true)

func check(ok: bool, label: String) -> void:
	count+=1
	if not ok:
		failures+=1
		printerr("FAIL ", label)
