extends RefCounted
## Persistent player profile, run history, easter-egg codex, and awards store.

const SCHEMA_VERSION := 1
const DEFAULT_PATH := "user://glyph_siege_profile.json"
const DEFAULT_CHASSIS := "弓"
const CODEX_GLYPHS: Array[String] = ["奶奶", "熙", "区", "雨", "鸡", "回", "闪"]

const AWARD_ROUND_TRIP := "有来有回"
const AWARD_FLASH_DOOR := "闪现过门"
const AWARD_FEE_TYCOON := "医药费大户"
const AWARD_CODEX_COMPLETE := "全彩蛋制霸"
const FEE_TYCOON_COINS := 264 # 3 x 88 医药费

var save_path: String = DEFAULT_PATH
var schema_version: int = SCHEMA_VERSION
var preferences: Dictionary = {}
var totals: Dictionary = {}
var chassis: Dictionary = {}
var codex: Dictionary = {}
var awards: Dictionary = {}


func _init(path: String = DEFAULT_PATH) -> void:
	init(path)


func init(path: String = DEFAULT_PATH) -> void:
	var clean := path.strip_edges()
	save_path = clean if not clean.is_empty() else DEFAULT_PATH
	reset()


func reset() -> void:
	schema_version = SCHEMA_VERSION
	preferences = _default_preferences()
	totals = _default_totals()
	chassis = {}
	codex = {}
	for glyph in CODEX_GLYPHS:
		codex[glyph] = _default_codex_entry()
	awards = {}


func load_from_disk() -> bool:
	reset()
	var abs_path := _resolve_path(save_path)
	if abs_path.is_empty() or not FileAccess.file_exists(abs_path):
		return false
	var file := FileAccess.open(abs_path, FileAccess.READ)
	if file == null:
		return false
	var raw_text := file.get_as_text()
	file.close()
	if raw_text.strip_edges().is_empty():
		return false
	var parser := JSON.new()
	if parser.parse(raw_text) != OK:
		return false
	if not (parser.data is Dictionary):
		return false
	return _apply_dict(parser.data)


func save_to_disk() -> Error:
	var abs_path := _resolve_path(save_path)
	if abs_path.is_empty():
		return ERR_INVALID_PARAMETER
	var dir_path := abs_path.get_base_dir()
	if not dir_path.is_empty() and not DirAccess.dir_exists_absolute(dir_path):
		var mk_err := DirAccess.make_dir_recursive_absolute(dir_path)
		if mk_err != OK:
			return mk_err
	var tmp_path := abs_path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var payload := JSON.stringify(to_dict(), "\t", true) + "\n"
	file.store_string(payload)
	file.flush()
	var write_err := file.get_error()
	file.close()
	if write_err != OK:
		DirAccess.remove_absolute(tmp_path)
		return write_err
	var rename_err := DirAccess.rename_absolute(tmp_path, abs_path)
	if rename_err != OK:
		DirAccess.remove_absolute(tmp_path)
		return rename_err
	return OK


func record_run(summary: Dictionary) -> Array[String]:
	var glyph := str(summary.get("chassis", "")).strip_edges()
	if glyph.is_empty():
		glyph = str(preferences.get("last_chassis", DEFAULT_CHASSIS)).strip_edges()
	if glyph.is_empty():
		glyph = DEFAULT_CHASSIS

	var survival_sec := 0.0
	if summary.has("elapsed"):
		survival_sec = maxf(0.0, _to_float(summary.get("elapsed"), 0.0))
	elif summary.has("duration"):
		survival_sec = maxf(0.0, _to_float(summary.get("duration"), 0.0))

	var won := bool(summary.get("won", false))
	var kills := maxi(0, _to_int(summary.get("kills"), 0))
	var coins := maxi(0, _to_int(summary.get("coins"), 0))

	totals["runs"] = int(totals["runs"]) + 1
	if won:
		totals["wins"] = int(totals["wins"]) + 1
	totals["kills"] = int(totals["kills"]) + kills
	totals["coins"] = int(totals["coins"]) + coins
	totals["best_run_coins"] = maxi(int(totals["best_run_coins"]), coins)
	totals["best_survival_sec"] = maxf(float(totals["best_survival_sec"]), survival_sec)
	totals["best_run_kills"] = maxi(int(totals["best_run_kills"]), kills)

	var c := _ensure_chassis(glyph)
	c["runs"] = int(c["runs"]) + 1
	if won:
		c["wins"] = int(c["wins"]) + 1
	c["kills"] = int(c["kills"]) + kills
	c["best_survival_sec"] = maxf(float(c["best_survival_sec"]), survival_sec)
	c["best_kills"] = maxi(int(c["best_kills"]), kills)
	c["best_coins"] = maxi(int(c["best_coins"]), coins)

	preferences["last_chassis"] = glyph

	var newly_unlocked: Array[String] = []
	var run_awards: Variant = summary.get("awards", [])
	if run_awards is Array or run_awards is PackedStringArray:
		for item in run_awards:
			var title := str(item).strip_edges()
			if not title.is_empty() and unlock_award(title):
				newly_unlocked.append(title)

	if int(totals["coins"]) >= FEE_TYCOON_COINS and not awards.has(AWARD_FEE_TYCOON):
		if unlock_award(AWARD_FEE_TYCOON):
			newly_unlocked.append(AWARD_FEE_TYCOON)

	if _is_codex_complete() and not awards.has(AWARD_CODEX_COMPLETE):
		if unlock_award(AWARD_CODEX_COMPLETE):
			newly_unlocked.append(AWARD_CODEX_COMPLETE)

	return newly_unlocked


