extends SceneTree
## Plays a whole round through the main scene with a simple bot, retries once, and checks the
## contract's rules on the way. Finds the modules by their signals, not by node path.
## godot --headless --fixed-fps 60 --path game -s res://checks/play_round.gd -- --duration=60 --bot=kite
## Bots: kite (moves away from the crowd), human (the same, but reacts late, sees less
## and steers roughly), idle (stands still), guard (like human, but goes for the enemies that
## head for the core). --pick=1|2|3 chooses the cards between the rounds of the 180 s siege.
## --chassis=馬 plays another mech where the main scene offers a choice.
## --expect=win|loss makes the outcome part of the check. --seed=N picks the random seed.

const MAIN := "res://core/main.tscn"
const MOVES := ["move_left", "move_right", "move_up", "move_down"]

var bot := "kite"
var duration := 60
var expect := ""
var pick := 2
var chance := RandomNumberGenerator.new()
var steer_wait := 0
var started := false
var chassis := ""
var problems: Array[String] = []
var director: Node
var run: Node
var weapon: Node
var pilot: Node3D
var kills := 0
var hits := 0
var evolved := 0
var breaks := 0
var siege: Node
var page := 0
var page_frames := 0
var results: Array[bool] = []
var frames := 0
var clock := 0  # frames of unpaused play
var end_frame := 0
var evolve_at := -1.0
var kills_at_evolve := 0
var end_at := -1.0
var peak := 0
var dead_in_group := 0
var out_of_bounds := 0
var retried := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--bot="):
			bot = arg.get_slice("=", 1)
		elif arg.begins_with("--duration="):
			duration = int(arg.get_slice("=", 1))
		elif arg.begins_with("--expect="):
			expect = arg.get_slice("=", 1)
		elif arg.begins_with("--seed="):
			chance.seed = int(arg.get_slice("=", 1))
			seed(chance.seed)
		elif arg.begins_with("--chassis="):
			chassis = arg.get_slice("=", 1)
			# Preserve old command lines in external automation.
			chassis = {"弓":"馬", "光":"車", "火":"炮"}.get(chassis, chassis)
		elif arg.begins_with("--pick="):
			pick = int(arg.get_slice("=", 1))
	var err := change_scene_to_file(MAIN)
	if err != OK:
		printerr("Cannot open ", MAIN)
		quit(2)

func find_with(what: Callable) -> Node:
	var queue: Array[Node] = [current_scene]
	while not queue.is_empty():
		var n: Node = queue.pop_front()
		if what.call(n):
			return n
		queue.append_array(n.get_children())
	return null

func hook() -> bool:
	if current_scene == null or not current_scene.is_node_ready():
		return false
	if not started and current_scene.has_method("start"):
		started = true
		if chassis != "":
			if current_scene.has_method("_select_chassis"):
				current_scene._select_chassis(chassis)
			if current_scene.get("selected") != chassis:
				problems.append("cannot select chassis " + chassis)
		current_scene.start(duration)  # Skips the title menu.
	director = find_with(func(n: Node) -> bool: return n.has_signal("enemy_down"))
	run = find_with(func(n: Node) -> bool: return n.has_signal("evolved") and n.has_signal("ended"))
	weapon = find_with(func(n: Node) -> bool: return n.has_method("shoot") and n.has_method("upgrade"))
	pilot = find_with(func(n: Node) -> bool: return n.has_signal("fire")) as Node3D
	if not (director and run and weapon and pilot):
		return false
	director.connect("enemy_down", func() -> void: kills += 1)
	director.connect("player_hit", func(_n: int) -> void: hits += 1)
	run.connect("evolved", func() -> void:
		evolved += 1
		evolve_at = clock / 60.0
		kills_at_evolve = kills)
	run.connect("ended", func(won: bool) -> void:
		results.append(won)
		end_at = clock / 60.0
		end_frame = frames)
	siege = current_scene.get("siege")
	if siege:
		run.connect("round_over", func(_n: int) -> void: breaks += 1)
	return true

func press(code: Key) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)

func steer() -> void:
	var push := Vector2.ZERO
	var human := bot in ["human", "guard"]
	if human:
		steer_wait -= 1
		if steer_wait > 0:
			return
		steer_wait = chance.randi_range(15, 27)  # 0.25 to 0.45 s between decisions
	if bot != "idle":
		var here := Vector2(pilot.global_position.x, pilot.global_position.z)
		for mob: Node in get_nodes_in_group("mobs"):
			var body := mob as Node3D
			var away := here - Vector2(body.global_position.x, body.global_position.z)
			var dist := maxf(away.length(), 0.2)
			if dist < (4.5 if human else 8.0):
				push += away / dist * (1.0 / (dist * dist))
		# Circle the arena instead of being pinned against a wall.
		push += Vector2(-here.y, here.x).normalized() * 0.12
		push -= here * maxf(here.length() - 8.0, 0.0) * 0.03
		push = push.normalized()
		if bot == "guard" and siege:
			push = (push + defend(here) * 1.4).normalized()
		if human:
			push = push.rotated(chance.randf_range(-0.6, 0.6))
	set_axis("move_left", "move_right", push.x)
	set_axis("move_up", "move_down", push.y)

