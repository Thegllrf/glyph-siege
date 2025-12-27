extends "res://glyph/factory.gd".Drive
## 車 without a hull: the keel, the walls, the axle and the beam on the turntable are its strokes. A shot is a cut
## of stroke 1: the whole beam slews around the mast with a cleaver at each end. The machine keeps its wheels on the
## board. The beam swings a little and the cleaver a lot, so that 一 stays level while it fights. In the high view it rears up a little, so that its bow looks into the camera.
const AXLE := Vector3(0, .78, -.2)
const FACE := Vector3(0, .2516, .9678) ## The core looks up a little.
const REARING := .30 ## In radians, in the high view.
const Beam := preload("res://art2b/beam.gdshader")
const Dust := preload("res://art2b/dust.gd")
var dust: GPUParticles3D
var beam: Node3D
var wheels: Array[Node3D] = []
var tips: Array[Vector3] = []
var flow := Vector2.ZERO
var rolled := 0.0
var gear := 1.0
var since := 9.0
var slew := 0.0
var steer := 0.0
var packed := false
var _last := Vector3.INF


func install(armor: MeshInstance3D, text: String) -> void:
	hull = armor
	model = text
	rest = hull.position
	beam = hull.get_node("Stroke_1")
	iris = hull.get_node("Iris")
	for side in ["L", "R"]:
		var rail: MeshInstance3D = beam.get_node("Rail" + side)
		rails.append(rail)
		sockets.append(rail.position)
		var tip := Vector3.ZERO
		for point in rail.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if point.length_squared() > tip.length_squared():
				tip = point
		tips.append(tip)
	for part in hull.find_children("Wheel*", "Node3D", true, false):
		wheels.append(part)
	for x: float in [-1.24, 1.24]:
		_lamp(Vector3(x, 1.116, .26), Vector3(x * .12, -.16, 1), 7.5, 1.25, .16)
	var fire := OmniLight3D.new()
	fire.position = Vector3(0, 1.75, .95)
	fire.light_color = Color("e2f1ea")
	fire.light_energy = 1.25
	fire.omni_range = 2.8
	hull.add_child(fire)
	dust = Dust.cloud(26, 1.15, Vector3(2.1, .10, .5), .55, 1.9)
	dust.amount_ratio = 0.0
	dust.position = Vector3(0, .15, -.7)
	hull.add_child(dust)
	_process(0.0)


## A searchlight one can see in the dust: a cone, no volume.
func _lamp(at: Vector3, way: Vector3, reach: float, wide: float, power: float) -> void:
	var cone := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = .10
	mesh.bottom_radius = wide
	mesh.height = reach
	mesh.radial_segments = 24
	mesh.rings = 6
	mesh.cap_top = false
	mesh.cap_bottom = false
	cone.mesh = mesh
	var glow := ShaderMaterial.new()
	glow.shader = Beam
	glow.set_shader_parameter(&"power", power)
	glow.set_shader_parameter(&"reach", reach)
	cone.material_override = glow
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.basis = Basis(Quaternion(Vector3.DOWN, way.normalized()))
	cone.position = at + way.normalized() * reach * .5
	hull.add_child(cone)


func recoil(aim: Vector3) -> void:
	direction = Vector3(aim.x, 0.0, aim.z).normalized()
	kick = 1.0
	active = 1 - active
	since = 0.0
	_process(0.0)


func muzzle(side: int) -> Vector3:
	var i := active if side < 0 else side
	return rails[i].to_global(tips[i])


func _process(delta: float) -> void:
	age += delta
	since += delta
	kick = move_toward(kick, 0.0, delta * 4.0)
	if charged:
		deployment = minf(1.0, deployment + delta * 1.65)
	_feel(delta)
	var open := smoothstep(0.0, 1.0, deployment)
	var mount := hull.get_parent() as Node3D
	var tilt := mount.rotation if mount else Vector3.ZERO
	var high := clampf((-rad_to_deg(tilt.x) - 9.0) / 23.0, 0.0, 1.0)
	var bounce := sin(age * 23.0) * .006 * minf(1.0, flow.length())
	var stand := Basis(Vector3.UP, steer) * Basis(Vector3.RIGHT, -REARING * high - .05 * flow.y + bounce - .05 * kick * kick) * Basis(Vector3.BACK, -.05 * flow.x)
	var frame := Basis.from_euler(tilt)
	hull.transform = Transform3D(frame.inverse() * stand, rest + frame.inverse() * (AXLE - stand * AXLE + direction * .06 * kick * kick))
	# The cut: drawn back, through, and slowly home again. It weighs forty tons.
	var way := -1.0 if active else 1.0
	var cut := lerpf(-.35, 1.0, 1.0 - pow(1.0 - clampf(since / .13, 0.0, 1.0), 3.0)) * (1.0 - smoothstep(.16, .62, since))
	slew = lerpf(slew, way * cut, 1.0 - exp(-40.0 * delta)) if delta > 0.0 else slew
	beam.rotation.y = .34 * slew + .015 * sin(age * .9)
	for i in 2:
		rails[i].rotation.y = slew * (1.25 if i == active else .15)
		rails[i].position = sockets[i] + Vector3(.16 * open * signf(sockets[i].x), 0, 0)
	iris.rotate_object_local(FACE, delta * (.8 + 2.5 * open + 8.0 * kick))
	for wheel in wheels:
		wheel.rotation.x = rolled / (.45 if wheel.name == "WheelB" else .855)


func _feel(delta: float) -> void:
	var unit := hull.get_parent_node_3d()
	if delta <= 0.0 or not unit or not unit.is_inside_tree():
		return
	var step := unit.global_position - _last
	_last = unit.global_position
	var now := Vector2(step.x, step.z) / (delta * 7.2)
	if not now.length() < 2.0:
		return
	flow = flow.lerp(now, 1.0 - exp(-7.0 * delta))
	dust.amount_ratio = clampf(flow.length(), 0.0, 1.0)
	if absf(flow.y) > .15:
		gear = signf(flow.y)
	rolled += gear * minf(1.0, flow.length()) * 7.2 * delta
	steer = lerpf(steer, .22 * gear * flow.x, 1.0 - exp(-5.0 * delta))
