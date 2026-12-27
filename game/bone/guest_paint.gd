extends RefCounted
## The lacquers of the rare guests: 雨 blue porcelain with bright drops (滴), 熙 magenta and gold with lamps (灯), 奶奶 amber with white hair (头) and a copper trolley (车), 区 acid green.
## The shader is that of the two armies, see paint.gd. A body has its own materials, so nothing here is per instance.

const GUEST := preload("res://bone/guest.gdshader")
const MASK := preload("res://bone/mask.gdshader")
const LOOKS := {
	"雨": {"face": Color("cfe2ff"), "candy": Color("5f90e6"), "second": Color("1746d2"), "flank": Color("0f2f9c"), "cut": Color("ffe0ac"), "shell": Color("0a1440"), "light": Color("22b4ff"), "heart": Color("9feaff"), "power": 1.35, "scuff": 0.0, "trim": 1.0, "dusk": 0.10, "fill": 0.02},
	"滴": {"face": Color("cfe2ff"), "candy": Color("5f90e6"), "second": Color("1746d2"), "flank": Color("0f2f9c"), "cut": Color("ffe0ac"), "shell": Color("0a1440"), "light": Color("8fdcff"), "heart": Color("9feaff"), "power": 1.1, "scuff": 0.0, "trim": 1.0, "dusk": 0.10, "fill": 0.02},
	"熙": {"face": Color("f0247e"), "candy": Color("8a0a58"), "second": Color("ffb52e"), "flank": Color("7a0c50"), "cut": Color("f2a62a"), "shell": Color("3a0830"), "light": Color("ff8a1e"), "heart": Color("ffd25a"), "power": 1.35, "scuff": 0.2, "trim": 1.0, "dusk": 0.25, "fill": 0.22},
	"灯": {"face": Color("f0247e"), "candy": Color("8a0a58"), "second": Color("ffb52e"), "flank": Color("7a0c50"), "cut": Color("f2a62a"), "shell": Color("3a0830"), "light": Color("ffae2a"), "heart": Color("ffd25a"), "power": 1.1, "scuff": 0.2, "trim": 1.0, "dusk": 0.25, "fill": 0.22},
	"奶奶": {"face": Color("ffae1c"), "candy": Color("ff7a10"), "second": Color("d81a14"), "flank": Color("7a1c0a"), "cut": Color("ffdf9a"), "shell": Color("2a0a04"), "light": Color("ffcf4a"), "heart": Color("fff0c0"), "power": 1.3, "scuff": 0.1, "trim": 1.0, "dusk": 0.2, "fill": 0.62},
	"头": {"face": Color("f0a060"), "candy": Color("a85028"), "second": Color("d81a14"), "flank": Color("6e2c10"), "cut": Color("fff4e4"), "shell": Color("2a0a04"), "light": Color("ffd84a"), "heart": Color("fff0c0"), "power": 1.3, "scuff": 0.1, "trim": 1.0, "dusk": 0.2, "fill": 0.10},
	"车": {"face": Color("de2a18"), "candy": Color("7c0c0a"), "second": Color("96130e"), "flank": Color("43080c"), "cut": Color("ffc878"), "shell": Color("2a0a04"), "light": Color("ffcf4a"), "heart": Color("fff0c0"), "power": 1.3, "scuff": 0.1, "trim": 1.0, "dusk": 0.2, "fill": 0.46},
	"区": {"face": Color("a8f01a"), "candy": Color("3f9a08"), "second": Color("e8ff4a"), "flank": Color("1f5a0a"), "cut": Color("8fd012"), "shell": Color("10260a"), "light": Color("ffe23a"), "heart": Color("fcffd0"), "power": 1.8, "scuff": 0.3, "trim": 0.8, "dusk": 0.15, "fill": 0.14},
}

const SUN := {"gilt": 1.0, "porcelain": Color("ffc23c"), "rouge": Color("e0106a"), "blue": Color("7a0c50"), "soot": Color("4a0626"), "iris": Color("ff9a28"), "rage": Color("ffe08a")}


static func skin(look: String) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = GUEST
	made.set_shader_parameter(&"grain", preload("res://scene/grain.png"))
	made.set_shader_parameter(&"reach", 1.2)
	for key: String in LOOKS[look]:
		made.set_shader_parameter(key, LOOKS[look][key])
	return made


## The painted faces: `mask` is 雨, porcelain, and the paint on it runs as `ruin` goes from 0 to 3. `sun` is 熙, gold.
static func mask(kind := "mask") -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = MASK
	if kind == "sun":
		for key: String in SUN:
			made.set_shader_parameter(key, SUN[key])
	return made
