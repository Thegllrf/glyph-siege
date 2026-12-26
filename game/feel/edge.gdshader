shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// A soft breath at the edges of the picture: red at the sides for the mech, rose above and below for the core.
uniform float mech; // 0 to 1, already breathing.
uniform float core;
uniform vec2 frame = vec2(1600.0, 900.0);

void fragment() {
	vec2 near = min(UV, 1.0 - UV) * frame; // Pixels to the nearest side.
	// Uneven like embers, but it stands still.
	float along = 0.85 + 0.15 * sin(UV.y * 9.0 + 1.3) * sin(UV.y * 23.0);
	float side = pow(clamp(1.0 - near.x / 150.0, 0.0, 1.0), 2.2) * along * mech;
	float bar = pow(clamp(1.0 - near.y / 95.0, 0.0, 1.0), 2.2) * core;
	vec3 light = vec3(0.62, 0.07, 0.03) * side + vec3(0.55, 0.16, 0.42) * bar;
	COLOR = vec4(light, 0.45 * max(side, bar)); // Mostly light: a warning below it stays visible.
}
