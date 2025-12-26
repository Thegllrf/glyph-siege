extends SceneTree
## godot --headless --path game -s res://five/test_five.gd

const Wheel := preload("res://five/wheel.gd")
const Wuxing := preload("res://wuxing/wuxing.gd")
const Elements := preload("res://phases/elements.gd")
const Catalog := preload("res://items/catalog.gd")
var failures := 0
var _changes := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)


func _run() -> void:
	_cycles()
	_fates()
	_every_mix()
	_stats()
	_counter()
	_selling()
	_turning()
	_services()
	_texts()
	print("Element checks: %d failures" % failures)
	quit(1 if failures else 0)


func _cycles() -> void:
	_check(Wheel.GLYPHS == Elements.GLYPHS, "The order of the other files")
	for i in 5:
		_check(Wuxing.GENERATES[Wheel.GLYPHS[i]] == Wheel.GLYPHS[Wheel.FEEDS[i]], "相生 of " + Wheel.GLYPHS[i])
		_check(Wuxing.COUNTERS[Wheel.GLYPHS[i]] == Wheel.GLYPHS[Wheel.BEATS[i]], "相克 of " + Wheel.GLYPHS[i])
		_check(Catalog.KEYS.has(Wheel.GIVES[i][0]), "A stat that the items know")


func _is(counts: Array, kind: int, title: String, lead := -1, second := -1) -> void:
	var fate := Wheel.read(counts)
	_check(fate.kind == kind and fate.lead == lead and fate.second == second and Wheel.title(fate) == title,
		"%s: %s %s, not %s" % [counts, Wheel.title(fate), fate, title])


func _fates() -> void:
	_is([0, 0, 0, 0, 0], Wheel.NONE, "未成形")
	_is([0, 0, 0, 9, 0], Wheel.NONE, "未成形")
	_is([0, 0, 0, 10, 0], Wheel.SINGLE, "单行 · 火", 3)
	_is([1, 2, 1, 5, 1], Wheel.SINGLE, "单行 · 火", 3)
	_is([2, 2, 2, 2, 2], Wheel.WHOLE, "混元")
	_is([1, 2, 2, 2, 3], Wheel.WHOLE, "混元")
	_is([4, 3, 2, 2, 2], Wheel.CLASH, "相冲 · 金克木", 0, 1) # Over 30% is too much for 混元,
	_is([3, 3, 3, 2, 0], Wheel.FLOW, "金生水 · 寒锋", 2, 0) # and nothing may be missing.
	_is([0, 4, 1, 5, 0], Wheel.FLOW, "木生火 · 薪火", 3, 1)
	_is([0, 6, 0, 5, 0], Wheel.FLOW, "木生火 · 薪火", 1, 3)
	_is([5, 0, 4, 1, 0], Wheel.FLOW, "金生水 · 寒锋", 0, 2)
	_is([0, 0, 6, 5, 0], Wheel.CLASH, "相冲 · 水克火", 2, 3)
	_is([0, 0, 5, 6, 0], Wheel.CLASH, "相冲 · 水克火", 3, 2)
	# Equal counts: 相生 before 相冲, the fed one leads, in 相冲 the one that beats.
	_is([0, 5, 0, 5, 0], Wheel.FLOW, "木生火 · 薪火", 3, 1)
	_is([0, 0, 5, 5, 0], Wheel.CLASH, "相冲 · 水克火", 2, 3)
	_is([4, 4, 4, 0, 0], Wheel.FLOW, "金生水 · 寒锋", 2, 0)
	_is([4, 3, 3, 0, 0], Wheel.FLOW, "金生水 · 寒锋", 0, 2)
	_check(not Wheel.read([0, 0, 0, 29, 0]).strong and Wheel.read([0, 0, 0, 30, 0]).strong, "Stronger from 30 on")


