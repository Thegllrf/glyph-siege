extends SceneTree
## Headless unit tests for res://save/profile.gd.

const Profile := preload("res://save/profile.gd")

var failures := 0
var checks := 0
var _tmp_dir := ""


func _initialize() -> void:
	_test.call_deferred()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		push_error("FAIL: " + what)
		failures += 1


func _make_temp_dir() -> String:
	var base := OS.get_temp_dir()
	var name := "glyph_siege_save_test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var full := base.path_join(name)
	var err := DirAccess.make_dir_recursive_absolute(full)
	check(err == OK, "Create isolated temp directory")
	return full


func _write_raw(path: String, content: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	check(f != null, "Write fixture " + path.get_file())
	if f != null:
		f.store_string(content)
		f.close()


func _cleanup_temp_dir(dir_path: String) -> void:
	if dir_path.is_empty() or not DirAccess.dir_exists_absolute(dir_path):
		return
	var d := DirAccess.open(dir_path)
	if d != null:
		d.list_dir_begin()
		var entry := d.get_next()
		while not entry.is_empty():
			if entry != "." and entry != "..":
				var child := dir_path.path_join(entry)
				if d.current_is_dir():
					_cleanup_temp_dir(child)
				else:
					DirAccess.remove_absolute(child)
			entry = d.get_next()
		d.list_dir_end()
	DirAccess.remove_absolute(dir_path)


func _test() -> void:
	_tmp_dir = _make_temp_dir()

	_test_defaults_and_missing_file()
	_test_record_run_and_chassis()
	_test_codex_and_completion_award()
	_test_awards_dedup_and_summary()
	_test_atomic_save_and_reload()
	_test_corrupted_and_invalid_json()
	_test_v0_migration()
	_test_reset_and_reinit()

	_cleanup_temp_dir(_tmp_dir)
	check(not DirAccess.dir_exists_absolute(_tmp_dir), "Temp directory fully cleaned up")

	print("SAVE_PROFILE ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)


func _test_defaults_and_missing_file() -> void:
	var path := _tmp_dir.path_join("missing.json")
	var p := Profile.new(path)
	check(p.save_path == path, "Custom save_path stored")
	check(p.schema_version == Profile.SCHEMA_VERSION, "Schema version is 1")
	check(p.preferences["muted"] == false, "Default muted is false")
	check(p.preferences["fx_enabled"] == true, "Default fx_enabled is true")
	check(p.preferences["last_chassis"] == "弓", "Default last_chassis is 弓")
	check(p.totals["runs"] == 0 and p.totals["wins"] == 0 and p.totals["kills"] == 0 and p.totals["coins"] == 0, "Default totals zeroed")
	check(p.totals["best_run_coins"] == 0 and is_equal_approx(p.totals["best_survival_sec"], 0.0) and p.totals["best_run_kills"] == 0, "Default bests zeroed")
	check(p.chassis.is_empty(), "Default chassis dict empty")
	check(p.codex.size() == 7, "Default codex has 7 entries")
	for glyph in Profile.CODEX_GLYPHS:
		check(p.codex.has(glyph), "Codex seeds " + glyph)
		check(p.codex[glyph]["seen"] == 0 and p.codex[glyph]["defeated"] == 0 and p.codex[glyph]["first_seen_utc"] == "", "Codex entry zeroed for " + glyph)
	var prog := p.codex_progress()
	check(prog["discovered"] == 0 and prog["defeated"] == 0 and prog["total"] == 7 and is_equal_approx(prog["ratio"], 0.0), "Default codex_progress zeroed")
	check(p.load_from_disk() == false, "Missing file load returns false cleanly")
	check(p.preferences["last_chassis"] == "弓" and p.codex.size() == 7, "Clean defaults preserved on missing file")


func _test_record_run_and_chassis() -> void:
	var p := Profile.new(_tmp_dir.path_join("runs.json"))

	# Run 1: 弓 victory
	var unlocked1 := p.record_run({
		"chassis": "弓",
		"duration": 60,
		"elapsed": 60.0,
		"won": true,
		"kills": 14,
		"coins": 88,
		"awards": ["有来有回"],
	})
	check(unlocked1 == ["有来有回"], "Run 1 returns newly unlocked 有来有回")
	check(p.totals["runs"] == 1 and p.totals["wins"] == 1 and p.totals["kills"] == 14 and p.totals["coins"] == 88, "Totals after run 1")
	check(p.totals["best_run_coins"] == 88 and is_equal_approx(p.totals["best_survival_sec"], 60.0) and p.totals["best_run_kills"] == 14, "Bests after run 1")
	check(p.chassis["弓"]["runs"] == 1 and p.chassis["弓"]["wins"] == 1 and p.chassis["弓"]["best_kills"] == 14 and p.chassis["弓"]["best_coins"] == 88, "Chassis 弓 after run 1")

	# Run 2: 光 partial survival + duplicate award + new award
	var unlocked2 := p.record_run({
		"chassis": "光",
		"duration": 180,
		"elapsed": 112.5,
		"won": false,
		"kills": 31,
		"coins": 88,
		"awards": ["有来有回", "闪现过门"],
	})
	check(unlocked2 == ["闪现过门"], "Run 2 returns only newly unlocked 闪现过门")
	check(p.awards["有来有回"]["count"] == 2, "Duplicate run award increments count")
	check(p.preferences["last_chassis"] == "光", "last_chassis tracks 光")
	check(p.totals["runs"] == 2 and p.totals["wins"] == 1 and p.totals["kills"] == 45 and p.totals["coins"] == 176, "Totals after run 2")
	check(is_equal_approx(p.totals["best_survival_sec"], 112.5) and p.totals["best_run_kills"] == 31, "Bests after run 2")

	# Run 3: 火 victory -> hits 264 total coins -> auto-unlocks 医药费大户
	var unlocked3 := p.record_run({
		"chassis": "火",
		"duration": 180,
		"elapsed": 180.0,
		"won": true,
		"kills": 55,
		"coins": 88,
	})
	check(unlocked3 == ["医药费大户"], "Run 3 auto-unlocks 医药费大户 at 264 cumulative coins")
	check(p.chassis["火"]["wins"] == 1 and is_equal_approx(p.chassis["火"]["best_survival_sec"], 180.0), "Chassis 火 recorded")

	# Run 4: future dynamic chassis 車 (using duration fallback when elapsed omitted)
	var unlocked4 := p.record_run({
		"chassis": "車",
		"duration": 45,
		"won": false,
		"kills": 9,
		"coins": 0,
	})
	check(unlocked4.is_empty(), "Run 4 unlocks no new awards")
	check(p.chassis.has("車") and p.chassis["車"]["runs"] == 1 and is_equal_approx(p.chassis["車"]["best_survival_sec"], 45.0), "Dynamic chassis 車 recorded")

	# Run 5: 弓 again with lower survival but higher kills & coins -> monotonic per-chassis bests
	p.record_run({
		"chassis": "弓",
		"duration": 60,
		"elapsed": 30.0,
		"won": false,
		"kills": 22,
		"coins": 176,
	})
	var bow: Dictionary = p.chassis["弓"]
	check(bow["runs"] == 2 and bow["wins"] == 1 and bow["kills"] == 36, "Chassis 弓 cumulative stats updated")
	check(is_equal_approx(bow["best_survival_sec"], 60.0), "Chassis 弓 best_survival_sec kept higher 60.0")
	check(bow["best_kills"] == 22 and bow["best_coins"] == 176, "Chassis 弓 best_kills and best_coins raised")
	check(p.totals["best_run_coins"] == 176, "Totals best_run_coins raised to 176")


func _test_codex_and_completion_award() -> void:
	var p := Profile.new(_tmp_dir.path_join("codex.json"))

	check(p.mark_seen("奶奶") == true, "First mark_seen(奶奶) returns true")
	check(p.mark_seen("奶奶") == false, "Second mark_seen(奶奶) returns false")
	check(p.codex["奶奶"]["seen"] == 2 and not p.codex["奶奶"]["first_seen_utc"].is_empty(), "Seen count and UTC timestamp recorded")
	check(p.mark_defeated("奶奶") == true, "First mark_defeated(奶奶) returns true")
	check(p.mark_defeated("奶奶") == false, "Second mark_defeated(奶奶) returns false")
	check(p.codex["奶奶"]["defeated"] == 2 and p.codex["奶奶"]["seen"] == 2, "Defeat does not undercount seen")

	# mark_defeated without prior mark_seen auto-marks seen + timestamp
	check(p.mark_defeated("熙") == true, "mark_defeated(熙) returns true")
	check(p.codex["熙"]["seen"] == 1 and p.codex["熙"]["defeated"] == 1 and not p.codex["熙"]["first_seen_utc"].is_empty(), "mark_defeated auto-marks seen")

	for glyph in ["区", "雨", "鸡", "回"]:
		check(p.mark_defeated(glyph) == true, "Defeated " + glyph)
	check(not p.awards.has(Profile.AWARD_CODEX_COMPLETE), "全彩蛋制霸 not unlocked before 7th defeat")

	var mid := p.codex_progress()
	check(mid["discovered"] == 6 and mid["defeated"] == 6 and mid["total"] == 7, "6/7 codex progress accurate")

	check(p.mark_defeated("闪") == true, "7th defeat (闪) returns true")
	check(p.awards.has(Profile.AWARD_CODEX_COMPLETE), "全彩蛋制霸 auto-unlocked when all 7 defeated")
	check(p.awards[Profile.AWARD_CODEX_COMPLETE]["count"] == 1, "全彩蛋制霸 count is 1")

	var done := p.codex_progress()
	check(done["discovered"] == 7 and done["defeated"] == 7 and done["total"] == 7 and is_equal_approx(done["ratio"], 1.0), "7/7 codex progress ratio 1.0")

	# Repeat defeat should not re-trigger 全彩蛋制霸 count
	check(p.mark_defeated("闪") == false, "Repeat defeat of 闪 returns false")
	check(p.awards[Profile.AWARD_CODEX_COMPLETE]["count"] == 1, "全彩蛋制霸 count stays 1 on repeat defeat")

	# Dynamic fallback codex entry
	check(p.mark_seen("龙") == true, "Dynamic codex glyph seen")
	check(p.mark_defeated("龙") == true, "Dynamic codex glyph defeated")
	check(p.codex.has("龙") and p.codex["龙"]["seen"] == 1 and p.codex["龙"]["defeated"] == 1, "Dynamic codex glyph tracked")
	check(p.mark_seen("") == false and p.mark_defeated("   ") == false, "Empty codex glyph rejected")


func _test_awards_dedup_and_summary() -> void:
	var p := Profile.new(_tmp_dir.path_join("awards.json"))
	check(p.unlock_award("有来有回") == true, "First unlock_award(有来有回) returns true")
	var first_ts: String = p.awards["有来有回"]["unlocked_utc"]
	check(not first_ts.is_empty() and first_ts.ends_with("Z"), "Award unlock timestamp is UTC ISO-8601")
	check(p.unlock_award("有来有回") == false, "Second unlock_award(有来有回) returns false")
	check(p.awards["有来有回"]["count"] == 2 and p.awards["有来有回"]["unlocked_utc"] == first_ts, "Dedup increments count and preserves first timestamp")
	check(p.unlock_award("  ") == false and p.awards.size() == 1, "Blank award title ignored")

	p.record_run({"chassis": "光", "elapsed": 60.0, "won": true, "kills": 10, "coins": 0})
	var summary := p.get_summary()
	check(summary["schema_version"] == 1 and is_equal_approx(summary["win_rate"], 1.0), "Summary includes schema_version and win_rate")
	check(summary["award_count"] == 1 and summary["award_titles"] == ["有来有回"], "Summary includes award metadata")
	# Mutating summary must not mutate internal state
	summary["totals"]["kills"] = 9999
	summary["preferences"]["muted"] = true
	check(p.totals["kills"] == 10 and p.preferences["muted"] == false, "get_summary returns deep-copied data")


func _test_atomic_save_and_reload() -> void:
	var nested_path := _tmp_dir.path_join("sub").path_join("profile.json")
	var p := Profile.new(nested_path)
	p.preferences["muted"] = true
	p.preferences["fx_enabled"] = false
	p.record_run({
		"chassis": "火",
		"duration": 180,
		"elapsed": 144.25,
		"won": false,
		"kills": 42,
		"coins": 88,
		"awards": ["有来有回", "闪现过门"],
	})
	p.mark_seen("奶奶")
	p.mark_defeated("鸡")

	check(p.save_to_disk() == OK, "Initial atomic save_to_disk succeeds")
	check(FileAccess.file_exists(nested_path), "Target save file created")
	check(not FileAccess.file_exists(nested_path + ".tmp"), "No leftover .tmp file after first save")

	# Second save overwrites cleanly
	p.record_run({"chassis": "馬", "duration": 60, "elapsed": 60.0, "won": true, "kills": 18, "coins": 0})
	check(p.save_to_disk() == OK, "Overwrite atomic save_to_disk succeeds")
	check(not FileAccess.file_exists(nested_path + ".tmp"), "No leftover .tmp file after overwrite")

	var loaded := Profile.new(nested_path)
	check(loaded.load_from_disk() == true, "Reload from disk returns true")
	check(loaded.preferences["muted"] == true and loaded.preferences["fx_enabled"] == false and loaded.preferences["last_chassis"] == "馬", "Preferences roundtripped")
	check(loaded.totals["runs"] == 2 and loaded.totals["wins"] == 1 and loaded.totals["kills"] == 60 and loaded.totals["coins"] == 88, "Totals roundtripped")
	check(is_equal_approx(loaded.totals["best_survival_sec"], 144.25) and loaded.totals["best_run_kills"] == 42 and loaded.totals["best_run_coins"] == 88, "Bests roundtripped")
	check(loaded.chassis["火"]["kills"] == 42 and loaded.chassis["馬"]["wins"] == 1, "Chassis dict roundtripped")
	check(loaded.codex["奶奶"]["seen"] == 1 and loaded.codex["鸡"]["defeated"] == 1, "Codex roundtripped")
	check(loaded.awards.has("有来有回") and loaded.awards.has("闪现过门"), "Awards roundtripped")


func _test_corrupted_and_invalid_json() -> void:
	var bad_cases := {
		"truncated.json": "{\"schema_version\": 1, \"totals\": {\"runs\": 3",
		"empty.json": "",
		"whitespace.json": "   \n\t  ",
		"array.json": "[1, 2, 3]",
		"string.json": "\"not a dict\"",
		"number.json": "42",
		"null.json": "null",
	}
	for filename in bad_cases:
		var path := _tmp_dir.path_join(filename)
		_write_raw(path, bad_cases[filename])
		var p := Profile.new(path)
		p.totals["runs"] = 99
		check(p.load_from_disk() == false, "Corrupted/invalid " + filename + " returns false")
		check(p.totals["runs"] == 0 and p.codex.size() == 7 and p.preferences["last_chassis"] == "弓", "Clean fallback after " + filename)

	# Valid JSON dict with wrong nested field types should recover safely without crashing
	var malformed_path := _tmp_dir.path_join("wrong_types.json")
	_write_raw(malformed_path, "{\"schema_version\": 1, \"preferences\": 123, \"totals\": \"bad\", \"chassis\": [], \"codex\": 42, \"awards\": \"oops\"}")
	var p2 := Profile.new(malformed_path)
	check(p2.load_from_disk() == true, "Malformed nested types handled gracefully")
	check(p2.totals["runs"] == 0 and p2.preferences["fx_enabled"] == true and p2.codex.size() == 7 and p2.awards.is_empty(), "Malformed nested fields fall back to clean defaults")


func _test_v0_migration() -> void:
	var v0_path := _tmp_dir.path_join("legacy_v0.json")
	var v0_json := JSON.stringify({
		"muted": true,
		"selected": "光",
		"runs": 4,
		"wins": 2,
		"kills": 75,
		"coins": 176,
		"best_time": 180.0,
		"chassis": {
			"光": {"runs": 4, "wins": 2, "kills": 75, "best_time": 180.0, "best_kills": 29, "best_coins": 88},
		},
		"codex": {
			"奶奶": true,
			"熙": {"seen": true, "defeated": true},
		},
		"awards": ["有来有回", "闪现过门"],
	})
	_write_raw(v0_path, v0_json)

	var p := Profile.new(v0_path)
	check(p.load_from_disk() == true, "Legacy v0 file loads and migrates")
	check(p.schema_version == 1, "Migrated schema_version upgraded to 1")
	check(p.preferences["muted"] == true and p.preferences["fx_enabled"] == true and p.preferences["last_chassis"] == "光", "v0 preferences migrated")
	check(p.totals["runs"] == 4 and p.totals["wins"] == 2 and p.totals["kills"] == 75 and p.totals["coins"] == 176 and is_equal_approx(p.totals["best_survival_sec"], 180.0), "v0 totals migrated")
	check(p.chassis["光"]["runs"] == 4 and is_equal_approx(p.chassis["光"]["best_survival_sec"], 180.0) and p.chassis["光"]["best_kills"] == 29, "v0 chassis migrated")
	check(p.codex.size() == 7 and p.codex["奶奶"]["seen"] == 1 and p.codex["奶奶"]["defeated"] == 0, "v0 bool codex migrated and 7 entries ensured")
	check(p.codex["熙"]["seen"] == 1 and p.codex["熙"]["defeated"] == 1, "v0 dict codex migrated")
	check(p.awards.has("有来有回") and p.awards["有来有回"]["count"] == 1 and p.awards.has("闪现过门"), "v0 array awards migrated")

	# Saving migrated profile upgrades file on disk to v1
	check(p.save_to_disk() == OK, "Save migrated v1 profile")
	var p2 := Profile.new(v0_path)
	check(p2.load_from_disk() == true and p2.totals["kills"] == 75 and p2.awards.has("有来有回"), "Migrated v1 file reloads cleanly")


func _test_reset_and_reinit() -> void:
	var path1 := _tmp_dir.path_join("reset1.json")
	var path2 := _tmp_dir.path_join("reset2.json")
	var p := Profile.new(path1)
	p.record_run({"chassis": "炮", "elapsed": 30.0, "won": true, "kills": 5, "coins": 88, "awards": ["有来有回"]})
	p.mark_defeated("奶奶")
	p.reset()
	check(p.save_path == path1 and p.totals["runs"] == 0 and p.chassis.is_empty() and p.awards.is_empty() and p.codex["奶奶"]["seen"] == 0, "reset clears state while preserving save_path")
	p.init(path2)
	check(p.save_path == path2 and p.totals["runs"] == 0, "init switches save_path and resets")
