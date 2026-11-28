shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D coast_distance : filter_linear, repeat_disable;
uniform vec4 coast_bounds = vec4(-1664.1335, -1322.6157, 1663.6655, 1322.3015);
uniform float storm : hint_range(0.0,1.0) = 0.0;
varying vec3 world_pos;
float coast_depth(vec2 p) {
 vec2 uv = (p-coast_bounds.xy)/(coast_bounds.zw-coast_bounds.xy);
 if (all(greaterThanEqual(uv,vec2(0.0))) && all(lessThanEqual(uv,vec2(1.0)))) {
  vec2 shore = textureLod(coast_distance,uv,0.0).rg;
  return shore.r > 0.5 ? 0.0 : shore.g*90.0;
 }
 return 90.0;
}
void vertex() {
 world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
 vec2 p = world_pos.xz;
 float tm = TIME*(1.0+storm*0.5);
 float fade = smoothstep(5.0,35.0,coast_depth(p));
 VERTEX.y += fade*(0.18+storm*0.28)*(sin(dot(p,vec2(0.025,0.035))+tm*0.65)+0.45*sin(dot(p,vec2(-0.038,0.027))+tm*0.91));
}
void fragment() {
 vec2 p = world_pos.xz;
 vec2 uv = (p-coast_bounds.xy)/(coast_bounds.zw-coast_bounds.xy);
 float depth = 90.0;
 if (all(greaterThanEqual(uv,vec2(0.0))) && all(lessThanEqual(uv,vec2(1.0)))) {
  vec2 shore = texture(coast_distance,uv).rg;
  if (shore.r > 0.5) { discard; }
  depth = shore.g*90.0;
 }
 // Never render seawater inside the existing underground garage.
 vec2 q=p-vec2(5.859445,133.789385);
 vec2 d=vec2(0.919508,0.393071);
 if(dot(q,d)>=-0.2 && dot(q,d)<=40.2 && abs(dot(q,vec2(d.y,-d.x)))<7.7) { discard; }
 float tm=TIME*(1.0+storm*0.5);
 float a=sin(dot(p,vec2(0.23,0.38))+tm*0.7);
 float b=sin(dot(p,vec2(-0.51,0.18))+tm*1.1);
 float c=sin(dot(p,vec2(1.6,0.8))+tm*2.1);
 float e=sin(dot(p,vec2(-2.7,1.4))+tm*2.8);
 float ripple=sin(depth*0.82-tm*1.25+0.55*a+0.3*b);
 float broken=0.65+0.35*sin(dot(p,vec2(0.38,-0.29))+tm*0.35);
 float crest=smoothstep(0.76,0.98,sin(dot(p,vec2(0.025,0.035))+tm*0.65));
 float foam=(1.0-smoothstep(2.0,17.0,depth))*smoothstep(0.57,0.95,ripple)*(0.58+0.42*c*c);
 foam *= broken;
 foam=max(foam,storm*0.20*crest*smoothstep(15.0,45.0,depth));
 foam=max(foam,(1.0-smoothstep(0.0,2.5,depth))*0.55);
 vec3 deep=mix(vec3(0.025,0.13,0.20),vec3(0.055,0.14,0.17),storm);
 vec3 shallow=vec3(0.10,0.38,0.34);
 ALBEDO=mix(mix(shallow,deep,smoothstep(2.0,50.0,depth))*(1.0+0.075*a+0.045*b),vec3(0.77,0.87,0.85),clamp(foam,0.0,0.92));
 NORMAL_MAP=normalize(vec3((0.15*a+0.055*c+0.025*e)*(1.0+storm*0.6),(0.15*b+0.045*e)*(1.0+storm*0.6),1.0))*0.5+0.5;
 NORMAL_MAP_DEPTH=1.0;
 ROUGHNESS=mix(0.12+storm*0.20,0.72,foam);
 SPECULAR=0.64;
}
