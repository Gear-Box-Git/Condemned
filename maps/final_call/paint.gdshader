shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
// Worn markings laid over tarmac and concrete. COLOR is the paint.

uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform float wear = 0.5;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 fine = texture(grime_tex, world.xz / 2.7);
	vec4 broad = texture(grime_tex, world.xz / 19.0);
	float left = smoothstep(wear - 0.14, wear + 0.10, fine.a * 0.6 + broad.g * 0.4 + 0.08);
	ALBEDO = COLOR.rgb * (0.72 + 0.4 * fine.r);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 0.8;
	ALPHA = left * COLOR.a;
}
