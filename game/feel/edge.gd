extends ColorRect
## Little strength left: the edges of the picture breathe slowly. The mech has the sides, the core the top and bottom.

const SHARE := 1.0 / 3.0
const BREATH := 2.6 # Seconds.
const EASE := 1.2 # Change of strength in a second, so nothing flickers.

var _skin := ShaderMaterial.new()
var _mech := 0.0
var _core := 0.0
var _clock := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_skin.shader = preload("res://feel/edge.gdshader")
	material = _skin


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


## Shares of the full health.
func follow(mech: float, core: float, delta: float) -> void:
	_mech = move_toward(_mech, float(mech <= SHARE), EASE * delta)
	_core = move_toward(_core, float(core <= SHARE), EASE * delta)
	visible = _mech > 0.0 or _core > 0.0
	if not visible:
		_clock = 0.0
		return
	_clock += delta
	var breath := 0.62 + 0.38 * sin(_clock * TAU / BREATH)
	_skin.set_shader_parameter(&"mech", smoothstep(0.0, 1.0, _mech) * breath)
	_skin.set_shader_parameter(&"core", smoothstep(0.0, 1.0, _core) * breath)
