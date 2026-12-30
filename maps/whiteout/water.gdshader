shader_type spatial;
// Black water under the ice. `rough_water` rises while the pond is breaking.

uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform float rough_water = 0.0;

varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 drift = vec2(TIME * 0.02, TIME * 0.014);
	vec4 a = texture(grime_tex, at * 0.13 + drift);
	vec4 b = texture(grime_tex, at * 0.19 - drift.yx);
	vec2 slope = vec2(a.r - b.a, a.a - b.r) * mix(0.10, 0.7, rough_water);
	NORMAL = normalize((VIEW_MATRIX * vec4(slope.x, 1.0, slope.y, 0.0)).xyz);
	float slush = smoothstep(0.62, 0.8, a.b + b.g * 0.25) * mix(0.15, 0.7, rough_water);
	ALBEDO = mix(vec3(0.004, 0.022, 0.034), vec3(0.5, 0.62, 0.68), slush);
	ROUGHNESS = mix(0.05, 0.5, slush);
	SPECULAR = 0.6;
}
