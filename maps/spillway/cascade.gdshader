shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap;
// Water coming through the broken bay and down the face. UV is metres across and metres
// along the fall; UV2.x runs 0 to 1 from side to side. `reach` is how far it has come.

uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform float reach = 0.0;
uniform float shift = 0.0;
uniform float thin = 0.0;
uniform vec3 body : source_color = vec3(0.36, 0.62, 0.64);
uniform vec3 white : source_color = vec3(0.94, 0.97, 0.96);

void vertex() {
	float k = smoothstep(16.0, 26.0, UV.y);
	VERTEX.z += k * (sin(UV.x * 2.1 + TIME * 9.0 + shift) * 0.14 + sin(UV.y * 1.3 - TIME * 13.0) * 0.12);
}

void fragment() {
	float down = smoothstep(13.0, 19.0, UV.y);
	float pace = mix(4.0, 12.0, down);
	vec2 q = vec2(UV.x + shift, UV.y - TIME * pace);
	float streak = texture(grime_tex, q * vec2(0.34, 0.022)).r;
	float thread = texture(grime_tex, q * vec2(0.93, 0.05) + 0.4).a;
	float clot = texture(grime_tex, q * vec2(0.16, 0.09) + 0.7).a;
	float froth = smoothstep(0.36, 0.66, streak * 0.55 + thread * 0.3 + clot * 0.15 + down * 0.10);
	ALBEDO = mix(body, white, froth * mix(0.75, 1.0, down));
	ROUGHNESS = mix(0.15, 0.6, froth);
	SPECULAR = 0.5;
	vec2 slope = vec2(streak - thread, clot - 0.5) * 0.5;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(slope.x, 0.0, slope.y, 0.0)).xyz);
	BACKLIGHT = vec3(0.20, 0.26, 0.26);
	float side = min(UV2.x, 1.0 - UV2.x);
	float edge = smoothstep(0.0, 0.07, side + (thread - 0.5) * 0.10);
	float head = smoothstep(0.0, 1.8, reach - UV.y + (clot - 0.5) * 3.0);
	float holes = mix(1.0, smoothstep(0.30, 0.52, streak * 0.6 + thread * 0.4), thin * down);
	ALPHA = clamp(edge * head * holes, 0.0, 1.0) * mix(0.93, 0.98, froth);
}
