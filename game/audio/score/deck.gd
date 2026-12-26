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

var state := "" # What was asked for.
var heard := "" # The loop that sounds now. Empty: none.
var muted := false:
	set(value):
		muted = value
		_hush()

var _piece := {}
var _loops := {} # Name -> AudioStreamPlayer
var _gains := {} # Name -> 0 to 1
var _voices: Array[AudioStreamPlayer] = [AudioStreamPlayer.new(), AudioStreamPlayer.new()] # For the takes. Two, so that one can ring out under the next.
var _rings := [1.0, 1.0] # Their gains.
var _last := 0 # The voice that was used last.
var _first: AudioStreamPlayer
var _turns := 0
var _at := 0.0
var _change := {} # to, at: when, stroke: a take or empty, struck: whether it sounds already
var _closing := false # The next change is the last one.
var _free := false # Nobody needs it any more.
var _leaving := -1.0 # Seconds left.
var _span := 1.0
var _opening := 1.0 # 0 to 1.
var _opens := 0.0 # Seconds.


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Starts all loops, once and in step, `first` with its first bar. A take with a lead comes before that: the loops then wait behind it,
## already running, so that both meet on the sample. Without `first` only the take is played. `late`: seconds that are over already.
func begin(piece: Dictionary, first: String, take := {}, late := 0.0, opens := 0.0) -> void:
	_piece = piece
	_opens = opens
	_opening = 0.0 if opens > 0.0 else 1.0
	for voice in _voices:
		voice.bus = &"Music"
		add_child(voice)
	if first != "":
		for id: String in piece.loops:
			var player := AudioStreamPlayer.new()
			player.stream = piece.loops[id]
			player.bus = &"Music"
			add_child(player)
			_loops[id] = player
			_gains[id] = 0.0
		_first = _loops.values()[0]
	state = first
	var from: float = late - take.get("lead", 0.0)
	if from < 0.0 and first != "":
		_turns = -1
		_change = {"to": first, "at": 0.0, "stroke": {}}
	elif first != "":
		heard = first
		_gains[first] = 1.0
	if take:
		_voices[0].stream = take.stream
	_apply()
	AudioServer.lock() # No mix may fall between two of them.
	for player: AudioStreamPlayer in _loops.values():
		player.play(fposmod(from, piece.length))
	if take:
		_voices[0].play(maxf(0.0, late))
	AudioServer.unlock()
	if muted:
		_hush()


## Asks for a state. The change comes with the next bar line that leaves room for a stroke. `plain`: without one.
func go(to: String, plain := false) -> void:
	if to == state or _closing or _leaving >= 0.0 or not _loops.has(to):
		return
	state = to
	if heard == "":
		_change.to = to # Still behind the first stroke.
	elif to == heard and _gains[to] == 1.0:
		_change = {} # Back before anything happened.
	else:
		var order := _loops.keys()
		var stroke: Dictionary = {} if plain or to == heard else _piece.takes.get("rise" if order.find(to) > order.find(heard) else "fall", {})
		var room: float = SHORT * _piece.beat if stroke.get("lead", 0.0) > 0.0 else FADE + EARLY
		_change = {"to": to, "at": next(4.0 * _piece.beat, room), "stroke": stroke}


## The loops, and what still rings from before, end at this time of now(), with a last take or without.
func close(at: float, take := {}) -> void:
	_closing = true
	_change = {"to": "", "at": at, "stroke": take}


## The game wants to stay here after all. False if it is too late for that.
func reopen() -> bool:
	if not _closing or _leaving >= 0.0 or heard == "" or _gains[heard] < 1.0:
		return false
	_closing = false
	_change = {}
	state = heard
	return true


## Frees itself as soon as the last take has rung out.
func release() -> void:
	_free = true


## Fades out and frees itself.
func leave(seconds: float) -> void:
	_span = maxf(seconds, 0.01)
	_leaving = _span
	_free = true


