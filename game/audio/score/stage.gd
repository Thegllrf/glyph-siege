extends Node
## Chooses what the music does. It reads the game once in a frame and changes nothing there, so no other file has to call it.
##
## A 战鼓国乐 plays on the title and ends a victory, B 赛博国风 in the rounds and between them, C 重装机甲 while 死 or 將 is there.
## Where one piece follows another, the old one is left on its beat, a take covers the seam, and the new one begins with its
## first bar. There is one stage for the whole program: the music goes on while the scene loads anew.

const Deck := preload("res://audio/score/deck.gd")
const Tiers := preload("res://round/tiers.gd")
const Pieces := preload("res://audio/score/pieces.gd")
const PIECE := {"title": "a", "win": "a", "fight": "b", "boss": "c", "defeat": "c", "rest": ""} # rest: 將 has fallen, the victory comes in a moment.
const TITLE := ["calm", "theme", "bright", "theme"] # One turn each, so that the theme grows out of its calm form and goes back.
const GENERAL := ["hymn", "storm"] # 將. In its last rage only the hymn.
const LATE := 0.5 # From this share of a round on the storm begins,
const MANY := 50 # or with this many enemies. It stays until the round is over.
const LOOK := 0.25 # Seconds between two counts.
const RUSH := 1.6 # Seconds from the start of an entrance until its stroke, which falls together with the landing.
const FELL := 1.5 # Seconds that the last chord has for itself when a boss has fallen,
const LEFT := 1.6 # and the last stroke when it has gone.
const LOW := -6.0 # dB in the pause menu, and there it sounds as from behind a door:
const DOOR := 750.0 # Hz.
const OPEN := 20500.0
const SLOPE := 40.0 # dB in a second, for everything that sinks and rises again.
## Events that the music makes room for: dB, seconds.
const BIG := {"edict_strike": [6.0, 1.2], "giant_strike": [4.0, 0.7], "core_low": [6.0, 1.5], "core_lost": [8.0, 2.0], "mortar": [3.0, 0.5],
	"gun_whistle": [6.0, 0.8]} # The warning before an enemy shell comes down.

static var _one: Node

var part := "title" # What the game asks for, a key of PIECE,
var state := "calm" # and the loop of that piece. Empty: none.
var deck: Deck
var muted := false:
	set(value):
		muted = value
		for child in get_children():
			child.muted = value
## Accelerated headless runs have no audio output: nothing is loaded or played there.
var silent := DisplayServer.get_name() == "headless" and AudioServer.get_driver_name() == "Dummy"
var shelf := {} # id -> piece with its streams.

var _playing := "" # The part that the deck plays.
var _bridge := {} # to: a part, at: when the next deck begins, by the time of this one, take, late
var _entrance := "" # The take of the boss that comes.
var _due := INF # Seconds until it lands.
var _fell := false # Whether the last boss was beaten.
var _app: Node
var _siege: Node
var _paused := false
var _storm := 0 # The round in which the storm began.
var _look := 0.0
var _since := 0 # The turn in which the title began.
var _door := AudioEffectLowPassFilter.new()
var _level := AudioEffectAmplify.new()
var _duck := AudioEffectCompressor.new()
var _dip := 0.0
var _dip_until := 0.0


static func shared() -> Node:
	if not is_instance_valid(_one):
		_one = new()
	return _one


## The mixer drops a stopped sound on its next pass. Leaving before that leaks it when the game quits.
## Twice, because the first pass may have been under way when the players stopped.
static func settle() -> void:
	for i in 2:
		var since := AudioServer.get_time_since_last_mix()
		var limit := Time.get_ticks_msec() + 200
		while Time.get_ticks_msec() < limit:
			var passed := AudioServer.get_time_since_last_mix()
			OS.delay_msec(2)
			if passed < since:
				break
			since = passed


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	if silent:
		return
	# At once and not with load_threaded_request(): all of it takes 10 ms, and that one leaks now and then.
	for id: String in Pieces.LIST:
		var streams := {}
		for file: String in Pieces.parts(id):
			streams[file] = load(Pieces.path(id, file))
		shelf[id] = Pieces.ready(id, streams)
	var bus := AudioServer.get_bus_index("Music")
	if bus < 0:
		return
	_door.cutoff_hz = OPEN
	AudioServer.add_bus_effect(bus, _door)
	AudioServer.add_bus_effect(bus, _level)
	if AudioServer.get_bus_index("Sound") >= 0:
		# The music gives way while the sounds are loud, and a limiter is there in case the sum ever gets too high.
		_duck.sidechain = &"Sound"
		_duck.threshold = -20.0
		_duck.ratio = 2.0
		_duck.attack_us = 5000.0
		_duck.release_ms = 220.0
		AudioServer.add_bus_effect(bus, _duck)
	if AudioServer.get_bus_effect_count(0) == 0:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, limiter)


