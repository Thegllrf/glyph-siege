extends RefCounted
## The few meshes of the arrivals and endings.

const GRAIN := preload("res://scene/grain.png")


static func flat(shader: Shader, wide: float, priority: int) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * wide
	return _piece(plane, shader, priority)


## Stands upright and looks to +Z, with its centre at the origin.
static func upright(shader: Shader, wide: float, priority: int) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * wide
	return _piece(quad, shader, priority)


static func motes(count: int, look: Dictionary) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		tool.set_uv2(Vector2(fmod(i * .618034, 1.0), fmod(i * .754878, 1.0)))
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			tool.set_uv(corner)
			tool.add_vertex(Vector3.ZERO)
	var piece := _piece(tool.commit(), preload("res://finale/motes.gdshader"), 3)
	for name: String in look:
		piece.material_override.set_shader_parameter(name, look[name])
	return piece


static func _piece(mesh: Mesh, shader: Shader, priority: int) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	var skin := ShaderMaterial.new()
	skin.shader = shader
	skin.render_priority = priority
	skin.set_shader_parameter(&"grain", GRAIN)
	piece.mesh = mesh
	piece.material_override = skin
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.extra_cull_margin = 20.0 # The shaders move the corners.
	return piece
