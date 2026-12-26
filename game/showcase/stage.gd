extends Node3D

const CYAN := Color(0.03, 0.75, 1)
const GOLD := Color(1, 0.48, 0.06)
const RED := Color(1, 0.043, 0.07)

var cam: Camera3D
var models: Array[Node3D] = []
var phase := 0.0
var spin := false
var high := false
var capture := false
var display_nodes: Array[Node3D] = []
var crowd: Node3D

func mat(hex: String, metal := 0.0, rough := 0.5, light := Color.BLACK, power := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.from_string(hex, Color.WHITE)
	m.metallic = metal
	m.roughness = rough
	if light != Color.BLACK:
		m.emission_enabled = true
		m.emission = light
		m.emission_energy_multiplier = power
	return m

func put(mesh: Mesh, pos: Vector3, surface: Material) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.material_override = surface
	obj.position = pos
	add_child(obj)
	return obj

func plate(radius: float, thick: float, pos: Vector3, m: Material) -> void:
	var c := CylinderMesh.new()
	c.bottom_radius = radius
	c.top_radius = radius - minf(0.055, thick * .48)
	c.height = thick
	c.radial_segments = 64
	put(c, pos, m)

func ring(radius: float, thick: float, pos: Vector3, m: Material) -> void:
	var t := TorusMesh.new()
	t.inner_radius = radius - thick
	t.outer_radius = radius + thick
	t.rings = 96
	t.ring_segments = 6
	put(t, pos, m)

func box(pos: Vector3, size: Vector3, m: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return put(b,pos,m)

func spot(p: Vector3, color: Color, strength: float, extent: float) -> void:
	var o := OmniLight3D.new()
	o.position = p
	o.light_color = color
	o.light_energy = strength
	o.omni_range = extent
	add_child(o)

func stand(key: String, x: float, z: float, tint: Color, angle: float, size: float, offset: float) -> void:
	var here := Vector3(x,0,z)
	var dark := mat("182431",.7,.3)
	var metal := mat("556677",.76,.31)
	var glow := mat("162534",.2,.42,tint,2.0)
	plate(1.87,.25,here,dark)
	plate(1.76,.07,here+Vector3.UP*.14,metal)
	plate(1.72,.1,here+Vector3.UP*.18,dark)
	ring(1.785,.013,here+Vector3.UP*.139,glow)
	ring(1.393,.009,here+Vector3.UP*.236,glow)
	ring(1.55,.017,here+Vector3.UP*.228,metal)
	ring(1.11,.012,here+Vector3.UP*.233,metal)
	for j in 72:
		var a := TAU * j / 72.0
		var tick := box(here+Vector3(sin(a)*1.61,.235,cos(a)*1.61),Vector3(.016,.007,.112 if j%6==0 else .048),glow if j%6==0 else metal)
		tick.rotation.y = a
	spot(here+Vector3(0,.56,-.45),tint,.86,2.72)
	spot(here+Vector3(0,1.28,1),tint,.34,2.22)
	var parent := Node3D.new()
	add_child(parent)
	parent.position = here+Vector3.UP*2.19
	parent.rotation.y = angle
	parent.rotation.x = -.08
	models.append(parent)
	var actor := (load("res://glyph/models/"+key+".glb") as PackedScene).instantiate() as Node3D
	parent.add_child(actor)
	actor.position.x = offset
	actor.scale = Vector3.ONE*size
	for node in actor.find_children("*","MeshInstance3D",true,false):
		for s in node.mesh.get_surface_count():
			var m := node.mesh.surface_get_material(s) as StandardMaterial3D
			if m and m.emission_enabled:
				var copy := m.duplicate() as StandardMaterial3D
				copy.emission_energy_multiplier = 3.65
				node.set_surface_override_material(s,copy)

func _ready() -> void:
	capture = "--capture" in OS.get_cmdline_user_args()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("091524")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("AFCFEB")
	env.ambient_light_energy = .48
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("446AA1")
	sky_mat.sky_horizon_color = Color("AEC8D3")
	sky_mat.ground_horizon_color = Color("607287")
	sky_mat.ground_bottom_color = Color("070A13")
	sky.sky_material = sky_mat
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = .91
	env.glow_bloom = .035
	env.glow_hdr_threshold = 1.18
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color("264259")
	env.fog_density = .009
	env.fog_light_energy = .44
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	cam = Camera3D.new()
	cam.fov = 32
	add_child(cam)
	aim()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-39,-31,0)
	sun.light_energy = 1.12
	sun.light_specular = .45
	sun.shadow_enabled = true
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-52,136,0)
	rim.light_color = Color("ABD8FF")
	rim.light_energy = 1.39
	rim.light_specular = .12
	add_child(rim)
	var deck := mat("101925",.34,.64)
	var strip := mat("25384B",.6,.32)
	var back := mat("273949",.4,.5,Color(.065,.13,.19),.28)
	for j in range(-8,9):
		for i in range(-9,10):
			box(Vector3(i*2.65,-.23,j*2.65),Vector3(2.634,.26,2.634),deck)
	var stage_start := get_child_count()
	for i in range(-18,19):
		var h := float((i*i+5*i+53)%8)*.35+3.5
		box(Vector3(i*.83,.5,-8.75),Vector3(.78,h*2,1.5),strip)
		box(Vector3(i*.83,.57,-7.97),Vector3(.023,h, .06),back)
	for z in [-5.3,-4.9,3.97]:
		box(Vector3(0,-.09,z),Vector3(31,.02,.024),back)
	stand("bow",-4.35,-.4,CYAN,-.14,.91,.06)
	stand("draw",0,0.64,GOLD,-.19,1.01,-.30)
	stand("maw",4.35,-.4,RED,.28,.92,0)
	for i in range(stage_start,get_child_count()):
		display_nodes.append(get_child(i))
	if capture:
		for i in 10:
			await RenderingServer.frame_post_draw
		var err := get_viewport().get_texture().get_image().save_png("res://../preview.png")
		print("Capture result ",err)
		toggle_view()
		for i in 8:
			await RenderingServer.frame_post_draw
		var field_err := get_viewport().get_texture().get_image().save_png("res://../field.png")
		print("Field capture ",field_err)
		if field_err != OK:
			err = field_err
		get_tree().quit(err)

