# Glyph Siege — C3 Performance Benchmark Harness (`game/bench/`)

Standalone Godot 4.5.2 stress-test and frame-time recording harness for lane **C3 (T27)**.

- Uses read-only models (`res://glyph/models/draw.glb`, `res://glyph/models/maw.glb`) and mirrors the `showcase/stage.gd` arena environment/lighting without modifying `project.godot`, `showcase/`, or `glyph/`.
- Explicitly separates **`static_showcase`** (stationary battlefield matching `stage.gd`) from **`live_combat`** (deterministic player patrol inside `±14`, oblique camera follow, `mobs` chase + neighbor separation, `0.36s` nearest-target firing with every-3rd-shot 3-target pierce, transient tracer/impact FX, and sustained respawn).
- Supports **`--merged`** runtime material-grouped mesh merging for `maw.glb` (`9 nodes / 53 surfaces` -> `1 node / 7 surfaces`, **-86.8%** surfaces per enemy) to preview batching impact before baking meshes.
- Automatically syncs viewport `content_scale_size` when `--resolution 1920x1080` or `--viewport=1920x1080` is supplied so the benchmark renders at true 1080p despite `project.godot`'s default `1600x900` stretch viewport.

## H+12 Target (from root `README.md`)

- **Target machine**: Windows x64, `1920x1080` (1080p), **`live_combat` with 60 enemies**, **30 seconds**, **average FPS >= 55** (fallback to 40 enemies if needed and record both).

---

## Quick Start CLI Commands

> **Fresh checkout note**: Run `--headless --import` once before CLI benchmarking if `game/.godot/imported/` has not been created yet (or open `game/project.godot` in Godot 4.5.2 once).

### Windows (PowerShell)

Set `$GODOT` to your Godot 4.5.2 console executable (e.g. `C:\Tools\Godot_v4.5.2-stable_win64_console.exe`):

```powershell
$GODOT = "C:\Tools\Godot_v4.5.2-stable_win64_console.exe"

# 0. One-time asset import on a fresh clone
& $GODOT --headless --import --path game

# 1. Full 1080p 30s suite (static 40/60 + combat 40/60 + combat 60 merged -> game/bench/REPORT.md)
& $GODOT --path game --resolution 1920x1080 res://bench/bench.tscn -- --suite --duration=30 --warmup=2 --json=res://bench/report.json

# 2. Individual 1080p 30s tiers
& $GODOT --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=static --enemies=40 --duration=30 --warmup=2
& $GODOT --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=static --enemies=60 --duration=30 --warmup=2
& $GODOT --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=combat --enemies=40 --duration=30 --warmup=2
& $GODOT --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=combat --enemies=60 --duration=30 --warmup=2
& $GODOT --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=combat --enemies=60 --merged --duration=30 --warmup=2
```

### macOS (zsh / bash)

```sh
GODOT="/Applications/Godot-4.5.2.app/Contents/MacOS/Godot"

# 0. One-time asset import on a fresh clone
"$GODOT" --headless --import --path game

# 1. Full 1080p 30s suite (writes game/bench/REPORT.md + optional JSON)
"$GODOT" --path game --resolution 1920x1080 res://bench/bench.tscn -- --suite --duration=30 --warmup=2 --json=res://bench/report.json

# 2. Individual 1080p 30s tiers
"$GODOT" --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=combat --enemies=40 --duration=30 --warmup=2
"$GODOT" --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=combat --enemies=60 --duration=30 --warmup=2
"$GODOT" --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=static --enemies=40 --duration=30 --warmup=2
"$GODOT" --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=combat --enemies=60 --merged --duration=30 --warmup=2

# 3. Headless smoke test (verifies script logic, mesh merge & CPU simulation only; NOT GPU FPS)
"$GODOT" --headless --path game res://bench/bench.tscn -- --suite --duration=2 --warmup=0.4
```

### Screenshot & Video Recording

```sh
# Capture a mid-run 1080p screenshot during 60-enemy live combat
"$GODOT" --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=combat --enemies=60 --duration=10 --capture-frame=res://bench/combat60.png --report=none

# Record a video via Godot built-in Movie Maker (non-realtime; do not use Movie Maker numbers for FPS!)
"$GODOT" --path game --resolution 1920x1080 --write-movie game/bench/combat60.avi --fixed-fps 60 res://bench/bench.tscn -- --mode=combat --enemies=60 --duration=10 --warmup=1 --report=none
```

### Interactive Editor Mode

Open `game/bench/bench.tscn` in Godot 4.5.2 and press **F6** (Run Current Scene).

- `1` / `2`: `static_showcase` 40 / 60 enemies
- `3` / `4`: `live_combat` 40 / 60 enemies
- `M`: toggle runtime merged enemy mesh (`raw` vs `merged`)
- `R`: restart sample window
- `S`: save current results to `game/bench/REPORT.md`
- `Esc`: quit

---

## CLI Options Summary

| Flag | Default | Description |
|---|---|---|
| `--mode=static\|combat` | `combat` | `static_showcase` vs `live_combat` |
| `--enemies=<N>` | `60` | Active enemy count (`40`, `60`, or custom) |
| `--merged[=true\|false]` | `false` | Merge `maw.glb` strokes by material in memory |
| `--suite[=core\|all]` | off | `core`: static 40/60 + combat 40/60 + combat 60 merged; `all` adds combat 40 merged |
| `--duration=<sec>` | `30` | Sample duration per scenario |
| `--warmup=<sec>` | `2.0` (`0.5` headless) | Unsampled warmup before recording |
| `--seed=<int>` | `3414` | Deterministic RNG seed |
| `--viewport=WxH` / `--1080p` | matches `--resolution` | Force viewport render resolution |
| `--vsync=off\|on` | `off` (CLI) | Disable VSync for uncapped FPS measurement |
| `--report=<path\|none>` | `res://bench/REPORT.md` in `--suite` | Markdown report output path |
| `--write-report` | off | Write `res://bench/REPORT.md` on single-scenario runs |
| `--json=<path>` | off | Write structured JSON output |
| `--capture-frame=<path>` | off | Save PNG frame mid-run (GPU display mode only) |
