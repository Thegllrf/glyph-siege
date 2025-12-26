shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, fog_disabled;
#include "res://scene/renderer.gdshaderinc"

uniform vec3 tint : source_color;

void vertex() {
    vec4 center = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
    center.xy += VERTEX.xy * length(MODEL_MATRIX[0].xyz);
    POSITION = PROJECTION_MATRIX * center;
}

void fragment() {
    float r = length(UV * 2.0 - 1.0);
    float aa = max(fwidth(r), 0.005);
    float rim = 1.0 - smoothstep(0.026, 0.026 + aa, abs(r - 0.845));
    ALBEDO = vec3(0.004, 0.012, 0.011) + light_of(tint) * (rim * 0.88 + 0.055);
    ALPHA = 1.0 - smoothstep(0.945, 0.945 + aa, r);
    ALBEDO = shown(ALBEDO);
}
