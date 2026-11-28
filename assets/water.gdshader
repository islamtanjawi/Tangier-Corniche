shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
varying vec3 world_pos;
float wave(vec2 p, vec2 dir, float k, float rate) {
    return sin(dot(p,dir)*k+TIME*rate);
}
void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
    vec2 p=world_pos.xz;
    float offshore=smoothstep(65.0,120.0,p.y);
    VERTEX.y += offshore*(wave(p,vec2(0.30,0.95),0.37,0.85)*0.09+wave(p,vec2(-0.72,0.69),0.62,1.1)*0.035);
}
void fragment() {
    vec2 p=world_pos.xz;
    float a=wave(p,vec2(0.30,0.95),0.37,0.85);
    float b=wave(p,vec2(-0.72,0.69),0.62,1.1);
    float c=wave(p,vec2(0.98,0.2),2.35,1.9);
    float d=wave(p,vec2(-0.40,0.92),3.10,-1.6);
    float depth=smoothstep(65.0,145.0,p.y);
    vec3 sea=mix(vec3(0.13,0.48,0.39),vec3(0.018,0.14,0.24),depth);
    float shore=p.y-65.0+sin(p.x*0.13+TIME*0.55)*0.9+sin(p.x*0.38)*0.32;
    float crest=(1.0-smoothstep(0.13,0.95,abs(shore+sin(TIME*0.7)*1.1)));
    float foam=crest*(0.58+0.22*c+0.18*d);
    ALBEDO=mix(sea*(0.94+0.075*a+0.045*b),vec3(0.82,0.91,0.88),clamp(foam,0.0,0.9));
    NORMAL_MAP=normalize(vec3(0.12*a+0.065*c,0.12*b+0.065*d,1.0))*0.5+0.5;
    NORMAL_MAP_DEPTH=1.0;
    ROUGHNESS=mix(0.15,0.78,foam);
    SPECULAR=0.68;
}
