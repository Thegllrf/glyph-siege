extends SceneTree
## godot --headless --path game -s res://level/test_level.gd

const Track := preload("res://level/track.gd")
const Bar := preload("res://level/bar.gd")
const STATS := ["damage", "interval", "speed", "heal", "magnet", "core_heal", "charge", "edict"]
var failures := 0
var _heard: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)


func _run() -> void:
	_curve()
	_signal()
	_refusals()
	_cards()
	for i in 400:
		if failures == 0:
			_random_run(i)
	await _bar()
	print("Level checks: %d failures" % failures)
	quit(1 if failures else 0)


## Kills as measured with the bots: about 110 in round 1 and 3200 before round 10.
func _curve() -> void:
	var track := Track.new()
	for i in 110:
		track.gain(1)
	_check(track.pending == 2, "Two choices in round 1, not %d" % track.pending)
	for i in 3090:
		track.gain(1)
	_check(track.pending >= 20 and track.pending <= 26, "Two or three choices a round, not %d in all" % track.pending)
	var last := 0
	for i in 40:
		_check(track.next_xp() > last, "Every level costs more than the last")
		last = track.next_xp()
		track.gain(last - track.xp)


func _signal() -> void:
	var track := Track.new()
	_heard.clear()
	track.levelled.connect(func(level: int) -> void: _heard.append([level, track.pending, track.xp]))
	track.gain(track.next_xp() - 1)
	track.gain(0)
	track.gain(-50)
	_check(_heard.is_empty() and track.xp == track.next_xp() - 1 and track.level == 1, "No level before the full cost")
	track.gain(1)
	_check(_heard == [[2, 1, 0]], "The last point brings the level")
	var next := track.next_xp()
	track.gain(next + (next + Track.COST_STEP) + 5)
	_check(_heard == [[2, 1, 0], [4, 3, 5]], "One gain of two levels: one signal, two more choices, the rest is kept")


func _refusals() -> void:
	var track := Track.new()
	track.take("speed")
	_check(track.rank("speed") == 0 and track.pending == 0, "No upgrade without a pending choice")
	track.gain(2000)
	var before := track.pending
	track.take("nothing")
	_check(track.pending == before, "An unknown card costs nothing")
	var most: int = Track.CARDS.damage.max
	for i in most + 1:
		track.take("damage")
	_check(track.rank("damage") == most and track.pending == before - most, "No rank above the maximum, and no choice lost")
	_check(track.bonus("nothing") == 0.0 and track.rank("nothing") == 0, "Unknown names count as nothing")


func _cards() -> void:
	var glyphs := {}
	var titles := {}
	for id: String in Track.CARDS:
		var card: Dictionary = Track.CARDS[id]
		glyphs[card.glyph] = true
		titles[card.title] = true
		_check(card.stat in STATS and card.glyph.length() == 1 and card.title.length() == 2, "Card " + id)
	_check(glyphs.size() == Track.CARDS.size() and titles.size() == Track.CARDS.size(), "Cards look different")
	for stat: String in STATS:
		_check(Track.CARDS.values().any(func(card: Dictionary) -> bool: return card.stat == stat and card.has("max")), "A card for " + stat)


## The first number in a card's text, a percentage as a share.
func _number(text: String) -> float:
	var found := RegEx.create_from_string("([0-9.]+)(%?)").search(text)
	return found.get_string(1).to_float() * (0.01 if found.get_string(2) else 1.0)


