# Glyph Siege — C3 Performance Benchmark Report

> **HEADLESS RUN NOTICE**: Executed with Godot `--headless` (`display_server=headless`). This run verifies scene loading, `static_showcase` vs `live_combat` logic, runtime mesh merging, and CPU-side frame/simulation timing **only**. GPU 1080p FPS, draw calls, and H+12 target (`1080p, 60 enemies, 30s avg >= 55 FPS`) remain **UNVERIFIED** until run with a GPU display on the target Windows test machine.

## Environment

| Field | Value |
|---|---|
| Timestamp (UTC) | `2026-12-26T02:41:07Z` |
| OS | `macOS 27.3.0` |
| CPU | `Apple M4 Pro` (12 threads) |
| GPU / Adapter | `n/a (headless)` |
| Renderer / Driver | `forward_plus` / `metal` |
| Display Server | `headless` |
| Godot Version | `4.5.2-stable (official)` |
| Viewport / Window | `1600x900` / `0x0` |
| MSAA 3D / VSync | `4x` / `n/a (headless)` |
| CLI User Args | `--suite=all --duration=2.0 --warmup=0.4` |

## Benchmark Results (Static Showcase vs Live Combat)

| Mode | Enemies | Mesh | Surf/Enemy | Dur (s) | Frames | Avg FPS | 1% Low FPS | Min FPS | Avg/P99/Max (ms) | Hitches (>25ms / >33.3ms) | Avg Draw Calls | Avg Prims | Combat (Shots/Hits/Respawns) | Status |
|---|---:|---|---:|---:|---:|---:|---:|---:|---|---:|---:|---:|---|---|
| `static_showcase` | 40 | `raw` | 53 | 2.00 | 290 | 144.9 | 115.6 | 113.4 | 6.90 / 8.55 / 8.82 | 0 / 0 | n/a | n/a | — | `UNVERIFIED_HEADLESS` |
| `static_showcase` | 60 | `raw` | 53 | 2.00 | 291 | 145.4 | 90.7 | 86.5 | 6.88 / 10.67 / 11.57 | 0 / 0 | n/a | n/a | — | `UNVERIFIED_HEADLESS` |
| `live_combat` | 40 | `raw` | 53 | 2.00 | 283 | 141.5 | 35.2 | 17.8 | 7.07 / 11.52 / 56.08 | 1 / 1 | n/a | n/a | 5 / 7 / 2 | `UNVERIFIED_HEADLESS` |
| `live_combat` | 60 | `raw` | 53 | 2.00 | 290 | 144.9 | 106.2 | 104.2 | 6.90 / 9.15 / 9.60 | 0 / 0 | n/a | n/a | 5 / 9 / 1 | `UNVERIFIED_HEADLESS` |
| `live_combat` | 40 | `merged` | 7 | 2.00 | 290 | 145.0 | 112.5 | 107.6 | 6.90 / 8.68 / 9.30 | 0 / 0 | n/a | n/a | 5 / 7 / 2 | `UNVERIFIED_HEADLESS` |
| `live_combat` | 60 | `merged` | 7 | 2.00 | 290 | 144.9 | 104.7 | 100.1 | 6.90 / 9.19 / 9.99 | 0 / 0 | n/a | n/a | 5 / 9 / 1 | `UNVERIFIED_HEADLESS` |

## Runtime Enemy Mesh-Merge Diagnostic (`maw.glb`)

- **Raw `maw.glb`**: `9` `MeshInstance3D` nodes, `53` surfaces per enemy (`3180` surfaces across 60 enemies).
- **Runtime Merged (by material)**: `1` `MeshInstance3D` node, `7` surfaces per enemy (`420` surfaces across 60 enemies, **-86.8%** surfaces).
- `game/glyph/models/maw.glb` is left untouched (read-only); merging happens in memory inside `game/bench/bench.gd`.

