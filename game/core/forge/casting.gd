extends RefCounted
## Bake hard-edged panels and annular castings to a few static mesh surfaces.
## Parts are defined in local XZ, with Y up. Frame selects an assembly jig.

const PALETTE := ["0e171e", "22313c", "3b4c52", "738589", "a76d37", "e3b66c", "15cab2", "fc9136"]
var frame := Transform3D.IDENTITY
var tools := {}

func _quad(key: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	if not tools.has(key):
		var batch := SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[key] = batch
	var tool: SurfaceTool = tools[key]
	tool.set_normal(frame.basis * (c-a).cross(b-a).normalized())
	var va := frame*a
	var vc := frame*c
	tool.add_vertex(va)
	tool.add_vertex(frame*b)
	tool.add_vertex(vc)
	if a != d:
		tool.add_vertex(va)
		tool.add_vertex(vc)
		tool.add_vertex(frame*d)

# Bevel the exposed edge of a clipped rectangular plate.
func plate(key: int, center: Vector3, size: Vector3, cut := 0.0, bevel := 0.0) -> void:
	var x := size.x * 0.5
	var z := size.z * 0.5
	var rise := Vector3.UP * size.y * 0.5
	var loop := [Vector3(-x+cut,0,-z), Vector3(x-cut,0,-z),
		Vector3(x,0,-z+cut), Vector3(x,0,z-cut), Vector3(x-cut,0,z),
		Vector3(-x+cut,0,z), Vector3(-x,0,z-cut), Vector3(-x,0,-z+cut)]
	for i in 8:
		var a: Vector3 = loop[i]
		var b: Vector3 = loop[(i+1)%8]
		if a == b:
			continue
		var top_a := center + rise + a - a.sign()*bevel
		var top_b := center + rise + b - b.sign()*bevel
		var edge := center + rise - Vector3.UP*bevel
		_quad(key, center+rise, top_a, top_b, center+rise)
		if bevel > 0.0:
			_quad(key, top_b, top_a, edge+a, edge+b)
		_quad(key, edge+b, edge+a, center-rise+a, center-rise+b)
		_quad(key, center-rise, center-rise+b, center-rise+a, center-rise)

func arc(key: int, inner: float, outer: float, y: float, height: float,
		start := 0.0, sweep := TAU, steps := 96) -> void:
	var top := Vector3.UP*y
	var down := Vector3.DOWN*height
	var a := Vector3(sin(start),0,cos(start))
	for i in steps:
		var t := start + sweep*float(i+1)/steps
		var b := Vector3(sin(t),0,cos(t))
		var p := top + a*inner
		var q := top + b*inner
		var u := top + b*outer
		var v := top + a*outer
		_quad(key,p,q,u,v)
		_quad(key,v,u,u+down,v+down)
		_quad(key,q,p,p+down,q+down)
		if sweep < TAU:
			if i == 0:
				_quad(key,p,v,v+down,p+down)
			if i == steps-1:
				_quad(key,u,q,q+down,u+down)
		a = b

func bake(parent: Node3D) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for key: int in tools:
		var color := Color(PALETTE[key])
		var tool: SurfaceTool = tools[key]
		if key < 6:
			var metal := ShaderMaterial.new()
			metal.shader = preload("res://core/forge/bronze.gdshader")
			metal.set_shader_parameter("tint",color)
			metal.set_shader_parameter("metal",.70 if key >= 2 else .48)
			metal.set_shader_parameter("finish",.32 if key >= 3 else .55)
			tool.set_material(metal)
		else:
			var lamp := StandardMaterial3D.new()
			lamp.albedo_color = color
			lamp.metallic = .7
			lamp.roughness = .32
			lamp.emission_enabled = true
			lamp.emission = color
			lamp.emission_energy_multiplier = 1.46
			tool.set_material(lamp)
		tool.commit(mesh)
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	parent.add_child(piece)
	return piece
