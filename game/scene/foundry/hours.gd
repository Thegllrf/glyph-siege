extends RefCounted
## The shift in the foundry, from banked fires to white heat, with the names of scene/evening.gd. There is no
## moon in the hall: `moon` is the great crucible, only its glow. The mist is smoke, lit from the metal.

const HOURS := {
	# Behind the title: the fires are banked.
	0: {
		sky_top = Color("070505"), sky_mid = Color("160b09"), sky_low = Color("4a1a0f"),
		mist = Color("43221a"), shade = Color("100809"), ink_near = Color("0a0606"), ink_far = Color("1c0f0d"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.345, 0.1, 0.0006), moon_tint = Color(0.95, 0.5, 0.22),
		key = Color("f0ece6"), key_power = 1.25, rim = Color("ffc9a0"), rim_power = 1.8,
		ambient = Color("b9b0ac"), ambient_power = .37, haze = .08,
		lamp = 1.3, stars = .0, wind = .6, embers = .45, storm = .0, lanterns = .0,
	},
	# Before the shift: dull red, one crucible is hot.
	1: {
		sky_top = Color("070505"), sky_mid = Color("190c0a"), sky_low = Color("54200f"),
		mist = Color("45231b"), shade = Color("110909"), ink_near = Color("0a0606"), ink_far = Color("1c0f0d"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.345, 0.09, 0.0006), moon_tint = Color(0.75, 0.36, 0.15),
		key = Color("f0ebe4"), key_power = 1.95, rim = Color("ffbf94"), rim_power = 2.9,
		ambient = Color("a3a3ad"), ambient_power = .32, haze = .08,
		lamp = 1.0, stars = .0, wind = .5, embers = .25, storm = .0, lanterns = .0,
	},
	# The bellows start.
	3: {
		sky_top = Color("0a0606"), sky_mid = Color("220f0b"), sky_low = Color("6e2b12"),
		mist = Color("552a1e"), shade = Color("150a0a"), ink_near = Color("0a0606"), ink_far = Color("1c0f0d"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.345, 0.09, 0.0006), moon_tint = Color(0.9, 0.46, 0.19),
		key = Color("efeae4"), key_power = 1.95, rim = Color("ffc79c"), rim_power = 3.0,
		ambient = Color("a0a2ae"), ambient_power = .31, haze = .08,
		lamp = 1.3, stars = .0, wind = .7, embers = .4, storm = .0, lanterns = .0,
	},
	# Work is on: orange light, clear air.
	4: {
		sky_top = Color("0c0706"), sky_mid = Color("2b130c"), sky_low = Color("8c3a16"),
		mist = Color("653322"), shade = Color("190c0a"), ink_near = Color("0a0606"), ink_far = Color("1c0f0d"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.345, 0.09, 0.0006), moon_tint = Color(1.05, 0.58, 0.26),
		key = Color("eeeae6"), key_power = 1.95, rim = Color("ffd0a4"), rim_power = 3.1,
		ambient = Color("9ca2b0"), ambient_power = .3, haze = .07,
		lamp = 1.6, stars = .0, wind = .6, embers = .45, storm = .0, lanterns = .0,
	},
	7: {
		sky_top = Color("0d0807"), sky_mid = Color("32160d"), sky_low = Color("9c4418"),
		mist = Color("6d3823"), shade = Color("1b0d0a"), ink_near = Color("0a0606"), ink_far = Color("1c0f0d"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.345, 0.09, 0.0006), moon_tint = Color(1.12, 0.66, 0.31),
		key = Color("eeeae6"), key_power = 1.95, rim = Color("ffd4aa"), rim_power = 3.2,
		ambient = Color("9ca2b0"), ambient_power = .3, haze = .07,
		lamp = 1.8, stars = .0, wind = .9, embers = .55, storm = .0, lanterns = .0,
	},
	# Every ladle runs.
	8: {
		sky_top = Color("110a06"), sky_mid = Color("3f1f0d"), sky_low = Color("b8621f"),
		mist = Color("7a4526"), shade = Color("1f100a"), ink_near = Color("0a0606"), ink_far = Color("1c0f0d"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.345, 0.09, 0.0006), moon_tint = Color(1.2, 0.8, 0.4),
		key = Color("f0ebe4"), key_power = 1.95, rim = Color("ffdcb0"), rim_power = 3.2,
		ambient = Color("a0a4ae"), ambient_power = .29, haze = .07,
		lamp = 2.1, stars = .0, wind = 1.6, embers = .7, storm = .1, lanterns = .0,
	},
	# White heat, and blow after blow on the roof.
	10: {
		sky_top = Color("150706"), sky_mid = Color("4f160c"), sky_low = Color("d2601f"),
		mist = Color("8a3a22"), shade = Color("240c09"), ink_near = Color("0a0606"), ink_far = Color("1c0f0d"),
		sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
		moon = Vector3(.345, 0.09, 0.0006), moon_tint = Color(1.3, 0.86, 0.52),
		key = Color("f0ebe6"), key_power = 1.95, rim = Color("ffe0bc"), rim_power = 3.3,
		ambient = Color("a0a6b2"), ambient_power = .29, haze = .07,
		lamp = 2.5, stars = .0, wind = 2.6, embers = 1.0, storm = .8, lanterns = .0,
	},
}
