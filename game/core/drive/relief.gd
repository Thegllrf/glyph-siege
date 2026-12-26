extends Node
## Keeps the game fluent on a weak graphics card: when frames stay slow, the 3D picture gets
## fewer pixels, step by step. The HUD keeps its full sharpness. It does not go up again before
## the game is restarted, so that the picture does not pump.

const SLOW := 0.024 # Seconds: less than about 42 frames a second.
const PATIENCE := 1.5 # Seconds that it has to stay slow. Loading and a covered window do not count.
const HICCUP := 0.25
const SCALES: Array[float] = [1.0, 0.8, 0.65, 0.5]

static var step := 0 # Stays for the next game: the card does not get faster.
static var fixed := -1 # A step chosen on the settings page, which ends the automatic. -1: none.
var _slow := SLOW
var _slow_for := 0.0
var _smooth := 0.0
var _last := Time.get_ticks_usec()


func _ready() -> void:
	process_mode = PROCESS_MODE_PAUSABLE
	# A screen that shows 30 pictures a second is not a slow card. Unknown is -1.
	var rate := DisplayServer.screen_get_refresh_rate()
	if rate > 0:
		_slow = maxf(SLOW, 1.3 / rate)
	apply(get_viewport())


func _process(_delta: float) -> void:
	# The delta of the engine is capped, and constant in a recording.
	var now := Time.get_ticks_usec()
	var spent := (now - _last) / 1000000.0
	_last = now
	feel(spent)


## Takes the length of one frame. Returns true when it lowered the picture.
func feel(spent: float) -> bool:
	if fixed >= 0 or spent > HICCUP or step == SCALES.size() - 1:
		return false
	_smooth = lerpf(_smooth, spent, 0.1)
	_slow_for = _slow_for + spent if _smooth > _slow else 0.0
	if _slow_for < PATIENCE:
		return false
	_slow_for = 0.0
	_smooth = 0.0
	step += 1
	apply(get_viewport())
	return true


static func apply(view: Viewport) -> void:
	var now := fixed if fixed >= 0 else step
	view.scaling_3d_scale = SCALES[now]
	view.msaa_3d = Viewport.MSAA_DISABLED if now >= 2 else ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d")