func _exit_tree() -> void:
	if get_child_count():
		for child in get_children():
			child.free()
		settle()
	var bus := AudioServer.get_bus_index("Music")
	for i in range(AudioServer.get_bus_effect_count(bus) - 1 if bus >= 0 else -1, -1, -1):
		if AudioServer.get_bus_effect(bus, i) in [_door, _level, _duck]:
			AudioServer.remove_bus_effect(bus, i)


func _process(delta: float) -> void:
	var app := get_tree().current_scene
	if app and "siege" in app and "mode" in app:
		_read(app, delta)
	if silent:
		return
	_soften(minf(delta, 0.05))
	if not muted:
		_lead()


func _read(app: Node, delta: float) -> void:
	if app != _app: # A new game.
		_app = app
		_storm = 0
		_look = 0.0
	if is_instance_valid(app.siege) and app.siege != _siege:
		_siege = app.siege
		_siege.cue.connect(_loud)
	var modes: Dictionary = app.Mode
	_paused = app.mode in [modes.PAUSED, modes.WORKSHOP]
	match app.mode:
		modes.TITLE:
			part = "title"
			state = "calm"
			if _playing == "title" and is_instance_valid(deck) and deck.beats():
				state = TITLE[maxi(0, deck.turn() - _since) % TITLE.size()]
		modes.PREP:
			_leave_boss()
			part = "fight"
			state = "calm"
		modes.RESULT:
			part = "win" if app.run.won else "defeat"
			state = "calm" if app.run.won else ""
		modes.RUNNING:
			_look -= delta
			_fight(app)


func _fight(app: Node) -> void:
	var run: Node = app.run
	var number: int = run.held + 1
	if app.siege:
		var giant: Node = app.siege.giant if is_instance_valid(app.siege.giant) and app.siege.giant.alive else null
		var glyph := _glyph_of(giant) if giant else Tiers.lord(number)
		var general := glyph != "死"
		var landing: float = app.arrival.FLIGHT.get(glyph, 0.0) + app.arrival.LANDING[glyph] if app.arrival else 0.3
		_due = app.siege._guest_at + landing - run.elapsed
		if giant or _due <= RUSH:
			if part != "boss":
				if giant: # Nobody knew that it would come, or it is 龍, which flies for longer than RUSH.
					_due = landing
				_fell = false
				_entrance = "general" if general else "rise"
			part = "boss"
			state = "hymn" if general else "walk"
			if giant and general and giant.stage < 2 and _playing == "boss" and is_instance_valid(deck):
				state = GENERAL[deck.turn() % GENERAL.size()]
			elif giant and not general and giant.hp * 2 <= giant.max_hp:
				state = "storm"
			return
		_leave_boss()
		if run.settled:
			part = "rest"
			state = ""
			return
	part = "fight"
	if app.siege and _due < INF:
		state = "calm" # It holds its breath until the boss is there.
		return
	if _look <= 0.0 or state not in ["battle", "storm"]:
		_look = LOOK
		var seconds: float = run.Schedule.seconds(number) if app.siege else run.duration
		var left: float = (run.Schedule.ends(number) if app.siege else run.duration) - run.elapsed
		if _storm != number and (left <= seconds * (1.0 - LATE) or get_tree().get_node_count_in_group("mobs") >= MANY):
			_storm = number
		state = "storm" if _storm == number else "battle"


## Like finale/arrival.gd.
func _glyph_of(giant: Node) -> String:
	return giant.GLYPH if &"GLYPH" in giant else "將" if giant.has_signal(&"summon") else "死"


func _leave_boss() -> void:
	if part == "boss" and is_instance_valid(_siege):
		_fell = is_instance_valid(_siege.giant) and _siege.giant.hp <= 0


