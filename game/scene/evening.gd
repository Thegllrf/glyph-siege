extends Node
## One evening over ten rounds. Holds the colours of the hour and hands them to the lights,
## the environment and every shader of the scene. Its clock stops with the game.

const TITLE := 0
## The hours between two entries are mixed from their neighbours.
const HOURS := {
	# Clear night behind the title, and in the hangar.
	0: {
		sky_top = Color("07141d"), sky_mid = Color("14343d"), sky_low = Color("4a7470"),
		mist = Color("6d8f8a"), shade = Color("12242a"), ink_near = Color("081114"), ink_far = Color("2c474a"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.135, .080, .050), moon_tint = Color(.98, 1.05, .92),
		key = Color("ece8dc"), key_power = 1.25, rim = Color("b9ddd2"), rim_power = 1.25,
		ambient = Color("b4bcb8"), ambient_power = .37, haze = .10,
		lamp = 1.5, stars = .8, wind = .7, embers = .0, storm = .0, lanterns = 1.0,
	},
	# Late afternoon, everything gold.
	1: {
		sky_top = Color("3d5a66"), sky_mid = Color("a98258"), sky_low = Color("e3b06c"),
		mist = Color("c39c6c"), shade = Color("5a4c3e"), ink_near = Color("141d1c"), ink_far = Color("625f4c"),
		sun = Vector3(-.36, .118, .052), sun_tint = Color(1.9, 1.25, .56),
		moon = Vector3(.46, -.06, .045), moon_tint = Color(.0, .0, .0),
		key = Color("ffe6bf"), key_power = 1.55, rim = Color("ffca84"), rim_power = 1.8,
		ambient = Color("c4c4b2"), ambient_power = .44, haze = .08,
		lamp = .6, stars = .0, wind = .8, embers = .0, storm = .0, lanterns = .0,
	},
	# The sun touches the ridges.
	2: {
		sky_top = Color("2a4358"), sky_mid = Color("9c5a40"), sky_low = Color("ea9450"),
		mist = Color("b57a52"), shade = Color("463838"), ink_near = Color("111a1d"), ink_far = Color("5c4a42"),
		sun = Vector3(-.36, .058, .062), sun_tint = Color(1.9, .82, .26),
		moon = Vector3(.44, -.02, .045), moon_tint = Color(.05, .05, .05),
		key = Color("ffdcb4"), key_power = 1.5, rim = Color("ffb074"), rim_power = 1.85,
		ambient = Color("b9b6b2"), ambient_power = .43, haze = .08,
		lamp = .95, stars = .0, wind = .8, embers = .0, storm = .0, lanterns = .2,
	},
	# Blue hour with a last red line.
	3: {
		sky_top = Color("10233a"), sky_mid = Color("41384f"), sky_low = Color("b8674c"),
		mist = Color("7c666c"), shade = Color("232a38"), ink_near = Color("0c141a"), ink_far = Color("3b3b48"),
		sun = Vector3(-.36, -.04, .060), sun_tint = Color(1.0, .34, .16),
		moon = Vector3(.42, .050, .048), moon_tint = Color(.72, .66, .54),
		key = Color("ece0d8"), key_power = 1.4, rim = Color("dcbab8"), rim_power = 1.8,
		ambient = Color("a9b0bc"), ambient_power = .42, haze = .10,
		lamp = 1.35, stars = .25, wind = .7, embers = .0, storm = .0, lanterns = .8,
	},
	# Clear night, the moon climbs.
	4: {
		sky_top = Color("05111b"), sky_mid = Color("0f2f3b"), sky_low = Color("3f6c71"),
		mist = Color("668b8d"), shade = Color("101f27"), ink_near = Color("060e11"), ink_far = Color("223a42"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.39, .088, .054), moon_tint = Color(1.0, 1.04, .90),
		key = Color("e2ecea"), key_power = 1.4, rim = Color("a4eee0"), rim_power = 1.85,
		ambient = Color("a6bcc0"), ambient_power = .42, haze = .08,
		lamp = 1.6, stars = 1.0, wind = .6, embers = .0, storm = .0, lanterns = 1.0,
	},
	7: {
		sky_top = Color("040c17"), sky_mid = Color("0f2336"), sky_low = Color("34536a"),
		mist = Color("5c7888"), shade = Color("0e1a25"), ink_near = Color("060c11"), ink_far = Color("1e323f"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.34, .140, .060), moon_tint = Color(1.05, 1.06, .96),
		key = Color("e2e9f0"), key_power = 1.4, rim = Color("a8e0ea"), rim_power = 1.85,
		ambient = Color("a6b8c4"), ambient_power = .42, haze = .08,
		lamp = 1.6, stars = 1.0, wind = 1.0, embers = .0, storm = .0, lanterns = .7,
	},
	# Smoke comes up, the moon turns.
	8: {
		sky_top = Color("090d14"), sky_mid = Color("28262f"), sky_low = Color("6b4a40"),
		mist = Color("63544f"), shade = Color("16171d"), ink_near = Color("080b0e"), ink_far = Color("2f2a2e"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.34, .134, .070), moon_tint = Color(1.05, .56, .26),
		key = Color("ece6e0"), key_power = 1.4, rim = Color("bcd4ce"), rim_power = 1.8,
		ambient = Color("adb2b5"), ambient_power = .42, haze = .08,
		lamp = 1.7, stars = .3, wind = 1.5, embers = .35, storm = .2, lanterns = .2,
	},
	# The last round and the boss.
	10: {
		sky_top = Color("080507"), sky_mid = Color("2a0c12"), sky_low = Color("7a2618"),
		mist = Color("43211b"), shade = Color("110a0c"), ink_near = Color("070506"), ink_far = Color("26110f"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.345, .122, .098), moon_tint = Color(1.05, .20, .080),
		# The light on the board stays neutral and cold, so that the red enemies keep their edge.
		key = Color("eeebe8"), key_power = 1.4, rim = Color("b4dcd4"), rim_power = 1.8,
		ambient = Color("aab3b5"), ambient_power = .42, haze = .07,
		lamp = 1.9, stars = .0, wind = 2.2, embers = 1.0, storm = 1.0, lanterns = .0,
	},
}
const WAVE_LIFE := 2.4
const FAR := 9.0

