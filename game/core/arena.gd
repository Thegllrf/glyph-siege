extends Node3D

const Cast := preload("res://core/forge/casting.gd")
const INK := 0
const IRON := 1
const STEEL := 2
const SILVER := 3
const BRONZE := 4
const GOLD := 5
const JADE := 6
const LAMP := 7
const DECK_CENTER := Vector3(1.68,0,0)

var environment := Environment.new()
var hero: Node3D
var time := 0.0
var menu_set := Node3D.new()
var _court := Node3D.new()
var _dial: Node3D


func _ready() -> void:
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("0c1115")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("cfdedc")
	environment.ambient_light_energy = .48
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.glow_enabled = true
	environment.glow_intensity = .84
	environment.glow_bloom = .025
	environment.fog_enabled = true
	environment.fog_density = .007
	environment.fog_light_color = Color("51483c")
	environment.fog_light_energy = .46
	var sky := Sky.new()
	var gradient := ProceduralSkyMaterial.new()
	gradient.sky_top_color = Color("586873")
	gradient.sky_horizon_color = Color("fde8b7")
	gradient.ground_horizon_color = Color("66564c")
	gradient.ground_bottom_color = Color("09111a")
	sky.sky_material = gradient
	environment.sky = sky
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	world.environment = environment
	add_child(world)
	for side in 2:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-42,-36,0) if side == 0 else Vector3(-33,139,0)
		light.light_energy = 1.35 if side == 0 else 1.71
		light.light_color = Color("ffe9c2") if side == 0 else Color("bdeaf2")
		light.light_specular = .46 if side == 0 else .24
		light.shadow_enabled = side == 0
		light.directional_shadow_max_distance = 54
		add_child(light)
	_court.name = "Chessboard"
	add_child(_court)
	_board()
	add_child(menu_set)
	set_process(false)


func _panel(root: Node3D, mesh: Mesh, pos: Vector3, shader: Shader) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	var mat := ShaderMaterial.new()
	mat.shader = shader
	obj.mesh = mesh
	obj.position = pos
	obj.material_override = mat
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(obj)
	return obj


func _board() -> void:
	var slab := PlaneMesh.new()
	slab.size = Vector2(28.86,28.86)
	_panel(_court,slab,Vector3.DOWN*.02,preload("res://core/ground.gdshader"))
	var frame := Cast.new()
	frame.plate(INK,Vector3(0,-.9,0),Vector3(30,1.7,30),.42,.04)
	frame.plate(BRONZE,Vector3(0,-.56,0),Vector3(30.6,.12,30.6),.47,.025)
	frame.plate(IRON,Vector3(0,-.88,0),Vector3(31,.44,31),.64,.09)
	frame.plate(INK,Vector3(0,-1.7,0),Vector3(30.75,1.1,30.75),1.27,.08)
	for side in 4:
		frame.frame = Transform3D(Basis(Vector3.UP,side*PI/2),Vector3.ZERO)
		frame.plate(BRONZE,Vector3(0,-.06,14.46),Vector3(28.9,.15,.12),.02,.012)
		for i in 12:
			var c := Vector3((i-5.5)*2.4,0,15.03)
			frame.plate(IRON,c+Vector3.DOWN*.23,Vector3(2.37,.46,.99),.13,.047)
			frame.plate(STEEL,c+Vector3.UP*.015,Vector3(2.32,.10,.78),.12,.024)
			frame.plate(INK,c+Vector3.UP*.067,Vector3(1.84,.014,.35),.087)
			frame.plate(LAMP,c+Vector3.UP*.079,Vector3(1.36,.016,.055),.015)
			frame.plate(BRONZE,c+Vector3(0,-.24,.44),Vector3(2.30,.29,.28),.083,.038)
			for s in [-1,1]:
				var at := c+Vector3(s*.96,.081,0)
				frame.plate(BRONZE,at,Vector3(.16,.068,.74),.048,.01)
				frame.plate(GOLD,at+Vector3.UP*.04,Vector3(.063,.015,.43))
			for j in 6:
				frame.plate(STEEL,c+Vector3((j-2.5)*.32,-.50,.465),Vector3(.13,.68,.08),.02)
		frame.frame.origin = frame.frame.basis*Vector3(15,0,15)
		frame.arc(IRON,.001,.84,.075,.78,PI/8,TAU,8)
		frame.arc(BRONZE,.53,.80,.14,.15,PI/8,TAU,8)
		frame.arc(INK,.001,.53,.085,.12,0,TAU,32)
		frame.arc(JADE,.425,.46,.108,.035,0,TAU,32)
		frame.arc(GOLD,.001,.30,.21,.14,PI/8,TAU,8)
	frame.bake(_court)
	var ink := SystemFont.new()
	ink.font_names = PackedStringArray(["Songti SC","STSong","SimSun","Noto Serif CJK SC","PingFang SC"])
	for x in [-1,1]:
		var title := Label3D.new()
		title.text = "楚　河" if x < 0 else "漢　界"
		title.font = ink
		title.font_size = 192
		title.pixel_size = .009
		title.outline_size = 0
		title.modulate = Color("b58d59ac")
		title.position = Vector3(x*7.35,-.012,0)
		title.rotation.x = -PI/2
		title.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_court.add_child(title)


