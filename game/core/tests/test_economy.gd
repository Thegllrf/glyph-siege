extends SceneTree
## Input-to-balance integration. Includes both natural collection and deterministic edge cases.
var checks := 0
var errors := 0

func _initialize() -> void:
	_test.call_deferred()

func check(ok:bool, message:String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(message)

func key(code:Key) -> void:
	for state in [true,false]:
		var e := InputEventKey.new()
		e.keycode=code
		e.pressed=state
		root.push_input(e,true)

func _test() -> void:
	var app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	seed(27)
	key(KEY_M)
	key(KEY_ENTER)
	var forge = app.forge
	var run = app.run
	var pilot = app.pilot
	app.siege.barrage.set_physics_process(false) # It stands still and waits for drops.
	check(forge and app.duration == 180 and forge.stock == [0,0,0,0,0], "Clean survival entry")
	for i in 1500:
		await physics_frame
		if forge.stock[0] > 0:
			break
	check(run.kills >= 5 and forge.stock[0] == 2, "First real kill drop, attuned bonus")
	key(KEY_TAB)
	var start: float = run.elapsed
	check(paused and forge.panel.visible and not forge.belt.visible, "Open workshop")
	for i in 16:
		await physics_frame
	check(run.elapsed == start,"Freeze clock")
	key(KEY_1)
	check(forge.forged == 0 and forge.wallet == 0, "Insufficient funds")
	# Sell once using mouse signal, once using keyboard, then try to oversell.
	forge.panel.get_node("Sell0").pressed.emit()
	check(forge.stock[0] == 1 and forge.wallet == 18 and forge.prices()[0]==16,"Declining bid")
	key(KEY_Z)
	key(KEY_Z)
	check(forge.wallet == 34 and forge.stock[0]==0 and run.balance==34,"Bounded stock")
	key(KEY_3)
	check(forge.wallet == 34, "Cannot buy repair at full health")
	key(KEY_ESCAPE)
	check(not paused and forge.belt.visible and not forge.panel.visible,"Close workshop")
	forge.sell(0)
	forge.buy(2)
	check(forge.wallet == 34,"No remote sales or purchases")
	app._collect()
	app._collect()
	check(forge.wallet == 122 and run.coins == 88,"Single fee credit")
	key(KEY_TAB)
	key(KEY_1)
	key(KEY_1)
	check(forge.wallet == 2 and app.weapon.damage==2 and forge.forged==1, "Buy once")
	forge.panel.closed.emit()
	check(not paused,"Close by button")
	var view: bool = pilot.wide
	for i in 5:
		key([KEY_Z,KEY_X,KEY_C,KEY_V,KEY_B][i])
		check(forge.active == i and pilot.wide == view, "Hotkey %d" % i)
		forge.stock[i]=6
		if i==1:
			key(KEY_SPACE)
			check(forge.stock[1]==6,"No waste at full HP")
			run.hurt(1)
		key(KEY_SPACE)
		check(forge.stock[i] == 3,"Pay for skill %d" % i)
		key(KEY_SPACE)
		check(forge.stock[i] == 3,"No duplicate activation %d" % i)
		if i==1:
			run.hp = 4
			key(KEY_SPACE)
			check(run.hp==4 and forge.stock[1]==3,"Healing has a cooldown")
			run.hp = 5
	check(app.weapon.damage==3 and run.hp==5 and run.shield,"Damage, heal and shield")
	check(pilot.move_speed>9 and is_equal_approx(pilot.fire_interval,.195),"Haste and movement")
	forge.credit(500)
	key(KEY_TAB)
	for i in 4:
		key(KEY_2)
	check(forge.springs==3 and forge.wallet==247,"Upgrade cap and escalating prices")
	key(KEY_TAB)
	run._physics_process(61.)
	check(app.siege.step==1 and forge.panel.visible and forge.prices()[0]==20,"Prices renewed for the trade step")
	key(KEY_2)
	check(forge.springs==3 and forge.wallet==247,"No purchase above the cap")
	key(KEY_TAB)
	check(app.siege.step==2 and not forge.panel.visible and not forge.belt.visible,"Tab ends the trade step")
	key(KEY_TAB)
	check(not forge.panel.visible,"No workshop over the cards")
	app.siege._choose(1)
	app.siege.advance()
	check(app.weapon.damage==3 and not paused and forge.belt.visible,"Stack card with existing upgrade")
	run.elapsed = 75.
	for i in 3:
		await physics_frame
	check(app.weapon.damage==3 and is_equal_approx(pilot.fire_interval,.39*pow(.9,3)) and is_equal_approx(pilot.move_speed,7.2),"Revert only temporary bonuses")
	check(forge.sales == [0,0,0,0,0],"New round refresh")
	run.hurt(1)
	check(not run.shield and run.hp==5,"One shield consumed")
	run._physics_process(1.)
	run.hurt(1)
	key(KEY_TAB)
	key(KEY_3)
	check(run.hp==5 and forge.wallet==217, "Repair")
	run.hp = 4
	forge.open_shop()
	key(KEY_3)
	check(run.hp==4 and forge.wallet==217, "One repair a round")
	run.hp = 5
	key(KEY_TAB)
	run.hurt(9)
	run._physics_process(1.)
	run.hurt(9)
	check(run.finished and not forge.belt.visible, "No HUD on results")
	key(KEY_R)
	for i in 5:
		await process_frame
	check(current_scene.forge.wallet == 0 and current_scene.forge.forged == 0 and current_scene.forge.stock == [0,0,0,0,0] and current_scene.weapon.damage==1, "Restart clears economy")
	print("Economy checks ", checks, ", failures ",errors)
	quit(int(errors>0))
