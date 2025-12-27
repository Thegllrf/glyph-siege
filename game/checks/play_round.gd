extends SceneTree
## Plays a whole round through the main scene with a simple bot, retries once, and checks the
## contract's rules on the way. Finds the modules by their signals, not by node path.
## godot --headless --fixed-fps 60 --path game -s res://checks/play_round.gd -- --duration=60 --bot=kite
## Bots: kite (moves away from the crowd), human (the same, but reacts late, sees less
## and steers roughly), idle (stands still), guard (like human, but goes for the enemies that
## head for the core). With 象 human and guard stay about 2 m from the nearest enemy.
## --pick=1|2|3 chooses the level cards of the 480 s siege. --tier=1|2 plays it harder, and
## --endless goes on after the victory until the mech or the core falls. --call calls the next
## formation with Enter whenever the board is empty.
## --arms=none|moon|bolt,arrow names the second weapons that the bot buys, otherwise any two.
## --chassis=馬 plays another mech where the main scene offers a choice.
## --strokes=N plays with N of the 40 levels of 永字八法.
## --expect=win|loss makes the outcome part of the check. --seed=N picks the random seed.

const MAIN := "res://core/main.tscn"
const Catalog := preload("res://items/catalog.gd")
const Schedule := preload("res://round/schedule.gd")
## How much one unit of each stat is worth to the bot in the shop.
const WORTH := {"damage": 10.0, "rate": 10.0, "crit": 7.0, "pierce": 1.0, "blast": 1.0, "fate": 4.0, "token": 3.0, "lure": 1.0, "sale": 0.1, "burst": 6.0,
	"speed": 3.0, "dodge": 5.0, "max_hp": 0.6, "heal": 0.3, "mend": 1.2, "shield": 1.2, "life": 3.0, "magnet": 0.1,
	"income": 0.02, "luck": 0.5, "core_max": 0.02, "core_heal": 0.02, "core_mend": 0.1, "core_guard": 4.0,
	"charge": 3.0, "edict": 0.4, "edict_round": 1.0, "wing": 1.5, "wing_damage": 1.0, "arm": 1.5}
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
var rerolls := 0
var bought := 0
var purse := -1 # Money on entering the shop.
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
var guest: Node
var tier := 0
var endless := false
var early := false
var calls := 0
var next: Node
var onward := false # Past the victory.
var wanted: PackedStringArray = ["bolt", "moon", "arrow"]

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
		elif arg.begins_with("--tier="):
			tier = int(arg.get_slice("=", 1))
		elif arg.begins_with("--strokes="):
			load("res://strokes/book.gd").practised(int(arg.get_slice("=", 1)))
		elif arg.begins_with("--arms="):
			wanted = arg.get_slice("=", 1).split(",")
		elif arg == "--endless":
			endless = true
		elif arg == "--call":
			early = true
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
		load("res://setup/options.gd").tier = tier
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
		end_at = clock / 60.0 + run.skipped - run_over() # On the clock of the rounds.
		end_frame = frames)
	siege = current_scene.get("siege")
	if siege:
		run.connect("round_over", func(_n: int) -> void: breaks += 1)
	return true

func press(code: Key, shift := false) -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		ev.shift_pressed = shift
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
		# 象 only reaches what is close to it.
		var close: bool = human and run.chassis == "象"
		var room := (1.6 if close else 4.5) if human else 8.0
		var nearest := Vector2.INF
		for mob: Node in get_nodes_in_group("mobs"):
			var body := mob as Node3D
			var away := here - Vector2(body.global_position.x, body.global_position.z)
			var dist := maxf(away.length(), 0.2)
			if dist < room:
				push += away / dist * (1.0 / (dist * dist))
			if away.length() < nearest.length():
				nearest = away
		# Circle the arena instead of being pinned against a wall.
		push += Vector2(-here.y, here.x).normalized() * 0.12
		push -= here * maxf(here.length() - 8.0, 0.0) * 0.03
		if close and nearest.is_finite() and nearest.length() > 2.4:
			push -= nearest.normalized()
		push = push.normalized()
		if bot == "guard" and siege:
			push = (push + defend(here) * 1.4).normalized()
		if human:
			push = push.rotated(chance.randf_range(-0.6, 0.6))
	set_axis("move_left", "move_right", push.x)
	set_axis("move_up", "move_down", push.y)

