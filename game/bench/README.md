# Glyph Siege — C3 Performance Benchmark Harness (`game/bench/`)

Standalone Godot 4.5.2 stress-test and frame-time recording harness for lane **C3 (T27)**, aligned with **0.2.0** batched `res://glyph/factory.gd` units and Wave 2/3 enemy mixes.

- Uses read-only models (`res://glyph/models/draw.glb`, `res://glyph/models/maw.glb`) and read-only 0.2.0 `res://glyph/factory.gd` (`弓`, `引`, `光`, `火`, `口`, `刀`, `甲`) without modifying `project.godot`, `showcase/`, `glyph/`, or any gameplay module.
- Explicitly separates **`static_showcase`** (stationary battlefield matching `stage.gd`) from **`live_combat`** (deterministic player patrol inside `±14`, oblique camera follow, `mobs` chase + neighbor separation, nearest-target firing with every-3rd-shot 3-target pierce, transient tracer/impact FX, and sustained respawn).
- Compares all three mesh pipelines side-by-side in console logs, JSON output, and `game/bench/REPORT.md`:
  - **`raw`** (`--mesh=raw`, default): unmerged `maw.glb` (`9 nodes / 53 surfaces` per enemy, dynamic shadows ON).
  - **`merged`** (`--mesh=merged` or `--merged`): runtime material-grouped `maw.glb` (`1 node / 7 surfaces` per enemy, **-86.8%** surfaces, dynamic shadows ON).
  - **`factory`** (`--mesh=factory` or `--factory`): actual 0.2.0 `res://glyph/factory.gd` batched units — selectable player chassis (`--chassis=引|光|火|弓`, default `引`, plus ASCII aliases `draw|light|fire|bow`) against a realistic Wave 2/3 enemy mix (**70% `口`, 20% `刀`, 10% `甲`**, averaging **6.1 armor surfaces + 1 unshaded `Skirt` shadow disc** per enemy with `cast_shadow = OFF`).
- Automatically syncs viewport `content_scale_size` when `--resolution 1920x1080`, `--viewport=1920x1080`, or `--1080p` is supplied so the benchmark renders at true 1080p despite `project.godot`'s default `1600x900` stretch viewport.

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

# 1. Full 0.2.0 1080p 30s comparison suite (static 40/60 + combat 40/60 raw/merged/factory -> game/bench/REPORT.md)
& $GODOT --path game --resolution 1920x1080 res://bench/bench.tscn -- --suite=all --duration=30 --warmup=2 --json=res://bench/report.json

# 2. 0.2.0 live factory combat tiers (selectable player chassis: 弓|引|光|火 or bow|draw|light|fire)
& $GODOT --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=combat --enemies=60 --mesh=factory --chassis=引 --duration=30 --warmup=2
& $GODOT --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=combat --enemies=60 --mesh=factory --chassis=弓 --duration=30 --warmup=2
& $GODOT --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=combat --enemies=60 --mesh=factory --chassis=光 --duration=30 --warmup=2
& $GODOT --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=combat --enemies=60 --mesh=factory --chassis=火 --duration=30 --warmup=2
& $GODOT --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=combat --enemies=40 --mesh=factory --duration=30 --warmup=2

# 3. Baseline raw vs merged tiers (100% backward compatible)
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

# 1. Full 0.2.0 1080p 30s comparison suite (writes game/bench/REPORT.md + optional JSON)
"$GODOT" --path game --resolution 1920x1080 res://bench/bench.tscn -- --suite=all --duration=30 --warmup=2 --json=res://bench/report.json

# 2. 0.2.0 factory combat with selectable player chassis (引, 弓, 光, 火)
"$GODOT" --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=combat --enemies=60 --mesh=factory --chassis=引 --duration=30 --warmup=2
"$GODOT" --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=combat --enemies=60 --mesh=factory --chassis=光 --duration=30 --warmup=2
"$GODOT" --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=combat --enemies=60 --mesh=factory --chassis=火 --duration=30 --warmup=2

# 3. Individual raw / merged tiers
"$GODOT" --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=combat --enemies=40 --duration=30 --warmup=2
"$GODOT" --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=combat --enemies=60 --duration=30 --warmup=2
"$GODOT" --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=static --enemies=40 --duration=30 --warmup=2
"$GODOT" --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=combat --enemies=60 --merged --duration=30 --warmup=2

# 4. Headless smoke test (verifies script logic, factory/merge pipelines & CPU simulation only; NOT GPU FPS)
"$GODOT" --headless --path game res://bench/bench.tscn -- --suite=all --duration=1.5 --warmup=0.3
```

### Screenshot & Video Recording

```sh
# Capture a mid-run 1080p screenshot during 60-enemy 0.2.0 factory live combat
"$GODOT" --path game --resolution 1920x1080 res://bench/bench.tscn -- --mode=combat --enemies=60 --mesh=factory --chassis=引 --duration=10 --capture-frame=res://bench/combat60_factory.png --report=none

# Record a video via Godot built-in Movie Maker (non-realtime; do not use Movie Maker numbers for FPS!)
"$GODOT" --path game --resolution 1920x1080 --write-movie game/bench/combat60.avi --fixed-fps 60 res://bench/bench.tscn -- --mode=combat --enemies=60 --mesh=factory --duration=10 --warmup=1 --report=none
```

### Interactive Editor Mode

Open `game/bench/bench.tscn` in Godot 4.5.2 and press **F6** (Run Current Scene).

- `1` / `2`: `static_showcase` 40 / 60 enemies
- `3` / `4`: `live_combat` 40 / 60 enemies
- `M`: cycle mesh pipeline (`raw` -> `merged` -> `factory`)
- `C`: cycle 0.2.0 player chassis (`弓` / `引` / `光` / `火`, switches to `factory`)
- `R`: restart sample window
- `S`: save current results to `game/bench/REPORT.md`
- `Esc`: quit

---

## CLI Options Summary

| Flag | Default | Description |
|---|---|---|
| `--mode=static\|combat` | `combat` | `static_showcase` vs `live_combat` |
| `--enemies=<N>` | `60` | Active enemy count (`40`, `60`, or custom) |
| `--mesh=raw\|merged\|factory` | `raw` | Select `raw` (`maw.glb`), `merged` (runtime merge), or `factory` (0.2.0 `factory.gd` units + `口`/`刀`/`甲` mix) |
| `--merged[=true\|false]` | `false` | Shorthand for `--mesh=merged` |
| `--factory[=true\|false]` | `false` | Shorthand for `--mesh=factory` |
| `--chassis=引\|光\|火\|弓` | `引` | Player chassis in `factory` mode (also accepts `draw\|light\|fire\|bow`) |
| `--suite[=core\|all]` | off | `core`: static 40/60 + combat 40/60 raw + combat 60 merged & factory; `all`: adds combat 40 merged & factory |
| `--duration=<sec>` | `30` | Sample duration per scenario |
| `--warmup=<sec>` | `2.0` (`0.5` headless) | Unsampled warmup before recording |
| `--seed=<int>` | `3414` | Deterministic RNG seed |
| `--viewport=WxH` / `--1080p` | matches `--resolution` | Force viewport render resolution |
| `--vsync=off\|on` | `off` (CLI) | Disable VSync for uncapped FPS measurement |
| `--report=<path\|none>` | `res://bench/REPORT.md` in `--suite` | Markdown report output path |
| `--write-report` | off | Write `res://bench/REPORT.md` on single-scenario runs |
| `--json=<path>` | off | Write structured JSON output |
| `--capture-frame=<path>` | off | Save PNG frame mid-run (GPU display mode only) |
