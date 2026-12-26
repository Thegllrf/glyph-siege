extends Node
## Chooses what the music does. It reads the game once in a frame and changes nothing there, so no other file has to call it.
## For the trial of three pieces (branch try/score) N steps through them.

const Old := preload("res://audio/music.gd")
const Deck := preload("res://audio/score/deck.gd")
const Pieces := preload("res://audio/score/pieces.gd")
const Options := preload("res://setup/options.gd")
const LATE := 0.5 # From this share of a round on the storm begins,
const MANY := 50 # or with this many enemies. It stays until the round is over.
const LOOK := 0.25 # Seconds between two counts.
const LOW := -7.0 # dB under the pause menu and the shop during a fight.
## Events that the music makes room for: dB, seconds.
const BIG := {"edict_strike": [6.0, 1.2], "giant_strike": [4.0, 0.7], "giant_fall": [7.0, 2.0], "core_low": [6.0, 1.5], "core_lost": [8.0, 2.0], "mortar": [3.0, 0.5],
	"gun_whistle": [6.0, 0.8]} # The warning before an enemy shell comes down.

var shelf := {} # id -> piece with its streams, once it has been loaded.

var old := Old.new()
var deck: Deck
var muted := false:
	set(value):
		muted = value
		old.muted = value
		if is_instance_valid(deck):
			deck.muted = value
var silent := old.silent
var state := "title"
var _wish := -1
var _id := "-" # The piece that plays or is being loaded.
var _loading := false
var _asked := {} # id -> piece, for what the loader has not brought yet.
var _siege: Node
var _storm := 0 # The round in which the storm began.
var _look := 0.0
var _sign: Label
var _fade: Tween


## Before the game quits. Twice, because the first pass of the mixer may have been under way when the players stopped.
static func settle() -> void:
	Old.settle()
	Old.settle()


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(old)


## What main.gd says is only for the music before the trial.
func music(intensity: int) -> void:
	_wish = intensity
	old.music(intensity if _id == "" else -1)


func _process(delta: float) -> void:
	var app := get_tree().current_scene
	if app and "siege" in app and "mode" in app:
		_read(app, delta)
	if silent:
		return
	var piece: Dictionary = Pieces.LIST[clampi(Options.values.piece, 0, Pieces.LIST.size() - 1)]
	if piece.id != _id:
		_choose(piece)
	for id: String in _asked.keys():
		_shelve(id, false)
	if _loading and shelf.has(_id):
		_start()
	if is_instance_valid(deck):
		deck.go(state)
		deck.held = LOW if get_tree().paused and state in ["battle", "storm", "boss"] else 0.0


func _choose(piece: Dictionary) -> void:
	_id = piece.id
	_loading = _id != ""
	music(_wish)
	if is_instance_valid(deck):
		deck.leave(0.35)
	deck = null
	if _loading and not shelf.has(_id) and not _asked.has(_id):
		_asked[_id] = piece
		for part: String in Pieces.LOOPS + Pieces.TAKES:
			ResourceLoader.load_threaded_request(Pieces.path(_id, part))
	_tune()


## Takes a piece from the loader when all of it is there, or waits for it. Also one that was passed over in the meantime.
func _shelve(id: String, wait: bool) -> void:
	var parts := Pieces.LOOPS + Pieces.TAKES
	for part: String in parts:
		if not wait and ResourceLoader.load_threaded_get_status(Pieces.path(id, part)) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
	var streams := {}
	for part: String in parts:
		streams[part] = ResourceLoader.load_threaded_get(Pieces.path(id, part))
	shelf[id] = Pieces.ready(_asked[id], streams)
	_asked.erase(id)


func _start() -> void:
	_loading = false
	deck = Deck.new()
	deck.muted = muted
	add_child(deck)
	deck.begin(shelf[_id], state)


func _exit_tree() -> void:
	for id: String in _asked.keys():
		_shelve(id, true)


## The music gives way while the sounds are loud (not the old one, which stays as it was), and a limiter
## is there in case the sum ever gets too high. It had nothing to do so far: the highest peak was -2.8 dB, in round 10.
func _tune() -> void:
	var bus := AudioServer.get_bus_index("Music")
	if bus < 0 or AudioServer.get_bus_index("Sound") < 0:
		return
	if AudioServer.get_bus_effect_count(bus) == 0:
		var duck := AudioEffectCompressor.new()
		duck.sidechain = &"Sound"
		duck.threshold = -20.0
		duck.ratio = 2.0
		duck.attack_us = 5000.0
		duck.release_ms = 220.0
		AudioServer.add_bus_effect(bus, duck)
	if AudioServer.get_bus_effect_count(0) == 0:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, limiter)
	AudioServer.set_bus_effect_enabled(bus, 0, _id != "")


func _read(app: Node, delta: float) -> void:
	var mode: int = app.mode
	var modes: Dictionary = app.Mode
	if mode == modes.TITLE:
		state = "title"
	elif mode == modes.PREP:
		state = "calm"
	elif mode == modes.RESULT:
		state = "win" if app.run.won else "defeat"
	elif mode == modes.RUNNING:
		_look -= delta
		if _look <= 0.0 or state in ["title", "calm", "win", "defeat"]:
			_look = LOOK
			state = _fight(app)
	if is_instance_valid(app.siege) and app.siege != _siege:
		_siege = app.siege
		_siege.cue.connect(_loud)


func _fight(app: Node) -> String:
	var run: Node = app.run
	var number: int = run.held + 1
	if app.siege and is_instance_valid(app.siege.giant) and app.siege.giant.alive:
		return "boss"
	var seconds: float = run.Schedule.seconds(number) if app.siege else run.duration
	var left: float = (run.Schedule.ends(number) if app.siege else run.duration) - run.elapsed
	if _storm != number and (left <= seconds * (1.0 - LATE) or get_tree().get_node_count_in_group("mobs") >= MANY):
		_storm = number
	return "storm" if _storm == number else "battle"


func _loud(id: String) -> void:
	if BIG.has(id) and is_instance_valid(deck):
		deck.sink(BIG[id][0], BIG[id][1])


## Only in the trial.
func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_N:
		Options.values.piece = posmod(Options.values.piece + 1, Pieces.LIST.size())
		Options.save()
		show_name()
		get_viewport().set_input_as_handled()


func show_name() -> void:
	if not _sign:
		var layer := CanvasLayer.new()
		layer.layer = 90
		add_child(layer)
		_sign = Label.new()
		_sign.add_theme_font_size_override("font_size", 30)
		_sign.add_theme_color_override("font_color", Color("e3bf7c"))
		_sign.add_theme_color_override("font_outline_color", Color("0d1718"))
		_sign.add_theme_constant_override("outline_size", 10)
		layer.add_child(_sign)
	_sign.text = "音乐  ·  " + Pieces.LIST[Options.values.piece].name
	_sign.position = Vector2(960, 112 if state == "title" else 24) # Off the mech tiles and the keys: beside the clock, or under the strip of the title page.
	_sign.modulate.a = 1.0
	if _fade:
		_fade.kill()
	_fade = _sign.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale()
	_fade.tween_interval(1.6)
	_fade.tween_property(_sign, "modulate:a", 0.0, 0.5)
