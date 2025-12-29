extends Node3D
## The receipt owns its presentation and attraction. The round owns the reward.

signal collected()

const Say := preload("res://tongue/say.gd")
const MIN_DISPLAY := 1.2
const MAGNET_RADIUS := 4.0
const AUTO_PULL := 3.0

var _pilot: Node3D
var _paper := Node3D.new()
var _beacon := Node3D.new()
var _age := 0.0
var _flight := 0.0
var _done := false


func setup(pilot: Node3D) -> void:
	if _done or _pilot != null:
		return
	_pilot = pilot
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_beacon)
	add_child(_paper)
	_beacon_mesh()
	_ticket_stack()
	_pose()


func _physics_process(delta: float) -> void:
	if _done or get_tree().paused:
		return
	if not is_instance_valid(_pilot) or _pilot.is_queued_for_deletion() or not _pilot.is_inside_tree():
		_done = true
		queue_free()
		return
	_age += delta
	var target := _pilot.global_position
	target.y = global_position.y
	if _age >= MIN_DISPLAY and (_flight > 0.0 or _age >= AUTO_PULL or global_position.distance_to(target) <= MAGNET_RADIUS):
		_flight += delta
		var speed := minf(25.0, 4.0 + _flight * 20.0)
		global_position = global_position.move_toward(target, delta * speed)
		if _flight >= 0.28 and global_position.distance_to(target) < 0.65:
			_done = true
			hide()
			collected.emit()
			queue_free()
			return
	_pose()


func _pose() -> void:
	_paper.position.y = 1.62 + sin(_age * 4.0) * 0.12 + 0.65 * minf(_flight * 3.5, 1.0)
	_paper.rotation = Vector3(-0.72, 0, sin(_age * 3.2) * 0.08)
	var reveal := lerpf(0.32, 1.0, smoothstep(0, 0.24, _age))
	_paper.scale = Vector3(1 + 0.28 * smoothstep(0, 0.23, _flight), 1, 1) * reveal
	_beacon.scale.y = (1.0 + 0.10 * sin(_age * 5.2)) * (1.0 - 0.98 * smoothstep(0, 0.25, _flight))


func _mesh(parent: Node3D, mesh: Mesh, center: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	part.mesh = mesh
	part.material_override = mat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.position = center
	parent.add_child(part)
	return part


func _panel(x: float, y: float, z: float, width: float, height: float, color: Color) -> MeshInstance3D:
	var tile := BoxMesh.new()
	tile.size = Vector3(width, height, 0.024)
	return _mesh(_paper, tile, Vector3(x, y, z), color)


func _ticket_stack() -> void:
	var bronze := Color("a74a09")
	var edge := Color("ffe790")
	var seal := Color("cb2920")
	_panel(-0.06, -0.09, -0.10, 2.0, 1.05, bronze).rotation.z = -0.18
	_panel(0.03, -0.04, -0.06, 2.0, 1.05, Color("ff9914")).rotation.z = 0.14
	_panel(0, 0, 0, 2.10, 1.12, edge)
	_panel(0, 0, 0.03, 2.03, 1.05, bronze)
	_panel(0, 0, 0.06, 1.96, 0.98, Color("ffca41"))
	for side in [-1, 1]:
		_panel(-0.18, side * 0.33, 0.09, 1.35, 0.032, bronze)
	for i in 5:
		_panel(0.54, i * 0.18 - 0.36, 0.09, 0.028, 0.10, bronze)
	_panel(0.76, -0.22, 0.12, 0.47, 0.47, seal).rotation.z = -0.15
	_panel(0.76, -0.22, 0.15, 0.37, 0.37, edge).rotation.z = -0.15
	_panel(0.76, -0.22, 0.18, 0.30, 0.30, seal).rotation.z = -0.15
	for axis in [0, 1]:
		_panel(0.76, -0.22, 0.21, 0.21, 0.065, edge).rotation.z = -0.15 + axis * PI * 0.5
	var title := Label3D.new()
	title.text = "医药费"
	title.font_size = 72
	if Say.code != "zh": # In two lines when it is long.
		var font := Say.THEME.default_font
		var rows := Say.rows(font, Say.of("医药费"), 50, 225)
		title.text = "\n".join(rows)
		title.font_size = 72 if rows.size() == 1 else 50
		for row in rows:
			title.font_size = Say.fit(font, row, title.font_size, 225, 24)
	title.pixel_size = 0.006
	title.outline_size = 0
	title.modulate = Color("542009")
	title.position = Vector3(-0.18, 0.0, 0.12)
	_paper.add_child(title)


func _beacon_mesh() -> void:
	for radius in [0.64, 0.83]:
		var ring := TorusMesh.new()
		ring.outer_radius = radius
		ring.inner_radius = radius - 0.055
		ring.rings = 40
		ring.ring_segments = 5
		_mesh(_beacon, ring, Vector3.UP * 0.065, Color("ffca40"))
	for i in 3:
		var shaft := CylinderMesh.new()
		shaft.bottom_radius = 0.13 + i * 0.24
		shaft.top_radius = shaft.bottom_radius * 0.62
		shaft.height = 3.6 - i * 0.5
		shaft.radial_segments = 24
		_mesh(_beacon, shaft, Vector3.UP * shaft.height * 0.5, Color(1, 0.58, 0.04, 0.28 - i * 0.075))
