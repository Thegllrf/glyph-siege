# Usage: godot --path game -s res://round/tests/preview.gd -- /path/to/empty/output [車|馬|炮]
extends SceneTree

var run


func _initialize() -> void:
	_review.call_deferred()


func _shot(section: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var file := OS.get_cmdline_user_args()[0].path_join("round_" + section + ".png")
	if not FileAccess.file_exists(file):
		print("HUD ", section, " ", root.get_texture().get_image().save_png(file))


func _review() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [1, 2]:
		push_error("Provide a screenshot output directory after --")
		quit(1)
		return
	run = preload("res://round/run.tscn").instantiate()
	if args.size() == 2:
		run.chassis = args[1]
	root.add_child(run)
	run.set_physics_process(false)
	run.begin(180)
	run.hurt(1)
	run._physics_process(1)
	await _shot("start")
	for i in 8:
		run.add_kill()
	run._physics_process(0.5)
	await _shot("evolve")
	run._physics_process(88.5)
	paused = true
	await _shot("choices")
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(800, 460) * root.get_visible_rect().size / Vector2(1600, 900)
	root.push_input(motion, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = motion.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
	if run.chosen != "power":
		push_error("Failed to select upgrade with mouse")
		quit(1)
		return
	paused = false
	run._physics_process(90)
	await process_frame
	await _shot("finish")
	quit()
