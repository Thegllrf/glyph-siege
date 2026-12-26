extends RefCounted
## One night in the pass, with the names of scene/evening.gd. `embers` is how much snow falls.

const HOURS := {
	# Behind the title: a clear, very cold night.
	0: {
		sky_top = Color("060f1e"), sky_mid = Color("152c49"), sky_low = Color("4c6a86"),
		mist = Color("6f8ca6"), shade = Color("101d2e"), ink_near = Color("0a131e"), ink_far = Color("2b3f55"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.060, .098, .046), moon_tint = Color(.92, 1.02, 1.10),
		key = Color("dfe8f4"), key_power = 1.25, rim = Color("b4d2ee"), rim_power = 1.8,
		ambient = Color("a9bace"), ambient_power = .37, haze = .10,
		lamp = 1.6, stars = .8, wind = .8, embers = .30, storm = .0, lanterns = .6,
	},
	# Dusk: the last cold rose behind the mountains, first flakes.
	1: {
		sky_top = Color("142a44"), sky_mid = Color("48678a"), sky_low = Color("d79c8c"),
		mist = Color("86a0ba"), shade = Color("1a2b40"), ink_near = Color("122032"), ink_far = Color("43597a"),
		sun = Vector3(-.36, -.020, .056), sun_tint = Color(1.25, .62, .46),
		moon = Vector3(.46, -.06, .045), moon_tint = Color(.0, .0, .0),
		key = Color("f0ecea"), key_power = 1.95, rim = Color("ffc9a4"), rim_power = 3.0,
		ambient = Color("93add0"), ambient_power = .32, haze = .10,
		lamp = 1.2, stars = .0, wind = .8, embers = .25, storm = .0, lanterns = .1,
	},
	# Blue hour, snow comes down thick and straight.
	3: {
		sky_top = Color("0a1a30"), sky_mid = Color("23405f"), sky_low = Color("7d7f98"),
		mist = Color("627f9d"), shade = Color("12213a"), ink_near = Color("0b1626"), ink_far = Color("2e4663"),
		sun = Vector3(-.36, -.060, .060), sun_tint = Color(.42, .26, .26),
		moon = Vector3(.42, .040, .048), moon_tint = Color(.62, .70, .80),
		key = Color("ebeaf0"), key_power = 1.95, rim = Color("cdd8ee"), rim_power = 3.1,
		ambient = Color("86a3c8"), ambient_power = .30, haze = .11,
		lamp = 1.6, stars = .3, wind = .6, embers = .60, storm = .0, lanterns = .5,
	},
	# It clears up: moon and stars over the wall.
	4: {
		sky_top = Color("040d1c"), sky_mid = Color("102b48"), sky_low = Color("3f6484"),
		mist = Color("55748f"), shade = Color("0d1a2b"), ink_near = Color("070f1a"), ink_far = Color("213850"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.39, .088, .054), moon_tint = Color(.98, 1.06, 1.12),
		key = Color("e6ecf4"), key_power = 1.95, rim = Color("a8dcf4"), rim_power = 3.3,
		ambient = Color("7d9cc0"), ambient_power = .29, haze = .09,
		lamp = 1.8, stars = 1.0, wind = .6, embers = .12, storm = .0, lanterns = 1.0,
	},
	7: {
		sky_top = Color("030917"), sky_mid = Color("0c2039"), sky_low = Color("2f4f6e"),
		mist = Color("47637e"), shade = Color("0a1524"), ink_near = Color("060c15"), ink_far = Color("1b2f45"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.34, .140, .060), moon_tint = Color(1.0, 1.06, 1.10),
		key = Color("e6eaf2"), key_power = 1.95, rim = Color("a4d6f0"), rim_power = 3.3,
		ambient = Color("7f9cbc"), ambient_power = .29, haze = .09,
		lamp = 1.8, stars = .95, wind = 1.2, embers = .30, storm = .0, lanterns = .5,
	},
	# The beacons on the wall burn, their light hangs in the driving snow.
	8: {
		sky_top = Color("060b14"), sky_mid = Color("1a2635"), sky_low = Color("6d4a36"),
		mist = Color("46586a"), shade = Color("0c1420"), ink_near = Color("070b12"), ink_far = Color("212c3a"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.34, .134, .070), moon_tint = Color(1.05, .62, .32),
		key = Color("efe6dc"), key_power = 1.95, rim = Color("b4d4e6"), rim_power = 3.3,
		ambient = Color("829ab6"), ambient_power = .29, haze = .10,
		lamp = 2.2, stars = .2, wind = 2.6, embers = .70, storm = .1, lanterns = .1,
	},
	# A snowstorm under a red moon.
	10: {
		sky_top = Color("080710"), sky_mid = Color("22121c"), sky_low = Color("6e2a26"),
		mist = Color("454252"), shade = Color("0e101a"), ink_near = Color("08080e"), ink_far = Color("261d28"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.345, .122, .098), moon_tint = Color(1.05, .22, .12),
		key = Color("ebe8ea"), key_power = 1.95, rim = Color("aedcea"), rim_power = 3.3,
		ambient = Color("8499b2"), ambient_power = .29, haze = .10,
		lamp = 2.3, stars = .0, wind = 4.4, embers = 1.0, storm = .8, lanterns = .0,
	},
}
