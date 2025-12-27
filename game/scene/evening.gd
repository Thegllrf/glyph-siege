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
		moon = Vector3(.060, .098, .046), moon_tint = Color(.98, 1.05, .92),
		key = Color("ece8dc"), key_power = 1.25, rim = Color("b9ddd2"), rim_power = 1.8,
		ambient = Color("b4bcb8"), ambient_power = .37, haze = .10,
		lamp = 1.5, stars = .8, wind = .7, embers = .0, storm = .0, lanterns = 1.0,
	},
	# The sun goes down: amber behind the ridges, teal everywhere else.
	1: {
		sky_top = Color("0d2a35"), sky_mid = Color("3b5d59"), sky_low = Color("d98a44"),
		mist = Color("5b7a74"), shade = Color("13262b"), ink_near = Color("08131a"), ink_far = Color("2d4a4c"),
		sun = Vector3(-.36, .105, .056), sun_tint = Color(1.9, 1.05, .40),
		moon = Vector3(.46, -.06, .045), moon_tint = Color(.0, .0, .0),
		key = Color("ffdca8"), key_power = 2.1, rim = Color("ffc07c"), rim_power = 3.2,
		ambient = Color("8fb4b2"), ambient_power = .30, haze = .08,
		lamp = 1.0, stars = .0, wind = .8, embers = .0, storm = .0, lanterns = .2,
	},
	# The sun touches the ridges.
	2: {
		sky_top = Color("0b2230"), sky_mid = Color("36494f"), sky_low = Color("d8703a"),
		mist = Color("506a69"), shade = Color("122127"), ink_near = Color("081117"), ink_far = Color("2c3f44"),
		sun = Vector3(-.36, .050, .062), sun_tint = Color(1.9, .78, .24),
		moon = Vector3(.44, -.02, .045), moon_tint = Color(.05, .05, .05),
		key = Color("ffd6a4"), key_power = 2.0, rim = Color("ffa868"), rim_power = 3.2,
		ambient = Color("8cadb0"), ambient_power = .30, haze = .08,
		lamp = 1.2, stars = .1, wind = .8, embers = .0, storm = .0, lanterns = .5,
	},
	# Blue hour with a last amber line.
	3: {
		sky_top = Color("071824"), sky_mid = Color("1f3a47"), sky_low = Color("9a5636"),
		mist = Color("466066"), shade = Color("0f1d25"), ink_near = Color("060f15"), ink_far = Color("22363e"),
		sun = Vector3(-.36, -.04, .060), sun_tint = Color(1.1, .42, .15),
		moon = Vector3(.42, .050, .048), moon_tint = Color(.78, .74, .60),
		key = Color("f8ddb8"), key_power = 1.95, rim = Color("d8d2b4"), rim_power = 3.2,
		ambient = Color("88a9b0"), ambient_power = .29, haze = .10,
		lamp = 1.45, stars = .5, wind = .7, embers = .0, storm = .0, lanterns = .9,
	},
	# Clear night, the moon climbs.
	4: {
		sky_top = Color("040f18"), sky_mid = Color("0d2c36"), sky_low = Color("356064"),
		mist = Color("436467"), shade = Color("0c1a20"), ink_near = Color("050c10"), ink_far = Color("1a3037"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.39, .088, .054), moon_tint = Color(1.0, 1.04, .90),
		key = Color("f0e4cc"), key_power = 1.9, rim = Color("a4eee0"), rim_power = 3.3,
		ambient = Color("84aab0"), ambient_power = .28, haze = .08,
		lamp = 1.7, stars = 1.0, wind = .6, embers = .0, storm = .0, lanterns = 1.0,
	},
	7: {
		sky_top = Color("030a13"), sky_mid = Color("0b2230"), sky_low = Color("284b5a"),
		mist = Color("3b5664"), shade = Color("0a151d"), ink_near = Color("050a0e"), ink_far = Color("172a34"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.34, .140, .060), moon_tint = Color(1.05, 1.06, .96),
		key = Color("efe5d4"), key_power = 1.9, rim = Color("a2e2ea"), rim_power = 3.3,
		ambient = Color("84a6b2"), ambient_power = .28, haze = .08,
		lamp = 1.7, stars = 1.0, wind = 1.0, embers = .0, storm = .0, lanterns = .7,
	},
	# Smoke comes up, the moon turns amber.
	8: {
		sky_top = Color("040a10"), sky_mid = Color("13242b"), sky_low = Color("5e3d2a"),
		mist = Color("35484b"), shade = Color("0a1216"), ink_near = Color("05090c"), ink_far = Color("1b272b"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.34, .134, .070), moon_tint = Color(1.15, .60, .24),
		key = Color("f6dfc0"), key_power = 1.9, rim = Color("b4dcd2"), rim_power = 3.3,
		ambient = Color("87a5a9"), ambient_power = .28, haze = .08,
		lamp = 1.8, stars = .3, wind = 1.5, embers = .35, storm = .2, lanterns = .2,
	},
	# The last round and the boss.
	10: {
		sky_top = Color("060507"), sky_mid = Color("1e0d13"), sky_low = Color("6a2016"),
		mist = Color("33201f"), shade = Color("0c0b0e"), ink_near = Color("060506"), ink_far = Color("1e1214"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.345, .122, .098), moon_tint = Color(1.05, .20, .080),
		# The light on the board stays neutral and cold, so that the red enemies keep their edge.
		key = Color("f0e8de"), key_power = 1.9, rim = Color("aee0d8"), rim_power = 3.3,
		ambient = Color("8ba3a8"), ambient_power = .28, haze = .07,
		lamp = 1.9, stars = .0, wind = 2.2, embers = 1.0, storm = 1.0, lanterns = .0,
	},
}
const WAVE_LIFE := 2.4
const OMEN := 1.8 # Seconds.
const FAR := 9.0
const EDGE := Color("e4f2ff")
const EDGE_POWER := 1.6
## 拼装模型: bright bodies need a clear key from the left, a thin rim and a fill from the sky.
const KEY := .95
const RIM := .50
const FILL := 2.3
const PURE := .55 # How much of the colour of the hour the key light loses, or white paint turns yellow.
## The light per renderer. The colours are matched in renderer.gdshaderinc, all the rest is the same in both.
## Compatibility adds the key light with its shadow on top of the finished picture, so it needs less of it.
## It also ignores the cull mask of the edge light, which would hit the whole board.
const FULL := {key = 1.0, edge = 1.0}
const PLAIN := {key = .7, edge = .0}

