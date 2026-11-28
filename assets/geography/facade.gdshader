shader_type spatial;
// Original procedural masonry finish; world-space scale in metres.
uniform sampler2D stucco : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stucco_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 wall_tint : source_color = vec4(1.0);
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
varying vec3 world_pos;
varying vec3 world_normal;
void vertex() {
 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
 world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
 vec3 n = normalize(world_normal);
 vec2 uv = vec2(abs(n.x) > abs(n.z) ? world_pos.z : world_pos.x, world_pos.y) * 0.55;
 float broad = sin(world_pos.x * 0.19 + sin(world_pos.z * 0.23)) * sin(world_pos.y * 0.32 + world_pos.z * 0.17);
 float streak = sin(uv.x * 34.0 + sin(uv.x * 9.0)) * sin(uv.y * 1.7 + uv.x * 3.0);
 float weathering = clamp(0.96 + broad * 0.055 + streak * 0.025, 0.84, 1.04);
 // Blend both vertical projections to avoid abrupt texture seams on diagonal walls.
 vec2 uv_x = world_pos.zy * 0.55;
 vec2 uv_z = world_pos.xy * 0.55;
 float blend_x = abs(n.x) / max(abs(n.x) + abs(n.z), 0.001);
 vec3 plaster = mix(texture(stucco, uv_z).rgb, texture(stucco, uv_x).rgb, blend_x);
 float fine = sin(world_pos.y * 41.0 + sin(world_pos.x * 23.0 + world_pos.z * 19.0));
 float base_dirt = 1.0 - 0.12 * (1.0 - smoothstep(0.0, 0.85, world_pos.y));
 // Rain darkens porous plaster unevenly; vertical walls retain a matte finish.
 float absorption = clamp(0.65 + broad * 0.18 + streak * 0.10, 0.35, 0.95);
 float damp = clamp(wetness, 0.0, 1.0) * absorption;
 ALBEDO = mix(1.0, 0.78, damp) * plaster * wall_tint.rgb * weathering * base_dirt * (0.99 + fine * 0.01);
 ROUGHNESS = clamp(mix(texture(stucco_rough, uv_z).r, texture(stucco_rough, uv_x).r, blend_x), 0.65, 0.98);
 ROUGHNESS = mix(ROUGHNESS, 0.48, damp * 0.65);
 SPECULAR = mix(0.28, 0.40, damp);
 // Existing geographic meshes have UV tangents that may not match world projection;
 // avoid applying a mismatched tangent-space normal map.
}
