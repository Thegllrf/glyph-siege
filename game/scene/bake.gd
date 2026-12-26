extends SceneTree
## Makes grain.png, the one texture of the scene. Red: soft clouds. Green: fine grit. Blue: cracks.
## godot --headless --path game -s res://scene/bake.gd

const SIZE := 512


func _initialize() -> void:
	var layers: Array[PackedByteArray] = []
	for layer: Array in [
			[FastNoiseLite.TYPE_PERLIN, FastNoiseLite.FRACTAL_FBM, 0.010, 6, 0.52],
			[FastNoiseLite.TYPE_PERLIN, FastNoiseLite.FRACTAL_FBM, 0.055, 4, 0.62],
			[FastNoiseLite.TYPE_CELLULAR, FastNoiseLite.FRACTAL_NONE, 0.018, 1, 0.5]]:
		var noise := FastNoiseLite.new()
		noise.seed = 81 + layers.size()
		noise.noise_type = layer[0]
		noise.fractal_type = layer[1]
		noise.frequency = layer[2]
		noise.fractal_octaves = layer[3]
		noise.fractal_gain = layer[4]
		noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		noise.domain_warp_enabled = true
		noise.domain_warp_amplitude = 22.0
		noise.domain_warp_frequency = 0.012
		layers.append(noise.get_seamless_image(SIZE, SIZE, false, false, 0.25).get_data())
	var mixed := PackedByteArray()
	for i in SIZE * SIZE:
		for layer in layers:
			mixed.append(layer[i])
	Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGB8, mixed).save_png("res://scene/grain.png")
	quit()
