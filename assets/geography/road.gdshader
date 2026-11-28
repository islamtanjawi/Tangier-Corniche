shader_type spatial;
// World-space asphalt with spatially varying rain accumulation.
uniform sampler2D asphalt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
varying vec3 world_pos;
void vertex() {
 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
// Smooth, non-periodic world-space variation for irregular wet patches.
float hash21(vec2 p) {
 return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float value_noise(vec2 p) {
 vec2 i = floor(p);
 vec2 f = fract(p);
 vec2 u = f * f * (3.0 - 2.0 * f);
 return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
            mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0)), u.x), u.y);
}
void fragment() {
 vec2 p = world_pos.xz;
 vec2 uv = p * 0.85;
 float patch = 0.65 * value_noise(p * 0.22) + 0.25 * value_noise(p * 0.73) + 0.10 * value_noise(p * 2.1);
 float puddle = smoothstep(0.48, 0.78, patch) * smoothstep(0.35, 1.0, wetness);
 float damp = clamp(wetness * 0.72 + puddle * 0.28, 0.0, 1.0);
 vec3 base = texture(asphalt, uv).rgb;
 ALBEDO = base * (0.90 + patch * 0.10) * mix(1.0, 0.62, damp);
 float dry_rough = clamp(texture(asphalt_rough, uv).r, 0.65, 0.98);
 ROUGHNESS = mix(mix(dry_rough, 0.32, damp), 0.09, puddle);
 SPECULAR = mix(0.28, 0.5, damp);
 // Reconstruct a world-projected tangent frame in view space, independent of mesh UVs.
 vec3 n = normalize(NORMAL);
 vec3 x_axis = normalize((VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
 vec3 z_axis = normalize((VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
 vec3 t = x_axis - n * dot(n, x_axis);
 vec3 b = z_axis - n * dot(n, z_axis);
 if (length(t) > 0.01 && length(b) > 0.01) {
  t = normalize(t);
  b = normalize(b);
  vec3 detail = texture(asphalt_normal, uv).xyz * 2.0 - 1.0;
  float strength = mix(mix(0.65, 0.18, damp), 0.025, puddle);
  NORMAL = normalize(n * max(detail.z, 0.1) + strength * (t * detail.x + b * detail.y));
 }
 METALLIC = 0.0;
}
