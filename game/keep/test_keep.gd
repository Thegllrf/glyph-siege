extends SceneTree
## godot --headless --fixed-fps 60 --path game --script res://keep/test_keep.gd

const Core := preload("res://keep/core.gd")
const Bar := preload("res://keep/bar.gd")

var checks := 0
var failures := 0
var hits := []
var falls := [0]
var levels := []


func _initialize() -> void:
	_test.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _make() -> Node3D:
	hits = []
	falls = [0]
	levels = []
	var core := Core.new()
	core.struck.connect(func(amount: int, left: int): hits.append([amount, left]))
	core.fallen.connect(func(): falls[0] += 1)
	core.grown.connect(func(level: int): levels.append(level))
	return core


func _values(core: Node3D) -> Array:
	return [core.hp, core.max_hp, core.level, core.qi]


func _test() -> void:
	_rules()
	_nested()
	await _states()
	await _bar()
	await _freed()
	print("Keep ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)


func _rules() -> void:
	var core := _make()
	root.add_child(core)
	core.begin()
	_check(_values(core) == [60, 60, 1, 0] and core.next_qi() == 8, "start values")
	core.hurt(0)
	core.hurt(-5)
	core.repair(-5)
	core.feed(-5)
	core.repair(9)
	_check(_values(core) == [60, 60, 1, 0] and hits.is_empty(), "no effect at zero, below zero and when full")
	core.hurt(25)
	core.repair(10)
	_check(core.hp == 45 and hits == [[25, 35]], "hurt and repair")
	core.repair(1000)
	_check(core.hp == 60, "repair stops at the maximum")
	core.hurt(30)
	core.feed(7)
	_check(_values(core) == [30, 60, 1, 7] and levels.is_empty(), "qi below the first level")
	core.feed(1)
	_check(_values(core) == [45, 75, 2, 0] and core.next_qi() == 14 and levels == [2], "first level")
	# 14 + 20 + 26 and 5 left over.
	core.feed(65)
	_check(_values(core) == [90, 120, 5, 5] and core.next_qi() == 32 and levels == [2, 3, 4, 5], "three levels at once")
	core.hurt(5000)
	_check(core.hp == 0 and hits.back() == [90, 0] and falls[0] == 1, "fatal hit reports what was left")
	core.hurt(3)
	core.repair(50)
	core.feed(500)
	_check(_values(core) == [0, 120, 5, 5] and hits.size() == 3 and falls[0] == 1 and levels.size() == 4, "nothing after the fall")
	core.begin()
	_check(_values(core) == [60, 60, 1, 0] and hits.size() == 3, "begin resets")
	core.hurt(60)
	_check(core.hp == 0 and falls[0] == 2, "can fall again after begin")
	core.free()


# Listeners that call back into the core.
func _nested() -> void:
	var core := _make()
	core.struck.connect(func(_amount: int, _left: int): core.hurt(40))
	core.hurt(1)
	_check(core.hp == 0 and falls[0] == 1, "nested fatal hits fall once")
	core.free()
	core = _make()
	core.grown.connect(func(_level: int): core.hurt(999))
	core.feed(100)
	_check(core.hp == 0 and levels == [2] and falls[0] == 1, "no growth after a fall inside grown")
	core.free()


func _states() -> void:
	var core := _make()
	root.add_child(core)
	core.begin()
	await _frames(3)
	var parts := core.get_child_count()
	_check(core._time > 0.0 and core._curtain.visible and not core._dome.visible, "calm")
	core.hurt(1)
	_check(core._dome.visible, "dome on a strike")
	core.feed(8)
	await _frames(1)
	_check(core._rise > 0.0 and core._rise < 1.0, "pulse after a level")
	paused = true
	await _frames(2)
	var frozen := [core._time, core._strike, core._rise, core._life]
	await _frames(20)
	_check(frozen == [core._time, core._strike, core._rise, core._life], "pause stops the animation")
	paused = false
	await _frames(80)
	_check(core._strike == 0.0 and core._rise == 0.0 and not core._dome.visible, "flash and pulse end")
	_check(core._body.get_shader_parameter(&"wound") == 0.0, "unharmed")
	core.hurt(49)
	_check(core.hp == 25 and core._body.get_shader_parameter(&"wound") == 0.0, "exactly a third is not badly damaged")
	core.hurt(1)
	_check(core._body.get_shader_parameter(&"wound") >= 0.5, "cracks below a third")
	core.hurt(24)
	# The run pauses as soon as the core falls, so this has to be visible without a frame.
	_check(core._body.get_shader_parameter(&"wreck") > 0.5 and not core._light.visible
		and not core._curtain.visible and not core._dome.visible, "broken and dark at once")
	await _frames(90)
	_check(core._wreck == 1.0 and not core.is_processing(), "rests after the break")
	core.tint(Color.RED)
	core.begin()
	_check(core._body.get_shader_parameter(&"wreck") == 0.0 and core._light.visible and core._curtain.visible, "whole again")
	_check(core._light.light_color == Color.RED and core._ring.get_shader_parameter(&"tint") == Color.RED, "tint survives begin")
	await _frames(3)
	_check(core._time > 0.0 and core.get_child_count() == parts, "runs again without new nodes")
	for part in core.get_children():
		if part is MeshInstance3D and part.material_override == core._body:
			_check(part.mesh.get_aabb().end.y < 0.076, "solid part stays below the dash warnings")
	core.free()


func _bar() -> void:
	var core := _make()
	var other := _make()
	root.add_child(core)
	root.add_child(other)
	var bar := Bar.new()
	root.add_child(bar)
	await _frames(2)
	_check(not bar.visible and bar.mouse_filter == Control.MOUSE_FILTER_IGNORE, "hidden without a core")
	bar.watch(core)
	await _frames(2)
	_check(bar.visible and bar._hp == 60, "shows the core")
	core.hurt(7)
	_check(bar._alarm > 0.0, "alarm")
	await _frames(60)
	_check(bar._alarm == 0.0 and bar._hp == 53, "alarm ends")
	core.repair(2)
	core.grow(9)
	await _frames(2)
	_check(bar._hp == 64 and bar._max_hp == 69, "follows changes that have no signal")
	bar.watch(other)
	core.hurt(1)
	_check(bar._alarm == 0.0, "ignores the previous core")
	bar.watch(other)
	other.hurt(1)
	_check(bar._alarm > 0.0, "watching twice is harmless")
	other.free()
	await _frames(2)
	_check(not bar.visible, "hides when the core is gone")
	bar.watch(core)
	bar.free()
	core.hurt(1)
	core.free()
	await _frames(1)


func _freed() -> void:
	# The first passes create a few objects once, such as the font cache. After that the count
	# must not move.
	for i in 2:
		await _cycle()
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	for i in 4:
		await _cycle()
	_check(Performance.get_monitor(Performance.OBJECT_COUNT) == objects, "nothing left behind")
	_check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == 0, "no orphan nodes")


func _cycle() -> void:
	Core.new().free()
	for damage in [50, 60]:
		var core := Core.new()
		var bar := Bar.new()
		root.add_child(core)
		root.add_child(bar)
		bar.watch(core)
		core.feed(40)
		core.hurt(damage)
		await _frames(3)
		core.free()
		bar.free()
	await _frames(3)
