shader_type spatial;
// One paint for the whole army: ranks.gd says what the vertex channels mean.
varying vec3 spot;

float grain(vec3 p) {
	return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.72))) * 43758.55);
}

void vertex() {
	spot = VERTEX;
	float beat = TIME * 7.5 + NODE_POSITION_WORLD.x * 1.7 + NODE_POSITION_WORLD.z * 2.3 + UV2.x;
	VERTEX.z += sin(beat) * 0.11 * UV2.y;
	VERTEX.y += max(0.0, cos(beat)) * 0.07 * UV2.y;
}

void fragment() {
	float worn = grain(vec3(spot.x - spot.y * 0.5, spot.y + spot.x * 0.8, spot.z) * 8.0);
	float lamp = step(0.5, UV.y);
	// Enamel has chips down to the iron, more of them low on the machine.
	float chip = step(0.80 + 0.12 * smoothstep(-0.7, 0.4, spot.y), grain(vec3(spot.x + spot.y * 0.7, spot.y - spot.x * 1.3, spot.z) * vec3(13.0, 19.0, 6.0))) * step(UV.x, 0.3) * (1.0 - lamp);
	vec3 paint = mix(COLOR.rgb * mix(0.70, 1.15, worn), vec3(0.035, 0.026, 0.024), chip * 0.85);
	ALBEDO = mix(paint, COLOR.rgb, lamp);
	METALLIC = max(UV.x, chip * 0.6);
	ROUGHNESS = mix(0.34, 0.60, max(worn, chip));
	EMISSION = COLOR.rgb * UV.y * 2.3 * (1.0 - chip);
}