func toggle_view() -> void:
	high = not high
	for obj in display_nodes:
		obj.visible = not high
	if not crowd:
		make_crowd()
	crowd.visible = high
	aim()

func make_crowd() -> void:
	var first := get_child_count()
	var ink := mat("182735",.5,.5)
	var cyan_line := mat("122432",.3,.5,CYAN,.64)
	for radius in [3.8,7.9,11.6,15.7]:
		ring(radius,.025,Vector3.DOWN*.096,ink)
		ring(radius+.09,.009,Vector3.DOWN*.096,cyan_line)
	for j in 96:
		var a := TAU * j / 96.0
		var tick := box(Vector3(sin(a)*8.22,-.092,cos(a)*8.22),Vector3(.03,.014,.23 if j%4==0 else .12),cyan_line if j%4==0 else ink)
		tick.rotation.y = a
	var rand := RandomNumberGenerator.new()
	rand.seed = 3414
	var taken: Array[Vector2] = []
	var index := 0
	for j in 1400:
		var pt := Vector2(rand.randf_range(-12.55,12.55),rand.randf_range(-9.8,7))
		if pt.length()<4.0 or absf(pt.x)>10.4+pt.y*.31 or absf(pt.x+pt.y*1.34)<1.35:
			continue
		var clear := true
		for other in taken:
			if other.distance_to(pt)<1.85:
				clear=false
				break
		if not clear:
			continue
		taken.append(pt)
		var foe := models[2].duplicate() as Node3D
		foe.visible = true
		add_child(foe)
		foe.scale=Vector3.ONE*.57
		foe.position=Vector3(pt.x,.93,pt.y)
		foe.rotation=Vector3(-.37,rand.randf_range(-.32,.32),.06*sin(index))
		index+=1
		if index>=40:
			break
	print("Crowd units ",index)
	var player := models[1].duplicate() as Node3D
	player.visible = true
	add_child(player)
	player.scale=Vector3.ONE*.68
	player.position=Vector3(0,1.3,0)
	player.rotation=Vector3(-.48,-.06,0)
	spot(Vector3(0,.73,.1),GOLD,2.1,3.7)
	var halo := mat("483713",.3,.65,GOLD,2.6)
	ring(1.75,.022,Vector3.DOWN*.07,halo)
	for i in range(3):
		var dot := Vector3(2.14+i*2.13,1.25,-1.55-i*1.59)
		var trail := box(dot,Vector3(1.56,.044,.055),halo)
		trail.rotation.y=.64
	var list: Array[Node] = []
	for k in range(first,get_child_count()):
		list.append(get_child(k))
	crowd=Node3D.new()
	add_child(crowd)
	for child in list:
		child.reparent(crowd)

func aim() -> void:
	cam.position = Vector3(0,14.8,17.2) if high else Vector3(0,4.48,13.52)
	cam.look_at(Vector3(0,1.02 if high else 1.86,0),Vector3.UP)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_tree().quit()
	elif event.is_action_pressed("ui_accept"):
		spin = not spin
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		toggle_view()

func _process(delta: float) -> void:
	if capture:
		return
	phase += delta
	for i in models.size():
		models[i].position.y = 2.19+.045*sin(phase*1.8+i*2.6)
		if spin:
			models[i].rotate_y(delta*.65)