## All mixes up to 14 tokens and many larger ones have exactly one sensible 命格.
func _every_mix() -> void:
	var chance := RandomNumberGenerator.new()
	chance.seed = 5
	var mixes := []
	for a in 15:
		for b in 15 - a:
			for c in 15 - a - b:
				for d in 15 - a - b - c:
					mixes.append([a, b, c, d, chance.randi_range(0, 14 - a - b - c - d)])
	for i in 3000:
		mixes.append(range(5).map(func(_each: int) -> int: return chance.randi_range(0, 30)))
	for counts: Array in mixes:
		var fate := Wheel.read(counts)
		var total: int = counts.reduce(func(sum: int, each: int) -> int: return sum + each, 0)
		_check((fate.kind == Wheel.NONE) == (total < Wheel.FORMED), "Formed from 10 tokens on: %s" % [counts])
		_check((fate.lead >= 0) == (fate.kind in [Wheel.SINGLE, Wheel.FLOW, Wheel.CLASH]), "Lead of %s" % [counts])
		_check((fate.second >= 0) == (fate.kind in [Wheel.FLOW, Wheel.CLASH]), "Second of %s" % [counts])
		if fate.lead >= 0:
			_check(counts[fate.lead] == counts.max(), "The most numerous leads: %s" % [counts])
		if fate.second >= 0:
			var related: Array = Wheel.FEEDS if fate.kind == Wheel.FLOW else Wheel.BEATS
			_check(related[fate.lead] == fate.second or related[fate.second] == fate.lead, "Related: %s" % [counts])
			for i in 5:
				_check(i == fate.lead or counts[i] <= counts[fate.second], "The two largest: %s" % [counts])
		var stats := Wheel.stats_of(counts)
		for i in 5:
			_check(stats[Wheel.GIVES[i][0]] >= 0 and (counts[i] > 0 or stats[Wheel.GIVES[i][0]] == 0), "Stats of %s" % [counts])
		if failures > 5:
			return


func _stats() -> void:
	_check(Wheel.stats_of([1, 1, 1, 1, 1]) == {"damage": 0.02, "max_hp": 0.0, "speed": 0.01, "rate": 0.02, "core_max": 3.0}, "One of each")
	_check(Wheel.stats_of([0, 5, 0, 0, 0]).max_hp == 1 and Wheel.stats_of([0, 4, 0, 0, 0]).max_hp == 0, "Five 木 for one health")
	var single := Wheel.stats_of([0, 0, 0, 10, 0])
	_check(is_equal_approx(single.rate, 0.26), "单行: 30% more")
	_check(is_equal_approx(Wheel.stats_of([0, 0, 0, 40, 0]).rate, 1.12), "单行 with many: 40% more")
	var flow := Wheel.stats_of([0, 10, 1, 10, 0])
	_check(is_equal_approx(flow.rate, 0.24) and flow.max_hp == 2 and is_equal_approx(flow.speed, 0.01), "相生: both 20% more, no other")
	_check(is_equal_approx(Wheel.stats_of([0, 12, 1, 10, 0]).rate, 0.24), "相生: also the second")
	var clash := Wheel.stats_of([0, 0, 10, 9, 0])
	_check(is_equal_approx(clash.speed, 0.08) and is_equal_approx(clash.rate, 0.18), "相冲: only the leading one loses")
	_check(is_equal_approx(Wheel.stats_of([5, 5, 5, 5, 5]).damage, 0.125), "混元: all 25% more")
	# The instance says the same as the static rule.
	var wheel := Wheel.new()
	wheel.gain(3, 10)
	_check(wheel.stats() == single and wheel.fate() == Wheel.read([0, 0, 0, 10, 0]), "Same rule")


func _counter() -> void:
	var water := Wheel.read([0, 0, 12, 0, 0])
	_check(Wheel.against(water, "火") == Wheel.COUNTER and Wheel.against(water, "水") == 1 and Wheel.against(water, "土") == 1 and Wheel.against(water, "") == 1, "水 beats 火, nothing else, without a penalty")
	for counts: Array in [[0, 0, 5, 0, 0], [4, 4, 4, 4, 4]]:
		for glyph: String in Wheel.GLYPHS:
			_check(Wheel.against(Wheel.read(counts), glyph) == 1, "No leading element, no bonus")


