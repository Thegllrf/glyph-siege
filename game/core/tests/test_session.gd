extends SceneTree
## Exercise the real game, including reload, without a window.
var failures := 0
var checks := 0

func _initialize() -> void:
	_test.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		push_error(what)
		failures += 1

func key(code: Key) -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		root.push_input(e,true)

func _settle() -> void:
	await _wait(4)

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _test() -> void:
	var app = preload("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	seed(671)
	check(app.menu.visible,"Menu at boot")
	for pair in [["move_left",KEY_LEFT],["move_right",KEY_RIGHT],["move_up",KEY_UP],["move_down",KEY_DOWN]]:
		var e := InputEventKey.new()
		e.keycode = pair[1]
		check(InputMap.event_is_action(e,pair[0]),"Arrow "+pair[0])
	key(KEY_M)
	key(KEY_1)
	check(app.duration==60 and not paused and app.sfx.muted,"Quick run")
	check(get_node_count_in_group(&"mobs")==8,"Starting wave")
	Input.action_press(&"move_right")
	for i in 12:
		await physics_frame
	Input.action_release(&"move_right")
	check(app.pilot.position.x>0.0 and app.run.kills>0,"Movement and kill")
	var camera: Camera3D = app.pilot.get_node("Camera")
	var initial_pitch := camera.rotation.x
	key(KEY_F)
	for i in 34:
		await process_frame
	check(camera.rotation.x < initial_pitch - .28, "High view")
	key(KEY_F)
	for i in 34:
		await process_frame
	check(absf(camera.rotation.x - initial_pitch) < .05, "Restored horizon")
	key(KEY_ESCAPE)
	var at: float = app.run.elapsed
	var wave_at: float = app.waves._elapsed
	await _settle()
	check(paused and app.menu.visible and app.run.elapsed==at and app.waves._elapsed==wave_at,"Pause blocks simulation")
	key(KEY_ESCAPE)
	for i in 195:
		await physics_frame
	check(app.run.kills>=8 and app.evolved and app.weapon._upgraded and app.chassis.name=="Glyph_車","Eight real kills evolve rig")
	for i in 5:
		app.run.hurt(app.run.max_hp)
		check(app.run.finished and not app.run.won and paused,"Fatal hit "+str(i))
		key(KEY_ENTER)
		await _settle()
		app=current_scene
		check(app!=null and app.duration==60 and not paused and not app.evolved and app.run.hp==app.run.START_HP and app.run.kills<2 and not app.weapon._upgraded,"Clean reload "+str(i))
		check(get_node_count_in_group(&"mobs")<=8 and app.menu.muted,"No old enemies and mute retained")
	app.run._physics_process(60.0)
	await _settle()
	check(app.run.won and paused,"Quick victory")
	key(KEY_ESCAPE)
	check(app.mode==app.Mode.RESULT,"A late pause does not skip the report")
	OS.delay_msec(700)
	key(KEY_ESCAPE)
	await _settle()
	app=current_scene
	check(app.menu.visible and not paused and get_node_count_in_group(&"mobs")==0,"Return to menu")
	key(KEY_ENTER)
	check(app.duration==app.SIEGE and app.run.hp==app.run.SIEGE_HP and is_equal_approx(app.weapon.damage,1.) and is_equal_approx(app.pilot.fire_interval,app.SIEGE_INTERVALS["車"]),"Fresh siege")
	var siege = app.siege
	key(KEY_TAB)
	check(paused and siege.bazaar.visible and siege.step==0,"Tab opens the overview")
	app.forge.wallet = 900
	await _wait(20)
	key(KEY_1)
	key(KEY_R)
	check(app.forge.wallet==900 and siege.bag.owned().is_empty(),"Nothing is sold during a fight")
	key(KEY_ESCAPE)
	check(not paused and not siege.bazaar.visible and app.mode==app.Mode.RUNNING,"Escape closes it")
	siege.track.gain(siege.track.next_xp()*2+10)
	await _wait(3)
	check(siege.track.pending==2 and not paused and siege.step==0,"Levels wait for the end of the round")
	app.run._physics_process(90.)
	check(app.run.elapsed==30 and app.run.held==1 and paused and siege.step==1 and siege.prep.visible,"The first round ends, first the levels")
	check(get_node_count_in_group(&"mobs")==0,"Field cleared")
	key(KEY_1)
	check(siege.track.pending==2,"Guard against keys still held")
	for i in 2:
		await _wait(20)
		key(KEY_1)
	check(siege.track.pending==0 and siege.step==2 and siege.bazaar.visible and not siege.prep.visible,"Two choices, then the shop")
	key(KEY_SPACE)
	key(KEY_G)
	check(siege.edict.charges==1 + int(siege.track.bonus("edict")),"No skills during the break")
	await _wait(20)
	app.forge.stock[0] = 3
	siege._show()
	var before: int = app.forge.wallet
	key(KEY_Z)
	check(app.forge.stock[0]==2 and app.forge.wallet>before,"Sell one token")
	app.forge.wallet = 900
	siege._show()
	key(KEY_2)
	check(siege.bag.owned().size()==1 and siege.stall.offers[1].sold and app.forge.wallet<900 and app.run.balance==app.forge.wallet,"Buy an item")
	before = app.forge.wallet
	key(KEY_2)
	check(app.forge.wallet==before,"Nothing is sold twice")
	key(KEY_R)
	check(app.forge.wallet<before and not siege.stall.offers[1].sold,"New goods for money")
	app.forge.wallet = 0
	siege._show()
	key(KEY_1)
	check(siege.bag.owned().size()==1 and app.forge.wallet==0,"No credit")
	key(KEY_Z)
	key(KEY_ENTER)
	check(app.forge.wallet>0 and app.forge.belt._wallet==app.forge.wallet,"The HUD shows what the shop left")
	check(siege.step==0 and not paused and siege.bar.visible and app.run.visible and not siege.bazaar.visible,"The second round")
	app.run.shields = 1
	app.run.dodge = 0.
	var hp: int = app.run.hp
	app.run.invulnerable = 0.
	app.run.hurt(1)
	check(app.run.hp==hp and app.run.shields==0,"Shield intercept")
	app.run.lives = 1
	app.run.invulnerable = 0.
	app.run.hurt(99)
	check(app.run.hp==app.run.max_hp and app.run.lives==0 and not app.run.finished,"Spare mech")
	siege.keep.hurt(9999)
	check(app.run.finished and app.run.core_lost and not app.run.won and paused,"Core lost")
	key(KEY_R)
	await _settle()
	app = current_scene
	siege = app.siege
	app.run.dodge = 0.
	app.run.hurt(99)
	check(app.run.finished and not app.run.core_lost and paused,"Mech lost")
	key(KEY_R)
	await _settle()
	app = current_scene
	siege = app.siege
	for number in range(1,app.run.Schedule.count()):
		app.run._physics_process(99.)
		check(app.run.held==number and siege.step==2 and app.run.elapsed==app.run.Schedule.ends(number),"End of round %d" % number)
		await _wait(20)
		key(KEY_ENTER)
		check(siege.step==0 and not paused,"Round %d" % (number+1))
	app.run._physics_process(99.)
	await _settle()
	check(paused and app.run.won and app.run.held==10,"Siege won")
	key(KEY_R)
	await _settle()
	app = current_scene
	check(app.pilot.wide,"The siege starts from above")
	key(KEY_F)
	key(KEY_R)
	key(KEY_ESCAPE)
	key(KEY_R)
	await _settle()
	app=current_scene
	check(app.duration==app.SIEGE and not app.pilot.wide,"The view is remembered")
	key(KEY_F)
	await process_frame
	check(app.rack.glyph==app.selected and not app.tiles.open,"The bar shows the chosen mech alone")
	app.run.notice = ""
	for number: Key in [KEY_2,KEY_3,KEY_KP_4]:
		key(number)
	check(app.rack.glyph==app.selected and app.run.chassis==app.selected and app.rack.cooldown==0.,"No other mech without the item")
	check("活字印" in app.run.notice,"A word why nothing changes")
	app.run.notice = ""
	key(KEY_2)
	check(app.run.notice=="","Said twice at most")
	app.siege.bag.add("type")
	key(KEY_2)
	await process_frame
	check(app.tiles.open,"The bar shows all four")
	check(app.rack.glyph=="馬" and app.run.chassis=="馬" and app.weapon._glyph=="馬" and app.chassis==app.rack.chassis,"Change the mech")
	check(is_equal_approx(app.pilot.fire_interval,app.SIEGE_INTERVALS["馬"]) and not app.weapon._upgraded,"Rate of fire of the new mech")
	key(KEY_3)
	check(app.rack.glyph=="馬","Changing has a cooldown")
	app.run.add_kill()
	app.run.kills=7
	app.run.add_kill()
	for i in 100:
		await physics_frame
	key(KEY_KP_3)
	check(app.run.chassis=="炮" and app.weapon._upgraded,"Evolution stays after a change")
	key(KEY_P)
	key(KEY_H)
	await _settle()
	check(current_scene.menu.visible and not paused,"Exit pause to title")
	for glyph in ["馬","炮","象","車"]:
		key(KEY_E)
		await _settle()
		app = current_scene
		check(app.selected == glyph and app.menu.visible,"Selected "+glyph)
		key(KEY_2)
		check(app.run.current_glyph==glyph and app.weapon._glyph==glyph,"Loadout "+glyph)
		var health := 12 if glyph=="象" else 8
		check(app.run.hp==health and app.run.max_hp==health,"Health of "+glyph)
		check(app.pilot.reach.call()==(3.2 if glyph=="象" else 16.0),"Reach of "+glyph)
		app.run.add_kill()
		app.run.kills = 7
		app.run.add_kill()
		var label: String = glyph
		check(app.run.current_glyph==label and app.chassis.name=="Glyph_"+label and app.weapon._upgraded,"Upgrade "+glyph)
		key(KEY_ESCAPE)
		key(KEY_R)
		await _settle()
		app = current_scene
		check(app.run.current_glyph==glyph and not app.evolved,"Retry "+glyph)
		key(KEY_ESCAPE)
		key(KEY_H)
		await _settle()
		check(current_scene.selected==glyph,"Retained selection "+glyph)
	print("SESSION ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
