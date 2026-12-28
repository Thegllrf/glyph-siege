# `game/save`

`store.gd` reads and writes the files that the game really uses: `progress.json` and `settings.json` in `user://` (the folder `glyph-siege`). `setup/options.gd` calls it, `test_store.gd` tests it. `strokes/book.gd` keeps a file of its own with the same functions, `strokes.json`: the ink and the eight strokes.

## The game that waits (`game/last`)

`run.json` holds the siege that was not finished, `zaozi_run.json` the run of 造字. `last/slot.gd` writes, reads and deletes such a file: version, checksum, the state as base64 of `var_to_bytes`, the version before it as `.bak`. A file that is damaged, or that names a mech, item or card which the game does not know, is renamed to `run.old.json`, and the title is as without one.

- `last/keeper.gd` writes in every break and after everything done in the shop, never in a fight.
- `last/state.gd` takes every plain variable of the scripts listed in `owners()`. **A new variable there is saved by itself.** Add a line for a new object with a state of its own, or for something that lies on the board between two rounds.
- **Raise `VERSION` in `last/last.gd`** when an old variable means something else, or when a siege of the version before should not go on. Players then lose the one siege that waits. A new variable, item or number needs no new version: what the file does not have keeps the value of a new game.
- `python3 -I tools/play_on.py GODOT --chassis=馬 --tier=2` plays a siege twice, once without a stop and once with a new process after every break, and compares every line. Run it after changes to anything in the siege. `--wild` also calls, turns, locks and changes the mech, `--dump=FROM:TO` prints all values between two ticks to find what differs.
- One siege brings its ink only once: `strokes.json` knows the number of the last one and what it got (`game`, `given`).
- `deeds.json` (`finale/deeds.gd`) adds up how often 雨 became a 鸡, 奶奶 blew up and so on, for the report. A siege is added when it is over, so one that is left for good does not count.

The rest of this page describes `profile.gd`, a module from the first round that the game does not load yet.

# Persistent Profile, Codex & Awards Store

Pure `RefCounted` JSON persistence module (`res://save/profile.gd`) for player preferences, cumulative/per-chassis run records, the 7-entry easter-egg codex, and unlockable awards.

## Schema (`SCHEMA_VERSION = 1`)

Default location: `user://glyph_siege_profile.json` (pass a custom path to `Profile.new(path)` or `profile.init(path)` for isolated tests).

```json
{
  "schema_version": 1,
  "preferences": {
    "muted": false,
    "fx_enabled": true,
    "last_chassis": "弓"
  },
  "totals": {
    "runs": 0,
    "wins": 0,
    "kills": 0,
    "coins": 0,
    "best_run_coins": 0,
    "best_survival_sec": 0.0,
    "best_run_kills": 0
  },
  "chassis": {
    "弓": {
      "runs": 0,
      "wins": 0,
      "kills": 0,
      "best_survival_sec": 0.0,
      "best_kills": 0,
      "best_coins": 0
    }
  },
  "codex": {
    "奶奶": { "seen": 0, "defeated": 0, "first_seen_utc": "" },
    "熙":   { "seen": 0, "defeated": 0, "first_seen_utc": "" },
    "区":   { "seen": 0, "defeated": 0, "first_seen_utc": "" },
    "雨":   { "seen": 0, "defeated": 0, "first_seen_utc": "" },
    "鸡":   { "seen": 0, "defeated": 0, "first_seen_utc": "" },
    "回":   { "seen": 0, "defeated": 0, "first_seen_utc": "" },
    "闪":   { "seen": 0, "defeated": 0, "first_seen_utc": "" }
  },
  "awards": {
    "有来有回": { "unlocked_utc": "2026-12-26T03:30:00Z", "count": 1 }
  }
}
```

### Automatic Rules & Fault Tolerance
- **Atomic writes**: `save_to_disk()` writes to `<path>.tmp`, flushes, and renames over `<path>` so interrupted writes cannot corrupt an existing save.
- **Graceful recovery**: `load_from_disk()` returns `false` with clean defaults on missing, empty, truncated, or non-dictionary JSON (no errors/crashes).
- **Legacy v0 migration**: Files without `schema_version` (or `< 1`) with flat top-level fields (`muted`, `selected`, `runs`, `best_time`, boolean codex values, or array awards) are migrated in memory to v1.
- **Dynamic chassis & codex**: Any chassis glyph (`弓`, `光`, `火`, `車`, `馬`, `炮`, …) and any future codex glyph are accepted dynamically.
- **Auto-unlocked awards**:
  - `全彩蛋制霸`: unlocked automatically when all 7 canonical codex glyphs (`奶奶`, `熙`, `区`, `雨`, `鸡`, `回`, `闪`) have `defeated > 0`.
  - `医药费大户`: unlocked automatically in `record_run()` once `totals.coins >= 264` (3 × 88 医药费).

## Integration Guide

### `game/core/main.gd`

```gdscript
const Profile := preload("res://save/profile.gd")
var profile := Profile.new()

func _ready() -> void:
	profile.load_from_disk()
	muted = profile.preferences["muted"]
	selected = profile.preferences["last_chassis"]
	# ... existing setup ...

func _select_chassis(glyph: String) -> void:
	# ... after updating selected ...
	profile.preferences["last_chassis"] = selected
	profile.save_to_disk()

func _action(action: String) -> void:
	# In "sound":
	profile.preferences["muted"] = muted
	profile.save_to_disk()

func _rare_arrived(unit: Node3D, glyph: String, number: int) -> void:
	profile.mark_seen(glyph)
	# ...

func _change_form(glyph: String) -> void:
	profile.mark_seen(glyph) # e.g. "区", "鸡"
	# ...

func _rare_left(glyph: String, killed: bool, at: Vector3) -> void:
	if killed:
		# Note: defeating 熙->区 or 雨->鸡 can mark both shell and second form
		profile.mark_defeated(glyph)
	# ...

func _end(won: bool) -> void:
	var newly_unlocked := profile.record_run({
		"chassis": run.chassis,
		"duration": duration,
		"elapsed": run.elapsed,
		"won": won,
		"kills": run.kills,
		"coins": run.coins,
		"awards": run_awards, # e.g. ["有来有回", "闪现过门"]
	})
	profile.save_to_disk()
	# Pass newly_unlocked / profile.get_summary() to run/hud for result screen display
```

### `game/round/hud.gd`

Read a snapshot via `profile.get_summary()` (deep-copied, safe for UI):

- **Result screen**: display newly unlocked award titles returned by `record_run()`, plus personal best indicators against `summary.chassis[run.chassis].best_survival_sec` / `best_kills`.
- **Title / Codex overlay**: render `summary.codex_progress` (`discovered`, `defeated`, `total`, `ratio`), iterate `Profile.CODEX_GLYPHS` against `summary.codex[glyph]`, and list `summary.award_titles`.

## Running Tests

```sh
HOME=/tmp/godot-home /Applications/Godot-4.5.2.app/Contents/MacOS/Godot \
  --headless --path game --import --log-file /tmp/godot-save-import.log
HOME=/tmp/godot-home /Applications/Godot-4.5.2.app/Contents/MacOS/Godot \
  --headless --fixed-fps 60 --path game -s res://save/test_profile.gd \
  --log-file /tmp/godot-save-test.log
```
