extends RefCounted
## The skies of the two endings, with the names of an hour in scene/evening.gd.

const DAWN := {
	sky_top = Color("4b7f98"), sky_mid = Color("d3ab8d"), sky_low = Color("ffcf86"),
	mist = Color("d8b695"), shade = Color("51606a"), ink_near = Color("1f2d33"), ink_far = Color("6f8080"),
	sun = Vector3(-.53, .175, .055), sun_tint = Color(2.4, 1.60, .80),
	moon = Vector3(.46, -.10, .045), moon_tint = Color(.0, .0, .0),
	key = Color("ffe2b6"), key_power = 2.0, rim = Color("ffd294"), rim_power = 4.2,
	ambient = Color("bcc6c8"), ambient_power = .42, haze = .13,
	lamp = .6, stars = .0, wind = 1.1, embers = .3, storm = .0, lanterns = .9,
}
const LOST := {
	sky_top = Color("04070c"), sky_mid = Color("0c1820"), sky_low = Color("2a3d49"),
	mist = Color("293a44"), shade = Color("070c10"), ink_near = Color("03060a"), ink_far = Color("131f27"),
	sun = Vector3(-.36, -.12, .060), sun_tint = Color(.0, .0, .0),
	moon = Vector3(-.16, .150, .040), moon_tint = Color(.42, .54, .68),
	key = Color("b4cde0"), key_power = 1.25, rim = Color("9cc4de"), rim_power = 2.4,
	ambient = Color("6d8898"), ambient_power = .20, haze = .06,
	lamp = .15, stars = .1, wind = .3, embers = .0, storm = .0, lanterns = .0,
}
