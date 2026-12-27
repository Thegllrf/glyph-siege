extends Node
## Keeps the game fluent on a weak graphics card: when frames stay slow, the 3D picture gets
## fewer pixels, step by step. The HUD keeps its full sharpness. After a long fluent time it tries
## one step back, because a slow moment may have had another cause. Every fall doubles that time,
## so the picture soon comes to rest and does not pump.

const SLOW := 0.021 # Seconds: less than about 48 frames a second.
const PATIENCE := 1.5 # Seconds that it has to stay slow.
const HICCUP := 0.25 # Loading and a covered window do not count.
const REST := 20.0 # Doubled by the first fall already.
const SCALES: Array[float] = [1.0, 0.8, 0.65, 0.5]

static var step := 1 if OS.has_feature("web") else 0 # Stays for the next game: the card does not get faster.
static var best := 0 # It does not go above this step. A phone has too little memory for the full size.
static var rest := REST # Fluent seconds before the next try to go back up.
static var fixed := -1 # A step chosen on the settings page, which ends the automatic. -1: none.
var _slow := SLOW
var _slow_for := 0.0
var _fluent_for := 0.0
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


## Takes the length of one frame. Returns true when it changed the picture.
func feel(spent: float) -> bool:
	if fixed >= 0 or spent > HICCUP:
		return false
	_smooth = lerpf(_smooth, spent, 0.1)
	if _smooth > _slow:
		_slow_for += spent
		_fluent_for = 0.0
	else:
		_slow_for = 0.0
		_fluent_for += spent
	if _slow_for >= PATIENCE and step < SCALES.size() - 1:
		rest *= 2.0
		return _go(1)
	if _fluent_for >= rest and step > best:
		return _go(-1)
	return false


func _go(way: int) -> bool:
	_slow_for = 0.0
	_fluent_for = 0.0
	_smooth = 0.0
	step += way
	apply(get_viewport())
	return true


static func apply(view: Viewport) -> void:
	var now := maxi(best, fixed if fixed >= 0 else step)
	view.scaling_3d_scale = SCALES[now]
	# Half the smoothing on the first step, none below.
	if OS.has_feature("web"): # There another smoothing means that every shader is compiled again, in the fight.
		view.msaa_3d = Viewport.MSAA_2X
		return
	view.msaa_3d = [ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d"), Viewport.MSAA_2X, Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED][now]
