shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform float age;
uniform float arrival;
uniform bool boost;

float edge(float delta, float width) { return 1.0 - smoothstep(0.0, width, abs(delta)); }

void fragment() {
    vec2 p = UV * 2.0 - 1.0;
    float r = length(p);
    float a = atan(p.y, p.x + 0.0001);
    float t = smoothstep(arrival, 0.38, age);
    float front = 0.90 * (1.0 - pow(1.0 - t, 4.0));
    float wake = 0.74 * (1.0 - pow(1.0 - t, 2.0));
    float fade = 1.0 - smoothstep(0.3, 1.0, t);
    float cracks = sin(a * 17.0 - t) * sin(31.0 * a + t * 2.0) + 0.53 * cos(a * 8.0);
    float trail = r - wake - cracks * 0.065;
    vec3 red = vec3(2.2, 0.049, 0.01);
    vec3 gold = vec3(2.85, 0.93, 0.052);
    vec3 c = gold * edge(r - front, 0.031) + red * edge(r - front, 0.093);
    c += vec3(2.8, 0.46, 0.03) * edge(r - front * 0.91, 0.014);
    c += red * edge(trail, 0.125) + gold * edge(trail, 0.029) * smoothstep(-0.32, 0.81, cracks);
    c += red * smoothstep(-0.07, 0.04, front - r) * (0.12 + 0.37 * max(cracks, 0.0));
    // Cool the outer shock before the broken ember patches fade.
    c *= fade;
    c += red * edge(r - 0.52 - cracks * 0.14, 0.054) * smoothstep(0.21, 0.69, cracks) *
        smoothstep(0.16, 0.63, t) * (1.0 - t) * (boost ? 1.54 : 1.0);
    ALBEDO = c * smoothstep(arrival, arrival + 0.045, age);
    ALPHA = 1.0;
}