## Seconds since the first bar line, below 0 while the first take leads there.
func now() -> float:
	if not _first:
		return 0.0
	var at := _first.get_playback_position()
	if at < _at - _piece.length * 0.5:
		_turns += 1
	_at = at
	return _turns * _piece.length + at


## The next multiple of `unit` that is at least `room` seconds away.
func next(unit: float, room := FADE + EARLY) -> float:
	return ceilf((now() + room) / unit) * unit


## How often the loops have come round when the bar is over that plays now.
func turn() -> int:
	return maxi(0, floori((now() + 4.0 * _piece.beat) / _piece.length))


## Whether there is a beat that a change can keep.
func beats() -> bool:
	return _first != null and not _closing and _leaving < 0.0


## A take enters at the right place, also when the frame comes a little late.
func _strike(take: Dictionary, begins: float) -> void:
	_last = 1 - _last
	var voice := _voices[_last]
	_rings[_last] = 1.0
	voice.stream = take.stream
	_apply()
	AudioServer.lock()
	voice.play(maxf(0.0, now() - begins))
	AudioServer.unlock()


func _process(delta: float) -> void:
	if _piece.is_empty():
		return
	if _leaving >= 0.0:
		_leaving -= minf(delta, 0.05)
		if _leaving <= 0.0:
			_stop()
			queue_free()
			return
	if _opening < 1.0:
		_opening = minf(1.0, _opening + minf(delta, 0.05) / _opens)
	var time := now() # Also when nothing changes, or a turn would be missed.
	if _change:
		_follow(time)
	elif _free and heard == "" and not _voices.any(func(voice: AudioStreamPlayer) -> bool: return voice.playing):
		_stop()
		queue_free()
		return
	_apply()


func _follow(time: float) -> void:
	var to: String = _change.to
	# One frame ahead: what is set now is heard at the end of the next mix.
	var part := clampf((time + 0.012 - (_change.at - EARLY - FADE)) / FADE, 0.0, 1.0)
	for id: String in _gains:
		if id == to:
			_gains[id] = maxf(_gains[id], part) # A change that is taken back halfway leaves no hole.
		elif _gains[id] > 0.0:
			_gains[id] = minf(_gains[id], 1.0 - part)
	if to == "":
		for i in 2:
			_rings[i] = minf(_rings[i], 1.0 - part)
	if _change.stroke and time >= _change.at - _change.stroke.lead and not muted:
		_strike(_change.stroke, _change.at - _change.stroke.lead)
		_change.stroke = {}
	if part >= 1.0 and not _change.stroke:
		heard = to
		_change = {}


## Sine-shaped, so that the loudness holds while one loop takes over from the other.
func _apply() -> void:
	var base: float = _piece.volume + _db(_opening)
	if _leaving >= 0.0:
		base += _db(_leaving / _span)
	for id: String in _loops:
		var gain: float = _gains[id]
		_set_volume(_loops[id], maxf(SILENT, base + _db(sin(gain * PI / 2.0))) if gain > 0.0 else SILENT)
	for i in 2:
		_set_volume(_voices[i], maxf(SILENT, base + _db(_rings[i])))


## Only what changes. Godot gives a playing sound a new record with every call, also for the same volume, and frees the old one two
## frames later, whether the mixer still reads it or not: that has crashed it on a busy machine.
func _set_volume(player: AudioStreamPlayer, db: float) -> void:
	if not is_equal_approx(player.volume_db, db):
		player.volume_db = db


func _db(gain: float) -> float:
	return linear_to_db(maxf(gain, 0.0001))


## Mute stops the clock too: all loops together, so that they stay in step.
func _hush() -> void:
	AudioServer.lock()
	for player: AudioStreamPlayer in _loops.values() + _voices:
		player.stream_paused = muted
	AudioServer.unlock()


func _stop() -> void:
	for player: AudioStreamPlayer in _loops.values() + _voices:
		player.stop()
		player.stream = null
	_loops = {}
	_first = null
	_piece = {}


func _exit_tree() -> void:
	_stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for voice in _voices:
			if is_instance_valid(voice) and not voice.get_parent():
				voice.free()