func mark_seen(glyph: String) -> bool:
	var key := glyph.strip_edges()
	if key.is_empty():
		return false
	var entry := _ensure_codex(key)
	var is_new := int(entry["seen"]) == 0
	entry["seen"] = int(entry["seen"]) + 1
	if str(entry["first_seen_utc"]).is_empty():
		entry["first_seen_utc"] = _utc_now()
	return is_new


func mark_defeated(glyph: String) -> bool:
	var key := glyph.strip_edges()
	if key.is_empty():
		return false
	var entry := _ensure_codex(key)
	var prev_defeated := int(entry["defeated"])
	var next_defeated := prev_defeated + 1
	entry["defeated"] = next_defeated
	if int(entry["seen"]) < next_defeated:
		entry["seen"] = next_defeated
	if str(entry["first_seen_utc"]).is_empty():
		entry["first_seen_utc"] = _utc_now()
	if not awards.has(AWARD_CODEX_COMPLETE) and _is_codex_complete():
		unlock_award(AWARD_CODEX_COMPLETE)
	return prev_defeated == 0


func unlock_award(title: String) -> bool:
	var key := title.strip_edges()
	if key.is_empty():
		return false
	if awards.has(key):
		var entry: Dictionary = awards[key]
		entry["count"] = maxi(1, int(entry.get("count", 1))) + 1
		if str(entry.get("unlocked_utc", "")).is_empty():
			entry["unlocked_utc"] = _utc_now()
		return false
	awards[key] = {
		"unlocked_utc": _utc_now(),
		"count": 1,
	}
	return true


func codex_progress() -> Dictionary:
	var discovered := 0
	var defeated := 0
	var total := codex.size()
	for glyph in codex:
		var entry: Dictionary = codex[glyph]
		if int(entry.get("seen", 0)) > 0:
			discovered += 1
		if int(entry.get("defeated", 0)) > 0:
			defeated += 1
	var ratio := float(defeated) / float(total) if total > 0 else 0.0
	return {
		"discovered": discovered,
		"defeated": defeated,
		"total": total,
		"ratio": ratio,
	}


func get_chassis_stats(glyph: String) -> Dictionary:
	var key := glyph.strip_edges()
	if chassis.has(key):
		return (chassis[key] as Dictionary).duplicate(true)
	return _default_chassis_entry()


func get_summary() -> Dictionary:
	var runs := int(totals.get("runs", 0))
	var wins := int(totals.get("wins", 0))
	var award_titles: Array[String] = []
	for key in awards.keys():
		award_titles.append(str(key))
	award_titles.sort()
	return {
		"schema_version": schema_version,
		"preferences": preferences.duplicate(true),
		"totals": totals.duplicate(true),
		"win_rate": float(wins) / float(runs) if runs > 0 else 0.0,
		"chassis": chassis.duplicate(true),
		"codex": codex.duplicate(true),
		"codex_progress": codex_progress(),
		"awards": awards.duplicate(true),
		"award_count": awards.size(),
		"award_titles": award_titles,
	}


func to_dict() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"preferences": preferences.duplicate(true),
		"totals": totals.duplicate(true),
		"chassis": chassis.duplicate(true),
		"codex": codex.duplicate(true),
		"awards": awards.duplicate(true),
	}