var environment: Environment
var key_light: DirectionalLight3D
var rim_light: DirectionalLight3D
var strength := 1.0 # Of both lights.
var now := {}
var clock := 0.0
var drift := 0.0
var _from := {}
var _to := {}
var _left := 0.0
var _span := 1.0
var _skins := [] # Pairs of a material and the names it takes.
var _glass: ShaderMaterial # What metal and stone reflect. It is redrawn in few, small steps.
var _glass_age := 0.0
var _waves: Array[Vector4] = [Vector4(0, 0, 0, FAR), Vector4(0, 0, 0, FAR), Vector4(0, 0, 0, FAR)]
var _next_wave := 0


static func hour(number: int) -> Dictionary:
	if HOURS.has(number):
		return HOURS[number]
	var before := number
	var after := number
	while not HOURS.has(before):
		before -= 1
	while not HOURS.has(after):
		after += 1
	return _mix(HOURS[before], HOURS[after], float(number - before) / (after - before))


static func _mix(a: Dictionary, b: Dictionary, share: float) -> Dictionary:
	var mixed := {}
	for name: Variant in a:
		mixed[name] = lerp(a[name], b[name], share)
	return mixed


func set_hour(number: int, seconds: float) -> void:
	_to = hour(number)
	_from = now
	_span = maxf(seconds, .001)
	_left = _span
	if seconds <= 0 or now.is_empty():
		_left = 0.0
		now = _to
		_apply(true)


## Forgets the materials of a scene that goes away.
func undress(gone: Array[ShaderMaterial]) -> void:
	_skins = _skins.filter(func(skin: Array) -> bool: return not skin[0] in gone)


## The material follows the hour from now on. It gets the values that its shader declares.
func dress(skin: ShaderMaterial) -> ShaderMaterial:
	var names := PackedStringArray()
	for uniform: Dictionary in skin.shader.get_shader_uniform_list():
		names.append(uniform.name)
	if "grain" in names:
		skin.set_shader_parameter(&"grain", preload("res://scene/grain.png"))
	_skins.append([skin, names])
	_paint(skin, names, true)
	return skin


func reflect_in(skin: ShaderMaterial) -> void:
	_glass = skin
	_tint_glass()


func pulse(color: Color) -> void:
	var linear := color.srgb_to_linear()
	_waves[_next_wave] = Vector4(linear.r, linear.g, linear.b, 0.0)
	_next_wave = (_next_wave + 1) % _waves.size()


func _process(delta: float) -> void:
	clock += delta
	drift += delta * float(now.get("wind", 1.0))
	for i in _waves.size():
		_waves[i].w = minf(FAR, _waves[i].w + delta)
	var turning := _left > 0
	if turning:
		_left = maxf(0.0, _left - delta)
		now = _mix(_from, _to, smoothstep(0.0, 1.0, 1.0 - _left / _span)) if _left > 0 else _to
	_apply(turning)


func _apply(turning: bool) -> void:
	for skin: Array in _skins:
		_paint(skin[0], skin[1], turning)
	var flash := _lightning()
	if key_light:
		key_light.light_energy = (now.key_power + flash * .22) * strength
		if turning:
			key_light.light_color = now.key
			rim_light.light_color = now.rim
			rim_light.light_energy = now.rim_power * strength
			# The rim comes from the side of the sun or the moon, whichever is up.
			var night := smoothstep(-.02, .06, (now.moon as Vector3).y)
			rim_light.rotation = Vector3(-.50, PI - lerpf(-.62, .62, night), 0)
	if environment and turning:
		environment.ambient_light_color = now.ambient
		environment.ambient_light_energy = now.ambient_power
		environment.fog_light_color = (now.shade as Color).lerp(now.mist, .45)
		environment.fog_light_energy = now.haze * 2.0
		environment.background_color = now.shade
	if _glass and turning:
		_glass_age += get_process_delta_time()
		if _glass_age > .2 or _left <= 0:
			_tint_glass()


func _paint(skin: ShaderMaterial, names: PackedStringArray, turning: bool) -> void:
	if turning:
		for name: String in now:
			if name in names:
				skin.set_shader_parameter(name, now[name])
	if "clock" in names:
		skin.set_shader_parameter(&"clock", clock)
	if "drift" in names:
		skin.set_shader_parameter(&"drift", drift)
	if "flash" in names:
		skin.set_shader_parameter(&"flash", Vector2(sin(floorf(clock / 7.0) * 12.9) * .5, _lightning()))
	if "waves" in names:
		skin.set_shader_parameter(&"waves", _waves)


func _tint_glass() -> void:
	_glass_age = 0.0
	for name: String in ["sky_top", "sky_mid", "sky_low", "shade", "sun", "sun_tint", "moon", "moon_tint"]:
		if now.has(name):
			_glass.set_shader_parameter(name, now[name])


## Two soft flickers every seven seconds, far behind the mountains. Never a hard strobe.
func _lightning() -> float:
	var t := fmod(clock, 7.0)
	return float(now.get("storm", 0.0)) * (exp(-absf(t - 3.0) * 7.0) * .7 + exp(-absf(t - 3.55) * 4.0))
