extends "res://checks/play_round.gd"
## The siege bot with a way to use its tokens, to compare them.
## godot --headless --fixed-fps 60 --path game -s res://five/ways.gd -- --duration=480 --bot=guard --seed=1 --way=flow
## Ways: sell (everything), keep (everything), single (keeps 火), flow (keeps 木 and 火),
## whole (sells what is more than the rarest element and two).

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
		"single":
			return tokens[index] > 0 and index != 3
		"flow":
			return tokens[index] > 0 and index != 3 and index != 1
		"whole":
			return tokens[index] > tokens.min() + 2
	return tokens[index] > 0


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