func showroom() -> void:
	_court.hide()
	environment.tonemap_exposure = .68
	environment.ssao_enabled = true
	environment.ssao_radius = .48
	environment.ssao_intensity = 2.1
	environment.ambient_light_energy = .37
	var cam := Camera3D.new()
	cam.fov = 36
	var lens := CameraAttributesPractical.new()
	lens.dof_blur_far_enabled = true
	lens.dof_blur_far_distance = 9.8
	lens.dof_blur_far_transition = 6.8
	lens.dof_blur_amount = .20
	cam.attributes = lens
	cam.position = Vector3(0,3.35,6.96)
	menu_set.add_child(cam)
	cam.look_at(Vector3(0,1.5,0))
	var curtain := QuadMesh.new()
	curtain.size = Vector2(33,16.5)
	_panel(menu_set,curtain,Vector3(4.28,0,-11),preload("res://core/forge/mist.gdshader"))
	_plinth()
	_gate()
	_spot(Vector3(4.5,5.5,-1.65),Color("ffc679"),4.5)
	_spot(Vector3(-1.4,2.8,2.3),Color("bcfff8"),1.15)
	hero = Node3D.new()
	hero.scale = Vector3.ONE * .965
	menu_set.add_child(hero)
	_process(0)
	set_process(true)


func _spot(pos: Vector3, tint: Color, energy: float) -> void:
	var light := SpotLight3D.new()
	light.position = pos
	light.light_color = tint
	light.light_energy = energy
	light.spot_range = 9
	light.spot_angle = 33
	light.spot_angle_attenuation = 1.8
	menu_set.add_child(light)
	light.look_at(DECK_CENTER+Vector3.UP*1.1)


