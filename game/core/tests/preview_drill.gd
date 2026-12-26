extends SceneTree
## Render the full drill. Pass an empty directory after --. Use --fixed-fps 60.
var folder := ""
var index := 0
var record := false
var captured: Array[String] = []


func _initialize() -> void:
	var options := OS.get_cmdline_user_args()
	folder = options[0]
	record = "video" in options
	_render.call_deferred()


func _snap(label := "") -> void:
	if not record and label.is_empty():
		return
	RenderingServer.force_draw(true,1.0 / 30.0)
	var pixels := root.get_texture().get_image()
	if record:
		var video_path := folder.path_join("%04d.jpg" % index)
		if not FileAccess.file_exists(video_path):
			pixels.save_jpg(video_path,0.97)
		index += 1
	if not label.is_empty():
		var path := folder.path_join(label+".png")
		if not FileAccess.file_exists(path):
			pixels.save_png(path)
		print(label)


func _click_drill() -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(305,709)
	root.push_input(motion,true)
	for state in [true,false]:
		var button := InputEventMouseButton.new()
		button.position = motion.position
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = state
		root.push_input(button,true)


func _render() -> void:
	RenderingServer.render_loop_enabled = false
	var app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	for i in 76:
		await process_frame
		if i % 2 == 0:
			_snap("title" if i==46 else "")
	_click_drill()
	if app.duration != 30:
		push_error("Menu drill button inactive")
		quit(1)
		return
	var frames := 0
	var key := ""
	var age := 0
	while not app.run.finished and frames < 1900:
		if app.mode == app.Mode.PAUSED:
			app._action("resume")
		frames += 1
		await physics_frame
		if frames%2 == 1:
			continue
		await process_frame
		var current := ""
		if is_instance_valid(app.waves.rare):
			current = app.waves.rare.glyph
		elif is_instance_valid(app.receipt):
			current = "receipt"
		elif app.run.notice.contains("+88"):
			current = "paid"
		if current != key:
			key = current
			age = 0
		age += 1
		var shot := ""
		if not key.is_empty() and age in [4,15,33,49,60]:
			shot = "%s-%02d" % [key,age]
		_snap(shot)
	for i in 76:
		await process_frame
		if i%2 == 0:
			_snap("result" if i==6 else "")
	print("DRILL frames=",index," kills=",app.run.kills," coins=",app.run.coins," won=",app.run.won)
	quit(0 if app.run.won and app.run.kills==3 and app.run.coins==88 else 1)
