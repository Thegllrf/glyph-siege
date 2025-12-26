shader_type spatial;
// One paint for the whole army: ranks.gd says what the vertex channels mean.
varying vec3 spot;

float grain(vec3 p) {
	return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.72))) * 43758.55);
}

void vertex() {
	float beat = TIME * 7.5 + NODE_POSITION_WORLD.x * 1.7 + NODE_POSITION_WORLD.z * 2.3 + UV2.x;
	VERTEX.z += sin(beat) * 0.11 * UV2.y;
	VERTEX.y += max(0.0, cos(beat)) * 0.07 * UV2.y;
	spot = VERTEX;
}

void fragment() {
	float worn = grain(spot * 9.0) * 0.6 + grain(spot * 23.0) * 0.4;
	vec3 paint = COLOR.rgb * mix(0.72, 1.12, worn);
	ALBEDO = mix(paint, COLOR.rgb, step(0.5, UV.y));
	METALLIC = UV.x;
	ROUGHNESS = mix(0.42, 0.62, worn);
	EMISSION = COLOR.rgb * UV.y * 3.4;
}