func _plinth() -> void:
	var deck := Cast.new()
	deck.plate(INK,Vector3(0,-1.58,0),Vector3(28,.1,18))
	for tier in 4:
		var radius := 3.51+tier*.74
		var level := -.61-.2*tier
		deck.arc(IRON,radius-.63,radius,level,.32,0,TAU,48)
		deck.arc(BRONZE,radius-.13,radius-.06,level+.01,.03)
		for segment in 16:
			deck.arc(BRONZE,radius-.611,radius-.58,level+.012,.017,segment*PI/8+.024,.22,6)
	deck.arc(INK,.001,2.57,-.54,1.04,PI/12,TAU,12)
	deck.arc(BRONZE,2.39,2.48,-.52,.028,PI/12,TAU,12)
	deck.arc(IRON,.001,2.32,-.29,.36,PI/12,TAU,12)
	deck.arc(BRONZE,2.0,2.26,-.27,.11,PI/12,TAU,12)
	deck.arc(INK,.001,1.98,-.03,.3)
	deck.arc(GOLD,1.88,1.93,-.018,.035)
	deck.arc(IRON,.001,1.68,.048,.08)
	deck.arc(BRONZE,1.62,1.665,.058,.015)
	deck.arc(JADE,1.49,1.504,.054,.008)
	deck.arc(SILVER,1.36,1.405,.060,.025)
	deck.arc(BRONZE,.92,.938,.056,.016)
	deck.arc(BRONZE,.84,.846,.056,.016)
	deck.arc(INK,.001,.76,.06,.014)
	deck.arc(JADE,.63,.648,.067,.016)
	deck.arc(STEEL,.001,.58,.066,.008,PI/8,TAU,8)
	for i in 24:
		var t := i*TAU/24
		deck.arc(STEEL,1.73,1.86,.008,.039,t+.007,.247,6)
		deck.arc(IRON,1.968,2.17,-.073,.205,t+.013,.236,6)
		deck.arc(GOLD if i%3 == 0 else BRONZE,2.025,2.15,-.067,.022,t+.023,.216,6)
		deck.arc(LAMP,1.952,1.99,-.113,.046,t+.03,.202,6)
	for i in 120:
		var major := i%5 == 0
		deck.frame = Transform3D(Basis(Vector3.UP,i*TAU/120),Vector3.ZERO)
		deck.plate(GOLD if major else STEEL,Vector3(0,.056,1.215),Vector3(.023 if major else .012,.012,.195 if major else .081))
		if i%15 == 0:
			deck.plate(INK,Vector3(0,.013,1.944),Vector3(.225,.094,.56),.061,.013)
			deck.plate(BRONZE,Vector3(0,.059,1.944),Vector3(.15,.026,.44),.04,.007)
			deck.plate(LAMP,Vector3(0,.076,1.944),Vector3(.032,.012,.16))
	deck.bake(menu_set).position = DECK_CENTER


func _gate() -> void:
	var hall := Cast.new()
	for i in range(-6,7):
		if i == 0:
			continue
		var q := Vector3(3.52+i*3.54,0,-8.5)
		hall.plate(IRON,q+Vector3.DOWN*.82,Vector3(1.75,1.28,1.82),.24,.12)
		hall.plate(BRONZE,q+Vector3.DOWN*.34,Vector3(1.92,.114,1.89),.29,.04)
		hall.plate(GOLD,q+Vector3.DOWN*.51,Vector3(1.78,.028,1.86),.25)
		hall.plate(INK,q,Vector3(1.18,14,1.31),.22,.05)
		hall.plate(IRON,q+Vector3.BACK*.67,Vector3(.89,13,.21),.05,.04)
		for side in [-1,1]:
			hall.plate(BRONZE,q+Vector3(side*.51,0,.76),Vector3(.043,12,.06))
			hall.plate(GOLD,q+Vector3(side*.60,0,.66),Vector3(.019,12,.05))
		for j in 8:
			hall.plate(BRONZE,q+Vector3(0,j*1.7-4.8,.07),Vector3(1.42,.086,1.55),.16,.02)
		for j in 3:
			hall.plate(LAMP,q+Vector3(.04,j*.18+1.1,.80),Vector3(.075,.117,.04))
	for rail in 3:
		var c := Vector3(0,-.48+rail*.21,-7.06)
		hall.plate(BRONZE,c,Vector3(29,.04,.06))
		hall.plate(IRON,c+Vector3.DOWN*.082,Vector3(29,.11,.12))
	for i in range(-12,13):
		var q := Vector3(i*.885,0,-7.01)
		hall.plate(IRON,q+Vector3.DOWN*.47,Vector3(.16,1.36,.18),.035,.016)
		hall.plate(BRONZE,q+Vector3.UP*.139,Vector3(.22,.06,.21),.033,.021)
		hall.plate(GOLD,q+Vector3.UP*.23,Vector3(.085,.075,.08),.023,.014)
	hall.bake(menu_set)
	var aperture := Node3D.new()
	aperture.position = Vector3(2.34,.88,-3.42)
	aperture.rotation = Vector3(PI*.5-.21,-.21,0)
	aperture.scale = Vector3.ONE * .884
	menu_set.add_child(aperture)
	var enamel := QuadMesh.new()
	enamel.size = Vector2(5.36,5.36)
	var backplate := _panel(aperture,enamel,Vector3.DOWN*.40,preload("res://core/forge/enamel.gdshader"))
	backplate.rotation.x = -PI/2
	var gate := Cast.new()
	gate.arc(INK,2.43,2.91,.01,.38)
	gate.arc(BRONZE,2.445,2.55,.055,.07)
	gate.arc(GOLD,2.408,2.45,.043,.061)
	gate.arc(GOLD,2.827,2.878,.054,.11)
	gate.arc(BRONZE,2.885,2.97,-.015,.19)
	gate.arc(BRONZE,2.304,2.331,.015,.11)
	for i in 24:
		var t := i*TAU/24
		gate.arc(IRON,2.59,2.76,.048,.049,t+.007,.248,8)
		gate.arc(BRONZE,2.638,2.67,.052,.02,t+.022,.218,6)
		gate.arc(LAMP,2.465,2.485,.059,.02,t+.031,.11,4)
		if i%3 == 0:
			gate.arc(INK,2.27,3.035,.105,.34,t-.041,.082,1)
			gate.arc(GOLD,2.36,2.98,.11,.05,t-.018,.036,1)
			gate.arc(IRON,2.48,2.88,.137,.06,t-.027,.054,1)
	gate.bake(aperture)
	var rotor := Cast.new()
	rotor.arc(BRONZE,2.18,2.195,.0,.015)
	rotor.arc(GOLD,2.16,2.165,.01,.012)
	for i in 108:
		rotor.frame = Transform3D(Basis(Vector3.UP,i*TAU/108),Vector3.ZERO)
		rotor.plate(GOLD if i%9 == 0 else BRONZE,Vector3(0,.02,2.09),Vector3(.013,.018,.115 if i%3 == 0 else .05))
	_dial = rotor.bake(aperture)
	_embers()


