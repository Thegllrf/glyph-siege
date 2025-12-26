extends "res://checks/play_round.gd"
## 1920 x 1080 pictures of real play for the store page. The bot of checks/play_round.gd steers and shops with the same
## keys as a player: no added health, no skipped rounds, nothing placed by hand. Its walking is the only thing that is not
## a person. Needs a window. From the root of the repository:
##   $GODOT --path game --resolution 1920x1080 --fixed-fps 60 --disable-vsync -s "$PWD/store/shots.gd" -- --out=<folder> --run=clouds
## --run=clouds|late|rare|snow|foundry, --only=title,early takes some of its scenes, --burst=3 takes three pictures of each to choose
## from (0.6 s apart), --seed=N and --chassis=馬 play another game.
## The window has to stay in sight: macOS does not draw a hidden one, and the script then waits.
## If the mech falls before the last scene, the script says so and ends with an error: take another seed. With --headless
## in front of -s nothing is drawn or saved, which finds a good seed in a minute or two.

## name: [round, seconds into it, view, enemies]. From that second on the picture waits until so many enemies are close and
## inside the frame. "guest" waits for 死 or 將, a name for that rare enemy. Round 0 is the title, "shop" the break after that round.
const RUNS := {
	"clouds": {"tier": 0, "chassis": "車", "seed": 1, "scenes": {
		"title": [0, 0, "", 0],
		"early": [1, 8, "high", 6],
		"giant": [5, 14, "low", "guest"],
	}},
	"late": {"tier": 0, "chassis": "象", "seed": 2, "scenes": { # The bot gets this far with 象.
		"shop": [6, 0, "shop", 0],
		"crowd": [8, 12, "low", 16],
		"grown": [9, 15, "low", 6],
		"general": [10, 12, "low", "guest"],
	}},
	"rare": {"tier": 0, "chassis": "象", "seed": 2, "scenes": { # One comes in the middle of rounds 3, 6 and 8, in an order that the dice decide.
		"granny": [0, 0, "low", "奶奶"],
		"radiance": [0, 0, "low", "熙"],
		"rain": [0, 0, "low", "雨"],
	}},
	"snow": {"tier": 1, "chassis": "馬", "seed": 1, "scenes": {
		"snow_low": [3, 10, "low", 8],
		"snow_crowd": [6, 12, "high", 20],
		"snow_raid": [7, 12, "low", 12],
	}},
	"foundry": {"tier": 2, "chassis": "炮", "seed": 1, "scenes": {
		"foundry_low": [3, 10, "low", 8],
		"foundry_crowd": [4, 12, "high", 18],
		"foundry_giant": [5, 16, "low", "guest"],
	}},
}
const WARM := 240 # Frames that are drawn before a picture, so that smoke and sparks are there.
const GAP := 36

var out := ""
var burst := 1
var scenes := {}
var taken := 0
var missed := 0
var due := 0 # Frames until the next picture.
var left := 0 # Pictures still to take of this scene.
var label := ""
var held := -1
var ticks := 0 # Of this round.
const SINGLE := ["title", "shop"] # Scenes in which nothing moves.
var opened := 0 # Frames for which the shop has been waiting for its picture.
var seen := 0 # Frames for which the rare enemy has been in the picture.
var most := 0 # Enemies in the frame so far.
var title_wait := 150
var number := 3 # Of the dice.
var blind := DisplayServer.get_name() == "headless"


func _initialize() -> void:
	var name := "clouds"
	var only := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		match arg.get_slice("=", 0):
			"--out": out = arg.get_slice("=", 1)
			"--run": name = arg.get_slice("=", 1)
			"--burst": burst = int(arg.get_slice("=", 1))
			"--only": only = arg.get_slice("=", 1).split(",")
	var plan: Dictionary = RUNS[name]
	number = plan.seed
	super()
	if chance.seed != number and "--seed=" in " ".join(OS.get_cmdline_user_args()):
		number = int(chance.seed)
	chance.seed = number
	seed(number)
	bot = "guard"
	duration = 480
	tier = plan.tier
	if chassis == "":
		chassis = plan.chassis
	scenes = plan.scenes.duplicate()
	if only:
		for key: String in plan.scenes:
			if key not in only:
				scenes.erase(key)
	load("res://setup/options.gd").tier = tier
	# The letters and lines are drawn at the size of the window, not enlarged from 1600 x 900.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS


func _process(delta: float) -> bool:
	var app := current_scene
	if app and app.get("mode") == 2: # Paused, because the window lost the focus.
		app._action("resume")
	if app and app.get("sfx"):
		app.sfx.muted = true
	if scenes.is_empty() and left == 0:
		print("FAILED" if missed else "PASS", "  ", taken, " pictures")
		quit(int(missed > 0))
		return false
	if left > 0:
		due -= 1
		if due == 0:
			_take()
	if left == 0 and scenes.has("title"):
		if app and app.is_node_ready():
			title_wait -= 1
			if title_wait == 0:
				_shoot("title", 1)
		return false
	if label == "title" and left > 0:
		return false
	if app and app.is_node_ready() and not started:
		seed(number) # The same game with and without the title before it.
	super(delta)
	if results:
		printerr("FAIL the game ended in round %d, still missing: %s" % [run.held + 1, ", ".join(scenes.keys())])
		quit(1)
	elif siege and left == 0:
		_watch()
	return false


## The bot does not touch the shop before the picture is taken.
func shop() -> void:
	if label == "shop" and left > 0 or scenes.has("shop") and siege.step == 2 and run.held == scenes.shop[0]:
		return
	super()


func _watch() -> void:
	if held != run.held:
		for key: String in scenes.keys(): # Its round is over.
			if scenes[key][2] != "shop" and held >= 0 and scenes[key][0] == held + 1:
				printerr("MISS %s, at most %d enemies in the frame" % [key, most])
				scenes.erase(key)
				missed += 1
		held = run.held
		ticks = 0
		most = 0
	if siege.step == 0:
		ticks += 1
	var wanted := false
	for key: String in scenes:
		var plan: Array = scenes[key]
		if plan[2] == "shop":
			if siege.step == 2 and held == plan[0]:
				wanted = true
				RenderingServer.render_loop_enabled = true
				opened += 1
				if opened > 100: # The cards have been dealt.
					_shoot(key, 1)
					return
			continue
		if siege.step != 0 or plan[0] not in [0, held + 1]:
			continue
		if plan[3] is String and plan[3] != "guest":
			var unit: Node3D = current_scene.waves.rare
			if not is_instance_valid(unit) or unit.glyph != plan[3]:
				continue
			wanted = true
			if pilot.wide:
				pilot.switch_view()
			seen = seen + 1 if _framed(unit, 8.0) and unit.global_position.distance_to(pilot.global_position) > 3.5 else 0
			if seen > 45:
				seen = 0
				_shoot(key, 1)
				return
			continue
		if ticks < plan[1] * 60 - WARM:
			continue
		wanted = true
		if pilot.wide != (plan[2] == "high"):
			pilot.switch_view()
		if ticks < plan[1] * 60:
			continue
		if is_instance_valid(siege.giant) if plan[3] is String else _in_frame() >= plan[3]:
			_shoot(key, 1)
			return
	RenderingServer.render_loop_enabled = wanted or blind


## Enemies that are close to the mech and not at the edge of the picture.
func _in_frame() -> int:
	var count := 0
	for mob: Node3D in get_nodes_in_group("mobs"):
		count += int(_framed(mob, 14.0 if pilot.wide else 9.0))
	most = maxi(most, count)
	return count


func _framed(body: Node3D, reach: float) -> bool:
	var camera := root.get_camera_3d()
	var inner := Rect2(Vector2(1600, 900) * 0.06, Vector2(1600, 900) * 0.88)
	var at := body.global_position + Vector3.UP
	return at.distance_to(pilot.global_position) < reach and not camera.is_position_behind(at) and inner.has_point(camera.unproject_position(at))


func _shoot(key: String, wait: int) -> void:
	RenderingServer.render_loop_enabled = true
	scenes.erase(key)
	label = key
	left = 1 if key in SINGLE else burst
	due = maxi(1, wait)


func _take() -> void:
	var name := label if burst == 1 or label in SINGLE else "%s_%d" % [label, burst - left + 1]
	due = -1 # Nothing more until this one is saved: a hidden window is not drawn, and the wait may be long.
	taken += 1
	if blind:
		due = GAP
		left -= 1
		print(name, " round %d, %d enemies in the frame" % [held + 1, _in_frame() if pilot else 0])
		return
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.save_png(out.path_join(name + ".png"))
	due = GAP
	left -= 1 # Only now may the game go on, or the title would be gone from the picture.
	print(name, " ", picture.get_size(), "" if label == "title" else " round %d, kills %d" % [held + 1, kills])
