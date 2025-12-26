extends Node3D

const CYAN := Color(.15,.85,1.0)
const GOLD := Color(1.0,.54,.08)

var hero: Node3D
var time := 0.0
var menu_set := Node3D.new()

func _ready() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("050F19")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("BBD8F8")
	environment.ambient_light_energy = .52
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.glow_enabled = true
	environment.glow_intensity = .90
	environment.glow_bloom = .035
	environment.fog_enabled = true
	environment.fog_density = .009
	environment.fog_light_color = Color("142D40")
	environment.fog_light_energy = .45
	var sky := Sky.new()
	var gradient := ProceduralSkyMaterial.new()
	gradient.sky_top_color = Color("5178AF")
	gradient.sky_horizon_color = Color("CAE0E6")
	gradient.ground_horizon_color = Color("587887")
	gradient.ground_bottom_color = Color("061425")
	sky.sky_material = gradient
	environment.sky = sky
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	for side in [0,1]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-48,-30,0) if side==0 else Vector3(-46,132,0)
		light.light_energy = 1.14 if side==0 else 1.48
		light.light_color = Color("FFFAEC") if side==0 else Color("93C6FF")
		light.light_specular = .37 if side==0 else .18
		light.shadow_enabled = side==0
		light.directional_shadow_max_distance = 46
		add_child(light)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(80,80)
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://core/ground.gdshader")
	_add(self,floor_mesh,Vector3(0,-.02,0),shader)
	# The walkable edge is the glowing line. Low bollards stay outside play.
	var rim := _finish("183544")
	var strip := _finish("13495C",Color(.06,.49,.69))
	for i in range(4):
		var boundary := Node3D.new()
		boundary.rotation.y = i*PI/2
		add_child(boundary)
		for j in range(-5,6):
			var p := Vector3(j*2.9,.16,15.18)
			_block(boundary,p,Vector3(2.76,.35,.43),rim)
			_block(boundary,p+Vector3.UP*.18,Vector3(1.46,.025,.098),strip)
	# Recessed industrial columns outside the platform.
	var backdrop := _finish("102437")
	for i in range(-16,17):
		var h := 1.6 + fmod(i*i*4.77+88.2,6.)
		_block(self, Vector3(i*1.42,h*.5,-18),Vector3(1.33,h,1.85),backdrop)
		_block(self, Vector3(i*1.42+.44,.5*h,-17.06),Vector3(.019,h*.71,.024),strip)
	add_child(menu_set)

func _add(root: Node3D, mesh: Mesh, pos: Vector3, surface: Material) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.position = pos
	obj.material_override = surface
	root.add_child(obj)
	return obj

func _block(root: Node3D, pos: Vector3, size: Vector3, m: Material) -> MeshInstance3D:
	var cube := BoxMesh.new()
	cube.size=size
	return _add(root,cube,pos,m)

func _finish(hex: String, glow:=Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.from_string(hex,Color.WHITE)
	m.metallic = .6
	m.roughness = .4
	if glow != Color.BLACK:
		m.emission_enabled = true
		m.emission = glow
		m.emission_energy_multiplier=1.9
	return m

func showroom() -> void:
	var cam := Camera3D.new()
	cam.fov = 38
	cam.position = Vector3(0,3.92,9.65)
	menu_set.add_child(cam)
	cam.look_at(Vector3(0,2.15,0))
	var rig := Node3D.new()
	rig.position.x=2.61
	menu_set.add_child(rig)
	var dark := _finish("14273D")
	var metal := _finish("40708B")
	var neon := _finish("1B4E5B",CYAN)
	for i in range(3):
		var disc := CylinderMesh.new()
		disc.bottom_radius=2.54-.19*i
		disc.top_radius=disc.bottom_radius-.052
		disc.radial_segments=96
		disc.height = .14
		_add(rig,disc,Vector3.UP*(.036+.13*i),metal if i==1 else dark)
	for radius: float in [1.52,1.59,2.09,2.46]:
		var t := TorusMesh.new()
		t.inner_radius = radius-.011
		t.outer_radius = radius+.011
		t.rings = 128
		t.ring_segments = 6
		_add(rig,t,Vector3.UP*(.37 if radius<2.2 else .102),neon if radius!=1.59 else metal)
	for i in range(96):
		var a := i*TAU/96.
		var tick := _block(rig,Vector3(sin(a)*1.87,.374,cos(a)*1.87),Vector3(.021,.014,.23 if i%8==0 else .103),neon if i%4==0 else metal)
		tick.rotation.y=a
	hero = Node3D.new()
	rig.add_child(hero)
	var asset := (preload("res://glyph/models/bow.glb") as PackedScene).instantiate() as Node3D
	hero.add_child(asset)
	hero.scale = Vector3.ONE*1.055
	for part in asset.find_children("*","MeshInstance3D",true,false):
		for s in part.mesh.get_surface_count():
			var m := part.mesh.surface_get_material(s) as StandardMaterial3D
			if m and m.emission_enabled:
				var copy := m.duplicate() as StandardMaterial3D
				copy.emission_energy_multiplier=3.6
				part.set_surface_override_material(s,copy)
	var glow := OmniLight3D.new()
	glow.light_color=CYAN
	glow.position=Vector3(0,.73,-.72)
	glow.omni_range=4
	glow.light_energy=1.6
	rig.add_child(glow)
	_process(0)

func preview(glyph: String, factory: Script) -> void:
	hero.get_child(0).visible = glyph == "弓"
	for i in range(1,hero.get_child_count()):
		hero.get_child(i).hide()
		hero.get_child(i).queue_free()
	if glyph == "弓":
		return
	# Reuse the actual combat mesh, centered at the display pivot.
	var glyph_root: Node3D = factory.make(glyph)
	var armor := glyph_root.get_node("Chassis/Armor") as MeshInstance3D
	var display := Node3D.new()
	hero.add_child(display)
	armor.reparent(display,false)
	glyph_root.free()
	display.scale = Vector3.ONE * 1.78

func deploy() -> void:
	hero = null
	menu_set.visible = false
	menu_set.queue_free()
	set_process(false)

func _process(delta: float) -> void:
	if hero:
		time += delta
		hero.position.y = 2.61+.09*sin(time*1.65)
		hero.rotation = Vector3(-.13,-.30+sin(time*.76)*.21, .025*sin(time*1.05))
