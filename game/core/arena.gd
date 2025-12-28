extends Node3D

const Cast := preload("res://core/forge/casting.gd")
const Rack := preload("res://swap/rack.gd")
const INK := 0
const IRON := 1
const STEEL := 2
const SILVER := 3
const BRONZE := 4
const GOLD := 5
const JADE := 6
const LAMP := 7
const Evening := preload("res://scene/evening.gd")
const Fields := preload("res://scene/fields.gd")
const Horizon := preload("res://core/drive/horizon.gd")
const Options := preload("res://setup/options.gd")
const Board := preload("res://wave/board.gd")
const SIEGE := preload("res://round/run.gd").SIEGE
const THROUGH := preload("res://pilot/through.gdshader")
const QUICK := 4 # The hour of the quick modes, until mood() says otherwise.
const DECK_CENTER := Vector3(1.68,0,0)
const HERO := 1.695 # Height of the machine on the title page above the deck.
const LEAN := .20
## Each machine on the title: how far to the right, turned by how much, its size. Nothing of it may hide behind the buttons.
const POSES := {"車": Vector3(.34, .16, .96), "馬": Vector3(.20, .06, 1.14), "炮": Vector3(.62, .62, .88), "象": Vector3(.50, .36, 1.0)}
const EDGE := 16 # Render layer of the player's mech. Only the edge light looks at it alone.

var environment := Environment.new()
var hero: Node3D
var field := -1 # The battlefield, one per difficulty, see scene/fields.gd.
var _rack: Rack
var _aside := Vector3.ZERO # Of the machine on the title, see POSES.
var _goal := Vector3.ZERO
var _deck: Node3D # The machines stand on it.
var time := 0.0
var menu_set := Node3D.new()
var evening := Evening.new()
var _court := Node3D.new()
var _dial: Node3D
var _view: Node3D # The horizon behind the title.
var _ready_parts: Array[Resource] = []


func _ready() -> void:
	if OS.has_feature("web"):
		preload("res://core/drive/relief.gd").apply(get_viewport())
		# One thread has to load everything there: now, behind the loading picture, and not when the fight starts.
		for path: String in ["pilot/pilot.tscn", "shot/weapon.tscn", "wave/director.tscn", "round/run.tscn"]:
			_ready_parts.append(load("res://" + path))
	environment.background_mode = Environment.BG_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.glow_enabled = true
	environment.glow_intensity = .84
	environment.glow_bloom = .025
	environment.fog_enabled = true
	environment.fog_density = .0046
	# The visible sky is a mesh of the horizon. This one is only reflected.
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://scene/glass.gdshader")
	sky.sky_material = glass
	environment.sky = sky
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var world := WorldEnvironment.new()
	world.name = "WorldEnvironment"
	world.environment = environment
	add_child(world)
	for side in 3:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-40,-50,0) # From the left, so that shadows show in both views.
		light.light_specular = .46 if side == 0 else .1 # The lacquer mirrors a studio of its own. More, and a gold face turns white.
		light.shadow_enabled = side == 0 and not OS.has_feature("web") # A third of all shaders and draw calls.
		light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		light.directional_shadow_max_distance = 48
		add_child(light)
		if side == 0:
			evening.key_light = light
		elif side == 1:
			evening.rim_light = light
		else:
			# From behind and above, for the outline of the dark body on the dark board.
			light.rotation = Vector3(-.62,PI-.35,0)
			light.light_cull_mask = EDGE
			light.light_specular = 1.0
			evening.edge_light = light
	child_entered_tree.connect(_expect)
	evening.name = "Evening"
	evening.environment = environment
	evening.reflect_in(glass)
	evening.set_hour(Evening.TITLE,0)
	add_child(evening)
	_court.name = "Chessboard"
	add_child(_court)
	lay(0)
	add_child(menu_set)
	set_process(false)


## Round 1 is a golden afternoon, 4 to 7 a clear night, 10 a red moon. Blends for some seconds.
func mood(round_number: int, seconds: float) -> void:
	evening.set_hour(clampi(round_number,1,10),seconds)


func _expect(guest: Node) -> void:
	if guest.name == "Pilot":
		guest.child_entered_tree.connect(_outline)


## The mech of the player, also after a change of character.
func _outline(body: Node) -> void:
	for part: GeometryInstance3D in body.find_children("*","GeometryInstance3D",true,false):
		# Level plates would throw that light into the view, brighter than the character.
		if part.name != "Cart" and not part.name.begins_with("Track"):
			part.layers |= EDGE
		if part is MeshInstance3D:
			_reveal(part)