## Takes level cards, sells every token, buys what a sensible player would, and goes on.
func shop() -> void:
	if siege.step != page:
		page = siege.step
		page_frames = 0
		rerolls = 0
	page_frames += 1
	if page_frames == 1500:
		problems.append("stuck in the shop")
	if page_frames < 20 or page_frames % 6:
		return
	if siege.step in [1, 3]: # A level, or the gift of the strokes before the first round.
		press((KEY_0 + pick) as Key)
		page_frames = 0 # Several levels at once open the same page again.
		return
	var tokens: Array = current_scene.forge.stock
	if purse < 0:
		purse = current_scene.forge.wallet
		var value := 0
		for i in 5:
			value += tokens[i] * current_scene.forge.prices()[i]
		print("break %d kills=%d hits=%d mech=%d/%d core=%d/%d level=%d wallet=%d tokens=%d worth=%d items=%d dps=%.1f peak=%d" % [
			run.held, kills, hits, run.hp, run.max_hp, siege.keep.hp, siege.keep.max_hp, siege.track.level, purse,
			tokens.reduce(func(sum: int, n: int) -> int: return sum + n, 0), value, bought, weapon.damage * (1.0 + weapon.crit) / pilot.fire_interval, peak])
	for i in 5:
		if tokens[i] > 0:
			press([KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B][i], true)
			return
	var wallet: int = current_scene.forge.wallet
	var best := -1
	var most := 0.0
	for i in siege.stall.offers.size():
		var offer: Dictionary = siege.stall.offers[i]
		var worth := value(offer.id)
		if not offer.sold and offer.price <= wallet and worth > most:
			best = i
			most = worth
	if best >= 0:
		bought += 1
		press((KEY_1 + best) as Key)
	elif rerolls < 3 and wallet >= siege.stall.reroll_price() * 3:
		rerolls += 1
		press(KEY_R)
	else:
		press(KEY_ENTER)

func value(id: String) -> float:
	if Catalog.is_arm(id) and not id in wanted:
		return 0.0
	var stats: Dictionary = Catalog.ITEMS[id].stats
	var total := 0.0
	for stat: String in stats:
		total += stats[stat] * WORTH.get(stat, 0.0)
	return total

## The giants throw their own dice. With a seed the same command plays the same game again.
func seed_guest() -> void:
	if siege._guest == guest:
		return
	guest = siege._guest
	if guest:
		for node: Node in [guest] + guest.find_children("*", "", true, false):
			var dice: Variant = node.get("_dice")
			if dice is RandomNumberGenerator:
				dice.seed = 1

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

## Seconds of extra time in this round: the great enemy still stands.
func run_over() -> float:
	return maxf(0.0, run.elapsed - Schedule.ends(run.held + 1)) if siege and run.bound else 0.0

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
		if siege:
			seed_guest()
		if early and siege:
			if not next: # It joins the game a moment later.
				next = find_with(func(n: Node) -> bool: return n.has_method("call_next"))
			elif next.ready_to_call():
				calls += 1
				press(KEY_ENTER)
		if siege and siege.step:
			shop()
		else:
			page = 0
			purse = -1
		if clock / 60.0 + (run.skipped if siege else 0.0) - run_over() > duration + 20 and not onward or run_over() > 240.0:
			problems.append("round did not end")
			results.append(false)
		return false
	if frames < end_frame + 90:
		return false
	if endless and results == [true]:
		print("victory at %.1fs kills=%d hits=%d core=%d" % [end_at, kills, hits, siege.keep.hp])
		results.clear()
		onward = true
		press(KEY_E)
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
		if onward:
			print("endless: fell in round %d" % (run.held + 1))
		var through := 0
		while through < Schedule.count() and Schedule.ends(through + 1) <= end_at - 0.2:
			through += 1
		# A mech that falls in the last moment of a round may or may not have held it.
		var edge: int = int(through < Schedule.count() and Schedule.ends(through + 1) <= end_at + 0.2)
		if not onward and ((run.held < through or run.held > through + edge) and not won or breaks != mini(Schedule.count() - 1, run.held)):
			problems.append("%d rounds held and %d breaks at %.1fs" % [run.held, breaks, end_at])
		if (siege.keep.hp == 0) != (lost == "core") or (run.hp == 0) != (lost == "mech"):
			problems.append("lost=%s with mech %d and core %d" % [lost, run.hp, siege.keep.hp])
		line += " arms=%s" % ",".join(siege.bag.arms().map(func(id: String) -> String: return "%s%d" % [id, siege.bag.count(id)]))
		line += " items=%d damage=%.2f interval=%.3f ink=%d" % [siege.bag.owned().size(), weapon.damage, pilot.fire_interval, current_scene.tally._sum]
		if early:
			line += " calls=%d saved=%.1fs" % [calls, run.skipped]
		if breaks > 1 and siege.bag.owned().is_empty():
			problems.append("nothing was bought")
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
	if won and absf(end_at - duration) > 1.0 and not siege: # The final boss may fall earlier.
		problems.append("win at %.1fs in a %ds round" % [end_at, duration])
	if peak > 135: # The cap of the waves and a few special units.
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
	var gift: bool = siege != null and current_scene.siege.step == 3 # With every stroke the next game begins with a choice.
	if paused and not gift:
		problems.append("still paused after retry")
	if chassis != "" and current_scene.get("selected") != chassis:
		problems.append("retry lost the chassis")
	if get_nodes_in_group("mobs").size() > 16:
		problems.append("enemies left over after retry")
	for line in problems:
		printerr("FAIL ", line)
	print("PASS" if problems.is_empty() else "FAILED")
	quit(0 if problems.is_empty() else 1)
	return false
