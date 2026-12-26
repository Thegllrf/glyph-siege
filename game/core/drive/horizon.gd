extends Node3D
## Everything beyond the board, from near to far: watchtowers and bridges, ruins of older
## battles, four layers of ink mountains, the sea of clouds and the sky. No collisions.
const Relics := preload("res://scene/relics.gd")
const Fields := preload("res://scene/fields.gd")
const INK := Color("26383a")
const TILE := Color("35484a")
const GILT := Color("b99a68")
const BEAM := Color("664439")
const GLOW := Color("ffb45a",0) # No alpha marks a lit window.
const FOOT := -15.0
## Distance, lowest ridge, height of the peaks, peaks per radian, seed.
const LAYERS := [[66.0,-9.0,16.0,5.2,8],[88.0,-6.0,26.0,3.6,12],[112.0,-2.0,37.0,2.7,23],[138.0,2.0,42.0,2.2,40]]
## The title and every new game show the same meshes.
static var _cast := {}
var surface := SurfaceTool.new()
var evening: Node
var _skins: Array[ShaderMaterial] = []

## The arena holds the evening, which colours all of it and lets it change with the rounds.
func open(world: Environment) -> void:
	# The dome covers the picture in every direction, so nothing has to be drawn before it. A plain colour
	# would cost a whole extra pass over the screen, only for the fog in front of it.
	world.background_mode = Environment.BG_KEEP
	evening = get_parent().evening
	match get_parent().field:
		Fields.SNOW:
			_snow()
		Fields.FOUNDRY:
			_foundry()
		_:
			_show(_piece("towers",_towers),"res://scene/relic.gdshader")
			_show(_piece("mountains",_mountains),"res://scene/ridge.gdshader")
			_sheet("res://scene/sea.gdshader",-14.0,false)
			_sheet("res://scene/sea.gdshader",-9.0,true)
			_show(_piece("motes",_motes),"res://scene/motes.gdshader").extra_cull_margin = 30
	_show(_piece("dome",_dome),"res://scene/heaven.gdshader").extra_cull_margin = 16384

func _piece(name: String, make: Callable) -> Mesh:
	if not _cast.has(name):
		_cast[name] = make.call()
	return _cast[name]

## A cold valley: the gate of the pass and the long wall, snow on the ground and in the air.
func _snow() -> void:
	_show(Fields.mesh("res://scene/snow/pass.glb"),"res://scene/relic.gdshader")
	_show(_piece("mountains",_mountains),"res://scene/ridge.gdshader").material_override.set_shader_parameter("snow",1.0)
	_sheet("res://scene/snow/drifts.gdshader",-9.4,false)
	_sheet("res://scene/sea.gdshader",-15.0,true)
	_show(_piece("flakes",_flakes),"res://scene/snow/flakes.gdshader").extra_cull_margin = 16384

## The hall of the foundry over its sea of metal. The mist is smoke that glows from below.
func _foundry() -> void:
	_show(Fields.mesh("res://scene/foundry/hall.glb"),"res://scene/relic.gdshader").material_override.set_shader_parameter("under",1.0)
	_sheet("res://scene/foundry/melt.gdshader",-13.0,false)
	_sheet("res://scene/sea.gdshader",-9.5,true)
	_show(_piece("motes",_motes),"res://scene/motes.gdshader").extra_cull_margin = 30

func _sheet(path: String, level: float, upper: bool) -> void:
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(300,210)
	sheet.subdivide_width = 75
	sheet.subdivide_depth = 53
	var sea := _show(sheet,path)
	sea.position = Vector3(0,level,-58)
	sea.sorting_offset = 0.0 if upper else -400.0
	sea.material_override.set_shader_parameter("upper",upper)

func _exit_tree() -> void:
	if evening:
		evening.undress(_skins)

func _towers() -> Mesh:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	var spans := [Vector3(-66,1,-46),Vector3(-45,2,-57),Vector3(-31,-2,-51),
		Vector3(-17,-1,-45),Vector3(4,-5.2,-58),Vector3(23,-.8,-40),
		Vector3(37,1,-45),Vector3(56,2,-38),Vector3(76,1,-61)]
	for i in spans.size():
		var p: Vector3 = spans[i]
		var levels: int = [4,2,1,3,1,4,2,3,4][i]
		_beacon(p,levels,1.03 if i%2 == 1 else .90)
		if i > 0:
			_bridge(spans[i-1],p)
	Relics.new().carve(surface)
	surface.generate_normals()
	surface.index() # Shared corners are worked out once: a third fewer.
	return surface.commit()