## Where enemies cover the character, its strokes shine through them, but not through the mech itself.
## Stencil 1 are the strokes, 2 what they do not shine through. Shots and flashes leave the strokes free.
func _reveal(part: MeshInstance3D) -> void:
	for i in part.mesh.get_surface_count():
		var metal := part.get_active_material(i) as BaseMaterial3D
		if metal and metal.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			metal.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
			metal.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
			metal.stencil_reference = 1 if part.name.begins_with("Stroke") else 2
	if part.name.begins_with("Stroke"):
		var through := ShaderMaterial.new()
		through.shader = THROUGH
		through.render_priority = 1
		var skin := part.get_active_material(0) as BaseMaterial3D # A machine in lacquer has no textures, all of it counts.
		if skin:
			through.set_shader_parameter(&"paint",skin.albedo_texture)
			through.set_shader_parameter(&"light",skin.emission_texture)
		part.material_overlay = through
		# Off before the mech is freed, or the headless renderer looks for materials that are gone.
		part.tree_exiting.connect(part.set_material_overlay.bind(null),CONNECT_ONE_SHOT)


## A ring of light that runs outwards from the core through the grooves of the board.
func pulse(color: Color) -> void:
	evening.pulse(color)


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


## Builds the battlefield and gives the evening its hours. The horizon looks here for what to show.
func lay(number: int) -> void:
	if number == field:
		return
	field = number
	evening.settle(_court.find_children("*","MeshInstance3D",true,false),Fields.hours(field))
	for piece in _court.get_children():
		_court.remove_child(piece)
		piece.queue_free()
	_board()


func _board() -> void:
	_court.scale = Vector3(Board.edge / Board.SIEGE,1,Board.edge / Board.SIEGE)
	var slab := PlaneMesh.new()
	slab.size = Vector2(28.86,28.86)
	var stone := _panel(_court,slab,Vector3.DOWN*.02,Fields.ground(field))
	evening.dress(stone.material_override)
	Fields.rim(field,_court,evening)
	for x in [-1,1]:
		var title := Label3D.new()
		title.text = "香蜜湖" if x < 0 else "C C D"
		title.font = preload("res://fonts/serif.tres")
		title.font_size = 192
		title.pixel_size = .009
		title.outline_size = 0
		title.modulate = Fields.INK[field]
		title.position = Vector3(x*7.35,-.012,0)
		title.rotation.x = -PI/2
		title.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_court.add_child(title)


func showroom() -> void:
	_court.hide()
	environment.tonemap_exposure = 1.0
	var method := RenderingServer.get_current_rendering_method()
	if method == "forward_plus":
		environment.ssao_enabled = true
		environment.ssao_radius = .48
		environment.ssao_intensity = 2.1
	environment.ambient_light_energy = .37
	var cam := Camera3D.new()
	cam.fov = 36
	if method != "gl_compatibility":
		var lens := CameraAttributesPractical.new()
		lens.dof_blur_far_enabled = true
		lens.dof_blur_far_distance = 12.
		lens.dof_blur_far_transition = 6.8
		lens.dof_blur_amount = .20
		cam.attributes = lens
	cam.position = Vector3(-.42,2.7,9.6)
	menu_set.add_child(cam)
	cam.look_at(Vector3(-.42,1.62,0))
	_look_out()
	_plinth()
	_gate()
	_spot(Vector3(4.5,5.5,-1.65),Color("ffc679"),4.5)
	_spot(Vector3(-1.4,2.8,2.3),Color("bcfff8"),1.15)
	hero = Node3D.new()
	hero.scale = Vector3.ONE * .965
	menu_set.add_child(hero)
	_process(0)
	set_process(true)


## The title shows the battlefield of the chosen difficulty.
func _look_out() -> void:
	Options.load_once()
	lay(Options.tier)
	evening.set_hour(Evening.TITLE,0)
	if _view:
		_view.queue_free()
	if DisplayServer.get_name() != "headless":
		_view = Horizon.new()
		add_child(_view)
		_view.open(environment)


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
	var backplate := _panel(aperture,enamel,Vector3.DOWN*.40,preload("res://scene/moon_gate.gdshader"))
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
	_goal = POSES[glyph]
	if _rack:
		_rack.swap(glyph)
		return
	_deck = Node3D.new()
	_deck.position.y = -HERO / hero.scale.y
	hero.add_child(_deck)
	_rack = Rack.new()
	_rack.rest = 0.
	_rack.pace = .5
	_rack.ground = .06
	_deck.add_child(_rack)
	_rack.setup(_deck,factory,glyph)
	_rack.chassis.get_node("Chassis").rotation.x = LEAN # The others take it over.
	_aside = _goal


func deploy() -> void:
	hero = null
	if _rack:
		_rack.stage.queue_free() # The battle builds its own.
		_rack = null
	lay(Options.tier if get_parent().get("duration") == SIEGE else 0) # The quick modes have no difficulty.
	_court.show()
	environment.tonemap_exposure = 1.
	environment.ssao_enabled = false
	mood(QUICK,0)
	menu_set.hide()
	menu_set.queue_free()
	if _view:
		_view.queue_free()
	set_process(false)


func _process(delta: float) -> void:
	if hero:
		if field != Options.tier:
			_look_out()
		time += delta
		_aside = _aside.lerp(_goal,1.-exp(-7.*delta))
		hero.position = DECK_CENTER + Vector3(_aside.x,HERO,0)
		hero.rotation.y = _aside.y-.37+.17*sin(time*.64)
		if _deck:
			_deck.scale = Vector3.ONE * _aside.z
		_dial.rotation.y = time*.041
