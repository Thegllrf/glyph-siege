extends "res://checks/play_round.gd"
## The siege bot with a way to use its tokens, to compare them.
## godot --headless --fixed-fps 60 --path game -s res://five/ways.gd -- --duration=480 --bot=guard --seed=1 --way=flow
## Ways: sell (everything), keep (everything), whole (sells what is more than the rarest element and
## two), or the elements to keep: single is 火, flow is 木 and 火, 02 is 金 and 水.

const Wheel := preload("res://five/wheel.gd")
var way := "sell"


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--way="):
			way = argument.trim_prefix("--way=")
	super()


func surplus(tokens: Array, index: int) -> bool:
	match way:
		"keep":
			return false
		"whole":
			return tokens[index] > tokens.min() + 2
	var kept: String = {"sell": "", "single": "3", "flow": "13"}.get(way, way)
	return tokens[index] > 0 and not str(index) in kept


func shop() -> void:
	var tokens: Array = current_scene.forge.stock
	# The bot of the other checks sells all it sees, so it sees only what should go.
	if siege.step != 2 or page_frames < 20:
		super()
		return
	for i in 5:
		if surplus(tokens, i):
			page_frames += 1
			if page_frames % 6 == 0:
				press([KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B][i])
			return
	var kept := tokens.duplicate()
	tokens.fill(0)
	super()
	tokens.assign(kept)
	if way != "sell" and rerolls == 0 and page_frames % 60 == 0:
		print("  way=%s tokens=%s %s" % [way, kept, Wheel.title(Wheel.read(kept))])


## The great strike, into a crowd or at a core in need.
func _process(delta: float) -> bool:
	var done: bool = super(delta)
	if not done and siege and siege.step == 0 and not paused and siege.edict.charges > 0 and Engine.get_process_frames() % 30 == 0:
		var near := get_nodes_in_group("mobs").filter(func(mob: Node3D) -> bool:
			return mob.global_position.distance_to(current_scene.pilot.global_position) < siege.edict.RADIUS)
		if near.size() >= 14 or near.size() >= 6 and siege.keep.hp * 2 < siege.keep.max_hp:
			press(KEY_SPACE)
	return done
