extends "res://checks/play_round.gd"
## The bot for games that go on later. tools/play_on.py starts it twice with the same seed: once it plays without a
## stop, once it leaves in every break and a new process goes on from the file. Both must print the same.
## godot --headless --fixed-fps 60 --path game -s res://last/play_on.gd -- --duration=480 --bot=guard --seed=1 --folder=<empty folder>
## To find what differs: --dump=FROM:TO prints every value of the siege and of all enemies between these two ticks,
## --every=N a line after N ticks.
## --wild keeps tokens, locks, turns, calls and rolls at random, changes the mech and uses the great strike.
## --leave ends the process in every break, after some purchases. --again goes on. --rounds=N ends after N breaks.

const Last := preload("res://last/last.gd")
const LEFT := 7 # The exit code: there is more to come.
const NOTES := "bot.txt"
## What differs between two processes and says nothing about the game.
const SILENT := ["resuming", "leaving", "notes", "folder", "guest", "rounds"]

var folder := ""
var leaving := false
var resuming := false
var rounds := 0
var every := 300
var wild := false
var dump := PackedStringArray(["0", "-1"])
var patience := 0 # Things to do in this break before it leaves.
var rest := 0
var notes := {}


func _initialize() -> void:
	super()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):
			folder = arg.get_slice("=", 1)
		elif arg.begins_with("--rounds="):
			rounds = int(arg.get_slice("=", 1))
		elif arg.begins_with("--every="):
			every = int(arg.get_slice("=", 1))
		elif arg.begins_with("--dump="):
			dump = arg.get_slice("=", 1).split(":")
		elif arg == "--wild":
			wild = true
		elif arg == "--leave":
			leaving = true
		elif arg == "--again":
			resuming = true
	for book: Script in [Last.Slot, load("res://strokes/book.gd"), load("res://setup/options.gd")]:
		book.folder = folder
	if resuming:
		notes = str_to_var(FileAccess.get_file_as_string(folder.path_join(NOTES)))
		Last.State._give(self, notes.bot)


func hook() -> bool:
	if resuming and current_scene and current_scene.is_node_ready() and not current_scene.siege:
		if Last.look().is_empty():
			problems.append("no game waits")
			quit(1)
			return false
		current_scene._go_on()
	return super()


func shop() -> void:
	if patience == 0:
		patience = 1 + hash([chance.seed, run.held]) % 9
	if rest > 0: # A page that has just opened takes no key yet.
		rest -= 1
		return
	if wild and siege.step == siege.Step.SHOP and page == siege.step:
		_wild_shop()
	else:
		super()
	if siege.step != siege.Step.GIFT and page_frames % 6 == 3 and page_frames > 9: # Nothing is on its way.
		patience -= 1
		if patience == 0:
			rest = 60
			if leaving:
				_leave()


## A number that follows from the seed and the moment alone.
func whim(most: int) -> int:
	return hash([chance.seed, clock, page_frames]) % most


func _wild_shop() -> void:
	if page_frames >= 20 and page_frames < 110:
		page_frames += 1
		if page_frames % 6 == 0:
			var i := whim(5)
			match whim(23) % 5:
				0: press([KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B][i])
				1: press((KEY_1 + i % 4) as Key, true)
				2: siege._turn(i)
				3: siege._call(i)
				4: press(KEY_R)
		return
	var tokens: Array = current_scene.forge.stock # The other bot sells all it sees.
	var kept := tokens.duplicate()
	tokens.fill(0)
	super.shop()
	tokens.assign(kept)


func _wild_fight() -> void:
	if clock == 600:
		siege.bag.add("type")
	if clock % 400 == 0:
		press((KEY_1 + whim(4)) as Key)
	if clock % 150 == 0:
		press(KEY_SPACE)


func _leave() -> void:
	var axes := MOVES.map(func(action: String) -> float: return Input.get_action_strength(action))
	var file := FileAccess.open(folder.path_join(NOTES), FileAccess.WRITE)
	file.store_string(var_to_str({"bot": Last.State._values(self, SILENT), "axes": axes}))
	file.close()
	quit(LEFT)


func _process(delta: float) -> bool:
	if resuming:
		if not hook():
			return false
		resuming = false
		for i in 4:
			if notes.axes[i] > 0.0:
				Input.action_press(MOVES[i], notes.axes[i])
	var done: bool = super(delta)
	if siege and not siege.step:
		patience = 0
		if wild and not paused:
			_wild_fight()
	if results.is_empty() and siege and is_instance_valid(run) and clock % every == 1 and not paused:
		print(_digest())
	if clock >= int(dump[0]) and clock <= int(dump[1]) and siege and not paused:
		_tell_all()
	if rounds and is_instance_valid(run) and run.held == rounds:
		print(_digest())
		quit(0)
	return done


func _tell_all() -> void:
	var all: Dictionary = Last.State.owners(current_scene)
	var mobs := get_nodes_in_group("mobs")
	for i in mobs.size():
		all["mob %d %s" % [i, mobs[i].get_script().resource_path.get_file()]] = mobs[i]
	for name: String in all:
		var values: Dictionary = Last.State._values(all[name], [])
		for key: String in values:
			print("%d %s.%s = %s" % [clock, name, key, var_to_str(values[key]).replace("\n", " ")])


## One line about everything that is on the board and in the books.
func _digest() -> String:
	var sum := Vector3.ZERO
	for mob: Node in get_nodes_in_group("mobs"):
		sum += mob.global_position
	return "at %d: mobs %d %s %s %s %d core %d money %d tokens %s charge %s" % [clock, get_node_count_in_group("mobs"), var_to_str(sum),
		current_scene.rack.glyph, var_to_str(pilot.global_position), run.hp, siege.keep.hp, current_scene.forge.wallet, current_scene.forge.stock, var_to_str(current_scene.forge.breath)]
