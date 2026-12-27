extends Node3D
## Shows on the board where the next shot goes when the player aims: the lane of 車 and 馬 as wide as it
## really hits, the place where the shell of 炮 bursts, the ring of 象. Also for the stick of a phone.

const Aim := preload("res://aim/aim.gd")
const HEIGHT := 0.05
const PALE := Color("ffedc4")
const EDGE := 0.25 # Room around the lines.

var _app: Node
var _lane := _plate()
var _ring := _plate()
var _lit := 0.0


func _init(app: Node) -> void:
	_app = app
	process_physics_priority = 10 # After the mech has moved.
	add_child(_lane)
	add_child(_ring)
	_ring.material_override.set_shader_parameter(&"ring", 1.0)
	hide()


func _ready() -> void:
	_app.weapon.discharged.connect(func(_piercing: bool) -> void: _lit = 1.0)


static func _plate() -> MeshInstance3D:
	var plate := MeshInstance3D.new()
	plate.mesh = PlaneMesh.new()
	plate.mesh.size = Vector2.ONE
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plate.material_override = ShaderMaterial.new()
	plate.material_override.shader = preload("res://aim/reach.gdshader")
	plate.material_override.render_priority = -3 # Below the scorch marks and all warnings.
	return plate


func _physics_process(delta: float) -> void:
	if not Aim.manual:
		return
	_lit = move_toward(_lit, 0.0, delta * 6.0)
	var way: Vector3 = _app.pilot.aimed()
	var from: Vector3 = _app.pilot.global_position
	var mark: Dictionary = _app.weapon.mark(from, way)
	var tint: Color = _app.pilot.tint.lerp(PALE, 0.4) # 炮 is red itself. Red on the board means danger.
	var length: float = mark.length
	var wide: float = mark.wide
	_lane.visible = length > 0.0
	if _lane.visible:
		_place(_lane, from + way * length * 0.5, way, Vector2(2.0 * (wide + EDGE), length), wide, tint)
	_ring.visible = mark.radius > 0.0
	if _ring.visible:
		_place(_ring, mark.center, way, Vector2.ONE * 2.0 * (mark.radius + EDGE), mark.radius, tint)


func _place(plate: MeshInstance3D, at: Vector3, way: Vector3, size: Vector2, wide: float, tint: Color) -> void:
	plate.global_transform = Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)).scaled_local(Vector3(size.x, 1.0, size.y)), Vector3(at.x, HEIGHT, at.z))
	var skin: ShaderMaterial = plate.material_override
	skin.set_shader_parameter(&"size", size)
	skin.set_shader_parameter(&"wide", wide)
	skin.set_shader_parameter(&"tint", tint)
	skin.set_shader_parameter(&"lit", _lit)
