# Glyph Siege — C3 Performance Benchmark Report

> **HEADLESS RUN NOTICE**: Executed with Godot `--headless` (`display_server=headless`). This run verifies scene loading, `static_showcase` vs `live_combat` logic, runtime mesh merging, and CPU-side frame/simulation timing **only**. GPU 1080p FPS, draw calls, and H+12 target (`1080p, 60 enemies, 30s avg >= 55 FPS`) remain **UNVERIFIED** until run with a GPU display on the target Windows test machine.

## Environment

| Field | Value |
|---|---|
| Timestamp (UTC) | `2026-12-26T03:22:44Z` |
| OS | `macOS 27.3.0` |
| CPU | `Apple M4 Pro` (12 threads) |
| GPU / Adapter | `n/a (headless)` |
| Renderer / Driver | `forward_plus` / `metal` |
| Display Server | `headless` |
| Godot Version | `4.5.2-stable (official)` |
| Viewport / Window | `1600x900` / `0x0` |
| MSAA 3D / VSync | `4x` / `n/a (headless)` |
| CLI User Args | `--suite=all --duration=1.2 --warmup=0.2` |

## Benchmark Results (Static Showcase vs Live Combat — `raw` / `merged` / `factory` / 0.3.0 FX & Rare)

| Mode | Enemies | Mesh | Units / Mix | FX (Spawns) | Rare (Spawned) | Surf/Enemy | Dur (s) | Frames | Avg FPS | 1% Low FPS | Min FPS | Avg/P99/Max (ms) | Hitches (>25ms / >33.3ms) | Avg Draw Calls | Avg Prims | Combat (Shots/Hits/Respawns) | Status |
|---|---:|---|---|---|---|---:|---:|---:|---:|---:|---:|---|---:|---:|---:|---|---|
| `static_showcase` | 40 | `raw` | `draw.glb vs maw.glb` | `off` (0) | `off` (0) | 53 | 1.20 | 174 | 144.9 | 117.0 | 115.9 | 6.90 / 8.47 / 8.63 | 0 / 0 | n/a | n/a | — | `UNVERIFIED_HEADLESS` |
| `static_showcase` | 60 | `raw` | `draw.glb vs maw.glb` | `off` (0) | `off` (0) | 53 | 1.20 | 174 | 144.9 | 118.9 | 118.1 | 6.90 / 8.35 / 8.47 | 0 / 0 | n/a | n/a | — | `UNVERIFIED_HEADLESS` |
| `live_combat` | 40 | `raw` | `draw.glb vs maw.glb` | `off` (0) | `off` (0) | 53 | 1.20 | 174 | 144.9 | 117.1 | 116.9 | 6.90 / 8.53 / 8.56 | 0 / 0 | n/a | n/a | 3 / 5 / 1 | `UNVERIFIED_HEADLESS` |
| `live_combat` | 60 | `raw` | `draw.glb vs maw.glb` | `off` (0) | `off` (0) | 53 | 1.21 | 175 | 145.1 | 118.0 | 117.4 | 6.89 / 8.44 / 8.52 | 0 / 0 | n/a | n/a | 3 / 5 / 1 | `UNVERIFIED_HEADLESS` |
| `live_combat` | 40 | `merged` | `draw.glb vs maw.glb` | `off` (0) | `off` (0) | 7 | 1.20 | 174 | 144.9 | 118.6 | 117.7 | 6.90 / 8.36 / 8.50 | 0 / 0 | n/a | n/a | 3 / 5 / 1 | `UNVERIFIED_HEADLESS` |
| `live_combat` | 60 | `merged` | `draw.glb vs maw.glb` | `off` (0) | `off` (0) | 7 | 1.20 | 174 | 144.9 | 117.5 | 117.3 | 6.90 / 8.49 / 8.52 | 0 / 0 | n/a | n/a | 3 / 5 / 1 | `UNVERIFIED_HEADLESS` |
| `live_combat` | 40 | `factory` | `引 vs 口:28/刀:8/甲:4` | `off` (0) | `off` (0) | 6.1 (+1 skirt) | 1.20 | 174 | 144.9 | 118.3 | 117.3 | 6.90 / 8.38 / 8.53 | 0 / 0 | n/a | n/a | 3 / 3 / 2 | `UNVERIFIED_HEADLESS` |
| `live_combat` | 60 | `factory` | `引 vs 口:42/刀:12/甲:6` | `off` (0) | `off` (0) | 6.1 (+1 skirt) | 1.20 | 174 | 144.9 | 119.0 | 119.0 | 6.90 / 8.40 / 8.40 | 0 / 0 | n/a | n/a | 3 / 5 / 3 | `UNVERIFIED_HEADLESS` |
| `live_combat` | 60 | `factory` | `引 vs 口:42/刀:12/甲:6` | `on` (5) | `on` (1) | 6.1 (+1 skirt) | 1.20 | 174 | 144.9 | 117.9 | 117.3 | 6.90 / 8.44 / 8.52 | 0 / 0 | n/a | n/a | 3 / 5 / 2 | `UNVERIFIED_HEADLESS` |

## Mesh Pipeline & 0.3.0 Overhead Diagnostic (`raw` / `merged` / `factory` / FX / Rare)

- **Raw `maw.glb` (`--mesh=raw`)**: `9` `MeshInstance3D` nodes, `53` surfaces/enemy (`3180` surfaces across 60 enemies; dynamic shadows ON).
- **Runtime Merged (`--mesh=merged` / `--merged`)**: `1` `MeshInstance3D` node, `7` surfaces/enemy (`420` surfaces across 60 enemies, **-86.8%** surfaces; dynamic shadows ON).
- **0.2.0 Batched Factory (`--mesh=factory` / `--factory`, `res://glyph/factory.gd`)**: shared batched `ArrayMesh` per glyph (`口`: `7`, `刀`: `3`, `甲`: `6`; players `弓`: `8`, `引`: `8`, `光`: `6`, `火`: `6` armor surfaces). Wave 2/3 60-enemy mix (`口:42 / 刀:12 / 甲:6`) averages **6.1 armor surfaces/enemy** (`366` armor surfaces + `60` unshaded `Skirt` shadow discs = `426` total, **-88.5%** armor surfaces vs raw, with enemy `cast_shadow = OFF`).
- **0.3.0 Combat FX (`--fx=on`, `res://fx/fx_director.gd`) & Rare Encounters (`--rare=on`, `res://specials/rare.gd`)**: attaches `rail_glow.tscn` to player chassis, triggers `impact.tscn` on hits / pierces / rare phase breaks (capped at 32 active), and cycles 1 active rare encounter (`奶奶`: `6`, `熙`: `6` -> `区`: `6`, `雨`: `6` -> `鸡`: `7` armor surfaces) alongside the crowd.
- **0.3.0 Combined Worst-Case Overhead (`fx=on, rare=on` vs `fx=off, rare=off`, headless CPU only)**: FX Spawns `5`, Rare Spawned `1`, Avg Frame `+0.00 ms`.
- Source assets (`game/glyph/models/*.glb`), `game/glyph/factory.gd`, `game/fx/`, and `game/specials/rare.gd` are read-only; all benchmarking logic lives strictly inside `game/bench/`.

