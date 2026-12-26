extends SceneTree
# The picture gets coarser only after a while of slow frames, step by step, and has a lower end.
# It comes back after a long fluent time, and later after every fall.
const Relief := preload("res://core/drive/relief.gd")
var failures := 0

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	_test.call_deferred()

func _changes(relief: Node, spent: float, seconds: float) -> int:
	var changes := 0
	for i in int(seconds / spent):
		if relief.feel(spent):
			changes += 1
	return changes

func _test() -> void:
	Relief.step = 0
	Relief.rest = Relief.REST
	var relief := Relief.new()
	relief.set_process(false)
	root.add_child(relief)
	_check(root.scaling_3d_scale == 1.0, "full picture at first")
	_check(_changes(relief, 1.0 / 60, 20) == 0, "60 frames a second need no relief")
	_check(_changes(relief, 0.4, 20) == 0, "a covered window is not a slow card")
	_check(_changes(relief, 1.0 / 30, 1.0) == 0, "a short slow moment does not count")
	_check(_changes(relief, 1.0 / 60, 1.0) == 0, "and is forgotten")
	_check(_changes(relief, 1.0 / 30, 2.5) == 1, "one step after a slow time")
	_check(is_equal_approx(root.scaling_3d_scale, 0.8) and root.msaa_3d == Viewport.MSAA_2X, "fewer pixels")
	_check(_changes(relief, 1.0 / 60, 20) == 0, "fast again: stays")
	_check(_changes(relief, 1.0 / 20, 60) == 2, "down to the last step, not further")
	_check(is_equal_approx(root.scaling_3d_scale, 0.5), "half the size is the end")
	_check(root.msaa_3d == Viewport.MSAA_DISABLED, "no smoothing of edges on a very weak card")
	_check(_changes(relief, 1.0 / 60, 150) == 0 and _changes(relief, 1.0 / 60, 15) == 1 and Relief.step == 2, "back up after a rest that every fall doubled")
	_check(_changes(relief, 1.0 / 30, 2.5) == 1 and _changes(relief, 1.0 / 60, 300) == 0 and Relief.step == 3, "a failed try is not repeated soon")
	_check(_changes(relief, 1.0 / 30, 1.0) == 0, "a slow moment ends the fluent time")
	Relief.step = 1
	Relief.rest = Relief.REST * 2
	_check(_changes(relief, 1.0 / 60, 38) == 0, "one slow moment at the start")
	_check(_changes(relief, 1.0 / 60, 4) == 1 and root.scaling_3d_scale == 1.0 and root.msaa_3d == Viewport.MSAA_4X, "costs the picture only for a while")
	_check(_changes(relief, 1.0 / 60, 999) == 0, "nothing above the full picture")
	relief.queue_free()
	await process_frame
	Relief.step = 0
	Relief.rest = Relief.REST
	print("Relief checks complete. Failures: ", failures)
	quit(1 if failures else 0)
