shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// A small gas flame on an upright quad that turns to face the lens. UV.y = 1 at the foot.

uniform sampler2D grime_tex : filter_linear_mipmap, repeat_enable;
uniform float seed = 0.0;
uniform float strength = 1.0;

void vertex() {
	vec3 side = normalize(vec3(VIEW_MATRIX[0][0], 0.0, VIEW_MATRIX[2][0]));
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec3 at = foot + side * VERTEX.x * size.x + vec3(0.0, VERTEX.y * size.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

void fragment() {
	float up = 1.0 - UV.y;
	vec2 p = vec2(UV.x * 0.16 + seed, UV.y * 0.22 + TIME * 0.55);
	float wave = texture(grime_tex, p).a - 0.5;
	float fine = texture(grime_tex, p * 2.7 + 0.3).b - 0.5;
	float x = (UV.x - 0.5) * 2.0 + (wave * 1.3 + fine * 0.5) * up;
	float wide = 0.62 * sqrt(clamp(up * 5.0, 0.0, 1.0)) * pow(clamp(1.0 - up, 0.0, 1.0), 0.75);
	float body = smoothstep(wide, wide * 0.25, abs(x)) * smoothstep(1.0, 0.7, up + wave * 0.6);
	vec3 hot = mix(vec3(1.0, 0.16, 0.015), vec3(1.0, 0.52, 0.12), smoothstep(0.25, 0.95, body) * (1.0 - up * 0.6));
	hot = mix(vec3(0.25, 0.45, 1.0) * 0.6, hot, smoothstep(0.02, 0.18, up));
	ALBEDO = hot * (1.2 + body * 1.6) * strength;
	ALPHA = clamp(body * 1.25, 0.0, 0.92);
}
