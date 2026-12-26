extends SceneTree
## The final boss falls at random moments, with one point of health and of the core left. Nothing
## may turn the victory into a defeat before the report.
## godot --headless --fixed-fps 60 --path game -s res://checks/test_fall.gd

const GAMES := 30
const MOVES := ["move_left", "move_right", "move_up", "move_down"]

var app: Node


func _initialize() -> void:
	seed(7)
	_play.call_deferred()


func _wait(ticks: int) -> void:
	for i in ticks:
		await physics_frame


func _play() -> void:
	var lost := 0
	for game in GAMES:
		change_scene_to_file("res://core/main.tscn")
		await _wait(5)
		app = current_scene
		app.sfx.muted = true
		app.start(480)
		app.run.held = 9
		app.run.elapsed = app.run.Schedule.ends(9)
		app.waves._elapsed = app.run.elapsed
		app.siege.begin()
		app.siege._guest_at = app.run.elapsed
		for tick in randi_range(120, 900):
			if game % 2 and tick % 40 == 0: # Every second player stands still.
				_stop()
				Input.action_press(MOVES.pick_random())
			app.run.hp = app.run.max_hp
			app.siege.keep.hp = app.siege.keep.max_hp
			await physics_frame
		app.run.hp = 1
		app.run.invulnerable = 0.0
		app.siege.keep.hp = 1
		app.siege.giant.take_hit(99999)
		_stop()
		await _wait(200)
		if not app.run.won:
			lost += 1
			printerr("FAIL game %d: %s lost after the boss fell" % [game, "core" if app.run.core_lost else "mech"])
		paused = false
	print("%d of %d won" % [GAMES - lost, GAMES])
	print("PASS" if lost == 0 else "FAILED")
	quit(int(lost > 0))


func _stop() -> void:
	for move: String in MOVES:
		Input.action_release(move)
