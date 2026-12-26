shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform int kind;
uniform bool boost;
uniform float age;
uniform float arrival;
uniform vec2 flight;
instance uniform int role = 0; // 0 muzzle, 1 hit, 2 charged sphere

void vertex() {
    vec4 pos = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
    pos.xy += VERTEX.xy * length(MODEL_MATRIX[0].xyz);
    POSITION = PROJECTION_MATRIX * pos;
}

float ring(float r, float w) { return 1.0 - smoothstep(0.0, w, abs(r)); }

vec3 charge(vec2 p) {
    float t = smoothstep(0.0, flight.x, age);
    p /= 0.43 + t * 0.57;
    float r = length(p);
    float a = atan(p.y, p.x + 0.0001);
    float shell = 0.37 + 0.03 * sin(9.0 * a + age * 120.0) + 0.019 * cos(5.0 * a - age * 81.0);
    vec3 c = vec3(2.92, 0.069, 0.008) * exp(-r * r * 5.0);
    c += vec3(3.6, 0.38, 0.009) * ring(r - shell, 0.08);
    c += vec3(3.9, 1.38, 0.16) * (1.0 - smoothstep(0.13, 0.31, r));
    c += vec3(4.1) * (1.0 - smoothstep(0.03, 0.16, length(p - vec2(0.04, 0.06))));
    c += vec3(2.6, 0.52, 0.03) * ring(r - 0.55 - 0.22 * (1.0 - t), 0.028)
        * smoothstep(-0.35, 0.4, sin(a * 3.0 - age * 75.0));
    return c * (1.0 - smoothstep(flight.y - 0.013, flight.y + 0.051, age));
}

vec3 pulse(vec2 p) {
    float duration = kind == 1 ? 0.258 : 0.189;
    float delay = role == 1 ? arrival : 0.0;
    float t = clamp((age - delay) / duration, 0.0, 1.0);
    float r = length(p);
    vec3 tint = kind == 0 ? vec3(3.5, 1.07, 0.035) :
            (kind == 1 ? vec3(0.025, 1.29, 3.9) : vec3(3.7, 0.26, 0.03));
    float rays = exp(-abs(p.y) * 65.0) + 0.54 * exp(-abs(p.x) * 37.0);
    vec3 c = vec3(4.2) * exp(-13.0 * r) + tint * (rays + exp(-r * 4.5));
    if (role == 1 || kind == 1) {
        float radius = 0.18 + (1.0 - pow(1.0 - t, 3.0)) * 0.57;
        c += tint * ring(r - radius, 0.043) * (boost ? 0.74 : 0.48);
        c += tint * ring(r - radius * 0.76, 0.018) * 0.27;
    }
    float power = delay > 0.0 ? smoothstep(delay, delay + 0.021, age) : 1.0;
    return power * c * (1.0 - smoothstep(0.53, 0.99, r)) * (1.0 - smoothstep(0.13, 1.0, t));
}

void fragment() {
    vec2 p = UV * 2.0 - 1.0;
    ALBEDO = role == 2 ? charge(p) : pulse(p);
    ALPHA = 1.0;
}
