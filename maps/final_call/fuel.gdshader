shader_type spatial;
render_mode blend_mix, depth_draw_never;
// Spilt fuel and the ground it has burnt. UV.x is 0 in the middle and 1 at the rim;
// `spread` is how far it has run.

uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform float spread = 1.0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 broad = texture(grime_tex, world.xz / 17.0);
	vec4 fine = texture(grime_tex, world.xz / 4.3);
	float rim = UV.x + (broad.a - 0.5) * 0.55 + (fine.b - 0.5) * 0.16;
	float on = 1.0 - smoothstep(spread * 0.82, spread * 0.88, rim);
	float wet = smoothstep(0.45, 0.6, broad.r + (fine.a - 0.5) * 0.2);
	ALBEDO = mix(vec3(0.020, 0.017, 0.015), vec3(0.008, 0.007, 0.007), wet);
	ROUGHNESS = mix(0.95, 0.55, wet);
	SPECULAR = 0.2;
	ALPHA = on * mix(0.8, 0.93, wet);
}
