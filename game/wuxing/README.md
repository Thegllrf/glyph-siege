# Five-Element System (`game/wuxing/`)

Standalone Five-Element (`五行切换`) combat engine and HUD badge for Glyph Siege (`汉字机甲`).

- **`res://wuxing/wuxing.gd`** — Pure, physics-clock-friendly `Node` implementing the generative (`相生`) resonance loop and countering (`相克`) damage matrix.
- **`res://wuxing/wuxing_badge.gd`** — Lightweight `_draw()` `Control` widget matching `game/round/hud.gd`'s `1600×900` dark sci-fi style, with zero per-frame allocations and headless safety.
- **`res://wuxing/test_wuxing.gd`** — Headless `SceneTree` test suite auto-discovered by `tools/check.sh`.

---

## 1. Rules & Multipliers

- **Generative cycle (`相生`)**: `木 → 火 → 土 → 金 → 水 → 木` (`ELEMENTS = ["木", "火", "土", "金", "水"]`).
  - Switching along `相生` (or pressing `cycle(1)`) triggers a **4.0s resonance buff**:
    - Fire interval scale: **`0.88×`** (12% faster fire rate)
    - Damage boost: **`1.15×`** (stacks multiplicatively with elemental multiplier)
- **Countering cycle (`相克`)**: `金克木`, `木克土`, `土克水`, `水克火`, `火克金`.
  - Countering (`attacker` counters `defender`): **`1.35×`**
  - Countered (`defender` counters `attacker`): **`0.85×`**
  - Otherwise (same, `相生`, or neutral `""`): **`1.0×`**
- **Switch cooldown**: `1.2s` default, advanced on `_physics_process` / `step(delta)` and frozen while `get_tree().paused` is `true`.

---

## 2. API Reference (`res://wuxing/wuxing.gd`)

### Signals
- `element_changed(element: String, resonated: bool)`
- `resonance_started(pair: String, duration: float)` — e.g. `("金生水", 4.0)`
- `resonance_ended()`

### Properties
- `current: String = "金"`
- `switch_cooldown: float = 1.2`
- `cooldown_remaining: float = 0.0`
- `resonance_duration: float = 4.0`
- `resonance_remaining: float = 0.0`
- `resonance_count: int = 0`
- `last_resonance_pair: String = ""`

### Instance Methods
- `begin(initial := "金") -> void` — Clean round reset (timers, active element, resonance state).
- `step(delta: float) -> void` — Advances cooldown/resonance timers (also invoked by `_physics_process`; no-op while paused in tree).
- `switch_to(target: String) -> bool` — Switches element if valid, off cooldown, and different from `current`; triggers resonance on `相生`.
- `cycle(step_dir := 1) -> bool` — Cycles along `ELEMENTS`; `cycle(1)` always flows along `相生`.
- `is_resonating() -> bool`
- `get_fire_interval_scale() -> float` — `0.88` during resonance, else `1.0`.
- `get_damage_multiplier(defender_el: String) -> float` — Elemental multiplier × (`1.15` if resonating else `1.0`).
- `compute_damage(base_damage: int, defender_el: String) -> int` — `maxi(1, roundi(base_damage * get_damage_multiplier(defender_el)))`.

### Static Pure Helpers
- `is_generating(from_el: String, to_el: String) -> bool`
- `is_countering(attacker_el: String, defender_el: String) -> bool`
- `damage_multiplier(attacker_el: String, defender_el: String) -> float`
- `element_color(el: String) -> Color`
- `next_generating(el: String) -> String`
- `enemy_affinity(glyph: String) -> String`
- `element_of(glyph: String) -> String` — Same table: the five characters, `炎` (火), `森` (木) and the older enemies. `""` for anything else, including `尸` and `死`.
- `hit(base: int, attacker: String, defender: String) -> int` — Whole-number damage for the main game. Both arguments are elements, so pass `element_of(glyph)` for an enemy.

`compute_damage` rounds to the nearest number, which hides most of the rule at 1 to 3 damage. `hit` rounds up when countering and down when countered, never below 1, and ignores resonance:

| base | countering (`×1.35`, up) | neutral or unknown | countered (`×0.85`, down) |
| :--- | :--- | :--- | :--- |
| 1 | 2 | 1 | 1 |
| 2 | 3 | 2 | 1 |
| 3 | 5 | 3 | 2 |

An enemy that falls to one neutral hit never needs more than two when countered.

### Deterministic Enemy Affinities

| Element | Color | Enemy Glyphs |
| :--- | :--- | :--- |
| `金` | `#ffe074` | `金`, `刀`, `闪` |
| `木` | `#56e88a` | `木`, `森`, `口`, `鸡` |
| `水` | `#4fd8ff` | `水`, `雨`, `回` |
| `火` | `#ff5e4d` | `火`, `炎`, `熙`, `区` |
| `土` | `#c78246` | `土`, `甲`, `奶奶` |

---

## 3. HUD Badge (`res://wuxing/wuxing_badge.gd`)

- `bind(engine: Node) -> void` — Connects to a `Wuxing` instance and renders active glyph, color ring, next `相生` indicator, cooldown sweep arc, and resonance glow/bar.
- `unbind() -> void` — Disconnects signals cleanly (also invoked on `_exit_tree()`).

---

## 4. Three-Line Wiring Guide (`core/main.gd` + `shot/weapon.gd`)

### `game/core/main.gd`
```gdscript
# 1) Create & reset in start():
var wuxing := preload("res://wuxing/wuxing.gd").new(); arena.add_child(wuxing); wuxing.begin()
# 2) Attach badge to HUD layer and bind key Q/E in _unhandled_key_input():
var badge := preload("res://wuxing/wuxing_badge.gd").new(); badge.position = Vector2(428, 784); run.add_child(badge); badge.bind(wuxing)
# 3) On KEY_Q / KEY_E while mode == Mode.RUNNING:
wuxing.cycle(1 if key == KEY_E else -1) # apply wuxing.get_fire_interval_scale() to pilot.fire_interval
```

### `game/shot/weapon.gd`
```gdscript
# Pass `wuxing` reference onto weapon (optional, defaults to null), then on hit:
var defender_el := wuxing.enemy_affinity(target.glyph) if wuxing and "glyph" in target else ""
var dealt := wuxing.compute_damage(damage, defender_el) if wuxing else damage
target.call(&"take_hit", dealt)
```