func _apply_dict(raw: Dictionary) -> bool:
	var version := _to_int(raw.get("schema_version"), 0)
	var data := _migrate_v0(raw) if version < 1 else raw
	schema_version = SCHEMA_VERSION

	# Preferences
	var raw_prefs: Variant = data.get("preferences", {})
	if raw_prefs is Dictionary:
		preferences["muted"] = bool(raw_prefs.get("muted", false))
		preferences["fx_enabled"] = bool(raw_prefs.get("fx_enabled", true))
		var last := str(raw_prefs.get("last_chassis", DEFAULT_CHASSIS)).strip_edges()
		preferences["last_chassis"] = last if not last.is_empty() else DEFAULT_CHASSIS

	# Totals
	var raw_totals: Variant = data.get("totals", {})
	if raw_totals is Dictionary:
		totals["runs"] = maxi(0, _to_int(raw_totals.get("runs"), 0))
		totals["wins"] = maxi(0, _to_int(raw_totals.get("wins"), 0))
		totals["kills"] = maxi(0, _to_int(raw_totals.get("kills"), 0))
		totals["coins"] = maxi(0, _to_int(raw_totals.get("coins"), 0))
		totals["best_run_coins"] = maxi(0, _to_int(raw_totals.get("best_run_coins"), 0))
		totals["best_survival_sec"] = maxf(0.0, _to_float(raw_totals.get("best_survival_sec"), 0.0))
		totals["best_run_kills"] = maxi(0, _to_int(raw_totals.get("best_run_kills"), 0))

	# Chassis
	var raw_chassis: Variant = data.get("chassis", {})
	if raw_chassis is Dictionary:
		for key in raw_chassis:
			var glyph := str(key).strip_edges()
			var entry: Variant = raw_chassis[key]
			if glyph.is_empty() or not (entry is Dictionary):
				continue
			var c := _ensure_chassis(glyph)
			c["runs"] = maxi(0, _to_int(entry.get("runs"), 0))
			c["wins"] = maxi(0, _to_int(entry.get("wins"), 0))
			c["kills"] = maxi(0, _to_int(entry.get("kills"), 0))
			var best_sec: Variant = entry.get("best_survival_sec", entry.get("best_time", 0.0))
			c["best_survival_sec"] = maxf(0.0, _to_float(best_sec, 0.0))
			c["best_kills"] = maxi(0, _to_int(entry.get("best_kills"), 0))
			c["best_coins"] = maxi(0, _to_int(entry.get("best_coins"), 0))

	# Codex
	var raw_codex: Variant = data.get("codex", {})
	if raw_codex is Dictionary:
		for key in raw_codex:
			var glyph := str(key).strip_edges()
			if glyph.is_empty():
				continue
			var entry := _ensure_codex(glyph)
			var val: Variant = raw_codex[key]
			if val is Dictionary:
				var seen_raw: Variant = val.get("seen", 0)
				var def_raw: Variant = val.get("defeated", 0)
				var seen_count := 1 if (seen_raw is bool and seen_raw) else maxi(0, _to_int(seen_raw, 0))
				var def_count := 1 if (def_raw is bool and def_raw) else maxi(0, _to_int(def_raw, 0))
				entry["defeated"] = def_count
				entry["seen"] = maxi(seen_count, def_count)
				entry["first_seen_utc"] = str(val.get("first_seen_utc", "")).strip_edges()
			elif val is bool:
				entry["seen"] = 1 if val else 0
				entry["defeated"] = 0
			elif val is int or val is float:
				entry["seen"] = maxi(0, int(val))
				entry["defeated"] = 0

	# Awards
	var raw_awards: Variant = data.get("awards", {})
	if raw_awards is Dictionary:
		for key in raw_awards:
			var title := str(key).strip_edges()
			if title.is_empty():
				continue
			var val: Variant = raw_awards[key]
			if val is Dictionary:
				awards[title] = {
					"unlocked_utc": str(val.get("unlocked_utc", "")).strip_edges(),
					"count": maxi(1, _to_int(val.get("count"), 1)),
				}
			elif val is bool and val:
				awards[title] = {"unlocked_utc": "", "count": 1}
			elif val is int or val is float:
				if int(val) > 0:
					awards[title] = {"unlocked_utc": "", "count": int(val)}
			elif val is String:
				awards[title] = {"unlocked_utc": val.strip_edges(), "count": 1}
	elif raw_awards is Array:
		for item in raw_awards:
			var title := str(item).strip_edges()
			if not title.is_empty() and not awards.has(title):
				awards[title] = {"unlocked_utc": "", "count": 1}

	return true


