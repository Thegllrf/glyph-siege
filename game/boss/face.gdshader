shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The dark face of the chess piece, with thin turned lines.
uniform vec3 ember : source_color = vec3(1.0, .03, .01);
uniform float heat = 1.0;

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float aa = fwidth(r);
	float line = smoothstep(.012 + aa, .012, abs(r - .84)) + smoothstep(.006 + aa, .006, abs(r - .79));
	ALBEDO = vec3(.016, .008, .012) + ember * (.035 * heat * r * r + .16 * line);
	ALPHA = step(r, .97) * .86;
}
