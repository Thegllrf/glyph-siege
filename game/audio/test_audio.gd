extends SceneTree
## godot --headless --fixed-fps 60 --path game --script res://audio/test_audio.gd

const Synth := preload("res://audio/synth.gd")
const Sfx := preload("res://core/sfx.gd")
## What the scenes ask for by name.
const NEEDED := [
	"slash", "thrust", "pierce", "cannon", "stamp", "swap", "hit", "start", "evolve", "end", "coin", "shatter",
	"core_hit", "core_low", "core_lost", "level_up", "round_start", "round_won", "edict_charge", "edict_strike", "mortar",
	"giant_step", "giant_strike", "giant_fall", "wing_shot", "bow_draw", "bow_shot", "gun_shot", "gun_whistle", "gun_impact",
	"ram_charge", "ram_clang", "boom", "spark", "rain", "jump", "shell",
	"arm_thunder", "arm_moon", "arm_arrow", # The second weapons.
]
const HEARD := ["iron", "burst", "token", "stamp_hard", "guard", "buy", "refuse"] # Added by audio/ears.gd.
const OFTEN := ["slash", "thrust", "pierce", "cannon", "burst", "stamp", "shatter", "iron", "wing_shot", "token"]

var checks := 0
var failures := 0


class Weapon extends Node:
	signal impact(point: Vector3, piercing: bool)
	signal exploded(radius: float)
	signal discharged(strong: bool)


class Run extends Node:
	signal hurt_feedback(blocked: bool)
	var chassis := "炮"


class Forge extends Node:
	signal gathered(amount: int)


class Siege extends Node:
	signal cue(id: String)


class App extends Node:
	var weapon: Node
	var run: Node
	var forge: Node
	var siege: Node
	var menu: Node


func _initialize() -> void:
	call_deferred("_test")


func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)


