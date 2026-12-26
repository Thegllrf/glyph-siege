shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec2 point;
void vertex() {
    point = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}
float stripe(float d, float width) {
    return 1.0 - smoothstep(width, width + max(fwidth(d), .001), abs(d));
}
void fragment() {
    vec2 p = point;
    float r = length(p);
    float radius = max(abs(p.x),abs(p.y));
    vec2 grid = abs(fract((p+1.0)*.5)-.5)*2.0;
    float seam = stripe(min(grid.x, grid.y),0.007);
    float groove = stripe(min(grid.x,grid.y)-.046,.004);
    float pin = stripe(length(grid-.11),.012);
    float joint = stripe(min(grid.x,grid.y)-.125,.014) * step(.86, max(grid.x,grid.y));
    float angle = atan(p.y,p.x+.00001);
    float tick = stripe(sin(angle*80.),.045)*step(6.19,r)*step(r,6.49);
    float rings = stripe(r-6.,.012)+stripe(r-6.12,.006)+stripe(r-11.94,.011)+stripe(r-12.,.015);
    float lane = stripe(min(abs(p.x),abs(p.y)),.018)*step(.51,fract(r*.65));
    float cutoff = 1.0 - smoothstep(14.4,14.6,radius);
    float chevron = step(.52,fract((p.x+p.y)*2.))*stripe(radius-14.47,.093);
    float edge = stripe(radius-14.17,.023)+.2*stripe(radius-14.38,.19)+.34*chevron;
    vec3 base = mix(vec3(.019,.034,.056),vec3(.045,.085,.114),.5+.5*cos(.42*r));
    ALBEDO = (base*(1.-.84*seam-.22*groove)+joint*.08-pin*.011)*(.2+.8*cutoff);
    METALLIC = .49;
    ROUGHNESS = .52;
    EMISSION = vec3(.025,.34,.49)*(rings*.37 + tick*.7 + lane*.19)*cutoff + edge*vec3(1.2,.37,.048);
}