func _embers() -> void:
	var sparks := GPUParticles3D.new()
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(6,.1,2)
	mat.direction = Vector3(.5,1,0)
	mat.gravity = Vector3.ZERO
	mat.spread = 25
	mat.initial_velocity_min = .42
	mat.initial_velocity_max = .94
	mat.scale_min = .23
	mat.scale_max = 1.0
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.albedo_color = Color("ffb956")
	light.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	light.billboard_keep_scale = true
	var point := QuadMesh.new()
	point.size = Vector2(.012,.017)
	point.material = light
	sparks.draw_pass_1 = point
	sparks.process_material = mat
	sparks.lifetime = 7
	sparks.preprocess = 5
	sparks.amount = 230
	sparks.position = Vector3(.9,-.29,-1.34)
	sparks.visibility_aabb = AABB(Vector3(-6,0,-3),Vector3(12,8,6))
	menu_set.add_child(sparks)


func preview(glyph: String, factory: Script) -> void:
	for child in hero.get_children():
		child.hide()
		child.queue_free()
	var chassis: Node3D = factory.make(glyph)
	# Around the centre of its character. A mech with legs and head is taller than the old ones.
	# Smaller than in the game, or raised weapons leave the picture and reach under the buttons.
	chassis.scale = Vector3.ONE * 0.85
	chassis.position.y = -chassis.get_node("Chassis").altitude * chassis.scale.y
	hero.add_child(chassis)


func deploy() -> void:
	hero = null
	_court.show()
	environment.tonemap_exposure = 1.
	environment.ssao_enabled = false
	environment.ambient_light_energy = .48
	menu_set.hide()
	menu_set.queue_free()
	set_process(false)


func _process(delta: float) -> void:
	if hero:
		time += delta
		hero.position = DECK_CENTER + Vector3.UP*1.695
		hero.rotation = Vector3(.20,-.37+.17*sin(time*.64),.012*sin(time*.95))
		_dial.rotation.y = time*.041
