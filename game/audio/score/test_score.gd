extends SceneTree
## godot --headless --fixed-fps 60 --path game --script res://audio/score/test_score.gd

const Deck := preload("res://audio/score/deck.gd")
const Pieces := preload("res://audio/score/pieces.gd")
const Stage := preload("res://audio/score/stage.gd")
const Options := preload("res://setup/options.gd")
const RATE := 44100
const BAR := 0.5 # Seconds, in the piece of the test.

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
	await _changes()
	await _takes()
	await _quiet()
	await _game()
	await _choice()
	await _playing()
	print("SCORE %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


## Waits in real time, because the mixer runs in real time. False if it takes too long.
func _until(done: Callable, seconds := 4.0) -> bool:
	var limit := Time.get_ticks_msec() + int(seconds * 1000)
	while not done.call():
		if Time.get_ticks_msec() > limit:
			return false
		OS.delay_msec(2)
		await process_frame
	return true


## Waits until the mixer has moved on so many times, seen by a deck that plays. The silent driver mixes only every 0.1 s,
## and what is muted still moves in the first of these passes: no fixed time is safe.
func _passes(clock: Deck, count: int) -> void:
	for i in count:
		var at := clock.now()
		_check(await _until(func() -> bool: return clock.now() != at), "the mixer runs")


func _files() -> void:
	for piece: Dictionary in Pieces.LIST:
		if piece.id == "":
			continue
		var streams := {}
		for part: String in Pieces.LOOPS + Pieces.TAKES:
			streams[part] = load(Pieces.path(piece.id, part))
			_check(streams[part] is AudioStreamOggVorbis, piece.id + " has " + part)
		var full: Dictionary = Pieces.ready(piece, streams)
		var frames := roundi(piece.length * piece.beat * RATE)
		_check(absf(frames - piece.length * piece.beat * RATE) < 0.001, "a loop has whole samples")
		for part: String in Pieces.LOOPS:
			var stream: AudioStreamOggVorbis = full.streams[part]
			_check(stream.loop and roundi(stream.get_length() * RATE) == frames, "%s %s is as long as the others" % [piece.id, part])
			_seam(stream, frames, piece.id + " " + part)
		for part: String in Pieces.TAKES:
			_check(not full.streams[part].loop and full.streams[part].get_length() < 11.0, piece.id + " " + part + " ends")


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
	var streams := {}
	for part: String in Pieces.LOOPS:
		streams[part] = _tone(8 * BAR, true, 200.0)
	for part: String in Pieces.TAKES:
		streams[part] = _tone(0.4, false, 300.0)
	return {"beat": BAR / 4, "bar": 4, "length": 32, "volume": -12.0, "lead": 2, "streams": streams}


func _deck(first: String) -> Deck:
	var deck := Deck.new()
	root.add_child(deck)
	deck.begin(_piece(), first)
	return deck


func _in_step(deck: Deck) -> bool:
	AudioServer.lock()
	var places := deck._loops.values().map(func(player: AudioStreamPlayer) -> float: return player.get_playback_position())
	AudioServer.unlock()
	return places.all(func(place: float) -> bool: return is_equal_approx(place, places[0]))


func _alone(deck: Deck, id: String) -> bool:
	return deck.heard == id and deck._change.is_empty() and deck._gains.keys().all(func(other: String) -> bool: return is_equal_approx(deck._gains[other], float(other == id)))


func _changes() -> void:
	var deck := _deck("battle")
	await process_frame
	_check(deck._loops.size() == 5 and _in_step(deck), "all loops start together")
	_check(_alone(deck, "battle") and is_equal_approx(deck._loops.battle.volume_db, -12.0) and deck._loops.storm.volume_db == Deck.SILENT, "one is heard")
	for to: String in ["storm", "boss", "battle", "calm", "storm", "calm"]:
		var from := deck.heard
		deck.go(to)
		var line: float = deck._change.at
		_check(absf(fposmod(line + 0.001, BAR) - 0.001) < 0.0001 and line - deck.now() < BAR * 2, "%s comes on a bar line, soon" % to)
		_check(deck._change.stroke == ("rise" if Deck.ORDER.find(to) > Deck.ORDER.find(from) else "fall"), "%s has its stroke" % to)
		var early := false
		while deck.now() < line - Deck.FADE - Deck.EARLY - 0.03:
			early = early or deck._gains[to] > 0.0
			OS.delay_msec(1)
			await process_frame
		_check(not early and deck.heard == from, "nothing changes before")
		# Frames are uneven on a busy machine: it may be late by the longest of them, not by more.
		var longest := 0.0
		var last := deck.now()
		while deck._gains[to] < 1.0 and deck.now() < line + 1.0:
			await process_frame
			longest = maxf(longest, deck.now() - last)
			last = deck.now()
		_check(last < line + maxf(0.0, longest * 2.0 - Deck.EARLY) + 0.012, "in full on the first beat: %.3f, longest frame %.3f" % [last - line, longest])
		_check(await _until(func() -> bool: return _alone(deck, to)), "%s alone" % to)
	_check(_in_step(deck), "still in step")
	deck.go("boss")
	deck.go("calm")
	_check(deck._change.is_empty(), "back before anything happened")
	deck.go("boss")
	await _until(func() -> bool: return deck._gains.boss > 0.1)
	deck.go("calm")
	var least := 1.0
	while not _alone(deck, "calm") and deck.now() < deck._change.get("at", 0.0) + 1.0:
		await process_frame
		least = minf(least, maxf(deck._gains.calm, deck._gains.boss))
	_check(_alone(deck, "calm") and least > 0.4, "back in the middle of a change, without a hole: %.2f" % least)
	for i in 400:
		deck.go(Deck.ORDER[i % 5] if i % 7 else "win")
		if i % 5 == 0:
			await process_frame
	deck.go("storm")
	_check(await _until(func() -> bool: return _alone(deck, "storm")), "asking often does no harm")
	_check(await _until(func() -> bool: return deck._turns > 1, 10.0) and _in_step(deck), "in step after two turns")
	deck.free()


func _takes() -> void:
	var deck := _deck("boss")
	deck.go("win")
	_check(deck._change.at - deck.now() < BAR * 0.6, "the victory waits only for a beat")
	_check(await _until(func() -> bool: return deck.heard == "win") and deck._loops.values().all(func(player: AudioStreamPlayer) -> bool: return player.volume_db == Deck.SILENT), "and is heard alone")
	_check(await _until(func() -> bool: return _alone(deck, "title")) and deck.state == "win", "then the title")
	deck.go("win")
	_check(deck.heard == "title", "only once")
	deck.go("defeat")
	_check(await _until(func() -> bool: return deck.heard == "defeat"), "the defeat")
	deck.go("battle")
	_check(await _until(func() -> bool: return _alone(deck, "battle")) and deck._word < 0.01, "a new round does not wait for its end")
	deck.free()


func _quiet() -> void:
	var deck := _deck("battle")
	var loud := func() -> float: return deck._loops.battle.volume_db
	deck.sink(6.0, 0.3)
	_check(await _until(func() -> bool: return is_equal_approx(loud.call(), -18.0)), "sinks under an event")
	_check(await _until(func() -> bool: return is_equal_approx(loud.call(), -12.0)), "and comes back")
	deck.held = -7.0
	paused = true
	_check(await _until(func() -> bool: return is_equal_approx(loud.call(), -19.0)), "low in the pause, but it goes on")
	var at := deck.now()
	_check(await _until(func() -> bool: return deck.now() > at + 0.2), "also in a paused tree")
	paused = false
	deck.held = 0.0
	var clock := _deck("calm")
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
	var stage: Stage = app.sfx.score
	await process_frame
	_check(stage.silent and stage.state == "title", "the title")
	app.start(app.SIEGE)
	await process_frame
	await process_frame
	_check(stage.state == "battle", "a round")
	app.run.elapsed = 16.0
	_check(await _until(func() -> bool: return stage.state == "storm"), "its second half")
	app._action("pause")
	await process_frame
	_check(stage.state == "storm" and paused, "the pause keeps the state")
	app._action("resume")
	_check(await _next_break(app) and stage.state == "calm", "the break")
	app.siege.leave()
	await process_frame
	await process_frame
	_check(stage.state == "battle", "the second round begins like the first")
	for i in 3:
		await _next_break(app)
		app.siege.leave()
	await process_frame
	app.run.elapsed += 6.5
	app.siege.keep.repair(999)
	_check(await _until(func() -> bool: return stage.state == "boss"), "死")
	app.siege.giant.hit(99999) if app.siege.giant.has_method("hit") else app.siege.giant.retire()
	_check(await _until(func() -> bool: return stage.state == "storm" or stage.state == "battle"), "and the round goes on without it")
	app.run.shields = 0
	app.run.lives = 0
	app.run.invulnerable = 0.0
	app.run.hurt(999)
	await process_frame
	await process_frame
	_check(app.mode == app.Mode.RESULT and stage.state == "defeat", "defeat")
	app.run.won = true
	await process_frame
	_check(stage.state == "win", "victory")
	paused = false
	app.free()
	await process_frame


func _next_break(app: Node) -> bool:
	app.run.hp = app.run.max_hp
	app.run._physics_process(99)
	while app.siege.step == app.siege.Step.LEVEL:
		app.siege._learn(0)
	await process_frame
	return app.mode == app.Mode.PREP


func _press(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


## N steps through the pieces.
func _choice() -> void:
	var stage := Stage.new()
	root.add_child(stage)
	Options.values.piece = 0
	for i in 4:
		_press(KEY_N)
		_check(Options.values.piece == (i + 1) % 4 and stage._sign.text.ends_with(Pieces.LIST[(i + 1) % 4].name), "N: " + Pieces.LIST[(i + 1) % 4].name)
		for frame in 80: # The end of the last name must not take this one away.
			await process_frame
		_check(stage._sign.modulate.a == 1.0, "The name stays: " + Pieces.LIST[(i + 1) % 4].name)
	stage.free()
	await process_frame


## The whole way with real files, on the silent driver.
func _playing() -> void:
	var stage := Stage.new()
	stage.silent = false
	root.add_child(stage)
	for piece in 3:
		Options.values.piece = piece
		stage.state = "battle"
		_check(await _until(func() -> bool: return is_instance_valid(stage.deck) and stage.deck._piece.id == Pieces.LIST[piece].id and stage.deck.now() > 0.05, 10.0), "%s plays" % Pieces.LIST[piece].name)
		_check(stage.deck.heard == "battle" and _in_step(stage.deck), "from the present state")
	_check(await _until(func() -> bool: return stage.get_children().filter(func(node: Node) -> bool: return node is Deck).size() == 1), "the others are gone")
	stage.shelf = {}
	for piece in [2, 1, 2, 0, 1]: # Faster than the loader.
		Options.values.piece = piece
		await process_frame
	_check(await _until(func() -> bool: return is_instance_valid(stage.deck) and stage.deck._piece.id == "b" and stage._asked.is_empty(), 10.0) and stage.shelf.size() == 3, "steps quickly through all")
	Options.values.piece = 3
	stage.music(2)
	await process_frame
	await process_frame
	_check(stage.deck == null and stage.old.level == 2, "the music before the trial")
	Options.values.piece = 1
	await process_frame
	await process_frame
	_check(stage.old.level == -1 and stage.deck and stage.deck.heard == "battle", "and back at once, from the shelf")
	Options.values.piece = 0
	stage.free()
	Stage.settle()
