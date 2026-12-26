# Glyph Siege — C3 Performance Benchmark Report

> **HEADLESS RUN NOTICE**: Executed with Godot `--headless` (`display_server=headless`). This run verifies scene loading, `static_showcase` vs `live_combat` logic, runtime mesh merging, and CPU-side frame/simulation timing **only**. GPU 1080p FPS, draw calls, and H+12 target (`1080p, 60 enemies, 30s avg >= 55 FPS`) remain **UNVERIFIED** until run with a GPU display on the target Windows test machine.

## Environment

| Field | Value |
|---|---|
| Timestamp (UTC) | `2026-12-26T03:04:26Z` |
| OS | `macOS 27.3.0` |
| CPU | `Apple M4 Pro` (12 threads) |
| GPU / Adapter | `n/a (headless)` |
| Renderer / Driver | `forward_plus` / `metal` |
| Display Server | `headless` |
| Godot Version | `4.5.2-stable (official)` |
| Viewport / Window | `1600x900` / `0x0` |
| MSAA 3D / VSync | `4x` / `n/a (headless)` |
| CLI User Args | `--suite=all --duration=1.5 --warmup=0.3` |

## Benchmark Results (Static Showcase vs Live Combat — `raw` / `merged` / 0.2.0 `factory`)

| Mode | Enemies | Mesh | Units / Mix | Surf/Enemy | Dur (s) | Frames | Avg FPS | 1% Low FPS | Min FPS | Avg/P99/Max (ms) | Hitches (>25ms / >33.3ms) | Avg Draw Calls | Avg Prims | Combat (Shots/Hits/Respawns) | Status |
|---|---:|---|---|---:|---:|---:|---:|---:|---:|---|---:|---:|---:|---|---|
| `static_showcase` | 40 | `raw` | `draw.glb vs maw.glb` | 53 | 1.50 | 218 | 145.0 | 117.0 | 116.1 | 6.89 / 8.48 / 8.61 | 0 / 0 | n/a | n/a | — | `UNVERIFIED_HEADLESS` |
| `static_showcase` | 60 | `raw` | `draw.glb vs maw.glb` | 53 | 1.50 | 218 | 145.0 | 117.6 | 116.7 | 6.90 / 8.38 / 8.57 | 0 / 0 | n/a | n/a | — | `UNVERIFIED_HEADLESS` |
| `live_combat` | 40 | `raw` | `draw.glb vs maw.glb` | 53 | 1.50 | 218 | 144.9 | 115.6 | 112.8 | 6.90 / 8.51 / 8.87 | 0 / 0 | n/a | n/a | 5 / 7 / 1 | `UNVERIFIED_HEADLESS` |
| `live_combat` | 60 | `raw` | `draw.glb vs maw.glb` | 53 | 1.51 | 218 | 144.8 | 117.9 | 117.2 | 6.90 / 8.43 / 8.53 | 0 / 0 | n/a | n/a | 5 / 7 / 1 | `UNVERIFIED_HEADLESS` |
| `live_combat` | 40 | `merged` | `draw.glb vs maw.glb` | 7 | 1.50 | 218 | 144.9 | 116.7 | 116.5 | 6.90 / 8.55 / 8.58 | 0 / 0 | n/a | n/a | 5 / 7 / 1 | `UNVERIFIED_HEADLESS` |
| `live_combat` | 60 | `merged` | `draw.glb vs maw.glb` | 7 | 1.51 | 218 | 144.8 | 117.6 | 117.0 | 6.90 / 8.46 / 8.55 | 0 / 0 | n/a | n/a | 5 / 7 / 1 | `UNVERIFIED_HEADLESS` |
| `live_combat` | 40 | `factory` | `引 vs 口:28/刀:8/甲:4` | 6.1 (+1 skirt) | 1.50 | 218 | 144.9 | 117.2 | 116.5 | 6.90 / 8.48 / 8.59 | 0 / 0 | n/a | n/a | 5 / 5 / 4 | `UNVERIFIED_HEADLESS` |
| `live_combat` | 60 | `factory` | `引 vs 口:42/刀:12/甲:6` | 6.1 (+1 skirt) | 1.50 | 218 | 144.9 | 117.8 | 117.3 | 6.90 / 8.41 / 8.53 | 0 / 0 | n/a | n/a | 5 / 7 / 5 | `UNVERIFIED_HEADLESS` |

## Mesh Pipeline Diagnostic (`raw` vs `merged` vs 0.2.0 `factory`)

- **Raw `maw.glb` (`--mesh=raw`)**: `9` `MeshInstance3D` nodes, `53` surfaces/enemy (`3180` surfaces across 60 enemies; dynamic shadows ON).
- **Runtime Merged (`--mesh=merged` / `--merged`)**: `1` `MeshInstance3D` node, `7` surfaces/enemy (`420` surfaces across 60 enemies, **-86.8%** surfaces; dynamic shadows ON).
- **0.2.0 Batched Factory (`--mesh=factory` / `--factory`, `res://glyph/factory.gd`)**: shared batched `ArrayMesh` per glyph (`口`: `7`, `刀`: `3`, `甲`: `6`; players `弓`: `8`, `引`: `8`, `光`: `6`, `火`: `6` armor surfaces). Wave 2/3 60-enemy mix (`口:42 / 刀:12 / 甲:6`) averages **6.1 armor surfaces/enemy** (`366` armor surfaces + `60` unshaded `Skirt` shadow discs = `426` total, **-88.5%** armor surfaces vs raw, with enemy `cast_shadow = OFF`).
- Source assets (`game/glyph/models/*.glb`) and `game/glyph/factory.gd` are read-only; all benchmarking logic lives strictly inside `game/bench/`.

