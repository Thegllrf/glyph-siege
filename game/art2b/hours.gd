extends RefCounted
## The evening of a war. A low amber sun from the left behind smoke, cold teal shadow; the same in all rounds, only darker.
const DUSK := {
	sky_top = Color("12303c"), sky_mid = Color("54706e"), sky_low = Color("f0a052"),
	mist = Color("8a7f6c"), shade = Color("1d2f35"), ink_near = Color("14222a"), ink_far = Color("4a5a58"),
	sun = Vector3(-.36, .085, .060), sun_tint = Color(2.1, 1.05, .38),
	moon = Vector3(.46, -.06, .045), moon_tint = Color(.0, .0, .0),
	key = Color("ffd2a0"), key_power = 2.35, rim = Color("9fd6e6"), rim_power = 2.4,
	ambient = Color("7fa3b4"), ambient_power = .36, haze = .16,
	lamp = 1.2, stars = .0, wind = 1.2, embers = .35, storm = .0, lanterns = .0,
}
const NIGHT := {
	sky_top = Color("081822"), sky_mid = Color("24404a"), sky_low = Color("a85c34"),
	mist = Color("5a5e58"), shade = Color("13222a"), ink_near = Color("0a151b"), ink_far = Color("2c3f44"),
	sun = Vector3(-.36, -.02, .060), sun_tint = Color(1.4, .55, .18),
	moon = Vector3(.40, .075, .052), moon_tint = Color(.9, .85, .7),
	key = Color("ffdcb4"), key_power = 2.4, rim = Color("9adcf0"), rim_power = 3.3,
	ambient = Color("7598ac"), ambient_power = .40, haze = .15,
	lamp = 1.7, stars = .4, wind = 1.4, embers = .7, storm = .3, lanterns = .2,
}
const HOURS := {0: DUSK, 1: DUSK, 5: DUSK, 8: NIGHT, 10: NIGHT}
