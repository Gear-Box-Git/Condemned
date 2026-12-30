shader_type spatial;
render_mode depth_draw_never, shadows_disabled, cull_disabled;
// Water on the roof. UV is metres from the middle, UV2.x 0 in the middle to 1 at the rim.
// `level` is how much of it has arrived; `sheet` turns a pool into the passing flood.

uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform float level = 1.0;
uniform float sheet = 0.0;
uniform float gone = 0.0;

void fragment() {
	vec4 n = texture(grime_tex, UV * 0.06 + 0.21);
	vec4 m = texture(grime_tex, UV * 0.17);
	float rim = UV2.x + (n.r - 0.5) * 0.16 + (m.a - 0.5) * 0.05;
	float depth = level - rim;
	float a = smoothstep(0.0, 0.035, depth);
	float foam = (1.0 - smoothstep(0.0, 0.11, depth)) * sheet + sheet * smoothstep(0.55, 0.75, m.a) * 0.12;
	vec2 drift = vec2(TIME * 0.05, TIME * 0.035);
	vec4 r1 = texture(grime_tex, UV * 0.35 + drift);
	vec4 r2 = texture(grime_tex, UV * 0.41 - drift.yx);
	vec2 slope = vec2(r1.r - r2.a, r1.a - r2.r) * mix(0.035, 0.5, sheet);
	vec3 up = normalize((VIEW_MATRIX * vec4(slope.x, 1.0, slope.y, 0.0)).xyz);
	NORMAL = up;
	ALBEDO = mix(vec3(0.01, 0.045, 0.075), vec3(0.42, 0.43, 0.41), clamp(foam, 0.0, 1.0));
	ROUGHNESS = mix(0.03, 0.5, clamp(foam, 0.0, 1.0));
	// A pale overcast sky would bleach the pools; keep them dark enough to spot from afar.
	SPECULAR = mix(0.22, 0.6, sheet);
	ALPHA = a * mix(0.94, 0.6, sheet) * (1.0 - gone);
}