func _show(mesh: Mesh, path: String) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	var skin := ShaderMaterial.new()
	skin.shader = load(path)
	piece.mesh = mesh
	piece.material_override = evening.dress(skin)
	_skins.append(skin)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)
	return piece

## One strip per layer. The nearest comes first, so that it hides the others early.
func _mountains() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in LAYERS.size():
		var far: float = LAYERS[i][0]
		var noise := FastNoiseLite.new()
		noise.seed = LAYERS[i][4]
		noise.fractal_octaves = 5
		noise.fractal_gain = .44
		noise.frequency = 1.0
		var last := Vector3.ZERO
		var steps := 420
		for k in steps+1:
			var angle := lerpf(-1.3,1.3,float(k)/steps)
			# Broad walls with a few leaning needles, as in a painted scroll.
			var lean: float = angle*LAYERS[i][3]+noise.get_noise_2d(angle*7.0,60.0)*.09
			var peak := pow(clampf(.50+noise.get_noise_2d(lean,7.0)*1.02,0.0,1.0),1.5)
			peak += pow(1.0-absf(noise.get_noise_2d(lean*1.7,19.0)),7.0)*.34*(.35+peak)
			var gap := 1.0-.62*exp(-pow(angle*2.7,2.0))*(1.0-.14*i)
			var top: float = LAYERS[i][1]+LAYERS[i][2]*peak*gap+noise.get_noise_2d(angle*95.0,31.0)*.9
			var next := Vector3(sin(angle)*far,maxf(top,FOOT+1.0),-cos(angle)*far)
			if k > 0:
				var foot_a := Vector3(last.x,FOOT,last.z)
				var foot_b := Vector3(next.x,FOOT,next.z)
				var u := (angle+1.3)*far
				var v := u-2.6*far/steps
				tool.set_uv2(Vector2(i/3.0,0))
				for corner: Array in [[last,v],[next,u],[foot_b,u],[last,v],[foot_b,u],[foot_a,v]]:
					var ridge: float = last.y if corner[1] == v else next.y
					tool.set_uv(Vector2(corner[1],ridge-corner[0].y))
					tool.add_vertex(corner[0])
			last = next
	tool.index()
	return tool.commit()

func _dome() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 48:
		for row in 18:
			for corner: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
				var angle := (k+corner.x)/48.0*TAU
				var up := ((row+corner.y)/18.0-.5)*PI
				tool.add_vertex(Vector3(sin(angle)*cos(up),sin(up),-cos(angle)*cos(up))*160.0)
	tool.index()
	return tool.commit()

func _motes() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dice := RandomNumberGenerator.new()
	dice.seed = 9
	for i in 190:
		var far := i >= 160
		var home := Vector3(dice.randf_range(-20,17),dice.randf_range(-3,1),dice.randf_range(-24,14))
		if far:
			home = Vector3(dice.randf_range(-62,48),dice.randf_range(-6,0),dice.randf_range(-78,-34))
		tool.set_color(Color(1,1,1,1 if far else 0))
		tool.set_uv2(Vector2(dice.randf(),0))
		for corner: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
			tool.set_uv(corner)
			tool.add_vertex(home)
	return tool.commit()

## Places in a box of 1 by 1 by 1. The shader hangs the box around the camera.
func _flakes() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	for i in 1100:
		var home := Vector3(dice.randf(),dice.randf(),dice.randf())
		tool.set_uv2(Vector2(dice.randf(),0))
		for corner: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
			tool.set_uv(corner)
			tool.add_vertex(home)
	return tool.commit()

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color) -> void:
	for point: Vector3 in [a,b,c,a,c,d]:
		surface.set_color(Color(col,1.0-col.a))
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
				_bar(post,post+Vector3.RIGHT*half*.20,.04,.84,GLOW if (k+i)%3 else GILT)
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
