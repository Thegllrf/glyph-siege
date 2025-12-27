extends "res://core/tests/pace.gd"
# What two full second weapons cost, in the moment of a storm: the picture with and without them, and their
# rules for each tick. Needs a window and a quiet machine.
# godot --path game --fixed-fps 60 -s res://arms/pace_arms.gd -- round=10 view=high arms=bolt,moon

func _reach(number: int) -> void:
	super(number)
	for id: String in opt.get("arms", "bolt,moon").split(","):
		for i in 3:
			app.siege.bag.add(id)


func _play(ticks: int) -> void:
	await super(ticks)
	if ticks < 900:
		return
	var sum := 0
	var worst := 0
	for arm: Node3D in app.arms.held:
		arm.set_physics_process(false)
	for i in 600:
		await super(1)
		var since := Time.get_ticks_usec()
		for arm: Node3D in app.arms.held:
			arm._physics_process(1.0 / 60.0)
		var spent := Time.get_ticks_usec() - since
		sum += spent
		worst = maxi(worst, spent)
	print("RULES %.3f ms a tick, at most %.2f ms, %d enemies" % [sum / 600000.0, worst / 1000.0, get_nodes_in_group("mobs").size()])
	for arm: Node3D in app.arms.held:
		arm.set_physics_process(true)
	while app.arms.held[0].kick < 0.9:
		await super(1)
	await super(18)


func _parts() -> Dictionary:
	var nodes: Array = [app.arms]
	for arm: Node3D in app.arms.held:
		nodes.append_array([arm._module, arm._joints, arm._bones])
	return {"again": [], "arms": nodes.map(func(node: Node3D) -> Array: return [node, "visible", false])}
