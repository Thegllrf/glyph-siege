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
	"奶奶": {"face": Color("f79a10"), "candy": Color("a04c06"), "second": Color("e02a14"), "flank": Color("6e2c06"), "cut": Color("c8741c"), "shell": Color("3a1a08"), "light": Color("ffcf4a"), "heart": Color("fff0c0"), "power": 1.5, "scuff": 0.3, "trim": 1.0, "dusk": 0.2, "fill": 0.12},
	"头": {"face": Color("f79a10"), "candy": Color("a04c06"), "second": Color("e02a14"), "flank": Color("6e2c06"), "cut": Color("fff0d8"), "shell": Color("3a1a08"), "light": Color("ffcf4a"), "heart": Color("fff0c0"), "power": 1.5, "scuff": 0.3, "trim": 1.0, "dusk": 0.2, "fill": 0.12},
	"车": {"face": Color("cf3f1c"), "candy": Color("6a1a08"), "second": Color("ffa81e"), "flank": Color("4a1206"), "cut": Color("a83c18"), "shell": Color("3a1a08"), "light": Color("ffcf4a"), "heart": Color("fff0c0"), "power": 1.5, "scuff": 0.3, "trim": 1.0, "dusk": 0.2, "fill": 0.10},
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