func _test() -> void:
	# 0. Both buses are there when the game starts. In the browser one that is added later silences everything.
	for bus in ["Music", "Sound"]:
		_check(AudioServer.get_bus_index(bus) > 0 and AudioServer.get_bus_send(AudioServer.get_bus_index(bus)) == &"Master", "default_bus_layout.tres: " + bus)

	# 1. The bank
	var ids := Synth.cue_ids()
	for id: String in NEEDED + HEARD:
		_check(id in ids, "sound exists: " + id)
	_check(ids.size() == NEEDED.size() + HEARD.size(), "no sound that nobody asks for")
	seed(123456)
	var expected := randf()
	seed(123456)
	var bank := Synth.build_bank()
	_check(randf() == expected, "loading leaves the dice of the game alone")
	var bytes := 0
	for id in ids:
		var takes: Array[AudioStream] = bank[id][0]
		_check(bank[id][1] <= 0.0 and bank[id][1] >= -36.0, "volume in range: " + id)
		_check(takes.size() >= (4 if id in OFTEN and id != "pierce" else 1), "enough takes: " + id)
		for take: AudioStreamOggVorbis in takes:
			_check(take and not take.loop and take.get_length() > 0.1 and take.get_length() < 3.6, "a short sound that ends: " + id)
			bytes += FileAccess.get_file_as_bytes(take.resource_path).size() if OS.has_feature("editor") else 0
	_check(bytes < 4_000_000, "%.1f MB of sounds" % (bytes / 1e6))
	if OS.has_feature("editor"):
		_check(DirAccess.get_files_at("res://audio/effects").has("table.gd"), "the table lies next to the sounds")

	# 2. Combo pitch
	_check(is_equal_approx(Sfx.combo_pitch(-4), 1.0) and is_equal_approx(Sfx.combo_pitch(0), 1.0), "no streak stays 1.0")
	_check(Sfx.combo_pitch(1) > 1.0 and Sfx.combo_pitch(5) > Sfx.combo_pitch(1), "a streak lifts the pitch")
	_check(is_equal_approx(Sfx.combo_pitch(12), Sfx.combo_pitch(500)) and Sfx.combo_pitch(999) <= Sfx.MAX_PITCH, "and ends somewhere")

	# 3. The player without audio output
	var app := App.new()
	var sfx := Sfx.new()
	_check(sfx.has_cue("shell") and not sfx.has_cue("nonexistent"), "has_cue before ready")
	app.add_child(sfx)
	root.add_child(app)
	sfx.set_process(false)
	_check(sfx.process_mode == Node.PROCESS_MODE_ALWAYS and sfx.clips.size() == ids.size(), "ready with all sounds")
	if DisplayServer.get_name() == "headless" and AudioServer.get_driver_name() == "Dummy":
		_check(sfx.voices.is_empty(), "no voices without audio output")
		sfx.cue("shell")
		sfx.cue_combo("nonexistent", 4)
		sfx.instead("shell", "coin")
		sfx._add_voices()

	# 4. Voices
	var count: int = Sfx.VOICE_COUNT
	_check(sfx.voices.size() == count + Sfx.CROWD_VOICES, "voices for events and for the crowd")
	sfx.cue("nonexistent")
	_check(sfx.index == 0, "an unknown sound takes no voice")
	sfx.cue("shell", 0.1)
	_check(sfx.index == 1 and sfx.voices[0].stream in sfx.clips["shell"][0], "an event takes the next voice")
	_check(is_equal_approx(sfx.voices[0].pitch_scale, Sfx.MIN_PITCH) and is_equal_approx(sfx.voices[0].volume_db, sfx.clips["shell"][1]), "pitch bounded, volume of the bank")
	sfx.cue("shell")
	_check(sfx.index == 1, "twice in one frame is once")
	sfx.cue("coin", 5.0)
	_check(is_equal_approx(sfx.voices[1].pitch_scale, Sfx.MAX_PITCH), "high pitch bounded")
	sfx.cue_combo("evolve", 6)
	_check(absf(sfx.voices[2].pitch_scale / Sfx.combo_pitch(6) - 1.0) <= Sfx.DRIFT + 0.001, "streak within the drift")
	sfx.cue("shatter")
	_check(sfx.index == 3 and sfx.voices[count].stream in sfx.clips["shatter"][0], "the crowd has voices of its own")
	var last: AudioStream
	var same := 0
	var takes := {}
	for i in 60:
		sfx._process(0.5)
		var voice: AudioStreamPlayer = sfx.voices[sfx.index]
		sfx.cue("slash")
		same += int(voice.stream == last)
		last = voice.stream
		takes[last] = true
	_check(same == 0 and takes.size() == sfx.clips["slash"][0].size(), "all takes are used, never one twice in a row")

	# 5. A crowd is thinned out and gets softer
	for id: String in Sfx.CROWD:
		_check(sfx.has_cue(id) and not Sfx.WARNINGS.has(id), "crowd sound exists: " + id)
	sfx._process(5.0)
	var loud: float = sfx.clips["shatter"][1]
	var played: Array[float] = []
	for frame in 120:
		sfx._process(1.0 / 60.0)
		var before: int = sfx._crowd
		for i in 5:
			sfx.cue("shatter")
		if sfx._crowd != before:
			played.append(sfx.voices[count + before].volume_db)
	_check(played.size() >= 20 and played.size() <= 25, "600 breaking enemies in 2 s give %d sounds" % played.size())
	_check(is_equal_approx(played[0], loud) and played[-1] < loud - 7.0, "a crowd is softer: %.1f to %.1f dB" % [played[0], played[-1]])
	sfx._process(2.0)
	sfx.cue("shatter")
	_check(is_equal_approx(sfx._newest.volume_db, loud), "full volume again after a rest")

	sfx._process(5.0)
	var sounding := []
	for id: String in Sfx.STRIKES:
		var at: int = sfx._newest.get_instance_id()
		var times: int = sfx._strikes.size()
		sfx.cue(id)
		if sfx._strikes.size() != times or sfx._newest.get_instance_id() != at:
			sounding.append(sfx.clips[id][1] - sfx._newest.volume_db)
	_check(sounding.size() == Sfx.MOST, "%d of %d blows at once sound" % [sounding.size(), Sfx.STRIKES.size()])
	_check(is_equal_approx(sounding[Sfx.FREE - 1], 0.0) and is_equal_approx(sounding[-1], Sfx.LESS * (Sfx.MOST - Sfx.FREE)), "the later ones are softer: " + str(sounding))
	sfx._process(Sfx.TOGETHER * 1.5)
	sfx.cue("cannon")
	_check(is_equal_approx(sfx._newest.volume_db, sfx.clips["cannon"][1]), "the next blow has its full volume")

	# 6. A warning is on top
	for id: String in Sfx.WARNINGS:
		_check(sfx.has_cue(id), "warning exists: " + id)
	sfx._process(5.0)
	sfx.cue("ram_charge")
	var warning: AudioStreamPlayer = sfx._newest
	for i in 6:
		sfx._process(1.0 / 60.0)
	sfx.cue("slash")
	_check(is_equal_approx(sfx._newest.volume_db, sfx.clips["slash"][1] - Sfx.WARNINGS.ram_charge[1]), "the rest gives way")
	_check(is_equal_approx(sfx._volume(warning), sfx.clips["ram_charge"][1]), "the warning does not")
	sfx.cue("ram_charge")
	_check(sfx._parts[sfx._newest][0] == "slash", "the same warning does not pile up")
	sfx.cue("hit")
	for i in 3:
		sfx._process(1.0 / 60.0)
	_check(is_equal_approx(sfx._dip, Sfx.WARNINGS.hit[1]), "further for the own hull, within 0.05 s")
	for i in 32:
		sfx._process(1.0 / 60.0)
	_check(is_equal_approx(sfx._dip, Sfx.WARNINGS.ram_charge[1]), "and back to what the other warning asks for")
	for i in 90:
		sfx._process(1.0 / 60.0)
	_check(sfx._dip == 0.0, "and the rest comes back")

	# 7. What the listener adds
	app.weapon = Weapon.new()
	app.run = Run.new()
	app.forge = Forge.new()
	app.siege = Siege.new()
	app.menu = Node.new()
	var button := Button.new()
	app.menu.add_child(button)
	for part in [app.weapon, app.run, app.forge, app.siege, app.menu]:
		app.add_child(part)
	app.siege.cue.connect(sfx.cue)
	var ears: Node = sfx.get_children().filter(func(node: Node) -> bool: return node.has_method("_hear_weapon"))[0]
	ears.set_process(false)
	ears._process(0.0)
	ears._process(0.0)
	var now := func() -> String:
		var id: String = sfx._parts[sfx._newest][0] if sfx._heard[sfx._parts[sfx._newest][0]][0] == sfx._time else ""
		sfx._process(5.0)
		return id
	now.call()
	app.weapon.impact.emit(Vector3.ZERO, false)
	_check(now.call() == "iron", "a hit on iron")
	app.weapon.exploded.emit(2.0)
	_check(now.call() == "burst", "a shell bursts")
	app.run.chassis = "象"
	app.weapon.exploded.emit(2.0)
	_check(now.call() == "", "the ring of 象 is no shell")
	sfx.cue("stamp")
	app.weapon.discharged.emit(false)
	_check(now.call() == "stamp", "a stamp")
	sfx.cue("stamp")
	app.weapon.discharged.emit(true)
	_check(now.call() == "stamp_hard", "the third stamp")
	sfx.cue("start")
	app.run.hurt_feedback.emit(true)
	_check(now.call() == "guard", "a shield")
	sfx.cue("hit")
	app.run.hurt_feedback.emit(false)
	_check(now.call() == "hit", "the hull")
	app.forge.gathered.emit(1)
	_check(now.call() == "token", "a token")
	button.pressed.emit()
	_check(now.call() == "start", "a button")
	app.siege.cue.emit("evolve")
	_check(now.call() == "evolve", "no shop in the battle")
	paused = true
	for pair in [["evolve", "buy"], ["hit", "refuse"], ["coin", "coin"]]:
		app.siege.cue.emit(pair[0])
		_check(now.call() == pair[1], "shop: " + pair[1])
	paused = false

	# 8. Mute
	sfx.muted = true
	_check(sfx.voices.all(func(voice: AudioStreamPlayer) -> bool: return voice.stream == null), "mute clears every voice")
	sfx.cue("coin")
	_check(sfx.voices.all(func(voice: AudioStreamPlayer) -> bool: return voice.stream == null), "and lets nothing start")
	sfx.muted = false
	sfx._process(1.0)
	sfx.cue("coin")
	_check(now.call() == "coin", "sound again")

	app.queue_free()
	await process_frame
	_check(not is_instance_valid(sfx), "freed cleanly")
	print("AUDIO ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
