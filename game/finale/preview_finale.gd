extends SceneTree
## Pictures of the arrivals of 死, 將 and 龍 and of the three endings, over an empty folder. A second word
## picks the mech, a third one only the pictures that begin with it.
## godot --fixed-fps 60 --position 30,40 --path game -s res://finale/preview_finale.gd -- <folder> 車

var folder: String
var glyph := "車"
var only := ""
var app: Node


func _initialize() -> void:
	var words := OS.get_cmdline_user_args()
	folder = words[0]
	if words.size() > 1:
		glyph = words[1]
	if words.size() > 2:
		only = words[2]
	_review.call_deferred()


func _review() -> void:
	for low: bool in [false, true]:
		var view := "low" if low else "high"
		for number: int in [5, 10, 15]:
			await _film("arrival%d-%s" % [number, view], number, low, [8, 20, 36, 62, 78, 96], func() -> void: pass)
	await _film("won", 10, false, [12, 36, 66, 100, 150, 400], func() -> void: _win())
	await _film("won-key", 10, true, [37, 42], func() -> void: _win(), 38)
	await _film("mech", 6, false, [4, 14, 30, 60, 100, 170], func() -> void: _fall())
	await _film("mech-low", 3, true, [150], func() -> void: _fall())
	await _film("core", 7, false, [3, 10, 24, 50, 100, 170], func() -> void: app.siege.keep.hurt(9999))
	await _film("core-giant", 5, true, [150], func() -> void: app.siege.keep.hurt(9999), -1, 900)
	await _film("quick", 0, true, [120], func() -> void: app.run._physics_process(99))
	quit()


## A game in the given round, played for some frames, then the event, then pictures at these frames.
func _film(title: String, number: int, low: bool, frames: Array, event: Callable, press := -1, played := 700) -> void:
	if only and not title.begins_with(only):
		return
	seed(411)
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	app.selected = glyph
	app.overhead = not low
	app.start(480 if number else 60)
	app.run.endless = number > 10
	app.pilot.position = Vector3(-4.5, 0, 5.5)
	if number:
		app.run.held = number - 1
		app.run.kills = 473
		app.run.elapsed = app.run.Schedule.ends(number - 1)
		app.waves._elapsed = app.run.elapsed
		for id: String in ["whetstone", "reed", "pupil", "whetstone", "reed"]:
			app.siege.bag.add(id)
		app.siege.begin()
		app.arena.mood(number, 0.0)
		if title.begins_with("arrival"):
			app.siege._guest_at = app.run.elapsed + 5.0
			played = 300
	var evolve: int = 0
	for i in played:
		_keep_alive()
		evolve += 1
		await physics_frame
	if title.begins_with("arrival"):
		while not is_instance_valid(app.siege.giant):
			_keep_alive()
			await physics_frame
	event.call()
	if title.begins_with("won"):
		for i in 400:
			if app.run.finished:
				break
			await physics_frame
	var at := 0
	for frame: int in frames:
		while at < frame:
			if at == press:
				_key(KEY_SPACE)
			if app.mode == app.Mode.PAUSED:
				app._action("resume")
			await process_frame
			at += 1
		await RenderingServer.frame_post_draw
		var file := folder.path_join("%s-%03d.png" % [title, frame])
		if not FileAccess.file_exists(file):
			root.get_texture().get_image().save_png(file)
		at += 1
	paused = false
	app.queue_free()
	await process_frame
	await process_frame
	print(title)


func _keep_alive() -> void:
	if app.mode == app.Mode.PAUSED:
		app._action("resume")
	app.run.hp = app.run.max_hp
	if app.siege:
		app.siege.keep.repair(999)


func _win() -> void:
	_keep_alive()
	if is_instance_valid(app.siege.giant):
		app.siege.giant.take_hit(99999)


func _fall() -> void:
	app.run.invulnerable = 0.0
	app.run.hurt(99)


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event)
