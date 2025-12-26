extends Node
## Gives the camera a short knock. Make it a child of the camera, or set `camera`.
## Moves only the lens offset, so whoever places the camera does not notice it.

const LIMIT := 0.16 # Metres at full strength, about eight pixels from the low camera.
const DECAY := 5.5 # A full knock is over in 0.2 s.

var enabled := true:
	set(value):
		enabled = value
		if not value:
			_rest()
var camera: Camera3D
var _force := 0.0
var _clock := 0.0


func _ready() -> void:
	if not camera:
		camera = get_parent() as Camera3D
	set_process(false)


## 0.25 for an explosion of 炮, 0.5 for a hit on the player, 1 for a falling giant. Many at once stay at 1.
func kick(strength: float) -> void:
	if not enabled or not camera or strength <= 0.0:
		return
	_force = minf(1.0, maxf(_force, strength) + minf(_force, strength) * 0.25)
	set_process(true)


func _process(delta: float) -> void:
	_clock += delta
	_force = move_toward(_force, 0.0, DECAY * delta * maxf(0.35, _force))
	if _force <= 0.0 or not is_instance_valid(camera):
		_rest()
		return
	camera.v_offset = -LIMIT * _force * cos(_clock * 61.0)
	camera.h_offset = LIMIT * 0.55 * _force * sin(_clock * 47.0)


func _rest() -> void:
	_force = 0.0
	_clock = 0.0
	set_process(false)
	if is_instance_valid(camera):
		camera.h_offset = 0.0
		camera.v_offset = 0.0