func _random_run(number: int) -> void:
	var track := Track.new()
	var chance := RandomNumberGenerator.new()
	chance.seed = number
	var taken := 0
	var limit := 0
	for id: String in Track.CARDS:
		limit += Track.CARDS[id].get("max", 0)
	# The first runs go on until long after the last card with a maximum is gone.
	for step in 90 if number < 100 else 15:
		track.gain(chance.randi_range(1, 400))
		# A broken rule can leave a choice pending for ever, so the first failure ends the run.
		while track.pending > 0 and failures == 0:
			var hurt := chance.randf() < 0.4
			var state := chance.state
			var hand := track.deal(chance, hurt)
			chance.state = state
			_check(hand == track.deal(chance, hurt), "The same generator state gives the same hand")
			_check(hand.size() == 3, "Three cards")
			var seen := {}
			var spares := 0
			var open := 0
			for id: String in Track.CARDS:
				var card: Dictionary = Track.CARDS[id]
				open += int(card.has("max") and track.rank(id) < card.max and (hurt or id != "heal"))
			for face: Dictionary in hand:
				var card: Dictionary = Track.CARDS[face.id]
				seen[face.id] = true
				spares += int(not card.has("max"))
				_check(face.keys() == ["id", "glyph", "title", "detail", "status", "enabled"] and face.enabled, "Card format")
				_check(track.rank(face.id) < card.get("max", INF), "No card at its maximum rank")
				_check(hurt or card.stat != "heal", "No healing without damage")
				_check(face.detail.length() <= 16 and not "\n" in face.detail, "Short text: " + face.detail)
				if card.has("max"):
					_check(face.status == "等级 %d / %d" % [track.rank(face.id), card.max], "Status shows the rank")
			_check(seen.size() == 3, "Three different cards")
			_check(spares == maxi(0, 3 - open), "Small cards only fill the gaps")
			var pick: Dictionary = hand[chance.randi_range(0, 2)]
			var stat: String = Track.CARDS[pick.id].stat
			var old := {}
			for each: String in STATS:
				old[each] = track.bonus(each)
			var pending := track.pending
			track.take(pick.id)
			taken += 1
			_check(track.pending == pending - 1, "One choice used")
			for each: String in STATS:
				var change: float = track.bonus(each) - old[each]
				_check(is_equal_approx(change, _number(pick.detail)) if each == stat else change == 0.0, "%s changes %s by %f" % [pick.detail, each, change])
		_check(track.level - 1 == taken and track.xp < track.next_xp(), "Choices match the levels")
		if track.level > 60:
			break
	var ranks := 0
	for id: String in Track.CARDS:
		_check(track.rank(id) <= Track.CARDS[id].get("max", INF), "Rank of %s within its maximum" % id)
		ranks += track.rank(id)
	_check(ranks == taken, "Every choice became one rank")
	_check(track.bonus("damage") <= 1.0 and track.bonus("interval") < 0.25, "Shots stay within the balance")
	if number < 100:
		_check(taken > limit, "Long runs use up all cards")


func _bar() -> void:
	var bar := Bar.new()
	root.add_child(bar)
	await process_frame
	bar.watch(null)
	_check(not bar.visible, "Hidden without a track")
	var track := Track.new()
	bar.watch(track)
	_check(bar.visible and bar._shown == 1.0 and bar.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Starts empty and lets clicks through")
	_check(Bar.BOX == Rect2(38, 872, 377, 14) and Bar.BOX.encloses(Bar.TROUGH), "Agreed place")
	track.gain(Track.FIRST_COST / 2)
	bar._process(0.1)
	_check(bar._shown > 1.0 and bar._shown < 1.5 and bar._flash == 0.0, "Follows smoothly")
	track.gain(2 * Track.FIRST_COST + Track.COST_STEP)
	var flashes := 0
	for i in 180:
		var before: float = bar._flash
		bar._process(1.0 / 60)
		flashes += int(bar._flash > before)
	_check(bar._shown == bar._goal() and int(bar._shown) == track.level and track.level == 3, "Arrives at the true value")
	_check(flashes >= 1 and bar._flash == 0.0, "Lights up at a new level, then calms down")
	# A new run brings a new track.
	bar.watch(Track.new())
	_check(bar._shown == 1.0, "A new track starts at once")
	await process_frame
	bar.queue_free()
	await process_frame