## Chooses the card, or leaves the page when there is nothing to choose or the card is sold out.
func shop() -> void:
	if siege.step != page:
		page = siege.step
		page_frames = 0
	page_frames += 1
	if page_frames == 30 and page > 1:
		press((KEY_0 + pick) as Key)
	elif page_frames == 60:
		press(KEY_ENTER)
		page_frames = 0 # Several levels at once open the same page again.

## Towards a place 4 m from the raider that is closest to the core.
func defend(here: Vector2) -> Vector2:
	var goal := Vector2(0.0, 3.0)
	var nearest := INF
	for mob: Node in get_nodes_in_group("mobs"):
		if mob.get("quarry") != siege.keep:
			continue
		var at := Vector2(mob.global_position.x, mob.global_position.z)
		if at.length() < nearest:
			nearest = at.length()
			goal = at + (here - at).normalized() * 4.0
	return (goal - here).limit_length(1.0)

func set_axis(less: String, more: String, value: float) -> void:
	for pair: Array in [[less, -value], [more, value]]:
		if float(pair[1]) > 0.05:
			Input.action_press(pair[0], clampf(pair[1], 0.0, 1.0))
		else:
			Input.action_release(pair[0])

func _process(_delta: float) -> bool:
	if director == null or not is_instance_valid(director):
		if not hook():
			frames += 1
			if frames > 600:
				printerr("FAIL main scene never exposed all four modules")
				quit(1)
			return false
		if not retried:
			frames = 0
			clock = 0
	frames += 1
	if not paused:
		clock += 1
	if retried:
		return after_retry()
	if results.is_empty():
		var alive := 0
		for mob: Node in get_nodes_in_group("mobs"):
			if mob.is_queued_for_deletion():
				dead_in_group += 1
			else:
				alive += 1
		peak = maxi(peak, alive)
		if absf(pilot.global_position.x) > 14.01 or absf(pilot.global_position.z) > 14.01:
			out_of_bounds += 1
		steer()
		if siege and siege.step:
			shop()
		else:
			page = 0
		if frames > (duration + 20) * 60:
			problems.append("round did not end")
			results.append(false)
		return false
	if frames < end_frame + 90:
		return false
	judge()
	for action: String in MOVES:
		Input.action_release(action)
	retried = true
	frames = 0
	director = null
	run.emit_signal("retry")
	return false

func judge() -> void:
	var won: bool = results[0]
	if chassis != "":
		print("chassis ", chassis)
	var line := "bot=%s duration=%d won=%s end=%.1fs kills=%d hits=%d evolved=%d at %.1fs peak=%d" % [
		bot, duration, won, end_at, kills, hits, evolved, evolve_at, peak]
	if siege:
		var lost := "none" if won else ("core" if run.core_lost else "mech")
		line += " held=%d core=%d lost=%s" % [run.held, siege.keep.hp, lost]
		if run.held != mini(3, int(end_at / 60.0 + 0.02)) or breaks != mini(2, run.held):
			problems.append("%d rounds held and %d breaks at %.1fs" % [run.held, breaks, end_at])
		if (siege.keep.hp == 0) != (lost == "core") or (run.hp == 0) != (lost == "mech"):
			problems.append("lost=%s with mech %d and core %d" % [lost, run.hp, siege.keep.hp])
		var bought: int = [run.boosts.speed, run.boosts.power, int(run.shield) + hits][pick - 1]
		if breaks > 0 and bought == 0:
			problems.append("the chosen upgrade had no effect")
	print(line)
	if results.size() != 1:
		problems.append("ended fired %d times" % results.size())
	if evolved > 1:
		problems.append("evolved fired %d times" % evolved)
	if evolved == 0 and (kills >= 8 or end_at > 45.5):
		problems.append("never evolved")
	if evolved == 1 and kills < 8 and evolve_at < 44.5:
		problems.append("evolved too early")
	if evolved == 1 and kills_at_evolve > 8:
		problems.append("evolved late, after %d kills" % kills_at_evolve)
	if won and absf(end_at - duration) > 1.0:
		problems.append("win at %.1fs in a %ds round" % [end_at, duration])
	if peak > 60:
		problems.append("%d enemies alive" % peak)
	if dead_in_group > 0:
		problems.append("dead enemies still in mobs on %d checks" % dead_in_group)
	if out_of_bounds > 0:
		problems.append("player left the arena")
	if expect != "" and won != (expect == "win"):
		problems.append("expected " + expect)

func after_retry() -> bool:
	if frames < 30:
		return false
	if paused:
		problems.append("still paused after retry")
	if chassis != "" and current_scene.get("selected") != chassis:
		problems.append("retry lost the chassis")
	if get_nodes_in_group("mobs").size() > 12:
		problems.append("enemies left over after retry")
	for line in problems:
		printerr("FAIL ", line)
	print("PASS" if problems.is_empty() else "FAILED")
	quit(0 if problems.is_empty() else 1)
	return false