var hours := HOURS # Of the battlefield.
var environment: Environment
var key_light: DirectionalLight3D
var rim_light: DirectionalLight3D
var edge_light: DirectionalLight3D # Only for the mech of the player.
var _look: Dictionary = PLAIN if RenderingServer.get_current_rendering_method() == "gl_compatibility" else FULL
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
var _omen := OMEN # Seconds since the last arrival.
var _bolt := 0.0


static func hour(number: int, hours := HOURS) -> Dictionary:
	if hours.has(number):
		return hours[number]
	var before := number
	var after := number
	while not hours.has(before):
		before -= 1
	while not hours.has(after):
		after += 1
	return _mix(hours[before], hours[after], float(number - before) / (after - before))


static func _mix(a: Dictionary, b: Dictionary, share: float) -> Dictionary:
	var mixed := {}
	for name: Variant in a:
		mixed[name] = lerp(a[name], b[name], share)
	return mixed


func set_hour(number: int, seconds: float) -> void:
	turn(hour(number, hours), seconds)


## To a sky that belongs to no round. It has all the names of an hour.
func turn(sky: Dictionary, seconds: float) -> void:
	_to = sky
	_from = now
	_span = maxf(seconds, .001)
	_left = _span
	if seconds <= 0 or now.is_empty():
		_left = 0.0
		now = _to
		_apply(true)


## Another battlefield: forgets the pieces of the last one and takes the hours of the next.
func settle(gone: Array[Node], table: Dictionary) -> void:
	var skins: Array[ShaderMaterial] = []
	for piece: MeshInstance3D in gone:
		if piece.material_override is ShaderMaterial:
			skins.append(piece.material_override)
	undress(skins)
	hours = table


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
	if "billow" in names:
		skin.set_shader_parameter(&"billow", preload("res://scene/billow.png"))
	_skins.append([skin, names])
	_paint(skin, names, true)
	return skin


func reflect_in(skin: ShaderMaterial) -> void:
	_glass = skin
	_tint_glass()


## The sky answers an arrival: the light on the board sinks, a gust drives the clouds, and lightning
## stands behind the mountains in that direction, 0 is straight ahead.
func omen(azimuth: float) -> void:
	_omen = 0.0
	_bolt = azimuth


func pulse(color: Color) -> void:
	var linear := color.srgb_to_linear()
	_waves[_next_wave] = Vector4(linear.r, linear.g, linear.b, 0.0)
	_next_wave = (_next_wave + 1) % _waves.size()


func _process(delta: float) -> void:
	clock += delta
	_omen = minf(OMEN, _omen + delta)
	drift += delta * (float(now.get("wind", 1.0)) + 14.0 * _gust())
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
		key_light.light_energy = (now.key_power * KEY * (1.0 - .55 * _gust()) + flash * .22) * _look.key
		if turning:
			key_light.light_color = (now.key as Color).lerp(Color.WHITE, PURE)
			rim_light.light_color = (now.rim as Color).lerp(Color.WHITE, .3)
			rim_light.light_energy = now.rim_power * RIM
			edge_light.light_color = (now.rim as Color).lerp(EDGE, .6)
			edge_light.light_energy = EDGE_POWER * _look.edge
			edge_light.visible = _look.edge > 0
			# The rim comes from the side of the sun or the moon, whichever is up.
			var night := smoothstep(-.02, .06, (now.moon as Vector3).y)
			rim_light.rotation = Vector3(-.50, PI - lerpf(-.62, .62, night), 0)
	if environment and turning:
		environment.ambient_light_color = now.ambient
		environment.ambient_light_energy = now.ambient_power * FILL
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
		skin.set_shader_parameter(&"flash", Vector2(_bolt if _omen < OMEN else sin(floorf(clock / 7.0) * 12.9) * .5, _lightning()))
	if "waves" in names:
		skin.set_shader_parameter(&"waves", _waves)


func _tint_glass() -> void:
	_glass_age = 0.0
	for name: String in ["sky_top", "sky_mid", "sky_low", "shade", "sun", "sun_tint", "moon", "moon_tint"]:
		if now.has(name):
			_glass.set_shader_parameter(name, now[name])


## Two soft flickers every seven seconds, far behind the mountains. Never a hard strobe.
func _lightning() -> float:
	if _omen < OMEN:
		return exp(-absf(_omen - .16) * 9.0) * .8 + exp(-absf(_omen - .55) * 4.5)
	var t := fmod(clock, 7.0)
	return float(now.get("storm", 0.0)) * (exp(-absf(t - 3.0) * 7.0) * .7 + exp(-absf(t - 3.55) * 4.0))


## Up at once, then slowly down again.
func _gust() -> float:
	return smoothstep(0.0, .22, _omen) * (1.0 - smoothstep(.7, OMEN, _omen))
