# Combat FX (`game/fx`)

Lightweight, toggleable 3D combat feedback for Glyph Siege 0.2.0 (`T26`).
Uses shared static meshes/materials with zero runtime shader/mesh allocation churn and safely disables with zero impact on combat logic.

## Deliverables

- `impact.tscn` / `impact.gd`: Self-playing, self-freeing impact FX (`hit`, `pierce`, `laser`, `blast`, `evolve`, `block`). Auto-plays `"hit"` when added directly to the scene tree.
- `rail_glow.tscn` / `rail_glow.gd`: Vertical 3-step rail charge lamp (`竖轨亮灯`) attachable to `pilot` (designed for 「引」's right rail and adaptable for 「弓」/「光」/「火」).
- `fx_director.gd`: Drop-in `Node3D` manager with runtime `enabled` toggle, `max_active := 32` cap, and clean `clear()` / reload teardown.

## 3-Line Integration (`core/main.gd`)

Attach `FxDirector` under `arena` (so it pauses and reloads with the battlefield), attach the rail lamp to `pilot`, and connect combat signals:

```gdscript
const FxDirector := preload("res://fx/fx_director.gd")

# In start(seconds: int):
var fx := FxDirector.new(); arena.add_child(fx)
var rail := fx.attach_rail(pilot, selected)
weapon.impact.connect(func(pt: Vector3, piercing: bool): fx.spawn_impact(pt, "pierce" if piercing else ("laser" if selected == "光" else ("blast" if selected == "火" else "hit"))))
```

Optional hooks for charge steps, evolution, shield block, and runtime toggle:

```gdscript
# On discharge: rail.set_charge(shot_index % 3) or rail.pulse_overload() on piercing shots
# In _evolve(): rail.set_chassis("引" if selected == "弓" else selected); rail.trigger_evolve(); fx.spawn_impact(pilot.global_position, "evolve")
# In hurt_feedback(blocked): if blocked: fx.spawn_impact(pilot.global_position + Vector3.UP * 0.8, "block")
# Runtime toggle: fx.set_enabled(false) # clears active impacts & hides/stops rail lamp
```

## Headless Tests

```sh
HOME=/tmp/godot-home /Applications/Godot-4.5.2.app/Contents/MacOS/Godot --headless --log-file /tmp/fx_import.log --path game --import
HOME=/tmp/godot-home /Applications/Godot-4.5.2.app/Contents/MacOS/Godot --headless --fixed-fps 60 --log-file /tmp/fx_test.log --path game --script res://fx/tests/test_fx.gd
```
