extends SceneTree
## godot --headless --fixed-fps 60 --path game --script res://audio/score/test_score.gd

const Deck := preload("res://audio/score/deck.gd")
const Pieces := preload("res://audio/score/pieces.gd")
const Stage := preload("res://audio/score/stage.gd")
const Options := preload("res://setup/options.gd")
const RATE := 44100
const BAR := 0.5 # Seconds, in the piece of the test.
const ORDER := ["calm", "battle", "storm"]

const STUCK := 180.0 # Seconds of the wall.

var _clock := AudioStreamPlayer.new()
var _at := 0.0
var _turns := 0
var checks := 0
var failures := 0


func _initialize() -> void:
	_test.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)


func _test() -> void:
	Options.load_once()
	_files()
	_clock.stream = load(Pieces.path("b", "calm"))
	_clock.stream.loop = true
	_clock.volume_db = -80.0
	root.add_child(_clock)
	_clock.play()
	await _changes()
	await _takes()
	await _quiet()
	await _game()
	await _playing()
	_clock.free()
	Stage.settle()
	print("SCORE %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


## Waits in the time of the player, not in that of the wall: the takes follow the mixer and the fades follow the frames, and on a busy
## machine both fall behind, each by its own. False if both have passed `seconds` in vain, or if one of them stands still.
func _until(done: Callable, seconds := 4.0) -> bool:
	var mixed := _mixed()
	var frames := 0
	var stuck := Time.get_ticks_msec() + int(STUCK * 1000)
	while not done.call():
		if _mixed() - mixed > seconds and frames > seconds * 60.0:
			return false
		if Time.get_ticks_msec() > stuck:
			push_error("the mixer or the game stands still")
			return false
		OS.delay_msec(2)
		await process_frame
		frames += 1
	return true


## Seconds that the mixer has played, told by a loop of its own that nobody hears.
func _mixed() -> float:
	var at := _clock.get_playback_position()
	if at < _at:
		_turns += 1
	_at = at
	return _turns * _clock.stream.get_length() + at


## Waits until the mixer has moved on so many times, seen by a deck that plays. The silent driver mixes only every 0.1 s,
## and what is muted still moves in the first of these passes: no fixed time is safe.
func _passes(clock: Deck, count: int) -> void:
	for i in count:
		var at := clock.now()
		_check(await _until(func() -> bool: return clock.now() != at), "the mixer runs")


func _files() -> void:
	for id: String in Pieces.LIST:
		var streams := {}
		for part: String in Pieces.parts(id):
			streams[part] = load(Pieces.path(id, part))
			_check(streams[part] is AudioStreamOggVorbis, id + " has " + part)
		var piece: Dictionary = Pieces.ready(id, streams)
		var frames := roundi(piece.length * RATE)
		_check(absf(frames - piece.length * RATE) < 0.001, "a loop has whole samples")
		for part: String in piece.loops:
			var stream: AudioStreamOggVorbis = piece.loops[part]
			_check(stream.loop and roundi(stream.get_length() * RATE) == frames, "%s %s is as long as the others" % [id, part])
			_seam(stream, frames, id + " " + part)
		for part: String in piece.takes:
			var take: Dictionary = piece.takes[part]
			_check(not take.stream.loop and take.stream.get_length() < 9.0 and take.stream.get_length() > take.lead + 1.0, "%s %s ends, after its bar line" % [id, part])
	for folder in DirAccess.get_directories_at(Pieces.FOLDER):
		for file in DirAccess.get_files_at(Pieces.FOLDER + folder):
			_check(file.get_extension() != "ogg" or file.get_basename() in Pieces.parts(folder), "%s/%s is used" % [folder, file])


## The second turn is the first one, sample by sample, and there is no step at the seam. (Not with seek(): it lands 128 samples off.)
func _seam(stream: AudioStreamOggVorbis, frames: int, name: String) -> void:
	var playback := stream.instantiate_playback()
	playback.start(0.0)
	var sound := PackedVector2Array()
	while sound.size() < frames + 8192:
		sound.append_array(playback.mix_audio(1.0, 4096))
	_check(playback.get_loop_count() == 1, name + " comes round")
	var worst := 0.0
	for i in range(16, 8000):
		worst = maxf(worst, (sound[frames + i] - sound[i]).length())
	_check(worst < 0.0001, "%s starts again on the exact sample: %.4f" % [name, worst])
	# A stroke on the first beat is a step too, so every bar line counts.
	var usual := 0.0
	for bar in range(1, 9):
		var line := frames * bar / 8
		var step := 0.0
		for i in range(line - 300, line + 300):
			step = maxf(step, (sound[i] - sound[i - 1]).length())
		if bar < 8:
			usual = maxf(usual, step)
		else:
			_check(step <= usual * 1.2, "%s has no click at the seam: %.3f, other bar lines %.3f" % [name, step, usual])


## A piece of the test: eight bars of half a second, a tone for every state.
func _tone(seconds: float, loop: bool, hz: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	var count := roundi(seconds * RATE)
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, roundi(8000 * sin(TAU * hz * i / RATE)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = count
	return wav


func _piece() -> Dictionary:
	var piece := {"id": "test", "beat": BAR / 4, "length": 8 * BAR, "volume": -12.0, "loops": {}, "takes": {}}
	for part: String in ORDER:
		piece.loops[part] = _tone(8 * BAR, true, 200.0)
	piece.takes = {"rise": {"stream": _tone(0.6, false, 300.0), "lead": BAR / 2}, "fall": {"stream": _tone(0.4, false, 300.0), "lead": 0.0}}
	return piece


func _deck(first: String, take := {}, late := 0.0) -> Deck:
	var deck := Deck.new()
	root.add_child(deck)
	deck.begin(_piece(), first, take, late)
	return deck


func _in_step(deck: Deck) -> bool:
	AudioServer.lock()
	var places := deck._loops.values().map(func(player: AudioStreamPlayer) -> float: return player.get_playback_position())
	AudioServer.unlock()
	return places.all(func(place: float) -> bool: return absf(place - places[0]) < 0.0001)


func _alone(deck: Deck, id: String) -> bool:
	return deck.heard == id and deck._change.is_empty() and deck._gains.keys().all(func(other: String) -> bool: return is_equal_approx(deck._gains[other], float(other == id)))


## Follows a change and tells how late the new loop is there in full, and the longest frame: on a busy machine it may be late by that.
## `last`: where the deck was a frame ago.
func _late(deck: Deck, to: String, line: float, last: float) -> Vector2:
	var longest := deck.now() - last
	last = deck.now()
	while deck._gains[to] < 1.0 and deck.now() < line + 1.0:
		await process_frame
		longest = maxf(longest, deck.now() - last)
		last = deck.now()
	return Vector2(last - line, longest)


func _changes() -> void:
	var deck := _deck("battle")
	await process_frame
	_check(deck._loops.size() == 3 and _in_step(deck), "all loops start together")
	_check(_alone(deck, "battle") and is_equal_approx(deck._loops.battle.volume_db, -12.0) and deck._loops.storm.volume_db == Deck.SILENT, "one is heard")
	for to: String in ["storm", "calm", "battle", "calm", "storm", "calm"]:
		var from := deck.heard
		var up := ORDER.find(to) > ORDER.find(from)
		deck.go(to)
		var line: float = deck._change.at
		_check(absf(fposmod(line + 0.001, BAR) - 0.001) < 0.0001 and line - deck.now() < BAR * 2, "%s comes on a bar line, soon" % to)
		_check(deck._change.stroke == deck._piece.takes["rise" if up else "fall"], "%s has its stroke" % to)
		var early := false
		var last := deck.now()
		while deck.now() < line - Deck.FADE - Deck.EARLY - 0.03:
			last = deck.now()
			early = early or deck._gains[to] > 0.0
			OS.delay_msec(1)
			await process_frame
		_check(not early and (deck.heard == from or deck.now() > line - Deck.EARLY - 0.012), "nothing changes before")
		var late := await _late(deck, to, line, last)
		_check(late.x < maxf(0.0, late.y * 2.0 - Deck.EARLY) + 0.012, "in full on the first beat: %.3f, longest frame %.3f" % [late.x, late.y])
		_check(await _until(func() -> bool: return _alone(deck, to)), "%s alone" % to)
	_check(_in_step(deck), "still in step")
	deck.go("storm")
	deck.go("calm")
	_check(deck._change.is_empty(), "back before anything happened")
	deck.go("battle", true)
	_check(deck._change.stroke.is_empty(), "also without a stroke")
	await _until(func() -> bool: return deck._gains.battle > 0.1)
	deck.go("calm")
	var least := 1.0
	while not _alone(deck, "calm") and deck.now() < deck._change.get("at", 0.0) + 1.0:
		await process_frame
		least = minf(least, maxf(deck._gains.calm, deck._gains.battle))
	_check(_alone(deck, "calm") and least > 0.4, "back in the middle of a change, without a hole: %.2f" % least)
	for i in 400:
		deck.go(ORDER[i % 3])
		if i % 5 == 0:
			await process_frame
	deck.go("storm")
	_check(await _until(func() -> bool: return _alone(deck, "storm")), "asking often does no harm")
	_check(await _until(func() -> bool: return deck._turns > 1, 10.0) and _in_step(deck), "in step after two turns")
	deck.free()


## How one deck follows another.
func _takes() -> void:
	var piece := _piece()
	var lead := {"stream": _tone(1.2, false, 300.0), "lead": BAR * 1.5}
	AudioServer.lock() # The mixer must not move on between the start and the look at it.
	var deck := _deck("battle", lead)
	var start := deck.now()
	AudioServer.unlock()
	_check(absf(start + BAR * 1.5) < 0.004 and deck.heard == "" and deck._voices[0].playing, "the first take leads to the first bar")
	_check(deck._gains.values().all(func(gain: float) -> bool: return gain == 0.0), "nothing else sounds before")
	deck.go("storm")
	deck.go("battle")
	var late := await _late(deck, "battle", 0.0, start)
	_check(late.x < maxf(0.0, late.y * 2.0 - Deck.EARLY) + 0.012, "the loop is there on the line: %.3f, longest frame %.3f" % [late.x, late.y])
	_check(await _until(func() -> bool: return _alone(deck, "battle")) and _in_step(deck) and deck._voices[0].playing, "alone, and the take rings out")
	AudioServer.lock()
	var apart: float = deck.now() - (deck._voices[0].get_playback_position() - lead.lead)
	var joined := _deck("calm", lead, BAR)
	start = joined.now()
	AudioServer.unlock()
	_check(absf(apart) < 0.004, "take and loops have kept together")
	_check(absf(start + BAR * 0.5) < 0.004, "a take can be joined midway")
	joined.free()

	deck.close(deck.next(BAR / 4) + BAR)
	_check(deck.reopen() and deck.heard == "battle" and deck._change.is_empty(), "it may stay")
	var line := deck.next(BAR / 4) + BAR
	deck.close(line, piece.takes.fall)
	deck.go("storm")
	_check(deck.state == "battle" and not deck.beats(), "once closed it takes no more orders")
	var before := [deck.now(), deck.now()] # The last two frames.
	_check(await _until(func() -> bool:
		before[0] = before[1]
		before[1] = deck.now()
		return deck.heard == ""), "closed")
	_check(deck.now() < line + 0.25 + (deck.now() - before[0]) and deck._voices[deck._last].playing and deck._rings[deck._last] == 1.0 and deck._rings[1 - deck._last] == 0.0, "only its last take sounds")
	_check(not deck.reopen(), "too late to stay")
	var id := deck.get_instance_id()
	await process_frame
	_check(is_instance_id_valid(id), "it stays as long as it is needed")
	deck.release()
	_check(await _until(func() -> bool: return not is_instance_id_valid(id)), "and goes when the take is over")

	var only := _deck("", piece.takes.fall)
	_check(only._loops.is_empty() and not only.beats() and only._voices[0].playing, "a take without loops")
	id = only.get_instance_id()
	only.release()
	_check(await _until(func() -> bool: return not is_instance_id_valid(id)), "goes too")


func _quiet() -> void:
	var clock := _deck("calm")
	var deck := _deck("battle")
	paused = true
	var at := deck.now()
	_check(await _until(func() -> bool: return deck.now() > at + 0.2), "goes on in a paused tree")
	paused = false
	deck.muted = true
	await _passes(clock, 3)
	at = deck.now()
	await _passes(clock, 3)
	_check(deck.now() == at, "mute stops the clock")
	clock.free()
	deck.go("calm")
	deck.muted = false
	_check(await _until(func() -> bool: return _alone(deck, "calm")) and _in_step(deck), "and all go on together, in the state of now")
	var id := deck.get_instance_id()
	deck.leave(0.2)
	_check(await _until(func() -> bool: return not is_instance_id_valid(id)), "leaves")


## The states that the real game asks for.
func _game() -> void:
	var app: Node = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	await process_frame
	await process_frame
	var stage: Stage = app.sfx.score
	var asked := func() -> String: return "%s %s" % [stage.part, stage.state]
	_check(stage.silent and stage == Stage.shared() and stage.get_parent() == root and asked.call() == "title calm", "the title")
	app.start(app.SIEGE)
	await process_frame
	await process_frame
	_check(asked.call() == "fight battle", "a round")
	app.run.elapsed = 16.0
	_check(await _until(func() -> bool: return asked.call() == "fight storm"), "its second half")
	app._action("pause")
	await process_frame
	_check(asked.call() == "fight storm" and stage._paused and paused, "the pause keeps the state")
	app._action("resume")
	_check(await _next_break(app) and asked.call() == "fight calm" and not stage._paused, "the break")
	app.siege.leave()
	await process_frame
	await process_frame
	_check(asked.call() == "fight battle", "the second round begins like the first")

	for i in 3:
		await _next_break(app)
		app.siege.leave()
	await process_frame
	await process_frame
	_check(app.run.held == 4 and asked.call() == "fight calm", "round 5 holds its breath")
	app.siege.keep.repair(999)
	_check(await _until(func() -> bool: return stage.part == "boss", 9.0), "死")
	var before: float = app.siege._guest_at + app.arrival.LANDING["死"] - app.run.elapsed
	_check(not is_instance_valid(app.siege.giant) and absf(before - Stage.RUSH) < 0.05 and stage._entrance == "rise", "its music begins before it lands: %.2f s" % before)
	_check(await _until(func() -> bool: return is_instance_valid(app.siege.giant) and app.siege.giant.alive, 5.0) and asked.call() == "boss walk", "it is there")
	app.siege.giant.hp = app.siege.giant.max_hp / 2
	await process_frame
	await process_frame
	_check(asked.call() == "boss storm", "wounded")
	app.siege.giant.hp = 1
	app.siege.giant.take_hit(99999)
	await process_frame
	await process_frame
	_check(stage.part == "fight" and stage.state in ["battle", "storm"] and stage._fell, "it has fallen, and the round goes on")

	for i in 5:
		await _next_break(app)
		app.siege.leave()
	app.siege.keep.repair(999)
	app.siege._guest_at = app.run.elapsed
	_check(await _until(func() -> bool: return is_instance_valid(app.siege.giant) and app.siege.giant.alive), "將 all of a sudden")
	await process_frame
	await process_frame
	_check(app.run.held == 9 and asked.call() == "boss hymn" and stage._entrance == "general", "has the hymn")
	app.siege.giant.hp = 1
	app.siege.giant.take_hit(99999)
	await process_frame
	await process_frame
	_check(app.run.settled and asked.call() == "rest " and stage._fell, "after it nothing more until the victory")
	_check(await _until(func() -> bool: return asked.call() == "win calm", 8.0) and app.run.won, "victory")

	app.run.won = false
	await process_frame
	_check(app.mode == app.Mode.RESULT and asked.call() == "defeat ", "defeat")
	paused = false
	app.free()
	await process_frame
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	await process_frame
	app.start(app.SIEGE)
	app.run.held = 14
	app.siege.begin()
	await process_frame
	await process_frame
	_check(asked.call() == "fight calm", "round 15 holds its breath too")
	app.run.elapsed = app.siege._guest_at - 0.1
	_check(await _until(func() -> bool: return stage.part == "boss") and app.siege.giant.GLYPH == "龍", "龍")
	_check(stage._entrance == "general" and stage.state in ["hymn", "storm"] and absf(stage._due - 1.7) < 0.05, "it is in the air for longer: %.2f s" % stage._due)
	paused = false
	app.free()
	await process_frame
	_check(is_instance_valid(stage) and stage.is_inside_tree(), "the music outlives the scene")
	stage.free()


func _next_break(app: Node) -> bool:
	app.run.hp = app.run.max_hp
	app.run._physics_process(99)
	while app.siege.step == app.siege.Step.LEVEL:
		app.siege._learn(0)
	await process_frame
	return app.mode == app.Mode.PREP


## The whole way with real files, on the silent driver.
func _playing() -> void:
	var stage := Stage.new()
	stage.silent = false
	root.add_child(stage)
	var plays := func(part: String, loop: String) -> bool:
		return stage._playing == part and is_instance_valid(stage.deck) and stage.deck._piece.id == Stage.PIECE[part] and stage.deck.heard == loop
	_check(await _until(func() -> bool: return plays.call("title", "calm"), 10.0), "the title")
	_check(stage.deck._opening < 1.0, "it fades in")
	stage.part = "fight"
	stage.state = "battle"
	await process_frame
	var old: Deck = stage.deck
	_check(stage._bridge.to == "fight" and old._closing and stage._playing == "title", "the battle is planned")
	stage.part = "title"
	stage.state = "calm"
	await process_frame
	_check(stage._bridge.is_empty() and stage.deck == old and not old._closing, "and called off")
	stage.part = "fight"
	stage.state = "battle"
	_check(await _until(func() -> bool: return stage._playing == "fight"), "the drums begin")
	_check(is_instance_valid(old) and old.heard == "calm", "over the end of the title")
	_check(await _until(func() -> bool: return plays.call("fight", "battle")) and stage.deck.now() < 0.3 and _in_step(stage.deck), "B enters on its first bar")
	stage.part = "boss"
	stage.state = "walk"
	stage._entrance = "rise"
	stage._due = 1.0
	await process_frame
	_check(stage._playing == "boss" and absf(stage.deck.now() + 1.0) < 0.12, "C begins at once, so that its stroke meets the landing: %.2f" % stage.deck.now())
	_check(await _until(func() -> bool: return plays.call("boss", "walk")), "C")
	stage.part = "fight"
	stage.state = "storm"
	stage._fell = true
	_check(await _until(func() -> bool: return plays.call("fight", "storm"), 6.0), "back to B")
	stage.part = "boss"
	stage.state = "hymn"
	stage._entrance = "general"
	stage._due = Stage.RUSH + 1.4
	var asked: float = stage.deck.now()
	await process_frame
	_check(stage._bridge.at >= asked + 1.39 and stage._bridge.at <= stage.deck.now() + 1.41 and stage._bridge.late == 0.0, "it waits for one that is long in the air")
	_check(await _until(func() -> bool: return plays.call("boss", "hymn"), 8.0), "將")
	stage.part = "rest"
	stage.state = ""
	_check(await _until(func() -> bool: return stage.deck._closing and stage.deck.heard == ""), "one last chord")
	stage.part = "win"
	stage.state = "calm"
	_check(await _until(func() -> bool: return stage._playing == "win") and stage.deck.heard == "", "the victory")
	_check(await _until(func() -> bool: return plays.call("win", "calm"), 9.0), "then the calm of A")
	old = stage.deck
	stage.part = "title"
	await process_frame
	await process_frame
	_check(stage.deck == old and plays.call("title", "calm"), "the title goes on with it")
	stage.muted = true
	stage.part = "defeat"
	stage.state = ""
	await process_frame
	_check(stage._playing == "title", "muted, nothing changes")
	stage.muted = false
	_check(await _until(func() -> bool: return stage._playing == "defeat") and stage.deck._loops.is_empty(), "the defeat has no loop")
	for i in 60: # Faster than any music.
		stage.part = ["fight", "boss", "title", "win", "defeat"][i * 7 % 5]
		stage.state = ["battle", "walk", "calm", "calm", ""][i * 7 % 5]
		if i % 3:
			await process_frame
	stage.part = "fight"
	stage.state = "calm"
	_check(await _until(func() -> bool: return plays.call("fight", "calm"), 8.0), "changing often does no harm")
	_check(await _until(func() -> bool: return stage.get_child_count() == 1, 12.0), "the others are gone")
	var players := stage.find_children("*", "AudioStreamPlayer", true, false)
	_check(players.size() > 2 and players.all(func(player: Node) -> bool: return player.bus == &"Music"), "the volume of the music counts for all of it")
	stage._paused = true
	_check(await _until(func() -> bool: return is_equal_approx(stage._level.volume_db, Stage.LOW) and absf(stage._door.cutoff_hz - Stage.DOOR) < 1.0), "low and behind a door in the pause menu")
	stage._paused = false
	stage._loud("giant_strike")
	_check(await _until(func() -> bool: return is_equal_approx(stage._level.volume_db, -4.0)), "sinks under an event")
	_check(await _until(func() -> bool: return stage._level.volume_db == 0.0 and absf(stage._door.cutoff_hz - Stage.OPEN) < 1.0), "and comes back")
	stage.free()
	Stage.settle()
	_check(AudioServer.get_bus_effect_count(AudioServer.get_bus_index("Music")) == 0, "nothing stays on the bus")
