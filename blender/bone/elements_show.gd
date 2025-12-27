extends "show.gd"
# The seven together: window-slots.sh ... -s $PWD/blender/bone/elements_show.gd -- <folder> all x 1.5 row rowside rowback mix mixlow rowcheck
const ALL := {"metal": 1.62, "wood": 1.5, "water": 1.5, "fire": 1.5, "earth": 1.4, "blaze": 2.05, "forest": 2.05}
const TRIAL := {
	"metal": {"face": Color("b87406"), "candy": Color("3a2000"), "second": Color("6b3f04"), "flank": Color("1e1101"), "cut": Color("ffe6a0"), "light": Color("ffd23c"), "heart": Color("ffdc50"), "coat": .55, "fill": .5},
	"wood": {"face": Color("3a6212"), "candy": Color("0c1e03"), "second": Color("6b3c12"), "flank": Color("0a1404"), "cut": Color("c98a4a"), "light": Color("a8ff2a"), "heart": Color("c4ff38"), "coat": .5},
	"water": {"face": Color("1238b4"), "candy": Color("020a3c"), "second": Color("0a1f70"), "flank": Color("03081f"), "cut": Color("a9c4ea"), "light": Color("3f8cff"), "heart": Color("8cc6ff"), "coat": 1.},
	"fire": {"face": Color("e23a06"), "candy": Color("5c0a02"), "second": Color("8a1404"), "flank": Color("240402"), "cut": Color("ffb052"), "light": Color("ff7a14"), "heart": Color("ffb02a"), "coat": .8},
	"earth": {"face": Color("7a4a26"), "candy": Color("20120a"), "second": Color("4a3524"), "flank": Color("150d08"), "cut": Color("c89a6c"), "light": Color("ff8a2c"), "heart": Color("ffa640"), "coat": .3},
}
const LOOK := {"blaze": "fire", "forest": "wood"}


func _add(at: Vector3, turn := 0.0, only := 0) -> Node3D:
	look = "cinnabar"
	var made := super(at, turn, only)
	for part: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var colours: Dictionary = TRIAL[LOOK.get(model, model)]
			for key: String in colours:
				part.get_surface_override_material(i).set_shader_parameter(key, colours[key])
	return made


func _rank(turn: float, only := 0) -> void:
	var x := -7.2
	for name_: String in ALL:
		model = name_
		tall = ALL[name_]
		var wide := 1.9 if tall < 2.0 else 2.5
		_add(Vector3(x + wide * .5, 0, 6), turn, only)
		x += wide + .05
	_look(Vector3(0, 2.0, 6 + 15.5), Vector3(0, .95, 6), 30)
	model = "all"


func row() -> void:
	_rank(20)
	await _shot("row")


func rowfront() -> void:
	_rank(0)
	await _shot("rowfront")


func rowside() -> void:
	_rank(78)
	await _shot("rowside")


func rowback() -> void:
	_rank(155)
	await _shot("rowback")


func rowcheck() -> void:
	_rank(10, 1)
	await _shot("rowstrokes")
	_rank(10, 2)
	await _shot("rowrest")


func _mix() -> void:
	evening.set_hour(4, 0.0)
	for i in 28:
		model = ALL.keys()[i * 3 % 7]
		tall = ALL[model]
		_add(Vector3(-7.4 + (i % 7) * 2.4 + .3 * sin(i * 3.0), 0, -5.0 + 3.0 * (i / 7) + .4 * sin(i * 2.0)), 14.0 * sin(i * 5.0))
	model = "all"


func mix() -> void:
	_mix()
	camera.position = Vector3(0, 12.6, 13.6)
	camera.rotation = Vector3(deg_to_rad(-44), 0, 0)
	camera.fov = 40
	await _shot("mix")


func mixlow() -> void:
	_mix()
	camera.position = Vector3(0, 4.2, 13.5)
	camera.rotation = Vector3(deg_to_rad(-11), 0, 0)
	camera.fov = 48
	await _shot("mixlow")


## Each of them near, a third turned, in two pictures.
func near() -> void:
	for turn: float in [22.0, 100.0, 0.0]:
		var x := -4.6
		for name_: String in ["metal", "wood", "water", "fire", "earth"]:
			model = name_
			tall = ALL[name_]
			_add(Vector3(x, 0, 8), turn)
			x += 2.3
		_look(Vector3(0, 1.5, 8 + 7.6), Vector3(0, .85, 8), 42)
		camera.fov = 44
		model = "all"
		await _shot("near%d" % int(turn))


func big() -> void:
	for turn: float in [22.0, 100.0]:
		var x := -1.6
		for name_: String in ["blaze", "forest"]:
			model = name_
			tall = ALL[name_]
			_add(Vector3(x, 0, 8), turn)
			x += 3.2
		_look(Vector3(0, 1.6, 8 + 5.6), Vector3(0, 1.05, 8), 30)
		model = "all"
		await _shot("big%d" % int(turn))
