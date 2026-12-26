# Extra Easter Eggs (`game/specials/`)

Standalone implementations of the two backlog easter eggs from `docs/OUTLINE.md` (`备选彩蛋`):
- **`res://specials/return_unit.gd`** — 「回 → 口」
- **`res://specials/flash_gate.gd`** — 「闪」门框奇遇

Both nodes advance strictly on `_physics_process(delta)` (respecting `get_tree().paused`), build cached batched procedural `ArrayMesh` visuals inside `game/specials/` matching `res://glyph/factory.gd` (`-27°` oblique tilt + ground skirt), and clean up all children/effects on `retire()`.

---

## 1. `ReturnUnit` (`res://specials/return_unit.gd`) — 「回 → 口」

### Public API
- **Signals**:
  - `destroyed` — emitted once when the retreating inner 「口」 is defeated (after `award`).
  - `escaped` — emitted once if the unit reaches the arena edge (`±14`) or `MAX_AGE` (`16.0s`) without being defeated (no `destroyed`, no `award`).
  - `contact` — emitted on inbound 「回」 collision within `0.95m` (`0.85s` cooldown).
  - `changed(glyph: String)` — emitted with `"口"` when the outer 「回」 shell breaks.
  - `award(title: String)` — emitted with `"有来有回"` when the retreating 「口」 is caught and defeated.
  - `cue(id: String)` — emitted with `"shell"` on outer-frame break.
- **Properties**:
  - `alive: bool`
  - `glyph: String` (`"回"` → `"口"`)
  - `current_hp: int` (`3` in `"回"`, `2` in `"口"`)
  - `max_hp: int`
  - `guarded: bool` (`true` for `0.55s` immediately after outer-frame break so piercing/AoE volleys cannot wipe both phases)
  - `award_title: String` (`"有来有回"`)
- **Methods**:
  - `deploy(target: Node3D, arrival_dir := Vector3.ZERO) -> void` — enters `&"mobs"`, clamps spawn to `±14`, defaults `arrival_dir` toward `target` (or arena center) when zero.
  - `take_hit(amount: int) -> void` — damages current phase; breaking `"回"` keeps exact XZ position, swaps to smaller inner `"口"` (`scale 0.72`), triggers outer-frame break burst, stays in `&"mobs"` as 1 slot, and sprints back along `-arrival_dir`.
  - `retire() -> void` — removes from `&"mobs"`, stops physics processing, and frees all child visuals/shards immediately.

---

## 2. `FlashGate` (`res://specials/flash_gate.gd`) — 「闪」门框奇遇

### Public API
- **Signals**:
  - `triggered(glyph: String)` — emitted once with `"闪"` when `target` passes within `1.35m` (XZ) before `remaining <= 0`.
  - `expired` — emitted once when `remaining` reaches `0` without crossing.
  - `cue(id: String)` — emitted with `"evolve"` on trigger.
- **Properties**:
  - `active: bool` (`true` while gate is open awaiting crossing)
  - `triggered_once: bool`
  - `remaining: float`
  - `duration: float` (default `6.5s`)
- **Methods**:
  - `deploy(target: Node3D, edge_pos := Vector3.INF, open_seconds := 6.5) -> void` — places 「门」 near an arena edge (auto-selected opposite `target` or clamped within `±12.5`) with a floor trigger ring and shrinking progress bar.
  - `retire() -> void` — immediately stops spawning and frees the gate, flash silhouette, and all active afterimage nodes.
  - `afterimage_count() -> int` — returns the count of active fading 「闪」 afterimages (capped at `MAX_AFTERIMAGES = 8`).

---

## Integration Guide (Post-`feat/forge-art` Merge)

### `game/wave/director.gd`
1. Preload both scripts:
   ```gdscript
   const ReturnUnit := preload("res://specials/return_unit.gd")
   const FlashGate := preload("res://specials/flash_gate.gd")
   ```
2. **Spawning 「回 → 口」** (shares the single active `rare` slot with `Rare`, so `max_alive` accounting and `clear_rare()` work unchanged):
   ```gdscript
   var unit := ReturnUnit.new()
   add_child(unit)
   unit.global_position = spawn_edge_pos
   unit.destroyed.connect(_depart.bind(unit, true))
   unit.escaped.connect(_depart.bind(unit, false))
   unit.contact.connect(_on_contact)
   rare = unit
   rare_arrived.emit(unit, "回", schedule.index)
   unit.deploy(_pilot, (_pilot.global_position - spawn_edge_pos).normalized())
   ```
   - `ReturnUnit` exposes the exact `alive`, `glyph`, `current_hp`, `max_hp`, `guarded`, `retire()`, and `&"mobs"` contract expected by `core/rare_panel.gd`, `shot/weapon.gd`, and `wave/director.gd`.
3. **Spawning 「闪」门框奇遇** (ambient edge event, independent of the `&"mobs"` enemy cap):
   ```gdscript
   var gate := FlashGate.new()
   add_child(gate)
   gate.deploy(_pilot) # auto-places near an arena edge within ±12.5 for 6.5s
   ```
   - Keep a `var flash_gate: Node3D` reference in `director.gd` (or `main.gd`) and call `flash_gate.retire(); flash_gate.queue_free()` in `start()` / `clear_rare()` / `_end()`.

### `game/core/main.gd`, `core/rare_panel.gd`, `core/sfx.gd`, `round/run.gd`
- **Signals in `core/main.gd`**:
  - On `ReturnUnit`: connect `unit.award.connect(run.add_award)` (or record `"有来有回"` onto the result summary in `round/run.gd`), `unit.changed.connect(_change_form)`, and `unit.cue.connect(_rare_cue)`.
  - On `FlashGate`: connect `gate.triggered.connect(_on_flash_gate)` (announce `"疾穿过门！拼成「闪」"`) and `gate.cue.connect(sfx.cue)`.
- **SFX (`core/sfx.gd`)**:
  - `"evolve"` already exists in `sfx.gd`.
  - For `ReturnUnit`'s `cue("shell")`, either add a `"shell"` clip to `core/sfx.gd` or route `"shell"` → `sfx.cue("boom")` in `main.gd`.
- **Tracker UI (`core/rare_panel.gd`)**:
  - Add `"回"` and `"口"` entries to `COLORS` and `LABELS` (e.g. `"回": "双框外甲"`, `"口": "折返内核"`).
