shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, fog_disabled;
#include "res://scene/renderer.gdshaderinc"

uniform vec3 tint : source_color;
uniform float elapsed;
uniform float pulse = 1.0;

float stroke(float d, float width, float aa) {
    return 1.0 - smoothstep(width, width + aa, abs(d));
}

void fragment() {
    vec2 p = (UV - 0.5) * 5.6;
    float r = length(p);
    float aa = max(fwidth(r) * 0.82, 0.004);
    float a = atan(p.y, p.x + 0.0001);
    float angle = a + elapsed * 0.38;
    float spoke = abs(fract(angle * 5.0 / TAU + 0.5) - 0.5);
    float cuts = smoothstep(0.024, 0.046, spoke);
    float vertex = length(vec2(r - 1.36, spoke * 1.63));
    float rim = stroke(r - 1.36, 0.014, aa) * cuts;
    float inner = stroke(r - 1.19, 0.006, aa) * smoothstep(0.12, 0.14, spoke);
    float ticks = stroke(r - 1.47, 0.029, aa) * smoothstep(0.90, 0.97, cos(50.0 * angle));
    float ring = stroke(vertex - 0.078, 0.011, aa);
    float node = exp(-vertex * 28.0);
    // Five tapering tracks curl inwards, counter-rotating against the brass rim.
    float curl = fract((a - elapsed * 0.82) * 5.0 / TAU);
    float track = r - (1.16 - 0.31 * curl);
    float trail = (1.0 - curl) * smoothstep(0.0, 0.038, curl);
    float wisps = trail * (stroke(track, 0.012, aa) + 0.48 * exp(-abs(track) * 13.0));
    float glow = 0.33 * exp(-abs(r - 1.30) * 6.0) + 0.085 * (1.0 - smoothstep(0.8, 1.25, r));
    vec3 energy = light_of(tint) * (rim * 1.23 + inner * 0.76 + ticks * 0.56 + ring + wisps + glow);
    energy += (light_of(tint) + vec3(0.6)) * node * 2.3;
    // Element changes send one broad ripple through the five moving seals.
    float front = 0.52 + 1.96 * (1.0 - (1.0 - pulse) * (1.0 - pulse));
    float wave = stroke(r - front, 0.026, aa) + stroke(r - front * 0.88, 0.009, aa);
    float wake = exp(-abs(r - front) * 9.0) + exp(-abs(r - 1.25) * 4.0);
    energy += light_of(tint) * (wave * 1.55 + wake * 0.84) * (1.0 - smoothstep(0.0, 1.0, pulse));
    ALBEDO = energy;
    ALPHA = 0.85;
    ALBEDO = added(ALBEDO, ALPHA);
}
