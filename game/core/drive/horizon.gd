extends Node3D
## Distant hilltop beacons and suspended walkways. One shared mesh, no collisions.
var surface := SurfaceTool.new()
const INK := Color("26383a")
const TILE := Color("35484a")
const GILT := Color("b99a68")
const BEAM := Color("664439")

func open(world: Environment) -> void:
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_512
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	var clouds := ShaderMaterial.new()
	clouds.shader = preload("res://core/drive/peaks.gdshader")
	sky.sky_material = clouds
	world.sky = sky
	world.background_mode = Environment.BG_SKY
	world.fog_sky_affect = .045
	world.fog_light_color = Color("a3937e")
	world.fog_light_energy = .24
	world.fog_density = .0046
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spans := [Vector3(-66,1,-46),Vector3(-45,2,-57),Vector3(-31,1,-51),
		Vector3(-17,-1,-45),Vector3(4,-3.8,-58),Vector3(23,-.8,-40),
		Vector3(37,1,-45),Vector3(56,2,-38),Vector3(76,1,-61)]
	for i in spans.size():
		var p: Vector3 = spans[i]
		var levels: int = [4,2,1,3,1,4,2,3,4][i]
		_beacon(p,levels,1.03 if i%2 == 1 else .90)
		if i > 0:
			_bridge(spans[i-1],p)
	var mesh := MeshInstance3D.new()
	var stone := StandardMaterial3D.new()
	stone.vertex_color_use_as_albedo = true
	stone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stone.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.set_material(stone)
	mesh.mesh = surface.commit()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	surface.clear()

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color) -> void:
	for point: Vector3 in [a,b,c,a,c,d]:
		var mist := 1.0 - smoothstep(-9.,4.0,point.y)
		surface.set_color(col.lerp(Color("859690"),mist*.81))
		surface.add_vertex(point)

func _bar(a: Vector3,b: Vector3,w:float,h:float,col:Color) -> void:
	var side := (b-a).normalized().cross(Vector3.UP) * w*.5
	var lift := Vector3.UP*h
	_quad(a-side,b-side,b-side+lift,a-side+lift,col)
	_quad(a+side,b+side,b+side+lift,a+side+lift,col.lightened(.06))
	_quad(a-side+lift,b-side+lift,b+side+lift,a+side+lift,col.lightened(.14))

func _bridge(a:Vector3,b:Vector3) -> void:
	_bar(a,b,1.85,.35,INK)
	for s in [-.82,.82]:
		var rail := Vector3(0,1.06,s)
		_bar(a+rail,b+rail,.08,.07,GILT)
		for k in 14:
			var p := a.lerp(b,k/14.) + Vector3(0,.3,s)
			_bar(p,p+Vector3(.15,0,0),.13,.86,INK)

func _beacon(base:Vector3, levels:int, s:float) -> void:
	# Sheer fluted mountain spurs under the watchtowers.
	for j in 23:
		var a := j * TAU / 23.
		var b := (j+1) * TAU / 23.
		var u := Vector3(cos(a),0,sin(a))
		var v := Vector3(cos(b),0,sin(b))
		var r := 2.76 + .49*cos(a*7.)
		var t := 2.76 + .49*cos(b*7.)
		var down := base - Vector3.UP*24.
		_quad(base+u*r,base+v*t,down+v*t*2.4,down+u*r*2.4,INK.lightened(.07+.06*cos(a*7.)))
	_bar(base-Vector3.RIGHT*2.95, base+Vector3.RIGHT*2.95,5.9,.39,TILE)
	for i in levels:
		var p := base+Vector3.UP*(.4+i*2.46*s)
		var size := s*(1.0-.095*i)
		var half := 1.75*size
		_bar(p-Vector3.RIGHT*half,p+Vector3.RIGHT*half,2.*half,2.32*s,INK)
		_bar(p-Vector3.RIGHT*half,p+Vector3.RIGHT*half,2.*half+.24,.20,GILT)
		for k in range(-3,4):
			var post := p+Vector3(k*half/3,.16,half+.03)
			_bar(post,post+Vector3.RIGHT*.09,.09,1.96,BEAM)
			if k<3:
				post += Vector3(.12,.34,0)
				_bar(post,post+Vector3.RIGHT*half*.20,.04,.84,Color("ffcd76") if (k+i)%3 else GILT)
		p.y+=1.76*s
		for face in 4:
			var axis := Basis(Vector3.UP,face*PI*.5)
			for k in range(-10,10):
				var u := k*.1
				var v := (k+1)*.1
				var a := p+axis*Vector3(3.42*u,.93*pow(absf(u),5.),3.42)*size
				var b := p+axis*Vector3(3.42*v,.93*pow(absf(v),5.),3.42)*size
				var c := p+axis*Vector3(1.35*v,1.25,1.35)*size
				var d := p+axis*Vector3(1.35*u,1.25,1.35)*size
				_quad(a,b,c,d,TILE if face%2 else INK)
				_quad(a,b,b-Vector3.UP*.21,a-Vector3.UP*.21,BEAM)
				_bar(a,b,.09,.058,GILT)
				_bar(a,d,.044,.028,TILE.lightened(.1))
				if i==levels-1:
					_quad(d,c,p+Vector3.UP*2.28,p+Vector3.UP*2.28,TILE)
	var top := base + Vector3.UP*(levels*2.46*s+.96)
	_bar(top,top+Vector3.RIGHT*.12,.13,1.74,GILT)
