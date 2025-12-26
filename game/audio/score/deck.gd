extends Node
## Plays one piece and knows nothing about it but what pieces.gd says.
##
## All loops have the same length and start in the same mix, so they run side by side for good. A state is the loop that is heard:
## a change keeps the bar, and nothing has to start or load for it. The new loop is there in full when the bar line comes;
## a stroke of drums leads over the seam.

const FADE := 0.12 # Seconds in which one loop takes over from the other.
const EARLY := 0.03 # They end this long before the bar line, so that a late frame does not eat the first beat.
const SHORT := 1.0 # Beats. A change that comes later than this before a bar line waits for the next one.
const SILENT := -80.0
const SLOPE := 40.0 # dB in a second, for everything that sinks and rises again.
const ORDER := ["title", "calm", "battle", "storm", "boss"] # From quiet to strong: upwards leads "rise", downwards "fall".
const AFTER := {"win": "title", "defeat": "calm"} # What follows a piece that is played once.

var state := "" # What was asked for.
var heard := "" # The loop that sounds now, or the take. Empty: none.
var held := 0.0 # dB below normal while something else has the word, as the pause menu.
var muted := false:
	set(value):
		muted = value
		_hush()

var _piece := {}
var _loops := {} # Name -> AudioStreamPlayer
var _gains := {} # Name -> 0 to 1
var _voice := AudioStreamPlayer.new() # Everything that is played once.
var _word := 1.0 # Its gain.
var _first: AudioStreamPlayer
var _length := 0.0
var _turns := 0
var _at := 0.0
var _change := {} # to, at: when, lead: seconds that the stroke needs, from: when the fade begins
var _dip := 0.0
var _dip_until := 0.0
var _level := 0.0 # Where the sinking has got to.
var _leaving := -1.0 # Seconds left.
var _span := 1.0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Everything starts here, once, and in step.
func begin(piece: Dictionary, first: String) -> void:
	_piece = piece
	_length = piece.length * piece.beat
	for id: String in ORDER:
		var player := AudioStreamPlayer.new()
		player.stream = piece.streams[id]
		player.bus = &"Music"
		player.volume_db = SILENT
		add_child(player)
		_loops[id] = player
		_gains[id] = 0.0
	_voice.bus = &"Music"
	add_child(_voice)
	_first = _loops[ORDER[0]]
	_level = held
	state = first
	heard = AFTER.get(first, first)
	_gains[heard] = 1.0
	_apply()
	AudioServer.lock() # No mix may fall between two of them.
	for id: String in ORDER:
		_loops[id].play()
	AudioServer.unlock()
	if muted:
		_hush()


## Asks for a state. The change comes with the next bar line that leaves room for a stroke, a take with the next beat.
func go(to: String) -> void:
	if to == state or _leaving >= 0.0:
		return
	state = to
	if to in AFTER:
		_change = {"to": to, "at": _next(_piece.beat, FADE + EARLY), "lead": 0.0, "stroke": to}
	elif to == heard and _gains[to] == 1.0:
		_change = {} # Back before anything happened.
	else:
		_plan(to)


## Steps back for a while under something loud: how far in dB, how many seconds.
func sink(depth: float, seconds: float) -> void:
	_dip = maxf(depth, _dip if _clock() < _dip_until else 0.0)
	_dip_until = maxf(_dip_until, _clock() + seconds)


## Fades out and frees itself.
func leave(seconds: float) -> void:
	_span = maxf(seconds, 0.01)
	_leaving = _span


func now() -> float:
	var at := _first.get_playback_position()
	if at < _at - _length * 0.5:
		_turns += 1
	_at = at
	return _turns * _length + at


func _clock() -> float:
	return Time.get_ticks_msec() / 1000.0


func _next(unit: float, room: float) -> float:
	return ceilf((now() + room) / unit) * unit


func _plan(to: String) -> void:
	var up := ORDER.find(to) > ORDER.find(heard)
	# After a take its own end is enough.
	var stroke := "" if heard in AFTER or to == heard else "rise" if up else "fall"
	var lead: float = _piece.lead * _piece.beat if stroke == "rise" else 0.0
	var line := _next(_piece.bar * _piece.beat, SHORT * _piece.beat if lead > 0.0 else FADE + EARLY)
	_change = {"to": to, "at": line, "lead": lead, "stroke": stroke}


## A piece that is played once enters at the right place, also when the frame comes a little late.
func _strike(id: String, begins: float) -> void:
	_voice.stream = _piece.streams[id]
	_word = 1.0
	_apply()
	AudioServer.lock()
	_voice.play(maxf(0.0, now() - begins))
	AudioServer.unlock()


func _process(delta: float) -> void:
	if _loops.is_empty():
		return
	if _leaving >= 0.0:
		_leaving -= minf(delta, 0.05)
		if _leaving <= 0.0:
			_stop()
			queue_free()
			return
	var time := now()
	if _change:
		_follow(time)
	elif heard in AFTER and not _voice.playing and not muted:
		_plan(AFTER[heard])
	var low := held - (_dip if _clock() < _dip_until else 0.0)
	_level = move_toward(_level, low, SLOPE * minf(delta, 0.05))
	_apply()


func _follow(time: float) -> void:
	var to: String = _change.to
	if _change.stroke != "" and time >= _change.at - _change.lead:
		if not muted:
			_strike(_change.stroke, _change.at - _change.lead)
		_change.stroke = ""
	# One frame ahead: what is set now is heard at the end of the next mix.
	var part := clampf((time + 0.012 - (_change.at - EARLY - FADE)) / FADE, 0.0, 1.0)
	for id: String in _gains:
		if id == to:
			_gains[id] = maxf(_gains[id], part) # A change that is taken back halfway leaves no hole.
		elif _gains[id] > 0.0:
			_gains[id] = minf(_gains[id], 1.0 - part)
	if heard in AFTER and _change.stroke == "":
		_word = 1.0 - part # The game goes on before a take is over.
	if part >= 1.0 and _change.stroke == "":
		heard = to
		_change = {}


## Sine-shaped, so that the loudness holds while one loop takes over from the other.
func _apply() -> void:
	var base: float = _piece.volume + _level
	if _leaving >= 0.0:
		base += linear_to_db(maxf(_leaving / _span, 0.0001))
	for id: String in _loops:
		var gain: float = _gains[id]
		_loops[id].volume_db = maxf(SILENT, base + linear_to_db(maxf(sin(gain * PI / 2.0), 0.0001))) if gain > 0.0 else SILENT
	_voice.volume_db = base + linear_to_db(maxf(_word, 0.0001))


## Mute stops the clock too: all loops together, so that they stay in step.
func _hush() -> void:
	if _loops.is_empty():
		return
	AudioServer.lock()
	for player: AudioStreamPlayer in _loops.values():
		player.stream_paused = muted
	_voice.stream_paused = muted
	AudioServer.unlock()


func _stop() -> void:
	for player: AudioStreamPlayer in _loops.values():
		player.stop()
		player.stream = null
	_voice.stop()
	_voice.stream = null
	_loops = {}


func _exit_tree() -> void:
	_stop()