## Brings the music to what the game asks for.
func _lead() -> void:
	if part == "title" and _playing == "win":
		_playing = "title" # The same piece goes on.
		_since = deck.turn()
	if _bridge and _bridge.to != part:
		_bridge = {}
		if not (is_instance_valid(deck) and deck.reopen()):
			_let_go()
	if _bridge.is_empty():
		if part == _playing:
			if is_instance_valid(deck):
				deck.go(state, part == "title" or _entrance == "general")
			return
		_plan()
	if part == "rest" and not is_instance_valid(deck):
		return
	if not is_instance_valid(deck) or deck.now() >= _bridge.at:
		_begin()


## How the piece that plays ends, and when the next one begins.
func _plan() -> void:
	if is_instance_valid(deck) and not deck.beats():
		deck.leave(0.4)
		deck = null
	_bridge = {"to": part, "at": 0.0, "take": "", "late": 0.0}
	var old := deck if is_instance_valid(deck) else null
	var beat: float = old._piece.beat if old else 0.0
	if _playing == "boss" and (_fell or part not in ["fight", "title"]):
		beat *= 0.5 # The beats of C are long.
	var line := old.next(beat) if old else 0.0
	_bridge.at = line
	match part:
		"title":
			if old:
				old.close(line, _last_word("fall" if _playing == "fight" else "away"))
				_bridge.at = line + 0.9
		"fight":
			if _playing == "boss" and old:
				old.close(line, _last_word("down" if _fell else "away"))
				_bridge.at = line + (FELL if _fell else LEFT)
				_bridge.take = "b/rise" if _fell else ""
			elif state == "calm":
				_bridge.take = "b/fall"
				if old:
					old.close(line)
			else:
				_bridge.take = "a/start"
				if old:
					old.close(line + shelf.a.takes.start.lead)
		"boss":
			_bridge.take = "c/" + _entrance
			_bridge.late = clampf(RUSH - _due, 0.0, RUSH - 0.25)
			if old:
				_bridge.at = old.now() + maxf(0.0, _due - RUSH)
				old.close(line, _last_word("fall"))
		"rest":
			if old:
				old.close(line, _last_word("down"))
			_bridge.at = INF
		"win", "defeat":
			_bridge.take = "a/win" if part == "win" else "c/defeat"
			if old:
				old.close(line)


func _last_word(take: String) -> Dictionary:
	return deck._piece.takes.get(take, {})


func _begin() -> void:
	var take: String = _bridge.take
	if take == "b/rise" and state == "calm": # The round has ended in the meantime.
		take = ""
	var late: float = _bridge.late
	if is_instance_valid(deck):
		late += maxf(0.0, deck.now() - _bridge.at)
	var fresh := not is_instance_valid(deck)
	_let_go()
	deck = Deck.new()
	deck.muted = muted
	add_child(deck)
	deck.begin(shelf[PIECE[part]], state, shelf[take[0]].takes[take.substr(2)] if take else {}, late, 0.8 if fresh and not take else 0.0)
	_playing = part
	_since = 0
	_bridge = {}


func _let_go() -> void:
	if is_instance_valid(deck):
		deck.release()
	deck = null
	_playing = ""


## Steps back under something loud, and sounds as from behind a door in the pause menu.
func _soften(delta: float) -> void:
	var clock := Time.get_ticks_msec() / 1000.0
	var low := (LOW if _paused else 0.0) - (_dip if clock < _dip_until else 0.0)
	_level.volume_db = move_toward(_level.volume_db, low, SLOPE * delta)
	var octave := move_toward(log(_door.cutoff_hz) / log(2.0), log(DOOR if _paused else OPEN) / log(2.0), 18.0 * delta)
	_door.cutoff_hz = pow(2.0, octave)


func _loud(id: String) -> void:
	if not BIG.has(id) or id == "core_low" and _playing == "boss" and is_instance_valid(deck) and deck.now() < 1.0:
		return # The entrance of a boss is the warning.
	var clock := Time.get_ticks_msec() / 1000.0
	_dip = maxf(BIG[id][0], _dip if clock < _dip_until else 0.0)
	_dip_until = maxf(_dip_until, clock + BIG[id][1])
