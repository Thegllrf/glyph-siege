extends SceneTree
## End-to-end regression using the real pilot, physics clock and menu. No timer skips.
var failures := 0
var checks := 0
var forms: Array[String] = []
var ends := 0


func _initialize() -> void:
	_test.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _key(code: Key) -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		root.push_input(e,true)


func _settle() -> void:
	for i in 5:
		await process_frame


func _hook(app: Node) -> void:
	forms.clear()
	ends = 0
	app.waves.rare_arrived.connect(func(body, glyph, _number):
		forms.append(glyph)
		body.changed.connect(func(inner): forms.append(inner)))
	app.run.ended.connect(func(_won): ends += 1)


func _test() -> void:
	var app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	_key(KEY_M)
	for chassis in ["車","馬","炮"]: # 象 has to walk to its targets, and nobody walks here.
		app._select_chassis(chassis)
		_key(KEY_3)
		_hook(app)
		_check(app.duration == 30 and app.run.coins == 0,"New drill " + chassis)
		var receipt_seen := false
		var max_mobs := 0
		var first_hp := 0
		for i in 1850:
			await physics_frame
			max_mobs = maxi(max_mobs,get_node_count_in_group(&"mobs"))
			if app.run.finished:
				break
			if is_instance_valid(app.receipt) and not receipt_seen:
				first_hp = app.run.hp
				receipt_seen = true
				_key(KEY_ESCAPE)
				var at: float = app.run.elapsed
				var drop: Vector3 = app.receipt.global_position
				await _settle()
				_check(paused and app.run.elapsed == at and app.run.coins == 0, "Paused drop")
				_check(drop.is_equal_approx(app.receipt.global_position),"No paused magnet")
				_key(KEY_ESCAPE)
			if receipt_seen and first_hp > 0 and app.run.coins > 0:
				_check(app.run.hp == first_hp and app.run.coins == 88,"Money, no healing")
				first_hp = 0
		_check(receipt_seen and app.run.coins == 88 and first_hp == 0,"Single paid receipt")
		_check(forms == ["奶奶","熙","区","雨","鸡"],"Five forms in sequence")
		_check(max_mobs == 1 and get_node_count_in_group(&"mobs") == 0,"One actor, no leftovers")
		_check(ends == 1 and app.run.won and app.run.kills == 3,"One result, three kills")
		print("DRILL ",chassis," ",forms," time=",snapped(app.run.elapsed,0.01)," HP=",app.run.hp," coins=",app.run.coins)
		_key(KEY_R)
		await _settle()
		app = current_scene
		_check(app.duration == 30 and app.run.coins == 0 and app.run.kills == 0,"Retry resets ledger")
		for i in 55:
			await physics_frame
		_check(app.waves.rare != null and app.waves.rare.glyph == "奶奶","Retry resets order")
		_key(KEY_ESCAPE)
		_key(KEY_H)
		await _settle()
		app = current_scene
		_check(not paused and get_node_count_in_group(&"mobs") == 0,"Clean menu")
	_key(KEY_3)
	app.pilot.set_physics_process(false)
	for i in 1820:
		await physics_frame
		if app.run.finished:
			break
	_check(app.run.finished and not app.run.won and app.run.coins == 0,"Unattacked targets escape")
	_check(not is_instance_valid(app.waves.rare) and get_node_count_in_group(&"mobs") == 0,"Timeout clears rare actor")
	print("Drill integration: ",checks," checks, ",failures," failed")
	quit(1 if failures else 0)