func _migrate_v0(raw: Dictionary) -> Dictionary:
	var migrated := {
		"schema_version": SCHEMA_VERSION,
		"preferences": _default_preferences(),
		"totals": _default_totals(),
		"chassis": {},
		"codex": {},
		"awards": {},
	}

	# Preferences: nested or legacy flat top-level keys
	if raw.get("preferences") is Dictionary:
		var p: Dictionary = raw["preferences"]
		migrated["preferences"]["muted"] = bool(p.get("muted", false))
		migrated["preferences"]["fx_enabled"] = bool(p.get("fx_enabled", true))
		migrated["preferences"]["last_chassis"] = str(p.get("last_chassis", p.get("selected", DEFAULT_CHASSIS)))
	else:
		if raw.has("muted"):
			migrated["preferences"]["muted"] = bool(raw.get("muted", false))
		if raw.has("fx_enabled"):
			migrated["preferences"]["fx_enabled"] = bool(raw.get("fx_enabled", true))
		if raw.has("last_chassis") or raw.has("selected"):
			migrated["preferences"]["last_chassis"] = str(raw.get("last_chassis", raw.get("selected", DEFAULT_CHASSIS)))

	# Totals: nested or legacy flat top-level keys
	if raw.get("totals") is Dictionary:
		migrated["totals"] = (raw["totals"] as Dictionary).duplicate(true)
	else:
		for field in ["runs", "wins", "kills", "coins", "best_run_coins", "best_survival_sec", "best_run_kills"]:
			if raw.has(field):
				migrated["totals"][field] = raw[field]
		if not raw.has("best_survival_sec") and raw.has("best_time"):
			migrated["totals"]["best_survival_sec"] = raw["best_time"]

	if raw.get("chassis") is Dictionary:
		migrated["chassis"] = (raw["chassis"] as Dictionary).duplicate(true)
	if raw.get("codex") is Dictionary:
		migrated["codex"] = (raw["codex"] as Dictionary).duplicate(true)
	if raw.get("awards") is Dictionary or raw.get("awards") is Array:
		migrated["awards"] = raw["awards"]

	return migrated


func _is_codex_complete() -> bool:
	for glyph in CODEX_GLYPHS:
		if not codex.has(glyph):
			return false
		var entry: Dictionary = codex[glyph]
		if int(entry.get("defeated", 0)) <= 0:
			return false
	return true


func _ensure_chassis(glyph: String) -> Dictionary:
	if not chassis.has(glyph):
		chassis[glyph] = _default_chassis_entry()
	return chassis[glyph]


func _ensure_codex(glyph: String) -> Dictionary:
	if not codex.has(glyph):
		codex[glyph] = _default_codex_entry()
	return codex[glyph]


static func _default_preferences() -> Dictionary:
	return {
		"muted": false,
		"fx_enabled": true,
		"last_chassis": DEFAULT_CHASSIS,
	}


static func _default_totals() -> Dictionary:
	return {
		"runs": 0,
		"wins": 0,
		"kills": 0,
		"coins": 0,
		"best_run_coins": 0,
		"best_survival_sec": 0.0,
		"best_run_kills": 0,
	}


static func _default_chassis_entry() -> Dictionary:
	return {
		"runs": 0,
		"wins": 0,
		"kills": 0,
		"best_survival_sec": 0.0,
		"best_kills": 0,
		"best_coins": 0,
	}


static func _default_codex_entry() -> Dictionary:
	return {
		"seen": 0,
		"defeated": 0,
		"first_seen_utc": "",
	}


static func _resolve_path(path: String) -> String:
	var clean := path.strip_edges()
	if clean.is_empty():
		return ""
	return ProjectSettings.globalize_path(clean)


static func _utc_now() -> String:
	return Time.get_datetime_string_from_system(true) + "Z"


static func _to_int(value: Variant, fallback: int) -> int:
	if value is int:
		return value
	if value is float:
		return int(value)
	if value is String and value.is_valid_int():
		return value.to_int()
	return fallback


static func _to_float(value: Variant, fallback: float) -> float:
	if value is float:
		return value
	if value is int:
		return float(value)
	if value is String and value.is_valid_float():
		return value.to_float()
	return fallback
