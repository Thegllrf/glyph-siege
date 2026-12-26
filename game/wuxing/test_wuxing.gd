extends SceneTree
## Headless verification for the Five-Element (五行) engine and HUD badge.
## Run: godot --headless --fixed-fps 60 --path game -s res://wuxing/test_wuxing.gd

const Wuxing := preload("res://wuxing/wuxing.gd")
const WuxingBadge := preload("res://wuxing/wuxing_badge.gd")

var failures := 0
var checks := 0


func _initialize() -> void:
	_test.call_deferred()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		push_error(what)
		failures += 1


func _test() -> void:
	_test_cycles_and_multipliers()
	_test_colors_and_affinities()
	_test_hit()
	_test_switching_cooldown_and_resonance()
	await _test_pause_freeze_and_expiry()
	_test_damage_rounding_and_begin_reset()
	await _test_badge_lifecycle()
	print("WUXING ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)


func _test_cycles_and_multipliers() -> void:
	check(Wuxing.ELEMENTS == ["木", "火", "土", "金", "水"], "Generative cycle order")
	var gen_pairs := [["木", "火"], ["火", "土"], ["土", "金"], ["金", "水"], ["水", "木"]]
	for pair in gen_pairs:
		check(Wuxing.is_generating(pair[0], pair[1]), "相生 %s→%s" % [pair[0], pair[1]])
		check(not Wuxing.is_generating(pair[1], pair[0]), "Reverse not 相生 %s→%s" % [pair[1], pair[0]])
		check(Wuxing.next_generating(pair[0]) == pair[1], "next_generating %s" % pair[0])
	check(Wuxing.next_generating("风") == "", "Invalid next_generating returns empty")
	check(not Wuxing.is_generating("", ""), "Empty strings not generating")
	check(not Wuxing.is_generating("金", "金"), "Self not generating")

	var counter_pairs := [["金", "木"], ["木", "土"], ["土", "水"], ["水", "火"], ["火", "金"]]
	for pair in counter_pairs:
		var atk: String = pair[0]
		var def: String = pair[1]
		check(Wuxing.is_countering(atk, def), "相克 %s克%s" % [atk, def])
		check(not Wuxing.is_countering(def, atk), "Reverse not 相克 %s克%s" % [def, atk])
		check(is_equal_approx(Wuxing.damage_multiplier(atk, def), 1.35), "Counter multiplier %s→%s" % [atk, def])
		check(is_equal_approx(Wuxing.damage_multiplier(def, atk), 0.85), "Resist multiplier %s→%s" % [def, atk])
	for el in Wuxing.ELEMENTS:
		check(not Wuxing.is_countering(el, el), "Self not countering " + el)
		check(is_equal_approx(Wuxing.damage_multiplier(el, el), 1.0), "Self neutral " + el)
		var nxt := Wuxing.next_generating(el)
		check(is_equal_approx(Wuxing.damage_multiplier(el, nxt), 1.0), "Generative neutral %s→%s" % [el, nxt])
		check(is_equal_approx(Wuxing.damage_multiplier(nxt, el), 1.0), "Reverse generative neutral %s→%s" % [nxt, el])
	check(is_equal_approx(Wuxing.damage_multiplier("金", ""), 1.0), "Neutral vs empty affinity")
	check(is_equal_approx(Wuxing.damage_multiplier("风", "木"), 1.0), "Invalid attacker neutral")


func _test_colors_and_affinities() -> void:
	var seen_colors: Dictionary = {}
	for el in Wuxing.ELEMENTS:
		var col := Wuxing.element_color(el)
		check(col.a > 0.99, "Opaque color for " + el)
		var key := col.to_html(false)
		check(not seen_colors.has(key), "Distinct color for " + el)
		seen_colors[key] = el
	check(Wuxing.element_color("风") == Wuxing.FALLBACK_COLOR, "Unknown element uses fallback color")

	var glyphs := ["口", "刀", "甲", "奶奶", "熙", "区", "雨", "鸡", "回", "闪"]
	var covered: Dictionary = {}
	for glyph in glyphs:
		var aff := Wuxing.enemy_affinity(glyph)
		check(aff in Wuxing.ELEMENTS, "Valid affinity for " + glyph)
		check(Wuxing.enemy_affinity(glyph) == aff, "Deterministic affinity for " + glyph)
		covered[aff] = true
	check(covered.size() == 5, "Enemy affinities cover all 5 elements")
	check(Wuxing.enemy_affinity("未知") == "", "Unknown enemy glyph is neutral")


func _test_hit() -> void:
	for glyph in Wuxing.ELEMENTS:
		check(Wuxing.element_of(glyph) == glyph, "Element of " + glyph)
	check(Wuxing.element_of("炎") == "火" and Wuxing.element_of("森") == "木", "Elite elements")
	check(Wuxing.element_of("甲") == "土", "element_of covers the older enemies")
	for glyph in ["尸", "死", "車", "未知", ""]:
		check(Wuxing.element_of(glyph) == "", "No element for '%s'" % glyph)

	# Rows attack, columns defend, order 金木水火土: + counters, - is countered.
	var order := ["金", "木", "水", "火", "土"]
	var table := ["0+0-0", "-000+", "000+-", "+0-00", "0-+00"]
	var expected := {"0": [1, 2, 3], "+": [2, 3, 5], "-": [1, 1, 2]}
	for a in 5:
		for d in 5:
			for base in [1, 2, 3]:
				var want: int = expected[table[a][d]][base - 1]
				var got := Wuxing.hit(base, order[a], order[d])
				check(got == want, "hit(%d, %s, %s) = %d, expected %d" % [base, order[a], order[d], got, want])
	for base in [1, 2, 3]:
		for pair in [["", ""], ["", "木"], ["金", ""], ["风", "木"], ["金", "尸"], ["火", "炎"]]:
			check(Wuxing.hit(base, pair[0], pair[1]) == base, "Neutral hit %s on '%s' to '%s'" % [base, pair[0], pair[1]])
	for base in range(1, 41):
		var strong := Wuxing.hit(base, "水", "火")
		var weak := Wuxing.hit(base, "金", "火")
		check(strong > base and strong * 100 >= base * 135 and (strong - 1) * 100 < base * 135, "Counter rounds up at %d" % base)
		check(weak >= 1 and weak * 2 >= base and weak <= base, "At most two hits instead of one at %d" % base)
	for value in [0, -4]:
		check(Wuxing.hit(value, "金", "木") >= 1 and Wuxing.hit(value, "火", "水") == 1 and Wuxing.hit(value, "", "") == 1, "Never below 1")


func _test_switching_cooldown_and_resonance() -> void:
	var wx := Wuxing.new()
	var changed_events: Array = []
	var started_events: Array = []
	var ended_count := [0]
	wx.element_changed.connect(func(el: String, resonated: bool): changed_events.append([el, resonated]))
	wx.resonance_started.connect(func(pair: String, dur: float): started_events.append([pair, dur]))
	wx.resonance_ended.connect(func(): ended_count[0] += 1)

	check(wx.current == "金", "Default element is 金")
	check(is_equal_approx(wx.switch_cooldown, 1.2), "Default switch_cooldown")
	check(is_equal_approx(wx.resonance_duration, 4.0), "Default resonance_duration")
	check(is_equal_approx(wx.get_fire_interval_scale(), 1.0), "Idle fire interval scale")

	# Invalid element & same-element rejection
	check(not wx.switch_to(""), "Reject empty element")
	check(not wx.switch_to("风"), "Reject unknown element")
	check(not wx.switch_to("金"), "Reject switching to current element")
	check(not wx.cycle(0), "Reject zero-step cycle")
	check(changed_events.is_empty() and started_events.is_empty(), "Rejected switches emit nothing")
	check(is_equal_approx(wx.cooldown_remaining, 0.0), "Rejected switches do not start cooldown")

	# Generative switch via cycle(1): 金 → 水
	check(wx.cycle(1), "cycle(1) from 金 succeeds")
	check(wx.current == "水", "Active element becomes 水")
	check(is_equal_approx(wx.cooldown_remaining, 1.2), "Cooldown armed to 1.2s")
	check(is_equal_approx(wx.resonance_remaining, 4.0), "Resonance armed to 4.0s")
	check(wx.resonance_count == 1, "Resonance count incremented")
	check(wx.is_resonating(), "is_resonating true during buff")
	check(is_equal_approx(wx.get_fire_interval_scale(), 0.88), "Resonance fire interval scale 0.88")
	check(started_events.size() == 1 and started_events[0][0] == "金生水" and is_equal_approx(started_events[0][1], 4.0), "resonance_started emitted 金生水")
	check(changed_events.size() == 1 and changed_events[0] == ["水", true], "element_changed emitted (水, true)")

	# Cooldown enforcement
	check(not wx.switch_to("木"), "Blocked immediately by cooldown")
	check(not wx.cycle(1), "cycle(1) blocked by cooldown")
	wx.step(0.6)
	check(is_equal_approx(wx.cooldown_remaining, 0.6), "Half cooldown remaining")
	check(not wx.switch_to("木"), "Still blocked mid-cooldown")
	wx.step(0.6)
	check(is_equal_approx(wx.cooldown_remaining, 0.0), "Cooldown cleared at 1.2s")
	check(is_equal_approx(wx.resonance_remaining, 2.8), "Resonance ticked down to 2.8s")

	# Non-generating switch via cycle(-1): 水 → 金 (金生水, not 水生金)
	check(wx.cycle(-1), "cycle(-1) succeeds after cooldown")
	check(wx.current == "金", "Active element back to 金")
	check(started_events.size() == 1, "Non-generating switch does not emit resonance_started")
	check(wx.resonance_count == 1, "Resonance count unchanged on non-generating switch")
	check(changed_events.size() == 2 and changed_events[1] == ["金", false], "element_changed emitted (金, false)")

	# Step across remaining resonance duration
	wx.step(2.8)
	check(is_equal_approx(wx.resonance_remaining, 0.0), "Resonance expired")
	check(ended_count[0] == 1, "resonance_ended emitted once")
	check(is_equal_approx(wx.get_fire_interval_scale(), 1.0), "Fire interval scale restored after expiry")
	wx.step(1.0)
	check(ended_count[0] == 1, "resonance_ended does not re-emit")

	# Full 5-step cycle(1) loop all resonate
	wx.begin("木")
	var expected_order := ["火", "土", "金", "水", "木"]
	for expected in expected_order:
		check(wx.cycle(1) and wx.current == expected, "Generative cycle reaches " + expected)
		wx.step(1.2)
	check(wx.resonance_count == 5, "Full generative loop counts 5 resonances")
	wx.free()


func _test_pause_freeze_and_expiry() -> void:
	var wx := Wuxing.new()
	root.add_child(wx)
	var ended_count := [0]
	wx.resonance_ended.connect(func(): ended_count[0] += 1)
	check(wx.cycle(1), "Start resonance in tree")

	# Advance 6 physics frames unpaused
	for i in 6:
		await physics_frame
	var cd_before := wx.cooldown_remaining
	var res_before := wx.resonance_remaining
	check(cd_before < 1.2 and res_before < 4.0, "Physics frames tick timers when unpaused")

	# Freeze under pause (both live physics frames and direct calls)
	paused = true
	for i in 8:
		await physics_frame
	wx._physics_process(1.0)
	wx.step(1.0)
	check(is_equal_approx(wx.cooldown_remaining, cd_before), "Cooldown frozen while paused")
	check(is_equal_approx(wx.resonance_remaining, res_before), "Resonance frozen while paused")
	check(ended_count[0] == 0, "No resonance_ended while paused")
	paused = false

	# Step at fixed 60fps until resonance expires cleanly
	for i in 240:
		wx._physics_process(1.0 / 60.0)
	check(is_equal_approx(wx.cooldown_remaining, 0.0), "Cooldown cleared after unpaused ticks")
	check(is_equal_approx(wx.resonance_remaining, 0.0), "Resonance expired after 4.0s at 60fps")
	check(ended_count[0] == 1, "resonance_ended emitted cleanly after unpaused expiry")

	wx.queue_free()
	await process_frame


func _test_damage_rounding_and_begin_reset() -> void:
	var wx := Wuxing.new()
	wx.begin("金")
	# Without resonance: 金克木 (1.35), 火克金 (0.85), 金 vs 金 (1.0)
	check(is_equal_approx(wx.get_damage_multiplier("木"), 1.35), "Unboosted countering mult")
	check(is_equal_approx(wx.get_damage_multiplier("火"), 0.85), "Unboosted resisted mult")
	check(is_equal_approx(wx.get_damage_multiplier("金"), 1.0), "Unboosted neutral mult")
	check(wx.compute_damage(0, "火") == 1, "compute_damage clamps minimum to 1")
	check(wx.compute_damage(1, "火") == 1, "1 * 0.85 rounds to 1")
	check(wx.compute_damage(1, "木") == 1, "1 * 1.35 rounds to 1")
	check(wx.compute_damage(2, "木") == 3, "2 * 1.35 = 2.7 rounds to 3")
	check(wx.compute_damage(4, "火") == 3, "4 * 0.85 = 3.4 rounds to 3")

	# With resonance (金 → 水): 水克火 (1.35 * 1.15 = 1.5525), 土克水 (0.85 * 1.15 = 0.9775), 水 vs 水 (1.15)
	check(wx.switch_to("水"), "Trigger 金生水 resonance")
	check(is_equal_approx(wx.get_damage_multiplier("火"), 1.35 * 1.15), "Resonance + countering mult")
	check(is_equal_approx(wx.get_damage_multiplier("土"), 0.85 * 1.15), "Resonance + resisted mult")
	check(is_equal_approx(wx.get_damage_multiplier("水"), 1.15), "Resonance + neutral mult")
	check(wx.compute_damage(1, "火") == 2, "1 * 1.5525 rounds to 2")
	check(wx.compute_damage(10, "火") == 16, "10 * 1.5525 = 15.525 rounds to 16")
	check(wx.compute_damage(10, "土") == 10, "10 * 0.9775 = 9.775 rounds to 10")

	# begin() clean round reset
	wx.begin("木")
	check(wx.current == "木", "begin(木) sets active element")
	check(is_equal_approx(wx.cooldown_remaining, 0.0), "begin() clears cooldown")
	check(is_equal_approx(wx.resonance_remaining, 0.0), "begin() clears resonance timer")
	check(wx.resonance_count == 0, "begin() resets resonance_count")
	check(not wx.is_resonating(), "begin() clears resonating state")
	check(is_equal_approx(wx.get_fire_interval_scale(), 1.0), "begin() restores fire scale")

	wx.begin("无效")
	check(wx.current == "金", "begin() with invalid element falls back to 金")
	wx.begin()
	check(wx.current == "金", "begin() defaults to 金")
	wx.free()


func _test_badge_lifecycle() -> void:
	var wx := Wuxing.new()
	var badge := WuxingBadge.new()
	root.add_child(wx)
	root.add_child(badge)
	check(badge.custom_minimum_size == WuxingBadge.BASE_SIZE, "Badge minimum size")
	check(badge.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Badge ignores mouse")

	# Draw unbound first (headless safety check)
	badge.queue_redraw()
	await process_frame

	# Bind and draw idle, cooldown, resonance, and paused states
	badge.bind(wx)
	badge.queue_redraw()
	await process_frame

	check(wx.cycle(1), "Badge tracks generative switch")
	for i in 3:
		await process_frame
	paused = true
	await process_frame
	paused = false

	# Let cooldown and resonance expire and settle badge
	wx.step(4.5)
	await process_frame
	await process_frame

	# Resize and rebind/unbind cleanly
	badge.size = Vector2(200.0, 100.0)
	badge.bind(wx)
	badge.unbind()
	badge.queue_redraw()
	await process_frame

	badge.queue_free()
	wx.queue_free()
	await process_frame
	await process_frame
	check(not is_instance_valid(badge) and not is_instance_valid(wx), "Badge and engine freed cleanly")
