shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec3 tint : source_color;

void vertex() {
    // Align the ribbon to the camera around the world-space shot axis.
    vec3 origin = MODEL_MATRIX[3].xyz;
    vec3 beam = MODEL_MATRIX[2].xyz;
    vec3 side = normalize(cross(beam, CAMERA_POSITION_WORLD - origin));
    vec3 pos = origin + beam * VERTEX.z + side * VERTEX.x * length(MODEL_MATRIX[0].xyz);
    POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(pos, 1.0);
}

void fragment() {
    float d = abs(UV.x * 2.0 - 1.0);
    float halo = pow(1.0 - d, 4.0);
    float core = 1.0 - smoothstep(0.0, 0.09, d);
    float cap = smoothstep(0.0, 0.035, min(UV.y, 1.0 - UV.y));
    ALBEDO = (3.7 * tint * halo + vec3(3.5) * core) * cap;
    ALPHA = 1.0;
}
