extends RefCounted
## The three battlefields, one per difficulty (round/tiers.gd): over the clouds, the pass in the snow, the
## foundry. The same size and the same lines on the board. They differ in the stone, the rim, what lies
## behind it (core/drive/horizon.gd) and the hours of the ten rounds.

const CLOUDS := 0
const SNOW := 1
const FOUNDRY := 2
## 香蜜湖 and CCD on the board, where a chessboard has 楚河 and 漢界.
const INK := [Color("b58d59ac"), Color("c3a878b4"), Color("a88a62ac")]
const Evening := preload("res://scene/evening.gd")
const Rim := preload("res://scene/rim.gd")


static func hours(field: int) -> Dictionary:
	match field:
		SNOW:
			return preload("res://scene/snow/hours.gd").HOURS
		FOUNDRY:
			return preload("res://scene/foundry/hours.gd").HOURS
	return preload("res://art2b/hours.gd").HOURS


static func ground(field: int) -> Shader:
	return load(["res://art2b/deck.gdshader", "res://scene/snow/ground.gdshader", "res://scene/foundry/ground.gdshader"][field])


static func rim(field: int, court: Node3D, evening: Evening) -> void:
	if field == CLOUDS:
		Rim.new().build(court, evening)
		return
	var stone := MeshInstance3D.new()
	stone.name = "Rim"
	stone.mesh = mesh("res://scene/snow/rim.glb" if field == SNOW else "res://scene/foundry/rim.glb")
	stone.material_override = evening.dress(Rim.skin("res://scene/stone.gdshader"))
	stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	court.add_child(stone)
	if field == SNOW:
		Rim.new().hang(court, evening)


## From blender/arenas. It has no material of its own. Null while it is still on its way to the browser: the title
## shows the chosen battlefield without it until then, see packs/packs.gd.
static func mesh(path: String) -> Mesh:
	var scene: Node = load(path).instantiate()
	var found := scene.find_children("*", "MeshInstance3D", true, false)
	var form: Mesh = found[0].mesh if found else null
	scene.free()
	return form