func _selling() -> void:
	var wheel := Wheel.new()
	_changes = 0
	wheel.changed.connect(func() -> void: _changes += 1)
	_check(wheel.sell(0) == 0 and wheel.sell(-1) == 0 and wheel.sell(5, true) == 0 and _changes == 0, "Nothing to sell")
	wheel.gain(9)
	wheel.gain(0, 0)
	wheel.gain(0, -3)
	_check(wheel.held == [0, 0, 0, 0, 0] and _changes == 0, "Nothing gained")
	wheel.gain(0, 20)
	wheel.gain(1, 2)
	_check(wheel.sell(0) == Wheel.PRICE and wheel.price(0) == 12 and wheel.price(1) == Wheel.PRICE, "Only the same element gets cheaper")
	_check(wheel.held == [19, 2, 0, 0, 0] and _changes == 3, "One sold")
	var expected := 0
	for i in 19:
		expected += roundi(Wheel.PRICE * maxf(0.5, 0.95 - 0.05 * i))
	_check(wheel.sell(0, true) == expected and wheel.held[0] == 0 and wheel.price(0) == 7 and _changes == 4, "All sold")
	wheel.restock()
	_check(wheel.price(0) == Wheel.PRICE and wheel.held[1] == 2, "Prices recover, tokens stay")
	wheel.restock(3)
	_check(wheel.price(0) == Wheel.PRICE + 3 * Wheel.PRICE_STEP, "Later rounds pay more")


func _turning() -> void:
	var wheel := Wheel.new()
	wheel.gain(1, 6)
	wheel.gain(2, 5)
	_check(Wheel.title(wheel.fate()) == "水生木 · 春汛", "Before")
	_check(wheel.turn(1, 4) == 4 and wheel.held == [0, 2, 5, 4, 0], "木 becomes 火")
	_check(wheel.turn(1, 9) == 2 and wheel.turn(1, 9) == 0 and wheel.turn(7, 1) == 0 and wheel.turn(2, -1) == 0, "Not more than there is")
	for from in 5:
		var ring := Wheel.new()
		ring.gain(from, 3)
		var at := from
		for step in 5:
			ring.turn(at, 3)
			at = Wheel.FEEDS[at]
		_check(at == from and ring.held[from] == 3, "Five turns lead back")


func _services() -> void:
	var wheel := Wheel.new()
	wheel.gain(3, 5)
	wheel.restock(2)
	var price := wheel.turn_price()
	_check(wheel.pay_turn(3) == Wheel.TURN and wheel.held == [0, 0, 0, 2, 3], "One turn moves three")
	_check(wheel.turn_price() == price + Wheel.TURN_STEP, "The next one costs more")
	_check(wheel.pay_turn(3) == 2 and wheel.pay_turn(3) == 0 and wheel.turn_price() == price + 2 * Wheel.TURN_STEP, "or what is left")
	_check(wheel.call_price() == Wheel.CALL_PRICE + 2 * Wheel.CALL_STEP, "Calling costs more in later rounds")
	_check(not wheel.call_in(5) and wheel.called == -1 and wheel.call_in(2) and not wheel.call_in(1) and wheel.called == 2, "One call in a break")
	price = wheel.price(4)
	wheel.bonus = 3
	_check(wheel.price(4) == price + 3 and wheel.sell(4) == price + 3, "Items raise the price")
	wheel.restock(3)
	_check(wheel.called == -1 and wheel.turn_price() == Wheel.TURN_PRICE, "Everything starts again in the next break")


func _texts() -> void:
	_check(Wheel.outcome([0, 5, 0, 5, 0], [0, 5, 0, 4, 0]) == "命格变成「未成形」，射速 +12% → +8%", "A sale: " + Wheel.outcome([0, 5, 0, 5, 0], [0, 5, 0, 4, 0]))
	_check(Wheel.outcome([0, 0, 0, 20, 5], [0, 0, 0, 20, 4]) == "命格不变，核心耐久 +15 → +12", "Another: " + Wheel.outcome([0, 0, 0, 20, 5], [0, 0, 0, 20, 4]))
	for counts: Array in [[0, 0, 0, 0, 0], [0, 0, 0, 12, 0], [0, 6, 0, 6, 0], [0, 0, 6, 5, 0], [9, 9, 9, 9, 9]]:
		var fate := Wheel.read(counts)
		var text := Wheel.effect(fate)
		_check(text.length() <= 30 and (fate.kind == Wheel.NONE or "%d%%" % roundi(Wheel.odds(fate) * 100) in text), "Effect: " + text)
	_check("−20%" in Wheel.effect(Wheel.read([0, 0, 6, 5, 0])) and "木火 +20%" in Wheel.effect(Wheel.read([0, 6, 0, 6, 0])), "Shares in the text")
