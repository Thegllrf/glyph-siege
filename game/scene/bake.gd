extends SceneTree
## Makes the two textures of the scene.
## grain.png: red soft clouds, green fine grit, blue cracks.
## billow.png: red the height of a sea of heaped clouds, green and blue its slope along u and v.
## godot --headless --path game -s res://scene/bake.gd

const SIZE := 512


func _initialize() -> void:
	_billow()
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


func _billow() -> void:
	var height := PackedFloat32Array()
	height.resize(SIZE * SIZE)
	var share := .56
	for octave in 4:
		var noise := FastNoiseLite.new()
		noise.seed = 17 + octave
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
		noise.frequency = .012 * pow(2.1, octave)
		noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		noise.domain_warp_enabled = true
		noise.domain_warp_amplitude = 26.0 / (octave + 1)
		noise.domain_warp_frequency = .009 * (octave + 1)
		var cells := noise.get_seamless_image(SIZE, SIZE, false, false, .25).get_data()
		for i in cells.size():
			# Round heads and sharp valleys.
			var far := cells[i] / 255.0
			height[i] += share * sqrt(maxf(0.0, 1.0 - far * far))
		share *= .46
	var low := height[0]
	var high := height[0]
	for h in height:
		low = minf(low, h)
		high = maxf(high, h)
	for i in height.size():
		height[i] = (height[i] - low) / (high - low)
	var mixed := PackedByteArray()
	for y in SIZE:
		for x in SIZE:
			var du := height[y * SIZE + (x + 1) % SIZE] - height[y * SIZE + (x + SIZE - 1) % SIZE]
			var dv := height[(y + 1) % SIZE * SIZE + x] - height[(y + SIZE - 1) % SIZE * SIZE + x]
			mixed.append(roundi(height[y * SIZE + x] * 255))
			mixed.append(clampi(roundi((du * 6.0 + .5) * 255), 0, 255))
			mixed.append(clampi(roundi((dv * 6.0 + .5) * 255), 0, 255))
	Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGB8, mixed).save_png("res://scene/billow.png")
