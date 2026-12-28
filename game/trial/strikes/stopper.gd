extends Node
## Holds the whole game still for a few hundredths of a second at a very heavy hit. It runs in a pause too, or a card that
## opens in that moment would leave everything slow.

const HOLD := 0.045 # Real seconds.
const REST := 0.9 # So long after one there is no other.
const SLOW := 0.04

var _left := 0.0
var _rest := 0.0


func _init() -> void:
	process_mode = PROCESS_MODE_ALWAYS


func stop() -> void:
	if _rest > 0.0:
		return
	_rest = REST
	_left = HOLD
	Engine.time_scale = SLOW


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001)
	_rest -= real
	if _left > 0.0:
		_left -= real
		if _left <= 0.0:
			Engine.time_scale = 1.0


func _exit_tree() -> void:
	if _left > 0.0:
		Engine.time_scale = 1.0
