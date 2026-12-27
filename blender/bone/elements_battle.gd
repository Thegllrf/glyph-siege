extends "battle.gd"
# The five elements and the two big ones in a real fight: ... -s $PWD/blender/bone/elements_battle.gd -- <folder> [low]
const CAST := ["金", "木", "水", "火", "土", "炎", "森"]


func _run() -> void:
	seed(77)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	for i in 30:
		await process_frame
	app._select_chassis("車")
	app.start(app.SIEGE)
	await _pass(30)
	app.arena.mood(5, 0.0)
	for ring in 3:
		for i in 14:
			var angle := TAU * i / 14.0 + ring * 0.2
			app.waves._enlist(CAST[(i + ring) % 7], app.pilot.global_position + Vector3(cos(angle), 0, sin(angle)) * (7.5 + ring * 2.6), false)
	var low := "low" in OS.get_cmdline_user_args()
	if low:
		app.pilot.switch_view()
	for i in 6:
		await _pass(24)
		await _shot(("fight_low%d" if low else "fight%d") % i)
	quit()
