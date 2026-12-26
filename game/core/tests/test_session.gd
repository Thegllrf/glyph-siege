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
	for i in 4:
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
		app.run.hurt(5)
		check(app.run.finished and not app.run.won and paused,"Fatal hit "+str(i))
		key(KEY_ENTER)
		await _settle()
		app=current_scene
		check(app!=null and app.duration==60 and not paused and not app.evolved and app.run.hp==5 and app.run.kills<2 and not app.weapon._upgraded,"Clean reload "+str(i))
		check(get_node_count_in_group(&"mobs")<=8 and app.menu.muted,"No old enemies and mute retained")
	app.run._physics_process(60.0)
	await _settle()
	check(app.run.won and paused,"Quick victory")
	key(KEY_ESCAPE)
	check(app.mode==app.Mode.RESULT,"A late pause does not skip the report")
	await create_timer(.7).timeout
	key(KEY_ESCAPE)
	await _settle()
	app=current_scene
	check(app.menu.visible and not paused and get_node_count_in_group(&"mobs")==0,"Return to menu")
	key(KEY_ENTER)
	for option in [KEY_1,KEY_2,KEY_3]:
		check(app.duration==180 and app.run.hp==5 and app.weapon.damage==1 and is_equal_approx(app.pilot.fire_interval,.39),"Fresh survival")
		app.run._physics_process(90.)
		check(app.run.elapsed==60 and app.run.held==1 and app.evolved and paused,"Round ends at 60 s")
		check(app.siege.step==1 and app.forge.panel.visible and get_node_count_in_group(&"mobs")==0,"Trade first, field cleared")
		key(KEY_SPACE)
		key(KEY_G)
		check(app.siege.edict.charges==1,"No skills during the break")
		key(KEY_ESCAPE)
		check(app.siege.step==2 and not app.forge.panel.visible and paused,"Upgrade page")
		await _settle()
		await create_timer(.3).timeout
		key(option)
		check(app.siege.step==3 and paused,"Deployment page")
		await create_timer(.3).timeout
		key(option)
		check(app.siege.step==0 and not paused and app.siege.bar.visible,"Second round")
		check([app.run.lives,app.siege.wings.size(),app.siege.edict.charges]==[int(option==KEY_1),int(option==KEY_2),1+int(option==KEY_3)],"Deployment took effect")
		if option==KEY_1:
			check(is_equal_approx(app.pilot.fire_interval,.2925),"Reload boost")
		if option==KEY_2:
			check(app.weapon.damage==2,"Power boost")
		if option==KEY_3:
			app.run.hurt(1)
			check(app.run.hp==5 and not app.run.shield,"Shield intercept")
		if option==KEY_1:
			app.run.hurt(5)
			check(app.run.hp==5 and app.run.lives==0 and not app.run.finished,"Spare mech")
			app.run.invulnerable=0.
			app.run.hurt(5)
			check(app.run.finished and not app.run.core_lost and paused,"Second loss is final")
			key(KEY_R)
			await _settle()
			app=current_scene
			continue
		if option==KEY_2:
			app.siege.keep.hurt(9999)
			check(app.run.finished and app.run.core_lost and not app.run.won and app.run.hp==5,"Core lost")
			key(KEY_R)
			await _settle()
			app=current_scene
			continue
		app.run._physics_process(60.)
		check(app.run.held==2 and app.siege.step==1,"Second break")
		for i in 3:
			app.siege.advance()
		app.run._physics_process(60.)
		await _settle()
		check(paused and app.run.won and app.run.held==3,"Siege won")
		key(KEY_R)
		await _settle()
		app=current_scene
	key(KEY_P)
	key(KEY_H)
	await _settle()
	check(current_scene.menu.visible and not paused,"Exit pause to title")
	for glyph in ["馬","炮","車"]:
		key(KEY_E)
		await _settle()
		app = current_scene
		check(app.selected == glyph and app.menu.visible,"Selected "+glyph)
		key(KEY_2)
		check(app.run.current_glyph==glyph and app.weapon._glyph==glyph,"Loadout "+glyph)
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
