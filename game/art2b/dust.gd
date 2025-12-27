extends GPUParticles3D
## Dust that heavy feet and wheels throw up. Works in both renderers.


static func cloud(count: int, size: float, spread: Vector3, rise := .5, life := 2.2, tone := Color(.50, .37, .25, .34)) -> GPUParticles3D:
	var made := new()
	made.amount = count
	made.lifetime = life
	made.preprocess = life
	var law := ParticleProcessMaterial.new()
	law.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	law.emission_box_extents = spread
	law.direction = Vector3(.25, 1, .1)
	law.spread = 70.0
	law.initial_velocity_min = rise * .3
	law.initial_velocity_max = rise
	law.gravity = Vector3(.10, .05, 0)
	law.damping_min = .2
	law.damping_max = .5
	law.scale_min = size * .5
	law.scale_max = size * 1.2
	var swell := Curve.new()
	swell.add_point(Vector2(0, .35))
	swell.add_point(Vector2(1, 1))
	var growth := CurveTexture.new()
	growth.curve = swell
	law.scale_curve = growth
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, .15, 1.0])
	fade.colors = PackedColorArray([Color(tone, 0), tone, Color(tone, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	law.color_ramp = ramp
	made.process_material = law
	var quad := QuadMesh.new()
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://art2b/dust.gdshader")
	skin.set_shader_parameter(&"tile", preload("res://art2b/tile.png"))
	quad.material = skin
	made.draw_pass_1 = quad
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.visibility_aabb = AABB(-spread - Vector3.ONE * 4, spread * 2 + Vector3.ONE * 8)
	return made


static func sparks(count: int, way: Vector3, speed := 5.0, tone := Color(1.0, .55, .18)) -> GPUParticles3D:
	var made := new()
	made.amount = count
	made.lifetime = .7
	made.preprocess = .7
	var law := ParticleProcessMaterial.new()
	law.direction = way
	law.spread = 32.0
	law.initial_velocity_min = speed * .4
	law.initial_velocity_max = speed
	law.gravity = Vector3(0, -7, 0)
	law.scale_min = .4
	law.scale_max = 1.0
	made.process_material = law
	made.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	var bit := BoxMesh.new()
	bit.size = Vector3(.014, .17, .014)
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.albedo_color = tone
	skin.emission_enabled = true
	skin.emission = tone
	skin.emission_energy_multiplier = 4.0
	bit.material = skin
	made.draw_pass_1 = bit
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return made
