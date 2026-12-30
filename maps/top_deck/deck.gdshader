shader_type spatial;
// The roof. UV is metres on the roof itself, so nothing slides when a slab moves.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.93, 0.91, 0.87);
/// Poured in bays this size, tar in the joints.
uniform vec2 bay = vec2(12.6, 13.8);

float joint(vec2 p, float half_w) {
	vec2 q = abs(fract(p / bay + 0.5) - 0.5) * bay;
	float d = min(q.x, q.y);
	float soft = max(fwidth(p.x) + fwidth(p.y), 0.01) * 0.6;
	return 1.0 - smoothstep(half_w, half_w + soft, d);
}

void fragment() {
	vec2 at = UV;
	vec3 col = texture(albedo_tex, at / 3.4).rgb;
	vec3 orm = texture(orm_tex, at / 3.4).rgb;
	vec4 broad = texture(grime_tex, at * 0.021);
	vec4 mid = texture(grime_tex, at * 0.083 + 0.37);
	vec4 fine = texture(grime_tex, at * 0.31);
	vec2 cell = floor(at / bay + 0.5);
	float own = fract(sin(dot(cell, vec2(12.9, 78.2))) * 43758.5);
	// Trowelled smooth: keep a third of the texture's own mottling.
	col = mix(vec3(0.27, 0.262, 0.245), col, 0.4);
	col *= tint * (0.90 + 0.17 * own) * (1.0 + (broad.r - 0.5) * 0.4 + (mid.a - 0.5) * 0.2);
	// Standing water leaves dark tide marks; tyres and oil leave darker ones.
	float damp = smoothstep(0.50, 0.66, broad.a + (fine.a - 0.5) * 0.2);
	col *= mix(vec3(1.0), vec3(0.66, 0.65, 0.65), damp * 0.75);
	float oil = smoothstep(0.66, 0.78, texture(grime_tex, at.yx * 0.047 + 0.6).a + (fine.r - 0.5) * 0.2);
	col = mix(col, col * vec3(0.38, 0.36, 0.35), oil * 0.7);
	float grit = smoothstep(0.55, 0.8, fine.a) * 0.22;
	col = mix(col, vec3(0.36, 0.32, 0.26), grit);
	float seam = joint(at + (fine.ra - 0.5) * 0.05, 0.014);
	float near = joint(at + (fine.ra - 0.5) * 0.3, 0.16);
	col *= 1.0 - near * 0.12 * (0.4 + mid.a);
	col = mix(col, vec3(0.035, 0.033, 0.032), seam * 0.6);
	ALBEDO = col;
	NORMAL_MAP = texture(normal_tex, at / 3.4).xyz;
	NORMAL_MAP_DEPTH = 0.8;
	ROUGHNESS = clamp(orm.g - damp * 0.18 - oil * 0.25, 0.25, 1.0);
	SPECULAR = 0.4;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.3;
}
