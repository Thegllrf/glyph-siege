# Combat effects (`game/fx`)

Everything that the player's weapons and the dying enemies show comes from one node, the stage.

| File | What it is |
| --- | --- |
| `stage.gd` | Five pools (MultiMesh) and two lights. One effect is one instance in a pool. All movement is in the shaders, so a shot costs a few `set_instance_transform`. Makes itself on the first call of `Stage.of(host)`. |
| `shatter.gd` | `burst(at, glyph, strength)`: the enemy breaks into the strokes it was made of, as plates in its own lacquer (`bone/paint.gd`). Long ones snap in two, the broken ends glow. They fly away from the mech that fired. Strength 1 normal, 1.6 elite, 3 giant. |
| `shake.gd` | `kick(strength)`: a short knock of the camera. `enabled = false` switches it off. |
| `common.gdshaderinc` | The colours (jade, gold, ember, ink) and the noise for all effect shaders. |
| `spark.gdshader`, `stroke.gdshader` | Splinters and broken strokes. The shaders for shots are in `game/shot`: `flare` (sword wave, tracers, smoke), `pulse` (muzzle, shell, hits, fireball), `blast` (ring and scorch on the ground). |

`game/shot/volley.gd` turns one shot into calls of the stage.

Whatever is only seen throws `stage.dice` and never `randf()` and the like. How many effects there are follows the picture, and the
same seed has to play the same game (`_test_dice` in `tests/test_fx.gd`).

## Connect it

`core/main.gd` and `shot/weapon.gd` do this already.

```gdscript
# At the start of a game. This also builds every material, so nothing compiles in the fight.
var shatter := preload("res://fx/shatter.gd").new()
arena.add_child(shatter)
var shake := preload("res://fx/shake.gd").new()
camera.add_child(shake)

# A kill, an explosion of 炮, a hit on the player.
shatter.burst(foe.global_position, foe.glyph, 1.0)
shake.kick(0.25)

# A shot. The marks are optional and come before fire().
volley.critical(point)
volley.counter(point, element_color)
volley.fire(origin, endpoint, chassis.muzzle(), 1 if chassis.swinging == 1 else -1)
```

`muzzle` and `side` of `fire()` are optional. Without them 車 changes sides by itself.

## Rules

- No new nodes and no new materials for a shot or a death. If a pool is full, the oldest effect goes.
- The stage is a child of the arena, so it stops in a pause.
- Ground effects have `render_priority` -2: every warning of an enemy is drawn on top of them.
- What repeats many times a second gets smaller and shorter: ask `stage.room(kind)` for the factor.
- Red and orange belong to the enemies. The fire of 炮 always has a jade edge.
  The exception is the 命格 火 in the siege, which the player has chosen: its shots are red with a white core.
- A shot in the colour of an element: `weapon.dyes` holds the elements, one shot takes the next one.
  `volley` sets `stage.dye` while it draws, and each effect carries the number in its life. `dye()` in
  `common.gdshaderinc` keeps white and colours the rest. Marks for special hits keep their own colours.

## Check it

```sh
godot --headless --fixed-fps 60 --path game -s res://fx/tests/test_fx.gd
godot --path game -s res://fx/tests/preview_fx.gd -- <folder> [車 車+ 馬 馬+ 炮 炮+ marks deaths crowd rush hail]
sh game/fx/tests/strips.sh <folder>   # one picture for each scene, needs ffmpeg
godot --path game -s res://fx/tests/measure_fx.gd -- [idle|shots|deaths] [seconds]
```

## Older parts

`fx_director.gd`, `impact.*` and `rail_glow.*` are from the first version. Only `game/bench` and the tests still use them.
