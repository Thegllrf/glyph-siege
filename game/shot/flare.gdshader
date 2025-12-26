shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
uniform int kind;
uniform bool boost;
uniform float age;
uniform vec2 flight;
varying vec2 path;
varying float span;

void vertex() {
    // Rotate around the shot axis so a northbound shot retains its diameter.
    vec3 origin = MODEL_MATRIX[3].xyz;
    vec3 beam = MODEL_MATRIX[2].xyz;
    vec3 side = cross(beam, CAMERA_POSITION_WORLD - origin);
    side = length(side) > 0.00001 ? normalize(side) : INV_VIEW_MATRIX[0].xyz;
    vec3 pos = origin + beam * VERTEX.z + side * VERTEX.x * length(MODEL_MATRIX[0].xyz);
    POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(pos, 1.0);
    path = vec2(0.5 - VERTEX.z, VERTEX.x * 2.0);
    span = length(beam);
}

float line(float d, float w) {
    return 1.0 - smoothstep(w * 0.3, w, abs(d));
}

// Broken, travelling electric filaments along the pressure rings.
float zigzag(float x) { return abs(fract(x) * 2.0 - 1.0) - 0.5; }

vec3 laser(float u, float y) {
    float x = u * span;
    float phase = x - age * 17.0;
    float power = 1.0 - smoothstep(0.13, 0.32, age);
    float d = abs(y) / (0.44 + 0.56 * power);
    float arc = 0.54 + 0.24 * zigzag(phase * 0.85 - y * 0.32) + 0.15 * zigzag(x * 3.3 + age * 12.0)
                     + 0.18 * zigzag(phase * 2.1 + y * 0.65);
    float ring = length(vec2(zigzag(phase * 0.21) * 7.5, y * 1.66));
    float ripple = 0.92 + 0.08 * sin(phase * 14.0);
    vec3 ice = vec3(0.012, 0.85, 2.6);
    vec3 blue = vec3(0.002, 0.095, 1.4);
    vec3 c = vec3(1.75, 2.62, 3.25) * line(d, boost ? 0.106 : 0.081);
    c += ice * line(d, 0.215) + blue * exp(-d * 4.65);
    float rail = d - 0.345 - 0.075 * sin(u * 3.141593);
    c += vec3(0.28, 1.63, 3.1) * line(rail, 0.038) + blue * line(rail, 0.088);
    c += (ice * line(d - arc, 0.027) + blue * line(d - arc, 0.074)) * (0.34 + 0.19 * sin(x * 3.1 + age * 42.0));
    c += (ice * line(ring - 1.0, 0.051) + blue * line(ring - 0.82, 0.045)) * 0.53;
    return c * power * ripple;
}

// Four timed darts represent one damage event. Their paths converge at impact.
vec3 burst(float u, float y) {
    vec3 c = vec3(0.0);
    float spread = sin(u * 3.141593);
    for (int i = 0; i < 4; i++) {
        float t = age - float(i) * 0.021;
        float lane = (float(i % 2) * 2.0 - 1.0) * (i < 2 ? 0.151 : 0.464);
        float d = abs(y - lane * (0.39 + spread * 0.61));
        float head = t / 0.097 + 0.08;
        float offset = head - u;
        float tail = smoothstep(-0.012, 0.035, offset) * (1.0 - smoothstep(0.09, 0.74, offset));
        float tip = line(offset - 0.066, 0.113);
        float width = i < 2 ? 0.051 : 0.035;
        c += vec3(2.65, 0.31, 0.009) * exp(-d * 18.0) * tail;
        c += vec3(3.95, 1.94, 0.15) * line(d, width) * tail;
        c += vec3(4.2, 3.4, 1.33) * line(d, width * 1.8) * tip;
    }
    if (boost) {
        c += vec3(3.8, 1.55, 0.15) * line(y, 0.085) * (1.0 - smoothstep(0.11, 0.22, age));
        c += vec3(2.0, 0.46, 0.03) * line(abs(y) - 0.46, 0.025)
            * line(fract(u * span * 0.84 - age * 9.0) - 0.5, 0.33);
    }
    return c * (1.0 - smoothstep(0.151, 0.23, age));
}

vec3 cannon(float u, float y) {
    float distance_back = smoothstep(flight.x, flight.y, age) - u;
    float taper = 1.0 - smoothstep(0.0, 1.05, distance_back);
    float d = abs(y + 0.04 * sin(distance_back * 22.0)) / (0.2 + taper);
    vec3 c = vec3(3.1, 0.16, 0.01) * exp(-d * 5.3);
    c += vec3(3.4, 1.4, 0.06) * line(d, 0.093);
    c += vec3(3.7, 0.33, 0.02) * line(d - 0.26, 0.032);
    return c * smoothstep(-0.03, 0.018, distance_back) * taper * (1.0 - smoothstep(0.09, 0.21, age));
}

void fragment() {
    float cap = smoothstep(0.0, 0.028, min(path.x, 1.0 - path.x));
    vec3 energy;
    if (kind == 1) {
        energy = laser(path.x, path.y);
    } else if (kind == 2) {
        energy = cannon(path.x, path.y);
    } else {
        energy = burst(path.x, path.y);
    }
    ALBEDO = energy * cap;
    ALPHA = 1.0;
}
